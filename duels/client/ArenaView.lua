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

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function frame(parent, x, y, w, h, color, transparency, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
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
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Position = UDim2.fromOffset(x or 0, y or 0)
	img.Size = UDim2.fromOffset(rect[3], rect[4])
	img.ImageTransparency = transparency or 0
	img.ZIndex = z or 1
	img.Parent = parent
	return img
end

-- One flat layer: a w x h art-pixel canvas whose top-left sits at (left, top) in stage studs, pushed back
-- to depth z and scaled up so it still covers the same screen area at the same pixel size.
local function layer(name, w, h, left, top, z, view)
	local k = (view.Distance - z) / view.Distance -- z < 0 is further away
	local cx, cy = (left + w * P / 2) * k, view.CenterY + ((top - h * P / 2) - view.CenterY) * k
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(w * P * k, h * P * k, 0.05)
	part.CFrame = CFrame.new(cx, cy, z)
	part.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Canvas"
	gui.Face = Enum.NormalId.Back -- the +Z face, toward the camera
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 1 / (P * k) -- one GUI pixel = one art pixel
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
	local hasArt = (tonumber(DuelConfig.Art.Arena) or 0) > 0
	local W = A.Sky[3]
	local left = -W / 2 * P
	local floorTop = A.FloorY + A.FeetRow * P -- the floor image's top edge (feet stand FeetRow rows below it)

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
			c.Position = UDim2.fromOffset((i - 1) * cw - cOff, 52)
		end
		for i, f in ipairs(fogs) do
			f.Position = UDim2.fromOffset((i - 1) * fw - fOff, A.SkyTop - 30)
		end
		for _, s in ipairs(stars) do
			s.f.BackgroundTransparency = math.sin(t * s.r + s.p) > 0.6 and 0.7 or 0
		end
		for _, g in ipairs(glows) do
			local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
			g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * g.k, 0.82, 0.96)
			g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * g.k, 0.66, 0.92)
			local grow = n > 0.45 and 1 or 0 -- the flame swells by one pixel now and then
			g.outer.Position = UDim2.fromOffset(g.x - g.s - grow, g.y - g.s - grow)
			g.outer.Size = UDim2.fromOffset((g.s + grow) * 2, (g.s + grow) * 2)
		end
		for _, p in ipairs(petals) do
			p.x += (p.vx + math.sin(t * 2 + p.ph) * 6) * dt
			p.y += p.vy * dt
			if p.y > A.Mid[4] - 2 or p.x < -2 then
				resetPetal(p, false)
			end
			p.f.Position = UDim2.fromOffset(math.floor(p.x), math.floor(p.y))
		end
		for _, e in ipairs(embers) do
			e.age += dt
			e.y += e.vy * dt
			if e.age > e.life then
				resetEmber(e)
			end
			e.f.BackgroundTransparency = math.clamp(e.age / e.life, 0, 1)
			e.f.Position = UDim2.fromOffset(math.floor(e.x + math.sin(e.age * 3) * 1.5), math.floor(e.y))
		end
	end)
	return folder
end

return ArenaView
