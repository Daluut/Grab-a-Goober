-- LANTERN SHRINE (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "LanternShrine",
	Name = "LANTERN SHRINE",
	Tagline = "Where the Last Lantern waits",
	Order = 1,
	Home = { "KAZE", "TESSHIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 138604221278123,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		Fore = { 576, 64, 448, 64 }, -- the foreground strip in front of the fighters (tools/fore_art.py)
		ForeTop = 16, -- floor image rows from its top edge to the strip's top (feet stand on FeetRow)
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 11, 10, 30 }, { 26, 22, 66 }, { 56, 33, 94 }, { 122, 44, 98 }, { 194, 69, 90 }, { 23, 14, 44 } },
		Mid = { 30, 18, 52 },
		Floor = { { 67, 61, 96 }, { 138, 132, 178 }, { 38, 34, 58 } },
		Accent = { 214, 52, 64 },
		Backdrop = { 11, 10, 30 },
		Underfloor = { 23, 14, 44 },
	},
	Preview = { Thumb = 105678292664320 },
	Music = 139816729769965,
	Ambience = 94912477006491, -- amb_LanternShrine.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 6 }, { X = 8, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 7 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Stars", Count = 14 },
		{ Kind = "Glow", Size = 9, Strength = 1, At = { { 150, 151 }, { 426, 151 } } }, -- stone lantern windows (MID pixels)
		{ Kind = "Glow", Size = 6, Strength = 0.7, At = { { 124, 93 }, { 152, 96 }, { 180, 89 }, { 397, 88 }, { 427, 94 }, { 456, 90 } } }, -- paper lanterns
		{ Kind = "Petals", Tree = { 526, 54, 34 }, Count = 12 }, -- cherry crown centre + radius (MID pixels)
		{ Kind = "Embers", From = { { 150, 151 }, { 426, 151 } }, Count = 6 },
	},
	Hazards = {},
}
