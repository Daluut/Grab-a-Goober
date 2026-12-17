--[[
	ANIME DUELS: client  (StarterPlayerScripts.Duels.Main)
	The fixed duel camera, the animated arena, the menus (home, controls, character select), pixel sprites
	for every fighter and responsive movement for your own fighter once you have picked one:
	  A / D or arrows  move        Space  jump (hold for a full jump, tap for a short hop)
	  J / Z / click  attack    K / C (hold)  block    L / Shift  dodge
	Your body is simulated on your machine (no input lag); the server keeps it on the 2D plane and in bounds.
	Combat requests go to the server, which decides them; the action shows here at once (the same attribute
	the server then confirms), and knockback the server sends ("Knock") is applied to our own body.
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
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))

local player = Players.LocalPlayer
local M = DuelConfig.Move
local CB = DuelConfig.Combat
local Net = RS.Duels:WaitForChild("Net")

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

-- knockback from the server: our machine owns our body, so it moves it
local knock = { Vx = 0, Until = 0, Stun = 1 }
Net.OnClientEvent:Connect(function(msg, vx, vy, stun)
	if msg ~= "Knock" or type(vx) ~= "number" or type(vy) ~= "number" or type(stun) ~= "number" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	knock.Vx, knock.Stun, knock.Until = vx, math.max(stun, 0.05), os.clock() + math.max(stun, 0.05)
	if vy > 0 then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end)

-- show an action right away on our own model (the server sets the same attribute when it agrees)
local function predict(char, action, face, dir)
	char:SetAttribute("Action", action)
	char:SetAttribute("ActionAt", DuelConfig.Now())
	if face then
		char:SetAttribute("Face", face)
	end
	if dir then
		char:SetAttribute("ActionDir", dir)
	end
end

local nextDodge = 0
-- push the body sideways at vx: the Humanoid is told to walk that way at that speed (so it doesn't brake
-- against us) and the velocity is set too, for this frame
local function drive(hum, root, vx)
	local v = root.AssemblyLinearVelocity
	hum.WalkSpeed = math.max(math.abs(vx), 0.01)
	hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
	root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
end
-- combat: returns true when an action owns the body this frame (no walking or jumping)
local function fight(char, root, hum, now, grounded)
	local act = char:GetAttribute("Action") or ""
	local age = DuelConfig.Now() - (char:GetAttribute("ActionAt") or 0)
	if now < knock.Until then -- pushed back: the push fades out over the stun
		drive(hum, root, knock.Vx * (knock.Until - now) / knock.Stun)
		return true
	end
	hum.WalkSpeed = M.WalkSpeed
	if act == "ko" or act == "victory" then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "dodge" and age < CB.Dodge.Time then
		drive(hum, root, (char:GetAttribute("ActionDir") or 1) * CB.Dodge.Speed)
		return true
	end
	if act == "hurt" and age < CB.Attack.HitStun then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "attack" and age < DuelConfig.AttackTime() then
		if grounded then
			hum:Move(Vector3.zero, false) -- planted swing; in the air you keep your momentum
		end
		return true
	end
	local view = views[char]
	local face = view and view.Face or char:GetAttribute("Face") or 1
	-- block: hold to keep the guard up
	local blocking = act == "block"
	if Input.BlockHeld() and grounded then
		if not blocking then
			predict(char, "block", face)
			Net:FireServer("Block", true)
		end
		hum:Move(Vector3.zero, false)
		Input.TakeAttack(0) -- no swings out of a held guard
		return true
	elseif blocking then
		predict(char, "")
		Net:FireServer("Block", false)
	end
	if Input.TakeDodge(0.12) and now >= nextDodge then
		local mv = Input.Move()
		local dir = mv ~= 0 and mv or -face -- no direction held: slip back
		nextDodge = now + CB.Dodge.Cooldown
		predict(char, "dodge", nil, dir)
		Net:FireServer("Dodge", dir)
		return true
	end
	if Input.TakeAttack(0.15) then
		local mv = Input.Move()
		face = mv ~= 0 and mv or face -- swing the way you are pushing
		predict(char, "attack", face)
		Net:FireServer("Attack", face)
		return true
	end
	return false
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
	-- stay on the fighting plane, upright
	local p = root.Position
	if math.abs(p.Z) > 0.001 or root.CFrame.LookVector.Z > -0.999 then
		root.CFrame = CFrame.new(p.X, p.Y, 0)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		root.AssemblyAngularVelocity = Vector3.zero
	end
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		lastGrounded = now
	end
	if fight(char, root, hum, now, grounded) then
		Input.TakeJump(0) -- a jump pressed mid-action is dropped, not saved for later
		rising = false
		return
	end
	hum:Move(Vector3.new(Input.Move(), 0, 0), false)
	local vel = root.AssemblyLinearVelocity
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
end

RunService:BindToRenderStep("DuelControl", Enum.RenderPriority.Input.Value + 1, function()
	control(os.clock())
end)
local lastView = os.clock()
RunService:BindToRenderStep("DuelView", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	CombatHud.Step(now, now - lastView)
	lastView = now
	CameraRig.Apply(Menu.CameraOffset(now)) -- menus pan the camera slowly: the arena layers slide in parallax
	for model, v in pairs(views) do
		v:Update(now, opponentOf(model))
	end
end)
