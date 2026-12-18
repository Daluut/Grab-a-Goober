-- THE OLD WOOD (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "OldWood",
	Name = "THE OLD WOOD",
	Tagline = "Roots older than the shrines",
	Order = 4,
	Home = { "ODO", "LIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 0,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 10, 24, 20 }, { 18, 44, 32 }, { 30, 70, 46 }, { 58, 104, 60 }, { 110, 150, 80 }, { 14, 26, 20 } },
		Mid = { 20, 40, 28 },
		Floor = { { 70, 52, 36 }, { 112, 150, 70 }, { 40, 30, 22 } },
		Accent = { 170, 230, 110 },
		Backdrop = { 10, 24, 20 },
		Underfloor = { 20, 16, 12 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -7, Y = 4.5, W = 6 }, { X = 7, Y = 4.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 440, Y = 52, R = 26, Color = { 200, 232, 150 }, T = 0.45, Halo = { 150, 200, 110 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 92, Freq = 0.05, Seed = 3, Color = { 26, 58, 40 } },
		{ Kind = "Trees", Layer = "Sky", Every = 22, H = 72, Color = { 20, 46, 32 }, Seed = 2, Z = 2 },
		{ Kind = "Trees", Layer = "Mid", Every = 110, H = 120, Shape = "Round", Color = { 16, 34, 24 }, Trunk = { 44, 32, 24 }, Seed = 8 },
		{ Kind = "Band", Layer = "Mid", Y = 178, H = 14, Color = { 24, 46, 30 } },
	},
	Effects = {
		{ Kind = "Fireflies", Count = 16 },
	},
	Hazards = {},
}
