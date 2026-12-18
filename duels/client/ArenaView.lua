--[[
	ARENA VIEW  (StarterPlayerScripts.Duels.ArenaView)
	Draws a stage from its map module (ReplicatedStorage.Duels.Maps.<Id>): one atlas image on three flat
	layers behind the fighters - sky, middle, platform - each sized so one art pixel is exactly as big on
	screen as one fighter pixel. Then animates it, always in whole art pixels so nothing smears: drifting
	clouds and fog strips, plus the map's Effects (Stars, Glow, Petals, Embers, Rain, Snow, Fireflies,
	Sparks, Grid). Until a map's Atlas id is uploaded, flat bands from its Palette stand in so it stays playable.

	ArenaView.Build(mapId)   (re)builds; with no id it keeps the current map. Destroys the old map and its
	                         connection first. Called again when the window changes shape or the match's map changes.
	ArenaView.MapId()        the map on screen
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local ArenaView = {}
local A, P = DuelConfig.Arena, DuelConfig.Pixel
local folder, conn
local S = 1 -- screen pixels per art pixel (CameraRig's whole-number scale): the canvases draw at screen size
local layers = {}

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
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local currentId = Maps.Default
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
	atlas = tonumber(art.Atlas) or 0
	local hasArt = atlas > 0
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
	local mid = layer("Middle", W, art.Mid[4], left, floorTop + art.Mid[4] * P, -3, view)
	local floor = layer("Platform", W, art.Floor[4], left, floorTop, -0.3, view)
	local MH = art.Mid[4]

	local clouds, fogs, tickers = {}, {}, {}
	local rng = Random.new(7)
	if hasArt then
		image(sky, art.Sky, 0, 0, 1)
		image(mid, art.Mid, 0, 0, 2)
		image(floor, art.Floor, 0, 0, 1)
		for i = 0, 2 do -- three copies of each strip wrap seamlessly as they drift
			clouds[i + 1] = image(sky, art.Cloud, i * art.Cloud[3], 52, 3, 0.25)
			fogs[i + 1] = image(sky, art.Fog, i * art.Fog[3], art.SkyTop - 30, 4, 0.2)
		end
	else
		if not warned[map.Id] then
			warned[map.Id] = true
			warn(("[Duels] %s has no atlas yet (Maps/%s.lua Art.Atlas = 0): drawing its palette instead."):format(map.Name, map.Id))
		end
		local bands = pal.Sky
		local bh = math.ceil(art.Sky[4] / #bands)
		for i, c in ipairs(bands) do
			frame(sky, 0, (i - 1) * bh, W, bh, col(c), 0, 1)
		end
		-- a silhouette strip for the middle layer so the stage has some depth
		frame(mid, 0, MH - 40, W, 40, col(pal.Mid), 0, 1)
		for x = 0, W - 1, 48 do
			local h = 20 + ((x * 37) % 41)
			frame(mid, x, MH - 40 - h, 24 + (x % 3) * 6, h, col(pal.Mid), 0, 1)
		end
		local fl = pal.Floor
		frame(floor, 0, 0, W, 16, col(fl[1]), 0, 1)
		frame(floor, 0, 16, W, 4, col(fl[2]), 0, 1)
		frame(floor, 0, 20, W, art.Floor[4] - 20, col(fl[3]), 0, 1)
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
	function K.Glow(e) -- lanterns, windows: warm squares in two rings that breathe and flicker
		local list = {}
		local size, k = e.Size or 6, e.Strength or 1
		for _, at in ipairs(e.At or {}) do
			local outer = frame(mid, at[1] - size, at[2] - size, size * 2, size * 2, rgb(255, 150, 60), 0.9, 3)
			local inner = frame(mid, at[1] - size // 2, at[2] - size // 2, size, size, rgb(255, 214, 130), 0.82, 3)
			table.insert(list, { outer = outer, inner = inner, x = at[1], y = at[2], seed = rng:NextNumber(0, 100) })
		end
		return function(t)
			for _, g in ipairs(list) do
				local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
				g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * k, 0.82, 0.96)
				g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * k, 0.66, 0.92)
				local grow = n > 0.45 and 1 or 0 -- the flame swells by one pixel now and then
				g.outer.Position = px(g.x - size - grow, g.y - size - grow)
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
		return function(t, dt)
			for _, p in ipairs(list) do
				p.x += (p.vx + math.sin(t * 2 + p.ph) * 6) * dt
				p.y += p.vy * dt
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
		return risers(e, rgb(255, 190, 90), { 3, 6 })
	end
	function K.Sparks(e)
		return risers(e, rgb(255, 236, 160), { 10, 22 })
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
		return fall(e, 1, 3, rgb(150, 190, 240), 0.45, { 140, 190 }, 0)
	end
	function K.Snow(e)
		return fall(e, 1, 1, rgb(245, 248, 255), 0.1, { 8, 16 }, 6)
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
	if currentRules == "Knockout" then
		table.insert(tickers, drawKnockout(map, view, W, left, floorTop))
	end
	for _, e in ipairs(map.Effects or {}) do
		local make = K[e.Kind]
		if make then
			local step = make(e)
			if step then
				table.insert(tickers, step)
			end
		end
	end
	folder.Parent = workspace

	local t = 0
	local cw, fw = art.Cloud[3], art.Fog[3]
	conn = RunService.RenderStepped:Connect(function(dt)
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
