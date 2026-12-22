--[[
	KNOCKOUT  (ReplicatedStorage.Duels.Knockout)   the shapes and sums of the KNOCKOUT ruleset, shared by the
	server (lives, ring-outs, knockback) and the clients (platforms, HUD, camera). Numbers: DuelConfig.Knockout.
	Positions are local to a match instance (x measured from its OriginX); the floor top is DuelConfig.Arena.FloorY.

	Knockout.Stage(mapId) -> { HalfWidth, Platforms = { { X, Y, W } } }   the map's own, or the default stage
	Knockout.Ground(stage, x, footY) -> surface y | nil   what the feet at (x, footY) stand on (floor or platform)
	Knockout.PlatformAt(stage, x, footY) -> platform | nil   the platform (not the floor) under those feet
	Knockout.Out(stage, x, y) -> bool   past a blast line: a lost life
	Knockout.Scale(percent) -> knockback multiplier   Knockout.Launch(info, percent) -> vx, vy, flight seconds
	Knockout.Heat(percent) -> Color3 (white, gold, red)   Knockout.Recovery(fighterId) -> the recovery's name
	Knockout.Leader(lives1, lives2, pct1, pct2) -> 1 | 2 | 0   who leads at time (0 = level: sudden death)
	Knockout.Zoom(spanX, spanY, viewW, viewH, pixel) -> whole-number pixel scale that keeps both in view
]]
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Maps = require(Duels:WaitForChild("Maps"))

local Knockout = {}
local K = DuelConfig.Knockout
local FEET = 0.35 -- how close above a surface the feet must be to stand on it

function Knockout.Stage(mapId)
	local m = Maps.Valid(mapId) and Maps.Get(mapId) or nil
	return (m and m.Knockout) or K.Stage
end

function Knockout.PlatformAt(stage, x, footY)
	for _, p in ipairs(stage.Platforms or {}) do
		if math.abs(x - p.X) <= p.W / 2 + 0.5 and footY >= p.Y - FEET and footY <= p.Y + FEET then
			return p
		end
	end
	return nil
end

function Knockout.Ground(stage, x, footY)
	local floor = DuelConfig.Arena.FloorY
	if math.abs(x) <= stage.HalfWidth + 1 and footY >= floor - FEET and footY <= floor + FEET then
		return floor
	end
	local p = Knockout.PlatformAt(stage, x, footY)
	return p and p.Y or nil
end

function Knockout.Out(stage, x, y)
	local B = K.Blast
	return math.abs(x) > stage.HalfWidth + B.Side or y > B.Top or y < B.Bottom
end

function Knockout.Scale(percent)
	return math.min(K.MaxScale, 1 + math.max(percent or 0, 0) / K.Growth)
end

-- the push a hit gives at this damage: sideways speed, upward speed, and how long the flight lasts
function Knockout.Launch(info, percent)
	local s = Knockout.Scale(percent)
	local grow = s - 1
	local vx = (info.Knock or 0) * s
	local up = info.KnockUp or 0
	local vy = up < 0 and up * s or up * s + K.Lift * grow -- spikes drive down harder; everything else lifts
	local fly = (info.HitStun or 0.4) * (1 + grow * K.StunGrowth)
	if grow > 0.5 then
		fly = math.max(fly, K.MinFly)
	end
	return vx, vy, fly
end

function Knockout.Heat(percent)
	local h = K.Heat
	percent = math.max(percent or 0, 0)
	local function col(c)
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	for i = 1, #h - 1 do
		local a, b = h[i], h[i + 1]
		if percent <= b[1] then
			local t = (percent - a[1]) / (b[1] - a[1])
			return col(a[2]):Lerp(col(b[2]), math.clamp(t, 0, 1))
		end
	end
	return col(h[#h][2])
end

function Knockout.Recovery(fighterId)
	local f = DuelConfig.Roster[fighterId or 0]
	local kit = f and f.Kit
	if kit then
		for _, s in ipairs({ "S1", "S2" }) do
			if DuelConfig.Moves[kit[s]].Kind == "Rise" then
				return kit[s .. "Name"]
			end
		end
	end
	return K.RecoverName
end

function Knockout.Leader(l1, l2, p1, p2)
	if l1 ~= l2 then
		return l1 > l2 and 1 or 2
	end
	if math.abs((p1 or 0) - (p2 or 0)) > 1e-6 then
		return (p1 or 0) < (p2 or 0) and 1 or 2
	end
	return 0
end

function Knockout.Zoom(spanX, spanY, viewW, viewH, pixel)
	local C = K.Camera
	local best = C.MinScale
	for s = C.MaxScale, C.MinScale, -1 do
		local studsW = viewW / (s / pixel) -- (s screen pixels per art pixel; pixel studs per art pixel)
		local studsH = viewH / (s / pixel)
		if spanX + C.Margin * 2 <= studsW and spanY + C.Margin * 2 <= studsH then
			best = s
			break
		end
	end
	return best
end

return Knockout
