--[[
	ANIME MULTIVERSE RPG  -  SPRITES
	Script type : ModuleScript
	Name        : Sprites         (must be exactly "Sprites")
	Location    : ReplicatedStorage

	Modular pixel-art characters. Instead of drawing every character by hand, every fighter is
	built from layers on one shared skeleton:
	   pose (limb positions)  +  build (body width)  +  hairstyle map  +  palette colours  +  aura
	The result is auto-outlined like hand-made 16-bit sprites, then drawn into a BillboardGui
	using merged horizontal runs (so a 20x24 sprite costs ~60 frames instead of 480).
	To add a hairstyle: add a 10x8 map to Hair below and its name to Config.HairStyles.
	To add an animation: add a pose to Poses (and frames to Anims).
]]

local Sprites = {}

local W, H = 20, 24
Sprites.W, Sprites.H = W, H

-- Hair maps: 10 wide x 8 tall. Map column 0 = shoulder X - 4, row 0 = shoulder Y - 10. Facing right.
local Hair = {
	Spiky = {
		"...#..#...",
		".#.##.##..",
		"#########.",
		".########.",
		"#####..#..",
		".####.....",
		"..###.....",
		"...#......",
	},
	Wild = {
		"..#.#.#...",
		".#######..",
		"#########.",
		"########..",
		"#####.##..",
		"####......",
		".###......",
		"..#.......",
	},
	Long = {
		"..........",
		"...####...",
		"..######..",
		".########.",
		".####..##.",
		".####.....",
		".####.....",
		".####.....",
	},
	Ponytail = {
		"..........",
		"...####...",
		"..######..",
		".#######..",
		"####...#..",
		"###.......",
		"##........",
		"#.........",
	},
	Short = {
		"..........",
		"..........",
		"...####...",
		"..######..",
		"..###...#.",
		"..##......",
		"..........",
		"..........",
	},
	Topknot = {
		"....##....",
		"....##....",
		"...####...",
		"..######..",
		"..###.....",
		"..##......",
		"..........",
		"..........",
	},
	Bald = {},
}
Sprites.HairMaps = Hair

-- Poses: body offset (dx, dy) and limb joints relative to shoulder / hip: { joint, end }.
-- fa = front arm, ba = back arm, fl = front leg, bl = back leg. +x = facing direction, +y = down.
local function P(dx, dy, fa, ba, fl, bl, extra)
	local p = { dx = dx, dy = dy, fa = fa, ba = ba, fl = fl, bl = bl }
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	return p
end
Sprites.Poses = {
	idle1 = P(0, 0, { { 1, 3 }, { 2, 5 } }, { { -1, 3 }, { -2, 5 } }, { { 1, 4 }, { 1, 8 } }, { { -1, 4 }, { -2, 8 } }),
	idle2 = P(0, 1, { { 1, 3 }, { 2, 4 } }, { { -1, 3 }, { -2, 4 } }, { { 1, 3 }, { 1, 7 } }, { { -1, 3 }, { -2, 7 } }),
	run1 = P(1, 0, { { -1, 3 }, { -3, 4 } }, { { 2, 2 }, { 4, 1 } }, { { 2, 4 }, { 4, 8 } }, { { -2, 4 }, { -4, 6 } }),
	run2 = P(1, 1, { { 2, 2 }, { 4, 1 } }, { { -1, 3 }, { -3, 4 } }, { { -1, 4 }, { -3, 7 } }, { { 2, 3 }, { 3, 7 } }),
	jump = P(0, -1, { { 2, -1 }, { 3, -3 } }, { { -2, 1 }, { -3, -1 } }, { { 3, 3 }, { 2, 6 } }, { { 0, 4 }, { -2, 6 } }),
	fall = P(0, 0, { { 2, -2 }, { 3, -4 } }, { { -2, -1 }, { -4, -2 } }, { { 1, 4 }, { 2, 7 } }, { { -1, 3 }, { -3, 6 } }),
	punch1 = P(1, 0, { { 3, 0 }, { 7, 0 } }, { { -1, 2 }, { 0, 3 } }, { { 2, 4 }, { 3, 8 } }, { { -2, 4 }, { -4, 8 } }),
	punch2 = P(1, 0, { { 1, 2 }, { 2, 3 } }, { { 3, 1 }, { 7, 1 } }, { { 2, 4 }, { 3, 8 } }, { { -2, 4 }, { -4, 8 } }),
	kick = P(-1, 0, { { 1, 2 }, { 3, 1 } }, { { -2, 2 }, { -4, 1 } }, { { 4, -1 }, { 8, -1 } }, { { -1, 4 }, { -2, 8 } }),
	heavy = P(1, -1, { { 2, -3 }, { 3, -7 } }, { { -1, 2 }, { 1, 3 } }, { { 2, 3 }, { 3, 8 } }, { { -2, 4 }, { -3, 9 } }),
	block = P(0, 1, { { 3, 1 }, { 2, -2 } }, { { 2, 2 }, { 3, -1 } }, { { 2, 3 }, { 2, 7 } }, { { -2, 3 }, { -2, 7 } }),
	hurt = P(-1, 0, { { -1, -1 }, { -3, -3 } }, { { -2, 0 }, { -4, -2 } }, { { 1, 4 }, { 2, 8 } }, { { -1, 4 }, { -2, 8 } }),
	cast = P(1, 0, { { 3, 1 }, { 6, 1 } }, { { 3, 2 }, { 6, 2 } }, { { 2, 4 }, { 4, 8 } }, { { -2, 4 }, { -4, 8 } }),
	charge = P(0, 1, { { 2, 2 }, { 3, 5 } }, { { -2, 2 }, { -3, 5 } }, { { 2, 3 }, { 3, 7 } }, { { -2, 3 }, { -3, 7 } }),
	dash = P(2, 1, { { -2, 2 }, { -4, 3 } }, { { -3, 1 }, { -5, 2 } }, { { 2, 3 }, { 3, 7 } }, { { -3, 3 }, { -5, 5 } }),
	windup = P(-1, 0, { { -2, 1 }, { -4, 0 } }, { { -2, 2 }, { -3, 4 } }, { { 2, 4 }, { 3, 8 } }, { { -2, 4 }, { -4, 8 } }),
}

-- Animations: list of pose names + frames per second. "loop" plays forever, otherwise holds last frame.
Sprites.Anims = {
	idle = { Frames = { "idle1", "idle2" }, Fps = 2.5, Loop = true },
	run = { Frames = { "run1", "run2" }, Fps = 8, Loop = true },
	jump = { Frames = { "jump" }, Fps = 1 },
	fall = { Frames = { "fall" }, Fps = 1 },
	light1 = { Frames = { "punch1" }, Fps = 1 },
	light2 = { Frames = { "punch2" }, Fps = 1 },
	light3 = { Frames = { "kick" }, Fps = 1 },
	light4 = { Frames = { "punch1" }, Fps = 1 },
	heavy = { Frames = { "windup", "heavy" }, Fps = 9 },
	launcher = { Frames = { "heavy" }, Fps = 1 },
	air = { Frames = { "kick" }, Fps = 1 },
	block = { Frames = { "block" }, Fps = 1 },
	hurt = { Frames = { "hurt" }, Fps = 1 },
	cast = { Frames = { "cast" }, Fps = 1 },
	charge = { Frames = { "charge", "charge" }, Fps = 6, Loop = true },
	dash = { Frames = { "dash" }, Fps = 1 },
	rush = { Frames = { "dash", "punch1" }, Fps = 10 },
	windup = { Frames = { "windup" }, Fps = 1 },
	ko = { Frames = { "hurt" }, Fps = 1 },
}

local function darker(c, f)
	return Color3.new(c.R * f, c.G * f, c.B * f)
end
Sprites.Darker = darker

-- Bresenham line with thickness 2
local function line(grid, x0, y0, x1, y1, col)
	local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
	local sx = x0 < x1 and 1 or -1
	local sy = y0 < y1 and 1 or -1
	local err = dx + dy
	while true do
		for ox = 0, 1 do
			local px, py = x0 + ox, y0
			if px >= 1 and px <= W and py >= 1 and py <= H then
				grid[py][px] = col
			end
		end
		if x0 == x1 and y0 == y1 then
			break
		end
		local e2 = 2 * err
		if e2 >= dy then
			err += dy
			x0 += sx
		end
		if e2 <= dx then
			err += dx
			y0 += sy
		end
	end
end

local function set(grid, x, y, col)
	if x >= 1 and x <= W and y >= 1 and y <= H then
		grid[y][x] = col
	end
end

local function rect(grid, x0, y0, x1, y1, col)
	for y = y0, y1 do
		for x = x0, x1 do
			set(grid, x, y, col)
		end
	end
end

local function limb(grid, ox, oy, def, upper, lower, tip)
	local jx, jy = ox + def[1][1], oy + def[1][2]
	local ex, ey = ox + def[2][1], oy + def[2][2]
	line(grid, ox, oy, jx, jy, upper)
	line(grid, jx, jy, ex, ey, lower)
	if tip then
		set(grid, ex, ey, tip)
		set(grid, ex + 1, ey, tip)
	end
end

--[[ colours: table with Skin, Hair, Eye, Outfit, Outfit2, Accent, Outline (Color3s); look.Hair = style name,
     look.Build = 1..3. Returns grid[y][x] = Color3 | false ]]
function Sprites.Build(colors, hairStyle, build, poseName)
	local pose = Sprites.Poses[poseName] or Sprites.Poses.idle1
	local grid = table.create(H)
	for y = 1, H do
		grid[y] = table.create(W, false)
	end
	local sx, sy = 9 + pose.dx, 10 + pose.dy -- front shoulder
	local hx, hy = sx, 15 + pose.dy -- hip
	local torsoW = (build == 2) and 3 or ((build == 3) and 5 or 4)
	local skin, skinD = colors.Skin, darker(colors.Skin, 0.75)
	local o1, o1D = colors.Outfit, darker(colors.Outfit, 0.7)
	local o2, o2D = colors.Outfit2, darker(colors.Outfit2, 0.7)
	local boots = colors.Accent

	-- back limbs (darker)
	limb(grid, sx - 1, sy, pose.ba, o1D, skinD, skinD)
	limb(grid, hx - 1, hy, pose.bl, o2D, o2D, darker(boots, 0.7))
	-- torso
	local tx0 = sx - math.floor((torsoW - 1) / 2) - 1
	rect(grid, tx0, sy, tx0 + torsoW, hy, o1)
	rect(grid, tx0, hy - 1, tx0 + torsoW, hy - 1, colors.Accent) -- belt
	rect(grid, tx0, hy, tx0 + torsoW, hy, o2)
	-- front leg, then front arm
	limb(grid, hx + 1, hy, pose.fl, o2, o2, boots)
	-- neck + head
	set(grid, sx, sy - 1, skin)
	set(grid, sx + 1, sy - 1, skin)
	rect(grid, sx - 2, sy - 7, sx + 3, sy - 2, skin)
	set(grid, sx + 2, sy - 5, colors.Eye)
	set(grid, sx + 2, sy - 4, colors.Eye)
	set(grid, sx + 3, sy - 5, Color3.new(1, 1, 1))
	-- hair
	local map = Hair[hairStyle]
	if map then
		for r, row in ipairs(map) do
			for c = 1, #row do
				if string.sub(row, c, c) == "#" then
					set(grid, sx - 4 + (c - 1), sy - 10 + (r - 1), colors.Hair)
				end
			end
		end
	end
	limb(grid, sx + 1, sy, pose.fa, o1, skin, skin)

	-- outline pass: empty cells touching a filled cell become outline
	local outline = colors.Outline or Color3.fromRGB(20, 16, 28)
	local out = {}
	for y = 1, H do
		for x = 1, W do
			if not grid[y][x] then
				local n = (y > 1 and grid[y - 1][x]) or (y < H and grid[y + 1][x]) or (x > 1 and grid[y][x - 1]) or (x < W and grid[y][x + 1])
				if n and n ~= outline then
					table.insert(out, { x, y })
				end
			end
		end
	end
	for _, p in ipairs(out) do
		grid[p[2]][p[1]] = outline
	end
	return grid
end

-- Aura: ring of flickering pixels around the silhouette. Returns a new grid (does not modify input).
function Sprites.WithAura(grid, auraColor, seed)
	local rng = Random.new(seed or 1)
	local g = table.create(H)
	for y = 1, H do
		g[y] = table.clone(grid[y])
	end
	local light = auraColor:Lerp(Color3.new(1, 1, 1), 0.45)
	for y = 1, H do
		for x = 1, W do
			if not grid[y][x] then
				local near = false
				for oy = -2, 1 do
					local row = grid[y + oy]
					if row and ((row[x]) or (row[x - 1]) or (row[x + 1])) then
						near = true
						break
					end
				end
				if near and rng:NextNumber() < 0.7 then
					g[y][x] = (rng:NextNumber() < 0.35) and light or auraColor
				end
			end
		end
	end
	-- flame licks above the head
	for _ = 1, 4 do
		local x = rng:NextInteger(5, 15)
		for y = 1, 3 do
			if not g[y][x] and rng:NextNumber() < 0.6 then
				g[y][x] = auraColor
			end
		end
	end
	return g
end

-- Tint a whole grid (hit flash = white, freeze = blue ...)
function Sprites.Tint(grid, color, amount)
	local g = table.create(H)
	for y = 1, H do
		local row = table.create(W, false)
		for x = 1, W do
			local c = grid[y][x]
			row[x] = c and c:Lerp(color, amount) or false
		end
		g[y] = row
	end
	return g
end

--[[ Draw a grid into `holder` (a Frame filling a BillboardGui). Frames are pooled on the holder.
     mirror = true flips horizontally (facing left). ]]
function Sprites.Draw(holder, grid, mirror)
	local pool = holder:GetChildren()
	local used = 0
	local cw, ch = 1 / W, 1 / H
	for y = 1, H do
		local row = grid[y]
		local x = 1
		while x <= W do
			local c = row[x]
			if c then
				local x2 = x
				while x2 < W and row[x2 + 1] == c do
					x2 += 1
				end
				used += 1
				local f = pool[used]
				if not f then
					f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.Parent = holder
					pool[used] = f
				end
				local left = mirror and (W - x2) or (x - 1)
				f.Position = UDim2.fromScale(left * cw, (y - 1) * ch)
				f.Size = UDim2.fromScale((x2 - x + 1) * cw + 0.002, ch + 0.002)
				f.BackgroundColor3 = c
				f.Visible = true
				x = x2 + 1
			else
				x += 1
			end
		end
	end
	for i = used + 1, #pool do
		pool[i].Visible = false
	end
end

-- Resolve saved palette indices to colours
function Sprites.Colors(Config, look, overrides)
	local P = Config.Palettes
	local c = {
		Skin = P.Skin[look.Skin or 1] or P.Skin[1],
		Hair = P.Hair[look.HairColor or 1] or P.Hair[1],
		Eye = P.Eye[look.Eye or 1] or P.Eye[1],
		Outfit = P.Outfit[look.Outfit or 1] or P.Outfit[1],
		Outfit2 = P.Outfit[look.Outfit2 or 2] or P.Outfit[2],
		Accent = P.Outfit[look.Accent or 4] or P.Outfit[4],
	}
	if overrides then
		for k, v in pairs(overrides) do
			c[k] = v
		end
	end
	return c
end

return Sprites
