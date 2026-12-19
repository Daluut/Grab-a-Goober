-- THE GREAT FORGE (atlas: assets/duels/maps/GreatForge.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "GreatForge",
	Name = "THE GREAT FORGE",
	Tagline = "Where the hammers never rest",
	Order = 6,
	Home = { "BRAKKA" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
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
	Palette = {
		Sky = { { 20, 12, 12 }, { 48, 20, 16 }, { 96, 30, 20 }, { 170, 60, 24 }, { 240, 120, 40 }, { 30, 16, 14 } },
		Mid = { 40, 20, 18 },
		Floor = { { 70, 60, 60 }, { 250, 150, 50 }, { 36, 30, 30 } },
		Accent = { 250, 120, 40 },
		Backdrop = { 20, 12, 12 },
		Underfloor = { 24, 14, 12 },
	},
	Preview = { Thumb = 106090158134320 },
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
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Flow", At = { { 108, 20, 5, 185 }, { 298, 20, 5, 185 }, { 468, 20, 5, 185 } }, Color = { 255, 240, 160 }, Speed = 40 },
		{ Kind = "Pulse", At = { { 52, 118, 56, 48 } }, Color = { 252, 120, 40 } },
		{ Kind = "Glow", Size = 14, Strength = 1, At = { { 80, 140 } } },
		{ Kind = "Sparks", From = { { 452, 147 }, { 460, 147 } }, Count = 14 },
		{ Kind = "Embers", Count = 12 },
		{ Kind = "Smoke", From = { { 80, 18 } }, Count = 8, Color = { 50, 36, 40 } },
	},
	Hazards = {},
}
