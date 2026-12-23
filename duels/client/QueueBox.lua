--[[
	QUEUE BOX  (StarterPlayerScripts.Duels.QueueBox)   waiting for an online match, over the game and the menus
	Drawn from what the server says (player attributes Queue, QueueAt, QueueFound; see server Matchmaker):
	  LOOKING   the mode, how long you have waited, CANCEL. You are in the practice hall meanwhile
	  CASUAL    after Modes.CpuAfter seconds also PLAY WITH CPUS (they are always labelled CPU). Ranked never
	  FOUND     "MATCH FOUND!" until the match starts
	  HELD      a ranked opponent lost connection: how long they still have to come back (DuelPausedUntil)
	AWAY      online, no input for a while: press anything before the time runs out (player attribute AfkAt)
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
local MobileQueue = require(script.Parent:WaitForChild("MobileQueue"))

local QueueBox = { State = "" }
local C = Kit.C
local box, line, hint, cancel, cpu, menus
local BOTH, ONE = UDim2.fromScale(0.27, 0.74), UDim2.fromScale(0.5, 0.74)

local function button(name, label, pos, size, color, fn)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, box)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.88, 0.6) })
	b.Activated:Connect(fn)
	return b
end

function QueueBox.Build(gui, router, net)
	box = Kit.panel(gui, { Name = "QueueBox", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.36, 0.18) })
	line = Kit.text(box, { Name = "Line", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.05, 0.09), Size = UDim2.fromScale(0.9, 0.24) })
	hint = Kit.text(box, { Name = "Hint", Text = "", TextColor3 = C.Paper, Position = UDim2.fromScale(0.05, 0.38), Size = UDim2.fromScale(0.9, 0.13) })
	local function stop()
		router.ToHome()
	end
	local function fill()
		UISound.Play("Confirm")
		net:FireServer("QueueCpu")
	end
	cancel = button("Btn_CANCEL", "CANCEL", ONE, UDim2.fromScale(0.4, 0.34), C.Coal, stop)
	cpu = button("Btn_PLAYWITHCPUS", "PLAY WITH CPUS", UDim2.fromScale(0.72, 0.74), UDim2.fromScale(0.46, 0.34), C.Red, fill)
	menus = router
	MobileQueue.Build(gui, stop, fill)
end

local function clock(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

function QueueBox.Step()
	if not box then
		return
	end
	local me = Players.LocalPlayer
	local mode = Modes.Get(me:GetAttribute("Queue"))
	local now = DuelConfig.Now()
	local held = MatchLink.Get("DuelPausedUntil", 0)
	local was = QueueBox.State
	local offer = false
	local top, low = "", "" -- (the phone's two short lines)
	if mode and me:GetAttribute("QueueFound") then
		QueueBox.State = "found"
		line.Text = "MATCH FOUND!"
		hint.Text = mode.Name .. ": GET READY"
		top, low = "MATCH FOUND!", "GET READY"
	elseif mode then
		QueueBox.State = "looking"
		local waited = now - (me:GetAttribute("QueueAt") or now)
		offer = not mode.Ranked and waited >= Modes.CpuAfter
		line.Text = "FINDING " .. mode.Name .. "  " .. clock(waited)
		hint.Text = offer and "NOBODY YET. CPUS CAN FILL IN" or "PRACTISE WHILE YOU WAIT"
		top, low = mode.Name, "FINDING " .. clock(waited)
	elseif held > 0 then
		QueueBox.State = "held"
		line.Text = "OPPONENT LOST CONNECTION"
		hint.Text = "THEY HAVE " .. clock(held - now) .. " TO COME BACK"
		top, low = "CONNECTION LOST", "WAITING FOR THEM " .. clock(held - now)
	elseif (me:GetAttribute("AfkAt") or 0) > now then
		QueueBox.State = "away"
		line.Text = "ARE YOU THERE?"
		hint.Text = "PRESS ANYTHING. OUT OF THE MATCH IN " .. clock(me:GetAttribute("AfkAt") - now)
		top, low = "ARE YOU THERE?", "TAP TO STAY IN " .. clock(me:GetAttribute("AfkAt") - now)
	else
		QueueBox.State = ""
	end
	local phone = Kit.Compact()
	box.Visible = QueueBox.State ~= "" and not phone
	MobileQueue.Draw(phone and QueueBox.State ~= "" and { State = QueueBox.State, Top = top, Low = low, Offer = offer } or nil, menus.Current == "Game")
	cancel.Visible = QueueBox.State == "looking"
	cpu.Visible = offer
	cancel.Position = offer and BOTH or ONE
	if QueueBox.State ~= was and (QueueBox.State == "found" or QueueBox.State == "away") then
		UISound.Play(QueueBox.State == "found" and "Found" or "Confirm")
	end
end

return QueueBox
