--[[
	PIXEL CLASH logo  (StarterPlayerScripts.Duels.Logo)
	One logo for the main menu and the intro. With DuelConfig.Art.Logo set (assets/duels/ui/logo_pixelclash.png,
	drawn pixel by pixel by tools/pixel_logo.py) it shows that image, crisp (pixelated resampling). Until the
	image is uploaded (ID 0) it draws the same design in type: a cyan PIXEL over a gold-to-ember CLASH with an ink
	outline, on a thick red brush stroke behind the word, and a gold shine that sweeps across every 5 seconds
	(on the image too, once its white silhouette DuelConfig.Art.LogoShine is uploaded).
	Logo.Build(parent, props) -> frame; frame.Title (the CLASH label, text version) carries the Shine gradient.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local Logo = {}
local C = Kit.C
Logo.Name = "PIXEL CLASH"

function Logo.ImageId()
	local id = DuelConfig.Art.Logo
	return (type(id) == "number" and id > 0) and id or nil
end

function Logo.ShineId()
	local id = DuelConfig.Art.LogoShine
	return (type(id) == "number" and id > 0) and id or nil
end

Logo.ShineEvery = 5 -- seconds between the gold shine's sweeps
Logo.ShineTime = 0.9 -- seconds one sweep takes

-- the thick red brush stroke behind CLASH: pixel rows rising left to right, ragged dry-brush ends, a light top
-- edge and a dark underside. Drawn first, so the letters sit on it (the word is not crossed out).
local function brush(f, z, center)
	-- (the type CLASH fills about 72% of the logo's width when left-aligned)
	local box = Kit.make("Frame", { Name = "Brush", BackgroundTransparency = 1, Position = UDim2.fromScale(center and 0.14 or -0.03, 0.47), Size = UDim2.fromScale(center and 0.72 or 0.8, 0.4), ZIndex = z }, f)
	local ROWS = 7
	local rnd = Random.new(7)
	for r = 1, ROWS do -- r = 1 is the top row
		local lift = (ROWS - r) / (ROWS - 1) -- the stroke rises to the right: higher rows sit further right
		local mid = math.abs(r - (ROWS + 1) / 2) / ((ROWS - 1) / 2) -- 0 in the middle row, 1 at the edges
		local x0 = 0.02 + lift * 0.1 + mid * 0.05 + rnd:NextNumber(0, 0.03)
		local x1 = 0.86 + lift * 0.1 - mid * 0.06 - rnd:NextNumber(0, 0.03)
		local col = r == 1 and Color3.fromRGB(255, 120, 110) or (r == ROWS and Color3.fromRGB(150, 22, 44) or Color3.fromRGB(232, 56, 64))
		local y = (r - 1) / ROWS
		Kit.make("Frame", { Name = "Row" .. r, BackgroundColor3 = col, BorderSizePixel = 0, Position = UDim2.fromScale(x0, y), Size = UDim2.fromScale(x1 - x0, 1 / ROWS + 0.004), ZIndex = z }, box)
		-- dry-brush flecks past the ends
		for k = 1, 2 do
			local fx = k == 1 and (x0 - rnd:NextNumber(0.015, 0.05)) or (x1 + rnd:NextNumber(0.005, 0.04))
			Kit.make("Frame", { Name = "Fleck" .. r .. "_" .. k, BackgroundColor3 = col, BorderSizePixel = 0, Position = UDim2.fromScale(fx, y), Size = UDim2.fromScale(rnd:NextNumber(0.006, 0.018), 1 / ROWS), ZIndex = z }, box)
		end
	end
	return box
end

function Logo.Build(parent, props, opts)
	opts = opts or {}
	local z = opts.ZIndex or 1
	local f = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	local align = opts.Center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	local id = Logo.ImageId()
	if id then
		local art = Kit.make("ImageLabel", {
			Name = "Art",
			BackgroundTransparency = 1,
			Image = "rbxassetid://" .. id,
			ScaleType = Enum.ScaleType.Fit,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromScale(1, 0.86),
			ZIndex = z,
		}, f)
		local sid = Logo.ShineId()
		if sid then -- the white silhouette, shown only inside a moving band, tinted gold: the shine
			local sh = Kit.make("ImageLabel", {
				Name = "ArtShine",
				BackgroundTransparency = 1,
				Image = "rbxassetid://" .. sid,
				ImageColor3 = Color3.fromRGB(255, 236, 150),
				ScaleType = Enum.ScaleType.Fit,
				ResampleMode = Enum.ResamplerMode.Pixelated,
				Size = art.Size,
				ZIndex = z + 1,
			}, f)
			Kit.make("UIGradient", {
				Name = "Shine",
				Rotation = 70,
				Offset = Vector2.new(-1, 0),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }),
			}, sh)
		end
	else
		-- (the labels stay white: a UIGradient tints them, multiplying their colour)
		brush(f, z, opts.Center)
		local kick = Kit.text(f, { Pixel = true, Name = "Kicker", Text = "PIXEL", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = align, Position = UDim2.fromScale(opts.Center and 0 or 0.012, 0), Size = UDim2.fromScale(opts.Center and 1 or 0.62, 0.27), ZIndex = z + 1 })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, kick)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(150, 245, 255), Color3.fromRGB(40, 150, 220)) }, kick)
		Kit.text(f, { Pixel = true, Name = "Shadow", Text = "CLASH", TextColor3 = C.Ink, TextXAlignment = align, Position = UDim2.fromScale(0.012, 0.33), Size = UDim2.fromScale(1, 0.5), ZIndex = z + 1 })
		local title = Kit.text(f, { Pixel = true, Name = "Title", Text = "CLASH", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = align, Position = UDim2.fromScale(0, 0.29), Size = UDim2.fromScale(1, 0.5), ZIndex = z + 2 })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = opts.Stroke or 4 }, title)
		Kit.make("UIGradient", {
			Name = "Shine",
			Rotation = 70,
			Offset = Vector2.new(-0.8, 0),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 120)),
				ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 200, 70)),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 0.94)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(250, 170, 50)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 40)),
			}),
		}, title)
	end
	return f
end

-- the gold shine sweeps across once every Logo.ShineEvery seconds, then rests off the word (call every frame)
function Logo.Step(f, now)
	local k = (now % Logo.ShineEvery) / Logo.ShineTime -- 0..1 while sweeping
	local title = f:FindFirstChild("Title")
	local shine = title and title:FindFirstChild("Shine")
	if shine then
		shine.Offset = Vector2.new(k < 1 and (-0.8 + 1.6 * k) or -0.8, 0)
	end
	local art = f:FindFirstChild("ArtShine")
	local g = art and art:FindFirstChild("Shine")
	if g then
		g.Offset = Vector2.new(k < 1 and (-1 + 2 * k) or -1, 0)
	end
end

return Logo
