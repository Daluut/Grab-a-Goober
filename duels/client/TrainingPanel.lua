--[[
	TRAINING PANEL  (StarterPlayerScripts.Duels.TrainingPanel)   the practice read-outs, TRAINING only
	  INPUTS   your last presses, newest on top, with the frames since the press before it (60 per second)
	  FRAMES   the frame data of the move you last used (shared FrameData: startup, active, recovery,
	           advantage on hit and on block, damage), and how your last attack ended: HIT, BLOCKED, PARRIED
	  HITBOXES (off by default) the very boxes the server tests (Boxes.lua): blue = the body that can be hit,
	           yellow = an attack winding up, red = it can land now, purple = a grab's reach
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
local Boxes = require(RS.Duels:WaitForChild("Boxes"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))

local TrainingPanel = { Data = true, Hitboxes = false }
local C = DuelConfig.Ui
local LINES = 10
local SHORT = {
	Left = "<", Right = ">", Jump = "^", Down = "v", Light = "LIGHT", Heavy = "HEAVY", Block = "BLOCK", Dodge = "DASH",
	Ability1 = "SKILL 1", Ability2 = "SKILL 2", Ultimate = "ULT", Grab = "GRAB", Up = "UP", Burst = "BURST", Pause = "PAUSE",
}
local root, inputs, frames, result
local lastMove, lastResult = nil, ""
local pool, used = {}, 0 -- box parts, reused
local HURT, WINDUP, LIVE, GRAB = Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 210, 60), Color3.fromRGB(255, 60, 60), Color3.fromRGB(190, 90, 255)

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

-- draw one box (studs from the feet) as a flat see-through part
local function draw(name, b, x, y, color, z)
	used += 1
	local p = pool[used]
	if not p or not p.Parent then
		p = Kit.make("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.SmoothPlastic,
		}, workspace)
		pool[used] = p
	end
	p.Name = name
	p.Size = Vector3.new(math.max(b.R - b.L, 0.05), math.max(b.T - b.B, 0.05), 0.2)
	p.CFrame = CFrame.new(x + (b.L + b.R) / 2, y + (b.B + b.T) / 2, z)
	p.Color = color
	p.Transparency = 0.6
end

local function hideBoxes()
	for i = used + 1, #pool do
		pool[i].Transparency = 1
	end
	used = 0
end

local function stepBoxes(fighters)
	used = 0
	for _, m in ipairs(fighters) do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r then
			local x, y = r.Position.X, r.Position.Y - DuelConfig.RootHeight()
			local floor = m:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
			local id, skin, face = m:GetAttribute("FighterId") or 1, m:GetAttribute("Skin"), m:GetAttribute("Face") or 1
			draw("Hurtbox", Boxes.Hurt(m, y > floor + 0.6), x, y, HURT, 1)
			local act = m:GetAttribute("Action")
			local age = DuelConfig.Now() - (m:GetAttribute("ActionAt") or 0)
			local name = m:GetAttribute("Move") or ""
			local mv = act == "attack" and Moves.Get(name)
			if mv and mv.Steps then -- an ultimate: each blow while it lasts
				for _, step in ipairs(mv.Steps) do
					if step.Hit and age >= step.At and age < step.At + (step.Window or 0.08) then
						draw("Hitbox", Boxes.Hit(id, step.Hit, face, skin), x, y, LIVE, 1.2)
					end
				end
			elseif mv and mv.Reach and not mv.Shot and age < mv.Startup + mv.Active then
				draw("Hitbox", Boxes.Hit(id, name, face, skin), x, y, age >= mv.Startup and LIVE or WINDUP, 1.2)
			elseif act == "throw" and age < DuelConfig.Combat.Throw.Startup + DuelConfig.Combat.Throw.Active then
				local w = DuelConfig.Combat.Throw.Range
				draw("Hitbox", { L = face > 0 and 0 or -w, R = face > 0 and w or 0, B = 1.5, T = 4 }, x, y, GRAB, 1.2)
			end
		end
	end
	local n = used
	hideBoxes()
	used = n
end

function TrainingPanel.Step(now)
	if not root then
		return
	end
	local on = TrainingPanel.Active()
	-- (on a phone the queue's strip needs that place while you wait for a match)
	local waiting = Kit.Compact() and (Players.LocalPlayer:GetAttribute("Queue") or "") ~= ""
	root.Visible = on and TrainingPanel.Data and not waiting
	if not on then
		used = 0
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
		used = 0
		hideBoxes()
	end
end

return TrainingPanel
