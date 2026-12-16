--[[ FighterArt: animated pixel fighter drawn from one sprite sheet (ReplicatedStorage.FighterArt).
	The sheet and its layout come from tools/fighter_01.py (FighterSheet.lua is generated).
	One ImageLabel shows one frame; Pixelated resampling keeps every pixel square at any size.
	FighterArt.Frame(anim, t)                     -> frame number for an animation t seconds in
	FighterArt.Draw(holder, frame, mirror, fx)     fx: { Tint = Color3?, TintAmount = number? } ]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Sheet = require(RS:WaitForChild("FighterSheet"))

local FighterArt = {}
FighterArt.Sheet = Sheet
local WHITE = Color3.new(1, 1, 1)

-- game animation names the sheet does not have
local ALIAS = { stun = "hurt", knock = "hurt" }

function FighterArt.Ready()
	local id = Config.FighterArt and Config.FighterArt.Sheet
	return type(id) == "number" and id > 0
end

function FighterArt.Has(anim)
	return Sheet.Anims[anim] ~= nil or ALIAS[anim] ~= nil
end

function FighterArt.Frame(anim, t)
	local def = Sheet.Anims[anim] or Sheet.Anims[ALIAS[anim] or ""] or Sheet.Anims.idle
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	if def.Loop then
		i = i % n + 1
	else
		i = math.min(i + 1, n)
	end
	return def.Frames[i]
end

local function root(holder)
	local r = holder:FindFirstChild("FighterRoot")
	if not r then
		r = Instance.new("Frame")
		r.Name = "FighterRoot"
		r.BackgroundTransparency = 1
		r.AnchorPoint = Vector2.new(0.5, 1)
		r.Position = UDim2.fromScale(0.5, 1)
		r.Size = UDim2.fromScale(1, 1)
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = Sheet.FrameW / Sheet.FootY -- the box ends at the feet
		ar.Parent = r
		local img = Instance.new("ImageLabel")
		img.Name = "Frame"
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 1)
		img.Size = UDim2.fromScale(1, Sheet.FrameH / Sheet.FootY)
		img.Position = UDim2.fromScale(0.5, Sheet.FrameH / Sheet.FootY)
		img.ResampleMode = Enum.ResamplerMode.Pixelated
		img.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
		img.Parent = r
		r.Parent = holder
	end
	r.ZIndex = holder.ZIndex
	r.Frame.ZIndex = holder.ZIndex
	r.Visible = true
	return r
end

function FighterArt.Draw(holder, frame, mirror, fx)
	fx = fx or {}
	local r = root(holder)
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") and c ~= r then
			c.Visible = false -- code-sprite pixels or layered art from before
		end
	end
	local i = (frame or 1) - 1 + (mirror and Sheet.Count or 0)
	local img = r.Frame
	img.Image = "rbxassetid://" .. tostring(Config.FighterArt.Sheet)
	img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	img.ImageColor3 = fx.Tint and WHITE:Lerp(fx.Tint, fx.TintAmount or 0.5) or WHITE
	return img
end

return FighterArt
