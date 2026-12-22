--[[
	PIXEL FX  (StarterPlayerScripts.Duels.PixelFx)   hand-made pixel-art effects, no uploads needed
	Every effect is a little flipbook drawn on a square grid of art pixels (the same pixel size as the arena,
	so it sits on the same screen grid as the fighters): each frame is worked out once from a shape rule and
	kept as rows of runs (one Frame per run of same-shade pixels), then played at a steady stepped rate
	like hand-animated sprite effects ("on twos").
	Four shades per effect, from the colour it is played in: 1 dark edge, 2 the colour, 3 light, 4 white core.

	Shapes (PixelFx.Shapes): Slash (a crescent sword arc sweeping down), SlashUp (rising arc), SlashDown
	(diving arc), Sweep (a flat arc low to the floor), Burst (an 8-point impact star), Ring (a shockwave),
	Orb (a looping energy ball for projectiles), Streak (dash speed lines), Puff (a dust cloud).
	For the abilities: Beam, Roar, Vine (a pillar), Wall (ice), Puddle, Static (a live wire), Seed, Lantern, Knife, Lotus,
	Gone (the outline a teleport leaves).
	For the ultimates: Claw (three rakes), XSlash, Seal (a square stamp), Bolt (zigzag lightning), Spikes (rising
	from the floor: ice or roots), Crack (a floor crack with chips), Hand (an open hand).

	PixelFx.Play(host, shape, color, opts) -> fx   host = a GuiObject or BillboardGui the effect fills
	    opts: Mirror (face left), Fps (default 20), Loop, DestroyHost (remove the host when it ends)
	PixelFx.Runs(shape, frame) -> { { X, Y, Len, Shade } }   PixelFx.Frames(shape) -> count
	PixelFx.Step(now)   advance every effect; call every frame
	PixelFx.Stop(fx)
]]
local PixelFx = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(20, 13, 28)
local MAX_LIVE = 10 -- effects at once (the oldest is dropped), so a flurry stays cheap on phones

local function slashRule(span, rOut, cx, thick)
	return function(u, v, f, x, y)
		local du = u - cx
		local r = math.sqrt(du * du + v * v)
		local a = math.deg(math.atan2(v, du))
		if math.abs(a) > span then
			return 0
		end
		local head = -span + 2 * span * math.min(f, 3) / 3
		local tail = -span + 2 * span * math.max(f - 3, 0) / 3
		if a > head or a < tail then
			return 0
		end
		local t = thick * (1 - (math.abs(a) / span) ^ 2) * (f == 1 and 0.6 or f == 4 and 0.75 or f == 5 and 0.45 or 1)
		local d = rOut - r
		if d < 0 or d > t then
			return 0
		end
		if f >= 4 and d > 1 and (x + y) % 2 == 0 then
			return 0
		end
		if f == 5 and (x + y) % 3 ~= 0 then
			return 0
		end
		if d < 1 then
			return f >= 4 and 3 or 4
		elseif d < 2 then
			return 3
		elseif d < t - 0.8 then
			return 2
		end
		return 1
	end
end

local function inRays(u, v, w, L, Ld)
	local au, av = math.abs(u), math.abs(v)
	if (au <= w and av <= L) or (av <= w and au <= L) then
		return true
	end
	return math.abs(au - av) <= w * 0.9 and math.max(au, av) <= Ld
end

local function burst(u, v, f, x, y)
	local r = math.sqrt(u * u + v * v)
	if f == 1 then
		return r < 2.2 and 4 or r < 3.3 and 3 or 0
	elseif f == 2 then
		if r < 2.5 then
			return 4
		end
		if inRays(u, v, 1.6 * (1 - r / 8) + 0.5, 7.5, 5) then
			return r < 4 and 4 or r < 5.5 and 3 or 2
		end
		return 0
	elseif f == 3 then
		if r < 1.5 then
			return 4
		end
		if inRays(u, v, 1.3 * (1 - r / 10.5) + 0.5, 10, 7) then
			return r < 3 and 4 or r < 6 and 3 or 2
		end
		if r > 5 and r < 6 and (x + y) % 2 == 0 then
			return 3
		end
		return 0
	elseif f == 4 then
		if inRays(u, v, 0.8, 10, 7.5) and r > 3 and math.floor(r) % 3 ~= 0 then
			return r < 7 and 2 or 1
		end
		if r > 7 and r < 8 and (x + y) % 2 == 0 then
			return 2
		end
		return 0
	end
	if inRays(u, v, 0.6, 10, 8) and r > 7.5 and (x + y) % 2 == 0 then
		return 1
	end
	return 0
end

local function ring(u, v, f, x, y)
	local r = math.sqrt(u * u + v * v)
	local R = ({ 3, 5.5, 8, 10, 11.5 })[f]
	local T = ({ 2.4, 2.1, 1.7, 1.3, 1 })[f]
	local d = R - r
	if d < 0 or d > T then
		return 0
	end
	if f >= 4 and (x + y) % 2 == 0 then
		return 0
	end
	if f == 5 then
		return d < 0.6 and 2 or 1
	end
	return d < 0.8 and (f == 1 and 4 or 3) or 2
end

local function orb(u, v, f)
	local r = math.sqrt(u * u + v * v)
	if r > 5.2 then
		return 0
	end
	local a = math.deg(math.atan2(v, u)) % 360
	local hl = ((f - 1) * 90) % 360
	local da = math.abs((a - hl + 180) % 360 - 180)
	if r > 2.4 and r < 4.3 and da < 35 then
		return 4
	end
	if r < 1.8 then
		return 4
	elseif r < 3 then
		return 3
	elseif r < 4.2 then
		return 2
	elseif r < 5.2 then
		if f % 2 == 0 and da > 150 then
			return 0
		end
		return 1
	end
	return 0
end

local function streak(u, v, f, x)
	local rows = { [-7] = 0.55, [-4] = 0.8, [0] = 1, [1] = 1, [4] = 0.75, [7] = 0.5 }
	local k = rows[math.floor(v + 0.5)]
	if not k then
		return 0
	end
	local front = 11.5
	local grow = math.min(f, 3) / 3
	local len = 22 * k * grow
	if u > front or u < front - len then
		return 0
	end
	if f > 3 and u < front - len + (f - 3) * 8 then
		return 0
	end
	local d = front - u
	if f == 5 and x % 2 == 0 then
		return 0
	end
	return d < 2 and 4 or d < len * 0.45 and 3 or d < len * 0.8 and 2 or 1
end

local function puff(u, v, f)
	local best = 0
	local grow = 0.8 + f * 0.55
	for _, c in ipairs({ { -2.5, 1, 2.2 }, { 1.5, 1.5, 2.6 }, { 0, -1.5, 2.4 } }) do
		local du, dv = u - c[1] * (0.7 + f * 0.15), v - c[2] * (0.7 + f * 0.15) + f * 0.4
		local r = math.sqrt(du * du + dv * dv)
		local R = c[3] * grow * (f == 4 and 0.8 or 1)
		if r < R then
			best = math.max(best, (r < R * 0.45 and f <= 2) and 3 or r < R - 0.9 and 2 or 1)
		end
	end
	return best
end


-- three parallel claw rakes, drawn on diagonally (top-left to bottom-right) and torn apart
local function claw(u, v, f, x, y)
	local grow = math.min(f, 3) / 3
	for k = -1, 1 do
		local d = (u - v) / 1.414 - k * 4 -- distance across the rake
		local along = (u + v) / 1.414 -- along it, -10 .. 10
		local half = 10 * (1 - math.abs(k) * 0.15)
		local w = 1.3 * (1 - (along / half) ^ 2) + 0.3
		if math.abs(d) <= w and along >= -half and along <= -half + 2 * half * grow then
			if f >= 4 and along < -half + (f - 3) * 7 then
				return 0
			end
			if f == 5 and (x + y) % 2 == 0 then
				return 0
			end
			return math.abs(d) < 0.6 and 4 or math.abs(d) < w - 0.5 and 3 or 2
		end
	end
	return 0
end

-- an X: two crossing cuts, the second a frame behind the first
local function xslash(u, v, f, x, y)
	local best = 0
	for k, sgn in ipairs({ 1, -1 }) do
		local ff = f - (k - 1)
		if ff >= 1 then
			local d = (u - sgn * v) / 1.414
			local along = (u + sgn * v) / 1.414 * sgn
			local half = 12
			local grow = math.min(ff, 2) / 2
			local w = 1.6 * (1 - (along / half) ^ 2) + 0.2
			if math.abs(d) <= w and along >= -half and along <= -half + 2 * half * grow and not (ff >= 4 and (x + y) % 2 == 0) then
				best = math.max(best, ff >= 4 and 2 or math.abs(d) < 0.7 and 4 or 3)
			end
		end
	end
	return best
end

-- a square seal: a ring of square edges with a mark in the middle, that stamps in and fades
local function seal(u, v, f, x, y)
	local R = ({ 4, 7, 8, 8, 8.5 })[f]
	local m = math.max(math.abs(u), math.abs(v))
	local d = R - m
	if f >= 4 and (x + y) % 2 == 0 then
		return 0
	end
	if d >= 0 and d < 1.6 then
		return d < 0.8 and 4 or 3
	end
	if f >= 2 and f <= 4 and math.abs(u) < 1 and math.abs(v) < R * 0.55 or (f >= 2 and f <= 4 and math.abs(v) < 1 and math.abs(u) < R * 0.55) then
		return 2
	end
	return 0
end

-- a zigzag lightning bolt across, flickering
local function bolt(u, v, f, x)
	if f == 5 and x % 2 == 0 then
		return 0
	end
	local seg = math.floor((u + 12) / 4)
	local t = ((u + 12) % 4) / 4
	local y0 = (seg % 2 == 0) and (-3 + 6 * t) or (3 - 6 * t)
	y0 += (f % 2 == 0) and 1 or 0
	local d = math.abs(v - y0)
	if u < -12 or u > 12 then
		return 0
	end
	return d < 0.7 and 4 or d < 1.5 and 3 or d < 2.2 and (f <= 3 and 2 or 0) or 0
end

-- spikes rising out of the floor (ice, roots): v grows downward, the floor is the bottom row
local function spikes(u, v, f, x, y)
	local h = ({ 4, 10, 13, 12, 8 })[f]
	local floor = 11
	for _, c in ipairs({ { -7, 0.7 }, { -2, 1 }, { 3, 0.85 }, { 8, 0.6 } }) do
		local top = floor - h * c[2]
		if v >= top and v <= floor then
			local w = 2.2 * (v - top) / math.max(h * c[2], 1) + 0.3
			local d = math.abs(u - c[1])
			if d <= w then
				if f == 5 and (x + y) % 2 == 0 then
					return 0
				end
				return d < w * 0.35 and 4 or d < w * 0.75 and 3 or 2
			end
		end
	end
	return 0
end

-- a crack running along the floor with chips flying up
local function crack(u, v, f, x, y)
	local len = ({ 4, 9, 13, 13, 13 })[f]
	if math.abs(u) <= len then
		local y0 = 8 + ((math.floor(u / 2) % 2 == 0) and 0 or 1)
		if math.abs(v - y0) < 0.8 then
			return f >= 4 and 2 or 3
		end
	end
	if f >= 2 and f <= 4 then
		for _, c in ipairs({ { -6, 3 }, { -1, 5 }, { 5, 4 }, { 9, 2 } }) do
			local cx, cy = c[1] * (1 + f * 0.1), 8 - c[2] * (f - 1) * 0.7
			if math.abs(u - cx) < 1 and math.abs(v - cy) < 1 then
				return 2
			end
		end
	end
	return 0
end

-- an open hand (the ink hand): a palm and four fingers, swelling in and splashing
local function hand(u, v, f, x, y)
	local s = ({ 0.5, 0.85, 1, 1, 1.05 })[f]
	u, v = u / s, v / s
	if f == 5 and (x + y) % 2 == 0 then
		return 0
	end
	local palm = math.abs(u) <= 5 and v >= -1 and v <= 7
	local thumb = u >= 4 and u <= 8 and v >= 1 and v <= 4
	local finger = false
	for i = 0, 3 do
		local cx = -4.5 + i * 3
		if math.abs(u - cx) <= 1.1 and v >= -9 + math.abs(i - 1.5) and v < -1 then
			finger = true
		end
	end
	if not (palm or thumb or finger) then
		return 0
	end
	local edge = math.abs(u) > 4 or v > 6
	return edge and 1 or (u + v) % 6 < 1 and 3 or 2
end

-- THE ABILITIES' OWN SHAPES (Abilities.lua) ---------------------------------------------------------------
-- a long beam from left to right that opens, burns and thins out
local function beam(u, v, f, x, y)
	local h = ({ 1, 3.4, 4, 2.4, 1 })[f]
	local wob = f >= 2 and f <= 4 and ((x // 3 + f) % 2) * 0.6 or 0
	local d = math.abs(v)
	if d > h + wob or (f == 5 and x % 3 == 0) then
		return 0
	end
	return d < h * 0.35 and 4 or d < h * 0.7 and 3 or 2
end

-- a roar: arcs opening to the right
local function roar(u, v, f, x, y)
	local du = u + 10
	local r = math.sqrt(du * du + v * v)
	if math.abs(math.atan2(v, du)) > 0.75 then
		return 0
	end
	for k = 0, 2 do
		local d = r - (f * 4.2 - k * 5)
		if d >= 0 and d < 1.7 and f * 4.2 - k * 5 > 2 then
			if f == 5 and (x + y) % 2 == 0 then
				return 0
			end
			return k == 0 and (d < 0.8 and 4 or 3) or 2
		end
	end
	return 0
end

-- a pillar of twisting vines from the floor (bottom row) up
local function vine(u, v, f, x, y)
	local top = ({ 6, -6, -13, -13, -8 })[f]
	if v < top then
		return 0
	end
	local best = 0
	for k = 0, 1 do
		local c = math.sin(v * 0.36 + k * math.pi) * 3
		local w = 1.7 * math.clamp((v - top) / 5, 0.25, 1)
		local d = math.abs(u - c)
		if d <= w then
			best = math.max(best, d < w * 0.4 and 3 or d < w * 0.8 and 2 or 1)
		end
	end
	if best == 0 and f >= 2 and f <= 4 and (y + (x > 0 and 3 or 0)) % 7 < 2 and math.abs(u) > 2.4 and math.abs(u) < 5 then
		best = 3 -- leaves
	end
	return (f == 5 and (x + y) % 2 == 0) and 0 or best
end

-- a wall of ice blocks with a crystal top; loops with a glint running over it
local function wall(u, v, f, x, y)
	local w = 5.5
	local top = -13 + math.abs(u) * 0.9 + (x % 3 == 0 and 1.2 or 0)
	if math.abs(u) > w or v < top then
		return 0
	end
	if math.abs(u) > w - 1 or v < top + 1.3 then
		return 4
	end
	-- big facets, each lit from the upper left, split by a few cracks
	local facet = (x * 2 + y + 40) % 17
	if facet == 0 or (y - x + 60) % 19 == 0 then
		return 1
	end
	if (x + y + f * 7) % 28 < 2 then
		return 4
	end
	return facet < 7 and 3 or 2
end

-- a flat puddle on the floor (the bottom rows), its edge breathing
local function puddle(u, v, f, x, y)
	local floor = 11
	local w = 13 + math.sin(f * 1.6) * 0.8
	local d = (u / w) ^ 2 + ((v - floor + 1.6) / 2) ^ 2
	if d > 1 or v > floor then
		return 0
	end
	if d > 0.72 then
		return 1
	end
	return ((x + f * 3) % 11 < 2 and v < floor - 1.5) and 3 or 2
end

-- a live wire: jagged sparks jumping along the floor
local function static(u, v, f, x, y)
	if math.abs(u) > 11 then
		return 0
	end
	local s = math.sin((x // 2) * 2.3 + f * 1.9) * 5
	local line = 5 - math.abs(s) * (1 - math.abs(u) / 12)
	local d = math.abs(v - line)
	return d < 0.8 and 4 or d < 1.7 and 3 or (v > 9.5 and v < 11 and (x + f) % 2 == 0) and 2 or 0
end

-- small things that fly: a seed, a lantern, a knife
local function seed(u, v, f)
	if f % 2 == 0 then
		u, v = v, u
	end
	local d = (u / 2.2) ^ 2 + (v / 3.4) ^ 2
	if d > 1 then
		return (math.abs(u - 1) < 0.7 and v < -3 and v > -5.4) and 3 or 0
	end
	return d < 0.2 and 4 or d < 0.6 and 2 or 1
end
local function lantern(u, v, f)
	u += (f % 2 == 0) and 0.8 or -0.8
	if math.abs(u) < 2.6 and (math.abs(v + 4.6) < 0.8 or math.abs(v - 4.6) < 0.8) then
		return 1
	end
	local d = (u / 4.6) ^ 2 + (v / 4) ^ 2
	return d > 1 and 0 or d < 0.25 and 4 or math.abs(v % 2) < 0.8 and 3 or 2
end
local function knife(u, v)
	if u > -1 and math.abs(v) <= 1.5 * (1 - math.max(u, 0) / 7.5) + 0.1 and u < 7.5 then
		return v < 0 and 4 or 3
	end
	if u <= -1 and u > -2 and math.abs(v) < 2.2 then
		return 1
	end
	return (u <= -2 and u > -6 and math.abs(v) < 0.9) and 2 or 0
end

-- a lotus of light opening round the body
local function lotus(u, v, f, x, y)
	local R = ({ 5, 8, 10.5, 10.5, 11 })[f]
	local r, a = math.sqrt(u * u + v * v), math.atan2(v, u)
	local edge = R * (0.62 + 0.38 * math.abs(math.cos(a * 3)))
	local d = edge - r
	if d < 0 or d > 1.8 or (f >= 4 and (x + y) % 2 == 0) then
		return 0
	end
	return d < 0.8 and 4 or 2
end

-- somebody was here a moment ago: a body's outline coming apart in rows
local function gone(u, v, f, x, y)
	local shift = ((y // 2) % 2 == 0 and 1 or -1) * (f - 1) * 2.6
	local du = u - shift
	local w = v < -7 and 2.6 or v < 3 and 3.8 or 3
	if math.abs(du) > w * (1 - f * 0.1) or v < -12 or v > 12 or (f >= 4 and (x + y) % 2 == 0) or (f == 5 and y % 4 < 2) then
		return 0
	end
	return math.abs(du) < w * 0.35 and 3 or 2
end

-- N: grid size (art pixels); Zoom: how much bigger than the rule's own units; Frames; Rule(u, v, f, x, y) -> shade 0..4 (u, v from the middle, v down);
-- Rot: degrees the rule is turned; SY: squash (a flat arc)
PixelFx.Shapes = {
	Slash = { N = 34, Zoom = 1.55, Frames = 5, Rule = slashRule(52, 14.5, -4.5, 4.6) },
	SlashUp = { N = 34, Zoom = 1.55, Frames = 5, Rule = slashRule(52, 14.5, -4.5, 4.6), Rot = -90, FlipV = true },
	SlashDown = { N = 34, Zoom = 1.55, Frames = 5, Rule = slashRule(52, 14.5, -4.5, 4.6), Rot = 90 },
	SlashBig = { N = 44, Zoom = 1.5, Frames = 5, Rule = slashRule(56, 20, -6, 6) },
	Sweep = { N = 36, Zoom = 1.4, Frames = 5, Rule = slashRule(60, 17, -5, 4.2), Rot = 90, SY = 2.2, FlipV = true },
	Burst = { N = 29, Zoom = 1.4, Frames = 5, Rule = burst },
	Ring = { N = 30, Zoom = 1.2, Frames = 5, Rule = ring },
	Orb = { N = 11, Frames = 4, Rule = orb },
	Streak = { N = 34, Zoom = 1.4, Frames = 5, Rule = streak },
	Puff = { N = 18, Zoom = 1.3, Frames = 4, Rule = puff },
	-- the ultimates' own marks
	Claw = { N = 30, Zoom = 1.3, Frames = 5, Rule = claw },
	XSlash = { N = 32, Zoom = 1.3, Frames = 5, Rule = xslash },
	Seal = { N = 20, Zoom = 1.1, Frames = 5, Rule = seal },
	Bolt = { N = 28, Zoom = 1.1, Frames = 5, Rule = bolt },
	Spikes = { N = 26, Zoom = 1.1, Frames = 5, Rule = spikes },
	Crack = { N = 30, Zoom = 1.1, Frames = 5, Rule = crack },
	Hand = { N = 24, Zoom = 1.1, Frames = 5, Rule = hand },
	-- the abilities' own
	Beam = { N = 64, Frames = 5, Rule = beam },
	Roar = { N = 40, Zoom = 1.5, Frames = 5, Rule = roar },
	Vine = { N = 32, Zoom = 1.2, Frames = 5, Rule = vine },
	Wall = { N = 28, Frames = 4, Rule = wall },
	Puddle = { N = 28, Zoom = 1.1, Frames = 4, Rule = puddle },
	Static = { N = 24, Frames = 4, Rule = static },
	Seed = { N = 12, Frames = 4, Rule = seed },
	Lantern = { N = 14, Frames = 4, Rule = lantern },
	Knife = { N = 16, Frames = 1, Rule = knife },
	Lotus = { N = 30, Zoom = 1.2, Frames = 5, Rule = lotus },
	Gone = { N = 28, Frames = 5, Rule = gone },
}

local cache = {}

-- one frame of a shape as runs of same-shade pixels, row by row
function PixelFx.Runs(name, f)
	local key = name .. ":" .. f
	if cache[key] then
		return cache[key]
	end
	local s = PixelFx.Shapes[name]
	local N = s.N
	local c = N / 2
	local rot = math.rad(s.Rot or 0)
	local cs, sn = math.cos(rot), math.sin(rot)
	local runs = {}
	for y = 0, N - 1 do
		local cur, start = 0, 0
		for x = 0, N do
			local shade = 0
			if x < N then
				local u, v = x + 0.5 - c, y + 0.5 - c
				if s.FlipV then
					v = -v
				end
				v *= s.SY or 1
				-- turn the point back by the shape's rotation, then ask the rule (in its own units: Zoom
				-- draws the same shape bigger, with more pixels, not bigger pixels)
				local z = s.Zoom or 1
				local ru, rv = (u * cs + v * sn) / z, (-u * sn + v * cs) / z
				shade = s.Rule(ru, rv, f, x, y)
			end
			if shade ~= cur then
				if cur > 0 then
					table.insert(runs, { X = start, Y = y, Len = x - start, Shade = cur })
				end
				cur, start = shade, x
			end
		end
	end
	cache[key] = runs
	return runs
end

function PixelFx.Frames(name)
	return PixelFx.Shapes[name].Frames
end

function PixelFx.Shade(color, shade)
	if shade == 4 then
		return WHITE
	elseif shade == 3 then
		return color:Lerp(WHITE, 0.5)
	elseif shade == 1 then
		return color:Lerp(INK, 0.45)
	end
	return color
end

local live = {}

local function draw(fx, f)
	local s = PixelFx.Shapes[fx.Shape]
	local N = s.N
	local runs = PixelFx.Runs(fx.Shape, f)
	for i, r in ipairs(runs) do
		local p = fx.Pool[i]
		if not p then
			p = Instance.new("Frame")
			p.BorderSizePixel = 0
			p.ZIndex = fx.ZIndex
			p.Parent = fx.Box
			fx.Pool[i] = p
		end
		local x = fx.Mirror and (N - r.X - r.Len) or r.X
		p.Position = UDim2.fromScale(x / N, r.Y / N)
		p.Size = UDim2.fromScale(r.Len / N, 1 / N)
		p.BackgroundColor3 = PixelFx.Shade(fx.Color, r.Shade)
		p.Visible = true
	end
	for i = #runs + 1, #fx.Pool do
		fx.Pool[i].Visible = false
	end
	fx.Shown = f
end

function PixelFx.Stop(fx)
	if fx.Dead then
		return
	end
	fx.Dead = true
	if fx.DestroyHost and fx.Host then
		fx.Host:Destroy()
	elseif fx.Box then
		fx.Box:Destroy()
	end
	for i, other in ipairs(live) do
		if other == fx then
			table.remove(live, i)
			break
		end
	end
end

function PixelFx.Play(host, shape, color, opts)
	opts = opts or {}
	if #live >= (PixelFx.Lite and MAX_LIVE // 2 or MAX_LIVE) then
		for _, old in ipairs(live) do -- (the oldest one-shot: a trap or a projectile stays drawn while it is there)
			if not old.Loop then
				PixelFx.Stop(old)
				break
			end
		end
	end
	local box = Instance.new("Frame")
	box.Name = "PixelFx_" .. shape
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	box.ZIndex = opts.ZIndex or 1
	box.Parent = host
	local fx = {
		Host = host, Box = box, Shape = shape, Color = color or WHITE, Mirror = opts.Mirror, Fps = opts.Fps or 20,
		Loop = opts.Loop, DestroyHost = opts.DestroyHost, T0 = os.clock(), Pool = {}, ZIndex = opts.ZIndex or 1,
	}
	table.insert(live, fx)
	draw(fx, 1)
	return fx
end

function PixelFx.Step(now)
	for i = #live, 1, -1 do
		local fx = live[i]
		if not fx.Box.Parent or (fx.Host and not fx.Host.Parent) then
			PixelFx.Stop(fx)
		else
			local n = PixelFx.Frames(fx.Shape)
			local k = math.floor((now - fx.T0) * fx.Fps)
			if k >= n and not fx.Loop then
				PixelFx.Stop(fx)
			else
				local f = (fx.Loop and k % n or k) + 1
				if f ~= fx.Shown then
					draw(fx, f)
				end
			end
		end
	end
end

function PixelFx.Live()
	return #live
end

return PixelFx
