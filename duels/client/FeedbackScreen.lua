--[[
	FEEDBACK SCREEN  (StarterPlayerScripts.Duels.FeedbackScreen)   write to the makers of the game
	Opened by FEEDBACK on the home menu. Pick what it is about, write it, SEND: the server filters and saves it
	(Duels.Feedback) and the owner reads it on the admin panel. Two more buttons open Roblox's own windows: RATE THE
	GAME (rate and comment) and JOIN THE GROUP. Games cannot open the thumbs up, so a line says where it is.
	FeedbackScreen.Build(gui, net)   FeedbackScreen.Show()   FeedbackScreen.Close()
	FeedbackScreen.Net(msg, t)   message "FeedbackResult" { Ok, Text }
	FeedbackScreen.OnKey(keyCode) -> true when it took the key
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local GroupPrompt = require(script.Parent:WaitForChild("GroupPrompt"))

local F = DuelConfig.Feedback
local FeedbackScreen = { Open = false, Kind = nil, Sending = false }
local C = Kit.C
local ui = { Kinds = {} }
local net

local function button(parent, name, label, pos, size, color, fn)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, Position = pos, Size = size, ZIndex = 52 }, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	Kit.cap(Kit.text(b, { Name = "Label", Text = label, ZIndex = 53, Position = UDim2.fromScale(0.05, 0.26), Size = UDim2.fromScale(0.9, 0.48) }), 22)
	b.Activated:Connect(fn)
	return b
end

local function written()
	return ui.Note.Text:match("%S") ~= nil and #ui.Note.Text >= F.Min
end

local function mark()
	for id, b in pairs(ui.Kinds) do
		b.BackgroundColor3 = id == FeedbackScreen.Kind and C.Red or C.Plum
	end
	local ready = FeedbackScreen.Kind ~= nil and written() and not FeedbackScreen.Sending
	ui.Send.BackgroundColor3 = ready and C.Red or C.Coal
	ui.Send.Label.TextTransparency = ready and 0 or 0.5
	ui.Count.Text = (utf8.len(ui.Note.Text) or 0) .. "/" .. F.Max
end

local function say(text, good)
	ui.Answer.Text = text
	ui.Answer.TextColor3 = good and C.Gold or C.Paper
end

function FeedbackScreen.Close()
	FeedbackScreen.Open = false
	if ui.Veil then
		ui.Veil.Visible = false
		ui.Note:ReleaseFocus()
	end
end

function FeedbackScreen.Show()
	if not ui.Veil then
		return
	end
	FeedbackScreen.Open, FeedbackScreen.Sending = true, false
	say("")
	mark() -- (what was written and not sent is still there)
	ui.Veil.Visible = true
	ui.Note.TextSize = math.floor((Kit.Compact() and 15 or 10) * Kit.Theme.U + 0.5) -- (what a player types stays one size)
	UISound.Play("Confirm")
end

function FeedbackScreen.Submit()
	if FeedbackScreen.Sending then
		return
	end
	if not FeedbackScreen.Kind or not written() then
		UISound.Play("Back")
		say(not FeedbackScreen.Kind and "PICK WHAT IT IS ABOUT" or "WRITE A LITTLE MORE")
		return
	end
	FeedbackScreen.Sending = true
	say("SENDING...")
	net:FireServer("Feedback", { Kind = FeedbackScreen.Kind, Text = ui.Note.Text })
	mark()
end

function FeedbackScreen.Net(msg, t)
	if msg == "FeedbackResult" and type(t) == "table" and ui.Answer then
		FeedbackScreen.Sending = false
		if t.Ok then
			ui.Note.Text = ""
			FeedbackScreen.Kind = nil
		end
		say(tostring(t.Text or ""), t.Ok)
		mark()
	end
end

function FeedbackScreen.OnKey(k)
	if not FeedbackScreen.Open then
		return false
	end
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
		UISound.Play("Back")
		FeedbackScreen.Close()
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonStart then
		FeedbackScreen.Submit()
	end
	return true
end

function FeedbackScreen.Build(gui, remote)
	net = remote
	ui.Veil = Kit.make("TextButton", { Name = "Feedback", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, gui)
	local box = Kit.panel(ui.Veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.94), ZIndex = 51 })
	box.BackgroundTransparency = 0
	local function text(name, label, y, h, color, x, w)
		return Kit.text(box, { Name = name, Text = label, TextColor3 = color or C.Paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52, Position = UDim2.fromScale(x or 0.04, y), Size = UDim2.fromScale(w or 0.92, h) })
	end
	text("Title", "FEEDBACK", 0.03, 0.055, C.Gold)
	text("What", "WHAT IS IT ABOUT?", 0.115, 0.035, C.Cyan)
	ui.Kinds = {}
	for i, k in ipairs(F.Kinds) do
		ui.Kinds[k.Id] = button(box, "Btn_Kind" .. i, k.Name, UDim2.fromScale(0.04 + (i - 1) * 0.31, 0.165), UDim2.fromScale(0.3, 0.12), C.Plum, function()
			FeedbackScreen.Kind = k.Id
			UISound.Play("Select")
			mark()
		end)
	end
	ui.Note = Kit.field(Kit.make("TextBox", { Name = "Note", Text = "", PlaceholderText = "WHAT SHOULD WE FIX, ADD OR CHANGE?", ClearTextOnFocus = false, MultiLine = true, TextWrapped = true, TextSize = 16, Font = Enum.Font.Arcade, TextColor3 = C.Paper, PlaceholderColor3 = C.Dim, BackgroundColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.04, 0.315), Size = UDim2.fromScale(0.92, 0.27), ZIndex = 52 }, box))
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.Note)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, ui.Note)
	ui.Note:GetPropertyChangedSignal("Text"):Connect(function()
		if (utf8.len(ui.Note.Text) or 0) > F.Max then
			ui.Note.Text = ui.Note.Text:sub(1, utf8.offset(ui.Note.Text, F.Max + 1) - 1)
		end
		mark()
	end)
	ui.Answer = text("Answer", "", 0.605, 0.04, C.Paper, nil, 0.76)
	ui.Count = text("Count", "0/" .. F.Max, 0.605, 0.04, C.Dim, 0.81, 0.15)
	ui.Count.TextXAlignment = Enum.TextXAlignment.Right
	button(box, "Btn_RATE", "RATE THE GAME", UDim2.fromScale(0.04, 0.67), UDim2.fromScale(0.455, 0.1), C.Plum, function()
		UISound.Play("Select")
		say("")
		GroupPrompt.Rate(function(ok)
			if not ok then
				say("ROBLOX IS NOT SHOWING THE RATING RIGHT NOW (ONCE A DAY AT MOST)")
			end
		end)
	end)
	ui.Join = button(box, "Btn_JOIN", "JOIN THE GROUP", UDim2.fromScale(0.505, 0.67), UDim2.fromScale(0.455, 0.1), C.Plum, function()
		UISound.Play("Select")
		GroupPrompt.Join()
	end)
	ui.Join.Visible = (DuelConfig.GroupId or 0) > 0
	Kit.cap(text("Like", "ENJOYING IT? GIVE IT A THUMBS UP ON THE GAME'S ROBLOX PAGE", 0.79, 0.035, C.Dim), 16)
	button(box, "Btn_CLOSE", "CLOSE", UDim2.fromScale(0.04, 0.85), UDim2.fromScale(0.3, 0.115), C.Coal, function()
		UISound.Play("Back")
		FeedbackScreen.Close()
	end)
	ui.Send = button(box, "Btn_SEND", "SEND", UDim2.fromScale(0.66, 0.85), UDim2.fromScale(0.3, 0.115), C.Red, FeedbackScreen.Submit)
	mark()
end

return FeedbackScreen
