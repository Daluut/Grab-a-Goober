--[[
	ENDING SCREEN  (StarterPlayerScripts.Duels.EndingScreen)   an ARCADE ending, over everything
	After an arcade clear the server sends Net "Progress" { Kind = "Ending", Fighter }: the fighter's ending
	(shared Endings) plays here, a line at a time (click / any key shows the next one at once), then CONTINUE.
	The PROFILE gallery opens the same screen for any ending already seen.
	Art: the fighter's select art behind the text until an ending still is drawn (ART_SPEC 3).
	EndingScreen.Build(playerGui)   EndingScreen.Show(name)   EndingScreen.Next()   EndingScreen.Close()
	EndingScreen.Open -> name | nil   EndingScreen.Shown -> how many lines are showing
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Endings = require(RS.Duels:WaitForChild("Endings"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local EndingScreen = { Open = nil, Shown = 0, LineTime = 2.2 }
local C = Kit.C
local gui, title, lines, cont, token = nil, nil, {}, nil, 0
local MAX = 4

function EndingScreen.Build(playerGui)
	gui = Kit.make("ScreenGui", { Name = "DuelEnding", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false }, playerGui)
	Kit.Whole(gui, true)
	local veil = Kit.make("TextButton", { Name = "Veil", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.05, Size = UDim2.fromScale(1, 1) }, gui)
	veil.Activated:Connect(function()
		EndingScreen.Next()
	end)
	local stage = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	Kit.text(stage, { Name = "Head", Text = "ENDING", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.04) })
	title = Kit.text(stage, { Name = "Title", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.16), Size = UDim2.fromScale(0.8, 0.08) })
	for i = 1, MAX do
		lines[i] = Kit.text(stage, {
			Name = "Line" .. i,
			Text = "",
			TextWrapped = true,
			Position = UDim2.fromScale(0.14, 0.3 + (i - 1) * 0.13),
			Size = UDim2.fromScale(0.72, 0.1),
		})
	end
	cont = Kit.make("TextButton", { Name = "Btn_CONTINUE", Text = "", AutoButtonColor = true, Visible = false, BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromScale(0.22, 0.07) }, stage)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, cont)
	Kit.text(cont, { Name = "Label", Text = "CONTINUE", Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	cont.Activated:Connect(function()
		EndingScreen.Close()
	end)
end

local function showLines(n)
	local e = Endings[EndingScreen.Open]
	EndingScreen.Shown = math.min(n, #e.Lines)
	for i, l in ipairs(lines) do
		l.Text = i <= EndingScreen.Shown and e.Lines[i] or ""
	end
	cont.Visible = EndingScreen.Shown >= #e.Lines
end

function EndingScreen.Show(name)
	local e = Endings[name]
	if not (gui and e) then
		return false
	end
	EndingScreen.Open = name
	token += 1
	local my = token
	local r
	for _, row in ipairs(DuelConfig.Roster) do
		if row.Name == name then
			r = row
		end
	end
	title.Text = name .. ": " .. e.Title
	title.TextColor3 = r and r.Accent or C.Gold
	gui.Enabled = true
	showLines(1)
	UISound.Play("Confirm")
	-- the rest arrive on their own, a line every LineTime seconds (a click shows the next at once)
	task.spawn(function()
		while EndingScreen.Open == name and token == my and EndingScreen.Shown < #e.Lines do
			task.wait(EndingScreen.LineTime)
			if EndingScreen.Open == name and token == my then
				showLines(EndingScreen.Shown + 1)
			end
		end
	end)
	return true
end

function EndingScreen.Next()
	local e = EndingScreen.Open and Endings[EndingScreen.Open]
	if not e then
		return
	end
	if EndingScreen.Shown < #e.Lines then
		showLines(EndingScreen.Shown + 1)
	else
		EndingScreen.Close()
	end
end

function EndingScreen.Close()
	if EndingScreen.Open then
		UISound.Play("Back")
	end
	EndingScreen.Open = nil
	token += 1
	if gui then
		gui.Enabled = false
	end
end

return EndingScreen
