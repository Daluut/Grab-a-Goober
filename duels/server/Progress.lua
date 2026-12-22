--[[
	PROGRESS  (ServerScriptService.Duels.Progress)   account level, fighter mastery, missions, login gifts
	Rules in Duels.Progression, numbers in DuelConfig.Progression; the data lives in the profile (Prog) so it
	saves, locks and migrates with everything else. Only real matches count (online, VS CPU, arcade), and a
	match that paid nothing (over too soon, see RewardConfig) does not count either.
	Nothing here can be bought, and nothing counts losing: missions are about playing.

	  Progress.Join(player)                         new day / week: fresh missions, a login gift
	  Progress.Match(player, { Won, Fighter, Rate, Online, Xp })   after each finished match (called by Duels.Rewards)
	  Progress.Hit(player, info, combo, model)      a hit that did damage (not blocked)
	  Progress.Arcade(player, fighterName)          an ARCADE clear: that fighter's ending for the gallery
	  Progress.Tutorial(player, xp)
	  Progress.Reroll(player, i)                    swap daily mission i (not finished) for another, free once a day
	  Progress.Achievements(player)                 award whatever has been earned (after every change above);
	                                                a Roblox badge too when DuelConfig.Achievements[i].Badge > 0
	The PROFILE card's numbers (Prog.Stats: fighters played, best combo, win streak) are kept here too.
	To the client: the profile's Prog (Net "Profile"), and Net "Progress" { Kind = "Match" | "Level" |
	"Mission" | "Gift" | "Mastery" | "Ending" | "Achievement", ... } for the toasts and the results screen.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Season = require(script.Parent:WaitForChild("Season"))

local BadgeService = game:GetService("BadgeService")

local Progress = { Now = os.time, Awarded = {} } -- Awarded: badge awards asked for (tests read it)
local P = DuelConfig.Progression
local net

local function send(player, t)
	if net and player.Parent then
		net:FireClient(player, "Progress", t)
	end
end

local function prog(player)
	local d = Profile.Get(player)
	return d and d.Prog
end

-- account XP: pays level rewards for every level crossed
local function addXp(player, g, xp)
	if xp <= 0 then
		return
	end
	Season.AddXp(player, xp) -- while a season runs, account XP counts for the season too
	local before = Progression.LevelOf(g.Xp)
	g.Xp += math.floor(xp)
	local after = Progression.LevelOf(g.Xp)
	for level = before + 1, after do
		local coins = P.LevelCoins + (level % P.BigLevelEvery == 0 and P.BigLevelCoins or 0)
		Profile.Grant(player, coins, "level:" .. level)
		local title = P.LevelTitles[level]
		local d = Profile.Get(player)
		if title and d and DuelConfig.ShopById[title] then
			d.Owned[title] = true
		end
		send(player, { Kind = "Level", Level = level, Coins = coins, Title = title })
	end
end

local function mission(player, g, list, stat, amount, fighter)
	for _, e in ipairs(list) do
		local m = Progression.Mission(e.Id)
		if m and m.Stat == stat and e.N < m.Goal then
			if stat == "Fighters" then
				e.F = e.F or {}
				if fighter and not e.F[fighter] then
					e.F[fighter] = true
					e.N += 1
				end
			else
				e.N = math.min(m.Goal, e.N + amount)
			end
			if e.N >= m.Goal then
				Profile.Grant(player, m.Coins, "mission:" .. m.Id)
				send(player, { Kind = "Mission", Id = m.Id, Text = m.Text, Coins = m.Coins, Xp = m.Xp })
				addXp(player, g, m.Xp)
			end
		end
	end
end

-- the whole list finished: its bonus, once (the flag is saved with the coins)
local function bonus(player, g)
	for _, e in ipairs({ { "AllDaily", g.Daily, "ALL DAILY MISSIONS" }, { "AllWeekly", g.Weekly, "ALL WEEKLY MISSIONS" } }) do
		local done, of = Progression.Done(e[2])
		if not g[e[1]] and of > 0 and done == of then
			g[e[1]] = true
			local b = P.Missions[e[1]]
			Profile.Grant(player, b.Coins, "mission:" .. e[1])
			send(player, { Kind = "Mission", Id = e[1], Text = e[3], Coins = b.Coins, Xp = b.Xp })
			addXp(player, g, b.Xp)
		end
	end
end

local function count(player, g, stat, amount, fighter)
	mission(player, g, g.Daily, stat, amount, fighter)
	mission(player, g, g.Weekly, stat, amount, fighter)
	bonus(player, g)
	Season.Count(player, stat, amount, fighter)
end

-- a new UTC day or week: new missions; a new day: the next login gift (the cycle never resets)
local function refresh(player, g)
	local day = Progression.Day(Progress.Now())
	local week = Progression.Week(day)
	local fresh = false
	if g.Day ~= day then
		g.Day = day
		local ids = Progression.Pick("Daily", P.Missions.Daily)
		g.Daily, g.AllDaily = {}, false
		for _, id in ipairs(ids) do
			table.insert(g.Daily, { Id = id, N = 0 })
		end
		g.Rerolls = P.Missions.Rerolls
		fresh = true
	end
	if g.Week ~= week then
		g.Week = week
		g.Weekly, g.AllWeekly = {}, false
		for _, id in ipairs(Progression.Pick("Weekly", P.Missions.Weekly)) do
			table.insert(g.Weekly, { Id = id, N = 0 })
		end
		fresh = true
	end
	if g.LoginDay ~= day then
		g.LoginDay = day
		g.LoginStep = g.LoginStep % #P.Login + 1
		local coins = P.Login[g.LoginStep]
		Profile.Grant(player, coins, "gift:" .. g.LoginStep)
		send(player, { Kind = "Gift", Step = g.LoginStep, Coins = coins })
		fresh = true
	end
	return fresh
end

-- ACHIEVEMENTS: everything earned so far (cheap: a dozen comparisons). Returns how many were new.
local function award(player, a)
	table.insert(Progress.Awarded, { player.UserId, a.Badge })
	task.spawn(function()
		local ok, err = pcall(function()
			BadgeService:AwardBadge(player.UserId, a.Badge)
		end)
		if not ok then
			warn("[Duels] badge " .. a.Id .. " was not awarded: " .. tostring(err))
		end
	end)
end

local function achievements(player, g)
	local d = Profile.Get(player)
	if not d then
		return 0
	end
	g.Ach = g.Ach or {}
	local new = 0
	for _, a in ipairs(DuelConfig.Achievements) do
		if not g.Ach[a.Id] and Progression.AchValue(a.Stat, g, d.Wins, d.TutorialDone == true) >= a.Goal then
			g.Ach[a.Id] = true
			new += 1
			local coins = math.max(0, math.floor(tonumber(a.Coins) or 0))
			if coins > 0 then
				Profile.Grant(player, coins, "achievement:" .. a.Id) -- once: g.Ach[a.Id] is saved with the coins
			end
			send(player, { Kind = "Achievement", Id = a.Id, Name = a.Name, Text = a.Text, Coins = coins })
			if (tonumber(a.Badge) or 0) > 0 then
				award(player, a)
			end
		end
	end
	return new
end

function Progress.Achievements(player)
	local g = prog(player)
	if g and achievements(player, g) > 0 then
		Profile.Changed(player)
	end
end

function Progress.Join(player)
	local g = prog(player)
	if not g then
		return
	end
	Season.Ensure(player) -- onto the current season (pays a finished one)
	local fresh = refresh(player, g)
	if achievements(player, g) > 0 or fresh then -- (catches up on anything earned before achievements existed)
		Profile.Changed(player)
	end
end

local REAL = { online = true, cpu = true, arcade = true }
Progress.Real = REAL

function Progress.Match(player, r)
	local g = prog(player)
	if not g then
		return nil
	end
	refresh(player, g)
	local rate = math.clamp(tonumber(r.Rate) or 1, 0, 1)
	if rate <= 0 then
		Profile.Changed(player)
		return nil -- too short to count (the coins said the same)
	end
	local xp = math.max(0, math.floor(tonumber(r.Xp) or 0))
	local before = g.Xp
	addXp(player, g, xp)
	local out = { Kind = "Match", Xp = xp, Total = g.Xp, Before = before }
	-- fighter mastery
	local f = type(r.Fighter) == "string" and r.Fighter
	if f then
		for _, row in ipairs(DuelConfig.Roster) do
			if row.Name == f then
				local M = P.Mastery
				local mb = Progression.MasteryOf(g.Mastery[f] or 0)
				g.Mastery[f] = (g.Mastery[f] or 0) + math.floor((r.Won and M.Win or M.Loss) * rate + 0.5)
				local ma = Progression.MasteryOf(g.Mastery[f])
				out.Fighter, out.MasteryXp, out.MasteryBefore = f, g.Mastery[f], mb
				for level = mb + 1, ma do
					local coins = M.Coins[level]
					if coins then
						Profile.Grant(player, coins, "mastery:" .. f .. ":" .. level)
					end
					local title = level == M.Max and DuelConfig.ShopById["TitleMastery_" .. f] and "TitleMastery_" .. f or nil
					local d = Profile.Get(player)
					if title and d then
						d.Owned[title] = true
					end
					send(player, { Kind = "Mastery", Fighter = f, Level = level, Coins = coins, Title = title })
				end
				break
			end
		end
	end
	count(player, g, "Matches", 1)
	if r.Won then
		count(player, g, "Wins", 1)
	end
	if f then
		count(player, g, "Fighters", 1, f)
	end
	-- the PROFILE card: who you play most, the win streak
	local st = g.Stats
	if out.Fighter then -- (set above only for a real roster name)
		st.Played[f] = (st.Played[f] or 0) + 1
	end
	st.Streak = r.Won and st.Streak + 1 or 0
	st.BestStreak = math.max(st.BestStreak, st.Streak)
	if r.Online then -- against a real player: the leaderboards' numbers
		st.OnlineWins += r.Won and 1 or 0
		st.OnlineStreak = r.Won and st.OnlineStreak + 1 or 0
		st.OnlineBest = math.max(st.OnlineBest, st.OnlineStreak)
	end
	achievements(player, g)
	send(player, out)
	Profile.Changed(player)
	return out
end

-- a hit that did damage: counted quietly (saved with the next change; the profile is sent after the match)
function Progress.Hit(player, info, combo, model)
	local g = prog(player)
	if not g or type(info) ~= "table" then
		return
	end
	count(player, g, "Hits", 1)
	if type(combo) == "number" and combo > g.Stats.BestCombo then
		g.Stats.BestCombo = math.floor(combo)
		if achievements(player, g) > 0 then
			Profile.Changed(player)
		end
	end
	if combo == 5 then
		count(player, g, "Combo5", 1)
	end
	if combo == 8 then
		count(player, g, "Combo8", 1)
	end
	if info.Ultimate then
		count(player, g, "Ults", 1)
	end
	if (info.Special or info.Shot) and not info.Follow then -- (one per ability used, however many blows it has)
		count(player, g, "Specials", 1)
	end
	if info.Throw then
		count(player, g, "Grabs", 1)
	end
	Profile.Dirty(player) -- a finished mission already sent itself through Profile.Grant
end

function Progress.Arcade(player, fighter)
	local g = prog(player)
	if not g then
		return
	end
	g.Stats.Clears += 1
	count(player, g, "ArcadeClears", 1)
	local known = false
	for _, r in ipairs(DuelConfig.Roster) do
		known = known or r.Name == fighter
	end
	if known then
		local first = not g.Endings[fighter]
		g.Endings[fighter] = true
		send(player, { Kind = "Ending", Fighter = fighter, First = first })
	end
	achievements(player, g)
	Profile.Changed(player)
end

function Progress.Tutorial(player, xp)
	local g = prog(player)
	if g then
		addXp(player, g, xp)
		achievements(player, g)
		Profile.Changed(player)
	end
end

function Progress.Reroll(player, i)
	local g = prog(player)
	if not g or type(i) ~= "number" or i ~= math.floor(i) then
		return false
	end
	refresh(player, g)
	local e = g.Daily[i]
	local m = e and Progression.Mission(e.Id)
	if not m or e.N >= m.Goal or g.Rerolls <= 0 then
		return false
	end
	local avoid = {}
	for _, o in ipairs(g.Daily) do
		avoid[o.Id] = true
	end
	local pick = Progression.Pick("Daily", 1, avoid)[1]
	if not pick then
		return false
	end
	g.Daily[i] = { Id = pick, N = 0 }
	g.Rerolls -= 1
	Profile.Changed(player)
	return true
end

function Progress.Init(remote)
	net = remote
end

return Progress
