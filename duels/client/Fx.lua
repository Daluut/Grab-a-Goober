--[[
	FX  (StarterPlayerScripts.Duels.Fx)   the EffectsController + the ultimate CutsceneController
	Everything here only draws; it reads what the server already decided (attributes on the fighters):
	  HitAt changes      a burst of pixel sparks at the victim in the attacker's colour, a floating damage
	                     number (LastDamage) and a camera shake that grows with the damage
	  BlockedAt changes  a small blue spark and a clink of shake
	  Move = "Ult_*"     the ULTIMATE cinematic: letterbox bars close in, the screen dims, the fighter's face fills
	                     their side of the screen in a slanted panel of their colour (the HUD portrait art, huge),
	                     a strip across the top shows their eyes, the ultimate's name slams in on the other side,
	                     and their own pattern fills the screen
	                     (DuelConfig Kit.UltFx: Claws, Bolt, Palm, Leaf, Cleave, Scroll, Lantern, Glitch, Frost,
	                     Bell, Gear, Dawn, Ink, Quake, Iai, Shadow, Cards), each drawn as the fighter's own pixel
	                     emblem (UltMotifs, tools/ult_motifs.py) moving its own way; UltHitAt (the flurry connected)
	                     brings the white impact flash and the big shake, then it all fades back to the fight
	  landing / dashing  little dust puffs at the feet
	  workspace.DuelShots   each projectile gets a glowing pixel orb and a trail in its owner's colour
	PIXEL-ART EFFECTS (PixelFx): every swing draws its own pixel smear in the fighter's colour (Fx.Swings:
	sword arcs, a low sweep, rising and diving arcs, dash speed lines), every clean hit a pixel impact star
	(plus a shockwave ring on heavy hits), a block a small guard ring, landings a dust puff, projectiles a
	spinning pixel orb, and the ultimate's finishing blow a giant arc, star and ring.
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
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local UltMotifs = require(script.Parent:WaitForChild("UltMotifs"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))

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

-- a world billboard exactly N art pixels square (x scale), on the arena's pixel grid, for a PixelFx flipbook
local function pixelBoard(pos, N, scale)
	scale = scale or 1
	local side = N * P * scale
	local bb = billboard(Vector3.new(math.floor(pos.X / P + 0.5) * P, math.floor(pos.Y / P + 0.5) * P, 0), side, side)
	bb.Name = "PixelFx"
	return bb
end

-- play a pixel-art effect at a point in the arena (mirror = facing left)
function Fx.Pixel(pos, shape, color, mirror, scale, fps)
	local N = PixelFx.Shapes[shape].N
	return PixelFx.Play(pixelBoard(pos, N, scale), shape, color, { Mirror = mirror, DestroyHost = true, Fps = fps })
end

-- the smear each move draws when it swings: shape, where (studs in front of the body, up from the root)
Fx.Swings = {
	J1 = { "Slash", 1.1, 0.4 }, J2 = { "Slash", 1.2, 0.2 }, J3 = { "SlashBig", 1.4, 0.3 },
	Air = { "Slash", 1.1, 0.1 }, Air2 = { "Slash", 1.1, 0.3 },
	Low = { "Sweep", 1.2, -1.2 }, Launch = { "SlashUp", 0.9, 0.9 }, Spike = { "SlashDown", 1, -0.2 },
	Rise = { "SlashUp", 0.7, 1 },
}
-- the abilities' swings (by what they are; one that needs none, a throw or a trap, has none)
local KIND_SWING = { Rush = { "Streak", -0.2, 0.2 }, Rise = { "SlashUp", 0.7, 1 }, Charge = { "Streak", -0.2, 0.2 } }
for fighter, a in pairs(DuelConfig.Abilities.List) do
	for slot, def in pairs(a) do
		Fx.Swings[slot .. "_" .. fighter] = KIND_SWING[def.Kind]
		if def.Counter then
			Fx.Swings[slot .. "_" .. fighter .. "_HIT"] = { "SlashBig", 1.2, 0.4 }
		end
	end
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
	Fx.Pixel(pos + Vector3.new(0, 0.5, 0), "Puff", Color3.fromRGB(200, 190, 175), dir and dir < 0, 1, 16)
	for _ = 1, 2 do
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
	Claws = { 12, function(f, i, k, t, c1, c2, dir)
		local g = math.clamp(t * 3 - math.floor((i - 1) / 4) * 0.7, 0, 1)
		local rake = (i - 1) % 4
		f.Position = UDim2.fromScale(0.5 + (rake - 1.5) * 0.13 * dir, 0.5)
		f.Size = UDim2.fromScale(0.02, g * 1.1)
		f.Rotation = dir * 24
		f.BackgroundColor3 = rake % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.1 + (g >= 1 and 0.3 or 0)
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
	Frost = { 18, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.6 - k * 0.4, 0, 1)
		local top = i % 2 == 0
		f.AnchorPoint = Vector2.new(0.5, top and 0 or 1)
		f.Position = UDim2.fromScale(k, top and 0 or 1)
		f.Size = UDim2.fromScale(0.03, g * (0.15 + (i % 4) * 0.08))
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.15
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
Fx.Patterns = PATTERNS -- (the older bar patterns: kept for a kind with no motif)

-- the ULTIMATE MOTIFS: each fighter's cut-in fills with their own pixel-drawn emblem (UltMotifs: a wind curl, a
-- bolt, a palm, a leaf, an axe, a scroll, a lantern...) moving in a way that suits it. Each motion gives a piece's
-- centre (screen fractions), a size multiplier and whether it shows, from its index i, its share k (0..1), the
-- stepped time t and the fighter's facing dir.
local function stream(speed)
	return function(i, k, t, dir)
		local x = ((k * 7.3 + t * (speed + k * 0.5)) % 1.3) - 0.15
		return dir > 0 and x or 1 - x, 0.12 + (k * 13.7) % 0.76, 1, true
	end
end
local MOTION = {
	stream = stream(0.8),
	fast = stream(2.2),
	strike = function(i, k, t) -- flash on and off in place, a new spot every few frames
		local s = math.floor(t * 6 + i * 1.7)
		return 0.08 + ((s * 0.618 + k) % 1) * 0.84, 0.18 + ((s * 0.377 + k * 3.1) % 1) * 0.64, 1.2, (math.floor(t * 12) + i) % 3 ~= 0
	end,
	burst = function(i, k, t) -- out from the middle, growing
		local g = (t * 1.1 + k) % 1
		local a = i * 2.39996
		return 0.5 + math.cos(a) * g * 0.55, 0.5 + math.sin(a) * g * 0.5, 0.6 + g * 0.9, true
	end,
	orbit = function(i, k, t)
		local a = k * math.pi * 2 + t * 1.6
		local r = 0.16 + ((k * 3.1) % 1) * 0.26
		return 0.5 + math.cos(a) * r * 0.62, 0.5 + math.sin(a) * r, 1, true
	end,
	rise = function(i, k, t)
		local y = 1.1 - ((k * 5.7 + t * (0.35 + (i % 4) * 0.08)) % 1.25)
		return 0.06 + ((i * 0.618) % 1) * 0.88 + math.sin(t * 3 + i) * 0.01, y, 1, true
	end,
	jitter = function(i, k, t)
		local s = math.floor(t * 10) + i * 7
		return (math.sin(s * 3.7) + 1) / 2 * 0.9 + 0.05, (math.cos(s * 1.9) + 1) / 2 * 0.8 + 0.1, 0.7 + (s % 3) * 0.3, s % 5 ~= 0
	end,
	erupt = function(i, k, t) -- out of the ground in a wave across the screen
		local g = math.clamp(t * 1.8 - k * 0.8, 0, 1)
		return 0.05 + k * 0.9, 1.05 - g * (0.25 + (i % 3) * 0.12), 0.8 + (i % 2) * 0.4, g > 0
	end,
	close = function(i, k, t) -- from every edge towards the middle, like night closing in
		local a = k * math.pi * 2
		local r = 0.75 - math.clamp(t * 0.9, 0, 0.5) - ((k * 2.7) % 1) * 0.08
		return 0.5 + math.cos(a) * r * 0.7, 0.5 + math.sin(a) * r, 1, true
	end,
}
-- kind -> { motion, pieces, size (share of the screen height) }
Fx.UltMotion = {
	Claws = { "strike", 9, 0.16 }, Bolt = { "strike", 9, 0.16 }, Palm = { "burst", 12, 0.1 }, Leaf = { "orbit", 16, 0.07 },
	Cleave = { "burst", 8, 0.14 }, Scroll = { "rise", 12, 0.09 }, Lantern = { "rise", 10, 0.11 }, Glitch = { "jitter", 14, 0.09 },
	Frost = { "close", 12, 0.11 }, Bell = { "burst", 9, 0.12 }, Gear = { "orbit", 10, 0.11 }, Dawn = { "burst", 10, 0.12 },
	Ink = { "jitter", 12, 0.1 }, Quake = { "erupt", 12, 0.12 }, Iai = { "fast", 5, 0.18 }, Shadow = { "close", 14, 0.09 },
	Cards = { "stream", 16, 0.08 },
}
Fx.UltMotions = MOTION

function Fx.Init(gui)
	layer = Kit.make("Frame", { Name = "Fx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, gui)
	cut = {}
	cut.Dim = Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, layer)
	cut.Pattern = Kit.make("Frame", { Name = "Pattern", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 16, ClipsDescendants = true }, layer)
	cut.Top = Kit.make("Frame", { Name = "BarTop", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	cut.Bot = Kit.make("Frame", { Name = "BarBottom", BackgroundColor3 = Color3.new(0, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	-- the ULTIMATE CUT-IN: the fighter's face, huge, fills their side of the screen in a slanted panel of their
	-- colour; a strip across the top shows a close-up of their eyes; the ultimate's name slams in on the other side
	cut.Band = Kit.make("Frame", { Name = "Band", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 17 }, layer)
	cut.Panel = Kit.make("Frame", { Name = "Panel", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Size = UDim2.fromScale(0.56, 1), ZIndex = 17, ClipsDescendants = true }, cut.Band)
	cut.Lines = {}
	for i = 1, 7 do -- speed lines behind the face: pixel dashes that break up towards the tail, not smooth bars
		local l = Kit.make("Frame", { Name = "Line" .. i, BorderSizePixel = 0, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 17 }, cut.Panel)
		for d, seg in ipairs({ { 0, 0.52 }, { 0.6, 0.2 }, { 0.86, 0.08 }, { 0.98, 0.02 } }) do
			Kit.make("Frame", { Name = "Dash" .. d, BorderSizePixel = 0, Position = UDim2.fromScale(seg[1], 0), Size = UDim2.fromScale(seg[2], 1), ZIndex = 17 }, l)
		end
		cut.Lines[i] = l
	end
	cut.Face = Kit.make("ImageLabel", { Name = "Face", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, AnchorPoint = Vector2.new(0.5, 1), ZIndex = 18 }, cut.Panel)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, cut.Face)
	cut.FaceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), ZIndex = 18 }, cut.Panel) -- (no portrait art: the drawn face goes here)
	cut.Edge = Kit.make("Frame", { Name = "Edge", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.035, 1.5), ZIndex = 19 }, cut.Band)
	cut.Edge2 = Kit.make("Frame", { Name = "Edge2", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.01, 1.5), ZIndex = 19 }, cut.Band)
	cut.Eyes = Kit.make("Frame", { Name = "Eyes", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1, 0.15), ZIndex = 20, ClipsDescendants = true }, cut.Band)
	Kit.make("UIStroke", { Name = "EyesEdge", Color = C.Paper, Thickness = 3 }, cut.Eyes)
	cut.EyesImg = Kit.make("ImageLabel", { Name = "EyesImg", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 20 }, cut.Eyes)
	cut.EyesAspect = Kit.make("UIAspectRatioConstraint", { AspectRatio = 4, DominantAxis = Enum.DominantAxis.Height }, cut.EyesImg)
	-- a slanted plate behind the words so the name reads over any stage
	cut.Plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -5, ZIndex = 20 }, cut.Band)
	cut.PlateBar = Kit.make("Frame", { Name = "Bar", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.06), ZIndex = 20 }, cut.Plate)
	cut.PlateTop = Kit.make("Frame", { Name = "Top", BorderSizePixel = 0, BackgroundColor3 = C.Paper, Size = UDim2.fromScale(1, 0.02), ZIndex = 20 }, cut.Plate)
	cut.Text = Kit.make("Frame", { Name = "Words", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.34), Rotation = -5, ZIndex = 21 }, cut.Band)
	cut.Who = Kit.text(cut.Text, { Name = "Who", Text = "", TextColor3 = C.Gold, ZIndex = 21, Size = UDim2.fromScale(1, 0.26), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Name = Kit.text(cut.Text, { Name = "UltName", Text = "", TextColor3 = C.Paper, ZIndex = 21, Position = UDim2.fromScale(0, 0.3), Size = UDim2.fromScale(1, 0.55), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 19 }, layer)
	cut.Pieces = {}
	cut.Active = nil
end

-- the cut-in face from the portrait sheet (DuelConfig.Art.Portraits, the HUD's faces): the steady face,
-- turned towards the middle of the screen, and a strip of it around the eyes; nil until that art is uploaded
function Fx.CutInFace(n, side, skin)
	local A = DuelConfig.Art.Portraits
	local sheet = DuelConfig.PortraitSheet(n, skin) -- (the skin's faces when worn)
	if not sheet then
		return nil
	end
	local i = (n or 1) - 1
	local off = Vector2.new(((i % A.PerRow) * 4) * A.Cell, math.floor(i / A.PerRow) * A.Cell)
	local cell = A.Cell
	local top, rows = math.floor(cell * 0.46), math.floor(cell * 0.2) -- the eyes' rows (measured on the portrait sheet)
	local flip = side > 0 -- on the right: mirrored, so it looks into the screen
	return {
		Image = "rbxassetid://" .. tostring(sheet),
		Offset = flip and off + Vector2.new(cell, 0) or off,
		Size = Vector2.new(flip and -cell or cell, cell),
		EyesOffset = (flip and off + Vector2.new(cell, 0) or off) + Vector2.new(0, top),
		EyesSize = Vector2.new(flip and -cell or cell, rows),
	}
end

-- a cosmetic the body carries (the server copies the owner's equipped items onto it), when it is that kind
local function worn(model, kind)
	local it = DuelConfig.ShopById[model:GetAttribute(kind) or ""]
	return it and it.Kind == kind and it or nil
end
Fx.Worn = worn

-- start the cinematic for a fighter's ultimate
function Fx.Ultimate(model)
	if not cut then
		return
	end
	local n = model:GetAttribute("FighterId") or 1
	local base = DuelConfig.Roster[n] or DuelConfig.Roster[1]
	local r = base
	local ultFx = worn(model, "UltFx")
	if ultFx then -- an ULTIMATE EFFECT cosmetic: the same cinematic in its two colours
		r = setmetatable({ Kit = setmetatable({ UltColor = ultFx.Color, UltColor2 = ultFx.Color2 or ultFx.Color }, { __index = base.Kit }) }, { __index = base })
	end
	local kind = r.Kit.UltFx
	-- the ultimate itself carries its effects now (UltLooks, cues): the cut-in is just the short name card,
	-- no emblem rain across the screen (UltMotifs / PATTERNS stay for the menus that show them)
	local mo, pat = nil, nil
	local count = 0
	-- the same fighter's ultimate again (rounds, rematches): reuse the emblems already built instead of making
	-- a few hundred frames again; anything else is cleared first
	local key = n .. ":" .. count .. ":" .. (ultFx and ultFx.Id or "")
	for _, p in ipairs(cut.Pieces) do
		if cut.PiecesKey == key then
			p.Visible = false
		else
			p:Destroy()
		end
	end
	if cut.PiecesKey == key and #cut.Pieces == count then
		for _, p in ipairs(cut.Pieces) do
			if mo then
				UltMotifs.Fade(p, 0) -- (the last one faded them out)
			end
		end
	else
		cut.Pieces = {}
		cut.PiecesKey = key
	end
	for i = #cut.Pieces + 1, count do
		if mo then -- the fighter's own pixel emblem, in their two ult colours
			table.insert(cut.Pieces, UltMotifs.Build(cut.Pattern, kind, r.Kit.UltColor, r.Kit.UltColor2, { ZIndex = 16, Size = UDim2.fromScale(mo[3], mo[3]) }))
		else
			table.insert(cut.Pieces, piece(cut.Pattern))
		end
	end
	for _, p in ipairs(cut.Pieces) do
		p.ZIndex = 16
	end
	-- which side of the screen is theirs: the side they stand on against the other fighter
	local side = (model:GetAttribute("Face") or 1) > 0 and -1 or 1
	local me = model:FindFirstChild("HumanoidRootPart")
	for _, other in ipairs(MatchLink.Fighters()) do
		local r2 = other ~= model and other:FindFirstChild("HumanoidRootPart")
		if me and r2 and math.abs(r2.Position.X - me.Position.X) > 0.05 then
			side = me.Position.X < r2.Position.X and -1 or 1
		end
	end
	-- the sharp in-game art (v2): the fighter, full body at a whole-number scale, striking their ultimate's
	-- pose, the same pixels as the fight instead of a blown-up portrait
	local body = FighterArt.V2(n) ~= nil
	local skin = model:GetAttribute("Skin")
	skin = (skin ~= nil and skin ~= "") and skin or nil
	local face = not body and Fx.CutInFace(n, side, skin) or nil
	cut.Body = body
	cut.Face.Visible = face ~= nil
	cut.Eyes.Visible = face ~= nil
	if face then
		cut.Face.Image, cut.Face.ImageRectOffset, cut.Face.ImageRectSize = face.Image, face.Offset, face.Size
		cut.EyesImg.Image, cut.EyesImg.ImageRectOffset, cut.EyesImg.ImageRectSize = face.Image, face.EyesOffset, face.EyesSize
		cut.EyesAspect.AspectRatio = math.abs(face.EyesSize.X) / face.EyesSize.Y
		if cut.Art then
			cut.Art.Label.Visible = false
		end
	else -- no portrait art uploaded: the drawn face, as big as it goes
		local kind = (not body) and "face" or nil
		if cut.Art and cut.ArtKind ~= (kind or "body") then
			cut.Art.Label:Destroy()
			cut.Art = nil
		end
		if cut.Art then
			cut.Art.Mirrored = side > 0
			FighterArt.Set(cut.Art, n, skin)
			cut.Art.Label.Visible = true
		else
			cut.Art = FighterArt.Sprite(cut.FaceBox, n, { Name = body and "Body" or "Bust", ZIndex = 18, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 1) }, kind, side > 0)
			cut.ArtKind = kind or "body"
			FighterArt.Set(cut.Art, n, skin) -- (in their skin's colours)
		end
		if body then
			FighterArt.Play(cut.Art, "victory")
		end
	end
	local dark = r.Kit.UltColor:Lerp(C.Ink, 0.4)
	cut.Panel.BackgroundColor3 = dark
	for i, l in ipairs(cut.Lines) do
		for _, d in ipairs(l:GetChildren()) do
			d.BackgroundColor3 = i % 2 == 0 and r.Kit.UltColor or r.Kit.UltColor2
			d.BackgroundTransparency = 0.35 + (i % 3) * 0.15
		end
	end
	cut.Edge.BackgroundColor3 = r.Kit.UltColor2
	cut.Edge2.BackgroundColor3 = C.Paper
	cut.PlateBar.BackgroundColor3 = r.Kit.UltColor2
	cut.Name.Text = r.Kit.Ult
	cut.Name.TextColor3 = r.Kit.UltColor2
	cut.Who.Text = r.Name
	cut.Active = { Model = model, T0 = os.clock(), Pat = pat, Motif = mo, C1 = r.Kit.UltColor, C2 = r.Kit.UltColor2, Dir = model:GetAttribute("Face") or 1, Side = side, Impact = nil }
	Fx.Shake(0.08, 0.25)
end

local CUT_IN = 0.4 -- short: the name card shows while the ultimate winds up, then the fight is back in view

-- the cut-in at t seconds on side (-1 left, 1 right): the panel slides in from its edge and back out, the face
-- pushes in slowly, the eye strip slides across, the name slams in on the other side
function Fx.LayoutCut(t, side)
	local inK = 1 - (1 - math.clamp(t / 0.14, 0, 1)) ^ 3
	local outK = math.clamp((t - CUT_IN) / 0.15, 0, 1)
	local k = inK * (1 - outK)
	local w = 0.56
	local x = side < 0 and (-w + w * k) or (1 - w * k) -- the panel's left edge
	cut.Panel.Position = UDim2.fromScale(x, 0)
	local edgeX = side < 0 and x + w or x
	cut.Edge.Position = UDim2.fromScale(edgeX, 0.5)
	cut.Edge2.Position = UDim2.fromScale(edgeX + side * 0.03, 0.5)
	cut.Edge.Rotation, cut.Edge2.Rotation = 12 * side, 12 * side
	local push = 1 + math.clamp(t / CUT_IN, 0, 1) * 0.06
	cut.Face.Size = UDim2.fromScale(1, 1.25 * push)
	cut.Face.Position = UDim2.fromScale(side < 0 and 0.46 or 0.54, 0.96) -- (its eyes land about 40 % down the screen)
	cut.FaceBox.Size = UDim2.fromScale(0.9 * push, 1.05 * push)
	cut.FaceBox.Position = UDim2.fromScale(0.5, 1.02)
	if cut.Body and cut.Art then -- the full-body art: re-placed every frame (its box grows as the face pushes in)
		FighterArt.MoveTo(cut.Art, UDim2.fromScale(0.5, 1))
	end
	for i, l in ipairs(cut.Lines) do
		local g = ((t * (2.2 + i * 0.3) + i * 0.37) % 1)
		g = math.floor(g * 40) / 40 -- moves in whole steps, like the rest of the pixel art
		l.Position = UDim2.fromScale(side < 0 and (1.2 - g * 1.6) or (-0.2 + g * 1.6), 0.08 + (i - 1) * 0.14)
		l.Size = UDim2.fromScale(0.5 + (i % 3) * 0.2, 0.012 + (i % 2) * 0.01)
		l.Rotation = side < 0 and 0 or 180 -- the solid head leads, the broken tail trails
	end
	local e = math.clamp((t - 0.05) / 0.5, 0, 1)
	cut.Eyes.Size = UDim2.fromScale(1, 0.15 * math.clamp(t / 0.1, 0, 1) * (1 - outK))
	cut.EyesImg.Position = UDim2.fromScale(0.5 + side * (0.12 - e * 0.24), 0.5)
	local slam = math.clamp((t - 0.08) / 0.1, 0, 1)
	cut.Text.Position = UDim2.fromScale(side < 0 and 0.75 or 0.25, 0.62)
	cut.Text.Size = UDim2.fromScale(0.44 * (1.6 - 0.6 * slam), 0.34 * (1.6 - 0.6 * slam))
	local wipe = math.clamp((t - 0.06) / 0.08, 0, 1) * (1 - outK) -- the plate wipes across just before the words land
	cut.Plate.Position = UDim2.fromScale(side < 0 and 0.75 or 0.25, 0.62)
	cut.Plate.Size = UDim2.fromScale(0.54 * wipe, 0.3)
	cut.Plate.Visible = wipe > 0
	cut.Name.TextTransparency, cut.Who.TextTransparency = 1 - slam * (1 - outK), 1 - slam * (1 - outK)
	cut.Name.TextStrokeTransparency, cut.Who.TextStrokeTransparency = 1 - slam * (1 - outK), 1 - slam * (1 - outK)
end
-- snap a pattern piece to the cut-in's pixel grid (GRID x GRID_Y cells across the screen)
local GRID, GRID_Y = 240, 135
function Fx.PixelSnap(p)
	p.Rotation = math.floor(p.Rotation / 45 + 0.5) * 45
	local pos, size = p.Position, p.Size
	local function q(v, n, keep)
		local r = math.floor(v * n + 0.5) / n
		return (keep and v > 0 and r == 0) and 1 / n or r
	end
	p.Position = UDim2.fromScale(q(pos.X.Scale, GRID), q(pos.Y.Scale, GRID_Y))
	p.Size = UDim2.fromScale(q(size.X.Scale, GRID, true), q(size.Y.Scale, GRID_Y, true))
end

local function stepCut(now)
	local a = cut and cut.Active
	if not a then
		return
	end
	local t = now - a.T0
	local hitAt = a.Model.Parent and a.Model:GetAttribute("UltHitAt")
	if hitAt and not a.Impact and hitAt >= (a.Model:GetAttribute("ActionAt") or 0) - 0.05 then
		a.Impact = now
		cut.Flash.BackgroundTransparency = Kit.flash(0.85) -- a short, faint flash (each blow draws its own look)
		Fx.Shake(0.2, 0.2)
	end
	local total = a.Impact and (a.Impact - a.T0 + 0.5) or (CUT_IN + 0.9)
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
	local band = t < CUT_IN + 0.15
	cut.Band.Visible = band
	if band then
		Fx.LayoutCut(t, a.Side)
	end
	if a.Motif then
		local move, size = MOTION[a.Motif[1]], a.Motif[3]
		local st = math.floor(t * 12) / 12 -- stepped like hand-animated effects
		for i, p in ipairs(cut.Pieces) do
			local x, y, m, vis = move(i, (i - 1) / #cut.Pieces, st, a.Dir)
			local sz = math.floor(size * m * GRID_Y + 0.5) / GRID_Y -- whole cells of the cut-in grid
			p.Visible = vis
			p.Position = UDim2.fromScale(math.floor(x * GRID + 0.5) / GRID, math.floor(y * GRID_Y + 0.5) / GRID_Y)
			p.Size = UDim2.fromScale(sz, sz)
			if out < 1 or a.Faded then
				a.Faded = true
				UltMotifs.Fade(p, 1 - out)
			end
		end
		cut.Flash.BackgroundTransparency = math.min(1, cut.Flash.BackgroundTransparency + 0.06)
		return
	end
	for i, p in ipairs(a.Pat and cut.Pieces or {}) do
		p.Visible = true
		-- pixel-art timing and shapes: stepped at 12 frames a second, turned only in 45-degree steps,
		-- placed and sized on a coarse screen grid so the pieces read as chunky pixels, never smooth slivers
		a.Pat[2](p, i, (i - 1) / #cut.Pieces, math.floor(t * 12) / 12, a.C1, a.C2, a.Dir)
		Fx.PixelSnap(p)
		if out < 1 then
			p.BackgroundTransparency = 1 - (1 - p.BackgroundTransparency) * out
		end
	end
	cut.Flash.BackgroundTransparency = math.min(1, cut.Flash.BackgroundTransparency + 0.06)
end


-- THE ULTIMATES' OWN EFFECTS (DuelConfig.Ultimates): small pixel effects, one look per blow, no screen-filling
-- extras. UltLooks[look] = { { shape, colour, ahead (studs, toward the attacker's facing), up, scale, fps }, ... }
local UC = {
	Ice = Color3.fromRGB(150, 222, 255), Gold = Color3.fromRGB(246, 196, 72), Red = Color3.fromRGB(226, 48, 60),
	Ink = Color3.fromRGB(96, 62, 150), Silver = Color3.fromRGB(214, 222, 236), Green = Color3.fromRGB(112, 196, 84),
	Elec = Color3.fromRGB(110, 226, 255), Lamp = Color3.fromRGB(255, 168, 62), Earth = Color3.fromRGB(176, 120, 70),
	Steam = Color3.fromRGB(246, 136, 58), Shadow = Color3.fromRGB(132, 72, 196), Pink = Color3.fromRGB(246, 132, 178),
}
Fx.UltColors = UC
Fx.UltLooks = {
	Claw = { { "Claw", UC.Ice, 0, 0.6, 1, 22 } },
	ClawBig = { { "Claw", UC.Ice, 0, 0.8, 2, 18 }, { "Spikes", UC.Ice, 0, -0.6, 1, 16 } },
	Punch = { { "Burst", UC.Gold, 0, 0.6, 1, 22 } },
	Shock = { { "Bolt", UC.Elec, 0, 0.6, 2, 18 }, { "Burst", UC.Elec, 0, 0.6, 1, 18 } },
	Palm = { { "Burst", UC.Gold, 0, 0.6, 1, 24 } },
	PalmBig = { { "Hand", UC.Gold, 0, 0.6, 2, 14 }, { "Ring", UC.Gold, 0, 0.6, 1, 18 } },
	Roots = { { "Spikes", UC.Green, 0, 0, 2, 14 } },
	Chop = { { "SlashDown", UC.Silver, 0, 0.6, 2, 18 } },
	Seal = { { "Seal", UC.Silver, 0, 0.6, 1, 18 } },
	SealBig = { { "Seal", UC.Silver, 0, 0.6, 2, 14 }, { "Ring", UC.Silver, 0, 0.6, 1, 18 } },
	Lantern = { { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	LanternBig = { { "Burst", UC.Lamp, 0, 0.6, 2, 18 }, { "Ring", UC.Lamp, 0, 0.6, 1, 18 } },
	Blast = { { "Bolt", UC.Elec, 0, 0.6, 2, 18 }, { "Ring", UC.Elec, 0, 0.6, 1, 18 } },
	IceWave = { { "Spikes", UC.Ice, 0, -0.2, 1, 14 } },
	Charm = { { "Ring", UC.Pink, 0, 0.6, 1, 22 } },
	Bell = { { "Ring", UC.Gold, 0, 0.6, 2, 14 }, { "Burst", UC.Gold, 0, 0.6, 1, 20 } },
	Piston = { { "Burst", UC.Steam, 0, 0.6, 1, 22 } },
	PistonBig = { { "Burst", UC.Steam, 0, 0.6, 2, 18 }, { "Puff", UC.Silver, 0, 0.2, 1, 14 } },
	GoldSlash = { { "SlashDown", UC.Gold, 0, 0.8, 2, 18 } },
	Ink = { { "Puff", UC.Ink, 0, 0.6, 1, 16 } },
	InkHand = { { "Hand", UC.Ink, 0, 0.8, 2, 14 } },
	Quake = { { "Crack", UC.Earth, 0, -0.4, 2, 16 }, { "Puff", UC.Earth, 0, 0, 1, 14 } },
	RedSlash = { { "Streak", UC.Red, 0, 0.6, 1, 24 }, { "Slash", UC.Red, 0, 0.6, 1, 22 } },
	XSlash = { { "XSlash", UC.Shadow, 0, 0.6, 2, 18 } },
	Knife = { { "Burst", UC.Silver, 0, 0.6, 1, 24 } },
	KnifeBig = { { "Burst", UC.Silver, 0, 0.6, 2, 18 }, { "Streak", UC.Silver, 0, 0.6, 1, 22 } },
	-- the abilities'
	Roar = { { "Ring", UC.Ice, 0, 0.6, 2, 18 }, { "Puff", UC.Silver, 0, 0, 1, 16 } },
	PalmPink = { { "Hand", UC.Pink, 0, 0.6, 2, 14 }, { "Ring", UC.Pink, 0, 0.6, 1, 18 } },
	ShadowSlash = { { "SlashUp", UC.Shadow, 0, 0.6, 1, 22 }, { "Puff", UC.Shadow, 0, 0.2, 1, 16 } },
}
-- how an ultimate's projectile looks in flight: { shape, colour, scale (arena pixels per art pixel), fps, on the floor }
Fx.UltShots = {
	Seal = { "Seal", UC.Silver, 2, 16 }, SealBig = { "Seal", UC.Silver, 3, 14 },
	Knife = { "Knife", UC.Silver, 1, 20 }, KnifeBig = { "Knife", UC.Silver, 2, 20 },
	Ink = { "Orb", UC.Ink, 2, 14 }, Blast = { "Bolt", UC.Elec, 2, 20 }, Charm = { "Orb", UC.Pink, 2, 14 },
	Pulse = { "Bolt", UC.Elec, 1, 24 }, Seed = { "Seed", UC.Green, 1, 12 }, Lantern = { "Lantern", UC.Lamp, 1, 8 },
	IceWave = { "Spikes", UC.Ice, 1, 14, true }, Quake = { "Crack", UC.Earth, 2, 14, true },
}
-- the wind-up and follow-through cues (DuelConfig.Ultimates[..].Cues): { At, Fx, Time[, Ahead] } on the attacker.
-- Each is drawn every Every seconds while it lasts (Once: just at its start)
local function cueAt(model, pos, face, cue)
	local ahead = (cue.Ahead or 0) * face
	local at = pos + Vector3.new(ahead, 0, 0)
	local f = cue.Fx
	if f == "Charge" or f == "GloveCharge" then
		Fx.Spark(at + Vector3.new(face * 0.8, 0.4, 0), UC.Elec, 2, 6)
	elseif f == "IceClaws" or f == "IceGlow" then
		Fx.Spark(at + Vector3.new(face * 0.9, 0.5, 0), UC.Ice, 2, 4)
	elseif f == "Prayer" then
		Fx.Spark(at + Vector3.new(0, 1.2, 0), UC.Gold, 1, 3)
	elseif f == "Spark" then
		Fx.Spark(at + Vector3.new(face * 0.6, 0.6, 0), UC.Steam, 2, 7)
	elseif f == "RedLine" then
		Fx.Pixel(at + Vector3.new(face * 2.5, 0.6, 0), "Streak", UC.Red, face < 0, 1, 24)
	elseif f == "Afterimage" then
		Fx.Pixel(pos + Vector3.new(-face * 1.2, 0.4, 0), "Streak", UC.Shadow, face < 0, 1, 22)
		Fx.Pixel(pos + Vector3.new(-face * 0.6, 0.2, 0), "Puff", UC.Shadow, false, 1, 16)
	elseif f == "Crack" then
		Fx.Pixel(Vector3.new(at.X, DuelConfig.Arena.FloorY + 0.6, 0), "Crack", UC.Earth, face < 0, 2, 16)
		Fx.Dust(Vector3.new(at.X, DuelConfig.Arena.FloorY + 0.15, 0), face)
	elseif f == "Wings" then
		Fx.Wings(model, cue.Time)
	else
		local c = Fx.CueLooks[f]
		if c then
			Fx.Pixel(at + Vector3.new(0, c[3], 0), c[1], c[2], face < 0, c[4], c[5])
		end
	end
end
-- the abilities' cues: { shape, colour, up, scale, fps }, each drawn once
Fx.CueLooks = {
	Roar = { "Roar", UC.Ice, 0.6, 2, 16 }, Volts = { "Bolt", UC.Elec, 0.4, 1, 24 }, Beam = { "Beam", UC.Elec, 1, 2, 20 },
	Leaves = { "Puff", UC.Green, -1.6, 1, 14 }, Arc = { "SlashUp", UC.Gold, 2.2, 2, 20 }, InkTrail = { "Streak", UC.Ink, 0, 1, 18 },
	Lotus = { "Lotus", UC.Pink, 0.4, 2, 11 }, RedGlint = { "Burst", UC.Red, 0.6, 1, 12 }, Shadows = { "Puff", UC.Shadow, 0.2, 2, 14 },
}
local ONCE = { RedLine = true, Afterimage = true, Crack = true, Wings = true }
for name in pairs(Fx.CueLooks) do
	ONCE[name] = true
end
Fx.CueOnce = ONCE

-- AUREL's wings: their own pixel art (DuelConfig.Art.Fx.AurelWings), folded, half open, spread, behind the
-- body. Not uploaded yet (id 0): no wings are drawn (the rest of the ultimate plays as normal)
local wings = {}
Fx.WingsLift = 0.2 -- how far above the middle of the body the wings sit (share of the 128-cell frame)
function Fx.Wings(model, time)
	local id = tonumber(DuelConfig.Art.Fx and DuelConfig.Art.Fx.AurelWings) or 0
	local root = model:FindFirstChild("HumanoidRootPart")
	if id <= 0 or not root then
		return nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "UltWings"
	bb.LightInfluence = 0
	bb.Adornee = root
	-- the same art-pixel size as the fighter it is drawn behind (its frames are 128 cells, like the fighters')
	local set = SpriteSet.For(model:GetAttribute("FighterId") or 1)
	local px = set and set.V == 2 and set.Pixel or P / 2
	bb.Size = UDim2.new(128 * px, 0, 128 * px, 0)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 0.4 + 128 * px * Fx.WingsLift, -0.05) -- up behind the shoulders
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = "rbxassetid://" .. tostring(id)
	img.ImageRectSize = Vector2.new(128, 128)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Parent = bb
	bb.Parent = getAnchor()
	table.insert(wings, { Gui = bb, Img = img, T0 = os.clock(), Time = time or 1, Model = model })
	return bb
end
local function stepWings(now)
	for i = #wings, 1, -1 do
		local w = wings[i]
		local t = now - w.T0
		if t > w.Time or not w.Model.Parent then
			w.Gui:Destroy()
			table.remove(wings, i)
		else
			local f = math.min(2, math.floor(t / 0.12)) -- folded, half open, spread (then held)
			local face = w.Model:GetAttribute("Face") or 1
			w.Img.ImageRectOffset = Vector2.new(f * 128 + (face < 0 and 128 or 0), 0)
			w.Img.ImageRectSize = Vector2.new(face < 0 and -128 or 128, 128)
		end
	end
end

-- one blow of an ultimate lands on a fighter: its own look
function Fx.UltLook(pos, look, face)
	local list = Fx.UltLooks[look]
	if not list then
		return false
	end
	for _, e in ipairs(list) do
		Fx.Pixel(pos + Vector3.new(e[3] * face, e[4], 0), e[1], e[2], face < 0, e[5], e[6])
	end
	return true
end

local function rootPos(model)
	local r = model:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

local stepZones -- (below)
-- defence moments (attribute on the fighter it happened to / by): sound, spark colour, spark size
Fx.Events = {
	{ "ParryAt", "Parry", Color3.fromRGB(255, 255, 255), 10 },
	{ "GuardBreakAt", "GuardBreak", Color3.fromRGB(214, 52, 64), 14 },
	{ "ThrowAt", "Throw", Color3.fromRGB(246, 196, 72), 8 },
	{ "TechAt", "Tech", Color3.fromRGB(92, 232, 246), 8 },
	{ "BurstAt", "Burst", Color3.fromRGB(246, 196, 72), 18 },
	-- the abilities': a counter answers, armour takes a hit, a projectile is cut, a leap lands
	{ "CounterAt", "Parry", Color3.fromRGB(255, 255, 255), 14 },
	{ "ArmourAt", "Block", Color3.fromRGB(246, 196, 72), 8 },
	{ "CutAt", "Tech", Color3.fromRGB(255, 255, 255), 8 },
	{ "SlamAt", "Land", Color3.fromRGB(200, 190, 175), 10 },
}
-- repeated hits never sound the same twice: a small random pitch, a touch higher as a combo grows
local pitchRng = Random.new()
function Fx.HitPitch(combo)
	return pitchRng:NextNumber(0.94, 1.06) * (1 + math.min(combo or 0, 10) * 0.012)
end

-- the places abilities leave on the floor (workspace.DuelZones): each drawn as long as it is there.
-- Look -> { shape, colour, fps, "tall" (as high as the place) | "wide" (as wide as it), loops }
Fx.ZoneLooks = {
	Seal = { "Seal", UC.Silver, 8, "wide", true }, Static = { "Static", UC.Elec, 14, "wide", true }, Puddle = { "Puddle", UC.Ink, 6, "wide", true },
	IceWall = { "Wall", UC.Ice, 8, "tall", true }, Vine = { "Vine", UC.Green, 16, "tall" }, Roots = { "Spikes", UC.Green, 14, "wide" }, Blaze = { "Burst", UC.Lamp, 20, "wide" },
}
local zoneGuis = {}
function stepZones()
	local folder = workspace:FindFirstChild("DuelZones")
	local t = DuelConfig.Now()
	for _, z in ipairs(folder and folder:GetChildren() or {}) do
		local g = zoneGuis[z]
		if not g and MatchLink.Mine(z) then
			local look = Fx.ZoneLooks[z:GetAttribute("Look") or ""] or Fx.ZoneLooks.Seal
			local N = PixelFx.Shapes[look[1]].N
			local want = look[4] == "tall" and (z:GetAttribute("Height") or 4) or (z:GetAttribute("Width") or 1) * 2
			local scale = math.max(1, math.floor(want / (N * P) + 0.5)) -- whole art pixels, never stretched
			local size = N * P * scale
			local at = Vector3.new(z.Position.X, z.Position.Y - (z:GetAttribute("Height") or 4) / 2 + size / 2 - P * scale, 0)
			local bb = pixelBoard(at, N, scale)
			g = { Gui = bb, At = at, Look = look, Sprung = z:GetAttribute("SprungAt") or 0, Wall = z:GetAttribute("Wall") }
			g.Fx = PixelFx.Play(bb, look[1], look[2], { Loop = look[5], Fps = look[3], Mirror = (z:GetAttribute("Face") or 1) < 0, DestroyHost = not look[5] })
			zoneGuis[z] = g
			UISound.Play(g.Wall and "Ice" or "Seal")
		end
		if g then
			local left = (z:GetAttribute("Until") or 0) - t
			-- not live yet, or about to go: it blinks
			local faint = t < (z:GetAttribute("ArmAt") or 0) or (g.Look[5] and left < 0.6)
			if g.Look[5] and g.Gui.Parent then
				g.Gui.Enabled = not faint or math.floor(t * 12) % 2 == 0
			end
			local sprung = z:GetAttribute("SprungAt") or 0
			if sprung > g.Sprung then
				g.Sprung = sprung
				if g.Wall then
					Fx.Spark(g.At, g.Look[2], 6, 10)
					UISound.Play("Block")
				end
			end
		end
	end
	for z, g in pairs(zoneGuis) do
		if not z.Parent then
			zoneGuis[z] = nil
			if g.Look[5] then
				PixelFx.Stop(g.Fx)
				if g.Gui.Parent then
					g.Gui:Destroy()
				end
				Fx.Spark(g.At, g.Look[2], g.Wall and 12 or 5, 9)
			end
		end
	end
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
				Fx.Spark(pos + Vector3.new(0, 0.4, 0), C.Cyan, 3, 9)
				Fx.Pixel(pos + Vector3.new(0, 0.5, 0), "Ring", C.Cyan, false, 1, 26)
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
							-- HIT SPARKS from the shop: the attacker's own spark colour
							local owner = game:GetService("Players"):GetPlayerFromCharacter(m)
							local it = owner and DuelConfig.ShopById[owner:GetAttribute("Spark") or ""]
							if it and it.Kind == "Spark" and it.Color then
								color = it.Color
							end
						end
					end
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), color, math.clamp(math.floor(dmg * 0.6), 3, 8), 10 + dmg)
					Fx.Pixel(pos + Vector3.new(0, 0.6, 0), "Burst", color, false, 1, 22)
					if dmg >= 9 then
						Fx.Pixel(pos + Vector3.new(0, 0.6, 0), "Ring", color, false, 1, 20)
					end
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
					if e[1] == "GuardBreakAt" or e[1] == "BurstAt" or e[1] == "CounterAt" then
						Fx.Shake(0.15, 0.2)
					elseif e[1] == "SlamAt" then
						local at2 = Vector3.new(pos.X, DuelConfig.Arena.FloorY + 0.6, 0)
						Fx.Pixel(at2, "Crack", UC.Earth, false, 2, 16)
						Fx.Dust(at2 - Vector3.new(0, 0.45, 0), 1)
						Fx.Dust(at2 - Vector3.new(0, 0.45, 0), -1)
						Fx.Shake(0.22, 0.22)
					end
					UISound.Play(e[2])
				end
			end
			-- a swing: its pixel smear lands as the move's startup ends
			local actAt = model:GetAttribute("ActionAt") or 0
			if model:GetAttribute("Action") == "attack" and actAt > (s.Act or 0) then
				s.Act = actAt
				local mvName = model:GetAttribute("Move") or ""
				local mv, sw = Moves.Get(mvName), Fx.Swings[mvName]
				if mv and sw then
					s.Swing = { At = actAt + (mv.Startup or 0) * 0.8, Def = sw }
				end
			end
			if s.Swing and DuelConfig.Now() >= s.Swing.At then
				local sw = s.Swing.Def
				s.Swing = nil
				if model:GetAttribute("Action") == "attack" then
					local face = model:GetAttribute("Face") or 1
					local r = DuelConfig.Roster[model:GetAttribute("FighterId") or 1]
					local trail = worn(model, "Trail") -- an ATTACK TRAIL cosmetic recolours the swing smear
					Fx.Pixel(pos + Vector3.new(face * sw[2], sw[3], 0), sw[1], trail and trail.Color or (r and r.Accent) or C.Paper, face < 0, 1, 24)
					UISound.Play("Swing")
				end
			end
			-- an ability's own cues
			if model:GetAttribute("Action") == "attack" and actAt > (s.CueAt or 0) then
				s.CueAt = actAt
				local mv = Moves.Get(model:GetAttribute("Move") or "")
				if mv and mv.Ability then
					s.Cues = {}
					for _, cue in ipairs(mv.Cues) do
						table.insert(s.Cues, { Cue = cue, From = actAt + cue.At, To = actAt + cue.At + (cue.Time or 0.3), Next = 0 })
					end
				end
			end
			-- the ultimate starts
			if model:GetAttribute("Action") == "attack" and Moves.IsUlt(model:GetAttribute("Move")) then
				local at = model:GetAttribute("ActionAt") or 0
				if at > s.Ult + 0.5 then
					s.Ult = at
					Fx.Ultimate(model)
					UISound.Play("Ult")
					local mv = Moves.Get(model:GetAttribute("Move"))
					s.Cues = {}
					for _, cue in ipairs(mv and mv.Cues or {}) do
						table.insert(s.Cues, { Cue = cue, From = at + cue.At, To = at + cue.At + (cue.Time or 0.3), Next = 0 })
					end
				end
			end
			-- its wind-up / follow-through cues, while the ultimate lasts
			if s.Cues then
				local tnow = DuelConfig.Now()
				local going = model:GetAttribute("Action") == "attack" and (Moves.IsUlt(model:GetAttribute("Move") or "") or Moves.SlotOf(model:GetAttribute("Move")) ~= nil)
				for i = #s.Cues, 1, -1 do
					local c = s.Cues[i]
					if not going or tnow > c.To then
						table.remove(s.Cues, i)
					elseif tnow >= c.From and tnow >= c.Next then
						cueAt(model, pos, model:GetAttribute("Face") or 1, c.Cue)
						if ONCE[c.Cue.Fx] then
							table.remove(s.Cues, i)
						else
							c.Next = tnow + 0.12
						end
					end
				end
			end
			-- a blow of an ultimate landed on this fighter: that blow's own look (from the one who threw it)
			local lookAt = model:GetAttribute("UltLookAt") or 0
			if lookAt > (s.Look or 0) then
				s.Look = lookAt
				local face = 1
				for m in pairs(views) do
					local rp = m ~= model and rootPos(m)
					if rp then
						face = pos.X >= rp.X and 1 or -1
					end
				end
				if Fx.UltLook(pos, model:GetAttribute("UltLook") or "", face) then
					Fx.Shake(0.12, 0.12)
				end
			end
			-- a blink: their outline comes apart where they were
			local blink = model:GetAttribute("BlinkAt") or 0
			if blink > (s.Blink or blink - 1) then
				local r = DuelConfig.Roster[model:GetAttribute("FighterId") or 1]
				Fx.Pixel(Vector3.new(model:GetAttribute("BlinkFrom") or pos.X, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0), "Gone", r and r.Accent or C.Paper, false, 2, 16)
				UISound.Play("Blink")
			end
			s.Blink = blink
			-- slowed: drips at their feet while it lasts
			if (model:GetAttribute("SlowUntil") or 0) > DuelConfig.Now() and now >= (s.SlowNext or 0) then
				s.SlowNext = now + 0.16
				Fx.Spark(pos + Vector3.new(0, -1.6, 0), C.Cyan, 1, 3)
			end
			-- frozen in ice (RIME): ice spikes close round them for as long as it holds
			local iced = model:GetAttribute("IcedUntil") or 0
			if iced > (s.Iced or 0) then
				s.Iced = iced
				Fx.Pixel(Vector3.new(pos.X, DuelConfig.Arena.FloorY + 1.2, 0), "Spikes", UC.Ice, false, 2, math.max(4, 5 / math.max(iced - DuelConfig.Now(), 0.2)))
			end
			-- ODO's roots: the spot on the floor is marked before they come up
			local spotAt = model:GetAttribute("UltSpotAt") or 0
			if spotAt > (s.Spot or 0) then
				s.Spot = spotAt
				local x = model:GetAttribute("UltSpot") or pos.X
				Fx.Pixel(Vector3.new(x, DuelConfig.Arena.FloorY + 0.3, 0), "Puff", UC.Green, false, 1, 12)
				Fx.Dust(Vector3.new(x, DuelConfig.Arena.FloorY + 0.15, 0))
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
				-- a spinning pixel-art orb, two arena pixels per orb pixel so it reads at a glance; an
				-- ultimate's projectile in its own shape (a seal, a knife, a bolt, a wave along the floor)
				local look = Fx.UltShots[shot:GetAttribute("Look") or ""]
				local shape, scale, fps = "Orb", 2, 14
				if look then
					shape, col, scale, fps = look[1], look[2], look[3], look[4]
				end
				local N = PixelFx.Shapes[shape].N
				bb.Size = UDim2.new(N * P * scale, 0, N * P * scale, 0)
				bb.Parent = shot
				local orbFx = PixelFx.Play(bb, shape, col, { Loop = true, Fps = fps, Mirror = (shot:GetAttribute("Face") or 1) < 0 })
				shotGuis[shot] = { Gui = bb, Color = col, Fx = orbFx }
			end
			local g = shotGuis[shot] -- shots of other matches on the server are not ours to draw
			if g then
				g.Last = shot.Position
				if math.random() < 0.5 then
					Fx.Spark(shot.Position, g.Color, 1, 3)
				end
			end
		end
	end
	for shot in pairs(shotGuis) do
		if not shot.Parent then
			local g = shotGuis[shot]
			if g.Fx then
				PixelFx.Stop(g.Fx)
			end
			if g.Last then -- a pop where it vanished
				Fx.Pixel(g.Last, "Ring", g.Color, false, 1, 24)
			end
			shotGuis[shot] = nil
		end
	end
	stepZones()
	stepCut(now)
	stepWings(now)
	PixelFx.Step(now)
	-- camera shake
	local left = shake.Until - now
	if left <= 0 then
		return Vector3.zero
	end
	local amt = shake.Amount * (left / shake.Len) * (Kit.ReduceMotion and 0 or Kit.ShakeScale) -- Settings: SCREEN SHAKE OFF
	return Vector3.new(rng:NextNumber(-1, 1) * amt, rng:NextNumber(-1, 1) * amt, 0)
end

return Fx
