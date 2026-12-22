--[[
	BOOT TRANSITION  (StarterPlayerScripts.Duels.BootTransition)   the 8-bit wipe into the main menu on join
	(It replaces the old opening cutscene.) The screen starts covered in a grid of dark pixel blocks. A short
	beat, then the blocks break away in a diagonal sweep from the top left: each one steps down in hard 8-bit
	steps (full, two thirds, a third, gone), and the edge of the sweep flashes gold and red. The main menu's
	own entrance (the logo slam) starts as the sweep begins, so you see it land. About a second in all.
	Any key, click or tap skips it. It plays once per session; MENU MOTION STILL / REDUCE FLASHES skip it.

	BootTransition.Play(playerGui, onReveal) -> true if it started   (onReveal runs once, as the wipe starts)
	BootTransition.Skip()    BootTransition.Playing -> bool    BootTransition.Step(now)    BootTransition.T0
	BootTransition.Reset()   (tests only: lets it play again)
]]
local RunService = game:GetService("RunService")
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local BootTransition = { Playing = false, Cols = 32, Rows = 18 }
local C = Kit.C

local HOLD = 0.18 -- the dark beat before the wipe
local SWEEP = 0.62 -- the wavefront crosses the screen in this long
local STEP = 0.05 -- each block takes this long per 8-bit step
local STEPS = 3

local gui, blocks, conn, played, reveal = nil, {}, nil, false, nil

local function finish()
	BootTransition.Playing = false
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if reveal then
		local f = reveal
		reveal = nil
		f()
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	blocks = {}
end

function BootTransition.Skip()
	if BootTransition.Playing then
		finish()
	end
end

function BootTransition.Reset()
	finish()
	played = false
end

function BootTransition.Play(playerGui, onReveal)
	if played or not playerGui then
		return false
	end
	played = true
	reveal = onReveal
	if Kit.StillMenus or Kit.ReduceMotion then
		finish()
		return false
	end
	BootTransition.Playing = true
	gui = Kit.make("ScreenGui", { Name = "DuelBoot", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60 }, playerGui)
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.None -- (only blocks of colour: over the whole glass, notch and all)
	end)
	local cols, rows = BootTransition.Cols, BootTransition.Rows
	-- each block's delay: its place along the top-left to bottom-right diagonal, with a little jitter so the
	-- edge is ragged like an old console wipe
	local rng = Random.new(11)
	for y = 1, rows do
		for x = 1, cols do
			local d = ((x - 1) / cols + (y - 1) / rows) / 2
			local f = Kit.make("Frame", { Name = "B" .. x .. "_" .. y, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((x - 0.5) / cols, (y - 0.5) / rows), Size = UDim2.new(1 / cols, 1, 1 / rows, 1) }, gui)
			table.insert(blocks, { F = f, D = d * SWEEP + rng:NextInteger(0, 2) * STEP, W = 1 / cols, H = 1 / rows })
		end
	end
	BootTransition.T0 = os.clock()
	BootTransition.Step(BootTransition.T0)
	conn = RunService.RenderStepped:Connect(function()
		BootTransition.Step(os.clock())
	end)
	return true
end

function BootTransition.Step(now)
	if not (BootTransition.Playing and gui) then
		return
	end
	local e = now - BootTransition.T0 - HOLD
	if e >= 0 and reveal then
		UISound.Play("Wipe")
		local f = reveal
		reveal = nil
		f()
	end
	local left = 0
	for _, b in ipairs(blocks) do
		local k = e < 0 and 0 or math.floor((e - b.D) / STEP) + 1 -- 0 = full, STEPS + 1 = gone
		if k <= 0 then
			b.F.Visible = true
			b.F.BackgroundColor3 = C.Ink
			b.F.Size = UDim2.new(b.W, 1, b.H, 1)
			left += 1
		elseif k <= STEPS then
			local s = 1 - k / (STEPS + 1)
			b.F.Visible = true
			-- the wavefront: gold on the first step, red on the next, then dark
			b.F.BackgroundColor3 = k == 1 and C.Gold or (k == 2 and C.Red or C.Ink)
			b.F.Size = UDim2.fromScale(b.W * s, b.H * s)
			left += 1
		else
			b.F.Visible = false
		end
	end
	if e >= 0 and left == 0 then
		finish()
	end
end

return BootTransition
