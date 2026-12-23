--[[
	SPARRING  (ServerScriptService.Duels.Sparring)   the CPU fighter (TRAINING partner, practice opponent)
	It plays through the same Combat requests as a person (same checks, same cooldowns, same meter), so
	whatever works on it works on a player. Each think it reads the distance and what you are doing, then:
	walks in or backs off, jumps, strings light attacks (and low sweeps) into a heavy or a special, never the same route twice running, (a launcher is followed by
	a jump and an air string), throws its projectile from range, uses its ultimate when the meter is full,
	and blocks or dodges your swings. It throws you when you sit in your guard up close, sometimes parries,
	may escape your throws and may burst out of a long combo (all by level, never by reading your input:
	it only sees what your fighter is already doing). Difficulty (DuelConfig.Ai) sets how fast it reacts, how often it
	guards and how far its combos go.
	Modes (TRAINING, set by the player with Net "PartnerMode"):
	  fight  plays normally        stand  a dummy that just stands there
	  block  stands and blocks everything        jump  keeps jumping (practise anti-airs and air combos)
	  swing  stands its ground and throws a slow light attack every so often (practise blocking and dodging)
	  guardafter   stands; once a hit lands it blocks the rest of your string (practise resets and throws)
	  guardrandom  stands; blocks about half of your attacks, decided per attack (practise hit-confirms)

	Sparring.Step(model, opponent, dt)   every Heartbeat while it is in the arena
	Sparring.SetMode(model, mode)   Sparring.SetLevel(model, "Easy" | "Normal" | "Hard")   Sparring.Free(model)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Combat = require(script.Parent:WaitForChild("Combat"))

local Sparring = {}
local brain = {}
local rng = Random.new()
local MODES = { fight = true, stand = true, block = true, jump = true, swing = true, guardafter = true, guardrandom = true }
Sparring.RandomGuard = 0.5

local function getBrain(model)
	local b = brain[model]
	if not b then
		b = { Mode = "fight", Level = DuelConfig.Ai.Levels[DuelConfig.Ai.Default], LevelName = DuelConfig.Ai.Default, Next = os.clock() + 0.8, BlockUntil = 0, Plan = nil, Step = 0, JumpAt = 0 }
		brain[model] = b
	end
	return b
end

function Sparring.SetMode(model, mode)
	if type(mode) == "string" and MODES[mode] then
		local b = getBrain(model)
		b.Mode, b.Plan = mode, nil
		model:SetAttribute("CpuMode", mode)
		if model:GetAttribute("Action") == "block" then
			Combat.Block(model, false)
		end
	end
end

function Sparring.SetLevel(model, level)
	local L = DuelConfig.Ai.Levels[level]
	if L then
		local b = getBrain(model)
		b.Level, b.LevelName = L, level
		model:SetAttribute("CpuLevel", level)
	end
end

-- a combo plan: a list of steps, each one request ("L" light, "H" heavy, "S1" / "S2" special, "J" jump)
-- L light, LL low poke (crouch + light), H heavy, U launcher, SW sweep, AH air slam, J jump, S1 / S2 specials. Easier levels know
-- only the first few; it never picks the same route twice in a row, and sometimes cuts in with a lone poke
local PLANS = {
	{ "L", "L", "L" },
	{ "L", "LL" },
	{ "H" },
	{ "L", "L", "U", "J", "L", "L", "AH" },
	{ "L", "L", "S1" },
	{ "LL", "SW" },
	{ "L", "U", "J", "L", "L" },
	{ "L", "L", "S2" },
	{ "U", "J", "L", "L", "AH" },
	{ "L", "L", "H" },
}

-- guard at the right height: crouch for a low attack (known = the chance it reads it right)
local function guardLevel(model, opponent, known)
	local m = opponent and opponent:GetAttribute("Action") == "attack" and Moves.Get(opponent:GetAttribute("Move") or "")
	local low = m and Moves.Level(m) == "Low"
	Combat.Crouch(model, (low and rng:NextNumber() < known) or false)
end

-- is this ability worth using now? (Abilities.lua, Cpu: the distance it reaches, a rival in the air, an answer
-- to an attack)
function Sparring.Fits(fid, slot, dist, inAir, threat)
	local c = (Moves.Get(Moves.Special(fid, slot)) or {}).Cpu
	if not c or dist < c.Near or dist > c.Far then
		return false
	end
	if threat then
		return c.Threat == true
	end
	if c.Air then
		return inAir or dist < 3
	end
	local m = Moves.Get(Moves.Special(fid, slot))
	return m.Counter == nil -- (nothing to counter: it would only stand there)
end

function Sparring.Step(model, opponent, dt)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	local b = getBrain(model)
	local L = b.Level
	local now = os.clock()
	local push = Combat.Push(model)
	local function drive(vx)
		local v = root.AssemblyLinearVelocity
		hum.WalkSpeed = math.max(math.abs(vx), 0.01)
		hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
		root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
	end
	local function jump()
		local v = root.AssemblyLinearVelocity
		if not Combat.Airborne(model) and now >= b.JumpAt then
			b.JumpAt = now + 0.35
			root.AssemblyLinearVelocity = Vector3.new(v.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
	local act = model:GetAttribute("Action")
	-- DEFENCE that works even while being pushed: escape a throw, burst out of a long combo (decided once each)
	if b.Mode == "fight" then
		local at = model:GetAttribute("ActionAt") or 0
		if act == "thrown" and b.TechFor ~= at then
			b.TechFor = at
			if rng:NextNumber() < (L.Tech or 0) then
				Combat.Throw(model, model:GetAttribute("Face") or 1)
			end
		elseif act == "hurt" and opponent and (opponent:GetAttribute("Combo") or 0) >= 4 and b.BurstFor ~= opponent:GetAttribute("ComboAt") then
			b.BurstFor = opponent:GetAttribute("ComboAt")
			if rng:NextNumber() < (L.Burst or 0) then
				Combat.Burst(model)
			end
		end
	end
	if act == "hurt" then
		b.HurtAt = now -- (seen even while knocked back: BLOCK AFTER HIT keys off it)
	end
	if (model:GetAttribute("HoldUntil") or 0) > DuelConfig.Now() then
		hum:Move(Vector3.zero, false)
		return -- held for the ultimate scene (UltCine keeps us on our mark)
	end
	if act == "thrown" and opponent then -- held by whoever caught it
		local by = opponent
		for _, f in ipairs(Combat.Foes(model)) do
			if f:GetAttribute("Slot") == model:GetAttribute("GrabBy") then
				by = f
			end
		end
		local rb = by:FindFirstChild("HumanoidRootPart")
		if rb then
			local dx, dy = Moves.HeldAt(model:GetAttribute("GrabKind"), DuelConfig.Now() - (model:GetAttribute("ActionAt") or 0))
			local floor = model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
			root.CFrame = CFrame.new(rb.Position.X + (by:GetAttribute("Face") or 1) * dx, floor + DuelConfig.RootHeight() + dy, 0)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end
	if push then
		drive(push)
		return
	end
	if act == "dodge" then
		drive((model:GetAttribute("ActionDir") or 1) * DuelConfig.Combat.Dodge.Speed)
		return
	end
	-- an attack carries the body (dash strikes, rising uppercut)
	if act == "attack" then
		local name = model:GetAttribute("Move") or ""
		local age = DuelConfig.Now() - (model:GetAttribute("ActionAt") or 0)
		local face = model:GetAttribute("Face") or 1
		local speed = Moves.Rush(name, age, (Moves.Get(name) or {}).Stop and Moves.Ahead(root, face, Combat.Foes(model)))
		if b.KickFor ~= name .. (model:GetAttribute("ActionAt") or 0) then
			b.KickFor, b.Kicked = name .. (model:GetAttribute("ActionAt") or 0), 0
		end
		local kick = Moves.Kicks(name)[b.Kicked + 1]
		if kick and age >= kick[1] then
			b.Kicked += 1
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, kick[2], 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		-- a charge: held for as long as it decided to
		if (Moves.Get(name) or {}).Hold and now >= (b.LetGo or 0) then
			Combat.Release(model)
		end
		if speed ~= 0 then
			drive(face * speed)
		elseif not Combat.Airborne(model) then
			drive(0)
		end
	end
	local fid = model:GetAttribute("FighterId")
	hum.WalkSpeed = DuelConfig.Move.WalkSpeed * DuelConfig.SpeedOf(model)
	if (model:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() then
		hum:Move(Vector3.zero, false) -- held by the player's ultimate flash
		return
	end
	local oroot = opponent and opponent:FindFirstChild("HumanoidRootPart")
	if not oroot or (opponent:GetAttribute("Health") or 0) <= 0 then
		hum:Move(Vector3.zero, false)
		if act == "block" then
			Combat.Block(model, false)
		end
		return
	end
	local dx = oroot.Position.X - root.Position.X
	local face = dx >= 0 and 1 or -1
	local dist = math.abs(dx)
	local oAct = opponent:GetAttribute("Action")
	-- KNOCKOUT: knocked off the stage, a fighting CPU heads home: drifts back, spends its extra jump as it
	-- falls, then its recovery (the same moves a player has)
	local stage = b.Mode == "fight" and Combat.StageOf(model)
	if stage and act ~= "hurt" and act ~= "ko" then
		local KC = DuelConfig.Knockout
		if not Combat.Airborne(model) then
			b.AirJumps, b.Recovered = KC.Air.Jumps, false
		else
			local lx = root.Position.X - (model:GetAttribute("OriginX") or 0)
			local foot = root.Position.Y - DuelConfig.RootHeight()
			if math.abs(lx) > stage.HalfWidth - 0.5 or foot < DuelConfig.Arena.FloorY - 0.5 then
				local home = lx > 0 and -1 or 1
				model:SetAttribute("Face", home)
				hum:Move(Vector3.new(home, 0, 0), false)
				local v = root.AssemblyLinearVelocity
				if v.Y < 0 and not Combat.Busy(model) then
					if (b.AirJumps or 0) > 0 then
						b.AirJumps -= 1
						root.AssemblyLinearVelocity = Vector3.new(home * hum.WalkSpeed, DuelConfig.JumpPower(), 0)
						hum:ChangeState(Enum.HumanoidStateType.Freefall)
					elseif not b.Recovered then
						b.Recovered = true
						if Combat.Recover(model, home) then
							root.AssemblyLinearVelocity = Vector3.new(home * KC.Recover.Drift, KC.Recover.Up, 0)
						end
					end
				end
				return
			end
		end
	end
	-- TRAINING modes
	if b.Mode == "stand" then
		hum:Move(Vector3.zero, false)
		return
	elseif b.Mode == "block" then
		hum:Move(Vector3.zero, false)
		guardLevel(model, opponent, 1)
		if act ~= "block" and not Combat.Busy(model) then
			Combat.Block(model, true)
		end
		return
	elseif b.Mode == "guardafter" or b.Mode == "guardrandom" then
		hum:Move(Vector3.zero, false)
		local oAt = opponent:GetAttribute("ActionAt") or 0
		if b.Mode == "guardafter" then
			if b.HurtAt and now - b.HurtAt < 0.9 then
				b.GuardUntil = math.max(b.GuardUntil or 0, b.HurtAt + 0.9) -- block from the moment the hitstun ends
			end
			if act == "block" and oAct == "attack" then
				b.GuardUntil = math.max(b.GuardUntil or 0, now + 0.5) -- hold it through the string
			end
		elseif oAct == "attack" and b.GuardFor ~= oAt then
			b.GuardFor = oAt -- one roll per attack
			if rng:NextNumber() < Sparring.RandomGuard then
				local m = Moves.Get(opponent:GetAttribute("Move") or "")
				b.GuardUntil = now + (m and DuelConfig.MoveTime(m) or 0.4) + 0.2
			end
		end
		local want = now < (b.GuardUntil or 0)
		if want then
			guardLevel(model, opponent, 1)
		end
		if want and act ~= "block" and not Combat.Busy(model) then
			model:SetAttribute("Face", face)
			Combat.Block(model, true)
		elseif not want and act == "block" then
			Combat.Block(model, false)
		end
		return
	elseif b.Mode == "swing" then
		hum:Move(Vector3.zero, false)
		model:SetAttribute("Face", face)
		if dist < 6 and now >= b.Next and not Combat.Busy(model) then
			b.Next = now + 1.4
			if dist > 3 then
				hum:Move(Vector3.new(face, 0, 0), false)
			end
			Combat.Attack(model, face)
		end
		return
	elseif b.Mode == "jump" then
		hum:Move(Vector3.zero, false)
		if not Combat.Busy(model) then
			jump()
		end
		return
	end
	if act ~= "block" and model:GetAttribute("Crouch") then
		Combat.Crouch(model, false)
	end
	if act == "block" then
		hum:Move(Vector3.zero, false)
		if now >= b.BlockUntil then
			Combat.Block(model, false)
		end
		return
	end
	local function ability(slot)
		if Combat.Special(model, slot, face) then
			local m = Moves.Get(Moves.Special(fid, slot))
			b.LetGo = m.Charge and now + rng:NextNumber(0.1, m.Charge.Max) or 0
			return true
		end
		return false
	end
	-- mid-plan: keep pressing as each step allows (Combat refuses until the chain window opens)
	if b.Plan then
		local step = b.Plan[b.Step]
		if not step or now > b.PlanEnd then
			b.Plan = nil
		elseif step == "J" then
			if not Combat.Busy(model) then
				jump()
				b.Step += 1
			end
		else
			local ok
			if step == "L" or step == "LL" then
				ok = Combat.Attack(model, face, step == "LL")
			elseif step == "H" or step == "AH" or step == "U" or step == "SW" then
				ok = (step ~= "AH" or Combat.Airborne(model)) and Combat.Heavy(model, face, step == "U" and "Up" or (step == "SW" and "Down" or nil))
			else
				local slot = step == "S1" and 1 or 2
				if (model:GetAttribute("Cd" .. slot) or 0) > DuelConfig.Now() or not Sparring.Fits(fid, slot, dist, Combat.Airborne(opponent), false) then
					b.Plan = nil -- on cooldown, or not a move that ends a combo: drop the rest
				else
					ok = ability(slot)
				end
			end
			if ok then
				b.Step += 1
				-- combo length depends on difficulty: an easier CPU drops its strings
				if rng:NextNumber() > L.Finish then
					b.Plan = nil
				end
			end
		end
		if b.Plan and dist > 2.2 then
			hum:Move(Vector3.new(face, 0, 0), false)
		else
			hum:Move(Vector3.zero, false)
		end
		model:SetAttribute("Face", face)
		return
	end
	if Combat.Busy(model) then
		hum:Move(Vector3.zero, false)
		return
	end
	-- defend: react to a swing (or a projectile on its way) in reach
	local threat = (oAct == "attack" and dist < 6) or (oAct == "attack" and Moves.IsUlt(opponent:GetAttribute("Move")))
	if threat and now >= b.Next - 0.2 then
		b.Next = now + L.React
		local roll = rng:NextNumber()
		if Moves.IsUlt(opponent:GetAttribute("Move")) then
			if roll < L.Guard then
				Combat.Dodge(model, -face)
				return
			end
		elseif roll < L.Evade * 0.6 and (Sparring.Fits(fid, 2, dist, false, true) and ability(2) or Sparring.Fits(fid, 1, dist, false, true) and ability(1)) then
			return -- a counter, armour or a step away, instead of the guard
		elseif roll < L.Guard then
			b.BlockUntil = now + 0.4
			guardLevel(model, opponent, L.LowGuard or 0.5)
			Combat.Block(model, true, rng:NextNumber() < (L.Parry or 0))
			return
		elseif roll < L.Guard + L.Evade then
			Combat.Dodge(model, -face)
			return
		end
	end
	if now < b.Next then
		-- footsie between decisions: drift to a good range
		if dist > 3.6 then
			hum:Move(Vector3.new(face, 0, 0), false)
		else
			hum:Move(Vector3.zero, false)
		end
		model:SetAttribute("Face", face)
		return
	end
	b.Next = now + rng:NextNumber(L.Think[1], L.Think[2])
	model:SetAttribute("Face", face)
	-- you are sitting in your guard up close: grab you
	if oAct == "block" and dist <= DuelConfig.Combat.Throw.Range + 1 and rng:NextNumber() < (L.Throw or 0) then
		if Combat.Throw(model, face) then
			hum:Move(Vector3.zero, false)
			return
		end
	end
	-- ultimate when it's ready and they are close
	if (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.MeterMax and dist < 7 and rng:NextNumber() < L.Ult then
		Combat.Ultimate(model, face)
		return
	end
	-- out of reach: projectile, dash in, jump in, or walk
	if dist > 4 then
		for slot = 1, 2 do
			if Sparring.Fits(fid, slot, dist, Combat.Airborne(opponent), false) and rng:NextNumber() < 0.35 and ability(slot) then
				return
			end
		end
		if rng:NextNumber() < 0.15 then
			jump()
		end
		hum:Move(Vector3.new(face, 0, 0), false)
		return
	end
	-- they are above us: the ability made for that
	if Combat.Airborne(opponent) and rng:NextNumber() < L.Evade + 0.2 then
		for slot = 1, 2 do
			local m = Moves.Get(Moves.Special(fid, slot))
			if m.Cpu and m.Cpu.Air and Sparring.Fits(fid, slot, dist, true, false) and ability(slot) then
				return
			end
		end
	end
	-- in reach: start a combo plan, or back off a step
	if rng:NextNumber() < 0.15 then
		hum:Move(Vector3.new(-face, 0, 0), false)
		return
	end
	local known = math.min(#PLANS, L.Plans)
	local pick = rng:NextInteger(1, known)
	if pick == b.LastPlan and known > 1 then
		pick = pick % known + 1 -- no route twice in a row
	end
	b.LastPlan = pick
	b.Plan = PLANS[pick]
	b.Step, b.PlanEnd = 1, now + 3
end

function Sparring.Free(model)
	brain[model] = nil
end

return Sparring
