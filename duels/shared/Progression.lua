--[[
	PROGRESSION  (ReplicatedStorage.Duels.Progression)   the rules of levels, mastery, missions and login gifts
	Pure functions: the server (Duels.Progress) changes the numbers, the client only shows them. Tuning is in
	DuelConfig.Progression.

	Saved in the profile as Prog (SchemaVersion 4; older profiles start from Progression.Blank()):
	  Xp            total account XP (the level is worked out from it, never saved twice)
	  Mastery       { FIGHTERNAME = total XP with that fighter }
	  Day, Daily    the UTC day the daily missions are for, and { { Id, N, F = { NAME = true } } }
	  Week, Weekly  the week (Monday to Sunday, UTC) the weekly missions are for, and the same list
	  AllDaily, AllWeekly   true once the bonus for finishing the whole list was paid (cleared with the new list)
	  Rerolls       free daily rerolls left today
	  LoginDay      the last UTC day a login gift was given;  LoginStep  1..#Login, the last gift given
	  Stats         { Played = { NAME = real matches }, BestCombo, Streak, BestStreak,      (PROFILE card)
	                  OnlineWins, OnlineStreak, OnlineBest }  (online against players only: the LEADERBOARDS)
	  Endings       { NAME = true } arcade endings seen      Ach   { achievementId = true } earned
	  (Stats, Endings and Ach are newer fields: a record without them starts them empty; nothing else changes)

	Progression.LevelOf(xp)   -> level, xp into this level, xp needed for the next (0 at max)
	Progression.MasteryOf(xp) -> the same for fighter mastery
	Progression.Day(t), Progression.Week(day)
	Progression.Mission(id)   -> pool entry
	Progression.Pick(every, n, avoid) -> n mission ids from the pool, each counting something else (nor what avoid counts)
	Progression.Done(list)    -> missions finished, missions in the list
	Progression.Clean(t)      -> a safe Prog table from anything saved
	Progression.Favourite(g)  -> the most-played fighter's name (or nil), matches
	Progression.AchValue(stat, g, wins, tutorialDone) -> the number an achievement compares with its Goal
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local Progression = {}
local P = DuelConfig.Progression

local byId = {}
for _, m in ipairs(P.Missions.Pool) do
	byId[m.Id] = m
end
local names = {}
for _, r in ipairs(DuelConfig.Roster) do
	names[r.Name] = true
end
-- MIGRATION: fighters who left the roster -> the fighter who took their slot. Saves keyed by the old name
-- (mastery, fighters played, endings, mission fighter lists) are read as the new one, so nothing is lost.
Progression.Renamed = { KAZE = "KODI", HOKU = "KODI", HAYATE = "RIME", LIN = "SUMI" }
local function rename(k)
	return Progression.Renamed[k] or k
end

function Progression.Mission(id)
	return byId[id]
end

local function curve(xp, base, step, max)
	xp = math.max(0, math.floor(tonumber(xp) or 0))
	local level = 1
	while level < max do
		local need = base + (level - 1) * step
		if xp < need then
			return level, xp, need
		end
		xp -= need
		level += 1
	end
	return max, 0, 0
end

function Progression.LevelOf(xp)
	return curve(xp, P.LevelBase, P.LevelStep, P.MaxLevel)
end

function Progression.MasteryOf(xp)
	local M = P.Mastery
	return curve(xp, M.Base, M.Step, M.Max)
end

function Progression.Day(t)
	return math.floor((t or os.time()) / 86400)
end

-- day 0 (1 Jan 1970) was a Thursday: +3 makes weeks start on Monday
function Progression.Week(day)
	return math.floor((day + 3) / 7)
end

-- a mission list: how many are done, out of how many
function Progression.Done(list)
	local n = 0
	for _, e in ipairs(list or {}) do
		local m = byId[e.Id]
		n += m and e.N >= m.Goal and 1 or 0
	end
	return n, #(list or {})
end

function Progression.Pick(every, n, avoid, rng)
	local bag, asked = {}, {}
	for id in pairs(avoid or {}) do
		if byId[id] then
			asked[byId[id].Stat] = true
		end
	end
	for _, m in ipairs(P.Missions.Pool) do
		if m.Every == every and not asked[m.Stat] then
			table.insert(bag, m)
		end
	end
	local out = {}
	while #out < n and #bag > 0 do
		local m = bag[rng and rng:NextInteger(1, #bag) or math.random(1, #bag)]
		table.insert(out, m.Id)
		for i = #bag, 1, -1 do -- never two missions that count the same thing
			if bag[i].Stat == m.Stat then
				table.remove(bag, i)
			end
		end
	end
	return out
end

function Progression.Blank()
	return { Xp = 0, Mastery = {}, Day = -1, Daily = {}, Week = -1, Weekly = {}, Rerolls = 0, AllDaily = false, AllWeekly = false, LoginDay = -1, LoginStep = 0,
		Stats = { Played = {}, BestCombo = 0, Streak = 0, BestStreak = 0, OnlineWins = 0, OnlineStreak = 0, OnlineBest = 0, Clears = 0 }, Endings = {}, Ach = {} }
end

local achById = {}
for _, a in ipairs(DuelConfig.Achievements) do
	achById[a.Id] = a
end

function Progression.Favourite(g)
	local best, n = nil, 0
	for name, c in pairs(g.Stats and g.Stats.Played or {}) do
		if c > n or (c == n and best and name < best) then
			best, n = name, c
		end
	end
	return best, n
end

local function size(t)
	local n = 0
	for _ in pairs(t or {}) do
		n += 1
	end
	return n
end

function Progression.AchValue(stat, g, wins, tutorialDone)
	local st = g.Stats or {}
	if stat == "Wins" then
		return wins or 0
	elseif stat == "BestCombo" then
		return st.BestCombo or 0
	elseif stat == "BestStreak" then
		return st.BestStreak or 0
	elseif stat == "Endings" then
		return size(g.Endings)
	elseif stat == "Played" then
		return size(st.Played)
	elseif stat == "Mastered" then
		local top = 0
		for _, xp in pairs(g.Mastery or {}) do
			top = math.max(top, (Progression.MasteryOf(xp)))
		end
		return top
	elseif stat == "Level" then
		return (Progression.LevelOf(g.Xp or 0))
	elseif stat == "Tutorial" then
		return tutorialDone and 1 or 0
	end
	return 0
end

local function int(v, lo, hi, default)
	if type(v) ~= "number" or v ~= v then
		return default
	end
	return math.clamp(math.floor(v), lo, hi)
end

local function cleanList(list, every, max)
	local out, seen = {}, {}
	if type(list) ~= "table" then
		return out
	end
	for _, e in ipairs(list) do
		local m = type(e) == "table" and byId[e.Id]
		if m and m.Every == every and not seen[m.Id] and #out < max then
			seen[m.Id] = true
			local c = { Id = m.Id, N = int(e.N, 0, m.Goal, 0) }
			if m.Stat == "Fighters" then
				c.F = {}
				if type(e.F) == "table" then
					for k, v in pairs(e.F) do
						k = rename(k)
						if v == true and names[k] then
							c.F[k] = true
						end
					end
				end
			end
			table.insert(out, c)
		end
	end
	return out
end

function Progression.Clean(t)
	local out = Progression.Blank()
	if type(t) ~= "table" then
		return out
	end
	local BIG = 2 ^ 40
	out.Xp = int(t.Xp, 0, BIG, 0)
	if type(t.Mastery) == "table" then
		for k, v in pairs(t.Mastery) do
			k = rename(k)
			if names[k] then
				out.Mastery[k] = math.max(out.Mastery[k] or 0, int(v, 0, BIG, 0))
			end
		end
	end
	out.Day = int(t.Day, -1, BIG, -1)
	out.Week = int(t.Week, -1, BIG, -1)
	out.Daily = cleanList(t.Daily, "Daily", P.Missions.Daily)
	out.Weekly = cleanList(t.Weekly, "Weekly", P.Missions.Weekly)
	out.AllDaily, out.AllWeekly = t.AllDaily == true, t.AllWeekly == true
	out.Rerolls = int(t.Rerolls, 0, P.Missions.Rerolls, 0)
	out.LoginDay = int(t.LoginDay, -1, BIG, -1)
	out.LoginStep = int(t.LoginStep, 0, #P.Login, 0)
	local s = type(t.Stats) == "table" and t.Stats or {}
	out.Stats.BestCombo = int(s.BestCombo, 0, 9999, 0)
	out.Stats.Streak = int(s.Streak, 0, BIG, 0)
	out.Stats.BestStreak = math.max(int(s.BestStreak, 0, BIG, 0), out.Stats.Streak)
	out.Stats.OnlineWins = int(s.OnlineWins, 0, BIG, 0)
	out.Stats.Clears = int(s.Clears, 0, BIG, size(out.Endings)) -- arcade clears (older records: one per ending seen)
	out.Stats.OnlineStreak = int(s.OnlineStreak, 0, BIG, 0)
	out.Stats.OnlineBest = math.max(int(s.OnlineBest, 0, BIG, 0), out.Stats.OnlineStreak)
	if type(s.Played) == "table" then
		for k, v in pairs(s.Played) do
			k = rename(k)
			if names[k] then
				out.Stats.Played[k] = (out.Stats.Played[k] or 0) + int(v, 0, BIG, 0)
			end
		end
	end
	for _, field in ipairs({ "Endings", "Ach" }) do
		if type(t[field]) == "table" then
			for k, v in pairs(t[field]) do
				k = field == "Endings" and rename(k) or k
				if v == true and (field == "Endings" and names[k] or field == "Ach" and achById[k]) then
					out[field][k] = true
				end
			end
		end
	end
	return out
end

return Progression
