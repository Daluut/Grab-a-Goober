--[[
	TOUCH CONTROLS  (StarterPlayerScripts.Duels.TouchControls)   phones and tablets
	On a touch screen the fight HUD gets a pad and pixel octagon buttons that press the same actions the keys do (Input.Press /
	Input.Release), so every move, combo, cancel, ability and the ultimate works the same on mobile. Places, sizes and
	timings are data: Duels.TouchConfig.
	  left thumb   the PAD, in one of two shapes (SETTINGS > TOUCH > MOVE WITH); JUMP next to it
	                 JOYSTICK  a round stick: drag to walk, push to its edge to run, pull down to crouch
	                 BUTTONS   three arrows: hold to walk, tap twice to run, DOWN to crouch; a thumb may slide over them
	  right thumb  a big LIGHT with HEAVY, BLOCK (hold), DASH, GRAB, the abilities Q / E and the ultimate R around it.
	               Swipe UP on LIGHT or HEAVY for the up attack, DOWN for the low one
	The Q / E buttons show your fighter's own icons, darken while cooling down and count the seconds; R fills with your
	meter and glows when it is ready. Several fingers at once are fine; a finger lifted anywhere always lets go.
	The player's own choices (SETTINGS > TOUCH, saved with the settings):
	  EDIT BUTTONS  TouchControls.Edit(gui, done): drag a button, make it bigger, fade them all, reset
	  SIMPLE MODE   Input.Simple: holding LIGHT keeps the combo going, abilities turn to the rival (Main.client)
	  VIBRATION     a short buzz when you hit and a longer one when you are hit

	TouchControls.Build(hud, force)   shown when the device has touch (force: always, for tests)
	TouchControls.Step(model, now)   every frame: cooldowns, meter, the BURST button, swipes, the buzz
	TouchControls.Glow = { [action] = true } | nil   buttons the tutorial wants pressed
	TouchControls.Buttons[action] -> { B, Ring, Icon, Shade, Count, Color, Held }   Buttons.Pad is the pad (.Knob)
	TouchControls.Load(t)   { Buttons, Opacity, Simple, Haptics, Arrows } from the settings    TouchControls.Snapshot() -> t
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local TouchConfig = require(RS.Duels:WaitForChild("TouchConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local TouchControls = { Buttons = {}, Mine = {}, Opacity = TouchConfig.Opacity.Default, Haptics = true, Arrows = false, Editing = nil }
local C = Kit.C
local PAD = TouchConfig.Pad
local laidFor = nil

local function isPress(io)
	return io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1
end

local function setIcon(btn, kind)
	if btn.Kind == kind then
		return
	end
	if btn.Icon then
		btn.Icon:Destroy()
	end
	btn.Icon = Kit.icon(btn.B, kind, btn.Color, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.42, 0.42), ZIndex = 4 })
	for _, px in ipairs(btn.Icon:GetChildren()) do
		if px:IsA("GuiObject") then
			px.ZIndex = 4
		end
	end
	btn.Kind = kind
end

-- WHERE THINGS ARE ---------------------------------------------------------------------------------------------
local function unit()
	local a = TouchControls.Root.AbsoluteSize
	return math.clamp(math.min(a.Y, a.X / TouchConfig.WideShare), TouchConfig.MinUnit, TouchConfig.MaxUnit), a
end

local function spotOf(id)
	local e, own = TouchConfig.Buttons[id], TouchControls.Mine[id]
	return own and own.X or e.X, own and own.Y or e.Y, e.D * (own and own.S or 1), e.Side
end

function TouchControls.Layout(force)
	local root = TouchControls.Root
	if not root then
		return
	end
	local a = root.AbsoluteSize
	if a.X <= 0 or (not force and laidFor == a) then
		return
	end
	laidFor = a
	local u = unit()
	for id, btn in pairs(TouchControls.Buttons) do
		local x, y, d, side = spotOf(id)
		local px = math.floor(d * u + 0.5)
		local cx = side == "L" and x * u or a.X - x * u
		local cy = a.Y - y * u
		-- (a layout made on another screen still ends up whole on this one)
		cx, cy = math.clamp(cx, px / 2, math.max(px / 2, a.X - px / 2)), math.clamp(cy, px / 2, math.max(px / 2, a.Y - px / 2))
		btn.B.Position = UDim2.fromOffset(math.floor(cx + 0.5), math.floor(cy + 0.5))
		btn.B.Size = UDim2.fromOffset(px, px)
		btn.Px = px
		if btn.Label then
			btn.Label.TextSize = math.max(TouchConfig.MinText, math.floor(u * TouchConfig.Text))
			btn.Count.TextSize = math.max(18, math.floor(px * 0.36))
		end
	end
end

-- THE PAD'S TWO SHAPES ------------------------------------------------------------------------------------------
-- a disc of n rows of pixels: a fill and a ring one pixel wide. -> { Fill = {...}, Rim = {...} }
local function disc(parent, n, z)
	local half, out = {}, { Fill = {}, Rim = {} }
	for y = 1, n do
		local dy = y - (n + 1) / 2
		half[y] = math.floor(math.sqrt((n / 2) ^ 2 - dy * dy) + 0.3)
	end
	local function bar(list, x, y, w)
		table.insert(list, Kit.make("Frame", { Name = "Px", Position = UDim2.fromScale(x / n, (y - 1) / n), Size = UDim2.fromScale(w / n, 1 / n), ZIndex = z }, parent))
	end
	for y = 1, n do
		local h = half[y]
		local inner = math.min(half[y - 1] or 0, half[y + 1] or 0, h - 1) -- (the ring closes over the steps)
		local x = n / 2 - h
		if inner <= 0 then
			bar(out.Rim, x, y, 2 * h)
		else
			bar(out.Rim, x, y, h - inner)
			bar(out.Fill, n / 2 - inner, y, 2 * inner)
			bar(out.Rim, n / 2 + inner, y, h - inner)
		end
	end
	return out
end

-- the arrows: { action, icon, place in the pad }
local KEYS = { { "Left", "Left", 0, 0.02 }, { "Right", "Arrow", 0.54, 0.02 }, { "Down", "Down", 0.27, 0.54 } }

local function buildPad(btn)
	local b = btn.B
	b:SetAttribute("NoSkin", true)
	b.BackgroundTransparency = 1
	btn.Ring.Enabled = false
	local stick = Kit.make("Frame", { Name = "Stick", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, b)
	btn.Base = disc(stick, 30, 2)
	for _, a in ipairs({ { "Left", 0.12, 0.5 }, { "Arrow", 0.88, 0.5 }, { "Down", 0.5, 0.88 } }) do
		Kit.icon(stick, a[1], C.Dim, { Name = "Arrow" .. a[1], AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(a[2], a[3]), Size = UDim2.fromScale(0.12, 0.12), ZIndex = 3 })
	end
	btn.Knob = Kit.make("Frame", { Name = "Knob", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.46), ZIndex = 4 }, stick)
	btn.Top = disc(btn.Knob, 14, 4)
	local keys = Kit.make("Frame", { Name = "Keys", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, b)
	btn.Keys = {}
	for _, k in ipairs(KEYS) do
		local f = Kit.make("Frame", { Name = "Key_" .. k[1], BackgroundColor3 = C.Ink, Position = UDim2.fromScale(k[3], k[4]), Size = UDim2.fromScale(0.46, 0.46), ZIndex = 2 }, keys)
		local ring = Kit.make("UIStroke", { Name = "Ring", Color = C.Paper, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
		Kit.Theme.Octagon(f, ring)
		btn.Keys[k[1]] = { F = f, Ring = ring, Icon = Kit.icon(f, k[2], C.Paper, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), ZIndex = 4 }) }
	end
	btn.Stick, btn.KeyBox = stick, keys
end

local function lookPad(btn)
	local on, o = next(btn.Held) ~= nil, TouchControls.Opacity
	local arrows = TouchControls.Arrows
	btn.Stick.Visible, btn.KeyBox.Visible = not arrows, arrows
	local ring = btn.Ring.Color
	local function paint(list, color, clear)
		for _, px in ipairs(list) do
			px.BackgroundColor3, px.BackgroundTransparency = color, clear
		end
	end
	paint(btn.Base.Fill, C.Ink, 1 - 0.6 * o)
	paint(btn.Base.Rim, ring, on and 0 or 1 - o)
	paint(btn.Top.Fill, on and C.Gold or C.Paper, on and 0 or 0.9 - 0.8 * o)
	paint(btn.Top.Rim, C.Ink, 0.1)
	for a, k in pairs(btn.Keys) do
		local down = btn.On[a] == true
		k.F.BackgroundColor3 = down and C.Paper or C.Ink
		k.F.BackgroundTransparency = down and 0.15 or 1 - 0.75 * o
		k.Ring.Color, k.Ring.Transparency, k.Ring.Thickness = ring, down and 0 or 1 - o, btn.Ring.Thickness
		Kit.tint(k.Icon, down and C.Ink or C.Paper)
	end
end

-- LOOK ------------------------------------------------------------------------------------------------------------
local function look(btn)
	if btn.Knob then
		return lookPad(btn)
	end
	local on = next(btn.Held) ~= nil
	local o = TouchControls.Opacity
	btn.Scale.Scale = on and 0.88 or 1
	btn.B.BackgroundColor3 = on and btn.Color or C.Ink
	btn.B.BackgroundTransparency = on and 0.15 or 1 - 0.75 * o
	btn.Ring.Transparency = on and 0 or 1 - o
	if btn.Icon then
		Kit.tint(btn.Icon, on and C.Ink or btn.Color)
	end
	if btn.Label then
		btn.Label.TextColor3 = on and C.Ink or C.Paper
		btn.Label.TextTransparency = on and 0 or math.clamp(0.9 - o, 0, 0.5)
	end
end

local function lookAll()
	for _, btn in pairs(TouchControls.Buttons) do
		look(btn)
	end
end

-- the pad's shape: true = three arrow buttons, false = the joystick
function TouchControls.SetArrows(on)
	TouchControls.ReleaseAll()
	TouchControls.Arrows = on == true
	lookAll()
end

-- THE PAD -------------------------------------------------------------------------------------------------------------
local PAD_ACTIONS = { "Left", "Right", "Down" }
local function steer(btn, pos)
	local want = {}
	local run = false
	local dx, dy = 0, 0
	if pos then
		local c = btn.B.AbsolutePosition + btn.B.AbsoluteSize / 2
		local r = math.max(1, btn.B.AbsoluteSize.X / 2)
		dx, dy = (pos.X - c.X) / r, (pos.Y - c.Y) / r
		local len = math.sqrt(dx * dx + dy * dy)
		if len > 1 then
			dx, dy = dx / len, dy / len
		end
		if TouchControls.Arrows then -- the arrow under the thumb
			if dy > PAD.Row and math.abs(dx) < 0.5 then
				want.Down = true
			elseif dx < 0 then
				want.Left = true
			else
				want.Right = true
			end
		-- pulled mostly down: crouch, and stand still
		elseif dy > PAD.Down and math.abs(dx) < dy then
			want.Down = true
		elseif dx < -PAD.Dead then
			want.Left = true
		elseif dx > PAD.Dead then
			want.Right = true
		end
		run = not TouchControls.Arrows and math.abs(dx) >= PAD.Run -- (arrows: tap twice, as on a keyboard)
	end
	for _, a in ipairs(PAD_ACTIONS) do
		if want[a] ~= (btn.On[a] or nil) then
			btn.On[a] = want[a]
			if want[a] then
				Input.Press(a)
			else
				Input.Release(a)
			end
		end
	end
	if run then
		Input.Run()
	end
	btn.Knob.Position = UDim2.fromScale(0.5 + dx * 0.3, 0.5 + dy * 0.3)
	if TouchControls.Arrows then
		lookPad(btn)
	end
end

-- PRESSING ---------------------------------------------------------------------------------------------------------------
-- a swipe button (LIGHT, HEAVY): dir "Up" | "Down" | nil; the direction counts as held for a moment
local function fire(btn, dir)
	btn.Wait = nil
	if dir then
		Input.Press(dir)
		local at = os.clock()
		btn.DirAt = at
		btn.Dir = dir
	end
	Input.Press(btn.Action)
end

local function endDir(btn)
	if btn.Dir then
		Input.Release(btn.Dir)
		btn.Dir = nil
	end
end

local function hold(btn, io)
	local was = next(btn.Held) ~= nil
	btn.Held[io] = true
	if btn.Knob then
		btn.Finger = io
		steer(btn, io.Position)
	elseif not was then
		if btn.Swipe then
			endDir(btn)
			btn.Wait = { Io = io, At = os.clock(), X = io.Position.X, Y = io.Position.Y }
		else
			Input.Press(btn.Action)
		end
	end
	look(btn)
end

local function letGo(btn, io)
	if not btn.Held[io] then
		return
	end
	btn.Held[io] = nil
	if btn.Knob then
		if btn.Finger == io then
			btn.Finger = next(btn.Held)
			steer(btn, btn.Finger and btn.Finger.Position)
		end
	elseif next(btn.Held) == nil then
		if btn.Wait then -- a quick tap: it never moved
			fire(btn)
		end
		Input.Release(btn.Action)
	end
	look(btn)
end

local function make(root, id)
	local e = TouchConfig.Buttons[id]
	local color = C[e.Color] or C.Paper
	local b = Kit.make("TextButton", { Name = "Touch_" .. id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0.5), Visible = not e.Hidden, ZIndex = 2 }, root)
	local scale = Kit.make("UIScale", { Scale = 1 }, b)
	local ring = Kit.make("UIStroke", { Name = "Ring", Color = color, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	if id ~= "Pad" then
		Kit.Theme.Octagon(b, ring)
	end
	local btn = { Action = id, B = b, Ring = ring, Scale = scale, Color = color, Held = {}, Swipe = e.Swipe }
	if id == "Pad" then
		btn.On = {}
		buildPad(btn)
		ring:GetPropertyChangedSignal("Color"):Connect(function()
			lookPad(btn)
		end)
	else
		-- the dark sweep that covers a cooling-down ability (or the empty part of the R meter), from the top
		local sweep = Kit.make("Frame", { Name = "Sweep", BackgroundTransparency = 1, Position = UDim2.fromScale(0.09, 0.09), Size = UDim2.fromScale(0.82, 0.82), ZIndex = 5 }, b)
		btn.Shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0), ZIndex = 5 }, sweep)
		btn.Label = Kit.prose(b, { TextXAlignment = Enum.TextXAlignment.Center, Name = "Label", Text = e.Text, TextScaled = false, TextWrapped = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.98, 0.26), ZIndex = 6, TextStrokeTransparency = 0.3, TextStrokeColor3 = C.Ink })
		btn.Count = Kit.text(b, { Name = "Count", Text = "", TextScaled = false, TextWrapped = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.5), ZIndex = 7, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		setIcon(btn, e.Icon)
	end
	b.InputBegan:Connect(function(io)
		if not isPress(io) then
			return
		end
		if TouchControls.Editing then
			TouchControls.Editing.Pick(btn, io)
		else
			hold(btn, io)
		end
	end)
	b.InputEnded:Connect(function(io)
		if not btn.Knob then -- (the pad keeps the thumb when it slides off)
			letGo(btn, io)
		end
	end)
	TouchControls.Buttons[id] = btn
end

-- a finger lifted anywhere lets go of every button it held; moved, it steers the pad and shows a swipe
local hooked = false
local function hookGlobal()
	if hooked then
		return
	end
	hooked = true
	-- a thumb that comes down just outside the pad still takes it
	UIS.InputBegan:Connect(function(io)
		local pad = TouchControls.Buttons.Pad
		if io.UserInputType ~= Enum.UserInputType.Touch or TouchControls.Editing or not (pad and TouchControls.Root.Visible and Input.Enabled()) or next(pad.Held) then
			return
		end
		local c = pad.B.AbsolutePosition + pad.B.AbsoluteSize / 2
		local dx, dy = io.Position.X - c.X, io.Position.Y - c.Y
		if dx * dx + dy * dy <= (pad.B.AbsoluteSize.X / 2 * PAD.Reach) ^ 2 then
			for _, btn in pairs(TouchControls.Buttons) do
				if btn ~= pad and btn.Held[io] then
					return
				end
			end
			hold(pad, io)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		if TouchControls.Editing then
			TouchControls.Editing.Drop(io)
		end
		for _, btn in pairs(TouchControls.Buttons) do
			letGo(btn, io)
		end
	end)
	UIS.InputChanged:Connect(function(io)
		if TouchControls.Editing then
			TouchControls.Editing.Drag(io)
			return
		end
		if io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		for _, btn in pairs(TouchControls.Buttons) do
			if btn.Knob and btn.Finger == io then
				steer(btn, io.Position)
			elseif btn.Wait and btn.Wait.Io == io then
				local dx, dy = io.Position.X - btn.Wait.X, io.Position.Y - btn.Wait.Y
				if math.abs(dy) >= TouchConfig.SwipeMove * unit() and math.abs(dy) > math.abs(dx) then
					fire(btn, dy < 0 and "Up" or "Down")
				end
			end
		end
	end)
end

function TouchControls.Build(hud, force)
	local root = Kit.make("Frame", { Name = "Touch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = force or UIS.TouchEnabled }, hud)
	TouchControls.Root = root
	TouchControls.Hud = hud
	for _, id in ipairs(TouchConfig.Order) do
		make(root, id)
	end
	lookAll()
	TouchControls.Layout(true)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		TouchControls.Layout()
	end)
	hookGlobal()
	return root
end

-- the fight is over or a menu is up: nothing stays held
function TouchControls.ReleaseAll()
	for _, btn in pairs(TouchControls.Buttons) do
		btn.Wait = nil
		endDir(btn)
		for io in pairs(btn.Held) do
			letGo(btn, io)
		end
	end
end

-- VIBRATION ----------------------------------------------------------------------------------------------------------------
local buzzers = {}
local function buzz(kind)
	if not TouchControls.Haptics then
		return
	end
	pcall(function()
		if not buzzers[kind] then
			local h = Instance.new("HapticEffect")
			h.Name = "Duel" .. kind
			h.Type = Enum.HapticEffectType[kind]
			h.Parent = workspace
			buzzers[kind] = h
		end
		buzzers[kind]:Play()
	end)
	TouchControls.Buzzed = kind
end
TouchControls.Buzz = buzz

-- EVERY FRAME ---------------------------------------------------------------------------------------------------------------------
local seen = {}
function TouchControls.Step(model, now)
	now = now or os.clock()
	local clock = os.clock()
	for _, btn in pairs(TouchControls.Buttons) do
		if btn.Wait and clock - btn.Wait.At >= TouchConfig.SwipeWait then
			fire(btn)
		end
		if btn.Dir and clock - btn.DirAt >= TouchConfig.SwipeHold then
			endDir(btn)
		end
	end
	if not model then
		return
	end
	-- the buzz: we hit someone / we were hit (gamepads too)
	if Input.Device ~= "Keys" then
		local hp, hit = model:GetAttribute("Health") or 0, model:GetAttribute("HitConfirmAt") or 0
		if seen.Model == model then
			if hp < (seen.Hp or 0) then
				buzz("GameplayExplosion")
			elseif hit > (seen.Hit or 0) then
				buzz("GameplayCollision")
			end
		end
		seen.Model, seen.Hp, seen.Hit = model, hp, hit
	end
	if not (TouchControls.Root and TouchControls.Root.Visible) then
		return
	end
	TouchControls.Layout()
	-- SIMPLE MODE: holding LIGHT keeps pressing it
	local light = TouchControls.Buttons.Light
	if Input.Simple and next(light.Held) and not light.Wait and clock >= (light.Again or 0) then
		light.Again = clock + TouchConfig.Repeat
		Input.Release("Light")
		Input.Press("Light")
	end
	-- the tutorial's glow: the button to press now has a thick pulsing ring
	local glow = TouchControls.Glow
	for action, btn in pairs(TouchControls.Buttons) do
		local on = glow ~= nil and (glow[action] == true or (btn.Knob ~= nil and (glow.Left or glow.Right or glow.Down or glow.Up) == true))
		if on or btn.Glowing then
			btn.Glowing = on
			btn.Ring.Color = on and C.Paper:Lerp(C.Gold, (math.sin(now * 7) + 1) / 2) or btn.Color
			btn.Ring.Thickness = on and 6 or 3
		end
	end
	local t = DuelConfig.Now()
	local fid = model:GetAttribute("FighterId") or 1
	-- Q / E: this fighter's own icons; a dark sweep and the seconds left while cooling down
	for i = 1, 2 do
		local btn = TouchControls.Buttons["Ability" .. i]
		local name = Moves.Special(fid, i)
		local m = Moves.Get(name or "")
		setIcon(btn, (Moves.Icon(name)))
		local left = math.max(0, (model:GetAttribute("Cd" .. i) or 0) - t)
		local total = (m and m.Cooldown) or 3.5
		btn.Shade.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
		btn.Count.Text = left > 0.05 and tostring(math.ceil(left)) or ""
		btn.Label.Visible = left <= 0.05
	end
	-- BURST: only while it can be used
	local bu = TouchControls.Buttons.Burst
	local can = model:GetAttribute("Action") == "hurt" and not model:GetAttribute("BurstUsed") and (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.Burst.Meter
	bu.B.Visible = can or TouchControls.Editing ~= nil
	if not can then
		for io in pairs(bu.Held) do
			letGo(bu, io)
		end
	end
	-- EMOTE: opens the emote wheel (shown while there is anything on it)
	local lp = game:GetService("Players").LocalPlayer
	TouchControls.Buttons.Emote.B.Visible = TouchControls.Editing ~= nil or (lp ~= nil and (lp:GetAttribute("EmoteWheel") or "") ~= "")
	-- R: the empty part of the meter darkens it; full, the ring pulses gold to red
	local u = TouchControls.Buttons.Ultimate
	local meter = math.clamp((model:GetAttribute("Meter") or 0) / DuelConfig.Combat.MeterMax, 0, 1)
	u.Shade.Size = UDim2.fromScale(1, 1 - meter)
	if meter >= 1 then
		local k = (math.sin(now * 6) + 1) / 2
		u.Ring.Color = C.Gold:Lerp(C.Red, k)
		u.Ring.Thickness = 4 + 2 * k
		u.Label.Text = "READY"
	elseif not u.Glowing then
		u.Ring.Color = u.Color
		u.Ring.Thickness = 3
		u.Label.Text = "R"
	end
end

-- SAVED WITH THE SETTINGS ----------------------------------------------------------------------------------------------------
function TouchControls.Snapshot()
	return { Buttons = TouchConfig.Clean(TouchControls.Mine), Opacity = TouchControls.Opacity, Simple = Input.Simple == true, Haptics = TouchControls.Haptics, Arrows = TouchControls.Arrows }
end

function TouchControls.Load(t)
	if type(t) ~= "table" then
		return
	end
	TouchControls.Mine = TouchConfig.Clean(t.Buttons)
	if type(t.Opacity) == "number" and t.Opacity == t.Opacity then
		TouchControls.Opacity = math.clamp(t.Opacity, TouchConfig.Opacity.Min, TouchConfig.Opacity.Max)
	end
	if type(t.Simple) == "boolean" then
		Input.Simple = t.Simple
	end
	if type(t.Haptics) == "boolean" then
		TouchControls.Haptics = t.Haptics
	end
	if type(t.Arrows) == "boolean" then
		TouchControls.Arrows = t.Arrows
	end
	lookAll()
	TouchControls.Layout(true)
end

-- THE EDITOR -------------------------------------------------------------------------------------------------------------------------
local OVER = 60 -- while they are edited the buttons are drawn over the sheet
local function lift(by)
	for _, d in ipairs(TouchControls.Root:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex += by
		end
	end
end
-- the real buttons over a dark sheet: drag one to move it, SIZE changes the last one touched, FADE changes them all.
-- done(saved) is called when it closes
function TouchControls.Edit(gui, done)
	if TouchControls.Editing then
		return
	end
	TouchControls.ReleaseAll()
	local root = TouchControls.Root
	local was = { Parent = root.Parent, Visible = root.Visible, Mine = table.clone(TouchControls.Mine), Opacity = TouchControls.Opacity }
	local sheet = Kit.make("TextButton", { Name = "TouchEditor", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, Size = UDim2.fromScale(1, 1) }, gui)
	sheet:SetAttribute("Cover", true)
	local ed = { Sheet = sheet, Sel = "Light" }
	TouchControls.Editing = ed
	local say = Kit.text(sheet, { Name = "Say", Text = "DRAG A BUTTON TO MOVE IT", TextScaled = false, TextSize = 14, TextColor3 = C.Gold, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(420, 18) })
	local function mark()
		for id, btn in pairs(TouchControls.Buttons) do
			btn.Ring.Color = id == ed.Sel and C.Gold or btn.Color
			btn.Ring.Thickness = id == ed.Sel and 6 or 3
		end
		local s = TouchControls.Mine[ed.Sel] and TouchControls.Mine[ed.Sel].S or 1
		say.Text = (ed.Sel == "Pad" and "MOVE PAD" or Input.TouchName(ed.Sel)) .. "  SIZE " .. math.floor(s * 100 + 0.5) .. "%   FADE " .. math.floor(TouchControls.Opacity * 100 + 0.5) .. "%"
	end
	local function own(id)
		local x, y = spotOf(id)
		TouchControls.Mine[id] = TouchControls.Mine[id] or { X = x, Y = y, S = 1 }
		return TouchControls.Mine[id]
	end
	function ed.Pick(btn, io)
		ed.Sel, ed.Io = btn.Action, io
		local c = btn.B.AbsolutePosition + btn.B.AbsoluteSize / 2
		ed.Dx, ed.Dy = c.X - io.Position.X, c.Y - io.Position.Y
		mark()
	end
	function ed.Drag(io)
		local same = ed.Io == io or (ed.Io and ed.Io.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseMovement)
		if not same then
			return
		end
		local u, a = unit()
		local e = own(ed.Sel)
		local p0 = root.AbsolutePosition
		local x, y = io.Position.X + ed.Dx - p0.X, io.Position.Y + ed.Dy - p0.Y
		local r = TouchControls.Buttons[ed.Sel].Px / 2
		x, y = math.clamp(x, r, a.X - r), math.clamp(y, r, a.Y - r)
		e.X = (TouchConfig.Buttons[ed.Sel].Side == "L" and x or a.X - x) / u
		e.Y = (a.Y - y) / u
		TouchControls.Layout(true)
	end
	function ed.Drop(io)
		if ed.Io == io then
			ed.Io = nil
		end
	end
	function ed.Size(by)
		local e = own(ed.Sel)
		e.S = math.clamp(math.floor((e.S + by) * 10 + 0.5) / 10, TouchConfig.Scale.Min, TouchConfig.Scale.Max)
		TouchControls.Layout(true)
		mark()
	end
	function ed.Fade(by)
		local O = TouchConfig.Opacity
		TouchControls.Opacity = math.clamp(math.floor((TouchControls.Opacity + by) * 10 + 0.5) / 10, O.Min, O.Max)
		lookAll()
		mark()
	end
	function ed.Reset()
		TouchControls.Mine = {}
		TouchControls.Opacity = TouchConfig.Opacity.Default
		TouchControls.Layout(true)
		lookAll()
		mark()
	end
	function ed.Close(save)
		TouchControls.Editing = nil
		if not save then
			TouchControls.Mine, TouchControls.Opacity = was.Mine, was.Opacity
		end
		root.Parent, root.Visible = was.Parent, was.Visible
		sheet:Destroy()
		lift(-OVER)
		for _, btn in pairs(TouchControls.Buttons) do
			btn.Ring.Color, btn.Ring.Thickness = btn.Color, 3
		end
		lookAll()
		TouchControls.Layout(true)
		if done then
			done(save)
		end
	end
	local S, O = TouchConfig.Scale.Step, TouchConfig.Opacity.Step
	local list = {
		{ "SIZEDOWN", "SIZE-", C.Navy, function() ed.Size(-S) end }, { "SIZEUP", "SIZE+", C.Navy, function() ed.Size(S) end },
		{ "FADEDOWN", "FADE-", C.Navy, function() ed.Fade(-O) end }, { "FADEUP", "FADE+", C.Navy, function() ed.Fade(O) end },
		{ "RESET", "RESET", C.Plum, ed.Reset }, { "CANCEL", "CANCEL", C.Coal, function() ed.Close(false) end }, { "SAVE", "SAVE", C.Red, function() ed.Close(true) end },
	}
	local W, GAP = 86, 2
	for i, b in ipairs(list) do
		local x = (i - 1) * (W + GAP) - (#list * (W + GAP) - GAP) / 2
		local btn = Kit.make("TextButton", { Name = "Btn_" .. b[1], Text = "", BackgroundColor3 = b[3], Position = UDim2.new(0.5, x, 0, 4), Size = UDim2.fromOffset(W, 48) }, sheet)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
		Kit.text(btn, { Name = "Label", Text = b[2], TextScaled = false, TextSize = 14, Size = UDim2.fromScale(1, 1) })
		btn.Activated:Connect(function()
			UISound.Play("Select")
			b[4]()
		end)
	end
	Kit.raise(sheet, 50)
	root.Parent, root.Visible = sheet, true
	lift(OVER)
	for id, btn in pairs(TouchControls.Buttons) do
		if TouchConfig.Buttons[id].Hidden then
			btn.B.Visible = true
		end
	end
	TouchControls.Layout(true)
	mark()
	return ed
end

return TouchControls
