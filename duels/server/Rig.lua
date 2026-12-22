--[[
	RIG  (ServerScriptService.Duels.Rig)
	Every fighter gets the same invisible body, whatever their Roblox avatar: one root part and a Humanoid,
	so jump height, speed and foot position are identical for everyone. The client draws the pixel sprite.

	Rig.Spawn(player, slot, fighter, ox, id, size) -> model   (slot 1 stands left facing right, slot 2 right facing left;
	fighter = DuelConfig.Roster index, which drawing the clients show; ox = the match instance's origin X,
	kept on the body as attribute OriginX; id = its MatchId attribute)
	Rig.SpawnPartner(slot, fighter, ox, id, size) -> model    the server-run CPU fighter
	Rig.Reset(model, slot, x, y)                    back on its mark (or on world x, feet at y)
]]
local RS = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Rig = {}
local GROUP = "Fighters"
local CPU = "DuelCpu" -- the server-run fighter (passes through fighters like they pass through each other)

function Rig.Init()
	-- fighters pass through each other (spacing is handled by combat, not by bodies shoving)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
	-- KNOCKOUT platforms: players stand on DuelPlat (switched on their own machines), the server-run CPU on
	-- its own copies (DuelCpuPlat, switched by the server), so neither one's switching moves the other
	pcall(function()
		for _, g in ipairs({ CPU, "DuelPlat", "DuelCpuPlat" }) do
			PhysicsService:RegisterCollisionGroup(g)
		end
		PhysicsService:CollisionGroupSetCollidable(CPU, CPU, false)
		PhysicsService:CollisionGroupSetCollidable(CPU, GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(CPU, "DuelPlat", false)
		PhysicsService:CollisionGroupSetCollidable(GROUP, "DuelCpuPlat", false)
		PhysicsService:CollisionGroupSetCollidable("DuelPlat", "DuelCpuPlat", false)
	end)
end

local function build(name, slot, fighter, ox, id, size)
	local M = DuelConfig.Move
	ox = ox or 0
	local mark = DuelConfig.MarkOf(slot, size)
	local x = ox + mark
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
	model:SetAttribute("Face", DuelConfig.TeamOf(slot) == 2 and -1 or 1)
	model:SetAttribute("OriginX", ox)
	model:SetAttribute("Mark", mark) -- where it starts each round, from the stage's middle
	model:SetAttribute("MatchId", id or 0)
	return model, root
end

function Rig.Spawn(player, slot, fighter, ox, id, size)
	if player.Character then
		player.Character:Destroy()
	end
	local model, root = build(player.Name, slot, fighter, ox, id, size)
	model:SetAttribute("UserId", player.UserId)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player) -- the owner simulates its own movement: no input lag
	end)
	return model
end

-- the TRAINING partner: the same body, run by the server
function Rig.SpawnPartner(slot, fighter, ox, id, size)
	local model, root = build("Sparring Partner", slot, fighter, ox, id, size)
	-- (its own group only if the server registered it; otherwise it stays with the fighters)
	local okGroup, registered = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(CPU)
	end)
	if okGroup and registered then
		root.CollisionGroup = CPU
	end
	model:SetAttribute("UserId", 0)
	model:SetAttribute("Partner", true)
	model.Parent = workspace
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model
end

-- back on the starting mark, standing still
function Rig.Reset(model, slot, x, y)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		x = x or (model:GetAttribute("OriginX") or 0) + (model:GetAttribute("Mark") or DuelConfig.MarkOf(slot))
		y = y or model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
		root.CFrame = CFrame.new(x, y + DuelConfig.RootHeight(), 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	model:SetAttribute("Face", DuelConfig.TeamOf(slot) == 2 and -1 or 1)
end

return Rig
