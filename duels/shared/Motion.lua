--[[
	MOTION  (ReplicatedStorage.Duels.Motion)
	Pure rules shared by every client so all players see a fighter the same way, derived only from what
	replicates (position and velocity): grounded or not, which way it faces. (Which movement animation
	shows is Locomotion's job.)

	Motion.Grounded(feetY, vy, floorY)             -> bool   (floorY: this match's floor; none = the usual one)
	Motion.Facing(x, vx, opponentX, current)       -> 1 (right) or -1 (left)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))
local Motion = {}

local WALK_V = 0.6 -- slower than this on the ground reads as standing still

function Motion.Grounded(feetY, vy, floorY)
	return feetY <= (floorY or DuelConfig.Arena.FloorY) + 0.15 and math.abs(vy) < 2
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
