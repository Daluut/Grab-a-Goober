--[[
	MATCH MANAGER  (ServerScriptService.Duels.MatchManager)   many matches on one server
	Every match is a MATCH INSTANCE: its own invisible stage (Arena), its two slots, its own Match controller
	(rounds, clock, results) and a folder workspace.DuelMatches.<id> whose attributes the clients read. An
	instance sits at OriginX = (Index - 1) * Matches.Spacing on the X axis, so instances never meet and every
	machine only draws its own. Up to DuelConfig.Matches.Max run at once.
	Kinds: "online" (two players, first come first paired), and private ones that belong to one player:
	  "cpu" (VS CPU), "arcade", "training", "tutorial" (the player and a CPU fighter).
	Player attributes: MatchId (0 = none), MatchX (origin X), Slot (0 = none, 1 left, 2 right), Fighter.
	Fighter bodies carry MatchId and OriginX. An instance closes (stage, folder, CPU body all removed) when
	its last player leaves. Two online players each waiting alone are put together. When every instance is in
	use an online player waits in a queue (Net "Queued", position) and a private mode is refused (Net "Busy").

	MatchManager.Init(net, hooks)   hooks: MatchOver(inst, champ, seconds), Spawned(player, inst, slot)
	MatchManager.Online(player, fighter)          join (or change fighter in) an online match
	MatchManager.Private(player, fighter, kind, mapId)   -> inst | nil   a fresh private instance, the player in slot 1
	MatchManager.SetMap(inst, mapId)   the stage the clients draw (folder attribute MapId). Every stage shares
	  DuelConfig.Arena's walls, floor and spawns, so a map change never moves anyone. Online matches get a
	  random fight stage; private ones the stage the player picked (training and tutorial: the practice hall)
	MatchManager.AddCpu(inst, owner, mine, level, opponent)   MatchManager.RemoveCpu(inst)
	MatchManager.Leave(player)   MatchManager.Of(player) -> inst   MatchManager.OfModel(model) -> inst
	MatchManager.SlotOf(player) -> slot   MatchManager.Cpu(inst) -> model   MatchManager.Count() -> n
	MatchManager.ResetPair(inst)   both bodies back on their marks (training reset)
	MatchManager.Step(dt)   MatchManager.Combat   the hooks Combat.Init takes (every one answers per body)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))
local Match = require(script.Parent:WaitForChild("Match"))
local Security = require(script.Parent:WaitForChild("Security"))
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))

local MM = {}
local M = DuelConfig.Matches
local A = DuelConfig.Arena
local net, hooks
local root -- workspace.DuelMatches
local instances = {} -- [id] = inst
local byIndex = {} -- [index] = inst
local playerInst = {} -- [player] = inst
local queue = {} -- online players waiting for room: { player, fighter }
local nextId = 0

local function now()
	return DuelConfig.Now()
end

-- ===== one instance =====
local function slotOf(inst, player)
	for i = 1, 2 do
		if inst.Slots[i] == player then
			return i
		end
	end
	return nil
end

local function freeSlot(inst)
	for i = 1, 2 do
		if not inst.Slots[i] then
			return i
		end
	end
	return nil
end

local function cpuSlot(inst)
	for i = 1, 2 do
		local o = inst.Slots[i]
		if o and o.Partner then
			return i
		end
	end
	return nil
end

local function bodyIn(inst, slot)
	local o = inst.Slots[slot]
	local m = o and o.Character
	return m and m.Parent and m or nil
end

local function humans(inst)
	local n = 0
	for i = 1, 2 do
		local o = inst.Slots[i]
		if o and not o.Partner then
			n += 1
		end
	end
	return n
end

local function isTraining(inst)
	local ci = cpuSlot(inst)
	return ci ~= nil and not inst.Slots[ci].Cpu
end

local function place(inst, slot)
	local o = inst.Slots[slot]
	if o and not o.Partner then
		net:FireClient(o, "Place", inst.OriginX + A.Spawns[slot]) -- the player's machine owns its body
	end
end

local function resetBody(inst, m, slot, keepMeter)
	Combat.Setup(m, keepMeter)
	Rig.Reset(m, slot)
	Security.Mover.Trust(m)
	place(inst, slot)
end

-- a fight stage at random (no practice hall)
local function randomMap()
	local list = Maps.List()
	return list[math.random(1, #list)].Id
end

function MM.SetMap(inst, mapId)
	inst.MapId = Maps.Valid(mapId) and mapId or Maps.Default
	inst.Folder:SetAttribute("MapId", inst.MapId)
end

local function create(kind, owner, mapId)
	if MM.Count() >= M.Max then
		return nil
	end
	local index
	for i = 1, M.Max do
		if not byIndex[i] then
			index = i
			break
		end
	end
	if not index then
		return nil
	end
	nextId += 1
	local inst = {
		Id = nextId,
		Index = index,
		OriginX = (index - 1) * M.Spacing,
		Kind = kind,
		Owner = owner,
		Slots = {},
		CreatedAt = now(),
	}
	local folder = Instance.new("Folder")
	folder.Name = tostring(nextId)
	folder:SetAttribute("MatchId", nextId)
	folder:SetAttribute("Kind", kind)
	folder:SetAttribute("OriginX", inst.OriginX)
	inst.Folder = folder
	Arena.Build(folder, inst.OriginX)
	if not Maps.Valid(mapId) then
		mapId = (kind == "training" or kind == "tutorial") and "PracticeHall" or randomMap()
	end
	MM.SetMap(inst, mapId)
	inst.Match = Match.new(folder, {
		Body = function(slot)
			return bodyIn(inst, slot)
		end,
		Training = function()
			return isTraining(inst)
		end,
		IsCpu = function(slot)
			local o = inst.Slots[slot]
			return o ~= nil and o.Partner == true and o.Cpu == true
		end,
		Reset = function(m, slot, keepMeter)
			resetBody(inst, m, slot, keepMeter)
		end,
		MatchOver = function(champ, seconds)
			if hooks.MatchOver then
				hooks.MatchOver(inst, champ, seconds)
			end
		end,
	})
	folder.Parent = root
	instances[inst.Id] = inst
	byIndex[index] = inst
	return inst
end

function MM.RemoveCpu(inst)
	local i = cpuSlot(inst)
	if i then
		local m = inst.Slots[i].Character
		Sparring.Free(m)
		Combat.Free(m)
		m:Destroy()
		inst.Slots[i] = nil
	end
end

local function close(inst)
	if inst.Closed then
		return
	end
	inst.Closed = true
	MM.RemoveCpu(inst)
	instances[inst.Id] = nil
	if byIndex[inst.Index] == inst then
		byIndex[inst.Index] = nil
	end
	inst.Folder:Destroy()
end

local function enter(inst, player, slot, fighter)
	inst.Slots[slot] = player
	playerInst[player] = inst
	player:SetAttribute("MatchId", inst.Id)
	player:SetAttribute("MatchX", inst.OriginX)
	player:SetAttribute("Slot", slot)
	player:SetAttribute("Fighter", fighter)
	local m = Rig.Spawn(player, slot, fighter, inst.OriginX, inst.Id)
	Combat.Setup(m)
	Security.Mover.Watch(m)
	if hooks.Spawned then
		hooks.Spawned(player, inst, slot, m)
	end
	net:FireClient(player, "Entered", slot)
end

-- take a player out of their instance (the instance closes when no player is left in it)
local function unseat(player)
	local inst = playerInst[player]
	playerInst[player] = nil
	if not inst then
		return
	end
	local slot = slotOf(inst, player)
	if inst.Owner == player then
		MM.RemoveCpu(inst) -- a private match is over when its player leaves
	end
	if slot then
		inst.Slots[slot] = nil
	end
	if player.Character then
		Security.Mover.Forget(player.Character)
		player.Character:Destroy()
	end
	player.Character = nil
	if humans(inst) == 0 then
		close(inst)
	end
end

local function unqueue(player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end

function MM.Leave(player)
	unqueue(player)
	unseat(player)
	player:SetAttribute("Slot", 0)
	player:SetAttribute("MatchId", 0)
	player:SetAttribute("MatchX", 0)
end

-- an online instance with room: one waiting player first (they get paired), then any with a free slot
local function openOnline(except)
	local best
	for _, inst in pairs(instances) do
		if inst.Kind == "online" and inst ~= except and freeSlot(inst) and humans(inst) > 0 then
			if not best or inst.Id < best.Id then
				best = inst
			end
		end
	end
	return best
end

function MM.Online(player, fighter)
	local cur = playerInst[player]
	if cur and cur.Kind == "online" then
		local slot = slotOf(cur, player)
		if slot then -- already in: swap fighter in place
			enter(cur, player, slot, fighter)
			return cur
		end
	end
	MM.Leave(player)
	local inst = openOnline() or create("online")
	if not inst then
		table.insert(queue, { player = player, fighter = fighter })
		player:SetAttribute("Fighter", fighter)
		net:FireClient(player, "Queued", #queue)
		return nil
	end
	enter(inst, player, freeSlot(inst), fighter)
	return inst
end

function MM.Private(player, fighter, kind, mapId)
	MM.Leave(player)
	local inst = create(kind, player, mapId)
	if not inst then
		net:FireClient(player, "Busy")
		return nil
	end
	enter(inst, player, 1, fighter)
	return inst
end

-- a CPU fighter in the instance's free slot: the opponent the player chose, or another fighter at random.
-- level = a difficulty (VS CPU / arcade: full match rules); nil = a TRAINING partner (no rounds)
function MM.AddCpu(inst, owner, mine, level, opponent)
	local slot = freeSlot(inst)
	if not slot then
		return nil
	end
	local n = opponent
	if not (type(n) == "number" and DuelConfig.Roster[n]) then
		n = math.random(1, #DuelConfig.Roster - 1)
		if n >= mine then
			n += 1
		end
	end
	local m = Rig.SpawnPartner(slot, n, inst.OriginX, inst.Id)
	Combat.Setup(m)
	inst.Slots[slot] = { Partner = true, Character = m, Owner = owner, Cpu = level ~= nil }
	Sparring.SetMode(m, "fight") -- a real opponent that moves, attacks and blocks
	if level then
		Sparring.SetLevel(m, level)
		m:SetAttribute("Cpu", true)
	end
	return m
end

function MM.Cpu(inst)
	local i = inst and cpuSlot(inst)
	return i and inst.Slots[i].Character or nil
end

function MM.Of(player)
	return playerInst[player]
end

function MM.OfModel(model)
	local id = model and model:GetAttribute("MatchId")
	return id and instances[id] or nil
end

function MM.SlotOf(player)
	local inst = playerInst[player]
	return inst and slotOf(inst, player) or nil
end

function MM.Count()
	local n = 0
	for _ in pairs(instances) do
		n += 1
	end
	return n
end

function MM.All()
	return instances
end

function MM.ResetPair(inst)
	for i = 1, 2 do
		local m = bodyIn(inst, i)
		if m then
			resetBody(inst, m, i)
		end
	end
end

-- ===== Combat asks about one body at a time =====
MM.Combat = {
	Opponent = function(model)
		local inst = MM.OfModel(model)
		if not inst then
			return nil
		end
		for i = 1, 2 do
			local m = bodyIn(inst, i)
			if m and m ~= model then
				return m
			end
		end
		return nil
	end,
	PlayerOf = function(model)
		local inst = MM.OfModel(model)
		if not inst then
			return nil
		end
		for i = 1, 2 do
			local o = inst.Slots[i]
			if o and not o.Partner and o.Character == model then
				return o
			end
		end
		return nil
	end,
	Training = function(model)
		local inst = MM.OfModel(model)
		return inst ~= nil and isTraining(inst)
	end,
	CanAct = function(model)
		local inst = MM.OfModel(model)
		return inst ~= nil and inst.Match:CanAct()
	end,
	Ko = function(loser, winner)
		local inst = MM.OfModel(loser)
		if not inst or inst.Match:OnKo(loser, winner) then
			return -- a match round: the match controller takes it from here
		end
		task.delay(DuelConfig.Combat.KoTime, function()
			if inst.Closed then
				return
			end
			for i = 1, 2 do
				local m = bodyIn(inst, i)
				if m and (m == loser or m == winner) then
					resetBody(inst, m, i)
				end
			end
		end)
	end,
}

-- ===== every Heartbeat =====
local function keepHonest(inst)
	for slot = 1, 2 do
		local m = bodyIn(inst, slot)
		local r = m and m:FindFirstChild("HumanoidRootPart")
		if r then
			local pos = r.Position
			local lx = pos.X - inst.OriginX
			if pos.Y < A.KillY then
				r.CFrame = CFrame.new(inst.OriginX + A.Spawns[slot], A.FloorY + DuelConfig.RootHeight(), 0)
				r.AssemblyLinearVelocity = Vector3.zero
				Security.Mover.Trust(m)
			elseif math.abs(pos.Z) > 0.5 or math.abs(lx) > A.HalfWidth + 0.5 then
				r.CFrame = CFrame.new(inst.OriginX + math.clamp(lx, -A.HalfWidth, A.HalfWidth), pos.Y, 0)
				Security.Mover.Trust(m)
			end
		end
	end
end

-- two online players each waiting alone: the newer one joins the older one's instance
local function pairLonely()
	local lonely = {}
	for _, inst in pairs(instances) do
		if inst.Kind == "online" and humans(inst) == 1 and not cpuSlot(inst) and inst.Match:Phase() == "none" then
			table.insert(lonely, inst)
		end
	end
	if #lonely < 2 then
		return
	end
	table.sort(lonely, function(a, b)
		return a.Id < b.Id
	end)
	for i = 2, #lonely, 2 do
		local host, guest = lonely[i - 1], lonely[i]
		local p = guest.Slots[1] or guest.Slots[2]
		local fighter = p:GetAttribute("Fighter") or 1
		unseat(p)
		enter(host, p, freeSlot(host), fighter)
	end
end

local function fillQueue()
	while #queue > 0 do
		local q = queue[1]
		if not q.player.Parent then
			table.remove(queue, 1)
		else
			local inst = openOnline() or create("online")
			if not inst then
				return
			end
			table.remove(queue, 1)
			enter(inst, q.player, freeSlot(inst), q.fighter)
		end
	end
end

function MM.Step(dt)
	for _, inst in pairs(instances) do
		inst.Match:Step()
		local ci = cpuSlot(inst)
		if ci then
			local m = inst.Slots[ci].Character
			if inst.Match:CanAct() then
				Sparring.Step(m, bodyIn(inst, 3 - ci), dt)
			else
				local hum = m:FindFirstChildOfClass("Humanoid")
				if hum then
					hum:Move(Vector3.zero, false)
				end
			end
		end
		keepHonest(inst)
	end
	Security.Mover.Step(dt)
	pairLonely()
	fillQueue()
end

function MM.Init(remote, h)
	net, hooks = remote, h or {}
	root = workspace:FindFirstChild("DuelMatches") or Instance.new("Folder")
	root.Name = "DuelMatches"
	root.Parent = workspace
end

return MM
