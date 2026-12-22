--[[
	MOVE FX  (StarterPlayerScripts.Duels.MoveFx)   what the floor and the air do when a fighter moves
	Dust behind a dash and three afterimages, dust at a jump, a ring at a landing (a heavy fighter coming down hard cracks
	the floor), and the weapon's trail: every swing in the fighter's own trail style and colour with its motes. All from
	FxConfig (Move, Trails, Fighters); all drawn from FxPool.

	MoveFx.New() -> state   MoveFx.Step(model, state, pos, view, now, shake)   MoveFx.Swing(model, pos, def, color)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local FxPool = require(script.Parent:WaitForChild("FxPool"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MoveFx = {}
local M = FxConfig.Move
local P = DuelConfig.Pixel
local rng = Random.new()

function MoveFx.New()
	return { Ground = true, Dash = 0, Fall = 0 }
end

local function fighter(model)
	local r = DuelConfig.Roster[model:GetAttribute("FighterId") or 1]
	return r and FxConfig.Fighters[r.Name] or {}, r
end

-- a flipbook standing on the floor (its bottom row is the feet)
function MoveFx.Floor(x, y, def, color, mirror)
	local s = PixelFx.Shapes[def[1]]
	FxPool.Play(Vector3.new(x, y + (s.Foot or 0) * (s.Zoom or 1) * P * def[2], 0), def[1], color or M.Dust, { Mirror = mirror, Scale = def[2], Fps = def[3] })
end
function MoveFx.Crack(x, y)
	local c = M.Crack
	FxPool.Play(Vector3.new(x, y + 1.5, 0), c[1], c[2], { Scale = c[3], Fps = c[4] })
end

function MoveFx.Swing(model, pos, def, color)
	local me, r = fighter(model)
	local face = model:GetAttribute("Face") or 1
	local at = pos + Vector3.new(face * def[2], def[3], 0)
	color = color or (r and r.Accent) or DuelConfig.Ui.Paper
	FxPool.Play(at, PixelFx.Trail(def[1], me.Trail), color, { Mirror = face < 0, Fps = 24 })
	local mote = me.Mote
	for _ = 1, mote and mote[2] or 0 do
		FxPool.Bit(at + Vector3.new(face * rng:NextNumber(0.2, 1.3), rng:NextNumber(-1, 1), 0), 2, mote[1], face * rng:NextNumber(2, 7), rng:NextNumber(-1, 4), mote[3], rng:NextNumber(0.25, 0.45))
	end
end

function MoveFx.Step(model, s, pos, view, now, shake)
	local me, r = fighter(model)
	local v = model.HumanoidRootPart.AssemblyLinearVelocity
	local feet = pos.Y - DuelConfig.RootHeight()
	local floorY = DuelConfig.Arena.FloorY
	-- standing on something: the floor, or a Knockout platform (not falling and not rising)
	local grounded = feet <= floorY + 0.15 or (model:GetAttribute("Rules") == "Knockout" and math.abs(v.Y) < 0.5)
	if grounded and not s.Ground then
		if s.Fall < -M.LandFrom then
			local hard = me.Heavy and s.Fall < -M.HardFrom
			MoveFx.Floor(pos.X, feet, hard and M.HardLand or M.Land)
			UISound.Play(hard and "LandHeavy" or "Land")
			if hard then
				MoveFx.Crack(pos.X, feet)
				shake(M.CrackShake, 0.15)
			end
		end
	elseif s.Ground and not grounded and v.Y > 10 and model:GetAttribute("Action") ~= "hurt" then
		MoveFx.Floor(pos.X, math.max(feet - v.Y / 60, floorY), M.Jump)
		if model ~= Players.LocalPlayer.Character then -- (our own jump sounds the moment the key is pressed: Main)
			UISound.Play("Jump")
		end
	end
	s.Fall = grounded and 0 or v.Y
	s.Ground = grounded
	-- a dash: dust behind it, then the afterimages
	local at = model:GetAttribute("Action") == "dodge" and model:GetAttribute("ActionAt") or 0
	if at > s.Dash + 0.2 then -- (our own is shown at once, and again when the server's time for it arrives: once is enough)
		s.Dash = at
		local way = model:GetAttribute("ActionDir") or model:GetAttribute("Face") or 1
		UISound.Play("Dash")
		if grounded then
			MoveFx.Floor(pos.X - way * 0.6, feet, M.Dash, nil, way < 0)
		end
		s.Ghosts, s.GhostAt = M.Ghost.Count, now
	end
	if (s.Ghosts or 0) > 0 and now >= s.GhostAt then
		s.Ghosts -= 1
		s.GhostAt = now + M.Ghost.Every
		if view then
			FxPool.Ghost(view, r and r.Accent or DuelConfig.Ui.Cyan, M.Ghost.Life, M.Ghost.Clear)
		end
	end
end

return MoveFx
