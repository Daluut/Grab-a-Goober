--[[
	BOXES  (ReplicatedStorage.Duels.Boxes)   where a fighter can hit and be hit, taken from the drawn frame
	tools/duel_fighters_v2.py measures every frame: Hurt (the body, not the weapon) and, on the impact frame of
	an attack, Hit (what reaches past the body). They are kept in frame pixels in DuelSheet2; here they are
	flipped by Face and placed in the world. The server decides hits with them and the TRAINING overlay draws
	the very same boxes.

	A box is { L, R, B, T }: left, right, bottom, top in studs, measured from the fighter's feet.
	Boxes.Hurt(model, airborne) -> box        the body box of the frame it is showing now
	Boxes.Hit(fighterId, move name, face, skin) -> box    the move's reach. The drawn weapon decides it, held
	    within DuelConfig.Boxes.Give of the move's own Reach, so a stand-in frame can never make a move absurd
	Boxes.At(box, x, y) -> world box          Boxes.Overlap(a, b, slack) -> bool
	Boxes.Swept(hit, hurt, ax0, ay0, ax1, ay1, vx0, vy0, vx1, vy1, slack) -> bool
	    did they touch anywhere between two moments (a fast attack never passes through a body between checks)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))
local SpriteSet = require(script.Parent:WaitForChild("SpriteSet"))

local Boxes = {}
local B = DuelConfig.Boxes

local function place(set, px, face)
	local s = set.Pixel
	local l, r = (px[1] - set.CenterX) * s, (px[3] - set.CenterX) * s
	if face < 0 then
		l, r = -r, -l
	end
	return { L = l, R = r, B = math.max(0, (set.FootY + 1 - px[4]) * s), T = (set.FootY + 1 - px[2]) * s }
end

-- the frame a body is showing, near enough for its body box: attacks, guard, crouch, air and standing
local function frameOf(set, model, airborne)
	local act = model:GetAttribute("Action") or ""
	local age = math.max(0, DuelConfig.Now() - (model:GetAttribute("ActionAt") or 0))
	if act == "attack" then
		local move = model:GetAttribute("Move") or ""
		if DuelConfig.Moves[move] then
			return SpriteSet.MoveFrame(set, move, age)
		end
	end
	local name = "idleA"
	if act == "block" then
		name = model:GetAttribute("Crouch") and "crouch_block" or "block_hold"
	elseif airborne then
		name = "fall"
	elseif model:GetAttribute("Crouch") and act == "" then
		name = "crouch_idle"
	end
	local def, resolved = SpriteSet.Def(set, name)
	return def, SpriteSet.Index(def, age), resolved
end

function Boxes.Hurt(model, airborne)
	local set = SpriteSet.For(model:GetAttribute("FighterId") or 1, model:GetAttribute("Skin"))
	local box
	if set.Hurt then
		local def, i = frameOf(set, model, airborne)
		local cell = def.Frames[i]
		local px = type(cell) == "table" and set.Hurt[cell[1]] and set.Hurt[cell[1]][cell[2]]
		if px then
			local face = model:GetAttribute("Face") or 1
			box = place(set, px, def.Flip and -face or face)
			-- capes and wide stances never make one fighter much easier to hit than another
			box.L = math.clamp(box.L, -B.MaxHalf, -B.MinHalf)
			box.R = math.clamp(box.R, B.MinHalf, B.MaxHalf)
		end
	end
	box = box or { L = -B.Default[1], R = B.Default[1], B = 0, T = B.Default[2] }
	if model:GetAttribute("Crouch") and not airborne then
		box.T = math.min(box.T, B.CrouchTop)
	end
	return box
end

function Boxes.Hit(fighterId, name, face, skin)
	local m = DuelConfig.Moves[name]
	if type(name) == "table" then -- (one blow of an ultimate: only its own numbers)
		m = name
	end
	local reach = (m.Reach or 0) - B.Body -- (Reach counts from centre to centre; the body in front has its own box)
	local lo, hi = B.HitRows[1], B.HitRows[2]
	if type(name) == "string" then
		local set = SpriteSet.For(fighterId or 1, skin)
		local def = set.V == 2 and SpriteSet.MoveFrame(set, name, (m.Startup or 0) + (m.Active or 0) / 2) or nil
		if def and def.Hit then
			local px = place(set, def.Hit, 1)
			reach = math.clamp(px.R, reach - B.Give, reach + B.Give)
			lo, hi = math.min(px.B, lo), math.max(px.T, hi)
		end
	end
	if m.Rows then
		lo, hi = m.Rows[1], m.Rows[2]
	elseif m.Height and (m.Steps or type(name) == "table") then
		lo, hi = 0, math.max(hi, m.Height + 1)
	end
	local l, r = m.Both and -math.max(reach, 0.6) or -B.Back, math.max(reach, 0.6) -- (Both: a landing hits either side)
	if face < 0 then
		l, r = -r, -l
	end
	return { L = l, R = r, B = lo, T = hi }
end

function Boxes.At(box, x, y)
	return { L = box.L + x, R = box.R + x, B = box.B + y, T = box.T + y }
end

function Boxes.Overlap(a, b, slack)
	slack = slack or 0
	return a.L <= b.R + slack and b.L <= a.R + slack and a.B <= b.T + slack and b.B <= a.T + slack
end

function Boxes.Swept(hit, hurt, ax0, ay0, ax1, ay1, vx0, vy0, vx1, vy1, slack)
	-- the two bodies' movement relative to each other, walked in steps no longer than half a stud
	local dx0, dy0 = vx0 - ax0, vy0 - ay0
	local dx1, dy1 = vx1 - ax1, vy1 - ay1
	local n = math.clamp(math.ceil(math.max(math.abs(dx1 - dx0), math.abs(dy1 - dy0)) / 0.5), 1, 40)
	for i = 0, n do
		local t = i / n
		if Boxes.Overlap(hit, Boxes.At(hurt, dx0 + (dx1 - dx0) * t, dy0 + (dy1 - dy0) * t), slack) then
			return true
		end
	end
	return false
end

return Boxes
