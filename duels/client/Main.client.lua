--[[
	ANIME DUELS: client  (StarterPlayerScripts.Duels.Main)
	The fixed duel camera, the animated arena, the menus (home, controls, character select), pixel sprites
	for every fighter and responsive movement for your own fighter once you have picked one:
	  A / D or arrows  move        Space  jump (hold for a full jump, tap for a short hop)
	Your body is simulated on your machine (no input lag); the server keeps it on the 2D plane and in bounds.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Input = require(script.Parent:WaitForChild("Input"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local FighterView = require(script.Parent:WaitForChild("FighterView"))
local Menu = require(script.Parent:WaitForChild("Menu"))

local player = Players.LocalPlayer
local M = DuelConfig.Move

-- Roblox's own walk controls would also move the body (and in 3D); the duel reads its own keys instead
task.spawn(function()
	local ok, controls = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)):GetControls()
	end)
	if ok and controls then
		controls:Disable()
	end
end)
for _, t in ipairs({ Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health }) do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(t, false)
	end)
end

Input.Init()
ArenaView.Build()
Menu.Init(RS.Duels:WaitForChild("Net"))
local cam = workspace.CurrentCamera
if cam then
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		ArenaView.Build()
	end)
end

-- sprites for every fighter in the arena (ours and the opponent's)
local views = {}
local function track(model)
	if model:IsA("Model") and model:GetAttribute("Fighter") and not views[model] then
		views[model] = FighterView.new(model)
	end
end
workspace.ChildAdded:Connect(function(c)
	task.defer(track, c)
end)
workspace.ChildRemoved:Connect(function(c)
	if views[c] then
		views[c]:Destroy()
		views[c] = nil
	end
end)
for _, c in ipairs(workspace:GetChildren()) do
	track(c)
end

local function opponentOf(model)
	for m, v in pairs(views) do
		if m ~= model and v.Root.Parent then
			return v.Root.Position.X
		end
	end
	return nil
end

-- our own movement
local lastGrounded = -math.huge
local rising = false -- true from take-off until we let go of Space or start falling
local function control(now)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	hum:Move(Vector3.new(Input.Move(), 0, 0), false)
	local vel = root.AssemblyLinearVelocity
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		lastGrounded = now
	end
	-- a press up to JumpBuffer before landing still counts; so does one just after walking off an edge
	local coyote = not grounded and now - lastGrounded <= M.CoyoteTime and vel.Y <= 0
	if (grounded or coyote) and Input.TakeJump(M.JumpBuffer) then
		if grounded then
			hum.Jump = true
		else
			root.AssemblyLinearVelocity = Vector3.new(vel.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			lastGrounded = -math.huge
		end
		rising = true
	end
	-- let go early for a short hop
	if rising and not Input.JumpHeld() and vel.Y > 0 then
		root.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y * M.JumpCut, 0)
		rising = false
	elseif vel.Y <= 0 and not grounded then
		rising = false
	end
	-- stay on the fighting plane, upright
	local p = root.Position
	if math.abs(p.Z) > 0.001 or root.CFrame.LookVector.Z > -0.999 then
		root.CFrame = CFrame.new(p.X, p.Y, 0)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

RunService:BindToRenderStep("DuelControl", Enum.RenderPriority.Input.Value + 1, function()
	control(os.clock())
end)
RunService:BindToRenderStep("DuelView", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	CameraRig.Apply(Menu.CameraOffset(now)) -- menus pan the camera slowly: the arena layers slide in parallax
	for model, v in pairs(views) do
		v:Update(now, opponentOf(model))
	end
end)
