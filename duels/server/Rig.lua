--[[
	RIG  (ServerScriptService.Duels.Rig)
	Every fighter gets the same invisible body, whatever their Roblox avatar: one root part and a Humanoid,
	so jump height, speed and foot position are identical for everyone. The client draws the pixel sprite.

	Rig.Spawn(player, slot, fighter) -> model   (slot 1 stands left facing right, slot 2 right facing left;
	fighter = DuelConfig.Roster index, which drawing the clients show)
	Rig.SpawnPartner(slot, fighter) -> model    the server-run TRAINING partner
	Rig.Reset(model, slot)                      back on its mark
]]
local RS = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Rig = {}
local GROUP = "Fighters"

function Rig.Init()
	-- fighters pass through each other (spacing is handled by combat, not by bodies shoving)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
end

local function build(name, slot, fighter)
	local M = DuelConfig.Move
	local x = DuelConfig.Arena.Spawns[slot] or 0
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = M.RootSize
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.CollisionGroup = GROUP
	root.CFrame = CFrame.new(x, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
	root.Parent = model
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15 -- R15 rules: the root floats HipHeight above the floor, no legs needed
	hum.HipHeight = M.HipHeight
	hum.WalkSpeed = M.WalkSpeed
	hum.UseJumpPower = true
	hum.JumpPower = DuelConfig.JumpPower()
	hum.AutoRotate = false
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = model
	for _, st in ipairs({ "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated", "Flying" }) do
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType[st], false)
		end)
	end
	model.PrimaryPart = root
	model:SetAttribute("Fighter", true)
	model:SetAttribute("Slot", slot)
	model:SetAttribute("FighterId", fighter or 1)
	model:SetAttribute("Face", slot == 2 and -1 or 1)
	return model, root
end

function Rig.Spawn(player, slot, fighter)
	if player.Character then
		player.Character:Destroy()
	end
	local model, root = build(player.Name, slot, fighter)
	model:SetAttribute("UserId", player.UserId)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player) -- the owner simulates its own movement: no input lag
	end)
	return model
end

-- the TRAINING partner: the same body, run by the server
function Rig.SpawnPartner(slot, fighter)
	local model, root = build("Sparring Partner", slot, fighter)
	model:SetAttribute("UserId", 0)
	model:SetAttribute("Partner", true)
	model.Parent = workspace
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model
end

-- back on the starting mark, standing still
function Rig.Reset(model, slot)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(DuelConfig.Arena.Spawns[slot] or 0, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	model:SetAttribute("Face", slot == 2 and -1 or 1)
end

return Rig
