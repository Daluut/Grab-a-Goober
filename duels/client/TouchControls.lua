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

local function pad(parent, action, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = "Touch_" .. action, Text = "", AutoButtonColor = false, BackgroundColor3 = color or C.Coal, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, parent)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, b)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2, Transparency = 0.2 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.1, 0.3), Size = UDim2.fromScale(0.8, 0.4) })
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0) }, b)
	local base = b.BackgroundColor3
	local touches = 0
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			touches += 1
			b.BackgroundColor3 = C.Paper
			Input.Press(action)
		end
	end)
	b.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			touches = math.max(0, touches - 1)
			if touches == 0 then
				b.BackgroundColor3 = base
				Input.Release(action)
			end
		end
	end)
	TouchControls.Buttons[action] = { B = b, Shade = shade, Base = base }
	return b
end

function TouchControls.Build(hud, force)
	local root = Kit.make("Frame", { Name = "Touch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = force or UIS.TouchEnabled }, hud)
	TouchControls.Root = root
	-- left thumb
	local left = Kit.make("Frame", { Name = "Move", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromScale(0.3, 0.42) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1.25 }, left)
	pad(left, "Left", "<", UDim2.fromScale(0.16, 0.72), UDim2.fromScale(0.3, 0.38))
	pad(left, "Right", ">", UDim2.fromScale(0.62, 0.72), UDim2.fromScale(0.3, 0.38))
	pad(left, "Down", "v", UDim2.fromScale(0.39, 0.86), UDim2.fromScale(0.2, 0.24))
	pad(left, "Jump", "JUMP", UDim2.fromScale(0.39, 0.3), UDim2.fromScale(0.3, 0.38), C.Navy)
	-- right thumb
	local right = Kit.make("Frame", { Name = "Act", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromScale(0.34, 0.5) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1.15 }, right)
	pad(right, "Light", "LIGHT", UDim2.fromScale(0.72, 0.72), UDim2.fromScale(0.36, 0.42), C.Red)
	pad(right, "Heavy", "HEAVY", UDim2.fromScale(0.42, 0.82), UDim2.fromScale(0.24, 0.28), C.Plum)
	pad(right, "Block", "GUARD", UDim2.fromScale(0.16, 0.82), UDim2.fromScale(0.22, 0.26))
	pad(right, "Dodge", "DASH", UDim2.fromScale(0.42, 0.52), UDim2.fromScale(0.22, 0.26))
	pad(right, "Ability1", "AB 1", UDim2.fromScale(0.62, 0.3), UDim2.fromScale(0.22, 0.26), C.Navy)
	pad(right, "Ability2", "AB 2", UDim2.fromScale(0.88, 0.3), UDim2.fromScale(0.22, 0.26), C.Navy)
	pad(right, "Ultimate", "ULT", UDim2.fromScale(0.76, 0.06), UDim2.fromScale(0.22, 0.26), C.Coal)
	pad(right, "Stance", "STANCE", UDim2.fromScale(0.16, 0.52), UDim2.fromScale(0.2, 0.24), C.Plum)
	-- shown only while a burst is possible (being hit, enough meter, not used this match)
	pad(right, "Burst", "BURST", UDim2.fromScale(0.16, 0.22), UDim2.fromScale(0.22, 0.26), C.Gold).Visible = false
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
