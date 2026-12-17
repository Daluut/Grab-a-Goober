--[[
	SPARRING  (ServerScriptService.Duels.Sparring)   the TRAINING partner
	A CPU fighter for practising alone. It goes through the same Combat rules as a player (same requests,
	same checks), so whatever works on it works on a person. It walks in, swings when you are in reach,
	sometimes blocks when you swing, sometimes dodges back, and gets back up after a KO like anyone else.
	A real player who picks a fighter while it holds a slot takes its place.

	Sparring.Step(model, opponent, dt)   every Heartbeat while it is in the arena
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Combat = require(script.Parent:WaitForChild("Combat"))

local Sparring = {}
local brain = {} -- [model] = { NextSwing, BlockUntil, Think }
local rng = Random.new()

function Sparring.Step(model, opponent, dt)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	local b = brain[model]
	if not b then
		b = { NextSwing = os.clock() + 1, BlockUntil = 0, Think = 0 }
		brain[model] = b
	end
	local now = os.clock()
	local push = Combat.Push(model)
	local function drive(vx)
		local v = root.AssemblyLinearVelocity
		hum.WalkSpeed = math.max(math.abs(vx), 0.01)
		hum:Move(Vector3.new(vx > 0 and 1 or -1, 0, 0), false)
		root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
	end
	if push then
		drive(push)
		return
	end
	if model:GetAttribute("Action") == "dodge" then
		drive((model:GetAttribute("ActionDir") or 1) * DuelConfig.Combat.Dodge.Speed)
		return
	end
	hum.WalkSpeed = DuelConfig.Move.WalkSpeed
	local oroot = opponent and opponent:FindFirstChild("HumanoidRootPart")
	if not oroot or (opponent:GetAttribute("Health") or 0) <= 0 then
		hum:Move(Vector3.zero, false)
		if model:GetAttribute("Action") == "block" then
			Combat.Block(model, false)
		end
		return
	end
	local dx = oroot.Position.X - root.Position.X
	local face = dx >= 0 and 1 or -1
	local dist = math.abs(dx)
	local A = DuelConfig.Combat.Attack
	-- holding a block: keep it a moment, then let go
	if model:GetAttribute("Action") == "block" then
		hum:Move(Vector3.zero, false)
		if now >= b.BlockUntil then
			Combat.Block(model, false)
		end
		return
	end
	if Combat.Busy(model) then
		hum:Move(Vector3.zero, false)
		return
	end
	-- react to a swing in reach: block or slip back, not every time
	if opponent:GetAttribute("Action") == "attack" and dist < A.Reach + 1 and now >= b.Think then
		b.Think = now + 0.5
		local roll = rng:NextNumber()
		if roll < 0.4 then
			b.BlockUntil = now + 0.45
			Combat.Block(model, true)
			return
		elseif roll < 0.55 then
			Combat.Dodge(model, -face)
			return
		end
	end
	if dist > A.Reach * 0.8 then
		hum:Move(Vector3.new(face, 0, 0), false)
	else
		hum:Move(Vector3.zero, false)
		if now >= b.NextSwing then
			b.NextSwing = now + rng:NextNumber(0.7, 1.5)
			Combat.Attack(model, face)
		end
	end
	model:SetAttribute("Face", face)
end

function Sparring.Free(model)
	brain[model] = nil
end

return Sparring
