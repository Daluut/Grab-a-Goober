--[[
	RANKS  (ServerScriptService.Duels.Ranks)   the two ranked ladders: skill, rank points, seasons, rewards
	Numbers and maths: Duels.RankConfig. The hidden skill never leaves the server.
	  Ranks.Skill(player, mode)     the number the matchmaker pairs by (casual too)
	  Ranks.Start(inst)             a ranked match begins: both sides' average skill is noted
	  Ranks.Result(player, mode, won, saved)     finished: skill and RP move, promotions, first-time rewards;
	                                Net "Rank" { Ladder, Won, From, To, Delta, Placed, Up, Down, Kept, Saved, Revealed, Tier, Div, First }
	  Ranks.Lost(player, mode)      left: the loss, and more      Ranks.Snapshot / Restore   a disconnect undone
	  Ranks.Join(player)            their profile loaded: a season that ended is paid out and the new one begins
	  Ranks.Public(d) -> what the player's own screens show       Ranks.Submit(player)   their RP to the boards
	  Ranks.Step()   notices players who climbed into the top 500 / top 10
	Init(net, leaderboard)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Ranks = { Now = os.time }
local net, boards
local live = {} -- [userId] = { Ladder, Team, Opp } for the ranked match they are in
local BOARD = { One = "Ranked1", Two = "Ranked2" }

local function tierOf(player, d, ladder)
	return Rank.Tier(d.Rank[ladder], boards and boards.Position(BOARD[ladder], player.UserId) or nil)
end

function Ranks.Skill(player, mode)
	local d = Profile.Get(player)
	return d and d.Rank[mode.Ladder].Mmr or Rank.StartMmr
end

function Ranks.Public(player)
	local d = Profile.Get(player)
	if not d then
		return nil
	end
	local season, ends = Rank.SeasonAt(Ranks.Now())
	local out = { Season = season, Ends = ends, First = d.Rank.First, Hide = d.Rank.Hide, Peak = d.Rank.Peak }
	for ladder in pairs(Rank.Ladders) do
		local l = d.Rank[ladder]
		local tier, div, points = tierOf(player, d, ladder)
		out[ladder] = { Tier = tier, Div = div, In = points, Rp = l.Rp, Placed = l.Placed, Wins = l.Wins, Losses = l.Losses, Best = l.Best, Shield = l.Shield }
		-- the emblem others see (tier * 10 + division; 0 = none yet)
		player:SetAttribute("Rank" .. ladder, tier * 10 + div)
		player:SetAttribute("RankRp" .. ladder, (l.Placed or 0) > 0 and 0 or l.Rp) -- (the versus screen of a ranked match)
	end
	return out
end

-- the first time a tier is reached, ever: its coins and its profile frame
local function first(player, d, ladder)
	local tier = tierOf(player, d, ladder)
	local l = d.Rank[ladder]
	l.Best = math.max(l.Best, tier)
	d.Rank.Peak = math.max(d.Rank.Peak, tier)
	local coins, items = 0, {}
	for i = 1, tier do
		local t = Rank.Tiers[i]
		if t.First and not d.Rank.First[t.Id] then
			d.Rank.First[t.Id] = true
			coins += t.First
			Profile.Grant(player, t.First, "rank:" .. t.Id)
			local item = "BorderRank" .. t.Id
			if DuelConfig.ShopById[item] then
				Profile.Own(player, item)
				table.insert(items, item)
			end
		end
	end
	return coins > 0 and { Coins = coins, Items = items } or nil
end

function Ranks.Submit(player)
	local d = Profile.Get(player)
	if not (d and boards) then
		return
	end
	local fav = Progression.Favourite(d.Prog)
	for ladder in pairs(Rank.Ladders) do
		local l = d.Rank[ladder]
		if l.Placed == 0 and l.Games > 0 and not d.Rank.Hide then
			boards.Submit(player, BOARD[ladder], l.Rp, { Rate = l.Wins / math.max(1, l.Wins + l.Losses), Fighter = fav })
		end
	end
end

local function apply(player, ladder, r)
	local d = Profile.Get(player)
	if not d then
		return nil
	end
	local n, change = Rank.Apply(d.Rank[ladder], r)
	d.Rank[ladder] = n
	change.Ladder = ladder
	change.First = first(player, d, ladder)
	change.Tier, change.Div, change.In = tierOf(player, d, ladder)
	Profile.Changed(player)
	Ranks.Submit(player)
	return change
end

function Ranks.Start(inst)
	if not inst.Ranked then
		return
	end
	local sum, n = { 0, 0 }, { 0, 0 }
	for slot = 1, inst.Size do
		local p = inst.Slots[slot]
		if p and typeof(p) ~= "table" then
			local side = DuelConfig.TeamOf(slot)
			sum[side] += Ranks.Skill(p, inst.Mode)
			n[side] += 1
		end
	end
	for slot = 1, inst.Size do
		local p = inst.Slots[slot]
		if p and typeof(p) ~= "table" then
			local side = DuelConfig.TeamOf(slot)
			live[p.UserId] = { Team = sum[side] / math.max(1, n[side]), Opp = n[3 - side] > 0 and sum[3 - side] / n[3 - side] or Rank.StartMmr }
		end
	end
end

function Ranks.Result(player, mode, won, saved)
	if not mode.Ranked then
		return nil
	end
	local m = live[player.UserId] or {}
	live[player.UserId] = nil
	local change = apply(player, mode.Ladder, { Won = won, Opp = m.Opp, Team = m.Team, Saved = saved })
	if change and net and player.Parent then
		net:FireClient(player, "Rank", change)
	end
	return change
end

function Ranks.Snapshot(player, mode)
	local d = mode.Ranked and Profile.Get(player)
	return d and { Ladder = mode.Ladder, Data = table.clone(d.Rank[mode.Ladder]) } or nil
end

function Ranks.Lost(player, mode)
	if mode.Ranked then
		local m = live[player.UserId] or {}
		apply(player, mode.Ladder, { Won = false, Left = true, Opp = m.Opp, Team = m.Team })
	end
end

function Ranks.Restore(player, snap)
	local d = Profile.Get(player)
	if d and type(snap) == "table" and Rank.Ladders[snap.Ladder] then
		d.Rank[snap.Ladder] = Rank.CleanLadder(snap.Data)
	end
end

-- a season that ended while they were away (or just now)
function Ranks.Join(player)
	local d = Profile.Get(player)
	if not d then
		return
	end
	local season = Rank.SeasonAt(Ranks.Now())
	local was = d.Rank.Season
	if was == season then
		return
	end
	d.Rank.Season = season
	if was > 0 and season > was then
		local best = 0
		for ladder in pairs(Rank.Ladders) do
			local l = d.Rank[ladder]
			if l.Placed == 0 then
				best = math.max(best, l.Best)
			end
			d.Rank[ladder] = Rank.Reset(l)
		end
		local items, coins = {}, 0
		for _, id in ipairs(Rank.SeasonItems(was, best)) do
			if d.Owned[id] then
				coins += Rank.Again
			elseif DuelConfig.ShopById[id] then
				Profile.Own(player, id)
				table.insert(items, id)
			end
		end
		if coins > 0 then
			Profile.Grant(player, coins, "rank season")
		end
		if net then
			net:FireClient(player, "RankSeason", { Season = season, Was = was, Tier = best, Items = items, Coins = coins })
		end
	end
	Profile.Changed(player)
end

function Ranks.Hide(player, on)
	local d = Profile.Get(player)
	if not d or type(on) ~= "boolean" or d.Rank.Hide == on then
		return
	end
	d.Rank.Hide = on
	Profile.Changed(player)
	if boards then
		if on then
			boards.Remove(player.UserId)
		else
			Ranks.Submit(player)
		end
	end
end

local at = 0
function Ranks.Step(players)
	if os.clock() < at then
		return
	end
	at = os.clock() + 60
	for _, player in ipairs(players) do
		local d = Profile.Get(player)
		if d and d.Rank.Season ~= (Rank.SeasonAt(Ranks.Now())) and not live[player.UserId] then
			Ranks.Join(player)
		end
		for ladder in pairs(Rank.Ladders) do
			if d and d.Rank[ladder].Rp >= Rank.TopRp and d.Rank[ladder].Placed == 0 then
				task.spawn(function()
					boards.Get(BOARD[ladder])
					local got = player.Parent and first(player, d, ladder)
					if got then
						Profile.Changed(player)
						net:FireClient(player, "Rank", { Ladder = ladder, Up = true, First = got, Tier = (tierOf(player, d, ladder)), Div = 0, Delta = 0, From = d.Rank[ladder].Rp, To = d.Rank[ladder].Rp })
					end
				end)
			end
		end
	end
end

function Ranks.Forget(player)
	-- (live is kept by UserId: a ranked disconnect may come back)
	task.delay(180, function()
		if not game:GetService("Players"):GetPlayerByUserId(player.UserId) then
			live[player.UserId] = nil
		end
	end)
end

function Ranks.Init(remote, leaderboard)
	net, boards = remote, leaderboard
end

return Ranks
