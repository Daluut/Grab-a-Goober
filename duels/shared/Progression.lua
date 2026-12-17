--[[
	PROGRESSION  (ReplicatedStorage.Duels.Progression)   the rules of levels, mastery, missions and login gifts
	Pure functions: the server (Duels.Progress) changes the numbers, the client only shows them. Tuning is in
	DuelConfig.Progression.

	Saved in the profile as Prog (SchemaVersion 4; older profiles start from Progression.Blank()):
	  Xp            total account XP (the level is worked out from it, never saved twice)
	  Mastery       { FIGHTERNAME = total XP with that fighter }
	  Day, Daily    the UTC day the daily missions are for, and { { Id, N, F = { NAME = true } } }
	  Week, Weekly  the week (Monday to Sunday, UTC) the weekly missions are for, and the same list
	  Rerolls       free daily rerolls left today
	  LoginDay      the last UTC day a login gift was given;  LoginStep  1..#Login, the last gift given

	Progression.LevelOf(xp)   -> level, xp into this level, xp needed for the next (0 at max)
	Progression.MasteryOf(xp) -> the same for fighter mastery
	Progression.Day(t), Progression.Week(day)
	Progression.Mission(id)   -> pool entry
	Progression.Pick(every, n, avoid) -> n mission ids from the pool (none in avoid)
	Progression.Clean(t)      -> a safe Prog table from anything saved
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

function Progression.Pick(every, n, avoid, rng)
	local bag = {}
	for _, m in ipairs(P.Missions.Pool) do
		if m.Every == every and not (avoid and avoid[m.Id]) then
			table.insert(bag, m.Id)
		end
	end
	local out = {}
	for _ = 1, math.min(n, #bag) do
		local i = rng and rng:NextInteger(1, #bag) or math.random(1, #bag)
		table.insert(out, table.remove(bag, i))
	end
	return out
end

function Progression.Blank()
	return { Xp = 0, Mastery = {}, Day = -1, Daily = {}, Week = -1, Weekly = {}, Rerolls = 0, LoginDay = -1, LoginStep = 0 }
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
			if names[k] then
				out.Mastery[k] = int(v, 0, BIG, 0)
			end
		end
	end
	out.Day = int(t.Day, -1, BIG, -1)
	out.Week = int(t.Week, -1, BIG, -1)
	out.Daily = cleanList(t.Daily, "Daily", P.Missions.Daily)
	out.Weekly = cleanList(t.Weekly, "Weekly", P.Missions.Weekly)
	out.Rerolls = int(t.Rerolls, 0, P.Missions.Rerolls, 0)
	out.LoginDay = int(t.LoginDay, -1, BIG, -1)
	out.LoginStep = int(t.LoginStep, 0, #P.Login, 0)
	return out
end

return Progression
