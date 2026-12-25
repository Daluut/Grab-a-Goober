--[[
	FX CONFIG  (ReplicatedStorage.Duels.FxConfig)   every number and look of the fight's pixel effects (drawn by
	client/Fx, HitFx, MoveFx; pooled by client/FxPool). Looks only: nothing here changes a hit.

	Hits[kind]   what a hit of that kind draws at the point of contact: a small core in front (the first layer's shape), and
	             the layers behind the fighters, big enough to flare out round them:
	    Layers = { { shape, colour, scale, fps }, ... }   colour: "Own" (the attacker's colour or hit-spark item) or an rgb
	    Bits { count, speed }   flying pixels   Sound (DuelConfig.Sfx)   Text (damage number: Scale, Color)
	    Mirror = true turns the shape toward the attacker's side
	Trails[style]   the weapon's own smear (PixelFx.Trail): Thick (x), Bands { period, gap } (rakes / twin blades), Wave (art
	    pixels the edge zigzags), Dash (gaps along the arc), Rag (chewed inner edge), Pale (white-hot)
	Fighters[name]  { Trail, Mote = { rgb, count, gravity }, Heavy = true (cracks the floor when landing) }
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE, GOLD, CYAN, RED, DUST = rgb(255, 255, 255), rgb(246, 196, 72), rgb(92, 232, 246), rgb(226, 48, 60), rgb(200, 190, 175)

return {
	CoreDepth = 0.65, -- a hit's small core, just in front of them at the point of contact (inside the bodies, not on their edges)
	Depth = 0.35, -- studs in front of the stage: over the floor, BEHIND the fighters (they are at 0.6)
	TopDepth = 0.7, -- damage numbers: over everything
	Pool = { Boards = 14, Cells = 170, BigBoards = 4, BigCells = 300, Bits = 60, Numbers = 6, NumberCells = 70, Ghosts = 8, PerFrame = 30 }, -- made before the first fight, PerFrame instances a frame
	Hits = {
		Light = { Layers = { { "HitLight", "Own", 1, 26 } }, Bits = { 4, 12 }, Sound = "HitLight", Text = { Scale = 2, Color = WHITE } },
		Heavy = { Layers = { { "HitHeavy", "Own", 1, 20 }, { "RingBig", "Own", 1, 22 } }, Bits = { 9, 20 }, Sound = "HitHeavy", Text = { Scale = 3, Color = GOLD } },
		Counter = { Layers = { { "HitCounter", RED, 1, 16 }, { "HitHeavy", "Own", 1, 20 } }, Bits = { 12, 22 }, Sound = "CounterHit", Text = { Scale = 3, Color = RED } },
		Block = { Layers = { { "HitBlock", CYAN, 1, 24 } }, Bits = { 3, 9 }, Sound = "Block", Mirror = true, Text = { Scale = 1, Color = CYAN } },
		Perfect = { Layers = { { "HitPerfect", WHITE, 1, 14 }, { "RingBig", CYAN, 1, 20 } }, Bits = { 10, 16 }, Sound = "Parry", Mirror = true },
		Grab = { Layers = { { "HitGrab", GOLD, 1, 16 } }, Bits = { 5, 8 }, Sound = "Throw" },
	},
	HeavyFrom = 9, -- this much damage draws the Heavy hit
	ContactAhead = 0.9, -- studs from the victim's middle toward the attacker: where the blow lands
	-- the camera shake: art pixels, from the damage (Settings: SCREEN SHAKE scales it, REDUCE MOTION stops it)
	Shake = { PerDamage = 0.22, Min = 1, Max = 5, Time = 0.12, TimePer = 0.012, Block = 1, Counter = 5 },
	Number = { Life = 0.75, Rise = 5, Fall = 9, Up = 3.4, Blink = 0.18 },
	Combo = { [5] = "Combo", [10] = "Combo", [15] = "Combo", [20] = "Combo", Pitch = 0.08, Bits = 8 }, -- the callouts' sound, higher each time
	Trails = {
		Claw = { Bands = { 1.75, 0.7 } },
		Volt = { Wave = 1.6 },
		Fist = { Dash = { 24, 0.62 }, Thick = 1.15 },
		Staff = { Thick = 0.7, Rag = true },
		Cleaver = { Thick = 1.55 },
		Scroll = { Dash = { 15, 0.72 }, Thick = 0.9 },
		Flame = { Rag = true, Wave = 1.1, Thick = 1.2 },
		Glove = { Dash = { 9, 0.6 }, Thick = 0.8 },
		Ice = { Wave = 1, Pale = true },
		Charm = { Dash = { 20, 0.5 }, Thick = 0.75 },
		Thread = { Thick = 0.7, Bands = { 2.2, 1.5 } },
		Piston = { Thick = 1.35, Dash = { 35, 0.8 } },
		Sword = { Thick = 1.1, Pale = true },
		Ink = { Rag = true, Thick = 1.35 },
		Hammer = { Thick = 1.8, Rag = true },
		Iai = { Thick = 0.42, Pale = true },
		Twin = { Bands = { 2.6, 1.2 }, Thick = 1.1 },
		Knives = { Thick = 0.5, Dash = { 12, 0.7 } },
	},
	Fighters = {
		KODI = { Trail = "Claw", Mote = { rgb(150, 222, 255), 2, 20 }, Heavy = true },
		VOLT = { Trail = "Volt", Mote = { rgb(110, 226, 255), 3, 0 }, Heavy = true },
		GANTO = { Trail = "Fist", Mote = { GOLD, 2, 10 } },
		ODO = { Trail = "Staff", Mote = { rgb(112, 196, 84), 2, 6 } },
		BRAKKA = { Trail = "Cleaver", Mote = { rgb(214, 222, 236), 2, 30 }, Heavy = true },
		SEIRYU = { Trail = "Scroll", Mote = { rgb(230, 224, 200), 2, 4 } },
		MARLO = { Trail = "Flame", Mote = { rgb(255, 168, 62), 3, -14 } },
		NYX = { Trail = "Glove", Mote = { rgb(110, 226, 255), 2, 0 } },
		RIME = { Trail = "Ice", Mote = { rgb(190, 236, 255), 3, 14 } },
		SUMI = { Trail = "Thread", Mote = { GOLD, 2, 4 } },
		TINK = { Trail = "Piston", Mote = { rgb(246, 136, 58), 3, 24 } },
		AUREL = { Trail = "Sword", Mote = { GOLD, 2, -6 } },
		PIP = { Trail = "Ink", Mote = { rgb(96, 62, 150), 3, 34 } },
		GRIMHOLD = { Trail = "Hammer", Mote = { rgb(176, 120, 70), 3, 40 }, Heavy = true },
		TESSHIN = { Trail = "Iai", Mote = { RED, 1, 4 } },
		KAGE = { Trail = "Twin", Mote = { rgb(132, 72, 196), 2, -8 } },
		VESPER = { Trail = "Knives", Mote = { rgb(214, 222, 236), 1, 0 } },
	},
	-- bodies that are nobody's (client/Partner): the second body stands Ahead studs in front until someone is caught; the
	-- giant hand hangs Lift studs up at HandScale times a fighter's pixels, opens for Open seconds and drops in Fall
	Partner = { Ahead = 5.2, Depth = 0.55, Glints = 10, HandScale = 2, HandDepth = 0.64, Lift = 4, Open = 0.1, Fall = 0.1 },
	Squash = { HandPress = { Time = 0.42, H = 0.34, W = 1.35 } }, -- UltLook -> squashed flat: how low, how wide, and back up over Time
	Move = {
		Dust = DUST,
		Dash = { "DashDust", 1, 18 }, Jump = { "JumpDust", 1, 18 }, Land = { "LandRing", 1, 20 }, HardLand = { "LandRing", 2, 16 },
		LandFrom = 8, HardFrom = 26, -- falling speeds: a landing shows; a heavy fighter cracks the floor
		Crack = { "Crack", rgb(120, 104, 110), 2, 12 }, CrackShake = 2,
		Ghost = { Count = 3, Every = 0.06, Life = 0.22, Clear = 0.35 }, -- the dodge's afterimages
	},
	Scrap = { Each = 4, From = 5, Size = 4, Life = 0.24 }, -- SCRAP TITAN: pieces each beat, from how far, seconds to arrive
	Shot = { Every = 0.045, Life = 0.28, Size = 2, Drift = 1.5 }, -- a projectile's trail: a pixel each Every seconds
	Thread = { Step = 0.3, Size = 2, Life = 0.34, Most = 12 }, -- a string behind a projectile: a pixel each Step studs, seconds it stays
	-- the arena answers: seconds, and how strong
	Arena = { Sway = 1.4, SwayPx = 2, Heavy = 0.6, Ko = 1, Ult = 1, UltEmbers = 18, EmberTime = 3.2 },
}
