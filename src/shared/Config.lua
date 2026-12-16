--[[
	ANIME MULTIVERSE RPG  -  CONFIG
	Script type : ModuleScript
	Name        : Config          (must be exactly "Config")
	Location    : ReplicatedStorage

	Every number that shapes the game lives here: races, stats, abilities, transformations,
	worlds, enemies, bosses and quests. Add content by adding entries - the server and client
	read everything from this file, so a new world or ability needs no code changes.
]]

local Config = {}

Config.GameName = "Rift Ascension" -- working title: change it here and the title screen + UI follow
Config.Tagline = "Forge your fighter. Ascend the multiverse."
Config.Version = "0.3.0"
Config.DataStoreName = "AMRPG_Profiles_v1"
Config.AutosaveSeconds = 120

----------------------------------------------------------------
-- 2D PLANE + CAMERA
-- The whole game is played on the Z = 0 plane: X is left/right, Y is up.
-- The camera sits on +Z looking at -Z with a narrow field of view, so the 3D scene reads as a flat 2D game.
----------------------------------------------------------------
Config.Camera = { Distance = 78, Height = 5, FieldOfView = 26, LookAhead = 5, Smooth = 12 }
Config.PixelSize = 0.25 -- studs per sprite pixel (sprite grid is 20 x 24 -> 5 x 6 studs)

----------------------------------------------------------------
-- CONTROLS (PC). Mobile gets on-screen buttons, console uses the gamepad map in the client.
----------------------------------------------------------------
Config.Keys = {
	Left = Enum.KeyCode.A, Right = Enum.KeyCode.D, Jump = Enum.KeyCode.Space,
	Light = Enum.KeyCode.Z, Heavy = Enum.KeyCode.X, Block = Enum.KeyCode.C, Dash = Enum.KeyCode.LeftShift,
	Ability1 = Enum.KeyCode.One, Ability2 = Enum.KeyCode.Two, Ability3 = Enum.KeyCode.Three, Ability4 = Enum.KeyCode.Four,
	Ultimate = Enum.KeyCode.R, Charge = Enum.KeyCode.V, Transform = Enum.KeyCode.F, Menu = Enum.KeyCode.M,
}

----------------------------------------------------------------
-- RARITY
----------------------------------------------------------------
Config.Rarities = {
	Common = { Order = 1, Color = Color3.fromRGB(190, 190, 190) },
	Uncommon = { Order = 2, Color = Color3.fromRGB(90, 220, 110) },
	Rare = { Order = 3, Color = Color3.fromRGB(70, 150, 255) },
	Epic = { Order = 4, Color = Color3.fromRGB(180, 90, 255) },
	Legendary = { Order = 5, Color = Color3.fromRGB(255, 190, 40) },
	Mythical = { Order = 6, Color = Color3.fromRGB(255, 60, 90) },
}

----------------------------------------------------------------
-- STATS
--  STR  physical damage          SPD  move speed, dash length, attack speed
--  DEF  max HP + damage taken    ENG  max energy + energy-attack damage
--  POT  XP gain, bonus stat points, hidden-potential awakenings (costs 2 points to raise)
----------------------------------------------------------------
Config.StatOrder = { "STR", "SPD", "DEF", "ENG", "POT" }
Config.StatInfo = {
	STR = { Name = "Strength", Desc = "Punches, kicks and physical abilities hit harder." },
	SPD = { Name = "Speed", Desc = "Run faster, dash further, attack quicker." },
	DEF = { Name = "Defence", Desc = "More HP and less damage taken. Blocks hold up better." },
	ENG = { Name = "Energy", Desc = "Bigger energy bar and stronger energy attacks." },
	POT = { Name = "Potential", Desc = "More XP, bonus stat points and hidden awakenings. Costs 2 points." },
}
Config.StartingStatPool = 20 -- random split across STR/SPD/DEF/ENG at creation (each gets at least 2)
Config.StartingPotential = { Min = 1, Max = 10 }
Config.StatPointsPerLevel = 3
Config.PotentialBonusEvery = 10 -- +1 extra point per level for every 10 POT
Config.MaxLevel = 100
Config.StatRerolls = 2 -- free starting-stat rerolls (only before level 5)

-- Tuned with tools/balance.py: level 5 ~15 min, level 12 (Mistwood) ~2 h, level 22 (raid) ~6 h of normal play.
Config.XPCurve = { A = 265, Power = 1.8, Base = 100 }
function Config.XPToNext(level)
	local c = Config.XPCurve
	return math.floor(c.A * level ^ c.Power + c.Base)
end

-- Derived numbers. Race multipliers and transformation multipliers are applied to stats before these.
function Config.MaxHP(stats, level)
	return math.floor(100 + stats.DEF * 12 + level * 10)
end
function Config.MaxEnergy(stats)
	return math.floor(100 + stats.ENG * 5)
end
function Config.WalkSpeed(stats)
	return math.min(38, 18 + stats.SPD * 0.35)
end
function Config.AttackSpeed(stats)
	return 1 + math.min(0.6, stats.SPD * 0.01)
end
function Config.PowerLevel(stats, level)
	local s = 0
	for _, k in ipairs(Config.StatOrder) do
		s += stats[k] or 0
	end
	return math.floor((s * 10 + level * 25) * (1 + (stats.POT or 0) * 0.01))
end

-- Stats after race multipliers, race passives and a transformation stage. Shared so the client's
-- stat preview always matches the server.
function Config.EffectiveStats(stats, raceId, level, transformStage)
	local race = Config.Races[raceId]
	local e = {}
	for _, k in ipairs(Config.StatOrder) do
		e[k] = stats[k] or 0
	end
	if raceId == "AncientBloodline" then
		local b = math.floor(level / 10)
		for _, k in ipairs(Config.StatOrder) do
			e[k] += b
		end
	end
	if raceId == "Celestial" then
		e.POT += 10
	end
	for k, m in pairs(race.Mult) do
		e[k] = e[k] * m
	end
	local t = transformStage and transformStage > 0 and (Config.Transformations[raceId] or {})[transformStage]
	if t then
		for _, k in ipairs({ "STR", "SPD", "DEF", "ENG" }) do
			e[k] = e[k] * t.Mult
		end
	end
	for k, v in pairs(e) do
		e[k] = math.floor(v * 10 + 0.5) / 10
	end
	return e
end

-- Damage: power * attack * 100 / (100 + 3 * defence)
Config.DefenceFactor = 3
Config.CritChance = 0.06
Config.CritMult = 1.6
Config.EnergyRegen = 4 -- per second
Config.ChargeRegen = 32 -- per second while holding Charge
Config.EnergyOnHit = 3 -- melee hits refill energy: aggression is rewarded
Config.BlockReduction = 0.75
Config.PerfectBlockWindow = 0.2 -- block within this many seconds of a hit = parry (no damage, attacker stunned)
Config.DashIFrames = 0.22
Config.DashCooldown = 0.55
Config.DashCost = 6
Config.KOTime = 4

----------------------------------------------------------------
-- MELEE (basic attacks)
-- Light chain: hits 1-3 are jabs/kicks, hit 4 is a finisher that blasts the target away.
-- Heavy after 2+ lights = LAUNCHER (pops target into the air for aerial combos). Heavy alone = guard break.
----------------------------------------------------------------
Config.Melee = {
	Light = { Power = 0.9, Range = 5.5, Height = 5, Cooldown = 0.26, Stun = 0.38, Knock = Vector3.new(10, 4, 0), ChainWindow = 0.75 },
	Finisher = { Power = 1.6, Knock = Vector3.new(60, 22, 0), Stun = 0.7 },
	Heavy = { Power = 1.7, Range = 6.5, Height = 6, Cooldown = 0.7, Windup = 0.12, Stun = 0.6, Knock = Vector3.new(38, 14, 0), GuardBreak = true },
	Launcher = { Power = 1.3, Knock = Vector3.new(4, 62, 0), Stun = 1.0 },
	Air = { Power = 1.0, Knock = Vector3.new(6, 18, 0), Stun = 0.45 }, -- light in the air keeps juggled targets up
	DashStrike = { Power = 1.4, Knock = Vector3.new(30, 10, 0), Stun = 0.55 }, -- light within 0.35s of a dash
}

-- Style rank: the longer your combo, the more XP/gold bonus on kills (skill > stats).
Config.StyleRanks = {
	{ Hits = 0, Rank = "D", Bonus = 0, Color = Color3.fromRGB(170, 170, 170) },
	{ Hits = 5, Rank = "C", Bonus = 0.1, Color = Color3.fromRGB(90, 220, 110) },
	{ Hits = 10, Rank = "B", Bonus = 0.2, Color = Color3.fromRGB(70, 150, 255) },
	{ Hits = 18, Rank = "A", Bonus = 0.35, Color = Color3.fromRGB(255, 170, 40) },
	{ Hits = 28, Rank = "S", Bonus = 0.5, Color = Color3.fromRGB(255, 60, 90) },
	{ Hits = 45, Rank = "SSS", Bonus = 0.8, Color = Color3.fromRGB(255, 120, 255) },
}
Config.ComboTimeout = 2.2

----------------------------------------------------------------
-- PALETTES for the character creator (indices are saved, not colours)
----------------------------------------------------------------
Config.Palettes = {
	Skin = {
		Color3.fromRGB(255, 224, 189), Color3.fromRGB(241, 194, 150), Color3.fromRGB(224, 172, 120),
		Color3.fromRGB(198, 134, 86), Color3.fromRGB(141, 85, 52), Color3.fromRGB(94, 56, 36),
		Color3.fromRGB(170, 210, 255), Color3.fromRGB(150, 220, 150), Color3.fromRGB(246, 201, 164), -- 9: Fighter 01
	},
	Hair = {
		Color3.fromRGB(30, 30, 38), Color3.fromRGB(110, 70, 40), Color3.fromRGB(255, 210, 70),
		Color3.fromRGB(230, 60, 60), Color3.fromRGB(70, 140, 255), Color3.fromRGB(250, 250, 255),
		Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 230, 120), Color3.fromRGB(170, 90, 255),
		Color3.fromRGB(255, 140, 40), Color3.fromRGB(214, 212, 232), -- 11: Fighter 01's silver
	},
	Eye = {
		Color3.fromRGB(30, 30, 40), Color3.fromRGB(60, 120, 255), Color3.fromRGB(60, 200, 90),
		Color3.fromRGB(220, 40, 40), Color3.fromRGB(255, 200, 40), Color3.fromRGB(170, 80, 255),
		Color3.fromRGB(155, 106, 214), -- 7: Fighter 01's violet
	},
	Outfit = {
		Color3.fromRGB(255, 130, 30), Color3.fromRGB(40, 70, 170), Color3.fromRGB(200, 30, 40),
		Color3.fromRGB(40, 40, 48), Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 150, 80),
		Color3.fromRGB(120, 50, 170), Color3.fromRGB(240, 200, 60), Color3.fromRGB(80, 200, 220),
		Color3.fromRGB(230, 110, 170), Color3.fromRGB(120, 75, 45),
		Color3.fromRGB(35, 128, 136), Color3.fromRGB(58, 60, 72), Color3.fromRGB(210, 52, 64), -- 12-14: Fighter 01's teal gi, charcoal, red
	},
	Aura = {
		Color3.fromRGB(255, 240, 120), Color3.fromRGB(110, 190, 255), Color3.fromRGB(255, 90, 60),
		Color3.fromRGB(190, 110, 255), Color3.fromRGB(120, 255, 160), Color3.fromRGB(255, 255, 255),
	},
}
-- Hi-res layered character art (tools/character_art.py -> assets/characters/atlas_1.png).
-- Upload the atlas image to Roblox and paste its id here. While any id is 0 the game
-- draws the smaller code sprites instead.
Config.CharacterArt = { Atlases = { 0 } }
-- Animated fighter sprite sheets (assets/characters/sheet_1.png .. sheet_4.png): import them into Roblox
-- (Asset Manager > Bulk Import) and paste each number in order. 0 = that sheet's characters use the older sprites.
-- sheet 1: the player + training dummy; sheets 2-4: the enemies (see src/shared/FighterSheet.lua).
-- Layers: the player's recolourable layers (assets/characters/layers_1.png .. layers_8.png), same steps, in order.
-- Until every layer id is set the player is drawn as Fighter 01 (grey hair) without customisation.
Config.FighterArt = {
	Sheets = { 127048707397454, 118691087182243, 121443619260366, 118975088127967, 0 }, -- 5: town NPCs
	Layers = { 0, 0, 0, 0, 0, 0, 0, 0 },
}
-- the hairstyles the player can pick (each has a drawn layer in tools/fighters.py); NPC looks may name older styles
-- Menu art (tools/menu_art.py -> assets/ui/menu_scene.png). Import it and paste the id; 0 = a plain animated
-- backdrop until then. Positions are fractions of the scene (x, y); the game animates lanterns, mist and petals there.
Config.UIArt = {
	MenuScene = 0,
	SceneRect = { 0, 0, 1024, 576 }, -- the painted scene on the image
	MistRect = { 0, 576, 1024, 128 }, -- the drifting mist band
	Ground = 0.8194, -- where the character stands
	Lanterns = { { 0.918, 0.7361, 10 }, { 0.2695, 0.1458, 7 }, { 0.3281, 0.1667, 7 }, { 0.3867, 0.1771, 7 }, { 0.4453, 0.1771, 7 }, { 0.5039, 0.1632, 7 }, { 0.5625, 0.1389, 7 } },
	TowerLights = { { 0.0879, 0.5069 }, { 0.1562, 0.4861 }, { 0.2812, 0.6007 } },
	Petals = { 0.72, 1.0 }, -- x range the cherry petals fall from
}

-- Painted parallax backdrops (tools/backdrops.py -> assets/backdrops/<theme>.png). Import each image and paste its id.
-- A world uses Backdrop = "<theme>"; while the id is 0 that world keeps the older block scenery.
Config.Backdrops = { Dusk = 0, Night = 0, Wall = 0 }
-- where each band of a backdrop image sits: Rect = { x, y, w, h } on the 1024 x 1024 image; Z = depth behind the lane,
-- Y = bottom edge, H = height in studs (the width per tile follows the image aspect)
Config.BackdropBands = {
	{ Name = "Far", Rect = { 0, 0, 1024, 512 }, Z = -300, Y = -40, H = 180 },
	{ Name = "Mid", Rect = { 0, 512, 1024, 256 }, Z = -140, Y = -14, H = 60 },
	{ Name = "Near", Rect = { 0, 768, 1024, 128 }, Z = -55, Y = -3, H = 18 },
	{ Name = "Ground", Rect = { 0, 896, 1024, 128 }, Z = 8.3, Y = -12, H = 12 }, -- the front face of the walkway
}
Config.HairStyles = { "Spiky", "Short", "Wild", "Long", "Ponytail", "Topknot", "Bald" }
Config.Builds = { "Standard", "Slim", "Broad" }
Config.Bodies = { "Male", "Female" }
Config.EyeShapes = { "Round", "Sharp", "Sleepy", "Determined" }
Config.Faces = { "Clean", "Scar", "Freckles", "War Paint", "Blush", "Bandage" }
Config.Clothing = { "Gi", "Jacket", "Robe", "Vest", "Bodysuit" }
Config.Accessories = { "None", "Headband", "Scarf", "Gloves", "ShoulderPads", "Cape", "Mask" }
Config.Weapons = { "None", "Sword", "Staff", "Spear", "Gauntlets" }
Config.DefaultAppearance = {
	-- Fighter 01: silver spiky hair, teal gi, charcoal trousers, red belt and headband, violet eyes
	Hair = 1, HairColor = 11, Skin = 9, Eye = 7, EyeShape = 1, Face = 1, Clothing = 1, Outfit = 12, Outfit2 = 13, Accent = 14,
	Accessory = 2, AccColor = 3, Weapon = 1, Aura = 1, Build = 1, Body = 1,
}
-- Every appearance field: { saved key, label, list or palette it indexes }. The creator, validation and randomiser use this.
Config.AppearanceFields = {
	{ "Hair", "Hairstyle", "HairStyles" }, { "HairColor", "Hair Colour", "Palettes.Hair" },
	{ "EyeShape", "Eye Design", "EyeShapes" }, { "Eye", "Eye Colour", "Palettes.Eye" },
	{ "Skin", "Skin Tone", "Palettes.Skin" }, { "Face", "Face", "Faces" }, { "Body", "Body", "Bodies" }, { "Build", "Build", "Builds" },
	{ "Clothing", "Clothing Style", "Clothing" }, { "Outfit", "Top Colour", "Palettes.Outfit" }, { "Outfit2", "Bottom Colour", "Palettes.Outfit" },
	{ "Accent", "Belt & Boots", "Palettes.Outfit" }, { "Accessory", "Accessory", "Accessories" },
	{ "AccColor", "Accessory Colour", "Palettes.Outfit" }, { "Weapon", "Weapon", "Weapons" }, { "Aura", "Aura", "Palettes.Aura" },
}
-- How the character creator groups those fields (left-hand categories)
Config.CreatorCategories = {
	{ Name = "Name", Icon = "Person" },
	{ Name = "Body", Icon = "Person", Fields = { "Body" } },
	{ Name = "Hairstyle", Icon = "Hair", Fields = { "Hair" } },
	{ Name = "Hair Colour", Icon = "Palette", Fields = { "HairColor" } },
	{ Name = "Skin Tone", Icon = "Palette", Fields = { "Skin" } },
	{ Name = "Eye Colour", Icon = "Eye", Fields = { "Eye" } },
	{ Name = "Outfit", Icon = "Shirt", Fields = { "Outfit", "Outfit2", "Accent" } },
	{ Name = "Aura", Icon = "Flame", Fields = { "Aura" } },
}
function Config.FieldList(path)
	local t = Config
	for part in string.gmatch(path, "[^%.]+") do
		t = t[part]
	end
	return t
end

----------------------------------------------------------------
-- UI THEME (one palette for every screen) + SOUNDS
-- Sound ids are 0 until real audio is picked: put any Roblox audio asset id here and it plays.
----------------------------------------------------------------
Config.Theme = {
	Panel = Color3.fromRGB(22, 18, 42), PanelLight = Color3.fromRGB(35, 30, 64), Border = Color3.fromRGB(120, 255, 230),
	Shadow = Color3.fromRGB(8, 6, 16), Button = Color3.fromRGB(60, 50, 110), ButtonHot = Color3.fromRGB(110, 80, 200),
	Good = Color3.fromRGB(60, 170, 90), Bad = Color3.fromRGB(170, 50, 60), Info = Color3.fromRGB(60, 120, 200),
	Gold = Color3.fromRGB(255, 220, 90), Text = Color3.fromRGB(255, 255, 255), SubText = Color3.fromRGB(195, 195, 215),
	Accent = Color3.fromRGB(255, 230, 120),
}
-- 8-bit audio: the files are in assets/audio (made by tools/chiptune.py). Upload them to Roblox
-- (Creator Hub > Audio), then paste each asset id here. 0 = silent until an id is set.
Config.Sounds = {
	Hit = 0, HeavyHit = 0, Block = 0, Parry = 0, Dash = 0, Jump = 0, Land = 0, KiBlast = 0, Beam = 0, Ultimate = 0,
	Nova = 0, Rush = 0, Teleport = 0, Barrier = 0, Buff = 0, Fire = 0, Ice = 0, Thunder = 0, Shadow = 0,
	LevelUp = 0, Click = 0, Hover = 0, Error = 0, Reward = 0, Coin = 0, Whoosh = 0, RaceRoll = 0, RaceReveal = 0, Transform = 0,
	TrainHit = 0, TrainMiss = 0, Quest = 0, Travel = 0, Boss = 0,
	Music_Title = 0, Music_Nexus = 0, Music_Dragonfist = 0, Music_Mistwood = 0, Music_Colosseum = 0, Music_Rift = 0, Music_Shop = 0,
}
-- the cast sound of an ability: its own Sound, else its element, else its kind
local ELEMENT_SOUND = { Burn = "Fire", Freeze = "Ice", Shock = "Thunder", Shadow = "Shadow" }
local KIND_SOUND = { Projectile = "KiBlast", Volley = "KiBlast", Beam = "Beam", Nova = "Nova", Rush = "Rush", Teleport = "Teleport", Barrier = "Barrier", Counter = "Barrier", Buff = "Buff" }
function Config.AbilitySound(ab)
	return ab.Sound or ELEMENT_SOUND[ab.Element] or KIND_SOUND[ab.Kind] or "KiBlast"
end
Config.SoundVolume = { SFX = 0.6, Music = 0.35 }

----------------------------------------------------------------
-- CURRENCY, DAILY REWARDS, SETTINGS, TUTORIAL
-- Gold and Rift Gems are both earned by playing. Robux purchases (later) are cosmetic / convenience only.
----------------------------------------------------------------
Config.Currency = { Gold = "Gold", Gems = "Rift Gems" }
Config.DailyRewards = { -- 7-day streak, then it loops. Missing a day resets the streak.
	{ Gold = 100 }, { Gold = 150 }, { Gold = 200, Gems = 5 }, { Gold = 250 },
	{ Gold = 300 }, { Gold = 400, Gems = 10 }, { Gold = 500, Gems = 20, RaceSpins = 1 },
}
Config.DefaultSettings = { Music = 0.6, SFX = 0.8, Shake = true, DamageNumbers = true, ControlHints = true, UIScale = 0 }
Config.UIScales = { [0] = "Auto", [1] = "Small", [2] = "Normal", [3] = "Large" }
Config.TutorialReward = { Gold = 150, Gems = 10, RaceSpins = 1 } -- once, for finishing the in-world basics

----------------------------------------------------------------
-- NAMES
----------------------------------------------------------------
Config.NameRules = { Min = 3, Max = 16, Pattern = "^[%w _%-]+$" }

----------------------------------------------------------------
-- TRAINING  (Section 3: improve weak stats directly)
-- Each station is a short minigame in the Nexus training grounds. Score 0-100 -> training points.
-- PointsPerStat training points = +1 permanent stat. Daily sessions after the first FullSessions give less.
----------------------------------------------------------------
Config.Training = {
	PointsPerStat = 20, MaxPointsPerSession = 10, FullSessions = 3, DailyFalloff = { 0.5, 0.5, 0.25 }, MinFalloff = 0.1,
	MinSeconds = 6, MaxSeconds = 120, XPPerScore = 0.6, -- xp = score * XPPerScore * level
	Stations = {
		STR = { Name = "Iron Punching Bag", Game = "Timing", Rounds = 8, X = -58, Desc = "Hit Z when the marker is in the gold zone." },
		SPD = { Name = "Sprint Track", Game = "Reaction", Rounds = 10, X = -70, Desc = "Press the arrow shown as fast as you can." },
		ENG = { Name = "Meditation Stone", Game = "Pulse", Rounds = 6, X = -82, Desc = "Press Q when the ring meets the circle." },
		DEF = { Name = "Endurance Post", Game = "Guard", Rounds = 10, X = -94, Desc = "Press C the moment a strike flashes. Don't flinch at feints." },
	},
}
Config.Belts = {
	{ Name = "White Belt", Points = 0, Color = Color3.fromRGB(240, 240, 240) },
	{ Name = "Yellow Belt", Points = 20, Color = Color3.fromRGB(255, 220, 60) },
	{ Name = "Orange Belt", Points = 60, Color = Color3.fromRGB(255, 150, 40) },
	{ Name = "Green Belt", Points = 120, Color = Color3.fromRGB(80, 200, 90) },
	{ Name = "Blue Belt", Points = 220, Color = Color3.fromRGB(70, 140, 255) },
	{ Name = "Brown Belt", Points = 360, Color = Color3.fromRGB(150, 95, 50) },
	{ Name = "Black Belt", Points = 550, Color = Color3.fromRGB(40, 40, 50) },
	{ Name = "Master", Points = 900, Color = Color3.fromRGB(255, 60, 90) },
}
function Config.BeltFor(points)
	local best = Config.Belts[1]
	for _, b in ipairs(Config.Belts) do
		if points >= b.Points then
			best = b
		end
	end
	return best
end

-- Respec: free while learning, then costs gold.
Config.RespecFreeUntil = 10
function Config.RespecCost(level)
	return level < Config.RespecFreeUntil and 0 or level * 60
end

----------------------------------------------------------------
-- HIDDEN POTENTIAL AWAKENINGS  (effective POT 25 / 50 / 100)
-- Bonus keys: Damage, HP, Speed, KiRegen, XP, Crit, Cost (ability Ki cost multiplier, negative = cheaper)
----------------------------------------------------------------
Config.AwakeningLevels = { 25, 50, 100 }
Config.Awakenings = {
	Human = {
		{ Name = "Unyielding Will", Desc = "+8% max HP, +5% XP", Bonus = { HP = 0.08, XP = 0.05 } },
		{ Name = "Limitless Growth", Desc = "+10% XP, +5% damage", Bonus = { XP = 0.10, Damage = 0.05 } },
		{ Name = "Human Spirit", Desc = "+10% damage, +10% max HP", Bonus = { Damage = 0.10, HP = 0.10 } },
	},
	Astral = {
		{ Name = "Starlit Stride", Desc = "+6% move speed", Bonus = { Speed = 0.06 } },
		{ Name = "Comet Edge", Desc = "+5% crit chance, +5% damage", Bonus = { Crit = 0.05, Damage = 0.05 } },
		{ Name = "Constellation", Desc = "Abilities cost 10% less energy, +8% damage", Bonus = { Cost = -0.10, Damage = 0.08 } },
	},
	Demonborn = {
		{ Name = "Infernal Blood", Desc = "+8% damage", Bonus = { Damage = 0.08 } },
		{ Name = "Horned Fury", Desc = "+5% crit chance, +5% damage", Bonus = { Crit = 0.05, Damage = 0.05 } },
		{ Name = "Hellsovereign", Desc = "+12% damage, +8% max HP", Bonus = { Damage = 0.12, HP = 0.08 } },
	},
	Spiritborn = {
		{ Name = "Quiet Flame", Desc = "+20% energy regen", Bonus = { KiRegen = 0.20 } },
		{ Name = "Ancestor's Ward", Desc = "+12% max HP", Bonus = { HP = 0.12 } },
		{ Name = "Soul Tide", Desc = "Abilities cost 15% less energy, +8% damage", Bonus = { Cost = -0.15, Damage = 0.08 } },
	},
	Celestial = {
		{ Name = "Heaven's Favour", Desc = "+10% XP", Bonus = { XP = 0.10 } },
		{ Name = "Radiant Core", Desc = "+25% energy regen", Bonus = { KiRegen = 0.25 } },
		{ Name = "Divine Mandate", Desc = "+12% damage, +10% XP", Bonus = { Damage = 0.12, XP = 0.10 } },
	},
	AncientBloodline = {
		{ Name = "Ancient Echo", Desc = "+6% to damage and max HP", Bonus = { Damage = 0.06, HP = 0.06 } },
		{ Name = "Origin Pulse", Desc = "+5% crit, +15% energy regen", Bonus = { Crit = 0.05, KiRegen = 0.15 } },
		{ Name = "First Light", Desc = "+12% damage, +12% max HP", Bonus = { Damage = 0.12, HP = 0.12 } },
	},
}

----------------------------------------------------------------
-- RACES  (original concepts - no licensed names)
-- Mult: stat multipliers. Passive: handled in the server (see RacePassives there).
-- Every race is viable: commons get the most flexible passives, rares get flashier transformations.
----------------------------------------------------------------
Config.Races = {
	Human = {
		Name = "Human", Rarity = "Common", Weight = 44, Color = Color3.fromRGB(240, 200, 160), Accent = Color3.fromRGB(120, 200, 255),
		Symbol = "RaceHuman", Mult = { STR = 1, SPD = 1, DEF = 1, ENG = 1 },
		Passive = "Adaptable", PassiveDesc = "+15% XP and +1 bonus stat point every 5 levels.",
		Desc = "Ordinary people with an extraordinary gift: they grow faster than anyone expects.",
		Visual = "No markings - the plainest start and the widest path.",
		Ranks = { "Recruit", "Fighter", "Veteran", "Champion", "Paragon" },
	},
	Astral = {
		Name = "Astral", Rarity = "Uncommon", Weight = 28, Color = Color3.fromRGB(150, 200, 255), Accent = Color3.fromRGB(110, 240, 255),
		Symbol = "RaceAstral", Mult = { STR = 0.95, SPD = 1.15, DEF = 0.95, ENG = 1.1 },
		Passive = "Starlit Step", PassiveDesc = "Abilities cost 20% less energy. Dash invulnerability lasts 50% longer.",
		Desc = "Born where starlight touches the ground. Light on their feet and quick to strike.",
		Visual = "Star specks drift around the head; eyes glow pale blue.",
		Ranks = { "Spark", "Comet", "Meteor", "Nova", "Constellation" },
	},
	Demonborn = {
		Name = "Demonborn", Rarity = "Rare", Weight = 17, Color = Color3.fromRGB(220, 70, 70), Accent = Color3.fromRGB(255, 90, 80),
		Symbol = "RaceDemonborn", Mult = { STR = 1.2, SPD = 0.95, DEF = 0.95, ENG = 1 },
		Passive = "Bloodlust", PassiveDesc = "Heavy attacks steal 12% of the damage dealt as HP.",
		Desc = "Descendants of an exiled infernal clan. Every blow they land makes them stronger.",
		Visual = "Bone-white horns with crimson tips.",
		Ranks = { "Whelp", "Ravager", "Warlord", "Archfiend", "Hellsovereign" },
	},
	Spiritborn = {
		Name = "Spiritborn", Rarity = "Epic", Weight = 8, Color = Color3.fromRGB(150, 255, 210), Accent = Color3.fromRGB(120, 255, 200),
		Symbol = "RaceSpiritborn", Mult = { STR = 0.9, SPD = 1.05, DEF = 1.05, ENG = 1.3 },
		Passive = "Spirit Well", PassiveDesc = "Energy regenerates 60% faster. Immune to burning.",
		Desc = "Souls who returned from the far side of the Rift, carrying an endless well of energy.",
		Visual = "Spirit wisps orbit the shoulders; eyes shine like moonlight.",
		Ranks = { "Wisp", "Shade", "Revenant", "Ancestor", "Eternal" },
	},
	Celestial = {
		Name = "Celestial", Rarity = "Legendary", Weight = 2.5, Color = Color3.fromRGB(255, 240, 190), Accent = Color3.fromRGB(255, 215, 110),
		Symbol = "RaceCelestial", Mult = { STR = 1.1, SPD = 1.1, DEF = 1.1, ENG = 1.2 },
		Passive = "Divine Spark", PassiveDesc = "+10 Potential. Ultimate abilities recharge 25% faster.",
		Desc = "Heirs of a fallen sky-kingdom with enormous hidden potential.",
		Visual = "A golden halo floats behind the head.",
		Ranks = { "Acolyte", "Seraph", "Dominion", "Throne", "Ascendant" },
	},
	AncientBloodline = {
		Name = "Ancient Bloodline", Rarity = "Mythical", Weight = 0.5, Color = Color3.fromRGB(255, 60, 90), Accent = Color3.fromRGB(255, 70, 110),
		Symbol = "RaceAncient", Mult = { STR = 1.2, SPD = 1.15, DEF = 1.15, ENG = 1.2 },
		Passive = "Origin Blood", PassiveDesc = "All stats +1 every 10 levels. Survive one lethal hit per life.",
		Desc = "The first bloodline of the multiverse - thought extinct until you woke up.",
		Visual = "Crimson tribal marks under the eyes; eyes burn red.",
		Ranks = { "Dormant", "Stirring", "Awakened", "Primeval", "Origin" },
	},
}
Config.RaceOrder = { "Human", "Astral", "Demonborn", "Spiritborn", "Celestial", "AncientBloodline" }
-- old saves (pre-reshape) map onto the new races
Config.LegacyRaces = { Beastkin = "Astral", Oni = "Demonborn", Vanari = "Astral", Construct = "Spiritborn", Wraith = "Spiritborn", Primordial = "AncientBloodline" }
-- Race rank = progression path, reached by level. Each race names the five ranks in Races[id].Ranks.
Config.RaceRankLevels = { 1, 10, 25, 50, 80 }
function Config.RaceRank(level)
	local r = 1
	for i, l in ipairs(Config.RaceRankLevels) do
		if level >= l then
			r = i
		end
	end
	return r
end
Config.StartingRaceSpins = 3
Config.RacePity = 40 -- every 40 spins without Epic+ guarantees Epic or better

----------------------------------------------------------------
-- TRANSFORMATIONS  (F toggles; drains energy per second; reverts at 0 energy)
----------------------------------------------------------------
Config.Transformations = {
	Human = {
		{ Name = "Limit Break", Level = 15, Mult = 1.25, Drain = 4, Aura = Color3.fromRGB(255, 255, 255) },
		{ Name = "Limit Break II", Level = 40, Mult = 1.55, Drain = 7, Aura = Color3.fromRGB(200, 230, 255), Hair = Color3.fromRGB(230, 240, 255) },
	},
	Astral = {
		{ Name = "Starfall", Level = 14, Mult = 1.3, Drain = 5, Aura = Color3.fromRGB(120, 220, 255), Hair = Color3.fromRGB(170, 230, 255) },
		{ Name = "Supernova", Level = 40, Mult = 1.6, Drain = 8, Aura = Color3.fromRGB(200, 250, 255), Hair = Color3.fromRGB(235, 250, 255) },
	},
	Demonborn = {
		{ Name = "Demon Awakening", Level = 14, Mult = 1.35, Drain = 6, Aura = Color3.fromRGB(200, 20, 40), Hair = Color3.fromRGB(60, 0, 0) },
		{ Name = "Hellfire Sovereign", Level = 45, Mult = 1.7, Drain = 9, Aura = Color3.fromRGB(255, 80, 30), Hair = Color3.fromRGB(255, 70, 40) },
	},
	Spiritborn = {
		{ Name = "Spirit Form", Level = 13, Mult = 1.35, Drain = 5, Aura = Color3.fromRGB(150, 255, 220), Hair = Color3.fromRGB(220, 255, 245) },
		{ Name = "Eternal Requiem", Level = 42, Mult = 1.7, Drain = 8, Aura = Color3.fromRGB(200, 255, 240), Hair = Color3.fromRGB(240, 255, 250) },
	},
	Celestial = {
		{ Name = "Celestial Awakening", Level = 12, Mult = 1.45, Drain = 6, Aura = Color3.fromRGB(255, 250, 200), Hair = Color3.fromRGB(255, 255, 255) },
		{ Name = "Heaven's Throne", Level = 40, Mult = 1.8, Drain = 9, Aura = Color3.fromRGB(255, 230, 120), Hair = Color3.fromRGB(255, 240, 170) },
	},
	AncientBloodline = {
		{ Name = "Origin Form", Level = 10, Mult = 1.5, Drain = 6, Aura = Color3.fromRGB(255, 40, 80), Hair = Color3.fromRGB(255, 70, 100) },
		{ Name = "Primeval Wrath", Level = 35, Mult = 1.9, Drain = 10, Aura = Color3.fromRGB(255, 20, 60), Hair = Color3.fromRGB(255, 30, 70) },
	},
}

----------------------------------------------------------------
-- ABILITIES
-- Kind: Projectile | Beam | Rush | Nova | Teleport | Barrier | Counter | Buff | Volley
-- Scale: which stat powers it (STR or ENG). Element adds an effect (Burn, Freeze, Shock, Shadow).
-- Source shows the player how to get it. Mastery: every hit = +1 mastery XP; levels add power and cut cost.
----------------------------------------------------------------
Config.Abilities = {
	KiBlast = { Category = "Energy", Name = "Ki Blast", Kind = "Projectile", Scale = "ENG", Power = 1.0, Cost = 8, Cooldown = 0.55, Speed = 70, Range = 70, Size = 1.4, Knock = Vector3.new(14, 4, 0), Color = Color3.fromRGB(255, 240, 120), Source = "Starter", Desc = "Quick energy shot." },
	RushStrike = { Category = "Physical", Name = "Rush Strike", Kind = "Rush", Scale = "STR", Power = 1.9, Cost = 18, Cooldown = 4, Distance = 18, Knock = Vector3.new(40, 16, 0), Color = Color3.fromRGB(255, 255, 255), Source = "Starter", Desc = "Blitz forward and smash the first enemy you reach." },
	PowerWave = { Category = "Energy", Name = "Power Wave", Kind = "Beam", Scale = "ENG", Power = 0.75, Ticks = 6, Cost = 32, Cooldown = 7, Length = 45, Width = 3.5, Windup = 0.35, Knock = Vector3.new(16, 2, 0), Color = Color3.fromRGB(110, 190, 255), Source = "Level 5", Desc = "Charge and fire a piercing energy beam." },
	Shockwave = { Category = "Energy", Name = "Shockwave", Kind = "Nova", Scale = "ENG", Power = 1.6, Cost = 24, Cooldown = 7, Radius = 11, Knock = Vector3.new(30, 40, 0), Color = Color3.fromRGB(255, 255, 255), Source = "Level 8", Desc = "Burst of force that launches everything around you." },
	Afterimage = { Category = "Movement", Name = "Afterimage", Kind = "Teleport", Scale = "STR", Power = 0.8, Cost = 14, Cooldown = 5, Range = 30, Color = Color3.fromRGB(200, 220, 255), Source = "Quest: The Valley Master", Desc = "Vanish and reappear behind the nearest enemy." },
	KiBarrier = { Category = "Defensive", Name = "Ki Barrier", Kind = "Barrier", Scale = "ENG", Power = 0, Cost = 22, Cooldown = 12, Duration = 2.2, Color = Color3.fromRGB(120, 255, 200), Source = "Level 12", Desc = "Shield that blocks all damage and reflects projectiles." },
	CounterStance = { Category = "Defensive", Name = "Counter Stance", Kind = "Counter", Scale = "STR", Power = 2.6, Cost = 12, Cooldown = 6, Duration = 0.8, Knock = Vector3.new(45, 25, 0), Color = Color3.fromRGB(255, 220, 120), Source = "Quest: Iron Discipline", Desc = "If hit during the stance, auto-counter for huge damage." },
	FlameFist = { Category = "Elemental", Name = "Flame Fist", Kind = "Rush", Scale = "STR", Power = 2.2, Cost = 20, Cooldown = 5, Distance = 12, Element = "Burn", Knock = Vector3.new(30, 12, 0), Color = Color3.fromRGB(255, 110, 40), Source = "Drop: Bandit King", Desc = "Blazing dash punch that sets the target on fire." },
	FrostLance = { Category = "Elemental", Name = "Frost Lance", Kind = "Projectile", Scale = "ENG", Power = 1.7, Cost = 18, Cooldown = 3.5, Speed = 85, Range = 80, Size = 1.2, Element = "Freeze", Knock = Vector3.new(6, 2, 0), Color = Color3.fromRGB(150, 230, 255), Source = "Drop: Mist Shogun", Desc = "Piercing ice spear that freezes on hit." },
	ThunderDrop = { Category = "Elemental", Name = "Thunder Drop", Kind = "Nova", Scale = "ENG", Power = 2.4, Cost = 30, Cooldown = 9, Radius = 8, Element = "Shock", Knock = Vector3.new(10, 30, 0), Color = Color3.fromRGB(255, 255, 90), Source = "Quest: Storm Over the Mist", Desc = "Call lightning down around you. Shocked targets take extra hits." },
	ShadowStep = { Category = "Movement", Name = "Shadow Step", Kind = "Rush", Scale = "STR", Power = 1.4, Cost = 14, Cooldown = 3, Distance = 22, Element = "Shadow", Pierce = true, Knock = Vector3.new(8, 20, 0), Color = Color3.fromRGB(140, 60, 200), Source = "Demonborn / Spiritborn race", Race = { Demonborn = true, Spiritborn = true }, Desc = "Phase through every enemy in a line." },
	SpiritVolley = { Category = "Energy", Name = "Spirit Volley", Kind = "Volley", Scale = "ENG", Power = 0.55, Count = 6, Cost = 26, Cooldown = 6, Speed = 65, Range = 60, Size = 1, Knock = Vector3.new(4, 3, 0), Color = Color3.fromRGB(255, 160, 255), Source = "Level 18", Desc = "Rapid barrage of small blasts." },
	DragonUppercut = { Category = "Physical", Name = "Rising Dragon", Kind = "Rush", Scale = "STR", Power = 2.0, Cost = 16, Cooldown = 4.5, Distance = 6, Knock = Vector3.new(6, 75, 0), Color = Color3.fromRGB(255, 200, 80), Source = "Level 3", Desc = "Spiralling uppercut that launches - perfect combo starter." },
	WarCry = { Category = "Physical", Name = "War Cry", Kind = "Buff", Scale = "STR", Power = 0, Cost = 20, Cooldown = 20, Duration = 8, Buff = 1.25, Color = Color3.fromRGB(255, 80, 60), Source = "Drop: Rival", Desc = "+25% damage for 8 seconds for you and nearby allies." },
	-- PHASE 4 ABILITIES
	CycloneKick = { Category = "Physical", Name = "Cyclone Kick", Kind = "Nova", Scale = "STR", Power = 1.5, Cost = 16, Cooldown = 5, Radius = 6, Knock = Vector3.new(26, 18, 0), Color = Color3.fromRGB(230, 240, 255), Source = "Level 6", Desc = "Spin kick that knocks back everything close around you." },
	IronBreaker = { Category = "Physical", Name = "Iron Breaker", Kind = "Rush", Scale = "STR", Power = 3.0, Cost = 24, Cooldown = 7, Distance = 7, Knock = Vector3.new(55, 20, 0), Color = Color3.fromRGB(200, 200, 215), Source = "Level 10", Desc = "Short, crushing step-in punch. Huge knockback." },
	ChainSpark = { Category = "Elemental", Name = "Chain Spark", Kind = "Projectile", Scale = "ENG", Power = 1.4, Cost = 16, Cooldown = 3, Speed = 95, Range = 75, Size = 1, Element = "Shock", Knock = Vector3.new(8, 4, 0), Color = Color3.fromRGB(255, 250, 120), Source = "Level 14", Desc = "Fast bolt of lightning. Shocked targets take extra hits." },
	MirrorGuard = { Category = "Defensive", Name = "Mirror Guard", Kind = "Counter", Scale = "ENG", Power = 2.2, Cost = 14, Cooldown = 7, Duration = 1.0, Knock = Vector3.new(35, 30, 0), Color = Color3.fromRGB(170, 230, 255), Source = "Level 16", Desc = "Energy stance: the next hit you take is answered with a blast." },
	HeavenlyJudgement = { Category = "Ultimate", Name = "Heavenly Judgement", Kind = "Nova", Ultimate = true, Scale = "ENG", Power = 5.5, Cost = 75, Cooldown = 30, Radius = 22, Windup = 0.9, Element = "Shock", Knock = Vector3.new(20, 60, 0), Color = Color3.fromRGB(255, 245, 170), Source = "Level 28", Desc = "A pillar of light falls on everything around you." },
	-- scrolls dropped by enemies (use them from the inventory)
	InfernoWave = { Category = "Elemental", Name = "Inferno Wave", Kind = "Beam", Scale = "ENG", Power = 0.6, Ticks = 7, Cost = 34, Cooldown = 8, Length = 38, Width = 4, Windup = 0.3, Element = "Burn", Knock = Vector3.new(12, 4, 0), Color = Color3.fromRGB(255, 110, 40), Source = "Scroll: Valley enemies", Desc = "A rolling wall of fire. Burns everything it touches." },
	GlacierBloom = { Category = "Elemental", Name = "Glacier Bloom", Kind = "Nova", Scale = "ENG", Power = 1.8, Cost = 26, Cooldown = 8, Radius = 9, Element = "Freeze", Knock = Vector3.new(10, 14, 0), Color = Color3.fromRGB(150, 230, 255), Source = "Scroll: Mistwood enemies", Desc = "Ice bursts out of the ground and freezes nearby enemies." },
	GaleDash = { Category = "Movement", Name = "Gale Dash", Kind = "Rush", Scale = "SPD", Power = 1.1, Cost = 10, Cooldown = 2.5, Distance = 26, Pierce = true, Knock = Vector3.new(6, 12, 0), Color = Color3.fromRGB(190, 255, 220), Source = "Scroll: Iron Monks", Desc = "Ride the wind straight through a line of enemies." },
	-- race techniques (granted by your bloodline)
	IndomitableSpirit = { Category = "Defensive", Name = "Indomitable Spirit", Kind = "Buff", Scale = "STR", Power = 0, Cost = 22, Cooldown = 22, Duration = 10, Buff = 1.2, Color = Color3.fromRGB(255, 255, 255), Source = "Human race", Race = { Human = true }, Desc = "Human resolve: +20% damage for you and nearby allies for 10 seconds." },
	StarfallBarrage = { Category = "Energy", Name = "Starfall Barrage", Kind = "Volley", Scale = "ENG", Power = 0.7, Count = 8, Cost = 30, Cooldown = 7, Speed = 75, Range = 70, Size = 1.1, Knock = Vector3.new(5, 4, 0), Color = Color3.fromRGB(190, 200, 255), Source = "Astral race", Race = { Astral = true }, Desc = "Eight falling-star shots in a rapid stream." },
	VoidOrb = { Category = "Elemental", Name = "Void Orb", Kind = "Projectile", Scale = "ENG", Power = 1.2, Cost = 22, Cooldown = 5, Speed = 40, Range = 60, Size = 2.4, Explode = 7, Element = "Shadow", Knock = Vector3.new(14, 16, 0), Color = Color3.fromRGB(120, 40, 170), Source = "Demonborn race", Race = { Demonborn = true }, Desc = "A slow orb of shadow that bursts on contact." },
	SpiritWard = { Category = "Defensive", Name = "Spirit Ward", Kind = "Barrier", Scale = "ENG", Power = 0, Cost = 20, Cooldown = 14, Duration = 3.2, Color = Color3.fromRGB(160, 255, 230), Source = "Spiritborn race", Race = { Spiritborn = true }, Desc = "Wisps circle you and block all damage for 3 seconds." },
	BlinkStrike = { Category = "Movement", Name = "Blink Strike", Kind = "Teleport", Scale = "SPD", Power = 1.3, Cost = 12, Cooldown = 4, Range = 36, Color = Color3.fromRGB(255, 240, 180), Source = "Celestial race", Race = { Celestial = true }, Desc = "Flash of light: reappear behind the nearest enemy and strike." },
	AncestralWrath = { Category = "Ultimate", Name = "Ancestral Wrath", Kind = "Beam", Ultimate = true, Scale = "STR", Power = 1.9, Ticks = 9, Cost = 70, Cooldown = 28, Length = 60, Width = 8, Windup = 0.8, Element = "Burn", Knock = Vector3.new(36, 10, 0), Color = Color3.fromRGB(220, 40, 60), Source = "Ancient Bloodline race", Race = { AncientBloodline = true }, Desc = "Your ancestors' fury erupts as a crimson beam." },
	-- ULTIMATES (R)
	GalaxyBreaker = { Category = "Ultimate", Name = "Galaxy Breaker", Kind = "Beam", Ultimate = true, Scale = "ENG", Power = 1.6, Ticks = 10, Cost = 70, Cooldown = 28, Length = 70, Width = 7, Windup = 0.9, Knock = Vector3.new(30, 6, 0), Color = Color3.fromRGB(120, 200, 255), Source = "Starter ultimate", Desc = "Massive beam that tears across the screen." },
	MeteorCrash = { Category = "Ultimate", Name = "Meteor Crash", Kind = "Nova", Ultimate = true, Scale = "STR", Power = 6.0, Cost = 65, Cooldown = 26, Radius = 18, Windup = 0.6, Knock = Vector3.new(40, 70, 0), Color = Color3.fromRGB(255, 120, 40), Source = "Level 20", Desc = "Leap and crash down like a meteor." },
	SpiritSun = { Category = "Ultimate", Name = "Spirit Sun", Kind = "Projectile", Ultimate = true, Scale = "ENG", Power = 7.0, Cost = 80, Cooldown = 32, Speed = 28, Range = 90, Size = 7, Windup = 1.1, Explode = 14, Knock = Vector3.new(30, 50, 0), Color = Color3.fromRGB(255, 255, 200), Source = "Raid: Rift Tyrant", Desc = "Gather energy into a sun and hurl it." },
}
Config.AbilityCategories = { "Physical", "Energy", "Elemental", "Defensive", "Movement", "Ultimate" }
Config.Mastery = { MaxLevel = 10, XPPerLevel = function(l) return 15 + l * 15 end, PowerPerLevel = 0.06, CostCutPerLevel = 0.025 }
Config.StarterAbilities = { "KiBlast", "RushStrike" }
Config.StarterUltimate = "GalaxyBreaker"
Config.LevelAbilities = {
	[3] = "DragonUppercut", [5] = "PowerWave", [6] = "CycloneKick", [8] = "Shockwave", [10] = "IronBreaker", [12] = "KiBarrier",
	[14] = "ChainSpark", [16] = "MirrorGuard", [18] = "SpiritVolley", [20] = "MeteorCrash", [28] = "HeavenlyJudgement",
}
-- Mastery milestones: at mastery 5 every ability is Refined (shorter cooldown); at 10 it is Mastered (a perk by kind).
Config.MasteryMilestones = { Refined = 5, Mastered = 10 }
Config.MasteryPerks = {
	Refined = { CooldownMult = 0.85, Desc = "Refined: cooldown -15%" },
	Mastered = {
		Projectile = { Desc = "Mastered: 30% bigger and faster", Apply = function(a) a.Size = (a.Size or 1.2) * 1.3; a.Speed = (a.Speed or 60) * 1.3 end },
		Volley = { Desc = "Mastered: +3 shots", Apply = function(a) a.Count = (a.Count or 3) + 3 end },
		Beam = { Desc = "Mastered: +3 hits and 20% longer", Apply = function(a) a.Ticks = (a.Ticks or 5) + 3; a.Length = (a.Length or 30) * 1.2 end },
		Nova = { Desc = "Mastered: 30% bigger blast", Apply = function(a) a.Radius = (a.Radius or 8) * 1.3 end },
		Rush = { Desc = "Mastered: 30% further and pierces", Apply = function(a) a.Distance = (a.Distance or 10) * 1.3; a.Pierce = true end },
		Teleport = { Desc = "Mastered: +50% range and +25% damage", Apply = function(a) a.Range = (a.Range or 30) * 1.5; a.Power = (a.Power or 1) * 1.25 end },
		Barrier = { Desc = "Mastered: lasts 40% longer", Apply = function(a) a.Duration = (a.Duration or 2) * 1.4 end },
		Counter = { Desc = "Mastered: 50% longer stance", Apply = function(a) a.Duration = (a.Duration or 1) * 1.5 end },
		Buff = { Desc = "Mastered: lasts 50% longer and +5% more", Apply = function(a) a.Duration = (a.Duration or 8) * 1.5; a.Buff = (a.Buff or 1.2) + 0.05 end },
	},
}
-- mastery XP -> mastery level
function Config.MasteryLevel(xp)
	local lvl, need = 0, 0
	while lvl < Config.Mastery.MaxLevel do
		need += Config.Mastery.XPPerLevel(lvl + 1)
		if (xp or 0) < need then
			break
		end
		lvl += 1
	end
	return lvl
end
-- the ability as it works at a mastery level (milestone perks applied to a copy)
function Config.AbilityAt(id, masteryLv)
	local base = Config.Abilities[id]
	if not base or (masteryLv or 0) < Config.MasteryMilestones.Refined then
		return base
	end
	local a = table.clone(base)
	a.Cooldown = (a.Cooldown or 1) * Config.MasteryPerks.Refined.CooldownMult
	local perk = masteryLv >= Config.MasteryMilestones.Mastered and Config.MasteryPerks.Mastered[a.Kind]
	if perk then
		perk.Apply(a)
	end
	return a
end

----------------------------------------------------------------
-- ENEMIES
-- AI: "Brawler" (close range), "Shooter" (keeps distance, fires), "Ninja" (dodges, teleports), "Guard" (blocks a lot)
-- Look: sprite appearance (same modular sprite system as players).
----------------------------------------------------------------
local function look(hair, hairC, skin, outfit, outfit2, accent, eye)
	return { Hair = hair, HairColor = hairC, Skin = skin, Outfit = outfit, Outfit2 = outfit2, Accent = accent, Eye = eye or 1, Build = 1, Aura = 3 }
end
Config.Enemies = {
	TrainingDummy = { Name = "Training Dummy", Level = 1, HP = 999999, Atk = 0, Def = 0, AI = "Dummy", XP = 0, Gold = 0, Look = look("Bald", 2, 4, 2, 2, 4) },
	Thug = { Name = "Valley Thug", Level = 1, HP = 110, Atk = 7, Def = 1, Speed = 10, AI = "Brawler", XP = 22, Gold = 4, Look = look("Short", 2, 3, 4, 2, 3) },
	Bandit = { Name = "Bandit", Level = 3, HP = 170, Atk = 10, Def = 3, Speed = 12, AI = "Brawler", XP = 34, Gold = 6, Look = look("Wild", 1, 4, 3, 4, 8) },
	KiStudent = { Name = "Rogue Ki Student", Level = 5, HP = 160, Atk = 12, Def = 3, Speed = 11, AI = "Shooter", XP = 45, Gold = 8, Look = look("Topknot", 1, 2, 5, 2, 1) },
	IronMonk = { Name = "Iron Monk", Level = 8, HP = 320, Atk = 15, Def = 10, Speed = 9, AI = "Guard", XP = 75, Gold = 12, Look = look("Bald", 1, 5, 1, 8, 4) },
	BanditKing = { Name = "Bandit King Rokuro", Boss = true, Level = 12, HP = 3200, Atk = 22, Def = 12, Speed = 14, AI = "Boss", XP = 900, Gold = 150, Scale = 1.6, Moves = { "Rush", "Nova", "Volley" }, Drops = { FlameFist = 0.35 }, Look = look("Wild", 4, 4, 3, 4, 8, 4) },
	-- World 2
	MistGenin = { Name = "Mist Genin", Level = 14, HP = 380, Atk = 24, Def = 10, Speed = 15, AI = "Ninja", XP = 120, Gold = 16, Look = look("Ponytail", 1, 2, 4, 9, 4) },
	ShurikenAce = { Name = "Shuriken Ace", Level = 16, HP = 340, Atk = 27, Def = 9, Speed = 13, AI = "Shooter", XP = 135, Gold = 18, Look = look("Short", 6, 1, 6, 4, 4) },
	SwampOgre = { Name = "Swamp Ogre", Level = 18, HP = 900, Atk = 34, Def = 18, Speed = 8, AI = "Guard", Scale = 1.3, XP = 210, Gold = 26, Look = look("Bald", 1, 8, 6, 4, 2) },
	MistShogun = { Name = "Mist Shogun Kagero", Boss = true, Level = 24, HP = 9000, Atk = 42, Def = 24, Speed = 17, AI = "Boss", XP = 2600, Gold = 400, Scale = 1.7, Moves = { "Teleport", "Volley", "Beam", "Rush" }, Drops = { FrostLance = 0.35 }, Look = look("Long", 6, 1, 4, 9, 9, 2) },
	-- Roaming rival (rare random encounter anywhere)
	Rival = { Name = "Rival Kaizen", Boss = true, Level = 0, HP = 0, Atk = 0, Def = 0, Speed = 16, AI = "Boss", Scale = 1.15, XP = 0, Gold = 0, Moves = { "Rush", "Teleport", "Volley" }, Drops = { WarCry = 0.5 }, Look = look("Spiky", 4, 2, 4, 3, 3, 4) },
	-- Raid
	RiftTyrant = { Name = "Rift Tyrant Vexxar", Boss = true, Raid = true, Level = 30, HP = 60000, Atk = 55, Def = 30, Speed = 15, AI = "Boss", Scale = 2.4, Moves = { "Beam", "Nova", "Volley", "Rush", "Meteor" }, Drops = { SpiritSun = 0.2 }, Look = look("Wild", 9, 7, 7, 4, 3, 4) },
}
Config.RivalChance = 0.015 -- per kill, scales to the player's own level

----------------------------------------------------------------
-- WORLDS
-- Generated from this data: a strip of ground (Length studs) with platforms, scenery and spawn zones.
-- Kind: "hub" | "field" | "arena" (PvP on) | "raid"
----------------------------------------------------------------
Config.Worlds = {
	{
		Id = "Nexus", Name = "Nexus Plaza", Kind = "hub", Level = 1, Length = 260, Backdrop = "Wall",
		Sky = Color3.fromRGB(40, 30, 80), Ground = Color3.fromRGB(70, 70, 110), Top = Color3.fromRGB(120, 120, 180), Accent = Color3.fromRGB(120, 255, 230),
		Spawns = { { Enemy = "TrainingDummy", X = -116, Count = 2, Spread = 6 } },
		NPCs = {
			{ Id = "Guide", Name = "Professor Lumen", X = -30, Look = look("Long", 6, 2, 5, 2, 9, 2) },
			{ Id = "Stylist", Name = "Stylist Mirai", X = -42, Role = "Stylist", Look = look("Bob", 7, 1, 10, 4, 8, 6) },
		},
		Leaderboard = { X = -14 },
	},
	{
		Id = "Dragonfist", Name = "Dragonfist Valley", Kind = "field", Level = 1, Length = 900, Backdrop = "Dusk",
		Sky = Color3.fromRGB(120, 190, 255), Ground = Color3.fromRGB(120, 80, 50), Top = Color3.fromRGB(90, 190, 80), Accent = Color3.fromRGB(255, 150, 60),
		Spawns = {
			{ Enemy = "Thug", X = 120, Count = 4 }, { Enemy = "Bandit", X = 260, Count = 4 },
			{ Enemy = "KiStudent", X = 420, Count = 3 }, { Enemy = "IronMonk", X = 580, Count = 3 },
		},
		Boss = { Enemy = "BanditKing", X = 790, Respawn = 90 },
		NPCs = {
			{ Id = "Hoshin", Name = "Master Hoshin", X = 20, Look = look("Bald", 6, 2, 1, 2, 4, 1) },
			{ Id = "Mei", Name = "Mei the Scout", X = 480, Look = look("Ponytail", 2, 1, 10, 4, 8, 3) },
		},
	},
	{
		Id = "Mistwood", Name = "Shinobi Mistwood", Kind = "field", Level = 12, Length = 1000, Backdrop = "Night",
		Sky = Color3.fromRGB(70, 90, 100), Ground = Color3.fromRGB(50, 50, 45), Top = Color3.fromRGB(40, 110, 70), Accent = Color3.fromRGB(150, 230, 255),
		RequiresQuest = "Q_BanditKing",
		Spawns = {
			{ Enemy = "MistGenin", X = 140, Count = 4 }, { Enemy = "ShurikenAce", X = 320, Count = 4 },
			{ Enemy = "MistGenin", X = 520, Count = 3 }, { Enemy = "SwampOgre", X = 680, Count = 2 },
		},
		Boss = { Enemy = "MistShogun", X = 880, Respawn = 120 },
		NPCs = { { Id = "Kasumi", Name = "Kasumi of the Leafless Tree", X = 20, Look = look("Long", 1, 1, 4, 9, 4, 4) } },
	},
	{
		Id = "Colosseum", Name = "Multiverse Colosseum", Kind = "arena", Level = 5, Length = 160, Backdrop = "Wall",
		Sky = Color3.fromRGB(255, 160, 90), Ground = Color3.fromRGB(150, 120, 90), Top = Color3.fromRGB(220, 200, 150), Accent = Color3.fromRGB(255, 80, 80),
		Spawns = {}, NPCs = {},
	},
	{
		Id = "Rift", Name = "The Fracture (Raid)", Kind = "raid", Level = 22, Length = 200, Backdrop = "Night",
		Sky = Color3.fromRGB(20, 0, 30), Ground = Color3.fromRGB(40, 20, 50), Top = Color3.fromRGB(140, 40, 200), Accent = Color3.fromRGB(255, 60, 200),
		Spawns = {}, NPCs = {},
		Boss = { Enemy = "RiftTyrant", X = 130, Respawn = 60 },
	},
	-- Future worlds (portals show as locked "Coming Soon")
	{ Id = "Corsair", Name = "Corsair Isles", Kind = "soon", Level = 30 },
	{ Id = "Netherveil", Name = "Netherveil", Kind = "soon", Level = 45 },
	{ Id = "NeoArcadia", Name = "Neo Arcadia", Kind = "soon", Level = 60 },
	{ Id = "Empyrean", Name = "Empyrean Throne", Kind = "soon", Level = 80 },
}
-- New fighters start here and are pointed at this NPC by the intro story.
Config.StartWorld = "Dragonfist"
Config.StartNPC = "Hoshin"
Config.WorldSpacing = 3000 -- each world is built at X = index * spacing

-- Shared world geometry (server builds it, client clamps the camera with it)
function Config.WorldIndex(id)
	for i, w in ipairs(Config.Worlds) do
		if w.Id == id then
			return i
		end
	end
	return 1
end
function Config.WorldById(id)
	return Config.Worlds[Config.WorldIndex(id)]
end
function Config.WorldX0(id)
	return (Config.WorldIndex(id) - 1) * Config.WorldSpacing
end
function Config.WorldBounds(id)
	local w = Config.WorldById(id)
	local x0 = Config.WorldX0(id)
	if w.Kind == "hub" then
		return x0 - w.Length / 2, x0 + w.Length / 2
	end
	return x0 - 12, x0 + (w.Length or 0) + 12
end
function Config.WorldAt(x)
	local i = math.floor(x / Config.WorldSpacing + 0.5) + 1
	local w = Config.Worlds[i]
	return w and w.Id or "Nexus"
end

----------------------------------------------------------------
-- QUESTS
-- Type: Kill (Target, Count) | Boss (Target) | Combo (Count = hits in one combo) | Level (Count) | Talk (Npc)
-- Repeatable quests reset after being claimed.
----------------------------------------------------------------
Config.Quests = {
	Q_FirstSteps = { Npc = "Hoshin", Name = "First Steps", Type = "Kill", Target = "Thug", Count = 5, XP = 120, Gold = 30, Desc = "Knock out 5 Valley Thugs. Try Z-Z-Z-Z for a full combo!" },
	Q_Combo = { Npc = "Hoshin", Name = "Flow Like Water", Type = "Combo", Count = 8, Requires = "Q_FirstSteps", XP = 180, Gold = 40, Desc = "Land an 8-hit combo. Tip: Z Z then X launches, then Z in the air." },
	Q_Bandits = { Npc = "Hoshin", Name = "Bandit Trouble", Type = "Kill", Target = "Bandit", Count = 8, Requires = "Q_FirstSteps", XP = 300, Gold = 60, RaceSpins = 1, Desc = "Defeat 8 Bandits raiding the valley." },
	Q_Afterimage = { Npc = "Hoshin", Name = "The Valley Master", Type = "Kill", Target = "KiStudent", Count = 6, Requires = "Q_Bandits", XP = 450, Gold = 80, Ability = "Afterimage", Desc = "Stop 6 Rogue Ki Students. Reward: Afterimage technique." },
	Q_Iron = { Npc = "Mei", Name = "Iron Discipline", Type = "Kill", Target = "IronMonk", Count = 5, Requires = "Q_Afterimage", XP = 700, Gold = 120, Ability = "CounterStance", Desc = "Iron Monks block a lot - use heavy (X) to guard break. Defeat 5." },
	Q_BanditKing = { Npc = "Mei", Name = "Dethrone the King", Type = "Boss", Target = "BanditKing", Count = 1, Requires = "Q_Iron", XP = 1500, Gold = 300, RaceSpins = 2, Desc = "Defeat Bandit King Rokuro at the valley's end. Unlocks Shinobi Mistwood." },
	Q_ValleyDaily = { Npc = "Mei", Name = "Valley Patrol (repeatable)", Type = "Kill", Target = "Bandit", Count = 15, Repeatable = true, Requires = "Q_BanditKing", XP = 800, Gold = 150, Desc = "Keep the valley safe. Repeatable." },
	-- World 2
	Q_Mist1 = { Npc = "Kasumi", Name = "Shadows in the Fog", Type = "Kill", Target = "MistGenin", Count = 10, XP = 1800, Gold = 200, Desc = "Mist Genin dodge and vanish. Corner them." },
	Q_Mist2 = { Npc = "Kasumi", Name = "Storm Over the Mist", Type = "Kill", Target = "ShurikenAce", Count = 10, Requires = "Q_Mist1", XP = 2400, Gold = 260, Ability = "ThunderDrop", Desc = "Close the gap on 10 Shuriken Aces. Reward: Thunder Drop." },
	Q_Mist3 = { Npc = "Kasumi", Name = "Ogre Hunt", Type = "Kill", Target = "SwampOgre", Count = 4, Requires = "Q_Mist2", XP = 3000, Gold = 320, RaceSpins = 1, Desc = "Bring down 4 Swamp Ogres." },
	Q_Shogun = { Npc = "Kasumi", Name = "The Mist Shogun", Type = "Boss", Target = "MistShogun", Count = 1, Requires = "Q_Mist3", XP = 6000, Gold = 700, RaceSpins = 2, Desc = "Defeat Kagero, the Mist Shogun." },
	Q_Combo25 = { Npc = "Kasumi", Name = "Way of the Endless Combo", Type = "Combo", Count = 25, Requires = "Q_Mist1", XP = 2500, Gold = 300, Desc = "Land a 25-hit combo (A rank)." },
	-- Hub
	Q_Raid = { Npc = "Guide", Name = "The Fracture", Type = "Boss", Target = "RiftTyrant", Count = 1, Repeatable = true, XP = 9000, Gold = 1200, RaceSpins = 1, Desc = "Raid: team up and defeat Rift Tyrant Vexxar (Lv 22+). Repeatable." },
	Q_Train = { Npc = "Guide", Name = "Know Your Power", Type = "Level", Count = 5, XP = 150, Gold = 50, RaceSpins = 1, Desc = "Reach level 5. Spend stat points in the menu (M)." },
}

----------------------------------------------------------------
-- PvP (Colosseum). Partial stat normalisation: stats are pulled 60% towards the average so skill matters.
----------------------------------------------------------------
Config.PvP = { Normalise = 0.6, NormaliseTo = 30, WinGold = 50, WinXP = 150, RatingStart = 1000, RatingK = 32 }

return Config
