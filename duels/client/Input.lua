--[[
	INPUT  (StarterPlayerScripts.Duels.Input)   the keybind controller
	Turns keys, buttons and the stick into actions the game reads each frame. Every binding comes from the
	player's own controls (DuelConfig.Controls defaults, changed in SETTINGS > CONTROLS and saved), so the
	game, the HUD and the tutorial all read keys from here, never hard-coded.

	Actions: DuelConfig.Controls.Order (Left Right Up Down Jump Light Heavy Ability1 Ability2 Ultimate Block Grab Dodge ...)
	Input.Move() -> -1 / 0 / 1        Input.Held(action) -> bool        Input.Running() -> bool (double-tap)
	Input.Take(action, window) -> true once if it was pressed within `window` seconds (input buffer)
	Input.TakeJump / TakeAttack / TakeDodge (window), Input.JumpHeld(), Input.BlockHeld()   short forms
	Input.Press(action) / Input.Release(action)   push presses in (touch buttons, tests)
	Input.Run()   the touch pad pushed to its edge   Input.Simple   SIMPLE MODE is on
	Input.SetEnabled(on)   off while a menu covers the fight: every key lets go, presses are ignored
	Input.SetBlockToggle(on) (Settings > ACCESS > BLOCK: TOGGLE): one press raises the guard, the next lowers it
	Input.History() -> { { Action, At }, ... } the last presses, oldest first (TRAINING's input display)
	Binding: Input.Key(action) / Input.Pad(action) -> key name   Input.Label(action) -> "J", "SPACE", "LSHIFT";
	  on a gamepad its button ("RB"), on a touch screen the touch button's name (Input.Device: "Keys" | "Pad" | "Touch")
	  Input.SetKey(action, keyName, force) -> ok, conflictAction   (refuses a key another action uses, unless force:
	  then the two swap)   Input.ResetBinds()   Input.Binds() -> { Keys, Pad }   Input.LoadBinds(t)
	  Input.Capture(fn)   the next key pressed goes to fn(keyName) instead of the game (rebinding)
	  Input.OnChanged(fn)   called after any binding changes (HUD hints, tutorial, saving)
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Input = {}
local CTRL = DuelConfig.Controls
local held, pressedAt = {}, {}
for _, a in ipairs(CTRL.Order) do
	held[a], pressedAt[a] = false, -math.huge
end
local binds = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
local byKey = {}
local enabled = true
local capture = nil
local changed = {}
local lastTap = { Left = -math.huge, Right = -math.huge }
local running = false
local ALIAS = { Attack = "Light" } -- older names
local history = {}
local blockLatch = false
Input.BlockToggle = false
local HISTORY = 12
Input.Simple = false -- SIMPLE MODE (touch): see TouchControls
local TouchConfig = require(RS.Duels:WaitForChild("TouchConfig"))

local function rebuild()
	byKey = {}
	for a, k in pairs(binds.Keys) do
		byKey[k] = a
	end
	for a, k in pairs(binds.Pad) do
		byKey[k] = a
	end
	byKey.Up = byKey.Up or "Up" -- arrows always work too, unless rebound
	byKey.Left = byKey.Left or "Left"
	byKey.Right = byKey.Right or "Right"
	byKey.Down = byKey.Down or "Down"
end
rebuild()

local function fire()
	for _, fn in ipairs(changed) do
		task.spawn(fn)
	end
end

function Input.Press(action)
	action = ALIAS[action] or action
	if held[action] == nil or not enabled then
		return
	end
	if not held[action] then
		local now = os.clock()
		pressedAt[action] = now
		if action == "Block" then
			blockLatch = not blockLatch
		end
		table.insert(history, { Action = action, At = now })
		if #history > HISTORY then
			table.remove(history, 1)
		end
		if action == "Left" or action == "Right" then
			running = now - lastTap[action] <= DuelConfig.Combat.RunTap
			lastTap[action] = now
		end
	end
	held[action] = true
end

function Input.Release(action)
	action = ALIAS[action] or action
	if held[action] ~= nil then
		held[action] = false
	end
	if not held.Left and not held.Right then
		running = false
	end
end

-- the touch pad pushed to its edge: run (keys: a double tap)
function Input.Run()
	if held.Left or held.Right then
		running = true
	end
end

function Input.SetEnabled(on)
	enabled = on and true or false
	blockLatch = false
	if not enabled then
		for a in pairs(held) do
			held[a] = false
			pressedAt[a] = -math.huge
		end
		running = false
	end
end

function Input.History()
	return history
end

function Input.Enabled()
	return enabled
end

function Input.Move()
	return (held.Right and 1 or 0) - (held.Left and 1 or 0)
end

function Input.Held(action)
	return held[ALIAS[action] or action] == true
end

function Input.Running()
	return running and Input.Move() ~= 0
end

function Input.Take(action, window)
	action = ALIAS[action] or action
	if window >= 0.1 and Input.Device == "Touch" then
		window = math.max(window, TouchConfig.Buffer) -- (a thumb is less exact than a key)
	end
	if os.clock() - (pressedAt[action] or -math.huge) <= window then
		pressedAt[action] = -math.huge
		return true
	end
	return false
end

function Input.TakeJump(window)
	return Input.Take("Jump", window)
end
function Input.TakeAttack(window)
	return Input.Take("Light", window)
end
function Input.TakeDodge(window)
	return Input.Take("Dodge", window)
end
function Input.JumpHeld()
	return held.Jump
end
function Input.SetBlockToggle(on)
	Input.BlockToggle = on and true or false
	blockLatch = false
end
function Input.BlockHeld()
	if Input.BlockToggle then
		return blockLatch
	end
	return held.Block
end

-- bindings ------------------------------------------------------------------------------------------
local LABELS = { Space = "SPACE", LeftShift = "LSHIFT", RightShift = "RSHIFT", LeftControl = "LCTRL", RightControl = "RCTRL",
	LeftAlt = "LALT", RightAlt = "RALT", Return = "ENTER", BackSpace = "BKSP", Semicolon = ";", Quote = "'", Comma = ",",
	Period = ".", LeftBracket = "[", RightBracket = "]", BackSlash = "\\", Minus = "-", Equals = "=", Up = "UP", Down = "DOWN",
	Left = "LEFT", Right = "RIGHT", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7",
	Eight = "8", Nine = "9", Zero = "0", ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB",
	ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT", ButtonStart = "START", ButtonSelect = "BACK", DPadLeft = "D-LEFT",
	DPadRight = "D-RIGHT", DPadDown = "D-DOWN", DPadUp = "D-UP", ButtonL3 = "L3", ButtonR3 = "R3", Thumbstick2 = "RS", MouseButton1 = "CLICK", MouseButton2 = "R-CLICK" }

function Input.LabelOf(keyName)
	return LABELS[keyName] or string.upper(tostring(keyName or "?"))
end

function Input.Key(action)
	return binds.Keys[action]
end

function Input.Pad(action)
	return binds.Pad[action]
end

-- what the player is using right now; prompts follow it (Input.OnChanged fires when it changes)
Input.Device = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and "Touch" or "Keys"
local TOUCH = { Left = "LEFT", Right = "RIGHT", Up = "SWIPE UP", Down = "DOWN", Jump = "JUMP", Light = "LIGHT", Heavy = "HEAVY", Block = "BLOCK",
	Grab = "GRAB", Dodge = "DASH", Ability1 = "Q", Ability2 = "E", Ultimate = "R", Burst = "BURST", Emote = "EMOTE", Pause = "PAUSE" }

function Input.TouchName(action)
	return TOUCH[action] or string.upper(action)
end

function Input.SetDevice(d)
	if d ~= Input.Device then
		Input.Device = d
		fire()
	end
end

function Input.Label(action)
	if Input.Device == "Pad" then
		return Input.LabelOf(binds.Pad[action])
	elseif Input.Device == "Touch" then
		return TOUCH[action] or string.upper(action)
	end
	return Input.LabelOf(binds.Keys[action])
end

function Input.Binds()
	return { Keys = table.clone(binds.Keys), Pad = table.clone(binds.Pad) }
end

local function validKey(name)
	if type(name) ~= "string" or not name:match("^%w+$") or CTRL.Reserved[name] then
		return false
	end
	local ok, v = pcall(function()
		return Enum.KeyCode[name]
	end)
	return ok and v ~= nil
end

-- set an action's key. Another action already on that key: refused (returns false, that action) unless
-- force, which swaps their keys so nothing is left unbound
function Input.SetKey(action, keyName, force)
	if not CTRL.Keys[action] or not validKey(keyName) then
		return false, nil
	end
	for a, k in pairs(binds.Keys) do
		if k == keyName and a ~= action then
			if not force then
				return false, a
			end
			binds.Keys[a] = binds.Keys[action]
		end
	end
	binds.Keys[action] = keyName
	rebuild()
	fire()
	return true, nil
end

function Input.SetPad(action, buttonName)
	if not CTRL.Pad[action] or not validKey(buttonName) then
		return false
	end
	for a, k in pairs(binds.Pad) do
		if k == buttonName and a ~= action then
			binds.Pad[a] = binds.Pad[action]
		end
	end
	binds.Pad[action] = buttonName
	rebuild()
	fire()
	return true
end

function Input.ResetBinds()
	binds = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
	rebuild()
	fire()
end

-- saved bindings from the server; anything invalid or doubled keeps its default
function Input.LoadBinds(t)
	if type(t) ~= "table" then
		return
	end
	local fresh = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
	-- a layout saved under older defaults: keys the player never changed move to the new ones (once: the next
	-- save carries the new KeysVersion); keys they chose are kept
	if t.KeysVersion ~= CTRL.KeysVersion and type(t.Keys) == "table" then
		local old = CTRL.OldKeys[t.KeysVersion or 1] or {}
		local keys = {}
		for a, k in pairs(t.Keys) do
			if old[a] ~= k then
				keys[a] = k
			end
		end
		t = { Keys = keys } -- (the gamepad could never be rebound in the menu: it takes the new layout)
	end
	for _, kind in ipairs({ "Keys", "Pad" }) do
		local used = {}
		if type(t[kind]) == "table" then
			for _, a in ipairs(CTRL.Order) do
				local k = t[kind][a]
				if validKey(k) and not used[k] then
					fresh[kind][a] = k
					used[k] = a
				end
			end
		end
		-- a saved key may be another action's default: the saved one wins, and the other action takes whatever
		-- default key that leaves free
		local taken = {}
		for _, a in ipairs(CTRL.Order) do
			if used[fresh[kind][a]] == a then
				taken[fresh[kind][a]] = true
			end
		end
		local homeless = {}
		for _, a in ipairs(CTRL.Order) do
			local k = fresh[kind][a]
			if used[k] ~= a then
				if taken[k] then
					table.insert(homeless, a)
				else
					taken[k] = true
				end
			end
		end
		for _, a in ipairs(homeless) do
			for _, b in ipairs(CTRL.Order) do
				local k = (kind == "Keys" and CTRL.Keys or CTRL.Pad)[b]
				if not taken[k] then
					fresh[kind][a] = k
					taken[k] = true
					break
				end
			end
		end
	end
	binds = fresh
	rebuild()
	fire()
end

function Input.Capture(fn)
	capture = fn
end

function Input.OnChanged(fn)
	table.insert(changed, fn)
end

local function actionOf(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Light"
	elseif io.UserInputType == Enum.UserInputType.MouseButton2 then
		return "Heavy"
	end
	return byKey[io.KeyCode.Name]
end

function Input.Init()
	local function deviceOf(kind)
		if kind == Enum.UserInputType.Touch then
			Input.SetDevice("Touch")
		elseif kind == Enum.UserInputType.Gamepad1 then
			Input.SetDevice("Pad")
		elseif kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.MouseButton1 then
			Input.SetDevice("Keys")
		end
	end
	pcall(function()
		UIS.LastInputTypeChanged:Connect(deviceOf)
	end)
	UIS.InputBegan:Connect(function(io, processed)
		if capture and io.UserInputType == Enum.UserInputType.Keyboard then
			local fn = capture
			capture = nil
			fn(io.KeyCode.Name)
			return
		end
		local action = actionOf(io)
		if action and (not processed or action == "Pause") then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = actionOf(io)
		if action then
			Input.Release(action) -- always release, even if the key went down while chat had focus
		end
	end)
	-- the left stick moves too
	local stickHeld = {}
	UIS.InputChanged:Connect(function(io)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then
			local x = io.Position.X
			local y = io.Position.Y
			for a, on in pairs({ Up = y > 0.6, Down = y < -0.6 }) do
				if on then
					Input.Press(a)
				elseif stickHeld[a] then
					Input.Release(a)
				end
				stickHeld[a] = on
			end
			if x < -0.5 then
				Input.Press("Left")
			else
				Input.Release("Left")
			end
			if x > 0.5 then
				Input.Press("Right")
			else
				Input.Release("Right")
			end
		end
	end)
	-- losing window focus must not leave a key stuck down
	UIS.WindowFocusReleased:Connect(function()
		for k in pairs(held) do
			held[k] = false
		end
	end)
end

return Input
