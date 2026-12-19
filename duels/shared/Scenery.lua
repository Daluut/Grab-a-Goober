--[[
	SCENERY  (ReplicatedStorage.Duels.Scenery)   a stage drawn from shapes, for maps whose atlas is not uploaded
	Each map's Scenery list (Maps/<Id>.lua) names shapes; this module turns them into flat rectangles in art
	pixels, so the stage looks like a place (mountains, a city, a forest, a gate...) instead of colour bands.
	It makes no instances: ArenaView draws the rectangles at full detail behind the fighters, MapSelect draws
	the same rectangles coarser for its previews. The same map always gives the same picture (no randomness).

	Scenery.Rects(map, detail) -> { { Layer = "Sky" | "Mid" | "Floor", X, Y, W, H, Color = {r, g, b}, T, Z }, ... }
	  detail 1 = every pixel column (the arena); 2, 3... = coarser (previews). Z: 0 sky, 1 far, 2 near.
	Rows: Sky rows run from the top of the sky image (the horizon, where the floor starts, is Art.SkyTop);
	Mid rows from the top of the middle layer (its bottom row, Art.Mid[4], is the floor line).

	Shapes (every field but Kind has a default):
	  Disc     { Layer, X, Y, R, Color, Halo }                 a sun or moon (Halo: a soft ring around it)
	  Ridge    { Layer, Base, Height, Freq, Seed, Color, Cap, Down }   mountains / hills / tree lines; Cap tints
	           the peaks (snow); Down hangs it from the top (stalactites)
	  Blocks   { Layer, Base, Min, Max, MinW, MaxW, Gap, Color, Windows, Lit, Seed, Flags }   buildings, towers;
	           Windows = { colours } lights a share (Lit) of them; Flags = colour puts a pennant on each roof
	  Trees    { Layer, Base, Every, H, Color, Shape = "Pine" | "Round", Trunk, Seed }
	  Gate     { Layer, X, Base, W, H, Color, Roof }           two posts and two beams
	  Pagoda   { Layer, X, Base, W, Tiers, Color, Roof, Window }
	  Clouds   { Layer, Base, Count, R, Color, T, Seed }
	  Band     { Layer, Y, H, Color, T }                       a plain strip (haze, a wall, a rope)
	  Panels   { Layer, Every, W, Color, T }                   upright beams across the whole layer
	  Lanterns { Layer, At = { { x, y } }, Color, Rope }       hanging lanterns on strings from the top
]]
local Scenery = {}

local function lerp(a, b, t)
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
Scenery.Lerp = lerp

-- smooth, repeatable bumps in -1..1
local function wave(x, freq, seed)
	return (math.sin(x * freq + seed) + 0.5 * math.sin(x * freq * 2.3 + seed * 1.7) + 0.25 * math.sin(x * freq * 5.1 + seed * 0.3)) / 1.75
end

-- a tiny repeatable random stream (no Random object: shared code, same picture everywhere)
local function stream(seed)
	local s = (seed or 1) * 7919 % 2147483647
	if s == 0 then
		s = 1
	end
	return function(a, b)
		s = s * 16807 % 2147483647
		local u = s / 2147483647
		return a + (b - a) * u
	end
end

function Scenery.Rects(map, detail)
	detail = math.max(1, math.floor(detail or 1))
	local out = {}
	local art, pal = map.Art, map.Palette
	if art.Painted then -- a painted stage waiting for its upload: the layout it is drawn in meanwhile
		art = require(script.Parent:WaitForChild("Maps")).Layout(map)
	end
	local W, SH, MH, FH = art.Sky[3], art.Sky[4], art.Mid[4], art.Floor[4]
	local horizon = art.SkyTop
	local size = { Sky = { W, SH }, Mid = { art.Mid[3], MH }, Floor = { art.Floor[3], FH } }
	local function rect(layer, x, y, w, h, c, t, z)
		local sz = size[layer]
		if not (sz and w > 0 and h > 0) then
			return
		end
		local X, Y = math.floor(x), math.floor(y)
		local Wd, Hd = math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))
		-- pieces wholly off their layer are dropped (the canvas clips the ones that hang over an edge)
		if X < sz[1] and Y < sz[2] and X + Wd > 0 and Y + Hd > 0 then
			table.insert(out, { Layer = layer, X = X, Y = Y, W = Wd, H = Hd, Color = c, T = t or 0, Z = z or 2 })
		end
	end

	-- the sky: a smooth gradient through the palette down to the horizon, then the last colour below it
	local sky = pal.Sky
	local step = 4 * detail
	for y = 0, horizon - 1, step do
		local f = (y / horizon) * (#sky - 2)
		local i = math.min(math.floor(f) + 1, #sky - 2)
		rect("Sky", 0, y, W, math.min(step, horizon - y), lerp(sky[i], sky[i + 1], f - (i - 1)), 0, 0)
	end
	rect("Sky", 0, horizon, W, SH - horizon, sky[#sky], 0, 0)

	for _, e in ipairs(map.Scenery or {}) do
		local L = e.Layer or "Mid"
		local base = e.Base or (L == "Sky" and horizon or MH)
		local c = e.Color or pal.Mid
		local kind = e.Kind
		if kind == "Disc" then
			local x, y, r = e.X or W / 2, e.Y or horizon - 60, e.R or 20
			if e.Halo then
				local hr = r * 1.5
				for dy = -hr, hr, 2 * detail do
					local half = math.sqrt(math.max(hr * hr - dy * dy, 0))
					rect(L, x - half, y + dy, half * 2, 2 * detail, e.Halo, 0.82, 1)
				end
			end
			for dy = -r, r, detail do
				local half = math.floor(math.sqrt(math.max(r * r - dy * dy, 0)))
				rect(L, x - half, y + dy, half * 2, detail, c, e.T or 0, 1)
			end
		elseif kind == "Ridge" then
			local H, freq, seed = e.Height or 40, e.Freq or 0.02, e.Seed or 1
			local col = 3 * detail
			local runX, runH = 0, nil
			local function flush(x)
				if runH and runH > 0 then
					if e.Down then
						rect(L, runX, 0, x - runX, runH, c, e.T or 0, e.Z or 1)
					else
						rect(L, runX, base - runH, x - runX, runH, c, e.T or 0, e.Z or 1)
						if e.Cap and runH > H * 0.78 then
							rect(L, runX, base - runH, x - runX, math.max(2, (runH - H * 0.78) * 0.8), e.Cap, 0, e.Z or 1)
						end
					end
				end
			end
			for x = 0, W, col do
				local h = math.floor(H * (0.55 + 0.45 * wave(x, freq, seed)) / detail + 0.5) * detail
				if h ~= runH then
					flush(x)
					runX, runH = x, h
				end
			end
			flush(W)
		elseif kind == "Blocks" then
			local rnd = stream(e.Seed or 3)
			local x = rnd(-10, 0)
			while x < W do
				local w = math.floor(rnd(e.MinW or 18, e.MaxW or 40))
				local h = math.floor(rnd(e.Min or 30, e.Max or 90))
				rect(L, x, base - h, w, h, c, e.T or 0, e.Z or 2)
				if e.Flags then
					rect(L, x + w / 2, base - h - 12, 1, 12, c, 0, e.Z or 2)
					rect(L, x + w / 2 + 1, base - h - 12, 6, 4, e.Flags, 0, e.Z or 2)
				end
				if e.Windows and detail <= 2 then
					for wy = base - h + 5, base - 8, 7 do
						for wx = x + 4, x + w - 6, 6 do
							if rnd(0, 1) < (e.Lit or 0.25) then
								local wc = e.Windows[math.floor(rnd(1, #e.Windows + 0.999))]
								rect(L, wx, wy, 2, 3, wc, 0, e.Z or 2)
							end
						end
					end
				end
				x += w + math.floor(rnd(e.Gap and e.Gap[1] or 2, e.Gap and e.Gap[2] or 10))
			end
		elseif kind == "Trees" then
			local rnd = stream(e.Seed or 5)
			local every, H = e.Every or 40, e.H or 50
			local x = rnd(0, every)
			while x < W + every do
				local h = H * rnd(0.7, 1.15)
				local trunk = e.Trunk or c
				local th = (e.Shape == "Round") and h * 0.45 or h * 0.22
				rect(L, x - 1, base - th, 3, th, trunk, 0, e.Z or 2)
				if (e.Shape or "Pine") == "Pine" then
					for r = 0, h * 0.82, 2 * detail do
						local wdt = (1 - r / (h * 0.82)) * h * 0.42 + 2
						rect(L, x - wdt / 2, base - h * 0.18 - r - 2 * detail, wdt, 2 * detail, c, 0, e.Z or 2)
					end
				else
					local r = h * 0.34
					local cy = base - h + r
					for dy = -r, r, detail do
						local half = math.sqrt(math.max(r * r - dy * dy, 0))
						rect(L, x - half, cy + dy, half * 2, detail, c, 0, e.Z or 2)
					end
				end
				x += every * rnd(0.7, 1.3)
			end
		elseif kind == "Gate" then
			local x, w, h = e.X or W / 2, e.W or 80, e.H or 90
			local roof = e.Roof or c
			rect(L, x - w / 2, base - h, 6, h, c, 0, e.Z or 2)
			rect(L, x + w / 2 - 6, base - h, 6, h, c, 0, e.Z or 2)
			rect(L, x - w / 2 - 12, base - h - 6, w + 24, 6, roof, 0, e.Z or 2)
			rect(L, x - w / 2 - 6, base - h - 9, w + 12, 3, roof, 0, e.Z or 2)
			rect(L, x - w / 2 - 2, base - h + 12, w + 4, 4, c, 0, e.Z or 2)
		elseif kind == "Pagoda" then
			local x, w, tiers = e.X or W / 2, e.W or 70, e.Tiers or 3
			local roof = e.Roof or c
			local y = base
			for i = 1, tiers do
				local bw = w * (1 - (i - 1) * 0.22)
				local bh = 18 - i * 2
				rect(L, x - bw / 2 + 6, y - bh, bw - 12, bh, c, 0, e.Z or 2)
				if e.Window and detail <= 2 then
					rect(L, x - 3, y - bh + 4, 6, bh - 8, e.Window, 0, e.Z or 2)
				end
				rect(L, x - bw / 2 - 4, y - bh - 4, bw + 8, 4, roof, 0, e.Z or 2)
				rect(L, x - bw / 2 - 8, y - bh - 2, 4, 2, roof, 0, e.Z or 2)
				rect(L, x + bw / 2 + 4, y - bh - 2, 4, 2, roof, 0, e.Z or 2)
				y -= bh + 4
			end
			rect(L, x - 1, y - 14, 2, 14, roof, 0, e.Z or 2)
		elseif kind == "Clouds" then
			local rnd = stream(e.Seed or 9)
			for _ = 1, e.Count or 6 do
				local cx, r = rnd(0, W), (e.R or 16) * rnd(0.7, 1.3)
				for k = -1, 1 do
					local rr = r * (k == 0 and 1 or 0.7)
					local ox = cx + k * r * 0.9
					for dy = -rr, 0, detail do
						local half = math.sqrt(math.max(rr * rr - dy * dy, 0))
						rect(L, ox - half, base + dy, half * 2, detail, c, e.T or 0, e.Z or 1)
					end
				end
			end
		elseif kind == "Band" then
			rect(L, 0, e.Y or base - 4, W, e.H or 4, c, e.T or 0, e.Z or 2)
		elseif kind == "Lanterns" then
			for _, at in ipairs(e.At or {}) do
				local x, y = at[1], at[2]
				rect(L, x, 0, 1, y - 5, e.Rope or c, 0, e.Z or 2)
				rect(L, x - 4, y - 6, 9, 2, e.Rope or c, 0, e.Z or 2)
				rect(L, x - 3, y - 4, 7, 9, c, 0, e.Z or 2)
				rect(L, x - 4, y + 5, 9, 2, e.Rope or c, 0, e.Z or 2)
			end
		elseif kind == "Panels" then
			local every, w = e.Every or 64, e.W or 6
			for x = every / 2, W, every do
				rect(L, x - w / 2, 0, w, L == "Sky" and SH or MH, c, e.T or 0, e.Z or 1)
			end
		end
	end

	-- the floor: a lit top row, tile seams, the edge colour, then a darker underside
	local fl = pal.Floor
	rect("Floor", 0, 0, W, 16, fl[1], 0, 1)
	rect("Floor", 0, 0, W, 2, lerp(fl[1], { 255, 255, 255 }, 0.18), 0, 2)
	for x = 12, W - 1, 24 * detail do
		rect("Floor", x, 3, 1, 12, lerp(fl[1], fl[3], 0.5), 0, 2)
	end
	rect("Floor", 0, 16, W, 4, fl[2], 0, 1)
	rect("Floor", 0, 20, W, FH - 20, fl[3], 0, 1)
	for x = 0, W - 1, 48 * detail do
		rect("Floor", x, 28, 24, 2, lerp(fl[3], { 0, 0, 0 }, 0.25), 0, 2)
	end
	return out
end

return Scenery
