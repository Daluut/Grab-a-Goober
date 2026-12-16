--[[ CharArt: hi-res layered character art (paper doll).
     The art lives in a few atlas images made by tools/character_art.py (assets/characters/atlas_N.png).
     Each layer (skin, outfit, hairstyle, eyes, weapon...) is an ImageLabel cut out of an atlas; recolourable
     layers are greyscale and tinted with ImageColor3. Until the atlas ids are pasted into
     Config.CharacterArt.Atlases the game keeps using the code-drawn sprites (Sprites.lua). ]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Sprites = require(RS:WaitForChild("Sprites"))
local Map = require(RS:WaitForChild("CharArtMap"))

local CharArt = {}
CharArt.Map = Map

local poseCol = {}
for i, p in ipairs(Map.Poses) do
	poseCol[p] = i - 1
end
local EYES = { "Round", "Sharp", "Sleepy", "Determined" }
local RACE_EYE = { AncientBloodline = "Mark", Spiritborn = "Wisp", Astral = "Star" }
local WHITE = Color3.new(1, 1, 1)

-- true once every atlas has an uploaded image id
function CharArt.Ready()
	local ids = Config.CharacterArt and Config.CharacterArt.Atlases
	if not ids then
		return false
	end
	for i = 1, Map.Atlases do
		if (tonumber(ids[i]) or 0) == 0 then
			return false
		end
	end
	return true
end

-- Layer keys for a look, back to front. Keys missing from the map are skipped.
function CharArt.Layers(opts, aura)
	local list = {}
	local function add(key)
		if Map.Layers[key] then
			table.insert(list, key)
		end
	end
	local hair, acc, race = opts.Hair or "Spiky", opts.Accessory or "None", opts.Race
	local cloth, weapon = opts.Clothing or "Gi", opts.Weapon or "None"
	local eye = EYES[opts.EyeShape or 1] or "Round"
	if aura then
		add("Aura")
	end
	if acc == "Cape" then
		add("Acc.Cape")
	end
	add("HairBack." .. hair)
	if race then
		add("RaceBack." .. race)
	end
	add("Skin")
	add("Legs")
	add("Boots")
	add("Top." .. cloth)
	add("Trim." .. cloth)
	add("Belt")
	if opts.Blink then
		add("Face.Blink")
	else
		add("Iris." .. eye) -- iris under the face layer, so lashes and catch lights sit on top
		add("Face." .. eye)
	end
	if opts.Face and opts.Face ~= "Clean" then
		add("Mark." .. opts.Face)
	end
	if race == "AncientBloodline" then
		add("Mark.Bloodline")
	end
	add("Hair." .. hair)
	if race then
		add("RaceFront." .. race)
	end
	add("ArmFront")
	add("Sleeve." .. cloth)
	add("Cuff." .. cloth)
	if weapon == "Gauntlets" then
		add("Gauntlets")
	elseif acc == "Gloves" or cloth == "Robe" then -- the long coat comes with fingerless gloves (key art)
		add("Gloves")
	end
	if weapon ~= "None" then
		add("Weapon." .. weapon)
	end
	if acc ~= "None" and acc ~= "Cape" and acc ~= "Gloves" then
		add("Acc." .. acc)
	end
	return list
end

local function tintFor(name, colors, opts, aura)
	if name == "Skin" then
		return colors.Skin
	elseif name == "Hair" then
		return colors.Hair
	elseif name == "Eye" then
		local r = RACE_EYE[opts.Race or ""]
		return r and Sprites.RaceColors[r] or colors.Eye
	elseif name == "Outfit" then
		return colors.Outfit
	elseif name == "Legs" then
		return (opts.Clothing == "Bodysuit") and colors.Outfit or colors.Outfit2
	elseif name == "Accent" then
		return colors.Accent
	elseif name == "Acc" then
		return colors.Acc or colors.Accent
	elseif name == "Aura" then
		return aura or WHITE
	end
	return WHITE
end

--[[ Draw a character into `holder` with image layers. The layers live in an "ArtRoot" frame that keeps the
     art's aspect ratio, bottom-centred in the holder; every layer is a cropped piece placed by its offset.
     fx: { Aura = Color3?, AuraTick = number?, Tint = Color3?, TintAmount = number? } ]]
local function artRoot(holder)
	local root = holder:FindFirstChild("ArtRoot")
	if not root then
		root = Instance.new("Frame")
		root.Name = "ArtRoot"
		root.BackgroundTransparency = 1
		root.AnchorPoint = Vector2.new(0.5, 1)
		root.Position = UDim2.fromScale(0.5, 1)
		root.Size = UDim2.fromScale(1, 1)
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = Map.FrameW / Map.FrameH
		ar.Parent = root
		root.Parent = holder
	end
	root.ZIndex = holder.ZIndex
	root.Visible = true
	return root
end

function CharArt.Draw(holder, colors, opts, pose, mirror, fx)
	fx = fx or {}
	local ids = Config.CharacterArt.Atlases
	local keys = CharArt.Layers(opts, fx.Aura)
	local col = (poseCol[pose] or 0) + 1
	local fw, fh = Map.FrameW, Map.FrameH
	local head = Map.HeadPos[col]
	local root = artRoot(holder)
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") and c ~= root then
			c.Visible = false -- pixel frames left over from the code sprite
		end
	end
	local pool = {}
	for _, c in ipairs(root:GetChildren()) do
		if c:IsA("ImageLabel") then
			table.insert(pool, c)
		end
	end
	local used = 0
	for i, key in ipairs(keys) do
		local rec = Map.Layers[key]
		local f = rec.Head and rec.F or rec.F[col]
		if f then
			used += 1
			local img = pool[used]
			if not img then
				img = Instance.new("ImageLabel")
				img.Name = "ArtLayer"
				img.BackgroundTransparency = 1
				img.ScaleType = Enum.ScaleType.Stretch
				img.ResampleMode = Enum.ResamplerMode.Pixelated
				img.Parent = root
				pool[used] = img
			end
			local w, h = f[4], f[5]
			local ox, oy = f[6], f[7]
			if rec.Head then
				ox, oy = ox + head[1], oy + head[2]
			end
			local left = mirror and (fw - ox - w) or ox
			img.Position = UDim2.fromScale(left / fw, oy / fh)
			img.Size = UDim2.fromScale(w / fw, h / fh)
			img.Image = "rbxassetid://" .. tostring(ids[f[1]])
			-- a negative rect width mirrors the piece (facing left)
			img.ImageRectOffset = Vector2.new(f[2] + (mirror and w or 0), f[3])
			img.ImageRectSize = Vector2.new(mirror and -w or w, h)
			local tint = rec.Tint
			if key == "Gloves" and opts.Accessory ~= "Gloves" then
				tint = "Accent"
			end
			local c = tintFor(tint, colors, opts, fx.Aura)
			if fx.Tint and key ~= "Aura" then
				c = c:Lerp(fx.Tint, fx.TintAmount or 0.5)
			end
			img.ImageColor3 = c
			img.ImageTransparency = (key == "Aura") and (((fx.AuraTick or 0) % 2 == 0) and 0.1 or 0.4) or 0
			img.ZIndex = holder.ZIndex + i
			img.Visible = true
		end
	end
	for i = used + 1, #pool do
		pool[i].Visible = false
	end
end

--[[ One call for every place that shows a character: uses the layered art when it is uploaded,
     otherwise the code-drawn pixel sprite. Same fx as Draw. ]]
function CharArt.Paint(holder, colors, opts, pose, mirror, fx)
	if CharArt.Ready() then
		CharArt.Draw(holder, colors, opts, pose, mirror, fx)
		return
	end
	fx = fx or {}
	local grid = Sprites.Build(colors, opts, pose)
	if fx.Aura then
		grid = Sprites.WithAura(grid, fx.Aura, fx.AuraTick or 0)
	end
	if fx.Tint then
		grid = Sprites.Tint(grid, fx.Tint, fx.TintAmount or 0.5)
	end
	Sprites.Draw(holder, grid, mirror)
end

return CharArt
