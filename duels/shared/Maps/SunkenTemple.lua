-- THE SUNKEN TEMPLE: a new painted stage, the user's painting (tools/painted_maps.py); Scenery is the stand-in while Atlas is 0
return {
	Id = "SunkenTemple",
	Name = "THE SUNKEN TEMPLE",
	Tagline = "Something old still circles below",
	Order = 11,
	Home = {}, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = { -- PAINTED (tools/painted_maps.py): the user's painting 640 x 360 art pixels, one picture
		Atlas = 0, -- assets/duels/maps/SunkenTemple.png (upload, then paste the id here)
		Painted = true,
		Sky = { 0, 0, 640, 360 }, -- the whole painting (far back); Effects are pinned to its pixels
		Mid = { 0, 0, 640, 360 }, -- (painted: the middle layer is the effects canvas, no image)
		Floor = { 0, 360, 640, 64 }, -- the walk surface cut from the painting, on the fighters' plane
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 269, -- painting rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 8, 30, 52 }, { 14, 52, 84 }, { 22, 82, 118 }, { 40, 120, 150 }, { 90, 170, 190 }, { 10, 36, 56 } },
		Mid = { 20, 58, 80 },
		Floor = { { 70, 104, 110 }, { 110, 220, 230 }, { 30, 52, 60 } },
		Accent = { 80, 230, 255 },
		Backdrop = { 8, 30, 52 },
		Underfloor = { 10, 24, 36 },
	},
	Preview = { Thumb = 0 }, -- assets/duels/maps/SunkenTemple_thumb.png (upload, then paste the id here)
	Music = 135875507885396, -- the Undershrine track for now (an uploaded track of this game)
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -7, Y = 4, W = 5 }, { X = 7, Y = 4, W = 5 }, { X = 0, Y = 8.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Band", Layer = "Sky", Y = 40, H = 3, Color = { 40, 120, 150 } },
		{ Kind = "Ridge", Layer = "Sky", Base = 222, Height = 40, Freq = 0.05, Seed = 7, Color = { 14, 52, 84 }, Z = 2 },
		{ Kind = "Panels", Layer = "Mid", Every = 110, W = 16, Color = { 30, 70, 90 } },
	},
	Effects = { -- painted-stage effects (positions are the painting's pixels)
		{ Kind = "Glow", Size = 8, Strength = 1, At = { { 244, 202 }, { 396, 202 } }, Color = { 40, 200, 255 }, Core = { 190, 250, 255 } },
		{ Kind = "Bubbles", From = { { 244, 198 }, { 396, 198 }, { 122, 278 }, { 522, 278 }, { 44, 311 } }, Count = 22 },
		{ Kind = "School", Y = 172, Speed = 14, Count = 12 },
		{ Kind = "School", Y = 67, Speed = 8, Count = 8, Color = { 110, 170, 190 } },
		{ Kind = "Fireflies", Count = 10 },
	},
	Hazards = {},
}
