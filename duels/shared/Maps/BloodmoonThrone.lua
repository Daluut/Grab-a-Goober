-- BLOODMOON THRONE: a new painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "BloodmoonThrone",
	Name = "BLOODMOON THRONE",
	Tagline = "The throne is empty. Take it.",
	Order = 10,
	Home = {}, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/BloodmoonThrone.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 271, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 18, 8, 12 }, { 40, 14, 22 }, { 86, 22, 30 }, { 150, 34, 40 }, { 210, 60, 56 }, { 24, 10, 14 } },
		Mid = { 44, 34, 42 },
		Floor = { { 96, 88, 96 }, { 170, 40, 44 }, { 40, 34, 40 } },
		Accent = { 230, 50, 60 },
		Backdrop = { 18, 8, 12 },
		Underfloor = { 20, 16, 20 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/BloodmoonThrone_thumb.png (upload, then paste the id here)
	Music = 133545357700305, -- the Crimson Battlefield track for now (an uploaded track of this game)
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -7, Y = 4.5, W = 6 }, { X = 7, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 288, Y = 90, R = 40, Color = { 210, 50, 56 }, Halo = { 120, 24, 30 } },
		{ Kind = "Panels", Layer = "Sky", Every = 96, W = 18, Color = { 52, 44, 54 } },
		{ Kind = "Panels", Layer = "Mid", Every = 120, W = 22, Color = { 44, 34, 42 } },
		{ Kind = "Lanterns", Layer = "Mid", At = { { 60, 80 }, { 150, 60 }, { 426, 60 }, { 516, 80 } }, Color = { 255, 190, 90 }, Rope = { 40, 30, 30 } },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Glow", Size = 5, Strength = 1, At = { { 139, 80 }, { 167, 71 }, { 186, 80 }, { 456, 80 }, { 478, 71 }, { 506, 80 } } },
		{ Kind = "Glow", Size = 5, Strength = 1, At = { { 28, 183 }, { 42, 176 }, { 56, 183 }, { 584, 183 }, { 598, 176 }, { 612, 183 }, { 217, 198 }, { 420, 198 } } },
		{ Kind = "Embers", From = { { 167, 71 }, { 478, 71 }, { 42, 176 }, { 598, 176 } }, Count = 8 },
		{ Kind = "Snow", Count = 18, Color = { 140, 110, 110 } },
		{ Kind = "Flash", Every = 11, Color = { 255, 70, 70 } },
	},
	Hazards = {},
}
