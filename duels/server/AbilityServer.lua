--[[
	ABILITY SERVER  (ServerScriptService.Duels.AbilityServer)   runs the fighters' abilities (Abilities.lua)
	Combat decides whether an ability may start (cooldown, stun, cancels); this module then plays its steps: blows,
	landings, projectiles, places on the floor (traps, puddles, vines), walls and blinks; and it answers for the
	defensive ones (armour, counters, projectiles cut or stopped). Every hit still goes through Combat's own rules.

	Ability.Init(api)                      Combat's own functions (Combat.Api)
	Ability.Run(model, face, token, move, name)   Ability.Release(model) -> bool (lets go of a charge)
	Ability.Zone(owner, def, x, face, key) leaves a place on the floor at x (Abilities.lua: Zone, Burst)
	Ability.Slow(model, { Time, Mul })     attributes SlowUntil, SlowMul (DuelConfig.SpeedOf)
	Ability.Countered(attacker, victim, face, info) -> bool   Ability.Armoured(victim, info) -> bool
	Ability.CutsShot(victim) -> bool       Ability.StopsShot(owner, x0, x1, y) -> bool (a wall in the way)
	Ability.StruckWall(strike)             Ability.WallBetween(a, b) -> bool     Ability.Against(a, b) -> bool
	Ability.Step(dt)                       Ability.Clear(model) (a new round: everything of theirs is gone)

	Places are parts in workspace.DuelZones the clients draw (Fx): attributes Look, Color, Face, Slot (whose it is), Width, Height, Until,
	ArmAt, MatchId, Wall. A blinking fighter gets BlinkAt, BlinkFrom (x), a counter CounterAt, a stopped shot CutAt.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Boxes = require(RS.Duels:WaitForChild("Boxes"))

local Ability = {}
local api, folder
local zones = {} -- { Part, Owner, Def, X, Floor, Face, From, Until, Hits, Hp }

function Ability.Init(a)
	api = a
	folder = workspace:FindFirstChild("DuelZones") or Instance.new("Folder")
	folder.Name = "DuelZones"
	folder.Parent = workspace
end

local function floorOf(model)
	return model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY
end

-- are these two on opposite sides of the same match?
function Ability.Against(a, b)
	if a == b or not (a.Parent and b.Parent) then
		return false
	end
	for _, f in ipairs(api.Foes(a)) do
		if f == b then
			return true
		end
	end
	return false
end

function Ability.Slow(model, slow)
	model:SetAttribute("SlowMul", slow.Mul)
	model:SetAttribute("SlowUntil", math.max(model:GetAttribute("SlowUntil") or 0, DuelConfig.Now() + slow.Time))
end

-- PLACES ------------------------------------------------------------------------------------------------
local function remove(z)
	z.Gone = true
	z.Part:Destroy()
end

local function add(owner, def, x, face, key, wall)
	for _, z in ipairs(zones) do -- one of each at a time
		if z.Owner == owner and z.Key == key and not z.Gone then
			remove(z)
		end
	end
	local floor = floorOf(owner)
	local origin, half = owner:GetAttribute("OriginX") or 0, owner:GetAttribute("HalfWidth") or DuelConfig.Arena.HalfWidth
	x = math.clamp(x, origin - half, origin + half)
	local now = os.clock()
	local p = Instance.new("Part")
	p.Name = wall and "Wall" or "Zone"
	p.Anchored = true
	p.CanCollide = false -- (a wall turns solid once nobody stands in it)
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(def.Width * 2, def.Height, 4)
	p.CFrame = CFrame.new(x, floor + def.Height / 2, 0)
	local r = DuelConfig.Roster[owner:GetAttribute("FighterId") or 1]
	p:SetAttribute("Look", def.Look or "")
	p:SetAttribute("Color", r and r.Accent or Color3.new(1, 1, 1))
	p:SetAttribute("Face", face)
	p:SetAttribute("Slot", owner:GetAttribute("Slot") or 0)
	p:SetAttribute("Width", def.Width)
	p:SetAttribute("Height", def.Height)
	p:SetAttribute("Wall", wall == true)
	p:SetAttribute("ArmAt", DuelConfig.Now() + (def.Arm or 0))
	p:SetAttribute("Until", DuelConfig.Now() + (def.Arm or 0) + def.Time)
	p:SetAttribute("MatchId", owner:GetAttribute("MatchId") or 0)
	p.Parent = folder
	table.insert(zones, { Part = p, Owner = owner, Def = def, X = x, Floor = floor, Face = face, Key = key, Wall = wall, From = now + (def.Arm or 0), Until = now + (def.Arm or 0) + def.Time, Hit = {}, Hp = def.Hp or 0 })
end

function Ability.Zone(owner, def, x, face, key)
	add(owner, def, x, face, key or "zone")
end

local function inside(z, victim)
	local rv = api.Root(victim)
	if not rv then
		return false
	end
	local feet = rv.Position.Y - DuelConfig.RootHeight() - z.Floor
	return math.abs(rv.Position.X - z.X) <= z.Def.Width + 0.5 and feet <= z.Def.Height and feet >= -1.5
end

function Ability.Step()
	local now = os.clock()
	for _, z in ipairs(zones) do
		if z.Gone then
			continue
		end
		if not z.Owner.Parent or now >= z.Until then
			remove(z)
		elseif z.Wall then
			if not z.Part.CanCollide then
				local clear = true
				local all = { z.Owner }
				for _, f in ipairs(api.Foes(z.Owner)) do
					table.insert(all, f)
				end
				for _, m in ipairs(all) do
					local r = api.Root(m)
					clear = clear and not (r and math.abs(r.Position.X - z.X) < z.Def.Width + 1.1 and r.Position.Y - z.Floor < z.Def.Height + 2)
				end
				z.Part.CanCollide = clear
			end
		elseif now >= z.From then
			for _, victim in ipairs(api.Foes(z.Owner)) do
				if api.Alive(victim) and not z.Gone and not z.Hit[victim] and inside(z, victim) and not api.Untouchable(victim) then
					if z.Def.Slow then
						Ability.Slow(victim, z.Def.Slow)
					end
					if z.Def.Hit then
						z.Hit[victim] = true
						local ro, rv = api.Root(z.Owner), api.Root(victim)
						local way = (ro and rv and rv.Position.X < ro.Position.X) and -1 or 1
						z.Part:SetAttribute("SprungAt", DuelConfig.Now())
						if z.Def.Once and z.Def.Time > 1 then -- a waiting trap is used up (a quick burst plays out)
							remove(z)
						end
						api.Hit(z.Owner, victim, way, z.Def.Hit)
					end
				end
			end
		end
	end
	for i = #zones, 1, -1 do
		if zones[i].Gone then
			table.remove(zones, i)
		end
	end
end

function Ability.Clear(model)
	for _, z in ipairs(zones) do
		if z.Owner == model and not z.Gone then
			remove(z)
		end
	end
end

-- WALLS -------------------------------------------------------------------------------------------------
function Ability.StopsShot(owner, x0, x1, y)
	for _, z in ipairs(zones) do
		if z.Wall and not z.Gone and y - z.Floor <= z.Def.Height and math.max(x0, x1) >= z.X - z.Def.Width and math.min(x0, x1) <= z.X + z.Def.Width and Ability.Against(owner, z.Owner) then
			z.Part:SetAttribute("SprungAt", DuelConfig.Now())
			return true
		end
	end
	return false
end

function Ability.WallBetween(a, b)
	local ra, rb = api.Root(a), api.Root(b)
	if not (ra and rb) then
		return false
	end
	local lo, hi = math.min(ra.Position.X, rb.Position.X), math.max(ra.Position.X, rb.Position.X)
	for _, z in ipairs(zones) do
		if z.Wall and not z.Gone and z.Part.CanCollide and z.X > lo and z.X < hi and math.min(ra.Position.Y, rb.Position.Y) - DuelConfig.RootHeight() - z.Floor < z.Def.Height then
			return true
		end
	end
	return false
end

-- a blow of the other side chips the wall, once each; out of strength, it breaks early
function Ability.StruckWall(sk)
	for _, z in ipairs(zones) do
		if z.Wall and not z.Gone and not z.Hit[sk] and Ability.Against(sk.Model, z.Owner) then
			local r = api.Root(sk.Model)
			if r then
				local box = Boxes.At(sk.Box, r.Position.X, r.Position.Y - DuelConfig.RootHeight())
				if box.L <= z.X + z.Def.Width and box.R >= z.X - z.Def.Width and box.B <= z.Floor + z.Def.Height then
					z.Hit[sk] = true
					z.Hp -= 1
					z.Part:SetAttribute("SprungAt", DuelConfig.Now())
					if z.Hp <= 0 then
						remove(z)
					end
				end
			end
		end
	end
end

-- DEFENCE -----------------------------------------------------------------------------------------------
-- is this body in the counter part of its move right now?
local function countering(model)
	local s = api.St(model)
	local c = s.Counter
	if c and (c.Token ~= s.Token or not api.Alive(model) or model:GetAttribute("Action") ~= "attack") then
		s.Counter, c = nil, nil
	end
	local now = os.clock()
	return c and now >= c.From and now < c.To and c or nil
end

function Ability.Countered(attacker, victim, face, info)
	if info.Shot or info.Throw or info.UltStep or attacker == victim then
		return false
	end
	local c = countering(victim)
	if not c then
		return false
	end
	local vs, as = api.St(victim), api.St(attacker)
	local now = os.clock()
	vs.Counter = nil
	-- the one who swung is held where they are; the answer is a move of its own
	as.Token += 1
	as.Busy = now + 0.5
	attacker:SetAttribute("Move", "")
	api.SetAction(attacker, "hurt")
	local answer = c.Name .. "_HIT"
	local m = Moves.Get(answer)
	vs.Token += 1
	vs.Move, vs.MoveAt = answer, now
	vs.Busy = now + DuelConfig.MoveTime(m)
	vs.Invuln = now + 0.3
	victim:SetAttribute("Move", answer)
	api.SetAction(victim, "attack", -face)
	victim:SetAttribute("CounterAt", DuelConfig.Now())
	local token = vs.Token
	task.delay(m.Startup, function()
		if vs.Token == token and api.Alive(victim) and api.Alive(attacker) then
			api.Hit(victim, attacker, -face, c.Hit)
		end
	end)
	return true
end

function Ability.CutsShot(victim)
	if not countering(victim) then
		return false
	end
	victim:SetAttribute("CutAt", DuelConfig.Now())
	return true
end

function Ability.Armoured(victim, info)
	local s = api.St(victim)
	local a = s.Armour
	local now = os.clock()
	if not a or a.Token ~= s.Token or now < a.From or now >= a.To or a.Hits <= 0 or info.Throw or info.UltStep or victim:GetAttribute("Action") ~= "attack" then
		return false
	end
	a.Hits -= 1
	return true
end

-- RUNNING ONE -------------------------------------------------------------------------------------------
local function going(model, token)
	return api.St(model).Token == token and api.Alive(model) and model:GetAttribute("Action") == "attack"
end

-- the nearest foe in front within range (or anywhere near, when nobody is in front)
local function target(model, face, range)
	local r = api.Root(model)
	local best, bestKey
	for _, f in ipairs(api.Foes(model)) do
		local rf = api.Root(f)
		if r and rf and api.Alive(f) then
			local d = (rf.Position.X - r.Position.X) * face
			if math.abs(d) <= range and d >= -1.5 and (not bestKey or math.abs(d) < bestKey) then
				best, bestKey = f, math.abs(d)
			end
		end
	end
	return best
end

local function faceOf(model)
	return model:GetAttribute("Face") or 1
end

local function blink(model, face, b)
	local r = api.Root(model)
	if not r then
		return
	end
	local origin, half = model:GetAttribute("OriginX") or 0, (model:GetAttribute("HalfWidth") or DuelConfig.Arena.HalfWidth) - 1
	local x, feet = r.Position.X, r.Position.Y - DuelConfig.RootHeight()
	local from = x
	local foe = b.To ~= "Back" and target(model, face, b.Range)
	local rf = foe and api.Root(foe)
	if b.To == "Back" then
		x -= face * b.Dist
	elseif b.To == "Behind" then
		if rf then -- past them, on the far side from us, then turned to face them
			local side = rf.Position.X >= x and 1 or -1
			x = rf.Position.X + side * b.Dist
			if math.abs(x - origin) > half then -- (no room behind them: right in front instead)
				x = rf.Position.X - side * b.Dist
			end
		else
			x += face * b.Range * 0.5
		end
	elseif b.To == "Above" then
		x = rf and rf.Position.X or x + face * b.Dist
		feet = math.max(feet, rf and rf.Position.Y - DuelConfig.RootHeight() or feet) + b.Rise
	end
	x = math.clamp(x, origin - half, origin + half)
	if rf and b.To == "Behind" then
		model:SetAttribute("Face", rf.Position.X >= x and 1 or -1)
	end
	model:SetAttribute("BlinkFrom", from)
	model:SetAttribute("BlinkAt", DuelConfig.Now())
	if api.Hooks.Place then
		api.Hooks.Place(model, x, feet) -- (MatchManager: the server's copy, the owner's machine, the movement check)
	else
		r.CFrame = CFrame.new(x, feet + DuelConfig.RootHeight(), 0)
	end
end

local function landing(model, token, def)
	local give = os.clock() + def.Until
	local function look()
		if not going(model, token) then
			return
		end
		local left = give - os.clock()
		if api.Airborne(model) and left > 0 then
			task.delay(1 / 60, look)
			return
		end
		if left <= 0 and api.Airborne(model) then
			return -- (never came down: over a stage's edge)
		end
		model:SetAttribute("SlamAt", DuelConfig.Now())
		api.Strike(model, faceOf(model), nil, def.Hit, 0, 0.1, function(victim)
			local ra, rv = api.Root(model), api.Root(victim)
			api.Hit(model, victim, (ra and rv and rv.Position.X < ra.Position.X) and -1 or 1, def.Hit)
		end)
	end
	look()
end

local function charged(info, k, by)
	if k <= 0 or not by then
		return info
	end
	local c = table.clone(info)
	c.Damage = info.Damage * (1 + (by.Damage - 1) * k)
	c.Knock = info.Knock * (1 + (by.Knock - 1) * k)
	c.Look = k >= 0.9 and info.ChargedLook or info.Look
	return c
end

function Ability.Run(model, face, token, m, name, charge)
	local s = api.St(model)
	local now = os.clock()
	s.Counter, s.Armour, s.Hold, s.Marked = nil, nil, nil, nil
	if m.Armour then
		s.Armour = { From = now + m.Armour[1], To = now + m.Armour[2], Hits = m.Armour[3], Token = token }
	end
	if m.Hold then -- winding up: released by the player, or by itself when it is full
		s.Hold = { At = now, Max = m.Startup, Into = m.Into, Token = token }
		task.delay(m.Startup, function()
			if s.Hold and s.Hold.Token == token then
				Ability.Release(model)
			end
		end)
		return
	end
	if m.Counter then
		s.Counter = { From = now + m.Counter[1], To = now + m.Counter[2], Hit = m.Counter[3], Token = token, Name = name }
	end
	if m.Invuln then
		task.delay(m.Invuln[1], function()
			if going(model, token) then
				s.Invuln = math.max(s.Invuln, os.clock() + m.Invuln[2] - m.Invuln[1])
			end
		end)
	end
	-- a dash faster than the movement check allows is announced first
	for _, d in ipairs(m.Drive) do
		local v = math.abs(d[3]) / (d[2] - d[1])
		if v > 40 then
			model:SetAttribute("FastSpeed", v + 12)
			model:SetAttribute("FastUntil", DuelConfig.Now() + d[2] + 0.4)
		end
	end
	for _, step in ipairs(m.Steps) do
		task.delay(step.At, function()
			if not going(model, token) then
				return -- interrupted: hit, countered or knocked out
			end
			local f = faceOf(model) -- (a blink may have turned them round)
			if step.Hit and step.Hit.Marked then -- (only on the one his earlier blow tied, and only while they are still in it)
				local k = s.Marked
				local ra, rv = api.Root(model), k and k.Who.Parent and api.Root(k.Who)
				if ra and rv and k.Token == token and api.Alive(k.Who) and k.Who:GetAttribute("Action") == "hurt" then
					s.Marked = nil
					api.Hit(model, k.Who, step.Hit.Both and ((rv.Position.X < ra.Position.X) and -1 or 1) or f, step.Hit)
				end
			elseif step.Hit then
				local info = charged(step.Hit, charge or 0, m.Charge)
				api.Strike(model, f, nil, info, 0, step.Window or 0.08, function(victim)
					local ra, rv = api.Root(model), info.Both and api.Root(victim)
					api.Hit(model, victim, ra and rv and ((rv.Position.X < ra.Position.X) and -1 or 1) or f, info) -- (all round: away from him)
				end)
			elseif step.Shot then
				api.Shot(model, f, token, step.Shot)
			elseif step.Land then
				landing(model, token, step.Land)
			elseif step.Zone or step.Wall then
				local r = api.Root(model)
				local def = step.Zone or step.Wall
				if r then
					local foe = def.Foe and target(model, f, def.Foe)
					local rf = foe and api.Root(foe)
					add(model, def, rf and rf.Position.X or r.Position.X + f * def.Ahead, f, m.Key, step.Wall ~= nil)
				end
			elseif step.Blink then
				blink(model, f, step.Blink)
			end
		end)
	end
end

function Ability.Release(model)
	local s = api.St(model)
	local h = s.Hold
	if not h or h.Token ~= s.Token or not api.Alive(model) or model:GetAttribute("Action") ~= "attack" then
		s.Hold = nil
		return false
	end
	local now = os.clock()
	local k = math.clamp((now - h.At) / h.Max, 0, 1)
	local m = Moves.Get(h.Into)
	s.Token += 1
	s.Move, s.MoveAt = h.Into, now
	s.Busy = now + DuelConfig.MoveTime(m)
	model:SetAttribute("Move", h.Into)
	model:SetAttribute("Charge", math.floor(k * 100) / 100)
	api.SetAction(model, "attack", faceOf(model))
	Ability.Run(model, faceOf(model), s.Token, m, h.Into, k)
	return true
end

return Ability
