--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Builds the stage and keeps every body on the 2D plane and inside the arena.
	Players arrive on the home screen with no body. Picking a fighter (Net "Pick", n) puts them in a free slot
	(slot 1 left, slot 2 right) as that fighter; with both slots taken they queue and step in when one frees.
	Net "Leave" takes them back out (home menu). Server -> client: "Queued" (waiting), "Entered" (slot).
	Net "Train", n: like Pick, and a CPU sparring partner takes the other slot if it is free (a real player
	who picks later takes the partner's place).
	Combat: Net "Attack" face, "Heavy" face, "Special" slot face, "Ultimate" face, "Block" on, "Dodge" dir ->
	Combat checks and resolves them. Training owner only: "PartnerMode" mode, "PartnerLevel" level, "Reset".
	Matches (Match): "VsCpu" n level (you vs a CPU of that level, full rounds), "Rematch" (results screen).
	TRAINING: "Train" n [opponent] [level] (practice against the fighter you chose, no rounds).
	ARCADE: "Arcade" n (a ladder of CPU opponents, harder each stage), "ArcadeNext" (next / continue).
	Shop (Profile): "Buy" itemId, "Equip" itemId | kind, "TutorialDone" (coins once). Match results pay coins.
	Settings: "SaveSettings" t (keybinds, volumes; Settings module saves them, sends "Settings" on join).
	A KO keeps the loser down for KoTime, then both are healed and put back on their marks (rounds: phase D).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Match = require(script.Parent:WaitForChild("Match"))
local Profile = require(script.Parent:WaitForChild("Profile"))

Players.CharacterAutoLoads = false
workspace.Gravity = DuelConfig.Move.Gravity
-- a fresh Baseplate place ships with these; the duel has its own stage
for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
	local p = workspace:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		p:Destroy()
	end
end
Arena.Build()
Rig.Init()

-- one RemoteEvent for the whole duel, first argument = message name
local Net = Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = RS.Duels

Settings.Init(Net)
Profile.Init(Net)

local slots = {} -- [1] = player, [2] = player, or a partner record { Partner = true, Character = model, Owner = player }
local queue = {} -- players waiting for a slot, in order: { player = p, fighter = n }
local lastPick = {}

local function freeSlot()
	for i = 1, 2 do
		if not slots[i] then
			return i
		end
	end
	return nil
end

local function slotOf(player)
	for i = 1, 2 do
		if slots[i] == player then
			return i
		end
	end
	return nil
end

local function unqueue(player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end

local function enter(player, slot, fighter)
	slots[slot] = player
	player:SetAttribute("Slot", slot)
	player:SetAttribute("Fighter", fighter)
	local m = Rig.Spawn(player, slot, fighter)
	Combat.Setup(m)
	-- the player's cosmetics ride on the body, for the versus and results screens
	m:SetAttribute("Banner", player:GetAttribute("Banner") or "")
	m:SetAttribute("Title", player:GetAttribute("Title") or "")
	Net:FireClient(player, "Entered", slot)
end

local function partnerSlot()
	for i = 1, 2 do
		if slots[i] and slots[i].Partner then
			return i
		end
	end
	return nil
end

local function removePartner()
	local i = partnerSlot()
	if i then
		local m = slots[i].Character
		Sparring.Free(m)
		Combat.Free(m)
		m:Destroy()
		slots[i] = nil
	end
end

local function addPartner(owner, mine, cpuLevel, opponent)
	local slot = freeSlot()
	if not slot then
		return
	end
	-- the opponent the player chose, or a different fighter from yours at random
	local n = opponent
	if not (type(n) == "number" and DuelConfig.Roster[n]) then
		n = math.random(1, #DuelConfig.Roster - 1)
		if n >= mine then
			n += 1
		end
	end
	local m = Rig.SpawnPartner(slot, n)
	Combat.Setup(m)
	-- VS CPU: a real opponent with a difficulty and the match rules; otherwise a TRAINING partner
	slots[slot] = { Partner = true, Character = m, Owner = owner, Cpu = cpuLevel ~= nil }
	Sparring.SetMode(m, "fight") -- a real opponent that moves, attacks and blocks
	if cpuLevel then
		Sparring.SetLevel(m, cpuLevel)
		m:SetAttribute("Cpu", true)
	end
end

local function fillFromQueue()
	while #queue > 0 and freeSlot() do
		local q = table.remove(queue, 1)
		if q.player.Parent then
			enter(q.player, freeSlot(), q.fighter)
		end
	end
end

local arcade = {} -- player -> { Fighter, Ladder = { fighter ids }, Stage }

local function setArcade(player, stage, total, result)
	player:SetAttribute("ArcadeStage", stage)
	player:SetAttribute("ArcadeStages", total)
	player:SetAttribute("ArcadeResult", result)
end

local function leave(player)
	if arcade[player] then
		arcade[player] = nil
		setArcade(player, 0, 0, "")
	end
	unqueue(player)
	local slot = slotOf(player)
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player then
		removePartner() -- training is over when its player leaves
	end
	if slot then
		slots[slot] = nil
		if player.Character then
			player.Character:Destroy()
		end
		player.Character = nil
	end
	player:SetAttribute("Slot", 0)
	fillFromQueue()
end

local function bodyIn(slot)
	local o = slots[slot]
	local m = o and o.Character
	return m and m.Parent and m or nil
end

local Handlers = {}

function Handlers.Pick(player, n)
	if type(n) ~= "number" or n ~= math.floor(n) or not DuelConfig.Roster[n] then
		return
	end
	local now = os.clock()
	if now - (lastPick[player] or -math.huge) < DuelConfig.PickCooldown then
		return
	end
	lastPick[player] = now
	local own = partnerSlot()
	if own and slots[own].Owner == player then
		removePartner() -- training / VS CPU ends when you go online
	end
	local slot = slotOf(player)
	if slot then -- already in: swap fighter in place
		enter(player, slot, n)
		return
	end
	unqueue(player)
	slot = freeSlot()
	if not slot and partnerSlot() then
		removePartner() -- a real opponent beats a sparring partner
		slot = freeSlot()
	end
	if slot then
		enter(player, slot, n)
	else
		table.insert(queue, { player = player, fighter = n })
		player:SetAttribute("Fighter", n)
		Net:FireClient(player, "Queued", #queue)
	end
end

function Handlers.Leave(player)
	leave(player)
end

local function fighterArg(n)
	return type(n) == "number" and n == math.floor(n) and DuelConfig.Roster[n] ~= nil
end

-- a mode switch inside the pick cooldown is ignored whole (never leaves you outside the arena)
local function pickReady(player)
	return os.clock() - (lastPick[player] or -math.huge) >= DuelConfig.PickCooldown
end

-- TRAINING (practice): you against the opponent you chose, who fights back at the chosen level; no rounds
function Handlers.Train(player, n, opponent, level)
	if not fighterArg(n) or not pickReady(player) then
		return
	end
	leave(player) -- a fresh practice: your old opponent goes
	Handlers.Pick(player, n)
	if slotOf(player) and not partnerSlot() then
		addPartner(player, n, nil, fighterArg(opponent) and opponent or nil)
		local pi = partnerSlot()
		if pi and type(level) == "string" and DuelConfig.Ai.Levels[level] then
			Sparring.SetLevel(slots[pi].Character, level)
		end
	end
end

-- VS CPU: you against a CPU fighter (yours to choose) of the chosen level, with the full match rules
function Handlers.VsCpu(player, n, level, opponent)
	if not fighterArg(n) or not pickReady(player) then
		return
	end
	if type(level) ~= "string" or not DuelConfig.Ai.Levels[level] then
		level = DuelConfig.Ai.Default
	end
	leave(player)
	Handlers.Pick(player, n)
	if slotOf(player) and not partnerSlot() then
		addPartner(player, n, level, fighterArg(opponent) and opponent or nil)
	end
end

-- ARCADE: the next opponent on the ladder steps in (a new pairing = a new match)
local function arcadeStage(player)
	local a = arcade[player]
	if not (a and slotOf(player)) then
		return
	end
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player then
		removePartner()
	end
	local levels = DuelConfig.Arcade.Levels
	addPartner(player, a.Fighter, levels[math.min(a.Stage, #levels)], a.Ladder[a.Stage])
	setArcade(player, a.Stage, #a.Ladder, "")
end

function Handlers.Arcade(player, n)
	if not fighterArg(n) or not pickReady(player) then
		return
	end
	leave(player)
	Handlers.Pick(player, n)
	if not slotOf(player) or partnerSlot() then
		return -- the arena is taken by another player
	end
	local pool = {}
	for i = 1, #DuelConfig.Roster do
		if i ~= n then
			table.insert(pool, i)
		end
	end
	local ladder = {}
	for _ = 1, math.min(DuelConfig.Arcade.Stages, #pool) do
		table.insert(ladder, table.remove(pool, math.random(1, #pool)))
	end
	arcade[player] = { Fighter = n, Ladder = ladder, Stage = 1 }
	arcadeStage(player)
end

-- after an arcade match: NEXT FIGHT (won) or CONTINUE (lost: the same stage again)
function Handlers.ArcadeNext(player)
	local a = arcade[player]
	local res = player:GetAttribute("ArcadeResult")
	if not a or Match.Phase() ~= "over" then
		return
	end
	if res == "won" then
		a.Stage += 1
		arcadeStage(player)
	elseif res == "lost" then
		arcadeStage(player)
	end
end

-- TUTORIAL: training with a dummy that starts out standing still (the tutorial changes its mode per lesson)
function Handlers.Tutorial(player, n)
	if type(n) ~= "number" or n ~= math.floor(n) or not DuelConfig.Roster[n] then
		return
	end
	leave(player)
	Handlers.Train(player, n)
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player then
		Sparring.SetMode(slots[pi].Character, "stand")
		Sparring.SetLevel(slots[pi].Character, "Easy")
	end
end

-- SHOP
function Handlers.Buy(player, id)
	if type(id) == "string" and #id <= 40 then
		Profile.Buy(player, id)
	end
end

function Handlers.Equip(player, id)
	if type(id) == "string" and #id <= 40 then
		Profile.Equip(player, id)
	end
end

function Handlers.GetProfile(player)
	Profile.Send(player)
end

-- the tutorial's last lesson is done (pays once per profile)
function Handlers.TutorialDone(player)
	Profile.Reward(player, "Tutorial")
end

function Handlers.Rematch(player)
	local slot = slotOf(player)
	if slot then
		Match.Rematch(slot)
	end
end

local function myBody(player)
	if not slotOf(player) then
		return nil
	end
	return player.Character
end

function Handlers.Attack(player, face)
	local m = myBody(player)
	if m then
		Combat.Attack(m, face)
	end
end

function Handlers.Heavy(player, face)
	local m = myBody(player)
	if m then
		Combat.Heavy(m, face)
	end
end

function Handlers.Special(player, slot, face)
	local m = myBody(player)
	if m then
		Combat.Special(m, slot, face)
	end
end

function Handlers.Ultimate(player, face)
	local m = myBody(player)
	if m then
		Combat.Ultimate(m, face)
	end
end

-- TRAINING only: what the CPU partner does ("fight" | "stand" | "block" | "jump"), its difficulty, and a reset
function Handlers.PartnerMode(player, mode)
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player then
		Sparring.SetMode(slots[pi].Character, mode)
	end
end

function Handlers.PartnerLevel(player, level)
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player and type(level) == "string" then
		Sparring.SetLevel(slots[pi].Character, level)
	end
end

function Handlers.SaveSettings(player, t)
	Settings.Save(player, t)
end

function Handlers.Reset(player)
	local pi = partnerSlot()
	local mine = slotOf(player)
	if not (pi and slots[pi].Owner == player and mine) then
		return
	end
	for _, i in ipairs({ mine, pi }) do
		local m = bodyIn(i)
		if m then
			Combat.Setup(m)
			Rig.Reset(m, i)
		end
	end
	Net:FireClient(player, "Place", DuelConfig.Arena.Spawns[mine])
end

function Handlers.Block(player, on)
	local m = myBody(player)
	if m then
		Combat.Block(m, on)
	end
end

function Handlers.Dodge(player, dir)
	local m = myBody(player)
	if m then
		Combat.Dodge(m, dir)
	end
end

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h then
		h(player, ...)
	end
end)

Match.Init({
	Body = bodyIn,
	Training = function()
		local pi = partnerSlot()
		return pi ~= nil and not slots[pi].Cpu
	end,
	IsCpu = function(slot)
		local o = slots[slot]
		return o ~= nil and o.Partner == true and o.Cpu == true
	end,
	MatchOver = function(champ)
		for slot = 1, 2 do
			local o = slots[slot]
			if o and not o.Partner then
				local other = slots[3 - slot]
				local cpu = other and other.Partner and other.Cpu and other.Character:GetAttribute("CpuLevel") or nil
				Profile.Reward(o, slot == champ and "Win" or "Loss", cpu)
				local a = arcade[o]
				if a then
					local won = slot == champ
					if won and a.Stage >= #a.Ladder then
						setArcade(o, a.Stage, #a.Ladder, "clear")
						Profile.Reward(o, "Arcade")
					else
						setArcade(o, a.Stage, #a.Ladder, won and "won" or "lost")
					end
				end
			end
		end
	end,
	Reset = function(m, slot, keepMeter)
		Combat.Setup(m, keepMeter)
		Rig.Reset(m, slot)
		local o = slots[slot]
		if o and not o.Partner then
			Net:FireClient(o, "Place", DuelConfig.Arena.Spawns[slot]) -- the player's machine owns its body
		end
	end,
})

Combat.Init(Net, {
	Opponent = function(model)
		for i = 1, 2 do
			local m = bodyIn(i)
			if m and m ~= model then
				return m
			end
		end
		return nil
	end,
	PlayerOf = function(model)
		for i = 1, 2 do
			local o = slots[i]
			if o and not o.Partner and o.Character == model then
				return o
			end
		end
		return nil
	end,
	Training = function()
		local pi = partnerSlot()
		return pi ~= nil and not slots[pi].Cpu
	end,
	CanAct = Match.CanAct,
	Ko = function(loser, winner)
		if Match.OnKo(loser, winner) then
			return -- a match round: the match controller takes it from here
		end
		task.delay(DuelConfig.Combat.KoTime, function()
			for i = 1, 2 do
				local m = bodyIn(i)
				if m and (m == loser or m == winner) then
					Combat.Setup(m)
					Rig.Reset(m, i)
					local o = slots[i]
					if o and not o.Partner then
						Net:FireClient(o, "Place", DuelConfig.Arena.Spawns[i])
					end
				end
			end
		end)
	end,
})

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Slot", 0)
	task.spawn(Settings.Load, player)
	task.spawn(Profile.Load, player)
end)
Players.PlayerRemoving:Connect(function(player)
	leave(player)
	Settings.Leave(player)
	Profile.Leave(player)
	lastPick[player] = nil
end)
for _, p in ipairs(Players:GetPlayers()) do
	p:SetAttribute("Slot", 0)
	task.spawn(Settings.Load, p)
	task.spawn(Profile.Load, p)
end
-- cosmetics changed in the shop: the body in the arena shows them too
Profile.OnChanged = function(player)
	local m = slotOf(player) and player.Character
	if m then
		m:SetAttribute("Banner", player:GetAttribute("Banner") or "")
		m:SetAttribute("Title", player:GetAttribute("Title") or "")
	end
end

-- keep bodies honest: on the plane, inside the walls, never lost below the stage
local A = DuelConfig.Arena
RunService.Heartbeat:Connect(function(dt)
	Combat.Step(dt)
	Match.Step()
	local pi = partnerSlot()
	if pi then
		local m = slots[pi].Character
		if Match.CanAct() then
			Sparring.Step(m, bodyIn(3 - pi), dt)
		else
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:Move(Vector3.zero, false)
			end
		end
	end
	for slot = 1, 2 do
		local p = slots[slot]
		local char = p and p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local pos = root.Position
			if pos.Y < A.KillY then
				root.CFrame = CFrame.new(A.Spawns[slot], A.FloorY + DuelConfig.RootHeight(), 0)
				root.AssemblyLinearVelocity = Vector3.zero
			elseif math.abs(pos.Z) > 0.5 or math.abs(pos.X) > A.HalfWidth + 0.5 then
				root.CFrame = CFrame.new(math.clamp(pos.X, -A.HalfWidth, A.HalfWidth), pos.Y, 0)
			end
		end
	end
end)
