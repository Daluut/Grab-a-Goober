--[[
	COMBAT  (ServerScriptService.Duels.Combat)
	The server decides everything. Clients only ask:
	  "Attack" face        light attack: J1 -> J2 -> J3 chain on the ground, Air -> Air2 in the air (Moves.NextLight)
	  "Heavy" face         heavy attack: a launcher on the ground (free to jump after it lands), a spike in the air
	  "Special" slot face  the fighter's special 1 or 2 (a Dash, Wave or Rise move, see their Kit); cooldowns
	  "Ultimate" face      needs a full meter: a lock-on flurry that ends in a big launch
	  "Block" on           hold the guard (chip damage only; the ultimate goes through)
	  "Dodge" dir          dash with invulnerable frames
	  "Stance"             switch between the fighter's two stances (DuelConfig.Stances): on the ground,
	                       SwitchTime long, Cooldown apart; may cut short a J1 / J2 that has hit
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
	Knockback goes to the victim's own machine (Net "Knock", vx, vy, stun); player-less bodies are pushed here.
	Projectiles are parts in workspace.DuelShots with attributes Color, Face, Radius, MatchId.

	Combat.Init(net, hooks)  hooks: Opponent(model), PlayerOf(model), Ko(loser, winner), Training(model) -> bool,
	  CanAct(model) -> bool (that fighter's match allows fighting now). Every hook is asked about one body,
	  so one Combat serves every match instance on the server.
	Combat.Setup(model, keepMeter)  Combat.Free(model)  Combat.Busy(model)  Combat.Push(model)  Combat.Step(dt)
	Combat.Attack(model, face)  Combat.Heavy(model, face)  Combat.Special(model, slot, face)  Combat.Ultimate(model, face)
	Combat.Block(model, on)  Combat.Dodge(model, dir)  Combat.Stance(model) -> bool
	Combat.Mod(model, key) -> the multiplier its current stance gives (DuelConfig.StanceMod)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy, NextDodge, Invuln, Push, Move, MoveAt, Token, Combo, Cd = {}, Quiet }
local shots = {}
local shotFolder

local function st(model)
	local s = state[model]
	if not s then
		s = { Busy = 0, NextDodge = 0, Invuln = 0, Token = 0, Combo = 0, Cd = { 0, 0 }, Quiet = os.clock() }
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

-- the stance's special: is this move the special in the slot its stance B changes?
local function isStanceSpecial(model, move)
	local f = DuelConfig.StanceOf(model:GetAttribute("FighterId"))
	return f ~= nil and model:GetAttribute("Stance") == "B" and Moves.Special(model:GetAttribute("FighterId") or 1, f.Special) == move
end

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

local function addMeter(model, n)
	if hooks.Training(model) then
		n *= 3
	end
	model:SetAttribute("Meter", math.clamp((model:GetAttribute("Meter") or 0) + n, 0, C.MeterMax))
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
	model:SetAttribute("Combo", 0)
	model:SetAttribute("Move", "")
	if model:GetAttribute("Stance") ~= "B" then -- the stance carries over between rounds
		model:SetAttribute("Stance", "A")
	end
	setAction(model, "")
end

function Combat.Free(model)
	state[model] = nil
end

function Combat.Busy(model)
	return os.clock() < st(model).Busy or not alive(model)
end

local function airborne(model)
	local r = rootOf(model)
	return r ~= nil and r.Position.Y - DuelConfig.RootHeight() > DuelConfig.Arena.FloorY + 0.6
end
Combat.Airborne = airborne

-- push a body: its owner's machine moves it (no lag for them); the server moves player-less bodies itself
local function knock(model, vx, vy, stun)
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
local function land(attacker, victim, face, info)
	local now = os.clock()
	if hooks.OnHit then
		hooks.OnHit(attacker, victim, info)
	end
	local vs, as = st(victim), st(attacker)
	vs.Quiet, as.Quiet = now, now
	local armored = false
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	if not info.Unblockable and victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face then
		local chip = math.max(1, math.floor(info.Damage * C.Block.Chip * mod(victim, "Chip") + 0.5))
		hp = math.max(hp - chip, 0)
		victim:SetAttribute("Health", hp)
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
		hp = math.max(hp - dmg, 0)
		victim:SetAttribute("Health", hp)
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
	victim:SetAttribute("HitAt", DuelConfig.Now())
	if hp <= 0 then
		setAction(victim, "ko", -face)
		vs.Busy = math.huge
		knock(victim, face * math.max(info.Knock, 16), math.max(info.KnockUp or 0, 22), 0.5)
		local winner = attacker
		task.delay(C.VictoryDelay, function()
			if winner.Parent and alive(winner) then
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
		knock(victim, face * info.Knock, info.KnockUp or 0, info.HitStun)
	end
end

local function inBox(attacker, victim, face, m)
	local ra, rv = rootOf(attacker), rootOf(victim)
	if not (ra and rv) then
		return false
	end
	local dx = (rv.Position.X - ra.Position.X) * face
	local dy = rv.Position.Y - ra.Position.Y
	if dx < -0.6 or dx > (m.Reach or 0) * mod(attacker, "Reach") then
		return false
	end
	if m.Air then
		return dy <= 1.5 and dy >= -m.Height
	end
	return math.abs(dy) <= m.Height
end

-- the move's hit test, at an active moment; true if it connected (or was blocked)
local function strike(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or s.Done or not alive(attacker) or attacker:GetAttribute("Action") ~= "attack" then
		return true -- interrupted, or already hit: stop testing
	end
	local victim = hooks.Opponent(attacker)
	if not victim or not alive(victim) or os.clock() < st(victim).Invuln or not inBox(attacker, victim, face, m) then
		return false
	end
	s.Done = true
	land(attacker, victim, face, m)
	return true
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
	p.CFrame = CFrame.new(ra.Position.X + face * 1.4, ra.Position.Y + 0.4, 0)
	local r = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 1]
	p:SetAttribute("Color", r and r.Accent or Color3.new(1, 1, 1))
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
		local done = sh.Dist >= sh.M.Shot.Range or math.abs(x - (sh.Owner:GetAttribute("OriginX") or 0)) > DuelConfig.Arena.HalfWidth + 2 or not sh.Owner.Parent
		if not done then
			p.CFrame = CFrame.new(x, p.Position.Y, 0)
			local victim = hooks.Opponent(sh.Owner)
			local rv = victim and rootOf(victim)
			if rv and alive(victim) and math.abs(rv.Position.X - x) <= sh.M.Shot.Radius + 0.6 and math.abs(rv.Position.Y - p.Position.Y) <= 2.6 then
				if os.clock() >= st(victim).Invuln then
					land(sh.Owner, victim, sh.Face, sh.M)
					done = true
				end
			end
		end
		if done then
			p:Destroy()
			table.remove(shots, i)
		end
	end
end

local function ultimate(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or not alive(attacker) then
		return
	end
	local victim = hooks.Opponent(attacker)
	if not victim or not alive(victim) or os.clock() < st(victim).Invuln or not inBox(attacker, victim, face, m) then
		return -- dodged or out of range: the meter is spent anyway
	end
	-- locked in: the flurry, then the launch
	st(victim).Busy = os.clock() + m.Active + 0.4
	attacker:SetAttribute("UltHitAt", DuelConfig.Now())
	local gap = m.Active / m.Hits
	for i = 1, m.Hits do
		task.delay((i - 1) * gap, function()
			if s.Token ~= token or not alive(attacker) or not alive(victim) then
				return
			end
			local final = i == m.Hits
			land(attacker, victim, face, {
				Damage = final and m.FinalDamage or m.Damage,
				Knock = final and m.FinalKnock or m.Knock,
				KnockUp = final and m.FinalKnockUp or 0,
				HitStun = final and 0.8 or gap + 0.25,
				Unblockable = true,
				Meter = 0,
				Ultimate = final or nil, -- counted once, on the last hit (missions)
			})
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
	end
	s.Token += 1
	s.Move, s.MoveAt, s.Done = name, now, false
	s.Busy = now + DuelConfig.MoveTime(m)
	s.Quiet = now
	model:SetAttribute("Move", name)
	setAction(model, "attack", face)
	local token = s.Token
	if m.Ultimate then
		model:SetAttribute("Meter", 0)
		task.delay(m.Startup, ultimate, model, face, token, m)
	elseif m.Shot then
		task.delay(m.Startup, fireShot, model, face, token, m)
	elseif m.Sweep then
		local checks = math.max(2, math.floor(m.Active / 0.04))
		for i = 0, checks do
			task.delay(m.Startup + m.Active * i / checks, strike, model, face, token, m)
		end
	else
		task.delay(m.Startup, strike, model, face, token, m)
		task.delay(m.Startup + m.Active * 0.6, strike, model, face, token, m)
	end
	return true
end

function Combat.Attack(model, face)
	local s = st(model)
	local name = Moves.NextLight(s.Move, os.clock() - (s.MoveAt or 0), airborne(model))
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
	return use(model, "Ult", face)
end

function Combat.Block(model, on)
	if type(on) ~= "boolean" then
		return false
	end
	if not on then
		if model:GetAttribute("Action") == "block" then
			setAction(model, "")
		end
		return true
	end
	if Combat.Busy(model) or model:GetAttribute("Action") == "block" or not hooks.CanAct(model) then
		return false
	end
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
	local D = C.Dodge
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	s.Token += 1 -- a dodge cancels nothing in flight, but our own pending hit tests stop
	setAction(model, "dodge", nil, dir)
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
	if now < (s.NextStance or 0) then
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
function Combat.Step(dt)
	stepShots(dt or 1 / 60)
	local now = os.clock()
	for model, s in pairs(state) do
		if not model.Parent then
			state[model] = nil
		else
			local training = hooks.Training(model)
			local a = model:GetAttribute("Action")
			if (a == "attack" or a == "dodge" or a == "hurt" or a == "stance") and now >= s.Busy then
				setAction(model, "")
				if a == "attack" then
					model:SetAttribute("Move", "")
				end
			end
			if s.Combo > 0 and now - s.Quiet > 1 then
				s.Combo = 0
				model:SetAttribute("Combo", 0)
				model:SetAttribute("ComboDamage", 0)
			end
			-- TRAINING: after a quiet moment, full health and a full meter, so you can keep practising
			if training and alive(model) and now - s.Quiet > C.TrainingRefill then
				if (model:GetAttribute("Health") or 0) < C.MaxHealth then
					model:SetAttribute("Health", C.MaxHealth)
				end
				if (model:GetAttribute("Meter") or 0) < C.MeterMax then
					model:SetAttribute("Meter", C.MeterMax)
				end
			end
		end
	end
end

return Combat
