--[[
	ANIME DUELS: client  (StarterPlayerScripts.Duels.Main)
	The fixed duel camera, the animated arena, the menus (home, controls, character select), pixel sprites
	for every fighter and responsive movement for your own fighter once you have picked one:
	  (default keys; players rebind them in SETTINGS > CONTROLS, and everything reads Input's bindings)
	  A / D move (double-tap: run)   Space jump (hold for full height)   S crouch   J or left mouse light
	  K or right mouse heavy (W + heavy: launcher, S + heavy: sweep, S + light: low)   Q / E abilities   R ultimate
	  F (hold) block (S + F: low guard)   G grab   Shift dash (Shift + light: dash attack)   P pause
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
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local FighterView = require(script.Parent:WaitForChild("FighterView"))
local Menu = require(script.Parent:WaitForChild("Menu"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local MatchScreens = require(script.Parent:WaitForChild("MatchScreens"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local EmoteWheel = require(script.Parent:WaitForChild("EmoteWheel"))

local player = Players.LocalPlayer
local M = DuelConfig.Move
local CB = DuelConfig.Combat
local Net = RS.Duels:WaitForChild("Net")
local KnockoutPlay = require(script.Parent:WaitForChild("KnockoutPlay"))
KnockoutPlay.SetNet(Net)
EmoteWheel.Build(player:WaitForChild("PlayerGui"), Net)
local GroupPrompt = require(script.Parent:WaitForChild("GroupPrompt"))
local Moves = require(RS.Duels:WaitForChild("Moves"))

-- Roblox's own walk controls would also move the body (and in 3D); the duel reads its own keys instead.
-- On phones that also means Roblox's thumbstick and jump button: the duel has its own touch buttons
-- (TouchControls), so the default ones are switched off for good. Roblox re-creates them when a character
-- spawns, so this runs again on every spawn.
local function noDefaultControls()
	pcall(function()
		game:GetService("GuiService").TouchControlsEnabled = false
	end)
	task.spawn(function()
		local ok, controls = pcall(function()
			return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)):GetControls()
		end)
		if ok and controls then
			controls:Disable()
		end
		local touchGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("TouchGui")
		if touchGui and touchGui:IsA("ScreenGui") then
			touchGui.Enabled = false
		end
	end)
end
noDefaultControls()
player.CharacterAdded:Connect(function()
	task.wait(0.2)
	noDefaultControls()
end)
for _, t in ipairs({ Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health }) do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(t, false)
	end)
end

-- STUDIO ONLY: a server error (Report) shows in a red bar, so it can be screenshotted and fixed
if RunService:IsStudio() then
	local bar
	local function showError()
		local msg = RS.Duels:GetAttribute("ServerError")
		if not msg or msg == "" then
			if bar then
				bar.Visible = false -- cleared
			end
			return
		end
		if not bar then
			local gui = Instance.new("ScreenGui")
			gui.Name = "DuelsServerError"
			gui.DisplayOrder = 1000
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true
			bar = Instance.new("TextLabel")
			bar.Size = UDim2.new(1, 0, 0, 44)
			bar.Position = UDim2.fromScale(0, 1)
			bar.AnchorPoint = Vector2.new(0, 1)
			bar.BackgroundColor3 = Color3.fromRGB(150, 20, 30)
			bar.TextColor3 = Color3.new(1, 1, 1)
			bar.TextWrapped = true
			bar.TextScaled = true
			bar.Font = Enum.Font.Code
			bar.Parent = gui
			gui.Parent = player:WaitForChild("PlayerGui")
		end
		bar.Visible = true
		bar.Text = "[STUDIO] SERVER ERROR: " .. msg
	end
	RS.Duels:GetAttributeChangedSignal("ServerError"):Connect(showError)
	showError()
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

-- sprites for the fighters in OUR match instance (ours and the opponent's); other matches on the server
-- are far away along X and never drawn here
local views = {}
local waiting = false -- a body is here but its root part is not yet: look again next frame
local function track(model)
	if model:IsA("Model") and model.Parent == workspace and model:GetAttribute("Fighter") and not views[model] and MatchLink.Mine(model) then
		views[model] = FighterView.new(model)
		waiting = waiting or views[model] == nil
	end
end
local function untrack(model)
	if views[model] then
		views[model]:Destroy()
		views[model] = nil
	end
end
workspace.ChildAdded:Connect(function(c)
	task.defer(track, c)
end)
workspace.ChildRemoved:Connect(untrack)
for _, c in ipairs(workspace:GetChildren()) do
	track(c)
end
-- frame events of new-format fighters (ART_SPEC per-frame events)
FighterView.OnEvent = function(_, name)
	if name == "step" then
		UISound.Play("Step")
	end
end
-- load the art of the fighters in our match before it is needed (only theirs, plus portraits)
local preloaded = {}
local function preload(list)
	local todo = {}
	for _, id in ipairs(list) do
		if not preloaded[id] and not id:find("://0$") then
			preloaded[id] = true
			table.insert(todo, id)
		end
	end
	if #todo > 0 then
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync(todo)
			end)
		end)
	end
end
-- our match changed (or a body arrived before we knew our match): look again
local seenMatch, nextScan = nil, 0
local function syncViews(now)
	local id = MatchLink.Id()
	if id == seenMatch and now < nextScan and not waiting then
		return
	end
	seenMatch, nextScan, waiting = id, now + 0.5, false
	for model in pairs(views) do
		if not (model.Parent and MatchLink.Mine(model)) then
			untrack(model)
		end
	end
	for _, c in ipairs(workspace:GetChildren()) do
		track(c)
	end
	local list = { "rbxassetid://" .. tostring(DuelConfig.Art.Portraits.Id or 0) }
	for _, v in pairs(views) do
		for _, img in ipairs(v.Set.Sheets) do
			table.insert(list, img)
		end
		local big = DuelConfig.Picture(v.Model and v.Model:GetAttribute("FighterId") or 0, "Bust")
		if big then
			table.insert(list, "rbxassetid://" .. tostring(big))
		end
	end
	preload(list)
end

-- the nearest fighter of the other side (1V1: the opponent; 2V2: never a teammate), standing ones first
local function opponentOf(model)
	local side = DuelConfig.TeamOf(model:GetAttribute("Slot"))
	local me = model:FindFirstChild("HumanoidRootPart")
	local x0 = me and me.Position.X or 0
	local best, bestKey
	for m, v in pairs(views) do
		if m ~= model and v.Root.Parent and DuelConfig.TeamOf(m:GetAttribute("Slot")) ~= side then
			local key = math.abs(v.Root.Position.X - x0) + ((m:GetAttribute("Health") or 1) <= 0 and 1000 or 0)
			if not bestKey or key < bestKey then
				best, bestKey = v.Root.Position.X, key
			end
		end
	end
	return best
end

-- everyone on the other side (what a rush may stop in front of)
local function foesOf(model)
	local side, out = DuelConfig.TeamOf(model:GetAttribute("Slot")), {}
	for m in pairs(views) do
		if m ~= model and DuelConfig.TeamOf(m:GetAttribute("Slot")) ~= side then
			table.insert(out, m)
		end
	end
	return out
end

-- knockback from the server: our machine owns our body, so it moves it
local knock = { Vx = 0, Until = 0, Stun = 1 }
Net.OnClientEvent:Connect(function(msg, vx, vy, stun)
	if msg == "Place" and type(vx) == "number" then -- set back on our mark (new round, reset; vy: feet height)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = CFrame.new(vx, (type(vy) == "number" and vy or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight(), 0)
			root.AssemblyLinearVelocity = Vector3.zero
			knock.Until = 0
		end
		return
	end
	if msg ~= "Knock" or type(vx) ~= "number" or type(vy) ~= "number" or type(stun) ~= "number" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	knock.Vx, knock.Stun, knock.Until = vx, math.max(stun, 0.05), os.clock() + math.max(stun, 0.05)
	if vy ~= 0 then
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
-- our own idea of the move we are in (mirrors the server's, so chains and cancels feel instant)
local mine = { Move = nil, At = -math.huge, Kicked = 0 }
-- push the body sideways at vx: the Humanoid is told to walk that way at that speed (so it doesn't brake
-- against us) and the velocity is set too, for this frame
local function drive(hum, root, vx)
	local v = root.AssemblyLinearVelocity
	hum.WalkSpeed = math.max(math.abs(vx), 0.01)
	hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
	root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
end

-- start a move: predicted here, asked of the server
local function startMove(char, name, face, msg, ...)
	mine.Move, mine.At, mine.Kicked = name, os.clock(), 0
	char:SetAttribute("Move", name)
	local m = Moves.Get(name)
	UISound.Play(m and m.Sound or "Swing") -- (an ability has a sound of its own)
	predict(char, "attack", face)
	Net:FireServer(msg, ...)
end

-- may a new move start now? (free, or cancelling the current one the way the server allows)
local function canStart(char, name, now)
	local act = char:GetAttribute("Action") or ""
	if act ~= "attack" then
		return true
	end
	return mine.Move ~= nil and Moves.CanCancel(mine.Move, now - mine.At, name)
end

-- the launcher landed: we may jump after them straight away
local function launchFree(char, now)
	local m = Moves.Get(mine.Move or "")
	if mine.Move ~= "Launch" and (not (m and m.Ability) or (char:GetAttribute("LaunchedAt") or -math.huge) < (char:GetAttribute("ActionAt") or 0)) then
		return false
	end
	local hit = (char:GetAttribute("HitConfirmAt") or -math.huge) >= (char:GetAttribute("ActionAt") or 0) - 0.05
	return hit and now - mine.At >= m.Startup + m.Active
end

-- combat: returns true when an action owns the body this frame (no walking or jumping)
local function fight(char, root, hum, now, grounded)
	local act = char:GetAttribute("Action") or ""
	local age = DuelConfig.Now() - (char:GetAttribute("ActionAt") or 0)
	-- the ULTIMATE SCENE: both fighters stand where the server put them
	if (char:GetAttribute("HoldUntil") or 0) > DuelConfig.Now() then
		root.CFrame = CFrame.new(char:GetAttribute("HoldX"), char:GetAttribute("HoldY"), 0)
		root.AssemblyLinearVelocity = Vector3.zero
		hum:Move(Vector3.zero, false)
		knock.Until = 0
		return true
	elseif act == "cine" then
		hum:Move(Vector3.zero, false) -- (the ending pose)
		return true
	end
	-- BURST (while reeling) and the THROW ESCAPE (while grabbed) work even while being pushed
	if Input.Take("Burst", 0.12) and act == "hurt" then
		Net:FireServer("Burst")
	end
	-- EMOTE: the key opens the EMOTE WHEEL; the server checks you own what is sent and how often
	if Input.Take("Emote", 0.12) then
		EmoteWheel.Press()
	end
	if act == "thrown" then -- held: G breaks free; until then our body stays in the grabber's hands
		if Input.Take("Grab", CB.Throw.Tech) then
			Net:FireServer("Throw", char:GetAttribute("Face") or 1)
		end
		local by = char:GetAttribute("GrabBy") or 0
		for model, v in pairs(views) do
			if by > 0 and model:GetAttribute("Slot") == by and v.Root.Parent then
				local dx, dy = Moves.HeldAt(char:GetAttribute("GrabKind"), age)
				local f = model:GetAttribute("Face") or 1
				root.CFrame = CFrame.new(v.Root.Position.X + f * dx, (char:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight() + dy, 0)
				root.AssemblyLinearVelocity = Vector3.zero
				return true
			end
		end
	end
	-- the other fighter's ULTIMATE FLASH holds us still (the server refuses every action until it ends)
	if (char:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() then
		hum:Move(Vector3.zero, false)
		return true
	end
	if now < knock.Until then -- pushed back: the push fades out over the stun
		drive(hum, root, knock.Vx * (knock.Until - now) / knock.Stun)
		return true
	end
	hum.WalkSpeed = M.WalkSpeed * DuelConfig.SpeedOf(char)
	-- the match holds everyone still for the versus screen, "ROUND n" and the results
	if act == "ko" or act == "victory" or MatchScreens.Locked() then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "dodge" and age < CB.Dodge.Time then
		-- LIGHT during a dash: the dash attack
		if grounded and age >= CB.DashCancel and Input.Take("Light", 0.15) then
			local f = char:GetAttribute("ActionDir") or 1
			startMove(char, "DashHit", f, "Attack", f, false, true)
			return true
		end
		drive(hum, root, (char:GetAttribute("ActionDir") or 1) * CB.Dodge.Speed)
		return true
	end
	if (act == "hurt" or act == "throw" or act == "thrown" or act == "guardbreak" or act == "burst") and age < 1.5 then
		hum:Move(Vector3.zero, false)
		return true
	end
	-- crouching: down held on the ground, also while guarding (the low guard). The server is told, since it
	-- decides what a crouch ducks under
	local crouch = grounded and Input.Held("Down") and (act == "" or act == "block")
	if (char:GetAttribute("Crouch") == true) ~= crouch then
		char:SetAttribute("Crouch", crouch)
		Net:FireServer("Crouch", crouch)
	end
	local view = views[char]
	local face = view and view.Face or char:GetAttribute("Face") or 1
	local mv = Input.Move()
	local airborne = not grounded
	-- SIMPLE MODE (touch): abilities and the ultimate turn to the rival, and LIGHT after the last light is the heavy
	local simple = Input.Simple and Input.Device == "Touch"
	local function special()
		local ox = simple and opponentOf(char)
		if ox then
			return ox >= root.Position.X and 1 or -1
		end
		return mv ~= 0 and mv or face
	end
	-- the next attack press, whichever kind (buffered a little so presses during a swing chain cleanly)
	local function tryAttacks()
		if Input.Take("Ultimate", 0.15) then
			local ult = Moves.Ult(char:GetAttribute("FighterId") or 1)
			if (char:GetAttribute("Meter") or 0) >= CB.MeterMax and canStart(char, ult, now) then
				-- (a rush ultimate up close turns to them, like a light does: being eased apart may have turned us)
				local ox = Moves.Get(ult).Stop and opponentOf(char)
				local near = ox and math.abs(ox - root.Position.X) < (CB.AutoFace or 0)
				local way = near and (ox >= root.Position.X and 1 or -1) or special()
				startMove(char, ult, way, "Ultimate", way)
				return true
			end
		end
		for slot = 1, 2 do
			if Input.Take("Ability" .. slot, 0.15) then
				local name = Moves.Special(char:GetAttribute("FighterId") or 1, slot)
				local ready = (char:GetAttribute("Cd" .. slot) or 0) <= DuelConfig.Now()
				if ready and canStart(char, name, now) then
					local f = special()
					mine.HoldKey = "Ability" .. slot
					startMove(char, Moves.Start(name), f, "Special", slot, f) -- (a charge starts winding up)
					return true
				end
			end
		end
		-- normals turn to face the opponent when they are close (a swing never goes out the wrong way because
		-- you were stepping back); far away they go the way you push
		local function aim()
			local ox = opponentOf(char)
			if ox and math.abs(ox - root.Position.X) < (DuelConfig.Combat.AutoFace or 0) then
				return ox >= root.Position.X and 1 or -1
			end
			return mv ~= 0 and mv or face
		end
		if Input.Take("Heavy", 0.15) then
			local dir = Input.Held("Up") and "Up" or (Input.Held("Down") and "Down" or nil)
			local name = Moves.Heavy(airborne, dir)
			if canStart(char, name, now) then
				local f = aim()
				startMove(char, name, f, "Heavy", f, dir)
				return true
			end
		end
		local low = grounded and Input.Held("Down") -- crouching: the poke at the feet
		if simple and grounded and not low and mine.Move == "J3" and act == "attack" and canStart(char, "Heavy", now) and Input.TakeAttack(0.15) then
			local f = aim()
			startMove(char, "Heavy", f, "Heavy", f)
			return true
		end
		local name = Moves.NextLight(mine.Move, now - mine.At, airborne, low)
		if canStart(char, name, now) and Input.TakeAttack(0.15) then
			local f = aim()
			if low then
				startMove(char, name, f, "Attack", f, true)
			else
				startMove(char, name, f, "Attack", f)
			end
			return true
		end
		return false
	end
	if act == "attack" then
		local name = char:GetAttribute("Move") or mine.Move
		local m = Moves.Get(name or "")
		local mage = now - mine.At
		if m and m.Hold and mine.Move == name and (mage >= m.Startup or not Input.Held(mine.HoldKey or "")) then
			startMove(char, m.Into, char:GetAttribute("Face") or face, "Release") -- let go: the blow itself
			return true
		end
		if m and mage < DuelConfig.MoveTime(m) and not launchFree(char, now) then
			tryAttacks() -- cancels: the chain, or into a heavy / special / ultimate
			local ahead = char:GetAttribute("Face") or face
			local speed = Moves.Rush(name, mage, m.Stop and Moves.Ahead(root, ahead, foesOf(char)))
			local kick = Moves.Kicks(name)[mine.Kicked + 1]
			if kick and mage >= kick[1] then
				mine.Kicked += 1
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, kick[2], 0)
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			if speed ~= 0 then
				drive(hum, root, ahead * speed)
			elseif m.Stop and Moves.Drive(name, mage) ~= 0 then
				hum:Move(Vector3.zero, false) -- the rush reached them: stop dead, no gliding on through
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			elseif grounded then
				hum:Move(Vector3.zero, false) -- planted swing; in the air you keep your momentum
			end
			return true
		end
		if launchFree(char, now) then
			predict(char, "")
			char:SetAttribute("Move", "")
		end
	end
	-- GRAB: its own key; on a gamepad also DASH pushed towards a fighter within arm's reach
	local reach = CB.Throw.Range + DuelConfig.Boxes.Body + 0.3
	local ox = opponentOf(char)
	local close = ox and mv ~= 0 and math.abs(ox - root.Position.X) <= reach and (ox > root.Position.X) == (mv > 0)
	if grounded and (Input.Take("Grab", 0.12) or (close and Input.Device == "Pad" and Input.TakeDodge(0.12))) then
		if act == "block" then
			Net:FireServer("Block", false)
		end
		predict(char, "throw", face)
		Net:FireServer("Throw", face)
		return true
	end
	-- block: hold to keep the guard up
	local blocking = act == "block"
	if Input.BlockHeld() and grounded then
		if not blocking then
			predict(char, "block", face)
			Net:FireServer("Block", true)
		end
		hum:Move(Vector3.zero, false)
		return true
	elseif blocking then
		predict(char, "")
		Net:FireServer("Block", false)
	end
	if Input.TakeDodge(0.12) and now >= nextDodge then
		local dir = mv ~= 0 and mv or -face -- no direction held: slip back
		nextDodge = now + CB.Dodge.Cooldown
		predict(char, "dodge", nil, dir)
		Net:FireServer("Dodge", dir)
		return true
	end
	if tryAttacks() then
		return true
	end
	if crouch then -- (you stop walking)
		hum:Move(Vector3.zero, false)
		return true
	end
	if Input.Running() then
		hum.WalkSpeed = CB.RunSpeed * DuelConfig.SpeedOf(char)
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
	-- a menu covers the fight: the body stands still and no key reaches it
	local playing = Menu.Current == "Game" and not Menu.Paused
	EmoteWheel.Step(now, playing)
	GroupPrompt.Step(now, playing) -- (the playtime one waits until a menu is up)
	if Input.Enabled() ~= playing then
		Input.SetEnabled(playing)
		if not playing then
			TouchControls.ReleaseAll() -- a menu came up: no touch button stays held
		end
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
	KnockoutPlay.Pre(char, root, hum, grounded) -- (Knockout only) platforms and dropping through them
	if fight(char, root, hum, now, grounded) then
		Input.TakeJump(0) -- a jump pressed mid-action is dropped, not saved for later
		rising = false
		return
	end
	hum:Move(Vector3.new(Input.Move(), 0, 0), false)
	local vel = root.AssemblyLinearVelocity
	-- SOFT PUSH: standing inside another fighter, we ease apart (each machine moves its own body)
	if grounded then
		for model, v in pairs(views) do
			if model ~= char and v.Root.Parent and (model:GetAttribute("Health") or 1) > 0 then
				local dx = p.X - v.Root.Position.X
				if math.abs(dx) < CB.Push and math.abs(p.Y - v.Root.Position.Y) < 1.5 then
					local side = dx ~= 0 and (dx > 0 and 1 or -1) or ((char:GetAttribute("Slot") or 1) % 2 == 1 and -1 or 1)
					if Input.Move() ~= side then
						root.AssemblyLinearVelocity = Vector3.new(side * CB.PushSpeed * (1 - math.abs(dx) / CB.Push), vel.Y, 0)
						vel = root.AssemblyLinearVelocity
					end
				end
			end
		end
	end
	-- a press up to JumpBuffer before landing still counts; so does one just after walking off an edge
	local coyote = not grounded and now - lastGrounded <= M.CoyoteTime and vel.Y <= 0
	if (grounded or coyote) and Input.TakeJump(M.JumpBuffer) then
		if grounded then
			hum.Jump = true
			UISound.Play("Jump")
		else
			root.AssemblyLinearVelocity = Vector3.new(vel.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			lastGrounded = -math.huge
		end
		rising = true
	elseif KnockoutPlay.Air(char, root, hum, grounded, char:GetAttribute("Face")) == "jump" then
		rising = true -- (Knockout only) the extra jump, the recovery, fast fall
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
-- a clean picture for filming (F6; Studio and admins only)
require(script.Parent:WaitForChild("RecordMode")).Build(player:WaitForChild("PlayerGui"))
-- STUDIO ONLY: the sprite viewer (F7)
if RunService:IsStudio() then
	local viewer = require(script.Parent:WaitForChild("SpriteViewer"))
	viewer.Build(player:WaitForChild("PlayerGui"))
	RunService.RenderStepped:Connect(viewer.Step)
end

RunService:BindToRenderStep("DuelView", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	local dt = now - lastView
	CombatHud.Step(now, dt)
	TrainingPanel.Step(now)
	TouchControls.Step(player.Character, now)
	lastView = now
	syncViews(now)
	-- menus pan the camera slowly (the arena layers slide in parallax); in a fight, hits shake it
	-- follow the fighters (the camera pans only when the stage is wider than the screen)
	local xs = {}
	local grid = next(views) and 1 or 2 -- (no match: the menu's bout, always in the new format)
	for model, v in pairs(views) do
		local r = model:FindFirstChild("HumanoidRootPart")
		if r and r.Parent then
			table.insert(xs, r.Position.X)
		end
		grid = math.max(grid, v.Set and v.Set.Ratio or 1)
	end
	CameraRig.Grid = grid -- new-format fighters need an even scale (their pixels are half an arena pixel)
	-- (2V2: the camera keeps the leftmost and rightmost fighters in view)
	local lo, hi
	for _, x in ipairs(xs) do
		lo, hi = math.min(lo or x, x), math.max(hi or x, x)
	end
	local at = lo and Cutscene.LookAt(now) -- (an ultimate: the two in it)
	if at then
		lo, hi = at, at
	end
	CameraRig.Follow(lo, hi, dt)
	local mapId = MatchLink.Get("MapId") -- our match's stage (none: keep the last one, e.g. on the menu)
	local rules = MatchLink.Get("DuelRules") or "Duel" -- a Knockout stage draws its platforms and open edges
	if mapId and (mapId ~= ArenaView.MapId() or rules ~= ArenaView.Rules()) then
		ArenaView.Build(mapId, rules)
	elseif not mapId and ArenaView.Rules() ~= "Duel" then
		ArenaView.Build(nil, "Duel") -- back on the menu: the plain stage
	end
	local view = CameraRig.Apply(Menu.CameraOffset(now) + Fx.Step(now, dt, views))
	CosmeticFx.Views = views -- (emotes over the fighters: drawn by the menu loop's CosmeticFx.Step)
	ArenaView.Follow(view)
	for model, v in pairs(views) do
		v:Update(now, opponentOf(model))
	end
end)
