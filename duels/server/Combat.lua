--[[
	COMBAT  (ServerScriptService.Duels.Combat)   phase B: attack, block, dodge, damage
	The server decides everything: a client only asks, with Net "Attack" (face), "Block" (on) and "Dodge" (dir).
	Each request is checked (alive, not stunned, not mid-action, cooldowns, argument types) before it happens,
	and the hit itself is tested here at the impact frame against where the bodies are on the server.

	What every client sees is written on the fighter's model:
	  Health     0 .. MaxHealth
	  Action     "" | "attack" | "block" | "dodge" | "hurt" | "ko" | "victory"
	  ActionAt   DuelConfig.Now() when it started (animations play from this, so every screen agrees)
	  Face       1 right / -1 left (the way the action points)
	  ActionDir  dodge direction
	Knockback is sent to the victim's own machine (Net "Knock", vx, vy, stun), which owns its body's physics.
	A fighter with no player (the training partner) is pushed here instead.

	Combat.Init(net, hooks)   hooks.Opponent(model) -> model?, hooks.PlayerOf(model) -> player?,
	                          hooks.Ko(loser, winner) (the server resets the pair after KoTime)
	Combat.Setup(model)       full health, no action
	Combat.Attack(model, face) / Combat.Block(model, on) / Combat.Dodge(model, dir)   -> true if it happened
	Combat.Busy(model) -> bool   Combat.Free(model) -> forget a model
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy = t, NextDodge = t, Invuln = t, Push = { vx, until } }

local function st(model)
	local s = state[model]
	if not s then
		s = { Busy = 0, NextDodge = 0, Invuln = 0 }
		state[model] = s
	end
	return s
end

local function setAction(model, action, face, dir)
	model:SetAttribute("Action", action)
	model:SetAttribute("ActionAt", DuelConfig.Now())
	if face then
		model:SetAttribute("Face", face)
	end
	if dir then
		model:SetAttribute("ActionDir", dir)
	end
end

local function alive(model)
	return model.Parent ~= nil and (model:GetAttribute("Health") or 0) > 0 and model:GetAttribute("Action") ~= "ko"
end

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

function Combat.Init(remote, h)
	net, hooks = remote, h
end

function Combat.Setup(model)
	state[model] = nil
	model:SetAttribute("Health", C.MaxHealth)
	model:SetAttribute("MaxHealth", C.MaxHealth)
	setAction(model, "")
end

function Combat.Free(model)
	state[model] = nil
end

function Combat.Busy(model)
	return os.clock() < st(model).Busy or not alive(model)
end

-- push a body: its owner's machine moves it (no lag for them); the server moves player-less bodies itself
local function knock(model, vx, vy, stun)
	local p = hooks.PlayerOf(model)
	if p then
		net:FireClient(p, "Knock", vx, vy, stun)
	else
		st(model).Push = { vx, os.clock() + stun }
		local root = rootOf(model)
		if root then
			root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
		end
	end
end

-- a training partner's current push, if any (its brain moves it with this instead of walking)
function Combat.Push(model)
	local p = st(model).Push
	if p and os.clock() < p[2] then
		return p[1]
	end
	return nil
end

local function hit(attacker, face, startedAt)
	if attacker:GetAttribute("Action") ~= "attack" or attacker:GetAttribute("ActionAt") ~= startedAt or not alive(attacker) then
		return -- interrupted (hit out of it, KO'd, left)
	end
	local victim = hooks.Opponent(attacker)
	local ra, rv = rootOf(attacker), victim and rootOf(victim)
	if not (ra and rv) or not alive(victim) then
		return
	end
	local A = C.Attack
	local dx = (rv.Position.X - ra.Position.X) * face
	if dx < -0.6 or dx > A.Reach or math.abs(rv.Position.Y - ra.Position.Y) > A.Height then
		return -- whiffed
	end
	local vs = st(victim)
	if os.clock() < vs.Invuln then
		return -- dodged through it
	end
	local now = os.clock()
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	-- blocking works facing the attacker (a block held with your back turned does nothing)
	if victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face then
		hp = math.max(hp - math.max(1, math.floor(A.Damage * C.Block.Chip + 0.5)), 0)
		victim:SetAttribute("Health", hp)
		victim:SetAttribute("BlockedAt", DuelConfig.Now()) -- clients flash the guard
		vs.Busy = now + C.Block.Stun
		if hp > 0 then
			knock(victim, face * C.Block.Push, 0, C.Block.Stun)
			return
		end
	else
		hp = math.max(hp - A.Damage, 0)
		victim:SetAttribute("Health", hp)
	end
	victim:SetAttribute("HitAt", DuelConfig.Now())
	if hp <= 0 then
		setAction(victim, "ko", -face)
		vs.Busy = math.huge
		knock(victim, face * A.KoKnock, 22, 0.5)
		local winner = attacker
		task.delay(C.VictoryDelay, function()
			if winner.Parent and alive(winner) then
				setAction(winner, "victory")
				st(winner).Busy = math.huge
			end
		end)
		hooks.Ko(victim, winner)
	else
		setAction(victim, "hurt", -face)
		vs.Busy = now + A.HitStun
		knock(victim, face * A.Knock, 0, A.HitStun)
	end
end

function Combat.Attack(model, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	if Combat.Busy(model) then
		return false
	end
	local s = st(model)
	s.Busy = os.clock() + DuelConfig.AttackTime()
	setAction(model, "attack", face)
	local startedAt = model:GetAttribute("ActionAt")
	task.delay(C.Attack.Startup, hit, model, face, startedAt)
	return true
end

function Combat.Block(model, on)
	if type(on) ~= "boolean" then
		return false
	end
	if not on then
		if model:GetAttribute("Action") == "block" then
			setAction(model, "")
		end
		return true
	end
	if Combat.Busy(model) or model:GetAttribute("Action") == "block" then
		return false
	end
	-- block toward the opponent
	local opp = hooks.Opponent(model)
	local ra, ro = rootOf(model), opp and rootOf(opp)
	local face = (ra and ro) and (ro.Position.X >= ra.Position.X and 1 or -1) or model:GetAttribute("Face") or 1
	setAction(model, "block", face)
	return true
end

function Combat.Dodge(model, dir)
	if dir ~= 1 and dir ~= -1 then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if Combat.Busy(model) or now < s.NextDodge then
		return false
	end
	local D = C.Dodge
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	setAction(model, "dodge", nil, dir)
	return true
end

-- the Action attribute of a finished timed action is cleared, so late joiners and the HUD see the truth
function Combat.Step()
	local now = os.clock()
	for model, s in pairs(state) do
		if not model.Parent then
			state[model] = nil
		else
			local a = model:GetAttribute("Action")
			if (a == "attack" or a == "dodge" or a == "hurt") and now >= s.Busy then
				setAction(model, "")
			end
		end
	end
end

return Combat
