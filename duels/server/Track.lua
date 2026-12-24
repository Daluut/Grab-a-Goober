--[[
	TRACK  (ServerScriptService.Duels.Track)   what happens in the game, told to Duels.Analytics
	The game calls one function here where a thing really happens (a match starts, coins change, a receipt is paid);
	this module knows which funnel step, event or coin line that is. It changes nothing in the game and every way
	in is guarded: a fault here is reported once in Output and the game goes on.

	Track.Step(player, name, step, detail, sub)   one step of a funnel or a flow of AnalyticsConfig, counted once a
	    session and never backwards. Its first step begins a session (a new id); a later step with none open begins one.
	Track.Ui(player, t)   Net "Ui": what a player's screen may tell: { D = { Device, Input, height }, F = { { flow, step,
	    detail, more } }, B = { ["Screen/Button"] = n }, S = { [Screen] = n }, T = { [Screen] = seconds }, P = { fps, ping },
	    E = { { script, type } } }. Only the steps marked Client in AnalyticsConfig; never a win, a purchase or a reward.
	Everything else is named after what happened. Saved with the profile: AnalyticsConfig.Record.
]]
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Config = require(Duels:WaitForChild("AnalyticsConfig"))
local Modes = require(Duels:WaitForChild("Modes"))
local Rank = require(Duels:WaitForChild("RankConfig"))
local Progression = require(Duels:WaitForChild("Progression"))
local TutorialConfig = require(Duels:WaitForChild("TutorialConfig"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Track = { Wait = 8, UiPerMinute = 40, Now = os.time }
function Track.Duo() -- (set by Duels.Party: are they in a party with someone?)
	return false
end
local states = {} -- [player]
local REAL = { online = true, cpu = true, arcade = true, party = true }

local function of(player)
	local s = states[player]
	if not s and typeof(player) == "Instance" then
		s = { At = os.clock(), Pending = {}, Sess = {}, Flow = {}, Buttons = {}, Matches = 0, UiAt = 0, UiN = 0, Errors = 0 }
		states[player] = s
	end
	return s
end
Track.Of = of

local function record(player)
	local d = Profile.Get(player)
	return d and d.Track, d
end

-- the words for who this is: "Phone Touch New"
local function who(s)
	return s.Device and (s.Device .. " " .. s.Input .. (s.New and " New" or " Returning")) or "Unknown"
end

local function run(s, fn) -- (a step waits until the profile is in and the device is known: only the first step carries it)
	if s.Ready then
		fn()
	else
		table.insert(s.Pending, fn)
	end
end

local function fieldsOf(player, s, name, detail)
	if name == "Match" then
		return { who(s), detail, Track.Duo(player) and "Duo" or "Solo" }
	elseif name == "BattlePass" then
		return { who(s), DuelConfig.Cosmetics.Season.Id }
	end
	return { who(s), detail }
end

local function funnel(player, s, name, step, detail, sub)
	local f = Config.Funnels[name]
	local i = table.find(f.Steps, step)
	local rec = record(player)
	if not i then
		return
	end
	if f.Once == "ever" then
		if rec and i > rec.On then
			rec.On = i
			Profile.Dirty(player)
			Analytics.Onboarding(player, i, step, fieldsOf(player, s, name))
		end
		return
	end
	local first = f.Steps[1]
	if f.Once == "season" then
		local d = Profile.Get(player)
		if not rec then
			return
		end
		local season = name == "Ranked" and "S" .. d.Rank.Season or DuelConfig.Cosmetics.Season.Id
		local m = name == "Ranked" and rec.Ranked[sub] or rec.Pass
		if m.S ~= season then
			m.S, m.N = season, 0
		end
		if i > m.N then
			local word = name == "Ranked" and (sub == "One" and "Ranked1" or "Ranked2") or nil
			local id = season .. (sub and "-" .. sub or "")
			if m.N == 0 and i > 1 then
				Analytics.Funnel(player, name, id, 1, first, fieldsOf(player, s, name, word))
			end
			m.N = i
			Profile.Dirty(player)
			Analytics.Funnel(player, name, id, i, step, fieldsOf(player, s, name, word))
		end
		return
	end
	local key = name .. (sub or "")
	local at = s.Sess[key]
	if i == 1 or not at then
		at = { Id = HttpService:GenerateGUID(false), Step = 1, Detail = detail }
		s.Sess[key] = at
		Analytics.Funnel(player, name, at.Id, 1, first, fieldsOf(player, s, name, detail))
	end
	if i > at.Step then
		at.Step = i
		Analytics.Funnel(player, name, at.Id, i, step, fieldsOf(player, s, name, at.Detail))
	end
end

local function flow(player, s, name, step, detail)
	local f = Config.Flows[name]
	local i = table.find(f.Steps, step)
	if not i then
		return
	end
	local at = s.Flow[name] or 0
	local starts = f.Starts and table.find(f.Starts, step) or i == 1
	if i <= at and starts then
		at = 0
	end
	if i > at and (at > 0 or starts) then
		s.Flow[name] = i
		Analytics.Event(player, "FlowStep", 1, { name, i .. " " .. step, detail or "None" })
	end
end

function Track.Step(player, name, step, detail, sub)
	local s = of(player)
	if not s then
		return
	end
	run(s, function()
		if Config.Funnels[name] then
			funnel(player, s, name, step, detail, sub)
		elseif Config.Flows[name] then
			flow(player, s, name, step, detail)
		end
	end)
end

-- ===== coming and going =====
local function ready(player)
	local s = states[player]
	if not s or s.Ready or not s.Known or not record(player) then
		return
	end
	s.Ready = true
	local list = s.Pending
	s.Pending = {}
	funnel(player, s, "Onboarding", "Joined")
	funnel(player, s, "Session", "Joined")
	for _, fn in ipairs(list) do
		fn()
	end
end

local function rankedOpen(player)
	local _, d = record(player)
	if d and d.TutorialDone and Progression.LevelOf(d.Prog.Xp) >= Modes.RankedLevel then
		for ladder in pairs(Rank.Ladders) do
			Track.Step(player, "Ranked", "Unlocked", nil, ladder)
		end
	end
end

-- is this player in the group? asked now (a player's own IsInGroup keeps the answer of when they joined)
function Track.InGroup(player)
	local id = DuelConfig.GroupId or 0
	if id <= 0 then
		return nil
	end
	local ok, list = pcall(function()
		return game:GetService("GroupService"):GetGroupsAsync(player.UserId)
	end)
	if not ok or type(list) ~= "table" then
		return nil
	end
	for _, g in ipairs(list) do
		if g.Id == id then
			return true
		end
	end
	return false
end

function Track.Joined(player)
	local s = of(player)
	local rec = record(player)
	if not s or not rec then
		return
	end
	if not Profile.Loaded(player) then
		rec.On = 99 -- (a blank profile that is not theirs: nobody new)
	end
	s.New = rec.On == 0
	local m = rec.Match -- moved here from another server for a match that was found there: the same search goes on
	if m and Track.Now() - m.At < 180 then
		s.Sess.Match = { Id = m.Id, Step = m.Step, Detail = m.Mode }
	end
	rec.Match = nil
	s.Known = true
	if s.Device then
		ready(player)
	else
		task.delay(Track.Wait, Track.Guard("ready", ready), player)
	end
	rankedOpen(player)
	if not rec.Group then
		local is = Track.InGroup(player)
		if is ~= nil and player.Parent then
			rec.Group = true
			Profile.Dirty(player)
			Track.Event(player, "GroupStatus", 1, { is and "In the group" or "Not in the group", who(s) })
		end
	end
end

-- an event that may be told before the device is known (its Who must be right)
function Track.Event(player, name, value, fields)
	Analytics.Event(player, name, value, fields)
end

local function counts(player, s, most) -- the buttons pressed since the last time, the most pressed first
	local list = {}
	for key, n in pairs(s.Buttons) do
		table.insert(list, { key, n })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	for i = 1, math.min(#list, most) do
		local screen, button = list[i][1]:match("^(.-)/(.+)$")
		s.Buttons[list[i][1]] = nil
		Analytics.Event(player, "ButtonClicked", list[i][2], { screen, button })
	end
end

function Track.Leaving(player)
	local s = states[player]
	if not s then
		return
	end
	ready(player)
	local m, rec = s.Sess.Match, record(player)
	if m and rec and s.Away then -- (being moved to the match's own server)
		rec.Match = { Id = m.Id, Step = m.Step, Mode = m.Detail, At = Track.Now() }
	end
	counts(player, s, 30)
	Analytics.Leaving(player)
	states[player] = nil
end

-- ===== what a screen tells =====
local function listed(list, v)
	return type(v) == "string" and table.find(Config.Lists[list], v) ~= nil
end
local function number(v, hi)
	return type(v) == "number" and v == v and v >= 0 and math.min(v, hi) or nil
end

local function budget(s) -- how much of the server's share one screen may use
	local now = os.clock()
	if now - s.UiAt >= 60 then
		s.UiAt, s.UiN = now, 0
	end
	s.UiN += 1
	return s.UiN <= Track.UiPerMinute
end

local function uiStep(player, s, name, step, detail, more)
	if name == "Report" and step == "Cancelled" then
		local i = s.Flow.Report
		if i and i < 4 then
			Analytics.Event(player, "ReportCancelled", 1, { i .. " " .. Config.Flows.Report.Steps[i], s.ReportFrom or "Profile" })
			s.Flow.Report = nil
		end
		return
	end
	local f = type(name) == "string" and (Config.Funnels[name] or Config.Flows[name])
	if not f or not f.Client or type(step) ~= "string" or not table.find(f.Client, step) then
		return -- (not a step a screen may claim)
	end
	detail = type(detail) == "string" and detail or nil
	if name == "Report" and step == "Opened" then
		s.ReportFrom = listed("From", detail) and detail or "Profile"
	elseif name == "Match" then
		if step == "ModePicked" and not Modes.Get(detail) then
			return
		end
	elseif name == "Robux" then
		if not listed("Product", detail) then
			return
		end
		Track.Step(player, name, step, detail, detail)
		return
	elseif name == "Ranked" then
		Track.Step(player, name, step, nil, "One")
		Track.Step(player, name, step, nil, "Two")
		return
	elseif name == "Shop" and step ~= "Opened" then
		s.Tab, s.Rarity = detail, type(more) == "string" and more or "None"
		run(s, function()
			Analytics.Event(player, "ShopAction", 1, { step, s.Tab or "Other", s.Rarity })
		end)
		detail = nil
	elseif name == "Group" then
		if step == "Answered" then
			local from = s.GroupFrom or "Playtime"
			Track.Step(player, name, step, from)
			task.spawn(Track.Guard("group", function()
				if Track.InGroup(player) and not s.InGroup and player.Parent then
					s.InGroup = true
					Track.Step(player, "Group", "Joined", from)
					Analytics.Event(player, "GroupJoined", 1, { from, who(s) })
				end
			end))
			return
		end
		s.GroupFrom = listed("From", detail) and detail or "Playtime"
		detail = s.GroupFrom
	elseif name == "Select" and step == "Locked" then
		s.Random = detail == "Yes" -- (picked by the RANDOM button)
	end
	Track.Step(player, name, step, detail)
end

function Track.Ui(player, t)
	local s = of(player)
	if not s or type(t) ~= "table" then
		return
	end
	if type(t.D) == "table" and not s.Device and listed("Device", t.D[1]) and listed("Input", t.D[2]) then
		s.Device, s.Input = t.D[1], t.D[2]
		Analytics.Event(player, "DeviceInfo", 1, { s.Device, s.Input, Config.Range("Size", number(t.D[3], 1e5) or 0) })
		ready(player)
	end
	if type(t.F) == "table" then
		for i = 1, math.min(#t.F, 12) do
			local f = t.F[i]
			if type(f) == "table" and budget(s) then
				uiStep(player, s, f[1], f[2], f[3], f[4])
			end
		end
	end
	if type(t.B) == "table" then
		local n = 0
		for key, times in pairs(t.B) do
			n += 1
			local screen, button
			if type(key) == "string" and #key <= 60 then
				screen, button = key:match("^(.-)/(.+)$")
			end
			times = number(times, 200)
			if n <= 40 and times and times >= 1 and listed("Screen", screen) then
				key = screen .. "/" .. (listed("Button", button) and button or "Other")
				s.Buttons[key] = (s.Buttons[key] or 0) + math.floor(times)
			end
		end
		if os.clock() - (s.SentAt or -math.huge) >= Config.ButtonsEvery - 2 then
			s.SentAt = os.clock()
			counts(player, s, 6)
		end
	end
	local device = s.Device or "Other"
	if type(t.S) == "table" then
		for _, screen in ipairs(Config.Screens) do
			local n = number(t.S[screen], 50)
			if n and n >= 1 and budget(s) then
				Analytics.Event(player, "ScreenViewed", math.floor(n), { screen, device })
			end
		end
	end
	if type(t.T) == "table" then
		for _, screen in ipairs(Config.Screens) do
			local sec = number(t.T[screen], 7200)
			if sec and sec >= 1 and budget(s) then
				Analytics.Event(player, "ScreenTime", math.floor(sec), { screen, Config.Range("Screen", sec), device })
			end
		end
	end
	if type(t.P) == "table" and os.clock() - (s.PerfAt or -math.huge) >= Config.PerformanceEvery - 20 then
		local fps, ping = number(t.P[1], 1000), number(t.P[2], 60000)
		if fps and ping then
			s.PerfAt = os.clock()
			Analytics.Event(player, "PerformanceBand", math.floor(fps), { Config.Range("Fps", fps), Config.Range("Ping", ping), device })
		end
	end
	if type(t.E) == "table" then
		for i = 1, math.min(#t.E, Config.MaxErrors) do
			local e = t.E[i]
			if type(e) == "table" and s.Errors < Config.MaxErrors then
				s.Errors += 1
				Analytics.Event(player, "ClientError", 1, { type(e[1]) == "string" and e[1] or "Other", type(e[2]) == "string" and e[2] or "Other" })
			end
		end
	end
end

-- ===== the queue =====
function Track.Queued(player, modeId, n)
	local s = of(player)
	run(s, function()
		local at = s.Sess.Match
		if at and at.Detail == modeId and at.Step == 8 then
			funnel(player, s, "Match", "PlayedAgain")
			at = nil
		end
		if not at or at.Detail ~= modeId or at.Step > 2 then
			funnel(player, s, "Match", "ModePicked", modeId)
		end
		funnel(player, s, "Match", "FighterLocked")
		funnel(player, s, "Match", "QueueStarted")
	end)
	local mode = Modes.Get(modeId)
	if mode and mode.Ladder then
		rankedOpen(player)
	end
	Track.Picked(player, n, modeId)
end

function Track.Together(players) -- a party in line together
	if #players > 1 then
		for _, p in ipairs(players) do
			Track.Step(p, "Party", "QueuedTogether")
		end
	end
end

function Track.Picked(player, n, mode)
	local s, r = of(player), DuelConfig.Roster[n]
	if r then
		Track.Step(player, "Onboarding", "FighterPicked")
		Analytics.Event(player, "FighterPicked", 1, { r.Name, mode, s.Random and "Yes" or "No" })
	end
	s.Random = nil
end

function Track.Found(player, modeId, waited, away)
	local s = of(player)
	Track.Step(player, "Match", "MatchFound", modeId)
	s.Away = away
	Analytics.Event(player, "QueueTime", math.floor(waited), { modeId, Config.Range("Wait", waited) })
end

function Track.QueueLeft(player, modeId, waited)
	Analytics.Event(player, "QueueCancelled", math.floor(waited), { modeId, Config.Range("Wait", waited) })
end

function Track.QueueCpu(player, modeId, waited)
	Track.Step(player, "Match", "MatchFound", modeId)
	Analytics.Event(player, "QueueCpu", math.floor(waited), { modeId, Config.Range("Wait", waited) })
end

function Track.ServerReady(player, modeId)
	Track.Step(player, "Match", "ServerReady", modeId)
end

-- ===== a match =====
local function modeOf(inst)
	return inst.Kind == "online" and inst.Mode and inst.Mode.Id or inst.Kind == "party" and "Private" or inst.Rules == "Knockout" and "Knockout" or inst.Kind == "arcade" and "Arcade" or "Cpu"
end
Track.ModeOf = modeOf

local function people(inst)
	local out = {}
	for slot = 1, inst.Size or 2 do
		local p = inst.Slots[slot]
		if typeof(p) == "Instance" then
			table.insert(out, p)
		end
	end
	return out
end

function Track.Started(inst, level)
	if not REAL[inst.Kind] then
		return
	end
	local mode = modeOf(inst)
	for i, p in ipairs(people(inst)) do
		local s = of(p)
		local rec, d = record(p)
		local r = DuelConfig.Roster[p:GetAttribute("Fighter") or 0]
		local name = r and r.Name or "Other"
		s.Live = { Inst = inst, Mode = mode, Fighter = name, Level = level, Stat = {}, Uses = {}, Mastery = d and Progression.MasteryOf(d.Prog.Mastery[name] or 0) or 0 }
		s.Matches += 1
		if rec then
			rec.M = math.min(99, rec.M + 1)
			Profile.Dirty(p)
			Track.Step(p, "Onboarding", rec.M == 1 and "MatchStarted" or "SecondMatch")
		end
		Track.Step(p, "Session", s.Matches >= 10 and "TenMatches" or s.Matches >= 3 and "ThreeMatches" or "MatchStarted")
		if inst.Kind == "party" then
			Track.Picked(p, p:GetAttribute("Fighter") or 0, mode)
		end
		if inst.Kind == "online" then
			Track.Step(p, "Match", "ServerReady", mode)
			Track.Step(p, "Match", "VersusShown")
		elseif mode == "Cpu" then
			Track.Step(p, "VsCpu", "Started", level)
		end
		local skin = p.Character and p.Character:GetAttribute("Skin") or ""
		if skin ~= "" then
			Analytics.Event(p, "SkinUsed", 1, { name, skin })
			Track.Step(p, "Skins", "UsedInMatch")
		end
		if i == 1 then
			Analytics.Event(p, "MapPicked", 1, { inst.MapId, mode, s.MapChosen and inst.Kind == "cpu" and "Yes" or "No" })
		end
	end
end

function Track.MapChosen(player, chosen)
	of(player).MapChosen = chosen
end

function Track.Used(player, slot) -- an ability really came out ("Q" | "E" | "R"), or a grab was tried ("Grab")
	local l = of(player).Live
	if l and slot == "Grab" then
		l.Stat.GrabsTried = (l.Stat.GrabsTried or 0) + 1
	elseif l then
		l.Uses[slot] = (l.Uses[slot] or 0) + 1
		l.Open = slot == "R" or l.Open and slot ~= "R" and l.Open or false
	end
end

function Track.Hit(player, info, combo, amount)
	local s = states[player]
	local l = s and s.Live
	if not l or type(info) ~= "table" then
		return
	end
	local st = l.Stat
	st.Damage = (st.Damage or 0) + (tonumber(amount) or 0)
	st.MaxCombo = math.max(st.MaxCombo or 0, tonumber(combo) or 0)
	if info.Ultimate and l.Open then -- (one per ultimate, however many blows it has)
		l.Open = false
		st.UltimatesLanded = (st.UltimatesLanded or 0) + 1
	end
	if info.Throw then
		st.GrabsLanded = (st.GrabsLanded or 0) + 1
	end
end

function Track.Parried(player)
	local s = states[player]
	if s and s.Live then
		s.Live.Stat.PerfectBlocks = (s.Live.Stat.PerfectBlocks or 0) + 1
	end
end

-- one match over, for everyone in it. champ = the winning side (0 = a draw)
function Track.Finished(inst, champ, seconds, forfeit)
	if not REAL[inst.Kind] then
		return
	end
	local list = people(inst)
	local together = {}
	for i, p in ipairs(list) do
		local s = of(p)
		local l = s.Live
		if l and l.Inst == inst and not l.Over then
			l.Over = true
			local slot = p:GetAttribute("Slot") or 0
			local won = DuelConfig.TeamOf(slot) == champ
			local result = won and "Win" or champ == 0 and "Draw" or "Loss"
			local rec, d = record(p)
			if i == 1 then
				local how = forfeit and "Leave" or champ == 0 and "Draw" or inst.Match.st.Result == "TIME" and "Time" or "KO"
				Analytics.Event(p, "MatchFinished", math.floor(seconds or 0), { l.Mode, Config.Range("Length", seconds or 0), how })
				Analytics.Event(p, "MapResult", 1, { inst.MapId, l.Mode, Config.Range("Length", seconds or 0) })
			end
			Analytics.Event(p, "FighterResult", 1, { l.Fighter, l.Mode, result })
			if inst.Ranked and (inst.Size or 2) == 2 then
				local foe = inst.Match.hooks.Body(slot == 1 and 2 or 1)
				local r = foe and DuelConfig.Roster[foe:GetAttribute("FighterId") or 0]
				if r then
					Analytics.Event(p, "FighterMatchup", 1, { l.Fighter .. "_" .. r.Name, result })
				end
			end
			l.Stat.UltimatesUsed = l.Uses.R or 0
			for _, stat in ipairs(Config.Lists.Stat) do
				Analytics.Event(p, "MatchStat", math.floor(l.Stat[stat] or 0), { stat, l.Fighter, l.Mode })
			end
			for _, key in ipairs(Config.Lists.Slot) do
				Analytics.Event(p, "AbilityUse", l.Uses[key] or 0, { key, l.Fighter, l.Mode })
			end
			Track.Step(p, "Onboarding", "MatchFinished")
			if inst.Kind == "online" then
				Track.Step(p, "Match", "MatchFinished")
				if Track.Duo(p) then
					table.insert(together, p)
				end
			elseif l.Mode == "Cpu" then
				Track.Step(p, "VsCpu", "Finished", l.Level)
				if won then
					Track.Step(p, "VsCpu", "Won", l.Level)
				end
			end
			if rec and won and not rec.Won then
				rec.Won = true
				Profile.Dirty(p)
				Analytics.Event(p, "FirstWin", rec.M, { l.Mode, who(s) })
			end
			local after = d and Progression.MasteryOf(d.Prog.Mastery[l.Fighter] or 0) or 0
			if after > l.Mastery then
				Analytics.Progression(p, "Mastery", after, "Level " .. after, { l.Fighter })
			end
			rankedOpen(p)
		end
	end
	if #together > 1 then
		for _, p in ipairs(together) do
			Track.Step(p, "Party", "FinishedTogether")
		end
	end
end

function Track.Rematch(player, yes)
	local s = states[player]
	local l = s and s.Live
	if l and l.Over and not l.Asked then
		l.Asked = true
		Analytics.Event(player, "Rematch", 1, { l.Mode, yes and "Yes" or "No" })
		if yes and l.Inst.Kind == "online" then
			Track.Step(player, "Match", "PlayedAgain")
		end
	end
end

local PHASE = { intro = "Versus", fight = "Round", ko = "Round" }
-- out of the match inst, which was in this phase. kind "Leave" (their own choice) | "Away" | "Disconnect"
function Track.Out(player, inst, phase, kind)
	local s = states[player]
	local l = s and s.Live
	if not l or l.Inst ~= inst then
		return
	end
	local cost = s.Fined == inst.Id
	if l.Over then
		Track.Rematch(player, false)
	else
		Analytics.Event(player, "Leave", 1, { l.Mode, PHASE[phase] or "Results", cost and "Yes" or "No" })
		if l.Inst.Kind == "online" and kind == "Leave" then
			Track.Step(player, "Leave", "Left", l.Mode)
		end
	end
	s.Live = nil
end

-- the fair-play rules charged them something. kind "Leave" | "Disconnect" | "Away" | "Dodge"
function Track.Penalty(player, kind, modeId, before, after, id)
	of(player).Fined = id
	Analytics.Event(player, "PenaltyApplied", 1, { kind, modeId })
	if kind == "Away" then
		Analytics.Event(player, "AfkKick", 1, { modeId })
	elseif kind == "Dodge" then
		Analytics.Event(player, "MatchDodge", 1, { modeId })
	end
	local band = after and Config.Range("Score", after)
	if before and band ~= Config.Range("Score", before) then
		Analytics.Event(player, "BehaviourScoreBand", after, { band })
	end
end

function Track.Ranked(player, mode, change)
	local _, d = record(player)
	local ladder = mode.Ladder
	local l = d and change and d.Rank[ladder]
	if not l or change.Saved then
		return
	end
	if l.Placed > 0 then -- (still being placed: this many matches to go)
		if l.Placed < Rank.Placements then
			Track.Step(player, "Ranked", "Placement" .. (Rank.Placements - l.Placed), nil, ladder)
		end
		return
	end
	local tier, div = Rank.Place(l.Rp)
	if change.Revealed then
		Track.Step(player, "Ranked", "Placement" .. Rank.Placements, nil, ladder)
		Track.Step(player, "Ranked", "FirstRank", nil, ladder)
	elseif change.Up then
		Track.Step(player, "Ranked", "FirstPromotion", nil, ladder)
	end
	if tier >= Rank.Index.Lantern then
		Track.Step(player, "Ranked", "Lantern", nil, ladder)
	elseif tier >= Rank.Index.Gold then
		Track.Step(player, "Ranked", "Gold", nil, ladder)
	end
	if change.Revealed or change.Up then
		Analytics.Progression(player, "Ranked" .. ladder, (tier - 1) * 3 + 4 - math.max(1, div), Rank.Name(tier, div))
	end
end

-- ===== the modes that are not online =====
function Track.Arcade(player, stage, fighter) -- 0 = started, else that stage was cleared
	Track.Step(player, "Arcade", stage == 0 and "Started" or "Stage" .. stage, fighter)
	if stage == DuelConfig.Arcade.Stages then
		Analytics.Progression(player, "Arcade", 1, "Cleared", { fighter })
	end
end

function Track.Continue(player, fighter, stage, level)
	Analytics.Event(player, "ContinueUsed", stage, { fighter, level })
end

function Track.Training(player)
	Track.Step(player, "Training", "Opened")
	of(player).TrainAt = os.clock()
end

function Track.TrainingOver(player)
	local s = states[player]
	if s then
		s.TrainAt = nil
	end
end

local DONE = { "MoveDone", "AttackDone", "DefendDone", "AbilitiesDone", "UltimateDone" }
function Track.Tutorial(player, id) -- a step of the tutorial begins ("Done" = all of it): the one before it is done
	local steps = TutorialConfig.Steps
	local n = #steps + 1
	for i, st in ipairs(steps) do
		n = st.Id == id and i or n
	end
	if n == 1 then
		local _, d = record(player)
		of(player).TutFirst = d and not d.TutorialDone
		Track.Step(player, "Onboarding", "TutorialStarted")
		Track.Step(player, "Tutorial", "Opened", of(player).TutFirst and "Yes" or "No")
	elseif n > #steps then
		Track.Step(player, "Onboarding", "TutorialFinished")
		Track.Step(player, "Tutorial", "Finished")
	else
		Track.Step(player, "Onboarding", DONE[n - 1])
		Track.Step(player, "Tutorial", steps[n - 1].Id)
	end
end

function Track.TutorialSkipped(player, step)
	run(of(player), function()
		Analytics.Event(player, "TutorialSkipped", 1, { step > 0 and "Step" .. step or "Prompt", who(of(player)) })
	end)
end

-- ===== coins, the shop and Robux =====
local SOURCE = { mission = "Mission", level = "LevelUp", mastery = "Mastery", achievement = "Achievement", gift = "LoginGift", season = "BattlePass", rank = "RankReward", ["rank season"] = "RankReward", tutorial = "Tutorial", robux = "CoinPack", refund = "Refund", club = "Club" }
function Track.Coins(player, coins, reason, after)
	local kind, rest = reason:match("^([^:]+):?(.*)$")
	if kind == "match" or kind == "admin" then
		return -- (a match is told line by line by Track.MatchPay; the owner's test coins are nobody's)
	elseif kind == "buy" then
		Analytics.Economy(player, "Sink", "Coins", -coins, after, "Shop", rest)
	elseif SOURCE[kind] and coins > 0 then
		Analytics.Economy(player, "Source", "Coins", coins, after, SOURCE[kind], rest ~= "" and rest or kind)
	end
	local _, d = record(player)
	if kind == "level" then
		Analytics.Progression(player, "Account", tonumber(rest) or 0, "Level " .. rest)
	elseif kind == "mission" and rest == "AllDaily" then
		Track.Step(player, "Missions", "AllDone")
	elseif kind == "mission" and d then
		for _, e in ipairs(d.Prog.Daily) do
			if e.Id == rest then
				Track.Step(player, "Missions", "FirstDone")
			end
		end
	end
end

-- what a match paid, by reason. The lines always add up to what was really given
function Track.MatchPay(player, r, c)
	local _, d = record(player)
	local left = r.Coins
	if not d or left <= 0 then
		return
	end
	local after = d.Coins - left
	local function one(kind, coins)
		coins = math.min(coins, left)
		if coins > 0 then
			left -= coins
			after += coins
			Analytics.Economy(player, "Source", "Coins", coins, after, kind, c.Mode)
		end
	end
	local by = {}
	for _, l in ipairs(r.Lines) do
		by[l.Id] = l.Coins
	end
	local arcade = c.Mode == "Arcade"
	one("FirstWinOfDay", by.FirstWin or 0)
	one("Streak", by.Streak or 0)
	one("ArcadeClear", (by.Clear or 0) + (by.FirstClear or 0))
	one(arcade and "ArcadeStage" or c.Won and "MatchWin" or "MatchLoss", by.Win or by.Loss or 0)
	one("MatchBonus", left) -- (perfect rounds, a comeback, VIP)
end

function Track.Bought(player, id)
	local it = DuelConfig.ShopById[id]
	local s = of(player)
	Track.Step(player, "Shop", "Bought")
	Analytics.Event(player, "ShopAction", 1, { "Bought", s.Tab or "Other", s.Rarity or "None" })
	Analytics.Event(player, "ItemBought", 1, { id, "Coins" })
	if it and it.Kind == "Skin" then
		Track.Step(player, "Skins", "Bought")
	end
end

function Track.Equipped(player, id)
	local it = DuelConfig.ShopById[id]
	if it and it.Kind == "Skin" then
		Track.Step(player, "Skins", "Equipped")
	elseif it and (it.Kind == "Banner" or it.Kind == "Title" or it.Kind == "Border") then
		Track.Step(player, "Profile", "LookChanged", it.Kind)
	end
end

local KIND = { coins = "Coins", bundle = "Bundle", season = "Season", skip = "Skip", item = "Item", pass = "Pass", club = "Club" }
function Track.Paid(player, key) -- (a receipt Roblox sent for the first time)
	Track.Step(player, "Robux", "Paid", key, key)
end

function Track.Granted(player, key, kind, robux)
	robux = tonumber(robux) or 0
	Track.Step(player, "Robux", "Granted", key, key)
	Analytics.Event(player, "RobuxPurchase", robux, { key, KIND[kind], who(of(player)) })
	if robux > 0 then
		Analytics.Economy(player, "Sink", "Robux", robux, 0, "IAP", key) -- (what they have left is not ours to know)
	end
	if kind == "season" then
		Track.Step(player, "BattlePass", "PremiumBought")
	end
end

function Track.PromptCancelled(player, key)
	Analytics.Event(player, "PromptCancelled", 1, { key })
end

-- ===== the battle pass =====
function Track.Tier(player, before, after)
	for level = before + 1, after do
		Analytics.Progression(player, "BattlePass", level, "Tier " .. level)
		if level == 10 or level == 25 or level == 50 then
			Track.Step(player, "PassTiers", "Tier" .. level)
		end
	end
end

function Track.Claimed(player)
	Track.Step(player, "BattlePass", "FreeClaimed")
end

-- ===== parties and reports =====
function Track.Invited(from, to)
	Track.Step(from, "Party", "InviteSent")
	Track.Step(to, "Party", "InviteReceived")
	Analytics.Event(from, "FriendInvite", 1, { "Sent" })
end

function Track.InviteAnswer(player, how) -- "Accepted" | "Declined" | "Expired"
	if how == "Accepted" then
		Track.Step(player, "Party", "Accepted")
	end
	Analytics.Event(player, "FriendInvite", 1, { how })
end

function Track.PartyJoined(player)
	Track.Step(player, "Party", "Joined")
end

function Track.Reported(player, category)
	local s = of(player)
	if not s.Flow.Report then
		flow(player, s, "Report", "Opened", s.ReportFrom)
	end
	Track.Step(player, "Report", "Submitted", category)
	Analytics.Event(player, "ReportSubmitted", 1, { category, s.ReportFrom or "Profile" })
end

-- ===== every second =====
function Track.Tick()
	Analytics.Step()
	for player, s in pairs(states) do
		local l = s.Live
		if l and not l.Fought and l.Inst.Match and l.Inst.Match:Phase() == "fight" then
			l.Fought = true
			if l.Inst.Kind == "online" then
				Track.Step(player, "Match", "RoundOne")
			elseif l.Mode == "Cpu" then
				Track.Step(player, "VsCpu", "RoundOne", l.Level)
			end
		end
		if s.TrainAt and os.clock() - s.TrainAt >= Config.TrainingLong then
			s.TrainAt = nil
			Track.Step(player, "Training", "TwoMinutes")
		end
	end
end

-- ===== the guard: a fault in here never reaches the game =====
local told = {}
function Track.Guard(name, fn)
	return function(...)
		local ok, a, b = pcall(fn, ...)
		if ok then
			return a, b
		end
		if not told[name] then
			told[name] = true
			warn("[Duels] tracking (" .. name .. "): " .. tostring(a))
		end
	end
end
for name, fn in pairs(table.clone(Track)) do
	if type(fn) == "function" and name ~= "Guard" and name ~= "Duo" and name ~= "Now" and name ~= "Of" then
		Track[name] = Track.Guard(name, fn)
	end
end

function Track.Init()
	Profile.OnGrant = function(...) -- (looked up each time, so a test can stand in for it)
		Track.Coins(...)
	end
	-- the names a client error may carry: the game's own scripts
	local names = {}
	pcall(function()
		for _, m in ipairs(game:GetService("StarterPlayer").StarterPlayerScripts.Duels:GetChildren()) do
			table.insert(names, m.Name)
		end
		for _, m in ipairs(Duels:GetChildren()) do
			table.insert(names, m.Name)
		end
	end)
	Analytics.Allow("Script", names)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			states[player] = nil -- (Main calls Leaving first; this only makes sure nothing is kept)
		end)
	end)
end

return Track
