--[[
	ULTIMATE SCENE  (ServerScriptService.Duels.UltCine)   what happens once an ultimate's opening hit connects
	The numbers and beats: DuelConfig.UltCine; the timeline: Moves.Cine(moveName). Combat.lua calls this.

	  the opening hit lands -> UltCine.Start: both fighters are held face to face (the attacker closes in), everyone
	  else in the match freezes, the round clock stops, and nobody can be hit by anything else
	  0 .. Cut          the full-screen cut-in (the clients draw it: Scenes.Ultimate)
	  Cut + Beats       the flurry: one blow per beat. None of them can knock out
	  Cut + FinalAt     the final blow: launches, and may knock out. Then the ending pose for Pose seconds
	The opening hit cannot be blocked, only dodged, jumped or outranged. If it never connects, Refund of the
	meter comes back (UltCine.Watch).

	UltCine.Watch(model, m)          an ultimate was thrown: give the refund if its opening hit misses
	UltCine.Start(attacker, victim, face, m)   UltCine.Step()   UltCine.SkipCut(folder) (everyone pressed)
	UltCine.Stop(model)              a body is reset or gone: its scene ends here
	Attributes the clients read: on the attacker CineAt (server time, 0 = none), CineOf (the move), CineWith (the
	victim's Slot), CineTotal (damage so far); on both HoldX, HoldY, HoldUntil (their own machine keeps them there);
	on the match folder DuelHoldUntil (the round clock stands still until then).
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))

local UltCine = {}
local U = DuelConfig.UltCine
local api
local running = {} -- { A, V, Face, Move, T0, Next, Scale, Others }

function UltCine.Init(a)
	api = a
end

function UltCine.Watch(model, m)
	local s = api.St(model)
	local open = {}
	s.UltOpen = open
	local first = m.Steps[1]
	local shot = first.Shot
	local len = first.At + (first.Hit and (first.Window or 0.08) or shot and shot.Range / shot.Speed or first.Roots.Delay) + 0.12
	task.delay(len, function()
		if not open.Hit and model.Parent and api.St(model).UltOpen == open then
			api.St(model).UltOpen = nil
			model:SetAttribute("UltMissAt", DuelConfig.Now())
			model:SetAttribute("Meter", math.clamp((model:GetAttribute("Meter") or 0) + DuelConfig.Combat.MeterMax * U.Refund, 0, DuelConfig.Combat.MeterMax))
		end
	end)
end

local function hold(model, x, y, untilT)
	model:SetAttribute("HoldX", x)
	model:SetAttribute("HoldY", y)
	model:SetAttribute("HoldUntil", untilT)
	if api.Hooks.Place then
		api.Hooks.Place(model, x, y - DuelConfig.RootHeight())
	end
	api.Root(model).AssemblyLinearVelocity = Vector3.zero
end

local function free(model)
	if model.Parent then
		model:SetAttribute("HoldUntil", 0)
	end
	api.St(model).Cine = nil
end

local function clock(c, seconds)
	if api.Hooks.HoldClock then
		api.Hooks.HoldClock(c.A, seconds)
	end
end

function UltCine.Start(attacker, victim, face, move)
	local line = Moves.Cine(move)
	local as, vs = api.St(attacker), api.St(victim)
	if as.Cine or vs.Cine or not line then
		return false
	end
	local ra, rv = api.Root(attacker), api.Root(victim)
	if not (ra and rv) then
		return false
	end
	local now, sNow = os.clock(), DuelConfig.Now()
	local c = { A = attacker, V = victim, Face = face, Move = move, Line = line, T0 = now, Next = 1, Scale = as.CineScale or 1, Others = {} }
	-- face to face on the victim's spot, both inside the stage
	local ox = attacker:GetAttribute("OriginX") or 0
	local knockout = attacker:GetAttribute("Rules") == "Knockout"
	local half = (attacker:GetAttribute("HalfWidth") or DuelConfig.Arena.HalfWidth) - 0.5
	local vx = rv.Position.X - ox
	local ax = vx - face * U.Gap
	if not knockout then
		ax = math.clamp(ax, -half, half)
		vx = ax + face * U.Gap
		if math.abs(vx) > half then
			vx = math.clamp(vx, -half, half)
			ax = vx - face * U.Gap
		end
	end
	local y = knockout and rv.Position.Y or (victim:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight()
	for _, m in ipairs({ attacker, victim }) do
		local s = api.St(m)
		s.Token += 1 -- (whatever either was doing stops here)
		s.Cine = c
		s.Blocking, s.Grabbing, s.Hold = false, nil, nil
		s.Busy = now + line.Len + 0.3
	end
	hold(attacker, ax + ox, y, sNow + line.FinalAt)
	hold(victim, vx + ox, y, sNow + line.FinalAt)
	attacker:SetAttribute("Move", move)
	attacker:SetAttribute("CineOf", move)
	attacker:SetAttribute("CineWith", victim:GetAttribute("Slot") or 0)
	attacker:SetAttribute("CineTotal", attacker:GetAttribute("CineTotal") or 0)
	attacker:SetAttribute("CineAt", sNow)
	api.SetAction(attacker, "cine", face)
	api.SetAction(victim, "hurt", -face)
	-- 2V2: only these two; everyone else stands still
	for _, m in ipairs(api.Hooks.Everyone and api.Hooks.Everyone(attacker) or {}) do
		if m ~= attacker and m ~= victim and api.Alive(m) then
			table.insert(c.Others, m)
			api.St(m).Frozen = now + line.FinalAt
			m:SetAttribute("FrozenUntil", sNow + line.FinalAt)
		end
	end
	c.Clock = line.FinalAt
	clock(c, line.FinalAt)
	table.insert(running, c)
	return true
end

-- the attacker or the victim is gone, or a new round began: everyone is let go
local function abort(c)
	c.Over = true
	for _, m in ipairs({ c.A, c.V }) do
		local s = api.St(m)
		if s.Cine == c then
			free(m)
			s.Busy = 0
		end
	end
	if c.A.Parent then
		c.A:SetAttribute("CineAt", 0)
	end
	for _, m in ipairs(c.Others) do
		if m.Parent then
			api.St(m).Frozen = 0
			m:SetAttribute("FrozenUntil", 0)
		end
	end
	local left = c.T0 + c.Clock - os.clock()
	if left > 0 and c.A.Parent then
		clock(c, -left)
	end
end

function UltCine.Stop(model)
	for _, c in ipairs(running) do
		if not c.Over and (c.A == model or c.V == model) then
			abort(c)
		end
	end
end

-- every player in the match asked to skip: the cut-in ends now and the flurry begins (nothing else changes)
function UltCine.SkipCut(folder)
	for _, c in ipairs(running) do
		local left = c.T0 + U.Cut - os.clock()
		if not c.Over and left > 0 and U.Cut - left >= U.SkipAfter and c.A:GetAttribute("MatchId") == folder:GetAttribute("MatchId") then
			c.T0 -= left
			c.A:SetAttribute("CineAt", c.A:GetAttribute("CineAt") - left)
			for _, m in ipairs({ c.A, c.V }) do
				m:SetAttribute("HoldUntil", m:GetAttribute("HoldUntil") - left)
				api.St(m).Busy -= left
			end
			for _, m in ipairs(c.Others) do
				api.St(m).Frozen -= left
				m:SetAttribute("FrozenUntil", m:GetAttribute("FrozenUntil") - left)
			end
			clock(c, -left)
			return true
		end
	end
	return false
end

local function step(c)
	if not api.Alive(c.A) or not api.Alive(c.V) or not api.Root(c.A) or not api.Root(c.V) then
		abort(c)
		return
	end
	local t = os.clock() - c.T0
	while c.Next <= #c.Line.Blows and t >= c.Line.Blows[c.Next].At do
		local blow = c.Line.Blows[c.Next]
		c.Next += 1
		local info = table.clone(blow.Info)
		info.CineScale = c.Scale
		if info.Ultimate then -- the last one: let go, then launch them
			c.Over = true
			local ax = api.Root(c.A).Position.X
			free(c.A)
			free(c.V)
			local s = api.St(c.A)
			s.Busy = c.T0 + c.Line.Len
			s.Invuln = math.max(s.Invuln, s.Busy) -- (the ending pose is safe)
			api.Hit(c.A, c.V, c.Face, info)
			c.A:SetAttribute("CineTotal", (c.A:GetAttribute("CineTotal") or 0) + (c.V:GetAttribute("LastDamage") or 0))
			return
		end
		api.Hit(c.A, c.V, c.Face, info)
		c.A:SetAttribute("CineTotal", (c.A:GetAttribute("CineTotal") or 0) + (c.V:GetAttribute("LastDamage") or 0))
	end
	-- a body the server moves (a CPU) is kept on its mark here; a player's own machine keeps theirs
	for _, m in ipairs({ c.A, c.V }) do
		if not api.Hooks.PlayerOf(m) then
			local r = api.Root(m)
			r.CFrame = CFrame.new(m:GetAttribute("HoldX"), m:GetAttribute("HoldY"), 0)
			r.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

function UltCine.Step()
	for i = #running, 1, -1 do
		if not running[i].Over then
			step(running[i])
		end
		if running[i].Over then
			table.remove(running, i)
		end
	end
end

return UltCine
