--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Phase A: builds the stage, gives up to two players a fighter body (slot 1 left, slot 2 right) and keeps
	every body on the 2D plane and inside the arena. Players past the first two wait and watch.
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

local slots = {} -- [1] = player, [2] = player

local function freeSlot()
	for i = 1, 2 do
		if not slots[i] then
			return i
		end
	end
	return nil
end

local function join(player)
	local slot = freeSlot()
	player:SetAttribute("Slot", slot or 0)
	if slot then
		slots[slot] = player
		Rig.Spawn(player, slot)
	end
end

local function leave(player)
	for i = 1, 2 do
		if slots[i] == player then
			slots[i] = nil
			-- a waiting player takes the free place
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player and (p:GetAttribute("Slot") or 0) == 0 then
					join(p)
					break
				end
			end
		end
	end
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, p in ipairs(Players:GetPlayers()) do
	join(p)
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
