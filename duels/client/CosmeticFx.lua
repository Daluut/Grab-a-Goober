--[[
	COSMETIC FX  (StarterPlayerScripts.Duels.CosmeticFx)   how every cosmetic LOOKS, drawn in pixels (no uploads)
	One place for all of them, so the shop preview is exactly what the fight shows:
	  Effects   Trail / Spark / UltFx previews and every Victory style: a pool of square pixels whose
	            places are worked out from the time each frame (no physics, cheap on phones)
	  Emotes    a pixel sticker in a speech bubble (CosmeticFx.Sticker); over a fighter: CosmeticFx.Emote
	  Borders   the frame round a portrait (CosmeticFx.Border): Solid, Double, Studs, Rainbow

	CosmeticFx.Play(host, item, opts) -> fx    host = a GuiObject the effect fills; item = a cosmetic (or any table
	    with Style / Kind, Color, Color2). opts: Loop (default true), Duration (seconds when not looping),
	    DestroyHost (remove the host when it ends), ZIndex, Still (one frame, not animated; At = share of the loop)
	CosmeticFx.Stop(fx)    CosmeticFx.Step(now, views?)   (views: the fighters, for emotes over their heads)
	CosmeticFx.Sticker(parent, sticker, props) -> frame     CosmeticFx.Border(frame, item | nil)
	CosmeticFx.Banner(plate, item | nil)   a nameplate that moves (a Banner with Anim)
	CosmeticFx.Emote(model, id) the emote bubble over a body (the server sets EmoteId / EmoteN on it)
	CosmeticFx.Ko(model, item) a K.O. effect over a body that went down (its style: any Victory style)
	CosmeticFx.Styles     the style names every Victory item may use
	CosmeticFx.HideEmotes = true hides other players' emotes (SETTINGS)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local CosmeticFx = { HideEmotes = false }
local C = Kit.C
local live = {}
local borders = {}
local TAU = math.pi * 2

-- a steady pseudo-random number in 0..1 for particle i (so every frame agrees where it is)
local function h(i, salt)
	local x = math.sin(i * 12.9898 + (salt or 0) * 78.233) * 43758.5453
	return x - math.floor(x)
end

local function mix(a, b, t)
	return a:Lerp(b, math.clamp(t, 0, 1))
end

-- STYLES: N pixels; Fn(i, t, c1, c2) -> x, y (0..1 in the host), size (share of the host's height), colour,
-- transparency (nil = hidden this frame). Period: one loop, in seconds.
local STYLES = {}
CosmeticFx.Styles = STYLES

STYLES.Confetti = { N = 28, Period = 3, Fn = function(i, t, c1, c2)
	local y = (t * 0.38 + h(i)) % 1.15 - 0.08
	local x = h(i, 1) + math.sin(t * 4 + i) * 0.03
	local colors = { c1, c2, C.Paper, mix(c1, c2, 0.5) }
	return x, y, 0.035 + 0.015 * h(i, 2), colors[i % 4 + 1], 0
end }

STYLES.Petals = { N = 22, Period = 4, Fn = function(i, t, c1, c2)
	local p = (t * 0.22 + h(i)) % 1
	local x = (h(i, 1) - 0.2 + p * 0.4 + math.sin(t * 2 + i) * 0.04) % 1
	return x, p * 1.15 - 0.08, 0.03, i % 3 == 0 and c2 or c1, 0
end }

STYLES.Lanterns = { N = 9, Period = 6, Fn = function(i, t, c1, c2)
	local p = (t * 0.14 + h(i)) % 1
	local x = 0.08 + 0.84 * h(i, 1) + math.sin(t * 1.3 + i) * 0.02
	local flick = 0.1 * math.sin(t * 9 + i * 3)
	return x, 1.08 - p * 1.25, 0.07, mix(c1, c2, 0.3 + flick), p > 0.85 and (p - 0.85) / 0.15 or 0
end }

STYLES.Fireworks = { N = 36, Period = 1.7, Fn = function(i, t, c1, c2)
	local k, j = math.floor(i / 12), i % 12
	local p = (t * 0.6 + k / 3) % 1
	local cx, cy = 0.2 + 0.6 * h(k + math.floor(t * 0.6 + k / 3) * 3, 3), 0.22 + 0.3 * h(k, 4)
	local a = TAU * j / 12
	local r = 0.28 * math.sqrt(p)
	return cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r + p * p * 0.1, 0.03, j % 2 == 0 and c1 or c2, p
end }

-- a zigzag bolt down the middle that flashes on and off
local function bolt(i, n, seed)
	local y = i / (n - 1)
	local x = 0.5 + (h(i, seed) - 0.5) * 0.22 * (i % 2 == 0 and 1 or -1)
	return x, y
end

STYLES.Thunder = { N = 18, Period = 1.4, Fn = function(i, t, c1, c2)
	local cycle = t % 1.4
	if i < 14 then
		if cycle > 0.32 or (cycle > 0.12 and cycle < 0.18) then
			return nil
		end
		local x, y = bolt(i, 14, math.floor(t / 1.4))
		return x, y * 0.85, 0.05, i % 3 == 0 and c2 or c1, 0
	end
	-- the crown: four sparks circling the top
	local a = TAU * (i - 14) / 4 + t * 3
	return 0.5 + math.cos(a) * 0.2, 0.12 + math.sin(a) * 0.05, 0.04, c2, 0.2
end }

STYLES.Lightning = { N = 26, Period = 1.6, Fn = function(i, t, c1, c2)
	if i < 14 then -- the bolt falls in the first 0.25 s and flickers out
		local x, y = bolt(i, 14, 7)
		if y > t / 0.25 or t > 0.7 or (t > 0.35 and t < 0.42) then
			return nil
		end
		return x, y * 0.95, 0.055, i % 3 == 0 and c2 or c1, 0
	end
	local p = math.clamp((t - 0.2) / 0.8, 0, 1) -- sparks thrown from the feet
	if p <= 0 or p >= 1 then
		return nil
	end
	local a = math.pi + math.pi * (i - 14) / 11
	return 0.5 + math.cos(a) * 0.35 * p, 0.95 + math.sin(a) * 0.4 * p + p * p * 0.3, 0.035, c2, p
end }

STYLES.Smoke = { N = 18, Period = 1.8, Fn = function(i, t, c1, c2)
	local p = math.clamp(t / 1.2 - h(i) * 0.25, 0, 1)
	if p <= 0 or p >= 1 then
		return nil
	end
	local a = TAU * h(i, 1)
	local r = 0.36 * math.sqrt(p)
	return 0.5 + math.cos(a) * r, 0.72 + math.sin(a) * r * 0.6 - p * 0.2, 0.08 + 0.1 * p, i % 2 == 0 and c1 or c2, p * 0.9
end }

STYLES.Flame = { N = 22, Period = 1, Fn = function(i, t, c1, c2)
	local p = (t * 1.1 + h(i)) % 1
	local spread = 0.22 * (1 - p)
	local x = 0.5 + (h(i, 1) - 0.5) * 2 * spread + math.sin(t * 12 + i) * 0.015
	return x, 1 - p * 0.95, 0.07 * (1 - p * 0.6), mix(c1, c2, p), p > 0.7 and (p - 0.7) / 0.3 or 0
end }

STYLES.Comet = { N = 24, Period = 1.6, Fn = function(i, t, c1, c2)
	local head = math.clamp(t / 0.5, 0, 1)
	if i < 12 then -- the streak from the top corner to the feet, its tail behind it
		local p = head - i * 0.04
		if p <= 0 or t > 0.65 then
			return nil
		end
		return 0.9 - 0.4 * p, -0.05 + 1.0 * p, 0.06 - i * 0.003, i < 3 and c1 or c2, i / 14
	end
	local q = math.clamp((t - 0.5) / 0.7, 0, 1)
	if q <= 0 or q >= 1 then
		return nil
	end
	local a = TAU * (i - 12) / 12
	return 0.5 + math.cos(a) * 0.4 * q, 0.92 + math.sin(a) * 0.15 * q, 0.04, c2, q
end }

STYLES.Shadow = { N = 18, Period = 1.6, Fn = function(i, t, c1, c2)
	local a = TAU * i / 18 + h(i)
	local p = t < 0.6 and (1 - t / 0.6) or math.clamp((t - 0.6) / 0.6, 0, 1) -- in, then out again
	local r = 0.45 * p
	if t > 1.2 then
		return nil
	end
	return 0.5 + math.cos(a) * r * 0.7, 0.55 + math.sin(a) * r, 0.06, i % 3 == 0 and c2 or c1, t > 0.6 and p or 0
end }

STYLES.Bell = { N = 36, Period = 1.5, Fn = function(i, t, c1, c2)
	local k, j = math.floor(i / 12), i % 12
	local p = (t / 1.5 + k / 3) % 1
	local a = TAU * j / 12
	return 0.5 + math.cos(a) * 0.42 * p, 0.5 + math.sin(a) * 0.42 * p, 0.03, k % 2 == 0 and c1 or c2, p
end }

-- the shop previews of the effect kinds that live in the fight
STYLES.Trail = { N = 14, Period = 0.9, Fn = function(i, t, c1, c2)
	local head = (t / 0.6) * 1.4
	local p = head - i * 0.06
	if p < 0 or p > 1 then
		return nil
	end
	local a = math.rad(-150 + 120 * p)
	return 0.5 + math.cos(a) * 0.34, 0.68 + math.sin(a) * 0.4, 0.07 - i * 0.003, i < 2 and C.Paper or c1, i / 16
end }

STYLES.Spark = { N = 16, Period = 0.8, Fn = function(i, t, c1, c2)
	local p = math.clamp(t / 0.45, 0, 1)
	if p >= 1 then
		return nil
	end
	local a = TAU * i / 16 + h(i) * 0.4
	local r = 0.36 * p * (0.6 + 0.4 * h(i, 2))
	return 0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r, 0.045 * (1 - p * 0.5), i % 4 == 0 and C.Paper or c1, p * 0.8
end }

STYLES.UltFx = { N = 24, Period = 2, Fn = function(i, t, c1, c2)
	local ring = i < 12 and 0.36 or 0.2
	local a = TAU * (i % 12) / 12 + (i < 12 and t or -t * 1.6)
	local pulse = 1 + 0.08 * math.sin(t * 6)
	return 0.5 + math.cos(a) * ring * pulse, 0.5 + math.sin(a) * ring * pulse, i < 12 and 0.05 or 0.04, i < 12 and c1 or c2, 0
end }

STYLES.Victory, STYLES.Intro = STYLES.Confetti, STYLES.Lightning

local function styleOf(item)
	return STYLES[item.Style or ""] or STYLES[item.Kind or ""] or STYLES.Spark
end

function CosmeticFx.Play(host, item, opts)
	opts = opts or {}
	local st = styleOf(item)
	local box = Instance.new("Frame")
	box.Name = "CosFx"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	box.ClipsDescendants = opts.Clip == true
	box.ZIndex = opts.ZIndex or 1
	box.Parent = host
	local px = {}
	for i = 1, st.N do
		local f = Instance.new("Frame")
		f.Name = "Px"
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.ZIndex = box.ZIndex
		f.Visible = false
		f.Parent = box
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, f)
		px[i] = f
	end
	local fx = { Host = host, Box = box, Px = px, Style = st, Item = item, T0 = os.clock(), Loop = opts.Loop ~= false, Duration = opts.Duration or st.Period, DestroyHost = opts.DestroyHost }
	if opts.Still then -- one frame, never animated (shop cards)
		CosmeticFx.Draw(fx, st.Period * (opts.At or 0.35))
		return fx
	end
	table.insert(live, fx)
	CosmeticFx.Draw(fx, 0)
	return fx
end

function CosmeticFx.Draw(fx, t)
	local st, it = fx.Style, fx.Item
	local c1 = it.Color or C.Gold
	local c2 = it.Color2 or c1:Lerp(C.Paper, 0.5)
	local lt = fx.Loop and (t % st.Period) or t
	if Kit.StillMenus and Kit.InMenu then
		lt = st.Period * 0.3 -- MENU MOTION STILL: a frozen frame
	end
	for i, f in ipairs(fx.Px) do
		local x, y, size, color, tr = st.Fn(i - 1, lt, c1, c2)
		if x then
			f.Visible = true
			f.Position = UDim2.fromScale(x, y)
			f.Size = UDim2.fromScale(size, size)
			f.BackgroundColor3 = color
			f.BackgroundTransparency = math.clamp(tr or 0, 0, 1)
		else
			f.Visible = false
		end
	end
end

function CosmeticFx.Stop(fx)
	if not fx or fx.Dead then
		return
	end
	fx.Dead = true
	if fx.DestroyHost and fx.Host then
		fx.Host:Destroy()
	elseif fx.Box then
		fx.Box:Destroy()
	end
end

-- STICKERS: 9 x 9 pixel art ("#" ink, "o" the colour, "w" white, "y" gold, "r" red, "b" blue); or a word
local STICKERS = {
	Heart = { C = Color3.fromRGB(240, 70, 110), Px = { ".##...##.", "#oo#.#oo#", "#owoooo o#", "#ooooooo#", ".#ooooo#.", "..#ooo#..", "...#o#...", "....#....", "........." } },
	Bang = { C = Color3.fromRGB(255, 214, 80), Px = { "...###...", "...#o#...", "...#o#...", "...#o#...", "...#o#...", "...###...", ".........", "...#o#...", "...###..." } },
	Ask = { C = Color3.fromRGB(110, 190, 255), Px = { "..#####..", ".#ooooo#.", ".#o###o#.", ".....#o#.", "....#o#..", "...#o#...", "...###...", "...#o#...", "...###..." } },
	Sweat = { C = Color3.fromRGB(110, 190, 255), Px = { "....#....", "...#o#...", "...#o#...", "..#ooo#..", ".#oowoo#.", ".#owooo#.", ".#ooooo#.", "..#ooo#..", "...###..." } },
	Skull = { C = Color3.fromRGB(235, 230, 220), Px = { "..#####..", ".#ooooo#.", "#ooooooo#", "#o##o##o#", "#o##o##o#", "#ooo#ooo#", ".#ooooo#.", "..#o#o#..", "..#####.." } },
	Fire = { C = Color3.fromRGB(255, 120, 40), Px = { "....#....", "...#o#...", "..#oo#...", "..#ooo#..", ".#ooyoo#.", ".#oyyyo#.", "#ooywyoo#", ".#oyyyo#.", "..#####.." } },
	Star = { C = Color3.fromRGB(255, 214, 80), Px = { "....#....", "...#o#...", "####o####", "#ooowooo#", ".#ooooo#.", "..#ooo#..", ".#oo#oo#.", ".#o#.#o#.", ".##...##." } },
	Rage = { C = Color3.fromRGB(230, 50, 60), Px = { ".##...##.", "#oo#.#oo#", "#o#...#o#", ".#.....#.", ".........", ".#.....#.", "#o#...#o#", "#oo#.#oo#", ".##...##." } },
	Crown = { C = Color3.fromRGB(255, 214, 80), Px = { ".........", "#...#...#", "#o.#o#.o#", "#oo#o#oo#", "#ooooooo#", "#ororoor#", "#ooooooo#", "#########", "........." } },
	Sun = { C = Color3.fromRGB(255, 170, 90), Px = { "#...#...#", ".#..o..#.", "...###...", "..#ooo#..", "#o#oyo#o#", "..#ooo#..", "...###...", ".#..o..#.", "#...#...#" } },
	Lantern = { C = Color3.fromRGB(255, 130, 60), Px = { "...###...", "..#yyy#..", ".#ooooo#.", "#ooyyyoo#", "#oywwwyo#", "#ooyyyoo#", ".#ooooo#.", "..#yyy#..", "...#r#..." } },
	Wave = { C = Color3.fromRGB(255, 200, 150), Px = { ".#.#.#...", "#o#o#o#..", "#o#o#o#.#", "#o#o#o##o", "#oooooo#.", "#oooooo#.", ".#ooooo#.", "..#ooo#..", "...###..." } },
	GG = { Word = "GG", C = Color3.fromRGB(255, 214, 80) },
	Haha = { Word = "HAHA", C = Color3.fromRGB(255, 214, 80) },
	Thanks = { Word = "THX!", C = Color3.fromRGB(90, 220, 120) },
	Zzz = { Word = "ZZZ", C = Color3.fromRGB(150, 170, 255) },
	Bow = { Word = "BOW", C = Color3.fromRGB(246, 196, 72) },
}
CosmeticFx.Stickers = STICKERS

local TONES = { w = Color3.new(1, 1, 1), y = Color3.fromRGB(255, 214, 80), r = Color3.fromRGB(214, 52, 64), b = Color3.fromRGB(80, 170, 255) }

-- the sticker on its own (no bubble), filling a square
function CosmeticFx.Sticker(parent, sticker, props)
	local def = STICKERS[sticker] or STICKERS.Bang
	local box = Kit.make("Frame", { Name = "Sticker", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	local z = box.ZIndex
	if def.Word then
		local t = Kit.text(box, { Name = "Word", Text = def.Word, TextColor3 = def.C, ZIndex = z, Position = UDim2.fromScale(0, 0.18), Size = UDim2.fromScale(1, 0.64) })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, t)
		return box
	end
	local rows = def.Px
	local n = #rows
	for y, row in ipairs(rows) do
		row = row:gsub(" ", "")
		for x = 1, math.min(#row, n) do
			local ch = row:sub(x, x)
			if ch ~= "." then
				Kit.make("Frame", { Name = "Px", BorderSizePixel = 0, ZIndex = z, BackgroundColor3 = ch == "#" and C.Ink or ch == "o" and def.C or TONES[ch] or def.C, Position = UDim2.fromScale((x - 1) / n, (y - 1) / n), Size = UDim2.fromScale(1 / n + 0.004, 1 / n + 0.004) }, box)
			end
		end
	end
	return box
end

-- a speech bubble with the sticker inside (white, ink edge, a little tail at the bottom)
function CosmeticFx.Bubble(parent, sticker, props)
	local b = Kit.make("Frame", { Name = "Bubble", BackgroundColor3 = C.Paper }, parent)
	for k, v in pairs(props or {}) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	local tail = Kit.make("Frame", { Name = "Tail", BackgroundColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.94), Size = UDim2.fromScale(0.16, 0.16), Rotation = 45, ZIndex = b.ZIndex }, b)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, tail)
	CosmeticFx.Sticker(b, sticker, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), ZIndex = b.ZIndex + 1 })
	return b
end

-- BORDERS round a portrait frame (nil item: take it off)
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
})
function CosmeticFx.Border(frame, item)
	local old = frame:FindFirstChild("CosBorder")
	if old then
		old:Destroy()
	end
	if not (item and item.Kind == "Border") then
		return nil
	end
	local z = frame.ZIndex + 2
	local b = Kit.make("Frame", { Name = "CosBorder", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, frame)
	local s = Kit.make("UIStroke", { Name = "Edge", Color = item.Color or C.Gold, Thickness = 5 }, b)
	local style = item.Style or "Solid"
	if style == "Double" or style == "Studs" then
		local inner = Kit.make("Frame", { Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = z }, b)
		Kit.make("UIStroke", { Color = item.Color2 or C.Ink, Thickness = 2 }, inner)
	end
	if style == "Studs" then
		for _, a in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
			local st = Kit.make("Frame", { Name = "Stud", BackgroundColor3 = item.Color2 or C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(a[1], a[2]), Size = UDim2.fromOffset(10, 10), ZIndex = z + 1 }, b)
			Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, st)
		end
	end
	if style == "Rainbow" then
		s.Color = Color3.new(1, 1, 1)
		local g = Kit.make("UIGradient", { Name = "Rainbow", Color = RAINBOW }, s)
		borders[g] = true
	end
	return b
end

-- A NAMEPLATE'S MOVEMENT (a Banner with Anim): embers drifting up it, or a stepped shine crossing it. plate = the
-- coloured frame; nil or a still banner takes it off. Drawn over the colour and under the words (ZIndex of the plate)
local plates = {} -- [holder] = { Item, Px }
function CosmeticFx.Banner(plate, item)
	local old = plate:FindFirstChild("CosPlate")
	if old and plates[old] and plates[old].Item == item then
		return old
	end
	if old then
		plates[old] = nil
		old:Destroy()
	end
	if not (item and item.Kind == "Banner" and item.Anim) then
		return nil
	end
	local z = plate.ZIndex
	local box = Kit.make("Frame", { Name = "CosPlate", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), ZIndex = z }, plate)
	local px = {}
	for i = 1, item.Anim == "Shine" and 3 or 14 do
		px[i] = Kit.make("Frame", { Name = "Px", BorderSizePixel = 0, BackgroundColor3 = item.Color2 or C.Gold, ZIndex = z }, box)
	end
	plates[box] = { Item = item, Px = px }
	CosmeticFx.DrawBanner(box, 0.4)
	return box
end
function CosmeticFx.DrawBanner(box, t)
	local p = plates[box]
	for i, px in ipairs(p.Px) do
		if p.Item.Anim == "Shine" then -- three bars, one step apart, once every 2.4 seconds
			local x = (t % 2.4) / 0.9 * 1.4 - 0.2 - i * 0.05
			px.Position, px.Size = UDim2.fromScale(math.floor(x * 40) / 40, 0), UDim2.fromScale(0.035, 1)
			px.BackgroundTransparency = 0.35 + i * 0.15
		else
			local life = (t * (0.18 + 0.16 * h(i)) + h(i, 1)) % 1
			px.Position = UDim2.fromScale(h(i, 2) + math.sin(t * 2 + i) * 0.015, 1 - life * 1.1)
			px.Size = UDim2.fromScale(0.012, 0.09)
			px.BackgroundTransparency = math.floor(life * 4) / 4
		end
	end
end

-- IN THE FIGHT -------------------------------------------------------------------------------------------
local function root(model)
	return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
end

local function billboard(model, name, size, offset)
	local r = root(model)
	if not r then
		return nil
	end
	local old = model:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Adornee = r
	bb.Size = size
	bb.StudsOffset = offset
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true
	bb.ResetOnSpawn = false
	bb.Parent = model
	return bb
end

local function worn(model, kind)
	local it = DuelConfig.ShopById[model:GetAttribute(kind) or ""]
	return it and it.Kind == kind and it or nil
end

local emoteGui = {} -- [model] = { Gui, Until }
function CosmeticFx.Emote(model, id)
	local it = DuelConfig.ShopById[id or ""]
	if not (it and it.Kind == "Emote") then
		return nil
	end
	local bb = billboard(model, "CosEmote", UDim2.new(2.6, 0, 2.6, 0), Vector3.new(0, 6.2, 0))
	if not bb then
		return nil
	end
	local b = CosmeticFx.Bubble(bb, it.Sticker, { Size = UDim2.fromScale(0.9, 0.82), Position = UDim2.fromScale(0.05, 0) })
	emoteGui[model] = { Gui = bb, Bubble = b, T0 = os.clock(), Until = os.clock() + (DuelConfig.Cosmetics.EmoteTime or 1.8) }
	return bb
end

local seenEmote, standing = {}, {}
function CosmeticFx.Ko(model, item)
	local bb = billboard(model, "CosKo", UDim2.new(9, 0, 9, 0), Vector3.new(0, 2.4, 0))
	return bb and CosmeticFx.Play(bb, item, { Loop = false, Duration = 1.6, DestroyHost = true })
end

function CosmeticFx.Step(now, views)
	for i = #live, 1, -1 do
		local fx = live[i]
		local t = now - fx.T0
		if fx.Dead or not fx.Box.Parent then
			table.remove(live, i)
		elseif not fx.Loop and t >= fx.Duration then
			CosmeticFx.Stop(fx)
			table.remove(live, i)
		else
			CosmeticFx.Draw(fx, t)
		end
	end
	for g in pairs(borders) do
		if g.Parent then
			g.Rotation = (now * 90) % 360
		else
			borders[g] = nil
		end
	end
	for box in pairs(plates) do
		if not box.Parent then
			plates[box] = nil
		elseif not (Kit.StillMenus or Kit.ReduceMotion) then
			CosmeticFx.DrawBanner(box, now)
		end
	end
	-- emotes: a new EmoteN on a body shows its bubble (a pop in, a bob, then gone)
	local me = Players.LocalPlayer
	for model in pairs(views or {}) do
		local n = model:GetAttribute("EmoteN") or 0
		local was = seenEmote[model]
		if was == nil then
			seenEmote[model] = n
		elseif n > was then
			seenEmote[model] = n
			local mine = me and model:GetAttribute("UserId") == me.UserId
			if mine or not CosmeticFx.HideEmotes or model:GetAttribute("Cpu") then
				CosmeticFx.Emote(model, model:GetAttribute("EmoteId"))
			end
		end
	end
	-- K.O. EFFECTS: a body that has just gone down gets the winning side's effect over it
	for model in pairs(views or {}) do
		local hp = model:GetAttribute("Health") or 0
		if hp > 0 then
			standing[model] = true
		elseif standing[model] then
			standing[model] = nil
			local side = model:GetAttribute("Side")
			for other in pairs(views) do
				local it = side and other:GetAttribute("Side") ~= side and worn(other, "Ko")
				if it then
					CosmeticFx.Ko(model, it)
					break
				end
			end
		end
	end
	for model in pairs(standing) do
		if not model.Parent then
			standing[model] = nil
		end
	end
	for model, e in pairs(emoteGui) do
		if now >= e.Until or not e.Gui.Parent then
			e.Gui:Destroy()
			emoteGui[model] = nil
		else
			local t = now - e.T0
			local pop = math.min(t / 0.12, 1)
			e.Bubble.Size = UDim2.fromScale(0.9 * pop, 0.82 * pop)
			e.Bubble.Position = UDim2.fromScale(0.5 - 0.45 * pop, 0.05 * math.sin(t * 6))
		end
	end
	for model in pairs(seenEmote) do
		if not model.Parent then
			seenEmote[model] = nil
		end
	end
end

return CosmeticFx
