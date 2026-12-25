-- PRACTICE HALL (atlas: assets/duels/maps/PracticeHall.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "PracticeHall",
	Name = "PRACTICE HALL",
	Tagline = "Distance markers every two studs",
	Order = 99,
	Training = true, -- TRAINING only
	Home = {  }, -- arcade: these fighters' home stage
	Rulesets = { Training = true },
	Art = {
		Atlas = 112407631892140,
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
		Sky = { { 26, 28, 40 }, { 30, 32, 46 }, { 34, 36, 52 }, { 38, 40, 58 }, { 42, 44, 64 }, { 22, 24, 34 } },
		Mid = { 46, 48, 68 },
		Floor = { { 60, 62, 84 }, { 120, 124, 160 }, { 36, 38, 52 } },
		Accent = { 92, 232, 246 },
		Backdrop = { 26, 28, 40 },
		Underfloor = { 20, 20, 30 },
	},
	Preview = { Thumb = 90217383841383 },
	Music = 91333785072456,
	Ambience = 123709598120094, -- amb_PracticeHall.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Panels", Layer = "Sky", Every = 72, W = 8, Color = { 30, 32, 46 } },
		{ Kind = "Band", Layer = "Sky", Y = 120, H = 4, Color = { 50, 52, 74 } },
		{ Kind = "Band", Layer = "Mid", Y = 150, H = 42, Color = { 40, 42, 60 } },
		{ Kind = "Band", Layer = "Mid", Y = 150, H = 2, Color = { 92, 232, 246 }, T = 0.5 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glow", Size = 9, Strength = 0.8, At = { { 226, 169 }, { 364, 169 } } },
		{ Kind = "Grid", Every = 20 },
	},
	Hazards = {},
}
