--[[
	ABILITIES  (ReplicatedStorage.Duels.Abilities)   every fighter's two abilities (Q and E), as data
	Pure numbers and names: DuelConfig turns each into a move, "Q_<NAME>" and "E_<NAME>", when it loads. The
	server runs them (AbilityServer.lua), the client predicts their movement (Moves.Drive / Moves.Kicks), the
	sprites follow Show, Fx draws Look / Cues, UISound plays Sound. Change a number here and everything follows.

	List[NAME].Q / .E = {
	  Name, Text (the select screen's line), Kind (the icon and the word on the move card: Kinds below), Sound
	  Cooldown (3 to 8 seconds), Startup, Active, Recovery   seconds; Startup ends when the first blow is out
	  Drive = { { from, to, studs } }   carries the body forward (negative: back) over that span
	  Stop = studs                       ...but no nearer than this to a foe in the way (without it a rush runs past them)
	  Kicks = { { at, speed } }         one push up (positive) or down (negative), studs per second
	  Show = { { at, animation, first frame, last frame } }   what is drawn from `at` on, spread over the time to the
	          next entry. Left out: the ability's own art (special1 for Q, special2 for E), wind-up / impact / follow-through
	  Cues = { { At, Fx, Time, Ahead } }   effects on the attacker (Fx.CueLooks)
	  Invuln = { from, to }             cannot be touched
	  Armour = { from, to, Hits }       this many blows hurt but do not stop it (never a grab or an ultimate)
	  Counter = { from, to, Hit }       a strike that lands now is turned into Hit on the one who threw it; shots are
	                                    cut out of the air. Shots and grabs never trigger Hit
	  Answer = { Startup, Active, Recovery, Show }   the counter's own blow, when it is not the usual quick one
	  Charge = { Max, Damage, Knock }   hold the button up to Max seconds; full charge multiplies by these
	            Armour = blows that hurt but do not stop the wind-up; Show = { first, last frame } drawn while held
	  Steps, in order, each At seconds from the press, one of:
	    Hit   = { Reach, Height or Rows, Damage, Knock, KnockUp, HitStun, Look }, tested over Window seconds; Both = both sides
	            Duck = passes over a crouch
	    Land  = { Until, Hit }          waits for the feet to touch the floor, then strikes
	    Shot  = { Speed, Range, Radius, Up, Gravity, Ground, Eats, Burst, ...a Hit's numbers }. Up + Gravity = thrown in an
	            arc; Eats = destroys this many enemy projectiles on its way; Burst = a Zone it leaves where it ends
	    Zone  = { Ahead, Width, Height, Arm, Time, Hit or Slow, Once, Look }   a place on the floor (Width: each side)
	            Foe = studs: under the nearest foe in front, if one is that near (else Ahead)
	    Wall  = { Ahead, Width, Height, Time, Hp }   solid: stops bodies and enemy shots
	    Blink = { To = "Behind" | "Above" | "Back", Range, Dist, Rise }   moves the body in an instant
	  Pull = studs on a Hit: a clean one drags them to this far in front (never past the attacker, never away)
	  Marks / Marked: a clean Hit or Shot with Marks ties whoever it lands on; a later Hit with Marked lands on them
	          wherever they are, unless they got out of it (or he was stopped) first, and on nobody else
	  Slow = { Time, Mul } on a Hit or Zone: they walk and run at Mul of their speed
	  Cpu = { Near, Far, Air, Threat }  when the CPU uses it: distance in studs; Air = the rival is in the air;
	          Threat = in answer to an attack
	}
	Kinds[kind] = { Label, Icon }      Order = { "Q", "E" }
]]
local Abilities = {}

Abilities.Order = { "Q", "E" }
Abilities.MinCooldown, Abilities.MaxCooldown = 3, 8

Abilities.Kinds = {
	Rush = { Label = "RUSH", Icon = "Dash" },
	Shot = { Label = "PROJECTILE", Icon = "Wave" },
	Rise = { Label = "UPPERCUT", Icon = "Rise" },
	Beam = { Label = "BEAM", Icon = "Beam" },
	Trap = { Label = "TRAP", Icon = "Trap" },
	Blink = { Label = "TELEPORT", Icon = "Blink" },
	Counter = { Label = "COUNTER", Icon = "Shield" },
	Slam = { Label = "LEAP SLAM", Icon = "Slam" },
	Wall = { Label = "WALL", Icon = "Wall" },
	Charge = { Label = "CHARGE", Icon = "Fist" },
	Push = { Label = "PUSH", Icon = "Burst" },
	Pull = { Label = "PULL", Icon = "Grab" },
}

Abilities.List = {
	KODI = {
		Q = { Name = "MAUL RUSH", Kind = "Rush", Text = "Three claw swipes while running in", Sound = "Claw", Cooldown = 4,
			Startup = 0.14, Active = 0.38, Recovery = 0.3, Drive = { { 0.08, 0.48, 5.5 } },
			Show = { { 0, "J1" }, { 0.24, "J2" }, { 0.4, "special1" } },
			Steps = {
				{ At = 0.14, Hit = { Reach = 3.4, Height = 3.6, Damage = 4, Knock = 3, HitStun = 0.36, Look = "Claw" } },
				{ At = 0.29, Hit = { Reach = 3.4, Height = 3.6, Damage = 4, Knock = 3, HitStun = 0.38, Look = "Claw" } },
				{ At = 0.46, Hit = { Reach = 3.7, Height = 4, Damage = 7, Knock = 15, KnockUp = 9, HitStun = 0.58, Look = "Claw" } },
			}, Cpu = { Near = 0, Far = 7 } },
		E = { Name = "ELDER ROAR", Kind = "Push", Text = "Shrugs off two hits and roars them away", Sound = "Roar", Cooldown = 6,
			Startup = 0.28, Active = 0.14, Recovery = 0.36, Armour = { 0, 0.36, 2 },
			Show = { { 0, "ult_start", 1, 2 }, { 0.28, "special2" } }, Cues = { { At = 0.28, Fx = "Roar", Time = 0.3, Ahead = 2 } },
			Steps = {
				{ At = 0.28, Window = 0.14, Hit = { Reach = 5.2, Height = 5, Damage = 7, Knock = 28, KnockUp = 6, HitStun = 0.55, Look = "Roar" } },
			}, Cpu = { Near = 0, Far = 4.5, Threat = true } },
	},
	VOLT = {
		Q = { Name = "OVERCLOCK", Kind = "Rush", Text = "A lightning-fast rushing punch", Sound = "Zap", Cooldown = 3.5,
			Startup = 0.12, Active = 0.2, Recovery = 0.3, Drive = { { 0.08, 0.3, 9 } }, Cues = { { At = 0.08, Fx = "Volts", Time = 0.24 } },
			Steps = {
				{ At = 0.12, Window = 0.2, Hit = { Reach = 3.2, Height = 3.4, Damage = 13, Knock = 14, KnockUp = 8, HitStun = 0.56, Look = "Shock" } },
			}, Cpu = { Near = 0, Far = 9.5 } },
		E = { Name = "VISOR BEAM", Kind = "Beam", Text = "A beam at head height that slows. Duck it", Sound = "Beam", Cooldown = 5,
			Startup = 0.24, Active = 0.12, Recovery = 0.36, Cues = { { At = 0, Fx = "Charge", Time = 0.24 }, { At = 0.24, Fx = "Beam", Time = 0.12, Ahead = 6.4 } },
			Steps = {
				{ At = 0.24, Window = 0.12, Hit = { Reach = 13, Rows = { 2.2, 4.6 }, Duck = true, Damage = 9, Knock = 6, HitStun = 0.42, Slow = { Time = 1.5, Mul = 0.55 }, Look = "Shock" } },
			}, Cpu = { Near = 5, Far = 12 } },
	},
	GANTO = {
		Q = { Name = "TEMPLE RUSH", Kind = "Rush", Text = "Three palms, the last one sends them back", Sound = "Palm", Cooldown = 4,
			Startup = 0.14, Active = 0.4, Recovery = 0.32, Drive = { { 0.06, 0.5, 5 } },
			Show = { { 0, "J1" }, { 0.24, "J2" }, { 0.4, "special1" } },
			Steps = {
				{ At = 0.14, Hit = { Reach = 3.4, Height = 3.6, Damage = 4, Knock = 3, HitStun = 0.38, Look = "Palm" } },
				{ At = 0.31, Hit = { Reach = 3.4, Height = 3.6, Damage = 4, Knock = 3, HitStun = 0.4, Look = "Palm" } },
				{ At = 0.48, Hit = { Reach = 3.7, Height = 3.8, Damage = 8, Knock = 18, KnockUp = 8, HitStun = 0.6, Look = "PalmBig" } },
			}, Cpu = { Near = 0, Far = 7 } },
		E = { Name = "RISING PRAYER", Kind = "Rise", Text = "An uppercut nothing can stop as it starts", Sound = "Palm", Cooldown = 6,
			Startup = 0.1, Active = 0.16, Recovery = 0.46, Invuln = { 0, 0.26 }, Drive = { { 0.1, 0.26, 1.2 } }, Kicks = { { 0.1, 22 } },
			Cues = { { At = 0, Fx = "Prayer", Time = 0.26 } },
			Steps = {
				{ At = 0.1, Window = 0.16, Hit = { Reach = 3.3, Rows = { 0.8, 7 }, Damage = 11, Knock = 4, KnockUp = 29, HitStun = 0.7, Look = "Palm" } },
			}, Cpu = { Near = 0, Far = 3.4, Air = true, Threat = true } },
	},
	ODO = {
		Q = { Name = "VINE HOOK", Kind = "Pull", Text = "Hooks them on a vine and yanks them in. Duck it", Sound = "Seed", Cooldown = 6,
			Startup = 0.2, Active = 0.14, Recovery = 0.46, Cues = { { At = 0.16, Fx = "VineHook", Time = 0.3, Ahead = 5.4 } },
			Steps = {
				{ At = 0.2, Window = 0.12, Hit = { Reach = 9.4, Rows = { 2.2, 4.8 }, Duck = true, Damage = 8, Knock = 0, KnockUp = 0, HitStun = 0.8, Pull = 2.4, Look = "Hooked" } },
			}, Cpu = { Near = 3.5, Far = 9 } },
		E = { Name = "STAFF VAULT", Kind = "Rush", Text = "Swings round the staff, both feet first", Sound = "Palm", Cooldown = 5,
			Startup = 0.3, Active = 0.14, Recovery = 0.34, Drive = { { 0.02, 0.32, 5.5 } }, Stop = 2.2, Cues = { { At = 0.12, Fx = "Leaves", Time = 0.12, Ahead = 1.4 } },
			Steps = {
				{ At = 0.3, Window = 0.12, Hit = { Reach = 3.9, Rows = { 0.8, 5.6 }, Damage = 14, Knock = 25, KnockUp = 12, HitStun = 0.62, Look = "Kick" } },
			}, Cpu = { Near = 1.5, Far = 8 } },
	},
	BRAKKA = {
		Q = { Name = "FULL CARVE", Kind = "Charge", Text = "Hold, then swing right round. Shrugs off one hit", Sound = "Cleave", Cooldown = 6,
			Startup = 0.1, Active = 0.2, Recovery = 0.4, Drive = { { 0.02, 0.12, 1.2 } }, Charge = { Max = 0.8, Damage = 1.9, Knock = 1.7, Armour = 1, Show = { 2, 3 } },
			-- (drawn: pulled back while held, then the cut in front of him, the cut behind him, and home again)
			Show = { { 0, "special1", 4, 4 }, { 0.1, "special1", 5, 5 }, { 0.2, "special1", 6, 6 }, { 0.32, "special1", 7, 8 } },
			Steps = {
				{ At = 0.1, Window = 0.2, Hit = { Reach = 4.1, Both = true, Height = 4, Damage = 11, Knock = 14, KnockUp = 8, HitStun = 0.56, Look = "Carve", ChargedLook = "CarveBig" } },
			}, Cpu = { Near = 0, Far = 4.4, Threat = true } },
		E = { Name = "SPARK DRAG", Kind = "Rise", Text = "Drags the blade in, then rips them into the air", Sound = "Cleave", Cooldown = 5,
			Startup = 0.19, Active = 0.22, Recovery = 0.28, Drive = { { 0.03, 0.19, 4.2 } }, Stop = 2, Cues = { { At = 0.19, Fx = "Embers", Time = 0.1, Ahead = 2 } },
			Steps = {
				{ At = 0.19, Window = 0.08, Hit = { Reach = 3.9, Height = 3, Damage = 4, Knock = 0, HitStun = 0.42, Look = "Chop" } },
				{ At = 0.31, Window = 0.1, Hit = { Reach = 4, Rows = { 0.5, 8 }, Damage = 8, Knock = 2, KnockUp = 32, HitStun = 0.78, Launcher = true, Look = "Chop" } },
			}, Cpu = { Near = 0, Far = 5.5, Air = true } },
	},
	SEIRYU = {
		Q = { Name = "SCROLL SEAL", Kind = "Trap", Text = "A seal that waits on the floor", Sound = "Seal", Cooldown = 6,
			Startup = 0.2, Active = 0.06, Recovery = 0.3,
			Steps = {
				{ At = 0.2, Zone = { Ahead = 4.5, Width = 1.3, Height = 4, Arm = 0.3, Time = 4, Once = true, Look = "Seal", Hit = { Damage = 11, Knock = 2, KnockUp = 16, HitStun = 0.7, Look = "SealBig" } } },
			}, Cpu = { Near = 3, Far = 10 } },
		E = { Name = "SAGE ASCENT", Kind = "Blink", Text = "Appears above them and strikes down", Sound = "Seal", Cooldown = 6.5,
			Startup = 0.36, Active = 0.5, Recovery = 0.34, Invuln = { 0.1, 0.32 }, Kicks = { { 0.36, -58 } },
			Show = { { 0, "special2", 1, 2 }, { 0.16, "rise" }, { 0.36, "Spike" }, { 0.86, "land" } },
			Steps = {
				{ At = 0.16, Blink = { To = "Above", Range = 13, Dist = 4, Rise = 6.5 } },
				{ At = 0.38, Land = { Until = 1.1, Hit = { Reach = 3.4, Both = true, Height = 3, Damage = 14, Knock = 9, KnockUp = 15, HitStun = 0.62, Look = "SealBig" } } },
			}, Cpu = { Near = 4, Far = 12 } },
	},
	MARLO = {
		Q = { Name = "FIRESTARTER", Kind = "Trap", Text = "A lantern smash that sets the floor on fire", Sound = "Lantern", Cooldown = 5.5,
			Startup = 0.26, Active = 0.08, Recovery = 0.34, Drive = { { 0.12, 0.26, 1.2 } },
			Steps = {
				{ At = 0.26, Window = 0.08, Hit = { Reach = 3.6, Height = 4, Damage = 10, Knock = 8, KnockUp = 8, HitStun = 0.55, Look = "Flame" } },
				-- (the fire takes a moment to catch, then burns whoever walks, falls or is pushed into it, once)
				{ At = 0.3, Zone = { Ahead = 2.9, Width = 1.5, Height = 1.8, Arm = 0.45, Time = 2.4, Look = "Fire", Hit = { Damage = 5, Knock = 7, KnockUp = 9, HitStun = 0.45, Look = "Flame" } } },
			}, Cpu = { Near = 0, Far = 4.2 } },
		E = { Name = "CURB SLIDE", Kind = "Rush", Text = "Slides in low, then an uppercut off the floor", Sound = "Punch", Cooldown = 4.5,
			Startup = 0.1, Active = 0.34, Recovery = 0.26, Drive = { { 0.06, 0.28, 6.5 }, { 0.36, 0.44, 0.6 } }, Stop = 1.6,
			Steps = {
				{ At = 0.1, Window = 0.18, Hit = { Reach = 3, Height = 2, Damage = 4, Knock = 1, HitStun = 0.5, Look = "Punch" } },
				{ At = 0.36, Window = 0.08, Hit = { Reach = 3, Rows = { 0.4, 5.6 }, Damage = 9, Knock = 4, KnockUp = 25, HitStun = 0.68, Look = "Punch" } },
			}, Cpu = { Near = 2, Far = 8 } },
	},
	NYX = {
		Q = { Name = "SIGNAL PULSE", Kind = "Shot", Text = "The fastest shot in the tournament", Sound = "Zap", Cooldown = 3.5,
			Startup = 0.14, Active = 0.06, Recovery = 0.28,
			Steps = {
				{ At = 0.14, Shot = { Speed = 54, Range = 24, Radius = 0.9, Damage = 9, Knock = 9, KnockUp = 4, HitStun = 0.46, Look = "Pulse" } },
			}, Cpu = { Near = 5, Far = 20 } },
		E = { Name = "STATIC HOP", Kind = "Blink", Text = "Hops back and leaves a live wire behind", Sound = "Blink", Cooldown = 7,
			Startup = 0.12, Active = 0.06, Recovery = 0.24, Invuln = { 0.04, 0.22 },
			Steps = {
				{ At = 0.1, Zone = { Ahead = 0, Width = 1.3, Height = 4, Arm = 0.16, Time = 4, Once = true, Look = "Static", Hit = { Damage = 8, Knock = 0, KnockUp = 0, HitStun = 0.8, Look = "Shock" } } },
				{ At = 0.12, Blink = { To = "Back", Dist = 5.5 } },
			}, Cpu = { Near = 0, Far = 3.2, Threat = true } },
	},
	RIME = {
		Q = { Name = "FROST LINE", Kind = "Shot", Text = "Ice races along the floor and slows. Jump it", Sound = "Ice", Cooldown = 4.5,
			Startup = 0.18, Active = 0.06, Recovery = 0.32,
			Steps = {
				{ At = 0.18, Shot = { Speed = 26, Range = 17, Radius = 1, Ground = true, Damage = 10, Knock = 5, KnockUp = 9, HitStun = 0.5, Slow = { Time = 1.4, Mul = 0.55 }, Look = "IceWave" } },
			}, Cpu = { Near = 4, Far = 14 } },
		E = { Name = "GLACIER WALL", Kind = "Wall", Text = "A wall of ice for 2 seconds", Sound = "Ice", Cooldown = 8,
			Startup = 0.2, Active = 0.1, Recovery = 0.26, Cues = { { At = 0, Fx = "IceClaws", Time = 0.2 } },
			Steps = {
				{ At = 0.2, Window = 0.1, Hit = { Reach = 4.2, Height = 4, Damage = 5, Knock = 12, KnockUp = 6, HitStun = 0.42, Look = "IceWave" } },
				{ At = 0.22, Wall = { Ahead = 3, Width = 0.6, Height = 6, Time = 2, Hp = 3, Look = "IceWall" } },
			}, Cpu = { Near = 0, Far = 4, Threat = true } },
	},
	SUMI = {
		-- she points at them and pulls down: a porcelain hand as big as a house comes down where they stood
		Q = { Name = "THE HAND", Kind = "Slam", Text = "A giant hand drops and squashes them flat", Sound = "Quake", Cooldown = 7,
			Startup = 0.46, Active = 0.12, Recovery = 0.24,
			Steps = {
				{ At = 0.1, Zone = { Foe = 10, Ahead = 5, Width = 2.6, Height = 6, Arm = 0.36, Time = 0.14, Once = true, Look = "GiantHand",
					Hit = { Damage = 14, Knock = 5, KnockUp = 0, HitStun = 0.72, Look = "HandPress" } } },
			}, Cpu = { Near = 2, Far = 10 } },
		-- ODETTE comes round in front of her, and the clockwork heart lets go of everything it has wound up
		E = { Name = "HEART BLAST", Kind = "Shot", Text = "The doll fires a blast from her clockwork heart", Sound = "Rocket", Cooldown = 5,
			Startup = 0.26, Active = 0.1, Recovery = 0.34, Drive = { { 0.26, 0.36, -0.8 } }, -- (it pushes them both back)
			Steps = {
				{ At = 0.26, Shot = { Speed = 34, Range = 13, Radius = 1.4, Damage = 12, Knock = 15, KnockUp = 7, HitStun = 0.52, Look = "HeartBlast" } },
			}, Cpu = { Near = 2, Far = 12 } },
	},
	TINK = {
		Q = { Name = "PISTON PUNCH", Kind = "Charge", Text = "Hold it: the longer, the harder", Sound = "Piston", Cooldown = 5,
			Startup = 0.1, Active = 0.1, Recovery = 0.34, Drive = { { 0.04, 0.2, 4 } }, Charge = { Max = 0.8, Damage = 2.2, Knock = 1.9 },
			Steps = {
				{ At = 0.1, Window = 0.1, Hit = { Reach = 3.7, Height = 3.6, Damage = 10, Knock = 11, KnockUp = 6, HitStun = 0.52, Look = "Piston", ChargedLook = "PistonBig" } },
			}, Cpu = { Near = 0, Far = 5 } },
		E = { Name = "ROCKET GAUNTLETS", Kind = "Shot", Text = "Fires one gauntlet off his arm, then the other", Sound = "Rocket", Cooldown = 6,
			Startup = 0.15, Active = 0.25, Recovery = 0.4, Drive = { { 0.15, 0.23, -0.5 }, { 0.36, 0.44, -0.5 } }, -- (each shot kicks him back)
			Steps = {
				{ At = 0.15, Shot = { Speed = 32, Range = 18, Radius = 0.9, Damage = 5, Knock = 4, HitStun = 0.46, Look = "Gauntlet" } },
				{ At = 0.36, Shot = { Speed = 36, Range = 18, Radius = 0.9, Damage = 6, Knock = 12, KnockUp = 7, HitStun = 0.5, Look = "Gauntlet" } },
			}, Cpu = { Near = 4, Far = 14 } },
	},
	AUREL = {
		-- two beats of his wings carry him up, then he folds them and comes down sword first
		Q = { Name = "SUNWING DIVE", Kind = "Slam", Text = "Beats his wings, then dives in sword first", Sound = "Wing", Cooldown = 5,
			Startup = 0.38, Active = 0.18, Recovery = 0.3, Drive = { { 0.08, 0.4, 8 } }, Stop = 1.8, Kicks = { { 0.08, 30 }, { 0.2, 27 }, { 0.35, -46 } },
			Show = { { 0, "special1", 1, 1 }, { 0.08, "special1", 2, 4 }, { 0.32, "special1", 5, 5 }, { 0.4, "special1", 6, 6 }, { 0.56, "special1", 7, 8 } },
			Cues = { { At = 0.08, Fx = "Feathers", Time = 0.1 } },
			Steps = {
				{ At = 0.38, Land = { Until = 1.1, Hit = { Reach = 4.2, Height = 4.4, Damage = 13, Knock = 13, KnockUp = 9, HitStun = 0.56, Look = "Wing" } } },
			}, Cpu = { Near = 3, Far = 11 } },
		-- the wings close round him like a shield, then fly open: both sides, and a cut after it
		E = { Name = "FEATHER GUARD", Kind = "Push", Text = "Wings take one hit, then burst open both ways", Sound = "Wing", Cooldown = 6,
			Startup = 0.3, Active = 0.26, Recovery = 0.2, Armour = { 0.04, 0.34, 1 }, Cues = { { At = 0.3, Fx = "Feathers", Time = 0.1 } },
			Steps = {
				{ At = 0.3, Window = 0.1, Hit = { Reach = 3.8, Both = true, Rows = { -2.6, 5 }, Damage = 7, Knock = 4, HitStun = 0.42, Look = "Wing" } },
				{ At = 0.47, Window = 0.1, Hit = { Reach = 4.4, Height = 4, Damage = 6, Knock = 16, KnockUp = 8, HitStun = 0.5, Look = "GoldSlash" } },
			}, Cpu = { Near = 0, Far = 4, Threat = true } },
	},
	PIP = {
		Q = { Name = "INKBLOT", Kind = "Trap", Text = "Leaves a puddle that slows them", Sound = "Ink", Cooldown = 7,
			Startup = 0.16, Active = 0.06, Recovery = 0.28,
			Steps = {
				{ At = 0.16, Shot = { Speed = 17, Range = 20, Radius = 0.9, Up = 8, Gravity = 38, Damage = 6, Knock = 3, HitStun = 0.4, Look = "Ink",
					Burst = { Arm = 0, Time = 4, Width = 2.8, Height = 1.2, Look = "Puddle", Slow = { Time = 0.35, Mul = 0.5 } } } },
			}, Cpu = { Near = 3, Far = 11 } },
		E = { Name = "CHAPTER RUSH", Kind = "Rush", Text = "Dashes straight through them", Sound = "Ink", Cooldown = 5,
			Startup = 0.1, Active = 0.24, Recovery = 0.24, Drive = { { 0.08, 0.34, 11 } }, Invuln = { 0.06, 0.32 }, Cues = { { At = 0.08, Fx = "InkTrail", Time = 0.26 } },
			Steps = {
				{ At = 0.1, Window = 0.22, Hit = { Reach = 2.6, Height = 3.4, Damage = 9, Knock = 2, KnockUp = 12, HitStun = 0.58, Look = "Ink" } },
			}, Cpu = { Near = 0, Far = 8, Threat = true } },
	},
	GRIMHOLD = {
		-- he plants the hammer and waits: whoever strikes him is hitting an anvil, and the hammer comes back round
		Q = { Name = "THE ANVIL", Kind = "Counter", Text = "Stands like an anvil, then swings your blow back", Sound = "Quake", Cooldown = 7,
			Startup = 0.05, Active = 0.5, Recovery = 0.38, Cues = { { At = 0.04, Fx = "Click", Time = 0.1 } },
			Show = { { 0, "special1", 1, 1 }, { 0.05, "special1", 2, 2 }, { 0.12, "special1", 3, 3 }, { 0.58, "special1", 7, 8 } },
			Counter = { 0.04, 0.56, { Damage = 16, Knock = 22, KnockUp = 9, HitStun = 0.72, Look = "AnvilBlow" } },
			Answer = { Startup = 0.2, Active = 0.12, Recovery = 0.26, Show = { { 0, "special1", 4, 4 }, { 0.08, "special1", 5, 5 }, { 0.2, "special1", 6, 6 }, { 0.36, "special1", 7, 8 } } },
			Steps = {}, Cpu = { Near = 0, Far = 4, Threat = true } },
		-- the hammer held level like a battering ram: it carries them along, then heaves them up
		E = { Name = "GATEBREAKER", Kind = "Rush", Text = "Rams them along, then heaves them up", Sound = "Quake", Cooldown = 6,
			Startup = 0.24, Active = 0.34, Recovery = 0.28, Drive = { { 0.1, 0.48, 7.5 } }, Stop = 1.9, Armour = { 0.06, 0.3, 1 },
			Steps = {
				{ At = 0.24, Window = 0.12, Hit = { Reach = 3.7, Height = 3.4, Damage = 6, Knock = 13, HitStun = 0.5, Look = "Ram" } },
				{ At = 0.5, Window = 0.1, Hit = { Reach = 4.4, Height = 4.6, Damage = 9, Knock = 7, KnockUp = 19, HitStun = 0.58, Look = "Heave" } },
			}, Cpu = { Near = 1, Far = 7 } },
	},
	TESSHIN = {
		-- his cuts arrive late: he runs through them with a light one, and the real one opens when the sword clicks home
		Q = { Name = "LATE CUT", Kind = "Rush", Text = "Cuts past them. It lands when the sword clicks", Sound = "Blade", Cooldown = 5,
			Startup = 0.2, Active = 0.12, Recovery = 0.52, Drive = { { 0.1, 0.32, 8.4 } }, Cues = { { At = 0.2, Fx = "RedLine", Time = 0.2 }, { At = 0.6, Fx = "Click", Time = 0.1 } },
			Steps = {
				{ At = 0.2, Window = 0.14, Hit = { Reach = 3.8, Height = 3.4, Damage = 4, HitStun = 0.56, Marks = true, Look = "ThinCut" } },
				{ At = 0.6, Hit = { Reach = 7, Both = true, Marked = true, Damage = 11, Knock = 8, KnockUp = 8, HitStun = 0.55, Look = "LateCut" } },
			}, Cpu = { Near = 1, Far = 9 } },
		-- the thread on his sword: it ties whoever it meets, then one pluck of it cuts them and drags them in
		E = { Name = "RED STRING", Kind = "Pull", Text = "Ties them with a thread, then plucks it", Sound = "Blade", Cooldown = 6,
			Startup = 0.2, Active = 0.34, Recovery = 0.32, Cues = { { At = 0.04, Fx = "RedGlint", Time = 0.1 }, { At = 0.54, Fx = "Click", Time = 0.1 } },
			Steps = {
				{ At = 0.2, Shot = { Speed = 44, Range = 7.5, Radius = 0.6, Damage = 4, HitStun = 0.6, Marks = true, Look = "String" } },
				{ At = 0.54, Hit = { Reach = 9, Marked = true, Damage = 10, Knock = 4, Pull = 2.6, HitStun = 0.5, Look = "LateCut" } },
			}, Cpu = { Near = 2, Far = 7 } },
	},
	KAGE = {
		Q = { Name = "SHADOW STEP", Kind = "Blink", Text = "Steps behind them and strikes", Sound = "Shadow", Cooldown = 4.5,
			Startup = 0.34, Active = 0.08, Recovery = 0.32, Invuln = { 0.1, 0.24 }, Cues = { { At = 0, Fx = "Shadows", Time = 0.2 } },
			Steps = {
				{ At = 0.14, Blink = { To = "Behind", Range = 12, Dist = 2.4 } },
				{ At = 0.34, Hit = { Reach = 3.8, Height = 3.6, Damage = 15, Knock = 9, KnockUp = 6, HitStun = 0.56, Look = "ShadowSlash" } },
			}, Cpu = { Near = 3, Far = 11 } },
		E = { Name = "TWIN RISE", Kind = "Rise", Text = "Two rising cuts, one after the other", Sound = "Blade", Cooldown = 5,
			Startup = 0.1, Active = 0.3, Recovery = 0.34, Drive = { { 0.1, 0.36, 1.6 } }, Kicks = { { 0.1, 23 } },
			Show = { { 0, "Launch" }, { 0.24, "special2" } },
			Steps = {
				{ At = 0.1, Hit = { Reach = 3.2, Rows = { 0.6, 6 }, Damage = 7, Knock = 2, KnockUp = 23, HitStun = 0.6, Look = "ShadowSlash" } },
				{ At = 0.29, Window = 0.1, Hit = { Reach = 3.4, Rows = { -1, 6 }, Damage = 9, Knock = 5, KnockUp = 22, HitStun = 0.62, Look = "ShadowSlash" } },
			}, Cpu = { Near = 0, Far = 3.4, Air = true } },
	},
	VESPER = {
		Q = { Name = "KNIFE FAN", Kind = "Shot", Text = "Three knives, spread out", Sound = "Knife", Cooldown = 4,
			Startup = 0.16, Active = 0.06, Recovery = 0.32,
			Steps = {
				{ At = 0.16, Shot = { Speed = 40, Range = 16, Radius = 0.7, Damage = 6, Knock = 5, HitStun = 0.42, Look = "Knife" } },
				{ At = 0.16, Shot = { Speed = 38, Range = 16, Radius = 0.7, Up = 9, Damage = 5, Knock = 5, HitStun = 0.42, Look = "Knife" } },
				{ At = 0.16, Shot = { Speed = 35, Range = 16, Radius = 0.7, Up = 18, Damage = 5, Knock = 5, HitStun = 0.42, Look = "Knife" } },
			}, Cpu = { Near = 4, Far = 12 } },
		E = { Name = "DUSK STEP", Kind = "Shot", Text = "Flips out of reach and throws a knife", Sound = "Knife", Cooldown = 5,
			Startup = 0.3, Active = 0.06, Recovery = 0.26, Drive = { { 0.04, 0.32, -5.5 } }, Kicks = { { 0.04, 16 } }, Invuln = { 0, 0.26 },
			Show = { { 0, "dodge_back" }, { 0.24, "special2", 2 } },
			Steps = {
				{ At = 0.3, Shot = { Speed = 42, Range = 16, Radius = 0.8, Up = -5, Damage = 9, Knock = 9, KnockUp = 4, HitStun = 0.48, Look = "Knife" } },
			}, Cpu = { Near = 0, Far = 4, Threat = true } },
	},
}

-- each becomes moves for DuelConfig.Moves: "Q_NAME" / "E_NAME", with "_HOLD" (the wind-up while a charge is held)
-- and "_HIT" (the answer of a counter). Total damage, reach and stun of the whole move are worked out for frame data
-- and the CPU. OLD = frames of the old art (used only if the v2 art is turned off)
local OLD = {
	Pre = { { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 }, { "attack", 5 }, { "attack", 6 } },
}

local function finish(info, key, first, meter)
	info.Key, info.Special, info.Ability, info.Meter = key, true, true, info.Meter or meter
	info.Follow = not first or nil -- (missions count one ability, not each of its blows)
	info.Knock, info.HitStun, info.Damage = info.Knock or 0, info.HitStun or 0, info.Damage or 0
	return info
end

function Abilities.Build(name, slot, moves)
	local a = Abilities.List[name][slot]
	local key = slot .. "_" .. name
	local m = {
		Special = true, Ability = true, Slot = slot == "Q" and 1 or 2, Fighter = name, Key = key, Title = a.Name, Kind = a.Kind, Text = a.Text,
		Startup = a.Startup, Active = a.Active, Recovery = a.Recovery, Cooldown = a.Cooldown, Drive = a.Drive or {}, Stop = a.Stop, Kicks = a.Kicks or {},
		Steps = a.Steps, Cues = a.Cues or {}, Show = a.Show, Invuln = a.Invuln, Armour = a.Armour, Counter = a.Counter, Charge = a.Charge,
		Sound = a.Sound, Cpu = a.Cpu, Damage = 0, HitStun = 0, Knock = 0, Meter = 8, Pre = OLD.Pre, Hit = OLD.Hit, Post = OLD.Post,
	}
	local blows = {}
	for _, step in ipairs(a.Steps) do
		local info = step.Hit or step.Shot or (step.Land and step.Land.Hit) or (step.Zone and step.Zone.Hit)
		if info then
			table.insert(blows, info)
			if step.Shot then
				info.Shot = { Speed = info.Speed, Range = info.Range, Radius = info.Radius, Up = info.Up, Gravity = info.Gravity,
					Ground = info.Ground, Eats = info.Eats, Burst = info.Burst, Look = info.Look }
				if info.Burst and info.Burst.Hit then -- (it hurts by what it leaves, not by touching)
					blows[#blows] = info.Burst.Hit
				end
				m.Shot = m.Shot or info.Shot
			end
		end
		if step.Zone and step.Zone.Hit then
			m.Reach = step.Zone.Foe or step.Zone.Ahead + step.Zone.Width
		end
	end
	if a.Counter then
		table.insert(blows, a.Counter[3])
	end
	for i, info in ipairs(blows) do
		finish(info, key .. ":" .. i, i == 1, math.max(3, math.floor(8 / #blows + 0.5)))
		m.Damage += info.Damage
		m.HitStun, m.Knock, m.KnockUp = info.HitStun, info.Knock, info.KnockUp
		if i == 1 or not m.Reach then
			for _, k in ipairs({ "Reach", "Height", "Rows", "Both" }) do
				m[k] = info[k] ~= nil and info[k] or m[k]
			end
		end
	end
	for _, step in ipairs(a.Steps) do
		if step.Shot and not step.Shot.Key then
			finish(step.Shot, key .. ":s", false, 3)
		end
	end
	moves[key] = m
	if a.Charge then
		moves[key .. "_HOLD"] = { Special = true, Ability = true, Hold = true, Into = key, Slot = m.Slot, Fighter = name, Key = key, Startup = a.Charge.Max, Active = 0.05, Recovery = 0.05,
			Cooldown = a.Cooldown, Drive = {}, Kicks = {}, Steps = {}, Cues = { { At = 0, Fx = "Spark", Time = a.Charge.Max } }, Sound = "Charge", Show = { { 0, slot == "Q" and "special1" or "special2", a.Charge.Show and a.Charge.Show[1] or 1, a.Charge.Show and a.Charge.Show[2] or 1 } },
			Armour = a.Charge.Armour and { 0, a.Charge.Max + 0.1, a.Charge.Armour }, Damage = 0, HitStun = 0, Knock = 0, Meter = 0, Pre = OLD.Pre, Hit = OLD.Pre, Post = OLD.Pre }
	end
	if a.Counter then
		local an = a.Answer or {}
		moves[key .. "_HIT"] = { Special = true, Ability = true, Answer = true, Slot = m.Slot, Fighter = name, Key = key, Startup = an.Startup or 0.06, Active = an.Active or 0.1, Recovery = an.Recovery or 0.26, Show = an.Show, Cooldown = a.Cooldown,
			Drive = {}, Kicks = {}, Steps = {}, Cues = {}, Sound = a.Sound, Damage = 0, HitStun = 0, Knock = 0, Meter = 0, Pre = OLD.Pre, Hit = OLD.Hit, Post = OLD.Post }
	end
	return key, a
end

return Abilities
