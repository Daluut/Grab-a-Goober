-- MOUNTAIN PASS (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "MountainPass",
	Name = "MOUNTAIN PASS",
	Tagline = "Cold dawn over the rope bridge",
	Order = 2,
	Home = { "HAYATE", "KAGE" }, -- arcade: these fighters' home stage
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
		Sky = { { 40, 52, 92 }, { 78, 96, 148 }, { 150, 160, 196 }, { 226, 196, 186 }, { 244, 222, 200 }, { 60, 66, 96 } },
		Mid = { 52, 60, 90 },
		Floor = { { 120, 96, 72 }, { 176, 150, 112 }, { 64, 52, 44 } },
		Accent = { 220, 70, 60 },
		Backdrop = { 40, 52, 92 },
		Underfloor = { 30, 32, 48 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 15, Platforms = { { X = -6, Y = 5, W = 8 }, { X = 9, Y = 7.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Snow", Count = 40 },
	},
	Hazards = {},
}
