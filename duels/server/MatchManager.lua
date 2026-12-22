--[[
	MATCH MANAGER  (ServerScriptService.Duels.MatchManager)   many matches on one server
	Every match is a MATCH INSTANCE: its own invisible stage (Arena), its two slots, its own Match controller
	(rounds, clock, results) and a folder workspace.DuelMatches.<id> whose attributes the clients read. An
	instance sits at OriginX = (Index - 1) * Matches.Spacing on the X axis, so instances never meet and every
	machine only draws its own. Up to DuelConfig.Matches.Max run at once.
	Kinds: "online" (players the Matchmaker put together, 1V1 or 2V2), and private ones that belong to one player:
	  "cpu" (VS CPU), "arcade", "training", "tutorial" (the player and a CPU fighter); "party" (friends, see
	  MatchManager.Party: 1V1 or 2V2). An instance has Size slots: 2, or 4 for 2V2 (slots 1 and 3 fight on
	  the left team, 2 and 4 on the right: DuelConfig.TeamOf). Bodies and players carry attribute Side (1 | 2).
	Player attributes: MatchId (0 = none), MatchX (origin X), Slot (0 = none, 1 left, 2 right), Fighter.
	Fighter bodies carry MatchId and OriginX. An instance closes (stage, folder, CPU body all removed) when
	its last player leaves. When every instance is in use a private mode is refused (Net "Busy") and online
	players stay in the Matchmaker's line.
	LEAVING AN ONLINE MATCH half way: a CPU (labelled CPU) stands in for them. 2V2 fights on; 1V1 is won by the
	other player. A ranked DISCONNECT is held first: Leave(player, hold) keeps their place for hold seconds
	(1V1: the match pauses, folder DuelPausedUntil) and Return(player) puts them back as they were.

	MatchManager.Init(net, hooks)   hooks: MatchOver(inst, champ, seconds, forfeit), Spawned(player, inst, slot),
	  Started(inst) a match (or rematch) begins,
	  Left(inst, player, slot, phase, hold), Returned(inst, player), HoldOver(userId, inst), PartyLeft(inst, player)
	MatchManager.Group(kind, owner, seats, count, opts) -> inst | nil   several players at once (online, party)
	MatchManager.Mid(player) -> inst | nil   in the middle of a match with other players
	MatchManager.Private(player, fighter, kind, mapId, rules)   -> inst | nil   a fresh private instance, the player in
	  slot 1. rules "Knockout" (VS CPU, arcade and private matches) plays the KNOCKOUT ruleset: an open stage with platforms
	  (Knockout.Stage of the map), damage percent, lives and ring-outs; anything else is a Duel
	Instance fields: Rules ("Duel" | "Knockout"), Stage (the Knockout stage, nil in a Duel). Folder attribute Rules.
	MatchManager.SetMap(inst, mapId)   the stage the clients draw (folder attribute MapId). Every stage shares
	  DuelConfig.Arena's walls, floor and spawns, so a map change never moves anyone. Online matches get a
	  random fight stage; private ones the stage the player picked (training and tutorial: the practice hall)
	MatchManager.AddCpu(inst, owner, mine, level, opponent)   MatchManager.RemoveCpu(inst)
	MatchManager.Leave(player)   MatchManager.Of(player) -> inst   MatchManager.OfModel(model) -> inst
	MatchManager.SlotOf(player) -> slot   MatchManager.Cpu(inst) -> model   MatchManager.Count() -> n
	MatchManager.ResetPair(inst)   both bodies back on their marks (training reset)
	MatchManager.Step(dt)   MatchManager.Combat   the hooks Combat.Init takes (every one answers per body):
	  Opponent(model) is the nearest standing fighter of the other team, Opponents(model) all of them
	MatchManager.Party(host, seats, mode, mapId, rules) -> inst | nil   seats = { { Player = p | nil, Slot, Fighter } };
	  a seat with no player is a CPU fighter (DuelConfig.Party.CpuLevel); a player who leaves a 2V2 mid-match is
	  replaced by one, labelled CPU. hooks.PartyLeft(inst, player) runs
	  when a player leaves a party match (the others are sent back to their party)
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
local Knockout = require(RS:WaitForChild("Duels"):WaitForChild("Knockout"))
local Report = require(script.Parent:WaitForChild("Report"))

local MM = {}
local M = DuelConfig.Matches
local A = DuelConfig.Arena
local net, hooks
local root -- workspace.DuelMatches
local instances = {} -- [id] = inst
local byIndex = {} -- [index] = inst
local playerInst = {} -- [player] = inst
local nextId = 0

local function now()
	return DuelConfig.Now()
end

-- ===== one instance =====
local function size(inst)
	return inst.Size or 2
end

local function slotOf(inst, player)
	for i = 1, size(inst) do
		if inst.Slots[i] == player then
			return i
		end
	end
	return nil
end

local function freeSlot(inst)
	for i = 1, size(inst) do
		if not inst.Slots[i] then
			return i
		end
	end
	return nil
end

-- a slot holds a real Player or a CPU record ({ Partner = true, ... }). Never index .Partner on a Player:
-- a Player has no such member and Roblox throws ("Partner is not a valid member of Player")
local function isCpu(o)
	return typeof(o) == "table" and o.Partner == true
end
MM.IsCpu = isCpu

local function cpuSlot(inst)
	for i = 1, size(inst) do
		local o = inst.Slots[i]
		if isCpu(o) then
			return i
		end
	end
	return nil
end

local function cpuSlots(inst)
	local out = {}
	for i = 1, size(inst) do
		if isCpu(inst.Slots[i]) then
			table.insert(out, i)
		end
	end
	return out
end

local function bodyIn(inst, slot)
	local o = inst.Slots[slot]
	local m = o and o.Character
	return m and m.Parent and m or nil
end

local function humans(inst)
	local n = 0
	for i = 1, size(inst) do
		local o = inst.Slots[i]
		if o and not isCpu(o) then
			n += 1
		end
	end
	return n
end

local function isTraining(inst)
	local ci = cpuSlot(inst)
	return ci ~= nil and not inst.Slots[ci].Cpu
end

local function place(inst, slot, x, y)
	local o = inst.Slots[slot]
	if o and not isCpu(o) then
		net:FireClient(o, "Place", x or inst.OriginX + DuelConfig.MarkOf(slot, size(inst)), y) -- the player's machine owns its body
	end
end

local function resetBody(inst, m, slot, keepMeter)
	Combat.Setup(m, keepMeter)
	Rig.Reset(m, slot)
	Security.Mover.Trust(m)
	place(inst, slot)
	local l = inst.Lanterns and inst.Lanterns[slot]
	if l then
		l.Part:Destroy()
		inst.Lanterns[slot] = nil
	end
end

-- KNOCKOUT: a lost life. Back above the stage's centre on a lantern platform that sinks slowly, untouchable
-- for Respawn.Protect seconds (attacking ends that early); damage back to 0, the meter kept
local function respawn(inst, m, slot)
	local K = DuelConfig.Knockout
	local arena = inst.Folder:FindFirstChild("DuelArena")
	Combat.Setup(m, true)
	local y = A.FloorY + K.Respawn.Height
	Rig.Reset(m, slot, inst.OriginX, y)
	Security.Mover.Trust(m)
	place(inst, slot, inst.OriginX, y)
	Combat.Protect(m, K.Respawn.Protect)
	if arena then
		inst.Lanterns = inst.Lanterns or {}
		local old = inst.Lanterns[slot]
		if old then
			old.Part:Destroy()
		end
		inst.Lanterns[slot] = { Part = Arena.Lantern(arena, inst.OriginX, slot), Until = now() + K.Respawn.Protect }
	end
end

-- a fight stage at random (no practice hall)
local function randomMap()
	local list = Maps.List()
	return list[math.random(1, #list)].Id
end

-- a body carries its match's floor and walls, so nothing ever asks one global stage
local function measure(inst, m)
	m:SetAttribute("FloorY", inst.FloorY)
	m:SetAttribute("HalfWidth", inst.HalfWidth)
end

function MM.SetMap(inst, mapId)
	inst.MapId = Maps.Valid(mapId) and mapId or Maps.Default
	inst.Folder:SetAttribute("MapId", inst.MapId)
	-- this match's own floor, walls and marks (from the stage; the shared numbers fill any gap)
	local duel = Maps.Get(inst.MapId).Duel or {}
	inst.FloorY, inst.HalfWidth = duel.FloorY or A.FloorY, duel.HalfWidth or A.HalfWidth
	inst.Folder:SetAttribute("FloorY", inst.FloorY)
	for i = 1, inst.Size or 2 do
		local m = inst.Slots[i] and inst.Slots[i].Character
		if m then
			measure(inst, m)
		end
	end
	if inst.Rules == "Knockout" then -- every Knockout stage has its own floor and platforms
		inst.Stage = Knockout.Stage(inst.MapId)
		Arena.Build(inst.Folder, inst.OriginX, inst.Stage)
	end
end

local function create(kind, owner, mapId, rules)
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
		Size = 2,
		CreatedAt = now(),
		Rules = (rules == "Knockout" and (kind == "cpu" or kind == "arcade" or kind == "party")) and "Knockout" or "Duel",
	}
	local folder = Instance.new("Folder")
	folder.Name = tostring(nextId)
	folder:SetAttribute("MatchId", nextId)
	folder:SetAttribute("Kind", kind)
	folder:SetAttribute("OriginX", inst.OriginX)
	folder:SetAttribute("Rules", inst.Rules)
	inst.Folder = folder
	if not Maps.Valid(mapId) or (inst.Rules == "Knockout" and not (Maps.Get(mapId).Rulesets or {}).Knockout) then
		mapId = (kind == "training" or kind == "tutorial") and "PracticeHall" or randomMap()
	end
	if inst.Rules ~= "Knockout" then
		Arena.Build(folder, inst.OriginX)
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
			return isCpu(o) and o.Cpu == true
		end,
		Reset = function(m, slot, keepMeter)
			resetBody(inst, m, slot, keepMeter)
		end,
		Rules = function()
			return inst.Rules
		end,
		Count = function()
			return size(inst)
		end,
		Respawn = function(m, slot)
			respawn(inst, m, slot)
		end,
		Started = function()
			if hooks.Started then
				hooks.Started(inst)
			end
		end,
		MatchOver = function(champ, seconds, forfeit)
			if hooks.MatchOver then
				hooks.MatchOver(inst, champ, seconds, forfeit == true)
			end
		end,
	})
	folder.Parent = root
	instances[inst.Id] = inst
	byIndex[index] = inst
	return inst
end

function MM.RemoveCpu(inst)
	for _, i in ipairs(cpuSlots(inst)) do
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
MM.Close = close -- (a match without players, tools/duel_balance.py; matches with players end through MM.Leave)

local function enter(inst, player, slot, fighter)
	inst.Slots[slot] = player
	playerInst[player] = inst
	player:SetAttribute("MatchId", inst.Id)
	player:SetAttribute("MatchX", inst.OriginX)
	player:SetAttribute("Slot", slot)
	player:SetAttribute("Side", DuelConfig.TeamOf(slot))
	player:SetAttribute("Fighter", fighter)
	local m = Rig.Spawn(player, slot, fighter, inst.OriginX, inst.Id, size(inst))
	m:SetAttribute("Rules", inst.Rules)
	measure(inst, m)
	m:SetAttribute("Side", DuelConfig.TeamOf(slot))
	Combat.Setup(m)
	Security.Mover.Watch(m)
	if hooks.Spawned then
		hooks.Spawned(player, inst, slot, m)
	end
	net:FireClient(player, "Entered", slot)
end

local function notify(inst, text, except)
	for i = 1, size(inst) do
		local o = inst.Slots[i]
		if o and not isCpu(o) and o ~= except then
			net:FireClient(o, "PartyNote", text)
		end
	end
end

local function free(m)
	Sparring.Free(m)
	Combat.Free(m)
	m:Destroy()
end

-- Someone left mid-match. A CPU fighter (labelled CPU) takes over their body as it stands: same fighter, place,
-- health, meter and guard. 2V2: it fights on. 1V1 (away): it only stands there while the match is held or ends
local KEEP = { "Health", "MaxHealth", "Meter", "Guard", "Skin", "Face", "Action", "ActionAt" }
local function state(m)
	local was = {}
	for _, k in ipairs(KEEP) do
		was[k] = m:GetAttribute(k)
	end
	return was, m:FindFirstChild("HumanoidRootPart") and m.HumanoidRootPart.CFrame
end
local function restore(m, was, cf)
	for k, v in pairs(was) do
		m:SetAttribute(k, v)
	end
	if (was.Health or 0) > 0 then
		m:SetAttribute("Action", "") -- (someone down stays down)
	end
	if cf then
		m.HumanoidRootPart.CFrame = cf
		Security.Mover.Trust(m)
	end
end

local function substitute(inst, slot, player)
	local old = player.Character
	local was, cf = state(old)
	local fighter = old:GetAttribute("FighterId")
	inst.Slots[slot] = nil
	if inst.Kind == "party" then
		local owner
		for i = 1, size(inst) do
			local o = inst.Slots[i]
			owner = owner or (o and not isCpu(o) and o) or nil
		end
		inst.Owner = owner -- (the match belongs to whoever is still in it)
	end
	local m = MM.AddCpu(inst, inst.Owner, 0, DuelConfig.Party.CpuLevel, fighter, slot)
	restore(m, was, cf)
	inst.Match:Replace(slot, m)
	return m, fighter
end

-- a held player's time is up, or the opponent will not wait
local function giveUp(inst, slot)
	local h = inst.Held and inst.Held[slot]
	if not h then
		return
	end
	inst.Held[slot] = nil
	if hooks.HoldOver then
		hooks.HoldOver(h.UserId, inst)
	end
	if size(inst) == 2 then
		inst.NoRematch = true
		inst.Match:Forfeit(3 - DuelConfig.TeamOf(slot))
	end
end

-- take a player out of their instance (the instance closes when no player is left in it)
-- hold: seconds they may still come back (a ranked disconnect), nil = gone for good
local MID = { intro = true, fight = true, ko = true }
local function unseat(player, hold)
	local inst = playerInst[player]
	playerInst[player] = nil
	if not inst then
		return
	end
	local slot = slotOf(inst, player)
	local online = inst.Kind == "online"
	if online and size(inst) == 2 then -- the opponent was already gone: the win is theirs, then they may go
		giveUp(inst, slot and 3 - slot)
	end
	local ph = inst.Match:Phase()
	local handOver = slot and (size(inst) > 2 or online) and humans(inst) > 1 and player.Character ~= nil and MID[ph]
	if handOver then
		if hooks.Left and online then
			hooks.Left(inst, player, slot, ph, hold)
		end
		local m, fighter = substitute(inst, slot, player)
		if size(inst) == 2 then
			Sparring.SetMode(m, "stand")
			m:SetAttribute("Away", true)
		end
		if online and hold then
			local till = now() + hold
			inst.Held = inst.Held or {}
			inst.Held[slot] = { UserId = player.UserId, Until = till, Fighter = fighter, Name = player.DisplayName }
			if size(inst) == 2 then
				inst.Match:Pause(till)
			end
			notify(inst, player.DisplayName:upper() .. " LOST CONNECTION", player)
		elseif size(inst) == 2 then
			inst.NoRematch = true
			inst.Match:Forfeit(3 - slot)
		else
			notify(inst, player.DisplayName:upper() .. " LEFT. " .. DuelConfig.Roster[fighter].Name .. " IS NOW A CPU", player)
		end
		slot = nil
	elseif inst.Owner == player then
		MM.RemoveCpu(inst) -- a private match is over when its player leaves
	end
	if slot then
		inst.Slots[slot] = nil
	end
	if online then
		inst.NoRematch = inst.NoRematch or not hold
		inst.Folder:SetAttribute("NoRematch", inst.NoRematch == true or inst.Ranked == true)
	end
	if player.Character then
		Security.Mover.Forget(player.Character)
		player.Character:Destroy()
	end
	player.Character = nil
	if inst.Kind == "party" and not handOver and not inst.Ending then
		-- 1V1, or the results are up: when one leaves, the others go back to their party
		inst.Ending = true
		MM.RemoveCpu(inst)
		for i = 1, size(inst) do
			local o = inst.Slots[i]
			if o and not isCpu(o) then
				MM.Leave(o)
			end
		end
		if hooks.PartyLeft then
			hooks.PartyLeft(inst, player)
		end
	end
	if humans(inst) == 0 then
		close(inst)
	end
end

function MM.Leave(player, hold)
	unseat(player, hold)
	player:SetAttribute("Slot", 0)
	player:SetAttribute("Side", 0)
	player:SetAttribute("MatchId", 0)
	player:SetAttribute("MatchX", 0)
end

-- a player joined this server: back into the ranked match that is being held for them, as they left it
function MM.Return(player)
	for _, inst in pairs(instances) do
		for slot, h in pairs(inst.Held or {}) do
			if h.UserId == player.UserId and now() < h.Until then
				local cpu = inst.Slots[slot].Character
				local was, cf = state(cpu)
				free(cpu)
				inst.Slots[slot] = nil
				inst.Held[slot] = nil
				enter(inst, player, slot, h.Fighter)
				local m = player.Character
				restore(m, was, cf)
				inst.Match:Replace(slot, m)
				if cf then
					place(inst, slot, cf.Position.X, inst.FloorY)
				end
				if size(inst) == 2 then
					inst.Match:Pause(nil)
				end
				notify(inst, player.DisplayName:upper() .. " IS BACK", player)
				if hooks.Returned then
					hooks.Returned(inst, player)
				end
				return inst
			end
		end
	end
	return nil
end

-- in the middle of a match (leaving now would cost something)
-- SKIP: a scene is cut short once every player in the match has asked for it (the versus screen, the entrances,
-- the end of a round, an ultimate's cut-in), and never in its first SkipAfter seconds
function MM.Skip(player)
	local inst = playerInst[player]
	local slot = inst and slotOf(inst, player)
	if not slot then
		return false
	end
	local scene, since = inst.Match:Scene()
	local cine
	for i = 1, size(inst) do
		local m = bodyIn(inst, i)
		local at = m and m:GetAttribute("CineAt") or 0
		if at > 0 and now() - at < DuelConfig.UltCine.Cut then
			cine, scene, since = true, "cine" .. at, now() - at
		end
	end
	if not scene or since < DuelConfig.UltCine.SkipAfter then
		return false
	end
	if inst.SkipScene ~= scene then
		inst.SkipScene, inst.Skips = scene, {}
	end
	inst.Skips[player] = true
	local n = 0
	for i = 1, size(inst) do
		local o = inst.Slots[i]
		if o and not isCpu(o) and inst.Skips[o] then
			n += 1
		end
	end
	inst.Folder:SetAttribute("DuelSkips", n)
	inst.Folder:SetAttribute("DuelSkipOf", humans(inst))
	if n < humans(inst) then
		return false
	end
	inst.Skips = {}
	inst.Folder:SetAttribute("DuelSkips", 0)
	if cine then
		return Combat.SkipCut(inst.Folder)
	end
	inst.Match:SkipScene()
	return true
end

function MM.Mid(player)
	local inst = playerInst[player]
	return inst ~= nil and MID[inst.Match:Phase()] == true and humans(inst) > 1 and inst or nil
end

-- TRAINING ONLY: swap the player's fighter in place (same stage, same partner), then both start fresh
function MM.Swap(player, fighter)
	local inst = playerInst[player]
	local slot = inst and inst.Kind == "training" and slotOf(inst, player)
	if not slot then
		return nil
	end
	if player.Character then
		Security.Mover.Forget(player.Character)
	end
	enter(inst, player, slot, fighter)
	MM.ResetPair(inst)
	return player.Character
end

function MM.Private(player, fighter, kind, mapId, rules)
	MM.Leave(player)
	local inst = create(kind, player, mapId, rules)
	if not inst then
		net:FireClient(player, "Busy")
		return nil
	end
	enter(inst, player, 1, fighter)
	return inst
end

-- a CPU fighter in the instance's free slot: the opponent the player chose, or another fighter at random.
-- level = a difficulty (VS CPU / arcade: full match rules); nil = a TRAINING partner (no rounds)
function MM.AddCpu(inst, owner, mine, level, opponent, atSlot)
	local slot = atSlot or freeSlot(inst)
	if not slot or inst.Slots[slot] then
		return nil
	end
	local n = opponent
	if not (type(n) == "number" and DuelConfig.Roster[n]) then
		local used, pool = { [mine] = true }, {}
		for i = 1, size(inst) do -- nobody already in this match
			local o = inst.Slots[i]
			if o and o.Character then
				used[o.Character:GetAttribute("FighterId") or 0] = true
			end
		end
		for i = 1, #DuelConfig.Roster do
			if not used[i] then
				table.insert(pool, i)
			end
		end
		n = pool[math.random(1, #pool)]
	end
	local m = Rig.SpawnPartner(slot, n, inst.OriginX, inst.Id, size(inst))
	m:SetAttribute("Rules", inst.Rules)
	measure(inst, m)
	m:SetAttribute("Side", DuelConfig.TeamOf(slot))
	Combat.Setup(m)
	inst.Slots[slot] = { Partner = true, Character = m, Owner = owner, Cpu = level ~= nil }
	-- a match CPU is a real opponent that moves, attacks and blocks; a TRAINING partner starts as a still
	-- dummy (DuelConfig.Ai.Modes[1]) until its owner changes it in the pause menu
	Sparring.SetMode(m, level and "fight" or DuelConfig.Ai.Modes[1])
	if level then
		Sparring.SetLevel(m, level)
		m:SetAttribute("Cpu", true)
	end
	return m
end

-- SEVERAL PLAYERS in one instance: slots 1 and 2, or four (left team 1 and 3, right team 2 and 4), each seat
-- { Player, Slot, Fighter } or a CPU fighter { Slot, Fighter }. Everyone leaves what they were doing first
-- opts: { MapId, Rules, Mode (a Modes entry), Level }
function MM.Group(kind, owner, seats, count, opts)
	opts = opts or {}
	for _, seat in ipairs(seats) do
		if seat.Player then
			MM.Leave(seat.Player)
		end
	end
	local inst = create(kind, owner, opts.MapId, opts.Rules)
	if not inst then
		for _, seat in ipairs(seats) do
			if seat.Player then
				net:FireClient(seat.Player, "Busy")
			end
		end
		return nil
	end
	inst.Size = count
	inst.Mode = opts.Mode
	inst.Ranked = opts.Mode ~= nil and opts.Mode.Ranked
	inst.Folder:SetAttribute("Size", inst.Size)
	inst.Folder:SetAttribute("Mode", opts.Mode and opts.Mode.Id or "")
	inst.Folder:SetAttribute("Ranked", inst.Ranked)
	inst.Folder:SetAttribute("NoRematch", inst.Ranked)
	for _, seat in ipairs(seats) do
		if seat.Player then
			enter(inst, seat.Player, seat.Slot, seat.Fighter)
		end
	end
	for _, seat in ipairs(seats) do
		if not seat.Player then
			MM.AddCpu(inst, owner, 0, opts.Level or DuelConfig.Party.CpuLevel, seat.Fighter, seat.Slot)
		end
	end
	return inst
end

function MM.Party(host, seats, mode, mapId, rules)
	return MM.Group("party", host, seats, mode == "2v2" and 4 or 2, { MapId = mapId, Rules = rules })
end

function MM.Room()
	return MM.Count() < M.Max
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
	for i = 1, size(inst) do
		local m = bodyIn(inst, i)
		if m then
			resetBody(inst, m, i)
		end
	end
end

-- ===== Combat asks about one body at a time =====
-- the other team's bodies (1v1: the one opponent), nearest first, standing ones before knocked-out ones
local function foes(model)
	local inst = MM.OfModel(model)
	if not inst then
		return {}
	end
	local mine = DuelConfig.TeamOf(model:GetAttribute("Slot"))
	local r = model:FindFirstChild("HumanoidRootPart")
	local x = r and r.Position.X or 0
	local out = {}
	for i = 1, size(inst) do
		local m = bodyIn(inst, i)
		if m and m ~= model and DuelConfig.TeamOf(i) ~= mine then
			table.insert(out, m)
		end
	end
	local function key(m)
		local mr = m:FindFirstChild("HumanoidRootPart")
		local down = (m:GetAttribute("Health") or 1) <= 0 and 1000 or 0
		return down + (mr and math.abs(mr.Position.X - x) or 999)
	end
	table.sort(out, function(a, b)
		return key(a) < key(b)
	end)
	return out
end
MM.Foes = foes

MM.Combat = {
	Opponent = function(model)
		return foes(model)[1]
	end,
	Opponents = foes,
	TeamStanding = function(model) -- a teammate of this body still has health (2V2)
		local inst = MM.OfModel(model)
		if not inst or size(inst) <= 2 then
			return false
		end
		local team = DuelConfig.TeamOf(model:GetAttribute("Slot"))
		for i = 1, size(inst) do
			local m = bodyIn(inst, i)
			if m and m ~= model and DuelConfig.TeamOf(i) == team and (m:GetAttribute("Health") or 0) > 0 then
				return true
			end
		end
		return false
	end,
	-- an ability moved this body in an instant (AbilityServer: a blink): x, and the height of its feet
	Place = function(model, x, feet)
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		root.CFrame = CFrame.new(x, feet + DuelConfig.RootHeight(), 0)
		root.AssemblyLinearVelocity = Vector3.zero
		Security.Mover.Trust(model, 0.5) -- (their machine still sends the old spot until it hears)
		local inst = MM.OfModel(model)
		for i = 1, inst and size(inst) or 0 do
			if inst.Slots[i] and not isCpu(inst.Slots[i]) and inst.Slots[i].Character == model then
				place(inst, i, x, feet)
			end
		end
	end,
	-- every body in this one's match (the ultimate scene: everyone else stands still)
	Everyone = function(model)
		local inst, out = MM.OfModel(model), {}
		for i = 1, inst and size(inst) or 0 do
			table.insert(out, bodyIn(inst, i))
		end
		return out
	end,
	HoldClock = function(model, seconds)
		local inst = MM.OfModel(model)
		if inst then
			inst.Match:HoldClock(seconds)
		end
	end,
	PlayerOf = function(model)
		local inst = MM.OfModel(model)
		if not inst then
			return nil
		end
		for i = 1, size(inst) do
			local o = inst.Slots[i]
			if o and not isCpu(o) and o.Character == model then
				return o
			end
		end
		return nil
	end,
	Training = function(model)
		local inst = MM.OfModel(model)
		return inst ~= nil and isTraining(inst)
	end,
	Stage = function(model) -- the Knockout stage this body fights on (nil: a Duel)
		local inst = MM.OfModel(model)
		return inst and inst.Stage or nil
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
			for i = 1, size(inst) do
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
	for slot = 1, size(inst) do
		local m = bodyIn(inst, slot)
		local r = m and m:FindFirstChild("HumanoidRootPart")
		if r and inst.Stage then
			-- KNOCKOUT: no walls; past a blast line is a lost life (the match decides), then a respawn
			local pos = r.Position
			local lx = pos.X - inst.OriginX
			if math.abs(pos.Z) > 0.5 then
				r.CFrame = CFrame.new(pos.X, pos.Y, 0)
				Security.Mover.Trust(m)
			end
			if Knockout.Out(inst.Stage, lx, pos.Y - DuelConfig.RootHeight()) then
				if not inst.Match:RingOut(m, slot) then
					respawn(inst, m, slot)
				end
			end
		elseif r then
			local pos = r.Position
			local lx = pos.X - inst.OriginX
			if pos.Y < A.KillY then
				r.CFrame = CFrame.new(inst.OriginX + DuelConfig.MarkOf(slot, size(inst)), inst.FloorY + DuelConfig.RootHeight(), 0)
				r.AssemblyLinearVelocity = Vector3.zero
				Security.Mover.Trust(m)
			elseif math.abs(pos.Z) > 0.5 or math.abs(lx) > inst.HalfWidth + 0.5 then
				r.CFrame = CFrame.new(inst.OriginX + math.clamp(lx, -inst.HalfWidth, inst.HalfWidth), pos.Y, 0)
				Security.Mover.Trust(m)
			end
			-- nobody floats out of reach: off the floor for longer than anything in the game lasts, it is set down
			local S = DuelConfig.Security
			inst.Air = inst.Air or {}
			if pos.Y - DuelConfig.RootHeight() - inst.FloorY < S.AirHeight then
				inst.Air[slot] = nil
			else
				inst.Air[slot] = inst.Air[slot] or now()
				if now() - inst.Air[slot] > S.MaxAir then
					inst.Air[slot] = nil
					r.CFrame = CFrame.new(pos.X, inst.FloorY + DuelConfig.RootHeight(), 0)
					r.AssemblyLinearVelocity = Vector3.zero
					Security.Mover.Trust(m)
				end
			end
		end
	end
end

-- KNOCKOUT each step: lanterns sink and go out; the CPU's own platform copies are solid only under its feet
local function stepKnockout(inst, dt)
	local K = DuelConfig.Knockout
	for slot, l in pairs(inst.Lanterns or {}) do
		if now() >= l.Until or not l.Part.Parent then
			l.Part:Destroy()
			inst.Lanterns[slot] = nil
		else
			l.Part.CFrame = l.Part.CFrame - Vector3.new(0, K.Respawn.Sink * (dt or 1 / 60), 0)
		end
	end
	local ci = cpuSlot(inst)
	local m = ci and inst.Slots[ci].Character
	local r = m and m:FindFirstChild("HumanoidRootPart")
	local arena = inst.Folder:FindFirstChild("DuelArena")
	if r and arena then
		local foot = r.Position.Y - DuelConfig.RootHeight()
		local dropping = (m:GetAttribute("DropUntil") or 0) > now()
		for _, p in ipairs(arena:GetChildren()) do
			if p.Name == "CpuPlatform" then
				local solid = not dropping and foot >= (p:GetAttribute("Top") or 0) - 0.15
				if p.CanCollide ~= solid then
					p.CanCollide = solid
				end
			end
		end
	end
end

-- the CPU fighter's turn (or standing still while nobody may act)
local function stepCpu(inst, dt)
	for _, ci in ipairs(cpuSlots(inst)) do
		local m = inst.Slots[ci].Character
		local target = inst.Size == 2 and bodyIn(inst, 3 - ci) or foes(m)[1]
		if inst.Match:CanAct() and (m:GetAttribute("Health") or 1) > 0 then
			Sparring.Step(m, target, dt)
		else
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:Move(Vector3.zero, false)
			end
		end
	end
end

-- ranked players who lost connection: their time runs out
local function stepHeld(inst)
	for slot, h in pairs(table.clone(inst.Held or {})) do
		if now() >= h.Until then
			notify(inst, h.Name:upper() .. " DID NOT COME BACK")
			giveUp(inst, slot)
		end
	end
end

-- one instance's frame; the rounds first, and each part apart, so a failing CPU or stage never stops the rounds
local function stepInstance(inst, dt)
	local id = tostring(inst.Id)
	Report.Run("match " .. id .. " rounds", inst.Match.Step, inst.Match)
	if inst.Stage then
		Report.Run("match " .. id .. " knockout stage", stepKnockout, inst, dt)
	end
	Report.Run("match " .. id .. " cpu", stepCpu, inst, dt)
	Report.Run("match " .. id .. " bounds", keepHonest, inst)
	if inst.Held then
		Report.Run("match " .. id .. " held players", stepHeld, inst)
	end
end

function MM.Step(dt)
	-- every instance on its own: one broken match never stops the others
	for _, inst in pairs(instances) do
		stepInstance(inst, dt)
	end
	Report.Run("movement check", Security.Mover.Step, dt)
end

function MM.Init(remote, h)
	net, hooks = remote, h or {}
	root = workspace:FindFirstChild("DuelMatches") or Instance.new("Folder")
	root.Name = "DuelMatches"
	root.Parent = workspace
end

return MM
