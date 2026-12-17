-- THE GREAT FORGE (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "GreatForge",
	Name = "THE GREAT FORGE",
	Tagline = "Where the hammers never rest",
	Order = 6,
	Home = { "BRAKKA" }, -- arcade: these fighters' home stage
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
		Sky = { { 20, 12, 12 }, { 48, 20, 16 }, { 96, 30, 20 }, { 170, 60, 24 }, { 240, 120, 40 }, { 30, 16, 14 } },
		Mid = { 40, 20, 18 },
		Floor = { { 70, 60, 60 }, { 250, 150, 50 }, { 36, 30, 30 } },
		Accent = { 250, 120, 40 },
		Backdrop = { 20, 12, 12 },
		Underfloor = { 24, 14, 12 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 16, Platforms = {} }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Sparks", Count = 20 },
	},
	Hazards = {},
}
