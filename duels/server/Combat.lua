--[[
	COMBAT  (ServerScriptService.Duels.Combat)
	The server decides everything. Clients only ask:
	  "Attack" face low    light attack: J1 -> J2 -> J3 chain on the ground, Air -> Air2 in the air, the Low sweep
	                       when low (crouching) (Moves.NextLight)
	  "Heavy" face         heavy attack: a launcher on the ground (free to jump after it lands), a spike in the air
	  "Special" slot face  the fighter's special 1 or 2 (a Dash, Wave or Rise move, see their Kit); cooldowns
	  "Ultimate" face      needs a full meter: the fighter's own ultimate (DuelConfig.Ultimates: timed blows,
	                       projectiles, roots; each blockable, dodgeable, and the meter is spent either way)
	  "Block" on           hold the guard (chip damage only; the ultimate goes through)
	  "Dodge" dir          dash with invulnerable frames
	  "Stance"             switch between the fighter's two stances (DuelConfig.Stances): on the ground,
	                       SwitchTime long, Cooldown apart; may cut short a J1 / J2 that has hit
	  "Throw" face         grab at close range (beats block, loses to attacks); while being thrown, escapes
	  "Burst"              once per match, while being hit: spend meter to throw the attacker off
	DEFENCE (DuelConfig.Combat.Guard / Parry / Throw / Burst): blocking drains Guard, an empty guard breaks
	(Action "guardbreak"); a block pressed just before the hit parries it (ParryAt); a quick block tap that
	parries nothing leaves you unable to block for a moment. After a finisher or a throw knocks you down, you
	are untouchable for GetupInvuln once you are up.
	Each request is checked (alive, not stunned, cancel rules, cooldowns, meter, argument types). Hits are tested
	here, at the move's active frames, against where the bodies are on the server. Projectiles fly here.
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
	  Stance "A" | "B", StanceAt          the current stance and when it changed (Action "stance" while switching)
	  Guard (0..Max), GuardBreakAt, ParryAt, ThrowAt, TechAt, BurstAt, BurstUsed
	  Action also: throw | thrown | guardbreak | burst
	Knockback goes to the victim's own machine (Net "Knock", vx, vy, stun); player-less bodies are pushed here.
	Projectiles are parts in workspace.DuelShots with attributes Color, Face, Radius, MatchId.

	Combat.Init(net, hooks)  hooks: Opponent(model), Opponents(model) (optional: every foe, nearest first), PlayerOf(model), Ko(loser, winner), Training(model) -> bool,
	  CanAct(model) -> bool (that fighter's match allows fighting now). Every hook is asked about one body,
	  so one Combat serves every match instance on the server.
	Combat.Setup(model, keepMeter)  Combat.Free(model)  Combat.Busy(model)  Combat.Push(model)  Combat.Step(dt)
	Combat.Attack(model, face)  Combat.Heavy(model, face)  Combat.Special(model, slot, face)  Combat.Ultimate(model, face)
	Combat.Block(model, on, parry)  Combat.Dodge(model, dir)  Combat.Stance(model) -> bool
	Combat.Throw(model, face)  Combat.Burst(model) -> bool  (parry: the CPU may parry only when it says so)
	Combat.Mod(model, key) -> the multiplier its current stance gives (DuelConfig.StanceMod)
	KNOCKOUT bodies (attribute Rules = "Knockout", stage from hooks.Stage(model)): hits add to Percent instead
	of taking Health (nobody is knocked out by damage), and push harder the higher it is (Knockout.Launch).
	In the air: one dodge and one recovery (Combat.Recover: the Rise special, or an equal updraft) per airtime.
	Combat.Protect(model, seconds): untouchable after a respawn, until it runs out or they attack.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local Report = require(script.Parent:WaitForChild("Report"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy, NextDodge, Invuln, Push, Move, MoveAt, Token, Combo, Cd = {}, Quiet }
local shots = {}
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

function Combat.Mod(model, key)
	return DuelConfig.StanceMod(model:GetAttribute("FighterId"), model:GetAttribute("Stance"), key)
end
local mod = Combat.Mod

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

-- can't be hit now: dodging, or just up after a knockdown
local function untouchable(model)
	local s = st(model)
	local now = os.clock()
	return now < s.Invuln or now < (s.Protect or 0) or (s.GetupFrom ~= nil and now >= s.GetupFrom and now < s.GetupTo)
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
end

function Combat.Setup(model, keepMeter)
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
	if model:GetAttribute("Rules") == "Knockout" then
		model:SetAttribute("Percent", 0)
	end
	model:SetAttribute("ProtectUntil", 0)
	if model:GetAttribute("Stance") ~= "B" then -- the stance carries over between rounds
		model:SetAttribute("Stance", "A")
	end
	setAction(model, "")
end

function Combat.Free(model)
	state[model] = nil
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
	return foot > DuelConfig.Arena.FloorY + 0.6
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

local function land(attacker, victim, face, info)
	local now = os.clock()
	if hooks.OnHit then
		hooks.OnHit(attacker, victim, info)
	end
	local vs, as = st(victim), st(attacker)
	vs.Quiet, as.Quiet = now, now
	local armored = false
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	local ko = victim:GetAttribute("Rules") == "Knockout" -- damage percent, not health
	if not info.Unblockable and victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face then
		-- PARRY: the guard went up just in time: nothing gets through, and a swing (not a shot) is thrown off
		if vs.CanParry and now - (vs.BlockAt or -math.huge) <= C.Parry.Window then
			vs.Parried = true
			victim:SetAttribute("ParryAt", DuelConfig.Now())
			addMeter(victim, C.Parry.Meter)
			if not info.Shot then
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
		local chip = math.max(1, math.floor(info.Damage * C.Block.Chip * mod(victim, "Chip") + 0.5))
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
		-- stance armour: the first light hit of a combo does not stagger them
		local f = DuelConfig.StanceOf(victim:GetAttribute("FighterId"))
		armored = not reeling and info.Light and not info.Air and victim:GetAttribute("Stance") == "B" and f ~= nil and f.Mods.Armor == true
		as.Combo = reeling and as.Combo + 1 or 1
		if as.Combo == 1 then
			as.ComboDamage, vs.AirHits = 0, 0
		end
		-- juggle limit: after AirJuggle hits in the air the victim drops out of the combo
		if airborne(victim) then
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
		if key and C.Stale then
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
		if stunMul < 1 and info.HitStun then
			info = table.clone(info)
			info.HitStun *= stunMul
			info.Meter = (info.Meter or 6) * stunMul
		end
		local stat = DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Power") / DuelConfig.StatMul(victim:GetAttribute("FighterId"), "Defence")
		stat *= mod(attacker, "Power") * mod(victim, "Guard") -- stances
		if info.Shot then
			stat *= mod(attacker, "Shot")
		elseif info.Air then
			stat *= mod(attacker, "Air")
		end
		if info.Final then
			stat *= mod(attacker, "Finisher")
		end
		local dmg = math.max(1, math.floor(info.Damage * scale * stat + 0.5))
		if ko then
			victim:SetAttribute("Percent", (victim:GetAttribute("Percent") or 0) + dmg)
		else
			hp = math.max(hp - dmg, 0)
			victim:SetAttribute("Health", hp)
		end
		victim:SetAttribute("LastDamage", dmg)
		as.ComboDamage = (as.ComboDamage or 0) + dmg
		attacker:SetAttribute("Combo", as.Combo)
		attacker:SetAttribute("ComboDamage", as.ComboDamage)
		attacker:SetAttribute("ComboAt", DuelConfig.Now())
		attacker:SetAttribute("HitConfirmAt", DuelConfig.Now())
		addMeter(attacker, (info.Meter or 6) * DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Technique") * mod(attacker, "Meter"))
		addMeter(victim, C.MeterOnHurt)
		if info.Launcher then
			as.Busy = math.min(as.Busy, now + 0.12) -- free to jump after them
		end
		if hooks.OnDamage then
			hooks.OnDamage(attacker, victim, info, as.Combo)
		end
	end
	if hp <= 0 then
		victim:SetAttribute("HitStop", C.HitStops.Ko)
		attacker:SetAttribute("HitStop", C.HitStops.Ko)
	end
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
	elseif armored then
		victim:SetAttribute("ArmorAt", DuelConfig.Now()) -- took the damage, kept their footing
	else
		setAction(victim, "hurt", -face)
		vs.Busy = now + info.HitStun
		if ko then -- the higher the damage, the further they fly (the stun itself stays the move's own)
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

local function inBox(attacker, victim, face, m)
	local ra, rv = rootOf(attacker), rootOf(victim)
	if not (ra and rv) then
		return false
	end
	local dx = (rv.Position.X - ra.Position.X) * face
	local dy = rv.Position.Y - ra.Position.Y
	if dx < -(C.BackSlack or 0.6) or dx > (m.Reach or 0) * mod(attacker, "Reach") + (C.HitSlack or 0) then
		return false
	end
	if m.Air then
		return dy <= 1.5 + (C.HitSlack or 0) and dy >= -m.Height
	end
	return math.abs(dy) <= m.Height + (C.HitSlack or 0)
end

-- the move's hit test, at an active moment; true if it connected (or was blocked)
local function strike(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or s.Done or not alive(attacker) or attacker:GetAttribute("Action") ~= "attack" then
		return true -- interrupted, or already hit: stop testing
	end
	for _, victim in ipairs(foes(attacker)) do
		if alive(victim) and not untouchable(victim) and inBox(attacker, victim, face, m) then
			s.Done = true
			land(attacker, victim, face, m)
			return true
		end
	end
	return false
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
		y = DuelConfig.Arena.FloorY + DuelConfig.RootHeight()
	end
	p.CFrame = CFrame.new(ra.Position.X + face * 1.4, y, 0)
	local r = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 1]
	p:SetAttribute("Color", r and r.Accent or Color3.new(1, 1, 1))
	if m.Shot.Look then
		p:SetAttribute("Look", m.Shot.Look) -- (an ultimate's projectile: drawn its own way, Fx)
	end
	p:SetAttribute("Face", face)
	p:SetAttribute("Radius", m.Shot.Radius)
	p:SetAttribute("MatchId", attacker:GetAttribute("MatchId") or 0)
	p.Parent = shotFolder
	table.insert(shots, { Part = p, Owner = attacker, Face = face, M = m, Dist = 0 })
end

local function stepShots(dt)
	for i = #shots, 1, -1 do
		local sh = shots[i]
		local p = sh.Part
		local step = sh.M.Shot.Speed * dt
		sh.Dist += step
		local x = p.Position.X + sh.Face * step
		local stage = sh.Owner.Parent and hooks.Stage and hooks.Stage(sh.Owner)
		local edge = stage and stage.HalfWidth + DuelConfig.Knockout.Blast.Side or DuelConfig.Arena.HalfWidth + 2
		local done = sh.Dist >= sh.M.Shot.Range or math.abs(x - (sh.Owner:GetAttribute("OriginX") or 0)) > edge or not sh.Owner.Parent
		if not done then
			p.CFrame = CFrame.new(x, p.Position.Y, 0)
			for _, victim in ipairs(foes(sh.Owner)) do
				local rv = rootOf(victim)
				local tall = sh.M.Shot.Ground and 1.2 or 2.6
				if rv and alive(victim) and math.abs(rv.Position.X - x) <= sh.M.Shot.Radius + 0.6 and math.abs(rv.Position.Y - p.Position.Y) <= tall then
					if not untouchable(victim) then
						if sh.M.UltStep then
							Combat.UltHit(sh.Owner, victim, sh.Face, sh.M)
						else
							land(sh.Owner, victim, sh.Face, sh.M)
						end
						done = true
						break
					end
				end
			end
		end
		if done then
			p:Destroy()
			table.remove(shots, i)
		end
	end
end

-- an ULTIMATE's blow lands (or is blocked): the hit, its look, and what a clean hit does next
-- (Pull: drawn in on the charm's cord; Freeze: held in ice; Then: a second blow a moment later)
function Combat.UltHit(attacker, victim, face, info)
	land(attacker, victim, face, info)
	local now = DuelConfig.Now()
	if (attacker:GetAttribute("UltHitAt") or 0) < (attacker:GetAttribute("ActionAt") or 0) then
		attacker:SetAttribute("UltHitAt", now) -- (the first blow of this ultimate that connected)
	end
	victim:SetAttribute("UltLook", info.Look or "")
	victim:SetAttribute("UltLookAt", now)
	if victim:GetAttribute("Action") ~= "hurt" then
		return -- blocked, parried or knocked out: nothing follows
	end
	if info.Freeze then
		victim:SetAttribute("IcedUntil", now + info.Freeze)
	end
	if info.Pull then
		local ra, rv = rootOf(attacker), rootOf(victim)
		if ra and rv then
			local gap = (rv.Position.X - ra.Position.X) * face - info.Pull
			if gap > 0 then
				knock(victim, -face * gap / 0.2, 0, 0.2)
			end
		end
	end
	if info.Then then
		local t = info.Then
		local token = st(attacker).Token
		task.delay(t.Delay or 0.2, function()
			if st(attacker).Token == token and alive(attacker) and alive(victim) and victim:GetAttribute("Action") == "hurt" then
				Combat.UltHit(attacker, victim, face, t)
			end
		end)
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
		local floor = DuelConfig.Arena.FloorY + DuelConfig.RootHeight()
		for _, v in ipairs(foes(attacker)) do
			local rv = rootOf(v)
			if rv and alive(v) and not untouchable(v) and math.abs(rv.Position.X - spot) <= info.Width and rv.Position.Y - floor <= 2.2 then
				Combat.UltHit(attacker, v, face, info)
				return -- (one foe: the nearest)
			end
		end
	end)
end

-- a blow tested over its window until it connects
local function ultStrike(attacker, face, token, step)
	local s = st(attacker)
	local info, done = step.Hit, false
	local checks = math.max(2, math.ceil((step.Window or 0.08) / (C.HitEvery or 0.03)))
	for i = 0, checks do
		task.delay((step.Window or 0.08) * i / checks, function()
			if done or s.Token ~= token or not alive(attacker) or attacker:GetAttribute("Action") ~= "attack" then
				return
			end
			for _, victim in ipairs(foes(attacker)) do
				if alive(victim) and not untouchable(victim) and inBox(attacker, victim, face, info) then
					done = true
					Combat.UltHit(attacker, victim, face, info)
					return
				end
			end
		end)
	end
end

local function ultimate(attacker, face, token, m)
	for _, step in ipairs(m.Steps) do
		task.delay(step.At, function()
			if st(attacker).Token ~= token or not alive(attacker) then
				return -- interrupted (hit, parried, knocked out)
			end
			if step.Hit then
				ultStrike(attacker, face, token, step)
			elseif step.Shot then
				fireShot(attacker, face, token, step.Shot)
			elseif step.Roots then
				roots(attacker, face, token, step.Roots)
			end
		end)
	end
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
		if a ~= "attack" or not Moves.CanCancel(s.Move, now - (s.MoveAt or 0), name) then
			return false
		end
	end
	-- stances may make a move a little quicker or slower to start / recover (never the ultimate)
	local su, rc = mod(model, "Startup"), mod(model, "Recovery")
	if (su ~= 1 or rc ~= 1) and not m.Ultimate then
		m = table.clone(m)
		m.Startup, m.Recovery = m.Startup * su, m.Recovery * rc
		m.Key = name -- still the same move for the stale count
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
	elseif m.Shot then
		task.delay(m.Startup, fireShot, model, face, token, m)
	elseif m.Sweep then
		local checks = math.max(2, math.floor(m.Active / 0.04))
		for i = 0, checks do
			task.delay(m.Startup + m.Active * i / checks, strike, model, face, token, m)
		end
	else
		-- tested all through the active part (strike stops once it has hit), so a hit is never skipped
		-- between two checks
		local checks = math.max(2, math.ceil(m.Active / (C.HitEvery or 0.03)))
		for i = 0, checks do
			task.delay(m.Startup + m.Active * i / checks, strike, model, face, token, m)
		end
	end
	return true
end

function Combat.Attack(model, face, low)
	local s = st(model)
	local name = Moves.NextLight(s.Move, os.clock() - (s.MoveAt or 0), airborne(model), low == true)
	return use(model, name, face)
end

function Combat.Heavy(model, face)
	return use(model, Moves.Heavy(airborne(model)), face)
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
	if not use(model, name, face) then
		return false
	end
	local cd = Moves.Get(name).Cooldown or 3
	s.Cd[slot] = os.clock() + cd
	model:SetAttribute("Cd" .. slot, DuelConfig.Now() + cd)
	return true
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
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	s.Token += 1 -- a dodge cancels nothing in flight, but our own pending hit tests stop
	setAction(model, "dodge", nil, dir)
	return true
end

-- THROW: a grab at close range after Startup. Beats a block; an attack, a dodge or the air makes it miss.
-- The victim may escape (press Throw) within Tech, else it lands as an unblockable hit.
function Combat.Throw(model, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	local T = C.Throw
	local s = st(model)
	local now = os.clock()
	-- being thrown: this press is the escape
	local g = s.Grab
	if model:GetAttribute("Action") == "thrown" and g then
		if g.Done or now - g.At > T.Tech then
			return false
		end
		g.Done, s.Grab = true, nil
		local by = g.By
		local bs = st(by)
		bs.Token += 1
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
	local token = s.Token
	s.Busy = now + T.Startup + T.Recovery
	s.Quiet = now
	model:SetAttribute("Move", "")
	setAction(model, "throw", face)
	task.delay(T.Startup, function()
		if s.Token ~= token or not alive(model) or model:GetAttribute("Action") ~= "throw" then
			return
		end
		local victim = hooks.Opponent(model)
		if not victim or not alive(victim) or untouchable(victim) or airborne(victim) then
			return -- whiff: the recovery is the punishment
		end
		local ra, rv = rootOf(model), rootOf(victim)
		local dx = (ra and rv) and (rv.Position.X - ra.Position.X) * face or math.huge
		local va = victim:GetAttribute("Action")
		if dx < -0.5 or dx > T.Range or va == "attack" or va == "throw" or va == "thrown" or va == "dodge" then
			return
		end
		local vs = st(victim)
		local t0 = os.clock()
		local grab = { By = model, At = t0 }
		vs.Grab = grab
		vs.Token += 1
		vs.Busy = t0 + T.Tech + 0.05
		victim:SetAttribute("Move", "")
		setAction(victim, "thrown", -face)
		s.Busy = t0 + T.Tech + T.Recovery
		model:SetAttribute("ThrowAt", DuelConfig.Now())
		task.delay(T.Tech, function()
			if grab.Done or vs.Grab ~= grab or not alive(model) or not alive(victim) then
				return
			end
			grab.Done, vs.Grab = true, nil
			vs.Busy = 0
			land(model, victim, face, { Damage = T.Damage, Knock = T.Knock, KnockUp = T.KnockUp, HitStun = T.HitStun, Unblockable = true, Throw = true, Meter = T.Meter })
		end)
	end)
	return true
end

-- BURST: once per match (as often as you like in training), while reeling from a hit
function Combat.Burst(model)
	local B = C.Burst
	local s = st(model)
	local now = os.clock()
	local training = hooks.Training(model)
	if not alive(model) or not hooks.CanAct(model) or (model:GetAttribute("BurstUsed") and not training) then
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

-- switch stance: A <-> B. On the ground and free, or cutting short a light J1 / J2 that has already hit.
function Combat.Stance(model)
	local S = DuelConfig.Stances
	if not DuelConfig.StanceOf(model:GetAttribute("FighterId")) or not alive(model) or not hooks.CanAct(model) or airborne(model) then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if now < (s.NextStance or 0) or now < (s.Frozen or 0) then
		return false
	end
	if now < s.Busy then
		local cancel = model:GetAttribute("Action") == "attack" and (s.Move == "J1" or s.Move == "J2") and s.Done
		if not cancel then
			return false
		end
	end
	s.NextStance = now + S.Cooldown
	s.Token += 1 -- a cut-short swing tests no more hits
	s.Busy = now + S.SwitchTime
	s.Quiet = now
	model:SetAttribute("Move", "")
	model:SetAttribute("Stance", model:GetAttribute("Stance") == "B" and "A" or "B")
	model:SetAttribute("StanceAt", DuelConfig.Now())
	setAction(model, "stance")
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

local stepBody

function Combat.Step(dt)
	Report.Run("shots", stepShots, dt or 1 / 60)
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
	if (s.AirDodged or s.Recovered) and not airborne(model) then -- landed: the air dodge and recovery are back
		s.AirDodged, s.Recovered = nil, nil
	end
	if s.Protect and s.Protect > 0 and now >= s.Protect then
		s.Protect = 0
		model:SetAttribute("ProtectUntil", 0)
	end
	if (a == "attack" or a == "dodge" or a == "hurt" or a == "stance" or a == "throw" or a == "thrown" or a == "guardbreak" or a == "burst") and now >= s.Busy then
		setAction(model, "")
		if a == "attack" then
			model:SetAttribute("Move", "")
		elseif a == "guardbreak" then
			setGuard(model, s, C.Guard.Refill) -- back on their feet with part of a guard
		end
		s.Grab = nil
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
