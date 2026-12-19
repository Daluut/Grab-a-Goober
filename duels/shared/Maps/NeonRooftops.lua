-- NEON DOWNPOUR (was NEON ROOFTOPS): painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "NeonRooftops",
	Name = "NEON DOWNPOUR",
	Tagline = "Rain on the signs, and nobody sleeps",
	Order = 3,
	Home = { "VOLT", "NYX", "TINK" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/NeonRooftops.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 271, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 10, 12, 28 }, { 18, 22, 48 }, { 30, 30, 72 }, { 56, 30, 90 }, { 26, 60, 96 }, { 14, 16, 34 } },
		Mid = { 22, 24, 52 },
		Floor = { { 52, 56, 80 }, { 92, 240, 246 }, { 28, 30, 44 } },
		Accent = { 92, 232, 246 },
		Backdrop = { 10, 12, 28 },
		Underfloor = { 14, 14, 24 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/NeonRooftops_thumb.png (upload, then paste the id here)
	Music = 90465598985187,
	Ambience = 128784774243365, -- amb_NeonRooftops.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -9, Y = 5, W = 5 }, { X = 0, Y = 5, W = 5 }, { X = 9, Y = 5, W = 5 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 120, Y = 60, R = 14, Color = { 222, 228, 255 }, Halo = { 110, 100, 190 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 50, Max = 130, MinW = 16, MaxW = 34, Gap = { 0, 4 }, Color = { 32, 34, 74 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 }, { 246, 210, 120 } }, Lit = 0.18, Seed = 11, Z = 1 },
		{ Kind = "Blocks", Layer = "Mid", Min = 30, Max = 100, MinW = 26, MaxW = 60, Gap = { 6, 20 }, Color = { 20, 22, 48 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 } }, Lit = 0.12, Seed = 4 },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Rain", Count = 70 },
		{ Kind = "Splash", Count = 10 },
		{ Kind = "Pulse", Flicker = true, Color = { 255, 90, 200 }, At = { { 56, 126, 27, 24 }, { 63, 217, 16, 24 }, { 398, 217, 7, 27 } } },
		{ Kind = "Pulse", Color = { 90, 230, 255 }, At = { { 62, 170, 27, 36 }, { 211, 189, 9, 22 } } },
		{ Kind = "Pulse", Flicker = true, Color = { 255, 70, 80 }, At = { { 556, 153, 18, 44 } } },
		{ Kind = "Pulse", Color = { 255, 210, 90 }, At = { { 558, 213, 16, 36 }, { 452, 220, 7, 22 } } },
		{ Kind = "Blink", Layer = "Sky", At = { { 533, 47 }, { 300, 38 }, { 41, 98 }, { 459, 64 } } },
		{ Kind = "Train", Length = 16, Y = 94, Speed = 34, Gap = 7, Color = { 40, 40, 60 }, Light = { 255, 120, 200 } },
		{ Kind = "Glint", At = { { 98, 228 }, { 522, 228 } } },
	},
	-- until the painting is uploaded: the stage's previous hand-drawn art (uploaded), so nothing looks worse
	Before = {
		Art = {
			Atlas = 131772145281478,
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
		Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
			{ Kind = "Train", Y = 168, Length = 150, Speed = 70, Gap = 6, Color = { 40, 30, 70 }, Light = { 255, 226, 150 } },
			{ Kind = "Blink", Layer = "Sky", At = { { 50, 145 }, { 224, 121 }, { 261, 148 }, { 370, 146 }, { 476, 142 } }, Color = { 255, 60, 80 } },
			{ Kind = "Pulse", At = { { 149, 29, 28, 122 } }, Color = { 255, 90, 168 }, Flicker = true },
			{ Kind = "Pulse", At = { { 409, 49, 66, 36 } }, Color = { 90, 232, 246 } },
			{ Kind = "Blink", Layer = "Mid", At = { { 541, 18 } }, Color = { 255, 60, 80 } },
			{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 101, 88 }, { 125, 86 } } },
			{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 230, 84 }, { 275, 92 }, { 320, 92 }, { 365, 84 } }, Color = { 90, 232, 246 }, Core = { 210, 250, 255 } },
			{ Kind = "Rain", Count = 70 },
			{ Kind = "Splash", Count = 10, Color = { 170, 210, 255 } },
		},
		Thumb = 75930946641249,
	},
	Hazards = {},
}
