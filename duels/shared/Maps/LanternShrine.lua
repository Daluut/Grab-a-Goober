-- MOONLIT SHRINE (was LANTERN SHRINE): painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "LanternShrine",
	Name = "MOONLIT SHRINE",
	Tagline = "The Last Lantern burns under a full moon",
	Order = 1,
	Home = { "KODI", "TESSHIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/LanternShrine.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 274, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 11, 10, 30 }, { 26, 22, 66 }, { 56, 33, 94 }, { 122, 44, 98 }, { 194, 69, 90 }, { 23, 14, 44 } },
		Mid = { 30, 18, 52 },
		Floor = { { 67, 61, 96 }, { 138, 132, 178 }, { 38, 34, 58 } },
		Accent = { 214, 52, 64 },
		Backdrop = { 11, 10, 30 },
		Underfloor = { 23, 14, 44 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/LanternShrine_thumb.png (upload, then paste the id here)
	Music = 139816729769965,
	Ambience = 94912477006491, -- amb_LanternShrine.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 6 }, { X = 8, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 7 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Stars", Count = 16 },
		{ Kind = "Glow", Size = 9, Strength = 1, At = { { 58, 192 }, { 573, 192 } } },
		{ Kind = "Glow", Size = 7, Strength = 0.9, At = { { 144, 159 }, { 240, 181 }, { 313, 183 }, { 361, 169 } } },
		{ Kind = "Glow", Size = 5, Strength = 0.8, At = { { 189, 206 }, { 383, 206 } } },
		{ Kind = "Petals", Tree = { 44, 117, 44 }, Count = 12 },
		{ Kind = "Petals", Tree = { 580, 122, 48 }, Count = 12 },
		{ Kind = "Embers", From = { { 58, 192 }, { 573, 192 } }, Count = 6 },
		{ Kind = "Mist", Count = 2, Color = { 200, 180, 230 }, Y = 107, Speed = 4 },
	},
	-- until the painting is uploaded: the stage's previous hand-drawn art (uploaded), so nothing looks worse
	Before = {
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
		Effects = {
			{ Kind = "Stars", Count = 14 },
			{ Kind = "Glow", Size = 9, Strength = 1, At = { { 150, 151 }, { 426, 151 } } }, -- stone lantern windows (MID pixels)
			{ Kind = "Glow", Size = 6, Strength = 0.7, At = { { 124, 93 }, { 152, 96 }, { 180, 89 }, { 397, 88 }, { 427, 94 }, { 456, 90 } } }, -- paper lanterns
			{ Kind = "Petals", Tree = { 526, 54, 34 }, Count = 12 }, -- cherry crown centre + radius (MID pixels)
			{ Kind = "Embers", From = { { 150, 151 }, { 426, 151 } }, Count = 6 },
		},
		Thumb = 105678292664320,
	},
	Hazards = {},
}
