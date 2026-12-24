--[[
	MOVES  (ReplicatedStorage.Duels.Moves)
	The move rules every machine agrees on: which attack a press becomes (the J1 -> J2 -> J3 chain, air
	attack), what may cancel what, which sheet frame a move shows at a moment, and how a move carries the body.
	The server uses it to decide; the client uses it to show the move at once; the CPU partner uses it to play.

	Moves.Get(name) -> move def (DuelConfig.Moves)
	Moves.Special(fighterId, slot) -> move name ("Q_VOLT", "E_VOLT": Abilities.lua), display name
	Moves.SlotOf(name) -> 1 | 2 | nil    whose button an ability move belongs to (its charge and its counter too)
	Moves.Start(name) -> the move a press begins (a charge starts with its _HOLD)
	Moves.Icon(name) -> the Kit icon and the word for an ability's kind
	Moves.NextLight(prevMove, sincePrev, airborne, low, dashing) -> "J1" | "J2" | "J3" | "Low" | "Air" | "Air2" | "DashHit"
	  (low = crouching on the ground: the poke at the feet, as an opener or in place of the next chain hit;
	  dashing = pressed during a dash on the ground: the dash attack)
	Moves.Heavy(airborne, dir) -> "Heavy" | "Launch" (dir "Up") | "Sweep" (dir "Down") | "Spike" (in the air)
	Moves.Level(move) -> "Low" | "High" | "Mid": how it must be blocked (Low: crouching, High: standing)
	Moves.HeldAt(fighterId, age) -> dx, dy   where a grabbed fighter is held, seconds after the catch
	Moves.GrabTime(fighterId) -> seconds from the catch to the release
	Moves.CanCancel(prevMove, sincePrev, newMove) -> bool   (a light attack's follow-through can be cut short)
	Moves.Frame(anims, name, age) -> sheet frame number
	Moves.Ult(fighterId) -> that fighter's ultimate move name ("Ult_VOLT")   Moves.IsUlt(name) -> bool
	Moves.Cine(name) -> an ultimate's scene once it connects: { Blows = { { At, Info } }, FinalAt, Len }
	Moves.CineAge(name, t) -> how far into the ultimate's own animation the attacker is, t seconds into the scene
	Moves.Drive(name, age) -> forward speed (studs/s; negative = back) the attacker moves at now
	Moves.Rush(name, age, gap) -> the same speed, but 0 once a foe is within the move's Stop (gap = studs to them)
	Moves.Ahead(root, face, foes) -> gap to the nearest foe in front, standing on our level and not dodging; or nil
	Moves.Kicks(name) -> { { at, speed }, ... }   pushes up (+) or down (-), each given once when its time comes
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

-- THE ULTIMATE SCENE (DuelConfig.UltCine) as one timeline. Its blows come out of the ultimate's own numbers
local U = DuelConfig.UltCine
local cines = {}
function Moves.Cine(name)
	if cines[name] then
		return cines[name]
	end
	local m = M[name or ""]
	local who = m and m.Ultimate and U.Fighters[(string.gsub(name, "^Ult_", ""))]
	if not who then
		return nil
	end
	local last = m.Steps[#m.Steps]
	last = last.Hit or last.Shot or last.Roots
	last = last.Then or last
	local line = { Blows = {}, Beats = who.Beats, Wind = who.Wind or U.Wind }
	local each = m.Damage * U.Share.Flurry / #who.Beats
	for i, b in ipairs(who.Beats) do
		table.insert(line.Blows, { At = U.Cut + b, Info = { Key = m.Key .. ":c" .. i, Look = who.Look, Damage = each, Knock = 0, HitStun = 2, NoKill = true, Held = true, UltStep = true, Unblockable = true, Meter = 0 } })
	end
	line.FinalAt = U.Cut + who.Beats[#who.Beats] + line.Wind
	table.insert(line.Blows, { At = line.FinalAt, Info = { Key = m.Key .. ":final", Look = last.Look, Damage = m.Damage * (1 - U.Share.Open - U.Share.Flurry), Knock = math.max(last.Knock, 14), KnockUp = math.max(last.KnockUp or 0, 10), HitStun = last.HitStun, Final = true, Ultimate = true, UltStep = true, Unblockable = true, Meter = 0 } })
	line.Len = line.FinalAt + U.Pose
	cines[name] = line
	return line
end

-- the opening hit: the first step's reach or projectile, with its share of the damage and no knock of its own
local opens = {}
function Moves.Opening(name)
	local m = M[name]
	if not opens[name] then
		local info = table.clone(m.Steps[1].Hit or m.Steps[1].Shot or m.Steps[1].Roots)
		info.Damage = m.Damage * U.Share.Open
		info.Knock, info.KnockUp, info.HitStun = 0, 0, 0.5
		info.Final, info.Last, info.Ultimate, info.Then, info.Pull, info.Freeze = nil, nil, nil, nil, nil, nil
		info.Unblockable, info.UltOpen, info.NoKill, info.Held, info.Of = true, true, true, true, name
		opens[name] = info
	end
	return opens[name]
end

function Moves.CineAge(name, t)
	local m, line = M[name], Moves.Cine(name)
	if not line then
		return 0
	end
	local steps = m.Steps
	if t < U.Cut then
		return m.Startup - 0.01 -- wound up, behind the cut-in
	elseif t >= line.FinalAt then -- the last blow, then the ending
		return steps[#steps].At + (t - line.FinalAt) * math.min(1, (DuelConfig.MoveTime(m) - steps[#steps].At) / U.Pose)
	elseif t > line.FinalAt - line.Wind then
		if line.Wind > U.Wind and steps[2] then -- a long pause before the last blow: all of what he does in between is seen
			local from = steps[#steps - 1].At + 0.02
			return from + (steps[#steps].At - 0.01 - from) * (1 - (line.FinalAt - t) / line.Wind)
		end
		return math.max(m.Startup, steps[#steps].At - 0.1)
	end
	-- the flurry: each beat shows one of the ultimate's own blows, wound up for the first half of the gap
	local b, k = t - U.Cut, 0
	for i, at in ipairs(line.Beats) do
		if b >= at then
			k = i
		end
	end
	local nextAt = line.Beats[k + 1]
	local gap = nextAt and nextAt - (line.Beats[k] or 0)
	if nextAt and (k == 0 or b > nextAt - gap / 2) then
		return math.max(m.Startup, steps[k % #steps + 1].At - 0.1)
	end
	return steps[(k - 1) % #steps + 1].At + 0.02
end

function Moves.Special(fighterId, slot)
	local r = DuelConfig.Roster[fighterId] or DuelConfig.Roster[1]
	if slot == 1 then
		return r.Kit.S1, r.Kit.S1Name
	end
	return r.Kit.S2, r.Kit.S2Name
end

function Moves.SlotOf(name)
	local m = M[name or ""]
	return m and m.Ability and m.Slot or nil
end

function Moves.Start(name)
	local m = M[name or ""]
	return m and m.Charge and name .. "_HOLD" or name
end

function Moves.Icon(name)
	local m = M[name or ""]
	local kind = m and m.Kind and DuelConfig.Abilities.Kinds[m.Kind]
	if kind then
		return kind.Icon, kind.Label
	end
	return "Star", "ULTIMATE"
end

-- the next light attack: J2 after J1 and J3 after J2, if the press lands after the impact and before the
-- follow-through plus the chain window ends; otherwise the chain starts over
local function chainOpen(m, since)
	return m and m.Light and not m.Final and since
		and since >= m.Startup + m.Active - 0.02 and since <= DuelConfig.MoveTime(m) + CB.ChainWindow
end

function Moves.NextLight(prev, since, airborne, low, dashing)
	if dashing and not airborne then
		return "DashHit"
	end
	local m = prev and M[prev]
	local chained = chainOpen(m, since)
	if low and not airborne then
		return "Low"
	end
	if airborne then
		return (chained and prev == "Air") and "Air2" or "Air"
	end
	if chained and not m.Air then
		return (prev == "J1" or prev == "Low") and "J2" or "J3"
	end
	return "J1"
end

function Moves.Heavy(airborne, dir)
	if airborne then
		return "Spike"
	end
	return dir == "Up" and "Launch" or (dir == "Down" and "Sweep" or "Heavy")
end

function Moves.Level(m)
	if m.Level then
		return m.Level
	end
	return m.Low and "Low" or ((m.Air and not m.Special and not m.Ultimate) and "High" or "Mid")
end

function Moves.GrabTime(fighterId)
	return CB.Throw.Tech + DuelConfig.GrabOf(fighterId).Release
end

function Moves.HeldAt(fighterId, age)
	local g = DuelConfig.GrabOf(fighterId)
	local t = math.clamp((age - CB.Throw.Tech) / g.Release, 0, 1)
	t = t * t * (3 - 2 * t) -- eases in and out
	return g.Hold[1] + (g.Lift[1] - g.Hold[1]) * t, g.Hold[2] + (g.Lift[2] - g.Hold[2]) * t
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
			return prev ~= "Low" and not m.Air and chainOpen(m, since) or false
		end
		return (new == "J2" or new == "J3" or new == "Air2") and Moves.NextLight(prev, since, m.Air) == new
	end
	if n.Dashing then
		return false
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
		return 0
	end
	if m.Drive then -- (abilities, ultimates) this many studs over each { from, to, studs } span
		for _, d in ipairs(m.Drive) do
			if age >= d[1] and age < d[2] then
				return d[3] / (d[2] - d[1])
			end
		end
		return 0
	end
	if m.Lunge and age < m.Startup + m.Active then
		local dur = m.Sweep and m.Active or (m.Startup + m.Active)
		if age >= (m.Sweep and m.Startup or 0) then
			return m.Lunge / dur
		end
	end
	return 0
end

function Moves.Rush(name, age, gap)
	local m = M[name]
	local v = Moves.Drive(name, age)
	if m and m.Stop and gap and v > 0 then
		return math.clamp((gap - m.Stop) * 40, 0, v) -- (eased in at the end: TESSHIN covers 2 studs in one slow frame)
	end
	return v
end

function Moves.Ahead(root, face, foes)
	local best
	for _, f in ipairs(foes) do
		local r = f:FindFirstChild("HumanoidRootPart")
		if r and (f:GetAttribute("Health") or 1) > 0 and f:GetAttribute("Action") ~= "dodge" and math.abs(r.Position.Y - root.Position.Y) < 1.5 then
			local gap = (r.Position.X - root.Position.X) * face
			if gap >= 0 and (not best or gap < best) then
				best = gap
			end
		end
	end
	return best
end

local NONE = {}
function Moves.Kicks(name)
	local m = M[name]
	if not m then
		return NONE
	end
	if not m.Kicks then
		m.Kicks = m.Jump and { { m.Startup, m.Jump } } or NONE
	end
	return m.Kicks
end

return Moves
