--[[
	DUEL CONFIG  (ReplicatedStorage.Duels.DuelConfig)
	Every number the duel mode runs on. Art is drawn on one grid: 1 art pixel = 0.1 stud, for the fighters
	and the arena alike, so both share the same pixel size on screen.
]]
local DuelConfig = {}

DuelConfig.Pixel = 0.1 -- studs per art pixel

-- Asset ids. Upload assets/duels/arena.png and paste its id into Arena.
-- Sheets: assets/duels/fighters_1.png and fighters_2.png (the user's six fighters, animated by
-- tools/duel_fighters.py), indexed by DuelSheet's Sheet number.
DuelConfig.Art = {
	Arena = 137449630362939,
	Sheets = { 112510411823555, 135143431231412 },
}

-- The arena: "Lantern Shrine". Rects are { x, y, w, h } in arena.png (tools/arena_art.py prints them).
DuelConfig.Arena = {
	Name = "Lantern Shrine",
	HalfWidth = 19, -- invisible walls at x = +-HalfWidth (fighters' centres stop this far from them)
	FloorY = 0, -- feet stand on y = 0
	Spawns = { -7, 7 }, -- x for slot 1 (left) and slot 2 (right)
	KillY = -20, -- fell out somehow: put back on a spawn
	Sky = { 0, 0, 576, 256 },
	Mid = { 0, 256, 576, 192 },
	Floor = { 0, 448, 576, 64 },
	Cloud = { 576, 0, 448, 40 },
	Fog = { 576, 40, 448, 24 },
	FeetRow = 9, -- the row of the floor image feet stand on
	SkyTop = 195, -- sky image rows above the floor image's top edge
	-- light sources in MID image pixels: stone lantern windows, paper lanterns
	StoneLights = { { 150, 151 }, { 426, 151 } },
	PaperLights = { { 124, 93 }, { 152, 96 }, { 180, 89 }, { 397, 88 }, { 427, 94 }, { 456, 90 } },
	PetalTree = { 526, 54, 34 }, -- cherry crown centre + radius (MID pixels): petals fall from here
	Moon = { 404, 64 },
}

-- Movement. Gravity and jump are tuned for a short, snappy hop (about 4.4 studs, 0.37 s up).
DuelConfig.Move = {
	WalkSpeed = 12,
	Gravity = 260,
	JumpHeight = 4.4,
	JumpCut = 0.45, -- releasing Space while rising keeps this much of the upward speed (short hops)
	CoyoteTime = 0.08, -- a jump pressed just after walking off an edge still counts
	JumpBuffer = 0.12, -- a jump pressed just before landing fires on landing
	RootSize = Vector3.new(2, 2, 1),
	HipHeight = 1.6, -- root centre sits HipHeight + RootSize.Y/2 above the feet
}
function DuelConfig.JumpPower()
	return math.sqrt(2 * DuelConfig.Move.Gravity * DuelConfig.Move.JumpHeight)
end
function DuelConfig.RootHeight()
	return DuelConfig.Move.HipHeight + DuelConfig.Move.RootSize.Y / 2
end

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- studs visible top to bottom (243 art pixels: classic 16-bit height)
	FieldOfView = 30,
	FloorAt = 0.22,
}

-- The roster, in DuelSheet.Fighters order (the user's own drawings). Title, Style and Bio fill the select
-- screen's info panel; Accent tints their portrait frame, aura and name. Every fighter moves the same until
-- combat (Phase B) gives them their own numbers, so the panel shows no stat bars yet.
-- Slots past the drawn fighters are shown locked until their art is drawn.
DuelConfig.Roster = {
	{ Name = "SORU", Title = "The White Storm", Style = "Open-hand karate", Bio = "Fights grinning. The red headband never comes off.", Accent = Color3.fromRGB(214, 58, 70) },
	{ Name = "AMANE", Title = "Silent Crane", Style = "Crane-form kung fu", Bio = "Calm until the first hit lands. Then calmer.", Accent = Color3.fromRGB(236, 186, 58) },
	{ Name = "HOKU", Title = "Wildfire", Style = "Street brawling", Bio = "Charges first, thinks somewhere in mid-air.", Accent = Color3.fromRGB(236, 110, 40) },
	{ Name = "MIRA", Title = "Pink Gale", Style = "Kickboxing", Bio = "Fastest feet in the shrine, and she knows it.", Accent = Color3.fromRGB(236, 120, 180) },
	{ Name = "TOMA", Title = "Ember Counter", Style = "Counter-striking", Bio = "Waits for you to miss. You will.", Accent = Color3.fromRGB(240, 140, 50) },
	{ Name = "ZURI", Title = "Golden Knot", Style = "Balanced karate", Bio = "Trains at dawn, wins by dusk.", Accent = Color3.fromRGB(70, 190, 180) },
}
DuelConfig.RosterSlots = 12 -- the select grid is 4 x 3; slots without a fighter show as locked

-- interface sounds (assets/duels/sfx/*.wav, made by tools/ui_sfx.py). 0 = not uploaded yet: silent
DuelConfig.Sfx = { Hover = 0, Move = 0, Select = 0, Confirm = 0, Locked = 0, Wipe = 0, Back = 0 }

-- interface colours (pixel UI)
DuelConfig.Ui = {
	Ink = Color3.fromRGB(14, 13, 20), -- black
	Coal = Color3.fromRGB(30, 29, 38), -- deep charcoal
	Navy = Color3.fromRGB(18, 24, 52),
	Plum = Color3.fromRGB(58, 42, 82), -- muted purple
	Blue = Color3.fromRGB(46, 110, 236), -- electric blue
	Cyan = Color3.fromRGB(92, 232, 246),
	Red = Color3.fromRGB(214, 52, 64),
	Gold = Color3.fromRGB(246, 196, 72),
	Paper = Color3.fromRGB(240, 236, 226),
	Dim = Color3.fromRGB(126, 122, 150),
}
DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

DuelConfig.LandTime = 0.1 -- how long the landing squat holds (DuelSheet's "land" animation)

return DuelConfig
