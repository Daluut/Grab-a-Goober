-- THE SHATTERED REALM: a new painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "ShatteredRealm",
	Name = "THE SHATTERED REALM",
	Tagline = "Where the sky broke apart",
	Order = 12,
	Home = {}, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/ShatteredRealm.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 269, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 14, 8, 30 }, { 34, 18, 64 }, { 64, 30, 104 }, { 110, 56, 160 }, { 170, 110, 220 }, { 18, 10, 36 } },
		Mid = { 46, 36, 66 },
		Floor = { { 76, 70, 92 }, { 190, 120, 255 }, { 36, 30, 46 } },
		Accent = { 190, 110, 255 },
		Backdrop = { 14, 8, 30 },
		Underfloor = { 18, 12, 30 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/ShatteredRealm_thumb.png (upload, then paste the id here)
	Music = 133545357700305, -- the Crimson Battlefield track for now (an uploaded track of this game)
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 5 }, { X = 8, Y = 4.5, W = 5 }, { X = 0, Y = 9.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 340, Y = 80, R = 46, Color = { 180, 170, 220 }, Halo = { 110, 56, 160 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 20, Max = 50, MinW = 10, MaxW = 24, Gap = { 40, 120 }, Color = { 64, 50, 90 }, Seed = 5, Z = 1 },
		{ Kind = "Panels", Layer = "Mid", Every = 160, W = 18, Color = { 54, 44, 76 } },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Stars", Count = 20 },
		{ Kind = "Bolt", Every = 4, At = { { 144, 0, 167 }, { 522, 0, 211 }, { 278, 11, 122 }, { 600, 22, 167 } } },
		{ Kind = "Flash", Every = 8, Color = { 200, 140, 255 } },
		{ Kind = "Glow", Size = 7, Strength = 1, At = { { 28, 211 }, { 117, 222 }, { 522, 217 }, { 611, 211 } }, Color = { 200, 90, 255 }, Core = { 240, 200, 255 } },
		{ Kind = "Sparks", From = { { 28, 211 }, { 611, 211 } }, Count = 8, Color = { 230, 190, 255 } },
		{ Kind = "Glint", At = { { 67, 89 }, { 156, 172 }, { 591, 122 }, { 247, 102 } }, Color = { 230, 220, 255 } },
	},
	Hazards = {},
}
