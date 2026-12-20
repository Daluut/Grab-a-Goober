--[[
	MOVES  (ReplicatedStorage.Duels.Moves)
	The move rules every machine agrees on: which attack a press becomes (the J1 -> J2 -> J3 chain, air
	attack), what may cancel what, which sheet frame a move shows at a moment, and how a move carries the body.
	The server uses it to decide; the client uses it to show the move at once; the CPU partner uses it to play.

	Moves.Get(name) -> move def (DuelConfig.Moves)
	Moves.Special(fighterId, slot) -> move name ("Dash" | "Wave" | "Rise"), display name
	Moves.NextLight(prevMove, sincePrev, airborne, low) -> "J1" | "J2" | "J3" | "Low" | "Air" | "Air2"
	  (low = crouching on the ground: the sweep, as an opener or in place of the next chain hit)
	Moves.Heavy(airborne) -> "Launch" (ground launcher) | "Spike" (air slam)
	Moves.CanCancel(prevMove, sincePrev, newMove) -> bool   (a light attack's follow-through can be cut short)
	Moves.Frame(anims, name, age) -> sheet frame number
	Moves.Ult(fighterId) -> that fighter's ultimate move name ("Ult_VOLT")   Moves.IsUlt(name) -> bool
	Moves.Drive(name, age) -> forward speed (studs/s) the attacker moves at, and an upward kick (once, at Startup)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local Moves = {}
local M = DuelConfig.Moves
local CB = DuelConfig.Combat

function Moves.Get(name)
	return M[name]
end

-- the fighter's own ultimate (DuelConfig.Ultimates): its move name
function Moves.Ult(fighterId)
	local r = DuelConfig.Roster[fighterId] or DuelConfig.Roster[1]
	return "Ult_" .. r.Name
end

-- is this move name an ultimate?
function Moves.IsUlt(name)
	local m = type(name) == "string" and M[name]
	return m ~= nil and m.Ultimate == true
end

function Moves.Special(fighterId, slot)
	local r = DuelConfig.Roster[fighterId] or DuelConfig.Roster[1]
	if slot == 1 then
		return r.Kit.S1, r.Kit.S1Name
	end
	return r.Kit.S2, r.Kit.S2Name
end

-- the next light attack: J2 after J1 and J3 after J2, if the press lands after the impact and before the
-- follow-through plus the chain window ends; otherwise the chain starts over
local function chainOpen(m, since)
	return m and m.Light and not m.Final and since
		and since >= m.Startup + m.Active - 0.02 and since <= DuelConfig.MoveTime(m) + CB.ChainWindow
end

function Moves.NextLight(prev, since, airborne, low)
	local m = prev and M[prev]
	local chained = chainOpen(m, since)
	if low and not airborne then
		return "Low"
	end
	if airborne then
		return (chained and prev == "Air") and "Air2" or "Air"
	end
	if chained and not m.Air then
		return prev == "J1" and "J2" or "J3"
	end
	return "J1"
end

function Moves.Heavy(airborne)
	return airborne and "Spike" or "Launch"
end

-- may newMove start while prevMove is still going? Light chains, and specials / the ultimate out of a light
-- attack, once its hit has had its chance
function Moves.CanCancel(prev, since, new)
	local m, n = M[prev], M[new]
	if not (m and n and since) then
		return false
	end
	if since >= DuelConfig.MoveTime(m) then
		return true
	end
	if not m.Light or since < m.Startup + m.Active - 0.02 then
		return false
	end
	if n.Light then
		if new == "Low" then
			return not m.Air and chainOpen(m, since) or false
		end
		return (new == "J2" or new == "J3" or new == "Air2") and Moves.NextLight(prev, since, m.Air) == new
	end
	return n.Heavy or n.Special or n.Ultimate or false
end

local function pick(list, k)
	return list[math.clamp(math.floor(k * #list) + 1, 1, #list)]
end

function Moves.Frame(anims, name, age)
	local m = M[name]
	local entry
	if age < m.Startup then
		entry = pick(m.Pre, age / m.Startup)
	elseif age < m.Startup + m.Active then
		local into = age - m.Startup
		entry = m.Hit[math.floor(into * 16) % #m.Hit + 1] -- active frames cycle at 16 fps (ultimate flurry)
	else
		entry = pick(m.Post, (age - m.Startup - m.Active) / m.Recovery)
	end
	local def = anims[entry[1]] or anims.attack
	return def.Frames[math.clamp(entry[2], 1, #def.Frames)]
end

function Moves.Drive(name, age)
	local m = M[name]
	if not m then
		return 0, 0
	end
	local speed = 0
	if m.Drive then -- (ultimates) forward over each { from, to, studs } span
		for _, d in ipairs(m.Drive) do
			if age >= d[1] and age < d[2] then
				speed = d[3] / (d[2] - d[1])
			end
		end
		return speed, m.Jump or 0
	end
	if m.Lunge and age < m.Startup + m.Active then
		local dur = m.Sweep and m.Active or (m.Startup + m.Active)
		local from = m.Sweep and m.Startup or 0
		if age >= from then
			speed = m.Lunge / dur
		end
	end
	return speed, m.Jump or 0
end

return Moves
