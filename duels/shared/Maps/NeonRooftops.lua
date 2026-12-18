-- NEON ROOFTOPS (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "NeonRooftops",
	Name = "NEON ROOFTOPS",
	Tagline = "Rain on the signs, trains below",
	Order = 3,
	Home = { "VOLT", "NYX", "TINK" }, -- arcade: these fighters' home stage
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
		Sky = { { 10, 12, 28 }, { 18, 22, 48 }, { 30, 30, 72 }, { 56, 30, 90 }, { 26, 60, 96 }, { 14, 16, 34 } },
		Mid = { 22, 24, 52 },
		Floor = { { 52, 56, 80 }, { 92, 240, 246 }, { 28, 30, 44 } },
		Accent = { 92, 232, 246 },
		Backdrop = { 10, 12, 28 },
		Underfloor = { 14, 14, 24 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -9, Y = 5, W = 5 }, { X = 0, Y = 5, W = 5 }, { X = 9, Y = 5, W = 5 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 120, Y = 60, R = 14, Color = { 222, 228, 255 }, Halo = { 110, 100, 190 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 50, Max = 130, MinW = 16, MaxW = 34, Gap = { 0, 4 }, Color = { 32, 34, 74 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 }, { 246, 210, 120 } }, Lit = 0.18, Seed = 11, Z = 1 },
		{ Kind = "Blocks", Layer = "Mid", Min = 30, Max = 100, MinW = 26, MaxW = 60, Gap = { 6, 20 }, Color = { 20, 22, 48 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 } }, Lit = 0.12, Seed = 4 },
	},
	Effects = {
		{ Kind = "Rain", Count = 60 },
	},
	Hazards = {},
}
