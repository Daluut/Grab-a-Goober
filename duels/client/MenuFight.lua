--[[
	MENU FIGHT  (StarterPlayerScripts.Duels.MenuFight)
	The home screen's live exhibition bout. Two random fighters really fight behind the menu with the game's
	own moves (DuelConfig.Moves through Moves): J1 > J2 > J3 chains, the heavy LAUNCHER and a jump after it
	into the Air > Air2 string and the SPIKE, each fighter's two abilities (Dash / Wave / Rise) with cooldowns,
	the ULTIMATE when the meter is full, walking, jumping, guarding, dodging, knockback and recovery, with hit
	sparks, flashes, combo counts, health bars and meters.
	Every bout draws ODDS (whole percentages that add up to 100). The odds are real: they set how often each
	fighter reads and guards the other's attacks, keeps a combo going and how hard it hits, so the favourite
	usually wins but upsets happen. A K.O. (or the clock: most health left) ends it: K.O., the winner's
	victory pose and the loser's defeat, "X WINS", then a new pair with new odds.
	It only runs while the main menu is on screen (MainMenu calls Step), so it stops behind other menus.

	local f = MenuFight.new(parent)   builds the scene ("Fighter" left, "Rival" right, "Hp1"/"Hp2", "Odds")
	opts.Map = function() -> { X, Floor, Stud, Scale, Wall } puts the bout on a real map: where stud 0 and the floor are in
	the parent (pixels), pixels per stud, pixels per picture pixel, how far (studs) they may go. The fighters then have the
	size they have in a match, and their feet stay on the map's floor.
	opts.Still: they only stand there, breathing (the stage pick)
	MenuFight.OnStage(frame, dx, half) -> such a table for the stage behind the menus: dx = UI pixels from the middle of the
	screen, half = half the ground's width in UI pixels
	f:Start(a, b)                      new bout (nil = random)     f:Step(now)   every frame
	f.A, f.B, f.Odds (= { a%, b% })    the current bout
	MenuFight.Sim.new(a, b, oddsA, seed)  the bout itself, no drawing: sim:Update(dt), sim.Winner (1 | 2),
	                                      sim.F[1..2] (fighter state), sim.Used (move / action -> count)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local MenuFight = {}
MenuFight.__index = MenuFight

-- the bout happens in studs on a floor 17 studs wide; the scene shows it scaled to fit
local WIDE, TALL = 17.2, 8.4
local WALL = WIDE / 2 - 1
local G, JUMP, WALK = 70, 25, 7
local MAXHP, TIMEOUT = 100, 40
local TEAM_WIDE = 1.45 -- a 2V2 bout's floor is this much wider
local H = 8.2 / TALL -- fighter height as a share of the scene (big: the bout is the front page's centrepiece)
local CB = DuelConfig.Combat

----------------------------------------------------------------------------------------------------------
-- SIM: the bout
----------------------------------------------------------------------------------------------------------
local Sim = {}
Sim.__index = Sim
MenuFight.Sim = Sim

-- opts (optional): Partners = { c, d } (2V2: c fights beside a, d beside b), Hp, Timeout (a short bout), Dummy (the
-- other side only stands there and never falls), Inset (studs the walls come in), Room (how close two foes may stand)
function Sim.new(a, b, oddsA, seed, opts)
	opts = opts or {}
	local self = setmetatable({}, Sim)
	self.Rng = Random.new(seed or math.floor(os.clock() * 1000))
	self.T = 0
	self.F = {}
	self.Shots = {}
	self.Events = {}
	self.Used = {}
	self.MaxHp, self.Timeout, self.Dummy = opts.Hp or MAXHP, opts.Timeout or TIMEOUT, opts.Dummy or false
	local c = opts.Partners
	self.Span = c and WIDE * TEAM_WIDE or WIDE
	self.Wall = (c and WALL * TEAM_WIDE or WALL) - (opts.Inset or 0)
	self.Room = opts.Room or 1.4
	for i, n in ipairs(c and { a, b, c[1], c[2] } or { a, b }) do
		local left = i % 2 == 1
		self.F[i] = {
			Side = i, Team = left and 1 or 2, N = n, X = c and (i - 2.5) * 5.6 or (left and -1 or 1) * math.min(opts.Start or 5, self.Wall), Y = 0, Vx = 0, Vy = 0, Hp = self.MaxHp, Meter = 0,
			Face = left and 1 or -1, Act = "idle", At = 0, Move = nil, Hits = 0, Stun = 0, Cd = { 0, 0 },
			-- the odds tilt a bout, they do not decide it: skill is squeezed toward even, and each fighter
			-- brings a hidden form on the day
			Skill = 0.5 + ((left and oddsA or (1 - oddsA)) - 0.5) * 0.6, Form = self.Rng:NextNumber(0.85, 1.2), Rage = false, Combo = 0, Juggle = 0, Think = 0.6 + i * 0.1, Read = -1,
			FlashAt = -1, Guarded = false, LastHit = -1,
		}
	end
	return self
end

-- 2V2: each pair has its own half of the floor while both of it stand, so all four are seen; then it is open
function Sim:lane(f)
	if #self.F == 2 then
		return -self.Wall, self.Wall
	end
	local mate = self.F[f.Side % 2 == 1 and f.Side + 1 or f.Side - 1]
	if self.Winner or f.Act == "ko" or mate.Act == "ko" then
		return -self.Wall, self.Wall
	end
	return f.Side <= 2 and -self.Wall or 1.2, f.Side <= 2 and -1.2 or self.Wall
end

-- who f is fighting: the nearest of the other side still standing (kept while a blow of theirs is under way)
function Sim:foe(f)
	if #self.F == 2 then
		return self.F[3 - f.Side]
	end
	local o = f.Foe
	if o and o.Act ~= "ko" and (f.Act == "attack" or o.Act == "hurt" and self.T - f.LastHit < 0.6) then
		return o
	end
	local mate = self.F[f.Side % 2 == 1 and f.Side + 1 or f.Side - 1]
	if mate.Act ~= "ko" then
		f.Foe = mate
		return mate
	end
	local best
	for _, e in ipairs(self.F) do
		if e.Team ~= f.Team and (not best or (e.Act ~= "ko" and best.Act == "ko") or ((e.Act == "ko") == (best.Act == "ko") and math.abs(e.X - f.X) < math.abs(best.X - f.X))) then
			best = e
		end
	end
	f.Foe = best
	return best
end

-- is anyone of this side still standing?
function Sim:standing(team)
	for _, f in ipairs(self.F) do
		if f.Team == team and f.Act ~= "ko" then
			return true
		end
	end
	return false
end

function Sim:use(tag)
	self.Used[tag] = (self.Used[tag] or 0) + 1
end

function Sim:event(e)
	e.T = self.T
	table.insert(self.Events, e)
end

local function grounded(f)
	return f.Y <= 0.01 and f.Vy <= 0
end

function Sim:act(f, act, move)
	f.Act, f.At, f.Move, f.Hits = act, self.T, move, 0
	self:use(move and (Moves.IsUlt(move) and "Ult" or Moves.SlotOf(move) and "Ability" .. Moves.SlotOf(move)) or move or act)
end

function Sim:attack(f, move)
	local m = Moves.Get(move)
	if not m then
		return false
	end
	if m.Ability then
		local slot = m.Slot
		if f.Cd[slot] > self.T then
			return false
		end
		f.Cd[slot] = self.T + m.Cooldown
	end
	if m.Ultimate then
		if f.Meter < CB.MeterMax then
			return false
		end
		f.Meter = 0
		self:event({ Kind = "ult", Side = f.Side })
	end
	self:act(f, "attack", move)
	f.Kicked, f.Final, f.Chain = 0, nil, nil
	return true
end

local function chance(self, p)
	return self.Rng:NextNumber() < p
end

-- a blow lands (or is guarded / dodged)
function Sim:land(att, def, m, dmg, final)
	if def.Act == "ko" or def.Act == "dodge" then
		return
	end
	if def.Act == "hurt" and not grounded(def) and def.Juggle >= CB.AirJuggle and not m.Ultimate then
		return -- the anti-infinite rule: too many air hits and they drop out of it
	end
	local dir = att.X <= def.X and 1 or -1
	if def.Act == "block" and dir == -def.Face then
		def.Hp = math.max(1, def.Hp - dmg * 0.12)
		def.Vx = dir * 6
		def.FlashAt, def.Guarded = self.T, true
		att.Meter = math.min(CB.MeterMax, att.Meter + 2)
		self:use("guarded")
		self:event({ Kind = "block", Side = def.Side, X = (att.X + def.X) / 2, Y = def.Y + 3.4 })
		return
	end
	-- odds: the favourite hits a little harder; form on the day, FIRED UP and counters swing it; combos scale down
	local k = DuelConfig.StatMul(att.N, "Power") / DuelConfig.StatMul(def.N, "Defence") * (0.8 + 0.4 * att.Skill) * att.Form * math.max(CB.MinScale or 0.4, (CB.ComboScale or 0.9) ^ att.Combo)
	if att.Rage then
		k *= 1.3
	end
	-- caught in the start of their own move: a COUNTER
	local counter = def.Act == "attack" and def.Move and self.T - def.At < (Moves.Get(def.Move).Startup or 0)
	if counter then
		k *= 1.45
		self:event({ Kind = "counter", Side = att.Side, X = def.X, Y = def.Y + 4.6 })
	end
	def.Hp = math.max(self.Dummy and def.Team == 2 and self.MaxHp or 0, def.Hp - dmg * k * 0.95)
	att.Combo += 1
	att.LastHit = self.T
	att.Meter = math.min(CB.MeterMax, att.Meter + (m.Meter or 4) * 2.2)
	def.Meter = math.min(CB.MeterMax, def.Meter + 4.5)
	-- on the ropes: a chance to get FIRED UP (more likely for the underdog): a full meter and heavier blows
	if not def.Rage and not def.RageTried and def.Hp > 0 and def.Hp < self.MaxHp * 0.32 then
		def.RageTried = true
		if chance(self, 0.3 + 0.45 * (1 - def.Skill)) then
			def.Rage, def.Meter = true, CB.MeterMax
			self:event({ Kind = "rage", Side = def.Side })
		end
	end
	def.FlashAt, def.Guarded = self.T, false
	local knock, up = m.Knock or 3, m.KnockUp or 0
	if final then
		knock, up = m.FinalKnock or knock, m.FinalKnockUp or up
	end
	local airborne = not grounded(def)
	def.Vx = dir * knock * 0.9
	if m.Pull then -- (hooked: dragged in)
		def.Vx = -dir * math.max(math.abs(def.X - att.X) - m.Pull, 0) * 4
	end
	if up ~= 0 or airborne then
		def.Vy = up ~= 0 and up or math.max(def.Vy, 6)
		def.Juggle += airborne and 1 or 0
	end
	def.Act, def.At, def.Stun, def.Move = "hurt", self.T, self.T + (m.HitStun or 0.4), nil
	def.Combo = 0
	self:event({ Kind = "hit", Side = def.Side, X = (att.X + def.X) / 2, Y = def.Y + 3.4, Combo = att.Combo, Heavy = (m.Heavy or m.Special or final) and true or false })
	if def.Hp <= 0 and not self.Winner then -- (only the first K.O. counts: a late hit never restarts the ending)
		def.Act, def.At = "ko", self.T
		def.Vx, def.Vy = dir * 16, math.max(def.Vy, 18)
		if not self:standing(def.Team) then
			self.Winner = att.Team
			self.EndAt = self.T
		end
		self:event({ Kind = "ko", Side = def.Side })
	end
end

function Sim:inReach(att, def, m)
	local dx = (def.X - att.X) * att.Face
	return dx > -0.5 and dx <= (m.Reach or 3) + 0.9 and math.abs(def.Y - att.Y) <= (m.Height or 4)
end

-- the attacker's move runs: lunges, jumps, the hit tests, shots
function Sim:runMove(f, o)
	local m = Moves.Get(f.Move)
	local age = self.T - f.At
	local speed = Moves.Drive(f.Move, age)
	local kick = Moves.Kicks(f.Move)[(f.Kicked or 0) + 1]
	if speed ~= 0 then
		f.Vx = speed * f.Face
	elseif grounded(f) then
		f.Vx *= 0.8
	end
	if kick and age >= kick[1] then
		f.Kicked = (f.Kicked or 0) + 1
		f.Vy = math.max(kick[2], -26)
	end
	if age >= m.Startup and age <= m.Startup + m.Active then
		if m.Steps then
			-- (handled below: abilities and ultimates run their steps on their own clock)
		elseif m.Shot then
			if f.Hits == 0 then
				f.Hits = 1
				table.insert(self.Shots, { X = f.X + f.Face * 1.2, Y = f.Y + 3.4, Vx = f.Face * m.Shot.Speed, From = f.X, Owner = f.Side, Move = f.Move })
			end
		elseif f.Hits == 0 and self:inReach(f, o, m) then
			f.Hits = 1
			self:land(f, o, m, m.Damage)
		end
	end
	-- the ULTIMATE's steps (DuelConfig.Ultimates), the same shapes as in a real fight
	if m.Steps then
		while f.Hits < #m.Steps and age >= m.Steps[f.Hits + 1].At do
			f.Hits += 1
			local step = m.Steps[f.Hits]
			if step.Hit then
				if step.Hit.Marked and o.Act == "hurt" and math.abs(o.X - f.X) <= step.Hit.Reach or not step.Hit.Marked and self:inReach(f, o, step.Hit) then
					self:land(f, o, step.Hit, step.Hit.Damage, step.Hit.Final)
				end
			elseif step.Land or (step.Zone and step.Zone.Hit) then -- (a landing or a trap: near enough, it hits)
				local info = step.Land and step.Land.Hit or step.Zone.Hit
				if math.abs(o.X - f.X) <= (m.Reach or 3) + 0.9 then
					self:land(f, o, info, info.Damage)
				end
			elseif step.Blink then
				local side = o.X >= f.X and 1 or -1
				f.X = step.Blink.To == "Back" and f.X - f.Face * step.Blink.Dist or step.Blink.To == "Above" and o.X or o.X + side * step.Blink.Dist
				if step.Blink.To == "Behind" then
					f.Face = -side
				elseif step.Blink.To == "Above" then
					f.Y += step.Blink.Rise
				end
			elseif step.Shot then
				local y = step.Shot.Ground and f.Y + 0.6 or f.Y + 3.4
				table.insert(self.Shots, { X = f.X + f.Face * 1.2, Y = y, Vx = f.Face * step.Shot.Speed, From = f.X, Owner = f.Side, Move = f.Move, Info = step.Shot })
			elseif step.Roots then
				local dx = (o.X - f.X) * f.Face
				if dx >= -0.5 and dx <= step.Roots.Range and grounded(o) then
					self:land(f, o, step.Roots, step.Roots.Damage, true)
				end
			end
		end
	end
	if age > m.Startup + m.Active + m.Recovery then
		f.Act, f.At, f.Move = grounded(f) and "idle" or "fall", self.T, nil
	end
end

-- what a fighter decides to do next
function Sim:think(f, o)
	local s = f.Skill
	local dx = o.X - f.X
	local dist = math.abs(dx)
	local toward = dx >= 0 and 1 or -1
	local free = f.Act == "idle" or f.Act == "walk" or f.Act == "fall" or f.Act == "land"
	-- see it coming: guard or dodge the other's attack (the favourite reads more of them)
	if free and grounded(f) and o.Act == "attack" and f.Read ~= o.At then
		local m = Moves.Get(o.Move)
		local age = self.T - o.At
		if m and age < m.Startup and (dist < (m.Reach or 3) + 2.5 or m.Shot or m.Drive ~= nil or m.Ultimate) then
			f.Read = o.At
			if chance(self, 0.15 + 0.6 * s) then
				f.Face = toward
				self:act(f, "block")
				f.BlockUntil = self.T + m.Startup + m.Active + 0.12
				return
			elseif chance(self, 0.25 + 0.35 * s) then
				self:act(f, "dodge")
				f.Vx = -toward * 15
				return
			end
		end
	end
	-- keep a combo going (the favourite drops fewer)
	if f.Act == "attack" and f.Move and f.Hits > 0 and self.T - f.LastHit < 0.3 and o.Act == "hurt" then
		local m = Moves.Get(f.Move)
		if self.T - f.At >= m.Startup + m.Active and f.Chain ~= f.At then
			f.Chain = f.At
			if chance(self, 0.45 + 0.5 * s) then
				local nxt
				if f.Move == "J1" then
					nxt = chance(self, 0.8) and "J2" or "Low"
				elseif f.Move == "J2" then
					nxt = chance(self, 0.5) and "J3" or (chance(self, 0.5) and "Launch" or Moves.Special(f.N, 1))
				elseif f.Move == "Air" then
					nxt = "Air2"
				elseif f.Move == "Air2" then
					nxt = "Spike"
				elseif f.Move == "Launch" then
					-- jump after them for an air combo
					f.Act, f.At, f.Move = "jump", self.T, nil
					f.Vy, f.Vx, f.Face = JUMP * 1.05, toward * 6, toward
					self:use("jump")
					return
				end
				if nxt then
					f.Face = toward
					self:attack(f, nxt)
				end
			end
		end
		return
	end
	if not free or self.T < f.Think then
		return
	end
	f.Think = self.T + self.Rng:NextNumber(0.12, 0.4) * (1.35 - 0.6 * s) * (f.Rage and 0.6 or 1)
	f.Face = toward
	-- in the air: hit them if they are close
	if not grounded(f) then
		if dist < 3.6 and math.abs(o.Y - f.Y) < 3.5 then
			self:attack(f, chance(self, 0.8) and "Air" or "Spike")
		end
		return
	end
	if f.Meter >= CB.MeterMax and dist < 8 and chance(self, 0.75) then
		self:attack(f, Moves.Ult(f.N))
		return
	end
	local s1, s2 = Moves.Special(f.N, 1), Moves.Special(f.N, 2)
	if dist > 4.2 then
		local r = self.Rng:NextNumber()
		for _, sp in ipairs({ s1, s2 }) do
			local use = Moves.Get(sp).Cpu
			if use and not Moves.Get(sp).Counter and not use.Air and dist >= use.Near and dist <= use.Far and r < 0.35 and self:attack(f, sp) then
				return
			end
		end
		if r < 0.12 and o.Act ~= "attack" then
			self:act(f, "jump")
			f.Vy, f.Vx = JUMP, toward * WALK
			return
		end
		if f.Act ~= "walk" then
			self:act(f, "walk")
		end
		f.Vx = toward * WALK
		return
	end
	-- close: pick an opening
	local r = self.Rng:NextNumber()
	if o.Act == "hurt" or r < 0.5 then
		self:attack(f, "J1")
	elseif r < 0.62 then
		self:attack(f, "Launch")
	elseif r < 0.74 then
		if not self:attack(f, s1) then
			self:attack(f, "J1")
		end
	elseif r < 0.82 then
		if not self:attack(f, s2) then
			self:attack(f, "J1")
		end
	elseif r < 0.9 then
		self:act(f, "jump")
		f.Vy, f.Vx = JUMP, toward * 4
	else
		-- step back to reset
		self:act(f, "walk")
		f.Vx = -toward * WALK
		f.Think = self.T + 0.3
	end
end

function Sim:Update(dt)
	self.T += dt
	local T = self.T
	for _, f in ipairs(self.F) do
		local o = self:foe(f)
		if not self.Winner and f.Act ~= "ko" and not (self.Dummy and f.Team == 2) then
			self:think(f, o)
		end
		-- the action in progress
		if f.Act == "attack" then
			self:runMove(f, o)
		elseif f.Act == "block" then
			f.Vx *= 0.8
			if T > (f.BlockUntil or 0) then
				f.Act, f.At = "idle", T
			end
		elseif f.Act == "dodge" then
			if T - f.At > 0.3 then
				f.Act, f.At, f.Vx = "idle", T, 0
			end
		elseif f.Act == "hurt" then
			if T >= f.Stun and grounded(f) then
				f.Act, f.At, f.Juggle = "idle", T, 0
				o.Combo = 0
			end
		elseif f.Act == "walk" then
			if T > f.Think + 0.2 then
				f.Act, f.At, f.Vx = "idle", T, 0
			end
		elseif f.Act == "jump" and f.Vy < 0 then
			f.Act, f.At = "fall", T
		end
		-- motion
		if not grounded(f) or f.Vy > 0 then
			f.Vy -= G * dt
			f.Y += f.Vy * dt
			if f.Y <= 0 then
				f.Y, f.Vy = 0, 0
				local m = f.Act == "attack" and Moves.Get(f.Move)
				if f.Act == "fall" or f.Act == "jump" or (m and m.Air) then
					f.Act, f.At, f.Move = "land", T, nil
					self:use("land")
				end
			end
		elseif f.Act ~= "walk" and f.Act ~= "attack" and f.Act ~= "dodge" then
			f.Vx *= math.max(0, 1 - 10 * dt)
		end
		if f.Act == "land" and T - f.At > 0.12 then
			f.Act, f.At = "idle", T
		end
		if self.Dummy and f.Team == 2 and f.Act == "idle" and math.abs(f.X) > 3 then
			f.X -= math.sign(f.X) * WALK * dt -- (the dummy comes back to the middle)
		end
		local lo, hi = self:lane(f)
		if f.X < lo or f.X > hi then -- (walking back out of a pair's half: no jump)
			f.X += math.clamp(math.clamp(f.X, lo, hi) - f.X, -20 * dt, 20 * dt)
			f.Vx = 0
		else
			f.X = math.clamp(f.X + f.Vx * dt, lo, hi)
		end
	end
	-- they never stand inside each other
	for i = 1, #self.F - 1 do
		for j = i + 1, #self.F do
			local a, b = self.F[i], self.F[j]
			local gap = b.X - a.X
			local room = a.Team == b.Team and 2.6 or self.Room -- (partners keep a little further apart, so both are seen)
			if math.abs(gap) < room and math.abs(a.Y - b.Y) < 3 and (#self.F == 2 or a.Act ~= "ko" and b.Act ~= "ko") then
				local push = (room - math.abs(gap)) / 2 * (gap >= 0 and 1 or -1) * (a.Team == b.Team and math.min(1, 8 * dt) or 1)
				a.X = math.clamp(a.X - push, -self.Wall, self.Wall)
				b.X = math.clamp(b.X + push, -self.Wall, self.Wall)
			end
		end
	end
	-- shots fly
	for i = #self.Shots, 1, -1 do
		local s = self.Shots[i]
		s.X += s.Vx * dt
		local tgt = self:foe(self.F[s.Owner])
		local m = s.Info or Moves.Get(s.Move) -- (an ultimate's shot carries its own blow)
		if not self.Winner and math.abs(tgt.X - s.X) < m.Shot.Radius + 0.6 and math.abs(tgt.Y + 3.4 - s.Y) < 3 then
			local b = m.Shot.Burst and m.Shot.Burst.Hit or m -- (a lantern hurts by its burst)
			self:land(self.F[s.Owner], tgt, b, b.Damage, b.Final)
			if m.Then and tgt.Act == "hurt" then
				self:land(self.F[s.Owner], tgt, m.Then, m.Then.Damage, m.Then.Final)
			end
			table.remove(self.Shots, i)
		elseif math.abs(s.X - s.From) > m.Shot.Range or math.abs(s.X) > self.Wall + 2 then
			table.remove(self.Shots, i)
		end
	end
	-- the clock: the most health left wins
	if not self.Winner and T > self.Timeout then
		local hp = { 0, 0 }
		for _, f in ipairs(self.F) do
			hp[f.Team] += f.Hp
		end
		self.Winner = hp[1] >= hp[2] and 1 or 2
		self.EndAt = T
		for _, f in ipairs(self.F) do
			if f.Team ~= self.Winner and f.Act ~= "ko" and not self.Dummy then
				f.Act, f.At, f.Move = "ko", T, nil
				self:event({ Kind = "ko", Side = f.Side, Time = true })
			end
		end
	end
	if self.Winner then
		for _, w in ipairs(self.F) do
			if w.Team == self.Winner and w.Act ~= "ko" and w.Act ~= "victory" and T - self.EndAt > 0.9 and grounded(w) then
				w.Act, w.At, w.Vx, w.Move = "victory", T, 0, nil
			end
		end
	end
end

----------------------------------------------------------------------------------------------------------
-- SCENE: drawing the bout
----------------------------------------------------------------------------------------------------------
local rng = Random.new()

local function frameOf(ch, anim, t)
	local def = ch.Anims[anim] or ch.Anims.idle
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	i = def.Loop and (i % n + 1) or math.min(i + 1, n)
	return def.Frames[i]
end


function MenuFight.OnStage(show, dx, half)
	local v = CameraRig.Last or CameraRig.View()
	local gui = show:FindFirstAncestorOfClass("ScreenGui")
	local view = workspace.CurrentCamera.ViewportSize
	local from = show.AbsolutePosition - (gui and gui.AbsolutePosition or Vector2.zero)
	local u = math.max(show.AbsoluteSize.X / 640, 0.01)
	local stud = 1 / v.Step
	return {
		-- (it drifts with the stage; never further, while the camera still comes back from a match)
		X = view.X / 2 + dx * u - math.clamp(v.CenterX - (v.OriginX or 0), -2.6, 2.6) * stud - from.X,
		Floor = view.Y / 2 + (v.CenterY - DuelConfig.Arena.FloorY) * stud - from.Y,
		Stud = stud, Scale = v.Scale / 2,
		Wall = math.max(3, half * u / stud - 4.5),
	}
end

-- opts: Plain, Bars; Calls (with Plain: K.O. is still called); Rate (how fast it plays), Hold (seconds between the K.O.
-- and the next bout); Pick() -> a, b, opts for Sim.new (who fights next); Four (made for 2V2 as well); Lift (0..1: jumps drawn this much of their height, for a low window); Z (added to ZIndex)
function MenuFight.new(parent, opts)
	local self = setmetatable({}, MenuFight)
	self.Lift = opts and opts.Lift or 1
	self.Rate, self.Hold, self.Pick, self.Calls = opts and opts.Rate or 1, opts and opts.Hold or 4, opts and opts.Pick, opts and opts.Calls or false
	self.Plain = opts and opts.Plain or false -- just the fight: no health bars, odds, combo counts or call-outs
	self.Map = opts and opts.Map
	self.Still = opts and opts.Still or false
	self.Bars = opts and opts.Bars or false -- (with Plain) health bars after all, each on a dark plate
	local C = Kit.C
	self.Frame = Kit.make("Frame", { Name = "Bout", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	self.Labels = {}
	for i, name in ipairs(opts and opts.Four and { "Fighter", "Rival", "Fighter2", "Rival2" } or { "Fighter", "Rival" }) do
		local left = i % 2 == 1
		local sh = Kit.make("Frame", { Name = name .. "Shadow", BackgroundColor3 = DuelConfig.Ui.Ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.13, 0.022), ZIndex = 2 }, self.Frame)
		local img = Kit.make("ImageLabel", {
			Name = name,
			BackgroundTransparency = 1,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromScale(1, H),
			ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH),
			ZIndex = i > 2 and 3 or 3 + i, -- (the partners stand behind)
		}, self.Frame)
		-- health bar over the scene (filling toward the centre), the meter under it
		local ax = Vector2.new(left and 0 or 1, 0)
		local px = left and 0 or 1
		local bar = Kit.make("Frame", { Name = "Hp" .. i, BackgroundColor3 = C.Ink, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(left and 0.04 or 0.96, -0.1), Size = UDim2.fromScale(0.38, 0.035), ZIndex = 6 }, self.Frame)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, bar)
		local drain = Kit.make("Frame", { Name = "Drain", BackgroundColor3 = Color3.fromRGB(255, 240, 200), BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 0), Size = UDim2.fromScale(1, 1), ZIndex = 6 }, bar)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 0), Size = UDim2.fromScale(1, 1), ZIndex = 7 }, bar)
		local meter = Kit.make("Frame", { Name = "Meter", BackgroundColor3 = C.Cyan, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 1.35), Size = UDim2.fromScale(0, 0.35), Visible = false, ZIndex = 7 }, bar) -- hidden: the menu bout shows health only
		local combo = Kit.text(self.Frame, { Name = "Combo" .. i, Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 9, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.2, 0.06), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		bar.Visible = i <= 2 and (not self.Plain or self.Bars)
		if self.Bars then -- a dark plate behind the bar, a little bigger than it
			local plate = Kit.make("Frame", { Name = "HpPlate" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(left and 0.025 or 0.975, -0.125), Size = UDim2.fromScale(0.41, 0.085), ZIndex = 5 }, self.Frame)
			Kit.make("UIStroke", { Color = C.Plum, Thickness = 2 }, plate)
		end
		self.Labels[i] = { Img = img, Shadow = sh, Bar = bar, Fill = fill, Drain = drain, Meter = meter, Combo = combo, Shown = 1, ComboAt = -9 }
	end
	self.Odds = { 50, 50 }
	self.OddsText = Kit.text(self.Frame, { Name = "Odds", Text = "", TextColor3 = C.Paper, ZIndex = 7, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.05), Size = UDim2.fromScale(0.42, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	self.OddsText.Visible = not self.Plain
	self.Sparks = {}
	for i = 1, 4 do
		local sp = Kit.make("Frame", { Name = "Spark" .. i, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Visible = false, ZIndex = 8 }, self.Frame)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, sp)
		self.Sparks[i] = { F = sp, At = -9 }
	end
	self.ShotImgs = {}
	self.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1.2), Position = UDim2.fromScale(0, -0.2), ZIndex = 9 }, self.Frame)
	self.Call = Kit.text(self.Frame, { Name = "Call", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 10, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.8, 0.1), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	self.Z = opts and opts.Z or 0 -- (over a picture: everything this much higher)
	if self.Z > 0 then
		for _, d in ipairs(self.Frame:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex += self.Z
			end
		end
	end
	self:Start()
	return self
end

function MenuFight:Start(a, b)
	local how
	if not a and self.Pick then
		a, b, how = self.Pick()
	end
	local n = #DuelConfig.Roster
	a = a or rng:NextInteger(1, n)
	if not b then
		b = rng:NextInteger(1, n - 1)
		if b >= a then
			b += 1
		end
	end
	self.A, self.B = a, b
	local pa = rng:NextInteger(15, 85)
	self.Odds = { pa, 100 - pa }
	if self.Map then -- (they start near the ends of the ground they have)
		local m = self.Map()
		how = how or {}
		how.Start, how.Room = m.Wall * 0.75, how.Room or 2.2
	end
	self.Sim = Sim.new(a, b, pa / 100, rng:NextInteger(1, 2 ^ 30), how)
	self.Sim.Wall = self.Map and self.Map().Wall or self.Sim.Wall
	self.Wide = self.Sim.Span
	self.Seen, self.Last = 0, nil
	self.FlashAt, self.CallAt, self.Named = -9, -9, false
	-- the bout clock starts again at 0: old sparks must not come back (a negative age grew them to fill the screen)
	for _, sp in ipairs(self.Sparks) do
		sp.At = -9
		sp.F.Visible = false
	end
	for i, L in ipairs(self.Labels) do
		local here = self.Sim.F[i]
		L.Img.Visible, L.Shadow.Visible = here ~= nil, here ~= nil
		if not here then
			continue
		end
		local n2 = here.N
		local ch = Sheet.Fighters[n2]
		-- (2V2: the shadow says whose side they are on)
		L.Shadow.BackgroundColor3 = #self.Sim.F > 2 and DuelConfig.PlayerColors[Kit.SafeColors and "Safe" or "Standard"][here.Team] or DuelConfig.Ui.Ink
		L.Shadow.Size = UDim2.fromScale(0.13 * WIDE / self.Wide, #self.Sim.F > 2 and 0.032 or 0.022)
		L.Ch, L.Shown, L.ComboAt = ch, 1, -9
		L.Set = SpriteSet.For(n2) -- the sharp in-game frames once they are uploaded
		L.Img.Image = L.Set.V == 2 and L.Set.Sheets[1] or "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
		L.Img.ImageTransparency = 0
	end
	self.OddsText.Text = pa .. "%  ODDS  " .. (100 - pa) .. "%"
	self.Call.Visible = false
	if self.OnStart then
		self.OnStart(a, b, self.Odds)
	end
end

function MenuFight:spark(x, y, size, color)
	local best = self.Sparks[1]
	for _, s in ipairs(self.Sparks) do
		if s.At < best.At then
			best = s
		end
	end
	best.At, best.X, best.Y, best.S, best.C = self.Sim.T, x, y, size, color
end

-- whatever happened in the bout since the last frame: sparks, flashes, combo counts, call-outs
function MenuFight:react()
	local sim = self.Sim
	for i = self.Seen + 1, #sim.Events do
		local e = sim.Events[i]
		if e.Kind == "hit" then
			self:spark(e.X, e.Y, e.Heavy and 0.12 or 0.08, Color3.fromRGB(255, 236, 150))
			if e.Combo >= 2 then
				local L = self.Labels[e.Side <= 2 and 3 - e.Side or e.Side == 3 and 2 or 1]
				L.Combo.Text = e.Combo .. " HITS"
				L.ComboAt = sim.T
			end
		elseif e.Kind == "block" then
			self:spark(e.X, e.Y, 0.07, Color3.fromRGB(150, 210, 255))
		elseif e.Kind == "ult" then
			local rr = DuelConfig.Roster[sim.F[e.Side].N]
			self.Call.Text = rr.Kit and rr.Kit.Ult or "ULTIMATE"
			self.Call.TextColor3 = rr.Kit and rr.Kit.UltColor or Kit.C.Gold
			self.CallAt, self.FlashAt = sim.T, sim.T
		elseif e.Kind == "counter" then
			self:spark(e.X, e.Y, 0.1, Color3.fromRGB(255, 120, 90))
			local L = self.Labels[e.Side]
			L.Combo.Text = "COUNTER!"
			L.ComboAt = sim.T
		elseif e.Kind == "rage" then
			local rr = DuelConfig.Roster[sim.F[e.Side].N]
			self.Call.Text = rr.Name .. " FIRED UP!"
			self.Call.TextColor3 = Kit.C.Red
			self.CallAt, self.FlashAt = sim.T, sim.T
		elseif e.Kind == "ko" then
			self.Call.Text = e.Time and "TIME" or "K.O."
			self.Call.TextColor3 = Kit.C.Red
			self.CallAt, self.FlashAt = sim.T, sim.T
		end
	end
	self.Seen = #sim.Events
end

function MenuFight:Step(now)
	local dt = math.clamp((now - (self.Last or now)) * self.Rate, 0, 1 / 20 * self.Rate) -- back from another menu: it carries on, no jump
	self.Last = now
	local sim = self.Sim
	local WIDE = self.Wide
	local function sx(x)
		return (x + WIDE / 2) / WIDE
	end
	local M = self.Map and self.Map()
	if M then
		sim.Wall = M.Wall
	end
	local lift = self.Lift
	local function sy(y, body) -- (chest height and below as it is; what is above it comes down with the lift)
		return 1 - (body and y * lift or y > 3.4 and 3.4 + (y - 3.4) * lift or y) / TALL
	end
	local function at(x, y, body)
		return M and UDim2.fromOffset(M.X + x * M.Stud, M.Floor - y * M.Stud) or UDim2.fromScale(sx(x), sy(y, body))
	end
	if self.Still then
		sim.T += dt
	else
		sim:Update(dt)
	end
	self:react()
	local T = sim.T
	-- after the K.O.: the winner is named, then a new pair
	if sim.Winner and T - sim.EndAt > 1.6 and not self.Named and not self.Calls then
		self.Named = true
		local rr = DuelConfig.Roster[sim.F[sim.Winner].N]
		self.Call.Text = rr.Name .. " WINS"
		self.Call.TextColor3 = rr.Accent
	end
	local fade = sim.Winner and math.clamp((T - sim.EndAt - (self.Hold - 0.4)) / 0.4, 0, 1) or 0
	if fade >= 1 then
		self:Start()
		return
	end
	self.Call.Visible = self.Calls and sim.Winner ~= nil and T - sim.EndAt < 1.4 or not self.Plain and (T - self.CallAt < 1.2 or self.Named)
	-- the flash only inside a framed bout: behind the main menu its box edge would show as a white slab
	self.Flash.Visible = not self.Plain
	self.Flash.BackgroundTransparency = 1 - 0.6 * math.max(0, 1 - (T - self.FlashAt) / 0.25)
	-- the biggest whole-number scale that keeps a fighter within its share of the scene's height
	local pxScale = math.max(1, math.floor(self.Frame.AbsoluteSize.Y * H / Sheet.FrameH + 1e-6))
	pxScale = M and M.Scale * 2 or pxScale
	self.PxScale = pxScale
	for side, f in ipairs(sim.F) do
		local L = self.Labels[side]
		local ch = L.Ch
		local age = T - f.At
		local fr
		if f.Act == "attack" and f.Move then
			fr = Moves.Frame(ch.Anims, f.Move, age)
		else
			local anim = f.Act
			if anim == "walk" and f.Vx * f.Face < 0 then
				anim = "walkback"
			elseif anim == "hurt" and f.Y > 0.3 then
				anim = "knockback"
			elseif anim == "ko" then
				if f.Y > 0.3 or age < 0.5 then
					anim = "knockback"
				else
					anim, age = "defeat", age - 0.5
				end
			elseif anim == "fall" and f.Vy > 0 then
				anim = "jump"
			end
			fr = frameOf(ch, anim, age)
			L.Anim = anim
		end
		local set = L.Set
		if set and set.V == 2 then
			local img, off, size
			if f.Act == "attack" and f.Move then
				local def, k = SpriteSet.MoveFrame(set, f.Move, age)
				img, off, size = SpriteSet.Rect(set, def, k, f.Face < 0)
				size = Vector2.new(size.X, SpriteSet.Rows(set))
			else
				if f.Act == "ko" then -- (in the air, then down on the floor)
					L.Anim, age = "downed", (f.Y > 0.3 or T - f.At < 0.5) and 0 or T - f.At - 0.5
				end
				img, off, size = SpriteSet.Pose(set, L.Anim or "idle", age, f.Face < 0)
			end
			if L.Img.Image ~= img then
				L.Img.Image = img
			end
			L.Img.ImageRectOffset, L.Img.ImageRectSize = off, size
			local raw = self.Frame.AbsoluteSize.Y * H / math.abs(size.Y)
			local sc = raw >= 1 and math.floor(raw + 1e-6) or (raw >= 0.5 and 0.5 or 0.25)
			local pos = at(f.X, f.Y, true)
			if M then
				sc, pos = M.Scale, pos + UDim2.fromOffset(0, 2 * M.Scale) -- (two rows of the picture are under the feet)
			end
			Kit.pixelPlace(L.Img, math.abs(size.X), size.Y, { Scale = sc, Pos = pos, Anchor = Vector2.new(0.5, 1) })
		else
			local i = ch.Start + fr - 1 + (f.Face < 0 and ch.Count or 0)
			-- the old frame size every time: a sharp (v2) fighter in the last bout left its bigger rect here,
			-- which showed several old frames at once
			L.Img.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
			L.Img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
			-- whole-number scale, whole-pixel position: every art pixel the same width
			Kit.pixelPlace(L.Img, Sheet.FrameW, Sheet.FrameH, { Scale = pxScale, Pos = at(f.X, f.Y, true), Anchor = Vector2.new(0.5, 1) })
		end
		L.Img.ImageTransparency = fade
		L.Shadow.Position = M and at(f.X, 0) or UDim2.fromScale(sx(f.X), 0.995)
		if M then
			L.Shadow.Size = UDim2.fromOffset(2.4 * M.Stud, 0.2 * M.Stud)
		end
		L.Shadow.BackgroundTransparency = 0.45 + 0.55 * math.max(fade, math.clamp(f.Y / 6, 0, 1))
		if T - f.FlashAt < 0.1 then
			L.Img.ImageColor3 = f.Guarded and Color3.fromRGB(170, 210, 255) or Color3.fromRGB(255, 110, 110)
		else
			L.Img.ImageColor3 = Color3.new(1, 1, 1)
		end
		-- health with a trailing chunk; the meter under it
		local hp = f.Hp / sim.MaxHp
		L.Fill.Size = UDim2.fromScale(hp, 1)
		L.Shown = math.max(hp, L.Shown - dt * 0.5)
		L.Drain.Size = UDim2.fromScale(L.Shown, 1)
		L.Fill.BackgroundColor3 = hp < 0.25 and Kit.C.Red or Kit.C.Gold
		L.Meter.Size = UDim2.fromScale(f.Meter / CB.MeterMax, 0.35)
		L.Combo.Visible = not self.Plain and T - L.ComboAt < 0.9
		L.Combo.Position = UDim2.fromScale(sx(f.X), sy(f.Y, true) - H - 0.05)
	end
	for _, s in ipairs(self.Sparks) do
		local k = (T - s.At) / 0.14
		s.F.Visible = k >= 0 and k < 1
		if k >= 0 and k < 1 then
			local big = s.S * (1 - k) + 0.02
			s.F.Position = at(s.X, s.Y)
			s.F.Size = M and UDim2.fromOffset(big * 17 * M.Stud, big * 17 * M.Stud) or UDim2.fromScale(big, big)
			s.F.BackgroundColor3 = s.C
			s.F.Rotation = 45 + k * 90
		end
	end
	-- projectiles
	for i, s in ipairs(sim.Shots) do
		local img = self.ShotImgs[i]
		if not img then
			img = Kit.make("Frame", { Name = "Shot" .. i, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.05, 0.05), Rotation = 45, ZIndex = 8 + self.Z }, self.Frame)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, img)
			self.ShotImgs[i] = img
		end
		img.Visible = true
		img.BackgroundColor3 = DuelConfig.Roster[sim.F[s.Owner].N].Accent
		img.Position = at(s.X, s.Y)
		if M then
			img.Size = UDim2.fromOffset(0.8 * M.Stud, 0.8 * M.Stud)
		end
		img.Rotation = 45 + now * 600 % 90
	end
	for i = #sim.Shots + 1, #self.ShotImgs do
		self.ShotImgs[i].Visible = false
	end
end

return MenuFight
