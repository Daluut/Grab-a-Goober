--[[
	TOUCH CONTROLS  (StarterPlayerScripts.Duels.TouchControls)   phones and tablets
	On a touch screen the fight HUD gets round buttons that press the same actions the keys do (Input.Press /
	Input.Release), so every move, combo, cancel, special and the ultimate works the same on mobile.
	  left thumb   LEFT / RIGHT (double-tap to run), DOWN (crouch), and JUMP above them. A thumb can slide
	               from one arrow to another without lifting (like a d-pad)
	  right thumb  a big LIGHT button with HEAVY, GUARD (hold), DASH, SKILL 1 / 2, ULT and GRAB around it
	Every button: a see-through disc with a ring in its colour, a pixel icon and a small name; pressed, it
	shrinks a little and fills with its colour. SKILL buttons show your fighter's own skill icons, darken
	while cooling down and count the seconds; the ULT ring fills with your meter and pulses when it is full.
	Several fingers at once are fine (each button tracks its own touches); a finger lifted anywhere, even off
	the button, always lets go.

	TouchControls.Build(hud, force)   shown when the device has touch (force: always, for tests)
	TouchControls.Step(model, now)   every frame: cooldowns, meter, the BURST button, skill icons
	TouchControls.Glow = { [action] = true } | nil   buttons the tutorial wants pressed
	TouchControls.Buttons[action] -> { B, Ring, Icon, Shade, Count, Color, Held }
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))

local TouchControls = { Buttons = {} }
local C = Kit.C

-- Layout: every button is a circle placed by its centre, d = its width as a share of the cluster;
-- aspect = the cluster's width / height. The boxes never overlap (checked by the tests).
-- { action, label, x, y, d, colour, hidden at start }
TouchControls.MoveAspect = 1.25
TouchControls.ActAspect = 1.15
TouchControls.MoveLayout = {
	{ "Left", "", 0.17, 0.70, 0.28 },
	{ "Right", "", 0.63, 0.70, 0.28 },
	{ "Down", "", 0.40, 0.90, 0.16 },
	{ "Jump", "JUMP", 0.40, 0.26, 0.28, "Cyan" },
	-- shown only while an emote is equipped (SHOP > EMOTES)
	{ "Emote", "EMOTE", 0.12, 0.24, 0.16, "Gold", true },
}
TouchControls.ActLayout = {
	{ "Light", "LIGHT", 0.76, 0.68, 0.30, "Red" },
	{ "Heavy", "HEAVY", 0.47, 0.80, 0.20, "Gold" },
	{ "Block", "GUARD", 0.24, 0.84, 0.18, "Cyan" },
	{ "Dodge", "DASH", 0.50, 0.50, 0.18, "Paper" },
	{ "Ability1", "SKILL 1", 0.62, 0.24, 0.18, "Cyan" },
	{ "Ability2", "SKILL 2", 0.88, 0.24, 0.18, "Cyan" },
	{ "Ultimate", "ULT", 0.36, 0.24, 0.20, "Gold" },
	{ "Grab", "GRAB", 0.22, 0.53, 0.18, "Paper" },
	-- shown only while a burst is possible (being hit, enough meter, not used this match)
	{ "Burst", "BURST", 0.12, 0.24, 0.16, "Red", true },
}
TouchControls.Icons = {
	Left = "Left", Right = "Arrow", Down = "Down", Jump = "Up",
	Light = "Fist", Heavy = "Heavy", Block = "Shield", Dodge = "Dash",
	Ability1 = "Dash", Ability2 = "Wave", Ultimate = "Star", Grab = "Grab", Burst = "Burst", Emote = "Wave",
}
local MOVE = { Left = true, Right = true, Down = true }

local function setIcon(btn, kind)
	if btn.Kind == kind then
		return
	end
	if btn.Icon then
		btn.Icon:Destroy()
	end
	local big = btn.Label.Text == ""
	btn.Icon = Kit.icon(btn.B, kind, btn.Color, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, big and 0.5 or 0.4),
		Size = UDim2.fromScale(big and 0.46 or 0.36, big and 0.46 or 0.36),
		ZIndex = 4,
	})
	for _, px in ipairs(btn.Icon:GetChildren()) do
		if px:IsA("GuiObject") then
			px.ZIndex = 4
		end
	end
	btn.Kind = kind
end

-- pressed or let go: the look follows
local function look(btn)
	local on = next(btn.Held) ~= nil
	btn.Scale.Scale = on and 0.88 or 1
	btn.B.BackgroundColor3 = on and btn.Color or C.Ink
	btn.B.BackgroundTransparency = on and 0.15 or 0.45
	btn.Ring.Transparency = on and 0 or 0.15
	if btn.Icon then
		Kit.tint(btn.Icon, on and C.Ink or btn.Color)
	end
	btn.Label.TextColor3 = on and C.Ink or C.Paper
end

local function hold(btn, io)
	local was = next(btn.Held) ~= nil
	btn.Held[io] = true
	if not was then
		Input.Press(btn.Action)
	end
	look(btn)
end

local function letGo(btn, io)
	if not btn.Held[io] then
		return
	end
	btn.Held[io] = nil
	if next(btn.Held) == nil then
		Input.Release(btn.Action)
	end
	look(btn)
end

local function pad(parent, e, aspect)
	local action, label, x, y, d = e[1], e[2], e[3], e[4], e[5]
	local color = C[e[6] or "Paper"] or C.Paper
	local b = Kit.make("TextButton", {
		Name = "Touch_" .. action,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.45,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(d, d * aspect),
		Visible = not e[7],
		ZIndex = 2,
	}, parent)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, b)
	local scale = Kit.make("UIScale", { Scale = 1 }, b)
	local ring = Kit.make("UIStroke", { Name = "Ring", Color = color, Thickness = 3, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	-- the dark sweep that covers a cooling-down skill (or the empty part of the ULT meter), from the top
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0), ZIndex = 5 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shade)
	local lbl = Kit.text(b, { Name = "Label", Text = label, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromScale(0.74, 0.17), ZIndex = 6, TextStrokeTransparency = 0.3, TextStrokeColor3 = C.Ink })
	Kit.cap(lbl, 18)
	local count = Kit.text(b, { Name = "Count", Text = "", TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.3), ZIndex = 7, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local btn = { Action = action, B = b, Ring = ring, Shade = shade, Label = lbl, Count = count, Scale = scale, Color = color, Held = {}, Move = MOVE[action] }
	setIcon(btn, TouchControls.Icons[action] or "Star")
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			hold(btn, io)
		end
	end)
	b.InputEnded:Connect(function(io)
		letGo(btn, io)
	end)
	TouchControls.Buttons[action] = btn
	look(btn)
	return b
end

-- is a screen point inside a button's circle?
local function over(btn, pos)
	local b = btn.B
	if not b.Visible then
		return false
	end
	local c = b.AbsolutePosition + b.AbsoluteSize / 2
	local r = math.min(b.AbsoluteSize.X, b.AbsoluteSize.Y) / 2
	local dx, dy = pos.X - c.X, pos.Y - c.Y
	return dx * dx + dy * dy <= (r * 1.1) ^ 2
end

-- a finger lifted anywhere lets go of every button it held; a thumb sliding over the arrows changes direction
local hooked = false
local function hookGlobal()
	if hooked then
		return
	end
	hooked = true
	UIS.InputEnded:Connect(function(io)
		for _, btn in pairs(TouchControls.Buttons) do
			letGo(btn, io)
		end
	end)
	UIS.InputChanged:Connect(function(io)
		if io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local from, to
		for _, btn in pairs(TouchControls.Buttons) do
			if btn.Move then
				if btn.Held[io] then
					from = btn
				elseif over(btn, io.Position) then
					to = btn
				end
			end
		end
		if from and to then
			letGo(from, io)
			hold(to, io)
		end
	end)
end

function TouchControls.Build(hud, force)
	local root = Kit.make("Frame", { Name = "Touch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = force or UIS.TouchEnabled }, hud)
	TouchControls.Root = root
	local left = Kit.make("Frame", { Name = "Move", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromScale(0.3, 0.42) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.MoveAspect }, left)
	for _, e in TouchControls.MoveLayout do
		pad(left, e, TouchControls.MoveAspect)
	end
	local right = Kit.make("Frame", { Name = "Act", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromScale(0.34, 0.5) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.ActAspect }, right)
	for _, e in TouchControls.ActLayout do
		pad(right, e, TouchControls.ActAspect)
	end
	hookGlobal()
	return root
end

-- the fight is over or a menu is up: nothing stays held
function TouchControls.ReleaseAll()
	for _, btn in pairs(TouchControls.Buttons) do
		for io in pairs(btn.Held) do
			letGo(btn, io)
		end
	end
end

function TouchControls.Step(model, now)
	if not (TouchControls.Root and TouchControls.Root.Visible and model) then
		return
	end
	now = now or os.clock()
	-- the tutorial's glow: the button to press now has a thick pulsing ring
	for action, btn in pairs(TouchControls.Buttons) do
		local on = TouchControls.Glow ~= nil and TouchControls.Glow[action] == true
		if on or btn.Glowing then
			btn.Glowing = on
			btn.Ring.Color = on and C.Paper:Lerp(C.Gold, (math.sin(now * 7) + 1) / 2) or btn.Color
			btn.Ring.Thickness = on and 6 or 3
		end
	end
	local t = DuelConfig.Now()
	local fid = model:GetAttribute("FighterId") or 1
	-- SKILLS: this fighter's own icons; a dark sweep and the seconds left while cooling down
	for i = 1, 2 do
		local btn = TouchControls.Buttons["Ability" .. i]
		local name = Moves.Special(fid, i)
		local m = Moves.Get(name or "")
		setIcon(btn, name or "Star")
		local left = math.max(0, (model:GetAttribute("Cd" .. i) or 0) - t)
		local total = (m and m.Cooldown) or 3.5
		btn.Shade.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
		btn.Count.Text = left > 0.05 and tostring(math.ceil(left)) or ""
		btn.Label.Visible = left <= 0.05
	end
	-- BURST: only while it can be used
	local bu = TouchControls.Buttons.Burst
	if bu then
		local can = model:GetAttribute("Action") == "hurt" and not model:GetAttribute("BurstUsed") and (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.Burst.Meter
		bu.B.Visible = can
		if not can then
			for io in pairs(bu.Held) do
				letGo(bu, io)
			end
		end
	end
	-- EMOTE: opens the emote wheel (shown while there is anything on it)
	local em = TouchControls.Buttons.Emote
	if em then
		local lp = game:GetService("Players").LocalPlayer
		em.B.Visible = lp ~= nil and (lp:GetAttribute("EmoteWheel") or "") ~= ""
	end
	-- ULT: the empty part of the meter darkens it; full, the ring pulses gold to red and the disc lights up
	local u = TouchControls.Buttons.Ultimate
	local meter = math.clamp((model:GetAttribute("Meter") or 0) / DuelConfig.Combat.MeterMax, 0, 1)
	u.Shade.Size = UDim2.fromScale(1, 1 - meter)
	if meter >= 1 then
		local k = (math.sin(now * 6) + 1) / 2
		u.Ring.Color = C.Gold:Lerp(C.Red, k)
		u.Ring.Thickness = 3 + 2 * k
		u.Label.Text = "READY"
	elseif not u.Glowing then
		u.Ring.Color = u.Color
		u.Ring.Thickness = 3
		u.Label.Text = "ULT"
	end
end

return TouchControls
