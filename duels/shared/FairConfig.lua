--[[
	FAIR CONFIG  (ReplicatedStorage.Duels.FairConfig)   fair play in the four online modes: every number, and the
	pure rules the server applies (Duels.Fair) and the client uses to warn you BEFORE you leave

	BEHAVIOUR SCORE  0 to 100, starts at 100. Finish a match +1. Leave -10, away from the keys -8, dodge -5
	COOLDOWNS        each leave (or being away) inside a day makes the next one longer, per group of modes
	A server that closes or crashes never counts as leaving.

	Fair.Blank() -> record     Fair.Clean(t) -> record    the saved part: { Score, Leaves = { { T, G } }, Dodges = { t },
	                           Until = { Casual, Ranked }, Reports = { t }, Undo }
	Fair.Group(mode) -> "Casual" | "Ranked"
	Fair.Cooldown(rec, group, now) -> seconds the next leave would cost
	Fair.Wait(rec, group, now) -> seconds still to wait     Fair.Block(rec, mode, now) -> nil | why you may not queue
	Fair.LeaveText(rec, mode, now) -> the question asked before you leave a running match
]]
local Fair = {}

Fair.Start = 100
Fair.Finish = 1
Fair.Leave = -10
Fair.Afk = -8
Fair.Dodge = -5
Fair.RankedScore = 70 -- below this: no ranked
Fair.LowScore = 50 -- below this: casual only, with other players below it

Fair.Day = 86400
Fair.Steps = { Casual = { 60, 180, 600 }, Ranked = { 300, 900, 3600, 86400 } } -- the last one repeats
Fair.DodgeWindow, Fair.DodgeMax = 1800, 3 -- this many dodges in this time counts as leaving

Fair.AfkWarn = 20 -- seconds with no input in a round
Fair.AfkKick = 40
Fair.StillRound = 8 -- a round this long without one input is a round stood still
Fair.StillMax = 2 -- this many in one match counts as being away

Fair.Categories = {
	{ Id = "Leaving", Name = "LEAVING OR AWAY" },
	{ Id = "Trolling", Name = "TROLLING" },
	{ Id = "Cheating", Name = "CHEATING OR EXPLOITS" },
	{ Id = "Name", Name = "BAD NAME OR CHAT" },
	{ Id = "Other", Name = "SOMETHING ELSE" },
}
Fair.NoteMax = 120
Fair.ReportsPerHour = 5
Fair.ReviewDays = 30 -- reports count for a review this long
Fair.ReviewFrom = 4 -- different players reporting someone raise a review flag (never a punishment)
Fair.SlowFrom = 6 -- with a behaviour score under SlowScore as well: a little later in the queue
Fair.SlowScore = 85
Fair.SlowSeconds = 15
Fair.BanDays = { 1, 7, 30, -1 } -- the admin panel's bans (-1 = for good)

local function int(v, lo, hi, default)
	if type(v) ~= "number" or v ~= v then
		return default
	end
	return math.clamp(math.floor(v), lo, hi)
end

local function times(t, max)
	local out = {}
	if type(t) == "table" then
		for i = math.max(1, #t - max + 1), #t do
			if type(t[i]) == "number" and t[i] == t[i] then
				table.insert(out, t[i])
			end
		end
	end
	return out
end

function Fair.Clean(t)
	t = type(t) == "table" and t or {}
	local u = type(t.Until) == "table" and t.Until or {}
	local out = { Score = int(t.Score, 0, 100, Fair.Start), Leaves = {}, Dodges = times(t.Dodges, 10), Reports = times(t.Reports, 10), Until = { Casual = int(u.Casual, 0, 2 ^ 40, 0), Ranked = int(u.Ranked, 0, 2 ^ 40, 0) } }
	if type(t.Leaves) == "table" then
		for i = math.max(1, #t.Leaves - 11), #t.Leaves do
			local l = t.Leaves[i]
			if type(l) == "table" and type(l.T) == "number" and (l.G == "Casual" or l.G == "Ranked") then
				table.insert(out.Leaves, { T = l.T, G = l.G })
			end
		end
	end
	if type(t.Undo) == "table" and type(t.Undo.At) == "number" then
		out.Undo = t.Undo -- (what a disconnect cost, until it is known whether they came back)
	end
	return out
end

function Fair.Blank()
	return Fair.Clean({})
end

function Fair.Group(mode)
	return mode.Ranked and "Ranked" or "Casual"
end

function Fair.Cooldown(rec, group, now)
	local n = 0
	for _, l in ipairs(rec.Leaves) do
		if l.G == group and now - l.T < Fair.Day then
			n += 1
		end
	end
	local s = Fair.Steps[group]
	return s[math.min(#s, n + 1)]
end

function Fair.Wait(rec, group, now)
	return math.max(0, (rec.Until[group] or 0) - now)
end

function Fair.Time(s)
	s = math.max(0, math.ceil(s))
	if s >= 3600 then
		return string.format("%d H %02d MIN", s // 3600, s % 3600 // 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

function Fair.Block(rec, mode, now)
	local g = Fair.Group(mode)
	if mode.Ranked and rec.Score < Fair.RankedScore then
		return "RANKED NEEDS A BEHAVIOUR SCORE OF " .. Fair.RankedScore .. ". YOURS: " .. rec.Score
	end
	local wait = Fair.Wait(rec, g, now)
	if wait > 0 then
		return "YOU LEFT A MATCH: WAIT " .. Fair.Time(wait)
	end
	return nil
end

local function length(s)
	return s >= 3600 and (s // 3600) .. "-HOUR" or (s // 60) .. "-MINUTE"
end

function Fair.LeaveText(rec, mode, now)
	return "LEAVING NOW COUNTS AS A LOSS AND GIVES A " .. length(Fair.Cooldown(rec, Fair.Group(mode), now)) .. " COOLDOWN. LEAVE?"
end

return Fair
