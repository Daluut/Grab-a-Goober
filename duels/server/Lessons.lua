--[[
	LESSONS  (ServerScriptService.Duels.Lessons)   the server's side of the tutorial (steps: TutorialConfig)
	It watches the player's body and the dummy, ticks each goal the moment it really happens, moves on by itself,
	fills the ultimate meter the moment that step starts (and again after a miss), runs the practice fight, and
	pays the reward once it has seen every step. Nothing the client says can move it on.
	The client reads: player attributes TutStep (1.. ; 0 = not in it; steps + 1 = finished), TutGoals (ids done in
	this step, comma separated), TutEnds (server time the practice fight ends).
	Lessons.Start(player, inst)   Lessons.Stop(player)   Lessons.Step(dt)   Lessons.Of(player)
	Init({ Reset(inst), SetMode(model, mode), Cpu(inst), Paid(player), Step(player, id) })
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local T = require(RS.Duels:WaitForChild("TutorialConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))

local Lessons = {}
local hooks = {}
local at = {} -- [player] = { Inst, Step, Done, Seen, Next, ... }

local function publish(player, s)
	player:SetAttribute("TutGoals", table.concat(s.Done, ","))
	player:SetAttribute("TutStep", s.Step)
	player:SetAttribute("TutEnds", s.Ends or 0)
end

local function begin(player, s, n)
	s.Step, s.Done, s.Seen, s.Next, s.Ends = n, {}, { WalkL = 0, WalkR = 0, Block = 0, Tries = {} }, nil, nil
	local def = T.Steps[n]
	local dummy = hooks.Cpu(s.Inst)
	if def and dummy then
		hooks.Reset(s.Inst)
		hooks.SetMode(dummy, def.Dummy)
		if def.Fight then
			s.Ends = DuelConfig.Now() + def.Fight
		end
	end
	local me = player.Character
	if def and me and (def.Id == "Ultimate" or def.Id == "Fight") then
		me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	end
	s.Was = nil -- (what the bodies said a moment ago: starts afresh)
	publish(player, s)
	if hooks.Step then
		hooks.Step(player, def and def.Id or "Done")
	end
end

function Lessons.Start(player, inst)
	at[player] = { Inst = inst, Step = 0, Done = {} }
	begin(player, at[player], 1)
end

function Lessons.Stop(player)
	if at[player] then
		at[player] = nil
		player:SetAttribute("TutStep", 0)
		player:SetAttribute("TutGoals", "")
		player:SetAttribute("TutEnds", 0)
	end
end

function Lessons.Of(player)
	return at[player]
end

local function tick(player, s, id)
	if not table.find(s.Done, id) then
		table.insert(s.Done, id)
		publish(player, s)
	end
end

-- a goal that is an attack: landing it counts, and so does the third honest try
local function try(player, s, id, landed)
	s.Seen.Tries[id] = (s.Seen.Tries[id] or 0) + 1
	if landed or s.Seen.Tries[id] >= T.Tries then
		tick(player, s, id)
	end
end

local function kindOf(me, move)
	local fid = me:GetAttribute("FighterId") or 1
	if move == Moves.Special(fid, 1) then
		return "Ability1"
	elseif move == Moves.Special(fid, 2) then
		return "Ability2"
	end
	local m = Moves.Get(move)
	return m and (m.Light and "Light" or m.Heavy and "Heavy") or nil
end

local function one(player, s, dt)
	local def = T.Steps[s.Step]
	local me, dummy = player.Character, hooks.Cpu(s.Inst)
	local root = me and me:FindFirstChild("HumanoidRootPart")
	if not (def and root and dummy) then
		return
	end
	local now = DuelConfig.Now()
	if s.Next then
		if now >= s.Next then
			begin(player, s, s.Step + 1)
			if not T.Steps[s.Step] then
				hooks.SetMode(dummy, "stand")
				hooks.Paid(player)
			end
		end
		return
	end
	local act, move = me:GetAttribute("Action") or "", me:GetAttribute("Move") or ""
	local w = s.Was or { X = root.Position.X, At = me:GetAttribute("ActionAt"), Hit = dummy:GetAttribute("HitAt"), Thrown = me:GetAttribute("ThrowAt"), Blocked = me:GetAttribute("BlockedAt"), Ult = me:GetAttribute("UltHitAt"), Dummy = dummy:GetAttribute("Action") }
	local seen = s.Seen
	local started = act ~= "" and me:GetAttribute("ActionAt") ~= w.At -- a new move began
	-- moving under their own steam
	local dx = root.Position.X - w.X
	if act == "" and math.abs(dx) < 6 then
		if dx < 0 then
			seen.WalkL -= dx
		else
			seen.WalkR += dx
		end
	end
	local id = def.Id
	if id == "Move" then
		if seen.WalkL >= T.Walk then
			tick(player, s, "Left")
		end
		if seen.WalkR >= T.Walk then
			tick(player, s, "Right")
		end
		if root.Position.Y - DuelConfig.RootHeight() - DuelConfig.Arena.FloorY > T.JumpHeight then
			tick(player, s, "Jump")
		end
	elseif id == "Attack" or id == "Abilities" then
		local hit = dummy:GetAttribute("HitAt")
		local kind = kindOf(me, move)
		if kind and act == "attack" and started then
			if id == "Abilities" then
				if kind == "Ability1" or kind == "Ability2" then
					tick(player, s, kind)
				end
			elseif kind == "Light" or kind == "Heavy" then
				try(player, s, kind, false)
			end
		end
		if id == "Attack" and hit ~= w.Hit and (kind == "Light" or kind == "Heavy") then
			tick(player, s, kind)
		end
		w.Hit = hit
	elseif id == "Defend" then
		if act == "block" then
			seen.Block += dt
		end
		local blocked = me:GetAttribute("BlockedAt")
		if (seen.Block >= T.BlockTime or blocked ~= w.Blocked) and not table.find(s.Done, "Block") then
			tick(player, s, "Block")
			hooks.SetMode(dummy, "stand") -- (now they can walk up and grab)
		end
		w.Blocked = blocked
		local thrown = me:GetAttribute("ThrowAt")
		if act == "throw" and started then
			try(player, s, "Grab", false)
		end
		if thrown ~= w.Thrown then
			tick(player, s, "Grab")
		end
		w.Thrown = thrown
	elseif id == "Ultimate" then
		local ult = me:GetAttribute("UltHitAt")
		if act == "cine" then
			ult = w.Ult -- (the scene plays out first)
		elseif ult ~= w.Ult then
			tick(player, s, "Ultimate")
		elseif act ~= "attack" and (me:GetAttribute("Meter") or 0) < DuelConfig.Combat.MeterMax then
			-- it missed: ready again almost at once
			seen.Empty = (seen.Empty or 0) + dt
			if seen.Empty >= T.Refill then
				seen.Empty = 0
				me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
			end
		else
			seen.Empty = 0
		end
		w.Ult = ult
	elseif def.Fight then
		local da = dummy:GetAttribute("Action")
		if now >= s.Ends or (da == "ko" and w.Dummy ~= "ko") then
			s.Next = now
		end
		w.Dummy = da
	end
	w.X, w.At = root.Position.X, me:GetAttribute("ActionAt")
	s.Was = w
	if #def.Goals > 0 and #s.Done >= #def.Goals then
		s.Next = now + T.Pause
	end
end

function Lessons.Step(dt)
	for player, s in pairs(table.clone(at)) do
		if not player.Parent then
			at[player] = nil
		elseif T.Steps[s.Step] then
			one(player, s, dt)
		end
	end
end

function Lessons.Init(h)
	hooks = h
end

return Lessons
