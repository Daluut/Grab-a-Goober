--[[
	ANIME MULTIVERSE RPG  -  SPRITES
	Script type : ModuleScript
	Name        : Sprites         (must be exactly "Sprites")
	Location    : ReplicatedStorage

	Modular pixel-art characters. Instead of drawing every character by hand, every fighter is
	built from layers on one shared skeleton:
	   pose (limb positions)  +  build (body width)  +  hairstyle map  +  palette colours  +  aura
	The result is auto-outlined like hand-made 16-bit sprites, then drawn into a BillboardGui
	using merged horizontal runs (so a 20x26 sprite costs ~60 frames instead of 520).
	To add a hairstyle: add a 10x8 map to Hair below and its name to Config.HairStyles.
	Layers drawn (back to front): cape/tails/halo, back limbs, torso (body type), front leg, head + eyes,
	hair, horns/ears, headband/mask/scarf, front arm, shoulder pads - then the outline pass.
	To add an animation: add a pose to Poses (and frames to Anims).
]]

local Sprites = {}

local W, H = 20, 26
Sprites.W, Sprites.H = W, H

-- Hair maps: 10 wide x 8 tall. Map column 0 = shoulder X - 4, row 0 = shoulder Y - 10. Facing right.
-- Sprite grid is 20 x 26; at Config.PixelSize 0.25 that is 5 x 6.5 studs. Feet are on row 25.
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
	Mohawk = {
		"...##.....",
		"..###.....",
		"..####....",
		"..#####...",
		"..##......",
		"..#.......",
		"..........",
		"..........",
	},
	Twintails = {
		"..........",
		"...####...",
		"..######..",
		".#######..",
		"######.#..",
		"##.##.....",
		"##........",
		"#.........",
	},
	Slick = {
		"..........",
		"..........",
		"..######..",
		".########.",
		".####.....",
		".###......",
		"..#.......",
		"..........",
	},
	Afro = {
		".#######..",
		"#########.",
		"##########",
		"##########",
		"#####...#.",
		"#####.....",
		".####.....",
		"..##......",
	},
	Bob = {
		"..........",
		"...####...",
		"..######..",
		".########.",
		".###...##.",
		".###....#.",
		".###....#.",
		".##.......",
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

--[[ Build one sprite frame.
     colors: Skin, Hair, Eye, Outfit, Outfit2, Accent, Acc (accessory), Outline - all Color3
     opts:   Hair (style name), Build (1 standard, 2 slim, 3 broad), Body (1 masculine, 2 feminine, 3 neutral),
             EyeShape (1 round, 2 sharp, 3 sleepy, 4 determined), Accessory (name or "None"), Race (id),
             Face (name), Clothing (style name), Weapon (name or "None"), Blink (bool)
     Returns grid[y][x] = Color3 | false ]]
local RACE_COLORS = {
	Horn = Color3.fromRGB(245, 235, 210), HornTip = Color3.fromRGB(200, 40, 50), Tail = Color3.fromRGB(120, 75, 40),
	Visor = Color3.fromRGB(80, 255, 255), Panel = Color3.fromRGB(90, 100, 120), Wisp = Color3.fromRGB(180, 245, 255),
	Halo = Color3.fromRGB(255, 220, 90), Mark = Color3.fromRGB(230, 30, 70),
	Star = Color3.fromRGB(170, 210, 255), StarCore = Color3.fromRGB(255, 255, 255),
	Metal = Color3.fromRGB(205, 215, 230), MetalD = Color3.fromRGB(120, 130, 150), Wood = Color3.fromRGB(150, 100, 55),
	Blush = Color3.fromRGB(240, 120, 140), Bandage = Color3.fromRGB(240, 235, 220),
}
Sprites.RaceColors = RACE_COLORS

function Sprites.Build(colors, opts, poseName)
	opts = opts or {}
	local pose = Sprites.Poses[poseName] or Sprites.Poses.idle1
	local grid = table.create(H)
	for y = 1, H do
		grid[y] = table.create(W, false)
	end
	local build, body = opts.Build or 1, opts.Body or 3
	local race, acc = opts.Race, opts.Accessory or "None"
	local style, face, weapon = opts.Clothing or "Gi", opts.Face or "Clean", opts.Weapon or "None"
	local sx, sy = 9 + pose.dx, 12 + pose.dy -- front shoulder
	local hx, hy = sx, 17 + pose.dy -- hip (feet land on row 25, outline on 26)
	local torsoW = (build == 2) and 3 or ((build == 3) and 5 or 4)
	local skin, skinD = colors.Skin, darker(colors.Skin, 0.75)
	local o1, o1D = colors.Outfit, darker(colors.Outfit, 0.7)
	local o2, o2D = colors.Outfit2, darker(colors.Outfit2, 0.7)
	local boots = colors.Accent
	local accC = colors.Acc or colors.Accent
	local dark = colors.Outline or Color3.fromRGB(20, 16, 28)
	local tx0 = sx - math.floor((torsoW - 1) / 2) - 1

	-- 1. things behind the body
	if acc == "Cape" then
		for y = sy, hy + 3 do
			local back = tx0 - 1 - math.floor((y - sy) / 3)
			for x = back, tx0 do
				set(grid, x, y, darker(accC, 0.85))
			end
		end
	end
	if race == "Astral" then
		for _, p in ipairs({ { -5, -8 }, { -6, -3 }, { 5, -9 }, { -4, 2 } }) do
			set(grid, sx + p[1], sy + p[2], RACE_COLORS.Star)
		end
		set(grid, sx - 6, sy - 7, RACE_COLORS.StarCore)
	elseif race == "Celestial" then
		for _, p in ipairs({ { -3, -9 }, { -4, -8 }, { -5, -7 }, { -5, -6 }, { -4, -5 }, { -3, -4 } }) do
			set(grid, sx + p[1], sy + p[2], RACE_COLORS.Halo)
		end
	elseif race == "Spiritborn" then
		for _, p in ipairs({ { -4, -4 }, { -5, -5 }, { -6, -4 }, { -7, -6 } }) do
			set(grid, sx + p[1], sy + p[2], RACE_COLORS.Wisp)
		end
	end

	-- 2. back limbs (darker)
	local sleeve, sleeveD = o1, o1D
	if style == "Vest" then
		sleeve, sleeveD = skin, skinD
	end
	local legC, legD = o2, o2D
	if style == "Bodysuit" then
		legC, legD = o1, o1D
	end
	limb(grid, sx - 1, sy, pose.ba, sleeveD, skinD, (acc == "Gloves") and darker(accC, 0.7) or skinD)
	limb(grid, hx - 1, hy, pose.bl, legD, legD, darker(boots, 0.7))

	-- 3. torso, shaped by body type
	rect(grid, tx0, sy, tx0 + torsoW, hy, o1)
	if body == 1 then -- broad shoulders
		rect(grid, tx0 - 1, sy, tx0 + torsoW + 1, sy + 1, o1)
	elseif body == 2 then -- narrow waist, wider hips
		set(grid, tx0, sy + 3, false)
		set(grid, tx0, sy + 4, false)
		rect(grid, tx0 - 1, hy - 1, tx0 - 1, hy, o2)
	end
	rect(grid, tx0, hy - 1, tx0 + torsoW, hy - 1, colors.Accent) -- belt
	rect(grid, tx0, hy, tx0 + torsoW, hy, legC)
	if style == "Gi" then -- crossed V collar
		set(grid, sx, sy, skin)
		set(grid, sx + 1, sy, skin)
		set(grid, sx + 1, sy + 1, o1D)
	elseif style == "Jacket" then -- open front with an inner shirt stripe
		rect(grid, tx0 + torsoW - 1, sy, tx0 + torsoW - 1, hy - 2, o2)
		set(grid, tx0 + torsoW, sy, o1D)
	elseif style == "Vest" then
		rect(grid, tx0 + 1, sy, tx0 + torsoW - 1, sy + 2, darker(o1, 0.85))
	elseif style == "Bodysuit" then
		rect(grid, tx0, sy + 2, tx0 + torsoW, sy + 2, darker(o1, 0.8))
	end

	-- 4. front leg
	limb(grid, hx + 1, hy, pose.fl, legC, legC, boots)
	if style == "Robe" then -- skirt of the robe hangs over both legs
		for y = hy + 1, hy + 3 do
			local spread = y - hy
			rect(grid, tx0 - math.floor(spread / 2), y, tx0 + torsoW + math.floor(spread / 2), y, (y == hy + 3) and o1D or o1)
		end
	end

	-- 5. neck + head + face
	set(grid, sx, sy - 1, skin)
	set(grid, sx + 1, sy - 1, skin)
	rect(grid, sx - 2, sy - 7, sx + 3, sy - 2, skin)
	local eyeShape = opts.EyeShape or 1
	local eye = colors.Eye
	if race == "AncientBloodline" then
		eye = RACE_COLORS.Mark
	elseif race == "Spiritborn" then
		eye = RACE_COLORS.Wisp
	elseif race == "Astral" then
		eye = RACE_COLORS.Star
	end
	local white = Color3.new(1, 1, 1)
	if eyeShape == 2 then -- sharp
		set(grid, sx + 2, sy - 4, eye)
		set(grid, sx + 3, sy - 4, white)
		set(grid, sx + 2, sy - 5, dark)
		set(grid, sx + 3, sy - 5, dark)
	elseif eyeShape == 3 then -- sleepy
		set(grid, sx + 2, sy - 4, eye)
		set(grid, sx + 3, sy - 4, eye)
		set(grid, sx + 2, sy - 5, skinD)
		set(grid, sx + 3, sy - 5, skinD)
	elseif eyeShape == 4 then -- determined
		set(grid, sx + 2, sy - 5, eye)
		set(grid, sx + 2, sy - 4, eye)
		set(grid, sx + 3, sy - 4, white)
	else -- round
		set(grid, sx + 2, sy - 5, eye)
		set(grid, sx + 2, sy - 4, eye)
		set(grid, sx + 3, sy - 5, white)
	end
	if opts.Blink then -- closed eyes: a single dark lash line
		for x = sx + 2, sx + 3 do
			set(grid, x, sy - 5, skin)
			set(grid, x, sy - 4, dark)
		end
	end
	if race == "AncientBloodline" then
		set(grid, sx + 1, sy - 3, RACE_COLORS.Mark)
		set(grid, sx + 2, sy - 3, RACE_COLORS.Mark)
	end
	if face == "Scar" then
		set(grid, sx + 1, sy - 5, skinD)
		set(grid, sx + 1, sy - 4, skinD)
		set(grid, sx, sy - 3, skinD)
	elseif face == "Freckles" then
		set(grid, sx + 1, sy - 3, skinD)
		set(grid, sx + 3, sy - 3, skinD)
	elseif face == "War Paint" then
		set(grid, sx + 2, sy - 3, RACE_COLORS.Mark)
		set(grid, sx + 3, sy - 3, RACE_COLORS.Mark)
		set(grid, sx - 1, sy - 4, RACE_COLORS.Mark)
	elseif face == "Blush" then
		set(grid, sx + 1, sy - 3, RACE_COLORS.Blush)
		set(grid, sx + 3, sy - 3, RACE_COLORS.Blush)
	elseif face == "Bandage" then
		rect(grid, sx + 1, sy - 3, sx + 3, sy - 3, RACE_COLORS.Bandage)
	end
	if body == 2 and eyeShape ~= 3 then
		set(grid, sx + 3, sy - 6, dark) -- lashes
	end

	-- 6. hair, then things on top of the head
	local map = Hair[opts.Hair or "Spiky"]
	if map then
		for r, row in ipairs(map) do
			for c = 1, #row do
				if string.sub(row, c, c) == "#" then
					set(grid, sx - 4 + (c - 1), sy - 10 + (r - 1), colors.Hair)
				end
			end
		end
	end
	if eyeShape == 4 then -- brows sit on top of bangs
		set(grid, sx + 2, sy - 6, dark)
		set(grid, sx + 3, sy - 6, dark)
	end
	if race == "Demonborn" then
		for _, hx2 in ipairs({ sx - 1, sx + 2 }) do
			set(grid, hx2, sy - 10, RACE_COLORS.Horn)
			set(grid, hx2, sy - 11, RACE_COLORS.HornTip)
		end
	end
	if acc == "Headband" then
		rect(grid, sx - 2, sy - 6, sx + 3, sy - 6, accC)
		set(grid, sx - 3, sy - 6, accC)
		set(grid, sx - 4, sy - 5, accC)
		set(grid, sx - 5, sy - 5, accC)
	elseif acc == "Mask" then
		rect(grid, sx + 1, sy - 3, sx + 3, sy - 2, accC)
	elseif acc == "Scarf" then
		rect(grid, sx - 1, sy - 1, sx + 2, sy - 1, accC)
		set(grid, sx - 2, sy, accC)
		set(grid, sx - 3, sy, accC)
		set(grid, sx - 4, sy + 1, accC)
		set(grid, sx - 5, sy + 1, accC)
	end

	-- 7. front arm last (it crosses the body), then the weapon held in that hand
	local gauntlet = (weapon == "Gauntlets") and RACE_COLORS.Metal or nil
	limb(grid, sx + 1, sy, pose.fa, sleeve, skin, gauntlet or ((acc == "Gloves") and accC or skin))
	if weapon ~= "None" and weapon ~= "Gauntlets" then
		local hx2, hy2 = sx + 1 + pose.fa[2][1], sy + pose.fa[2][2] -- hand
		local dx, dy = pose.fa[2][1] - pose.fa[1][1], pose.fa[2][2] - pose.fa[1][2] -- forearm direction
		local len = math.max(math.abs(dx), math.abs(dy), 1)
		local ux, uy = dx / len, dy / len
		local function along(k)
			return hx2 + math.floor(ux * k + 0.5), hy2 + math.floor(uy * k + 0.5)
		end
		if weapon == "Sword" then
			local gx, gy = along(1)
			set(grid, gx, gy, RACE_COLORS.Wood)
			local ax, ay = along(2)
			local bx, by = along(6)
			line(grid, ax, ay, bx, by, RACE_COLORS.Metal)
			set(grid, bx, by, Color3.new(1, 1, 1))
		elseif weapon == "Staff" or weapon == "Spear" then
			local ax, ay = along(-3)
			local bx, by = along(5)
			line(grid, ax, ay, bx, by, RACE_COLORS.Wood)
			if weapon == "Spear" then
				local cx, cy = along(6)
				local dx2, dy2 = along(7)
				set(grid, cx, cy, RACE_COLORS.Metal)
				set(grid, dx2, dy2, RACE_COLORS.MetalD)
			else
				set(grid, bx, by, accC)
				set(grid, ax, ay, accC)
			end
		end
	elseif gauntlet then
		set(grid, sx + 1 + pose.fa[2][1], sy + pose.fa[2][2] + 1, RACE_COLORS.MetalD)
	end
	if acc == "ShoulderPads" then
		rect(grid, sx, sy - 1, sx + 2, sy, accC)
	end

	-- outline pass: empty cells touching a filled cell become outline
	local out = {}
	for y = 1, H do
		for x = 1, W do
			if not grid[y][x] then
				local n = (y > 1 and grid[y - 1][x]) or (y < H and grid[y + 1][x]) or (x > 1 and grid[y][x - 1]) or (x < W and grid[y][x + 1])
				if n and n ~= dark then
					table.insert(out, { x, y })
				end
			end
		end
	end
	for _, p in ipairs(out) do
		grid[p[2]][p[1]] = dark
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
	-- only pixel Frames are pooled: the holder can also hold layout objects (UIAspectRatioConstraint)
	local pool = {}
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") and c.Name ~= "ArtRoot" and c.Name ~= "FighterRoot" and c.Name ~= "LayeredRoot" then
			table.insert(pool, c)
		elseif c.Name == "ArtRoot" or c.Name == "FighterRoot" or c.Name == "LayeredRoot" then
			c.Visible = false
		end
	end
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

-- Saved look (+ race) -> Build options. Hair/Accessory may be an index (players) or a name (enemies, NPCs).
function Sprites.Options(Config, look, race)
	local hair = look.Hair
	if type(hair) == "number" then
		hair = Config.HairStyles[hair]
	end
	local acc = look.Accessory
	if type(acc) == "number" then
		acc = Config.Accessories[acc]
	end
	local function pick(list, v, default)
		if type(v) == "number" then
			return list and list[v] or default
		end
		return v or default
	end
	return {
		Hair = hair or "Spiky", Build = look.Build or 1, Body = look.Body or 3, EyeShape = look.EyeShape or 1,
		Accessory = acc or "None", Race = race,
		Face = pick(Config.Faces, look.Face, "Clean"), Clothing = pick(Config.Clothing, look.Clothing, "Gi"),
		Weapon = pick(Config.Weapons, look.Weapon, "None"),
	}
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
		Acc = P.Outfit[look.AccColor or 3] or P.Outfit[3],
	}
	if overrides then
		for k, v in pairs(overrides) do
			c[k] = v
		end
	end
	return c
end

return Sprites
