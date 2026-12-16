--[[ FighterArt: animated pixel fighters (the player and every enemy) drawn from sprite sheets.
	Sheets and layout come from tools/fighters.py (FighterSheet.lua is generated).
	One ImageLabel shows one frame; Pixelated resampling keeps every pixel square at any size.
	FighterArt.Ready(char)                            -> true once that character's sheet id is set
	FighterArt.Frame(char, anim, t)                   -> frame number for an animation t seconds in
	FighterArt.Draw(holder, char, frame, mirror, fx)  fx: { Tint = Color3?, TintAmount = number? }
	The player is FighterArt.Layered: Fighter 01's rig cut into greyscale layers (skin, top, bottom, accent, eyes,
	one per hairstyle, two bodies) that are tinted with the player's own colours:
	FighterArt.LayersReady()                          -> true once every layers_N sheet id is set
	FighterArt.Parts(look)                            -> body, hairstyle (or nil), colours (from a saved look)
	FighterArt.DrawLayered(holder, look, frame, mirror, fx) ]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Sheet = require(RS:WaitForChild("FighterSheet"))

local FighterArt = {}
FighterArt.Sheet = Sheet
FighterArt.Player = "Fighter01"
FighterArt.Layered = "@Player" -- pass to Frame() for the layered player's animation tables
local WHITE = Color3.new(1, 1, 1)

local function sheetId(ch)
	local ids = Config.FighterArt and Config.FighterArt.Sheets
	local id = ids and ch and ids[ch.Sheet]
	return type(id) == "number" and id > 0 and id or nil
end

function FighterArt.Ready(char)
	return sheetId(Sheet.Characters[char or FighterArt.Player]) ~= nil
end

local function animOf(ch, anim)
	return ch.Anims[anim] or ch.Anims[Sheet.Alias[anim] or ""] or ch.Anims.idle
end

function FighterArt.Has(char, anim)
	local ch = Sheet.Characters[char]
	return ch ~= nil and (ch.Anims[anim] ~= nil or ch.Anims[Sheet.Alias[anim] or ""] ~= nil)
end

function FighterArt.LayersReady()
	local L = Sheet.Layers
	local ids = Config.FighterArt and Config.FighterArt.Layers
	if not L or not ids then
		return false
	end
	for i = 1, L.Sheets do
		if type(ids[i]) ~= "number" or ids[i] <= 0 then
			return false
		end
	end
	return true
end

function FighterArt.Frame(char, anim, t)
	local ch = char == FighterArt.Layered and Sheet.Layers or Sheet.Characters[char] or Sheet.Characters[FighterArt.Player]
	local def = animOf(ch, anim)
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

function FighterArt.Draw(holder, char, frame, mirror, fx)
	fx = fx or {}
	local ch = Sheet.Characters[char] or Sheet.Characters[FighterArt.Player]
	local r = root(holder)
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") and c ~= r then
			c.Visible = false -- code-sprite pixels or layered art from before
		end
	end
	local i = ch.Start + (frame or 1) - 1 + (mirror and ch.Count or 0)
	local img = r.Frame
	img.Image = "rbxassetid://" .. tostring(sheetId(ch) or 0)
	img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	img.ImageColor3 = fx.Tint and WHITE:Lerp(fx.Tint, fx.TintAmount or 0.5) or WHITE
	return img
end

----------------------------------------------------------------
-- the layered, recolourable player
----------------------------------------------------------------
local function pick(list, v, default)
	if type(v) == "number" then
		return list[v] or default
	end
	return v or default
end

-- body name, hairstyle name (nil = bald) and the colour of every tinted layer, from a saved look
function FighterArt.Parts(look)
	look = look or Config.DefaultAppearance
	local L, P, D = Sheet.Layers, Config.Palettes, Config.DefaultAppearance
	local body = pick(Config.Bodies, look.Body, "Male")
	if not (L and L.Body[body]) then
		body = "Male"
	end
	local hair = pick(Config.HairStyles, look.Hair, "Spiky")
	if hair == "Bald" then
		hair = nil
	elseif not (L and L.Hair[hair]) then
		hair = "Spiky"
	end
	local function col(pal, key)
		return P[pal][look[key] or D[key]] or P[pal][D[key]] or WHITE
	end
	return body, hair, {
		Skin = col("Skin", "Skin"), Hair = col("Hair", "HairColor"), Eye = col("Eye", "Eye"),
		Top = col("Outfit", "Outfit"), Bottom = col("Outfit", "Outfit2"), Accent = col("Outfit", "Accent"),
	}
end

-- draw order, bottom to top: the tinted body layers, the body's base (outline, whites, shine), hair, hair shine
local ORDER = { "Skin", "Top", "Bottom", "Accent", "Eye", "Base", "Hair", "HairTop" }

local function layerRoot(holder)
	local r = holder:FindFirstChild("LayeredRoot")
	if not r then
		r = Instance.new("Frame")
		r.Name = "LayeredRoot"
		r.BackgroundTransparency = 1
		r.AnchorPoint = Vector2.new(0.5, 1)
		r.Position = UDim2.fromScale(0.5, 1)
		r.Size = UDim2.fromScale(1, 1)
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = Sheet.FrameW / Sheet.FootY
		ar.Parent = r
		for i, name in ipairs(ORDER) do
			local img = Instance.new("ImageLabel")
			img.Name = name
			img.BackgroundTransparency = 1
			img.AnchorPoint = Vector2.new(0.5, 1)
			img.Size = UDim2.fromScale(1, Sheet.FrameH / Sheet.FootY)
			img.Position = UDim2.fromScale(0.5, Sheet.FrameH / Sheet.FootY)
			img.ResampleMode = Enum.ResamplerMode.Pixelated
			img.LayoutOrder = i
			img.Parent = r
		end
		r.Parent = holder
	end
	r.ZIndex = holder.ZIndex
	for _, img in ipairs(r:GetChildren()) do
		if img:IsA("ImageLabel") then
			img.ZIndex = holder.ZIndex + img.LayoutOrder - 1
		end
	end
	r.Visible = true
	return r
end

local function show(img, sheet, start, frame, mirror)
	local ids = Config.FighterArt.Layers
	local i = start + (frame or 1) - 1
	local x, y = (i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH
	img.Image = "rbxassetid://" .. tostring(ids[sheet] or 0)
	if mirror then
		-- a negative rect reads the frame right to left: the sheets are stored facing right only
		img.ImageRectOffset = Vector2.new(x + Sheet.FrameW, y)
		img.ImageRectSize = Vector2.new(-Sheet.FrameW, Sheet.FrameH)
	else
		img.ImageRectOffset = Vector2.new(x, y)
		img.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
	end
	img.Visible = true
end

function FighterArt.DrawLayered(holder, look, frame, mirror, fx)
	fx = fx or {}
	local L = Sheet.Layers
	local body, hair, cols = FighterArt.Parts(look)
	local r = layerRoot(holder)
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") and c ~= r then
			c.Visible = false
		end
	end
	local function tint(c)
		return fx.Tint and c:Lerp(fx.Tint, fx.TintAmount or 0.5) or c
	end
	local parts = L.Body[body]
	for _, name in ipairs({ "Skin", "Top", "Bottom", "Accent", "Eye", "Base" }) do
		local img = r[name]
		show(img, parts[name].Sheet, parts[name].Start, frame, mirror)
		img.ImageColor3 = tint(cols[name] or WHITE)
	end
	local h = hair and L.Hair[hair]
	r.Hair.Visible, r.HairTop.Visible = h ~= nil, h ~= nil
	if h then
		show(r.Hair, h.Sheet, h.Start, frame, mirror)
		r.Hair.ImageColor3 = tint(cols.Hair)
		show(r.HairTop, h.TopSheet, h.TopStart, frame, mirror)
		r.HairTop.ImageColor3 = tint(WHITE)
	end
	return r
end

return FighterArt
