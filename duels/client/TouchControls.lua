--[[
	TOUCH CONTROLS  (StarterPlayerScripts.Duels.TouchControls)   phones and tablets
	On a touch screen the fight HUD gets pixel buttons that press the same actions the keys do (Input.Press /
	Input.Release), so every move, combo, cancel, special and the ultimate works the same on mobile.
	  left thumb   LEFT / RIGHT (double-tap to run), DOWN (crouch), and JUMP above them
	  right thumb  a big LIGHT button with HEAVY, BLOCK (hold), DASH, ABILITY 1 / 2 and ULT around it
	Several fingers at once are fine (each button tracks its own touch). The ULT button lights up when the meter
	is full; ability buttons darken while cooling down.

	TouchControls.Build(hud, force)   shown when the device has touch (force: always, for tests)
	TouchControls.Step(model)   every frame: cooldown / ready looks
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))

local TouchControls = { Buttons = {} }
local C = Kit.C

-- d = button width as a share of its cluster; aspect = the cluster's width / height, so the button stays square
local function pad(parent, action, label, x, y, d, aspect, color)
	local b = Kit.make("TextButton", { Name = "Touch_" .. action, Text = "", AutoButtonColor = false, BackgroundColor3 = color or C.Coal, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(d, d * aspect) }, parent)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.22, 0) }, b)
	local stroke = Kit.make("UIStroke", { Color = C.Paper, Thickness = 2, Transparency = 0.25 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.12, 0.32), Size = UDim2.fromScale(0.76, 0.36), ZIndex = 3 })
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.22, 0) }, shade)
	local base = b.BackgroundColor3
	local touches = 0
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			touches += 1
			b.BackgroundColor3 = C.Paper
			stroke.Transparency = 0
			Input.Press(action)
		end
	end)
	b.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			touches = math.max(0, touches - 1)
			if touches == 0 then
				b.BackgroundColor3 = base
				stroke.Transparency = 0.25
				Input.Release(action)
			end
		end
	end)
	TouchControls.Buttons[action] = { B = b, Shade = shade, Base = base }
	return b
end

-- Layout: every button is a square placed by its centre; the boxes never overlap (checked by the tests).
TouchControls.MoveAspect = 1.25
TouchControls.ActAspect = 1.15
TouchControls.MoveLayout = {
	{ "Left", "<", 0.17, 0.70, 0.28 },
	{ "Right", ">", 0.63, 0.70, 0.28 },
	{ "Down", "v", 0.40, 0.90, 0.16 },
	{ "Jump", "JUMP", 0.40, 0.26, 0.28, "Navy" },
}
TouchControls.ActLayout = {
	{ "Light", "LIGHT", 0.76, 0.68, 0.30, "Red" },
	{ "Heavy", "HEAVY", 0.47, 0.80, 0.20, "Plum" },
	{ "Block", "GUARD", 0.24, 0.84, 0.18 },
	{ "Dodge", "DASH", 0.50, 0.50, 0.18 },
	{ "Ability1", "SKILL 1", 0.62, 0.24, 0.18, "Navy" },
	{ "Ability2", "SKILL 2", 0.88, 0.24, 0.18, "Navy" },
	{ "Ultimate", "ULT", 0.36, 0.24, 0.20, "Coal" },
	{ "Stance", "STANCE", 0.22, 0.53, 0.16, "Plum" },
	-- shown only while a burst is possible (being hit, enough meter, not used this match)
	{ "Burst", "BURST", 0.12, 0.24, 0.16, "Gold", true },
}

function TouchControls.Build(hud, force)
	local root = Kit.make("Frame", { Name = "Touch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = force or UIS.TouchEnabled }, hud)
	TouchControls.Root = root
	local left = Kit.make("Frame", { Name = "Move", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromScale(0.3, 0.42) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.MoveAspect }, left)
	for _, e in TouchControls.MoveLayout do
		pad(left, e[1], e[2], e[3], e[4], e[5], TouchControls.MoveAspect, e[6] and C[e[6]])
	end
	local right = Kit.make("Frame", { Name = "Act", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromScale(0.34, 0.5) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.ActAspect }, right)
	for _, e in TouchControls.ActLayout do
		local b = pad(right, e[1], e[2], e[3], e[4], e[5], TouchControls.ActAspect, e[6] and C[e[6]])
		if e[7] then
			b.Visible = false
		end
	end
	return root
end

function TouchControls.Step(model, now)
	if not (TouchControls.Root and TouchControls.Root.Visible and model) then
		return
	end
	local t = DuelConfig.Now()
	for i = 1, 2 do
		local b = TouchControls.Buttons["Ability" .. i]
		local left = math.max(0, (model:GetAttribute("Cd" .. i) or 0) - t)
		b.Shade.Size = UDim2.fromScale(1, math.clamp(left / 3.5, 0, 1))
	end
	local bu = TouchControls.Buttons.Burst
	if bu then
		bu.B.Visible = model:GetAttribute("Action") == "hurt" and not model:GetAttribute("BurstUsed") and (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.Burst.Meter
	end
	local u = TouchControls.Buttons.Ultimate
	local ready = (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.MeterMax
	u.B.BackgroundColor3 = ready and C.Gold:Lerp(C.Red, (math.sin((now or 0) * 6) + 1) / 2) or u.Base
	u.Shade.Size = UDim2.fromScale(1, 1 - math.clamp((model:GetAttribute("Meter") or 0) / DuelConfig.Combat.MeterMax, 0, 1))
end

return TouchControls
