--[[
	REPORT SCREEN  (StarterPlayerScripts.Duels.ReportScreen)   report a player from your last online match
	Opened from the results, the pause menu of an online match and your profile. Pick who, pick why, add a short
	note if you like, SEND. The server checks everything again (Duels.Reports), filters the note, and always
	answers the same way: you are never told what came of it. Roblox's own report (bad chat, names, anything
	against the Roblox rules) is in Roblox's menu; games cannot open it themselves, so the window says where.
	ReportScreen.Build(gui, net)   ReportScreen.Show(from)   ReportScreen.Close()   ReportScreen.Any() -> bool
	ReportScreen.Net(msg, t)   messages "People" { List = { { Id, Name } } } and "ReportResult" { Ok, Text }
	ReportScreen.OnKey(keyCode) -> true when it took the key
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local FairConfig = require(RS:WaitForChild("Duels"):WaitForChild("FairConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))

local ReportScreen = { Open = false, People = {}, Target = nil, Category = nil }
local C = Kit.C
local ui = { Who = {}, Why = {} }
local net

local function button(parent, name, label, pos, size, color, fn)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, Position = pos, Size = size, ZIndex = 52 }, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local l = Kit.text(b, { Name = "Label", Text = label, ZIndex = 53, Position = UDim2.fromScale(0.05, 0.26), Size = UDim2.fromScale(0.9, 0.48) })
	Kit.cap(l, 22)
	b.Activated:Connect(fn)
	return b
end

local function mark()
	for _, w in ipairs(ui.Who) do
		w.B.Visible = w.Id ~= nil
		w.B.BackgroundColor3 = w.Id ~= nil and w.Id == ReportScreen.Target and C.Red or C.Plum
	end
	for id, b in pairs(ui.Why) do
		b.BackgroundColor3 = id == ReportScreen.Category and C.Red or C.Plum
	end
	local ready = ReportScreen.Target ~= nil and ReportScreen.Category ~= nil and not ReportScreen.Sent
	ui.Send.BackgroundColor3 = ready and C.Red or C.Coal
	ui.Send.Label.TextTransparency = ready and 0 or 0.5
end

function ReportScreen.Any()
	return #ReportScreen.People > 0
end

function ReportScreen.Close()
	if ReportScreen.Open and not ReportScreen.Sent then
		UiTrack.Step("Report", "Cancelled")
	end
	ReportScreen.Open = false
	if ui.Veil then
		ui.Veil.Visible = false
	end
end

-- from: "Results" | "Pause" | "Profile" (only counted)
function ReportScreen.Show(from)
	if not ui.Veil then
		return
	end
	ReportScreen.Open, ReportScreen.Sent = true, false
	UiTrack.Step("Report", "Opened", from)
	ReportScreen.Target, ReportScreen.Category = nil, nil
	for i, w in ipairs(ui.Who) do
		local p = ReportScreen.People[i]
		w.Id = p and p.Id
		w.B.Label.Text = p and p.Name:upper() or ""
	end
	if #ReportScreen.People == 1 then
		ReportScreen.Target = ReportScreen.People[1].Id
	end
	ui.Note.Text = ""
	ui.Answer.Text = #ReportScreen.People == 0 and "PLAY AN ONLINE MATCH FIRST" or ""
	mark()
	ui.Veil.Visible = true
	ui.Note.TextSize = math.floor((Kit.Compact() and 15 or 10) * Kit.Theme.U + 0.5) -- (what a player types stays one size)
	UISound.Play("Confirm")
end

function ReportScreen.Submit()
	if ReportScreen.Sent or not (ReportScreen.Target and ReportScreen.Category) then
		UISound.Play("Back")
		ui.Answer.Text = not ReportScreen.Target and "WHO WAS IT?" or (not ReportScreen.Category and "WHAT HAPPENED?" or ui.Answer.Text)
		return
	end
	ReportScreen.Sent = true
	ui.Answer.Text = "SENDING..."
	if ui.Note.Text ~= "" then
		UiTrack.Step("Report", "NoteTyped") -- (that there is one, never what it says)
	end
	net:FireServer("Report", { Target = ReportScreen.Target, Category = ReportScreen.Category, Note = ui.Note.Text:sub(1, FairConfig.NoteMax) })
	mark()
end

function ReportScreen.Net(msg, t)
	if type(t) ~= "table" then
		return
	end
	if msg == "People" and type(t.List) == "table" then
		ReportScreen.People = {}
		for _, p in ipairs(t.List) do
			if p.Id ~= Players.LocalPlayer.UserId then
				table.insert(ReportScreen.People, p)
			end
		end
	elseif msg == "ReportResult" and ui.Answer then
		ui.Answer.Text = tostring(t.Text or "")
		ui.Answer.TextColor3 = t.Ok and C.Gold or C.Paper
		ReportScreen.Sent = t.Ok == true
		mark()
	end
end

function ReportScreen.OnKey(k)
	if not ReportScreen.Open then
		return false
	end
	if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
		UISound.Play("Back")
		ReportScreen.Close()
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonStart then
		ReportScreen.Submit()
	end
	return true
end

function ReportScreen.Build(gui, remote)
	net = remote
	ui.Veil = Kit.make("TextButton", { Name = "Report", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, gui)
	local box = Kit.panel(ui.Veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.94), ZIndex = 51 })
	box.BackgroundTransparency = 0
	local function text(name, label, y, h, color, x)
		local t = Kit.text(box, { Name = name, Text = label, TextColor3 = color or C.Paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52, Position = UDim2.fromScale(x or 0.04, y), Size = UDim2.fromScale(0.92, h) })
		return t
	end
	text("Title", "REPORT A PLAYER", 0.03, 0.055, C.Gold)
	text("Who", "WHO?", 0.115, 0.035, C.Cyan)
	ui.Who, ui.Why = {}, {}
	for i = 1, 3 do
		local w = {}
		w.B = button(box, "Btn_WHO" .. i, "", UDim2.fromScale(0.04 + (i - 1) * 0.31, 0.16), UDim2.fromScale(0.3, 0.13), C.Plum, function()
			ReportScreen.Target = w.Id
			UISound.Play("Select")
			mark()
		end)
		ui.Who[i] = w
	end
	text("Why", "WHY?", 0.315, 0.035, C.Cyan)
	for i, c in ipairs(FairConfig.Categories) do
		local col, row = (i - 1) % 3, (i - 1) // 3
		ui.Why[c.Id] = button(box, "Btn_Reason" .. i, c.Name, UDim2.fromScale(0.04 + col * 0.31, 0.36 + row * 0.145), UDim2.fromScale(0.3, 0.13), C.Plum, function()
			ReportScreen.Category = c.Id
			UiTrack.Step("Report", "CategoryPicked", c.Id)
			UISound.Play("Select")
			mark()
		end)
	end
	ui.Note = Kit.field(Kit.make("TextBox", { Name = "Note", Text = "", PlaceholderText = "ADD A SHORT NOTE (OPTIONAL)", ClearTextOnFocus = false, TextWrapped = true, TextSize = 16, Font = Enum.Font.Arcade, TextColor3 = C.Paper, PlaceholderColor3 = C.Dim, BackgroundColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.665), Size = UDim2.fromScale(0.92, 0.1), ZIndex = 52 }, box))
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.Note)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, ui.Note)
	ui.Note:GetPropertyChangedSignal("Text"):Connect(function()
		if #ui.Note.Text > FairConfig.NoteMax then
			ui.Note.Text = ui.Note.Text:sub(1, FairConfig.NoteMax)
		end
	end)
	ui.Answer = text("Answer", "", 0.785, 0.035, C.Paper)
	button(box, "Btn_CLOSE", "CLOSE", UDim2.fromScale(0.04, 0.83), UDim2.fromScale(0.3, 0.13), C.Coal, function()
		UISound.Play("Back")
		ReportScreen.Close()
	end)
	ui.Send = button(box, "Btn_SEND", "SEND REPORT", UDim2.fromScale(0.66, 0.83), UDim2.fromScale(0.3, 0.13), C.Red, ReportScreen.Submit)
	local also = Kit.text(box, { Name = "Roblox", Text = "BAD CHAT OR A BAD NAME? ALSO USE THE ROBLOX MENU: REPORT", TextWrapped = true, TextColor3 = C.Dim, ZIndex = 52, Position = UDim2.fromScale(0.355, 0.845), Size = UDim2.fromScale(0.29, 0.1) })
	Kit.cap(also, 14)
	mark()
end

return ReportScreen
