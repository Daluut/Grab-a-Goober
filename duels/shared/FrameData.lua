--[[
	FRAME DATA  (ReplicatedStorage.Duels.FrameData)   the numbers TRAINING shows for each move
	Worked out from DuelConfig.Moves (never typed in by hand), in frames at 60 per second:
	  Startup   frames before the hit can land        Active   frames the hit can land in
	  Recovery  frames after, before you can act       Total
	  OnHit     your advantage if it hits at its first active frame (victim's hitstun minus what you still
	            have left of the move); + means you act first
	  OnBlock   the same when it is blocked (DuelConfig.Combat.Block.Stun)
	FrameData.Of(name) -> table | nil     FrameData.Text(name) -> "STARTUP 5  ACTIVE 4  ..." | ""
	FrameData.Sign(n) -> "+3" | "-7" | "0"
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local FrameData = {}
local FPS = 60

local function f(t)
	return math.floor((t or 0) * FPS + 0.5)
end

function FrameData.Of(name)
	local m = type(name) == "string" and DuelConfig.Moves[name]
	if not m then
		return nil
	end
	local left = m.Active + m.Recovery -- still to play once the first active frame connects
	local damage = m.Damage
	if m.Hits then
		damage = m.Damage * (m.Hits - 1) + (m.FinalDamage or m.Damage)
	end
	local shot, startup = m.Shot ~= nil, m.Startup
	if m.Steps and m.Steps[1] then -- an ability or ultimate: its first blow (or shot / cast) is its startup; Damage already adds them up
		startup = m.Steps[1].At
		for _, step in ipairs(m.Steps) do -- (a blink before the blow is not the blow)
			if not step.Blink then
				startup = step.At
				break
			end
		end
		for _, step in ipairs(m.Steps) do
			shot = shot or step.Shot ~= nil
		end
	end
	return {
		Name = name,
		Startup = f(startup),
		Active = f(m.Active),
		Recovery = f(m.Recovery),
		Total = f(m.Startup) + f(m.Active) + f(m.Recovery),
		OnHit = f(m.HitStun) - f(left),
		OnBlock = f(DuelConfig.Combat.Block.Stun) - f(left),
		Damage = damage,
		Reach = m.Reach,
		Projectile = shot,
	}
end

function FrameData.Sign(n)
	if n > 0 then
		return "+" .. n
	end
	return tostring(n)
end

function FrameData.Text(name)
	local d = FrameData.Of(name)
	if not d then
		return ""
	end
	return string.format("STARTUP %d   ACTIVE %d   RECOVERY %d\nON HIT %s   ON BLOCK %s   DAMAGE %d",
		d.Startup, d.Active, d.Recovery, FrameData.Sign(d.OnHit), FrameData.Sign(d.OnBlock), d.Damage)
end

return FrameData
