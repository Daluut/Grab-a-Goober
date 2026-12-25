--[[
	DUEL CONFIG  (ReplicatedStorage.Duels.DuelConfig)
	Every number the duel mode runs on. Art is drawn on one grid: 1 art pixel = 0.1 stud, for the fighters
	and the arena alike, so both share the same pixel size on screen.
]]
local DuelConfig = {}

DuelConfig.Pixel = 0.1 -- studs per art pixel

-- Uploaded images (Creator Hub > Development Items > Decals: upload the png, copy the asset id). 0 = not yet.
--   Stage atlases are set per map: duels/shared/Maps/<Id>.lua, Art.Atlas (the Lantern Shrine's is uploaded)
--   Sheets    assets/duels/fighters_1.png .. fighters_9.png   (in-game frames from the user's 17 animation sheets,
--             2 fighters per sheet, built by tools/duel_fighters.py; index = DuelSheet's Sheet number)
--   Showcase  assets/duels/showcase.png                         (detailed select / menu art)
DuelConfig.Art = {
	Sheets = { 71388623147513, 99874923029970, 110733894807326, 77253482565973, 129154766847453, 99398881039121, 115289900958454, 71502925289904, 72808438310659 },
	Showcase = 74786327962889,
	-- the HUD's damage-state faces (tools/duel_portraits.py -> assets/duels/portraits.png). Id 0 = not
	-- uploaded. Stale = { [n] = true }: fighters newer than the uploaded sheet show their own art until it is.
	-- SkinId: the same faces in each fighter's skin colours (tools/duel_portraits.py --skins ->
	-- assets/duels/portraits_skins.png, the same layout). 0 = not uploaded: a fighter wearing a skin then shows
	-- their drawn bust in the skin's colours instead (never the default face over a skin).
	Portraits = { Id = 126868111938464, Cell = 64, PerRow = 2, SkinId = 130298653323365, Stale = { [10] = true } }, -- (SUMI is newer than this upload)
	-- LYING BEATEN (SpriteSet "downed"): every fighter falls with their knockdown strip and stays on the last two
	-- frames of their defeat strip. Knockdown = true: their knockdown strip already ends lying flat, use all of it.
	-- HeadBehind = { second last, last }: that defeat frame is drawn with the head on the left already
	Downed = { [1] = { Knockdown = true }, [5] = { HeadBehind = { false, true } }, [9] = { Knockdown = true }, [15] = { HeadBehind = { true, true } } },
	-- THE BIG PICTURES of the scenes (tools/duel_pictures.py -> assets/duels/v2/pictures_NN.png, one image a fighter):
	-- [n] = { Id, Missing = pictures not drawn yet }. Id 0 = not uploaded: the scenes use the faces above, as for a
	-- fighter who has none, or who wears a skin. Layout = x, y, w, h of what each scene shows
	Pictures = {
		Layout = { Bust = { 0, 0, 256, 256 }, Full = { 256, 0, 256, 256 }, Hurt = { 512, 0, 256, 256 }, Eyes = { 0, 262, 256, 48 }, Card = { 346, 257, 202, 63 } },
		[1] = { Id = 131082814986852 }, -- pictures_01.png
		[2] = { Id = 85700091017790 }, -- pictures_02.png
		[3] = { Id = 86691850365283 }, -- pictures_03.png
		[6] = { Id = 111123654756949 }, -- pictures_06.png
		[8] = { Id = 75588954933303 }, -- pictures_08.png
		[9] = { Id = 121998534773551 }, -- pictures_09.png
		[10] = { Id = 137049175022446 }, -- pictures_10.png
		[11] = { Id = 101887150096744 }, -- pictures_11.png
		[16] = { Id = 123190414424538 }, -- pictures_16.png
		[13] = { Id = 131245076898404 }, -- pictures_13.png
		[4] = { Id = 95140915847642 }, -- pictures_04.png
		[7] = { Id = 93785938435836 }, -- pictures_07.png
		[17] = { Id = 116419239576426 }, -- pictures_17.png
		[5] = { Id = 96961867586274 }, -- pictures_05.png
		[12] = { Id = 90272992098934 }, -- pictures_12.png
		[14] = { Id = 115358035792911 }, -- pictures_14.png
		[15] = { Id = 124220682010876 }, -- pictures_15.png
	},
	-- NEW fighter art (ART_SPEC.md, tools/duel_fighters_v2.py prints these): V2[n] = { Sheets = { id, id, ... } }
	-- per fighter n. A fighter switches to the new art once DuelSheet2 has them and every id here is uploaded
	-- (New = art drawn later, on sheets of its own: 0 = the stand-ins show until it is uploaded)
	-- (not 0); until then the old sheets above are used. UseV2 = false turns the new art off everywhere.
	-- the CLASSIC art, sharp: tools/classic_v2.py rebuilds every fighter from their original sheet at full size
	-- (the old frames were shrunk to 62 px, which made them soft). One image each: assets/duels/v2/fighter_NN_1.png
	-- (the earlier red KAZE redraw is kept in assets/duels/source/v2_red; KAZE himself left the roster in C55).
	V2 = {
		-- slot 1 is KODI (C58), uploaded.
		[1] = { Sheets = { 76844485777091, 71761141481388 }, New = { 105307139956007, 86048314337243, 130489589305003, 118202025638961 } }, -- fighter_01_1.png + fighter_01_2.png (ultimate frames); New: fighter_01_new_1.png, _2, _3, _4 (her idle)
		[2] = { Sheets = { 105449250556869, 119415549717442 }, New = { 77966121775438, 134093319245815, 79697571493852, 121893376655341 } }, -- fighter_02_1.png + fighter_02_2.png (ultimate frames); New: fighter_02_new_1.png, _2, _3, _4 (his idle)
		[3] = { Sheets = { 127871274531156 }, New = { 83042537351989, 94590841043653, 140310156128274 } }, -- fighter_03_1.png; New: fighter_03_new_1.png to _3
		[4] = { Sheets = { 124042136783064 }, New = { 133300255686194, 122822952362175, 85552370651608 } }, -- fighter_04_1.png; New: fighter_04_new_1.png to _3
		[5] = { Sheets = { 100542242083890 }, New = { 104993989841551, 114710581273619, 87610113754578 } }, -- fighter_05_1.png; New: fighter_05_new_1.png to _3
		[6] = { Sheets = { 80517354349902 }, New = { 98481527782528, 119870006386549, 86774941335016, 90938223663443 } }, -- fighter_06_1.png; New: fighter_06_new_1.png to _4
		[7] = { Sheets = { 107212846302209 }, New = { 102800619219403, 80486776009258, 134784275454560 } }, -- fighter_07_1.png; New: fighter_07_new_1.png to _3
		[8] = { Sheets = { 85091594022058 }, New = { 131116822906916, 138300178477309, 106386154043752, 72042929718304, 97205549335236 } }, -- fighter_08_1.png; New: fighter_08_new_1.png ...
		-- slot 9 is RIME (C58), uploaded (HAYATE's upload is kept in Reserve).
		[9] = { Sheets = { 138261259817625 }, New = { 129109050431493, 134600205593070, 81859470304248, 82186424645149 } }, -- fighter_09_1.png; New: fighter_09_new_1.png to _4
		-- slot 10 is SUMI (C208), uploaded (LIN's uploads are kept in Reserve).
		[10] = { Sheets = { 121183771300283, 135319755963673, 120950081512398, 99752050482778 } }, -- fighter_10_1.png to fighter_10_4.png
		[11] = { Sheets = { 116809687355873 }, New = { 82800361296552, 131706571218029, 91638518674375, 99078307379646 } }, -- fighter_11_1.png; New: fighter_11_new_1.png to _4
		[12] = { Sheets = { 115538975421698 }, New = { 79191477339254, 76956605115838, 131457858792304 } }, -- fighter_12_1.png; New: fighter_12_new_1.png to _3
		[13] = { Sheets = { 108785176330268 }, New = { 77139972870281, 108399244852472, 76337154151763 } }, -- fighter_13_1.png; New: fighter_13_new_1.png to _3
		[14] = { Sheets = { 132551208351972 }, New = { 107784655529096, 128446237772641, 126518004463310 } }, -- fighter_14_1.png; New: fighter_14_new_1.png to _3
		[15] = { Sheets = { 137678630625668 }, New = { 136204159257383, 76698658557337, 105096393390687 } }, -- fighter_15_1.png; New: fighter_15_new_1.png to _3
		[16] = { Sheets = { 113173769286093 }, New = { 85396092896900, 115968439344831, 95623213700724 } }, -- fighter_16_1.png; New: fighter_16_new_1.png, _2, _3
		[17] = { Sheets = { 110622931817872 }, New = { 115746151989052, 100159156503558, 105504157754288, 72574121044588 } }, -- fighter_17_1.png; New: fighter_17_new_1.png to _4
	},
	UseV2 = true,
	-- the PIXEL CLASH logo (assets/duels/ui/logo_pixelclash.png from tools/pixel_logo.py): 0 = not uploaded
	-- yet, the menus then draw the same logo in type. (This is the redrawn one with the brush stroke behind
	-- the letters; the old 80183543789430 had the slash across them.)
	Logo = 102770004174676,
	-- the logo's white silhouette (assets/duels/ui/logo_pixelclash_shine.png): the gold shine that sweeps across
	-- the image every few seconds. 0 = no shine on the image (the type logo has its own)
	LogoShine = 94538806789034,
}

-- The fight geometry every stage shares (the server's walls, floor and spawns). What each stage LOOKS like -
-- its atlas, palette, effects, music - lives in its own module in duels/shared/Maps/ (ReplicatedStorage.Duels.Maps).
DuelConfig.Arena = {
	HalfWidth = 19, -- invisible walls at x = +-HalfWidth (fighters' centres stop this far from them)
	FloorY = 0, -- feet stand on y = 0
	Spawns = { -7, 7 }, -- 1V1: x for slot 1 (left) and slot 2 (right)
	TeamSpawns = { -5, 5, -9, 9 }, -- 2V2: slots 1 and 3 on the left (RED), 2 and 4 on the right (BLUE)
	KillY = -20, -- fell out somehow: put back on a spawn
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
	Block = { -- F blocks high and mid; crouching + F blocks low and mid; grabs go through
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
	-- a hit that pushes a standing body this hard or more, without lifting it (Lift: studs/s up; less is only a hop of
	-- half a stud), throws it back on its heels: the "knockback" drawings
	HardKnock = { Push = 10, Lift = 20 },
	KoTime = 3.2, -- the loser stays down this long, then both are set back up (round flow arrives in phase D)
	VictoryDelay = 0.6, -- the winner celebrates this long after the KO
	Lag = 0.25, -- how old a client's timestamp may be (network delay) before the server uses its own time
	ChainWindow = 0.32, -- after a light attack's impact, the next press within its follow-through + this chains
	ComboScale = 0.9, -- each extra hit in a combo does this much of the one before (never below MinScale)
	MinScale = 0.5,
	-- ANTI-SPAM. STALE: each time the same move is already among your last Size hits that landed (in the last
	-- Memory seconds), it does Step less damage, hitstun and meter (never below Min), so mixing moves pays more
	-- than repeating one.
	-- STUN DECAY: from the After-th hit of one combo, each hit's hitstun is Rate of the one before (never below
	-- Min of the move's own), so restarting the same string on a reeling fighter runs out instead of looping.
	Stale = { Size = 6, Memory = 2.5, Step = 0.12, Min = 0.55 },
	-- HIT RELIABILITY: normals (light, heavy, sweep) turn to face the opponent when they are within AutoFace
	-- studs; every attack is tested every HitEvery seconds of its active part; HitSlack studs of extra reach
	-- and BackSlack studs behind the attacker cover the other player's network delay
	AutoFace = 8, GlideSpeed = 1.5, -- (GlideSpeed: faster than this a fighter's sprite glides between pixels)
	HitEvery = 0.025,
	HitSlack = 0.45,
	BackSlack = 1.0,
	StunDecay = { After = 3, Rate = 0.9, Min = 0.55 },
	MeterMax = 100, -- full meter = ultimate ready
	MeterOnHurt = 4, -- meter for taking a hit
	-- TRAINING: the partner heals and your meter refills a moment after the action stops
	TrainingRefill = 2,
	AirJuggle = 6, -- after this many hits in the air in one combo the victim drops out (no infinite juggles)
	HitStop = 0.06, -- both fighters freeze this long on a clean hit (the default; HitStops by kind)
	-- HIT-STOP by kind of hit (seconds both fighters hold their frame): the bigger the blow, the longer
	HitStops = { Light = 0.05, Air = 0.05, Heavy = 0.09, Special = 0.08, Shot = 0.06, UltFinal = 0.2, Final = 0.09, Throw = 0.12, Ko = 0.2 },
	-- COUNTER: hit them while they are still winding up an attack: a longer stagger and a longer stop.
	-- PUNISH: hit them in an attack's follow-through. FIRST HIT: the round's first clean hit. All three are
	-- called out on the HUD (attributes CounterAt, PunishAt, FirstHitAt on the one who hit)
	Counter = { HitStun = 0.12, Stop = 0.04, Damage = 1.25 },
	RunSpeed = 19, -- double-tap a direction to run
	RunTap = 0.25,
	-- DEFENCE DEPTH (master plan 3.4). New mechanics only: no old move value changed.
	-- GUARD: blocking costs guard (per point of the blocked hit's damage, and per second held); it comes back
	-- once you stop blocking. Empty: the guard breaks and you cannot act for BreakTime.
	Guard = { Max = 100, PerDamage = 2.2, PerSecond = 6, Regen = 30, RegenDelay = 0.8, BreakTime = 0.8, Refill = 60 },
	-- PERFECT BLOCK: a block pressed at most Window before the hit lands: no chip damage, no guard lost, a little
	-- Meter for you (Stun > 0 would also make the attacker reel). Tapping block (let go within Tap) without parrying leaves you unable to block for Whiff.
	Parry = { Window = 0.1, Meter = 8, Stun = 0, Tap = 0.2, Whiff = 0.25 },
	-- GRAB (G): the hand comes out after Startup and can catch someone for Active seconds, Range studs in front
	-- of the grabber (to the edge of the other body). Beats a block or standing still, loses to any attack, a
	-- dodge or a jump; a miss costs Recovery. Once caught: Freeze (both hold, "GRAB!"), and the victim may
	-- press GRAB within Tech to break free. Then the fighter's own throw plays (DuelConfig.Grabs) and at its
	-- Release the victim flies. Nobody else can hit either of them meanwhile.
	Throw = { Range = 1.8, Startup = 0.1, Active = 0.06, Recovery = 0.45, Freeze = 0.12, Tech = 0.15, After = 0.2, Damage = 14, Knock = 16, KnockUp = 14, HitStun = 0.6, Meter = 6, TechPush = 12,
		Swing = 0.14, Roll = 0.12, Slam = 0.14 }, -- (what is drawn of the thrown fighter: held, tumbling, flat on the floor)
	-- FAIR ONLINE: hits are tested against where the victim was on the attacker's screen: up to Rewind seconds
	-- back, never more. Two attacks landing in the same instant both count (a trade). Bodies closer than Push
	-- studs ease apart on the ground, so nobody stands inside anybody
	PullTime = 0.24, -- seconds a hook (a Hit's Pull) takes to drag them in
	Rewind = 0.25,
	Push = 1.7, PushSpeed = 7,
	DashCancel = 0.06, -- a dash can turn into the dash attack after this long
	-- BURST: once per match, while being hit, spend Meter to throw the attacker off.
	Burst = { Meter = 50, Push = 24, PushUp = 10, Stun = 0.45, Invuln = 0.45 },
	-- KNOCKDOWN: after a finisher sends you down, you are untouchable for this long once you get up
	GetupInvuln = 0.3,
	-- SUPER FLASH: when an ultimate starts, the other side is held this long (a short arcade freeze while its
	-- name flashes up); the rest of the wind-up is theirs to block, jump or dodge it (every ultimate's first
	-- threat comes at least UltReact after the flash ends: tests check)
	UltFreeze = 0.25,
	UltReact = 0.15,
}
-- HITBOXES (Boxes.lua): the drawn frame decides, within limits so a stand-in frame stays fair. Studs.
DuelConfig.Boxes = {
	Default = { 1.2, 5.2 }, -- half width and height of a body whose art has no measured boxes (the old sheets)
	MinHalf = 0.8, MaxHalf = 1.5, -- a body box reaches at least / at most this far each side of the centre
	CrouchTop = 3.6, -- crouching ducks under anything higher
	Body = 1.3, -- how much of a move's Reach (centre to centre) is the other fighter's body
	Give = 0.45, -- the drawn weapon may reach this much further or shorter than the move's number
	Back = 0, -- a hitbox starts this far behind the attacker's centre
	HitRows = { 1.6, 4 }, -- every standing attack covers at least these heights
}
-- MOVEMENT ANIMATION (Locomotion.lua)
DuelConfig.Locomotion = {
	WalkAt = 0.6, RunAt = 15.5, -- studs/s: slower than WalkAt is standing; from RunAt it is a run
	ApexSpeed = 9, -- rising or falling slower than this shows the top-of-the-jump pose
	JumpStart = 0.06, LeanTime = 0.05, TurnTime = 0.09, StopTime = 0.14, CrouchTime = 0.07,
	-- landing: seconds of squash; Medium and Heavy from { fall speed, seconds }
	Land = { Light = 0.07, Medium = { 30, 0.1 }, Heavy = { 56, 0.18 } },
	-- studs one walk cycle covers when the art does not say (DuelSheet2 measures it); a run covers Run times more
	Stride = { Walk = 4.4, Run = 1.6, Min = 3.2, Max = 6.5 },
}
-- GRABS: how each fighter holds and throws. Hold / Lift = where the victim is held ({ forward, up } studs), from
-- the catch to the moment of the throw; Release = seconds after the escape window until they are let go;
-- Knock / Up = the throw's push; Back = thrown behind (the two change sides); Look = the effect (Fx)
DuelConfig.Grabs = {
	Default = { Hold = { 1.9, 0 }, Lift = { 2.1, 1 }, Release = 0.3, Knock = 16, Up = 14, Look = "Toss" },
	KODI = { Hold = { 1.8, 0.4 }, Lift = { 1.4, 2.4 }, Release = 0.42, Knock = 10, Up = -20, Look = "Slam" },
	VOLT = { Hold = { 1.9, 0 }, Lift = { 2, 0.8 }, Release = 0.32, Knock = 20, Up = 10, Look = "Shock" },
	GANTO = { Hold = { 1.8, 0 }, Lift = { 2.2, 0.4 }, Release = 0.3, Knock = 24, Up = 8, Look = "Palm" },
	ODO = { Hold = { 2.2, 0 }, Lift = { -1.8, 2.6 }, Release = 0.38, Knock = 14, Up = 16, Back = true, Look = "Toss" },
	BRAKKA = { Hold = { 1.6, 0.8 }, Lift = { 0.6, 3.6 }, Release = 0.5, Knock = 8, Up = -30, Look = "Slam" },
	SEIRYU = { Hold = { 2.2, 0.4 }, Lift = { 2.6, 2.2 }, Release = 0.36, Knock = 18, Up = 12, Look = "Seal" },
	MARLO = { Hold = { 1.8, 0 }, Lift = { -1.6, 1.6 }, Release = 0.28, Knock = 16, Up = 14, Back = true, Look = "Toss" },
	NYX = { Hold = { 2, 0 }, Lift = { 2.2, 0.8 }, Release = 0.3, Knock = 20, Up = 12, Look = "Shock" },
	RIME = { Hold = { 2, 0 }, Lift = { 2, 0 }, Release = 0.46, Knock = 20, Up = 10, Look = "Shatter" },
	SUMI = { Hold = { 1.8, 0 }, Lift = { 1.6, 0.8 }, Release = 0.36, Knock = 16, Up = 12, Look = "Slam" },
	TINK = { Hold = { 1.8, 0 }, Lift = { 1.8, 0.4 }, Release = 0.4, Knock = 6, Up = 34, Look = "Piston" },
	AUREL = { Hold = { 1.9, 0 }, Lift = { 2.2, 1.2 }, Release = 0.34, Knock = 20, Up = 12, Look = "Cut" },
	PIP = { Hold = { 1.8, 0 }, Lift = { 2.4, 0.6 }, Release = 0.26, Knock = 18, Up = 12, Look = "Ink" },
	GRIMHOLD = { Hold = { 1.7, 0.6 }, Lift = { 1, 3 }, Release = 0.48, Knock = 10, Up = -28, Look = "Slam" },
	TESSHIN = { Hold = { 1.9, 0 }, Lift = { 2, 0 }, Release = 0.3, Knock = 18, Up = 12, Look = "Cut" },
	KAGE = { Hold = { 1.6, 0 }, Lift = { -1.8, 0 }, Release = 0.28, Knock = 16, Up = 12, Back = true, Look = "Cut" },
	VESPER = { Hold = { 1.8, 0 }, Lift = { -1.8, 1.2 }, Release = 0.3, Knock = 16, Up = 14, Back = true, Look = "Cards" },
}
function DuelConfig.GrabOf(fighterId)
	local r = DuelConfig.Roster[fighterId or 0]
	return r and DuelConfig.Grabs[r.Name] or DuelConfig.Grabs.Default
end
function DuelConfig.AttackTime()
	local A = DuelConfig.Combat.Attack
	return A.Startup + A.Active + A.Recovery
end
function DuelConfig.MoveTime(m)
	return m.Startup + m.Active + m.Recovery
end
-- one clock every machine agrees on, for when actions started
function DuelConfig.Now()
	return workspace:GetServerTimeNow()
end

-- Moves (shared by server, client prediction, sprites and the CPU). Times in seconds, distances in studs.
-- Pre / Hit / Post: the sheet frames shown during wind-up, the active part and the follow-through
-- ({ animation, frame number }). Light attacks chain J1 -> J2 -> J3 when the next press comes after the
-- impact and before the chain window closes. Specials and the ultimate cancel a light attack after its impact.
DuelConfig.Moves = {
	J1 = { Light = true, Damage = 5, Startup = 0.08, Active = 0.05, Recovery = 0.14, Reach = 3.4, Height = 3.4, Knock = 3, HitStun = 0.38, Lunge = 1.5, Meter = 6,
		Pre = { { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 } } },
	J2 = { Light = true, Damage = 6, Startup = 0.08, Active = 0.05, Recovery = 0.14, Reach = 3.5, Height = 3.4, Knock = 4, HitStun = 0.4, Lunge = 2, Meter = 6,
		Pre = { { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 5 }, { "attack", 6 } } },
	J3 = { Light = true, Final = true, Damage = 9, Startup = 0.12, Active = 0.07, Recovery = 0.28, Reach = 3.8, Height = 3.6, Knock = 15, KnockUp = 16, HitStun = 0.6, Lunge = 4, Meter = 10,
		Pre = { { "dodge", 1 }, { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 }, { "attack", 5 }, { "attack", 6 } } },
	-- CROUCH + LIGHT: a quick poke at the feet; must be blocked crouching. Rows = the heights it covers (studs)
	Low = { Light = true, Low = true, Rows = { 0, 1.5 }, Damage = 6, Startup = 0.1, Active = 0.05, Recovery = 0.18, Reach = 3.9, Height = 2.4, Knock = 3, HitStun = 0.4, Lunge = 1, Meter = 6,
		Pre = { { "land", 1 } }, Hit = { { "dodge", 3 }, { "attack", 3 } }, Post = { { "land", 1 }, { "attack", 6 } } },
	Air = { Light = true, Air = true, Damage = 7, Startup = 0.08, Active = 0.1, Recovery = 0.2, Reach = 3.4, Height = 4.5, Knock = 6, KnockUp = 4, HitStun = 0.45, Meter = 6,
		Pre = { { "jump", 3 } }, Hit = { { "attack", 3 } }, Post = { { "fall", 1 } } },
	Air2 = { Light = true, Air = true, Damage = 6, Startup = 0.07, Active = 0.08, Recovery = 0.2, Reach = 3.4, Height = 4.5, Knock = 5, KnockUp = 7, HitStun = 0.45, Meter = 6,
		Pre = { { "jump", 4 } }, Hit = { { "attack", 4 } }, Post = { { "fall", 2 } } },
	-- HEAVIES: one big hit that knocks down; with UP held a LAUNCHER (jump straight after it hits to follow
	-- them up); with DOWN held a SWEEP; in the air a SLAM. A light string can be cancelled into any of them
	Heavy = { Heavy = true, Final = true, Damage = 13, Startup = 0.22, Active = 0.08, Recovery = 0.38, Reach = 4, Height = 3.8, Knock = 18, KnockUp = 10, HitStun = 0.62, Lunge = 2.5, Meter = 10,
		Pre = { { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 }, { "attack", 5 }, { "attack", 6 } } },
	Launch = { Heavy = true, Damage = 10, Startup = 0.18, Active = 0.08, Recovery = 0.34, Reach = 3.6, Height = 4, Rows = { 0.5, 7 }, Knock = 2, KnockUp = 31, HitStun = 0.75, Lunge = 1.2, Meter = 10, Launcher = true,
		Pre = { { "land", 1 }, { "attack", 1 } }, Hit = { { "jump", 2 }, { "attack", 3 } }, Post = { { "jump", 3 }, { "attack", 6 } } },
	Sweep = { Heavy = true, Final = true, Low = true, Rows = { 0, 1.5 }, Damage = 10, Startup = 0.2, Active = 0.08, Recovery = 0.4, Reach = 4.2, Height = 2.4, Knock = 5, KnockUp = 12, HitStun = 0.6, Lunge = 1.5, Meter = 9,
		Pre = { { "land", 1 } }, Hit = { { "dodge", 3 }, { "attack", 3 } }, Post = { { "land", 1 }, { "attack", 6 } } },
	Spike = { Heavy = true, Air = true, Damage = 10, Startup = 0.12, Active = 0.1, Recovery = 0.28, Reach = 3.6, Height = 5, Knock = 9, KnockUp = -26, HitStun = 0.6, Meter = 10,
		Pre = { { "jump", 4 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 5 }, { "fall", 1 } } },
	-- DASH ATTACK: LIGHT during a dash; tested all along its path
	DashHit = { Heavy = true, Dashing = true, Damage = 11, Startup = 0.1, Active = 0.16, Recovery = 0.3, Reach = 3.4, Height = 3.4, Knock = 14, KnockUp = 8, HitStun = 0.5, Lunge = 6, Meter = 8,
		Pre = { { "dodge", 1 }, { "dodge", 2 } }, Hit = { { "dodge", 3 }, { "attack", 3 } }, Post = { { "attack", 5 }, { "attack", 6 } } },
	-- RISE: the shared recovery jump of KNOCKOUT (Combat.Recover), the same for every fighter. Their own two abilities
	-- are Q_<NAME> and E_<NAME>, built from Abilities.lua below
	Rise = { Special = true, Damage = 11, Startup = 0.08, Active = 0.16, Recovery = 0.34, Reach = 3.2, Height = 5, Knock = 4, KnockUp = 30, HitStun = 0.7, Jump = 22, Sweep = true, Cooldown = 3.5, Meter = 8,
		Pre = { { "jump", 1 } }, Hit = { { "attack", 3 }, { "jump", 3 } }, Post = { { "jump", 4 }, { "fall", 1 } } },
	-- (each fighter's ULTIMATE is its own move, Ult_<NAME>, built from DuelConfig.Ultimates below)
}

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- (old fixed height; the view is now sized by MinRows and a whole-number pixel scale)
	MinRows = 200, -- at least this many art pixels of height on screen; the scale is the biggest whole number that keeps them
	FieldOfView = 30,
	FloorAt = 0.22,
	PhoneFloorAt = 0.29, -- on a phone, while the floor's picture still reaches the bottom edge:
	PhoneFloorRows = 54, -- art pixels of floor under the fighters' feet
}

-- The roster, in DuelSheet.Fighters order (the user's own character drawings, cut by tools/cut_roster.py).
-- Title, Style and Bio fill the select screen's info panel; Accent tints their portrait frame, aura and name.
-- Stats and Difficulty (further down) fill the stat pips; the stats change real combat numbers.
-- Slots past the drawn fighters are shown locked until their art exists.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
-- Kit: Ult = the ultimate's name. Their two abilities (Abilities.lua) are added below: S1 / S2 the move names
-- ("Q_KODI", "E_KODI"), S1Name / S2Name what they are called.
-- Lore: shown on the select screen. The Moonlit Shrine Tournament is held once a decade, under a full moon, on the shrine's
-- platform; whoever lights the Last Lantern is granted one wish.
DuelConfig.Tournament = "The Moonlit Shrine Tournament"
DuelConfig.Roster = {
	-- slot 1: KODI since C58 (the user's own design). Before: KAZE (until C55; his art and files stay in assets/
	-- and tools/), then HOKU. Progression.Renamed carries saved KAZE / HOKU progress over to KODI.
	{ Name = "KODI", Title = "Frostclaw", HoldPose = true, Style = "Claw gauntlets", Accent = rgb(184, 122, 66),
		Kit = { Ult = "WINTER BEAR" },
		Lore = "A northern hunter in the pelt of the bear that nearly won. The claws came out of the old glacier and glow cold blue. KODI wants the Last Lantern to wake the ice, and RIME wants KODI off it." },
	{ Name = "VOLT", Title = "Steel Visor", Style = "Armoured striking", Accent = rgb(80, 200, 240),
		Kit = { Ult = "FULL DISCHARGE" },
		Lore = "A city guard whose visor was built by TINK. It predicts punches, and it also records every fight for a buyer he will not name. He entered to pay off the suit. NYX keeps hacking his feed, and he cannot prove it." },
	{ Name = "GANTO", Title = "Iron Prayer", Style = "Temple boxing", Accent = rgb(232, 176, 60),
		Kit = { Ult = "HUNDRED PALM SUTRA" },
		Lore = "The temple sent him to stop the wish being misused. He prays before every match and apologises after. He keeps an eye on GRIMHOLD, who broke the temple gate twenty years ago." },
	{ Name = "ODO", Title = "Forest Warden", Style = "Hooked-staff tricks", Accent = rgb(120, 170, 70),
		Kit = { Ult = "WORLDROOT" },
		Lore = "Keeper of the Verdant Ruins, the temple the forest swallowed behind the shrine. Loggers are coming, and he means to wish the forest out of every map. SUMI cuts wood for her dolls only where he shows her; BRAKKA's family cut his trees for three generations." },
	{ Name = "BRAKKA", Title = "Fur and Iron", Style = "Great cleaver", Accent = rgb(236, 112, 40),
		Kit = { Ult = "HEIRLOOM" },
		Lore = "Fights with the cleaver his grandmother carried to the last tournament. She lost in the final to someone in a silver robe. He thinks it was SEIRYU. SEIRYU will not say." },
	{ Name = "SEIRYU", Title = "Silver Sage", Style = "Scroll arts", Accent = rgb(170, 160, 230),
		Kit = { Ult = "SILVER SUTRA STORM" },
		Lore = "Older than anyone guesses. Has watched four tournaments and won one. This time Seiryu enters to make sure the wish is not used the way his was. PIP follows him around with a notebook." },
	{ Name = "MARLO", Title = "Lantern Runner", Style = "Street scrapping", Accent = rgb(60, 130, 220),
		Kit = { Ult = "BURN THE BLOCK" },
		Lore = "Delivered lanterns to the shrine and walked into the bracket by mistake. He is still winning. TINK fixes his lantern for free; VESPER keeps trying to buy it." },
	{ Name = "NYX", Title = "Night Signal", Style = "Gadget glove", Accent = rgb(150, 90, 230),
		Kit = { Ult = "FEEDBACK LOOP" },
		Lore = "A runaway who taps every signal in the city. Nyx heard VOLT's visor is sending fight data somewhere and followed the signal to the shrine, to find out who is listening." },
	-- slot 9: RIME since C58 (the user's own design). HAYATE left the roster; his entry waits in
	-- DuelConfig.Reserve for a future release, and Progression.Renamed carries saved HAYATE progress to RIME.
	{ Name = "RIME", Title = "Frost Blade", HoldPose = true, Style = "Ice sword", Accent = rgb(120, 188, 236),
		Kit = { Ult = "WHITE SILENCE" },
		Lore = "Guards the frozen road to the shrine with a sword of ice that never melts. Every fighter here walked past RIME except KAGE, so RIME came down to find out how, and to keep KODI off the glacier." },
	-- slot 10: SUMI since C208. LIN left the roster; everything of hers waits in DuelConfig.Reserve, and
	-- Progression.Renamed carries saved LIN progress to SUMI.
	{ Name = "SUMI", Title = "Red Puppeteer", Style = "Puppetry", Accent = rgb(206, 44, 62),
		Kit = { Ult = "ODETTE AWAKENS" },
		Lore = "The last of a family of doll makers. ODETTE, porcelain with a clockwork heart, was her grandmother's finest, and has not been wound in forty years. She moves anyway. SUMI wants the wish to ask her why." },
	{ Name = "TINK", Title = "Spark Wrench", Style = "Gauntlet brawling", Accent = rgb(200, 130, 60),
		Kit = { Ult = "SCRAP TITAN" },
		Lore = "Built VOLT's visor and both of his own gauntlets. Entered to show his inventions to the world, and maybe sell a few. He feels guilty about whatever that visor is doing now." },
	{ Name = "AUREL", Title = "Sunwing Knight", Style = "Longsword", Accent = rgb(240, 200, 80),
		Kit = { Ult = "DAWNBREAKER" },
		Lore = "The kingdom's champion, sent to bring the wish home for the crown. He has never lost a duel and has never fought anyone like VESPER. GRIMHOLD trained him, and fought for the other side." },
	{ Name = "PIP", Title = "Inkbound", Style = "Book and lantern", Accent = rgb(210, 160, 70),
		Kit = { Ult = "THE FINAL CHAPTER" },
		Lore = "A young scribe writing the history of the tournament. SEIRYU told him the only way to write it true is to fight in it. He has three pages on each of you already." },
	{ Name = "GRIMHOLD", Title = "The Anvil", Style = "War hammer", Accent = rgb(150, 160, 170),
		Kit = { Ult = "BREAK THE GATE" },
		Lore = "An old soldier who broke the temple gate in the war and has carried it since. He wants to wish that day undone. AUREL was his student; GANTO has not forgiven him." },
	{ Name = "TESSHIN", Title = "Red Thread", Style = "Iaido", Accent = rgb(190, 50, 60),
		Kit = { Ult = "ONE BREATH" },
		Lore = "Draws, strikes and sheathes in one breath. A red thread on his sword ties him to someone he lost. He is looking for KAGE, who wears the other end." },
	{ Name = "KAGE", Title = "Twin Shadow", Style = "Dual blades", Accent = rgb(70, 110, 190),
		Kit = { Ult = "NIGHT WITHOUT MOON" },
		Lore = "Slipped past RIME's frozen road unseen. Nobody knows what Kage wants. TESSHIN knows who Kage was, and has not decided whether to say it out loud." },
	{ Name = "VESPER", Title = "Dusk Dealer", Style = "Thrown knives", Accent = rgb(190, 80, 200),
		Kit = { Ult = "LAST CALL" },
		Lore = "Runs the betting tables under the shrine and fixes the odds by fighting in them. Vesper is the buyer of VOLT's fight data, which NYX is about to find out." },
}
-- THE ABILITIES: Abilities.lua (names, numbers, timings, looks and sounds of all 34), as moves
local Abilities = require(script.Parent:WaitForChild("Abilities"))
DuelConfig.Abilities = Abilities
for _, r in ipairs(DuelConfig.Roster) do
	local q, a = Abilities.Build(r.Name, "Q", DuelConfig.Moves)
	local e, b = Abilities.Build(r.Name, "E", DuelConfig.Moves)
	r.Kit.S1, r.Kit.S1Name, r.Kit.S2, r.Kit.S2Name = q, a.Name, e, b.Name
end
-- ULTIMATE looks: each fighter's cinematic uses one of the Fx patterns (Claws = raking claws, Bolt = lightning,
-- Palm = a wall of palm rings, Leaf = whirling leaves, Cleave = huge slash arcs, Scroll = sutra glyph rain,
-- Lantern = lantern-light rays, Glitch = signal static, Frost = ice crystals, Heart = clockwork hearts,
-- Gear = spinning cogs, Dawn = a sunrise burst, Ink = ink splashes, Quake = cracking ground, Iai = one cut
-- across the screen, Shadow = night closing in, Cards = a storm of knives) and two colours of their own.
local ULT = {
	KODI = { "Claws", rgb(170, 225, 255), rgb(184, 122, 66) }, -- bear claws raking the screen
	VOLT = { "Bolt", rgb(120, 230, 255), rgb(255, 255, 255) },
	GANTO = { "Palm", rgb(255, 210, 90), rgb(255, 250, 220) },
	ODO = { "Leaf", rgb(140, 210, 80), rgb(80, 140, 50) },
	BRAKKA = { "Cleave", rgb(255, 140, 50), rgb(255, 230, 180) },
	SEIRYU = { "Scroll", rgb(200, 190, 255), rgb(250, 245, 230) },
	MARLO = { "Lantern", rgb(255, 200, 90), rgb(90, 150, 240) },
	NYX = { "Glitch", rgb(170, 100, 255), rgb(90, 255, 220) },
	RIME = { "Frost", rgb(220, 245, 255), rgb(120, 188, 236) }, -- ice crystals closing in
	SUMI = { "Heart", rgb(226, 48, 66), rgb(255, 214, 110) },
	TINK = { "Gear", rgb(230, 150, 70), rgb(255, 230, 120) },
	AUREL = { "Dawn", rgb(255, 230, 120), rgb(255, 160, 60) },
	PIP = { "Ink", rgb(40, 30, 60), rgb(230, 190, 110) },
	GRIMHOLD = { "Quake", rgb(170, 180, 190), rgb(255, 120, 60) },
	TESSHIN = { "Iai", rgb(255, 60, 70), rgb(255, 250, 250) },
	KAGE = { "Shadow", rgb(40, 50, 110), rgb(150, 180, 255) },
	VESPER = { "Cards", rgb(220, 110, 230), rgb(255, 220, 120) },
}
for _, r in ipairs(DuelConfig.Roster) do
	local u = ULT[r.Name]
	r.Kit.UltFx, r.Kit.UltColor, r.Kit.UltColor2 = u[1], u[2], u[3]
end

-- THE ULTIMATES: quick arcade supers, one per fighter, each its own shape (a punch, a palm combo, roots, seals,
-- knives...). Times are seconds from the press: Startup = the wind-up (the SUPER FLASH holds the other side for
-- Combat.UltFreeze of it, the rest is theirs to react in), Active = the attack, Recovery = the follow-through
-- (sprites: ult_start / ult_loop / ult_end, put together in tools/duel_fighters_v2.py ULT; tests check every
-- step lands on a frame marked "hit"). In a fight only the first step is thrown for real: it is the OPENING HIT,
-- which cannot be blocked but can be dodged, jumped or outranged. Once it connects the ultimate scene plays
-- (DuelConfig.UltCine) with these animations, and the last step's numbers are its final blow; a miss gives half
-- of the meter back. The other steps set the poses, and the damage of all of them is the scene's damage.
-- Text = what it does, in one short line (character select, move list).
-- Steps (each At = seconds from the press):
--   Hit   = a blow in front: tested over Window (default 0.08) until it connects; Reach / Height like any move
--   Shot  = a projectile: Speed, Range, Radius; Ground = it runs along the floor (jump it); Look = how it is drawn
--   Roots = cast at the nearest foe in front within Range (else Range / 2 ahead): the spot is marked, and Delay
--           later whoever stands within Width of it on the ground is hit
-- and on a clean hit: Pull = drawn to this far in front of the attacker (Lin's charm on its cord), Freeze = held
-- in ice this long (Rime), Then = a second blow Delay later (Pip's ink hand). Final = knocked down (they get up
-- with a moment untouchable), so no ultimate can chain into a loop.
-- Drive = { { from, to, studs } }: the attacker moves forward this far over that span; Jump = an upward kick
-- at Startup. Stop = the rush ends this far in front of a foe on the ground, so it never runs past someone close
-- before the blow comes out (without it: straight through). Cues = { { At, Fx, Time } }: effects the clients draw on the attacker (Fx.UltCue).
DuelConfig.Ultimates = {
	KODI = { Text = "Calls the winter bear: three claw blows, each bigger",
		Startup = 0.45, Active = 1.2, Recovery = 0.6, Drive = { { 0.45, 0.75, 3 } },
		Cues = { { At = 0, Fx = "IceClaws", Time = 0.45 } },
		Steps = {
			{ At = 0.45, Hit = { Reach = 3.6, Height = 3.6, Damage = 10, Knock = 3, HitStun = 0.5, Look = "Claw" } },
			{ At = 0.75, Hit = { Reach = 3.6, Height = 4, Damage = 8, Knock = 2, KnockUp = 10, HitStun = 0.55, Look = "Claw" } },
			{ At = 1.05, Hit = { Reach = 3.8, Height = 4.5, Damage = 16, Knock = 16, KnockUp = 8, HitStun = 0.75, Final = true, Look = "ClawBig" } },
		} },
	VOLT = { Text = "Charges up, then lands one huge electric punch",
		Startup = 0.7, Active = 0.5, Recovery = 0.8, Drive = { { 0.7, 0.96, 6 } }, Stop = 1.7,
		Cues = { { At = 0, Fx = "Charge", Time = 0.7 } },
		Steps = {
			{ At = 0.96, Window = 0.1, Hit = { Reach = 3.6, Height = 3.6, Damage = 30, Knock = 18, KnockUp = 12, HitStun = 0.75, Final = true, Look = "Shock" } },
		} },
	GANTO = { Text = "A blur of palms, then one that sends them flying",
		Startup = 0.55, Active = 0.85, Recovery = 0.6, Drive = { { 0.55, 1.09, 2 } },
		Cues = { { At = 0, Fx = "Prayer", Time = 0.55 } },
		Steps = {
			{ At = 0.6, Hit = { Reach = 3.4, Height = 3.6, Damage = 6, Knock = 2, HitStun = 0.38, Look = "Palm" } },
			{ At = 0.76, Hit = { Reach = 3.4, Height = 3.6, Damage = 6, Knock = 2, HitStun = 0.38, Look = "Palm" } },
			{ At = 0.92, Hit = { Reach = 3.4, Height = 3.6, Damage = 6, Knock = 2, HitStun = 0.38, Look = "Palm" } },
			{ At = 1.09, Hit = { Reach = 3.6, Height = 3.6, Damage = 16, Knock = 20, KnockUp = 10, HitStun = 0.75, Final = true, Look = "PalmBig" } },
		} },
	-- two swings of the hooked staff, then he drives it into the floor and a whole tree comes up under them
	ODO = { Text = "Two staff swings, then a tree bursts up under them",
		Startup = 0.48, Active = 1, Recovery = 0.6, Drive = { { 0.42, 0.56, 2.4 }, { 0.66, 0.78, 0.8 }, { 0.96, 1.1, 0.8 } },
		Cues = { { At = 0.2, Fx = "Leaves", Time = 0.1 }, { At = 1.1, Fx = "Crack", Time = 0.1, Ahead = 2.4 } },
		Steps = {
			{ At = 0.54, Window = 0.1, Hit = { Reach = 4.3, Height = 4, Damage = 8, Knock = 2, HitStun = 0.5, Look = "Leaf" } },
			{ At = 0.78, Hit = { Reach = 4, Height = 4, Damage = 8, Knock = 2, HitStun = 0.55, Look = "Leaf" } },
			{ At = 1.1, Window = 0.1, Hit = { Reach = 4.4, Height = 5, Damage = 18, Knock = 12, KnockUp = 24, HitStun = 0.8, Final = true, Look = "Worldroot" } },
		} },
	-- the blade glows hot: a cut across, a cut up as he turns, then he leaps and chops, and his grandmother's cleaver,
	-- the size of a house, comes down where he strikes
	BRAKKA = { Text = "Two burning cuts, then a giant cleaver falls",
		Startup = 0.48, Active = 1, Recovery = 0.6, Drive = { { 0.42, 0.54, 2.4 }, { 0.66, 0.78, 0.8 }, { 0.92, 1.1, 1 } },
		Cues = { { At = 0.36, Fx = "Embers", Time = 0.1, Ahead = 2.2 }, { At = 1.1, Fx = "Crack", Time = 0.1, Ahead = 2.8 } },
		Steps = {
			{ At = 0.54, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 8, Knock = 2, HitStun = 0.5, Look = "HotCut" } },
			{ At = 0.78, Hit = { Reach = 4.2, Height = 5, Damage = 8, Knock = 2, HitStun = 0.55, Look = "HotCut" } },
			{ At = 1.1, Window = 0.1, Hit = { Reach = 4.5, Height = 5, Damage = 18, Knock = 14, KnockUp = 14, HitStun = 0.8, Final = true, Look = "Heirloom" } },
		} },
	SEIRYU = { Text = "Three glowing seals. The last one is the biggest",
		Startup = 0.5, Active = 0.9, Recovery = 0.6,
		Steps = {
			{ At = 0.6, Shot = { Speed = 34, Range = 18, Radius = 1, Damage = 8, Knock = 2, HitStun = 0.45, Look = "Seal" } },
			{ At = 0.85, Shot = { Speed = 34, Range = 18, Radius = 1, Damage = 8, Knock = 2, HitStun = 0.45, Look = "Seal" } },
			{ At = 1.1, Shot = { Speed = 34, Range = 18, Radius = 1.2, Damage = 14, Knock = 16, KnockUp = 10, HitStun = 0.75, Final = true, Look = "SealBig" } },
		} },
	-- the lantern catches fire in his hand: a burning swing, a punch, and the biggest smash he has
	MARLO = { Text = "Sets his lantern on fire and smashes them with it",
		Startup = 0.48, Active = 1, Recovery = 0.6, Drive = { { 0.44, 0.58, 1.5 }, { 0.66, 0.78, 0.8 }, { 0.96, 1.1, 0.8 } },
		Cues = { { At = 0.22, Fx = "Ignite", Time = 0.1 }, { At = 1.1, Fx = "Blaze", Time = 0.1, Ahead = 3 } },
		Steps = {
			{ At = 0.54, Window = 0.1, Hit = { Reach = 4, Height = 4, Damage = 9, Knock = 2, HitStun = 0.5, Look = "Flame" } },
			{ At = 0.78, Hit = { Reach = 3.6, Height = 3.6, Damage = 7, Knock = 2, HitStun = 0.55, Look = "Punch" } },
			{ At = 1.1, Window = 0.1, Hit = { Reach = 4.2, Height = 5, Damage = 18, Knock = 18, KnockUp = 15, HitStun = 0.8, Final = true, Look = "Inferno" } },
		} },
	NYX = { Text = "Overloads his gloves for one short, massive blast",
		Startup = 0.55, Active = 0.4, Recovery = 0.55,
		Cues = { { At = 0, Fx = "GloveCharge", Time = 0.55 } },
		Steps = {
			{ At = 0.63, Shot = { Speed = 40, Range = 11, Radius = 1.3, Damage = 28, Knock = 16, KnockUp = 8, HitStun = 0.7, Final = true, Look = "Blast" } },
		} },
	RIME = { Text = "A wave of ice that freezes them where they stand",
		Startup = 0.6, Active = 0.5, Recovery = 0.7,
		Cues = { { At = 0, Fx = "IceGlow", Time = 0.6 } },
		Steps = {
			{ At = 0.6, Shot = { Speed = 30, Range = 14, Radius = 1.1, Damage = 22, Knock = 0, HitStun = 0.7, Freeze = 0.7, Last = true, Look = "IceWave" } },
		} },
	-- she lets go of the thread and the doll lands behind them as big as she is (client/Partner.lua): a palm, a kick and
	-- an axe kick, each from both sides at the same moment. Then ODETTE is small again, in her hands
	SUMI = { Text = "Odette grows to her size and they strike together",
		Startup = 0.5, Active = 1.24, Recovery = 0.6, Drive = { { 0.36, 0.5, 4.5 }, { 0.68, 0.78, 0.6 }, { 1.2, 1.42, 0.8 } }, Stop = 1.8,
		Cues = { { At = 0.24, Fx = "HeartGlow", Time = 0.1, Ahead = 1.4 } },
		Steps = {
			{ At = 0.5, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 8, Knock = 1, HitStun = 0.5, Look = "TwinPalm" } },
			{ At = 0.78, Hit = { Reach = 4.4, Height = 5, Damage = 8, Knock = 1, HitStun = 0.8, Look = "TwinKick" } },
			{ At = 1.42, Window = 0.1, Hit = { Reach = 4.6, Height = 5, Damage = 18, Knock = 16, KnockUp = 14, HitStun = 0.8, Final = true, Look = "TwinFall" } },
		} },
	-- scrap flies in and locks onto his arm as one giant gauntlet: a swing across, then the smash from above
	TINK = { Text = "Scrap builds a giant gauntlet: a swing and a smash",
		Startup = 0.55, Active = 0.8, Recovery = 0.65, Drive = { { 0.5, 0.64, 1.5 }, { 0.95, 1.08, 1 } },
		Cues = { { At = 0, Fx = "Scrap", Time = 0.5 }, { At = 1.08, Fx = "Crack", Time = 0.2, Ahead = 3.2 } },
		Steps = {
			{ At = 0.6, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 12, Knock = 2, HitStun = 0.6, Look = "Titan" } },
			{ At = 1.08, Window = 0.1, Hit = { Reach = 4.4, Height = 5, Damage = 22, Knock = 20, KnockUp = 14, HitStun = 0.8, Final = true, Look = "TitanBig" } },
		} },
	-- he kneels, his wings open and the sword catches the sun: two cuts on the wing, then he dives and drives it into the
	-- floor, and the dawn comes up where it stands
	AUREL = { Text = "Two flying cuts, then he dives and brings the dawn",
		Startup = 0.48, Active = 1, Recovery = 0.6, Drive = { { 0.36, 0.54, 6 }, { 0.66, 0.78, 1 }, { 0.92, 1.1, 1 } }, Stop = 1.7,
		Cues = { { At = 0.22, Fx = "Feathers", Time = 0.1 }, { At = 1.1, Fx = "Crack", Time = 0.1, Ahead = 2 } },
		Steps = {
			{ At = 0.54, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 8, Knock = 2, HitStun = 0.5, Look = "DawnCut" } },
			{ At = 0.78, Hit = { Reach = 4.2, Height = 5, Damage = 8, Knock = 2, HitStun = 0.55, Look = "DawnCut" } },
			{ At = 1.1, Window = 0.1, Hit = { Reach = 4.5, Height = 5, Damage = 18, Knock = 14, KnockUp = 14, HitStun = 0.8, Final = true, Look = "Dawn" } },
		} },
	PIP = { Text = "Splashes them with ink, then a giant hand strikes",
		Startup = 0.5, Active = 0.7, Recovery = 0.8,
		Steps = {
			{ At = 0.58, Shot = { Speed = 30, Range = 16, Radius = 1, Damage = 10, Knock = 0, HitStun = 0.8, Look = "Ink",
				Then = { Delay = 0.25, Damage = 20, Knock = 18, KnockUp = 12, HitStun = 0.75, Final = true, Look = "InkHand" } } },
		} },
	-- the hammer glows: a level swing, a rising one, then the temple gate he broke twenty years ago slams shut on them.
	-- He leaps, and breaks it again
	GRIMHOLD = { Text = "Slams a temple gate shut on them, then breaks it",
		Startup = 0.48, Active = 1.24, Recovery = 0.6, Drive = { { 0.36, 0.48, 4.5 }, { 0.68, 0.76, 0.6 }, { 1.24, 1.4, 0.8 } }, Stop = 1.8,
		Cues = { { At = 0.32, Fx = "Embers", Time = 0.1, Ahead = 1.2 }, { At = 0.92, Fx = "GateFrame", Time = 0.2, Ahead = 2.6 }, { At = 0.92, Fx = "GateDoors", Time = 0.2, Ahead = 2.6 } },
		Steps = {
			{ At = 0.48, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 8, Knock = 1, HitStun = 0.5, Look = "ForgeSwing" } },
			{ At = 0.76, Hit = { Reach = 4.4, Height = 5, Damage = 8, Knock = 1, HitStun = 0.8, Look = "ForgeRise" } },
			{ At = 1.4, Window = 0.1, Hit = { Reach = 4.6, Height = 5, Damage = 18, Knock = 18, KnockUp = 12, HitStun = 0.8, Final = true, Look = "GateBreak" } },
		} },
	-- he kneels, the thread wakes, his eyes go red: three cuts, then he turns his back and puts the sword away.
	-- The last one opens on the click
	TESSHIN = { Text = "Three red cuts. The last lands as his sword clicks",
		Startup = 0.5, Active = 1.2, Recovery = 0.6, Drive = { { 0.34, 0.5, 6 }, { 0.66, 0.74, 0.6 }, { 0.9, 0.98, 0.6 } }, Stop = 1.7,
		Cues = { { At = 0.2, Fx = "RedGlint", Time = 0.1 }, { At = 0.46, Fx = "RedLine", Time = 0.2 }, { At = 1.54, Fx = "Click", Time = 0.1 } },
		Steps = {
			{ At = 0.5, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 6, Knock = 1, HitStun = 0.5, Look = "RedSlash" } },
			{ At = 0.74, Hit = { Reach = 4.2, Height = 5, Damage = 6, Knock = 1, HitStun = 0.5, Look = "RedRise" } },
			{ At = 0.98, Hit = { Reach = 4.4, Height = 5, Damage = 6, Knock = 1, HitStun = 0.7, Look = "RedFall" } },
			{ At = 1.54, Window = 0.1, Hit = { Reach = 6, Height = 5, Damage = 16, Knock = 14, KnockUp = 10, HitStun = 0.8, Final = true, Look = "OneBreath" } },
		} },
	KAGE = { Text = "Vanishes, then crosses both blades in one deep cut",
		Startup = 0.4, Active = 0.5, Recovery = 0.6, Drive = { { 0.4, 0.62, 6 } }, Stop = 1.7,
		Cues = { { At = 0.4, Fx = "Afterimage", Time = 0.45 } },
		Steps = {
			{ At = 0.62, Hit = { Reach = 3.8, Height = 3.6, Damage = 30, Knock = 16, KnockUp = 8, HitStun = 0.72, Final = true, Look = "XSlash" } },
		} },
	VESPER = { Text = "Three fast knives, then a big one to finish",
		Startup = 0.4, Active = 1.0, Recovery = 0.6,
		Steps = {
			{ At = 0.5, Shot = { Speed = 44, Range = 18, Radius = 0.8, Damage = 6, Knock = 1, HitStun = 0.45, Look = "Knife" } },
			{ At = 0.65, Shot = { Speed = 44, Range = 18, Radius = 0.8, Damage = 6, Knock = 1, HitStun = 0.45, Look = "Knife" } },
			{ At = 0.8, Shot = { Speed = 44, Range = 18, Radius = 0.8, Damage = 6, Knock = 1, HitStun = 0.45, Look = "Knife" } },
			{ At = 1.15, Shot = { Speed = 50, Range = 18, Radius = 1, Damage = 16, Knock = 16, KnockUp = 8, HitStun = 0.7, Final = true, Look = "KnifeBig" } },
		} },
}
-- each becomes a move (Moves.Ult(fighterId) names it): its blows carry their own key (so the stale-move count
-- never shrinks the second palm of one ultimate) and give no meter; the last blow is the ULTIMATE hit (missions,
-- the big hit-stop)
for name, u in pairs(DuelConfig.Ultimates) do
	local m = { Ultimate = true, Unblockable = true, Text = u.Text, Startup = u.Startup, Active = u.Active, Recovery = u.Recovery, Drive = u.Drive, Stop = u.Stop, Jump = u.Jump,
		Steps = u.Steps, Cues = u.Cues or {}, Damage = 0, HitStun = 0, Key = "Ult_" .. name,
		-- (old-art frames: only used if the v2 art is turned off)
		Pre = { { "victory", 2 }, { "victory", 3 } }, Hit = { { "attack", 2 }, { "attack", 3 }, { "attack", 4 }, { "dodge", 3 } }, Post = { { "attack", 6 } } }
	for i, step in ipairs(u.Steps) do
		local info = step.Hit or step.Shot or step.Roots
		info.Key = m.Key .. ":" .. i
		info.Meter = 0
		info.UltStep = true
		info.Ultimate = (info.Final or info.Last) and not info.Then or nil
		if step.Shot then
			info.Shot = { Speed = info.Speed, Range = info.Range, Radius = info.Radius, Ground = info.Ground, Look = info.Look }
		end
		m.Damage += info.Damage
		m.HitStun = info.HitStun
		if info.Then then
			local t = info.Then
			t.Key, t.Meter, t.UltStep, t.Ultimate = m.Key .. ":" .. i .. "b", 0, true, true
			m.Damage += t.Damage
			m.HitStun = t.HitStun
		end
	end
	DuelConfig.Moves[m.Key] = m
end

-- THE ULTIMATE SCENE (server UltCine.lua, client Scenes.Ultimate). Only the ultimate's OPENING HIT (its first
-- step) has to connect, and it cannot be blocked. Then: Cut seconds of full-screen cut-in, the flurry (each
-- fighter's own Beats, seconds after the cut-in, each blow drawn as Look), Wind seconds of pulling back, the
-- final blow (the ultimate's own last step), and Pose seconds of ending pose.
-- Share: how the ultimate's damage is split over the opening hit and the flurry; the final blow has the rest.
DuelConfig.UltCine = {
	Refund = 0.5, -- of a full meter, when the opening hit misses
	Cut = 1.5, Wind = 0.35, Pose = 0.8,
	Gap = 2.6, -- studs between the two while it plays
	Share = { Open = 0.2, Flurry = 0.4 },
	Fighters = {
		KODI = { Look = "Claw", Beats = { 0.05, 0.25, 0.45, 0.8, 0.95, 1.1 } }, -- three rakes, then three faster
		VOLT = { Look = "Shock", Beats = { 0.05, 0.2, 0.35, 0.5, 0.65, 0.8, 0.95 } }, -- a steady discharge
		GANTO = { Look = "Palm", Beats = { 0.05, 0.17, 0.29, 0.41, 0.53, 0.65, 0.77, 0.89, 1.01, 1.13 } }, -- a wall of palms
		ODO = { Look = "Leaf", Beats = { 0.05, 0.3, 0.55, 0.72, 0.89, 1.02 } }, -- the staff left and right, quicker as the ground wakes
		BRAKKA = { Look = "HotCut", Beats = { 0.1, 0.4, 0.7, 1.0 } }, -- four huge swings of the hot blade
		SEIRYU = { Look = "Seal", Beats = { 0.05, 0.2, 0.35, 0.7, 0.85, 1.0 } }, -- two volleys of three
		MARLO = { Look = "Flame", Beats = { 0.05, 0.3, 0.52, 0.71, 0.87, 1.0 } }, -- a fire catching: each blow sooner than the last
		NYX = { Look = "Blast", Beats = { 0.05, 0.15, 0.25, 0.6, 0.7, 0.8, 1.05 } }, -- stutters like a bad signal
		RIME = { Look = "IceWave", Beats = { 0.1, 0.35, 0.6, 0.85, 1.1 } }, -- even, cold cuts
		SUMI = { Look = "TwinPalm", Beats = { 0.1, 0.5 }, Wind = 0.9 }, -- palms, kicks, then both leap and come down together
		TINK = { Look = "Titan", Beats = { 0.1, 0.4, 0.7, 1.05 } }, -- four giant blows, left and right
		AUREL = { Look = "DawnCut", Beats = { 0.1, 0.4, 0.7, 1.0 } }, -- four measured strokes on the wing
		PIP = { Look = "Ink", Beats = { 0.05, 0.25, 0.4, 0.7, 0.8, 0.9, 1.0 } }, -- scribbles faster and faster
		GRIMHOLD = { Look = "ForgeSwing", Beats = { 0.1, 0.5 }, Wind = 1 }, -- two swings, then the gate shuts and he leaps
		TESSHIN = { Look = "ThinCut", Beats = { 0.1, 0.34, 0.58 }, Wind = 0.95 }, -- three cuts, then the silence while the sword goes home
		KAGE = { Look = "ShadowSlash", Beats = { 0.05, 0.15, 0.25, 0.35, 0.6, 0.7, 0.8, 0.9 } }, -- twin blades
		VESPER = { Look = "Knife", Beats = { 0.05, 0.13, 0.21, 0.5, 0.58, 0.66, 0.95, 1.03 } }, -- hands of cards
	},
}

-- the line under each fighter's name on the select screen
for _, r in ipairs(DuelConfig.Roster) do
	r.Bio = r.Lore
end

-- STATS (1-5, every fighter's add up to 12) and how hard they are to play. They are real: each point away
-- from 3 is StatStep more or less: Power = damage dealt, Defence = damage taken (less), Speed = walk speed,
-- Technique = ultimate meter gained from hits.
DuelConfig.StatNames = { "Power", "Speed", "Defence", "Technique" }
DuelConfig.StatStep = 0.06
local STATS = { -- Power, Speed, Defence, Technique, Difficulty
	KODI = { 4, 3, 3, 2, "Medium" }, VOLT = { 3, 3, 3, 3, "Easy" }, GANTO = { 4, 2, 4, 2, "Easy" },
	ODO = { 2, 3, 3, 4, "Hard" }, BRAKKA = { 5, 2, 3, 2, "Medium" }, SEIRYU = { 3, 3, 3, 3, "Hard" },
	MARLO = { 3, 4, 2, 3, "Easy" }, NYX = { 2, 4, 2, 4, "Hard" }, RIME = { 3, 4, 2, 3, "Medium" },
	SUMI = { 3, 3, 2, 4, "Medium" }, TINK = { 4, 2, 3, 3, "Medium" }, AUREL = { 4, 3, 3, 2, "Easy" },
	PIP = { 2, 5, 2, 3, "Hard" }, GRIMHOLD = { 5, 1, 4, 2, "Medium" }, TESSHIN = { 4, 3, 2, 3, "Hard" },
	KAGE = { 3, 5, 1, 3, "Hard" }, VESPER = { 3, 3, 2, 4, "Medium" },
}
for _, r in ipairs(DuelConfig.Roster) do
	local t = STATS[r.Name] or { 3, 3, 3, 3, "Medium" }
	r.Stats = { Power = t[1], Speed = t[2], Defence = t[3], Technique = t[4] }
	r.Difficulty = t[5]
end

-- how fast this body may walk or run now: its Speed stat, and any slow on it (attributes SlowUntil, SlowMul)
function DuelConfig.SpeedOf(model)
	local slow = (model:GetAttribute("SlowUntil") or 0) > DuelConfig.Now() and (model:GetAttribute("SlowMul") or 1) or 1
	return DuelConfig.StatMul(model:GetAttribute("FighterId"), "Speed") * slow
end

-- the multiplier a fighter's stat gives (1 at 3 points)
function DuelConfig.StatMul(fighterId, stat)
	local r = DuelConfig.Roster[fighterId or 0]
	local v = r and r.Stats and r.Stats[stat] or 3
	return 1 + (v - 3) * DuelConfig.StatStep
end
-- BALANCE TRIM: damage dealt, on top of the stats, found with tools/duel_balance.py (CPU against CPU: docs/BALANCE.md)
-- so nobody wins far more or less than half. Change a number, run the tool again. 1 = untouched
DuelConfig.Trim = { KODI = 1.01, VOLT = 0.94, GANTO = 0.99, ODO = 1.09, BRAKKA = 1.15, SEIRYU = 0.85, MARLO = 1.06, NYX = 1.18, RIME = 1.15, SUMI = 1.03, TINK = 0.96, AUREL = 1.1, PIP = 1.09, GRIMHOLD = 0.92, TESSHIN = 0.97, KAGE = 1.15, VESPER = 1.04 }
DuelConfig.RosterSlots = 18 -- the select grid; slots without a fighter show as locked
DuelConfig.RosterCols = 6

-- interface sounds (assets/duels/sfx/*.wav, made by tools/ui_sfx.py). 0 = not uploaded yet: silent
DuelConfig.Sfx = { Hover = 128062630497183, Move = 108561024002096, Select = 136438113574230, Confirm = 72437118662549, Locked = 115003738913160, Wipe = 113516481560617, Back = 107362224004426,
	-- fight sounds: assets/duels/audio/sfx/*.ogg from tools/duel_audio.py (hit_light -> HitLight, ...)
	HitLight = 84137447913392, HitHeavy = 111568886594647, Block = 96342804967027, Swing = 101613155750161, Step = 123016558972341, Dash = 73356776909119, Jump = 89650251440912, Land = 112334633578499, Shot = 105839099227065, Ult = 126757445128545, Ko = 91910027581226, Round = 130286986253135, Fight = 98947599524982,
	-- the abilities' own sounds (Abilities.lua, Sound): assets/duels/audio/sfx/*.ogg, from tools/duel_audio.py --abilities.
	-- 0 = not uploaded yet: SfxStandIn plays instead (Bell is only for LIN, who is in reserve)
	Claw = 114818076166401, Roar = 86615425425155, Zap = 75823010137799, Beam = 76635942035338, Palm = 115990553067135, Seed = 77302817138726, Cleave = 125727927883561, Seal = 88006197769626, Lantern = 82964091691453, Punch = 92659251855966, Blink = 71103316824759, Ice = 77086377710638,
	Bell = 0, Piston = 108802973531476, Charge = 108188972202812, Rocket = 93743488128291, Wing = 105978609043804, Ink = 130175075593113, Quake = 113701332534309, Blade = 77320795700660, Shadow = 116796712354819, Knife = 107371863411270,
	-- a counter hit, a heavy fighter landing, the combo callouts at 5 / 10 / 15 / 20 (tools/duel_audio.py --effects)
	CounterHit = 129508510383207, LandHeavy = 122039451974630, Combo = 123658481617006,
	-- the big moments outside a fight: level up, a new rank, a mission done, something bought, a reward claimed, a match
	-- found, the last seconds of a round (tools/duel_audio.py --moments)
	LevelUp = 131351820759006, RankUp = 93496933288258, Mission = 140105903971063, Buy = 74838730701696, Claim = 104902097393351, Found = 136658748870298, Tick = 74262018665744,
	-- defence: parry.ogg, guard_break.ogg, throw.ogg, tech.ogg, burst.ogg
	Parry = 100051021613100, GuardBreak = 88364589662137, Throw = 108940262905337, Tech = 98767070257446, Burst = 103323818067255 }
-- a sound with no id yet plays one of the uploaded ones, at its own pitch: { name, pitch }
DuelConfig.SfxStandIn = {
	CounterHit = { "HitHeavy", 1.3 }, LandHeavy = { "Land", 0.6 }, Combo = { "Confirm", 1.1 },
	LevelUp = { "Round", 1.2 }, RankUp = { "Ko", 1 }, Mission = { "Confirm", 1.2 }, Buy = { "Confirm", 0.9 }, Claim = { "Confirm", 1.3 }, Found = { "Round", 1 }, Tick = { "Move", 0.8 },
	Claw = { "Swing", 1.15 }, Roar = { "Burst", 0.7 }, Zap = { "Shot", 1.35 }, Beam = { "Shot", 0.8 }, Palm = { "Swing", 0.9 }, Seed = { "Jump", 0.8 },
	Cleave = { "Swing", 0.7 }, Seal = { "Tech", 0.8 }, Lantern = { "Throw", 1.1 }, Punch = { "Dash", 0.95 }, Blink = { "Tech", 1.3 }, Ice = { "Parry", 0.75 },
	Bell = { "Parry", 0.95 }, Piston = { "Dash", 0.8 }, Charge = { "Tech", 0.6 }, Rocket = { "Shot", 0.8 }, Wing = { "Dash", 1.15 }, Ink = { "Land", 0.8 },
	Quake = { "GuardBreak", 0.7 }, Blade = { "Swing", 1.35 }, Shadow = { "Dash", 0.7 }, Knife = { "Swing", 1.5 },
}
-- SHOP: coins are earned in matches (saved per player, ServerScriptService.Duels.Profile) and spent on
-- cosmetics everyone sees: a BANNER (your colour on the versus and results screens) or a TITLE (a line under
-- your name there). Robux products are in DuelConfig.Products below.
DuelConfig.Shop = {
	StartCoins = 50,
	-- the label and colour on a shop card, by price (the first tier whose Min the price reaches). Items with no
	-- price (from a pass or a level) show Special. Only a label: every item is a cosmetic, none is random.
	Tiers = {
		{ Min = 300, Name = "EPIC", Color = rgb(246, 196, 72) },
		{ Min = 150, Name = "RARE", Color = rgb(92, 232, 246) },
		{ Min = 0, Name = "COMMON", Color = rgb(126, 122, 150) },
	},
	Special = { Name = "SPECIAL", Color = rgb(255, 112, 112) },
	ArtSheet = 0, -- assets/ui/shop_art.png once uploaded: lighter to draw (0 = drawn from ShopArt, the same pixels)
	Items = {
		{ Id = "BannerEmber", Kind = "Banner", Name = "EMBER PLATE", Price = 120, Color = rgb(226, 92, 40) },
		{ Id = "BannerTide", Kind = "Banner", Name = "TIDE PLATE", Price = 120, Color = rgb(40, 130, 210) },
		{ Id = "BannerJade", Kind = "Banner", Name = "JADE PLATE", Price = 160, Color = rgb(60, 170, 110) },
		{ Id = "BannerDusk", Kind = "Banner", Name = "DUSK PLATE", Price = 200, Color = rgb(130, 70, 200) },
		{ Id = "BannerGold", Kind = "Banner", Name = "GOLD PLATE", Price = 400, Color = rgb(236, 188, 60) },
		{ Id = "BannerNight", Kind = "Banner", Name = "MIDNIGHT PLATE", Price = 300, Color = rgb(30, 34, 70) },
		{ Id = "TitleRookie", Kind = "Title", Name = "SHRINE ROOKIE", Price = 60 },
		{ Id = "TitleLantern", Kind = "Title", Name = "LANTERN BEARER", Price = 150 },
		{ Id = "TitleStorm", Kind = "Title", Name = "EYE OF THE STORM", Price = 250 },
		{ Id = "TitleUnbroken", Kind = "Title", Name = "THE UNBROKEN", Price = 350 },
		{ Id = "TitleLast", Kind = "Title", Name = "LAST LANTERN", Price = 600 },
		{ Id = "BannerSakura", Kind = "Banner", Name = "SAKURA PLATE", Price = 180, Color = rgb(240, 132, 172) },
		{ Id = "BannerStorm", Kind = "Banner", Name = "STORM PLATE", Price = 220, Color = rgb(70, 92, 130) },
		{ Id = "BannerForge", Kind = "Banner", Name = "FORGE PLATE", Price = 260, Color = rgb(190, 70, 30) },
		{ Id = "BannerFrost", Kind = "Banner", Name = "FROST PLATE", Price = 320, Color = rgb(150, 214, 236) },
		{ Id = "TitleBlade", Kind = "Title", Name = "BLADE OF DAWN", Price = 120 },
		{ Id = "TitleWander", Kind = "Title", Name = "WANDERING FIST", Price = 180 },
		{ Id = "TitleNeon", Kind = "Title", Name = "NEON RONIN", Price = 220 },
		{ Id = "TitleBell", Kind = "Title", Name = "TEMPLE BELL", Price = 300 },
		{ Id = "TitleKing", Kind = "Title", Name = "KING OF THE PASS", Price = 450 },
		-- HIT SPARKS: the colour of the sparks your hits throw (instead of your fighter's colour). Looks only.
		{ Id = "SparkEmber", Kind = "Spark", Name = "EMBER SPARKS", Price = 150, Color = rgb(255, 120, 40) },
		{ Id = "SparkFrost", Kind = "Spark", Name = "FROST SPARKS", Price = 150, Color = rgb(140, 220, 255) },
		{ Id = "SparkJade", Kind = "Spark", Name = "JADE SPARKS", Price = 200, Color = rgb(90, 230, 140) },
		{ Id = "SparkSakura", Kind = "Spark", Name = "SAKURA SPARKS", Price = 200, Color = rgb(255, 150, 200) },
		{ Id = "SparkVoid", Kind = "Spark", Name = "VOID SPARKS", Price = 300, Color = rgb(170, 90, 255) },
		{ Id = "SparkGold", Kind = "Spark", Name = "GOLDEN SPARKS", Price = 500, Color = rgb(255, 214, 80) },
		-- not for coins: Source says where they come from (shown in the shop once owned)
		{ Id = "TitleVip", Kind = "Title", Name = "VIP", Source = "VIP pass" },
		{ Id = "BannerVip", Kind = "Banner", Name = "VIP PLATE", Color = rgb(246, 196, 72), Source = "VIP pass" },
		{ Id = "TitleFounder", Kind = "Title", Name = "FOUNDER", Source = "Founder Pack" },
		{ Id = "BannerFounder", Kind = "Banner", Name = "FOUNDER PLATE", Color = rgb(214, 52, 64), Source = "Founder Pack" },
	},
}

-- ROBUX PRODUCTS (master plan Phase 10). Every Id is 0 until you create it on the Creator Hub (Monetization >
-- Passes / Developer Products) and paste its id here. A product whose Id is 0 is HIDDEN: no button, no
-- "coming soon". Prices are never written here: the shop reads each player's live price from Roblox.
-- The server grants everything (ServerScriptService.Duels.Purchases: one ProcessReceipt, never twice).
-- No paid random items, ever. Nothing sold changes damage, health, speed, meter or matchmaking.
-- the game's Roblox group: players not in it get Roblox's join window after GroupPromptAfter seconds of play
-- (between fights) and just after the tutorial reward; each once a visit, never two within GroupPromptGap
-- seconds (0 = never ask)
DuelConfig.GroupId = 1078713185
DuelConfig.GroupPromptAfter = 420
DuelConfig.GroupPromptGap = 180
-- Roblox's own "rate and comment" window for the game: after this many seconds of play, on a menu, once a visit and
-- never within GroupPromptGap of the group window (Roblox itself shows it to a player at most once a day)
DuelConfig.RatePromptAfter = 900
-- FEEDBACK (the FEEDBACK button on the home menu; you read it on the admin panel's FEEDBACK page)
DuelConfig.Feedback = {
	Kinds = { { Id = "Bug", Name = "A BUG" }, { Id = "Idea", Name = "AN IDEA" }, { Id = "Other", Name = "SOMETHING ELSE" } },
	Min = 4, Max = 300, -- letters in a message
	Gap = 30, PerHour = 5, -- seconds between two messages, messages an hour, per player
	Page = 10, -- messages the admin panel reads at a time
}

DuelConfig.Products = {
	Passes = {
		{ Key = "Vip", Id = 2132447048, Name = "VIP", Lines = { "+50% CLASH COINS FROM MATCHES", "VIP TITLE, NAMEPLATE AND FRAME" }, Grants = { "TitleVip", "BannerVip", "BorderVip" } },
		{ Key = "FighterPass", Id = 2128727186, Name = "FIGHTER PASS", Lines = { "EVERY FUTURE FIGHTER", "ON RELEASE DAY", "(ALL 17 FIGHTERS STAY FREE)" } },
		-- RetireAt: os.time() after which it is no longer sold (owners keep it). 0 = no date set: not sold
		{ Key = "Founder", Id = 2130491225, Name = "FOUNDER PACK", RetireAt = 0, Lines = { "FOUNDER TITLE AND NAMEPLATE" }, Grants = { "TitleFounder", "BannerFounder" } },
	},
	Coins = {
		{ Key = "Coins500", Id = 3748900090, Coins = 500 },
		{ Key = "Coins1400", Id = 3748900193, Coins = 1400 },
		{ Key = "Coins3200", Id = 3748900256, Coins = 3200 },
		{ Key = "Coins7000", Id = 3748900332, Coins = 7000 },
	},
}
-- is a pass on sale right now? (an id, and for a retiring one a date in the future)
function DuelConfig.PassOnSale(pass, now)
	if (tonumber(pass.Id) or 0) <= 0 then
		return false
	end
	if pass.RetireAt ~= nil then
		return (tonumber(pass.RetireAt) or 0) > (now or os.time())
	end
	return true
end
-- PROGRESSION (master plan Phase 9). Every number you may want to tune is here.
-- Pace: a 30-minute session (about 8 VS CPU matches, half won) earns about 160 coins from matches, about 100
-- from the three daily missions and 20-150 from the login gift: a 120-coin banner every session or so, the
-- dearest items over a week. Account level 2 needs one session; level 10 about two weeks of play.
DuelConfig.Progression = {
	-- (account XP per match: RewardConfig)
	-- XP from level L to L+1 = LevelBase + (L - 1) * LevelStep
	LevelBase = 300,
	LevelStep = 60,
	MaxLevel = 100,
	LevelCoins = 25, -- every level up
	BigLevelEvery = 5, -- every 5th level: BigLevelCoins more
	BigLevelCoins = 75,
	LevelTitles = { [10] = "TitleLevel10", [25] = "TitleLevel25", [50] = "TitleLevel50", [75] = "TitleLevel75", [100] = "TitleLevel100" },
	-- fighter mastery: XP per match with that fighter; level L to L+1 costs MasteryBase + (L - 1) * MasteryStep
	Mastery = { Max = 20, Win = 100, Loss = 50, Base = 200, Step = 40, Coins = { [5] = 50, [10] = 75, [15] = 100, [20] = 200 } },
	-- missions count in real matches (online, VS CPU, arcade); never "lose" or "buy"
	Missions = {
		Daily = 3,
		Weekly = 5,
		-- finishing the whole list pays this on top, once a day / once a week
		AllDaily = { Coins = 50, Xp = 150 },
		AllWeekly = { Coins = 200, Xp = 600 },
		Rerolls = 1, -- free rerolls per day (daily missions only)
		Pool = {
			{ Id = "D_Play3", Every = "Daily", Text = "PLAY 3 MATCHES", Stat = "Matches", Goal = 3, Coins = 30, Xp = 100 },
			{ Id = "D_Win2", Every = "Daily", Text = "WIN 2 MATCHES", Stat = "Wins", Goal = 2, Coins = 40, Xp = 120 },
			{ Id = "D_Hits40", Every = "Daily", Text = "LAND 40 HITS", Stat = "Hits", Goal = 40, Coins = 30, Xp = 100 },
			{ Id = "D_Combo5", Every = "Daily", Text = "LAND A 5-HIT COMBO", Stat = "Combo5", Goal = 1, Coins = 35, Xp = 100 },
			{ Id = "D_Ult2", Every = "Daily", Text = "LAND 2 ULTIMATES", Stat = "Ults", Goal = 2, Coins = 40, Xp = 120 },
			{ Id = "D_Special10", Every = "Daily", Text = "HIT WITH ABILITIES 10 TIMES", Stat = "Specials", Goal = 10, Coins = 35, Xp = 100 },
			{ Id = "D_Grab5", Every = "Daily", Text = "LAND 5 GRABS", Stat = "Grabs", Goal = 5, Coins = 35, Xp = 100 },
			{ Id = "D_Fighters2", Every = "Daily", Text = "PLAY 2 DIFFERENT FIGHTERS", Stat = "Fighters", Goal = 2, Coins = 30, Xp = 100 },
			{ Id = "D_Hits80", Every = "Daily", Text = "LAND 80 HITS", Stat = "Hits", Goal = 80, Coins = 45, Xp = 140 },
			{ Id = "D_Combo8", Every = "Daily", Text = "LAND AN 8-HIT COMBO", Stat = "Combo8", Goal = 1, Coins = 45, Xp = 140 },
			{ Id = "W_Play15", Every = "Weekly", Text = "PLAY 15 MATCHES", Stat = "Matches", Goal = 15, Coins = 150, Xp = 500 },
			{ Id = "W_Win8", Every = "Weekly", Text = "WIN 8 MATCHES", Stat = "Wins", Goal = 8, Coins = 175, Xp = 600 },
			{ Id = "W_Hits300", Every = "Weekly", Text = "LAND 300 HITS", Stat = "Hits", Goal = 300, Coins = 150, Xp = 500 },
			{ Id = "W_Ult10", Every = "Weekly", Text = "LAND 10 ULTIMATES", Stat = "Ults", Goal = 10, Coins = 150, Xp = 500 },
			{ Id = "W_Fighters5", Every = "Weekly", Text = "PLAY 5 DIFFERENT FIGHTERS", Stat = "Fighters", Goal = 5, Coins = 150, Xp = 500 },
			{ Id = "W_Arcade", Every = "Weekly", Text = "CLEAR ARCADE MODE", Stat = "ArcadeClears", Goal = 1, Coins = 200, Xp = 600 },
			{ Id = "W_Combo5x5", Every = "Weekly", Text = "LAND 5 COMBOS OF 5+ HITS", Stat = "Combo5", Goal = 5, Coins = 150, Xp = 500 },
			{ Id = "W_Special60", Every = "Weekly", Text = "HIT WITH ABILITIES 60 TIMES", Stat = "Specials", Goal = 60, Coins = 150, Xp = 500 },
			{ Id = "W_Grab25", Every = "Weekly", Text = "LAND 25 GRABS", Stat = "Grabs", Goal = 25, Coins = 150, Xp = 500 },
		},
	},
	-- login gifts: one step per day you play; the cycle never resets after a missed day
	Login = { 20, 25, 30, 40, 50, 60, 150 },
}
-- THE FIRST PLAYERS (Duels.OG): the first Limit players who join from Opens on keep an [OG] tag next to their name and the
-- title "OG", for good. Never sold. Opens is the release, 1 January 2027 00:00 UTC, so test visits before it take no spot:
-- set it to the moment the game goes public (os.time { year, month, day, hour } in UTC). Limit 0 = off.
DuelConfig.OG = { Limit = 250, Opens = os.time({ year = 2027, month = 1, day = 1, hour = 0 }) }
table.insert(DuelConfig.Shop.Items, { Id = "TitleOG", Kind = "Title", Name = "OG", Source = "One of the first " .. DuelConfig.OG.Limit .. " players" })
-- titles from progression (not for coins)
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel10", Kind = "Title", Name = "SHRINE REGULAR", Source = "Account level 10" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel25", Kind = "Title", Name = "LANTERN VETERAN", Source = "Account level 25" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel50", Kind = "Title", Name = "KEEPER OF THE FLAME", Source = "Account level 50" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel75", Kind = "Title", Name = "NIGHT WATCH CAPTAIN", Source = "Account level 75" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel100", Kind = "Title", Name = "ETERNAL LANTERN", Source = "Account level 100" })
for _, r in ipairs(DuelConfig.Roster) do
	table.insert(DuelConfig.Shop.Items, { Id = "TitleMastery_" .. r.Name, Kind = "Title", Name = r.Name .. " MASTER", Source = r.Name .. " mastery 20" })
end

-- THE COSMETIC CATALOGUE (Duels.Cosmetics): skins, trails, effects, emotes, frames, bundles, passes, club, season
local Cosmetics = require(script.Parent:WaitForChild("Cosmetics"))
DuelConfig.Cosmetics = Cosmetics
for _, it in ipairs(Cosmetics.Items) do
	table.insert(DuelConfig.Shop.Items, it)
end
for _, p in ipairs(Cosmetics.Passes) do
	table.insert(DuelConfig.Products.Passes, p)
end
DuelConfig.Products.Bundles = Cosmetics.Bundles

DuelConfig.ShopById = {}
for _, it in ipairs(DuelConfig.Shop.Items) do
	DuelConfig.ShopById[it.Id] = it
end
-- the damage-state face sheet for fighter n wearing skin (an id or nil): the image id, or nil when there is
-- no drawn face for that look (not uploaded, a fighter newer than the sheet, or a skin without its sheet)
function DuelConfig.PortraitSheet(n, skin)
	local P = DuelConfig.Art.Portraits
	if not (P and (tonumber(P.Id) or 0) > 0) or (n and P.Stale and P.Stale[n]) then
		return nil
	end
	local it = skin and DuelConfig.ShopById[skin]
	if it and it.Kind == "Skin" and it.Fighter == n and it.Season and Cosmetics.Uploaded(it) then
		return nil -- (a season skin has no face sheet: the portrait comes from its own frames)
	elseif it and it.Kind == "Skin" and it.Fighter == n and Cosmetics.Uploaded(it) then
		local sid = tonumber(P.SkinId) or 0
		return sid > 0 and sid or nil
	end
	return P.Id
end
-- a big picture ("Bust", "Full", "Hurt", "Eyes", "Card") -> image id and { x, y, w, h } on it; nil: there is none
function DuelConfig.Picture(n, name, skin)
	local P = DuelConfig.Art.Pictures
	local own = P[n]
	local it = skin and DuelConfig.ShopById[skin]
	if not own or (tonumber(own.Id) or 0) <= 0 or not P.Layout[name] or table.find(own.Missing or {}, name) then
		return nil
	elseif it and it.Kind == "Skin" and it.Fighter == n and Cosmetics.Uploaded(it) then
		return nil -- (drawn in their first clothes)
	end
	return own.Id, P.Layout[name]
end
-- ARCADE: one fighter against a ladder of CPU opponents (all different, never yourself), each a full
-- best-of-three; a win moves you up, a loss lets you CONTINUE that stage. What it pays: RewardConfig.
DuelConfig.Arcade = { Stages = 6, Levels = { "Easy", "Easy", "Normal", "Normal", "Hard", "Hard" } }

-- 8-bit music: assets/duels/audio/music/*.ogg from tools/duel_audio.py; 0 = not uploaded yet (silent)
-- music/*.ogg: menu, battle, victory, danger (the low-health heartbeat layer). A stage's own track goes in
-- its Maps/<Id>.lua Music (0 = it plays Battle).
DuelConfig.Music = { Menu = 100076501870659, Battle = 100975938417669, Victory = 137412367105791, Danger = 124465934085683 }

-- interface colours (pixel UI)
-- who is who: P1 / P2 tags over the fighters and their outlines. COLOUR-SAFE swaps to a pair told apart
-- with any colour vision (orange / sky blue); the tags always carry the text too, never colour alone
DuelConfig.PlayerColors = { -- the two sides: RED and BLUE, or orange and teal (SETTINGS > ACCESS > PLAYER COLOURS)
	Standard = { Color3.fromRGB(224, 72, 72), Color3.fromRGB(60, 140, 240) },
	Safe = { Color3.fromRGB(240, 150, 40), Color3.fromRGB(40, 180, 170) },
}

DuelConfig.Ui = { -- THE PALETTE of the pixel interface (docs/ui/README.md). Duels.Theme makes each one's light and dark shade
	Ink = Color3.fromRGB(14, 13, 20), -- outlines, the darkest
	Coal = Color3.fromRGB(30, 29, 38), -- panels
	Navy = Color3.fromRGB(18, 24, 52), -- deep panels
	Plum = Color3.fromRGB(58, 42, 82), -- raised panels, bevels, a button at rest
	Blue = Color3.fromRGB(46, 110, 236),
	Cyan = Color3.fromRGB(92, 232, 246), -- what is selected or in focus
	Red = Color3.fromRGB(214, 52, 64), -- danger, fight, PLAY
	Gold = Color3.fromRGB(246, 196, 72), -- the main action, rewards
	Ember = Color3.fromRGB(236, 130, 50), -- gold's shade, warnings
	Jade = Color3.fromRGB(76, 184, 120), -- success, ticks
	Paper = Color3.fromRGB(240, 236, 226), -- type
	Dim = Color3.fromRGB(168, 164, 192), -- quiet type
}
-- each group of modes has one colour
DuelConfig.UiPlumLight = Color3.fromRGB(122, 90, 178) -- plum where it must stand out on a dark card
DuelConfig.UiGroups = { Casual = "Blue", Ranked = "Gold", Solo = "Red", Practice = "Plum", Friends = "Plum" }
-- item rarities (shop, battle pass)
DuelConfig.UiRarity = { Common = Color3.fromRGB(168, 164, 192), Rare = Color3.fromRGB(46, 110, 236), Epic = Color3.fromRGB(164, 92, 224), Legendary = Color3.fromRGB(246, 196, 72) }
-- THE CANVAS every screen is drawn on, in UI pixels. One UI pixel = a whole number of screen pixels. Half = a half step is
-- allowed when the whole number would leave more than this share of the screen's height unused (2.5 on a maximised window
-- 1920 x 1009, 1.5 on a tablet); 1 = never.
DuelConfig.UiCanvas = { W = 640, H = 360, Half = 0.15 }
-- type sizes in UI pixels: Type for the pixel font, Prose = the smallest and largest a sentence is set in
DuelConfig.UiType = { Steps = { 48, 32, 24, 16, 8 }, Prose = { 8, 12 }, Em = 0.56 } -- Em: the pixel font's letters as a share of Roblox's TextSize (measured from the owner's screen)
-- pictures for the frames (9-slice, assets/ui/frames): 0 = the frame drawn in code
DuelConfig.UiArt = { Panel = 0, Raised = 0, Inset = 0, Button = 0 }
-- how long the interface moves for (seconds): nothing keeps a press waiting longer than Block
DuelConfig.UiMotion = { Micro = 0.08, Short = 0.15, Medium = 0.25, Long = 0.4, Still = 0.1, Wipe = 0.25, Enter = 0.25, Stagger = 0.03, Slide = 8, Press = 0.08, Block = 0.3 }
-- GAME-START INTRO (StarterPlayerScripts.Duels.IntroScene): plays once when you join, before the main menu.
-- Any key, click or tap skips it. The lines are typed one after the other; Heroes fighters flash past
-- (picked at random each time); the logo slams in; then the menu.
-- MAIN MENU news banner: short lines that rotate under your fighter with today's daily missions (true things
-- about the game only; edit freely)
DuelConfig.News = {
	"ALL 17 FIGHTERS ARE FREE TO PLAY",
	"NEW: THE CHARACTERS SCREEN, REBUILT",
	"PARTY MODE: TEAM UP WITH FRIENDS",
	"KNOCKOUT: ONE LIFE EACH",
	"TRAINING: PRACTISE ANY FIGHTER",
}
-- CPU opponents. React = seconds before it answers a swing; Guard / Evade = chance it blocks / dodges it;
-- Think = pause range between decisions; Finish = chance it carries a combo on to the next hit;
-- Plans = how many of its combo routes it knows; Ult = chance it fires a ready ultimate when close.
DuelConfig.Ai = {
	Default = "Normal",
	Order = { "Easy", "Normal", "Hard" },
	-- TRAINING: what the partner does (the pause menu cycles through these in this order). It starts as a
	-- still dummy (the first one): it only moves, blocks or fights once you change it in the pause menu
	Modes = { "stand", "fight", "block", "guardafter", "guardrandom", "jump" },
	ModeNames = { fight = "FIGHT", stand = "STILL DUMMY", block = "BLOCK ALL", guardafter = "BLOCK AFTER HIT", guardrandom = "BLOCK RANDOM", jump = "JUMP", swing = "SWING" },
	Levels = {
		-- Throw: chance to grab you when you sit in your guard at close range; Parry: share of its blocks that may
		-- parry (if the timing is right); Tech: chance to escape a throw; Burst: chance to burst out of a long combo
		Easy = { React = 0.6, Guard = 0.15, Evade = 0.05, Think = { 0.7, 1.4 }, Finish = 0.55, Plans = 4, LowGuard = 0.25, Ult = 0.3, Throw = 0.15, Parry = 0, Tech = 0.1, Burst = 0 },
		Normal = { React = 0.4, Guard = 0.35, Evade = 0.12, Think = { 0.35, 0.9 }, Finish = 0.8, Plans = 7, LowGuard = 0.6, Ult = 0.6, Throw = 0.45, Parry = 0.15, Tech = 0.3, Burst = 0.35 },
		Hard = { React = 0.22, Guard = 0.55, Evade = 0.2, Think = { 0.15, 0.5 }, Finish = 0.95, Plans = 10, LowGuard = 0.85, Ult = 0.9, Throw = 0.75, Parry = 0.3, Tech = 0.55, Burst = 0.7 },
	},
}

-- Controls: default bindings for every action (players rebind them in SETTINGS > CONTROLS; saved per player).
-- Each action has a keyboard key and a gamepad button. Order = the list shown in the controls screen.
DuelConfig.Controls = {
	Order = { "Left", "Right", "Up", "Down", "Jump", "Light", "Heavy", "Ability1", "Ability2", "Ultimate", "Block", "Grab", "Dodge", "Burst", "Emote", "Interact", "Pause" },
	Names = { Left = "MOVE LEFT", Right = "MOVE RIGHT", Up = "UP (HEAVY LAUNCHER)", Down = "CROUCH", Jump = "JUMP", Light = "LIGHT ATTACK", Heavy = "HEAVY ATTACK",
		Block = "BLOCK", Grab = "GRAB", Dodge = "DASH", Ability1 = "ABILITY 1", Ability2 = "ABILITY 2", Ultimate = "ULTIMATE", Burst = "BURST (COMBO ESCAPE)", Emote = "EMOTE", Interact = "INTERACT", Pause = "PAUSE" },
	-- the mouse always works on top of these in a fight: left click = light, right click = heavy
	Keys = { Left = "A", Right = "D", Up = "W", Down = "S", Jump = "Space", Light = "J", Heavy = "K", Ability1 = "Q", Ability2 = "E",
		Ultimate = "R", Block = "F", Grab = "G", Dodge = "LeftShift", Burst = "X", Emote = "T", Interact = "V", Pause = "P" },
	-- the controls version saved with a layout. An older save moves over once: every key still on its old
	-- default takes the new default, every key the player chose stays theirs (Input.LoadBinds)
	KeysVersion = 3,
	OldKeys = {
		[1] = { Left = "A", Right = "D", Jump = "Space", Down = "S", Light = "J", Heavy = "K", Block = "L", Dodge = "LeftShift",
			Ability1 = "U", Ability2 = "I", Ultimate = "O", Burst = "G", Interact = "E", Pause = "P" },
		[2] = { Left = "A", Right = "D", Jump = "Space", Down = "S", Light = "E", Heavy = "R", Block = "F", Dodge = "Q",
			Ability1 = "One", Ability2 = "Two", Ultimate = "G", Burst = "X", Emote = "T", Interact = "V", Pause = "P" },
	},
	-- gamepad: B dashes; B with the stick towards a fighter within arm's reach grabs. Grab also has its own button
	Pad = { Left = "DPadLeft", Right = "DPadRight", Up = "DPadUp", Down = "DPadDown", Jump = "ButtonA", Light = "ButtonX", Heavy = "ButtonY",
		Block = "ButtonL2", Grab = "ButtonL3", Dodge = "ButtonB", Ability1 = "ButtonR1", Ability2 = "ButtonL1", Ultimate = "ButtonR2", Burst = "ButtonR3", Emote = "ButtonSelect", Interact = "Thumbstick2", Pause = "ButtonStart" },
	-- SETTINGS > ACCESS > ONE-HANDED KEYS: everything under the left hand (the gamepad is unchanged)
	OneHanded = { Left = "A", Right = "D", Up = "W", Down = "S", Jump = "Space", Light = "F", Heavy = "R", Block = "LeftShift", Grab = "C",
		Dodge = "LeftControl", Ability1 = "Q", Ability2 = "E", Ultimate = "G", Burst = "X", Emote = "T", Interact = "V", Pause = "Z" },
	-- keys nobody may bind (Roblox uses them; Backspace is BACK on every menu)
	Reserved = { Escape = true, Backspace = true, F9 = true, F10 = true, F11 = true, F12 = true, Slash = true, Backquote = true, Tab = true },
}

-- Match flow (online duels and VS CPU; TRAINING has no rounds). Seconds.
DuelConfig.Rounds = {
	ToWin = 2, -- best of three
	RoundTime = 60,
	VersusTime = 3.2, -- the versus screen before round 1 (Scenes.Versus)
	IntroTime = 1.6, -- "ROUND n"; FIGHT! bursts on the frame control is given (Scenes.Round, Scenes.Fight)
	KoTime = 2.5, -- the round's end: K.O. / TIME, the winner's pose (Scenes.Ko)
	KoSlow = { For = 0.7, Rate = 0.35, Until = 1.2 }, -- the final blow in slow motion: this long, at this speed; caught up by Until
	KoFall = 1.1, -- the longest a beaten fighter is drawn in the air (seconds)
	KoBounce = { Time = 0.32, Height = 0.8 }, -- the loser's bounce as they hit the floor (seconds, studs)
	EntranceTime = 2.4, -- round 1: after the versus screen, each fighter makes their entrance (Entrances below)
}

-- ENTRANCES: how each fighter arrives as a match opens (round 1, after the versus screen, before ROUND 1).
-- Told with the fighter's own animations and moves only: no effects laid over them. Every fighter has one,
-- free; nothing to buy. Drawn by the client (Duels.Entrance plays it on the fighter's sprite: the body
-- itself already stands on its mark, so the fight is never affected).
-- Steps play in order, then the fighter idles. Each step: Anim (a v2 animation), Dur (seconds), Rate (the
-- animation's speed, default 1), Ease ("In" | "Out" | "InOut" | "Linear"), Arc (studs of hop added over the
-- step), Flicker (the sprite blinks in and out, more present as the step goes on), and To = the channels at
-- the step's end (From = the step's start; each step starts where the last ended):
--   X  studs BEHIND the mark (away from the opponent)     Y  studs above the floor
--   A  transparency (1 = unseen)                          W, H  width / height (H grows up from the feet)
--   Dark  0..1 the sprite drawn darker (a shadow, 1 = black)
-- Before the first step the fighter is held at its From (off stage, unseen ...), so the versus screen never
-- hides a half-played entrance. Slot 2 (and 4) start Stagger seconds after slot 1 (and 3).
DuelConfig.Entrances = {
	Stagger = 0.4,
	Start = { X = 0, Y = 0, A = 0, W = 1, H = 1, Dark = 0 },
	KODI = { Say = "Prowls in low, then rears up", Steps = {
		{ Anim = "crouch_idle", Dur = 0.85, From = { X = 11 }, To = { X = 0 }, Ease = "Out" },
		{ Anim = "victory", Dur = 1.05 },
	} },
	VOLT = { Say = "Drops from the sky like a crashing mech", Steps = {
		{ Anim = "fall", Dur = 0.5, From = { Y = 22 }, To = { Y = 0 }, Ease = "In" },
		{ Anim = "land", Dur = 0.45, Rate = 0.6 },
		{ Anim = "block_hold", Dur = 0.55 },
	} },
	GANTO = { Say = "Fades in at prayer, then rises to guard", Steps = {
		{ Anim = "crouch_idle", Dur = 0.8, From = { A = 1 }, To = { A = 0 }, Ease = "Out" },
		{ Anim = "getup", Dur = 0.45 },
		{ Anim = "block_hold", Dur = 0.55 },
	} },
	ODO = { Say = "Vaults in on the staff", Steps = {
		{ Anim = "rise", Dur = 0.4, From = { X = 12 }, To = { X = 5, Y = 6 }, Ease = "Out" },
		{ Anim = "fall", Dur = 0.35, To = { X = 0, Y = 0 }, Ease = "In" },
		{ Anim = "land", Dur = 0.3 },
		{ Anim = "special1", Dur = 0.7 },
	} },
	BRAKKA = { Say = "Leaps in, cleaver first", Steps = {
		{ Anim = "jump_start", Dur = 0.2, From = { X = 13 } },
		{ Anim = "Air", Dur = 0.55, To = { X = 0 }, Arc = 7, Ease = "Linear" },
		{ Anim = "Spike", Dur = 0.55 },
		{ Anim = "crouch_idle", Dur = 0.35 },
	} },
	SEIRYU = { Say = "Steps out through an unseen door", Steps = {
		{ Anim = "idleA", Dur = 0.7, From = { X = 1.6, W = 0, A = 0.3 }, To = { W = 1, A = 0 }, Ease = "InOut" },
		{ Anim = "walkA", Dur = 0.5, To = { X = 0 }, Rate = 0.8 },
		{ Anim = "special2", Dur = 0.7 },
	} },
	MARLO = { Say = "Sprints in and skids to a stop", Steps = {
		{ Anim = "walkA", Dur = 0.55, From = { X = 16 }, To = { X = 1.2 }, Rate = 2.2, Ease = "Linear" },
		{ Anim = "dodge_back", Dur = 0.3, To = { X = 0 }, Ease = "Out" },
		{ Anim = "victory", Dur = 0.95 },
	} },
	NYX = { Say = "Glitches in like a bad signal", Steps = {
		{ Anim = "idleA", Dur = 0.9, From = { X = 0.6 }, To = { X = 0 }, Flicker = 14 },
		{ Anim = "special1", Dur = 0.75 },
	} },
	RIME = { Say = "Glides in on a sheet of ice", Steps = {
		{ Anim = "dodge_forward", Dur = 0.75, From = { X = 14 }, To = { X = 0 }, Ease = "Out", Rate = 0.4 },
		{ Anim = "block_hold", Dur = 0.4 },
		{ Anim = "idleA", Dur = 0.4 },
	} },
	SUMI = { Say = "Bows, and the doll bows with her", Steps = {
		{ Anim = "walkA", Dur = 0.9, From = { X = 7 }, To = { X = 0 }, Rate = 0.8, Ease = "Linear" },
		{ Anim = "victory", Dur = 0.8 },
	} },
	TINK = { Say = "Bounces in, three hops", Steps = {
		{ Anim = "rise", Dur = 0.32, From = { X = 12 }, To = { X = 7 }, Arc = 3.2, Ease = "Linear" },
		{ Anim = "rise", Dur = 0.28, To = { X = 3 }, Arc = 2.2, Ease = "Linear" },
		{ Anim = "rise", Dur = 0.24, To = { X = 0 }, Arc = 1.2, Ease = "Linear" },
		{ Anim = "land", Dur = 0.25 },
		{ Anim = "victory", Dur = 0.7 },
	} },
	AUREL = { Say = "Flies down on his wings",
		-- (his own drawn entrance: where he is, { seconds, X, Y }, while the wings carry him down)
		Fly = { { 0, 11, 12 }, { 0.26, 5.5, 6.5 }, { 0.46, 2.6, 4 }, { 0.66, 0.8, 2.2 }, { 0.88, 0, 0 } }, Steps = {
		{ Anim = "dodge_forward", Dur = 0.75, From = { X = 12, Y = 14 }, To = { X = 0, Y = 0 }, Ease = "Out", Rate = 0.35 },
		{ Anim = "land", Dur = 0.35 },
		{ Anim = "victory", Dur = 0.85 },
	} },
	PIP = { Say = "Rises up out of the ink", Steps = {
		{ Anim = "crouch_idle", Dur = 0.7, From = { H = 0, Dark = 1 }, To = { H = 1, Dark = 0.6 }, Ease = "Out" },
		{ Anim = "getup", Dur = 0.45, To = { Dark = 0 } },
		{ Anim = "special1", Dur = 0.6 },
	} },
	GRIMHOLD = { Say = "Kneels at his hammer, then lifts it", Steps = {
		{ Anim = "walkA", Dur = 1.0, From = { X = 9 }, To = { X = 0 }, Rate = 0.7, Ease = "Linear" },
		{ Anim = "Launch", Dur = 0.8, Rate = 0.8 },
	} },
	TESSHIN = { Say = "Sits still, and cuts a falling leaf in two", Steps = {
		{ Anim = "idleA", Dur = 0.35, From = { X = 16, A = 1 }, To = { X = 16, A = 1 } },
		{ Anim = "dodge_forward", Dur = 0.16, From = { X = 16, A = 0 }, To = { X = 0 }, Ease = "Out" },
		{ Anim = "crouch_idle", Dur = 0.75 },
		{ Anim = "getup", Dur = 0.4 },
	} },
	KAGE = { Say = "Steps out of their own shadow", Steps = {
		{ Anim = "crouch_idle", Dur = 0.8, From = { A = 1, Dark = 1 }, To = { A = 0, Dark = 1 }, Ease = "Out" },
		{ Anim = "getup", Dur = 0.45, To = { Dark = 0 } },
		{ Anim = "special2", Dur = 0.55 },
	} },
	VESPER = { Say = "Flips in over the top", Steps = {
		{ Anim = "Air2", Dur = 0.6, From = { X = 10, Y = 10 }, To = { X = 0, Y = 0 }, Arc = 3, Ease = "Linear" },
		{ Anim = "crouch_idle", Dur = 0.3 },
		{ Anim = "victory", Dur = 0.9 },
	} },
}

DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

-- Many matches on one server: each match instance (online pair, VS CPU, arcade, training, tutorial) gets its
-- own invisible stage, Spacing studs along X from the last, so up to Max run side by side.
DuelConfig.Matches = { Max = 20, Spacing = 500 }

-- PARTY: play with friends. A party lives on one server: create one (a short code), friends join with the
-- code, from an invite sent to a player on this server, or from a Roblox game invite (whose launch data
-- carries the code and this server, so a friend who lands on another server is sent here).
-- 1V1: two members, one a side. 2V2: two a side at most; empty seats are CPU fighters (always labelled CPU).
-- Party matches are friendly: Duel rules, no ranked stats or leaderboards.
-- GRAPHICS QUALITY (SETTINGS > ACCESS). Low: fewer particles, no screen-wide effects, simpler stage animation.
-- Auto starts High and drops to Low for the session when the frame rate stays under Fps for Seconds
DuelConfig.Quality = { Auto = { Fps = 48, Seconds = 4 }, Low = true, High = true }

DuelConfig.Party = {
	Max = 4,
	CodeLength = 4,
	CodeChars = "ACDEFHJKLMNPRTVWXY3479", -- no look-alikes (0/O, 1/I, 5/S ...)
	InviteTime = 30, -- seconds an invite can be accepted
	InviteGap = 10, -- seconds before the same player can be invited again by the same person (no pop-up spam)
	Modes = { "1v1", "2v2" },
	-- what a party is for, in the order of the lobby's tabs, and the words an invite uses
	PlanOrder = { "Casual2", "Ranked2", "Private" },
	Plans = { Casual2 = "CASUAL 2V2", Ranked2 = "RANKED 2V2", Private = "PRIVATE MATCH" },
	CpuLevel = "Normal", -- the CPU fighters that fill empty 2v2 seats
	MinPlayers = 2,
}

-- the side a slot fights for: 1 and 3 left, 2 and 4 right
function DuelConfig.MarkOf(slot, size)
	return ((size or 2) > 2 and DuelConfig.Arena.TeamSpawns or DuelConfig.Arena.Spawns)[slot] or 0
end

function DuelConfig.TeamOf(slot)
	if type(slot) ~= "number" or slot < 1 then
		return 0
	end
	return (slot - 1) % 2 + 1
end

-- ONLINE: waiting alone for an opponent, after this many seconds you are offered a CPU match instead
-- (always shown as a CPU). LEADERBOARDS: online wins and the best online win streak (Duels.Leaderboard)
DuelConfig.Online = {
	-- Per: a new store every ranked season / week. Packed: the value carries win rate and main fighter too.
	-- (DuelBoardWins_v1, the old all-time wins board, is no longer shown; its data is left as it is)
	Boards = {
		{ Id = "Ranked1", Name = "RANKED 1V1", Unit = "RP", Ladder = "One", Store = "DuelRankOne_S", Per = "Season", Packed = true, Depth = 500 },
		{ Id = "Ranked2", Name = "RANKED 2V2", Unit = "RP", Ladder = "Two", Store = "DuelRankTwo_S", Per = "Season", Packed = true, Depth = 500 },
		{ Id = "Casual", Name = "CASUAL WINS", Unit = "WINS THIS WEEK", Store = "DuelCasualWeek_", Per = "Week", Packed = true },
		{ Id = "Arcade", Name = "ARCADE CLEARS", Unit = "CLEARS", Store = "DuelBoardArcade_v1", Packed = true },
		{ Id = "Streak", Name = "WIN STREAK", Unit = "WINS IN A ROW", Store = "DuelBoardStreak_v1" },
	},
	BoardSize = 100, -- rows shown
	FriendsRefresh = 300, -- seconds a player's friends list is kept
	FriendsAsk = 25, -- friends outside the top looked up one by one, at most
	BoardRefresh = 60, -- seconds a fetched board is kept before asking the DataStore again
	BoardWriteGap = 60, -- seconds between one player's leaderboard writes (the last value always goes out)
}

-- KNOCKOUT: the second ruleset (Duel stays the default). Platforms, ring-outs, damage percent and lives.
-- Every Knockout number lives here, so tuning it never changes Duel. A map may give its own Knockout =
-- { HalfWidth, Platforms = { { X, Y, W } } }; otherwise Stage below is used.
DuelConfig.Knockout = {
	Lives = 3,
	Time = 240, -- seconds; at time: more lives wins, then lower damage, then sudden death
	SuddenDeath = { Percent = 150, Time = 60 }, -- one life each from this damage; still level after Time: a draw
	Growth = 80, -- knockback = knock * (1 + damage / Growth)
	Lift = 9, -- extra upward speed per step of growth, so heavy damage sends fighters up and out
	StunGrowth = 0.4, -- how much of the growth also lengthens the flight (the push), not the hitstun
	MaxScale = 4.5, -- knockback never grows past this many times the base
	MinFly = 0.25, -- shortest flight a hit gives at high damage (seconds)
	Stage = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 6 }, { X = 8, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 7 } } },
	Blast = { Side = 16, Top = 34, Bottom = -14 }, -- past the stage edge, above, below: a lost life
	Respawn = { Height = 12, Protect = 2, Sink = 1.5 }, -- the lantern platform: height over the stage, seconds, studs/s
	Air = { Jumps = 1, FastFall = 70, DodgeSpeed = 22, DropTime = 0.3 }, -- extra jumps, fast fall speed, air dodge, drop-through
	Recover = { Up = 56, Drift = 8 }, -- the recovery special (Rise, or an equal updraft): once per airtime
	RecoverName = "UPDRAFT", -- what fighters without Rise call their recovery
	Heat = { { 0, { 255, 255, 255 } }, { 60, { 255, 200, 60 } }, { 120, { 230, 50, 40 } } }, -- damage colours on the HUD
	Camera = { Margin = 8, MinScale = 2, MaxScale = 4 }, -- whole-number zoom steps between these pixel scales
}

-- THE ADMIN PANEL (Duels.Admin): who may use it. Always: the place's owner (the user who owns it, or the owner
-- (rank 255) of the group that owns it) and anyone in Studio. Add more by UserId here (e.g. { 12345678 }).
-- Admin actions only ever change the admin's OWN profile; nobody else's data can be touched from the panel.
DuelConfig.Admins = {}
DuelConfig.AdminCoinsMax = 100000 -- the most coins one press adds or takes

-- Server checks on what clients send (Duels.Security)
DuelConfig.Security = {
	-- messages per second (refill) and burst, per player; extra messages are dropped
	Rates = {
		Combat = { 30, 60 }, -- Attack, Heavy, Special, Ultimate, Block, Dodge, Throw, Burst
		Menu = { 4, 10 }, -- picks, modes, shop, settings, rematch
		Ui = { 2, 8 }, -- what a screen counted (analytics only)
		Default = { 10, 20 },
	},
	MaxStringLength = 40,
	-- a body its owner moves faster than this for longer than Burst seconds is put back where it was. (Burst is
	-- what a slow connection saves up: its body stands still for a moment, then covers the ground at once)
	MaxSpeed = 48, -- studs/s (a dash is 26; anything faster is announced by the server: FastSpeed)
	Burst = 0.2,
	MaxAir = 6, -- DUEL: seconds a body may stay off the floor before it is set down (nothing in the game keeps one up)
	AirHeight = 2, -- studs above the floor that count as off it
}


-- ACHIEVEMENTS (PROFILE). Earned in the game from the saved numbers; Badge is the Roblox badge to award as
-- well (0 = not created yet: the achievement still counts in game, no badge is given). Stat:
--   Wins (all match wins)  BestCombo  BestStreak (real matches won in a row)  Endings (arcade endings seen)
--   Played (different fighters used in real matches)  Mastered (highest mastery level)  Level  Tutorial (0 / 1)
-- Coins: CLASH COINS paid once when it is earned (Progress.Achievements)
DuelConfig.Achievements = {
	{ Id = "FirstWin", Name = "FIRST LIGHT", Text = "Win a match", Stat = "Wins", Goal = 1, Badge = 0, Coins = 50 },
	{ Id = "Wins10", Name = "TEN LANTERNS", Text = "Win 10 matches", Stat = "Wins", Goal = 10, Badge = 0, Coins = 100 },
	{ Id = "Wins50", Name = "FIFTY LANTERNS", Text = "Win 50 matches", Stat = "Wins", Goal = 50, Badge = 0, Coins = 300 },
	{ Id = "Combo10", Name = "TEN-HIT STRING", Text = "Land a 10-hit combo", Stat = "BestCombo", Goal = 10, Badge = 0, Coins = 150 },
	{ Id = "Streak5", Name = "ON A ROLL", Text = "Win 5 matches in a row", Stat = "BestStreak", Goal = 5, Badge = 0, Coins = 150 },
	{ Id = "Arcade1", Name = "FIRST ENDING", Text = "Clear ARCADE once", Stat = "Endings", Goal = 1, Badge = 0, Coins = 150 },
	{ Id = "ArcadeAll", Name = "EVERY STORY TOLD", Text = "See every fighter's ending", Stat = "Endings", Goal = #DuelConfig.Roster, Badge = 0, Coins = 500 },
	{ Id = "Played", Name = "WELL TRAVELLED", Text = "Play a match with every fighter", Stat = "Played", Goal = #DuelConfig.Roster, Badge = 0, Coins = 300 },
	{ Id = "Master", Name = "TRUE MASTER", Text = "Reach mastery " .. DuelConfig.Progression.Mastery.Max .. " with a fighter", Stat = "Mastered", Goal = DuelConfig.Progression.Mastery.Max, Badge = 0, Coins = 400 },
	{ Id = "Level10", Name = "RISING FLAME", Text = "Reach level 10", Stat = "Level", Goal = 10, Badge = 0, Coins = 150 },
	{ Id = "Level50", Name = "ETERNAL FLAME", Text = "Reach level 50", Stat = "Level", Goal = 50, Badge = 0, Coins = 500 },
	{ Id = "Student", Name = "GOOD STUDENT", Text = "Finish the TUTORIAL", Stat = "Tutorial", Goal = 1, Badge = 0, Coins = 0 },
}

-- RESERVE: fighters who left the roster but may come back as a new release. Not shown or playable anywhere;
-- to bring one back, move Entry into DuelConfig.Roster and its Ult / Stats into their tables.
-- (HAYATE's art: assets/duels/source/sheets/09_hayate.webp and assets/duels/source/v2/09_hayate/; his arcade
-- ending is kept here too: move it back into Endings.lua.)
DuelConfig.Reserve = {
	LIN = {
		Entry = { Name = "LIN", Title = "Charm Keeper", Style = "Talisman palm", Accent = rgb(80, 180, 120),
			Kit = { Ult = "RINGING BELLS" },
			Lore = "Her charms ring before trouble arrives, and this year they have not stopped. She came to find what is coming. ODO is her oldest friend; TESSHIN's sword makes her bells go silent, which frightens her more." },
		Ult = { "Bell", rgb(120, 230, 160), rgb(255, 230, 140) },
		Stats = { 2, 3, 3, 4, "Medium" }, Trim = 1.02,
		Sheets = { 116575304696422, 119046454614669 }, -- her uploaded fighter_10_1.png and _2 (the sheets: assets/duels/reserve/lin/, the strips: assets/duels/source/v2/10_lin/)
		Skin = { Name = "LIN: PLUM BLOSSOM", Sheets = { 112105636078334 }, UltSheet = 81129244207229, Recolor = { 170, 0.9, 1.05 }, Desc = "Charms tied for the spring festival." },
		Grab = { Hold = { 1.8, 0 }, Lift = { -1.8, 1.4 }, Release = 0.32, Knock = 14, Up = 18, Back = true, Look = "Palm" },
		Fx = { Trail = "Charm", Mote = { rgb(246, 132, 178), 2, 5 } },
		Abilities = {
			Q = { Name = "CHARM TOSS", Kind = "Shot", Text = "Eats one enemy projectile on its way", Sound = "Bell", Cooldown = 4,
				Startup = 0.14, Active = 0.06, Recovery = 0.3,
				Steps = {
					{ At = 0.14, Shot = { Speed = 28, Range = 22, Radius = 1.1, Eats = 1, Damage = 10, Knock = 9, KnockUp = 5, HitStun = 0.5, Look = "Charm" } },
				}, Cpu = { Near = 5, Far = 18 } },
			E = { Name = "LOTUS PALM", Kind = "Counter", Text = "Catches a strike and answers with a palm", Sound = "Bell", Cooldown = 6,
				Startup = 0.05, Active = 0.4, Recovery = 0.32, Show = { { 0, "block_hold" }, { 0.45, "special2", 3 } }, Cues = { { At = 0, Fx = "Lotus", Time = 0.42 } },
				Counter = { 0.03, 0.45, { Damage = 15, Knock = 18, KnockUp = 10, HitStun = 0.7, Look = "PalmPink" } },
				Steps = {}, Cpu = { Near = 0, Far = 4, Threat = true } },
		},
		Ultimate = { Startup = 0.4, Active = 1.0, Recovery = 0.6,
			Steps = {
				{ At = 0.5, Shot = { Speed = 36, Range = 10, Radius = 1, Damage = 8, Knock = 0, HitStun = 0.75, Pull = 2.4, Look = "Charm" } },
				{ At = 1.0, Window = 0.1, Hit = { Reach = 3.6, Height = 3.6, Damage = 22, Knock = 20, KnockUp = 10, HitStun = 0.75, Final = true, Look = "Bell" } },
			} },
		Cine = { Look = "Charm", Beats = { 0.1, 0.4, 0.7, 0.85, 1.0 } },
		Entrance = { Say = "Floats down softly", Steps = {
			{ Anim = "fall", Dur = 1.1, From = { Y = 9, A = 0.6 }, To = { Y = 0, A = 0 }, Ease = "Out", Rate = 0.4 },
			{ Anim = "land", Dur = 0.3, Rate = 0.8 },
			{ Anim = "special2", Dur = 0.55 },
		} },
		Rivals = { { "ODO", "LIN", "OLD FRIENDS, ONE WISH.", "FORGIVE ME, LIN. THE TREES CANNOT WAIT.", "GO HOME AND REST, ODO. I WILL KEEP WATCH." },
			{ "TESSHIN", "LIN", "THE SWORD THAT SILENCES BELLS.", "YOUR BELLS ARE RIGHT TO BE AFRAID.", "LISTEN. THEY ARE RINGING AGAIN." } },
		Quotes = { "THE BELLS RANG FOR YOU. I AM SORRY.", "TAKE A CHARM. YOU NEED ONE.", "SOMETHING WORSE IS COMING. REST NOW." },
		Ending = { Title = "THE QUIET BELLS", Lines = {
			"Lin finally learns what the charms were warning her about: the wish itself.",
			"She seals the Lantern with a talisman of her own making and gives the key to Odo.",
			"Her bells are quiet now. Near Tesshin, they have started to ring softly, as if to say hello.",
		} },
	},
	HAYATE = {
		Entry = { Name = "HAYATE", Title = "Glaive of the Pass", Style = "Polearm", Accent = rgb(200, 200, 210),
		Kit = { Ult = "NO ONE PASSES" }, -- (his abilities were PASS THRUST and GLAIVE LIFT: write both in Abilities.lua if he returns)
		Lore = "Guards the only mountain road to the shrine. Every fighter here walked past him, except KAGE, who did not. He came down to find out how." },
		Ult = { "Iai", rgb(230, 230, 240), rgb(140, 170, 220) },
		Stats = { 4, 3, 3, 2, "Medium" },
		Sheet = 125527862145984, -- his uploaded fighter_09_1.png
		Ending = { Title = "THE PASS STAYS OPEN", Lines = {
			"Hayate returns to the mountain pass with the Lantern strapped to the glaive.",
			"He hangs it at the top of the road, so travellers can find their way in the dark.",
			"For the first time, no one has to pass him. He waves them through.",
		} },
	},
}

return DuelConfig
