--[[
	QUEUE BOX  (StarterPlayerScripts.Duels.QueueBox)   waiting for an online match, over the game and the menus
	Drawn from what the server says (player attributes Queue, QueueAt, QueueFound; see server Matchmaker):
	  LOOKING   the panel: your fighter, a lantern, the mode, how long you have waited, CANCEL. You are in the practice
	            hall meanwhile, so after a few seconds it shrinks to a slim pill (lantern, mode, time, CANCEL)
	  CASUAL    after Modes.CpuAfter seconds the panel is back with PLAY WITH CPUS (always labelled CPU). Ranked never
	  FOUND     MATCH FOUND! across the screen (Scenes.Found) until the match starts, on a phone too
	  HELD      a ranked opponent lost connection: how long they still have to come back (DuelPausedUntil)
	  AWAY      online, no input for a while: press anything before the time runs out (player attribute AfkAt)
	Only what is known is shown: no guessed waiting time, no number of players.
	A phone shows the same in a slim strip of its own (MobileQueue).
	QueueBox.Build(gui, router, net)   QueueBox.Step()   QueueBox.State -> "" | "looking" | "found" | "held" | "away"
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Modes = require(RS.Duels:WaitForChild("Modes"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local Scenes = require(script.Parent:WaitForChild("Scenes"))
local MobileQueue = require(script.Parent:WaitForChild("MobileQueue"))

local QueueBox = { State = "" }
local C = Kit.C
local LEFT = Enum.TextXAlignment.Left
local Theme = Kit.Theme
local FULL, PILL = { 300, 104 }, { 232, 28 } -- UI pixels
local PANEL_TIME = 5 -- seconds before the panel makes room for practice
local COLOR = { Casual = C.Blue, Ranked = C.Gold, Other = C.Ember }
local ui = {}
local menus, found, foundAt
local laid = ""

local function button(name, label, color, fn)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = color, ZIndex = 4 }, ui.Box)
	Kit.text(b, { Name = "Label", Text = label, TextColor3 = Theme.On(color), Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.92, 0.6), ZIndex = 5 })
	Theme.Button(b)
	b.Activated:Connect(fn)
	return b
end

function QueueBox.Build(gui, router, net)
	local box = Kit.panel(gui, { Name = "QueueBox", Visible = false, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 1 })
	ui.Box = box
	ui.Bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Blue, ZIndex = 2 }, box)
	ui.Well = Kit.panel(box, { Name = "Well", Kind = "Inset", ClipsDescendants = true, ZIndex = 2 })
	ui.Lantern = Kit.make("Frame", { Name = "Lantern", BackgroundTransparency = 1, ZIndex = 4 }, box)
	ui.Mode = Kit.text(box, { Name = "Mode", Text = "", TextXAlignment = LEFT, ZIndex = 4 })
	ui.Line = Kit.text(box, { Name = "Line", Text = "", TextColor3 = C.Paper, TextXAlignment = LEFT, ZIndex = 4 })
	ui.Time = Kit.text(box, { Name = "Time", Text = "", TextColor3 = C.Gold, TextXAlignment = LEFT, ZIndex = 4 })
	ui.Hint = Kit.text(box, { Name = "Hint", Text = "", Face = "clean", TextColor3 = C.Dim, TextXAlignment = LEFT, ZIndex = 4 })
	local function stop()
		router.ToHome()
	end
	local function fill()
		UISound.Play("Confirm")
		net:FireServer("QueueCpu")
	end
	ui.Cancel = button("Btn_CANCEL", "CANCEL", C.Plum, stop)
	ui.Cpu = button("Btn_PLAYWITHCPUS", "PLAY WITH CPUS", C.Gold, fill)
	menus = router
	MobileQueue.Build(gui, stop, fill)
	found = Cutscene.Build(gui, Scenes.Found, 40)
	QueueBox.Found = found
end

-- the panel's places (UI pixels); shape: "panel", "offer", "pill" or "note" (held, away)
local function lay(shape)
	local u = Theme.U
	local key = shape .. u
	if laid == key then
		return
	end
	laid = key
	local pill = shape == "pill"
	local s = pill and PILL or FULL
	local box = ui.Box
	Kit.canvas(box, s[1], s[2])
	box.Size = UDim2.fromOffset(s[1] * u, s[2] * u)
	box.Position = UDim2.new(0.5, 0, 0, 58 * u) -- (under the health bars)
	Kit.place(ui.Bar, 2, 2, pill and 4 or s[1] - 4, pill and s[2] - 4 or 20)
	ui.Well.Visible, ui.Hint.Visible = not pill, not pill
	Kit.place(ui.Well, 8, 28, 68, 68)
	Kit.place(ui.Mode, pill and 38 or 10, pill and 10 or 8, pill and 88 or 250, 9)
	Kit.place(ui.Lantern, pill and 8 or 82, pill and 0 or 32, 28, 28)
	Kit.place(ui.Time, pill and 128 or 246, pill and 10 or 38, pill and 40 or 46, pill and 9 or 17)
	Kit.place(ui.Line, 114, shape == "note" and 34 or 42, shape == "note" and 176 or 126, 9)
	Kit.place(ui.Hint, shape == "note" and 116 or 84, shape == "note" and 50 or 61, shape == "note" and 176 or 208, 10)
	ui.Line.Visible = not pill
	Kit.place(ui.Cancel, pill and 170 or 84, pill and 4 or 74, pill and 56 or shape == "offer" and 68 or 208, pill and 20 or 22)
	Kit.place(ui.Cpu, 158, 74, 134, 22)
end

local function clock(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function lantern(on)
	if on and not ui.Flame then
		ui.Flame = PixelFx.Play(ui.Lantern, "Lantern", C.Gold, { Loop = true, Fps = Kit.StillMenus and 0 or 6, ZIndex = 5 })
	elseif not on and ui.Flame then
		PixelFx.Stop(ui.Flame)
		ui.Flame = nil
	elseif ui.Flame and ui.Flame.Dead then
		ui.Flame = nil
	end
end

function QueueBox.Step()
	if not ui.Box then
		return
	end
	local me = Players.LocalPlayer
	local mode = Modes.Get(me:GetAttribute("Queue"))
	local now = DuelConfig.Now()
	local held = MatchLink.Get("DuelPausedUntil", 0)
	local was = QueueBox.State
	local offer = false
	local shape, color = "note", COLOR.Other
	local head, line, hint, time = "", "", "", ""
	local top, low = "", "" -- (the phone's two short lines)
	if mode and me:GetAttribute("QueueFound") then
		QueueBox.State = "found"
		line = "MATCH FOUND!"
	elseif mode then
		QueueBox.State = "looking"
		local waited = now - (me:GetAttribute("QueueAt") or now)
		offer = not mode.Ranked and waited >= Modes.CpuAfter
		shape = offer and "offer" or waited < PANEL_TIME and "panel" or "pill"
		color = mode.Ranked and COLOR.Ranked or COLOR.Casual
		head, time = mode.Name, clock(waited)
		line = offer and "NOBODY YET" or mode.Size > 2 and "FINDING A TEAM" or "FINDING A RIVAL"
		hint = offer and "CPU fighters can fill in, or keep waiting" or "Practise here while you wait"
		top, low = mode.Name, "FINDING " .. clock(waited)
	elseif held > 0 then
		QueueBox.State = "held"
		head, line = "MATCH PAUSED", "RIVAL LOST CONNECTION"
		hint, time = "They have this long to come back", clock(held - now)
		top, low = "CONNECTION LOST", "WAITING FOR THEM " .. clock(held - now)
	elseif (me:GetAttribute("AfkAt") or 0) > now then
		QueueBox.State = "away"
		head, line = "NO INPUT", "ARE YOU THERE?"
		hint, time = "Press anything, or you are out of the match", clock(me:GetAttribute("AfkAt") - now)
		top, low = "ARE YOU THERE?", "TAP TO STAY IN " .. clock(me:GetAttribute("AfkAt") - now)
	else
		QueueBox.State = ""
	end
	local state = QueueBox.State
	local phone = Kit.Compact()
	local open = state ~= "" and state ~= "found"
	ui.Box.Visible = open and not phone
	MobileQueue.Draw(phone and open and { State = state, Top = top, Low = low, Offer = offer } or nil, menus.Current == "Game")
	ui.Cancel.Visible, ui.Cpu.Visible = state == "looking", offer
	ui.Mode.Text, ui.Line.Text, ui.Hint.Text, ui.Time.Text = head, line, hint, time
	lantern(ui.Box.Visible)
	if ui.Box.Visible then
		lay(shape)
		if shape == "note" then -- (no buttons: the time stands large under the words)
			Kit.place(ui.Time, 116, 68, 100, 24)
		end
		ui.Bar.BackgroundColor3 = color
		ui.Mode.TextColor3 = shape == "pill" and C.Paper or Theme.On(color)
		if shape ~= "pill" then
			local n = math.max(1, me:GetAttribute("Fighter") or menus.Chosen or 1)
			if not ui.Art then
				ui.Art = FighterArt.Sprite(ui.Well, n, { Name = "Art", ZIndex = 3, Position = UDim2.fromScale(0.5, 1.28), Size = UDim2.fromScale(1.5, 1.5) }, nil, false)
			elseif ui.Art.Fighter ~= n then
				FighterArt.Set(ui.Art, n)
			end
		end
	end
	if state ~= was then
		if state == "found" then
			foundAt = os.clock()
			Cutscene.Bind(found, { Text = mode.Name })
		elseif state == "away" then
			UISound.Play("Confirm")
		end
	end
	if state == "found" then
		Cutscene.At(found, math.min(os.clock() - foundAt, Scenes.Found.Length - 0.35)) -- (it stands until the match takes over)
	elseif found.Root.Visible then
		Cutscene.Hide(found)
	end
end

return QueueBox
