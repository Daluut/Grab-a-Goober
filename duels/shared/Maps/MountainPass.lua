-- MOUNTAIN PASS (atlas: assets/duels/maps/MountainPass.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "MountainPass",
	Name = "MOUNTAIN PASS",
	Tagline = "Cold dawn over the rope bridge",
	Order = 2,
	Home = { "HAYATE", "KAGE" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 111267528469669,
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
		Sky = { { 40, 52, 92 }, { 78, 96, 148 }, { 150, 160, 196 }, { 226, 196, 186 }, { 244, 222, 200 }, { 60, 66, 96 } },
		Mid = { 52, 60, 90 },
		Floor = { { 120, 96, 72 }, { 176, 150, 112 }, { 64, 52, 44 } },
		Accent = { 220, 70, 60 },
		Backdrop = { 40, 52, 92 },
		Underfloor = { 30, 32, 48 },
	},
	Preview = { Thumb = 71975687896063 },
	Music = 78527075277000,
	Ambience = 95175069991354, -- amb_MountainPass.ogg
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 15, Platforms = { { X = -6, Y = 5, W = 8 }, { X = 9, Y = 7.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 390, Y = 150, R = 20, Color = { 255, 238, 214 }, Halo = { 250, 200, 170 } },
		{ Kind = "Clouds", Layer = "Sky", Base = 118, Count = 5, R = 14, Color = { 246, 226, 214 }, T = 0.4 },
		{ Kind = "Ridge", Layer = "Sky", Height = 112, Freq = 0.018, Seed = 2, Color = { 104, 112, 156 }, Cap = { 232, 230, 242 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 70, Freq = 0.03, Seed = 7, Color = { 76, 84, 124 }, Cap = { 196, 200, 222 }, Z = 2 },
		{ Kind = "Ridge", Layer = "Mid", Height = 46, Freq = 0.025, Seed = 4, Color = { 52, 60, 90 } },
		{ Kind = "Trees", Layer = "Mid", Base = 188, Every = 34, H = 56, Color = { 34, 42, 64 }, Seed = 3 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Banners", At = { { 198, 99 }, { 374, 99 } }, H = 34, W = 7, Color = { 216, 74, 58 }, Trim = { 246, 226, 200 } },
		{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 514, 30 } } },
		{ Kind = "Snow", Count = 50 },
		{ Kind = "Mist", Count = 2, Color = { 220, 228, 246 }, Y = 22, Speed = 5 },
	},
	Hazards = {},
}
