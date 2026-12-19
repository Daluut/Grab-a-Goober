-- HEARTFIRE FOUNDRY (was THE GREAT FORGE): painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "GreatForge",
	Name = "HEARTFIRE FOUNDRY",
	Tagline = "Where the lava never cools",
	Order = 6,
	Home = { "BRAKKA" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/GreatForge.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 269, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 20, 12, 12 }, { 48, 20, 16 }, { 96, 30, 20 }, { 170, 60, 24 }, { 240, 120, 40 }, { 30, 16, 14 } },
		Mid = { 40, 20, 18 },
		Floor = { { 70, 60, 60 }, { 250, 150, 50 }, { 36, 30, 30 } },
		Accent = { 250, 120, 40 },
		Backdrop = { 20, 12, 12 },
		Underfloor = { 24, 14, 12 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/GreatForge_thumb.png (upload, then paste the id here)
	Music = 86806746392993,
	Ambience = 100687324949280, -- amb_GreatForge.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 16, Platforms = {} }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Panels", Layer = "Sky", Every = 96, W = 10, Color = { 38, 18, 16 } },
		{ Kind = "Band", Layer = "Sky", Y = 18, H = 8, Color = { 32, 16, 14 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 70, Max = 150, MinW = 10, MaxW = 16, Gap = { 40, 80 }, Color = { 42, 20, 18 }, Seed = 6, Z = 1 },
		{ Kind = "Blocks", Layer = "Mid", Min = 40, Max = 72, MinW = 50, MaxW = 80, Gap = { 40, 70 }, Color = { 52, 26, 22 }, Windows = { { 255, 150, 50 }, { 255, 204, 96 } }, Lit = 0.6, Seed = 2 },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Flow", Color = { 255, 236, 140 }, Speed = 46, At = { { 91, 158, 16, 61 }, { 313, 162, 13, 40 }, { 398, 202, 16, 24 }, { 489, 211, 11, 16 } } },
		{ Kind = "Glow", Size = 11, Strength = 1, At = { { 222, 183 }, { 518, 191 } }, Color = { 255, 110, 30 } },
		{ Kind = "Glow", Size = 6, Strength = 0.9, At = { { 228, 141 }, { 520, 161 }, { 80, 180 }, { 558, 180 } }, Color = { 255, 140, 50 } },
		{ Kind = "Smoke", From = { { 167, 80 }, { 264, 131 }, { 547, 124 } }, Count = 12, Color = { 90, 76, 74 } },
		{ Kind = "Embers", From = { { 222, 183 }, { 518, 191 }, { 333, 222 } }, Count = 16 },
		{ Kind = "Sparks", From = { { 78, 228 }, { 556, 228 } }, Count = 6 },
	},
	-- until the painting is uploaded: the stage's previous hand-drawn art (uploaded), so nothing looks worse
	Before = {
		Art = {
			Atlas = 105215325522305,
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
			{ Kind = "Pulse", At = { { 52, 118, 56, 48 } }, Color = { 252, 120, 40 } },
			{ Kind = "Flow", At = { { 108, 20, 5, 185 }, { 298, 20, 5, 185 }, { 468, 20, 5, 185 } }, Color = { 255, 240, 160 }, Speed = 40 },
			{ Kind = "Glow", Size = 14, Strength = 1, At = { { 80, 140 } } },
			{ Kind = "Sparks", From = { { 452, 147 }, { 460, 147 } }, Count = 14 },
			{ Kind = "Embers", Count = 12 },
			{ Kind = "Smoke", From = { { 80, 18 } }, Count = 8, Color = { 50, 36, 40 } },
		},
		Thumb = 106090158134320,
	},
	Hazards = {},
}
