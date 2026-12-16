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

-- the six fighters, in DuelSheet.Fighters order (the user's drawings). Name and a one-line look for the
-- select screen; Accent tints their name plate and portrait frame. Every fighter moves the same for now.
DuelConfig.Roster = {
	{ Name = "SORU", Tag = "White storm, red headband", Accent = Color3.fromRGB(214, 58, 70) },
	{ Name = "AMANE", Tag = "Long black hair, gold sash", Accent = Color3.fromRGB(236, 186, 58) },
	{ Name = "HOKU", Tag = "Wild flame hair, blue gi", Accent = Color3.fromRGB(236, 110, 40) },
	{ Name = "MIRA", Tag = "Pink ponytail, teal sash", Accent = Color3.fromRGB(236, 120, 180) },
	{ Name = "TOMA", Tag = "Black spikes, orange gi", Accent = Color3.fromRGB(240, 140, 50) },
	{ Name = "ZURI", Tag = "Golden bun, red headband", Accent = Color3.fromRGB(70, 190, 180) },
}
DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

DuelConfig.LandTime = 0.1 -- how long the landing squat holds (DuelSheet's "land" animation)

return DuelConfig
