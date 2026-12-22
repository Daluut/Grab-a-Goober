--[[
	ARENA VIEW  (StarterPlayerScripts.Duels.ArenaView)
	Draws a stage from its map module (ReplicatedStorage.Duels.Maps.<Id>): one atlas image on three flat
	layers behind the fighters - sky, middle, platform - each sized so one art pixel is exactly as big on
	screen as one fighter pixel. Then animates it, always in whole art pixels so nothing smears: drifting
	clouds and fog strips, plus the map's Effects (Stars, Glow, Petals, Embers, Rain, Snow, Fireflies,
	Sparks, Grid, Banners, Train, Blink, Pulse, Flow, Glint, Smoke, Mist, Splash, Flash, Bubbles, Bolt, School). Effects pinned to the picture wait for its atlas.
	PAINTED stages (Art.Painted, tools/painted_maps.py): one painting on the sky layer and a floor strip cut from it on
	the fighters' plane; the middle layer is an empty canvas lined up with the painting, so every effect's pixel
	coordinates are the painting's own. No atlas yet: the shared layout below with the map's Scenery stand-in.
	FOREGROUND: a map whose Art has a Fore rect gets a fourth layer IN FRONT of the fighters (tools/fore_art.py):
	silhouettes tiled across the stage whose top edge sits Art.ForeTop floor rows under the floor image's top, so
	it covers only the platform's front face, never a fighter's feet, and moves with its own parallax. Until a map's Atlas id is uploaded, its Scenery shapes (Duels.Scenery) stand in so it stays playable.

	ArenaView.Build(mapId)   (re)builds; with no id it keeps the current map. Destroys the old map and its
	                         connection first. Called again when the window changes shape or the match's map changes.
	ArenaView.MapId()        the map on screen
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local ArenaView = {}
-- every Effects kind a map may use (tests check the map data against this)
ArenaView.EffectKinds = { Stars = true, Glow = true, Petals = true, Embers = true, Sparks = true, Rain = true, Snow = true, Fireflies = true,
	Grid = true, Banners = true, Train = true, Blink = true, Pulse = true, Flow = true, Glint = true,
	Smoke = true, Mist = true, Splash = true, Flash = true, Bubbles = true, Bolt = true, School = true }
ArenaView.ForeZ = 0.8 -- the foreground layer's depth (in front of the fighters at z = 0)
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local A, P = DuelConfig.Arena, DuelConfig.Pixel
local folder, conn
local S = 1 -- screen pixels per art pixel (CameraRig's whole-number scale): the canvases draw at screen size
local layers = {}
local react = { At = -math.huge, Power = 0, Side = 1, Embers = -math.huge } -- how the stage answers the fight (ArenaView.React)

-- a position or size in art pixels, drawn S screen pixels each
local function px(x, y)
	return UDim2.fromOffset(x * S, y * S)
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function frame(parent, x, y, w, h, color, transparency, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = px(x, y)
	f.Size = px(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.ZIndex = z or 2
	f.Parent = parent
	return f
end

local atlas = 0 -- the current map's atlas id
local function image(parent, rect, x, y, z, transparency)
	local id = atlas
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = "rbxassetid://" .. id
	img.ImageRectOffset = Vector2.new(rect[1], rect[2])
	img.ImageRectSize = Vector2.new(rect[3], rect[4])
	img.ScaleType = Enum.ScaleType.Stretch
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Position = px(x or 0, y or 0)
	img.Size = px(rect[3], rect[4])
	img.ImageTransparency = transparency or 0
	img.ZIndex = z or 1
	img.Parent = parent
	return img
end

-- where a layer's part goes for the camera's centre: pushed back to depth z and scaled up (k) so it covers
-- exactly the screen area a flat picture at z = 0 would: its pixels line up with the fighters' at any pan
local function place(L, view)
	local k = (view.Distance - L.Z) / view.Distance -- z < 0 is further away
	local cx = view.CenterX + ((view.OriginX or 0) + L.Left + L.W * P / 2 - view.CenterX) * k -- our stage's X
	local cy = view.CenterY + ((L.Top - L.H * P / 2) - view.CenterY) * k
	L.Part.Size = Vector3.new(L.W * P * k, L.H * P * k, 0.05)
	L.Part.CFrame = CFrame.new(cx, cy, L.Z)
end

-- One flat layer: a w x h art-pixel canvas whose top-left sits at (left, top) in stage studs. Its canvas has
-- S GUI pixels per art pixel, so it renders at screen resolution (no blurry upscale of a small canvas).
local function layer(name, w, h, left, top, z, view)
	local k = (view.Distance - z) / view.Distance
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder
	local L = { Part = part, W = w, H = h, Left = left, Top = top, Z = z }
	table.insert(layers, L)
	place(L, view)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Canvas"
	gui.Face = Enum.NormalId.Back -- the +Z face, toward the camera
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = S / (P * k) -- S GUI pixels = one art pixel = S screen pixels
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	return gui
end

local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Scenery = require(RS.Duels:WaitForChild("Scenery"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local currentId = Maps.Default
local shade, shadeFill
local currentRules = "Duel"
local warned = {}

local function col(c)
	return rgb(c[1], c[2], c[3])
end

function ArenaView.MapId()
	return currentId
end

function ArenaView.Rules()
	return currentRules
end

-- KNOCKOUT: the open stage drawn over the map: the floor ends at the stage's edges (a drop into the dark
-- either side, with a lip), the platforms as ledges in the map's colours, and the respawn lanterns
local KO_ROWS = 160 -- the platform layer reaches this many art pixels above the floor top
local function drawKnockout(map, view, W, left, floorTop)
	local pal = map.Palette
	local st = Knockout.Stage(map.Id)
	local L = layer("KoStage", W, KO_ROWS + 40, left, floorTop + KO_ROWS * P, -0.2, view)
	local function sx(x) -- stage studs -> layer art pixels
		return math.floor((x - left) / P + 0.5)
	end
	local function sy(y) -- height above the floor top -> layer row
		return KO_ROWS - math.floor((y - A.FloorY) / P + 0.5)
	end
	local fl = pal.Floor
	local edgeL, edgeR = sx(-st.HalfWidth), sx(st.HalfWidth)
	-- the pit: the floor art is covered past the edges, with a bright lip on each edge
	frame(L, 0, KO_ROWS, edgeL, 40, col(pal.Backdrop), 0, 1)
	frame(L, edgeR, KO_ROWS, W - edgeR, 40, col(pal.Backdrop), 0, 1)
	frame(L, edgeL - 2, KO_ROWS, 2, 40, col(fl[1]), 0, 2)
	frame(L, edgeR, KO_ROWS, 2, 40, col(fl[1]), 0, 2)
	frame(L, edgeL - 3, KO_ROWS - 1, 4, 2, col(pal.Accent), 0, 3)
	frame(L, edgeR - 1, KO_ROWS - 1, 4, 2, col(pal.Accent), 0, 3)
	-- ledges: lit top edge, body, dark underside, two hanging tassels
	for _, p in ipairs(st.Platforms or {}) do
		local x0, w, y0 = sx(p.X - p.W / 2), math.floor(p.W / P + 0.5), sy(p.Y)
		frame(L, x0, y0, w, 2, col(pal.Accent), 0, 3)
		frame(L, x0, y0 + 2, w, 4, col(fl[1]), 0, 2)
		frame(L, x0 + 2, y0 + 6, w - 4, 2, col(fl[3]), 0, 2)
		for _, tx in ipairs({ 4, w - 6 }) do
			frame(L, x0 + tx, y0 + 8, 2, 5, col(fl[2]), 0, 2)
			frame(L, x0 + tx, y0 + 13, 2, 2, col(pal.Accent), 0, 3)
		end
	end
	-- respawn lanterns follow their parts (made and removed by the server)
	local lanterns = {}
	return function()
		local f = MatchLink.Folder()
		local arena = f and f:FindFirstChild("DuelArena")
		local ox = MatchLink.OriginX()
		for slot = 1, 2 do
			local part = arena and arena:FindFirstChild("Lantern" .. slot)
			local g = lanterns[slot]
			if part and not g then
				g = { Body = frame(L, 0, 0, 30, 3, col(pal.Accent), 0, 4), Glow = frame(L, 0, 0, 10, 6, rgb(255, 214, 130), 0.2, 4) }
				lanterns[slot] = g
			end
			if g then
				g.Body.Visible, g.Glow.Visible = part ~= nil, part ~= nil
				if part then
					local x, top = sx(part.Position.X - ox) - 15, sy(part.Position.Y + part.Size.Y / 2)
					g.Body.Position = px(x, top)
					g.Glow.Position = px(x + 10, top + 3)
				end
			end
		end
	end
end

function ArenaView.Build(mapId, rules)
	if folder then
		folder:Destroy()
		folder = nil
	end
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if mapId then
		currentId = Maps.Valid(mapId) and mapId or Maps.Default
	end
	if rules then
		currentRules = rules == "Knockout" and "Knockout" or "Duel"
	end
	local map = Maps.Get(currentId)
	local art, pal = map.Art, map.Palette
	folder = Instance.new("Folder")
	folder.Name = "ArenaView"
	folder:SetAttribute("MapId", map.Id)
	local view = CameraRig.View()
	S = view.Scale
	layers = {}
	art = Maps.Layout(map) -- (a painted stage not uploaded yet: its previous art, or the stand-in layout)
	atlas = tonumber(art.Atlas) or 0
	local hasArt = atlas > 0
	local painted = art.Painted and hasArt
	local W = art.Sky[3]
	CameraRig.StageWidth = W
	local left = -W / 2 * P
	local floorTop = A.FloorY + art.FeetRow * P -- the floor image's top edge (feet stand FeetRow rows below it)

	-- past the art's edges: plain colours (a wide or zoomed-out screen can see beyond the sky)
	local BW, BH = W * 3, art.Sky[4] * 3
	local back = layer("Backdrop", BW, BH, left - W * P, floorTop + BH / 2 * P, -6.5, view)
	frame(back, 0, 0, BW, BH / 2, col(pal.Backdrop), 0, 1)
	frame(back, 0, BH / 2, BW, BH / 2, col(pal.Underfloor), 0, 1)
	local sky = layer("Sky", W, art.Sky[4], left, floorTop + art.SkyTop * P, -6, view)
	local mid
	if painted then -- the effects canvas: exactly over the painting, a hair in front of it
		mid = layer("Middle", W, art.Sky[4], left, floorTop + art.SkyTop * P, -5.9, view)
	else
		mid = layer("Middle", W, art.Mid[4], left, floorTop + art.Mid[4] * P, -3, view)
	end
	local floor = layer("Platform", W, art.Floor[4], left, floorTop, -0.3, view)
	local MH = painted and art.Sky[4] or art.Mid[4]
	local fore
	if hasArt and art.Fore then
		fore = layer("Fore", W, art.Fore[4], left, floorTop - (art.ForeTop or 16) * P, ArenaView.ForeZ, view)
	end

	-- the dark that comes up behind the fighters in an ultimate (ArenaView.Shade): over the stage, under them
	shade = layer("Shade", BW, BH, left - W * P, floorTop + BH / 2 * P, -0.1, view)
	shade.Enabled = false
	shadeFill = frame(shade, 0, 0, BW, BH, rgb(20, 13, 28), 1, 1)

	local clouds, fogs, tickers = {}, {}, {}
	local rng = Random.new(7)
	if hasArt then
		image(sky, art.Sky, 0, 0, 1)
		if not painted then
			image(mid, art.Mid, 0, 0, 2)
		end
		image(floor, art.Floor, 0, 0, 1)
		for i = 0, 2 do -- three copies of each strip wrap seamlessly as they drift
			clouds[i + 1] = art.Cloud and image(sky, art.Cloud, i * art.Cloud[3], 52, 3, 0.25) or nil
			fogs[i + 1] = art.Fog and image(sky, art.Fog, i * art.Fog[3], art.SkyTop - 30, 4, 0.2) or nil
		end
		if fore then -- the strip wraps seamlessly: tile it across the stage
			for x = 0, W - 1, art.Fore[3] do
				image(fore, art.Fore, x, 0, 1)
			end
		end
	else
		if not warned[map.Id] then
			warned[map.Id] = true
			warn(("[Duels] %s has no atlas yet (Maps/%s.lua Art.Atlas = 0): drawing its palette instead."):format(map.Name, map.Id))
		end
		-- the map's Scenery shapes (mountains, a skyline, trees...) stand in for the picture
		local target = { Sky = sky, Mid = mid, Floor = floor }
		for _, r in ipairs(Scenery.Rects(map, 1)) do
			frame(target[r.Layer], r.X, r.Y, r.W, r.H, col(r.Color), r.T, r.Z)
		end
	end

	-- effects: each kind makes its pixels and returns a step function
	local accent = col(pal.Accent)
	local K = {}
	function K.Stars(e)
		local list = {}
		for i = 1, e.Count or 14 do
			list[i] = { f = frame(sky, rng:NextInteger(0, W - 1), rng:NextInteger(2, 110), 1, 1, Color3.new(1, 1, 1), 0, 2), r = rng:NextNumber(1.5, 4), p = rng:NextNumber(0, 6) }
		end
		return function(t)
			for _, s in ipairs(list) do
				s.f.BackgroundTransparency = math.sin(t * s.r + s.p) > 0.6 and 0.7 or 0
			end
		end
	end
	-- the stage answers the fight (ArenaView.React): how far a lantern's light swings, how hard the wind blows
	local function gust()
		local age = os.clock() - react.At
		return age < FxConfig.Arena.Sway and react.Power * (1 - age / FxConfig.Arena.Sway) or 0, age
	end
	function K.Glow(e) -- lanterns, windows: warm squares in two rings that breathe and flicker, and swing when the floor shakes
		local list = {}
		local size, k = e.Size or 6, e.Strength or 1
		local c1, c2 = e.Color and col(e.Color) or rgb(255, 150, 60), e.Core and col(e.Core) or rgb(255, 214, 130)
		for _, at in ipairs(e.At or {}) do
			local outer = frame(mid, at[1] - size, at[2] - size, size * 2, size * 2, c1, 0.9, 3)
			local inner = frame(mid, at[1] - size // 2, at[2] - size // 2, size, size, c2, 0.82, 3)
			table.insert(list, { outer = outer, inner = inner, x = at[1], y = at[2], seed = rng:NextNumber(0, 100) })
		end
		return function(t)
			for _, g in ipairs(list) do
				local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
				g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * k, 0.82, 0.96)
				g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * k, 0.66, 0.92)
				local power, age = gust()
				local grow = (n > 0.45 and 1 or 0) + (power > 0.5 and 1 or 0) -- the flame swells by one pixel now and then
				local sway = math.floor(math.sin(age * 9 + g.seed) * power * FxConfig.Arena.SwayPx + 0.5)
				g.outer.Position = px(g.x - size - grow + sway, g.y - size - grow)
				g.inner.Position = px(g.x - size // 2 + sway, g.y - size // 2)
				g.outer.Size = px((size + grow) * 2, (size + grow) * 2)
			end
		end
	end
	function K.Petals(e) -- falling from a tree crown, drifting left on the wind
		local tree = e.Tree or { W / 2, 10, W / 2 }
		local cs = e.Colours or { { 226, 122, 172 }, { 255, 196, 220 } }
		local list = {}
		local function reset(p, anywhere)
			p.x = tree[1] + rng:NextNumber(-tree[3], tree[3])
			p.y = anywhere and rng:NextNumber(tree[2], MH) or tree[2] + rng:NextNumber(-tree[3] / 2, tree[3] / 2)
			p.vx, p.vy = rng:NextNumber(-9, -4), rng:NextNumber(6, 11)
			p.ph = rng:NextNumber(0, 6.28)
		end
		for i = 1, e.Count or 12 do
			local p = { f = frame(mid, 0, 0, 1, 1, col(cs[(i % #cs) + 1]), 0, 4) }
			reset(p, true)
			list[i] = p
		end
		local burst = 0
		return function(t, dt)
			local power = gust()
			if power > 0 and react.At ~= burst then -- shaken loose: half of them start again at the crown
				burst = react.At
				for i = 1, #list // 2 do
					reset(list[i], false)
				end
			end
			for _, p in ipairs(list) do
				p.x += (p.vx + math.sin(t * 2 + p.ph) * 6 + react.Side * 70 * power) * dt
				p.y += (p.vy - 26 * power * math.sin(p.ph)) * dt
				if p.y > MH - 2 or p.x < -2 then
					reset(p, false)
				end
				p.f.Position = px(math.floor(p.x), math.floor(p.y))
			end
		end
	end
	-- rising motes: Embers from given points (or anywhere along the bottom); Sparks are faster and brighter
	local function risers(e, colour, speed)
		local from = e.From
		local list = {}
		local function reset(p)
			if from and #from > 0 then
				local l = from[rng:NextInteger(1, #from)]
				p.x, p.y = l[1] + rng:NextNumber(-3, 3), l[2] - 6
			else
				p.x, p.y = rng:NextNumber(0, W), MH - rng:NextNumber(0, 20)
			end
			p.vy, p.vx, p.life, p.age = -rng:NextNumber(speed[1], speed[2]), rng:NextNumber(-2, 2), rng:NextNumber(1.5, 3), 0
		end
		for i = 1, e.Count or 6 do
			local p = { f = frame(mid, 0, 0, 1, 1, colour, 0, 4) }
			reset(p)
			p.age = rng:NextNumber(0, p.life)
			list[i] = p
		end
		return function(_, dt)
			for _, p in ipairs(list) do
				p.age += dt
				p.y += p.vy * dt
				p.x += p.vx * dt
				if p.age > p.life then
					reset(p)
				end
				p.f.BackgroundTransparency = math.clamp(p.age / p.life, 0, 1)
				p.f.Position = px(math.floor(p.x + math.sin(p.age * 3) * 1.5), math.floor(p.y))
			end
		end
	end
	function K.Embers(e)
		return risers(e, e.Color and col(e.Color) or rgb(255, 190, 90), { 3, 6 })
	end
	function K.Sparks(e)
		return risers(e, e.Color and col(e.Color) or rgb(255, 236, 160), { 10, 22 })
	end
	function K.Bubbles(e) -- underwater: bubbles wobbling up from vents and braziers (From) or the sea floor, growing a little
		local from = e.From
		local c = col(e.Color or { 190, 236, 255 })
		local list = {}
		local function reset(p, anywhere)
			if from and #from > 0 and rng:NextNumber() < 0.7 then
				local l = from[rng:NextInteger(1, #from)]
				p.x, p.y = l[1] + rng:NextNumber(-4, 4), l[2]
			else
				p.x, p.y = rng:NextNumber(0, W), MH - rng:NextNumber(0, 30)
			end
			if anywhere then
				p.y -= rng:NextNumber(0, MH * 0.6)
			end
			p.v, p.ph, p.big = rng:NextNumber(10, 22), rng:NextNumber(0, 6.28), rng:NextNumber() < 0.3
		end
		for i = 1, e.Count or 16 do
			local p = { f = frame(mid, 0, 0, 1, 1, c, 0.15, 4) }
			reset(p, true)
			list[i] = p
		end
		return function(t, dt)
			for _, p in ipairs(list) do
				p.y -= p.v * dt
				if p.y < 2 then
					reset(p, false)
				end
				local s = p.big and p.y < MH * 0.5 and 2 or 1
				p.f.Size = px(s, s)
				p.f.Position = px(math.floor(p.x + math.sin(t * 3 + p.ph) * 1.5), math.floor(p.y))
			end
		end
	end
	function K.Bolt(e) -- lightning: a jagged bolt down one of the At lanes { x, top, bottom } every e.Every seconds, two flickers
		local lanes = e.At or { { W / 2, 0, MH / 2 } }
		local c, glow = col(e.Color or { 236, 210, 255 }), col(e.Glow or { 170, 90, 255 })
		local SEG = 28
		local segs = {}
		for i = 1, SEG do
			segs[i] = { core = frame(mid, 0, 0, 1, 4, c, 0, 5), halo = frame(mid, 0, 0, 3, 4, glow, 0.55, 4) }
		end
		local every, last, lane = e.Every or 5, -1, 1
		local function strike(n)
			local l = lanes[n]
			local x, y = l[1], l[2]
			local step = math.max(2, math.floor((l[3] - l[2]) / SEG))
			for _, sg in ipairs(segs) do
				sg.core.Position, sg.halo.Position = px(math.floor(x), y), px(math.floor(x) - 1, y)
				sg.core.Size, sg.halo.Size = px(1, step), px(3, step)
				x += rng:NextInteger(-3, 3)
				y += step
			end
		end
		return function(t)
			local k = math.floor(t / every)
			if k ~= last then
				last = k
				lane = rng:NextInteger(1, #lanes)
				strike(lane)
			end
			local p = t % every
			local on = p < 0.1 or (p > 0.17 and p < 0.25)
			for _, sg in ipairs(segs) do
				sg.core.Visible, sg.halo.Visible = on, on
			end
		end
	end
	function K.School(e) -- a school of small fish crossing the scene (Y rows, Speed px/s, wrapping), flicking as they turn
		local c = col(e.Color or { 150, 200, 210 })
		local y0, speed = e.Y or MH / 2, e.Speed or 12
		local list = {}
		for i = 1, e.Count or 10 do
			list[i] = { f = frame(mid, 0, 0, 2, 1, c, 0.3, 3), dx = rng:NextNumber(0, 40), dy = rng:NextNumber(-8, 8), ph = rng:NextNumber(0, 6.28) }
		end
		local span = W + 80
		return function(t)
			local head = (t * speed) % span - 40
			for _, f in ipairs(list) do
				f.f.Position = px(math.floor(head - f.dx), math.floor(y0 + f.dy + math.sin(t * 1.7 + f.ph) * 2))
			end
		end
	end
	-- falling weather over the whole sky: Rain streaks (1 x 3) and Snow (1 x 1, slow, swaying)
	local function fall(e, w, h, colour, transp, speed, sway)
		local list = {}
		local SH = art.Sky[4]
		for i = 1, e.Count or 40 do
			list[i] = { f = frame(sky, 0, 0, w, h, colour, transp, 5), x = rng:NextNumber(0, W), y = rng:NextNumber(0, SH), v = rng:NextNumber(speed[1], speed[2]), ph = rng:NextNumber(0, 6.28) }
		end
		return function(t, dt)
			for _, d in ipairs(list) do
				d.y += d.v * dt
				d.x += (sway > 0 and math.sin(t * 1.3 + d.ph) * sway or -d.v * 0.15) * dt
				if d.y > SH then
					d.y, d.x = -h, rng:NextNumber(0, W)
				end
				d.f.Position = px(math.floor(d.x) % W, math.floor(d.y))
			end
		end
	end
	function K.Rain(e)
		return fall(e, 1, 3, e.Color and col(e.Color) or rgb(150, 190, 240), 0.45, { 140, 190 }, 0)
	end
	function K.Snow(e)
		return fall(e, 1, 1, e.Color and col(e.Color) or rgb(245, 248, 255), 0.1, { 8, 16 }, 6) -- with Color: ash
	end
	function K.Fireflies(e)
		local list = {}
		for i = 1, e.Count or 16 do
			list[i] = { f = frame(mid, 0, 0, 1, 1, accent, 0, 4), x = rng:NextNumber(0, W), y = rng:NextNumber(MH * 0.3, MH - 8), ph = rng:NextNumber(0, 6.28), r = rng:NextNumber(0.6, 1.4) }
		end
		return function(t)
			for _, f in ipairs(list) do
				f.f.Position = px(math.floor(f.x + math.sin(t * 0.7 * f.r + f.ph) * 10), math.floor(f.y + math.sin(t * 1.1 * f.r + f.ph * 2) * 5))
				f.f.BackgroundTransparency = math.sin(t * 2 * f.r + f.ph) > 0.2 and 0 or 0.85
			end
		end
	end
	function K.Grid(e) -- practice hall: distance markers on the platform, every e.Every art pixels from the centre
		local every = e.Every or 20
		for x = W / 2 % every, W - 1, every do
			local centre = math.abs(x - W / 2) < 1
			frame(floor, x, 0, 1, centre and 12 or 6, centre and accent or col(pal.Floor[2]), centre and 0 or 0.4, 2)
		end
		return nil
	end
	function K.Banners(e) -- cloth hanging from a pole's crossbar (drawn in the art), rippling in the wind
		local list = {}
		local h, w = e.H or 30, e.W or 7
		local body, trim = col(e.Color or pal.Accent), col(e.Trim or { 246, 226, 200 })
		for _, at in ipairs(e.At or {}) do
			local rows = {}
			for r = 0, h - 1 do
				local edge = r < 2 or r >= h - 2
				local f = frame(mid, at[1], at[2] + r, w, 1, edge and trim or body, 0, 3)
				if not edge then
					frame(f, 0, 0, 1, 1, trim, 0, 3) -- the hem down the pole side
				end
				rows[r + 1] = f
			end
			table.insert(list, { rows = rows, x = at[1], y = at[2], seed = rng:NextNumber(0, 6) })
		end
		return function(t)
			for _, b in ipairs(list) do
				for r, f in ipairs(b.rows) do
					local k = (r - 1) / h -- the bottom moves most
					f.Position = px(b.x + math.floor(math.sin(t * 2.4 + b.seed - r * 0.22) * 2.2 * k + 0.5), b.y + r - 1)
				end
			end
		end
	end
	function K.Train(e) -- a lit train crossing the sky layer every few seconds
		local len, y, speed, gap = e.Length or 140, e.Y or 160, e.Speed or 60, e.Gap or 5
		local body = frame(sky, 0, y, len, 7, col(e.Color or { 40, 30, 70 }), 0, 2)
		frame(body, 0, 0, len, 1, col(e.Light or { 255, 226, 150 }), 0.6, 2)
		for x = 3, len - 6, 7 do
			frame(body, x, 2, 4, 3, col(e.Light or { 255, 226, 150 }), 0, 2)
		end
		local run = (W + len) / speed + gap
		return function(t)
			local p = (t % run) * speed
			body.Visible = p < W + len
			body.Position = px(math.floor(W - p), y)
		end
	end
	function K.Blink(e) -- aircraft-warning lights: on for a beat, off for two
		local list = {}
		local target = e.Layer == "Sky" and sky or mid
		for i, at in ipairs(e.At or {}) do
			list[i] = { f = frame(target, at[1] - 1, at[2] - 1, 2, 2, col(e.Color or { 255, 60, 80 }), 0, 4), p = i * 0.37 }
		end
		return function(t)
			for _, b in ipairs(list) do
				b.f.Visible = (t * 0.8 + b.p) % 1 < 0.35
			end
		end
	end
	function K.Pulse(e) -- a coloured light over a sign or a furnace mouth that breathes (and, with Flicker, cuts out now and then)
		local list = {}
		for i, r in ipairs(e.At or {}) do
			list[i] = { f = frame(mid, r[1], r[2], r[3], r[4], col(e.Color or pal.Accent), 0.8, 3), seed = rng:NextNumber(0, 6) }
		end
		return function(t)
			for _, p in ipairs(list) do
				local off = e.Flicker and (math.sin(t * 7.3 + p.seed) + math.sin(t * 13.1)) > 1.55
				p.f.BackgroundTransparency = off and 1 or 0.72 + math.sin(t * 2 + p.seed) * 0.12
			end
		end
	end
	function K.Flow(e) -- bright streaks running down a lava fall or a waterfall (sky layer)
		local list = {}
		local c = col(e.Color or { 255, 240, 160 })
		for _, r in ipairs(e.At or {}) do
			if r[3] <= 6 then -- a narrow fall: one streak as wide as it
				for k = 0, math.max(1, r[4] // 24) do
					table.insert(list, { f = frame(sky, r[1], r[2], math.max(1, r[3] - 2), 4, c, 0, 2), x = r[1] + 1, r = r, o = k * 24 + rng:NextInteger(0, 10), v = 1, h = 4 })
				end
			else -- a wide fall: thin 1 px streaks of different lengths and speeds across it, half see-through
				for _ = 1, math.max(3, (r[3] // 3) * math.max(1, r[4] // 30)) do
					local h = rng:NextInteger(3, 7)
					table.insert(list, { f = frame(sky, r[1], r[2], 1, h, c, rng:NextNumber(0.25, 0.55), 2), x = r[1] + rng:NextInteger(0, r[3] - 1), r = r, o = rng:NextInteger(0, r[4]), v = rng:NextNumber(0.8, 1.3), h = h })
				end
			end
		end
		local speed = e.Speed or 40
		return function(t)
			for _, d in ipairs(list) do
				d.f.Position = px(d.x, d.r[2] + math.floor(t * speed * d.v + d.o) % math.max(1, d.r[4] - d.h))
			end
		end
	end
	function K.Glint(e) -- a small star of light that flashes on polished metal every few seconds
		local list = {}
		for i, at in ipairs(e.At or {}) do
			local c = col(e.Color or { 255, 250, 220 })
			local g = { frame(mid, at[1], at[2] - 2, 1, 5, c, 0, 4), frame(mid, at[1] - 2, at[2], 5, 1, c, 0, 4) }
			list[i] = { g = g, p = i * 1.3 }
		end
		return function(t)
			for _, s in ipairs(list) do
				local on = (t + s.p) % 4 < 0.25
				s.g[1].Visible, s.g[2].Visible = on, on
			end
		end
	end
	function K.Smoke(e) -- puffs rising from chimneys and fires (From, MID pixels), swelling, leaning on the wind, fading
		local from = e.From or { { W / 2, MH - 20 } }
		local c = col(e.Color or { 60, 50, 56 })
		local list = {}
		local function reset(p)
			local l = from[rng:NextInteger(1, #from)]
			p.x, p.y, p.age, p.life = l[1] + rng:NextNumber(-2, 2), l[2], 0, rng:NextNumber(3, 5)
			p.vx, p.vy = rng:NextNumber(3, 7), -rng:NextNumber(5, 9)
		end
		for i = 1, e.Count or 10 do
			local p = { f = frame(mid, 0, 0, 2, 2, c, 0.4, 2) }
			reset(p)
			p.age = rng:NextNumber(0, p.life)
			list[i] = p
		end
		return function(t, dt)
			for _, p in ipairs(list) do
				p.age += dt
				if p.age > p.life then
					reset(p)
				end
				local k = p.age / p.life
				local size = 2 + math.floor(k * 5) -- 2 -> 6 px as it rises
				p.f.Size = px(size, size)
				p.f.Position = px(math.floor(p.x + p.vx * p.age * k - size / 2), math.floor(p.y + p.vy * p.age - size / 2))
				p.f.BackgroundTransparency = 0.35 + 0.6 * k
			end
		end
	end
	function K.Mist(e) -- long low bands drifting along the back of the platform (MID layer, Y rows above its bottom)
		local c = col(e.Color or { 220, 220, 240 })
		local list = {}
		local y0, speed = e.Y or 20, e.Speed or 5
		for i = 1, e.Count or 2 do
			local len = rng:NextInteger(120, 220)
			local band = { x = rng:NextNumber(0, W), len = len, v = speed * rng:NextNumber(0.7, 1.3), parts = {} }
			local y = MH - y0 + (i - 1) * 5 - rng:NextInteger(0, 4)
			for k = 0, 2 do -- a thick core and two thinner, fainter edges so it reads as a soft band
				band.parts[k + 1] = { f = frame(mid, 0, y + k * 2 - 2, len - k * 30, k == 1 and 3 or 2, c, k == 1 and 0.82 or 0.9, 3), o = k * 15 }
			end
			list[i] = band
		end
		return function(t, dt)
			for _, b in ipairs(list) do
				b.x += b.v * dt
				if b.x > W then
					b.x = -b.len
				end
				for _, q in ipairs(b.parts) do
					q.f.Position = px(math.floor(b.x + q.o), q.f.Position.Y.Offset / S)
				end
			end
		end
	end
	function K.Splash(e) -- rain landing on the platform: tiny rings that open and vanish (FLOOR layer, walk surface)
		local c = col(e.Color or { 170, 210, 255 })
		local list = {}
		for i = 1, e.Count or 8 do
			local s1 = frame(floor, 0, 0, 1, 1, c, 0.2, 3)
			local s2 = frame(floor, 0, 0, 1, 1, c, 0.2, 3)
			list[i] = { a = s1, b = s2, t0 = rng:NextNumber(0, 1), x = 0, y = 0 }
		end
		return function(t)
			for _, d in ipairs(list) do
				local ph = (t * 1.4 + d.t0) % 1
				if ph < 0.02 or d.x == 0 then
					d.x, d.y = rng:NextInteger(2, W - 3), rng:NextInteger(2, 14)
				end
				local open = math.floor(ph * 6) -- 0..5: a dot, then two drops flying apart
				local on = ph < 0.35
				d.a.Visible, d.b.Visible = on, on and open > 0
				d.a.Position = px(d.x - open, d.y - (open > 1 and 1 or 0))
				d.b.Position = px(d.x + open, d.y - (open > 1 and 1 or 0))
			end
		end
	end
	function K.Flash(e) -- the whole sky lights up for a beat every e.Every seconds (distant fire, lightning)
		local f = frame(sky, 0, 0, W, art.Sky[4], col(e.Color or { 255, 255, 255 }), 1, 6)
		local every = e.Every or 8
		return function(t)
			local p = t % every
			local on = p < 0.08 or (p > 0.16 and p < 0.22)
			f.BackgroundTransparency = on and 0.8 or 1
		end
	end
	if currentRules == "Knockout" then
		table.insert(tickers, drawKnockout(map, view, W, left, floorTop))
	end
	-- EFFECTS LITE (settings): half the particles, and no mist or smoke (the costliest: big, see-through, many)
	local lite = Kit.LiteFx
	ArenaView.Lite = lite
	for _, e0 in ipairs(Maps.EffectsOf(map)) do
		local e = e0
		if lite and e.Count then
			e = table.clone(e0)
			e.Count = math.max(1, math.floor(e.Count / 2))
		end
		local make = not (lite and (e.Kind == "Mist" or e.Kind == "Smoke")) and K[e.Kind] or nil
		-- effects pinned to something in the picture (a lantern, a pole, a sign) wait for the atlas
		local pinned = e.At or e.Tree or e.From or e.Kind == "Train"
		if make and (hasArt or not pinned) then
			local step = make(e)
			if step then
				table.insert(tickers, step)
			end
		end
	end
	do -- EMBERS OF AN ULTIMATE: they rise from the whole floor while one is on, on every stage, in its colour
		local list = {}
		for i = 1, lite and FxConfig.Arena.UltEmbers // 2 or FxConfig.Arena.UltEmbers do
			local e = { f = frame(mid, 0, 0, i % 3 == 0 and 2 or 1, i % 3 == 0 and 2 or 1, accent, 0, 5), ph = rng:NextNumber(0, 1), x = rng:NextInteger(0, W - 1), v = rng:NextNumber(40, 90), s = rng:NextNumber(0, 6) }
			e.f.Visible = false
			list[i] = e
		end
		local on = false
		table.insert(tickers, function(t)
			local want = os.clock() < react.Embers
			if want or on then
				for i, e in ipairs(list) do
					local h = (t * e.v / 100 + e.ph) % 1 -- 0 at the floor .. 1 gone
					e.f.Visible = want and h < 0.9
					if want then
						e.f.BackgroundColor3 = i % 4 == 0 and Color3.new(1, 1, 1) or react.Color or accent
						e.f.Position = px(math.floor(e.x + math.sin(t * 3 + e.s) * 3), math.floor(MH - 2 - h * 110))
						e.f.BackgroundTransparency = h > 0.65 and 0.5 or 0
					end
				end
				on = want
			end
		end)
	end
	folder.Parent = workspace

	local t = 0
	local cw, fw = art.Cloud and art.Cloud[3] or 1, art.Fog and art.Fog[3] or 1
	conn = RunService.RenderStepped:Connect(function(dt)
		if Kit.StillMenus and Kit.InMenu then -- MENU MOTION: STILL holds the stage still behind the menus
			return
		end
		dt = math.min(dt, 0.1)
		t += dt
		local cOff = math.floor(t * 3) % cw -- clouds 3 px/s, fog 6 px/s: whole pixels only
		local fOff = math.floor(t * 6) % fw
		for i, c in ipairs(clouds) do
			c.Position = px((i - 1) * cw - cOff, 52)
		end
		for i, f in ipairs(fogs) do
			f.Position = px((i - 1) * fw - fOff, art.SkyTop - 30)
		end
		for _, step in ipairs(tickers) do
			step(t, dt)
		end
	end)
	return folder
end

-- the stage answers a heavy hit ("Heavy", x), a K.O. ("Ko", x) or an ultimate ("Ult", x, its colour): lanterns swing, petals
-- come loose, embers rise
function ArenaView.React(kind, x, color)
	if Kit.ReduceMotion then
		return
	end
	react.At, react.Power = os.clock(), FxConfig.Arena[kind] or 0.5
	react.Side = math.random() < 0.5 and -1 or 1
	if kind == "Ult" then
		react.Embers, react.Color = os.clock() + FxConfig.Arena.EmberTime, color
	end
end

-- darken the stage behind the fighters: a colour and how clear it stays (1 = off)
function ArenaView.Shade(color, clear)
	if not shade or not shade.Parent then
		return
	end
	shade.Enabled = clear < 1
	if clear < 1 then
		shadeFill.BackgroundColor3, shadeFill.BackgroundTransparency = color, clear
	end
end

-- keep the layers lined up with the camera as it pans (call every frame with CameraRig.Apply's result)
function ArenaView.Follow(view)
	if not view then
		return
	end
	if view.Scale and view.Scale ~= S then
		ArenaView.Build() -- the camera changed scale (screen size, or new-format fighters came in)
	end
	for _, L in ipairs(layers) do
		if L.Part.Parent then
			place(L, view)
		end
	end
end

ArenaView.Scale = function()
	return S
end

return ArenaView
