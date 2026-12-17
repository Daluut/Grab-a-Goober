--[[
	TRAINING PANEL  (StarterPlayerScripts.Duels.TrainingPanel)   the practice read-outs, TRAINING only
	  INPUTS   your last presses, newest on top, with the frames since the press before it (60 per second)
	  FRAMES   the frame data of the move you last used (shared FrameData: startup, active, recovery,
	           advantage on hit and on block, damage), and how your last attack ended: HIT, BLOCKED, PARRIED
	  HITBOXES (off by default) a box over each fighter's attack reach while they swing: yellow during
	           the wind-up, red while it can land. Same box the server tests (Combat inBox).
	Toggles live in the pause menu (TRAINING DATA, HITBOXES). They are this machine's view only; the
	infinite meter is the server's (Net "TrainingOption").
	TrainingPanel.Build(hud)   TrainingPanel.Step(now)   TrainingPanel.Data / TrainingPanel.Hitboxes (bools)
	TrainingPanel.Active() -> bool (in a TRAINING match, outside a lesson)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FrameData = require(RS.Duels:WaitForChild("FrameData"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))

local TrainingPanel = { Data = true, Hitboxes = false }
local C = DuelConfig.Ui
local LINES = 10
local SHORT = {
	Left = "<", Right = ">", Jump = "^", Down = "v", Light = "LIGHT", Heavy = "HEAVY", Block = "BLOCK", Dodge = "DASH",
	Ability1 = "SKILL 1", Ability2 = "SKILL 2", Ultimate = "ULT", Stance = "STANCE", Burst = "BURST", Pause = "PAUSE",
}
local root, inputs, frames, result
local lastMove, lastResult = nil, ""
local boxes = {}

function TrainingPanel.Build(hud)
	root = Kit.make("Frame", { Name = "TrainingPanel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, hud)
	local left = Kit.panel(root, { Name = "Inputs", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.01, 0.55), Size = UDim2.fromScale(0.12, 0.42) })
	Kit.text(left, { Name = "Title", Text = "INPUTS", TextColor3 = C.Gold, Position = UDim2.fromScale(0.06, 0.02), Size = UDim2.fromScale(0.88, 0.07) })
	inputs = {}
	for i = 1, LINES do
		inputs[i] = Kit.text(left, {
			Name = "Line" .. i,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = (i - 1) * 0.06,
			Position = UDim2.fromScale(0.08, 0.11 + (i - 1) * 0.088),
			Size = UDim2.fromScale(0.86, 0.075),
		})
	end
	local right = Kit.panel(root, { Name = "Frames", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.99, 0.24), Size = UDim2.fromScale(0.26, 0.15) })
	Kit.text(right, { Name = "Title", Text = "FRAME DATA", TextColor3 = C.Gold, Position = UDim2.fromScale(0.04, 0.04), Size = UDim2.fromScale(0.6, 0.2) })
	result = Kit.text(right, { Name = "Result", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0.04), Size = UDim2.fromScale(0.46, 0.2) })
	frames = Kit.text(right, { Name = "Body", Text = "ATTACK TO SEE ITS FRAMES", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.3), Size = UDim2.fromScale(0.92, 0.62) })
end

function TrainingPanel.Active()
	if Tutorial.Active then
		return false
	end
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
			return true
		end
	end
	return false
end

local function frameCount(dt)
	return math.floor(dt * 60 + 0.5)
end

local function stepInputs(now)
	local h = Input.History()
	for i = 1, LINES do
		local e = h[#h - i + 1]
		local line = inputs[i]
		if e then
			local prev = h[#h - i]
			local gap = prev and frameCount(e.At - prev.At) or nil
			line.Text = string.format("%-8s%s", SHORT[e.Action] or string.upper(e.Action), gap and gap < 600 and (gap .. "F") or "")
		else
			line.Text = ""
		end
	end
end

-- how the attack ended: read off the opponent's attributes (the server's verdict)
local function stepResult(me, opp)
	local move = me:GetAttribute("Move")
	if type(move) == "string" and move ~= "" and me:GetAttribute("Action") == "attack" and move ~= lastMove then
		lastMove = move
		lastResult = ""
		local d = FrameData.Of(move)
		frames.Text = (d and string.upper(move) .. "\n" or "") .. FrameData.Text(move)
		TrainingPanel.Since = DuelConfig.Now()
	elseif me:GetAttribute("Action") ~= "attack" then
		lastMove = nil
	end
	if opp and TrainingPanel.Since then
		local since = TrainingPanel.Since
		if (opp:GetAttribute("ParryAt") or 0) >= since then
			lastResult = "PARRIED"
		elseif (opp:GetAttribute("BlockedAt") or 0) >= since then
			lastResult = "BLOCKED"
		elseif (opp:GetAttribute("HitAt") or 0) >= since then
			lastResult = "HIT"
		end
	end
	result.Text = lastResult
	result.TextColor3 = lastResult == "HIT" and C.Gold or (lastResult == "" and C.Paper or C.Cyan)
end

local function box(m)
	local b = boxes[m]
	if not b or not b.Parent then
		b = Kit.make("Part", {
			Name = "Hitbox",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.6,
			Size = Vector3.new(1, 1, 0.2),
		}, workspace)
		boxes[m] = b
	end
	return b
end

local function hideBoxes()
	for m, b in pairs(boxes) do
		b.Transparency = 1
		if not m.Parent then
			b:Destroy()
			boxes[m] = nil
		end
	end
end

-- the reach box of a swing in progress (the server's inBox: -0.6 behind to Reach in front; a ground move
-- reaches Height above and below, an air move from 1.5 above down to Height below)
local function stepBoxes(fighters)
	hideBoxes()
	for _, m in ipairs(fighters) do
		local r = m:FindFirstChild("HumanoidRootPart")
		local mv = Moves.Get(m:GetAttribute("Move") or "")
		if r and mv and mv.Reach and m:GetAttribute("Action") == "attack" then
			local age = DuelConfig.Now() - (m:GetAttribute("ActionAt") or 0)
			if age < mv.Startup + mv.Active then
				local face = m:GetAttribute("Face") or 1
				local reach = mv.Reach * DuelConfig.StanceMod(m:GetAttribute("FighterId"), m:GetAttribute("Stance"), "Reach")
				local top, bottom = mv.Height, -mv.Height
				if mv.Air then
					top, bottom = 1.5, -mv.Height
				end
				local w = reach + 0.6
				local cx = r.Position.X + face * (reach - 0.6) / 2
				local b = box(m)
				b.Size = Vector3.new(w, top - bottom, 0.2)
				b.CFrame = CFrame.new(cx, r.Position.Y + (top + bottom) / 2, 1)
				b.Color = age >= mv.Startup and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(255, 210, 60)
				b.Transparency = 0.55
			end
		end
	end
end

function TrainingPanel.Step(now)
	if not root then
		return
	end
	local on = TrainingPanel.Active()
	root.Visible = on and TrainingPanel.Data
	if not on then
		hideBoxes()
		return
	end
	local me = Players.LocalPlayer.Character
	local fighters = MatchLink.Fighters()
	if TrainingPanel.Data and me then
		local opp
		for _, m in ipairs(fighters) do
			if m ~= me then
				opp = m
			end
		end
		stepInputs(now)
		stepResult(me, opp)
	end
	if TrainingPanel.Hitboxes then
		stepBoxes(fighters)
	else
		hideBoxes()
	end
end

return TrainingPanel
