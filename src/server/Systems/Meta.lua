--[[
	SYSTEM: META  (ModuleScript in ServerScriptService.Systems)
	Daily login rewards, player settings and the one-time tutorial reward.
	Client messages: ClaimDaily(), SetSetting(key, value), TutorialDone()
	Requests (Fn):   Leaderboard -> top PvP ratings and power of players in this server
]]
local Meta = {}
local Config

-- What the client shows on the daily panel
function Meta.DailyState(prof)
	local today = math.floor(os.time() / 86400)
	local d = prof.Daily
	local canClaim = d.Day < today
	local streak = d.Streak
	if canClaim and d.Day < today - 1 then
		streak = 0 -- missed a day: the next claim starts over
	end
	local nextIndex = canClaim and (streak % #Config.DailyRewards) + 1 or ((streak - 1) % #Config.DailyRewards) + 1
	return { CanClaim = canClaim, Streak = streak, Next = nextIndex, Day = d.Day }
end

function Meta.Init(ctx)
	Config = ctx.Config
	local Profiles, Handlers = ctx.Profiles, ctx.Handlers

	function Handlers.ClaimDaily(player)
		local prof = Profiles[player]
		if not prof.Created then
			return
		end
		local st = Meta.DailyState(prof)
		if not st.CanClaim then
			return
		end
		local reward = Config.DailyRewards[st.Next]
		prof.Daily.Day = math.floor(os.time() / 86400)
		prof.Daily.Streak = st.Streak + 1
		prof.Gold += reward.Gold or 0
		prof.Gems += reward.Gems or 0
		prof.RaceSpins += reward.RaceSpins or 0
		ctx.sendData(player)
		ctx.Net:FireClient(player, "DailyClaimed", st.Next, reward)
	end

	function Handlers.SetSetting(player, F, key, value)
		local prof = Profiles[player]
		local default = type(key) == "string" and Config.DefaultSettings[key]
		if default == nil or type(value) ~= type(default) then
			return
		end
		if type(value) == "number" then
			if value ~= value then -- NaN
				return
			end
			if key == "UIScale" then
				value = math.clamp(math.floor(value), 0, 3)
			else
				value = math.clamp(value, 0, 1)
			end
		end
		prof.Settings[key] = value
	end

	-- Sent when the player finishes the in-world basics checklist. Rewarded once per profile.
	function Handlers.TutorialDone(player)
		local prof = Profiles[player]
		if not prof.Created or prof.Tutorial.Rewarded then
			return
		end
		prof.Tutorial.World = true
		prof.Tutorial.Rewarded = true
		local r = Config.TutorialReward
		prof.Gold += r.Gold or 0
		prof.Gems += r.Gems or 0
		prof.RaceSpins += r.RaceSpins or 0
		ctx.sendData(player)
		ctx.Net:FireClient(player, "TutorialReward", r)
	end

	ctx.FnHandlers.Leaderboard = function(player)
		local rows = {}
		for p, prof in pairs(Profiles) do
			if prof.Created and p.Parent then
				local eff = ctx.effectiveStats(prof)
				table.insert(rows, { Name = prof.Name, Rating = prof.Rating, Level = prof.Level, Power = Config.PowerLevel(eff, prof.Level), Me = p == player })
			end
		end
		table.sort(rows, function(a, b)
			return a.Rating > b.Rating
		end)
		return rows
	end
end

return Meta
