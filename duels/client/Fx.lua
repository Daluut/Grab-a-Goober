--[[
	FX  (StarterPlayerScripts.Duels.Fx)   the EffectsController + the ultimate CutsceneController
	Everything here only draws; it reads what the server already decided (attributes on the fighters):
	  HitAt changes      a burst of pixel sparks at the victim in the attacker's colour, a floating damage
	                     number (LastDamage) and a camera shake that grows with the damage
	  BlockedAt changes  a small blue spark and a clink of shake
	  Move = "Ult"       the ULTIMATE cinematic: letterbox bars close in, the screen dims, the fighter's bust
	                     slides across with the name of their ultimate, and their own pattern fills the screen
	                     (DuelConfig Kit.UltFx: Gust, Bolt, Palm, Leaf, Cleave, Scroll, Lantern, Glitch, Pierce,
	                     Bell, Gear, Dawn, Ink, Quake, Iai, Shadow, Cards); UltHitAt (the flurry connected)
	                     brings the white impact flash and the big shake, then it all fades back to the fight
	  landing / dashing  little dust puffs at the feet
	  workspace.DuelShots   each projectile gets a glowing pixel orb and a trail in its owner's colour
	Pixel squares are pooled and capped so effects stay cheap on low-end devices.

	Fx.Init(gui)   the ScreenGui the screen-space layers go in (the HUD)
	Fx.Step(now, dt, views) -> camera shake offset (Vector3); call every frame
	Fx.Spark(pos, color, count, speed)   Fx.Number(pos, text, color)   Fx.Shake(amount, time)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Fx = {}
local C = DuelConfig.Ui
local P = DuelConfig.Pixel
local MAX_BITS = 90
local anchor, layer, cut
local bits = {} -- world pixels: { Gui, Vel, Born, Life, Pos, Grav }
local seen = {} -- [model] = { Hit, Block, Ult }
local shake = { Amount = 0, Until = 0, Len = 0.2 }
local shotGuis = {}
local rng = Random.new()

local function getAnchor()
	if anchor and anchor.Parent then
		return anchor
	end
	anchor = Instance.new("Part")
	anchor.Name = "FxAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.CFrame = CFrame.new(0, 0, 0)
	anchor.Parent = workspace
	return anchor
end

-- a world-space billboard at a point (studs)
local function billboard(pos, w, h)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(w, 0, h, 0)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true
	bb.Adornee = getAnchor()
	bb.StudsOffsetWorldSpace = Vector3.new(pos.X, pos.Y, 1)
	bb.Parent = getAnchor()
	return bb
end

function Fx.Shake(amount, time)
	if amount > shake.Amount * math.clamp((shake.Until - os.clock()) / shake.Len, 0, 1) then
		shake.Amount, shake.Until, shake.Len = amount, os.clock() + time, time
	end
end

-- a burst of square pixels
function Fx.Spark(pos, color, count, speed)
	for _ = 1, count do
		if #bits >= MAX_BITS then
			local old = table.remove(bits, 1)
			old.Gui:Destroy()
		end
		local size = P * rng:NextInteger(2, 4)
		local bb = billboard(pos, size, size)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = rng:NextNumber() < 0.3 and Color3.new(1, 1, 1) or color
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = bb
		local a = rng:NextNumber(0, math.pi * 2)
		local sp = rng:NextNumber(0.4, 1) * (speed or 14)
		table.insert(bits, { Gui = bb, Frame = f, Pos = pos, Vel = Vector2.new(math.cos(a) * sp, math.sin(a) * sp + 4), Born = os.clock(), Life = rng:NextNumber(0.2, 0.42), Grav = 40 })
	end
end

function Fx.Dust(pos, dir)
	for _ = 1, 5 do
		local size = P * 3
		local bb = billboard(pos, size, size)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(200, 190, 175)
		f.BackgroundTransparency = 0.3
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = bb
		table.insert(bits, { Gui = bb, Frame = f, Pos = pos, Vel = Vector2.new((dir or rng:NextNumber(-1, 1)) * rng:NextNumber(2, 6), rng:NextNumber(0.5, 3)), Born = os.clock(), Life = 0.35, Grav = 0 })
	end
end

function Fx.Number(pos, text, color)
	local bb = billboard(pos, 3, 1.2)
	local t = Kit.text(bb, { Text = text, TextColor3 = color, Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	table.insert(bits, { Gui = bb, Frame = t, Text = true, Pos = pos, Vel = Vector2.new(rng:NextNumber(-1, 1), 5), Born = os.clock(), Life = 0.7, Grav = 6 })
end

-- ULTIMATE CUT-IN ---------------------------------------------------------------------------------------
-- patterns: each piece is a Frame; fn(piece, i, k, t) places it (k = piece index 0..1, t = seconds in)
local function piece(parent)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Parent = parent
	return f
end

local PATTERNS = {
	Gust = { 26, function(f, i, k, t, c1, c2, dir)
		local x = ((k * 7.3 + t * (1.6 + k)) % 1.4) - 0.2
		f.Position = UDim2.fromScale(dir > 0 and x or 1 - x, (k * 13.7) % 1)
		f.Size = UDim2.fromScale(0.12 + k * 0.2, 0.006 + (i % 3) * 0.003)
		f.BackgroundColor3 = i % 4 == 0 and c2 or c1
		f.BackgroundTransparency = 0.2 + (i % 3) * 0.2
	end },
	Bolt = { 30, function(f, i, k, t, c1, c2)
		local bolt = math.floor((i - 1) / 6)
		local seg = (i - 1) % 6
		local seed = math.floor(t * 12) + bolt * 31
		local x = 0.15 + bolt * 0.18 + math.sin(seed * 2.3 + seg) * 0.03
		f.Position = UDim2.fromScale(x, seg / 6 + 0.08)
		f.Size = UDim2.fromScale(0.008, 1 / 6 + 0.01)
		f.Rotation = math.sin(seed + seg * 1.7) * 30
		f.BackgroundColor3 = (seg + bolt) % 2 == 0 and c1 or c2
		f.BackgroundTransparency = (math.floor(t * 20 + bolt) % 3 == 0) and 0.8 or 0
	end },
	Palm = { 16, function(f, i, k, t, c1, c2)
		local g = (t * 1.5 + k) % 1
		f.Position = UDim2.fromScale(0.5 + math.sin(i * 2.1) * 0.25, 0.5 + math.cos(i * 1.3) * 0.2)
		f.Size = UDim2.fromScale(0.05 + g * 0.18, 0.09 + g * 0.3)
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.3 + g * 0.7
	end },
	Leaf = { 28, function(f, i, k, t, c1, c2)
		local a = k * math.pi * 2 + t * (2 + k)
		local r = 0.1 + ((k * 3.1 + t * 0.4) % 1) * 0.4
		f.Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r * 0.9)
		f.Size = UDim2.fromScale(0.014, 0.024)
		f.Rotation = a * 57
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1
	end },
	Cleave = { 6, function(f, i, k, t, c1, c2)
		local g = math.clamp((t * 2.5 - k * 1.2) % 1.6, 0, 1)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1.4 * g, 0.02 + (1 - g) * 0.03)
		f.Rotation = -35 + i * 14
		f.BackgroundColor3 = i % 2 == 0 and c2 or c1
		f.BackgroundTransparency = g
	end },
	Scroll = { 30, function(f, i, k, t, c1, c2)
		local col = (i - 1) % 10
		f.Position = UDim2.fromScale(0.05 + col * 0.1, ((k * 5.7 + t * (0.4 + (i % 4) * 0.12)) % 1.2) - 0.1)
		f.Size = UDim2.fromScale(0.02, 0.04)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.15
	end },
	Lantern = { 14, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.5, 0.55)
		f.Size = UDim2.fromScale(1.2, 0.014)
		f.Rotation = k * 180 + t * 25
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.45 + 0.3 * math.sin(t * 6 + i)
	end },
	Glitch = { 22, function(f, i, k, t, c1, c2)
		local s = math.floor(t * 15) + i * 7
		f.Position = UDim2.fromScale((math.sin(s * 3.7) + 1) / 2, (math.cos(s * 1.9) + 1) / 2)
		f.Size = UDim2.fromScale(0.05 + (s % 5) * 0.06, 0.01 + (s % 3) * 0.012)
		f.BackgroundColor3 = s % 2 == 0 and c1 or c2
		f.BackgroundTransparency = (s % 4 == 0) and 1 or 0.2
	end },
	Pierce = { 12, function(f, i, k, t, c1, c2, dir)
		local g = (t * 2.2 + k) % 1
		local x = dir > 0 and (-0.3 + g * 1.6) or (1.3 - g * 1.6)
		f.Position = UDim2.fromScale(x, 0.2 + k * 0.6)
		f.Size = UDim2.fromScale(0.5, 0.012)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1 + g * 0.6
	end },
	Bell = { 10, function(f, i, k, t, c1, c2)
		local g = (t * 1.2 + k) % 1
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(0.02 + g * 0.9, 0.04 + g * 1.6)
		f.BackgroundTransparency = 1
		local s = f:FindFirstChild("Ring") or Instance.new("UIStroke")
		s.Name = "Ring"
		s.Thickness = 4
		s.Color = i % 2 == 0 and c1 or c2
		s.Transparency = g
		s.Parent = f
	end },
	Gear = { 8, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.12 + ((i - 1) % 4) * 0.25, i <= 4 and 0.3 or 0.72)
		f.Size = UDim2.fromScale(0.07, 0.12)
		f.Rotation = t * (i % 2 == 0 and 180 or -180)
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.25
	end },
	Dawn = { 16, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.5, 1)
		f.Size = UDim2.fromScale(0.02, 1.6 * math.clamp(t * 1.5, 0, 1))
		f.Rotation = -80 + k * 160
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.25
	end },
	Ink = { 14, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.4 - k * 0.5, 0, 1)
		f.Position = UDim2.fromScale((math.sin(i * 4.1) + 1) / 2, (math.cos(i * 2.7) + 1) / 2)
		f.Size = UDim2.fromScale(0.03 + g * 0.12, 0.05 + g * 0.2)
		f.BackgroundColor3 = i % 4 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1
	end },
	Quake = { 12, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.8 - k * 0.6, 0, 1)
		f.AnchorPoint = Vector2.new(0.5, 1)
		f.Position = UDim2.fromScale(0.06 + k * 0.88, 1)
		f.Size = UDim2.fromScale(0.008, g * (0.3 + (i % 3) * 0.15))
		f.Rotation = math.sin(i * 3) * 18
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0
	end },
	Iai = { 3, function(f, i, k, t, c1, c2, dir)
		local g = math.clamp(t * 3 - (i - 1) * 0.3, 0, 1)
		f.Position = UDim2.fromScale(0.5, 0.5 + (i - 2) * 0.06)
		f.Size = UDim2.fromScale(g * 1.6, i == 2 and 0.014 or 0.005)
		f.Rotation = dir * -12
		f.BackgroundColor3 = i == 2 and c2 or c1
		f.BackgroundTransparency = 0
	end },
	Shadow = { 20, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.2, 0, 1)
		local side = (i - 1) % 4
		local off = (k * 2.7) % 1
		if side < 2 then
			f.Position = UDim2.fromScale(side == 0 and g * 0.25 or 1 - g * 0.25, off)
			f.Size = UDim2.fromScale(0.5, 0.08)
		else
			f.Position = UDim2.fromScale(off, side == 2 and g * 0.25 or 1 - g * 0.25)
			f.Size = UDim2.fromScale(0.08, 0.5)
		end
		f.BackgroundColor3 = i % 6 == 0 and c2 or c1
		f.BackgroundTransparency = 0.15
	end },
	Cards = { 24, function(f, i, k, t, c1, c2, dir)
		local x = ((k * 4.3 + t * 1.3) % 1.3) - 0.15
		f.Position = UDim2.fromScale(dir > 0 and x or 1 - x, 0.1 + ((k * 9.1) % 0.8))
		f.Size = UDim2.fromScale(0.04, 0.008)
		f.Rotation = t * 400 * (i % 2 == 0 and 1 or -1)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0
	end },
}
Fx.Patterns = PATTERNS

function Fx.Init(gui)
	layer = Kit.make("Frame", { Name = "Fx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, gui)
	cut = {}
	cut.Dim = Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, layer)
	cut.Pattern = Kit.make("Frame", { Name = "Pattern", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 16, ClipsDescendants = true }, layer)
	cut.Top = Kit.make("Frame", { Name = "BarTop", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	cut.Bot = Kit.make("Frame", { Name = "BarBottom", BackgroundColor3 = Color3.new(0, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	cut.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Ink, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 0.32), Rotation = -6, ZIndex = 17, ClipsDescendants = true }, layer)
	cut.BandEdge = Kit.make("UIStroke", { Color = C.Gold, Thickness = 4 }, cut.Band)
	cut.Bust = Kit.make("Frame", { Name = "BustBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3, 0.5), Size = UDim2.fromScale(0.3, 1.6), Rotation = 6, ZIndex = 17 }, cut.Band)
	cut.Name = Kit.text(cut.Band, { Name = "UltName", Text = "", TextColor3 = C.Paper, ZIndex = 18, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.55), Size = UDim2.fromScale(0.5, 0.3), Rotation = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Who = Kit.text(cut.Band, { Name = "Who", Text = "", TextColor3 = C.Gold, ZIndex = 18, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.28), Size = UDim2.fromScale(0.3, 0.14), Rotation = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 19 }, layer)
	cut.Pieces = {}
	cut.Active = nil
end

-- start the cinematic for a fighter's ultimate
function Fx.Ultimate(model)
	if not cut then
		return
	end
	local n = model:GetAttribute("FighterId") or 1
	local r = DuelConfig.Roster[n] or DuelConfig.Roster[1]
	for _, p in ipairs(cut.Pieces) do
		p:Destroy()
	end
	cut.Pieces = {}
	local pat = PATTERNS[r.Kit.UltFx] or PATTERNS.Gust
	for i = 1, pat[1] do
		table.insert(cut.Pieces, piece(cut.Pattern))
	end
	for _, p in ipairs(cut.Pieces) do
		p.ZIndex = 16
	end
	if cut.Art then
		FighterArt.Set(cut.Art, n)
	else
		cut.Art = FighterArt.Sprite(cut.Bust, n, { Name = "Bust", ZIndex = 17, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 1) }, nil, false)
	end
	cut.Name.Text = r.Kit.Ult
	cut.Name.TextColor3 = r.Kit.UltColor2
	cut.Who.Text = r.Name
	cut.BandEdge.Color = r.Kit.UltColor
	cut.Band.BackgroundColor3 = r.Kit.UltColor:Lerp(C.Ink, 0.75)
	cut.Active = { Model = model, T0 = os.clock(), Pat = pat, C1 = r.Kit.UltColor, C2 = r.Kit.UltColor2, Dir = model:GetAttribute("Face") or 1, Impact = nil }
	Fx.Shake(0.15, 0.6)
end

local CUT_IN = 0.6 -- = the ultimate's startup: the cut-in plays while it winds up
local function stepCut(now)
	local a = cut and cut.Active
	if not a then
		return
	end
	local t = now - a.T0
	local hitAt = a.Model.Parent and a.Model:GetAttribute("UltHitAt")
	if hitAt and not a.Impact and hitAt >= (a.Model:GetAttribute("ActionAt") or 0) - 0.05 then
		a.Impact = now
		cut.Flash.BackgroundTransparency = Kit.flash(0) -- (REDUCE FLASHES: a soft one)
		Fx.Shake(0.5, 0.5)
	end
	local total = a.Impact and (a.Impact - a.T0 + 1.4) or (CUT_IN + 1.1)
	if t > total or not a.Model.Parent then
		cut.Active = nil
		cut.Band.Visible = false
		cut.Top.Size, cut.Bot.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
		cut.Dim.BackgroundTransparency = 1
		cut.Flash.BackgroundTransparency = 1
		for _, p in ipairs(cut.Pieces) do
			p.Visible = false
		end
		return
	end
	local into = math.clamp(t / 0.15, 0, 1)
	local out = math.clamp((total - t) / 0.3, 0, 1)
	local k = math.min(into, out)
	cut.Top.Size = UDim2.fromScale(1, 0.11 * k)
	cut.Bot.Size = UDim2.fromScale(1, 0.11 * k)
	cut.Dim.BackgroundTransparency = 1 - 0.55 * k
	-- the cut-in band: in during the wind-up, gone when the flurry starts
	local band = t < CUT_IN + 0.1
	cut.Band.Visible = band
	if band then
		local slide = math.clamp(t / 0.18, 0, 1)
		cut.Band.Position = UDim2.fromScale(0.5 + (1 - slide) * a.Dir * -1.2, 0.5)
		cut.Bust.Position = UDim2.fromScale(0.3 - t * 0.04 * a.Dir, 0.5)
	end
	for i, p in ipairs(cut.Pieces) do
		p.Visible = true
		a.Pat[2](p, i, (i - 1) / #cut.Pieces, t, a.C1, a.C2, a.Dir)
		if out < 1 then
			p.BackgroundTransparency = 1 - (1 - p.BackgroundTransparency) * out
		end
	end
	cut.Flash.BackgroundTransparency = math.min(1, cut.Flash.BackgroundTransparency + 0.06)
end

local function rootPos(model)
	local r = model:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

-- defence moments (attribute on the fighter it happened to / by): sound, spark colour, spark size
Fx.Events = {
	{ "ParryAt", "Parry", Color3.fromRGB(255, 255, 255), 10 },
	{ "GuardBreakAt", "GuardBreak", Color3.fromRGB(214, 52, 64), 14 },
	{ "ThrowAt", "Throw", Color3.fromRGB(246, 196, 72), 8 },
	{ "TechAt", "Tech", Color3.fromRGB(92, 232, 246), 8 },
	{ "BurstAt", "Burst", Color3.fromRGB(246, 196, 72), 18 },
}
-- repeated hits never sound the same twice: a small random pitch, a touch higher as a combo grows
local pitchRng = Random.new()
function Fx.HitPitch(combo)
	return pitchRng:NextNumber(0.94, 1.06) * (1 + math.min(combo or 0, 10) * 0.012)
end

function Fx.Step(now, dt, views)
	dt = math.min(dt or 1 / 60, 0.1)
	-- watch the fighters
	for model in pairs(views or {}) do
		local s = seen[model]
		if not s then
			s = { Hit = model:GetAttribute("HitAt") or 0, Block = model:GetAttribute("BlockedAt") or 0, Ult = 0, Ground = true, Ev = {} }
			for _, e in ipairs(Fx.Events) do
				s.Ev[e[1]] = model:GetAttribute(e[1]) or 0
			end
			seen[model] = s
		end
		local pos = rootPos(model)
		if pos then
			local hit = model:GetAttribute("HitAt") or 0
			local blocked = model:GetAttribute("BlockedAt") or 0
			local dmg = model:GetAttribute("LastDamage") or 0
			if blocked > s.Block then
				s.Block = blocked
				Fx.Spark(pos + Vector3.new(0, 0.4, 0), C.Cyan, 6, 9)
				Fx.Shake(0.04, 0.08)
				UISound.Play("Block")
			end
			if hit > s.Hit then
				s.Hit = hit
				if blocked < hit - 0.01 then
					-- the attacker's colour: whoever else is in the arena
					local color = C.Gold
					for m in pairs(views) do
						if m ~= model then
							local r = DuelConfig.Roster[m:GetAttribute("FighterId") or 1]
							color = r and r.Accent or color
						end
					end
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), color, math.clamp(math.floor(dmg * 1.2), 5, 16), 10 + dmg)
					Fx.Number(pos + Vector3.new(0, 2.6, 0), tostring(dmg), dmg >= 10 and C.Red or C.Paper)
					Fx.Shake(math.clamp(dmg / 40, 0.05, 0.35), 0.12 + dmg / 80)
					local combo = 0
					for m in pairs(views) do
						if m ~= model then
							combo = m:GetAttribute("Combo") or 0
						end
					end
					UISound.Play(dmg >= 9 and "HitHeavy" or "HitLight", Fx.HitPitch(combo))
				end
			end
			for _, e in ipairs(Fx.Events) do
				local at = model:GetAttribute(e[1]) or 0
				if at > s.Ev[e[1]] then
					s.Ev[e[1]] = at
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), e[3], e[4], 12)
					if e[1] == "GuardBreakAt" or e[1] == "BurstAt" then
						Fx.Shake(0.15, 0.2)
					end
					UISound.Play(e[2])
				end
			end
			-- the ultimate starts
			if model:GetAttribute("Action") == "attack" and model:GetAttribute("Move") == "Ult" then
				local at = model:GetAttribute("ActionAt") or 0
				if at > s.Ult + 0.5 then
					s.Ult = at
					Fx.Ultimate(model)
					UISound.Play("Ult")
				end
			end
			-- dust on landing
			local v = model:FindFirstChild("HumanoidRootPart").AssemblyLinearVelocity
			local feet = pos.Y - DuelConfig.RootHeight()
			local grounded = feet <= DuelConfig.Arena.FloorY + 0.15
			if grounded and not s.Ground and v.Y < -8 then
				Fx.Dust(Vector3.new(pos.X, DuelConfig.Arena.FloorY + 0.15, 0))
				UISound.Play("Land")
			end
			s.Ground = grounded
		end
	end
	for m in pairs(seen) do
		if not m.Parent then
			seen[m] = nil
		end
	end
	-- world pixels
	for i = #bits, 1, -1 do
		local b = bits[i]
		local age = now - b.Born
		if age >= b.Life or not b.Gui.Parent then
			b.Gui:Destroy()
			table.remove(bits, i)
		else
			b.Vel = b.Vel - Vector2.new(0, b.Grav * dt)
			b.Pos = b.Pos + Vector3.new(b.Vel.X * dt, b.Vel.Y * dt, 0)
			-- snap to the art-pixel grid so they move in pixel steps
			b.Gui.StudsOffsetWorldSpace = Vector3.new(math.floor(b.Pos.X / P + 0.5) * P, math.floor(b.Pos.Y / P + 0.5) * P, 1)
			local fade = math.clamp((age / b.Life - 0.6) / 0.4, 0, 1)
			if b.Text then
				b.Frame.TextTransparency, b.Frame.TextStrokeTransparency = fade, fade
			else
				b.Frame.BackgroundTransparency = fade
			end
		end
	end
	-- projectiles: a glowing orb and a short trail
	local folder = workspace:FindFirstChild("DuelShots")
	if folder then
		for _, shot in ipairs(folder:GetChildren()) do
			if not shotGuis[shot] and MatchLink.Mine(shot) then
				UISound.Play("Shot")
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.new(1.6, 0, 1.6, 0)
				bb.LightInfluence = 0
				bb.AlwaysOnTop = true
				bb.Adornee = shot
				local col = shot:GetAttribute("Color") or C.Gold
				for j = 1, 3 do
					local f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.AnchorPoint = Vector2.new(0.5, 0.5)
					f.Position = UDim2.fromScale(0.5, 0.5)
					local sz = ({ 1, 0.66, 0.33 })[j]
					f.Size = UDim2.fromScale(sz, sz)
					f.BackgroundColor3 = j == 3 and Color3.new(1, 1, 1) or col
					f.BackgroundTransparency = j == 1 and 0.6 or 0
					f.Parent = bb
				end
				bb.Parent = shot
				shotGuis[shot] = { Gui = bb, Color = col }
			end
			local g = shotGuis[shot] -- shots of other matches on the server are not ours to draw
			if g then
				if math.random() < 0.6 then
					Fx.Spark(shot.Position, g.Color, 1, 3)
				end
				g.Gui.Frame.Rotation = now * 360
			end
		end
	end
	for shot in pairs(shotGuis) do
		if not shot.Parent then
			shotGuis[shot] = nil
		end
	end
	stepCut(now)
	-- camera shake
	local left = shake.Until - now
	if left <= 0 then
		return Vector3.zero
	end
	local amt = shake.Amount * (left / shake.Len) * (Kit.ReduceMotion and 0 or 1) -- Settings: SCREEN SHAKE OFF
	return Vector3.new(rng:NextNumber(-1, 1) * amt, rng:NextNumber(-1, 1) * amt, 0)
end

return Fx
