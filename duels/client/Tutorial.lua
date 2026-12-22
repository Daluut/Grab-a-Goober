--[[
	TUTORIAL  (StarterPlayerScripts.Duels.Tutorial)   what the tutorial shows (steps: TutorialConfig)
	One big line of at most eight words, and under it the goals as keycaps: the player's own keys, pad buttons or
	touch buttons, changing by themselves when the device does. Each goal gets a tick and "GOOD!" when the server
	has seen it (player attributes TutStep / TutGoals: Duels.Lessons); on a touch screen the button to press
	glows. SKIP is always there. The last page says what it paid and leads to PLAY.
	Tutorial.Build(hud, router, net)   Tutorial.Start(fighter)   Tutorial.Stop()   Tutorial.Step(now)
	Tutorial.Active -> bool   Tutorial.Lesson -> the step on screen (0 = not started)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local T = require(RS.Duels:WaitForChild("TutorialConfig"))
local RewardConfig = require(RS.Duels:WaitForChild("RewardConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Tutorial = { Active = false, Lesson = 0 }
local C = DuelConfig.Ui
local CREAM = Color3.fromRGB(250, 240, 214)
local net, router
local ui
local shownGoals = ""

local function pop(text, color)
	ui.Pop.Text = text
	ui.Pop.TextColor3 = color or C.Gold
	ui.Pop.Visible = true
	Kit.anim(0.2, function(t)
		ui.PopScale.Scale = Kit.ReduceMotion and 1 or 1.6 - 0.6 * t
	end)
	task.delay(0.9, function()
		if ui.Pop.Text == text then
			ui.Pop.Visible = false
		end
	end)
end

local function done(goals)
	local set = {}
	for id in string.gmatch(goals, "[^,]+") do
		set[id] = true
	end
	return set
end

local function words(goal)
	local me = Players.LocalPlayer.Character
	if goal[1] == "Ability1" or goal[1] == "Ability2" then
		local _, name = Moves.Special(me and me:GetAttribute("FighterId") or 1, goal[1] == "Ability1" and 1 or 2)
		return name and string.upper(name) or goal[3]
	end
	return goal[3]
end

local function draw()
	local n = Tutorial.Lesson
	local def = T.Steps[n]
	local over = n > #T.Steps
	local set = done(shownGoals)
	ui.Head.Text = def and string.format("%d / %d  %s", n, #T.Steps, def.Title) or (over and "TUTORIAL COMPLETE" or "TUTORIAL")
	ui.Text.Text = def and def.Text or (over and "YOU ARE READY!" or "")
	ui.SkipLabel.Text = over and "PLAY" or "SKIP"
	ui.Skip.BackgroundColor3 = over and C.Red or C.Coal
	local glow = {}
	local goals = def and def.Goals or {}
	for i, g in ipairs(ui.Goals) do
		local goal = goals[i]
		g.F.Visible = goal ~= nil
		if goal then
			local ok = set[goal[1]] == true
			g.F.Position = UDim2.fromScale(0.5 + (i - (#goals + 1) / 2) * 0.32, 0.55)
			g.Key.Text = ok and "OK" or Input.Label(goal[2])
			g.Cap.BackgroundColor3 = ok and C.Gold or CREAM
			g.What.Text = words(goal)
			g.Cap.Size = UDim2.fromScale(Kit.Compact() and 0.8 or 0.56, 0.6)
			g.What.TextColor3 = ok and C.Gold or CREAM
			glow[goal[2]] = not ok or nil
		end
	end
	ui.Gift.Visible = over
	if over then
		ui.Gift.Text = Tutorial.Paid and "+" .. RewardConfig.Tutorial[1] .. " COINS   +" .. RewardConfig.Tutorial[2] .. " XP" or "TRY IT ON A REAL OPPONENT"
	end
	TouchControls.Glow = Tutorial.Active and glow or nil
end

function Tutorial.Build(hud, r, remote)
	router, net = r, remote
	ui = {}
	local box = Kit.make("Frame", { Name = "Tutorial", Visible = false, BackgroundColor3 = Color3.fromRGB(12, 9, 18), BackgroundTransparency = 0.12, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.62, 0.27), ZIndex = 12 }, hud)
	Kit.make("UIStroke", { Color = CREAM, Thickness = 2 }, box)
	ui.Box = box
	ui.Head = Kit.text(box, { Name = "Head", Text = "", TextColor3 = C.Gold, ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.025, 0.07), Size = UDim2.fromScale(0.7, 0.13) })
	ui.Text = Kit.text(box, { Name = "Objective", Text = "", TextColor3 = CREAM, ZIndex = 13, Position = UDim2.fromScale(0.03, 0.27), Size = UDim2.fromScale(0.94, 0.21), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.Gift = Kit.text(box, { Name = "Gift", Text = "", TextColor3 = C.Gold, Visible = false, ZIndex = 13, Position = UDim2.fromScale(0.1, 0.62), Size = UDim2.fromScale(0.8, 0.18) })
	ui.Goals = {}
	for i = 1, 3 do
		local f = Kit.make("Frame", { Name = "Goal" .. i, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromScale(0.3, 0.4), ZIndex = 13 }, box)
		local cap = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.56, 0.6), ZIndex = 14 }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, cap)
		Kit.make("Frame", { Name = "Side", BackgroundColor3 = Color3.fromRGB(150, 132, 104), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.14), ZIndex = 14 }, cap)
		local k = Kit.text(cap, { Name = "K", Text = "", TextColor3 = C.Ink, ZIndex = 15, Position = UDim2.fromScale(0.06, 0.16), Size = UDim2.fromScale(0.88, 0.56) })
		local what = Kit.text(f, { Name = "What", Text = "", TextColor3 = CREAM, ZIndex = 14, Position = UDim2.fromScale(0, 0.7), Size = UDim2.fromScale(1, 0.3) })
		Kit.cap(what, 24)
		ui.Goals[i] = { F = f, Cap = cap, Key = k, What = what }
	end
	-- the practice fight's time
	local time = Kit.make("Frame", { Name = "Time", BackgroundColor3 = C.Ink, Visible = false, Position = UDim2.fromScale(0.1, 0.68), Size = UDim2.fromScale(0.8, 0.1), ZIndex = 13 }, box)
	ui.Time, ui.TimeBar = time, Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(1, 1), ZIndex = 14 }, time)
	ui.Skip = Kit.make("TextButton", { Name = "Btn_SKIP", Text = "", AutoButtonColor = true, Visible = false, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.2), Size = UDim2.fromScale(0.14, 0.14), ZIndex = 16 }, hud)
	Kit.make("UIStroke", { Color = CREAM, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.Skip)
	ui.SkipLabel = Kit.text(ui.Skip, { Name = "Label", Text = "SKIP", ZIndex = 17, Position = UDim2.fromScale(0.1, 0.3), Size = UDim2.fromScale(0.8, 0.4) })
	ui.Skip.Activated:Connect(function()
		Tutorial.Skip()
	end)
	ui.Pop = Kit.text(hud, { Name = "TutorialPop", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 14, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.5, 0.1), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.PopScale = Kit.make("UIScale", { Scale = 1 }, ui.Pop)
	Input.OnChanged(function()
		if Tutorial.Active then
			draw()
		end
	end)
end

function Tutorial.Start(fighter)
	Tutorial.Active, Tutorial.Lesson, Tutorial.Paid = true, 0, false
	shownGoals = ""
	ui.Box.Visible, ui.Skip.Visible = true, true
	draw()
	net:FireServer("Tutorial", fighter or 1)
end

function Tutorial.Stop()
	Tutorial.Active = false
	TouchControls.Glow = nil
	if ui then
		ui.Box.Visible, ui.Skip.Visible, ui.Pop.Visible = false, false, false
	end
end

-- SKIP leaves at once (and the first-visit question is not asked again); on the last page it is PLAY
function Tutorial.Skip()
	if not Tutorial.Active then
		return
	end
	local over = Tutorial.Lesson > #T.Steps
	UISound.Play(over and "Confirm" or "Back")
	if not over then
		net:FireServer("TutorialSkip")
	end
	Tutorial.Stop()
	router.ToHome()
	if over and router.Go then
		task.delay(0.6, function()
			router.Go("Play")
		end)
	end
end

-- Net "Coins" n "Tutorial": it was the first time
function Tutorial.Reward()
	Tutorial.Paid = true
	require(script.Parent:WaitForChild("GroupPrompt")).Want("Tutorial") -- then Roblox's join-group window
	if Tutorial.Active then
		draw()
	end
end

function Tutorial.Step()
	if not Tutorial.Active or not ui then
		return
	end
	local me = Players.LocalPlayer
	local n, goals = me:GetAttribute("TutStep") or 0, me:GetAttribute("TutGoals") or ""
	if n ~= Tutorial.Lesson then
		Tutorial.Lesson, shownGoals = n, goals
		if T.Steps[n] then
			pop(T.Steps[n].Title, CREAM)
			UISound.Play("Select")
		elseif n > #T.Steps then
			pop("WELL DONE!", C.Gold)
			UISound.Play("Confirm")
		end
		draw()
	elseif goals ~= shownGoals then
		if #goals > #shownGoals then
			pop("GOOD!", C.Gold)
			UISound.Play("Confirm")
		end
		shownGoals = goals
		draw()
	end
	local def = T.Steps[n]
	ui.Time.Visible = def ~= nil and def.Fight ~= nil
	if ui.Time.Visible then
		ui.TimeBar.Size = UDim2.fromScale(math.clamp(((me:GetAttribute("TutEnds") or 0) - DuelConfig.Now()) / def.Fight, 0, 1), 1)
	end
end

return Tutorial
