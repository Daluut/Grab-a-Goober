-- SUNWING SANCTUM (was SUNWING KEEP): painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "SunwingKeep",
	Name = "SUNWING SANCTUM",
	Tagline = "Palaces adrift above the clouds",
	Order = 8,
	Home = { "AUREL", "SEIRYU", "PIP" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/SunwingKeep.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 267, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 120, 170, 230 }, { 160, 200, 240 }, { 200, 224, 246 }, { 236, 240, 250 }, { 250, 246, 236 }, { 140, 160, 190 } },
		Mid = { 210, 214, 226 },
		Floor = { { 200, 196, 186 }, { 246, 240, 228 }, { 150, 146, 140 } },
		Accent = { 246, 196, 72 },
		Backdrop = { 120, 170, 230 },
		Underfloor = { 110, 120, 140 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/SunwingKeep_thumb.png (upload, then paste the id here)
	Music = 73572192808928,
	Ambience = 102639741977655, -- amb_SunwingKeep.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -8, Y = 6, W = 6 }, { X = 8, Y = 6, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 470, Y = 60, R = 22, Color = { 255, 250, 232 }, Halo = { 250, 240, 200 } },
		{ Kind = "Clouds", Layer = "Sky", Base = 150, Count = 4, R = 12, Color = { 255, 255, 255 }, T = 0.3, Seed = 12 },
		{ Kind = "Clouds", Layer = "Sky", Base = 172, Count = 10, R = 24, Color = { 222, 230, 248 }, Seed = 4, Z = 2 },
		{ Kind = "Blocks", Layer = "Mid", Min = 60, Max = 140, MinW = 18, MaxW = 28, Gap = { 50, 110 }, Color = { 168, 174, 200 }, Windows = { { 90, 100, 132 } }, Lit = 0.3, Flags = { 246, 196, 72 }, Seed = 7 },
		{ Kind = "Band", Layer = "Mid", Y = 172, H = 20, Color = { 150, 156, 182 } },
		{ Kind = "Blocks", Layer = "Mid", Base = 172, Min = 6, Max = 6, MinW = 8, MaxW = 8, Gap = { 6, 6 }, Color = { 150, 156, 182 }, Seed = 1 },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Flow", Color = { 240, 250, 255 }, Speed = 38, At = { { 42, 98, 18, 67 }, { 240, 183, 16, 33 }, { 556, 139, 18, 56 }, { 172, 167, 9, 44 } } },
		{ Kind = "Mist", Count = 3, Color = { 245, 248, 255 }, Y = 128, Speed = 6 },
		{ Kind = "Glow", Size = 7, Strength = 1, At = { { 148, 197 }, { 491, 197 } }, Color = { 255, 190, 70 } },
		{ Kind = "Glint", At = { { 56, 178 }, { 338, 156 }, { 384, 156 }, { 580, 178 } }, Color = { 255, 240, 180 } },
		{ Kind = "Petals", Tree = { 44, 72, 34 }, Count = 10, Colours = { { 150, 220, 230 }, { 230, 250, 255 } } },
	},
	-- until the painting is uploaded: the stage's previous hand-drawn art (uploaded), so nothing looks worse
	Before = {
		Art = {
			Atlas = 124064628613446,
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
			{ Kind = "Glint", At = { { 422, 51 }, { 482, 51 } }, Color = { 255, 248, 200 } },
			{ Kind = "Banners", At = { { 198, 63 }, { 342, 63 } }, H = 46, W = 9, Color = { 36, 66, 140 }, Trim = { 232, 196, 90 } },
			{ Kind = "Petals", Tree = { 288, 10, 280 }, Count = 10, Colours = { { 255, 255, 255 }, { 246, 220, 140 } } },
		},
		Thumb = 72834918869320,
	},
	Hazards = {},
}
