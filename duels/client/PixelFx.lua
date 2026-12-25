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
	For the abilities: Beam, Roar, Vine (a pillar), VineHook (a crook thrown on a vine), Trunk and Crown (a tree), Cleaver (a giant one, point down in the floor), Sunrise (half a sun out of the floor), GateFrame and GateDoors (a temple gate that slams shut), Stones and Planks (that gate in pieces), Feathers, Wall (ice), Puddle, Static (a live wire), Fire, Inferno, Seed, Lantern, Knife, Gauntlet, Lotus,
	Gone (the outline a teleport leaves), HeartBolt and HeartBurst (a clockwork heart let go).
	For the ultimates: Claw (three rakes), XSlash, Seal (a square stamp), Bolt (zigzag lightning), Spikes (rising
	from the floor: ice or roots), Crack (a floor crack with chips), Hand (an open hand).

	Hits, one shape each: HitLight, HitHeavy, HitCounter, HitBlock, HitPerfect, HitGrab. On the floor: DashDust, JumpDust, LandRing.
	PixelFx.Trail(shape, style) -> the name of that swing in a weapon's own look (FxConfig.Trails)

	PixelFx.Play(host, shape, color, opts) -> fx   host = a GuiObject or BillboardGui the effect fills
	    opts: Mirror (face left), Fps (default 20), Loop, DestroyHost (remove the host when it ends),
	    Canvas (a canvas that stays with its host: FxPool), Done (called when it ends)
	PixelFx.Canvas(cells) -> a canvas with its pixels made ahead of time; every other effect borrows one from a shelf and
	    gives it back, so nothing is created in a fight
	PixelFx.Print(canvas, text) -> w, h   a number in outlined pixel digits
	PixelFx.Runs(shape, frame) -> { { X, Y, Len, Shade } }   PixelFx.Frames(shape) -> count
	PixelFx.Step(now)   advance every effect; call every frame
	PixelFx.Stop(fx)
]]
local FxConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Duels"):WaitForChild("FxConfig"))

local PixelFx = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(20, 13, 28)
local MAX_LIVE = 14 -- effects at once (the oldest is dropped), so a flurry stays cheap on phones

local function slashRule(span, rOut, cx, thick, look)
	thick *= look and look.Thick or 1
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
		if look and f < 5 then -- (the last frame is nearly gone as it is)
			local arc = a + span -- degrees from the top of the arc
			if look.Wave then
				d += math.abs((arc / 7) % 2 - 1) * look.Wave - look.Wave
			end
			if look.Dash and arc % look.Dash[1] > look.Dash[1] * look.Dash[2] then
				return 0
			end
			if look.Bands and d % look.Bands[1] > look.Bands[1] - look.Bands[2] then
				return 0
			end
			if look.Rag and d > t * 0.45 and (x * 7 + y * 13 + (x * y) % 5) % 4 < 2 then
				return 0
			end
		end
		if d < 0 or d > t then
			return 0
		end
		if f >= 4 and d > 1 and y % 2 == 0 then -- (it goes in lines, not in a checkerboard: a fifth of the pieces to draw)
			return 0
		end
		if f == 5 and y % 4 ~= 1 then
			return 0
		end
		if d < 1 then
			return f >= 4 and 3 or 4
		elseif d < 2 then
			return 3
		elseif d < t - 0.8 then
			return look and look.Pale and 3 or 2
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

-- a vine thrown out from the hand on the left, a wooden crook on its end: out in two frames, taut, then wound back in
local function vineHook(u, v, f, x, y)
	local tip = ({ -14, 30, 30, 8, -14 })[f]
	local wave = ({ 3, 2, 0.6, 1.2, 2.4 })[f]
	local du, dv = u - tip, v + 1
	local r = math.sqrt(du * du + dv * dv)
	if r <= 6.5 and r >= 3 and not (du < -1 and dv > 1) then -- (the crook, open at the bottom towards him)
		return r > 5.7 and 1 or r > 4.4 and 2 or 3
	end
	if u > tip - 3 or u < -37 then
		return 0
	end
	local line = math.sin(u * 0.27 + f * 1.7) * wave
	local d = math.abs(v - line)
	if d < 1.9 then
		return v < line and d < 1.1 and 3 or d < 1.2 and 2 or 1
	end
	local k = math.floor((u + 40) / 9) -- leaves, one up, one down
	local lu = (u + 40) % 9 - 4
	local lv = (v - line) * (k % 2 == 0 and 1 or -1)
	if lv > 0 and lv < 5.4 and math.abs(lu + lv * 0.4 - 1.4) < 1.9 - math.abs(lv - 3) * 0.55 then
		return lv < 3 and 2 or 3
	end
	return 0
end

-- WORLDROOT's tree, in two pieces so wood and leaves keep their own colours. The floor is the bottom row.
-- Frames: the floor lifts, the trunk shoots up, the crown opens, it stands (twice), it goes
local TREE_TOP = { 6, 30, 38, 38, 38, 38 }
local function trunk(u, v, f, x, y)
	local up = 28 - v
	local top = TREE_TOP[f]
	if up > top or (f == 6 and (x // 2 + y // 2) % 2 == 0) then
		return 0
	end
	local a = math.abs(u - math.sin(up * 0.12) * 1.5)
	local w = 4.6 + 13 * math.exp(-up / 3.2) + 1.2 * math.exp(-up / 12)
	if f <= 2 then
		w *= math.clamp((top - up) / 8, 0.12, 1)
	elseif up > 20 then -- two great branches into the crown
		w = math.max(2.4, w - (up - 20) * 0.2)
		local b = math.abs(a - (up - 20) * 0.85)
		if b < 2.2 then
			return b < 1 and 2 or 1
		end
	end
	if a > w then
		return 0
	end
	if up < 5 and a > 7 and math.floor(a / 3) % 2 == 1 and up > 1.5 then
		return 0 -- (gaps between the roots)
	end
	return a > w - 1.2 and 1 or u < -w * 0.5 and 3 or (math.floor(up / 6) % 2 == 0 and math.abs(u - w * 0.3) < 0.9) and 1 or 2
end
local CROWN = { { 0, -14, 12 }, { -15, -8, 9 }, { 15, -8, 9 }, { -9, -19, 8.5 }, { 9, -20, 8.5 } }
local function crown(u, v, f, x, y)
	local grow = ({ 0, 0.34, 0.85, 1, 1.03, 1 })[f]
	if grow == 0 then -- leaves thrown up by the lifting floor
		return (v > 16 and (math.floor(u / 2) * 5 + math.floor(v / 2) * 3) % 19 == 0) and 3 or 0
	end
	if f == 6 and (x // 2 + y // 2) % 2 == 0 then
		return 0
	end
	local best = 0
	for _, c in ipairs(CROWN) do
		local cu, cv, r = c[1] * grow, c[2] + (1 - grow) * 14, c[3] * grow
		local a = math.atan2(v - cv, u - cu)
		local edge = r + math.sin(a * 7 + c[1]) * 0.9
		local d = math.sqrt((u - cu) ^ 2 + (v - cv) ^ 2)
		if d <= edge then
			local lit = math.sqrt((u - cu + r * 0.3) ^ 2 + (v - cv + r * 0.35) ^ 2)
			best = math.max(best, lit < r * 0.62 and (u // 3 + v // 2 * 2) % 5 < 2 and 3 or d < edge - 1.3 and 2 or 1)
		end
	end
	if best == 0 and f >= 3 and v > -4 and v < 24 and math.abs(u) < 24 and (math.floor(u / 2) * 7 + math.floor(v / 2 - f) * 5) % 41 == 0 then
		return 2 -- leaves drifting down
	end
	return best
end

-- DAWNBREAKER's sun: half a disc coming up out of the floor (the bottom row), its rays turning a little as it climbs
local RISE = { 0.35, 0.75, 1, 1.06, 1.1, 1.12 }
local function sunrise(u, v, f, x, y)
	local up = 28 - v
	if up < 0 or (f == 6 and (x // 2 + y // 2) % 2 == 0) then
		return 0
	end
	local r, k = math.sqrt(u * u + up * up), RISE[f]
	local disc = 17 * k
	if r <= disc then
		return r > disc - 1.4 and 2 or r > disc * 0.62 and (f == 5 and (x + y) % 2 == 0 and 2 or 3) or 4
	end
	if f == 1 or r < disc + 2.5 then
		return 0
	end
	local a = (math.atan2(up, u) / math.pi * 12 + f * 0.12) % 1
	local n = math.floor(math.atan2(up, u) / math.pi * 12 + f * 0.12)
	local far = disc + (n % 2 == 0 and 21 or 12) * (f == 2 and 0.5 or 1)
	if r > far or (f >= 5 and r < disc + 7) then
		return 0
	end
	local w = 0.30 * (1 - (r - disc) / (far - disc) * 0.85)
	return math.abs(a - 0.5) < w and (math.abs(a - 0.5) < w * 0.45 and 3 or 2) or 0
end

-- BREAK THE GATE: a temple gate as tall as a house, on the floor (the bottom row). Its stones rise out of the ground while
-- the doors run in from the pillars, meet in the middle and stay shut; the frame and the doors are two shapes, two colours
local SUNK, OPEN = { 30, 9, 0 }, { 17, 7, 0 } -- how far it is still in the ground, how far each door is still open
local function gateFrame(u, v, f)
	local up, au = 28 - v + (SUNK[f] or 0), math.abs(u)
	if up > 55 then
		return 0
	elseif up > 50 then -- the roof stone, its ends turned up
		return (up < 53.5 or au > 17) and au < 27.6 and (up < 51.5 and 1 or 3) or 0
	elseif up > 44 then -- the beam
		return au < 25 and (up < 45.5 and 1 or au % 9 < 1 and 1 or 2) or 0
	elseif up > 40 and au < 19 then -- the smaller beam under it
		return up < 41.5 and 1 or 2
	end
	if au < 19 or au > 25 then
		return 0
	end
	return (au < 20 or au > 24 or up % 9 < 1) and 1 or u > 0 and au > 22.5 and 3 or 2
end
local function gateDoors(u, v, f)
	local up, au = 28 - v, math.abs(u)
	local leaf = au - (OPEN[f] or 0) -- 0 = the edge where the two doors meet
	if up > 40 - (SUNK[f] or 0) or leaf < 0 or au >= 19 then
		return 0
	end
	if (up > 8 and up < 12) or (up > 29 and up < 33) then -- iron bands and their studs
		return leaf % 6 < 1.5 and 4 or 1
	elseif up > 17 and up < 24 and leaf > 2 and leaf < 7 and math.abs(math.sqrt((leaf - 4.5) ^ 2 + (up - 20.5) ^ 2) - 2.4) < 0.8 then
		return 4 -- the rings
	end
	return (leaf < 1 or math.abs(leaf - 10) < 0.6) and 1 or leaf < 2 and 3 or 2
end
-- ...and what is left of it: pieces thrown out from where the hammer hit, turning, then falling
local STONES = { { -19, 47, -9, 7, 7, 4 }, { -6, 49, -4, 11, 7, 4 }, { 8, 49, 5, 10, 7, 4 }, { 21, 46, 9, 8, 7, 4 }, { -22, 27, -8, 3, 4, 7 }, { 22, 27, 9, 3, 4, 7 }, { -22, 9, -7, 1, 4, 7 }, { 22, 9, 7, 1, 4, 7 } }
local PLANKS = { { -14, 31, -7, 8, 4, 9 }, { -5, 33, -3, 11, 4, 9 }, { 5, 31, 4, 10, 4, 9 }, { 14, 33, 8, 7, 4, 9 }, { -13, 11, -8, 4, 4, 9 }, { -4, 11, -5, 5, 4, 9 }, { 5, 11, 6, 6, 4, 9 }, { 13, 11, 9, 4, 4, 9 } }
local function pieces(list, grain)
	return function(u, v, f, x, y)
		local up, t = 36 - v, (f - 1) * 0.55 -- (a wider grid than the gate's: the pieces fly out of it)
		for i, p in ipairs(list) do
			if f < 5 or (i + f) % 2 == 0 then
				local high = math.max(p[2] + p[4] * t - 6.5 * t * t, 2)
				local du, dv = u - p[1] - p[3] * t, up - high
				local a = (i % 2 == 0 and 1 or -1) * t * 0.75
				local s, l = du * math.cos(a) + dv * math.sin(a), dv * math.cos(a) - du * math.sin(a)
				local w, h = p[5], p[6]
				if math.abs(s) <= w and math.abs(l) <= h then
					return (math.abs(s) > w - 1 or math.abs(l) > h - 1) and 1 or f == 1 and 4 or grain and math.abs(s) < 0.6 and 3 or l > 0 and 3 or 2
				end
			end
		end
		return 0
	end
end

-- feathers knocked loose: out from the middle, then drifting down
local PLUMES = { { 0.3, 1, 0.5 }, { 1.2, 0.8, -0.6 }, { 2.1, 1.05, 0.9 }, { 2.9, 0.75, -0.2 }, { 3.7, 0.95, 0.7 }, { 4.6, 0.7, -0.9 }, { 5.5, 0.9, 0.2 } }
local function feathers(u, v, f, x, y)
	local go = ({ 5, 9, 12, 13.5, 14.5 })[f]
	for i, p in ipairs(PLUMES) do
		if f < 5 or i % 2 == 1 then
			local du = u - math.cos(p[1]) * go * p[2]
			local dv = v - math.sin(p[1]) * go * p[2] * 0.8 - (f - 1) * (f - 1) * 0.35
			local t = p[3] + f * 0.25 * (i % 2 == 0 and 1 or -1)
			local a, b = du * math.cos(t) + dv * math.sin(t), dv * math.cos(t) - du * math.sin(t)
			if math.abs(a) <= 3.4 and math.abs(b) <= 1.5 * (1 - math.abs(a) / 4.4) then
				return b > 0.55 and 2 or a > 2 and 3 or 4
			end
		end
	end
	return 0
end

-- a wall of ice blocks with a crystal top; loops with a glint running over it
-- HEIRLOOM's cleaver, point first out of the sky into the floor (the bottom row): his grandmother's, wrapped and notched.
-- Frames: the point comes into view, half way, it hits, it stands (twice), it goes
local FALL = { 44, 18, 0, 0, 0, 0 }
local function cleaver(u, v, f, x, y)
	local up = 28 - v - FALL[f] + 5 -- (5 of its rows are in the ground)
	if up < 0 or (f == 6 and (x // 2 + y // 2) % 2 == 0) then
		return 0
	end
	if f <= 2 and v < -10 and math.abs(u) > 3 and math.abs(u) < 9 and (x * 5 + 2) % 7 < 2 and up > 38 then
		return 3 -- (the air torn behind it)
	end
	if up >= 52 then -- the pommel
		return up < 57 and math.abs(u) <= 3 and ((up == 56 or math.abs(u) >= 2.5) and 1 or 2) or 0
	elseif up >= 41 then -- the grip, wound in cloth, one end of it loose
		if math.abs(u) <= 2 then
			return math.floor((up + u) / 2) % 3 == 0 and 3 or 1
		end
		return (up > 44 and up < 51 and u > 2 and u < 9 and math.abs(up - 50 + (u - 2) * 0.8) < 1.3) and 3 or 0
	elseif up >= 37 then -- the guard
		return math.abs(u) <= 11 and ((up == 37 or up == 40 or math.abs(u) > 10) and 1 or 2) or 0
	end
	local back = -7 -- the straight spine on the left, the belly of the blade on the right, both running to the point
	local edge = 8 + 2.5 * math.sin(math.clamp(up, 0, 30) / 30 * math.pi)
	if up < 15 then
		edge = back + 1 + (edge - back - 1) * math.sqrt(up / 15)
	end
	if u < back or u > edge then
		return 0
	end
	if u > edge - 2.5 and (up == 24 or up == 25 or up == 13) then
		return 0 -- (notches)
	end
	if u < back + 1 or up == 36 then
		return 1
	elseif u > edge - 3 then
		return u > edge - 1.3 and 4 or 3
	end
	local band = (up - u * 0.6) % 12 -- the cloth marks across it
	return up > 12 and up < 34 and band < 1.6 and 3 or 2
end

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

-- flames standing on the floor (the bottom row): tongues that lick up and lean, w wide each way and h high
local function flames(u, v, f, w, h)
	local up = 12.5 - v
	local edge = 1 - (u / w) ^ 2
	if up < 0 or edge <= 0 then
		return 0
	end
	local lean = u + math.sin(up * 0.5 + f * 1.57) * up * 0.12
	local tongue = 0.62 + 0.3 * math.sin(lean * 1.15 + f * 1.57) + 0.16 * math.sin(lean * 2.3 - f * 3.14)
	local top = h * math.sqrt(edge) * tongue
	if up > top then
		-- a spark now and then, let go over the tips
		return (up < top + 4 and (math.floor(u) * 7 + math.floor(up) * 5 + f * 3) % 23 == 0) and 3 or 0
	end
	local d = up / top
	return d > 0.86 and 1 or d > 0.5 and 2 or (d > 0.16 or up > 2.2) and 3 or 4
end
local function fire(u, v, f)
	return flames(u, v, f, 12.5, 12)
end
-- the same fire going up all at once, and out
local function inferno(u, v, f, x, y)
	local s = flames(u, v, f, ({ 6, 9, 11, 11, 9 })[f], ({ 10, 22, 27, 22, 12 })[f])
	return (f == 5 and (x + y) % 2 == 0) and 0 or s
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

-- a gauntlet flying knuckles first, fire coming out of its back (f = the flame's flicker)
local function gauntlet(u, v, f)
	if u >= 0 and u < 8 and math.abs(v) < 5 then -- the fist: four fingers, a thumb across them
		if u > 7 and math.abs(v) > 4 then
			return 0
		end
		if u > 6.9 or math.abs(v) > 4 or u < 1 then
			return 1
		end
		return u > 4 and math.abs(v % 2.5) < 0.9 and 1 or (v < -2 and 4 or v < 1.5 and 3 or 2)
	end
	if u >= -5 and u < 0 and math.abs(v) < 3.9 then -- the cuff, with a band round it
		return (math.abs(v) > 2.9 or (u > -3 and u < -1.8)) and 1 or v < -1 and 3 or 2
	end
	local long = 4 + (f % 2) * 2.5
	if u < -5 and u > -5 - long then
		local w = 2.8 * (1 - (-5 - u) / long)
		return math.abs(v) < w * 0.5 and 4 or math.abs(v) < w + 0.3 and 3 or 0
	end
	return 0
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

-- a heart (1 = its edge, less = inside), about r across from the middle
local function heartAt(u, v, r)
	local x, y = u / r, -v / r + 0.12
	local q = x * x + y * y - 0.72
	return q * q * q - x * x * y * y * y
end
-- the blast from ODETTE's clockwork heart: a white-hot heart with two torn tails of light behind it
local function heartBolt(u, v, f, x, y)
	local h = u - 5
	if heartAt(h, v, 6.4 + (f % 2) * 0.5) <= 0 then
		return heartAt(h, v, 3.4) <= 0 and 4 or heartAt(h, v, 5) <= 0 and 3 or 2
	end
	local tail = (5 - u) / 19 -- 0 at the heart, 1 at the end
	if tail > 0 and tail < 1 then
		local w = (1 - tail) * 5.6 + ((x + f * 2) % 4 < 2 and 0.9 or -0.7)
		local d = math.abs(v)
		if d < w and not (tail > 0.45 and (x + y + f) % 3 == 0) then
			return d < w * 0.35 and tail < 0.6 and 4 or d < w * 0.7 and 3 or 2
		end
	end
	return 0
end
-- and where it lands: the heart's outline flying open, with sparks at eight points
local function heartBurst(u, v, f, x, y)
	local r = ({ 7, 11, 14.5, 16.5, 17.5 })[f]
	local thick = ({ 0, 0.55, 0.72, 0.84, 0.92 })[f]
	if heartAt(u, v, r) <= 0 then
		if f == 1 or heartAt(u, v, r * thick) > 0 then
			if f == 5 and (x + y) % 2 == 0 then
				return 0
			end
			return f <= 2 and 4 or heartAt(u, v, r * (thick + 1) / 2) > 0 and 2 or 3
		end
		return 0
	end
	local d, a = math.sqrt(u * u + v * v), math.deg(math.atan2(v, u)) % 45
	if f >= 2 and f <= 4 and d > r * 1.02 and d < r * 1.02 + 4 and math.abs(a - 22.5) < 5 then
		return f == 2 and 4 or 3
	end
	return 0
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

-- THE HITS, each its own shape (FxConfig.Hits)
local function hitLight(u, v, f, x, y) -- a small four-point glint
	local a, b = math.abs(u), math.abs(v)
	local R = ({ 3, 7, 9, 10 })[f]
	local inner = ({ 0, 0, 2.5, 6 })[f]
	local far = math.max(a, b)
	if far > R or far < inner or math.min(a, b) > math.max(0.6, (R - far) * 0.28) then
		return 0
	end
	return f <= 2 and (far < R * 0.5 and 4 or 3) or (far > R - 2 and 2 or 3)
end
local function hitHeavy(u, v, f, x, y) -- a thick, uneven eight-point blast with a hot core
	local r, a = math.sqrt(u * u + v * v), math.deg(math.atan2(v, u))
	local k = (a + 360 + 11) % 45 / 45 -- 0..1 inside one point
	local n = math.floor(((a + 371) % 360) / 45)
	local reach = ({ 6, 13, 16, 17, 18 })[f] * (n % 2 == 0 and 1 or 0.62)
	local edge = reach * (1 - math.abs(k * 2 - 1)) ^ 0.7 + ({ 3, 5, 3, 0, 0 })[f]
	local hole = ({ 0, 0, 4, 9, 13 })[f]
	if r > edge or r < hole then
		return 0
	end
	if f == 5 and y % 3 ~= 0 then
		return 0
	end
	local q = r / math.max(edge, 1)
	return q < 0.45 and 4 or q < 0.7 and 3 or q < 0.9 and 2 or 1
end
local function hitCounter(u, v, f, x, y) -- a broken red cross in a cracked ring
	local r = math.sqrt(u * u + v * v)
	local d1, d2 = math.abs(u - v) * 0.707, math.abs(u + v) * 0.707
	local R = ({ 5, 12, 15, 17, 18 })[f]
	local w = ({ 2.4, 2.2, 1.6, 1.1, 0.7 })[f]
	if r <= R and r >= ({ 0, 0, 3, 8, 13 })[f] and math.min(d1, d2) <= w * (1 - r / (R + 4)) + 0.4 then
		return math.min(d1, d2) < w * 0.4 and 4 or 3
	end
	local ringAt = ({ 0, 8, 12, 14, 15.5 })[f]
	local seg = math.floor((math.deg(math.atan2(v, u)) + 360) / 30) % 2
	if f >= 2 and math.abs(r - ringAt) < (f >= 4 and 0.6 or 1.1) and seg == 0 then
		return f >= 4 and 1 or 2
	end
	return 0
end
local function hitBlock(u, v, f, x, y) -- a curved guard plate, breaking into chips
	local cx = -9
	local r = math.sqrt((u - cx) ^ 2 + v * v)
	local a = math.deg(math.atan2(v, u - cx))
	local R = ({ 11, 12, 13, 14 })[f]
	local d = R - r
	if math.abs(a) > ({ 34, 44, 46, 46 })[f] or d < 0 or d > ({ 3.4, 2.8, 2, 1.2 })[f] then
		return 0
	end
	if f >= 3 and math.floor((a + 50) / 12) % 2 == 0 then
		return 0
	end
	return d < 1 and 4 or d < 2 and 3 or 2
end
local function hitPerfect(u, v, f, x, y) -- a hard diamond with a second one opening inside it
	local m = math.abs(u) * 1.15 + math.abs(v)
	local R = ({ 5, 11, 15, 17, 18 })[f]
	if m > R then
		return 0
	end
	if m > R - ({ 5, 2.6, 2, 1.4, 1 })[f] then
		return f <= 3 and 4 or 3
	end
	local R2 = R - ({ 9, 5, 5, 5, 5 })[f]
	if m < R2 and m > R2 - 1.5 and f < 5 then
		return 2
	end
	return (math.abs(u) < 0.6 or math.abs(v) < 0.6) and f <= 3 and 3 or 0
end
local function hitGrab(u, v, f, x, y) -- four corners snapping shut
	local a, b = math.abs(u), math.abs(v)
	local R = ({ 13, 9, 7, 7, 8 })[f]
	local arm = ({ 5, 5, 6, 4, 2 })[f]
	local onX, onY = a <= R and a > R - 2, b <= R and b > R - 2
	if (onX and b <= R and b > R - arm) or (onY and a <= R and a > R - arm) then
		return f == 3 and 4 or f <= 3 and 3 or 2
	end
	return 0
end
-- ON THE FLOOR (the middle of the bottom row is the feet)
local function blob(u, v, cx, cy, r)
	local d = math.sqrt((u - cx) ^ 2 + (v - cy) ^ 2)
	return d <= r and (d < r * 0.5 and v < cy and 3 or d < r * 0.82 and 2 or 1) or 0
end
local function firstOf(...)
	for i = 1, select("#", ...) do
		local s = select(i, ...)
		if s > 0 then
			return s
		end
	end
	return 0
end
local function dashDust(u, v, f, x, y) -- kicked up behind a dash (it runs to the left)
	local t = f / 5
	if f == 5 and (x + y) % 2 == 0 then
		return 0
	end
	return firstOf(blob(u, v, 6 - 9 * t, 11.5 - 1 * t, 3.4 * (1.1 - t * 0.7)), blob(u, v, 7 - 15 * t, 11.5 - 3 * t, 3 * (1.15 - t * 0.7)),
		blob(u, v, 8 - 21 * t, 12.4 - 2 * t, 2.3 * (1.2 - t * 0.7)), (f <= 3 and math.abs(v - 9) < 0.6 and u < 6 - 6 * t and u > 0 - 16 * t) and 2 or 0)
end
local function jumpDust(u, v, f, x, y) -- pushed out to both sides
	local t = f / 4
	if f == 4 and (x + y) % 2 == 0 then
		return 0
	end
	local s = math.abs(u)
	return firstOf(blob(s, v, 2 + 9 * t, 10.2 - 1.5 * t, 3.1 * (1.1 - t * 0.65)), blob(s, v, 1 + 5 * t, 11.4, 2.4 * (1.1 - t * 0.6)))
end
local function landRing(u, v, f, x, y) -- a flat ring opening along the floor, with a puff at each end
	local R = ({ 4, 8, 12, 15, 17 })[f]
	local fv = (v - 8.5) * 3.2
	local r = math.sqrt(u * u + fv * fv)
	local d = R - r
	if v > 5.5 and v < 11.6 and d >= 0 and d < ({ 3.4, 3, 2.4, 1.8, 1.2 })[f] and not (f >= 4 and (x + y) % 2 == 0) then
		return d < 1.2 and 3 or 2
	end
	return f < 5 and blob(math.abs(u), v, R, 8.5 - f * 0.7, 2.6 - f * 0.4) or 0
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
	VineHook = { N = 76, Frames = 5, Rule = vineHook },
	Trunk = { N = 56, Frames = 6, Rule = trunk },
	Crown = { N = 56, Frames = 6, Rule = crown },
	Cleaver = { N = 56, Frames = 6, Rule = cleaver },
	Sunrise = { N = 56, Frames = 6, Rule = sunrise },
	GateFrame = { N = 56, Frames = 11, Rule = gateFrame }, GateDoors = { N = 56, Frames = 11, Rule = gateDoors }, -- (shut from the third frame on)
	Stones = { N = 72, Frames = 6, Rule = pieces(STONES) }, Planks = { N = 72, Frames = 6, Rule = pieces(PLANKS, true) },
	Feathers = { N = 36, Frames = 5, Rule = feathers },
	Wall = { N = 28, Frames = 4, Rule = wall },
	Puddle = { N = 28, Zoom = 1.1, Frames = 4, Rule = puddle },
	Static = { N = 24, Frames = 4, Rule = static },
	Fire = { N = 26, Frames = 4, Rule = fire },
	Inferno = { N = 28, Zoom = 1.1, Frames = 5, Rule = inferno },
	Seed = { N = 12, Frames = 4, Rule = seed },
	Lantern = { N = 14, Frames = 4, Rule = lantern },
	Knife = { N = 16, Frames = 1, Rule = knife },
	Gauntlet = { N = 24, Frames = 4, Rule = gauntlet },
	Lotus = { N = 30, Zoom = 1.2, Frames = 5, Rule = lotus },
	Gone = { N = 28, Frames = 5, Rule = gone },
	HeartBolt = { N = 32, Frames = 4, Rule = heartBolt }, HeartBurst = { N = 46, Frames = 5, Rule = heartBurst },
	-- the hits and the floor (big: they stand BEHIND the fighters, so what reads is what flares out round them). Foot: how
	-- far under the middle the floor is, in the rule's own units
	RingBig = { N = 80, Zoom = 3.3, Frames = 5, Rule = function(u, v, f, x, y) -- (thins out in lines)
		if f >= 4 and y % 3 ~= 0 then
			return 0
		end
		return ring(u, v, f, 1, 0)
	end },
	HitLight = { N = 56, Zoom = 2.7, Frames = 4, Rule = hitLight },
	HitHeavy = { N = 84, Zoom = 2.2, Frames = 5, Rule = function(u, v, f, x, y) -- (big, so in two shades: half the pieces)
		local s = hitHeavy(u, v, f, x, y)
		return s >= 3 and 4 or s > 0 and 2 or 0
	end },
	HitCounter = { N = 86, Zoom = 2.3, Frames = 5, Rule = hitCounter },
	HitBlock = { N = 64, Zoom = 2.9, Frames = 4, Rule = hitBlock },
	HitPerfect = { N = 80, Zoom = 2.1, Frames = 5, Rule = hitPerfect },
	HitGrab = { N = 62, Zoom = 2.3, Frames = 5, Rule = hitGrab },
	DashDust = { N = 42, Zoom = 1.5, Foot = 13, Frames = 5, Rule = dashDust },
	JumpDust = { N = 40, Zoom = 1.5, Foot = 12.4, Frames = 4, Rule = jumpDust },
	LandRing = { N = 54, Zoom = 1.5, Foot = 9.2, Frames = 5, Rule = landRing },
}
-- every swing in every weapon's own look: "Slash:Claw"
do
	local SWINGS = { Slash = { 52, 14.5, -4.5, 4.6 }, SlashUp = { 52, 14.5, -4.5, 4.6 }, SlashDown = { 52, 14.5, -4.5, 4.6 }, SlashBig = { 56, 20, -6, 6 }, Sweep = { 60, 17, -5, 4.2 } }
	for name, a in pairs(SWINGS) do
		for style, look in pairs(FxConfig.Trails) do
			local s = table.clone(PixelFx.Shapes[name])
			s.Rule = slashRule(a[1], a[2], a[3], a[4], look)
			s.N, s.Zoom = math.floor(s.N * 0.7) * 2, s.Zoom * 1.4
			PixelFx.Shapes[name .. ":" .. style] = s
		end
	end
end
-- the hits' cores: the same shapes small, drawn in front, where the blow lands
for name, n in pairs({ HitLight = 22, HitHeavy = 34, HitCounter = 36, HitBlock = 28, HitPerfect = 32, HitGrab = 28 }) do
	local s = table.clone(PixelFx.Shapes[name])
	s.Zoom = s.Zoom * n / s.N
	s.N = n
	s.Rule = name == "HitHeavy" and hitHeavy or s.Rule
	PixelFx.Shapes[name .. "Core"] = s
end
function PixelFx.Trail(shape, style)
	local name = shape .. ":" .. tostring(style)
	return PixelFx.Shapes[name] and name or shape
end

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
local shelf = {} -- canvases waiting for the next effect

local function cell(canvas)
	local p = Instance.new("Frame")
	p.BorderSizePixel = 0
	p.ZIndex = canvas.Box.ZIndex
	p.Visible = false
	p.Parent = canvas.Box
	table.insert(canvas.Pool, p)
	return p
end
function PixelFx.Canvas(cells)
	local box = Instance.new("Frame")
	box.Name = "PixelFx"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	local canvas = { Box = box, Pool = {} }
	for _ = 1, cells or 0 do
		cell(canvas)
	end
	return canvas
end
PixelFx.Cell = cell
local function lend(z, need) -- the canvas with the closest number of pixels to what is wanted
	local best
	for i, c in ipairs(shelf) do
		local off = math.abs(#c.Pool - need)
		if not best or off < best[2] then
			best = { i, off }
		end
	end
	local canvas = best and table.remove(shelf, best[1]) or PixelFx.Canvas(0)
	if canvas.Box.ZIndex ~= z then
		canvas.Box.ZIndex = z
		for _, p in ipairs(canvas.Pool) do
			p.ZIndex = z
		end
	end
	return canvas
end
local function giveBack(canvas)
	for _, p in ipairs(canvas.Pool) do
		p.Visible = false
	end
	canvas.Box.Parent = nil
	canvas.Box.Size, canvas.Box.Position, canvas.Box.AnchorPoint = UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0)
	table.insert(shelf, canvas)
end

local function draw(fx, f)
	local s = PixelFx.Shapes[fx.Shape]
	local N = s.N
	local runs = PixelFx.Runs(fx.Shape, f)
	for i, r in ipairs(runs) do
		local p = fx.Pool[i]
		if not p then
			p = cell(fx.Canvas)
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
	if fx.Kept then
		fx.Box.Visible = false
	elseif fx.Box.Parent then
		giveBack(fx.Canvas)
	end
	if fx.DestroyHost and fx.Host then
		fx.Host:Destroy()
	end
	for i, other in ipairs(live) do
		if other == fx then
			table.remove(live, i)
			break
		end
	end
	if fx.Done then
		fx.Done(fx)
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
	local canvas = opts.Canvas or lend(opts.ZIndex or 1, #PixelFx.Runs(shape, math.min(2, PixelFx.Shapes[shape].Frames)))
	local box = canvas.Box
	if not opts.Canvas then
		box.Parent = host
	end
	box.Visible = true
	local fx = {
		Host = host, Box = box, Canvas = canvas, Kept = opts.Canvas ~= nil, Shape = shape, Color = color or WHITE, Mirror = opts.Mirror, Fps = opts.Fps or 20,
		Loop = opts.Loop, DestroyHost = opts.DestroyHost, T0 = os.clock(), Pool = canvas.Pool, ZIndex = opts.ZIndex or 1, Done = opts.Done,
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

-- NUMBERS in 5 x 7 pixel digits, two pixels thick strokes, with a dark outline
local FONT = {
	["0"] = "01110 11011 11011 11011 11011 11011 01110", ["1"] = "00110 01110 00110 00110 00110 00110 01111", ["2"] = "01110 11011 00011 00110 01100 11000 11111",
	["3"] = "11110 00011 00011 01110 00011 00011 11110", ["4"] = "00011 00111 01111 11011 11111 00011 00011", ["5"] = "11111 11000 11110 00011 00011 11011 01110",
	["6"] = "01110 11000 11110 11011 11011 11011 01110", ["7"] = "11111 00011 00110 00110 01100 01100 01100", ["8"] = "01110 11011 11011 01110 11011 11011 01110",
	["9"] = "01110 11011 11011 11011 01111 00011 01110", ["%"] = "11001 11011 00010 00100 01000 11011 10011",
}
local printed = {}
local function textRuns(text)
	if printed[text] then
		return printed[text]
	end
	local W, H = #text * 6 + 1, 9
	local on = {}
	for i = 1, #text do
		local rows = string.split(FONT[string.sub(text, i, i)] or FONT["0"], " ")
		for y = 1, 7 do
			for x = 1, 5 do
				if string.sub(rows[y], x, x) == "1" then
					on[y * 1000 + (i - 1) * 6 + x] = true
				end
			end
		end
	end
	local runs = { W = W, H = H }
	for y = 0, H - 1 do
		local cur, start = 0, 0
		for x = 0, W do
			local s = 0
			if x < W then
				if on[y * 1000 + x] then
					s = y <= 3 and 3 or 2
				else
					for dy = -1, 1 do
						for dx = -1, 1 do
							s = on[(y + dy) * 1000 + x + dx] and x + dx >= 1 and 5 or s
						end
					end
				end
			end
			if s ~= cur then
				if cur > 0 then
					table.insert(runs, { X = start, Y = y, Len = x - start, Shade = cur })
				end
				cur, start = s, x
			end
		end
	end
	printed[text] = runs
	return runs
end
function PixelFx.Print(canvas, text, color)
	local runs = textRuns(text)
	for i, r in ipairs(runs) do
		local p = canvas.Pool[i] or cell(canvas)
		p.Position, p.Size = UDim2.fromScale(r.X / runs.W, r.Y / runs.H), UDim2.fromScale(r.Len / runs.W, 1 / runs.H)
		p.BackgroundColor3 = r.Shade == 5 and INK or PixelFx.Shade(color, r.Shade)
		p.Visible = true
	end
	for i = #runs + 1, #canvas.Pool do
		canvas.Pool[i].Visible = false
	end
	return runs.W, runs.H
end

function PixelFx.Live()
	return #live
end

return PixelFx
