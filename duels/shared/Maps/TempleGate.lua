-- BROKEN TEMPLE GATE (atlas: assets/duels/maps/TempleGate.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "TempleGate",
	Name = "BROKEN TEMPLE GATE",
	Tagline = "The bells still ring at sunset",
	Order = 5,
	Home = { "GANTO", "GRIMHOLD" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 111705874285843,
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
		Sky = { { 60, 30, 50 }, { 140, 60, 60 }, { 214, 110, 60 }, { 246, 170, 80 }, { 250, 210, 120 }, { 70, 40, 40 } },
		Mid = { 90, 44, 44 },
		Floor = { { 150, 110, 80 }, { 230, 190, 120 }, { 80, 56, 44 } },
		Accent = { 246, 196, 72 },
		Backdrop = { 60, 30, 50 },
		Underfloor = { 40, 24, 24 },
	},
	Preview = { Thumb = 84481008528493 },
	Music = 78792701159558,
	Ambience = 107625291864855, -- amb_TempleGate.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = 0, Y = 5, W = 10 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 288, Y = 150, R = 36, Color = { 255, 226, 140 }, Halo = { 250, 170, 90 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 62, Freq = 0.02, Seed = 5, Color = { 122, 58, 66 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 36, Freq = 0.035, Seed = 9, Color = { 92, 42, 52 }, Z = 2 },
		{ Kind = "Trees", Layer = "Mid", Every = 90, H = 60, Shape = "Round", Color = { 62, 30, 34 }, Seed = 3 },
		{ Kind = "Pagoda", Layer = "Mid", X = 96, W = 84, Tiers = 4, Color = { 72, 34, 36 }, Roof = { 48, 22, 26 }, Window = { 246, 196, 72 } },
		{ Kind = "Gate", Layer = "Mid", X = 430, W = 110, H = 118, Color = { 112, 40, 36 }, Roof = { 60, 26, 26 } },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glint", At = { { 478, 96 } }, Color = { 255, 236, 170 } },
		{ Kind = "Petals", Tree = { 56, 52, 34 }, Count = 12, Colours = { { 232, 90, 42 }, { 252, 160, 74 }, { 168, 42, 30 } } },
		{ Kind = "Glow", Size = 8, Strength = 1, At = { { 140, 158 } } },
		{ Kind = "Embers", Count = 10 },
		{ Kind = "Mist", Count = 2, Color = { 240, 210, 190 }, Y = 18, Speed = 5 },
	},
	Hazards = {},
}
