--[[
	KNOCKOUT PLAY  (StarterPlayerScripts.Duels.KnockoutPlay)   our own body's moves on a KNOCKOUT stage
	The server builds the stage (Arena: floor + "Platform" parts) and keeps score (lives, percent, ring-outs).
	This machine moves its own body, so the platform rules live here:
	  platforms   solid only while our feet are above them: jump up through, land on top
	  DOWN        on a platform: drop through it (DuelConfig.Knockout.Air.DropTime); in the air: FAST FALL
	  JUMP        in the air: the extra jump (Air.Jumps); with none left: the RECOVERY (Net "Recover"), the
	              fighter's Rise or an equal updraft, once per airtime (the server checks it)
	Everything here is off in a Duel (KnockoutPlay.Active() is false).

	KnockoutPlay.Active() -> bool
	KnockoutPlay.Pre(char, root, hum, grounded)   every frame before the fight logic (platforms, drop-through)
	KnockoutPlay.Air(char, root, hum, grounded, face) -> "jump" | "recover" | "fall" | nil   after the ground jump
	KnockoutPlay.State() -> { JumpsLeft, Recovered, DropUntil }   (HUD, tests)
]]
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Knockout = require(Duels:WaitForChild("Knockout"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local KnockoutPlay = {}
local K = DuelConfig.Knockout
local state = { JumpsLeft = K.Air.Jumps, Recovered = false, DropUntil = 0 }
local net

function KnockoutPlay.SetNet(n)
	net = n
end

function KnockoutPlay.Active()
	return MatchLink.Get("DuelRules") == "Knockout"
end

function KnockoutPlay.State()
	return state
end

local function stage()
	return Knockout.Stage(MatchLink.Get("MapId"))
end

local function footOf(root)
	return root.Position.Y - DuelConfig.RootHeight()
end

function KnockoutPlay.Pre(char, root, hum, grounded)
	if not KnockoutPlay.Active() then
		return
	end
	local now = DuelConfig.Now()
	local foot = footOf(root)
	if grounded and now >= state.DropUntil then
		state.JumpsLeft, state.Recovered = K.Air.Jumps, false
	end
	-- DOWN standing on a platform: fall through it
	local lx = root.Position.X - MatchLink.OriginX()
	if grounded and Knockout.PlatformAt(stage(), lx, foot) and Input.Take("Down", 0.12) then
		state.DropUntil = now + K.Air.DropTime
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -8, 0)
	end
	local folder = MatchLink.Folder()
	local arena = folder and folder:FindFirstChild("DuelArena")
	if arena then
		local dropping = now < state.DropUntil
		for _, p in ipairs(arena:GetChildren()) do
			if p.Name == "Platform" then
				local solid = not dropping and foot >= (p:GetAttribute("Top") or 0) - 0.15
				if p.CanCollide ~= solid then
					p.CanCollide = solid
				end
			end
		end
	end
end

function KnockoutPlay.Air(char, root, hum, grounded, face)
	if grounded or not KnockoutPlay.Active() then
		return nil
	end
	local v = root.AssemblyLinearVelocity
	if Input.TakeJump(0.1) then
		if state.JumpsLeft > 0 then
			state.JumpsLeft -= 1
			root.AssemblyLinearVelocity = Vector3.new(v.X, DuelConfig.JumpPower() * 0.95, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			UISound.Play("Jump")
			return "jump"
		elseif not state.Recovered then
			state.Recovered = true
			local f = Input.Move() ~= 0 and Input.Move() or face or 1
			root.AssemblyLinearVelocity = Vector3.new(f * K.Recover.Drift, K.Recover.Up, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			UISound.Play("Dash")
			if net then
				net:FireServer("Recover", f)
			end
			return "recover"
		end
	end
	-- DOWN while falling (or at the top of a jump): fall fast
	if v.Y <= 4 and Input.Take("Down", 0.12) then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -K.Air.FastFall, 0)
		return "fall"
	end
	return nil
end

return KnockoutPlay
