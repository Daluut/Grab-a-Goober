--[[
	ENTRANCE  (StarterPlayerScripts.Duels.Entrance)
	Each fighter's arrival as a match opens (DuelConfig.Entrances: a drop from the sky, a step through an unseen
	door, a sprint and a skid ...), told with their own animations on their sprite. Only the drawing moves: the
	body already stands on its mark, so nothing about the fight changes. FighterView asks every frame:

	A fighter with a drawn entrance (the "intro" animation in their own set) plays that instead, on their mark.

	local pose = Entrance.For(model, set)   nil, or { Anim, T, X, Y, A, W, H, Dark, Shown }
	Entrance.Pose(name, t)             the same for a fighter name at t seconds into their entrance (tests, menus)
	Entrance.Length(name)              how long a fighter's entrance runs
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local Entrance = {}
local E = DuelConfig.Entrances
local CHANNELS = { "X", "Y", "A", "W", "H", "Dark" }

local EASE = {
	Linear = function(p)
		return p
	end,
	In = function(p)
		return p * p
	end,
	Out = function(p)
		return 1 - (1 - p) * (1 - p)
	end,
	InOut = function(p)
		return p < 0.5 and 2 * p * p or 1 - 2 * (1 - p) * (1 - p)
	end,
}

function Entrance.Of(name)
	return E[name]
end

function Entrance.Length(name)
	local e = E[name]
	local len = 0
	for _, st in ipairs(e and e.Steps or {}) do
		len += st.Dur
	end
	return len
end

-- the pose t seconds into a fighter's entrance: before it starts, held at its first step's start (unseen, off
-- stage ...); nil once it is over (the fighter fights as normal)
function Entrance.Pose(name, t)
	local e = E[name]
	if not e or not e.Steps or #e.Steps == 0 then
		return nil
	end
	local cur = table.clone(E.Start)
	t = math.max(t, 0)
	local at = 0
	for _, st in ipairs(e.Steps) do
		for _, c in ipairs(CHANNELS) do -- a step starts where the last ended (or at its own From)
			if st.From and st.From[c] ~= nil then
				cur[c] = st.From[c]
			end
		end
		if t < at + st.Dur then
			local p = st.Dur > 0 and (t - at) / st.Dur or 1
			local k = (EASE[st.Ease or "Linear"] or EASE.Linear)(p)
			local pose = { Anim = st.Anim, T = (t - at) * (st.Rate or 1) }
			for _, c in ipairs(CHANNELS) do
				local to = st.To and st.To[c]
				pose[c] = to ~= nil and cur[c] + (to - cur[c]) * k or cur[c]
			end
			if st.Arc then -- a hop over the step (the steps' own Y still applies)
				pose.Y += 4 * st.Arc * p * (1 - p)
			end
			pose.Shown = true
			if st.Flicker then -- blinks in: more often there as the step goes on (a broken signal)
				local n = math.floor((t - at) * st.Flicker)
				pose.Shown = ((n * 7919) % 10) / 10 < 0.2 + 0.8 * p
			end
			return pose
		end
		for _, c in ipairs(CHANNELS) do
			if st.To and st.To[c] ~= nil then
				cur[c] = st.To[c]
			end
		end
		at += st.Dur
	end
	return nil
end

-- seconds into a body's entrance in our match: round 1's intro, after the versus screen (slot 2 and 4 a beat
-- after 1 and 3); nil outside it
function Entrance.Clock(model)
	if not MatchLink.Mine(model) then
		return nil
	end
	local f = MatchLink.Folder()
	if not f or f:GetAttribute("DuelPhase") ~= "intro" or (f:GetAttribute("DuelRound") or 1) ~= 1 then
		return nil
	end
	local R = DuelConfig.Rounds
	local t = DuelConfig.Now() - (f:GetAttribute("DuelPhaseAt") or 0) - R.VersusTime
	if t >= R.EntranceTime then
		return nil
	end
	local slot = model:GetAttribute("Slot") or 1
	return t - (slot % 2 == 0 and (E.Stagger or 0) or 0)
end

-- the drawn entrance, if this set has one (never longer than the time there is)
function Entrance.Drawn(set, t, name)
	local def = set and set.Anims.intro
	if not def or t >= SpriteSet.Length(def) then
		return nil
	end
	local pose = table.clone(E.Start)
	pose.Anim, pose.T, pose.Shown = "intro", math.max(t, 0), true
	local fly = E[name] and E[name].Fly -- (one who comes from above: AUREL)
	for i = 2, fly and #fly or 0 do
		local a, b = fly[i - 1], fly[i]
		if pose.T < b[1] then
			local k = (pose.T - a[1]) / (b[1] - a[1])
			pose.X, pose.Y = a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
			break
		end
	end
	return pose
end

function Entrance.For(model, set)
	local t = Entrance.Clock(model)
	if not t then
		return nil
	end
	local r = DuelConfig.Roster[model:GetAttribute("FighterId") or 0]
	if set and set.Anims.intro then
		return Entrance.Drawn(set, t, r and r.Name)
	end
	return r and Entrance.Pose(r.Name, t) or nil
end

return Entrance
