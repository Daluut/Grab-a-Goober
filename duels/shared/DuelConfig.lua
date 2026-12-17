--[[
	DUEL CONFIG  (ReplicatedStorage.Duels.DuelConfig)
	Every number the duel mode runs on. Art is drawn on one grid: 1 art pixel = 0.1 stud, for the fighters
	and the arena alike, so both share the same pixel size on screen.
]]
local DuelConfig = {}

DuelConfig.Pixel = 0.1 -- studs per art pixel

-- Uploaded images (Creator Hub > Development Items > Decals: upload the png, copy the asset id). 0 = not yet.
--   Arena     assets/duels/arena.png
--   Sheets    assets/duels/fighters_1.png .. fighters_9.png   (in-game frames from the user's 17 animation sheets,
--             2 fighters per sheet, built by tools/duel_fighters.py; index = DuelSheet's Sheet number)
--   Showcase  assets/duels/showcase.png                         (detailed select / menu art)
DuelConfig.Art = {
	Arena = 137449630362939,
	Sheets = { 70961089873248, 110190173240939, 88052932754086, 137968052778805, 123834079427262, 102690068234332, 131191970838294, 116685408798442, 83953128625170 },
	Showcase = 0, -- re-upload assets/duels/showcase.png (new layout) and paste its id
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

-- Combat (phase B). The server decides every hit; clients only ask ("Attack", "Block", "Dodge") and draw.
-- Attack timings line up with the sheets' strike row: 2 wind-up frames, the impact frame, 3 recovery frames.
DuelConfig.Combat = {
	MaxHealth = 100,
	Attack = {
		Damage = 8,
		Startup = 0.125, -- wind-up before the hit can land (attack frames 1-2)
		Active = 0.07, -- the impact frame: the hit lands in this window
		Recovery = 0.2, -- follow-through: can't act again until it ends
		Reach = 3.6, -- studs in front of the attacker's centre
		Height = 3.6, -- how far above or below the attacker the opponent can be and still be hit
		HitStun = 0.34, -- the victim can't act for this long
		Knock = 9, -- knockback speed, studs/s
		KoKnock = 16, -- the finishing hit sends them flying
	},
	Block = {
		Chip = 0.2, -- blocked hits still do this share of the damage
		Stun = 0.16,
		Push = 5,
	},
	Dodge = {
		Time = 0.28, -- the whole dash
		Invuln = 0.24, -- attacks pass through for this long
		Speed = 26,
		Cooldown = 0.75, -- from the start of one dodge to the next
	},
	KoTime = 3.2, -- the loser stays down this long, then both are set back up (round flow arrives in phase D)
	VictoryDelay = 0.6, -- the winner celebrates this long after the KO
	Lag = 0.25, -- how old a client's timestamp may be (network delay) before the server uses its own time
}
function DuelConfig.AttackTime()
	local A = DuelConfig.Combat.Attack
	return A.Startup + A.Active + A.Recovery
end
-- one clock every machine agrees on, for when actions started
function DuelConfig.Now()
	return workspace:GetServerTimeNow()
end

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- studs visible top to bottom (243 art pixels: classic 16-bit height)
	FieldOfView = 30,
	FloorAt = 0.22,
}

-- The roster, in DuelSheet.Fighters order (the user's own character drawings, cut by tools/cut_roster.py).
-- Title, Style and Bio fill the select screen's info panel; Accent tints their portrait frame, aura and name.
-- Every fighter moves the same until combat (Phase B) gives them their own numbers, so no stat bars yet.
-- Slots past the drawn fighters are shown locked until their art exists.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
DuelConfig.Roster = {
	{ Name = "KAZE", Title = "Wandering Staff", Style = "Staff fighting", Bio = "Walked every road in the valley. Never put the staff down.", Accent = rgb(214, 58, 64) },
	{ Name = "VOLT", Title = "Steel Visor", Style = "Armoured striking", Bio = "Reads your next move on the visor before you make it.", Accent = rgb(80, 200, 240) },
	{ Name = "GANTO", Title = "Iron Prayer", Style = "Temple boxing", Bio = "Counts his beads between rounds. Counts your teeth during them.", Accent = rgb(232, 176, 60) },
	{ Name = "ODO", Title = "Forest Warden", Style = "Hooked-staff tricks", Bio = "Talks to trees. They talk back about you.", Accent = rgb(120, 170, 70) },
	{ Name = "BRAKKA", Title = "Fur and Iron", Style = "Great cleaver", Bio = "Carries the cleaver his grandmother forged. Swings it like her too.", Accent = rgb(236, 112, 40) },
	{ Name = "SEIRYU", Title = "Silver Sage", Style = "Scroll arts", Bio = "Old scrolls, older patience.", Accent = rgb(170, 160, 230) },
	{ Name = "MARLO", Title = "Lantern Runner", Style = "Street scrapping", Bio = "Lost his map. Found a fight instead.", Accent = rgb(60, 130, 220) },
	{ Name = "NYX", Title = "Night Signal", Style = "Gadget glove", Bio = "Headphones on, world off.", Accent = rgb(150, 90, 230) },
	{ Name = "HAYATE", Title = "Glaive of the Pass", Style = "Polearm", Bio = "Guards the mountain pass. Lets nobody through twice.", Accent = rgb(200, 200, 210) },
	{ Name = "LIN", Title = "Charm Keeper", Style = "Talisman palm", Bio = "Her charms ring before trouble arrives.", Accent = rgb(80, 180, 120) },
	{ Name = "TINK", Title = "Spark Wrench", Style = "Gauntlet brawling", Bio = "Built his own gauntlets. Rebuilt them twice since.", Accent = rgb(200, 130, 60) },
	{ Name = "AUREL", Title = "Sunwing Knight", Style = "Longsword", Bio = "Polishes the armour every morning. Dents it every night.", Accent = rgb(240, 200, 80) },
	{ Name = "PIP", Title = "Inkbound", Style = "Book and lantern", Bio = "Wrote down every fight he has seen. Now he is in one.", Accent = rgb(210, 160, 70) },
	{ Name = "GRIMHOLD", Title = "The Anvil", Style = "War hammer", Bio = "Slow to start. Impossible to stop.", Accent = rgb(150, 160, 170) },
	{ Name = "TESSHIN", Title = "Red Thread", Style = "Iaido", Bio = "Draws, strikes and sheathes in one breath.", Accent = rgb(190, 50, 60) },
	{ Name = "KAGE", Title = "Twin Shadow", Style = "Dual blades", Bio = "You hear the cloak. Then nothing.", Accent = rgb(70, 110, 190) },
	{ Name = "VESPER", Title = "Dusk Dealer", Style = "Thrown knives", Bio = "Smiles at the wrong moments, on purpose.", Accent = rgb(190, 80, 200) },
}
DuelConfig.RosterSlots = 18 -- the select grid; slots without a fighter show as locked
DuelConfig.RosterCols = 6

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
