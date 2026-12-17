-- SUNWING KEEP (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "SunwingKeep",
	Name = "SUNWING KEEP",
	Tagline = "Banners above the clouds",
	Order = 8,
	Home = { "AUREL", "SEIRYU", "PIP" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 0,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 120, 170, 230 }, { 160, 200, 240 }, { 200, 224, 246 }, { 236, 240, 250 }, { 250, 246, 236 }, { 140, 160, 190 } },
		Mid = { 210, 214, 226 },
		Floor = { { 200, 196, 186 }, { 246, 240, 228 }, { 150, 146, 140 } },
		Accent = { 246, 196, 72 },
		Backdrop = { 120, 170, 230 },
		Underfloor = { 110, 120, 140 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -8, Y = 6, W = 6 }, { X = 8, Y = 6, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Petals", Tree = { 288, 10, 280 }, Count = 10, Colours = { { 255, 255, 255 }, { 246, 220, 140 } } },
	},
	Hazards = {},
}
