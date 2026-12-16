--[[
	ANIME MULTIVERSE RPG  -  SERVER
	Script type : Script (normal Script, NOT LocalScript)
	Name        : GameServer
	Location    : ServerScriptService

	Server-authoritative: the client only asks ("I pressed light attack facing right"); the server
	checks cooldowns, energy, stun and range, then decides every hit, damage number, XP and drop.

	Sections:
	  1. Setup + remotes            6. Abilities
	  2. Profiles + saving          7. Enemy AI + bosses
	  3. World builder              8. Rewards, quests, races
	  4. Fighters + stats           9. Remote handlers
	  5. Damage + melee            10. Main loops
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")

local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local now = os.clock
local function serverTime()
	return Workspace:GetServerTimeNow()
end

----------------------------------------------------------------
-- 1. SETUP + REMOTES
----------------------------------------------------------------
local Remotes = RS:FindFirstChild("Remotes") or Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = RS
local function remote(class, name)
	local r = Remotes:FindFirstChild(name) or Instance.new(class)
	r.Name = name
	r.Parent = Remotes
	return r
end
local Net = remote("RemoteEvent", "Net") -- both directions, first arg = message name
local Fn = remote("RemoteFunction", "Fn") -- client asks for data

local WorldFolder = Workspace:FindFirstChild("Worlds") or Instance.new("Folder")
WorldFolder.Name = "Worlds"
WorldFolder.Parent = Workspace
local FighterFolder = Workspace:FindFirstChild("Fighters") or Instance.new("Folder")
FighterFolder.Name = "Fighters"
FighterFolder.Parent = Workspace

-- the game builds its own worlds: remove the template baseplate if the place still has one
local baseplate = Workspace:FindFirstChild("Baseplate")
if baseplate then
	baseplate:Destroy()
end

Lighting.GlobalShadows = false
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(170, 170, 170)
Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
Lighting.ClockTime = 13
Players.CharacterAutoLoads = false

local WorldById = {}
local WorldIndex = {}
for i, w in ipairs(Config.Worlds) do
	WorldById[w.Id] = w
	WorldIndex[w.Id] = i
end
local worldX0, worldBounds, worldAt = Config.WorldX0, Config.WorldBounds, Config.WorldAt

----------------------------------------------------------------
-- 2. PROFILES + SAVING
----------------------------------------------------------------
local Store
pcall(function()
	Store = DataStoreService:GetDataStore(Config.DataStoreName)
end)
local Profiles = {} -- [player] = profile
local Systems = {} -- loaded from ServerScriptService.Systems near the end of this script

local STAT_KEYS = Config.StatOrder

local function zeroStats()
	local t = {}
	for _, k in ipairs(STAT_KEYS) do
		t[k] = 0
	end
	return t
end

-- Random starting roll: StartingStatPool split over STR/SPD/DEF/ENG (each at least 2) + POT in its own range.
local function rollStats()
	local s = { STR = 2, SPD = 2, DEF = 2, ENG = 2, POT = 0 }
	local keys = { "STR", "SPD", "DEF", "ENG" }
	for _ = 1, Config.StartingStatPool - 8 do
		local k = keys[math.random(1, 4)]
		s[k] += 1
	end
	s.POT = math.random(Config.StartingPotential.Min, Config.StartingPotential.Max)
	return s
end

-- Flat stat bonuses from equipped gear (Content.Items[..].Stats)
local function gearBonus(prof)
	local b = zeroStats()
	for _, uid in pairs(prof.Gear or {}) do
		local entry = prof.Inventory and prof.Inventory[uid]
		local item = entry and Content.Items[entry.Id]
		if item and item.Stats then
			for k, v in pairs(item.Stats) do
				if b[k] then
					b[k] += v
				end
			end
		end
	end
	return b
end

-- Stats = Base (rolled) + Invested (stat points) + Trained (training grounds) + gear. Only Invested is refunded by a respec.
local function syncStats(prof)
	local gear = gearBonus(prof)
	for _, k in ipairs(STAT_KEYS) do
		prof.Stats[k] = math.max(0, (prof.Base[k] or 0) + (prof.Invested[k] or 0) + (prof.Trained[k] or 0) + gear[k])
	end
end

-- Add `n` of an item. Stackable items merge into one entry; gear gets one entry per copy.
-- Inventory keys are strings ("i12") so the table saves cleanly to a DataStore.
local function giveItem(prof, id, n)
	local item = Content.Items[id]
	if not item then
		return false
	end
	n = n or 1
	if item.Stack then
		for _, e in pairs(prof.Inventory) do
			if e.Id == id then
				e.N = math.min(item.Stack, e.N + n)
				return true
			end
		end
		prof.Inventory["i" .. prof.NextUid] = { Id = id, N = math.min(item.Stack, n) }
		prof.NextUid += 1
		return true
	end
	for _ = 1, n do
		prof.Inventory["i" .. prof.NextUid] = { Id = id, N = 1 }
		prof.NextUid += 1
	end
	return true
end

local function newProfile()
	local look = table.clone(Config.DefaultAppearance)
	local prof = {
		V = 2,
		Created = false,
		SeenIntro = false,
		Name = "",
		Look = look,
		Race = "Human",
		RaceSpins = Config.StartingRaceSpins,
		SpinPity = 0,
		Level = 1,
		XP = 0,
		StatPoints = 0,
		Base = rollStats(),
		Invested = zeroStats(),
		Trained = zeroStats(),
		TrainPoints = zeroStats(),
		TrainTotal = 0,
		TrainDay = 0,
		TrainSessions = zeroStats(),
		Awakened = {},
		Stats = zeroStats(),
		StatRerolls = Config.StatRerolls,
		Gold = 0,
		Abilities = { KiBlast = 0, RushStrike = 0, GalaxyBreaker = 0 },
		Equipped = { "KiBlast", "RushStrike", "", "" },
		Ultimate = Config.StarterUltimate,
		Quests = {},
		Done = {},
		World = Config.StartWorld,
		Rating = Config.PvP.RatingStart,
		Kills = 0,
		BossKills = 0,
		RaidClears = {}, -- [difficulty] = clears
		BestCombo = 0,
		Gems = 0,
		Inventory = {},
		Gear = {}, -- [slot] = inventory key
		NextUid = 1,
		StarterGiven = false,
		Settings = table.clone(Config.DefaultSettings),
		Tutorial = { World = false, Rewarded = false },
		Daily = { Day = 0, Streak = 0 },
		PvPHistory = {},
	}
	syncStats(prof)
	return prof
end

-- Clamp every appearance field to a valid index (used for saves, creation and the stylist).
local function cleanLook(src, into)
	into = into or {}
	for _, f in ipairs(Config.AppearanceFields) do
		local key, list = f[1], Config.FieldList(f[3])
		local v = tonumber(type(src) == "table" and src[key])
		if v and v == math.floor(v) and v >= 1 and v <= #list then
			into[key] = v
		elseif into[key] == nil or type(into[key]) ~= "number" or into[key] < 1 or into[key] > #list then
			into[key] = Config.DefaultAppearance[key]
		end
	end
	return into
end

local function reconcile(data)
	local base = newProfile()
	if type(data) ~= "table" then
		data = {} -- brand-new player: filled from `base` below, then gets the starter items
	end
	local v1 = (data.V or 1) < 2 and type(data.Stats) == "table"
	for k, v in pairs(base) do
		if data[k] == nil then
			data[k] = v
		end
	end
	if v1 then
		-- v1 saves only had Stats: keep them all as the base so nobody loses power
		data.Base = table.clone(data.Stats)
		data.Invested = zeroStats()
		data.Trained = zeroStats()
		data.SeenIntro = data.Created == true
		data.V = 2
	end
	for _, t in ipairs({ "Base", "Invested", "Trained", "TrainPoints", "TrainSessions" }) do
		for _, k in ipairs(STAT_KEYS) do
			data[t][k] = tonumber(data[t][k]) or 0
		end
	end
	data.Look = cleanLook(data.Look, data.Look)
	if not WorldById[data.World] or WorldById[data.World].Kind == "soon" then
		data.World = Config.StartWorld
	end
	if Config.LegacyRaces[data.Race] then -- races from before the reshape map onto the closest new race
		data.Race = Config.LegacyRaces[data.Race]
	end
	if not Config.Races[data.Race] then
		data.Race = "Human"
	end
	-- inventory: drop unknown items, unequip anything that is gone
	for uid, e in pairs(data.Inventory) do
		if type(e) ~= "table" or not Content.Items[e.Id] or type(e.N) ~= "number" or e.N < 1 then
			data.Inventory[uid] = nil
		end
	end
	for slot, uid in pairs(data.Gear) do
		if not data.Inventory[uid] then
			data.Gear[slot] = nil
		end
	end
	for k, v in pairs(Config.DefaultSettings) do
		if type(data.Settings[k]) ~= type(v) then
			data.Settings[k] = v
		end
	end
	if not data.StarterGiven then
		data.StarterGiven = true
		for _, it in ipairs(Content.StarterItems) do
			giveItem(data, it[1], it[2])
		end
	end
	syncStats(data)
	return data
end

local function loadProfile(player)
	if not Store then
		return newProfile()
	end
	for attempt = 1, 3 do
		local ok, data = pcall(function()
			return Store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			return reconcile(data)
		end
		warn("[AMRPG] load failed (" .. attempt .. "): " .. tostring(data))
		task.wait(attempt)
	end
	player:SetAttribute("NoSave", true) -- never overwrite real data with a blank profile
	return newProfile()
end

local function saveProfile(player)
	local prof = Profiles[player]
	if not prof or not Store or player:GetAttribute("NoSave") then
		return
	end
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			Store:SetAsync("u_" .. player.UserId, prof)
		end)
		if ok then
			return
		end
		warn("[AMRPG] save failed (" .. attempt .. "): " .. tostring(err))
		task.wait(attempt)
	end
end

----------------------------------------------------------------
-- 3. WORLD BUILDER  (everything generated from Config.Worlds)
----------------------------------------------------------------
local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	p.CanTouch = false -- nothing in this game uses Touched; skipping it saves physics work
	if props.CanCollide == false and props.CanQuery == nil then
		p.CanQuery = false -- pure decoration
	end
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local Portals = {} -- [prompt] = target world id

local function shade(c, f)
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end

local function label(parentPart, text, color, size)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size or 10, (size or 10) / 5)
	bb.StudsOffset = Vector3.new(0, parentPart.Size.Y / 2 + 1.5, 0)
	bb.LightInfluence = 0
	bb.Parent = parentPart
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Arcade
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = bb
	return t
end

local function makePortal(folder, x, targetId)
	local target = WorldById[targetId]
	local frame = part({ Name = "Portal_" .. targetId, Size = Vector3.new(6, 9, 1), Position = Vector3.new(x, 4.5, -4), Color = target.Accent or Color3.fromRGB(90, 90, 90), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
	local inner = part({ Size = Vector3.new(4.4, 7.4, 1.1), Position = frame.Position + Vector3.new(0, 0, 0.05), Color = Color3.fromRGB(15, 10, 30), CanCollide = false, Parent = folder })
	inner.Name = "PortalInner"
	local locked = target.Kind == "soon"
	label(frame, locked and (target.Name .. " - SOON") or (target.Name .. "  Lv " .. target.Level), locked and Color3.fromRGB(160, 160, 160) or Color3.new(1, 1, 1), 12)
	if not locked then
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Travel"
		pr.ObjectText = target.Name
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.RequiresLineOfSight = false
		pr.MaxActivationDistance = 9
		pr.Parent = frame
		Portals[pr] = targetId
	end
end

-- painted parallax backdrop: each band of the theme's image on its own plane behind the lane, tiled along the world.
-- Returns false (and builds nothing) while the theme's image id is not set.
local function buildBackdrop(folder, w, x0, x1)
	local id = w.Backdrop and Config.Backdrops[w.Backdrop]
	if type(id) ~= "number" or id <= 0 then
		return false
	end
	local holder = Instance.new("Folder")
	holder.Name = "Backdrop"
	holder.Parent = folder
	local tanHalf = math.tan(math.rad(Config.Camera.FieldOfView / 2))
	for _, b in ipairs(Config.BackdropBands) do
		local rw, rh = b.Rect[3], b.Rect[4]
		local tileW = b.H * rw / rh
		-- the camera sees further sideways the deeper the plane is (2.2 = widest screens)
		local margin = (Config.Camera.Distance - b.Z) * tanHalf * 2.2 + 10
		local n = math.ceil((x1 - x0 + margin * 2) / tileW)
		local width = n * tileW
		local plane = part({ Name = "Backdrop_" .. b.Name, Size = Vector3.new(width, b.H, 0.2), Position = Vector3.new((x0 + x1) / 2, b.Y + b.H / 2, b.Z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = holder })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back -- the +Z face, toward the camera
		sg.LightInfluence = 0
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = rh / b.H
		sg.Parent = plane
		for i = 0, n - 1 do
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Size = UDim2.new(1 / n, 1, 1, 0) -- 1 px overlap hides seams
			img.Position = UDim2.fromScale(i / n, 0)
			img.Image = "rbxassetid://" .. id
			img.ImageRectOffset = Vector2.new(b.Rect[1], b.Rect[2])
			img.ImageRectSize = Vector2.new(rw, rh)
			img.ResampleMode = Enum.ResamplerMode.Pixelated
			img.Parent = sg
		end
	end
	return true
end

local function buildScenery(folder, w, x0, x1)
	if buildBackdrop(folder, w, x0, x1) then
		return
	end
	local rng = Random.new(#w.Id * 97 + WorldIndex[w.Id])
	-- flat sky backdrop (unlit so it reads as a 2D background)
	local sky = part({ Name = "Sky", Size = Vector3.new(x1 - x0 + 600, 400, 1), Position = Vector3.new((x0 + x1) / 2, 80, -260), CanCollide = false, Parent = folder })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.Parent = sky
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Parent = sg
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(shade(w.Sky, 0.75), shade(w.Sky, 1.25))
	grad.Parent = f
	-- far layer: big stepped "pixel" mountains / towers
	local x = x0 - 150
	while x < x1 + 150 do
		local width = rng:NextNumber(40, 90)
		local hgt = rng:NextNumber(30, 90)
		local col = shade(w.Top, 0.45)
		for step = 0, 3 do
			part({ Size = Vector3.new(width * (1 - step * 0.22), hgt / 4, 10), Position = Vector3.new(x, -10 + hgt / 8 + step * hgt / 4, -170), Color = shade(col, 1 + step * 0.06), CanCollide = false, Parent = folder })
		end
		x += width * rng:NextNumber(0.6, 1.1)
	end
	-- mid layer: trees / pillars / lanterns depending on theme
	x = x0 - 20
	while x < x1 + 20 do
		local kind = rng:NextInteger(1, 3)
		local z = -rng:NextNumber(14, 40)
		if kind == 1 then -- blocky tree
			local h = rng:NextNumber(8, 16)
			part({ Size = Vector3.new(1.6, h, 1.6), Position = Vector3.new(x, h / 2, z), Color = shade(w.Ground, 0.8), CanCollide = false, Parent = folder })
			for i = 0, 2 do
				local s = 7 - i * 2
				part({ Size = Vector3.new(s, 2.5, s * 0.6), Position = Vector3.new(x, h + i * 2.2, z), Color = shade(w.Top, 0.85 + i * 0.12), CanCollide = false, Parent = folder })
			end
		elseif kind == 2 then -- rock
			local s = rng:NextNumber(3, 7)
			part({ Size = Vector3.new(s, s * 0.7, s * 0.6), Position = Vector3.new(x, s * 0.35, z), Color = shade(w.Ground, 1.2), CanCollide = false, Parent = folder })
		else -- lantern post with accent light
			part({ Size = Vector3.new(0.6, 6, 0.6), Position = Vector3.new(x, 3, z), Color = shade(w.Ground, 0.6), CanCollide = false, Parent = folder })
			part({ Size = Vector3.new(1.6, 1.6, 1.6), Position = Vector3.new(x, 6.6, z), Color = w.Accent, Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
		end
		x += rng:NextNumber(10, 24)
	end
end

local function buildWorld(w)
	if w.Kind == "soon" then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = w.Id
	folder.Parent = WorldFolder
	local x0, x1 = worldBounds(w.Id)
	local mid = (x0 + x1) / 2
	local len = x1 - x0
	-- ground: dirt block + grass strip + pixel stripe detail
	part({ Name = "Ground", Size = Vector3.new(len, 20, 40), Position = Vector3.new(mid, -10, -12), Color = w.Ground, Parent = folder })
	part({ Name = "Grass", Size = Vector3.new(len, 1, 40), Position = Vector3.new(mid, -0.5, -12), Color = w.Top, Parent = folder })
	local rng = Random.new(WorldIndex[w.Id] * 13)
	-- pixel-art front face (the camera looks straight at it): bright grass lip with jagged tufts,
	-- dirt speckles in two shades, a darker stone band - all on a thin layer in front of the ground
	local FRONT = 8.25
	local decor = Instance.new("Folder")
	decor.Name = "GroundArt"
	decor.Parent = folder
	part({ Name = "GrassLip", Size = Vector3.new(len, 1.25, 0.5), Position = Vector3.new(mid, -0.625, FRONT), Color = shade(w.Top, 1.08), CanCollide = false, Parent = decor })
	part({ Name = "GrassShine", Size = Vector3.new(len, 0.25, 0.55), Position = Vector3.new(mid, -0.125, FRONT), Color = shade(w.Top, 1.35), CanCollide = false, Parent = decor })
	part({ Name = "StoneBand", Size = Vector3.new(len, 1, 0.5), Position = Vector3.new(mid, -9, FRONT), Color = shade(w.Ground, 0.6), CanCollide = false, Parent = decor })
	for sx = x0 + 1, x1 - 1, 2 do
		local r = rng:NextNumber()
		if r < 0.55 then -- grass tuft hanging below the lip
			local h = (r < 0.2) and 1 or 0.5
			part({ Size = Vector3.new(1, h, 0.5), Position = Vector3.new(sx, -1.25 - h / 2, FRONT), Color = shade(w.Top, 0.9), CanCollide = false, Parent = decor })
		end
		if rng:NextNumber() < 0.35 then -- dirt speckle
			local y = -rng:NextInteger(3, 8)
			part({ Size = Vector3.new(1, 1, 0.5), Position = Vector3.new(sx + rng:NextInteger(0, 1), y + 0.5, FRONT), Color = shade(w.Ground, rng:NextNumber() < 0.5 and 0.78 or 1.18), CanCollide = false, Parent = decor })
		end
		if rng:NextNumber() < 0.12 then -- stone in the band
			part({ Size = Vector3.new(2, 1, 0.55), Position = Vector3.new(sx, -10, FRONT), Color = shade(w.Ground, 0.45), CanCollide = false, Parent = decor })
		end
	end
	-- pixel clouds far behind (the client drifts them slowly)
	local clouds = Instance.new("Folder")
	clouds.Name = "Clouds"
	clouds.Parent = folder
	local cloudColor = shade(w.Sky, 1.45)
	for cx = x0 - 60, x1 + 60, 70 do
		local cy = rng:NextNumber(32, 58)
		local wd = rng:NextInteger(3, 5) * 4
		local cloud = Instance.new("Model")
		cloud.Name = "Cloud"
		part({ Size = Vector3.new(wd, 4, 1), Position = Vector3.new(cx, cy, -150), Color = cloudColor, CanCollide = false, Parent = cloud })
		part({ Size = Vector3.new(wd * 0.5, 4, 1), Position = Vector3.new(cx - wd * 0.1, cy + 4, -150), Color = cloudColor, CanCollide = false, Parent = cloud })
		part({ Size = Vector3.new(wd, 1, 1.1), Position = Vector3.new(cx, cy - 2, -149.9), Color = shade(cloudColor, 0.85), CanCollide = false, Parent = cloud })
		cloud.Parent = clouds
	end
	local paintedId = w.Backdrop and Config.Backdrops[w.Backdrop]
	if type(paintedId) == "number" and paintedId > 0 then
		decor:Destroy() -- the painted backdrop has its own ground face and clouds
		clouds:Destroy()
	end
	-- invisible walls + a plane-keeper so nobody drifts off the 2D lane
	part({ Name = "WallL", Size = Vector3.new(2, 200, 40), Position = Vector3.new(x0 - 1, 100, 0), Transparency = 1, Parent = folder })
	part({ Name = "WallR", Size = Vector3.new(2, 200, 40), Position = Vector3.new(x1 + 1, 100, 0), Transparency = 1, Parent = folder })
	-- floating platforms (for juggles, escapes and exploring)
	if w.Kind ~= "arena" and w.Kind ~= "raid" then
		local px = x0 + 50
		while px < x1 - 60 do
			local h = rng:NextNumber(7, 11)
			local width = rng:NextNumber(12, 20)
			part({ Name = "Platform", Size = Vector3.new(width, 1.5, 6), Position = Vector3.new(px, h, 0), Color = shade(w.Top, 1.1), Parent = folder })
			part({ Size = Vector3.new(width, 1, 6), Position = Vector3.new(px, h - 1.25, 0), Color = w.Ground, CanCollide = false, Parent = folder })
			for tx = px - width / 2 + 1, px + width / 2 - 1, 2 do -- crumbly pixel underside
				if rng:NextNumber() < 0.5 then
					part({ Size = Vector3.new(1, 1, 0.5), Position = Vector3.new(tx, h - 2.25, 3.1), Color = shade(w.Ground, 0.8), CanCollide = false, Parent = folder })
				end
			end
			px += rng:NextNumber(60, 110)
		end
	else
		-- arena: two side ledges
		for _, side in ipairs({ -1, 1 }) do
			part({ Name = "Platform", Size = Vector3.new(18, 1.5, 6), Position = Vector3.new(mid + side * 35, 9, 0), Color = w.Accent, Parent = folder })
		end
	end
	buildScenery(folder, w, x0, x1)
	-- portals
	if w.Kind == "hub" then
		local i = 0
		for _, other in ipairs(Config.Worlds) do
			if other.Id ~= w.Id then
				makePortal(folder, worldX0(w.Id) + 22 + i * 13, other.Id)
				i += 1
			end
		end
	else
		makePortal(folder, x0 + 2, "Nexus")
	end
	-- banner
	local sign = part({ Size = Vector3.new(0.5, 0.5, 0.5), Position = Vector3.new(worldX0(w.Id) + (w.Kind == "hub" and 0 or 14), 14, -6), Transparency = 1, CanCollide = false, Parent = folder })
	label(sign, w.Name, w.Accent, 26)
end

for _, w in ipairs(Config.Worlds) do
	buildWorld(w)
end

local function spawnPoint(worldId)
	local w = WorldById[worldId]
	local x = worldX0(worldId) + (w.Kind == "hub" and 0 or 8)
	if w.Kind == "arena" then
		x += math.random(-40, 40) + w.Length / 2 - 8
	end
	return Vector3.new(x, 4, 0)
end

----------------------------------------------------------------
-- 4. FIGHTERS + STATS
----------------------------------------------------------------
local Fighters = {} -- set of fighter records (players + enemies)
local PF = {} -- [player] = fighter
local Projectiles = {}
local Spawners = {}
local QuestCheck -- forward
local nextUnlock -- forward
local onKO -- forward
local sendData -- forward

local function setAct(F, act, dur)
	if F.model and F.model.Parent then
		F.model:SetAttribute("Act", act)
		F.model:SetAttribute("ActUntil", serverTime() + (dur or 0.3))
	end
end

local function fx(kind, data)
	Net:FireAllClients("FX", kind, data)
end

local function posOf(F)
	if F.isPlayer then
		return F.root and F.root.Parent and F.root.Position or Vector3.zero
	end
	return Vector3.new(F.x, F.y, 0)
end

local function setLookAttrs(model, look, race)
	for k, v in pairs(look) do
		model:SetAttribute("L_" .. k, v)
	end
	if race then
		model:SetAttribute("Race", race)
	end
end

local function effectiveStats(prof, transformStage)
	return Config.EffectiveStats(prof.Stats, prof.Race, prof.Level, transformStage)
end

-- Hidden Potential: unlock awakenings when effective POT (without a transformation) crosses a threshold.
local function checkAwakenings(player, prof)
	local pot = effectiveStats(prof).POT
	for i, need in ipairs(Config.AwakeningLevels) do
		local key = tostring(need)
		if pot >= need and not prof.Awakened[key] then
			prof.Awakened[key] = true
			local a = Config.Awakenings[prof.Race][i]
			Net:FireClient(player, "Awaken", a.Name, a.Desc, need)
		end
	end
end

-- Sum of awakening bonuses for the player's current race
local function bonusFor(prof)
	local b = { Damage = 0, HP = 0, Speed = 0, KiRegen = 0, XP = 0, Crit = 0, Cost = 0 }
	for i, need in ipairs(Config.AwakeningLevels) do
		if prof.Awakened[tostring(need)] then
			for k, v in pairs(Config.Awakenings[prof.Race][i].Bonus) do
				b[k] += v
			end
		end
	end
	return b
end

local function refreshPlayerStats(F)
	local prof = Profiles[F.player]
	checkAwakenings(F.player, prof)
	F.bonus = bonusFor(prof)
	F.eff = effectiveStats(prof, F.transform)
	F.level = prof.Level
	local oldMax = F.maxHp
	F.maxHp = math.floor(Config.MaxHP(F.eff, prof.Level) * (1 + F.bonus.HP))
	F.maxEnergy = Config.MaxEnergy(F.eff)
	if oldMax then
		F.hp = math.clamp((F.hp or F.maxHp) * (F.maxHp / oldMax), 1, F.maxHp)
	else
		F.hp = F.maxHp
	end
	F.energy = math.min(F.energy or F.maxEnergy, F.maxEnergy)
	if F.humanoid then
		F.humanoid.WalkSpeed = math.min(42, Config.WalkSpeed(F.eff) * (1 + F.bonus.Speed))
	end
	local belt = Config.BeltFor(prof.TrainTotal or 0)
	if F.model then
		F.model:SetAttribute("Belt", belt.Name)
		F.model:SetAttribute("BeltColor", belt.Color)
		F.model:SetAttribute("MaxHP", F.maxHp)
		F.model:SetAttribute("HP", F.hp)
		F.model:SetAttribute("Level", prof.Level)
		F.model:SetAttribute("Power", Config.PowerLevel(F.eff, prof.Level))
	end
	local ls = F.player:FindFirstChild("leaderstats")
	if ls then
		ls.Level.Value = prof.Level
		ls.Power.Value = Config.PowerLevel(F.eff, prof.Level)
	end
end

local function attackValue(F, scale)
	if F.isPlayer then
		local v = 8 + (F.eff[scale or "STR"] or 0) * 2 + F.level
		if F.pvpNormalise then
			local s = F.eff[scale or "STR"] or 0
			s = s + (Config.PvP.NormaliseTo - s) * Config.PvP.Normalise
			v = 8 + s * 2 + 20
		end
		return v
	end
	return F.atk * 1.5 + F.level
end

local function defValue(F)
	if F.isPlayer then
		local d = F.eff.DEF
		if F.pvpNormalise then
			d = d + (Config.PvP.NormaliseTo - d) * Config.PvP.Normalise
		end
		return d
	end
	return F.defn
end

local function hostile(a, b)
	if a == b or b.dead or a.world ~= b.world then
		return false
	end
	if a.isPlayer and b.isPlayer then
		local m = Systems.Arena and Systems.Arena.Hostile(a.player, b.player)
		if m ~= nil then
			return m
		end
		return WorldById[a.world].Kind == "arena"
	end
	if not a.isPlayer and not b.isPlayer then
		return false
	end
	return true
end

local function isAirborne(F)
	if F.isPlayer then
		return F.humanoid and F.humanoid.FloorMaterial == Enum.Material.Air
	end
	return F.airborne
end

local function stunned(F)
	return F.dead or now() < (F.stunUntil or 0) or now() < (F.freezeUntil or 0)
end

----------------------------------------------------------------
-- 5. DAMAGE + MELEE
----------------------------------------------------------------
local masteryLevel = Config.MasteryLevel

local function grantMastery(F, abilityId)
	if not F.isPlayer or not abilityId then
		return
	end
	local prof = Profiles[F.player]
	local cur = prof.Abilities[abilityId]
	if not cur then
		return
	end
	prof.Abilities[abilityId] = cur + 1
	-- milestone perks: tell the player the moment an ability becomes Refined (5) or Mastered (10)
	local before, after = masteryLevel(cur), masteryLevel(cur + 1)
	if after > before then
		local ab = Config.Abilities[abilityId]
		local M = Config.MasteryMilestones
		if after == M.Refined then
			Net:FireClient(F.player, "Notify", ab.Name .. " is now REFINED - " .. Config.MasteryPerks.Refined.Desc, Color3.fromRGB(255, 220, 90))
		elseif after == M.Mastered then
			local perk = Config.MasteryPerks.Mastered[ab.Kind]
			Net:FireClient(F.player, "Notify", ab.Name .. " MASTERED! " .. (perk and perk.Desc or ""), Color3.fromRGB(255, 190, 40))
		end
	end
end

local function knockFighter(T, vel, stunTime)
	if T.isPlayer then
		Net:FireClient(T.player, "Knock", vel, stunTime)
	else
		local scale = T.boss and 0.25 or 1
		T.vx = vel.X * scale
		if vel.Y > 0 then
			T.vy = vel.Y * scale
			T.airborne = T.vy > 0 or T.airborne
		end
	end
end

local deal -- forward

local function comboHit(A, T)
	if not A.isPlayer then
		return
	end
	local t = now()
	if t - (A.comboLast or 0) > Config.ComboTimeout then
		A.comboHits = 0
	end
	A.comboHits = (A.comboHits or 0) + 1
	A.comboLast = t
	Net:FireClient(A.player, "Combo", A.comboHits)
	local prof = Profiles[A.player]
	if A.comboHits > (prof.BestCombo or 0) then
		prof.BestCombo = A.comboHits
	end
	QuestCheck(A.player, "Combo", nil, A.comboHits)
end

local function styleBonus(hits)
	local best = Config.StyleRanks[1]
	for _, r in ipairs(Config.StyleRanks) do
		if (hits or 0) >= r.Hits then
			best = r
		end
	end
	return best.Bonus
end

--[[ opts: Power, Scale, Knock (Vector3, X is "away from attacker"), Stun, GuardBreak, Element, Projectile,
          Ability (id), Melee (bool), Dir (number, overrides direction) ]]
deal = function(A, T, opts)
	if T.dead or not hostile(A, T) then
		return false
	end
	local t = now()
	local tpos, apos = posOf(T), posOf(A)
	local dir = opts.Dir or ((tpos.X >= apos.X) and 1 or -1)
	if t < (T.iframeUntil or 0) then
		fx("Text", { Pos = tpos, Text = "DODGE", Color = Color3.fromRGB(200, 220, 255) })
		return false
	end
	if t < (T.barrierUntil or 0) then
		fx("Text", { Pos = tpos, Text = "BARRIER", Color = Color3.fromRGB(120, 255, 200) })
		return "reflect"
	end
	if t < (T.counterUntil or 0) and not opts.Projectile then
		T.counterUntil = 0
		fx("Text", { Pos = tpos, Text = "COUNTER!", Color = Color3.fromRGB(255, 220, 120) })
		setAct(T, "heavy", 0.4)
		local ab = Config.Abilities.CounterStance
		T.iframeUntil = t + 0.4
		deal(T, A, { Power = ab.Power, Scale = "STR", Knock = ab.Knock, Stun = 1.2, Ability = "CounterStance", Melee = true })
		return false
	end
	local power = opts.Power
	local facingAttacker = (T.facing or 1) == -dir
	if T.blocking and facingAttacker and not opts.GuardBreak then
		if t - (T.blockStart or 0) <= Config.PerfectBlockWindow then
			-- PARRY: no damage, attacker staggered, defender rewarded
			A.stunUntil = t + 1.1
			setAct(A, "hurt", 1.1)
			T.energy = math.min(T.maxEnergy, (T.energy or 0) + 15)
			fx("Parry", { Pos = tpos })
			if A.isPlayer then
				Net:FireClient(A.player, "Knock", Vector3.new(-dir * 20, 6, 0), 1.1)
			else
				A.vx = -dir * 20
			end
			return false
		end
		power *= (1 - Config.BlockReduction)
		fx("Block", { Pos = tpos })
		opts = table.clone(opts)
		opts.Knock = Vector3.new(6, 0, 0)
		opts.Stun = 0.08
	elseif T.blocking and opts.GuardBreak then
		T.blocking = false
		T.stunUntil = t + 0.8
		fx("Text", { Pos = tpos, Text = "GUARD BREAK", Color = Color3.fromRGB(255, 120, 60) })
	elseif T.guarding and not opts.GuardBreak and not opts.Projectile and facingAttacker then
		-- enemy "Guard" AI: blocks frontal light hits, heavy breaks it
		power *= 0.2
		fx("Block", { Pos = tpos })
		opts = table.clone(opts)
		opts.Knock = Vector3.new(4, 0, 0)
		opts.Stun = 0
	end

	-- PvP partial normalisation
	local pvp = A.isPlayer and T.isPlayer
	A.pvpNormalise, T.pvpNormalise = pvp, pvp
	local atk = attackValue(A, opts.Scale)
	local def = defValue(T)
	A.pvpNormalise, T.pvpNormalise = false, false
	if opts.Element == "Shadow" then
		def *= 0.7
	end
	local dmg = power * atk * 100 / (100 + Config.DefenceFactor * def)
	dmg *= math.random(92, 108) / 100
	if t < (A.buffUntil or 0) then
		dmg *= A.buffMult or 1
	end
	if t < (T.shockUntil or 0) then
		dmg *= 1.2
	end
	if A.isPlayer then
		local prof = Profiles[A.player]
		if opts.Ability then
			dmg *= 1 + masteryLevel(prof.Abilities[opts.Ability] or 0) * Config.Mastery.PowerPerLevel
		end
		dmg *= 1 + (A.bonus and A.bonus.Damage or 0)
	end
	local crit = math.random() < Config.CritChance + (A.bonus and A.bonus.Crit or 0)
	if crit then
		dmg *= Config.CritMult
	end
	dmg = math.max(1, math.floor(dmg))

	T.hp -= dmg
	T.lastHurt = t
	T.lastAttacker = A
	if T.model then
		T.model:SetAttribute("HP", math.max(0, T.hp))
	end
	if not T.isPlayer then
		T.contrib = T.contrib or {}
		if A.isPlayer then
			T.contrib[A.player] = (T.contrib[A.player] or 0) + dmg
		end
		T.aggro = A
	end
	-- elements
	if opts.Element == "Burn" and not (T.isPlayer and Profiles[T.player].Race == "Spiritborn") then
		T.burnUntil = t + 3
		T.burnDmg = math.max(1, math.floor(dmg * 0.08))
		T.burnBy = A
	elseif opts.Element == "Freeze" then
		T.freezeUntil = t + 1.2
	elseif opts.Element == "Shock" then
		T.shockUntil = t + 4
	end
	-- energy gain on melee hits; Oni lifesteal on heavy
	if opts.Melee and A.energy then
		A.energy = math.min(A.maxEnergy, A.energy + Config.EnergyOnHit)
	end
	if A.isPlayer and opts.Heavy and Profiles[A.player].Race == "Demonborn" then
		A.hp = math.min(A.maxHp, A.hp + dmg * 0.12)
		A.model:SetAttribute("HP", A.hp)
	end
	-- stun / knockback (bosses use a poise meter instead of flinching every hit)
	local stun = opts.Stun or 0.3
	local knock = opts.Knock or Vector3.new(8, 3, 0)
	if T.boss then
		T.poise = (T.poise or 100) - power * 9
		if T.poise <= 0 then
			T.poise = 100
			T.stunUntil = t + 1.6
			setAct(T, "hurt", 1.6)
			fx("Text", { Pos = tpos + Vector3.new(0, 4, 0), Text = "STAGGER!", Color = Color3.fromRGB(255, 220, 80) })
		end
	elseif stun > 0 then
		T.stunUntil = math.max(T.stunUntil or 0, t + stun)
		setAct(T, "hurt", stun)
		if T.isPlayer then
			T.charging = false
		end
	end
	knockFighter(T, Vector3.new(knock.X * dir, knock.Y, 0), stun)
	if A.isPlayer and opts.Ability then
		grantMastery(A, opts.Ability)
	end
	comboHit(A, T)
	fx("Hit", { Pos = tpos, Dmg = dmg, Crit = crit, Big = power >= 1.6, Color = opts.Color, From = A.isPlayer and A.player.UserId or 0 })

	if T.hp <= 0 then
		if T.isPlayer and Profiles[T.player].Race == "AncientBloodline" and not T.usedSecondLife then
			T.usedSecondLife = true
			T.hp = math.floor(T.maxHp * 0.25)
			T.model:SetAttribute("HP", T.hp)
			T.iframeUntil = t + 1.5
			fx("Text", { Pos = tpos, Text = "ORIGIN BLOOD!", Color = Color3.fromRGB(255, 60, 90) })
		else
			onKO(T, A)
		end
	end
	return true
end

local function fightersInBox(A, cx, cy, halfW, halfH)
	local list = {}
	for T in pairs(Fighters) do
		if hostile(A, T) then
			local p = posOf(T)
			local s = T.scale or 1
			if math.abs(p.X - cx) <= halfW + s and math.abs(p.Y - cy) <= halfH + 2.5 * s then
				table.insert(list, T)
			end
		end
	end
	return list
end

local function nearestHostile(A, maxDist)
	local best, bd = nil, maxDist
	local ap = posOf(A)
	for T in pairs(Fighters) do
		if hostile(A, T) and T.hp < math.huge then
			local d = (posOf(T) - ap).Magnitude
			if d < bd then
				best, bd = T, d
			end
		end
	end
	return best, bd
end

local function meleeSwing(A, def, dir, extra)
	local p = posOf(A)
	local range = def.Range * (A.scale or 1)
	local list = fightersInBox(A, p.X + dir * range / 2, p.Y + 0.5, range / 2, (def.Height or 5) / 2)
	local hitAny = false
	for _, T in ipairs(list) do
		local opts = { Power = def.Power, Scale = "STR", Knock = def.Knock, Stun = def.Stun, Melee = true, Dir = dir }
		if extra then
			for k, v in pairs(extra) do
				opts[k] = v
			end
		end
		if deal(A, T, opts) then
			hitAny = true
		end
	end
	return hitAny
end

----------------------------------------------------------------
-- 6. ABILITIES
----------------------------------------------------------------
local nextProjId = 0

local function fireProjectile(A, ab, dir, yOffset, abilityId)
	nextProjId += 1
	local p = posOf(A)
	local proj = {
		Id = nextProjId, Owner = A, Ab = ab, AbilityId = abilityId, Dir = dir,
		X = p.X + dir * 2, Y = p.Y + 0.6 + (yOffset or 0), Travelled = 0, Hit = {}, World = A.world,
	}
	Projectiles[proj] = true
	fx("Proj", { Id = proj.Id, X = proj.X, Y = proj.Y, Dir = dir, Speed = ab.Speed, Range = ab.Range, Size = ab.Size or 1.2, Color = ab.Color })
	return proj
end

local function explode(A, x, y, radius, ab, abilityId)
	fx("Nova", { Pos = Vector3.new(x, y, 0), Radius = radius, Color = ab.Color })
	for _, T in ipairs(fightersInBox(A, x, y, radius, radius)) do
		deal(A, T, { Power = ab.Power, Scale = ab.Scale, Knock = ab.Knock, Stun = 0.8, Element = ab.Element, Ability = abilityId, Color = ab.Color })
	end
end

local function beam(A, ab, dir, abilityId)
	local p = posOf(A)
	local len = ab.Length * (A.scale or 1)
	fx("Beam", { From = Vector3.new(p.X + dir * 1.5, p.Y + 0.6, 0), Dir = dir, Length = len, Width = ab.Width, Time = 0.12 * ab.Ticks + 0.15, Color = ab.Color, Ultimate = ab.Ultimate })
	for i = 1, ab.Ticks do
		if A.dead then
			return
		end
		local pp = posOf(A)
		for _, T in ipairs(fightersInBox(A, pp.X + dir * (len / 2 + 1), pp.Y + 0.6, len / 2, ab.Width / 2)) do
			deal(A, T, { Power = ab.Power, Scale = ab.Scale, Knock = (i == ab.Ticks) and ab.Knock * 2 or ab.Knock, Stun = 0.35, Dir = dir, Element = ab.Element, Ability = abilityId, Color = ab.Color, Projectile = true })
		end
		task.wait(0.12)
	end
end

-- Runs an ability for any fighter (player or boss). Returns true if it started.
local function runAbility(A, abilityId, ab, dir)
	local windup = ab.Windup or 0.08
	A.facing = dir
	if A.model then
		A.model:SetAttribute("Facing", dir)
	end
	local kind = ab.Kind
	if kind == "Projectile" or kind == "Volley" or kind == "Beam" then
		setAct(A, ab.Ultimate and "charge" or "cast", windup + 0.3)
	else
		setAct(A, "rush", windup + 0.3)
	end
	if ab.Windup and ab.Windup >= 0.3 then
		fx("Warn", { Owner = A.model, Kind = kind, Dir = dir, Length = ab.Length or ab.Radius or 10, Radius = ab.Radius, Time = windup, Color = ab.Color })
	end
	if ab.Ultimate then
		fx("Ultimate", { Model = A.model, Name = ab.Name, Color = ab.Color })
	end
	task.delay(windup, function()
		if A.dead or (A.stunUntil or 0) > now() and not A.boss then
			return
		end
		local p = posOf(A)
		fx("Cast", { Pos = p, Sound = Config.AbilitySound(ab), Big = ab.Ultimate == true })
		if kind == "Projectile" then
			fireProjectile(A, ab, dir, 0, abilityId)
		elseif kind == "Volley" then
			for i = 1, ab.Count do
				if A.dead then
					break
				end
				fireProjectile(A, ab, dir, (i % 3 - 1) * 0.9, abilityId)
				task.wait(0.08)
			end
		elseif kind == "Beam" then
			beam(A, ab, dir, abilityId)
		elseif kind == "Nova" then
			explode(A, p.X, p.Y, ab.Radius * (A.scale or 1), ab, abilityId)
		elseif kind == "Rush" then
			local dist = ab.Distance
			local list = fightersInBox(A, p.X + dir * dist / 2, p.Y + 0.5, dist / 2, 3)
			table.sort(list, function(a, b)
				return math.abs(posOf(a).X - p.X) < math.abs(posOf(b).X - p.X)
			end)
			local endX = p.X + dir * dist
			local targets = ab.Pierce and list or { list[1] }
			if list[1] and not ab.Pierce then
				endX = posOf(list[1]).X - dir * 2.5
			end
			A.iframeUntil = math.max(A.iframeUntil or 0, now() + 0.2)
			if A.isPlayer then
				local root = A.root
				if root and root.Parent then
					local x0, x1 = worldBounds(A.world)
					local tx = math.clamp(endX, x0 + 1, x1 - 1)
					root.CFrame = CFrame.lookAt(Vector3.new(tx, p.Y, 0), Vector3.new(tx + dir, p.Y, 0))
				end
			else
				A.x = endX
			end
			fx("Rush", { From = p, To = Vector3.new(endX, p.Y, 0), Color = ab.Color })
			for _, T in ipairs(targets) do
				deal(A, T, { Power = ab.Power, Scale = ab.Scale, Knock = ab.Knock, Stun = 0.7, Dir = dir, Element = ab.Element, Ability = abilityId, Color = ab.Color, Melee = true })
			end
		elseif kind == "Teleport" then
			local T = nearestHostile(A, ab.Range)
			if T then
				local tp = posOf(T)
				local behind = -(T.facing or 1)
				local nx = tp.X + behind * 3.5
				A.iframeUntil = now() + 0.35
				if A.isPlayer then
					A.root.CFrame = CFrame.lookAt(Vector3.new(nx, tp.Y, 0), Vector3.new(tp.X, tp.Y, 0))
				else
					A.x, A.y = nx, tp.Y
				end
				A.facing = -behind
				fx("Rush", { From = p, To = Vector3.new(nx, tp.Y, 0), Color = ab.Color, Vanish = true })
				task.wait(0.05)
				deal(A, T, { Power = ab.Power, Scale = ab.Scale, Knock = Vector3.new(14, 10, 0), Stun = 0.6, Ability = abilityId, Melee = true })
			end
		elseif kind == "Barrier" then
			A.barrierUntil = now() + ab.Duration
			fx("Barrier", { Model = A.model, Time = ab.Duration, Color = ab.Color })
		elseif kind == "Counter" then
			A.counterUntil = now() + ab.Duration
			setAct(A, "block", ab.Duration)
			fx("Barrier", { Model = A.model, Time = ab.Duration, Color = ab.Color })
		elseif kind == "Buff" then
			for B in pairs(Fighters) do
				if B.isPlayer == A.isPlayer and B.world == A.world and (posOf(B) - p).Magnitude < 25 then
					B.buffUntil = now() + ab.Duration
					B.buffMult = ab.Buff
					fx("Barrier", { Model = B.model, Time = 0.6, Color = ab.Color })
				end
			end
		end
	end)
	return true
end

local function stepProjectiles(dt)
	for proj in pairs(Projectiles) do
		local ab = proj.Ab
		local step = ab.Speed * dt
		proj.X += proj.Dir * step
		proj.Travelled += step
		local done = proj.Travelled >= ab.Range or proj.Owner.dead and not proj.Owner.isPlayer
		if not done then
			local r = (ab.Size or 1.2) / 2 + 0.6
			for _, T in ipairs(fightersInBox(proj.Owner, proj.X, proj.Y, r, r)) do
				if not proj.Hit[T] then
					proj.Hit[T] = true
					if ab.Explode then
						explode(proj.Owner, proj.X, proj.Y, ab.Explode, ab, proj.AbilityId)
						done = true
						break
					end
					local res = deal(proj.Owner, T, { Power = ab.Power, Scale = ab.Scale, Knock = ab.Knock, Stun = 0.35, Dir = proj.Dir, Element = ab.Element, Ability = proj.AbilityId, Projectile = true, Color = ab.Color })
					if res == "reflect" then
						proj.Owner = T
						proj.Dir = -proj.Dir
						proj.Travelled = 0
						proj.Hit = {}
						fx("ProjReflect", { Id = proj.Id, X = proj.X, Dir = proj.Dir })
					elseif not ab.Pierce then
						done = true
					end
					break
				end
			end
		end
		if done then
			Projectiles[proj] = nil
			fx("ProjEnd", { Id = proj.Id, X = proj.X, Y = proj.Y })
		end
	end
end

----------------------------------------------------------------
-- 7. ENEMY AI + BOSSES
----------------------------------------------------------------
local BossMoves = {
	Rush = { Kind = "Rush", Scale = "STR", Power = 1.6, Distance = 22, Knock = Vector3.new(40, 18, 0), Color = Color3.fromRGB(255, 120, 80), Windup = 0.45 },
	Nova = { Kind = "Nova", Scale = "ENG", Power = 1.8, Radius = 11, Knock = Vector3.new(30, 35, 0), Color = Color3.fromRGB(255, 80, 80), Windup = 0.8 },
	Volley = { Kind = "Volley", Scale = "ENG", Power = 0.6, Count = 5, Speed = 45, Range = 55, Size = 1.4, Knock = Vector3.new(6, 3, 0), Color = Color3.fromRGB(255, 160, 255), Windup = 0.4 },
	Beam = { Kind = "Beam", Scale = "ENG", Power = 0.6, Ticks = 6, Length = 55, Width = 4, Knock = Vector3.new(14, 2, 0), Color = Color3.fromRGB(255, 70, 70), Windup = 1.0 },
	Teleport = { Kind = "Teleport", Scale = "STR", Power = 1.3, Range = 60, Color = Color3.fromRGB(160, 160, 255), Windup = 0.2 },
	Meteor = { Kind = "Nova", Scale = "STR", Power = 2.6, Radius = 16, Knock = Vector3.new(40, 60, 0), Color = Color3.fromRGB(255, 140, 40), Windup = 1.3 },
}
local ShotMove = { Kind = "Projectile", Scale = "ENG", Power = 1.0, Speed = 42, Range = 55, Size = 1.2, Knock = Vector3.new(10, 4, 0), Color = Color3.fromRGB(255, 200, 120), Windup = 0.35 }

local function playersInWorld(worldId)
	local n = 0
	for _, F in pairs(PF) do
		if F.world == worldId and not F.dead then
			n += 1
		end
	end
	return n
end

local function spawnEnemy(enemyId, worldId, x, spawner, override)
	local def = Config.Enemies[enemyId]
	local s = def.Scale or 1
	local model = Instance.new("Model")
	model.Name = def.Name
	local root = part({ Name = "HumanoidRootPart", Size = Vector3.new(2 * s, 5 * s, 1), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	root.Parent = model
	model.PrimaryPart = root
	local F = {
		isPlayer = false, model = model, root = root, enemyId = enemyId, def = def, world = worldId,
		x = x, y = 2.5 * s, vx = 0, vy = 0, airborne = false, facing = -1, scale = s,
		level = def.Level, maxHp = def.HP, atk = def.Atk, defn = def.Def, speed = def.Speed or 10,
		boss = def.Boss, ai = def.AI, spawner = spawner, homeX = x, nextAttack = now() + 1, contrib = {}, poise = 100,
		energy = 0, maxEnergy = 0,
	}
	if override then
		for k, v in pairs(override) do
			F[k] = v
		end
	end
	if F.boss and not override then
		F.maxHp = math.floor(def.HP * (1 + 0.6 * math.max(0, playersInWorld(worldId) - 1)))
	end
	if def.Raid and Systems.Raids and not override then
		local hpMult, atkMult, diff = Systems.Raids.Mult(worldId)
		F.maxHp = math.floor(F.maxHp * hpMult)
		F.atk = math.floor(F.atk * atkMult)
		F.difficulty = diff
	end
	F.hp = F.maxHp
	model:SetAttribute("Enemy", true)
	model:SetAttribute("EnemyId", enemyId)
	model:SetAttribute("Name", def.Name)
	model:SetAttribute("Level", F.level)
	model:SetAttribute("HP", F.hp)
	model:SetAttribute("MaxHP", F.maxHp)
	model:SetAttribute("Boss", def.Boss == true)
	model:SetAttribute("Scale", s)
	model:SetAttribute("Facing", -1)
	setLookAttrs(model, def.Look)
	root.CFrame = CFrame.new(x, F.y, 0)
	model.Parent = FighterFolder
	CollectionService:AddTag(model, "Sprite")
	Fighters[F] = true
	if F.boss then
		fx("Text", { Pos = Vector3.new(x, 10, 0), Text = def.Name .. " appears!", Color = Color3.fromRGB(255, 80, 80), Big = true })
	end
	return F
end

local function enemyAttack(F, target, dir)
	local t = now()
	local def = F.def
	local enraged = F.phase and F.phase >= 2
	local cdMul = enraged and 0.65 or 1
	-- bosses: specials on a timer
	if F.boss and def.Moves and t >= (F.nextSpecial or 0) then
		F.nextSpecial = t + math.random(30, 50) / 10 * cdMul
		local moveName = def.Moves[math.random(1, #def.Moves)]
		local mv = BossMoves[moveName]
		F.stunUntil = 0
		runAbility(F, nil, mv, dir)
		F.busyUntil = t + (mv.Windup or 0.3) + 0.8
		F.nextAttack = F.busyUntil + 0.3
		return
	end
	if F.ai == "Shooter" and math.abs(posOf(target).X - F.x) > 7 then
		runAbility(F, nil, ShotMove, dir)
		F.busyUntil = t + 0.8
		F.nextAttack = t + math.random(16, 26) / 10
		return
	end
	-- telegraphed melee: windup pose, then strike
	local windup = F.boss and 0.3 or 0.42
	setAct(F, "windup", windup)
	F.busyUntil = t + windup + 0.35
	F.nextAttack = t + (F.boss and 0.9 or math.random(13, 20) / 10) * cdMul
	task.delay(windup, function()
		if F.dead or now() < (F.stunUntil or 0) then
			return
		end
		setAct(F, (F.boss and math.random() < 0.5) and "heavy" or "light1", 0.3)
		local mdef = { Range = 5.5, Height = 5, Power = F.boss and 1.3 or 1.0, Knock = Vector3.new(18, 6, 0), Stun = 0.45 }
		meleeSwing(F, mdef, F.facing, { Melee = false })
	end)
end

local function stepEnemy(F, dt)
	local t = now()
	local s = F.scale
	local ground = 2.5 * s
	-- physics
	if F.airborne or F.y > ground + 0.01 then
		local g = (t < (F.stunUntil or 0)) and 70 or 110 -- juggled targets float a little
		F.vy -= g * dt
		F.y += F.vy * dt
		if F.y <= ground then
			F.y = ground
			F.vy = 0
			F.airborne = false
		end
	end
	F.x += F.vx * dt
	F.vx *= math.exp(-(F.airborne and 1.5 or 9) * dt)
	local x0, x1 = worldBounds(F.world)
	F.x = math.clamp(F.x, x0 + 1, x1 - 1)

	-- burn ticks handled in the slow loop; AI below
	if F.ai == "Dummy" then
		if t - (F.lastHurt or 0) > 3 then
			F.hp = F.maxHp
			F.model:SetAttribute("HP", F.hp)
		end
	elseif not stunned(F) and t >= (F.busyUntil or 0) then
		F.guarding = false
		local target, dist = nil, F.boss and 90 or 45
		for P in pairs(Fighters) do
			if P.isPlayer and not P.dead and P.world == F.world then
				local d = math.abs(posOf(P).X - F.x)
				if d < dist then
					target, dist = P, d
				end
			end
		end
		if F.aggro and F.aggro.dead then
			F.aggro = nil
		end
		target = (F.aggro and F.aggro.world == F.world and math.abs(posOf(F.aggro).X - F.x) < 80) and F.aggro or target
		local speed = F.speed * ((F.phase or 1) >= 2 and 1.3 or 1)
		if target then
			local tp = posOf(target)
			local dx = tp.X - F.x
			local dir = dx >= 0 and 1 or -1
			F.facing = dir
			local adx = math.abs(dx)
			local want = (F.ai == "Shooter") and 16 or (3.6 * s)
			if F.ai == "Guard" and adx < 9 then
				F.guarding = math.random() < 0.7
			end
			if F.ai == "Ninja" and adx < 10 and t > (F.nextDodge or 0) and target.isPlayer and t - (target.lastAttackTime or 0) < 0.2 then
				-- ninjas read your attack and blink behind you
				F.nextDodge = t + 3
				F.x = tp.X - (target.facing or 1) * -3.5
				F.iframeUntil = t + 0.3
				fx("Rush", { From = Vector3.new(F.x, F.y, 0), To = Vector3.new(F.x, F.y, 0), Color = Color3.fromRGB(180, 180, 255), Vanish = true })
			elseif adx > want + 1 then
				F.x += dir * speed * dt
			elseif F.ai == "Shooter" and adx < 8 and t < F.nextAttack then
				F.x -= dir * speed * 0.8 * dt -- back off
			end
			if adx <= want + 2 and t >= F.nextAttack then
				enemyAttack(F, target, dir)
			elseif F.boss and t >= (F.nextSpecial or 0) and adx < 50 then
				enemyAttack(F, target, dir)
			end
		else
			-- wander near home
			if not F.wanderTo or math.abs(F.wanderTo - F.x) < 1 then
				if t > (F.wanderWait or 0) then
					F.wanderTo = F.homeX + math.random(-18, 18)
					F.wanderWait = t + math.random(20, 50) / 10
				end
			else
				local dir = (F.wanderTo > F.x) and 1 or -1
				F.facing = dir
				F.x += dir * speed * 0.4 * dt
			end
		end
	end
	-- boss phases
	if F.boss and not F.dead then
		local frac = F.hp / F.maxHp
		if (F.phase or 1) < 2 and frac <= 0.5 then
			F.phase = 2
			F.model:SetAttribute("Enraged", true)
			fx("Text", { Pos = posOf(F) + Vector3.new(0, 6, 0), Text = F.def.Name .. " is ENRAGED!", Color = Color3.fromRGB(255, 60, 60), Big = true })
			fx("Shake", { Pos = posOf(F), Power = 1 })
			if F.def.Raid then
				for i = 1, 3 do
					spawnEnemy("MistGenin", F.world, F.x + (i - 2) * 12, nil)
				end
			end
		elseif F.def.Raid and (F.phase or 1) < 3 and frac <= 0.2 then
			F.phase = 3
			fx("Text", { Pos = posOf(F) + Vector3.new(0, 6, 0), Text = "RIFT COLLAPSE - FINAL PHASE", Color = Color3.fromRGB(255, 60, 200), Big = true })
			F.speed *= 1.2
		end
		if F.phase == 3 and t >= (F.nextCollapse or 0) then
			F.nextCollapse = t + 6
			-- arena-wide pulse: only safe in the air or with a dash/barrier
			fx("Warn", { Owner = F.model, Kind = "Ground", Length = 200, Time = 1.2, Color = Color3.fromRGB(255, 60, 200) })
			task.delay(1.2, function()
				if F.dead then
					return
				end
				for P in pairs(Fighters) do
					if P.isPlayer and P.world == F.world and not isAirborne(P) then
						deal(F, P, { Power = 1.4, Scale = "ENG", Knock = Vector3.new(10, 30, 0), Stun = 0.5, Projectile = true, Color = Color3.fromRGB(255, 60, 200) })
					end
				end
			end)
		end
	end
	F.root.CFrame = CFrame.lookAt(Vector3.new(F.x, F.y, 0), Vector3.new(F.x + F.facing, F.y, 0))
	-- movement flags for the client animator (only replicated when they change)
	local moving = math.abs(F.x - (F.lastX or F.x)) > 0.6 * dt
	F.lastX = F.x
	if F.sentMoving ~= moving then
		F.sentMoving = moving
		F.model:SetAttribute("Moving", moving)
	end
	local air = F.y > ground + 0.3 and (F.vy > 0 and 1 or -1) or 0
	if F.sentAir ~= air then
		F.sentAir = air
		F.model:SetAttribute("Air", air)
	end
	if F.sentFacing ~= F.facing then
		F.sentFacing = F.facing
		F.model:SetAttribute("Facing", F.facing)
	end
end

local function setupSpawners()
	for _, w in ipairs(Config.Worlds) do
		if w.Kind ~= "soon" then
			local x0 = worldX0(w.Id)
			for _, sp in ipairs(w.Spawns or {}) do
				table.insert(Spawners, { World = w.Id, Enemy = sp.Enemy, X = x0 + sp.X, Count = sp.Count, Alive = 0, Next = 0, Delay = 8, Spread = sp.Spread or 25 })
			end
			if w.Boss then
				table.insert(Spawners, { World = w.Id, Enemy = w.Boss.Enemy, X = x0 + w.Boss.X, Count = 1, Alive = 0, Next = 0, Delay = w.Boss.Respawn, Boss = true })
			end
		end
	end
end

local function stepSpawners()
	local t = now()
	for _, sp in ipairs(Spawners) do
		if sp.Alive < sp.Count and t >= sp.Next then
			-- bosses wait for a player in their world
			if not sp.Boss or playersInWorld(sp.World) > 0 then
				sp.Alive += 1
				sp.Next = t + (sp.Boss and 0 or 1.5)
				spawnEnemy(sp.Enemy, sp.World, sp.X + (sp.Boss and 0 or math.random(-sp.Spread, sp.Spread)), sp)
			end
		end
	end
end

----------------------------------------------------------------
-- 8. REWARDS, QUESTS, RACES
----------------------------------------------------------------
local function notify(player, text, color)
	Net:FireClient(player, "Notify", text, color)
end

local function grantAbility(player, id, why, silent)
	local prof = Profiles[player]
	if prof.Abilities[id] then
		return false
	end
	prof.Abilities[id] = 0
	local ab = Config.Abilities[id]
	if not silent then
		Net:FireClient(player, "Unlock", id, why)
	end
	-- auto-equip into a free slot
	if not ab.Ultimate then
		for i = 1, 4 do
			if prof.Equipped[i] == "" then
				prof.Equipped[i] = id
				break
			end
		end
	end
	return true
end

-- What the player gets next (shown on the level-up popup)
nextUnlock = function(prof)
	local best, text = math.huge, nil
	for lvl, id in pairs(Config.LevelAbilities) do
		if lvl > prof.Level and lvl < best and not prof.Abilities[id] then
			best, text = lvl, Config.Abilities[id].Name
		end
	end
	for _, t in ipairs(Config.Transformations[prof.Race]) do
		if t.Level > prof.Level and t.Level < best then
			best, text = t.Level, t.Name .. " form"
		end
	end
	return text and ("Next: " .. text .. " at level " .. best) or ""
end

local function addXP(player, amount)
	local prof = Profiles[player]
	local F = PF[player]
	local eff = effectiveStats(prof)
	local mult = 1 + eff.POT * 0.02
	if prof.Race == "Human" then
		mult += 0.15
	end
	mult += bonusFor(prof).XP
	prof.XP += math.floor(amount * mult)
	local leveled = false
	while prof.Level < Config.MaxLevel and prof.XP >= Config.XPToNext(prof.Level) do
		prof.XP -= Config.XPToNext(prof.Level)
		prof.Level += 1
		leveled = true
		local pts = Config.StatPointsPerLevel + math.floor(eff.POT / Config.PotentialBonusEvery)
		if prof.Race == "Human" and prof.Level % 5 == 0 then
			pts += 1
		end
		prof.StatPoints += pts
		local news = {}
		local ab = Config.LevelAbilities[prof.Level]
		if ab and grantAbility(player, ab, "Reached level " .. prof.Level, true) then
			table.insert(news, "New technique: " .. Config.Abilities[ab].Name)
		end
		for _, t in ipairs(Config.Transformations[prof.Race]) do
			if t.Level == prof.Level then
				table.insert(news, "New form: " .. t.Name .. " (press T)")
			end
		end
		for _, w in ipairs(Config.Worlds) do
			if w.Level == prof.Level and w.Kind ~= "soon" and w.Kind ~= "hub" then
				table.insert(news, "World open: " .. w.Name)
			end
		end
		Net:FireClient(player, "LevelUp", prof.Level, pts, news, nextUnlock(prof))
	end
	if leveled and F then
		refreshPlayerStats(F)
		F.hp = F.maxHp
		F.energy = F.maxEnergy
		F.model:SetAttribute("HP", F.hp)
		fx("LevelUp", { Model = F.model })
		QuestCheck(player, "Level", nil, prof.Level)
	end
end

local function questAvailable(prof, qid)
	local q = Config.Quests[qid]
	if prof.Quests[qid] or (prof.Done[qid] and not q.Repeatable) then
		return false
	end
	return not q.Requires or prof.Done[q.Requires] == true
end

QuestCheck = function(player, qtype, target, value)
	local prof = Profiles[player]
	if not prof then
		return
	end
	local changed = false
	for qid, prog in pairs(prof.Quests) do
		local q = Config.Quests[qid]
		if q and q.Type == qtype and prog < q.Count then
			if qtype == "Kill" or qtype == "Boss" then
				if q.Target == target then
					prof.Quests[qid] = prog + 1
					changed = true
				end
			elseif qtype == "Combo" or qtype == "Level" then
				if value >= q.Count then
					prof.Quests[qid] = q.Count
					changed = true
				end
			end
			if changed and prof.Quests[qid] >= q.Count then
				notify(player, "Quest ready: " .. q.Name .. " - return to " .. q.Npc, Color3.fromRGB(120, 255, 160))
			end
		end
	end
	if changed then
		Net:FireClient(player, "Quests", prof.Quests, prof.Done)
	end
end

local function rollRace(prof)
	local pool = {}
	local total = 0
	local forceHigh = prof.SpinPity + 1 >= Config.RacePity
	for _, id in ipairs(Config.RaceOrder) do
		local r = Config.Races[id]
		if not forceHigh or Config.Rarities[r.Rarity].Order >= 4 then
			total += r.Weight
			table.insert(pool, { id, total })
		end
	end
	local roll = math.random() * total
	local result = pool[#pool][1]
	for _, e in ipairs(pool) do
		if roll <= e[2] then
			result = e[1]
			break
		end
	end
	if Config.Rarities[Config.Races[result].Rarity].Order >= 4 then
		prof.SpinPity = 0
	else
		prof.SpinPity += 1
	end
	return result
end

local function grantRaceAbilities(player)
	local prof = Profiles[player]
	for id, ab in pairs(Config.Abilities) do
		if ab.Race and ab.Race[prof.Race] then
			grantAbility(player, id, "Race technique")
		end
	end
end

local function pvpRating(winner, loser)
	local pw, pl = Profiles[winner], Profiles[loser]
	local expected = 1 / (1 + 10 ^ ((pl.Rating - pw.Rating) / 400))
	local delta = math.max(4, math.floor(Config.PvP.RatingK * (1 - expected)))
	pw.Rating += delta
	pl.Rating = math.max(0, pl.Rating - delta)
	-- match history (newest first, last 10) for the PvP screen
	local t = os.time()
	local function log(prof, opp, win, d)
		table.insert(prof.PvPHistory, 1, { Opp = opp.Name, Win = win, Delta = d, Rating = prof.Rating, Time = t })
		while #prof.PvPHistory > 10 do
			table.remove(prof.PvPHistory)
		end
	end
	log(pw, pl, true, delta)
	log(pl, pw, false, -delta)
	return delta
end

onKO = function(T, A)
	if T.dead then
		return
	end
	T.dead = true
	T.hp = 0
	setAct(T, "ko", 10)
	if T.isPlayer then
		T.transform = nil
		T.charging = false
		T.blocking = false
		T.model:SetAttribute("Transform", "")
		T.model:SetAttribute("AuraColor", nil)
		T.model:SetAttribute("HairOverride", nil)
		T.model:SetAttribute("Charging", false)
		T.model:SetAttribute("Blocking", false)
		Net:FireClient(T.player, "KO", Config.KOTime)
		local inMatch = Systems.Arena and Systems.Arena.OnKO(T.player)
		if not inMatch and A and A.isPlayer and WorldById[T.world].Kind == "arena" then
			-- casual Colosseum duel: gold and XP, no rating (rating only moves in ranked matches)
			Profiles[A.player].Gold += Config.PvP.WinGold
			addXP(A.player, Config.PvP.WinXP)
			notify(A.player, "KO! +" .. Config.PvP.WinGold .. " Gold", Color3.fromRGB(255, 220, 80))
			notify(T.player, "Defeated by " .. A.player.DisplayName, Color3.fromRGB(255, 120, 120))
			sendData(A.player)
		end
		local player = T.player
		task.delay(Config.KOTime, function()
			if player.Parent and PF[player] == T then
				player:LoadCharacter()
			end
		end)
		return
	end
	-- enemy defeated
	local def = T.def
	Fighters[T] = nil
	if T.spawner then
		T.spawner.Alive -= 1
		T.spawner.Next = now() + T.spawner.Delay
	end
	fx("KO", { Pos = posOf(T), Boss = T.boss })
	local total = 0
	for _, d in pairs(T.contrib) do
		total += d
	end
	for player, d in pairs(T.contrib) do
		if player.Parent and Profiles[player] and d >= total * 0.05 then
			local prof = Profiles[player]
			local PFp = PF[player]
			local bonus = styleBonus(PFp and PFp.comboHits or 0)
			local xp = (T.xpOverride or def.XP) * (1 + bonus)
			local gold = math.floor((T.goldOverride or def.Gold) * (1 + bonus))
			prof.Gold += gold
			prof.Kills += 1
			if T.boss then
				prof.BossKills += 1
			end
			if def.Raid and Systems.Raids then
				Systems.Raids.OnClear(player, T.world)
			end
			addXP(player, xp)
			Net:FireClient(player, "Reward", { XP = math.floor(xp), Gold = gold, Bonus = bonus, Name = def.Name })
			QuestCheck(player, T.boss and "Boss" or "Kill", T.enemyId)
			if T.boss then
				QuestCheck(player, "Kill", T.enemyId)
			end
			for _, drop in ipairs(Content.EnemyDrops[T.enemyId] or {}) do
				if math.random() < drop.Chance then
					local item = Content.Items[drop.Item]
					giveItem(prof, drop.Item, 1)
					Net:FireClient(player, "ItemDrop", drop.Item)
					if item.Rarity ~= "Common" then
						fx("Text", { Pos = posOf(T) + Vector3.new(0, 4, 0), Text = item.Name .. "!", Color = Config.Rarities[item.Rarity].Color, Big = true })
					end
				end
			end
			for abId, chance in pairs(def.Drops or {}) do
				if not prof.Abilities[abId] and math.random() < chance then
					grantAbility(player, abId, "Dropped by " .. def.Name)
					fx("Text", { Pos = posOf(T) + Vector3.new(0, 5, 0), Text = player.DisplayName .. " found " .. Config.Abilities[abId].Name .. "!", Color = Color3.fromRGB(255, 190, 40), Big = true })
				end
			end
			-- rare roaming rival
			if not T.boss and math.random() < Config.RivalChance and PFp and not PFp.rival then
				local lvl = prof.Level
				PFp.rival = spawnEnemy("Rival", PFp.world, posOf(PFp).X + 20, nil, {
					level = lvl, maxHp = 400 + 140 * lvl, atk = 6 + lvl * 1.7, defn = 2 + lvl * 0.9,
					xpOverride = 90 * lvl, goldOverride = 20 * lvl, boss = true,
				})
				PFp.rival.hp = PFp.rival.maxHp
				PFp.rival.model:SetAttribute("HP", PFp.rival.hp)
				PFp.rival.model:SetAttribute("MaxHP", PFp.rival.maxHp)
				PFp.rival.model:SetAttribute("Level", lvl)
				notify(player, "Your rival Kaizen has found you!", Color3.fromRGB(255, 80, 80))
				local rival = PFp.rival
				task.delay(90, function()
					if not rival.dead then
						rival.dead = true
						Fighters[rival] = nil
						rival.model:Destroy()
					end
					if PFp.rival == rival then
						PFp.rival = nil
					end
				end)
			end
			sendData(player)
		end
	end
	if T.enemyId == "Rival" then
		for _, PFp in pairs(PF) do
			if PFp.rival == T then
				PFp.rival = nil
			end
		end
	end
	task.delay(0.9, function()
		T.model:Destroy()
	end)
end

----------------------------------------------------------------
-- PLAYER LIFECYCLE
----------------------------------------------------------------
local function snapshot(player)
	local prof = Profiles[player]
	local F = PF[player]
	local eff = effectiveStats(prof, F and F.transform)
	local mastery = {}
	for id, xp in pairs(prof.Abilities) do
		mastery[id] = masteryLevel(xp)
	end
	return {
		Name = prof.Name, Created = prof.Created, Look = prof.Look, Race = prof.Race, RaceSpins = prof.RaceSpins, SpinPity = prof.SpinPity,
		Level = prof.Level, XP = prof.XP, XPNext = Config.XPToNext(prof.Level), StatPoints = prof.StatPoints,
		Stats = prof.Stats, Eff = eff, Gold = prof.Gold, Abilities = prof.Abilities, Mastery = mastery,
		Equipped = prof.Equipped, Ultimate = prof.Ultimate, Quests = prof.Quests, Done = prof.Done, World = prof.World,
		StatRerolls = prof.StatRerolls, Rating = prof.Rating, Power = Config.PowerLevel(eff, prof.Level),
		Kills = prof.Kills, BossKills = prof.BossKills, BestCombo = prof.BestCombo, RaidClears = prof.RaidClears,
		Transform = F and F.transform or 0, SeenIntro = prof.SeenIntro,
		Base = prof.Base, Invested = prof.Invested, Trained = prof.Trained, TrainPoints = prof.TrainPoints,
		TrainTotal = prof.TrainTotal, TrainSessions = (prof.TrainDay == math.floor(os.time() / 86400)) and prof.TrainSessions or {},
		Belt = Config.BeltFor(prof.TrainTotal).Name, Awakened = prof.Awakened, Bonus = bonusFor(prof),
		RespecCost = Config.RespecCost(prof.Level),
		Gems = prof.Gems, Inventory = prof.Inventory, Gear = prof.Gear, GearBonus = gearBonus(prof), Settings = prof.Settings,
		Tutorial = prof.Tutorial, Daily = Systems.Meta and Systems.Meta.DailyState(prof) or nil, PvPHistory = prof.PvPHistory,
		Party = Systems.Party and Systems.Party.StateFor(player) or nil,
	}
end

sendData = function(player)
	if Profiles[player] then
		Net:FireClient(player, "Data", snapshot(player))
	end
end

local function hideBody(char)
	local function hide(d)
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CastShadow = false
		elseif d:IsA("Decal") then
			d.Transparency = 1
		elseif d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			task.defer(function()
				d:Destroy()
			end)
		end
	end
	for _, d in ipairs(char:GetDescendants()) do
		hide(d)
	end
	char.DescendantAdded:Connect(hide)
end

local function onCharacter(player, char)
	local prof = Profiles[player]
	local hum = char:WaitForChild("Humanoid")
	local root = char:WaitForChild("HumanoidRootPart")
	hideBody(char)
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.MaxHealth = 1e7
	hum.Health = 1e7
	hum.UseJumpPower = true
	hum.JumpPower = 62
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	local old = PF[player]
	if old then
		Fighters[old] = nil
	end
	local F = {
		isPlayer = true, player = player, model = char, root = root, humanoid = hum, world = prof.World,
		facing = 1, scale = 1, cds = {},
	}
	PF[player] = F
	refreshPlayerStats(F)
	F.hp, F.energy = F.maxHp, F.maxEnergy
	char:SetAttribute("Fighter", true)
	char:SetAttribute("Name", prof.Name ~= "" and prof.Name or player.DisplayName)
	char:SetAttribute("HP", F.hp)
	char:SetAttribute("Transform", "")
	setLookAttrs(char, prof.Look, prof.Race)
	CollectionService:AddTag(char, "Sprite")
	local sp = spawnPoint(prof.World)
	char:PivotTo(CFrame.lookAt(sp, sp + Vector3.new(1, 0, 0)))
	if prof.Created then
		Fighters[F] = true
	end
	sendData(player)
end

local function onPlayerAdded(player)
	player.DevEnableMouseLock = false -- Shift is the dash key, not shift-lock
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local lv = Instance.new("IntValue")
	lv.Name = "Level"
	lv.Parent = ls
	local pw = Instance.new("IntValue")
	pw.Name = "Power"
	pw.Parent = ls
	ls.Parent = player
	local prof = loadProfile(player)
	if not player.Parent then
		return
	end
	Profiles[player] = prof
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	player:LoadCharacter()
	if Systems.Social then
		task.delay(3, Systems.Social.Arrived, player) -- followed a friend here?
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end
Players.PlayerRemoving:Connect(function(player)
	saveProfile(player)
	local F = PF[player]
	if F then
		Fighters[F] = nil
		if F.rival and not F.rival.dead then
			F.rival.dead = true
			Fighters[F.rival] = nil
			F.rival.model:Destroy()
		end
	end
	PF[player] = nil
	Profiles[player] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(saveProfile, p)
	end
	task.wait(3)
end)

local function teleportTo(player, worldId)
	local prof = Profiles[player]
	local w = WorldById[worldId]
	local F = PF[player]
	if not w or w.Kind == "soon" or not F then
		return
	end
	if prof.Level < w.Level then
		notify(player, w.Name .. " needs level " .. w.Level, Color3.fromRGB(255, 120, 120))
		return
	end
	if w.RequiresQuest and not prof.Done[w.RequiresQuest] then
		notify(player, "Complete '" .. Config.Quests[w.RequiresQuest].Name .. "' first", Color3.fromRGB(255, 120, 120))
		return
	end
	prof.World = worldId
	if Systems.Party then
		Systems.Party.MemberChanged(player)
	end
	F.world = worldId
	local sp = spawnPoint(worldId)
	F.root.CFrame = CFrame.lookAt(sp, sp + Vector3.new(1, 0, 0))
	Net:FireClient(player, "World", worldId)
	sendData(player)
end

for prompt, target in pairs(Portals) do
	prompt.Triggered:Connect(function(player)
		teleportTo(player, target)
	end)
end

-- NPCs
local NpcInfo = {}
local function buildNPCs()
	for _, w in ipairs(Config.Worlds) do
		for _, n in ipairs(w.NPCs or {}) do
			local model = Instance.new("Model")
			model.Name = n.Name
			local x = worldX0(w.Id) + n.X
			local root = part({ Name = "HumanoidRootPart", Size = Vector3.new(2, 5, 1), Position = Vector3.new(x, 2.5, -1.5), Transparency = 1, CanCollide = false })
			root.Parent = model
			model.PrimaryPart = root
			model:SetAttribute("NPC", true)
			model:SetAttribute("NpcId", n.Id) -- picks its animated sprite (FighterSheet Characters[n.Id])
			model:SetAttribute("Name", n.Name)
			model:SetAttribute("Facing", 1)
			setLookAttrs(model, n.Look)
			local pr = Instance.new("ProximityPrompt")
			pr.ActionText = "Talk"
			pr.ObjectText = n.Name
			pr.RequiresLineOfSight = false
			pr.MaxActivationDistance = 10
			pr.Parent = root
			model.Parent = FighterFolder
			CollectionService:AddTag(model, "Sprite")
			NpcInfo[n.Id] = { World = w.Id, Name = n.Name }
			pr.Triggered:Connect(function(player)
				local prof = Profiles[player]
				if not prof or not prof.Created then
					return
				end
				if n.Role == "Stylist" then
					Net:FireClient(player, "Stylist")
					return
				end
				local list = {}
				for qid, q in pairs(Config.Quests) do
					if q.Npc == n.Id then
						local state = "locked"
						if prof.Quests[qid] then
							state = prof.Quests[qid] >= q.Count and "claim" or "active"
						elseif questAvailable(prof, qid) then
							state = "available"
						elseif prof.Done[qid] then
							state = "done"
						end
						table.insert(list, { Id = qid, State = state, Progress = prof.Quests[qid] or 0 })
					end
				end
				Net:FireClient(player, "Dialog", n.Id, n.Name, list)
			end)
		end
	end
end
buildNPCs()
setupSpawners()

----------------------------------------------------------------
-- TRAINING GROUNDS + POWER LEADERBOARD (Nexus hub)
----------------------------------------------------------------
local Handlers = {} -- remote message handlers (filled in here and in section 9)
local TrainSessions = {} -- [player] = { Stat, Token, Start }
local function today()
	return math.floor(os.time() / 86400)
end

local function buildTraining()
	local hub = WorldFolder:FindFirstChild("Nexus")
	if not hub then
		return
	end
	local x0 = worldX0("Nexus")
	local theme = WorldById.Nexus
	for stat, st in pairs(Config.Training.Stations) do
		local x = x0 + st.X
		local base = part({ Name = "Station_" .. stat, Size = Vector3.new(5, 1, 4), Position = Vector3.new(x, 0.5, -4), Color = shade(theme.Top, 0.8), CanCollide = false, Parent = hub })
		if stat == "STR" then -- hanging bag
			part({ Size = Vector3.new(0.4, 5, 0.4), Position = Vector3.new(x, 8.5, -4), Color = Color3.fromRGB(90, 90, 100), CanCollide = false, Parent = hub })
			part({ Size = Vector3.new(2.2, 4, 2.2), Position = Vector3.new(x, 4.5, -4), Color = Color3.fromRGB(170, 50, 50), CanCollide = false, Parent = hub })
		elseif stat == "SPD" then -- hurdles
			for i = -1, 1 do
				part({ Size = Vector3.new(0.4, 2, 3), Position = Vector3.new(x + i * 1.8, 1.5, -4), Color = Color3.fromRGB(240, 240, 240), CanCollide = false, Parent = hub })
			end
		elseif stat == "ENG" then -- glowing stone
			part({ Size = Vector3.new(3, 2.4, 2.4), Position = Vector3.new(x, 2.2, -4), Color = Color3.fromRGB(110, 120, 150), CanCollide = false, Parent = hub })
			part({ Size = Vector3.new(1, 1, 1), Position = Vector3.new(x, 4.2, -4), Color = Color3.fromRGB(120, 220, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = hub })
		else -- wooden post with arms
			part({ Size = Vector3.new(1.2, 6, 1.2), Position = Vector3.new(x, 4, -4), Color = Color3.fromRGB(140, 95, 55), CanCollide = false, Parent = hub })
			part({ Size = Vector3.new(4, 0.6, 0.6), Position = Vector3.new(x, 5, -4), Color = Color3.fromRGB(120, 80, 45), CanCollide = false, Parent = hub })
		end
		label(base, st.Name .. " (" .. Config.StatInfo[stat].Name .. ")", Config.Theme.Accent, 12).Parent.StudsOffset = Vector3.new(0, 9, 0)
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Train " .. Config.StatInfo[stat].Name
		pr.ObjectText = st.Name
		pr.RequiresLineOfSight = false
		pr.MaxActivationDistance = 9
		pr.Parent = base
		pr.Triggered:Connect(function(player)
			local prof = Profiles[player]
			local F = PF[player]
			if not prof or not prof.Created or not F or F.dead or F.world ~= "Nexus" then
				return
			end
			local token = tostring(math.random(1, 1e9))
			TrainSessions[player] = { Stat = stat, Token = token, Start = now() }
			Net:FireClient(player, "Train", stat, token)
		end)
	end
end

-- Score 0-100 from the client minigame. The server bounds it: real elapsed time, a token per session,
-- a cap per session and daily falloff, so spamming can't farm stats.
function Handlers.TrainEnd(player, F, token, score)
	local sess = TrainSessions[player]
	TrainSessions[player] = nil
	if not sess or sess.Token ~= token then
		return
	end
	local T = Config.Training
	local elapsed = now() - sess.Start
	score = math.clamp(math.floor(tonumber(score) or 0), 0, 100)
	if elapsed < T.MinSeconds or elapsed > T.MaxSeconds then
		Net:FireClient(player, "TrainResult", sess.Stat, 0, 0, false, "Session timed out")
		return
	end
	local prof = Profiles[player]
	if prof.TrainDay ~= today() then
		prof.TrainDay = today()
		for _, k in ipairs(STAT_KEYS) do
			prof.TrainSessions[k] = 0
		end
	end
	local done = prof.TrainSessions[sess.Stat]
	local mult = 1
	if done >= T.FullSessions then
		mult = T.DailyFalloff[done - T.FullSessions + 1] or T.MinFalloff
	end
	prof.TrainSessions[sess.Stat] = done + 1
	local pts = math.floor(score / 100 * T.MaxPointsPerSession * mult + 0.5)
	local gained = 0
	prof.TrainPoints[sess.Stat] += pts
	prof.TrainTotal += pts
	while prof.TrainPoints[sess.Stat] >= T.PointsPerStat do
		prof.TrainPoints[sess.Stat] -= T.PointsPerStat
		prof.Trained[sess.Stat] += 1
		gained += 1
	end
	local beltBefore = F and F.model:GetAttribute("Belt")
	syncStats(prof)
	if F then
		refreshPlayerStats(F)
	end
	if score > 0 then
		addXP(player, score * T.XPPerScore * prof.Level)
	end
	local beltAfter = Config.BeltFor(prof.TrainTotal).Name
	Net:FireClient(player, "TrainResult", sess.Stat, pts, gained, beltBefore ~= nil and beltBefore ~= beltAfter and beltAfter or false, mult < 1 and ("Tired: x" .. mult .. " gains today") or nil)
	sendData(player)
end

function Handlers.TrainCancel(player)
	TrainSessions[player] = nil
end
Players.PlayerRemoving:Connect(function(p)
	TrainSessions[p] = nil
end)

-- Power leaderboard: an OrderedDataStore + a board in the hub that refreshes every minute.
local PowerStore
pcall(function()
	PowerStore = DataStoreService:GetOrderedDataStore(Config.DataStoreName .. "_Power")
end)
local NameCache = {}
local BoardRows = {}

local function buildBoard()
	local hub = WorldFolder:FindFirstChild("Nexus")
	local lb = WorldById.Nexus.Leaderboard
	if not hub or not lb then
		return
	end
	local board = part({ Name = "PowerBoard", Size = Vector3.new(14, 11, 0.6), Position = Vector3.new(worldX0("Nexus") + lb.X, 7.5, -8), Color = Config.Theme.Panel, CanCollide = false, Parent = hub })
	part({ Size = Vector3.new(14.8, 11.8, 0.4), Position = board.Position - Vector3.new(0, 0, 0.3), Color = Config.Theme.Border, Material = Enum.Material.Neon, CanCollide = false, Parent = hub })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.LightInfluence = 0
	sg.CanvasSize = Vector2.new(560, 440)
	sg.Parent = board
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 50)
	title.Font = Enum.Font.Arcade
	title.TextScaled = true
	title.TextColor3 = Config.Theme.Border
	title.Text = "TOP POWER LEVELS"
	title.Parent = sg
	for i = 1, 10 do
		local r = Instance.new("TextLabel")
		r.BackgroundTransparency = 1
		r.Position = UDim2.new(0, 20, 0, 50 + (i - 1) * 38)
		r.Size = UDim2.new(1, -40, 0, 34)
		r.Font = Enum.Font.Arcade
		r.TextScaled = true
		r.TextXAlignment = Enum.TextXAlignment.Left
		r.TextColor3 = i == 1 and Config.Theme.Gold or Config.Theme.Text
		r.Text = i .. ".  ---"
		r.Parent = sg
		BoardRows[i] = r
	end
end

local function nameOf(userId)
	if NameCache[userId] then
		return NameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = p and p.DisplayName
	if not name then
		local ok, n = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = ok and n or ("#" .. userId)
	end
	NameCache[userId] = name
	return name
end

local function refreshBoard()
	if not PowerStore or #BoardRows == 0 then
		return
	end
	local ok, pages = pcall(function()
		return PowerStore:GetSortedAsync(false, 10)
	end)
	if not ok or not pages then
		return
	end
	local ok2, entries = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not ok2 or type(entries) ~= "table" then
		return
	end
	for i = 1, 10 do
		local e = entries[i]
		BoardRows[i].Text = e and string.format("%d.  %s   %d", i, nameOf(tonumber(e.key) or 0), e.value) or (i .. ".  ---")
	end
end

local function savePower(player)
	local prof = Profiles[player]
	if not PowerStore or not prof or not prof.Created or player:GetAttribute("NoSave") then
		return
	end
	local power = Config.PowerLevel(effectiveStats(prof), prof.Level)
	NameCache[player.UserId] = prof.Name -- show fighter names, not account names
	pcall(function()
		PowerStore:SetAsync(tostring(player.UserId), power)
	end)
end

buildTraining()
buildBoard()
task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do
			savePower(p)
		end
		refreshBoard()
		task.wait(60)
	end
end)
Players.PlayerRemoving:Connect(savePower)

----------------------------------------------------------------
-- 9. REMOTE HANDLERS (validate everything)
----------------------------------------------------------------
local function canAct(F)
	return F and not F.dead and not stunned(F) and Fighters[F] and F.root and F.root.Parent
end

local function cleanDir(d)
	return (d == -1) and -1 or 1
end


function Handlers.Light(player, F, dir)
	if not canAct(F) or F.charging then
		return
	end
	local t = now()
	local cd = Config.Melee.Light.Cooldown / Config.AttackSpeed(F.eff)
	if t - (F.lastLight or 0) < cd - 0.04 then -- small leeway: buffered client presses arrive with network jitter
		return
	end
	dir = cleanDir(dir)
	F.facing = dir
	F.model:SetAttribute("Facing", dir)
	F.lastAttackTime = t
	local def, act, extra = Config.Melee.Light, nil, nil
	if t - (F.lastDash or 0) < 0.35 then
		local d = Config.Melee.DashStrike
		extra = { Power = d.Power, Knock = d.Knock, Stun = d.Stun }
		act = "light4"
		F.chain = 0
	elseif isAirborne(F) then
		local d = Config.Melee.Air
		extra = { Power = d.Power, Knock = d.Knock, Stun = d.Stun }
		act = "air"
		-- small hover so aerial combos feel good
		Net:FireClient(player, "Knock", Vector3.new(dir * 2, 10, 0), 0)
	else
		if t - (F.lastLight or 0) < def.ChainWindow then
			F.chain = ((F.chain or 0) % 4) + 1
		else
			F.chain = 1
		end
		act = "light" .. F.chain
		if F.chain == 4 then
			local d = Config.Melee.Finisher
			extra = { Power = d.Power, Knock = d.Knock, Stun = d.Stun }
		end
	end
	F.lastLight = t
	setAct(F, act, 0.22)
	meleeSwing(F, def, dir, extra)
end

function Handlers.Heavy(player, F, dir)
	if not canAct(F) or F.charging then
		return
	end
	local t = now()
	local def = Config.Melee.Heavy
	if t - (F.lastHeavy or 0) < def.Cooldown / Config.AttackSpeed(F.eff) - 0.04 then
		return
	end
	dir = cleanDir(dir)
	F.facing = dir
	F.model:SetAttribute("Facing", dir)
	F.lastHeavy = t
	F.lastAttackTime = t
	local launcher = (F.chain or 0) >= 2 and t - (F.lastLight or 0) < Config.Melee.Light.ChainWindow
	F.chain = 0
	setAct(F, launcher and "launcher" or "heavy", 0.35)
	task.delay(def.Windup, function()
		if not canAct(F) then
			return
		end
		if launcher then
			local l = Config.Melee.Launcher
			meleeSwing(F, def, dir, { Power = l.Power, Knock = l.Knock, Stun = l.Stun, Heavy = true })
		else
			meleeSwing(F, def, dir, { GuardBreak = true, Heavy = true })
		end
	end)
end

function Handlers.Block(player, F, on, dir)
	if not F or F.dead then
		return
	end
	on = on == true
	if dir == 1 or dir == -1 then
		F.facing = dir
	end
	if on and not F.blocking then
		F.blockStart = now()
	end
	F.blocking = on
	F.model:SetAttribute("Blocking", on)
	if on then
		F.charging = false
	end
end

function Handlers.Dash(player, F, dir)
	if not canAct(F) then
		return
	end
	local t = now()
	if t - (F.lastDash or 0) < Config.DashCooldown or F.energy < Config.DashCost then
		return
	end
	F.energy -= Config.DashCost
	F.lastDash = t
	F.facing = cleanDir(dir)
	local astral = Profiles[player].Race == "Astral"
	F.iframeUntil = t + Config.DashIFrames * (astral and 1.5 or 1)
	setAct(F, "dash", 0.2)
	Net:FireClient(player, "Dash", Config.DashIFrames * (astral and 1.5 or 1))
end

function Handlers.Charge(player, F, on)
	if not F or F.dead then
		return
	end
	F.charging = on == true and not stunned(F)
	F.model:SetAttribute("Charging", F.charging)
	if F.charging then
		setAct(F, "charge", 60)
	else
		setAct(F, "idle", 0)
	end
end

local function useAbility(player, F, id, dir)
	if not canAct(F) or F.charging then
		return
	end
	local prof = Profiles[player]
	if type(id) ~= "string" or not Config.Abilities[id] or not prof.Abilities[id] then
		return
	end
	local t = now()
	if t < (F.cds[id] or 0) then
		return
	end
	local mlv = masteryLevel(prof.Abilities[id])
	local ab = Config.AbilityAt(id, mlv) -- milestone perks (Refined / Mastered) applied
	local cost = ab.Cost * (1 - mlv * Config.Mastery.CostCutPerLevel) * (prof.Race == "Astral" and 0.8 or 1) * (1 + (F.bonus and F.bonus.Cost or 0))
	if F.energy < cost then
		Net:FireClient(player, "NoEnergy")
		return
	end
	F.energy -= cost
	local cd = ab.Cooldown
	if ab.Ultimate and prof.Race == "Celestial" then
		cd *= 0.75
	end
	F.cds[id] = t + cd
	Net:FireClient(player, "Cooldown", id, cd)
	if ab.Kind == "Rush" or ab.Kind == "Teleport" then
		F.iframeUntil = math.max(F.iframeUntil or 0, t + 0.2)
	end
	runAbility(F, id, ab, cleanDir(dir))
end

function Handlers.Ability(player, F, slot, dir)
	local prof = Profiles[player]
	if type(slot) ~= "number" then
		return
	end
	local id = prof.Equipped[math.floor(slot)]
	if id and id ~= "" then
		useAbility(player, F, id, dir)
	end
end

function Handlers.Ultimate(player, F, dir)
	useAbility(player, F, Profiles[player].Ultimate, dir)
end

function Handlers.Transform(player, F)
	if not canAct(F) then
		return
	end
	local prof = Profiles[player]
	local list = Config.Transformations[prof.Race]
	local nextStage = (F.transform or 0) + 1
	local t = list[nextStage]
	if not t or prof.Level < t.Level then
		if F.transform then
			F.transform = nil
			F.model:SetAttribute("Transform", "")
			F.model:SetAttribute("AuraColor", nil)
			F.model:SetAttribute("HairOverride", nil)
			refreshPlayerStats(F)
			sendData(player)
		else
			notify(player, "No transformation unlocked yet (" .. list[1].Name .. " at Lv " .. list[1].Level .. ")", Color3.fromRGB(255, 200, 120))
		end
		return
	end
	if F.energy < 30 then
		Net:FireClient(player, "NoEnergy")
		return
	end
	F.transform = nextStage
	F.model:SetAttribute("Transform", t.Name)
	F.model:SetAttribute("AuraColor", t.Aura)
	F.model:SetAttribute("HairOverride", t.Hair)
	refreshPlayerStats(F)
	F.iframeUntil = now() + 0.8
	setAct(F, "charge", 0.8)
	fx("Transform", { Model = F.model, Name = t.Name, Color = t.Aura })
	-- burst knocks nearby enemies back
	local p = posOf(F)
	for _, T in ipairs(fightersInBox(F, p.X, p.Y, 8, 6)) do
		knockFighter(T, Vector3.new((posOf(T).X >= p.X and 1 or -1) * 30, 15, 0), 0.5)
	end
	sendData(player)
end

-- Name rules, then Roblox text filtering. Returns ok, name-or-reason. Yields (filtering is a web call).
local function validateName(player, raw)
	if type(raw) ~= "string" then
		return false, "Type a name"
	end
	local name = raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	local R = Config.NameRules
	if #name < R.Min then
		return false, "Name needs at least " .. R.Min .. " characters"
	elseif #name > R.Max then
		return false, "Name can be at most " .. R.Max .. " characters"
	elseif not name:match(R.Pattern) then
		return false, "Only letters, numbers, spaces, _ and -"
	elseif not name:match("%a") then
		return false, "Name needs at least one letter"
	end
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(name, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return false, "Name check is busy - try again in a moment"
	end
	if filtered ~= name or filtered:find("#") then
		return false, "That name isn't allowed - try another"
	end
	return true, name
end

function Handlers.Create(player, F, data)
	local prof = Profiles[player]
	if prof.Created or type(data) ~= "table" or not F or player:GetAttribute("Creating") then
		return
	end
	player:SetAttribute("Creating", true)
	local ok, result = validateName(player, data.Name)
	player:SetAttribute("Creating", nil)
	if not player.Parent or prof.Created then
		return
	end
	if not ok then
		Net:FireClient(player, "CreateFailed", result)
		return
	end
	cleanLook(data, prof.Look)
	prof.Name = result
	prof.Created = true
	F = PF[player] or F
	F.model:SetAttribute("Name", prof.Name)
	setLookAttrs(F.model, prof.Look, prof.Race)
	grantRaceAbilities(player)
	Fighters[F] = true
	sendData(player)
end

-- Stylist NPC: change appearance any time (race is still a spin)
function Handlers.Restyle(player, F, data)
	local prof = Profiles[player]
	if not prof.Created or type(data) ~= "table" or not F then
		return
	end
	cleanLook(data, prof.Look)
	setLookAttrs(F.model, prof.Look, prof.Race)
	notify(player, "New look saved!", Config.Theme.Good)
	sendData(player)
end

function Handlers.IntroDone(player)
	Profiles[player].SeenIntro = true
end

function Handlers.Respec(player, F)
	local prof = Profiles[player]
	local cost = Config.RespecCost(prof.Level)
	local refund = 0
	for _, k in ipairs(STAT_KEYS) do
		refund += (prof.Invested[k] or 0) * ((k == "POT") and 2 or 1)
	end
	if refund == 0 then
		notify(player, "Nothing to reset - you haven't spent any stat points", Config.Theme.SubText)
		return
	end
	if prof.Gold < cost then
		notify(player, "Respec costs " .. cost .. " Gold", Color3.fromRGB(255, 120, 120))
		return
	end
	prof.Gold -= cost
	prof.Invested = zeroStats()
	prof.StatPoints += refund
	syncStats(prof)
	if F then
		refreshPlayerStats(F)
	end
	notify(player, "Stats reset: " .. refund .. " points refunded" .. (cost > 0 and (" (-" .. cost .. " Gold)") or ""), Config.Theme.Good)
	sendData(player)
end

function Handlers.SpinRace(player, F)
	local prof = Profiles[player]
	if prof.RaceSpins <= 0 then
		notify(player, "No race spins left. Earn more from quests!", Color3.fromRGB(255, 120, 120))
		return
	end
	prof.RaceSpins -= 1
	local result = rollRace(prof)
	prof.Race = result
	if F then
		F.transform = nil
		F.model:SetAttribute("Transform", "")
		setLookAttrs(F.model, prof.Look, prof.Race)
		refreshPlayerStats(F)
	end
	grantRaceAbilities(player)
	Net:FireClient(player, "RaceResult", result)
	sendData(player)
end

function Handlers.RerollStats(player, F)
	local prof = Profiles[player]
	if prof.StatRerolls <= 0 or prof.Level >= 5 then
		return
	end
	prof.StatRerolls -= 1
	prof.Base = rollStats() -- invested and trained points are kept
	syncStats(prof)
	if F then
		refreshPlayerStats(F)
	end
	sendData(player)
end

function Handlers.Alloc(player, F, stat, n)
	local prof = Profiles[player]
	n = math.floor(tonumber(n) or 0)
	if type(stat) ~= "string" or not Config.StatInfo[stat] or n < 1 or n > 100 then
		return
	end
	local cost = (stat == "POT") and 2 or 1
	n = math.min(n, math.floor(prof.StatPoints / cost))
	if n < 1 then
		return
	end
	prof.StatPoints -= n * cost
	prof.Invested[stat] += n
	syncStats(prof)
	if F then
		refreshPlayerStats(F)
	end
	sendData(player)
end

function Handlers.Equip(player, F, slot, id)
	local prof = Profiles[player]
	if id ~= "" and (type(id) ~= "string" or not prof.Abilities[id]) then
		return
	end
	local ab = Config.Abilities[id]
	if slot == "U" then
		if ab and ab.Ultimate then
			prof.Ultimate = id
		end
	elseif type(slot) == "number" and slot >= 1 and slot <= 4 then
		slot = math.floor(slot)
		if ab and ab.Ultimate then
			return
		end
		for i = 1, 4 do
			if prof.Equipped[i] == id then
				prof.Equipped[i] = ""
			end
		end
		prof.Equipped[slot] = id
	end
	sendData(player)
end

function Handlers.Quest(player, F, action, qid)
	local prof = Profiles[player]
	local q = Config.Quests[qid]
	if not q or not NpcInfo[q.Npc] or NpcInfo[q.Npc].World ~= prof.World then
		return
	end
	if action == "accept" and questAvailable(prof, qid) then
		prof.Quests[qid] = 0
		if q.Type == "Level" and prof.Level >= q.Count then
			prof.Quests[qid] = q.Count
		end
		notify(player, "Quest accepted: " .. q.Name, Color3.fromRGB(120, 200, 255))
	elseif action == "claim" and prof.Quests[qid] and prof.Quests[qid] >= q.Count then
		prof.Quests[qid] = nil
		prof.Done[qid] = true
		prof.Gold += q.Gold or 0
		if q.RaceSpins then
			prof.RaceSpins += q.RaceSpins
		end
		if q.Ability then
			grantAbility(player, q.Ability, "Quest reward")
		end
		addXP(player, q.XP or 0)
		Net:FireClient(player, "Reward", { XP = q.XP, Gold = q.Gold, Name = q.Name, Spins = q.RaceSpins, Quest = true })
	end
	sendData(player)
end

function Handlers.Travel(player, F, worldId)
	-- From the world-select menu or a portal. teleportTo checks the world exists, is open and the level gate.
	-- Not while knocked out, and not straight out of a fight (3 s after your last attack or hit).
	if type(worldId) == "string" and F and not F.dead and Profiles[player].Created then
		if now() - math.max(F.lastAttackTime or 0, F.lastHurt or 0) < 3 then
			notify(player, "You can't travel in the middle of a fight!", Color3.fromRGB(255, 120, 120))
			return
		end
		teleportTo(player, worldId)
	end
end

----------------------------------------------------------------
-- SYSTEMS  (ServerScriptService.Systems: one ModuleScript per feature, each gets the shared context)
----------------------------------------------------------------
-- a raid boss left alive in an empty raid is refitted to the newly chosen difficulty
local function rescaleRaidBoss(worldId)
	local hpMult, atkMult, diff = Systems.Raids.Mult(worldId)
	for F in pairs(Fighters) do
		if not F.isPlayer and F.world == worldId and F.def.Raid and not F.dead then
			F.maxHp = math.floor(F.def.HP * hpMult)
			F.hp = F.maxHp
			F.atk = math.floor(F.def.Atk * atkMult)
			F.difficulty = diff
			F.contrib = {}
			F.model:SetAttribute("HP", F.hp)
			F.model:SetAttribute("MaxHP", F.maxHp)
		end
	end
end

local FnHandlers = {} -- RemoteFunction requests a system can answer: FnHandlers[what](player, arg)
do
	local ctx = {
		Config = Config, Content = Content, Net = Net, Profiles = Profiles, PF = PF, Handlers = Handlers, FnHandlers = FnHandlers,
		Systems = Systems, notify = notify, sendData = sendData, syncStats = syncStats, giveItem = giveItem, grantAbility = grantAbility,
		refreshPlayerStats = refreshPlayerStats, teleportTo = teleportTo, today = today, WorldById = WorldById,
		effectiveStats = effectiveStats, savePlayer = saveProfile, pvpRating = pvpRating, addXP = addXP, rescaleRaidBoss = rescaleRaidBoss,
	}
	local folder = script.Parent:WaitForChild("Systems", 10)
	for _, name in ipairs({ "Inventory", "Meta", "Party", "Social", "Arena", "Raids", "Shop" }) do
		local m = folder and folder:FindFirstChild(name)
		if m then
			local sys = require(m)
			Systems[name] = sys
			sys.Init(ctx)
		else
			warn("[AMRPG] missing server system: " .. name)
		end
	end
end

local lastMsg = {}
Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = Handlers[msg]
	if type(msg) ~= "string" or not h or not Profiles[player] then
		return
	end
	-- simple flood guard: max 40 messages per second per player
	local rec = lastMsg[player]
	local t = now()
	if not rec or t - rec.T > 1 then
		rec = { T = t, N = 0 }
		lastMsg[player] = rec
	end
	rec.N += 1
	if rec.N > 40 then
		return
	end
	local F = PF[player]
	local ok, err = pcall(h, player, F, ...)
	if not ok then
		warn("[AMRPG] handler " .. msg .. " failed: " .. tostring(err))
	end
end)
Players.PlayerRemoving:Connect(function(p)
	lastMsg[p] = nil
end)

Fn.OnServerInvoke = function(player, what, arg)
	if what == "CheckName" then
		local ok, res = validateName(player, arg)
		return { Ok = ok, Name = ok and res or nil, Reason = (not ok) and res or nil }
	end
	if what == "Data" then
		local waited = 0
		while not Profiles[player] and waited < 15 do
			waited += task.wait(0.2)
		end
		return Profiles[player] and snapshot(player)
	end
	local h = type(what) == "string" and FnHandlers[what]
	if h and Profiles[player] then
		local ok, res = pcall(h, player, arg)
		if ok then
			return res
		end
		warn("[AMRPG] request " .. what .. " failed: " .. tostring(res))
	end
	return nil
end

----------------------------------------------------------------
-- STUDIO DEBUG HOOK (server-only BindableFunction, never exists in live games; clients can't reach it)
-- From the Studio command bar:  game.ServerStorage.AMRPG_Debug:Invoke("GiveXP", game.Players.YourName, 5000)
----------------------------------------------------------------
if RunService:IsStudio() then
	local dbg = Instance.new("BindableFunction")
	dbg.Name = "AMRPG_Debug"
	dbg.Parent = game:GetService("ServerStorage")
	dbg.OnInvoke = function(cmd, player, a, b)
		local prof = player and Profiles[player]
		if not prof then
			return nil
		end
		if cmd == "Profile" then
			return prof
		elseif cmd == "GiveXP" then
			addXP(player, tonumber(a) or 0)
		elseif cmd == "GiveGold" then
			prof.Gold += tonumber(a) or 0
		elseif cmd == "GivePoints" then
			prof.StatPoints += tonumber(a) or 0
		elseif cmd == "SetRace" and Config.Races[a] then
			prof.Race = a
			grantRaceAbilities(player)
		elseif cmd == "ResetTrainingDay" then
			prof.TrainDay = 0
		elseif cmd == "GiveItem" then
			giveItem(prof, a, tonumber(b) or 1)
			syncStats(prof)
		elseif cmd == "SetDailyDay" then
			prof.Daily.Day = tonumber(a) or 0
		elseif cmd == "MasteryHit" and PF[player] then
			grantMastery(PF[player], a)
		elseif cmd == "LeaveFight" and PF[player] then
			PF[player].lastAttackTime, PF[player].lastHurt = 0, 0
		end
		local F = PF[player]
		if F then
			refreshPlayerStats(F)
		end
		sendData(player)
		return true
	end
end

----------------------------------------------------------------
-- 10. MAIN LOOPS
----------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for F in pairs(Fighters) do
		if not F.isPlayer and not F.dead then
			local ok, err = pcall(stepEnemy, F, dt)
			if not ok then
				warn("[AMRPG] enemy step: " .. tostring(err))
				F.dead = true
				Fighters[F] = nil
			end
		end
	end
	stepProjectiles(dt)
end)

-- 10 Hz: energy, transformation drain, regen, burns, world tracking, spawns
task.spawn(function()
	local acc = 0
	while true do
		local dt = task.wait(0.1)
		local t = now()
		stepSpawners()
		for F in pairs(Fighters) do
			if F.burnUntil and t < F.burnUntil and not F.dead and (F.nextBurn or 0) <= t then
				F.nextBurn = t + 1
				local by = F.burnBy
				if by and not by.dead then
					F.hp -= F.burnDmg
					if F.model then
						F.model:SetAttribute("HP", math.max(0, F.hp))
					end
					fx("Hit", { Pos = posOf(F), Dmg = F.burnDmg, Color = Color3.fromRGB(255, 120, 40), Small = true })
					if F.hp <= 0 then
						onKO(F, by)
					end
				end
			end
		end
		for player, F in pairs(PF) do
			local prof = Profiles[player]
			if prof and not F.dead and F.root and F.root.Parent then
				local regen = Config.EnergyRegen * (prof.Race == "Spiritborn" and 1.6 or 1) * (1 + (F.bonus and F.bonus.KiRegen or 0))
				if F.charging then
					regen = Config.ChargeRegen
				end
				F.energy = math.min(F.maxEnergy, F.energy + regen * dt)
				if F.transform then
					local tr = Config.Transformations[prof.Race][F.transform]
					F.energy -= (tr.Drain + regen) * dt
					if F.energy <= 0 then
						F.energy = 0
						F.transform = nil
						F.model:SetAttribute("Transform", "")
						F.model:SetAttribute("AuraColor", nil)
						F.model:SetAttribute("HairOverride", nil)
						refreshPlayerStats(F)
						notify(player, "Out of energy - transformation ended", Color3.fromRGB(255, 200, 120))
						sendData(player)
					end
				end
				if t - (F.lastHurt or 0) > 6 and F.hp < F.maxHp then
					F.hp = math.min(F.maxHp, F.hp + F.maxHp * 0.03 * dt)
				end
				-- fell out of the world or wandered into another strip
				local p = F.root.Position
				if p.Y < -40 or worldAt(p.X) ~= F.world then
					local sp = spawnPoint(F.world)
					F.root.CFrame = CFrame.new(sp)
				end
				F.model:SetAttribute("HP", math.floor(F.hp))
				F.model:SetAttribute("EN", math.floor(F.energy))
				F.model:SetAttribute("MaxEN", F.maxEnergy)
				F.model:SetAttribute("Facing", F.facing)
			end
		end
		acc += dt
		if acc >= Config.AutosaveSeconds then
			acc = 0
			for _, p in ipairs(Players:GetPlayers()) do
				task.spawn(saveProfile, p)
			end
		end
	end
end)

print("[AMRPG] Anime Multiverse RPG server v" .. Config.Version .. " ready. Worlds: " .. #Config.Worlds .. ", abilities: " .. (function()
	local n = 0
	for _ in pairs(Config.Abilities) do
		n += 1
	end
	return n
end)())
