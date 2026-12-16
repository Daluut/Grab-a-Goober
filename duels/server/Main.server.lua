--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Builds the stage and keeps every body on the 2D plane and inside the arena.
	Players arrive on the home screen with no body. Picking a fighter (Net "Pick", n) puts them in a free slot
	(slot 1 left, slot 2 right) as that fighter; with both slots taken they queue and step in when one frees.
	Net "Leave" takes them back out (home menu). Server -> client: "Queued" (waiting), "Entered" (slot).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))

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

local slots = {} -- [1] = player, [2] = player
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
	Rig.Spawn(player, slot, fighter)
	Net:FireClient(player, "Entered", slot)
end

local function fillFromQueue()
	while #queue > 0 and freeSlot() do
		local q = table.remove(queue, 1)
		if q.player.Parent then
			enter(q.player, freeSlot(), q.fighter)
		end
	end
end

local function leave(player)
	unqueue(player)
	local slot = slotOf(player)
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
	local slot = slotOf(player)
	if slot then -- already in: swap fighter in place
		enter(player, slot, n)
		return
	end
	unqueue(player)
	slot = freeSlot()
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

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h then
		h(player, ...)
	end
end)

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Slot", 0)
end)
Players.PlayerRemoving:Connect(function(player)
	leave(player)
	lastPick[player] = nil
end)
for _, p in ipairs(Players:GetPlayers()) do
	p:SetAttribute("Slot", 0)
end

-- keep bodies honest: on the plane, inside the walls, never lost below the stage
local A = DuelConfig.Arena
RunService.Heartbeat:Connect(function()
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
