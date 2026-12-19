-- THE UNDERSHRINE (atlas: assets/duels/maps/Undershrine.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "Undershrine",
	Name = "THE UNDERSHRINE",
	Tagline = "Every lantern hides a wager",
	Order = 7,
	Home = { "VESPER", "MARLO" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 130551239968170,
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
		Sky = { { 16, 10, 18 }, { 36, 20, 34 }, { 60, 30, 48 }, { 96, 44, 56 }, { 140, 70, 56 }, { 24, 14, 22 } },
		Mid = { 40, 24, 36 },
		Floor = { { 80, 46, 40 }, { 200, 150, 80 }, { 40, 24, 24 } },
		Accent = { 240, 180, 80 },
		Backdrop = { 16, 10, 18 },
		Underfloor = { 18, 10, 14 },
	},
	Preview = { Thumb = 137355867406578 },
	Music = 135875507885396,
	Ambience = 98780672376514, -- amb_Undershrine.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -7, Y = 4, W = 5 }, { X = 7, Y = 4, W = 5 }, { X = -3, Y = 8.5, W = 4 }, { X = 3, Y = 8.5, W = 4 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Ridge", Layer = "Sky", Height = 50, Freq = 0.04, Seed = 6, Color = { 46, 26, 40 } },
		{ Kind = "Ridge", Layer = "Sky", Down = true, Height = 70, Freq = 0.07, Seed = 2, Color = { 20, 12, 20 }, Z = 2 },
		{ Kind = "Panels", Layer = "Mid", Every = 144, W = 14, Color = { 48, 28, 38 } },
		{ Kind = "Lanterns", Layer = "Mid", At = { { 100, 60 }, { 200, 50 }, { 288, 44 }, { 376, 50 }, { 476, 60 } }, Color = { 170, 70, 50 }, Rope = { 60, 34, 30 } },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glint", At = { { 472, 86 } }, Color = { 255, 250, 220 } },
		{ Kind = "Glow", Size = 6, Strength = 0.9, At = { { 181, 93 }, { 233, 103 }, { 287, 106 }, { 338, 102 }, { 390, 91 }, { 193, 128 }, { 255, 132 }, { 316, 132 }, { 378, 127 } } },
		{ Kind = "Fireflies", Count = 12 },
		{ Kind = "Mist", Count = 3, Color = { 140, 110, 190 }, Y = 16, Speed = 4 },
	},
	Hazards = {},
}
