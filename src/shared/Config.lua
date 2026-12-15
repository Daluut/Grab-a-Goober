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
Config.Version = "0.2.0"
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
	Ultimate = Enum.KeyCode.R, Charge = Enum.KeyCode.Q, Transform = Enum.KeyCode.T, Menu = Enum.KeyCode.M,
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
	if raceId == "Primordial" then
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
	if transformStage then
		local t = Config.Transformations[raceId][transformStage]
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
		Color3.fromRGB(170, 210, 255), Color3.fromRGB(150, 220, 150),
	},
	Hair = {
		Color3.fromRGB(30, 30, 38), Color3.fromRGB(110, 70, 40), Color3.fromRGB(255, 210, 70),
		Color3.fromRGB(230, 60, 60), Color3.fromRGB(70, 140, 255), Color3.fromRGB(250, 250, 255),
		Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 230, 120), Color3.fromRGB(170, 90, 255),
		Color3.fromRGB(255, 140, 40),
	},
	Eye = {
		Color3.fromRGB(30, 30, 40), Color3.fromRGB(60, 120, 255), Color3.fromRGB(60, 200, 90),
		Color3.fromRGB(220, 40, 40), Color3.fromRGB(255, 200, 40), Color3.fromRGB(170, 80, 255),
	},
	Outfit = {
		Color3.fromRGB(255, 130, 30), Color3.fromRGB(40, 70, 170), Color3.fromRGB(200, 30, 40),
		Color3.fromRGB(40, 40, 48), Color3.fromRGB(240, 240, 240), Color3.fromRGB(40, 150, 80),
		Color3.fromRGB(120, 50, 170), Color3.fromRGB(240, 200, 60), Color3.fromRGB(80, 200, 220),
		Color3.fromRGB(230, 110, 170),
	},
	Aura = {
		Color3.fromRGB(255, 240, 120), Color3.fromRGB(110, 190, 255), Color3.fromRGB(255, 90, 60),
		Color3.fromRGB(190, 110, 255), Color3.fromRGB(120, 255, 160), Color3.fromRGB(255, 255, 255),
	},
}
Config.HairStyles = { "Spiky", "Wild", "Long", "Ponytail", "Short", "Topknot", "Mohawk", "Twintails", "Slick", "Afro", "Bob", "Bald" }
Config.Builds = { "Standard", "Slim", "Broad" }
Config.Bodies = { "Masculine", "Feminine", "Neutral" }
Config.EyeShapes = { "Round", "Sharp", "Sleepy", "Determined" }
Config.Accessories = { "None", "Headband", "Scarf", "Gloves", "ShoulderPads", "Cape", "Mask" }
Config.DefaultAppearance = {
	Hair = 1, HairColor = 1, Skin = 2, Eye = 1, EyeShape = 1, Outfit = 1, Outfit2 = 2, Accent = 4,
	Accessory = 1, AccColor = 3, Aura = 1, Build = 1, Body = 3,
}
-- Every appearance field: { saved key, label, list or palette it indexes }. The creator, validation and randomiser use this.
Config.AppearanceFields = {
	{ "Hair", "Hair Style", "HairStyles" }, { "HairColor", "Hair Colour", "Palettes.Hair" },
	{ "EyeShape", "Eye Shape", "EyeShapes" }, { "Eye", "Eye Colour", "Palettes.Eye" },
	{ "Skin", "Skin", "Palettes.Skin" }, { "Body", "Body", "Bodies" }, { "Build", "Build", "Builds" },
	{ "Outfit", "Top", "Palettes.Outfit" }, { "Outfit2", "Pants", "Palettes.Outfit" },
	{ "Accent", "Belt + Boots", "Palettes.Outfit" }, { "Accessory", "Accessory", "Accessories" },
	{ "AccColor", "Accessory Colour", "Palettes.Outfit" }, { "Aura", "Aura", "Palettes.Aura" },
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
Config.Sounds = {
	Hit = 0, HeavyHit = 0, Block = 0, Parry = 0, Dash = 0, Jump = 0, KiBlast = 0, Beam = 0, Ultimate = 0,
	LevelUp = 0, Click = 0, RaceRoll = 0, RaceReveal = 0, Transform = 0, TrainHit = 0, TrainMiss = 0, Quest = 0,
	Music_Title = 0, Music_Nexus = 0, Music_Dragonfist = 0, Music_Mistwood = 0, Music_Colosseum = 0, Music_Rift = 0,
}
Config.SoundVolume = { SFX = 0.6, Music = 0.35 }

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
	Beastkin = {
		{ Name = "Hunter's Stride", Desc = "+6% move speed", Bonus = { Speed = 0.06 } },
		{ Name = "Predator Instinct", Desc = "+5% crit chance", Bonus = { Crit = 0.05 } },
		{ Name = "Apex", Desc = "+10% damage, +6% speed", Bonus = { Damage = 0.10, Speed = 0.06 } },
	},
	Oni = {
		{ Name = "Demon Blood", Desc = "+8% damage", Bonus = { Damage = 0.08 } },
		{ Name = "Horned Fury", Desc = "+5% crit chance, +5% damage", Bonus = { Crit = 0.05, Damage = 0.05 } },
		{ Name = "Oni King", Desc = "+12% damage, +8% max HP", Bonus = { Damage = 0.12, HP = 0.08 } },
	},
	Vanari = {
		{ Name = "Warrior's Pride", Desc = "+6% damage, +5% max HP", Bonus = { Damage = 0.06, HP = 0.05 } },
		{ Name = "Ascension Path", Desc = "+20% Ki regen", Bonus = { KiRegen = 0.20 } },
		{ Name = "Legendary Blood", Desc = "+12% damage, +10% max HP", Bonus = { Damage = 0.12, HP = 0.10 } },
	},
	Construct = {
		{ Name = "Reinforced Plating", Desc = "+12% max HP", Bonus = { HP = 0.12 } },
		{ Name = "Efficient Core", Desc = "Abilities cost 10% less Ki", Bonus = { Cost = -0.10 } },
		{ Name = "Titan Frame", Desc = "+15% max HP, +6% damage", Bonus = { HP = 0.15, Damage = 0.06 } },
	},
	Wraith = {
		{ Name = "Spectral Flow", Desc = "+20% Ki regen", Bonus = { KiRegen = 0.20 } },
		{ Name = "Phantom Edge", Desc = "+6% crit chance", Bonus = { Crit = 0.06 } },
		{ Name = "Soul Tide", Desc = "Abilities cost 15% less Ki, +8% damage", Bonus = { Cost = -0.15, Damage = 0.08 } },
	},
	Celestial = {
		{ Name = "Starlit", Desc = "+10% XP", Bonus = { XP = 0.10 } },
		{ Name = "Radiant Core", Desc = "+25% Ki regen", Bonus = { KiRegen = 0.25 } },
		{ Name = "Heaven's Gift", Desc = "+12% damage, +10% XP", Bonus = { Damage = 0.12, XP = 0.10 } },
	},
	Primordial = {
		{ Name = "Ancient Echo", Desc = "+6% to damage and max HP", Bonus = { Damage = 0.06, HP = 0.06 } },
		{ Name = "Origin Pulse", Desc = "+5% crit, +15% Ki regen", Bonus = { Crit = 0.05, KiRegen = 0.15 } },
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
		Rarity = "Common", Weight = 26, Color = Color3.fromRGB(240, 200, 160),
		Mult = { STR = 1, SPD = 1, DEF = 1, ENG = 1 },
		Passive = "Adaptable", PassiveDesc = "+15% XP and +1 bonus stat point every 5 levels.",
		Desc = "Balanced fighters who grow faster than anyone expects.",
	},
	Beastkin = {
		Rarity = "Common", Weight = 22, Color = Color3.fromRGB(200, 150, 90),
		Mult = { STR = 1.05, SPD = 1.15, DEF = 0.95, ENG = 0.9 },
		Passive = "Feral", PassiveDesc = "Light attacks are 15% faster. Kills restore 5% HP.",
		Desc = "Wild, quick hunters that live for close combat.",
	},
	Oni = {
		Rarity = "Uncommon", Weight = 22, Color = Color3.fromRGB(220, 70, 70),
		Mult = { STR = 1.2, SPD = 0.95, DEF = 0.9, ENG = 1 },
		Passive = "Bloodlust", PassiveDesc = "Heavy attacks steal 12% of damage dealt as HP.",
		Desc = "Horned demons whose power grows with every blow.",
	},
	Vanari = {
		Rarity = "Rare", Weight = 9, Color = Color3.fromRGB(255, 200, 60),
		Mult = { STR = 1.15, SPD = 1.05, DEF = 1, ENG = 1.05 },
		Passive = "Battle Born", PassiveDesc = "Up to +30% damage as your HP drops. Ascends through 3 stages.",
		Desc = "A warrior race that gets stronger after every hard fight.",
	},
	Construct = {
		Rarity = "Rare", Weight = 7, Color = Color3.fromRGB(150, 170, 190),
		Mult = { STR = 1, SPD = 0.95, DEF = 1.3, ENG = 1.05 },
		Passive = "Infinite Core", PassiveDesc = "Energy regenerates 60% faster. Immune to burn.",
		Desc = "Living machines with a reactor where their heart should be.",
	},
	Wraith = {
		Rarity = "Epic", Weight = 8, Color = Color3.fromRGB(150, 230, 255),
		Mult = { STR = 0.9, SPD = 1.1, DEF = 0.95, ENG = 1.3 },
		Passive = "Ethereal", PassiveDesc = "Abilities cost 20% less energy. Dashes last longer.",
		Desc = "Spirits bound to a body, masters of energy.",
	},
	Celestial = {
		Rarity = "Legendary", Weight = 5, Color = Color3.fromRGB(255, 250, 220),
		Mult = { STR = 1.1, SPD = 1.1, DEF = 1.1, ENG = 1.2 },
		Passive = "Divine Spark", PassiveDesc = "+10 Potential. Ultimate charges 25% faster.",
		Desc = "Born among the stars with enormous hidden potential.",
	},
	Primordial = {
		Rarity = "Mythical", Weight = 1, Color = Color3.fromRGB(255, 60, 90),
		Mult = { STR = 1.2, SPD = 1.15, DEF = 1.15, ENG = 1.2 },
		Passive = "Origin Blood", PassiveDesc = "All stats +1 every 10 levels. Survive a lethal hit once per life.",
		Desc = "The first bloodline of the multiverse. Almost extinct.",
	},
}
Config.RaceOrder = { "Human", "Beastkin", "Oni", "Vanari", "Construct", "Wraith", "Celestial", "Primordial" }
Config.StartingRaceSpins = 3
Config.RacePity = 40 -- every 40 spins without Epic+ guarantees Epic or better

----------------------------------------------------------------
-- TRANSFORMATIONS  (T toggles; drains energy per second; reverts at 0 energy)
----------------------------------------------------------------
Config.Transformations = {
	Human = { { Name = "Limit Break", Level = 15, Mult = 1.25, Drain = 4, Aura = Color3.fromRGB(255, 255, 255) } },
	Beastkin = { { Name = "Primal Rage", Level = 15, Mult = 1.3, Drain = 5, Aura = Color3.fromRGB(255, 150, 40), Hair = Color3.fromRGB(255, 140, 40) } },
	Oni = { { Name = "Demon Awakening", Level = 15, Mult = 1.35, Drain = 6, Aura = Color3.fromRGB(200, 20, 40), Hair = Color3.fromRGB(40, 0, 0) } },
	Vanari = {
		{ Name = "Ascended I", Level = 12, Mult = 1.3, Drain = 5, Aura = Color3.fromRGB(255, 230, 80), Hair = Color3.fromRGB(255, 225, 70) },
		{ Name = "Ascended II", Level = 30, Mult = 1.6, Drain = 8, Aura = Color3.fromRGB(255, 240, 140), Hair = Color3.fromRGB(255, 240, 120) },
		{ Name = "Ascended III", Level = 55, Mult = 2.0, Drain = 12, Aura = Color3.fromRGB(255, 255, 200), Hair = Color3.fromRGB(255, 250, 190) },
	},
	Construct = { { Name = "Overdrive", Level = 15, Mult = 1.3, Drain = 3, Aura = Color3.fromRGB(80, 255, 255) } },
	Wraith = { { Name = "Spirit Form", Level = 15, Mult = 1.35, Drain = 5, Aura = Color3.fromRGB(150, 230, 255), Hair = Color3.fromRGB(220, 250, 255) } },
	Celestial = { { Name = "Celestial Awakening", Level = 12, Mult = 1.45, Drain = 6, Aura = Color3.fromRGB(255, 250, 200), Hair = Color3.fromRGB(255, 255, 255) } },
	Primordial = { { Name = "Origin Form", Level = 10, Mult = 1.5, Drain = 6, Aura = Color3.fromRGB(255, 40, 80), Hair = Color3.fromRGB(255, 70, 100) } },
}

----------------------------------------------------------------
-- ABILITIES
-- Kind: Projectile | Beam | Rush | Nova | Teleport | Barrier | Counter | Buff | Volley
-- Scale: which stat powers it (STR or ENG). Element adds an effect (Burn, Freeze, Shock, Shadow).
-- Source shows the player how to get it. Mastery: every hit = +1 mastery XP; levels add power and cut cost.
----------------------------------------------------------------
Config.Abilities = {
	KiBlast = { Name = "Ki Blast", Kind = "Projectile", Scale = "ENG", Power = 1.0, Cost = 8, Cooldown = 0.55, Speed = 70, Range = 70, Size = 1.4, Knock = Vector3.new(14, 4, 0), Color = Color3.fromRGB(255, 240, 120), Source = "Starter", Desc = "Quick energy shot." },
	RushStrike = { Name = "Rush Strike", Kind = "Rush", Scale = "STR", Power = 1.9, Cost = 18, Cooldown = 4, Distance = 18, Knock = Vector3.new(40, 16, 0), Color = Color3.fromRGB(255, 255, 255), Source = "Starter", Desc = "Blitz forward and smash the first enemy you reach." },
	PowerWave = { Name = "Power Wave", Kind = "Beam", Scale = "ENG", Power = 0.75, Ticks = 6, Cost = 32, Cooldown = 7, Length = 45, Width = 3.5, Windup = 0.35, Knock = Vector3.new(16, 2, 0), Color = Color3.fromRGB(110, 190, 255), Source = "Level 5", Desc = "Charge and fire a piercing energy beam." },
	Shockwave = { Name = "Shockwave", Kind = "Nova", Scale = "ENG", Power = 1.6, Cost = 24, Cooldown = 7, Radius = 11, Knock = Vector3.new(30, 40, 0), Color = Color3.fromRGB(255, 255, 255), Source = "Level 8", Desc = "Burst of force that launches everything around you." },
	Afterimage = { Name = "Afterimage", Kind = "Teleport", Scale = "STR", Power = 0.8, Cost = 14, Cooldown = 5, Range = 30, Color = Color3.fromRGB(200, 220, 255), Source = "Quest: The Valley Master", Desc = "Vanish and reappear behind the nearest enemy." },
	KiBarrier = { Name = "Ki Barrier", Kind = "Barrier", Scale = "ENG", Power = 0, Cost = 22, Cooldown = 12, Duration = 2.2, Color = Color3.fromRGB(120, 255, 200), Source = "Level 12", Desc = "Shield that blocks all damage and reflects projectiles." },
	CounterStance = { Name = "Counter Stance", Kind = "Counter", Scale = "STR", Power = 2.6, Cost = 12, Cooldown = 6, Duration = 0.8, Knock = Vector3.new(45, 25, 0), Color = Color3.fromRGB(255, 220, 120), Source = "Quest: Iron Discipline", Desc = "If hit during the stance, auto-counter for huge damage." },
	FlameFist = { Name = "Flame Fist", Kind = "Rush", Scale = "STR", Power = 2.2, Cost = 20, Cooldown = 5, Distance = 12, Element = "Burn", Knock = Vector3.new(30, 12, 0), Color = Color3.fromRGB(255, 110, 40), Source = "Drop: Bandit King", Desc = "Blazing dash punch that sets the target on fire." },
	FrostLance = { Name = "Frost Lance", Kind = "Projectile", Scale = "ENG", Power = 1.7, Cost = 18, Cooldown = 3.5, Speed = 85, Range = 80, Size = 1.2, Element = "Freeze", Knock = Vector3.new(6, 2, 0), Color = Color3.fromRGB(150, 230, 255), Source = "Drop: Mist Shogun", Desc = "Piercing ice spear that freezes on hit." },
	ThunderDrop = { Name = "Thunder Drop", Kind = "Nova", Scale = "ENG", Power = 2.4, Cost = 30, Cooldown = 9, Radius = 8, Element = "Shock", Knock = Vector3.new(10, 30, 0), Color = Color3.fromRGB(255, 255, 90), Source = "Quest: Storm Over the Mist", Desc = "Call lightning down around you. Shocked targets take extra hits." },
	ShadowStep = { Name = "Shadow Step", Kind = "Rush", Scale = "STR", Power = 1.4, Cost = 14, Cooldown = 3, Distance = 22, Element = "Shadow", Pierce = true, Knock = Vector3.new(8, 20, 0), Color = Color3.fromRGB(140, 60, 200), Source = "Oni / Wraith race", Race = { Oni = true, Wraith = true }, Desc = "Phase through every enemy in a line." },
	SpiritVolley = { Name = "Spirit Volley", Kind = "Volley", Scale = "ENG", Power = 0.55, Count = 6, Cost = 26, Cooldown = 6, Speed = 65, Range = 60, Size = 1, Knock = Vector3.new(4, 3, 0), Color = Color3.fromRGB(255, 160, 255), Source = "Level 18", Desc = "Rapid barrage of small blasts." },
	DragonUppercut = { Name = "Rising Dragon", Kind = "Rush", Scale = "STR", Power = 2.0, Cost = 16, Cooldown = 4.5, Distance = 6, Knock = Vector3.new(6, 75, 0), Color = Color3.fromRGB(255, 200, 80), Source = "Level 3", Desc = "Spiralling uppercut that launches - perfect combo starter." },
	WarCry = { Name = "War Cry", Kind = "Buff", Scale = "STR", Power = 0, Cost = 20, Cooldown = 20, Duration = 8, Buff = 1.25, Color = Color3.fromRGB(255, 80, 60), Source = "Drop: Rival", Desc = "+25% damage for 8 seconds for you and nearby allies." },
	-- ULTIMATES (R)
	GalaxyBreaker = { Name = "Galaxy Breaker", Kind = "Beam", Ultimate = true, Scale = "ENG", Power = 1.6, Ticks = 10, Cost = 70, Cooldown = 28, Length = 70, Width = 7, Windup = 0.9, Knock = Vector3.new(30, 6, 0), Color = Color3.fromRGB(120, 200, 255), Source = "Starter ultimate", Desc = "Massive beam that tears across the screen." },
	MeteorCrash = { Name = "Meteor Crash", Kind = "Nova", Ultimate = true, Scale = "STR", Power = 6.0, Cost = 65, Cooldown = 26, Radius = 18, Windup = 0.6, Knock = Vector3.new(40, 70, 0), Color = Color3.fromRGB(255, 120, 40), Source = "Level 20", Desc = "Leap and crash down like a meteor." },
	SpiritSun = { Name = "Spirit Sun", Kind = "Projectile", Ultimate = true, Scale = "ENG", Power = 7.0, Cost = 80, Cooldown = 32, Speed = 28, Range = 90, Size = 7, Windup = 1.1, Explode = 14, Knock = Vector3.new(30, 50, 0), Color = Color3.fromRGB(255, 255, 200), Source = "Raid: Rift Tyrant", Desc = "Gather energy into a sun and hurl it." },
}
Config.Mastery = { MaxLevel = 10, XPPerLevel = function(l) return 15 + l * 15 end, PowerPerLevel = 0.06, CostCutPerLevel = 0.025 }
Config.StarterAbilities = { "KiBlast", "RushStrike" }
Config.StarterUltimate = "GalaxyBreaker"
Config.LevelAbilities = { [3] = "DragonUppercut", [5] = "PowerWave", [8] = "Shockwave", [12] = "KiBarrier", [18] = "SpiritVolley", [20] = "MeteorCrash" }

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
		Id = "Nexus", Name = "Nexus Plaza", Kind = "hub", Level = 1, Length = 260,
		Sky = Color3.fromRGB(40, 30, 80), Ground = Color3.fromRGB(70, 70, 110), Top = Color3.fromRGB(120, 120, 180), Accent = Color3.fromRGB(120, 255, 230),
		Spawns = { { Enemy = "TrainingDummy", X = -116, Count = 2, Spread = 6 } },
		NPCs = {
			{ Id = "Guide", Name = "Professor Lumen", X = -30, Look = look("Long", 6, 2, 5, 2, 9, 2) },
			{ Id = "Stylist", Name = "Stylist Mirai", X = -42, Role = "Stylist", Look = look("Bob", 7, 1, 10, 4, 8, 6) },
		},
		Leaderboard = { X = -14 },
	},
	{
		Id = "Dragonfist", Name = "Dragonfist Valley", Kind = "field", Level = 1, Length = 900,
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
		Id = "Mistwood", Name = "Shinobi Mistwood", Kind = "field", Level = 12, Length = 1000,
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
		Id = "Colosseum", Name = "Multiverse Colosseum", Kind = "arena", Level = 5, Length = 160,
		Sky = Color3.fromRGB(255, 160, 90), Ground = Color3.fromRGB(150, 120, 90), Top = Color3.fromRGB(220, 200, 150), Accent = Color3.fromRGB(255, 80, 80),
		Spawns = {}, NPCs = {},
	},
	{
		Id = "Rift", Name = "The Fracture (Raid)", Kind = "raid", Level = 22, Length = 200,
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
