--[[
	COMBAT  (ServerScriptService.Duels.Combat)
	The server decides everything. Clients only ask:
	  "Attack" face low dash   light attack: J1 -> J2 -> J3 on the ground, Air -> Air2 in the air, the Low poke when
	                       crouching, the dash attack during a dash (Moves.NextLight)
	  "Heavy" face dir     one big hit; dir "Up" the launcher (free to jump after it lands), "Down" the sweep;
	                       in the air the slam
	  "Special" slot face  the fighter's ability 1 or 2 (Abilities.lua, run by AbilityServer.lua); cooldowns
	  "Release"            lets go of an ability held to charge
	  "Ultimate" face      needs a full meter: the fighter's own ultimate (DuelConfig.Ultimates: timed blows,
	                       projectiles, roots; each blockable, dodgeable, and the meter is spent either way)
	  "Block" on           hold the guard: standing it stops high and mid hits, crouching low and mid ones
	  "Crouch" on          down is held (ducks under high attacks, guards low)
	  "Dodge" dir          dash with invulnerable frames
	  "Throw" face         GRAB (DuelConfig.Combat.Throw, Grabs); while being grabbed, breaks free
	  "Burst"              once per match, while being hit: spend meter to throw the attacker off
	DEFENCE (DuelConfig.Combat.Guard / Parry / Throw / Burst): blocking drains Guard, an empty guard breaks
	(Action "guardbreak"); a block pressed just before the hit is a PERFECT BLOCK (ParryAt): no chip, a little
	meter; a quick block tap that stops nothing leaves you unable to block for a moment. After a finisher or a
	throw knocks you down, you are untouchable for GetupInvuln once you are up.
	HIT TESTS: every Heartbeat while a move is active, the drawn hitbox against the drawn body boxes (Boxes.lua),
	along the whole path both bodies moved since the last test, so nothing fast slips through. The victim is
	taken where the attacker saw them: up to Combat.Rewind seconds back, by the attacker's own network delay.
	Blows landing in the same step all count (trades). One hit per target per move.
	Each request is checked (alive, not stunned, cancel rules, cooldowns, meter, argument types). Hits are tested
	here. Projectiles fly here.
	Combos: a hit on someone still reeling from the last one adds to the attacker's Combo count; each extra hit
	does a bit less damage (ComboScale), so combos reward skill without killing in one string.

	Attributes clients read (on the fighter model):
	  Health, MaxHealth, Meter            numbers
	  Action  "" | attack | block | dodge | hurt | ko | victory      Move = the move name while attacking
	  ActionAt  DuelConfig.Now() when it started      Face  1 / -1      ActionDir  dodge direction
	  HitAt / BlockedAt / HitConfirmAt    when this fighter was hit / blocked a hit / landed a hit
	  LastDamage                          damage of the last hit taken (damage numbers)
	  Combo, ComboAt, ComboDamage         the attacker's current combo: hits, when the last landed, total damage
	  Cd1, Cd2                            when the specials are ready again (DuelConfig.Now() time)
	  Guard (0..Max), GuardBreakAt, ParryAt, ThrowAt, TechAt, BurstAt, BurstUsed
	  Action also: throw | thrown | guardbreak | burst
	Knockback goes to the victim's own machine (Net "Knock", vx, vy, stun); player-less bodies are pushed here.
	Projectiles are parts in workspace.DuelShots with attributes Color, Face, Radius, MatchId.

	Combat.Init(net, hooks)  hooks: Opponent(model), Opponents(model) (optional: every foe, nearest first), PlayerOf(model), Ko(loser, winner), Training(model) -> bool,
	  CanAct(model) -> bool (that fighter's match allows fighting now). Every hook is asked about one body,
	  so one Combat serves every match instance on the server.
	Combat.Setup(model, keepMeter)  Combat.Free(model)  Combat.Busy(model)  Combat.Push(model)  Combat.Step(dt)
	Combat.Attack(model, face, low, dashing)  Combat.Heavy(model, face, dir)  Combat.Crouch(model, on)  Combat.Special(model, slot, face)  Combat.Release(model)  Combat.Ultimate(model, face)
	Combat.Block(model, on, parry)  Combat.Dodge(model, dir)
	Combat.Throw(model, face)  Combat.Burst(model) -> bool  (parry: the CPU may parry only when it says so)
	KNOCKOUT bodies (attribute Rules = "Knockout", stage from hooks.Stage(model)): hits add to Percent instead
	of taking Health (nobody is knocked out by damage), and push harder the higher it is (Knockout.Launch).
	In the air: one dodge and one recovery (Combat.Recover: the Rise special, or an equal updraft) per airtime.
	Combat.Protect(model, seconds): untouchable after a respawn, until it runs out or they attack.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local Boxes = require(RS.Duels:WaitForChild("Boxes"))
local Report = require(script.Parent:WaitForChild("Report"))
local Ability = require(script.Parent:WaitForChild("AbilityServer"))
local UltCine = require(script.Parent:WaitForChild("UltCine"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy, NextDodge, Invuln, Push, Move, MoveAt, Token, Combo, Cd = {}, Quiet }
local shots = {}
local strikes = {} -- blows being tested right now: { Model, Token, Face, From, To, Name, Info, Hit = fn }
local trail = {} -- [model] = { { T, X, Y }, ... } newest last: where each body was, for Combat.Rewind
local shotFolder

-- move table -> its name in DuelConfig.Moves (the stale-move count keys hits by move)
local MOVE_NAME = {}
for name, m in DuelConfig.Moves do
	MOVE_NAME[m] = name
end

local function st(model)
	local s = state[model]
	if not s then
		s = { Busy = 0, NextDodge = 0, Invuln = 0, Token = 0, Combo = 0, Cd = { 0, 0 }, Quiet = os.clock(), Guard = C.Guard.Max }
		state[model] = s
	end
	return s
end

local function setAction(model, action, face, dir)
	model:SetAttribute("Action", action)
	model:SetAttribute("ActionAt", DuelConfig.Now())
	if face then
		model:SetAttribute("Face", face)
	end
	if dir then
		model:SetAttribute("ActionDir", dir)
	end
end

local function alive(model)
	return model.Parent ~= nil and (model:GetAttribute("Health") or 0) > 0 and model:GetAttribute("Action") ~= "ko"
end

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

-- can't be hit now: dodging, or just up after a knockdown
local function untouchable(model)
	local s = st(model)
	local now = os.clock()
	return s.Cine ~= nil or now < s.Invuln or now < (s.Held or 0) or now < (s.Protect or 0) or (s.GetupFrom ~= nil and now >= s.GetupFrom and now < s.GetupTo)
end
Combat.Untouchable = untouchable

local function setGuard(model, s, g)
	s.Guard = math.clamp(g, 0, C.Guard.Max)
	local shown = math.floor(s.Guard + 0.5)
	if model:GetAttribute("Guard") ~= shown then
		model:SetAttribute("Guard", shown)
	end
end

local function addMeter(model, n)
	if hooks.Training(model) then
		n *= 3
	end
	model:SetAttribute("Meter", math.clamp((model:GetAttribute("Meter") or 0) + n, 0, C.MeterMax))
end

-- every fighter this body may hit (2V2: both of the other team, nearest first; 1V1: the opponent)
local function foes(model)
	if hooks.Opponents then
		return hooks.Opponents(model)
	end
	local o = hooks.Opponent(model)
	return o and { o } or {}
end

Combat.Foes = foes

function Combat.Init(remote, h)
	net, hooks = remote, h
	hooks.Training = hooks.Training or function()
		return false
	end
	hooks.CanAct = hooks.CanAct or function()
		return true
	end
	shotFolder = workspace:FindFirstChild("DuelShots") or Instance.new("Folder")
	shotFolder.Name = "DuelShots"
	shotFolder.Parent = workspace
	Ability.Init(Combat.Api())
	UltCine.Init(Combat.Api())
end

function Combat.Setup(model, keepMeter)
	UltCine.Stop(model)
	state[model] = nil
	model:SetAttribute("Health", C.MaxHealth)
	model:SetAttribute("MaxHealth", C.MaxHealth)
	if not keepMeter then
		model:SetAttribute("Meter", 0)
	end
	model:SetAttribute("Cd1", 0)
	model:SetAttribute("Cd2", 0)
	model:SetAttribute("Guard", C.Guard.Max)
	if not keepMeter then
		model:SetAttribute("BurstUsed", false) -- once per match (rounds keep it)
	end
	model:SetAttribute("Combo", 0)
	model:SetAttribute("Move", "")
	model:SetAttribute("Crouch", false)
	if model:GetAttribute("Rules") == "Knockout" then
		model:SetAttribute("Percent", 0)
	end
	model:SetAttribute("ProtectUntil", 0)
	model:SetAttribute("SlowUntil", 0)
	setAction(model, "")
	Ability.Clear(model)
end

function Combat.Free(model)
	UltCine.Stop(model)
	Ability.Clear(model)
	state[model] = nil
	trail[model] = nil
end

function Combat.Busy(model)
	local s = st(model)
	local now = os.clock()
	return now < s.Busy or now < (s.Frozen or 0) or not alive(model)
end

local function airborne(model)
	local r = rootOf(model)
	if not r then
		return false
	end
	local foot = r.Position.Y - DuelConfig.RootHeight()
	local stage = hooks and hooks.Stage and hooks.Stage(model)
	if stage then -- KNOCKOUT: standing on the floor or on a platform
		return Knockout.Ground(stage, r.Position.X - (model:GetAttribute("OriginX") or 0), foot) == nil
	end
	return foot > (model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + 0.6
end
Combat.Airborne = airborne

-- the Knockout stage this body fights on (nil in a Duel)
function Combat.StageOf(model)
	return hooks and hooks.Stage and hooks.Stage(model) or nil
end

-- push a body: its owner's machine moves it (no lag for them); the server moves player-less bodies itself
local function knock(model, vx, vy, stun)
	if math.abs(vx) > 40 then -- (a Knockout launch: the movement check lets the body fly this fast for a moment)
		model:SetAttribute("FastSpeed", math.abs(vx) + 10)
		model:SetAttribute("FastUntil", DuelConfig.Now() + stun + 0.3)
	end
	local p = hooks.PlayerOf(model)
	if p then
		net:FireClient(p, "Knock", vx, vy, stun)
	else
		st(model).Push = { vx, os.clock() + stun }
		local root = rootOf(model)
		if root then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(vx, vy ~= 0 and vy or v.Y, 0)
		end
	end
end

-- dragged in: the victim travels to `to` studs in front of the attacker in PullTime. A player's machine fades a push out
-- over its time (Main.client), a player-less body keeps its speed: twice as fast there covers the same ground
local function pull(attacker, victim, face, to)
	local ra, rv = rootOf(attacker), rootOf(victim)
	local far = ra and rv and (rv.Position.X - ra.Position.X) * face - to or 0
	if far <= 0 then
		return false -- (already that close)
	end
	local speed = far / C.PullTime * (hooks.PlayerOf(victim) and 2 or 1)
	knock(victim, -face * speed, 0, C.PullTime)
	return true
end
Combat.Pull = pull

function Combat.Push(model)
	local p = st(model).Push
	if p and os.clock() < p[2] then
		return p[1]
	end
	return nil
end

-- one blow lands (or is blocked). info: Damage, Knock, KnockUp, HitStun, Unblockable, Meter
-- how long both fighters hold their frame for this hit (DuelConfig.Combat.HitStops)
function Combat.HitStopOf(info)
	local H = C.HitStops
	if info.Ultimate then -- (set on the flurry's last blow; the ones before it stop like light hits)
		return H.UltFinal
	elseif info.Throw then
		return H.Throw
	elseif info.Shot then
		return H.Shot
	elseif info.Final then
		return H.Final
	elseif info.Special then
		return H.Special
	elseif info.Heavy then
		return H.Heavy
	elseif info.Air then
		return H.Air
	end
	return H.Light
end

local function breakGuard(model)
	local s = st(model)
	local now = os.clock()
	setGuard(model, s, 0)
	s.GuardAt = now
	s.Busy = now + C.Guard.BreakTime
	s.Token += 1
	model:SetAttribute("GuardBreakAt", DuelConfig.Now())
	setAction(model, "guardbreak")
end

-- does this guard stop that attack? Standing: high and mid. Crouching: low and mid
function Combat.Guards(victim, info)
	local level = Moves.Level(info)
	if level == "Mid" then
		return true
	end
	return (level == "Low") == (victim:GetAttribute("Crouch") == true)
end

local function land(attacker, victim, face, info)
	local now = os.clock()
	if hooks.OnHit then
		hooks.OnHit(attacker, victim, info)
	end
	local vs, as = st(victim), st(attacker)
	if Ability.Countered(attacker, victim, face, info) then
		return
	end
	vs.Quiet, as.Quiet = now, now
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	local ko = victim:GetAttribute("Rules") == "Knockout" -- damage percent, not health
	if not info.Unblockable and victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face and Combat.Guards(victim, info) then
		-- PERFECT BLOCK: the guard went up just in time: nothing gets through
		if vs.CanParry and now - (vs.BlockAt or -math.huge) <= C.Parry.Window then
			vs.Parried = true
			victim:SetAttribute("ParryAt", DuelConfig.Now())
			if hooks.OnParry then
				hooks.OnParry(victim)
			end
			addMeter(victim, C.Parry.Meter)
			if not info.Shot and C.Parry.Stun > 0 then
				as.Token += 1
				as.Busy = math.max(as.Busy, now + C.Parry.Stun)
				attacker:SetAttribute("Move", "")
				setAction(attacker, "hurt")
			end
			return
		end
		-- the guard wears down; empty, it breaks
		vs.GuardAt = now
		setGuard(victim, vs, vs.Guard - info.Damage * C.Guard.PerDamage)
		if vs.Guard <= 0 then
			breakGuard(victim)
			return
		end
		local chip = math.max(1, math.floor(info.Damage * C.Block.Chip + 0.5))
		if ko then
			victim:SetAttribute("Percent", (victim:GetAttribute("Percent") or 0) + chip)
		else
			hp = math.max(hp - chip, 0)
			victim:SetAttribute("Health", hp)
		end
		victim:SetAttribute("BlockedAt", DuelConfig.Now())
		victim:SetAttribute("LastDamage", chip)
		vs.Busy = now + C.Block.Stun
		addMeter(attacker, 2)
		addMeter(victim, 2)
		if hp > 0 then
			knock(victim, face * C.Block.Push, 0, C.Block.Stun)
			return
		end
	else
		-- combo: still reeling from our last hit?
		local reeling = victim:GetAttribute("Action") == "hurt" and now < vs.Busy + 0.05
		-- caught mid-attack: still winding up (COUNTER) or in the follow-through (PUNISH)
		local caught
		if victim:GetAttribute("Action") == "attack" then
			local vm = DuelConfig.Moves[victim:GetAttribute("Move") or ""]
			if vm then
				local age = DuelConfig.Now() - (victim:GetAttribute("ActionAt") or 0)
				caught = age < vm.Startup + vm.Active and "Counter" or "Punish"
			end
		end
		local armoured = Ability.Armoured(victim, info) -- (this blow hurts, but their move goes on)
		caught = not armoured and caught or nil
		if caught == "Counter" then
			info = table.clone(info)
			info.HitStun += C.Counter.HitStun
		end
		if caught then
			attacker:SetAttribute(caught .. "At", DuelConfig.Now())
		end
		if not as.Touched and not vs.Touched then
			attacker:SetAttribute("FirstHitAt", DuelConfig.Now())
		end
		as.Touched, vs.Touched = true, true
		local stop = Combat.HitStopOf(info) + (caught == "Counter" and C.Counter.Stop or 0)
		attacker:SetAttribute("HitStop", stop)
		victim:SetAttribute("HitStop", stop)
		as.Combo = reeling and as.Combo + 1 or 1
		if as.Combo == 1 then
			as.ComboDamage, vs.AirHits = 0, 0
		end
		-- juggle limit: after AirJuggle hits in the air the victim drops out of the combo
		if not info.Held and airborne(victim) then
			vs.AirHits = (vs.AirHits or 0) + 1
			if vs.AirHits > C.AirJuggle then
				info = table.clone(info)
				info.KnockUp, info.HitStun = -12, math.min(info.HitStun, 0.25)
			end
		end
		local scale = math.max(C.MinScale, C.ComboScale ^ (as.Combo - 1))
		-- anti-spam: the same move over and over (stale), and long strings on one reeling fighter (stun decay)
		local stunMul = 1
		local key = info.Key or MOVE_NAME[info]
		if key and C.Stale and not info.CineScale then
			as.Recent = as.Recent or {}
			for i = #as.Recent, 1, -1 do -- forget hits older than Memory
				if now - as.Recent[i].At > C.Stale.Memory then
					table.remove(as.Recent, i)
				end
			end
			local seen = 0
			for _, r in as.Recent do
				if r.Key == key then
					seen += 1
				end
			end
			local stale = math.max(C.Stale.Min, 1 - C.Stale.Step * seen)
			scale *= stale
			stunMul = stale
			table.insert(as.Recent, { Key = key, At = now })
			if #as.Recent > C.Stale.Size then
				table.remove(as.Recent, 1)
			end
		end
		local SD = C.StunDecay
		if SD and as.Combo >= SD.After and not info.UltStep then -- (an ultimate's own blows keep their stun: they are one move)
			stunMul *= SD.Rate ^ (as.Combo - SD.After + 1)
		end
		stunMul = math.max(SD and SD.Min or 0.55, stunMul)
		if info.UltOpen then
			as.CineScale = scale -- (a combo into an ultimate: the whole scene is worth as much as its first hit)
		elseif info.CineScale then
			scale = info.CineScale
		end
		if stunMul < 1 and info.HitStun then
			info = table.clone(info)
			info.HitStun *= stunMul
			info.Meter = (info.Meter or 6) * stunMul
		end
		local who = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 0]
		local stat = (who and DuelConfig.Trim[who.Name] or 1) * DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Power") / DuelConfig.StatMul(victim:GetAttribute("FighterId"), "Defence")
		local dmg = math.max(1, math.floor(info.Damage * scale * stat * (caught == "Counter" and C.Counter.Damage or 1) + 0.5))
		if ko then
			victim:SetAttribute("Percent", (victim:GetAttribute("Percent") or 0) + dmg)
		else
			hp = math.max(hp - dmg, info.NoKill and math.min(hp, 1) or 0) -- (an ultimate's last blow does the knocking out)
			victim:SetAttribute("Health", hp)
		end
		victim:SetAttribute("LastDamage", dmg)
		as.ComboDamage = (as.ComboDamage or 0) + dmg
		attacker:SetAttribute("Combo", as.Combo)
		attacker:SetAttribute("ComboDamage", as.ComboDamage)
		attacker:SetAttribute("ComboAt", DuelConfig.Now())
		attacker:SetAttribute("HitConfirmAt", DuelConfig.Now())
		addMeter(attacker, (info.Meter or 6) * DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Technique"))
		addMeter(victim, C.MeterOnHurt)
		if info.Launcher then
			as.Busy = math.min(as.Busy, now + 0.12) -- free to jump after them
		end
		if hooks.OnDamage then
			hooks.OnDamage(attacker, victim, info, as.Combo, dmg)
		end
		if info.Slow and hp > 0 then
			Ability.Slow(victim, info.Slow)
		end
		if armoured and hp > 0 then
			victim:SetAttribute("ArmourAt", DuelConfig.Now())
			victim:SetAttribute("HitAt", DuelConfig.Now())
			as.Combo = 0
			return
		end
	end
	if hp <= 0 then
		victim:SetAttribute("HitStop", C.HitStops.Ko)
		attacker:SetAttribute("HitStop", C.HitStops.Ko)
	end
	victim:SetAttribute("HitLow", Moves.Level(info) == "Low" or victim:GetAttribute("Crouch") == true)
	victim:SetAttribute("HitHard", not ko and not info.Held and (info.Knock or 0) >= C.HardKnock.Push
		and math.abs(info.KnockUp or 0) < C.HardKnock.Lift and not airborne(victim))
	victim:SetAttribute("HitAt", DuelConfig.Now())
	if hp <= 0 then
		setAction(victim, "ko", -face)
		vs.Busy = math.huge
		knock(victim, face * math.max(info.Knock, 16), math.max(info.KnockUp or 0, 22), 0.5)
		local winner = attacker
		-- 2V2: a teammate still standing means the fight goes on (no celebration yet)
		local fightOn = hooks.TeamStanding ~= nil and hooks.TeamStanding(victim)
		task.delay(C.VictoryDelay, function()
			if not fightOn and winner.Parent and alive(winner) then
				setAction(winner, "victory")
				st(winner).Busy = math.huge
			end
		end)
		hooks.Ko(victim, winner)
	else
		setAction(victim, "hurt", -face)
		vs.Busy = now + info.HitStun
		if info.Held then
			return -- (held for the ultimate scene: nothing pushes them)
		end
		if info.Pull and pull(attacker, victim, face, info.Pull) then
			-- (dragged in instead of knocked away)
		elseif ko then -- the higher the damage, the further they fly (the stun itself stays the move's own)
			local vx, vy, fly = Knockout.Launch(info, victim:GetAttribute("Percent") or 0)
			vs.Busy = now + math.max(info.HitStun, fly * 0.6)
			knock(victim, face * vx, vy, fly)
		else
			knock(victim, face * info.Knock, info.KnockUp or 0, info.HitStun)
		end
		if info.Final or info.Throw then -- knocked down: a moment untouchable once back up
			vs.GetupFrom = now + info.HitStun
			vs.GetupTo = vs.GetupFrom + C.GetupInvuln
		end
	end
end

-- how far back this attacker's screen was: their network delay, capped (a CPU sees the present)
local function delayOf(model)
	local p = hooks.PlayerOf(model)
	if not p then
		return 0
	end
	local ok, ping = pcall(p.GetNetworkPing, p)
	return ok and type(ping) == "number" and math.clamp(ping, 0, C.Rewind) or 0
end

-- where a body was `ago` seconds back (its root centre)
local function placeAt(model, ago)
	local r = rootOf(model)
	local h = trail[model]
	if ago <= 0 or not h or #h == 0 then
		return r.Position.X, r.Position.Y
	end
	local t = os.clock() - ago
	for i = #h, 1, -1 do
		if h[i][1] <= t then
			local a, b = h[i], h[i + 1]
			if not b then
				return a[2], a[3]
			end
			local k = (t - a[1]) / math.max(b[1] - a[1], 1e-6)
			return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
		end
	end
	return h[1][2], h[1][3]
end
Combat.PlaceAt = placeAt

local function remember()
	local now = os.clock()
	for model in pairs(state) do
		local r = model.Parent and rootOf(model)
		if r then
			local h = trail[model]
			if not h then
				h = {}
				trail[model] = h
			end
			table.insert(h, { now, r.Position.X, r.Position.Y })
			while #h > 2 and h[2][1] < now - C.Rewind - 0.1 do
				table.remove(h, 1)
			end
		else
			trail[model] = nil
		end
	end
end

-- test one blow against one foe, from where both were at the last test to where they are now
local function touches(sk, victim)
	local a = sk.Model
	local ra, rv = rootOf(a), rootOf(victim)
	if not (ra and rv) then
		return false
	end
	local ax, ay = ra.Position.X, ra.Position.Y
	local vx, vy = placeAt(victim, sk.Delay)
	local last = sk.Last[victim]
	sk.Last[victim] = { ax, ay, vx, vy }
	last = last or sk.Last[victim]
	if math.abs(ax - last[1]) > 6 or math.abs(vx - last[3]) > 6 then
		last = sk.Last[victim] -- (put back on a mark, not a move)
	end
	if sk.Info.Duck and victim:GetAttribute("Crouch") == true and not airborne(victim) then
		return false -- (a beam at head height: crouching goes under it)
	end
	local hurt = Boxes.Hurt(victim, airborne(victim))
	return Boxes.Swept(sk.Box, hurt, last[1], last[2], ax, ay, last[3], last[4], vx, vy, C.HitSlack)
end

-- start testing a blow: from `from` seconds from now, for `len` seconds. done(victim) runs when it connects
local function strike(model, face, name, info, from, len, done)
	local now = os.clock()
	table.insert(strikes, {
		Info = info, Model = model, Token = st(model).Token, Face = face, From = now + from, To = now + from + len, Done = done,
		Box = Boxes.Hit(model:GetAttribute("FighterId") or 1, name or info, face, model:GetAttribute("Skin")),
		Last = {}, Delay = delayOf(model),
	})
end

-- every Heartbeat: test all active blows first, then let everything that connected land, so two attacks that
-- meet in the same instant both count
local function stepStrikes()
	local now = os.clock()
	local landed = {}
	for i = #strikes, 1, -1 do
		local sk = strikes[i]
		local m = sk.Model
		if not m.Parent or st(m).Token ~= sk.Token or not alive(m) or m:GetAttribute("Action") ~= "attack" then
			table.remove(strikes, i) -- interrupted
		elseif now >= sk.From then
			Ability.StruckWall(sk)
			for _, victim in ipairs(foes(m)) do
				if alive(victim) and touches(sk, victim) and not untouchable(victim) and not Ability.WallBetween(m, victim) then
					table.insert(landed, { sk, victim })
					break
				end
			end
			if now >= sk.To or (landed[#landed] and landed[#landed][1] == sk) then
				table.remove(strikes, i)
			end
		end
	end
	for _, l in ipairs(landed) do
		if alive(l[2]) then
			l[1].Done(l[2])
		end
	end
end

local function fireShot(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or not alive(attacker) then
		return
	end
	local ra = rootOf(attacker)
	if not ra then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Shot"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	local y = ra.Position.Y + 0.4
	if m.Shot.Ground then -- runs along the floor (a jump clears it)
		y = (attacker:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight()
	end
	p.CFrame = CFrame.new(ra.Position.X + face * 1.4, y, 0)
	local r = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 1]
	p:SetAttribute("Color", r and r.Accent or Color3.new(1, 1, 1))
	if m.Shot.Look then
		p:SetAttribute("Look", m.Shot.Look) -- (an ultimate's projectile: drawn its own way, Fx)
	end
	p:SetAttribute("Face", face)
	p:SetAttribute("Rise", m.Shot.Up or 0) -- (thrown upwards: which way a knife points)
	p:SetAttribute("Radius", m.Shot.Radius)
	p:SetAttribute("MatchId", attacker:GetAttribute("MatchId") or 0)
	p.Parent = shotFolder
	table.insert(shots, { Part = p, Owner = attacker, Face = face, M = m, Dist = 0, Vy = m.Shot.Up or 0, Eats = m.Shot.Eats or 0 })
end

local function dropShot(sh)
	sh.Gone = true
	sh.Part:Destroy()
end

-- a shot ends here: one that bursts leaves its place on the floor (AbilityServer)
local function endShot(sh, x)
	if sh.M.Shot.Burst and sh.Owner.Parent then
		Ability.Zone(sh.Owner, sh.M.Shot.Burst, x, sh.Face, sh.M.Key)
	end
	dropShot(sh)
end

local function stepShots(dt)
	for _, sh in ipairs(shots) do
		local p, S = sh.Part, sh.M.Shot
		if not sh.Gone then
			local step = S.Speed * dt
			sh.Dist += step
			sh.Vy -= (S.Gravity or 0) * dt
			local x, y = p.Position.X + sh.Face * step, p.Position.Y + sh.Vy * dt
			local stage = sh.Owner.Parent and hooks.Stage and hooks.Stage(sh.Owner)
			local edge = stage and stage.HalfWidth + DuelConfig.Knockout.Blast.Side or (sh.Owner:GetAttribute("HalfWidth") or DuelConfig.Arena.HalfWidth) + 2
			local floor = sh.Owner:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
			if not sh.Owner.Parent or math.abs(x - (sh.Owner:GetAttribute("OriginX") or 0)) > edge then
				dropShot(sh)
			elseif Ability.StopsShot(sh.Owner, p.Position.X, x, y) then
				dropShot(sh) -- (broke on a wall)
			elseif sh.Dist >= S.Range or (not S.Ground and y <= floor + 0.2 and sh.Vy < 0) then
				endShot(sh, x)
			else
				p.CFrame = CFrame.new(x, y, 0)
				-- a charm eats an enemy projectile it meets
				if sh.Eats > 0 then
					for _, other in ipairs(shots) do
						if other ~= sh and not other.Gone and sh.Eats > 0 and Ability.Against(sh.Owner, other.Owner)
							and math.abs(other.Part.Position.X - x) <= S.Radius + other.M.Shot.Radius + 0.4 and math.abs(other.Part.Position.Y - y) <= 2.6 then
							sh.Eats -= 1
							p:SetAttribute("AteAt", DuelConfig.Now())
							dropShot(other)
						end
					end
				end
				for _, victim in ipairs(foes(sh.Owner)) do
					local rv = rootOf(victim)
					local tall = S.Ground and 1.2 or 2.6
					if rv and alive(victim) and math.abs(rv.Position.X - x) <= S.Radius + 0.6 and math.abs(rv.Position.Y - y) <= tall and not untouchable(victim) then
						if Ability.CutsShot(victim) then
							dropShot(sh)
						else
							if sh.M.UltStep then
								Combat.UltHit(sh.Owner, victim, sh.Face, sh.M)
							elseif sh.M.Damage > 0 then
								Combat.AbilityHit(sh.Owner, victim, sh.Face, sh.M)
							end
							endShot(sh, rv.Position.X)
						end
						break
					end
				end
			end
		end
	end
	for i = #shots, 1, -1 do
		if shots[i].Gone then
			table.remove(shots, i)
		end
	end
end

-- a blow of an ability: the hit, drawn its own way
function Combat.AbilityHit(attacker, victim, face, info)
	victim:SetAttribute("UltLook", info.Look or "")
	victim:SetAttribute("UltLookAt", DuelConfig.Now())
	land(attacker, victim, face, info)
	if info.Marks and victim:GetAttribute("Action") == "hurt" then
		st(attacker).Marked = { Who = victim, Token = st(attacker).Token }
	end
	if info.Launcher and victim:GetAttribute("Action") == "hurt" then
		attacker:SetAttribute("LaunchedAt", DuelConfig.Now()) -- (their own machine lets them jump after it)
	end
end

-- an ULTIMATE's opening hit connects: the hit, its look, and the scene begins (UltCine)
function Combat.UltHit(attacker, victim, face, info)
	local open = st(attacker).UltOpen
	if not open or open.Hit then
		return
	end
	open.Hit = true
	attacker:SetAttribute("CineTotal", 0)
	Combat.AbilityHit(attacker, victim, face, info)
	attacker:SetAttribute("CineTotal", victim:GetAttribute("LastDamage") or 0)
	attacker:SetAttribute("UltHitAt", DuelConfig.Now())
	if alive(attacker) and alive(victim) then
		UltCine.Start(attacker, victim, face, info.Of)
	end
end

-- ROOTS (Odo): cast at the nearest foe in front, marked on the floor, then up they come
local function roots(attacker, face, token, info)
	local s = st(attacker)
	if s.Token ~= token or not alive(attacker) then
		return
	end
	local ra = rootOf(attacker)
	if not ra then
		return
	end
	local spot, best = ra.Position.X + face * info.Range / 2, math.huge
	for _, v in ipairs(foes(attacker)) do
		local rv = rootOf(v)
		local dx = rv and (rv.Position.X - ra.Position.X) * face
		if rv and alive(v) and dx >= -0.5 and dx <= info.Range and dx < best then
			best, spot = dx, rv.Position.X
		end
	end
	attacker:SetAttribute("UltSpot", spot)
	attacker:SetAttribute("UltSpotAt", DuelConfig.Now())
	task.delay(info.Delay, function()
		if s.Token ~= token or not alive(attacker) then
			return
		end
		local floor = (attacker:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight()
		for _, v in ipairs(foes(attacker)) do
			local rv = rootOf(v)
			if rv and alive(v) and not untouchable(v) and math.abs(rv.Position.X - spot) <= info.Width and rv.Position.Y - floor <= 2.2 then
				Combat.UltHit(attacker, v, face, info)
				return -- (one foe: the nearest)
			end
		end
	end)
end

-- an ultimate is thrown: its opening hit (the first step) has to connect for the rest to happen
local function ultimate(attacker, face, token, m)
	UltCine.Watch(attacker, m)
	local step, info = m.Steps[1], Moves.Opening(m.Key)
	task.delay(step.At, function()
		if st(attacker).Token ~= token or not alive(attacker) or attacker:GetAttribute("Action") ~= "attack" then
			return -- interrupted (hit, knocked out)
		end
		if step.Hit then
			strike(attacker, face, nil, info, 0, step.Window or 0.08, function(victim)
				Combat.UltHit(attacker, victim, face, info)
			end)
		elseif step.Shot then
			fireShot(attacker, face, token, info)
		elseif step.Roots then
			roots(attacker, face, token, info)
		end
	end)
end

local function use(model, name, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	local m = Moves.Get(name)
	if not m or not alive(model) or not hooks.CanAct(model) then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if now < (s.Frozen or 0) then
		return false -- held by the other fighter's ultimate flash
	end
	if now < s.Busy then
		local a = model:GetAttribute("Action")
		if a == "dodge" and m.Dashing and now >= (s.DashAt or 0) + C.DashCancel then
			s.Invuln = 0 -- out of the dash, into the dash attack (no longer untouchable)
		elseif a ~= "attack" or not Moves.CanCancel(s.Move, now - (s.MoveAt or 0), name) then
			return false
		end
	end
	-- normals turn to face a close opponent (the client does the same, so the swing shows the right way)
	if (m.Light or m.Heavy) and C.AutoFace then
		local foe = hooks.Opponent(model)
		local ra, rf = rootOf(model), foe and rootOf(foe)
		if ra and rf and math.abs(rf.Position.X - ra.Position.X) < C.AutoFace and math.abs(rf.Position.X - ra.Position.X) > 0.05 then
			face = rf.Position.X >= ra.Position.X and 1 or -1
		end
	end
	s.Token += 1
	if (s.Protect or 0) > now then -- attacking ends the respawn protection
		s.Protect = 0
		model:SetAttribute("ProtectUntil", 0)
	end
	s.Move, s.MoveAt, s.Done = name, now, false
	s.Busy = now + DuelConfig.MoveTime(m)
	s.Quiet = now
	model:SetAttribute("Move", name)
	setAction(model, "attack", face)
	local token = s.Token
	if m.Ultimate then
		model:SetAttribute("Meter", 0)
		-- the SUPER FLASH: the other fighter is held for most of the cut-in, so the ultimate cannot be walked
		-- away from while it plays; the last moment of the wind-up is left free to dodge on reaction
		local hold = math.min(C.UltFreeze or 0, m.Startup)
		for _, victim in ipairs(foes(model)) do -- (2V2: the whole other team)
			if alive(victim) and hold > 0 then
				st(victim).Frozen = now + hold
				victim:SetAttribute("FrozenUntil", DuelConfig.Now() + hold)
			end
		end
		ultimate(model, face, token, m) -- every step on its own clock from now
	elseif m.Ability then
		Ability.Run(model, face, token, m, name)
	elseif m.Shot then
		task.delay(m.Startup, fireShot, model, face, token, m)
	else
		strike(model, face, name, m, m.Startup, m.Active, function(victim)
			s.Done = true
			land(model, victim, face, m)
		end)
	end
	return true
end

function Combat.Attack(model, face, low, dashing)
	local s = st(model)
	dashing = dashing == true and model:GetAttribute("Action") == "dodge"
	local name = Moves.NextLight(s.Move, os.clock() - (s.MoveAt or 0), airborne(model), low == true, dashing)
	return use(model, name, face)
end

function Combat.Heavy(model, face, dir)
	return use(model, Moves.Heavy(airborne(model), dir), face)
end

function Combat.Crouch(model, on)
	on = on == true
	if model:GetAttribute("Crouch") ~= on then
		model:SetAttribute("Crouch", on)
	end
end

function Combat.Special(model, slot, face)
	if slot ~= 1 and slot ~= 2 then
		return false
	end
	local s = st(model)
	if os.clock() < s.Cd[slot] then
		return false
	end
	local name = Moves.Special(model:GetAttribute("FighterId") or 1, slot)
	if not use(model, Moves.Start(name), face) then
		return false
	end
	local cd = Moves.Get(name).Cooldown or 3
	s.Cd[slot] = os.clock() + cd
	model:SetAttribute("Cd" .. slot, DuelConfig.Now() + cd)
	return true
end

-- let go of a charge: the blow itself, as strong as it was held for
function Combat.Release(model)
	return Ability.Release(model)
end

function Combat.Ultimate(model, face)
	if (model:GetAttribute("Meter") or 0) < C.MeterMax then
		return false
	end
	return use(model, Moves.Ult(model:GetAttribute("FighterId") or 1), face)
end

function Combat.Block(model, on, parry)
	if type(on) ~= "boolean" then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if not on then
		local was = s.Blocking
		s.Blocking = false
		if model:GetAttribute("Action") == "block" then
			setAction(model, "")
		end
		if was then
			-- a quick tap that parried nothing: a brief opening
			if s.CanParry and not s.Parried and now - (s.BlockAt or -math.huge) < C.Parry.Tap then
				s.BlockLock = now + C.Parry.Whiff
			end
		end
		return true
	end
	-- (the server keeps its own flag: the Action attribute may already say "block" on the owner's machine)
	if Combat.Busy(model) or (s.Blocking and model:GetAttribute("Action") == "block") or not hooks.CanAct(model) or now < (s.BlockLock or 0) then
		return false
	end
	s.Blocking = true
	s.BlockAt, s.Parried = now, false
	s.CanParry = hooks.PlayerOf(model) ~= nil or parry == true
	local opp = hooks.Opponent(model)
	local ra, ro = rootOf(model), opp and rootOf(opp)
	local face = (ra and ro) and (ro.Position.X >= ra.Position.X and 1 or -1) or model:GetAttribute("Face") or 1
	setAction(model, "block", face)
	return true
end

function Combat.Dodge(model, dir)
	if dir ~= 1 and dir ~= -1 then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if Combat.Busy(model) or now < s.NextDodge or not hooks.CanAct(model) then
		return false
	end
	if model:GetAttribute("Rules") == "Knockout" and airborne(model) then
		if s.AirDodged then
			return false -- one air dodge until they land
		end
		s.AirDodged = true
	end
	local D = C.Dodge
	s.DashAt = now
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	s.Token += 1 -- a dodge cancels nothing in flight, but our own pending hit tests stop
	setAction(model, "dodge", nil, dir)
	return true
end

-- GRAB (DuelConfig.Combat.Throw): the hand comes out after Startup and can catch for Active seconds. Once it
-- does: a short freeze, the victim held (GrabBy, their machine keeps them in place), a moment to break free,
-- then the fighter's own throw (DuelConfig.Grabs) lets them fly. Nobody else can touch the pair meanwhile.
local function letGo(model)
	local s = st(model)
	s.Grab, s.Held = nil, nil
	model:SetAttribute("GrabBy", 0)
end

local function catch(model, victim, face)
	local T = C.Throw
	local s, vs = st(model), st(victim)
	local now = os.clock()
	local fid = model:GetAttribute("FighterId") or 1
	local g = DuelConfig.GrabOf(fid)
	local len = Moves.GrabTime(fid)
	local grab = { By = model, At = now }
	vs.Grab = grab
	vs.Token += 1
	vs.Blocking = false
	vs.Busy = now + len + 0.1
	vs.Held, s.Held = now + len, now + len
	victim:SetAttribute("Move", "")
	victim:SetAttribute("GrabBy", model:GetAttribute("Slot") or 0)
	victim:SetAttribute("GrabKind", fid)
	setAction(victim, "thrown", -face)
	s.Busy = now + len + T.After
	model:SetAttribute("ThrowAt", DuelConfig.Now())
	model:SetAttribute("HitStop", T.Freeze)
	victim:SetAttribute("HitStop", T.Freeze)
	model:SetAttribute("HitConfirmAt", DuelConfig.Now())
	victim:SetAttribute("GrabbedAt", DuelConfig.Now())
	task.delay(len, function()
		if grab.Done or vs.Grab ~= grab then
			return
		end
		grab.Done = true
		letGo(victim)
		s.Held = nil
		if not alive(model) or not alive(victim) then
			return
		end
		vs.Busy = 0
		local way = g.Back and -face or face
		land(model, victim, way, { Damage = T.Damage, Knock = g.Knock, KnockUp = g.Up, HitStun = T.HitStun, Unblockable = true, Throw = true, Meter = T.Meter, Key = "Grab" })
		model:SetAttribute("Face", way)
	end)
end

function Combat.Throw(model, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	local T = C.Throw
	local s = st(model)
	local now = os.clock()
	-- being held: this press breaks free
	local g = s.Grab
	if model:GetAttribute("Action") == "thrown" and g then
		if g.Done or now - g.At > T.Tech + math.min(delayOf(model), 0.1) then
			return false
		end
		g.Done = true
		letGo(model)
		local by = g.By
		local bs = st(by)
		bs.Token += 1
		bs.Held = nil
		local ra, rb = rootOf(model), rootOf(by)
		local dir = (ra and rb and rb.Position.X >= ra.Position.X) and 1 or -1
		s.Busy, bs.Busy = now + 0.25, now + 0.25
		setAction(model, "hurt")
		setAction(by, "hurt")
		knock(model, -dir * T.TechPush, 0, 0.25)
		knock(by, dir * T.TechPush, 0, 0.25)
		model:SetAttribute("TechAt", DuelConfig.Now())
		return true
	end
	if Combat.Busy(model) or not hooks.CanAct(model) or airborne(model) then
		return false
	end
	s.Token += 1
	s.Busy = now + T.Startup + T.Active + T.Recovery
	s.Quiet = now
	model:SetAttribute("Move", "")
	setAction(model, "throw", face)
	s.Grabbing = { From = now + T.Startup, To = now + T.Startup + T.Active, Face = face, Token = s.Token }
	return true
end

-- can this body be caught right now?
local GRABBABLE = { [""] = true, block = true, guardbreak = true }
local function stepGrab(model, s)
	local g = s.Grabbing
	if not g then
		return
	end
	local now = os.clock()
	if g.Token ~= s.Token or not alive(model) or model:GetAttribute("Action") ~= "throw" then
		s.Grabbing = nil
		return
	end
	if now < g.From then
		return
	end
	local ra = rootOf(model)
	for _, victim in ipairs(foes(model)) do
		local rv = rootOf(victim)
		if ra and rv and alive(victim) and not untouchable(victim) and not airborne(victim) and GRABBABLE[victim:GetAttribute("Action") or ""] then
			local vx = placeAt(victim, delayOf(model))
			local dx = (vx - ra.Position.X) * g.Face
			local box = Boxes.Hurt(victim, false)
			if dx >= -0.5 and dx - (g.Face > 0 and -box.L or box.R) <= C.Throw.Range then
				s.Grabbing = nil
				catch(model, victim, g.Face)
				return
			end
		end
	end
	if now >= g.To then
		s.Grabbing = nil -- a miss: the long recovery is the punishment
	end
end

-- BURST: once per match (as often as you like in training), while reeling from a hit
function Combat.Burst(model)
	local B = C.Burst
	local s = st(model)
	local now = os.clock()
	local training = hooks.Training(model)
	if s.Cine or not alive(model) or not hooks.CanAct(model) or (model:GetAttribute("BurstUsed") and not training) then
		return false
	end
	if model:GetAttribute("Action") ~= "hurt" or now >= s.Busy or now < (s.Frozen or 0) or (model:GetAttribute("Meter") or 0) < B.Meter then
		return false
	end
	model:SetAttribute("Meter", (model:GetAttribute("Meter") or 0) - B.Meter)
	model:SetAttribute("BurstUsed", true)
	model:SetAttribute("BurstAt", DuelConfig.Now())
	s.Token += 1
	s.Busy = now + 0.2
	s.Invuln = now + B.Invuln
	setAction(model, "burst")
	local opp = hooks.Opponent(model)
	if opp and alive(opp) then
		local os_ = st(opp)
		os_.Token += 1
		os_.Busy = now + B.Stun
		os_.Combo = 0
		opp:SetAttribute("Combo", 0)
		opp:SetAttribute("Move", "")
		local ra, ro = rootOf(model), rootOf(opp)
		local dir = (ra and ro and ro.Position.X >= ra.Position.X) and 1 or -1
		setAction(opp, "hurt", -dir)
		knock(opp, dir * B.Push, B.PushUp, B.Stun)
	end
	return true
end

-- every Heartbeat: projectiles, clearing finished actions, combo reset, training refills
-- KNOCKOUT: the recovery special (up in the air, after the jumps are spent): the fighter's Rise, or an equal
-- updraft for those without one. Once per airtime, whatever its cooldown
function Combat.Recover(model, face)
	if model:GetAttribute("Rules") ~= "Knockout" or not airborne(model) then
		return false
	end
	local s = st(model)
	if s.Recovered then
		return false
	end
	if use(model, "Rise", face) then
		s.Recovered = true
		model:SetAttribute("RecoverAt", DuelConfig.Now())
		return true
	end
	return false
end


function Combat.Protect(model, seconds)
	local s = st(model)
	s.Protect = os.clock() + seconds
	model:SetAttribute("ProtectUntil", DuelConfig.Now() + seconds)
end

-- what AbilityServer.lua works with
function Combat.Api()
	return {
		St = st, Foes = foes, Alive = alive, Root = rootOf, Airborne = airborne, Untouchable = untouchable, Knock = knock, SetAction = setAction,
		Strike = strike, Shot = fireShot, Hit = Combat.AbilityHit, Hooks = hooks,
	}
end

local stepBody

function Combat.Step(dt)
	remember()
	Report.Run("shots", stepShots, dt or 1 / 60)
	Report.Run("places", Ability.Step, dt or 1 / 60)
	Report.Run("hits", stepStrikes)
	Report.Run("ultimate scenes", UltCine.Step)
	for model, s in pairs(state) do
		if not model.Parent then
			state[model] = nil
		else
			Report.Run("combat for " .. model.Name, stepBody, model, s, dt) -- one broken body never stops the rest
		end
	end
end

function stepBody(model, s, dt)
	local now = os.clock()
	local training = hooks.Training(model)
	local a = model:GetAttribute("Action")
	stepGrab(model, s)
	a = model:GetAttribute("Action")
	if (s.AirDodged or s.Recovered) and not airborne(model) then -- landed: the air dodge and recovery are back
		s.AirDodged, s.Recovered = nil, nil
	end
	if s.Protect and s.Protect > 0 and now >= s.Protect then
		s.Protect = 0
		model:SetAttribute("ProtectUntil", 0)
	end
	if (a == "attack" or a == "dodge" or a == "hurt" or a == "throw" or a == "thrown" or a == "guardbreak" or a == "burst" or a == "cine") and now >= s.Busy then
		setAction(model, "")
		if a == "attack" or a == "cine" then
			model:SetAttribute("Move", "")
		elseif a == "guardbreak" then
			setGuard(model, s, C.Guard.Refill) -- back on their feet with part of a guard
		end
		if s.Grab then
			letGo(model)
		end
	end
	-- the guard: drains while held, comes back a moment after letting go
	local G = C.Guard
	if a == "block" then
		s.GuardAt = now
		setGuard(model, s, s.Guard - G.PerSecond * (dt or 1 / 60))
		if s.Guard <= 0 then
			breakGuard(model)
		end
	elseif s.Guard < G.Max and a ~= "guardbreak" and now - (s.GuardAt or 0) >= G.RegenDelay then
		setGuard(model, s, s.Guard + G.Regen * (dt or 1 / 60))
	end
	if s.Combo > 0 and now - s.Quiet > 1 then
		s.Combo = 0
		model:SetAttribute("Combo", 0)
		model:SetAttribute("ComboDamage", 0)
	end
	-- TRAINING option: the meter never runs out
	if training and model:GetAttribute("InfMeter") and (model:GetAttribute("Meter") or 0) < C.MeterMax then
		model:SetAttribute("Meter", C.MeterMax)
	end
	-- TRAINING: after a quiet moment, full health and a full meter, so you can keep practising
	if training and alive(model) and now - s.Quiet > C.TrainingRefill then
		if (model:GetAttribute("Health") or 0) < C.MaxHealth then
			model:SetAttribute("Health", C.MaxHealth)
		end
		if (model:GetAttribute("Meter") or 0) < C.MeterMax then
			model:SetAttribute("Meter", C.MeterMax)
		end
		if s.Guard < C.Guard.Max and a ~= "block" and a ~= "guardbreak" then
			setGuard(model, s, C.Guard.Max)
		end
	end
end

return Combat
