--[[
	INTRO SCENE  (StarterPlayerScripts.Duels.IntroScene)   the short cinematic when you join (DuelConfig.Intro)
	A lantern flickers on in the dark while two lines type out; three fighters flash past in slanted panels
	(their face, name and title, Persona-style); a white flash; the ANIME DUELS logo slams in; then it fades
	to the main menu. Any key, click or tap skips it at once. It plays once per session.

	IntroScene.Play(playerGui) -> true if it started    IntroScene.Skip()    IntroScene.Replay(playerGui)    IntroScene.Playing -> bool
	IntroScene.Step(now)  (its own RenderStepped drives it; tests may call it)    IntroScene.Phase -> name
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))

local IntroScene = { Playing = false, Phase = nil }
local C = Kit.C
local I = DuelConfig.Intro
local gui, ui, t0, conn, played, closing = nil, {}, 0, nil, false, nil

-- the timeline (seconds from the start)
local LINES_END = 2.2
local HERO_LEN = 0.75
local function heroesEnd()
	return LINES_END + (I.Heroes or 3) * HERO_LEN
end

local function finish()
	IntroScene.Playing = false
	IntroScene.Phase = "done"
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
end

-- any key / click / tap: fade out now
function IntroScene.Skip()
	if IntroScene.Playing and not closing then
		closing = os.clock()
		UISound.Play("Back")
	end
end

local function face(parent, n, right)
	local A = DuelConfig.Art.Portraits
	if A and (tonumber(A.Id) or 0) > 0 then
		local i = n - 1
		local off = Vector2.new(((i % A.PerRow) * 4) * A.Cell, math.floor(i / A.PerRow) * A.Cell)
		local img = Kit.make("ImageLabel", {
			Name = "Face",
			BackgroundTransparency = 1,
			Image = "rbxassetid://" .. tostring(A.Id),
			ImageRectOffset = right and off + Vector2.new(A.Cell, 0) or off,
			ImageRectSize = Vector2.new(right and -A.Cell or A.Cell, A.Cell),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(right and 0.7 or 0.3, 1.08),
			Size = UDim2.fromScale(0.5, 1.2),
			ZIndex = 4,
		}, parent)
		pcall(function()
			img.ResampleMode = Enum.ResamplerMode.Pixelated
		end)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, img)
		return img
	end
	local box = Kit.make("Frame", { Name = "FaceBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(right and 0.7 or 0.3, 1.05), Size = UDim2.fromScale(0.5, 1.1), ZIndex = 4 }, parent)
	FighterArt.Sprite(box, n, { Name = "Bust", ZIndex = 4, Size = UDim2.fromScale(1, 1) }, "face", right)
	return box
end

function IntroScene.Play(playerGui)
	if played or not (I and I.Enabled) then
		return false
	end
	played = true
	IntroScene.Playing, IntroScene.Phase, closing = true, "lines", nil
	gui = Kit.make("ScreenGui", { Name = "DuelIntro", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 45 }, playerGui)
	local veil = Kit.make("TextButton", { Name = "Veil", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 1) }, gui)
	veil.Activated:Connect(IntroScene.Skip)
	ui.Veil = veil
	local stage = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, ClipsDescendants = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	ui.Stage = stage
	-- 1: a lantern in the dark, and the lines
	local lantern = Kit.make("Frame", { Name = "Lantern", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.06, 0.16) }, stage)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 0.7 }, lantern)
	ui.Glow = {} -- a stepped pixel glow: three squares, fainter as they grow
	for g = 1, 3 do
		ui.Glow[g] = Kit.make("Frame", { Name = "Glow" .. g, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(255, 150, 60), BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(1 + g * 0.8, 0.75 + g * 0.45) }, lantern)
	end
	Kit.make("Frame", { Name = "Cap", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.1, 0.12), Size = UDim2.fromScale(0.8, 0.1) }, lantern)
	ui.Body = Kit.make("Frame", { Name = "Body", BackgroundColor3 = C.Red, BackgroundTransparency = 1, Position = UDim2.fromScale(0.15, 0.22), Size = UDim2.fromScale(0.7, 0.62) }, lantern)
	ui.Flame = Kit.make("Frame", { Name = "Flame", BackgroundColor3 = C.Gold, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.36, 0.4) }, ui.Body)
	Kit.make("Frame", { Name = "Foot", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.1, 0.84), Size = UDim2.fromScale(0.8, 0.08) }, lantern)
	Kit.make("Frame", { Name = "String", BackgroundColor3 = C.Plum, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.new(0, 2, 3, 0) }, lantern)
	ui.Lines = {}
	for i, line in ipairs(I.Lines or {}) do
		ui.Lines[i] = Kit.text(stage, { Name = "Line" .. i, Text = "", Full = nil, TextColor3 = i == #I.Lines and C.Gold or C.Paper, Position = UDim2.fromScale(0.15, 0.56 + (i - 1) * 0.07), Size = UDim2.fromScale(0.7, 0.045) })
		ui.Lines[i]:SetAttribute("Full", line)
		Kit.cap(ui.Lines[i], 30)
	end
	-- 2: fighters flash past (random, never the same one twice)
	ui.Heroes = {}
	local pool = {}
	for n = 1, #DuelConfig.Roster do
		pool[n] = n
	end
	local rng = Random.new(os.time())
	for i = 1, math.min(I.Heroes or 3, #pool) do
		local n = table.remove(pool, rng:NextInteger(1, #pool))
		local r = DuelConfig.Roster[n]
		local right = i % 2 == 0
		local panel = Kit.make("Frame", { Name = "Hero" .. i, BackgroundColor3 = r.Accent:Lerp(C.Ink, 0.55), Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 0.62), Rotation = right and 6 or -6, ClipsDescendants = true, ZIndex = 3 }, stage)
		Kit.make("Frame", { Name = "EdgeTop", BackgroundColor3 = r.Accent, Size = UDim2.fromScale(1, 0.025), ZIndex = 5 }, panel)
		Kit.make("Frame", { Name = "EdgeBot", BackgroundColor3 = C.Paper, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.012), ZIndex = 5 }, panel)
		for k = 1, 5 do -- speed lines
			Kit.make("Frame", { Name = "Speed" .. k, BackgroundColor3 = r.Accent, BackgroundTransparency = 0.6, Position = UDim2.fromScale(((k * 0.37) % 1) * 0.8, 0.12 + k * 0.15), Size = UDim2.fromScale(0.3, 0.01), ZIndex = 3 }, panel)
		end
		face(panel, n, right)
		local name = Kit.text(panel, { Name = "Name", Text = r.Name, TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, Position = UDim2.fromScale(right and 0.16 or 0.42, 0.3), Size = UDim2.fromScale(0.42, 0.24), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, name)
		Kit.text(panel, { Name = "Line", Text = string.upper(r.Title or ""), TextColor3 = r.Accent, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, Position = UDim2.fromScale(right and 0.16 or 0.42, 0.56), Size = UDim2.fromScale(0.42, 0.08), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		ui.Heroes[i] = { Frame = panel, Right = right, N = n }
	end
	-- 3: the logo
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.6, 0.34), ZIndex = 8 }, stage)
	ui.LogoScale = Kit.make("UIScale", { Scale = 1 }, logo)
	for i = 0, 2 do
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.04 + i * 0.05, 0.58 - i * 0.07), Size = UDim2.fromScale(0.9, 0.07), ZIndex = 8 }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.2), ZIndex = 9 })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = C.Gold, Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(1, 0.5), ZIndex = 9 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 5 }, title)
	ui.Press = Kit.text(stage, { Name = "Press", Text = "PRESS ANY KEY", Visible = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.4, 0.045), ZIndex = 9 })
	ui.Logo = logo
	ui.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, gui)
	ui.Fade = Kit.make("Frame", { Name = "Fade", BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 21 }, gui)
	ui.SkipHint = Kit.text(gui, { Name = "SkipHint", Text = "ANY KEY: SKIP", TextColor3 = C.Dim, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.96), Size = UDim2.fromScale(0.16, 0.03), ZIndex = 22 })
	t0 = os.clock()
	IntroScene.T0 = t0
	conn = RunService.RenderStepped:Connect(function()
		IntroScene.Step(os.clock())
	end)
	IntroScene.Step(t0)
	return true
end

-- watch it again (Settings > CREDITS)
function IntroScene.Replay(playerGui)
	if IntroScene.Playing then
		return false
	end
	played = false
	return IntroScene.Play(playerGui)
end

function IntroScene.Step(now)
	if not (IntroScene.Playing and gui) then
		return
	end
	local t = now - t0
	if closing then
		local k = math.clamp((now - closing) / 0.25, 0, 1)
		ui.Fade.BackgroundTransparency = 1 - k
		if k >= 1 then
			finish()
		end
		return
	end
	if t >= (I.Length or 7.2) then
		closing = now
		return
	end
	-- 1: lantern and lines
	local lit = math.clamp((t - 0.2) / 0.5, 0, 1)
	local flick = 0.5 + 0.5 * math.sin(t * 13) * math.sin(t * 5.3)
	ui.Body.BackgroundTransparency = 1 - lit
	ui.Flame.BackgroundTransparency = 1 - lit * (0.75 + 0.25 * flick)
	for g, f in ipairs(ui.Glow) do
		f.BackgroundTransparency = 1 - lit * (0.22 - g * 0.06 + 0.04 * flick)
	end
	local per = (LINES_END - 0.5) / math.max(#ui.Lines, 1)
	for i, l in ipairs(ui.Lines) do
		local full = l:GetAttribute("Full") or ""
		local k = math.clamp((t - 0.5 - (i - 1) * per) / (per * 0.8), 0, 1)
		l.Text = string.sub(full, 1, math.floor(#full * k + 0.5))
	end
	local inLines = t < LINES_END
	for _, l in ipairs(ui.Lines) do
		l.Visible = inLines
	end
	ui.Stage.Lantern.Visible = inLines
	-- 2: heroes, one after another, sliding across
	local hEnd = heroesEnd()
	for i, h in ipairs(ui.Heroes) do
		local a = LINES_END + (i - 1) * HERO_LEN
		local k = (t - a) / HERO_LEN
		h.Frame.Visible = k >= 0 and k < 1
		if h.Frame.Visible then
			-- fast in, slow drift, fast out
			local x = k < 0.2 and (1 - k / 0.2) or (k > 0.85 and -(k - 0.85) / 0.15 or 0)
			local drift = (k - 0.5) * 0.04
			local dir = h.Right and 1 or -1
			h.Frame.Position = UDim2.fromScale(0.5 + dir * (x * 1.2 + drift), 0.5)
		end
	end
	if t >= LINES_END and t < hEnd then
		IntroScene.Phase = "heroes"
	end
	-- 3: flash, logo slam, press any key
	if t >= hEnd then
		IntroScene.Phase = "logo"
		local f = t - hEnd
		ui.Logo.Visible = true
		ui.Flash.BackgroundTransparency = Kit.flash(math.clamp(f / 0.35, 0, 1)) -- (REDUCE FLASHES: a soft one)
		ui.LogoScale.Scale = 2.2 - 1.2 * (1 - (1 - math.clamp(f / 0.18, 0, 1)) ^ 3)
		ui.Press.Visible = f > 0.8 and (math.floor(t * 2.5) % 2 == 0)
	else
		ui.Logo.Visible = false
	end
end

return IntroScene
