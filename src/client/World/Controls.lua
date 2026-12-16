--[[
	WORLD: CONTROLS  (ModuleScript: StarterPlayerScripts.World.Controls)
	2D controls for keyboard, gamepad and touch, and the local fighter's movement each frame.
	A/D move, SPACE jump (x2), SHIFT dash, Z light, X heavy, C block (hold), V charge (hold),
	1-4 abilities, R ultimate, F transform, M menu. The server validates every action.
	Init(W) receives the shared world table built by WorldClient.
]]
local UIS = game:GetService("UserInputService")

local Controls = {}

function Controls.Init(W)
	local Config, Store, Audio = W.Config, W.Store, W.Audio
	local new, T, FONT, corner, stroke = W.new, W.T, W.FONT, W.corner, W.stroke
	local player, clock = W.player, W.clock
	local Hud = W.Hud
	local myRoot, humanoid = W.myRoot, W.humanoid

	----------------------------------------------------------------
	-- CONTROLS
	----------------------------------------------------------------
	local held = {}
	local stunUntil, koUntil, dashUntil, knockUntil = 0, 0, 0, 0
	local knockVel = Vector3.zero
	local lastDashLocal = 0
	local doubleJumped = false
	local blocking, charging = false, false
	local touchMove = 0
	local padMove = 0


	local function canControl()
		return Store.Data and Store.Data.Created and not W.anyModal() and clock() > stunUntil and clock() > koUntil
	end

	local function faceNow(dir)
		W.facing = dir
		local r = myRoot()
		if r then
			local p = r.Position
			r.CFrame = CFrame.lookAt(p, p + Vector3.new(dir, 0, 0))
		end
	end

	local function doJump()
		local h = humanoid()
		local r = myRoot()
		if not h or not r or not canControl() or blocking or charging then
			return
		end
		if h.FloorMaterial ~= Enum.Material.Air then
			h.Jump = true
			W.report("Jump")
			doubleJumped = false
			Audio.Play("Jump", 0.5)
		elseif not doubleJumped then
			doubleJumped = true -- anime double jump
			local v = r.AssemblyLinearVelocity
			r.AssemblyLinearVelocity = Vector3.new(v.X, 58, 0)
			W.Fx.sparks(r.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(220, 240, 255), 4, 0.4)
			Audio.Play("Jump", 0.5, 1.2)
		end
	end

	local lightChainLocal, lastLightLocal = 0, 0
	-- input buffer: a press that comes a little before the attack is ready is held and fired the
	-- moment it is, so mashing never eats inputs (the server still checks every cooldown)
	local BUFFER = 0.2
	local lastSent, buffered = {}, {}
	local function ready(kind, fn)
		local d = Store.Data
		local cd = Config.Melee[kind].Cooldown / ((d and d.Eff) and Config.AttackSpeed(d.Eff) or 1)
		local wait = (lastSent[kind] or 0) + cd - clock()
		if wait <= 0 then
			lastSent[kind] = clock()
			return true
		end
		if wait <= BUFFER and not buffered[kind] then
			buffered[kind] = true
			task.delay(wait + 0.01, function()
				buffered[kind] = false
				fn()
			end)
		end
		return false
	end
	local function doLight()
		if not canControl() or blocking or charging then
			return
		end
		if not ready("Light", doLight) then
			return
		end
		faceNow(W.facing)
		Store.Send("Light", W.facing)
		W.report("Light")
		local t = clock()
		local h = humanoid()
		if h and h.FloorMaterial == Enum.Material.Air then
			W.setLocalAct("air", 0.2)
		else
			lightChainLocal = (t - lastLightLocal < Config.Melee.Light.ChainWindow) and (lightChainLocal % 4 + 1) or 1
			W.setLocalAct("light" .. lightChainLocal, 0.2)
		end
		lastLightLocal = t
	end

	local function doHeavy()
		if not canControl() or blocking or charging then
			return
		end
		if not ready("Heavy", doHeavy) then
			return
		end
		Store.Send("Heavy", W.facing)
		W.report("Heavy")
		W.setLocalAct(lightChainLocal >= 2 and "launcher" or "heavy", 0.32)
		lightChainLocal = 0
	end

	local function doDash()
		if not canControl() or charging then
			return
		end
		local t = clock()
		if t - lastDashLocal < Config.DashCooldown then
			return
		end
		local en = player.Character and player.Character:GetAttribute("EN") or 0
		if en < Config.DashCost then
			return
		end
		lastDashLocal = t
		local dir = W.facing
		local moveDir = (held.Right and 1 or 0) - (held.Left and 1 or 0) + touchMove + padMove
		if moveDir ~= 0 then
			dir = moveDir > 0 and 1 or -1
		end
		faceNow(dir)
		local spd = 75 + (Store.Data and Store.Data.Eff.SPD or 0) * 0.6
		dashUntil = t + 0.17 * ((Store.Data and Store.Data.Race == "Astral") and 1.4 or 1)
		knockVel = Vector3.new(dir * spd, 0, 0)
		Store.Send("Dash", dir)
		W.report("Dash")
		W.setLocalAct("dash", 0.18)
		Audio.Play("Dash", 0.6)
		local r = myRoot()
		if r then
			W.Fx.sparks(r.Position, Color3.fromRGB(220, 240, 255), 5, 0.5)
		end
	end

	local function setBlock(on)
		if on and not canControl() then
			return
		end
		if blocking ~= on then
			blocking = on
			Store.Send("Block", on, W.facing)
			if on then
				W.report("Block")
			end
		end
	end

	local function setCharge(on)
		if on and not canControl() then
			return
		end
		if charging ~= on then
			charging = on
			Store.Send("Charge", on)
			if on then
				W.report("Charge")
			end
		end
	end

	-- opening any screen lets go of everything (no stuck "walking right" after closing the menu)
	W.onModalChanged = function()
		if W.anyModal() then
			held.Left, held.Right = false, false
			touchMove, padMove = 0, 0
			setBlock(false)
			setCharge(false)
		end
	end

	local function useSlot(i)
		if not canControl() or blocking or charging then
			return
		end
		local id = Hud.SlotAbility(i)
		if not id then
			return
		end
		local cd = Hud.Cooldowns[id]
		if cd and clock() < cd.Start + cd.Duration then
			return
		end
		if i == 5 then
			Store.Send("Ultimate", W.facing)
		else
			Store.Send("Ability", i, W.facing)
		end
		W.report("Ability")
		local ab = Config.Abilities[id]
		W.setLocalAct((ab.Kind == "Rush" or ab.Kind == "Teleport") and "rush" or "cast", (ab.Windup or 0.1) + 0.25)
	end

	local function doTransform()
		if canControl() then
			Store.Send("Transform")
		end
	end

	local function toggleMenu()
		W.openMenu()
	end

	local keyActions = {
		[Config.Keys.Jump] = doJump, [Enum.KeyCode.W] = doJump, [Enum.KeyCode.Up] = doJump,
		[Config.Keys.Light] = doLight, [Enum.KeyCode.J] = doLight,
		[Config.Keys.Heavy] = doHeavy, [Enum.KeyCode.K] = doHeavy,
		[Config.Keys.Dash] = doDash, [Enum.KeyCode.L] = doDash,
		[Config.Keys.Transform] = doTransform, [Config.Keys.Menu] = toggleMenu,
		[Config.Keys.Ability1] = function() useSlot(1) end,
		[Config.Keys.Ability2] = function() useSlot(2) end,
		[Config.Keys.Ability3] = function() useSlot(3) end,
		[Config.Keys.Ability4] = function() useSlot(4) end,
		[Config.Keys.Ultimate] = function() useSlot(5) end,
		-- gamepad
		[Enum.KeyCode.ButtonA] = doJump, [Enum.KeyCode.ButtonX] = doLight, [Enum.KeyCode.ButtonY] = doHeavy,
		[Enum.KeyCode.ButtonB] = doDash, [Enum.KeyCode.ButtonR1] = function() useSlot(1) end,
		[Enum.KeyCode.ButtonL1] = function() useSlot(2) end, [Enum.KeyCode.DPadUp] = function() useSlot(3) end,
		[Enum.KeyCode.DPadDown] = function() useSlot(4) end, [Enum.KeyCode.ButtonL3] = function() useSlot(5) end,
		[Enum.KeyCode.ButtonR3] = doTransform, [Enum.KeyCode.ButtonSelect] = toggleMenu,
	}


	UIS.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		for _, hook in ipairs(W.inputHooks) do
			if hook(input) then
				return
			end
		end
		local k = input.KeyCode
		if k == Config.Keys.Left or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
			held.Left = not W.anyModal()
		elseif k == Config.Keys.Right or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
			held.Right = not W.anyModal()
		elseif k == Config.Keys.Block or k == Enum.KeyCode.ButtonL2 then
			setBlock(true)
		elseif k == Config.Keys.Charge or k == Enum.KeyCode.ButtonR2 then
			setCharge(true)
		elseif keyActions[k] then
			keyActions[k]()
		end
	end)

	UIS.InputEnded:Connect(function(input)
		local k = input.KeyCode
		if k == Config.Keys.Left or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
			held.Left = false
		elseif k == Config.Keys.Right or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
			held.Right = false
		elseif k == Config.Keys.Block or k == Enum.KeyCode.ButtonL2 then
			setBlock(false)
		elseif k == Config.Keys.Charge or k == Enum.KeyCode.ButtonR2 then
			setCharge(false)
		end
	end)

	UIS.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local x = input.Position.X
			padMove = (math.abs(x) > 0.3 and not W.anyModal()) and (x > 0 and 1 or -1) or 0
		end
	end)

	-- losing window focus releases keys (alt-tab while holding D)
	UIS.WindowFocusReleased:Connect(function()
		held.Left, held.Right = false, false
		setBlock(false)
		setCharge(false)
	end)

	-- touch controls
	local touchPad
	if UIS.TouchEnabled then
		touchPad = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = Hud.Frame })
		local function touchBtn(label, pos, size, onDown, onUp, color)
			local b = new("TextButton", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, Text = label, Font = FONT, TextScaled = true,
				TextColor3 = T.Text, BackgroundColor3 = color or T.Button, BackgroundTransparency = 0.25, Parent = touchPad,
			}, { corner(40), stroke(T.Shadow, 3) })
			b.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.Touch then
					onDown()
				end
			end)
			b.InputEnded:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.Touch and onUp then
					onUp()
				end
			end)
			return b
		end
		local S = UDim2.new(0, 111, 0, 111)
		local s = UDim2.new(0, 84, 0, 84)
		touchBtn("<", UDim2.new(0, 105, 1, -135), S, function() touchMove = -1 end, function() if touchMove == -1 then touchMove = 0 end end)
		touchBtn(">", UDim2.new(0, 240, 1, -135), S, function() touchMove = 1 end, function() if touchMove == 1 then touchMove = 0 end end)
		touchBtn("HIT", UDim2.new(1, -135, 1, -135), UDim2.new(0, 129, 0, 129), doLight, nil, Color3.fromRGB(200, 70, 60))
		touchBtn("HVY", UDim2.new(1, -277, 1, -105), S, doHeavy, nil, Color3.fromRGB(200, 120, 40))
		touchBtn("JMP", UDim2.new(1, -135, 1, -277), S, doJump, nil, Color3.fromRGB(60, 140, 220))
		touchBtn("DSH", UDim2.new(1, -255, 1, -240), s, doDash)
		touchBtn("BLK", UDim2.new(1, -382, 1, -90), s, function() setBlock(true) end, function() setBlock(false) end, Color3.fromRGB(70, 90, 160))
		touchBtn("KI", UDim2.new(0, 172, 1, -262), s, function() setCharge(true) end, function() setCharge(false) end, Color3.fromRGB(200, 180, 60))
		touchBtn("FORM", UDim2.new(1, -60, 0.42, 0), s, doTransform, nil, Color3.fromRGB(220, 180, 40))
		-- tap the ability bar slots
		for i, slot in ipairs(Hud.Slots) do
			local b = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 6, Parent = slot.Frame })
			b.Activated:Connect(function()
				useSlot(i)
			end)
		end
	end
	-- per frame: keep the fighter on the 2D plane, walk, dash and knockback
	local function step(dt)
		local h, r = humanoid(), myRoot()
		local t = clock()
		if t >= W.hitStopUntil then
			W.animClock += dt
		end
		if h and r then
			-- keep everyone on the 2D plane
			local p = r.Position
			if math.abs(p.Z) > 0.02 then
				r.CFrame = r.CFrame - Vector3.new(0, 0, p.Z)
			end
			local v = r.AssemblyLinearVelocity
			if math.abs(v.Z) > 0.01 then
				r.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
			end
			if h.FloorMaterial ~= Enum.Material.Air then
				doubleJumped = false
			end
			local dir = 0
			if canControl() and not blocking and not charging then
				dir = (held.Right and 1 or 0) - (held.Left and 1 or 0) + touchMove + padMove
				dir = math.clamp(dir, -1, 1)
			end
			if dir ~= 0 then
				W.facing = dir
				W.report("Move")
			end
			if t < dashUntil then
				r.AssemblyLinearVelocity = Vector3.new(knockVel.X, math.max(v.Y, 0), 0)
				h:Move(Vector3.zero, false)
			elseif t < knockUntil then
				r.AssemblyLinearVelocity = Vector3.new(knockVel.X, r.AssemblyLinearVelocity.Y, 0)
				knockVel = knockVel * math.exp(-6 * dt)
				h:Move(Vector3.zero, false)
			else
				h:Move(Vector3.new(dir, 0, 0), false)
			end
			h.AutoRotate = false
			local lx = r.CFrame.LookVector.X
			if math.abs(lx) < 0.95 or (lx > 0) ~= (W.facing > 0) then
				r.CFrame = CFrame.lookAt(r.Position, r.Position + Vector3.new(W.facing, 0, 0))
			end
		end
	end

	-- a server knockback (and stun) on the local fighter
	local function knock(vel, stun)
		local r = myRoot()
		if not r or typeof(vel) ~= "Vector3" then
			return
		end
		if stun and stun > 0 then
			stunUntil = math.max(stunUntil, clock() + stun)
			if blocking then
				setBlock(false)
			end
			if charging then
				setCharge(false)
			end
		end
		knockVel = Vector3.new(vel.X, 0, 0)
		knockUntil = clock() + 0.18
		local v = r.AssemblyLinearVelocity
		r.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(v.Y, 0) + vel.Y, 0)
	end

	local function ko(t)
		koUntil = clock() + t
		setBlock(false)
		setCharge(false)
	end

	local function reset()
		stunUntil, knockUntil, dashUntil = 0, 0, 0
		blocking, charging = false, false
	end

	Controls.Step, Controls.Knock, Controls.KO, Controls.Reset = step, knock, ko, reset
	Controls.CanControl = canControl
end

return Controls
