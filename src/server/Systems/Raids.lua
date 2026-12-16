--[[
	SYSTEM: RAIDS  (ModuleScript in ServerScriptService.Systems)
	Raid difficulties and raid matchmaking (Content.Raids).
	  RaidEnter(difficulty)   go to the raid world at that difficulty (the party leader brings the party).
	                          Hard needs a Normal clear, Extreme a Hard clear. One difficulty per raid world
	                          at a time: it is set by whoever enters an empty raid and resets when it empties.
	  RaidQueue(difficulty)   matchmaking: up to PartySize players; starts at PartySize, or once 2+ have
	                          waited GatherTime seconds.  RaidQueueLeave()
	The combat code asks Raids.Mult(world) when it spawns the raid boss and calls Raids.OnClear on a kill.
	Server -> client: "RaidQueue" (difficulty or nil, waiting, needed), "RaidStart" (raidId, difficulty)
]]
local Players = game:GetService("Players")

local Raids = {}
local GATHER = 30
local ctx
local Current = {} -- [worldId] = difficulty name
local Queue = {} -- [difficulty] = { players = {}, since = time }
local QueuedIn = {} -- [player] = difficulty

local function raidFor(worldId)
	for _, r in ipairs(ctx.Content.Raids) do
		if r.World == worldId then
			return r
		end
	end
end

local function diffOf(raid, name)
	for _, d in ipairs(raid.Difficulties) do
		if d.Name == name then
			return d
		end
	end
end

local function playersIn(worldId)
	local n = 0
	for p, prof in pairs(ctx.Profiles) do
		if prof.World == worldId and p.Parent then
			n += 1
		end
	end
	return n
end

function Raids.Mult(worldId)
	local raid = raidFor(worldId)
	local d = raid and diffOf(raid, Current[worldId] or "Normal")
	return d and d.HPMult or 1, d and d.AtkMult or 1, d and d.Name or "Normal"
end

-- the raid boss died: count the clear and pay the difficulty's rewards
function Raids.OnClear(player, worldId)
	local raid = raidFor(worldId)
	local prof = ctx.Profiles[player]
	if not raid or not prof then
		return
	end
	prof.RaidClears = prof.RaidClears or {}
	local d = diffOf(raid, Current[worldId] or "Normal")
	prof.RaidClears[d.Name] = (prof.RaidClears[d.Name] or 0) + 1
	prof.Gems += d.Gems or 0
	local got = {}
	for _, drop in ipairs(d.Drops or {}) do
		if math.random() < drop.Chance then
			ctx.giveItem(prof, drop.Item, drop.N or 1)
			table.insert(got, (drop.N and drop.N > 1 and (drop.N .. "x ") or "") .. ctx.Content.Items[drop.Item].Name)
		end
	end
	ctx.syncStats(prof)
	ctx.notify(player, d.Name .. " clear! +" .. (d.Gems or 0) .. " Gems" .. (#got > 0 and ("  " .. table.concat(got, ", ")) or ""), Color3.fromRGB(255, 210, 90))
	ctx.sendData(player)
end

local function canDo(player, raid, d)
	local prof = ctx.Profiles[player]
	if not prof or not prof.Created then
		return false
	end
	if prof.Level < raid.Level then
		ctx.notify(player, raid.Name .. " needs level " .. raid.Level, Color3.fromRGB(255, 120, 120))
		return false
	end
	if d.Requires and (prof.RaidClears[d.Requires] or 0) < 1 then
		ctx.notify(player, "Clear " .. d.Requires .. " first to unlock " .. d.Name, Color3.fromRGB(255, 120, 120))
		return false
	end
	return true
end

-- set the difficulty if the raid is empty; refuse a different one while a raid is running
local function claim(raid, d, player)
	local cur = Current[raid.World]
	if playersIn(raid.World) == 0 or not cur then
		Current[raid.World] = d.Name
		if cur ~= d.Name and ctx.rescaleRaidBoss then
			ctx.rescaleRaidBoss(raid.World)
		end
		return true
	end
	if cur ~= d.Name then
		ctx.notify(player, "A " .. cur .. " raid is in progress. Join it on " .. cur .. " or wait.", Color3.fromRGB(255, 120, 120))
		return false
	end
	return true
end

local function send(players, raid, d)
	for _, p in ipairs(players) do
		ctx.Net:FireClient(p, "RaidStart", raid.Id, d.Name)
		ctx.teleportTo(p, raid.World)
	end
end

local function leaveQueue(player)
	local name = QueuedIn[player]
	if not name then
		return
	end
	QueuedIn[player] = nil
	local q = Queue[name]
	for i = #q.players, 1, -1 do
		if q.players[i] == player then
			table.remove(q.players, i)
		end
	end
	ctx.Net:FireClient(player, "RaidQueue", nil)
end

local function tryPop(raid, name)
	local q = Queue[name]
	local n = #q.players
	if n >= raid.PartySize or (n >= 2 and os.clock() - q.since >= GATHER) then
		local d = diffOf(raid, name)
		if not claim(raid, d, q.players[1]) then
			return
		end
		local group = {}
		for i = 1, math.min(n, raid.PartySize) do
			group[i] = table.remove(q.players, 1)
			QueuedIn[group[i]] = nil
			ctx.Net:FireClient(group[i], "RaidQueue", nil)
		end
		send(group, raid, d)
	end
end

function Raids.Init(c)
	ctx = c
	local Handlers = ctx.Handlers
	local raid = ctx.Content.Raids[1]
	for _, d in ipairs(raid.Difficulties) do
		Queue[d.Name] = { players = {}, since = 0 }
	end

	function Handlers.RaidEnter(player, F, name)
		local d = type(name) == "string" and diffOf(raid, name)
		if not d or not d.Available or not canDo(player, raid, d) or not claim(raid, d, player) then
			return
		end
		local group = { player }
		local party = ctx.Systems.Party and ctx.Systems.Party.StateFor(player)
		if party and party.Leader == player.UserId then
			for _, m in ipairs(party.Members) do
				local p = Players:GetPlayerByUserId(m.UserId)
				if p and p ~= player and canDo(p, raid, d) then
					table.insert(group, p)
				end
			end
		end
		leaveQueue(player)
		send(group, raid, d)
	end

	function Handlers.RaidQueue(player, F, name)
		local d = type(name) == "string" and diffOf(raid, name)
		if not d or not d.Available or not canDo(player, raid, d) then
			return
		end
		leaveQueue(player)
		local q = Queue[d.Name]
		if #q.players == 0 then
			q.since = os.clock()
		end
		table.insert(q.players, player)
		QueuedIn[player] = d.Name
		for _, p in ipairs(q.players) do
			ctx.Net:FireClient(p, "RaidQueue", d.Name, #q.players, raid.PartySize)
		end
		tryPop(raid, d.Name)
	end

	function Handlers.RaidQueueLeave(player)
		leaveQueue(player)
	end

	-- gather timer + reset empty raids
	task.spawn(function()
		while true do
			task.wait(2)
			for _, d in ipairs(raid.Difficulties) do
				tryPop(raid, d.Name)
			end
			if playersIn(raid.World) == 0 then
				Current[raid.World] = nil
			end
		end
	end)

	Players.PlayerRemoving:Connect(leaveQueue)
end

return Raids
