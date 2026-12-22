--[[
	CONFIRM  (StarterPlayerScripts.Duels.Confirm)   one window that asks before something that cannot be undone
	Over the menus and the fight (ScreenGui "DuelOver"). ENTER / A = yes, BACKSPACE / B = no.
	Confirm.Build(gui)   Confirm.Ask({ Title, Text, Yes, No, Color }, fn)   No = false: only one button (a notice)
	Confirm.Open -> bool   Confirm.OnKey(keyCode) -> true when it took the key   Confirm.Close()
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Confirm = { Open = false }
local C = Kit.C
local ui = {}
local onYes

local function button(name, x, color, fn)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.93), Size = UDim2.fromScale(0.42, 0.3), ZIndex = 62 }, ui.Box)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	Kit.text(b, { Name = "Label", Text = "", ZIndex = 63, Position = UDim2.fromScale(0.06, 0.28), Size = UDim2.fromScale(0.88, 0.44), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	b.Activated:Connect(fn)
	return b
end

function Confirm.Close()
	Confirm.Open = false
	onYes = nil
	if ui.Veil then
		ui.Veil.Visible = false
	end
end

function Confirm.Build(gui)
	-- the veil takes every press, so nothing behind the window can be hit
	ui.Veil = Kit.make("TextButton", { Name = "Confirm", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, Size = UDim2.fromScale(1, 1), ZIndex = 60 }, gui)
	ui.Box = Kit.panel(ui.Veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.46), ZIndex = 61 })
	ui.Box.BackgroundTransparency = 0
	Kit.make("UISizeConstraint", { MaxSize = Vector2.new(860, 380) }, ui.Box)
	ui.Title = Kit.text(ui.Box, { Name = "Title", Text = "", TextColor3 = C.Gold, ZIndex = 62, Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.9, 0.13) })
	ui.Text = Kit.text(ui.Box, { Name = "Body", Text = "", TextWrapped = true, ZIndex = 62, Position = UDim2.fromScale(0.06, 0.26), Size = UDim2.fromScale(0.88, 0.32) })
	Kit.cap(ui.Text, 24)
	ui.Yes = button("Btn_YES", 0.27, C.Red, function()
		local fn = onYes
		UISound.Play("Confirm")
		Confirm.Close()
		if fn then
			fn()
		end
	end)
	ui.No = button("Btn_NO", 0.73, C.Plum, function()
		UISound.Play("Back")
		Confirm.Close()
	end)
end

function Confirm.Ask(t, fn)
	if not ui.Veil then
		return
	end
	ui.Title.Text = t.Title or "ARE YOU SURE?"
	ui.Text.Text = t.Text or ""
	ui.Yes.Label.Text = t.Yes or "YES"
	ui.Yes.BackgroundColor3 = t.Color or C.Red
	ui.No.Visible = t.No ~= false
	ui.No.Label.Text = t.No or "NO"
	ui.Yes.Position = UDim2.fromScale(t.No == false and 0.5 or 0.27, 0.93)
	onYes = fn
	Confirm.Open = true
	ui.Veil.Visible = true
	UISound.Play("Confirm")
end

function Confirm.OnKey(k)
	if not Confirm.Open then
		return false
	end
	if k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonA then
		local fn = onYes
		Confirm.Close()
		if fn then
			fn()
		end
	elseif k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
		UISound.Play("Back")
		Confirm.Close()
	end
	return true
end

return Confirm
