-- CRIMSON BATTLEFIELD (atlas: assets/duels/maps/CrimsonBattlefield.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "CrimsonBattlefield",
	Name = "CRIMSON BATTLEFIELD",
	Tagline = "The war ended here. The duel did not.",
	Order = 9,
	Home = {}, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 0, -- YOU NEED TO UPLOAD assets/duels/maps/CrimsonBattlefield.png and paste its id here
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
		Sky = { { 20, 3, 6 }, { 58, 8, 14 }, { 116, 22, 18 }, { 184, 50, 24 }, { 232, 116, 46 }, { 30, 6, 8 } },
		Mid = { 46, 26, 30 },
		Floor = { { 74, 42, 38 }, { 232, 116, 46 }, { 50, 26, 22 } },
		Accent = { 255, 120, 60 },
		Backdrop = { 20, 3, 6 },
		Underfloor = { 14, 6, 6 },
	},
	Preview = { Thumb = 0 }, -- YOU NEED TO UPLOAD assets/duels/maps/CrimsonBattlefield_thumb.png (0 = drawn from the stage)
	Music = 0, -- YOU NEED TO UPLOAD assets/duels/audio/music/stage_CrimsonBattlefield.ogg (0 = silent)
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -6, Y = 4.5, W = 6 }, { X = 6, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 5 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 372, Y = 176, R = 46, Color = { 255, 196, 110 }, Halo = { 216, 90, 38 } },
		{ Kind = "Band", Layer = "Sky", Y = 150, H = 2, Color = { 90, 20, 16 } },
		{ Kind = "Band", Layer = "Sky", Y = 186, H = 2, Color = { 90, 20, 16 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 30, Max = 80, MinW = 14, MaxW = 26, Gap = { 20, 90 }, Color = { 42, 8, 12 }, Seed = 9, Z = 1 },
		{ Kind = "Ridge", Layer = "Sky", Base = 222, Height = 8, Freq = 0.05, Seed = 4, Color = { 30, 6, 8 }, Z = 2 },
		{ Kind = "Blocks", Layer = "Mid", Min = 60, Max = 140, MinW = 20, MaxW = 44, Gap = { 60, 140 }, Color = { 46, 26, 30 }, Seed = 3 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Banners", At = { { 32, 37 } }, H = 28, W = 8, Color = { 168, 38, 44 }, Trim = { 40, 20, 24 } },
		{ Kind = "Glow", Size = 12, Strength = 1, At = { { 214, 177 } }, Color = { 255, 110, 40 } },
		{ Kind = "Glint", At = { { 335, 60 } }, Color = { 255, 236, 200 } },
		{ Kind = "Glow", Size = 9, Strength = 0.9, At = { { 560, 181 } }, Color = { 255, 110, 40 } },
		{ Kind = "Smoke", From = { { 214, 159 }, { 560, 167 } }, Count = 14, Color = { 60, 30, 34 } },
		{ Kind = "Embers", Count = 18 },
		{ Kind = "Snow", Count = 26, Color = { 120, 100, 100 } },
		{ Kind = "Mist", Count = 3, Color = { 120, 30, 30 }, Y = 26, Speed = 7 },
		{ Kind = "Flash", Every = 9, Color = { 255, 120, 80 } },
	},
	Hazards = {},
}
