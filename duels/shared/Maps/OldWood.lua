-- THE VERDANT RUINS (was THE OLD WOOD): painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "OldWood",
	Name = "THE VERDANT RUINS",
	Tagline = "The forest took the temple back",
	Order = 4,
	Home = { "ODO", "LIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/OldWood.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 274, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 10, 24, 20 }, { 18, 44, 32 }, { 30, 70, 46 }, { 58, 104, 60 }, { 110, 150, 80 }, { 14, 26, 20 } },
		Mid = { 20, 40, 28 },
		Floor = { { 70, 52, 36 }, { 112, 150, 70 }, { 40, 30, 22 } },
		Accent = { 170, 230, 110 },
		Backdrop = { 10, 24, 20 },
		Underfloor = { 20, 16, 12 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/OldWood_thumb.png (upload, then paste the id here)
	Music = 135677487604263,
	Ambience = 96318573653839, -- amb_OldWood.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -7, Y = 4.5, W = 6 }, { X = 7, Y = 4.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 440, Y = 52, R = 26, Color = { 200, 232, 150 }, T = 0.45, Halo = { 150, 200, 110 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 92, Freq = 0.05, Seed = 3, Color = { 26, 58, 40 } },
		{ Kind = "Trees", Layer = "Sky", Every = 22, H = 72, Color = { 20, 46, 32 }, Seed = 2, Z = 2 },
		{ Kind = "Trees", Layer = "Mid", Every = 110, H = 120, Shape = "Round", Color = { 16, 34, 24 }, Trunk = { 44, 32, 24 }, Seed = 8 },
		{ Kind = "Band", Layer = "Mid", Y = 178, H = 14, Color = { 24, 46, 30 } },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Flow", Color = { 230, 250, 255 }, Speed = 34, At = { { 311, 98, 11, 56 }, { 351, 98, 11, 58 }, { 358, 169, 16, 40 } } },
		{ Kind = "Fireflies", Count = 24 },
		{ Kind = "Glow", Size = 5, Strength = 0.8, At = { { 67, 184 }, { 569, 184 } }, Color = { 255, 200, 110 } },
		{ Kind = "Glow", Size = 4, Strength = 0.8, At = { { 17, 217 }, { 91, 228 }, { 536, 228 }, { 622, 228 } }, Color = { 110, 230, 255 }, Core = { 200, 250, 255 } },
		{ Kind = "Mist", Count = 3, Color = { 220, 240, 235 }, Y = 137, Speed = 3 },
	},
	-- until the painting is uploaded: the stage's previous hand-drawn art (uploaded), so nothing looks worse
	Before = {
		Art = {
			Atlas = 127212752081630,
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
			{ Kind = "Glow", Size = 7, Strength = 0.9, At = { { 322, 163 } } },
			{ Kind = "Glow", Size = 4, Strength = 0.7, At = { { 96, 182 }, { 112, 184 }, { 462, 183 }, { 476, 180 }, { 220, 184 } }, Color = { 90, 232, 200 }, Core = { 200, 255, 240 } },
			{ Kind = "Petals", Tree = { 500, 10, 40 }, Count = 8, Colours = { { 110, 180, 90 }, { 170, 230, 110 } } },
			{ Kind = "Fireflies", Count = 22 },
			{ Kind = "Mist", Count = 3, Color = { 150, 200, 160 }, Y = 20, Speed = 4 },
		},
		Thumb = 92318553072698,
	},
	Hazards = {},
}
