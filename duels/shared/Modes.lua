--[[
	MODES  (ReplicatedStorage.Duels.Modes)   the game modes and how the online ones find a match
	Modes.List is every online queue: Id, Name, Size (fighters in the match), Ladder (which skill number it uses),
	Ranked. The rest of the game asks these flags, never a mode's name. Private modes (training, VS CPU, arcade,
	tutorial, private match) are started straight away by the server and are not queues.

	Modes.Get(id) -> mode | nil     Modes.Window(mode, waited) -> how far apart two skills may be
	Modes.Group(tickets, mode, now) -> { { ticket, ... }, { ticket, ... } } the two teams, or nil
	  ticket = { Players = 1 or 2 names of anything, Skill, At }   (pure: the same rules pair players on one
	  server and across servers, see Duels.Matchmaker and Duels.CrossServer)
]]
local Modes = {}

Modes.List = {
	{ Id = "Casual1", Name = "CASUAL 1V1", Size = 2, Ladder = "One", Ranked = false },
	{ Id = "Casual2", Name = "CASUAL 2V2", Size = 4, Ladder = "Two", Ranked = false },
	{ Id = "Ranked1", Name = "RANKED 1V1", Size = 2, Ladder = "One", Ranked = true },
	{ Id = "Ranked2", Name = "RANKED 2V2", Size = 4, Ladder = "Two", Ranked = true },
}

Modes.StartSkill = 1000
-- how far apart two skills may be: Start, growing by Grow every second waited, up to Max
Modes.Search = {
	Casual = { Start = 500, Grow = 50, Max = 100000 },
	Ranked = { Start = 100, Grow = 8, Max = 600 },
}
Modes.Pools = { "", "Low" } -- players with a low behaviour score only meet each other (FairConfig.LowScore)
Modes.DuoBonus = 25 -- friends queueing together count this much stronger than their average
Modes.RankedLevel = 5 -- account level needed for ranked (and the tutorial done)
Modes.CpuAfter = 30 -- casual: offer CPU fighters (always labelled CPU) after this many seconds; ranked never
Modes.FoundTime = 2 -- "MATCH FOUND" is shown this long before the versus screen
Modes.Tick = 0.5 -- the matchmaker looks this often
Modes.Hold = 60 -- ranked: seconds a disconnected player has to come back
Modes.Cross = {
	After = 5, -- same server first: only a player who has waited this long is offered to other servers
	Poll = 5, -- seconds between looks at the shared list
	Expire = 45, -- a waiting player not refreshed for this long drops off the shared list (a crashed server)
	Claim = 20, -- a claim that never became a match is free again after this
	Arrive = 35, -- the match server waits this long for everyone
	Rows = 100,
}

local byId = {}
for _, m in ipairs(Modes.List) do
	byId[m.Id] = m
end

function Modes.Get(id)
	return type(id) == "string" and byId[id] or nil
end

function Modes.Window(mode, waited)
	local s = Modes.Search[mode.Ranked and "Ranked" or "Casual"]
	return math.min(s.Max, s.Start + s.Grow * math.max(0, waited))
end

-- a ticket's strength: the average skill, a duo a little more
function Modes.Strength(skills)
	local sum = 0
	for _, s in ipairs(skills) do
		sum += s
	end
	return sum / math.max(1, #skills) + (#skills > 1 and Modes.DuoBonus or 0)
end

local function oldest(a, b)
	if a.At ~= b.At then
		return a.At < b.At
	end
	return tostring(a.Id) < tostring(b.Id)
end

-- the longest wait goes first and takes the nearest skills inside its window
local function groupFor(anchor, others, mode, now)
	local window = Modes.Window(mode, now - anchor.At)
	local near = {}
	for _, t in ipairs(others) do
		if math.abs(t.Skill - anchor.Skill) <= window then
			table.insert(near, t)
		end
	end
	table.sort(near, function(a, b)
		local da, db = math.abs(a.Skill - anchor.Skill), math.abs(b.Skill - anchor.Skill)
		if da ~= db then
			return da < db
		end
		return oldest(a, b)
	end)
	if mode.Size == 2 then
		return near[1] and { { anchor }, { near[1] } } or nil
	end
	local duos, solos = {}, {}
	for _, t in ipairs(near) do
		table.insert(#t.Players >= 2 and duos or solos, t)
	end
	if #anchor.Players >= 2 then -- two friends: against two friends if there are any, else two solo players
		if duos[1] then
			return { { anchor }, { duos[1] } }
		end
		return solos[2] and { { anchor }, { solos[1], solos[2] } } or nil
	end
	if #solos >= 3 then -- four solo players: strongest with weakest, so the sides are even
		local four = { anchor, solos[1], solos[2], solos[3] }
		table.sort(four, function(a, b)
			if a.Skill ~= b.Skill then
				return a.Skill > b.Skill
			end
			return oldest(a, b)
		end)
		return { { four[1], four[4] }, { four[2], four[3] } }
	end
	if duos[1] and solos[1] then
		return { { anchor, solos[1] }, { duos[1] } }
	end
	return nil
end

function Modes.Group(tickets, mode, now)
	local list = table.clone(tickets)
	table.sort(list, oldest)
	for i, anchor in ipairs(list) do
		local others = {}
		for j, t in ipairs(list) do
			if j ~= i then
				table.insert(others, t)
			end
		end
		local teams = groupFor(anchor, others, mode, now)
		if teams then
			return teams
		end
	end
	return nil
end

return Modes
