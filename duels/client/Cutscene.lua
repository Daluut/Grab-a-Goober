--[[
	CUTSCENE  (StarterPlayerScripts.Duels.Cutscene)   plays the scenes written as data in Scenes.lua
	A scene is a list of tracks on one timeline. Cutscene.At(scene, t) draws it as it is t seconds in, so a scene can
	be driven straight from the server's clock: every player sees the same moment, also when they join late.
	Positions are on a grid of 480 x 270 cells across the screen, and everything lands on whole cells.

	Cutscene.Build(parent, def, z) -> scene     its pieces, made once and used again (nothing is made during a fight)
	Cutscene.Bind(scene, ctx)                   fill in who and what (every value may be a function of ctx)
	Cutscene.At(scene, t) -> bool               draw it at t; false once it is over (and it is hidden)
	Cutscene.Hide(scene)
	Cutscene.Gui() -> ScreenGui                 where the match's scenes are drawn
	Cutscene.Shake(now) -> Vector3              what the scenes add to the camera (Fx adds it to its own shake)
	Cutscene.Ducked(now) -> bool                a scene wants the music low
	Cutscene.LookAt(now) -> world x | nil       a scene wants the camera there
	Cutscene.Portrait(n, side, skin) -> { Image, Offset, Size, EyesOffset, EyesSize } | nil

	def = { Name, Length, Tracks = { track, ... } }; every track: Kind, In and Out (when it is there; default all of it),
	If = function(ctx), Z, AX / AY (what point of it X, Y is; 0.5 = the middle), and Keys = { { t, X =, Y =, W =, H =,
	R = turn, A = transparency, S = size, T = how much of a text is typed, E = ease }, ... }. A key only names what
	changes; E ("Out" default, "In", "Linear", "Back" overshoots, "Hold" jumps at the end) is how it got there.
	  Box      Color, Color2 (a gradient), Shade (0..1, darker to one end), Stroke, StrokeColor
	  Text     Text, Color, Align ("Left" / "Right"), Stroke
	  Word     Text, Color: a big word in blocks (PixelWord), as large as its box; Text is also its attribute Text
	  Seal     Color: a stamped seal, a rough disc with a ring
	  Cracks   Color: jagged cracks running out from its middle, as if the glass of the screen broke
	  Art      a fighter: Fighter, Skin, Mirror, Anim, Tint
	  Face     a fighter's portrait: Fighter, Skin, Side; Eyes = true for the strip round the eyes;
	           Pic = "Bust" | "Eyes" | "Card" | "Full" | "Hurt": their big picture (nothing if they have none);
	           Unless = the same names: left out when they have that one
	  Emblem   Tier
	  Pattern  Motif (UltMotifs), Color, Color2, Count, Cell (size), Move = "Scroll" | an Fx motion name, Alpha
	  Px       a PixelFx shape played once at In: Shape, Color, Fps
	  Lines    speed lines: Count, Color, Dir
	  Shatter  the screen in blocks: closes over Cover seconds, then breaks away over the rest
	  Sound    At, Name, Pitch      Shake  At, Amount, Len      Flash  At, Len, Color, Alpha
	  Duck     In, Out              Camera At, X = function(ctx)
	def.Fit = true: on a screen that is not 16:9 the pieces keep their shape in the middle 16:9 of it, so a wide one
	does not stretch a card away from its picture or push a fighter to the far edge. A track with Full = true still
	reaches from edge to edge (what lies behind).
	Cutscene.Fit(scene) -> kx, ky               how much of the screen that middle is (1, 1 on 16:9)
	REDUCE MOTION (screen shake off): pieces jump to where they are going, nothing shakes or scrolls. REDUCE FLASHES:
	flashes are weak, and a track marked Strobe is left out.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local UltMotifs = require(script.Parent:WaitForChild("UltMotifs"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local PixelWord = require(script.Parent:WaitForChild("PixelWord"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Cutscene = { GridW = 480, GridH = 270 }
local W, H = Cutscene.GridW, Cutscene.GridH
local C = Kit.C
local CHANNELS = { "X", "Y", "W", "H", "R", "A", "S", "T" }
local MOVING = { X = true, Y = true, W = true, H = true, R = true, S = true }
local DEFAULT = { X = W / 2, Y = H / 2, W = 40, H = 40, R = 0, A = 0, S = 1, T = 1 }

local EASE = {
	Linear = function(p)
		return p
	end,
	In = function(p)
		return p * p * p
	end,
	Out = function(p)
		return 1 - (1 - p) ^ 3
	end,
	Back = function(p) -- past the mark, then back onto it
		local q = p - 1
		return 1 + 2.7 * q * q * q + 1.7 * q * q
	end,
	Hold = function(p)
		return p >= 1 and 1 or 0
	end,
}

local shakes, duckUntil, look, lookUntil = {}, 0, nil, 0

function Cutscene.Portrait(n, side, skin)
	local A = DuelConfig.Art.Portraits
	local sheet = DuelConfig.PortraitSheet(n, skin) -- (the skin's faces when worn)
	if not sheet then
		return nil
	end
	local i = (n or 1) - 1
	local cell = A.Cell
	local off = Vector2.new(((i % A.PerRow) * 4) * cell, math.floor(i / A.PerRow) * cell)
	local top, rows = math.floor(cell * 0.46), math.floor(cell * 0.2) -- the eyes' rows (measured on the portrait sheet)
	local flip = side > 0 -- on the right: mirrored, so it looks into the screen
	local base = flip and off + Vector2.new(cell, 0) or off
	return {
		Image = "rbxassetid://" .. tostring(sheet),
		Offset = base, Size = Vector2.new(flip and -cell or cell, cell),
		EyesOffset = base + Vector2.new(0, top), EyesSize = Vector2.new(flip and -cell or cell, rows),
	}
end

-- a fighter's big picture, mirrored on the right like the portrait
function Cutscene.Picture(n, name, side, skin)
	local id, at = DuelConfig.Picture(n, name, skin)
	if not id then
		return nil
	end
	local flip = side > 0
	return { Image = "rbxassetid://" .. tostring(id), Offset = Vector2.new(at[1] + (flip and at[3] or 0), at[2]), Size = Vector2.new(flip and -at[3] or at[3], at[4]) }
end

local function value(v, ctx)
	if type(v) == "function" then
		return v(ctx)
	end
	return v
end

local BUILD = {}
local BIND = {}
local DRAW = {}

local function frame(p, name, z, class)
	return Kit.make(class or "Frame", { Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z }, p)
end

function BUILD.Box(p, d, z)
	local f = frame(p, d.Id or "Box", z)
	local e = { F = f }
	if d.Color2 then
		e.Grad = Kit.make("UIGradient", { Rotation = d.Turn or 0 }, f)
	elseif d.Shade then -- (darker towards one end)
		Kit.make("UIGradient", { Name = "Shade", Rotation = d.Turn or 0, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(d.Shade, d.Shade, d.Shade)) }, f)
	end
	if d.Stroke then
		e.Line = Kit.make("UIStroke", { Thickness = d.Stroke, Color = C.Ink }, f)
	end
	return e
end
function BIND.Box(e, d, ctx)
	local c = value(d.Color, ctx) or C.Ink
	e.F.BackgroundColor3 = e.Grad and Color3.new(1, 1, 1) or c
	if e.Grad then
		e.Grad.Color = ColorSequence.new(c, value(d.Color2, ctx) or c)
	end
	if e.Line then
		e.Line.Color = value(d.StrokeColor, ctx) or C.Ink
	end
end
function DRAW.Box(e, _, v)
	e.F.BackgroundTransparency = v.A
	if e.Line then
		e.Line.Transparency = v.A
	end
end

function BUILD.Text(p, d, z)
	local t = Kit.text(p, { Pixel = true, Name = d.Id or "Text", Text = "", ZIndex = z, TextXAlignment = d.Align and Enum.TextXAlignment[d.Align] or Enum.TextXAlignment.Center })
	Kit.fixed(t) -- (sized from its box: no TextScaled in a fight)
	local e = { F = t, Line = Kit.make("UIStroke", { Color = C.Ink, Thickness = d.Stroke or 3 }, t) }
	return e
end
function BIND.Text(e, d, ctx)
	e.F.RichText = d.Rich == true -- (a player's name: NameTag.Words)
	e.F.Text = tostring(value(d.Text, ctx) or "")
	e.F.TextColor3 = value(d.Color, ctx) or C.Paper
end
function DRAW.Text(e, d, v, ctx)
	if d.Live then
		e.F.Text = tostring(d.Live(ctx) or "")
	end
	e.F.TextTransparency = v.A
	e.Line.Transparency = v.A
	e.F.MaxVisibleGraphemes = v.T >= 1 and -1 or math.floor(v.T * #Kit.words(e.F) + 0.5)
end

function BUILD.Word(p, d, z)
	local f = frame(p, d.Id or "Word", z)
	return { F = f, Word = PixelWord.New(f, z) }
end
function BIND.Word(e, d, ctx)
	local text = string.upper(tostring(value(d.Text, ctx) or ""))
	e.F:SetAttribute("Text", text)
	e.Word:Set(text, value(d.Color, ctx) or C.Paper)
end
function DRAW.Word(e, _, v)
	e.Word:Fit()
	e.Word:Fade(v.A)
end

-- the seal: 15 x 15 blocks, chipped at the edge like a stamp that did not take everywhere
local SEAL = { "....###.###....", "..###########..", ".##.........##.", ".#...........#.", "##...........##", "#.............#", "##...........##", "##............#", "#.............#", "##...........##", "##...........#.", ".#...........##", ".##.........##.", "..#########.#..", "....######....." }
function BUILD.Seal(p, d, z)
	local f = frame(p, d.Id or "Seal", z)
	local e = { F = f, In = frame(f, "In", z), L = {} }
	e.In.AnchorPoint, e.In.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	for y, row in ipairs(SEAL) do
		local a, b = string.find(row, "#.*#")
		table.insert(e.L, { a - 1, y - 1, b - a + 1, false }) -- the disc
		for s, r in string.gmatch(row, "()(#+)") do
			table.insert(e.L, { s - 1, y - 1, #r, true }) -- the ring
		end
	end
	for i, r in ipairs(e.L) do
		r.F = frame(e.In, "Row" .. i, z + (r[4] and 1 or 0))
	end
	return e
end
function BIND.Seal(e, d, ctx)
	local c = value(d.Color, ctx) or C.Red
	for _, r in ipairs(e.L) do
		r.F.BackgroundColor3 = r[4] and c:Lerp(C.Paper, 0.25) or c
	end
end
function DRAW.Seal(e, _, v)
	local a = e.F.AbsoluteSize
	local cell = math.max(1, math.floor(math.min(a.X, a.Y) / #SEAL))
	e.In.Size = UDim2.fromOffset(cell * #SEAL, cell * #SEAL)
	for _, r in ipairs(e.L) do
		r.F.Position, r.F.Size = UDim2.fromOffset(r[1] * cell, r[2] * cell), UDim2.fromOffset(r[3] * cell, cell)
		r.F.BackgroundTransparency = v.A
	end
end

-- cracks: arms of short jagged steps from the edge of the word outwards, on a grid of 240 x 135
local ARMS, STEPS = 10, 16
function BUILD.Cracks(p, d, z)
	local f = frame(p, d.Id or "Cracks", z)
	local e = { F = f, L = {} }
	local rng = Random.new(11)
	local function arm(x, y, turn, n, from)
		for i = 1, n do
			local len = rng:NextInteger(3, 7)
			local a = turn + rng:NextNumber(-0.7, 0.7)
			local dx, dy = math.cos(a), math.sin(a)
			local flat = math.abs(dx) > math.abs(dy)
			local w, h = flat and len or 1, flat and 1 or len
			local b = frame(f, "Bit", z)
			b.Size = UDim2.fromScale(w / 240, h / 135)
			b.AnchorPoint = Vector2.new(dx < 0 and 1 or 0, dy < 0 and 1 or 0)
			b.Position = UDim2.fromScale(math.floor(x) / 240, math.floor(y) / 135)
			table.insert(e.L, { F = b, At = (from + i) / STEPS * 0.14 })
			x += flat and (dx < 0 and -len or len) or 0
			y += flat and 0 or (dy < 0 and -len or len)
			if i == 5 and n > 8 then -- (a side crack)
				arm(x, y, turn + (rng:NextNumber() < 0.5 and 0.9 or -0.9), 6, i)
			end
		end
	end
	for k = 1, ARMS do
		local turn = (k - 0.5) / ARMS * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		arm(120 + math.cos(turn) * 34, 67.5 + math.sin(turn) * 14, turn, STEPS, 0)
	end
	return e
end
function BIND.Cracks(e, d, ctx)
	for _, b in ipairs(e.L) do
		b.F.BackgroundColor3 = value(d.Color, ctx) or C.Paper
	end
end
function DRAW.Cracks(e, _, v, _, t)
	for _, b in ipairs(e.L) do
		b.F.Visible = t >= b.At
		b.F.BackgroundTransparency = math.floor(v.A * 5 + 0.5) / 5
	end
end

function BUILD.Art(p, d, z)
	return { F = frame(p, d.Id or "Art", z) }
end
function BIND.Art(e, d, ctx)
	local n = value(d.Fighter, ctx) or 1
	local flip = value(d.Mirror, ctx) == true
	if e.Rec and e.Rec.Mirrored ~= flip then
		e.Rec.Label:Destroy()
		e.Rec = nil
	end
	if not e.Rec then
		e.Rec = FighterArt.Sprite(e.F, n, { Name = "Sprite", ZIndex = e.F.ZIndex, Size = UDim2.fromScale(1, 1) }, nil, flip)
		e.Rec.NoSettle = true
	end
	FighterArt.Set(e.Rec, n, value(d.Skin, ctx))
	e.Rec.Label.ImageColor3 = value(d.Tint, ctx) or Color3.new(1, 1, 1)
	e.Shown = nil
end
function DRAW.Art(e, d, v, ctx, _, fresh)
	if fresh and d.Anim then
		FighterArt.PlayHold(e.Rec, value(d.Anim, ctx), math.huge)
	end
	e.Rec.Label.ImageTransparency = v.A
end

function BUILD.Face(p, d, z)
	local f = Kit.make("ImageLabel", { Name = d.Id or "Face", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, ZIndex = z }, p)
	return { F = f, Fit = Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, f) }
end
function BIND.Face(e, d, ctx)
	local n, side, skin = value(d.Fighter, ctx), value(d.Side, ctx) or -1, value(d.Skin, ctx)
	local a
	if d.Pic then
		a = n and Cutscene.Picture(n, d.Pic, side, skin)
	elseif not (d.Unless and DuelConfig.Picture(n or 1, d.Unless, skin)) then
		a = Cutscene.Portrait(n or 1, side, skin)
	end
	e.None = a == nil
	if a then
		e.F.Image = a.Image
		e.F.ImageRectOffset = d.Eyes and a.EyesOffset or a.Offset
		e.F.ImageRectSize = d.Eyes and a.EyesSize or a.Size
		e.Fit.AspectRatio = math.abs(e.F.ImageRectSize.X) / e.F.ImageRectSize.Y
	end
end
function DRAW.Face(e, _, v)
	e.F.ImageTransparency = e.None and 1 or v.A
end

function BUILD.Emblem(p, d, z)
	return { F = RankView.Emblem(p, 0, { ZIndex = z, Name = d.Id or "Emblem" }) }
end
function BIND.Emblem(e, d, ctx)
	RankView.Set(e.F, value(d.Tier, ctx) or 0)
end

function BUILD.Pattern(p, d, z)
	local f = frame(p, d.Id or "Pattern", z)
	f.ClipsDescendants = true
	return { F = f, Sets = {} } -- (one set of emblems per look, kept: rounds and rematches use them again)
end
function BIND.Pattern(e, d, ctx)
	local kind, c1, c2 = value(d.Motif, ctx), value(d.Color, ctx), value(d.Color2, ctx)
	local alpha = value(d.Alpha, ctx) or 0
	local key = string.format("%s:%s:%s:%s", tostring(kind), tostring(c1), tostring(c2), tostring(alpha))
	for k, set in pairs(e.Sets) do
		for _, m in ipairs(set) do
			m.Visible = k == key
		end
	end
	if not e.Sets[key] then
		local many = {}
		for k in pairs(e.Sets) do
			table.insert(many, k)
		end
		if #many >= 4 then
			for _, m in ipairs(e.Sets[many[1]]) do
				m:Destroy()
			end
			e.Sets[many[1]] = nil
		end
		local set = {}
		for i = 1, d.Count or 6 do
			set[i] = UltMotifs.Build(e.F, kind, c1, c2, { ZIndex = e.F.ZIndex })
			UltMotifs.Fade(set[i], alpha)
		end
		e.Sets[key] = set
	end
	e.Now = e.Sets[key]
end
function DRAW.Pattern(e, d, _, ctx, t)
	local st = Kit.ReduceMotion and 0 or math.floor(t * 12) / 12 -- (stepped, like hand-made effects)
	local mv = d.Motion and d.Motion(ctx)
	local size = d.Cell or 0.2
	for i, m in ipairs(e.Now or {}) do
		local x, y, k, on
		if mv then
			x, y, k, on = mv(i, (i - 1) / #e.Now, st, value(d.Dir, ctx) or 1)
			if d.Band then -- (only along the top and the bottom: never over the fighters)
				y = i % 2 == 0 and y * d.Band or 1 - y * d.Band
			end
		else -- rows sliding past each other
			local row = (i - 1) % 3
			x = ((((i - 1) // 3) * 0.42 + row * 0.2 + st * 0.22 * (row % 2 == 0 and 1 or -1)) % 1.26) - 0.13
			y, k, on = 0.18 + row * 0.32, 1, true
		end
		m.Visible = on ~= false
		m.Position = UDim2.fromScale(math.floor(x * W + 0.5) / W, math.floor(y * H + 0.5) / H)
		m.Size = UDim2.fromScale(size * k, size * k)
	end
end

function BUILD.Px(p, d, z)
	return { F = frame(p, d.Id or "Px", z) }
end
function BIND.Px() end
function DRAW.Px(e, d, _, ctx, _, fresh)
	-- (whole screen pixels to a block: no hairlines between them)
	local n, a = PixelFx.Shapes[value(d.Shape, ctx)].N, e.F.AbsoluteSize
	local side = math.max(1, math.floor(math.min(a.X, a.Y) / n)) * n
	e.F.Size = UDim2.fromOffset(side, side)
	if fresh then
		PixelFx.Play(e.F, value(d.Shape, ctx), value(d.Color, ctx), { Fps = d.Fps or 14, ZIndex = e.F.ZIndex, Mirror = d.Mirror })
	end
end

function BUILD.Lines(p, d, z)
	local f = frame(p, d.Id or "Lines", z)
	f.ClipsDescendants = true
	local e = { F = f, L = {} }
	for i = 1, d.Count or 7 do
		e.L[i] = frame(f, "Line" .. i, z)
		e.L[i].BackgroundTransparency = 0.35 + (i % 3) * 0.18
	end
	return e
end
function BIND.Lines(e, d, ctx)
	for i, l in ipairs(e.L) do
		l.BackgroundColor3 = i % 2 == 0 and (value(d.Color2, ctx) or C.Paper) or value(d.Color, ctx) or C.Paper
	end
end
function DRAW.Lines(e, d, _, ctx, t)
	local dir = value(d.Dir, ctx) or 1
	for i, l in ipairs(e.L) do
		local g = Kit.ReduceMotion and (i * 0.37) % 1 or (t * (2.2 + i * 0.3) + i * 0.37) % 1
		local len = 0.25 + (i % 3) * 0.12
		local x = -len + math.floor(g * 60) / 60 * (1 + len)
		l.Position = UDim2.fromScale(dir > 0 and x or 1 - x - len, (i - 0.5) / #e.L)
		l.Size = UDim2.new(len, 0, 0, i % 2 == 0 and 3 or 6)
	end
end

local SX, SY = 16, 9
function BUILD.Shatter(p, d, z)
	local f = frame(p, d.Id or "Shatter", z)
	local e = { F = f, B = {} }
	local rng = Random.new(5)
	for y = 1, SY do
		for x = 1, SX do
			local b = Kit.make("Frame", { Name = "B", BackgroundColor3 = C.Ink, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((x - 0.5) / SX, (y - 0.5) / SY), ZIndex = z }, f)
			local far = math.abs((x - 0.5) / SX - 0.5) + math.abs((y - 0.5) / SY - 0.5) * 0.6
			table.insert(e.B, { F = b, K = math.clamp(far * 0.75 + rng:NextNumber(0, 0.25), 0, 1), X = (x - 0.5) / SX, Y = (y - 0.5) / SY })
		end
	end
	return e
end
function BIND.Shatter(e, d, ctx)
	e.Hot = value(d.Color, ctx) or C.Gold
end
function DRAW.Shatter(e, d, _, _, t, _, len)
	local cover = d.Cover or 0.12
	for _, b in ipairs(e.B) do
		local s
		if t < cover then
			s = t / cover >= 1 - b.K and 1 or 0 -- closes in from the edges
		else -- breaks away from the middle
			local k = (t - cover) / math.max(len - cover, 0.01) * 1.45 - b.K
			s = 1 - math.clamp(math.floor(math.clamp(k / 0.45, 0, 1) * 4) / 4, 0, 1)
			if s > 0 and s < 1 and not Kit.ReduceMotion then
				b.F.Position = UDim2.fromScale(b.X + (b.X - 0.5) * (1 - s) * 0.12, b.Y + (1 - s) * (1 - s) * 0.12)
			end
		end
		if s == 1 then
			b.F.Position = UDim2.fromScale(b.X, b.Y)
		end
		b.F.Visible = s > 0
		b.F.BackgroundColor3 = (s == 0.75) and e.Hot or C.Ink
		b.F.Size = UDim2.new(s / SX, s == 1 and 1 or 0, s / SY, s == 1 and 1 or 0)
	end
end

-- things that happen at a moment (Sound, Shake, Flash, Duck, Camera) have no piece of their own
local MOMENT = { Sound = true, Shake = true, Duck = true, Camera = true }

function Cutscene.Build(parent, def, z)
	z = z or 25
	local root = Kit.make("Frame", { Name = def.Name, BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = z, ClipsDescendants = true }, parent)
	local scene = { Def = def, Root = root, Els = {}, By = {}, T = -1, Z = z }
	for i, d in ipairs(def.Tracks) do
		local e
		if MOMENT[d.Kind] then
			e = {}
		elseif d.Kind == "Flash" then
			e = BUILD.Box(root, { Id = "Flash" }, z + (d.Z or 9))
			e.F.Size = UDim2.fromScale(1, 1)
		else
			e = BUILD[d.Kind](root, d, z + (d.Z or 1))
			e.F.AnchorPoint = Vector2.new(d.AX or 0.5, d.AY or 0.5)
			-- every channel's own list of keys, in time order
			e.Keys = {}
			for _, ch in ipairs(CHANNELS) do
				local list = {}
				for _, k in ipairs(d.Keys or {}) do
					if k[ch] ~= nil then
						table.insert(list, { k[1], k[ch], k.E or "Out" })
					end
				end
				e.Keys[ch] = list
			end
		end
		e.D, e.V = d, {}
		scene.Els[i] = e
		if d.Id and e.F then
			scene.By[d.Id] = e.F
		end
	end
	return scene
end

function Cutscene.Bind(scene, ctx)
	scene.Ctx = ctx
	scene.T = -1
	for _, e in ipairs(scene.Els) do
		local d = e.D
		e.On = d.If == nil or d.If(ctx) == true
		e.Live = false
		if e.On and not MOMENT[d.Kind] then
			if d.Kind == "Flash" then
				e.F.BackgroundColor3 = value(d.Color, ctx) or C.Paper
			elseif BIND[d.Kind] then
				BIND[d.Kind](e, d, ctx)
			end
		end
	end
end

local function channel(list, ch, t, ctx)
	local n = #list
	if n == 0 then
		return DEFAULT[ch]
	end
	if t <= list[1][1] then
		return value(list[1][2], ctx)
	end
	for i = 2, n do
		local b = list[i]
		if t < b[1] then
			local a = list[i - 1]
			local va, vb = value(a[2], ctx), value(b[2], ctx)
			if va == vb then
				return vb
			end
			if Kit.ReduceMotion and MOVING[ch] then
				return vb -- (no travel: it is simply there)
			end
			return va + (vb - va) * EASE[b[3]]((t - a[1]) / (b[1] - a[1]))
		end
	end
	return value(list[n][2], ctx)
end

function Cutscene.Hide(scene)
	if scene.Root.Visible then
		scene.Root.Visible = false
	end
	scene.T = -1
	for _, e in ipairs(scene.Els) do
		e.Live = false
	end
end

local function round(v)
	return math.floor(v + 0.5)
end

function Cutscene.Fit(scene)
	local a = scene.Root.AbsoluteSize
	if a.X <= 0 or a.Y <= 0 then
		return 1, 1
	end
	return math.min(1, a.Y * W / H / a.X), math.min(1, a.X * H / W / a.Y)
end

function Cutscene.At(scene, t)
	local def, ctx = scene.Def, scene.Ctx
	if t >= def.Length or t < 0 then
		Cutscene.Hide(scene)
		return false
	end
	local last = scene.T
	scene.T = t
	scene.Root.Visible = true
	local now = os.clock()
	local fx, fy = 1, 1
	if def.Fit then
		fx, fy = Cutscene.Fit(scene)
	end
	for _, e in ipairs(scene.Els) do
		local d = e.D
		if not e.On then
			if e.F then
				e.F.Visible = false
			end
		elseif d.Kind == "Sound" then
			-- (joined late: a sound from more than a moment ago stays unheard)
			if t >= d.At and last < d.At and t - d.At < 0.25 then
				UISound.Play(value(d.Name, ctx), value(d.Pitch, ctx))
			end
		elseif d.Kind == "Shake" then
			if t >= d.At and last < d.At and t - d.At < 0.1 then
				Cutscene.AddShake(d.Amount, d.Len)
			end
		elseif d.Kind == "Duck" then
			if t >= (d.In or 0) and t < (d.Out or def.Length) then
				duckUntil = now + 0.1
			end
		elseif d.Kind == "Camera" then
			if t >= d.At and t < (d.Out or def.Length) then
				look, lookUntil = d.X(ctx), now + 0.1
			end
		elseif d.Kind == "Flash" then
			local k = (t - d.At) / (d.Len or 0.2)
			e.F.Visible = k >= 0 and k < 1 and not (d.Strobe and Kit.ReduceFlash)
			if e.F.Visible then
				e.F.BackgroundTransparency = Kit.flash((d.Alpha or 0) + (1 - (d.Alpha or 0)) * (d.Hard and 0 or k))
			end
		else
			local from, to = d.In or 0, d.Out or def.Length
			local on = t >= from and t < to
			e.F.Visible = on
			local fresh = on and not e.Live
			e.Live = on
			if on then
				local v = e.V
				for _, ch in ipairs(CHANNELS) do
					v[ch] = channel(e.Keys[ch], ch, t, ctx)
				end
				local kx, ky = d.Full and 1 or fx, d.Full and 1 or fy
				e.F.Position = UDim2.fromScale(0.5 + (round(v.X) / W - 0.5) * kx, 0.5 + (round(v.Y) / H - 0.5) * ky)
				e.F.Size = UDim2.fromScale(math.max(0, round(v.W * v.S)) / W * kx, math.max(0, round(v.H * v.S)) / H * ky)
				e.F.Rotation = round(v.R)
				local draw = DRAW[d.Kind]
				if draw then
					draw(e, d, v, ctx, t - from, fresh, to - from)
				end
			end
		end
	end
	return true
end

-- one layer for every scene: over the fight's HUD, under the menus and the windows, edge to edge
local screen
function Cutscene.Gui()
	if not screen or not screen.Parent then
		screen = Kit.make("ScreenGui", { Name = "DuelScenes", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 8 }, game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"))
		Kit.Whole(screen, true)
	end
	return screen
end

function Cutscene.AddShake(amount, len)
	if #shakes >= 6 then
		table.remove(shakes, 1)
	end
	table.insert(shakes, { Amount = amount, Len = len, T0 = os.clock() })
end

function Cutscene.Shake(now)
	local x, y = 0, 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local k = 1 - (now - s.T0) / s.Len
		if k <= 0 then
			table.remove(shakes, i)
		elseif not Kit.ReduceMotion then
			local a = s.Amount * k * Kit.ShakeScale
			local n = math.floor((now - s.T0) * 30) -- (a new place thirty times a second, on whole pixels: CameraRig)
			x += (n % 2 == 0 and 1 or -1) * a
			y += (n % 4 < 2 and 0.6 or -0.6) * a
		end
	end
	return Vector3.new(x, y, 0)
end

function Cutscene.Ducked(now)
	return now < duckUntil
end

function Cutscene.LookAt(now)
	return now < lookUntil and look or nil
end

return Cutscene
