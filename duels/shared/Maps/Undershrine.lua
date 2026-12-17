-- THE UNDERSHRINE (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "Undershrine",
	Name = "THE UNDERSHRINE",
	Tagline = "Every lantern hides a wager",
	Order = 7,
	Home = { "VESPER", "MARLO" }, -- arcade: these fighters' home stage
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
		Sky = { { 16, 10, 18 }, { 36, 20, 34 }, { 60, 30, 48 }, { 96, 44, 56 }, { 140, 70, 56 }, { 24, 14, 22 } },
		Mid = { 40, 24, 36 },
		Floor = { { 80, 46, 40 }, { 200, 150, 80 }, { 40, 24, 24 } },
		Accent = { 240, 180, 80 },
		Backdrop = { 16, 10, 18 },
		Underfloor = { 18, 10, 14 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -7, Y = 4, W = 5 }, { X = 7, Y = 4, W = 5 }, { X = -3, Y = 8.5, W = 4 }, { X = 3, Y = 8.5, W = 4 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 100, 60 }, { 200, 50 }, { 288, 44 }, { 376, 50 }, { 476, 60 } } },
	},
	Hazards = {},
}
