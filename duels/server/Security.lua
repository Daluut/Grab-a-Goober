--[[
	SECURITY  (ServerScriptService.Duels.Security)   what the server checks before it believes a client
	SERVER AUTHORITY (who decides what):
	  The server decides: hits, damage, knockback strength, health, meter, cooldowns, rounds, results, coins,
	  purchases, what is equipped, which match a player is in and which fighter they are. Clients only ask.
	  The client decides: its own body's movement (it owns the physics of its root part so walking has no
	  lag). The server keeps that honest: on the plane, inside the walls, never below the stage, and never
	  faster than Security MaxSpeed (a faster move puts the body back where it was).
	  Clients never send amounts, positions, damage, health or prices.
	Every message passes Security.Allow (a per-player token bucket per message group) before its handler runs,
	and each handler checks its own arguments with the Validate helpers: right type, finite, whole where it
	must be, in range, one of a known set, strings short.

	Security.Allow(player, msg) -> bool     Security.Forget(player)     Security.Dropped(player) -> count
	Security.Group(msg) -> "Combat" | "Menu" | "Ui" | "Default"
	Validate.Int(v, lo, hi)  Validate.Num(v, lo, hi)  Validate.Str(v, max)  Validate.OneOf(v, set)  Validate.Dir(v)
	Security.Mover: Watch(model) Forget(model) Trust(model) Step(dt)   the speed check on player-moved bodies
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Security = {}
local S = DuelConfig.Security

local GROUPS = {
	Attack = "Combat", Heavy = "Combat", Special = "Combat", Ultimate = "Combat", Release = "Combat", Block = "Combat", Dodge = "Combat", Throw = "Combat", Burst = "Combat", Recover = "Combat", Crouch = "Combat",
	Queue = "Menu", QueueCpu = "Menu", PartyQueue = "Menu", Train = "Menu", VsCpu = "Menu", Arcade = "Menu", ArcadeNext = "Menu", Tutorial = "Menu",
	Leave = "Menu", Buy = "Menu", Equip = "Menu", SaveSettings = "Menu", GetProfile = "Menu", Rematch = "Menu", SeenTitle = "Menu",
	TutorialSkip = "Menu", SaveLoadout = "Menu", UseLoadout = "Menu", Emote = "Menu", SeasonClaim = "Menu", SeasonClaimAll = "Menu", PartnerMode = "Menu", PartnerLevel = "Menu", Reset = "Menu", TrainingOption = "Menu", TrainSwap = "Menu", Board = "Menu", BoardHide = "Menu", Reroll = "Menu",
	PartyCreate = "Menu", PartyJoin = "Menu", PartyLeave = "Menu", PartyInvite = "Menu", PartyAnswer = "Menu", PartyTeam = "Menu",
	PartyMode = "Menu", PartyPlan = "Menu", PartyFighter = "Menu", PartyKick = "Menu", PartyStart = "Menu", PartyMap = "Menu",
	Ui = "Ui", Admin = "Menu", Report = "Menu", Feedback = "Menu",
}

function Security.Group(msg)
	return GROUPS[msg] or "Default"
end

local buckets = {} -- [player] = { [group] = { Tokens, At } }
local dropped = {}

function Security.Allow(player, msg)
	if type(msg) ~= "string" or #msg > 32 then
		return false
	end
	local g = Security.Group(msg)
	local rate = S.Rates[g] or S.Rates.Default
	local pb = buckets[player]
	if not pb then
		pb = {}
		buckets[player] = pb
	end
	local now = os.clock()
	local b = pb[g]
	if not b then
		b = { Tokens = rate[2], At = now }
		pb[g] = b
	end
	b.Tokens = math.min(rate[2], b.Tokens + (now - b.At) * rate[1])
	b.At = now
	if b.Tokens < 1 then
		dropped[player] = (dropped[player] or 0) + 1
		return false
	end
	b.Tokens -= 1
	return true
end

function Security.Dropped(player)
	return dropped[player] or 0
end

function Security.Forget(player)
	buckets[player] = nil
	dropped[player] = nil
end

-- argument checks: each returns the value when it is good, otherwise nil
local Validate = {}
Security.Validate = Validate

local function finite(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Validate.Num(v, lo, hi)
	if not finite(v) or (lo and v < lo) or (hi and v > hi) then
		return nil
	end
	return v
end

function Validate.Int(v, lo, hi)
	if not Validate.Num(v, lo, hi) or v ~= math.floor(v) then
		return nil
	end
	return v
end

function Validate.Str(v, max)
	if type(v) ~= "string" or #v > (max or S.MaxStringLength) then
		return nil
	end
	return v
end

function Validate.OneOf(v, set)
	if type(v) == "string" and #v <= S.MaxStringLength and set[v] ~= nil then
		return v
	end
	return nil
end

function Validate.Dir(v)
	return (v == 1 or v == -1) and v or nil
end

function Validate.Fighter(v)
	return Validate.Int(v, 1, #DuelConfig.Roster)
end

-- a stage id from the Maps registry. training = true also allows the practice hall. "Random" -> a random
-- fight stage. Anything else -> nil (the caller then uses its default)
function Validate.Map(v, training)
	local Maps = require(game:GetService("ReplicatedStorage"):WaitForChild("Duels"):WaitForChild("Maps"))
	if v == "Random" then
		local list = Maps.List()
		return list[math.random(1, #list)].Id
	end
	if type(v) ~= "string" or #v > S.MaxStringLength or not Maps.Valid(v) then
		return nil
	end
	if Maps.Get(v).Training and not training then
		return nil
	end
	return v
end

-- MOVER: bodies a player's machine moves. Every body has an allowance of ground it may cover, refilled at MaxSpeed
-- studs a second and never more than Burst seconds of it; a move the allowance does not cover puts it back. A place
-- that is not a number (a broken or cheating machine) is never believed. Trust(model) after the server itself moves a body.
-- A body the server launched (attributes FastSpeed, FastUntil) may move that fast until FastUntil.
local Mover = {}
Security.Mover = Mover
local watched = {} -- [model] = { X, Y, Left }
Mover.Flags = 0

function Mover.Watch(model)
	watched[model] = false
end

function Mover.Forget(model)
	watched[model] = nil
end

-- grace (seconds, optional): the owner's machine still sends the old place for a moment after being moved, so
-- any place is taken until then
function Mover.Trust(model, grace)
	if watched[model] ~= nil then
		watched[model] = grace and { Until = os.clock() + grace } or false
	end
end

function Mover.Step(dt)
	local step = math.max(dt or 0, 1 / 60)
	for model, last in pairs(watched) do
		local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
		if not root then
			watched[model] = nil
		else
			local pos = root.Position
			local speed = S.MaxSpeed
			-- a launch or dash the server itself gave (FastSpeed / FastUntil): allowed while it lasts
			if (model:GetAttribute("FastUntil") or 0) > DuelConfig.Now() then
				speed = math.max(speed, model:GetAttribute("FastSpeed") or 0)
			end
			local full = speed * S.Burst
			local real = finite(pos.X) and finite(pos.Y) and finite(pos.Z)
			if not real then
				Mover.Flags += 1
				local x = last and last.X or model:GetAttribute("OriginX") or 0
				local y = last and last.Y or (model:GetAttribute("FloorY") or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight()
				root.CFrame = CFrame.new(x, y, 0)
				root.AssemblyLinearVelocity = Vector3.zero
			elseif last and last.Until then
				if os.clock() >= last.Until then
					watched[model] = false
				end
			elseif last then
				local moved = math.abs(pos.X - last.X)
				last.Left = math.min(full, last.Left + speed * step)
				if moved > last.Left then
					Mover.Flags += 1
					root.CFrame = CFrame.new(last.X, last.Y, 0)
					root.AssemblyLinearVelocity = Vector3.zero
				else
					last.X, last.Y, last.Left = pos.X, pos.Y, last.Left - moved
				end
			else
				watched[model] = { X = pos.X, Y = pos.Y, Left = full }
			end
		end
	end
end

return Security
