--[[
	FAIR  (ServerScriptService.Duels.Fair)   leaving, being away and dodging in the four online modes
	Rules and numbers: Duels.FairConfig. Only things the server can measure count, and only in online matches.
	  LEAVE   out of a running match: a loss, no rewards, -10, and a queue cooldown that grows inside a day. A
	          ranked disconnect costs the same, but it is all given back if they return in time (Undo)
	  AWAY    20 s without any input in a round: a warning. 40 s: taken out (-8, the same loss and cooldown).
	          Two whole rounds without one input: the same
	  DODGE   leaving a match that was just found (or its versus screen, casual): -5; the third in 30 minutes
	          counts as leaving
	Nothing is ever charged when the server itself is closing.

	Fair.Of(player) -> record | nil     Fair.Block(player, mode) -> nil | why     Fair.Pool(player) -> "" | "Low"
	Fair.Left(player, mode, why, undo)   why "leave" | "afk"     Fair.Returned(player)     Fair.Join(player)
	Fair.Dodged(player, mode)     Fair.Finished(player)     Fair.Input(player)
	Fair.Start(inst)  Fair.Step(dt, instances)  Fair.Log(userId) -> their last match's short log (for reports)
	Init(net, { Kick(player), Lost(player, mode), Snapshot(player, mode), Restore(player, snap) })   (the last three: Duels.Ranks)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local F = require(RS.Duels:WaitForChild("FairConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Fair = { Now = os.time }
local net, hooks
local track = {} -- [player] = { Idle, Acted, Still, X, Warned, Row }
local logs = {} -- [userId] = the last match they were in
local back = {} -- players who came back before their profile had loaded

function Fair.Of(player)
	local d = Profile.Get(player)
	return d and d.Fair
end

function Fair.Block(player, mode)
	local rec = Fair.Of(player)
	return rec and F.Block(rec, mode, Fair.Now()) or nil
end

function Fair.Pool(player)
	local rec = Fair.Of(player)
	return rec and rec.Score < F.LowScore and "Low" or ""
end

local function score(rec, by)
	rec.Score = math.clamp(rec.Score + by, 0, 100)
end

local function charge(rec, mode)
	local now, g = Fair.Now(), F.Group(mode)
	local wait = F.Cooldown(rec, g, now)
	rec.Until[g] = math.max(rec.Until[g], now + wait)
	table.insert(rec.Leaves, { T = now, G = g })
	while #rec.Leaves > 12 do
		table.remove(rec.Leaves, 1)
	end
	return wait
end

-- a running match left. undo: a ranked disconnect that may still come back (everything is put back then)
function Fair.Left(player, mode, why, undo)
	local d = Profile.Get(player)
	if not d then
		return 0
	end
	local rec = d.Fair
	local st = d.Prog.Stats
	if undo then
		rec.Undo = nil
		rec.Undo = { At = Fair.Now(), Fair = F.Clean(rec), Losses = d.Losses, Streak = st.Streak, OnlineStreak = st.OnlineStreak, Rank = hooks.Snapshot and hooks.Snapshot(player, mode) or nil }
	end
	score(rec, why == "afk" and F.Afk or F.Leave)
	local wait = charge(rec, mode)
	d.Losses += 1
	st.Streak, st.OnlineStreak = 0, 0
	if hooks.Lost then
		hooks.Lost(player, mode)
	end
	Profile.Changed(player)
	return wait
end

local function giveBack(player)
	local d = Profile.Get(player)
	local u = d and d.Fair.Undo
	if not u then
		return
	end
	d.Fair = F.Clean(u.Fair)
	d.Losses = tonumber(u.Losses) or d.Losses
	d.Prog.Stats.Streak = tonumber(u.Streak) or 0
	d.Prog.Stats.OnlineStreak = tonumber(u.OnlineStreak) or 0
	if u.Rank and hooks.Restore then
		hooks.Restore(player, u.Rank)
	end
	Profile.Changed(player)
end

-- back in their seat in time: as if nothing had happened
function Fair.Returned(player)
	if Profile.Get(player) then
		giveBack(player)
	else
		back[player] = true
	end
end

-- their profile has loaded
function Fair.Join(player)
	if back[player] then
		back[player] = nil
		giveBack(player)
	else
		local rec = Fair.Of(player)
		if rec and rec.Undo and Fair.Now() - rec.Undo.At > 600 then
			rec.Undo = nil -- long over: it stands
		end
	end
end

function Fair.Dodged(player, mode)
	local rec = Fair.Of(player)
	if not rec then
		return
	end
	local now = Fair.Now()
	score(rec, F.Dodge)
	table.insert(rec.Dodges, now)
	local n = 0
	for _, t in ipairs(rec.Dodges) do
		n += now - t < F.DodgeWindow and 1 or 0
	end
	if n >= F.DodgeMax then
		charge(rec, mode)
	end
	rec.Dodges = F.Clean(rec).Dodges
	Profile.Changed(player)
end

function Fair.Finished(player)
	local rec = Fair.Of(player)
	if rec then
		score(rec, F.Finish)
		rec.Undo = nil
		Profile.Changed(player)
	end
end

-- ===== the match: input, warnings and the short log =====
function Fair.Input(player)
	local t = track[player]
	if t then
		t.Idle, t.Acted = 0, true
		t.Row.Inputs += 1
		if t.Warned then
			t.Warned = false
			player:SetAttribute("AfkAt", 0)
		end
	end
end

function Fair.Forget(player)
	track[player], back[player] = nil, nil
	player:SetAttribute("AfkAt", 0)
end

-- an online match begins: who is in it (also what the REPORT window lists)
function Fair.Start(inst)
	local log = { Id = game.JobId .. "/" .. inst.Id, Mode = inst.Mode and inst.Mode.Id or inst.Kind, At = Fair.Now(), Players = {} }
	inst.Log = log
	for id, l in pairs(logs) do -- (old matches of people long gone)
		if Fair.Now() - l.At > 3600 then
			logs[id] = nil
		end
	end
	local people = {}
	for slot = 1, inst.Size or 2 do
		local p = inst.Slots[slot]
		if p and typeof(p) ~= "table" then
			local row = { Id = p.UserId, Name = p.DisplayName, Side = DuelConfig.TeamOf(slot), Inputs = 0, Seconds = 0, Afk = 0, Still = 0, Damage = 0, Left = false }
			table.insert(log.Players, row)
			table.insert(people, { Id = p.UserId, Name = p.DisplayName, Side = row.Side })
			logs[p.UserId] = log
			track[p] = { Idle = 0, Acted = false, Row = row, Seconds = 0, Still = 0 }
			p:SetAttribute("AfkAt", 0)
		end
	end
	for p, t in pairs(track) do
		if logs[p.UserId] == log and t.Row then
			net:FireClient(p, "People", { Match = log.Id, List = people })
		end
	end
end

-- back in their seat (a new Player object): watched again, on the line they had in the match's log
function Fair.Watch(inst, player)
	for _, row in ipairs(inst.Log and inst.Log.Players or {}) do
		if row.Id == player.UserId then
			logs[player.UserId] = inst.Log
			track[player] = { Idle = 0, Acted = false, Row = row, Seconds = 0, Still = row.Still or 0 }
			player:SetAttribute("AfkAt", 0)
		end
	end
end

function Fair.Log(userId)
	return logs[userId]
end

function Fair.Hit(player, amount)
	local t = track[player]
	if t and type(amount) == "number" then
		t.Row.Damage += math.floor(amount)
	end
end

local function away(player, inst)
	local t = track[player]
	t.Row.Afk += 1
	hooks.Kick(player, inst)
end

local function one(player, t, inst, dt)
	local m = player.Character
	local r = m and m:FindFirstChild("HumanoidRootPart")
	local phase = inst.Match:Phase()
	if phase ~= "fight" then
		if t.Fighting and phase == "ko" then -- the round is over: did they do anything in it?
			if not t.Acted and t.Seconds >= F.StillRound then
				t.Still += 1
				t.Row.Still = t.Still
				if t.Still >= F.StillMax then
					away(player, inst)
					return
				end
			end
		end
		t.Fighting, t.Acted, t.Idle, t.Seconds = false, false, 0, 0
		if t.Warned then
			t.Warned = false
			player:SetAttribute("AfkAt", 0)
		end
		return
	end
	t.Fighting = true
	if not (r and inst.Match:CanAct()) or (m:GetAttribute("Health") or 0) <= 0 then
		return -- held, or down while a teammate fights on
	end
	t.Seconds += dt
	t.Row.Seconds += dt
	-- walking and jumping are not messages: a body that moves on its own is input too
	local x, y, act = r.Position.X, r.Position.Y, m:GetAttribute("Action") or ""
	if t.X and act ~= "hurt" and act ~= "thrown" and act ~= "ko" and (math.abs(x - t.X) > 0.4 or math.abs(y - t.Y) > 0.4) and not t.Pushed then
		Fair.Input(player)
	end
	t.Pushed = act == "hurt" or act == "thrown"
	t.X, t.Y = x, y
	t.Idle += dt
	if t.Idle >= F.AfkKick then
		away(player, inst)
	elseif t.Idle >= F.AfkWarn and not t.Warned then
		t.Warned = true
		t.Row.Afk += 1
		player:SetAttribute("AfkAt", DuelConfig.Now() + F.AfkKick - t.Idle)
	end
end

local acc = 0
function Fair.Step(dt, of)
	acc += dt
	if acc < 0.25 then
		return
	end
	dt, acc = acc, 0
	for player, t in pairs(table.clone(track)) do
		local inst = of(player)
		if inst and inst.Log and player.Parent then
			one(player, t, inst, dt)
		elseif not inst then
			track[player] = nil
			player:SetAttribute("AfkAt", 0)
		end
	end
end

function Fair.Init(remote, h)
	net, hooks = remote, h or {}
end

return Fair
