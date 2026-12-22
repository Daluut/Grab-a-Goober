--[[
	HIT FX  (StarterPlayerScripts.Duels.HitFx)   what every kind of hit looks, sounds and feels like
	Reads the server's attributes on the fighters; the looks are FxConfig.Hits. One look per hit, by what it was:
	Counter (the attacker's CounterAt), Heavy (LastDamage from HeavyFrom), Light; Block (BlockedAt), Perfect (ParryAt),
	Grab (GrabbedAt). Drawn where the blow lands, between the two fighters.

	HitFx.New(model) -> state   HitFx.Step(model, state, pos, views, shake)   shake(pixels, seconds)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local FxPool = require(script.Parent:WaitForChild("FxPool"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local HitFx = {}
local rng = Random.new()
local WATCH = { "HitAt", "BlockedAt", "ParryAt", "GrabbedAt" }

function HitFx.New(model)
	local s = {}
	for _, a in ipairs(WATCH) do
		s[a] = model:GetAttribute(a) or 0
	end
	return s
end

-- repeated hits never sound the same twice: a small random pitch, a touch higher as a combo grows
function HitFx.Pitch(combo)
	return rng:NextNumber(0.94, 1.06) * (1 + math.min(combo or 0, 10) * 0.012)
end

-- who did it: the nearest fighter of the other side (their colour, or their hit-spark item)
function HitFx.Attacker(model, pos, views)
	local best, gap
	local team = DuelConfig.TeamOf(model:GetAttribute("Slot") or 1)
	for m in pairs(views) do
		local r = m ~= model and m:FindFirstChild("HumanoidRootPart")
		if r and DuelConfig.TeamOf(m:GetAttribute("Slot") or 2) ~= team then
			local d = math.abs(r.Position.X - pos.X)
			if not gap or d < gap then
				best, gap = m, d
			end
		end
	end
	return best
end
function HitFx.Color(attacker)
	if not attacker then
		return DuelConfig.Ui.Gold
	end
	local owner = Players:GetPlayerFromCharacter(attacker)
	local it = owner and DuelConfig.ShopById[owner:GetAttribute("Spark") or ""]
	if it and it.Kind == "Spark" and it.Color then
		return it.Color
	end
	local skin = DuelConfig.Cosmetics.SkinFx(DuelConfig.ShopById[attacker:GetAttribute("Skin") or ""], "Spark")
	if skin then
		return skin
	end
	local r = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 1]
	return r and r.Accent or DuelConfig.Ui.Gold
end

-- one hit's look at a point. side: where the attacker stands (1 = to the right)
function HitFx.Draw(kind, at, side, own, damage)
	local def = FxConfig.Hits[kind]
	for _, l in ipairs(def.Layers) do
		FxPool.Play(at, l[1], l[2] == "Own" and own or l[2], { Mirror = def.Mirror and side < 0, Scale = l[3], Fps = l[4] })
	end
	local first = def.Layers[1]
	local color = first[2] == "Own" and own or first[2]
	FxPool.Play(at, first[1] .. "Core", color, { Mirror = def.Mirror and side < 0, Fps = first[4], Front = true })
	for i = 1, def.Bits[1] do
		local a = rng:NextNumber(-1.2, 1.2) + (side > 0 and math.pi or 0) -- away from the attacker
		local v = rng:NextNumber(0.4, 1) * def.Bits[2]
		FxPool.Bit(at, rng:NextInteger(2, 3), i % 3 == 0 and Color3.new(1, 1, 1) or color, math.cos(a) * v, math.sin(a) * v + 5, 40, rng:NextNumber(0.2, 0.4))
	end
	if def.Text and (damage or 0) > 0 then
		FxPool.Number(at + Vector3.new(rng:NextNumber(-0.4, 0.4), FxConfig.Number.Up, 0), tostring(damage), def.Text.Color, def.Text.Scale)
	end
end

function HitFx.Step(model, s, pos, views, shake)
	local S = FxConfig.Shake
	local function changed(a)
		local at = model:GetAttribute(a) or 0
		if at > s[a] then
			s[a] = at
			return true
		end
		return false
	end
	local hit, blocked, parried, grabbed = changed("HitAt"), changed("BlockedAt"), changed("ParryAt"), changed("GrabbedAt")
	if not (hit or blocked or parried or grabbed) then
		return nil
	end
	local attacker = HitFx.Attacker(model, pos, views)
	local ax = attacker and attacker.HumanoidRootPart.Position.X or pos.X + (model:GetAttribute("Face") or 1)
	local side = ax >= pos.X and 1 or -1
	local reach = math.min(FxConfig.ContactAhead, math.max(math.abs(ax - pos.X) - 0.4, 0))
	local at = pos + Vector3.new(side * reach, (model:GetAttribute("HitLow") and hit) and -0.7 or 0.6, 0)
	local dmg = model:GetAttribute("LastDamage") or 0
	local own = HitFx.Color(attacker)
	local kind
	if grabbed then
		kind = "Grab"
		shake(2, S.Time)
	elseif parried then
		kind = "Perfect"
		shake(S.Block + 1, S.Time)
	elseif blocked then
		kind = "Block"
		shake(S.Block, 0.08)
	else
		local counter = attacker and (attacker:GetAttribute("CounterAt") or 0) >= (model:GetAttribute("HitAt") or 0) - 0.05
		kind = counter and "Counter" or dmg >= FxConfig.HeavyFrom and "Heavy" or "Light"
		shake(counter and S.Counter or math.clamp(math.floor(dmg * S.PerDamage + 0.5), S.Min, S.Max), S.Time + dmg * S.TimePer)
		if kind ~= "Light" then
			ArenaView.React("Heavy", pos.X)
		end
	end
	HitFx.Draw(kind, at, side, own, (hit or blocked) and dmg or 0)
	local combo = attacker and attacker:GetAttribute("Combo") or 0
	UISound.Play(FxConfig.Hits[kind].Sound, HitFx.Pitch(hit and combo or 0))
	-- the combo callouts (the words are in the HUD): their sound, higher each time, and a small fountain
	local call = hit and FxConfig.Combo[combo]
	if call and s.Call ~= combo then
		UISound.Play(call, 1 + FxConfig.Combo.Pitch * (combo / 5 - 1))
		for i = 1, FxConfig.Combo.Bits do
			FxPool.Bit(pos + Vector3.new(0, 2, 0), 2, i % 2 == 0 and DuelConfig.Ui.Gold or own, rng:NextNumber(-7, 7), rng:NextNumber(9, 16), 34, 0.5)
		end
	end
	s.Call = combo
	return kind
end

return HitFx
