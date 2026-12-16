--[[
	MENU SCENE  (ModuleScript: StarterPlayerScripts.UI.MenuScene)
	The living pixel-art environment behind every menu screen: the painted night terrace (Config.UIArt.MenuScene)
	plus the animation on top of it - drifting mist, falling cherry petals, flickering lanterns, blinking tower
	lights and slow dust motes. Until the image id is set it draws a simpler code-built skyline in the same palette.

	local scene = MenuScene.Build(parent)   -> frame (full screen)
	MenuScene.GroundY                       -> where a character should stand (fraction of screen height)
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("Config"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))

local new = Kit.new
local C = Theme.C
local MenuScene = {}
local Art = Config.UIArt
MenuScene.GroundY = Art.Ground

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- code-built stand-in: banded night sky, stars, a skyline with lit windows, the terrace
local function drawFallback(root)
	local bands = { rgb(11, 10, 26), rgb(17, 15, 44), rgb(26, 20, 64), rgb(40, 26, 84), rgb(66, 36, 104), rgb(96, 48, 112) }
	for i, c in ipairs(bands) do -- hard colour bands, no smooth gradient
		new("Frame", { Name = "SkyBand", Position = UDim2.fromScale(0, (i - 1) * 0.135), Size = UDim2.new(1, 0, 0.136, 1), BorderSizePixel = 0, BackgroundColor3 = c, Parent = root })
	end
	local rng = Random.new(7)
	for _ = 1, 70 do
		new("Frame", { Name = "Star", Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber() * 0.5), Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0, BackgroundColor3 = rng:NextNumber() < 0.3 and C.Text or rgb(138, 134, 200), Parent = root })
	end
	local moon = new("Frame", { Name = "Moon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.645, 0.24), Size = UDim2.fromOffset(104, 104), BorderSizePixel = 0, BackgroundColor3 = rgb(244, 236, 216), Parent = root })
	new("UIAspectRatioConstraint", { Parent = moon })
	local x = 0
	while x < 1 do
		local w = rng:NextNumber(0.025, 0.06)
		local top = rng:NextNumber(0.52, 0.71)
		local b = new("Frame", { Name = "Tower", Position = UDim2.fromScale(x, top), Size = UDim2.fromScale(w, Art.Ground - top), BorderSizePixel = 0, BackgroundColor3 = rgb(18, 13, 38), Parent = root })
		for _ = 1, 6 do
			new("Frame", { Name = "Window", Position = UDim2.fromScale(rng:NextNumber(0.15, 0.8), rng:NextNumber(0.05, 0.9)), Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0, BackgroundColor3 = rng:NextNumber() < 0.7 and rgb(255, 210, 122) or rgb(122, 232, 255), Parent = b })
		end
		x += w
	end
	new("Frame", { Name = "Terrace", Position = UDim2.fromScale(0, Art.Ground), Size = UDim2.fromScale(1, 1 - Art.Ground), BorderSizePixel = 0, BackgroundColor3 = rgb(12, 10, 22), Parent = root })
	new("Frame", { Name = "TerraceEdge", Position = UDim2.fromScale(0, Art.Ground), Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0, BackgroundColor3 = rgb(58, 48, 88), Parent = root })
end

function MenuScene.Build(parent)
	local root = new("Frame", { Name = "MenuScene", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Bg, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 1, Parent = parent })
	local id = tonumber(Art.MenuScene) or 0
	local mist
	if id > 0 then
		local r = Art.SceneRect
		new("ImageLabel", {
			Name = "Painted", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "rbxassetid://" .. id,
			ImageRectOffset = Vector2.new(r[1], r[2]), ImageRectSize = Vector2.new(r[3], r[4]), ScaleType = Enum.ScaleType.Crop,
			ResampleMode = Enum.ResamplerMode.Pixelated, Parent = root,
		})
		local m = Art.MistRect
		mist = {}
		for i = 0, 1 do -- two copies side by side scroll as one endless strip
			mist[i + 1] = new("ImageLabel", {
				Name = "Mist", Position = UDim2.fromScale(i, 0.2), Size = UDim2.fromScale(1, 0.22), BackgroundTransparency = 1, Image = "rbxassetid://" .. id,
				ImageRectOffset = Vector2.new(m[1], m[2]), ImageRectSize = Vector2.new(m[3], m[4]), ImageTransparency = 0.45,
				ResampleMode = Enum.ResamplerMode.Pixelated, Parent = root,
			})
		end
	else
		drawFallback(root)
	end
	-- lantern glows: a warm pixel square behind each lantern that breathes and flickers
	local glows = {}
	for i, l in ipairs(Art.Lanterns) do
		local s = l[3] * 7
		local g = new("Frame", { Name = "LanternGlow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(l[1], l[2]), Size = UDim2.fromOffset(s, s), BorderSizePixel = 0, BackgroundColor3 = rgb(255, 176, 74), BackgroundTransparency = 0.85, Parent = root })
		local core = new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = rgb(255, 210, 120), BackgroundTransparency = 0.8, Parent = g })
		glows[i] = { g = g, core = core, seed = i * 1.7 }
	end
	local blinks = {}
	for i, p in ipairs(Art.TowerLights) do
		blinks[i] = new("Frame", { Name = "TowerLight", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromOffset(6, 6), BorderSizePixel = 0, BackgroundColor3 = C.Red, Parent = root })
	end
	-- falling petals (pink pixels) and dust motes (rising, faint)
	local rng = Random.new()
	local petals = {}
	for i = 1, 22 do
		local s = rng:NextNumber() < 0.3 and 6 or 4
		petals[i] = {
			f = new("Frame", { Name = "Petal", Size = UDim2.fromOffset(s, s), BorderSizePixel = 0, BackgroundColor3 = rng:NextNumber() < 0.5 and rgb(255, 154, 200) or rgb(216, 106, 160), Parent = root }),
			x = rng:NextNumber(Art.Petals[1], Art.Petals[2]), y = rng:NextNumber(-0.1, 1), v = rng:NextNumber(0.03, 0.07), w = rng:NextNumber(0, 6.28),
		}
	end
	local motes = {}
	for i = 1, 16 do
		motes[i] = {
			f = new("Frame", { Name = "Mote", Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0, BackgroundColor3 = i % 3 == 0 and C.Cyan or rgb(190, 150, 255), BackgroundTransparency = 0.6, Parent = root }),
			x = rng:NextNumber(), y = rng:NextNumber(), v = rng:NextNumber(0.008, 0.02),
		}
	end
	local t = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not root.Parent then
			conn:Disconnect()
			return
		end
		if not root.Visible then
			return
		end
		t += dt
		if mist then
			local off = (t * 0.006) % 1
			mist[1].Position = UDim2.fromScale(-off, 0.2)
			mist[2].Position = UDim2.fromScale(1 - off, 0.2)
		end
		for _, g in ipairs(glows) do -- slow breathing plus a quick flicker now and then
			local k = 0.8 + 0.06 * math.sin(t * 2.1 + g.seed) + (math.sin(t * 17 + g.seed * 3) > 0.92 and 0.08 or 0)
			g.g.BackgroundTransparency = k
			g.core.BackgroundTransparency = k - 0.1
		end
		for i, b in ipairs(blinks) do
			b.Visible = (t * 0.8 + i * 0.37) % 1.6 < 0.4
		end
		for _, p in ipairs(petals) do
			p.y += p.v * dt
			p.x -= p.v * 0.9 * dt
			p.w += dt * 2.4
			if p.y > Art.Ground + 0.02 then
				p.y, p.x = rng:NextNumber(-0.12, 0), rng:NextNumber(Art.Petals[1], Art.Petals[2])
			end
			p.f.Position = UDim2.fromScale(p.x + math.sin(p.w) * 0.008, p.y)
		end
		for _, m in ipairs(motes) do
			m.y -= m.v * dt
			if m.y < 0.05 then
				m.y, m.x = Art.Ground, rng:NextNumber()
			end
			m.f.Position = UDim2.fromScale(m.x + math.sin(t + m.x * 9) * 0.004, m.y)
		end
	end)
	return root
end

return MenuScene
