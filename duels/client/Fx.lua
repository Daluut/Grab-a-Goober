--[[
	FX  (StarterPlayerScripts.Duels.Fx)   the EffectsController + the ultimate CutsceneController
	Everything here only draws; it reads what the server already decided (attributes on the fighters):
	  hits, blocks, grabs    HitFx (a look per kind of hit); dashes, jumps, landings, weapon trails: MoveFx
	  Move = "Ult_*"     the ULTIMATE is thrown: a short gathering flash round the fighter
	  CineAt (attacker)  its opening hit connected: Scenes.Ultimate (Cutscene.lua) on the server's clock: the eyes,
	                     the bust and the name on their side of the screen, then the arena in their colour with the
	                     stage dark behind the two of them (ArenaView.Shade), and after the final blow
	                     Scenes.UltEnd with the damage it did. Kit.UltFx is their emblem (UltMotifs)
	  workspace.DuelShots   each projectile gets a glowing pixel orb and a trail in its owner's colour
	Everything in the arena is drawn from FxPool (nothing is created in a fight), behind the fighters, on the stage's
	pixel grid; the looks and numbers are in FxConfig.

	Fx.Init(gui)   the ScreenGui the screen-space layers go in (the HUD)
	Fx.Step(now, dt, views) -> camera shake offset (Vector3); call every frame
	Fx.Spark(pos, color, count, speed)   Fx.Number(pos, text, color)   Fx.Shake(amount, time)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local Scenes = require(script.Parent:WaitForChild("Scenes"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local FxPool = require(script.Parent:WaitForChild("FxPool"))
local FighterView = require(script.Parent:WaitForChild("FighterView"))
local Partner = require(script.Parent:WaitForChild("Partner"))
local HitFx = require(script.Parent:WaitForChild("HitFx"))
local MoveFx = require(script.Parent:WaitForChild("MoveFx"))

local Fx = {}
local C = DuelConfig.Ui
local P = DuelConfig.Pixel
local U = DuelConfig.UltCine
local cut
local seen = {} -- [model] = { Hit, Block, Ult }
local shake = { Amount = 0, Until = 0, Len = 0.2 }
local shotGuis = {}
local rng = Random.new()

local function rootPos(model)
	local r = model:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

-- play a pixel-art effect at a point in the arena (mirror = facing left)
function Fx.Pixel(pos, shape, color, mirror, scale, fps)
	return FxPool.Play(pos, shape, color, { Mirror = mirror, Scale = scale, Fps = fps })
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

-- amount: studs (the stage's art pixel is P): the shake moves in whole art pixels
function Fx.Shake(amount, time)
	if amount > shake.Amount * math.clamp((shake.Until - os.clock()) / shake.Len, 0, 1) then
		shake.Amount, shake.Until, shake.Len = amount, os.clock() + time, time
	end
end
local function shakePx(pixels, time)
	Fx.Shake(pixels * P, time)
end

-- a burst of square pixels
function Fx.Spark(pos, color, count, speed)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local sp = rng:NextNumber(0.4, 1) * (speed or 14)
		FxPool.Bit(pos, rng:NextInteger(2, 3), rng:NextNumber() < 0.3 and Color3.new(1, 1, 1) or color, math.cos(a) * sp, math.sin(a) * sp + 4, 40, rng:NextNumber(0.2, 0.42))
	end
end

function Fx.Dust(pos, dir)
	Fx.Pixel(pos + Vector3.new(0, 0.5, 0), "Puff", FxConfig.Move.Dust, dir and dir < 0, 1, 16)
	for _ = 1, 2 do
		FxPool.Bit(pos, 3, FxConfig.Move.Dust, (dir or rng:NextNumber(-1, 1)) * rng:NextNumber(2, 6), rng:NextNumber(0.5, 3), 0, 0.35)
	end
end

function Fx.Number(pos, text, color)
	FxPool.Number(pos, text, color, 2)
end

-- ULTIMATE CUT-IN ---------------------------------------------------------------------------------------
-- patterns: each piece is a Frame; fn(piece, i, k, t) places it (k = piece index 0..1, t = seconds in)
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
	Heart = { 12, function(f, i, k, t, c1, c2)
		local beat = 1 + 0.25 * math.max(0, math.sin(t * 9 + i))
		f.Position = UDim2.fromScale(0.08 + ((i - 1) % 6) * 0.17, i <= 6 and 0.28 or 0.72)
		f.Size = UDim2.fromScale(0.05 * beat, 0.09 * beat)
		f.Rotation = 45
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.2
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
	Frost = { "close", 12, 0.11 }, Bell = { "burst", 9, 0.12 }, Heart = { "orbit", 12, 0.1 }, Gear = { "orbit", 10, 0.11 }, Dawn = { "burst", 10, 0.12 },
	Ink = { "jitter", 12, 0.1 }, Quake = { "erupt", 12, 0.12 }, Iai = { "fast", 5, 0.18 }, Shadow = { "close", 14, 0.09 },
	Cards = { "stream", 16, 0.08 },
}
Fx.UltMotions = MOTION

function Fx.Init(gui)
	UISound.Warm()
	Kit.make("Frame", { Name = "Fx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, gui)
	-- the ULTIMATE's scene and its ending (Scenes.lua), one of each, made once
	cut = { Scene = Cutscene.Build(Cutscene.Gui(), Scenes.Ultimate, 10), End = Cutscene.Build(Cutscene.Gui(), Scenes.UltEnd, 30) }
	Fx.Cut = cut
end

-- a cosmetic the body carries (the server copies the owner's equipped items onto it), when it is that kind
local function worn(model, kind)
	local it = DuelConfig.ShopById[model:GetAttribute(kind) or ""]
	return it and it.Kind == kind and it or nil
end
Fx.Worn = worn

-- the two colours of a fighter's ultimate: their own, or their ULTIMATE EFFECT cosmetic's
local function ultColors(model, r)
	local it = worn(model, "UltFx")
	return it and it.Color or r.Kit.UltColor, it and (it.Color2 or it.Color) or r.Kit.UltColor2
end

-- the button is pressed: a short gathering flash round the fighter, no more. The scene waits for the opening hit
function Fx.Ultimate(model)
	local pos = rootPos(model)
	if not pos then
		return
	end
	local r = DuelConfig.Roster[model:GetAttribute("FighterId") or 1] or DuelConfig.Roster[1]
	local c1, c2 = ultColors(model, r)
	Fx.Pixel(pos, "Ring", c2, false, 2, 22)
	Fx.Spark(pos, c1, 8, 8)
	Fx.Shake(0.08, 0.2)
end

-- the opening hit connected (CineAt on the attacker): everything the scene needs to know
function Fx.UltContext(model)
	local n = model:GetAttribute("FighterId") or 1
	local r = DuelConfig.Roster[n] or DuelConfig.Roster[1]
	local c1, c2 = ultColors(model, r)
	local victim = MatchLink.Fighter(model:GetAttribute("CineWith") or 0)
	local skin = model:GetAttribute("Skin")
	local me, them = model:GetAttribute("HoldX") or 0, victim and victim:GetAttribute("HoldX") or nil
	-- which side of the screen is theirs: the side they stand on against the other fighter
	local side = (them == nil and (model:GetAttribute("Face") or 1) > 0 or them ~= nil and me <= them) and -1 or 1
	local mo = Fx.UltMotion[r.Kit.UltFx] or Fx.UltMotion.Claws
	return {
		Scene = true, Id = n, Skin = (skin ~= nil and skin ~= "") and skin or nil, Side = side, Dir = -side, Name = r.Kit.Ult, Who = r.Name,
		C1 = c1, C2 = c2, Dark = c1:Lerp(C.Ink, 0.55), Motif = r.Kit.UltFx, Motion = MOTION[mo[1]],
		Middle = function()
			return them and (me + them) / 2 or me
		end,
		Total = function()
			return math.floor((model:GetAttribute("CineTotal") or 0) + 0.5)
		end,
	}
end

local function stepCut(now)
	local a = cut and cut.Active
	if not a then
		return
	end
	local m = a.Model
	local at = m.Parent and m:GetAttribute("CineAt") or 0
	if at > 0 then
		a.At = at
	end
	local t = DuelConfig.Now() - a.At
	local gone = at == 0 and t < a.FinalAt -- broken off (someone left)
	if gone or t >= a.FinalAt then
		Cutscene.Hide(cut.Scene)
		ArenaView.Shade(nil, 1)
		if gone or not Cutscene.At(cut.End, t - a.FinalAt) then
			Cutscene.Hide(cut.End)
			cut.Active = nil
		end
		return
	end
	Cutscene.At(cut.Scene, t)
	-- behind the fighters the stage goes dark for the flurry
	local k = math.clamp((t - U.Cut) / 0.1, 0, 1)
	ArenaView.Shade(a.Ctx.Dark, t < U.Cut and 1 or 1 - 0.62 * k)
end

function Fx.UltScene(model)
	local line = Moves.Cine(model:GetAttribute("CineOf") or "")
	if not cut or not line then
		return
	end
	local ctx = Fx.UltContext(model)
	Cutscene.Bind(cut.Scene, ctx)
	Cutscene.Bind(cut.End, ctx)
	cut.Active = { Model = model, At = model:GetAttribute("CineAt"), FinalAt = line.FinalAt, Ctx = ctx }
	stepCut(os.clock())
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

-- THE ULTIMATES' OWN EFFECTS (DuelConfig.Ultimates): small pixel effects, one look per blow, no screen-filling
-- extras. UltLooks[look] = { { shape, colour, ahead (studs, toward the attacker's facing), up, scale, fps, floor }, ... }
-- (floor: it stands on the arena's floor, `up` studs above it, however high the one it hits is)
local UC = {
	Ice = Color3.fromRGB(150, 222, 255), Gold = Color3.fromRGB(246, 196, 72), Red = Color3.fromRGB(226, 48, 60),
	Ink = Color3.fromRGB(96, 62, 150), Silver = Color3.fromRGB(214, 222, 236), Green = Color3.fromRGB(112, 196, 84),
	Elec = Color3.fromRGB(110, 226, 255), Lamp = Color3.fromRGB(255, 168, 62), Fire = Color3.fromRGB(244, 132, 40), Earth = Color3.fromRGB(176, 120, 70), Leaf = Color3.fromRGB(86, 160, 62), Bark = Color3.fromRGB(128, 82, 50), Steel = Color3.fromRGB(126, 118, 124), Cream = Color3.fromRGB(240, 226, 169),
	Stone = Color3.fromRGB(150, 146, 158), Door = Color3.fromRGB(150, 62, 44),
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
	Flame = { { "Burst", UC.Fire, 0, 0.6, 1, 22 }, { "Inferno", UC.Fire, 0, 0.4, 1, 18 } },
	Inferno = { { "Inferno", UC.Fire, 0, 1.6, 3, 13 }, { "Ring", UC.Lamp, 0, 0.6, 2, 18 } },
	Blast = { { "Bolt", UC.Elec, 0, 0.6, 2, 18 }, { "Ring", UC.Elec, 0, 0.6, 1, 18 } },
	IceWave = { { "Spikes", UC.Ice, 0, -0.2, 1, 14 } },
	Charm = { { "Ring", UC.Pink, 0, 0.6, 1, 22 } },
	Bell = { { "Ring", UC.Gold, 0, 0.6, 2, 14 }, { "Burst", UC.Gold, 0, 0.6, 1, 20 } },
	Piston = { { "Burst", UC.Steam, 0, 0.6, 1, 22 } },
	PistonBig = { { "Burst", UC.Steam, 0, 0.6, 2, 18 }, { "Puff", UC.Silver, 0, 0.2, 1, 14 } },
	Gauntlet = { { "Burst", UC.Steam, 0, 0.6, 1, 22 }, { "Puff", UC.Silver, 0, 0.4, 1, 16 } },
	Titan = { { "Gauntlet", UC.Steam, 0, 0.8, 3, 20 }, { "Burst", UC.Gold, 0, 0.6, 2, 20 } },
	TitanBig = { { "Gauntlet", UC.Steam, 0, 1, 4, 14 }, { "Ring", UC.Gold, 0, 0.6, 2, 18 }, { "Crack", UC.Earth, 0, -0.4, 2, 16 } },
	GoldSlash = { { "SlashDown", UC.Gold, 0, 0.8, 2, 18 } },
	Ink = { { "Puff", UC.Ink, 0, 0.6, 1, 16 } },
	InkHand = { { "Hand", UC.Ink, 0, 0.8, 2, 14 } },
	Quake = { { "Crack", UC.Earth, 0, -0.4, 2, 16 }, { "Puff", UC.Earth, 0, 0, 1, 14 } },
	RedSlash = { { "Streak", UC.Red, 0, 0.6, 1, 24 }, { "Slash", UC.Red, 0, 0.6, 1, 22 } },
	XSlash = { { "XSlash", UC.Shadow, 0, 0.6, 2, 18 } },
	Knife = { { "Burst", UC.Silver, 0, 0.6, 1, 24 } },
	KnifeBig = { { "Burst", UC.Silver, 0, 0.6, 2, 18 }, { "Streak", UC.Silver, 0, 0.6, 1, 22 } },
	-- the hooked staff, the vine it throws, and the tree (on the floor: the 7th field)
	Leaf = { { "Slash", UC.Green, 0, 0.6, 1, 22 }, { "Puff", UC.Leaf, 0, 0.2, 1, 16 } },
	Hooked = { { "Ring", UC.Green, 0, 0.6, 1, 22 }, { "Puff", UC.Leaf, 0, 0.4, 1, 16 } },
	Kick = { { "Burst", UC.Green, 0, 0.6, 2, 18 }, { "Puff", UC.Leaf, 0, 0.2, 1, 16 } },
	Worldroot = { { "Trunk", UC.Bark, 0, 0, 3, 6, true }, { "Crown", UC.Leaf, 0, 0, 3, 6, true }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	-- the hot blade, and his grandmother's: grey steel standing in the floor, fire and a crack where it hit
	HotCut = { { "SlashDown", UC.Fire, 0, 0.6, 2, 18 }, { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	Heirloom = { { "Cleaver", UC.Steel, 0, 0, 3, 7, true }, { "Inferno", UC.Fire, 0, 1.2, 2, 13 }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	Carve = { { "Slash", UC.Silver, 0, 0.6, 2, 20 } },
	CarveBig = { { "SlashBig", UC.Lamp, 0, 0.6, 2, 18 }, { "Burst", UC.Lamp, 0, 0.6, 2, 18 } },
	-- the winged knight: feathers, the sun on his blade, and the dawn coming up behind it
	Wing = { { "SlashDown", UC.Gold, 0, 0.8, 2, 18 }, { "Feathers", UC.Cream, 0, 0.6, 2, 11 } },
	DawnCut = { { "SlashDown", UC.Gold, 0, 0.6, 2, 18 }, { "Feathers", UC.Cream, 0, 0.6, 1, 14 } },
	Dawn = { { "Sunrise", UC.Gold, 0, 0, 3, 7, true }, { "Feathers", UC.Cream, 0, 1.4, 3, 8 }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	-- the red thread: a thin first cut, the late one with the cut threads flying off it, and his ultimate's
	ThinCut = { { "Streak", UC.Red, 0, 0.6, 1, 24 }, { "Slash", UC.Red, 0, 0.6, 1, 24 } },
	LateCut = { { "XSlash", UC.Red, 0, 0.6, 2, 18 }, { "Feathers", UC.Red, 0, 0.6, 1, 14 } },
	RedRise = { { "SlashUp", UC.Red, 0, 0.8, 2, 20 } },
	RedFall = { { "SlashDown", UC.Red, 0, 0.6, 2, 20 } },
	OneBreath = { { "SlashBig", UC.Red, 0, 0.6, 3, 16 }, { "Feathers", UC.Red, 0, 0.8, 3, 9 }, { "Ring", UC.Silver, 0, 0.6, 1, 18 } },
	-- the war hammer: a blow turned back, the battering ram, the glowing swings, and the gate in pieces
	AnvilBlow = { { "SlashBig", UC.Lamp, 0, 0.6, 2, 18 }, { "Burst", UC.Silver, 0, 0.6, 2, 18 }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	Ram = { { "Ring", UC.Silver, 0, 0.6, 2, 18 }, { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	Heave = { { "SlashUp", UC.Lamp, 0, 0.8, 2, 20 }, { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	ForgeSwing = { { "Slash", UC.Fire, 0, 0.6, 2, 20 }, { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	ForgeRise = { { "SlashUp", UC.Fire, 0, 0.8, 2, 20 }, { "Burst", UC.Lamp, 0, 0.6, 1, 22 } },
	GateBreak = { { "Stones", UC.Stone, 0, 0, 3, 9, true }, { "Planks", UC.Door, 0, 0, 3, 9, true }, { "Inferno", UC.Fire, 0, 1.2, 2, 13 }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	-- SUMI and ODETTE: every blow from both sides at once; the hand that comes down, and the heart
	TwinPalm = { { "Burst", UC.Gold, 0, 0.6, 2, 20 }, { "Ring", UC.Red, 0, 0.6, 1, 20 } },
	TwinKick = { { "XSlash", UC.Red, 0, 0.8, 2, 20 }, { "Burst", UC.Gold, 0, 0.6, 1, 22 } },
	TwinFall = { { "XSlash", UC.Red, 0, 0.6, 3, 16 }, { "HeartBurst", UC.Gold, 0, 0.8, 3, 13 }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	HandPress = { { "RingBig", UC.Gold, 0, 0.4, 1, 18, true }, { "Crack", UC.Earth, 0, 0.6, 2, 14, true } },
	HeartBlast = { { "HeartBurst", UC.Gold, 0, 0.6, 2, 15 }, { "Ring", UC.Red, 0, 0.6, 1, 18 } },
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
	Gauntlet = { "Gauntlet", UC.Steam, 1, 20 }, String = { "Seed", UC.Red, 1, 20, Thread = true }, -- (Thread: a line back to his hand)
	HeartBlast = { "HeartBolt", UC.Gold, 1, 16 },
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
	elseif f == "Scrap" then -- bolts and plates fly in from all round and meet at his arm
		local S = FxConfig.Scrap
		for n = 1, S.Each do
			local a = rng:NextNumber(0, math.pi * 2)
			local out = Vector3.new(math.cos(a), math.sin(a), 0) * S.From
			FxPool.Bit(at + Vector3.new(face * 1.2, 0.8, 0) + out, S.Size, n % 2 == 0 and UC.Steam or UC.Silver, -out.X / S.Life, -out.Y / S.Life, 0, S.Life)
		end
	elseif f == "RedLine" then
		Fx.Pixel(at + Vector3.new(face * 2.5, 0.6, 0), "Streak", UC.Red, face < 0, 1, 24)
	elseif f == "Afterimage" then
		Fx.Pixel(pos + Vector3.new(-face * 1.2, 0.4, 0), "Streak", UC.Shadow, face < 0, 1, 22)
		Fx.Pixel(pos + Vector3.new(-face * 0.6, 0.2, 0), "Puff", UC.Shadow, false, 1, 16)
	elseif f == "Crack" then
		Fx.Pixel(Vector3.new(at.X, DuelConfig.Arena.FloorY + 0.6, 0), "Crack", UC.Earth, face < 0, 2, 16)
		Fx.Dust(Vector3.new(at.X, DuelConfig.Arena.FloorY + 0.15, 0), face)
	else
		local c = Fx.CueLooks[f]
		if c then
			at = c[6] and Vector3.new(at.X, DuelConfig.Arena.FloorY + c[3] + PixelFx.Shapes[c[1]].N * P * c[4] / 2, 0) or at + Vector3.new(0, c[3], 0)
			Fx.Pixel(at, c[1], c[2], face < 0, c[4], c[5])
		end
	end
end
-- the abilities' cues: { shape, colour, up, scale, fps, floor }, each drawn once (floor: standing on it, as in UltLooks)
Fx.CueLooks = {
	Roar = { "Roar", UC.Ice, 0.6, 2, 16 }, Volts = { "Bolt", UC.Elec, 0.4, 1, 24 }, Beam = { "Beam", UC.Elec, 1, 2, 20 },
	Leaves = { "Puff", UC.Green, -1.6, 1, 14 }, Embers = { "Burst", UC.Lamp, -1.8, 1, 18 }, VineHook = { "VineHook", UC.Leaf, 0.6, 1, 18 }, Arc = { "SlashUp", UC.Gold, 2.2, 2, 20 }, InkTrail = { "Streak", UC.Ink, 0, 1, 18 },
	Ignite = { "Inferno", UC.Fire, 0.2, 1, 16 }, Blaze = { "Inferno", UC.Fire, 0.9, 3, 13 },
	Feathers = { "Feathers", UC.Cream, 0.8, 2, 11 }, Lotus = { "Lotus", UC.Pink, 0.4, 2, 11 }, RedGlint = { "Burst", UC.Red, 0.6, 1, 12 }, Click = { "Burst", UC.Silver, 0.2, 1, 20 }, Shadows = { "Puff", UC.Shadow, 0.2, 2, 14 },
	HeartGlow = { "HeartBurst", UC.Gold, 0.2, 1, 14 },
	GateFrame = { "GateFrame", UC.Stone, 0, 3, 14, true }, GateDoors = { "GateDoors", UC.Door, 0, 3, 14, true },
}
local ONCE = { RedLine = true, Afterimage = true, Crack = true }
for name in pairs(Fx.CueLooks) do
	ONCE[name] = true
end
Fx.CueOnce = ONCE

-- one blow of an ultimate lands on a fighter: its own look
function Fx.UltLook(pos, look, face)
	local list = Fx.UltLooks[look]
	if not list then
		return false
	end
	for _, e in ipairs(list) do
		local at = pos + Vector3.new(e[3] * face, e[4], 0)
		if e[7] then
			at = Vector3.new(at.X, DuelConfig.Arena.FloorY + e[4] + (e[4] == 0 and PixelFx.Shapes[e[1]].N * P * e[5] / 2 or 0), 0)
		end
		Fx.Pixel(at, e[1], e[2], face < 0, e[5], e[6])
	end
	return true
end


local stepZones -- (below)
-- defence moments (attribute on the fighter it happened to / by): sound, spark colour, spark size
Fx.Events = {
	{ "GuardBreakAt", "GuardBreak", Color3.fromRGB(214, 52, 64), 14 },
	{ "TechAt", "Tech", Color3.fromRGB(92, 232, 246), 8 },
	{ "BurstAt", "Burst", Color3.fromRGB(246, 196, 72), 18 },
	-- the abilities': a counter answers, armour takes a hit, a projectile is cut, a leap lands
	{ "ArmourAt", "Block", Color3.fromRGB(246, 196, 72), 8 },
	{ "CutAt", "Tech", Color3.fromRGB(255, 255, 255), 8 },
	{ "SlamAt", "Land", Color3.fromRGB(200, 190, 175), 10 },
}
Fx.HitPitch = HitFx.Pitch

-- the places abilities leave on the floor (workspace.DuelZones): each drawn as long as it is there.
-- Look -> { shape, colour, fps, "tall" (as high as the place) | "wide" (as wide as it), loops }
Fx.ZoneLooks = {
	Seal = { "Seal", UC.Silver, 8, "wide", true }, Static = { "Static", UC.Elec, 14, "wide", true }, Puddle = { "Puddle", UC.Ink, 6, "wide", true },
	GiantHand = { "Hand", UC.Cream, 9, "wide" }, -- (until the drawn hand is uploaded: Partner.Hand)
	IceWall = { "Wall", UC.Ice, 8, "tall", true }, Vine = { "Vine", UC.Green, 16, "tall" }, Roots = { "Spikes", UC.Green, 14, "wide" }, Fire = { "Fire", UC.Fire, 9, "wide", true },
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
			g = { At = at, Look = look, Sprung = z:GetAttribute("SprungAt") or 0, Wall = z:GetAttribute("Wall") }
			local owner = look == Fx.ZoneLooks.GiantHand and MatchLink.Fighter(z:GetAttribute("Slot") or 0)
			local view = owner and FighterView.Of(owner)
			if view and Partner.Hand(z, view.Set) then
				zoneGuis[z] = g
				UISound.Play("Seal")
				continue
			end
			g.Board = FxPool.Play(at, look[1], look[2], { Loop = look[5], Fps = look[3], Scale = scale, Mirror = (z:GetAttribute("Face") or 1) < 0 })
			zoneGuis[z] = g
			UISound.Play(g.Wall and "Ice" or "Seal")
		end
		if g then
			local left = (z:GetAttribute("Until") or 0) - t
			-- not live yet, or about to go: it blinks
			local faint = t < (z:GetAttribute("ArmAt") or 0) or (g.Look[5] and left < 0.6)
			if g.Look[5] and g.Board and g.Board.Fx then
				g.Board.Gui.Enabled = not faint or math.floor(t * 12) % 2 == 0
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
				FxPool.Stop(g.Board)
				Fx.Spark(g.At, g.Look[2], g.Wall and 12 or 5, 9)
			end
		end
	end
end

-- a scene that takes its time before the last blow (Moves.CineAge) shows what the fighter does there: the cues of that
-- stretch are played in it, at the scene's own pace
local function sceneCues(name, cineAt)
	local mv, line = Moves.Get(name), Moves.Cine(name)
	local list = {}
	if mv and line and line.Wind > U.Wind and mv.Steps[2] then
		local from, last = mv.Steps[#mv.Steps - 1].At + 0.02, mv.Steps[#mv.Steps].At
		for _, cue in ipairs(mv.Cues) do
			if cue.At > from and cue.At <= last then
				local at = cineAt + line.FinalAt - line.Wind * (1 - (cue.At - from) / (last - 0.01 - from))
				table.insert(list, { Cue = cue, Scene = true, From = at, To = at + (cue.Time or 0.3), Next = 0 })
			end
		end
	end
	return list
end
Fx.SceneCues = sceneCues

function Fx.Step(now, dt, views)
	dt = math.min(dt or 1 / 60, 0.1)
	-- watch the fighters
	for model, view in pairs(views or {}) do
		local s = seen[model]
		if not s then
			s = { Ult = 0, Ev = {}, Hits = HitFx.New(model), Moves = MoveFx.New() }
			for _, e in ipairs(Fx.Events) do
				s.Ev[e[1]] = model:GetAttribute(e[1]) or 0
			end
			seen[model] = s
		end
		local pos = rootPos(model)
		if pos then
			HitFx.Step(model, s.Hits, pos, views, shakePx)
			MoveFx.Step(model, s.Moves, pos, view, now, shakePx)
			Partner.Step(model, view)
			local ko = model:GetAttribute("Action") == "ko"
			if ko and not s.Ko then
				ArenaView.React("Ko", pos.X)
			end
			s.Ko = ko
			for _, e in ipairs(Fx.Events) do
				local at = model:GetAttribute(e[1]) or 0
				if at > s.Ev[e[1]] then
					s.Ev[e[1]] = at
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), e[3], e[4], 12)
					if e[1] == "GuardBreakAt" or e[1] == "BurstAt" then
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
					local trail = worn(model, "Trail") -- an ATTACK TRAIL cosmetic recolours the swing smear
					MoveFx.Swing(model, pos, sw, trail and trail.Color or DuelConfig.Cosmetics.SkinFx(DuelConfig.ShopById[model:GetAttribute("Skin") or ""], "Trail"))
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
			-- an ultimate's opening hit connected: its scene
			local cineAt = model:GetAttribute("CineAt") or 0
			if cineAt > 0 and cineAt > (s.Cine or 0) + 1 and DuelConfig.Now() - cineAt < 6 then
				s.Cine = cineAt
				Fx.UltScene(model)
				local ur = DuelConfig.Roster[model:GetAttribute("FighterId") or 1]
				ArenaView.React("Ult", pos.X, ur and ultColors(model, ur))
				s.Cues = sceneCues(model:GetAttribute("CineOf") or "", cineAt)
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
					if not (going or c.Scene and model:GetAttribute("Action") == "cine") or tnow > c.To then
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
		end
	end
	for m in pairs(seen) do
		if not m.Parent then
			seen[m] = nil
		end
	end
	FxPool.Step(now, dt)
	-- projectiles: a glowing orb and a short trail
	local folder = workspace:FindFirstChild("DuelShots")
	if folder then
		for _, shot in ipairs(folder:GetChildren()) do
			if not shotGuis[shot] and MatchLink.Mine(shot) then
				UISound.Play("Shot")
				local col = shot:GetAttribute("Color") or C.Gold
				-- a spinning pixel-art orb, two arena pixels per orb pixel so it reads at a glance; an
				-- ultimate's projectile in its own shape (a seal, a knife, a bolt, a wave along the floor)
				local look = Fx.UltShots[shot:GetAttribute("Look") or ""]
				local shape, scale, fps = "Orb", 2, 14
				if look then
					shape, col, scale, fps = look[1], look[2], look[3], look[4]
				end
				shotGuis[shot] = { Color = col, Next = 0, Thread = look and look.Thread, Board = FxPool.Play(shot.Position, shape, col, { Loop = true, Fps = fps, Scale = scale, Mirror = (shot:GetAttribute("Face") or 1) < 0 }) }
			end
			local g = shotGuis[shot] -- shots of other matches on the server are not ours to draw
			if g then
				if g.Thread then -- the string it pulls: a line of pixels that stays until it is plucked
					local T, from = FxConfig.Thread, g.Last and g.Last.X or shot.Position.X
					for n = 1, math.min(T.Most, math.floor(math.abs(shot.Position.X - from) / T.Step)) do
						FxPool.Bit(Vector3.new(shot.Position.X - (shot.Position.X >= from and 1 or -1) * n * T.Step, shot.Position.Y, 0), T.Size, g.Color, 0, 0, 0, T.Life)
					end
				end
				g.Last = shot.Position
				if g.Board.Fx then
					FxPool.Place(g.Board, shot.Position)
				end
				if now >= g.Next and not g.Thread then -- its trail: single pixels it leaves behind, on a steady beat
					local T = FxConfig.Shot
					g.Next = now + T.Every
					FxPool.Bit(shot.Position + Vector3.new(0, rng:NextNumber(-0.4, 0.4), 0), T.Size, g.Color, rng:NextNumber(-T.Drift, T.Drift), rng:NextNumber(-T.Drift, T.Drift), 0, T.Life)
				end
			end
		end
	end
	for shot in pairs(shotGuis) do
		if not shot.Parent then
			local g = shotGuis[shot]
			FxPool.Stop(g.Board)
			if g.Last then -- a pop where it vanished
				Fx.Pixel(g.Last, "Ring", g.Color, false, 1, 24)
			end
			shotGuis[shot] = nil
		end
	end
	stepZones()
	Partner.StepHands()
	stepCut(now)
	PixelFx.Step(now)
	-- camera shake, in whole art pixels
	local scenes = Cutscene.Shake(now)
	local function whole(v)
		return math.floor(v / P + 0.5) * P
	end
	local left = shake.Until - now
	if left <= 0 then
		return Vector3.new(whole(scenes.X), whole(scenes.Y), 0)
	end
	local amt = shake.Amount * (left / shake.Len) * (Kit.ReduceMotion and 0 or Kit.ShakeScale) -- Settings: SCREEN SHAKE OFF
	return Vector3.new(whole(scenes.X + rng:NextNumber(-1, 1) * amt), whole(scenes.Y + rng:NextNumber(-1, 1) * amt), 0)
end

return Fx
