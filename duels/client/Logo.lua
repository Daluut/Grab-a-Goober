--[[
	PIXEL CLASH logo  (StarterPlayerScripts.Duels.Logo)
	One logo for the main menu and the intro. With DuelConfig.Art.Logo set (assets/duels/ui/logo_pixelclash.png,
	drawn pixel by pixel by tools/pixel_logo.py) it shows that image, crisp (pixelated resampling). Until the
	image is uploaded (ID 0) it draws the same design in type: a cyan PIXEL over a gold-to-ember CLASH with an ink
	outline, a stepped red sword cut through the word, and a light shine that sweeps across.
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
		Kit.make("ImageLabel", {
			Name = "Art",
			BackgroundTransparency = 1,
			Image = "rbxassetid://" .. id,
			ScaleType = Enum.ScaleType.Fit,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			Size = UDim2.fromScale(1, 0.86),
			ZIndex = z,
		}, f)
	else
		-- (the labels stay white: a UIGradient tints them, multiplying their colour)
		-- the sword cut: a stepped red blade-stroke under CLASH, rising left to right, a white-hot core
		for i = 0, 2 do
			local bar = Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = i == 0 and C.Red or Color3.fromRGB(150, 30, 50), BorderSizePixel = 0, Position = UDim2.fromScale((opts.Center and 0.1 or 0.02) + i * 0.07, 0.76 - i * 0.04), Size = UDim2.fromScale(0.8 - i * 0.12, 0.045), ZIndex = z }, f)
			if i == 0 then
				Kit.make("Frame", { Name = "Core", BackgroundColor3 = Color3.fromRGB(255, 240, 225), BorderSizePixel = 0, Position = UDim2.fromScale(0.1, 0.3), Size = UDim2.fromScale(0.75, 0.34), ZIndex = z }, bar)
			end
		end
		local kick = Kit.text(f, { Name = "Kicker", Text = "PIXEL", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = align, Position = UDim2.fromScale(opts.Center and 0 or 0.012, 0), Size = UDim2.fromScale(opts.Center and 1 or 0.62, 0.27), ZIndex = z + 1 })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, kick)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(150, 245, 255), Color3.fromRGB(40, 150, 220)) }, kick)
		Kit.text(f, { Name = "Shadow", Text = "CLASH", TextColor3 = C.Ink, TextXAlignment = align, Position = UDim2.fromScale(0.012, 0.33), Size = UDim2.fromScale(1, 0.5), ZIndex = z + 1 })
		local title = Kit.text(f, { Name = "Title", Text = "CLASH", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = align, Position = UDim2.fromScale(0, 0.29), Size = UDim2.fromScale(1, 0.5), ZIndex = z + 2 })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = opts.Stroke or 4 }, title)
		Kit.make("UIGradient", {
			Name = "Shine",
			Rotation = 70,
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

-- the shine sweeps across, then rests off the word (call every frame)
function Logo.Step(f, now)
	local title = f:FindFirstChild("Title")
	local shine = title and title:FindFirstChild("Shine")
	if shine then
		shine.Offset = Vector2.new(((now * 0.35) % 1.6) - 0.8, 0)
	end
end

return Logo
