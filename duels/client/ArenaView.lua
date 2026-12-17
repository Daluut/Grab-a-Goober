--[[
	ARENA VIEW  (StarterPlayerScripts.Duels.ArenaView)
	Draws the Lantern Shrine from one image (assets/duels/arena.png -> DuelConfig.Art.Arena) on three flat
	layers behind the fighters - sky, shrine, platform - each sized so one art pixel is exactly as big on
	screen as one fighter pixel. Then animates it, always in whole art pixels so nothing smears:
	  drifting clouds and valley fog, twinkling stars, flickering stone and paper lanterns,
	  cherry petals falling from the tree, embers rising from the lanterns.
	Until the image id is set, flat colour bands stand in so the stage is still playable.

	ArenaView.Build()   (re)builds for the current screen shape; called again if the window changes shape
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

local function image(parent, rect, x, y, z, transparency)
	local id = tonumber(DuelConfig.Art.Arena) or 0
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

function ArenaView.Build()
	if folder then
		folder:Destroy()
	end
	if conn then
		conn:Disconnect()
	end
	folder = Instance.new("Folder")
	folder.Name = "ArenaView"
	local view = CameraRig.View()
	S = view.Scale
	layers = {}
	local hasArt = (tonumber(DuelConfig.Art.Arena) or 0) > 0
	local W = A.Sky[3]
	local left = -W / 2 * P
	local floorTop = A.FloorY + A.FeetRow * P -- the floor image's top edge (feet stand FeetRow rows below it)

	-- past the art's edges: plain colours (a wide or zoomed-out screen can see beyond the 576 px sky)
	local BW, BH = W * 3, A.Sky[4] * 3
	local back = layer("Backdrop", BW, BH, left - W * P, floorTop + BH / 2 * P, -6.5, view)
	local bd, uf = A.Backdrop or { 0, 0, 0 }, A.Underfloor or { 0, 0, 0 }
	frame(back, 0, 0, BW, BH / 2, rgb(bd[1], bd[2], bd[3]), 0, 1)
	frame(back, 0, BH / 2, BW, BH / 2, rgb(uf[1], uf[2], uf[3]), 0, 1)
	local sky = layer("Sky", W, A.Sky[4], left, floorTop + A.SkyTop * P, -6, view)
	local mid = layer("Shrine", W, A.Mid[4], left, floorTop + A.Mid[4] * P, -3, view)
	local floor = layer("Platform", W, A.Floor[4], left, floorTop, -0.3, view)

	local clouds, fogs, stars, glows, petals, embers = {}, {}, {}, {}, {}, {}
	local rng = Random.new(7)
	if hasArt then
		image(sky, A.Sky, 0, 0, 1)
		image(mid, A.Mid, 0, 0, 2)
		image(floor, A.Floor, 0, 0, 1)
		for i = 0, 2 do -- three copies of each strip wrap seamlessly as they drift
			clouds[i + 1] = image(sky, A.Cloud, i * A.Cloud[3], 52, 3, 0.25)
			fogs[i + 1] = image(sky, A.Fog, i * A.Fog[3], A.SkyTop - 30, 4, 0.2)
		end
	else
		warn("[Duels] DuelConfig.Art.Arena is 0: upload assets/duels/arena.png and paste its id. Drawing stand-in colours.")
		local bands = { rgb(11, 10, 30), rgb(26, 22, 66), rgb(56, 33, 94), rgb(122, 44, 98), rgb(194, 69, 90), rgb(23, 14, 44) }
		for i, c in ipairs(bands) do
			frame(sky, 0, (i - 1) * 43, W, 43, c, 0, 1)
		end
		frame(floor, 0, 0, W, 16, rgb(67, 61, 96), 0, 1)
		frame(floor, 0, 16, W, 4, rgb(138, 132, 178), 0, 1)
		frame(floor, 0, 20, W, 44, rgb(38, 34, 58), 0, 1)
	end
	-- twinkling stars: a few single pixels that blink on their own rhythm
	for i = 1, 14 do
		stars[i] = { f = frame(sky, rng:NextInteger(0, W - 1), rng:NextInteger(2, 110), 1, 1, Color3.new(1, 1, 1), 0, 2), r = rng:NextNumber(1.5, 4), p = rng:NextNumber(0, 6) }
	end
	-- lantern glows: warm squares in two rings that breathe and flicker
	local function glow(x, y, size, strength)
		local outer = frame(mid, x - size, y - size, size * 2, size * 2, rgb(255, 150, 60), 0.9, 3)
		local inner = frame(mid, x - size // 2, y - size // 2, size, size, rgb(255, 214, 130), 0.82, 3)
		table.insert(glows, { outer = outer, inner = inner, x = x, y = y, s = size, k = strength, seed = rng:NextNumber(0, 100) })
	end
	for _, l in ipairs(A.StoneLights) do
		glow(l[1], l[2], 9, 1)
	end
	for _, l in ipairs(A.PaperLights) do
		glow(l[1], l[2], 6, 0.7)
	end
	-- cherry petals (falling from the tree, drifting left on the wind) and embers (rising from the lanterns)
	local tree = A.PetalTree
	local function resetPetal(p, anywhere)
		p.x = tree[1] + rng:NextNumber(-tree[3], tree[3])
		p.y = anywhere and rng:NextNumber(tree[2], A.Mid[4]) or tree[2] + rng:NextNumber(-tree[3] / 2, tree[3] / 2)
		p.vx, p.vy = rng:NextNumber(-9, -4), rng:NextNumber(6, 11)
		p.ph = rng:NextNumber(0, 6.28)
	end
	for i = 1, 12 do
		local p = { f = frame(mid, 0, 0, 1, 1, i % 3 == 0 and rgb(255, 196, 220) or rgb(226, 122, 172), 0, 4) }
		resetPetal(p, true)
		petals[i] = p
	end
	local function resetEmber(e)
		local l = A.StoneLights[rng:NextInteger(1, #A.StoneLights)]
		e.x, e.y = l[1] + rng:NextNumber(-3, 3), l[2] - 6
		e.vy, e.life, e.age = rng:NextNumber(-6, -3), rng:NextNumber(1.5, 3), 0
	end
	for i = 1, 6 do
		local e = { f = frame(mid, 0, 0, 1, 1, rgb(255, 190, 90), 0, 4) }
		resetEmber(e)
		e.age = rng:NextNumber(0, e.life)
		embers[i] = e
	end
	folder.Parent = workspace

	local t = 0
	local cw, fw = A.Cloud[3], A.Fog[3]
	conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		t += dt
		local cOff = math.floor(t * 3) % cw -- clouds 3 px/s, fog 6 px/s: whole pixels only
		local fOff = math.floor(t * 6) % fw
		for i, c in ipairs(clouds) do
			c.Position = px((i - 1) * cw - cOff, 52)
		end
		for i, f in ipairs(fogs) do
			f.Position = px((i - 1) * fw - fOff, A.SkyTop - 30)
		end
		for _, s in ipairs(stars) do
			s.f.BackgroundTransparency = math.sin(t * s.r + s.p) > 0.6 and 0.7 or 0
		end
		for _, g in ipairs(glows) do
			local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
			g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * g.k, 0.82, 0.96)
			g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * g.k, 0.66, 0.92)
			local grow = n > 0.45 and 1 or 0 -- the flame swells by one pixel now and then
			g.outer.Position = px(g.x - g.s - grow, g.y - g.s - grow)
			g.outer.Size = px((g.s + grow) * 2, (g.s + grow) * 2)
		end
		for _, p in ipairs(petals) do
			p.x += (p.vx + math.sin(t * 2 + p.ph) * 6) * dt
			p.y += p.vy * dt
			if p.y > A.Mid[4] - 2 or p.x < -2 then
				resetPetal(p, false)
			end
			p.f.Position = px(math.floor(p.x), math.floor(p.y))
		end
		for _, e in ipairs(embers) do
			e.age += dt
			e.y += e.vy * dt
			if e.age > e.life then
				resetEmber(e)
			end
			e.f.BackgroundTransparency = math.clamp(e.age / e.life, 0, 1)
			e.f.Position = px(math.floor(e.x + math.sin(e.age * 3) * 1.5), math.floor(e.y))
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
