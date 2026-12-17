--[[
	MOTION  (ReplicatedStorage.Duels.Motion)
	Pure rules shared by every client so all players see a fighter the same way, derived only from what
	replicates (position and velocity): grounded or not, which animation state, which way it faces.

	Motion.Grounded(feetY, vy)                     -> bool
	Motion.State(prev, grounded, vx, vy, now)      -> state table { Name, Since, LandUntil }
	Motion.Facing(x, vx, opponentX, current)       -> 1 (right) or -1 (left)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))
local Motion = {}

local WALK_V = 0.6 -- slower than this on the ground reads as standing still

function Motion.Grounded(feetY, vy)
	return feetY <= DuelConfig.Arena.FloorY + 0.15 and math.abs(vy) < 2
end

-- states: idle, walk, jump (rising), fall, land (a short squat after touching down)
function Motion.State(prev, grounded, vx, vy, now)
	prev = prev or { Name = "idle", Since = now }
	local name
	if not grounded then
		name = vy > 0 and "jump" or "fall"
		if prev.Name == "jump" and vy > -2 then
			name = "jump" -- hold the rise pose through the apex
		end
	elseif prev.Name == "jump" or prev.Name == "fall" then
		return { Name = "land", Since = now, LandUntil = now + DuelConfig.LandTime }
	elseif prev.Name == "land" and now < (prev.LandUntil or 0) then
		return prev
	else
		name = math.abs(vx) > WALK_V and "walk" or "idle"
	end
	if name == prev.Name then
		return prev
	end
	return { Name = name, Since = now }
end

-- face the opponent when there is one (fighting-game rule), otherwise the way you are moving
function Motion.Facing(x, vx, opponentX, current)
	-- moving: face the way you move (the user's call: no moonwalking away)
	if math.abs(vx) > WALK_V then
		return vx > 0 and 1 or -1
	end
	-- standing: turn to the opponent
	if opponentX and math.abs(opponentX - x) > 0.25 then
		return opponentX > x and 1 or -1
	end
	return current or 1
end

return Motion
