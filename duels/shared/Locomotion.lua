--[[
	LOCOMOTION  (ReplicatedStorage.Duels.Locomotion)   the movement state machine: which movement animation a body shows
	Pure rules worked out from what replicates (position, velocity, crouching), so every player sees a fighter
	move the same way. Attacks, hits and blocks are actions and always win over these; that is also how a small
	one-off (a landing, a turn, a skid) is interrupted the moment you press something.

	  ground   idle, lean (the first step), walk, run, run_stop (skid), turn, crouch_down, crouch_idle, crouch_up,
	           land (Weight "light" | "medium" | "heavy", by how fast you came down)
	  air      jump_start, rise, apex, fall

	Locomotion.Step(state | nil, now, { Grounded, Vx, Vy, Crouch, Face }) -> state
	  state = { Name, Since, Until?, Weight?, Phase, ... }; Phase counts walk / run cycles by DISTANCE covered (see
	  Stride), so feet never slide whatever the speed
	Locomotion.Stride(fighterId, name) -> studs one full walk or run cycle covers
	Locomotion.Time(state, now, length) -> seconds into the animation to show
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local Locomotion = {}
local L = DuelConfig.Locomotion

function Locomotion.Stride(fighterId, name)
	local ok, sheet = pcall(function()
		return require(script.Parent:WaitForChild("DuelSheet2"))
	end)
	local e = ok and sheet.Fighters[fighterId]
	local px = e and e.Stride
	local walk = px and px * DuelConfig.Pixel / (sheet.Ratio or 2) or L.Stride.Walk
	walk = math.clamp(walk, L.Stride.Min, L.Stride.Max)
	return name == "run" and walk * L.Stride.Run or walk
end

local AIR = { jump_start = true, rise = true, apex = true, fall = true }

local function go(st, name, now, len, weight)
	st.Name, st.Since, st.Until, st.Weight = name, now, len and now + len or nil, weight
	return st
end

function Locomotion.Step(st, now, i)
	if not st then
		st = { Name = "idle", Since = now, Phase = 0, Face = i.Face, FallV = 0, At = now }
	end
	local dt = math.clamp(now - st.At, 0, 0.1)
	st.At = now
	local speed = math.abs(i.Vx)
	local n = st.Name
	local busy = st.Until and now < st.Until
	if not i.Grounded then
		st.FallV = math.min(st.FallV or 0, i.Vy)
		st.Face = i.Face
		if not AIR[n] then
			st.FallV = math.min(0, i.Vy)
			if i.Vy > 2 then
				return go(st, "jump_start", now, L.JumpStart)
			end
			return go(st, "fall", now)
		end
		if n == "jump_start" and busy then
			return st
		end
		local want = i.Vy > L.ApexSpeed and "rise" or (i.Vy < -L.ApexSpeed and "fall" or "apex")
		if n == "fall" and want == "apex" then
			want = "fall" -- (already dropping: no flicker back to the apex pose)
		end
		return n == want and st or go(st, want, now)
	end
	if AIR[n] then -- touching down: how hard decides the squash
		local v = -(st.FallV or 0)
		local w = v >= L.Land.Heavy[1] and "heavy" or (v >= L.Land.Medium[1] and "medium" or "light")
		st.FallV = 0
		return go(st, "land", now, w == "heavy" and L.Land.Heavy[2] or (w == "medium" and L.Land.Medium[2] or L.Land.Light), w)
	end
	if n == "land" and busy and not (st.Weight == "light" and speed > L.WalkAt) then
		return st -- (a light landing is walked straight out of)
	end
	-- crouching
	if i.Crouch then
		if n ~= "crouch_down" and n ~= "crouch_idle" then
			return go(st, "crouch_down", now, L.CrouchTime)
		end
		if n == "crouch_down" and not busy then
			return go(st, "crouch_idle", now)
		end
		return st
	elseif n == "crouch_down" or n == "crouch_idle" then
		return go(st, "crouch_up", now, L.CrouchTime)
	elseif n == "crouch_up" and busy and speed <= L.WalkAt then
		return st
	end
	-- turning round: a short pose, then on with it
	if i.Face ~= st.Face then
		st.Face = i.Face
		return go(st, "turn", now, L.TurnTime)
	end
	if n == "turn" and busy then
		return st
	end
	if speed >= L.RunAt then
		st.Phase += speed * dt / Locomotion.Stride(i.Fighter, "run")
		return n == "run" and st or go(st, "run", now)
	end
	if speed > L.WalkAt then
		st.Phase += speed * dt / Locomotion.Stride(i.Fighter, "walk")
		if n == "run" or n == "run_stop" and busy then
			return n == "run_stop" and st or go(st, "walk", now)
		end
		if n == "lean" then
			return busy and st or go(st, "walk", now)
		end
		if n ~= "walk" then
			st.Phase = 0
			return go(st, "lean", now, L.LeanTime)
		end
		return st
	end
	if n == "run" then
		return go(st, "run_stop", now, L.StopTime)
	end
	if n == "run_stop" and busy then
		return st
	end
	return n == "idle" and st or go(st, "idle", now)
end

function Locomotion.Time(st, now, length)
	if st.Name == "walk" or st.Name == "run" then
		return st.Phase % 1 * length
	end
	if st.Until and length > 0 then -- one-offs always show all their frames, however short they are
		return math.clamp((now - st.Since) / (st.Until - st.Since), 0, 0.999) * length
	end
	return now - st.Since
end

return Locomotion
