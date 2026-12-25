--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Players arrive on the home screen with no body. Every match runs in its own MATCH INSTANCE (MatchManager):
	its own stage, slots and rounds, so many matches share one server. Messages (Net, first argument = name),
	each rate limited and argument-checked (Security) before it runs:
	  "Queue" mode n      ONLINE: in line for a mode of Modes (Matchmaker). Meanwhile: the practice hall.
	                      Answered by the player's Queue attributes, or Net "QueueNo" why
	  "QueueCpu"          CASUAL, after a long wait: fill the empty seats with CPU fighters
	  "PartyQueue" mode   a party's host queues it for an online 2V2
	  "Train" n [opp] [level]   TRAINING: a private instance, practice against the fighter you chose (no rounds)
	  "VsCpu" n level [opp]     VS CPU: a private instance, full match rules
	  "Arcade" n, "ArcadeNext"  ARCADE: a ladder of CPU opponents, harder each stage
	  "TutorialSkip"               SKIP on the first-visit tutorial prompt (saved, never asked again)
	  "Tutorial" n                 the tutorial (Duels.Lessons watches it and pays once it has seen every step)
	  "Leave"             back to the home menu (the instance closes when its last player leaves)
	  Combat: "Attack" face low dash, "Heavy" face dir, "Crouch" on, "Special" slot face, "Release", "Ultimate" face, "Block" on, "Dodge" dir
	  Training owner only: "PartnerMode" mode, "PartnerLevel" level, "Reset", "TrainingOption" name, on
	  "Board" boardId   a leaderboard (Duels.Leaderboard), answered with Net "Board"
	  "Rematch" (results screen), shop "Buy" id / "Equip" id, "GetProfile", "SaveSettings" t
	  PARTY (Duels.Party): "PartyCreate", "PartyJoin" code, "PartyLeave", "PartyInvite" userId,
	  "PartyAnswer" code yes, "PartyTeam" 1|2, "PartyPlan" "Casual2"|"Ranked2"|"Private", "PartyMode" "1v1"|"2v2"|"ko", "PartyMap" mapId, "PartyFighter" n,
	  "PartyKick" userId, "PartyStart"
	Server -> client "Busy": every instance is in use (a private mode could not start).
	  "Report" t   a player from your last match (Duels.Reports)
	  "Feedback" t   a message to the makers (Duels.Feedback)
	Results are paid by Duels.Rewards; leaving, being away and dodging are Duels.Fair.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Track = require(script.Parent:WaitForChild("Track"))
local Insights = require(script.Parent:WaitForChild("Insights"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Security = require(script.Parent:WaitForChild("Security"))
local MatchManager = require(script.Parent:WaitForChild("MatchManager"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))
local Ranks = require(script.Parent:WaitForChild("Ranks"))
local Lessons = require(script.Parent:WaitForChild("Lessons"))
local Season = require(script.Parent:WaitForChild("Season"))
local Purchases = require(script.Parent:WaitForChild("Purchases"))
local Report = require(script.Parent:WaitForChild("Report"))
local Party = require(script.Parent:WaitForChild("Party"))
local Matchmaker = require(script.Parent:WaitForChild("Matchmaker"))
local CrossServer = require(script.Parent:WaitForChild("CrossServer"))
local Modes = require(RS.Duels:WaitForChild("Modes"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local FairConfig = require(RS.Duels:WaitForChild("FairConfig"))
local Admin = require(script.Parent:WaitForChild("Admin"))
local Rewards = require(script.Parent:WaitForChild("Rewards"))
local Fair = require(script.Parent:WaitForChild("Fair"))
local Reports = require(script.Parent:WaitForChild("Reports"))
local Feedback = require(script.Parent:WaitForChild("Feedback"))
local OG = require(script.Parent:WaitForChild("OG"))
local V = Security.Validate

Players.CharacterAutoLoads = false
workspace.Gravity = DuelConfig.Move.Gravity
-- a fresh Baseplate place ships with these; the duel has its own stages
for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
	local p = workspace:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		p:Destroy()
	end
end
Rig.Init()

-- one RemoteEvent for the whole duel, first argument = message name
local Net = Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = RS.Duels

Track.Init()
Settings.Init(Net)
Profile.Init(Net)
Purchases.Init()
Admin.Init(Net)
Insights.Init(Admin, Net)
Insights.Matches = MatchManager.Count
Progress.Init(Net)
Season.Init(Net)
Rewards.Init(Net)
Reports.Init(Net)
Feedback.Init(Net)
Leaderboard.Init(Net)
Leaderboard.Flagged = Reports.Flagged
Leaderboard.OG = OG.Has
Ranks.Init(Net, Leaderboard)
Profile.RankOf = Ranks.Public
-- LEADERBOARDS: your saved online numbers go up to the boards; a board is sent when asked for
local function boards(player)
	local d = Profile.Get(player)
	local st = d and d.Prog and d.Prog.Stats
	if not st or d.Rank.Hide then
		return
	end
	local extra = { Rate = d.Wins / math.max(1, d.Wins + d.Losses), Fighter = Progression.Favourite(d.Prog) }
	if st.OnlineBest > 0 then
		Leaderboard.Submit(player, "Streak", st.OnlineBest)
	end
	if st.Clears > 0 then
		Leaderboard.Submit(player, "Arcade", st.Clears, extra)
	end
	if d.Week.N > 0 and d.Week.W == Leaderboard.Week() then
		Leaderboard.Submit(player, "Casual", d.Week.N, extra)
	end
	Ranks.Submit(player)
end

-- load the profile, then ask Roblox which passes they own (a failed check keeps what the profile says)
local function join(player)
	if Profile.Load(player) and player.Parent then
		task.spawn(Track.Joined, player)
		Fair.Join(player)
		Ranks.Join(player)
		Progress.Join(player)
		boards(player)
		Purchases.CheckPasses(player)
		Purchases.CheckClub(player)
		Reports.Join(player)
		OG.Join(player)
	end
end

local lastPick = {}

-- the player's cosmetics ride on the body (every client draws them): each slot, plus the fighter's skin
local function dress(player, m)
	for _, slot in ipairs(DuelConfig.Cosmetics.Slots) do
		m:SetAttribute(slot, player:GetAttribute(slot) or "")
	end
	local r = DuelConfig.Roster[player:GetAttribute("Fighter") or 0]
	m:SetAttribute("Skin", r and Profile.SkinOf(player, r.Name) or "")
end
local closing = false -- the server is shutting down: nobody "left"
game:BindToClose(function()
	closing = true
end)
local arcade = {} -- player -> { Fighter, Ladder = { fighter ids }, Stage }

local function setArcade(player, stage, total, result)
	player:SetAttribute("ArcadeStage", stage)
	player:SetAttribute("ArcadeStages", total)
	player:SetAttribute("ArcadeResult", result)
end

-- how: why they are going, when it is not their own choice ("Away" | "Disconnect"), only for the counting (Track)
local function leave(player, hold, how)
	local was = MatchManager.Of(player)
	local phase = was and was.Match:Phase()
	Track.TrainingOver(player)
	Matchmaker.Leave(player)
	if arcade[player] then
		arcade[player] = nil
		setArcade(player, 0, 0, "")
	end
	Lessons.Stop(player)
	MatchManager.Leave(player, hold)
	Track.Out(player, was, phase, how or "Leave")
end

local function slotOf(player)
	return MatchManager.SlotOf(player)
end

-- the CPU fighter in the player's own private instance
local function myCpu(player)
	local inst = MatchManager.Of(player)
	if inst and inst.Owner == player then
		return MatchManager.Cpu(inst), inst
	end
	return nil, inst
end

local Handlers = {}

-- a mode switch inside the pick cooldown is ignored whole (never leaves you outside a match)
local function pickReady(player)
	return os.clock() - (lastPick[player] or -math.huge) >= DuelConfig.PickCooldown
end

local function picked(player)
	lastPick[player] = os.clock()
end

-- ONLINE: in line for a mode (Modes). While they wait everyone gets the practice hall with a still partner
-- of their own, so nobody watches a spinner
local function waitRoom(player, n)
	local inst = MatchManager.Room() and MatchManager.Private(player, n, "training", "PracticeHall")
	if inst then
		inst.Waiting = true
		MatchManager.AddCpu(inst, player, n)
	end
end

local function enqueue(players, modeId, fighters)
	for i, p in ipairs(players) do
		leave(p)
		p:SetAttribute("Fighter", fighters[i])
	end
	local ok, why = Matchmaker.Join(players, modeId, fighters)
	if ok then
		for i, p in ipairs(players) do
			waitRoom(p, fighters[i])
			Track.Queued(p, modeId, fighters[i])
		end
		Track.Together(players)
	end
	return ok, why
end

function Handlers.Queue(player, modeId, n)
	n = V.Fighter(n)
	local mode = Modes.Get(V.Str(modeId, 12))
	if not n or not mode or not pickReady(player) then
		return
	end
	picked(player)
	local ok, why = enqueue({ player }, mode.Id, { n })
	if not ok then
		Net:FireClient(player, "PartyNote", why)
		Net:FireClient(player, "QueueNo", why)
	end
end

-- a party's host queues it for CASUAL or RANKED 2V2
function Handlers.PartyQueue(player, modeId)
	local mode = Modes.Get(V.Str(modeId, 12))
	if mode and mode.Size == 4 and pickReady(player) then
		picked(player)
		Party.Queue(player, mode.Id, enqueue)
	end
end

-- CASUAL: tired of waiting, fill the empty seats with CPU fighters
function Handlers.QueueCpu(player)
	Matchmaker.FillCpu(player)
end

function Handlers.Leave(player)
	leave(player)
	CrossServer.Home(player) -- (from a cross-server match back to a normal server)
end

local function private(player, n, kind, mapId, rules)
	n = V.Fighter(n)
	if not n or not pickReady(player) then
		return nil
	end
	picked(player)
	leave(player)
	local inst = MatchManager.Private(player, n, kind, mapId, rules)
	if inst then
		if kind ~= "tutorial" then -- (the tutorial picks for them)
			Track.Picked(player, n, kind == "training" and "Training" or kind == "arcade" and "Arcade" or rules == "Knockout" and "Knockout" or "Cpu")
		end
	end
	return inst, n
end

-- TRAINING (practice): you against the opponent you chose, who fights back at the chosen level; no rounds
-- mapId (optional): a stage from Maps ("Random" too); none or a bad one = the practice hall
function Handlers.Train(player, n, opponent, level, mapId)
	local inst, mine = private(player, n, "training", V.Map(mapId, true))
	if inst then
		Track.Training(player)
		local m = MatchManager.AddCpu(inst, player, mine, nil, V.Fighter(opponent))
		level = V.OneOf(level, DuelConfig.Ai.Levels)
		if m and level then
			Sparring.SetLevel(m, level)
		end
	end
end

-- VS CPU: you against a CPU fighter (yours to choose) of the chosen level, with the full match rules
-- mapId (optional): a fight stage from Maps ("Random" too); none or a bad one = a random stage
-- rules (optional): "Knockout" for the KNOCKOUT ruleset; anything else is a Duel
function Handlers.VsCpu(player, n, level, opponent, mapId, rules)
	local inst, mine = private(player, n, "cpu", V.Map(mapId, false), rules == "Knockout" and "Knockout" or nil)
	if inst then
		Track.MapChosen(player, V.Str(mapId) == inst.MapId)
		MatchManager.AddCpu(inst, player, mine, V.OneOf(level, DuelConfig.Ai.Levels) or DuelConfig.Ai.Default, V.Fighter(opponent))
	end
end

-- ARCADE: the next opponent on the ladder steps in (a new pairing = a new match)
local function arcadeStage(player)
	local a = arcade[player]
	local inst = MatchManager.Of(player)
	if not (a and inst and inst.Owner == player) then
		return
	end
	MatchManager.RemoveCpu(inst)
	local levels = DuelConfig.Arcade.Levels
	local opp = a.Ladder[a.Stage]
	MatchManager.SetMap(inst, Maps.HomeOf(DuelConfig.Roster[opp].Name)) -- each rival fights on their home stage
	MatchManager.AddCpu(inst, player, a.Fighter, levels[math.min(a.Stage, #levels)], opp)
	setArcade(player, a.Stage, #a.Ladder, "")
end

function Handlers.Arcade(player, n)
	local inst, mine = private(player, n, "arcade")
	if not inst then
		return
	end
	local pool = {}
	for i = 1, #DuelConfig.Roster do
		if i ~= mine then
			table.insert(pool, i)
		end
	end
	local ladder = {}
	for _ = 1, math.min(DuelConfig.Arcade.Stages, #pool) do
		table.insert(ladder, table.remove(pool, math.random(1, #pool)))
	end
	arcade[player] = { Fighter = mine, Ladder = ladder, Stage = 1 }
	Track.Arcade(player, 0, DuelConfig.Roster[mine].Name)
	arcadeStage(player)
end

-- after an arcade match: NEXT FIGHT (won) or CONTINUE (lost: the same stage again)
function Handlers.ArcadeNext(player)
	local a = arcade[player]
	local inst = MatchManager.Of(player)
	local res = player:GetAttribute("ArcadeResult")
	if not (a and inst) or inst.Match:Phase() ~= "over" then
		return
	end
	if res == "won" then
		a.Stage += 1
		arcadeStage(player)
	elseif res == "lost" then
		local levels = DuelConfig.Arcade.Levels
		Track.Continue(player, DuelConfig.Roster[a.Fighter].Name, a.Stage, levels[math.min(a.Stage, #levels)])
		arcadeStage(player)
	end
end

-- TUTORIAL: a private match with a dummy; Duels.Lessons watches the player and moves it on
function Handlers.Tutorial(player, n)
	Lessons.Stop(player)
	local inst, mine = private(player, n, "tutorial")
	if inst then
		local m = MatchManager.AddCpu(inst, player, mine, nil, nil)
		if m then
			Sparring.SetMode(m, "stand")
			Sparring.SetLevel(m, "Easy")
			Lessons.Start(player, inst)
		end
	end
end
Lessons.Init({
	Reset = MatchManager.ResetPair,
	SetMode = Sparring.SetMode,
	Cpu = MatchManager.Cpu,
	Paid = function(player)
		Rewards.Tutorial(player) -- (once per profile)
	end,
	Step = Track.Tutorial,
})

-- the first-visit prompt on the home page: SKIP (remembered; the tutorial stays on the menu)
function Handlers.TutorialSkip(player)
	Profile.SkipTutorial(player)
	Track.TutorialSkipped(player, player:GetAttribute("TutStep") or 0)
end

-- SHOP
function Handlers.Buy(player, id)
	id = V.Str(id)
	if id and Profile.Buy(player, id) then
		Track.Bought(player, id)
	end
end

-- THE ADMIN PANEL: Duels.Admin checks the sender is an admin and every argument (own profile only)
function Handlers.Admin(player, action, a, b)
	Admin.Handle(player, action, a, b)
end

-- Equip(id): wear an owned item; Equip(kind): take that slot off; Equip("Skin", fighterName): own colours again
function Handlers.Equip(player, id, fighter)
	id = V.Str(id, 40)
	if id == "Skin" then
		fighter = V.Str(fighter, 24)
		if fighter then
			Profile.Unequip(player, "Skin", fighter)
		end
	elseif id == "Wheel" then -- ("Wheel", emoteId): that emote off the emote wheel
		fighter = V.Str(fighter, 40)
		if fighter then
			Profile.Unequip(player, "Wheel", fighter)
		end
	elseif id and Profile.Equip(player, id) then
		Track.Equipped(player, id)
	end
end

-- LOADOUTS (presets of everything equipped)
function Handlers.SaveLoadout(player, slot, name)
	if V.Int(slot, 1, 16) then
		Profile.SaveLoadout(player, slot, V.Str(name, 40))
	end
end

function Handlers.UseLoadout(player, slot)
	if V.Int(slot, 1, 16) then
		Profile.UseLoadout(player, slot)
	end
end

-- EMOTES: in a match, an owned emote over your fighter (one every Cosmetics.EmoteGap seconds). Shown by every
-- client from the body's EmoteId / EmoteN attributes; a player can hide others' emotes in SETTINGS.
local lastEmote = {}
function Handlers.Emote(player, id)
	id = V.Str(id, 40)
	local it = id and DuelConfig.ShopById[id]
	local d = Profile.Get(player)
	local m = slotOf(player) and player.Character
	if not (it and it.Kind == "Emote" and d and d.Owned[id] and m) then
		return
	end
	if not DuelConfig.Cosmetics.Usable(it, d.Club.Active) then
		return
	end
	local now = os.clock()
	if lastEmote[player] and now - lastEmote[player] < DuelConfig.Cosmetics.EmoteGap then
		return
	end
	lastEmote[player] = now
	m:SetAttribute("EmoteId", id)
	m:SetAttribute("EmoteN", (m:GetAttribute("EmoteN") or 0) + 1)
end

-- THE SEASON: claim one reward the player has reached, or all of them
function Handlers.SeasonClaimAll(player)
	if Season.ClaimAll(player) > 0 then
		Track.Claimed(player)
	end
end

function Handlers.SeasonClaim(player, level, track)
	if V.Int(level, 1, 100) and V.OneOf(track, { Free = true, Premium = true }) then
		if Season.Claim(player, level, track) and track == "Free" then
			Track.Claimed(player)
		end
	end
end

-- swap one unfinished daily mission (free, Rerolls a day)
function Handlers.Reroll(player, i)
	if type(i) == "number" and i == i and i >= 1 and i <= DuelConfig.Progression.Missions.Daily then
		Progress.Reroll(player, math.floor(i))
	end
end

function Handlers.GetProfile(player)
	Profile.Send(player)
end

function Handlers.Rematch(player)
	local inst = MatchManager.Of(player)
	local slot = slotOf(player)
	if inst and slot and not inst.NoRematch and not inst.Ranked then -- (ranked: always a new opponent)
		inst.Match:Rematch(slot)
		Track.Rematch(player, true)
	end
end

local function myBody(player)
	if not slotOf(player) then
		return nil
	end
	return player.Character
end

function Handlers.Attack(player, face, low, dashing)
	local m = myBody(player)
	if m and V.Dir(face) and (low == nil or type(low) == "boolean") and (dashing == nil or type(dashing) == "boolean") then
		Combat.Attack(m, face, low, dashing)
	end
end

local HEAVY_DIRS = { Up = true, Down = true }
function Handlers.Heavy(player, face, dir)
	local m = myBody(player)
	if m and V.Dir(face) and (dir == nil or V.OneOf(dir, HEAVY_DIRS)) then
		Combat.Heavy(m, face, dir)
	end
end

function Handlers.Crouch(player, on)
	local m = myBody(player)
	if m and type(on) == "boolean" then
		Combat.Crouch(m, on)
	end
end

function Handlers.Special(player, slot, face)
	local m = myBody(player)
	if m and V.Int(slot, 1, 2) and V.Dir(face) and Combat.Special(m, slot, face) then
		Track.Used(player, slot == 1 and "Q" or "E")
	end
end

-- the button of an ability held to charge is let go
function Handlers.Release(player)
	local m = myBody(player)
	if m then
		Combat.Release(m)
	end
end

function Handlers.Ultimate(player, face)
	local m = myBody(player)
	if m and V.Dir(face) and Combat.Ultimate(m, face) then
		Track.Used(player, "R")
	end
end

-- TRAINING only: what the CPU partner does ("fight" | "stand" | "block" | "jump" | "swing"), its level, a reset
function Handlers.PartnerMode(player, mode)
	local m, inst = myCpu(player)
	mode = V.Str(mode, 12)
	if m and mode and inst.Kind == "training" then
		Sparring.SetMode(m, mode)
		Track.Step(player, "Training", "DummyChanged", mode)
	end
end

function Handlers.PartnerLevel(player, level)
	local m, inst = myCpu(player)
	level = V.OneOf(level, DuelConfig.Ai.Levels)
	if m and level and inst.Kind == "training" then
		Sparring.SetLevel(m, level)
	end
end

-- they have seen the long title screen (saved with the settings: the short one next time)
function Handlers.SeenTitle(player)
	Settings.SeenTitle(player)
end

function Handlers.SaveSettings(player, t)
	if type(t) == "table" then
		Settings.Save(player, t)
	end
end

-- TRAINING options on your own body: "InfiniteMeter" true/false (the meter stays full)
local TRAINING_OPTIONS = { InfiniteMeter = "InfMeter" }
function Handlers.TrainingOption(player, name, on)
	local inst = MatchManager.Of(player)
	local attr = type(name) == "string" and TRAINING_OPTIONS[name]
	local m = myBody(player)
	if attr and type(on) == "boolean" and m and inst and inst.Kind == "training" then
		m:SetAttribute(attr, on or nil)
	end
end

-- TRAINING: change fighter without leaving (same stage, same partner, the training options carried over)
function Handlers.TrainSwap(player, n)
	n = V.Fighter(n)
	local inst = MatchManager.Of(player)
	if not n or not pickReady(player) or not (inst and inst.Kind == "training" and inst.Owner == player and slotOf(player)) then
		return
	end
	picked(player)
	local old, keep = player.Character, {}
	for _, attr in pairs(TRAINING_OPTIONS) do
		keep[attr] = old and old:GetAttribute(attr)
	end
	local m = MatchManager.Swap(player, n)
	if m then
		for attr, v in pairs(keep) do
			m:SetAttribute(attr, v)
		end
	end
end

-- PARTY
function Handlers.PartyCreate(player, plan)
	if not Party.Of(player) then
		Party.Create(player, V.OneOf(plan, DuelConfig.Party.Plans))
	end
end

function Handlers.PartyJoin(player, code)
	code = V.Str(code, 12)
	if code then
		Party.Join(player, code)
	end
end

function Handlers.PartyLeave(player)
	local pt = Party.Of(player)
	if pt and pt.InMatch and MatchManager.Of(player) then
		leave(player) -- out of the party match first (the others go back to the lobby)
	end
	Party.Leave(player)
end

function Handlers.PartyInvite(player, userId)
	if V.Int(userId, 1, 2 ^ 53) then
		Party.Invite(player, userId)
	end
end

function Handlers.PartyAnswer(player, code, yes)
	code = V.Str(code, 12)
	if code and type(yes) == "boolean" then
		Party.Answer(player, code, yes)
	end
end

function Handlers.PartyTeam(player, team)
	if V.Int(team, 1, 2) then
		Party.SetTeam(player, team)
	end
end

function Handlers.PartyPlan(player, plan)
	if V.OneOf(plan, DuelConfig.Party.Plans) then
		Party.SetPlan(player, plan)
	end
end

function Handlers.PartyMode(player, mode)
	if V.OneOf(mode, { ["1v1"] = true, ["2v2"] = true, ko = true }) then
		Party.SetMode(player, mode)
	end
end

function Handlers.PartyMap(player, mapId)
	if mapId == "Random" or (type(mapId) == "string" and V.Map(mapId, false) == mapId) then
		Party.SetMap(player, mapId)
	end
end

function Handlers.PartyFighter(player, n)
	n = V.Fighter(n)
	if n then
		Party.SetFighter(player, n)
	end
end

function Handlers.PartyKick(player, userId)
	if V.Int(userId, 1, 2 ^ 53) then
		Party.Kick(player, userId)
	end
end

function Handlers.PartyStart(player)
	local pt = Party.Of(player)
	if not pt or pt.Host ~= player or not pickReady(player) then
		return
	end
	for _, p in ipairs(pt.Members) do
		local t = Matchmaker.Of(p)
		if t and t.Found then
			Net:FireClient(player, "PartyNote", "A MATCH WAS FOUND FOR " .. p.DisplayName:upper())
			return
		end
	end
	picked(player)
	for _, p in ipairs(pt.Members) do -- nobody stays in line, in an arcade run or in the tutorial
		Matchmaker.Leave(p)
		if arcade[p] or Lessons.Of(p) then
			arcade[p] = nil
			Lessons.Stop(p)
			setArcade(p, 0, 0, "")
		end
	end
	Party.Start(player, V.Map(pt.MapId, false))
end

function Handlers.Board(player, id, friends)
	local d = Profile.Get(player)
	if not (d and type(id) == "string" and #id <= 12) then
		return
	end
	local st = d.Prog.Stats
	local own = ({ Ranked1 = d.Rank.One.Rp, Ranked2 = d.Rank.Two.Rp, Streak = st.OnlineBest, Arcade = st.Clears, Casual = d.Week.W == Leaderboard.Week() and d.Week.N or 0 })[id]
	Leaderboard.Send(player, id, own, friends == true)
end

-- my own entry on the boards: shown or not
function Handlers.BoardHide(player, on)
	Ranks.Hide(player, on)
	if on == false then
		boards(player)
	end
end

function Handlers.Reset(player)
	local m, inst = myCpu(player)
	if m and slotOf(player) and (inst.Kind == "training" or inst.Kind == "tutorial") then
		MatchManager.ResetPair(inst)
	end
end

function Handlers.Block(player, on)
	local m = myBody(player)
	if m and type(on) == "boolean" then
		Combat.Block(m, on)
	end
end

function Handlers.Throw(player, face)
	local m = myBody(player)
	if m and V.Dir(face) and Combat.Throw(m, face) and m:GetAttribute("Action") == "throw" then -- (not breaking free of one)
		Track.Used(player, "Grab")
	end
end

function Handlers.Burst(player)
	local m = myBody(player)
	if m then
		Combat.Burst(m)
	end
end

function Handlers.Dodge(player, dir)
	local m = myBody(player)
	if m and V.Dir(dir) then
		Combat.Dodge(m, dir)
	end
end

-- KNOCKOUT: the recovery special (once per airtime; the server checks the ruleset and the air)
function Handlers.Recover(player, face)
	local m = myBody(player)
	if m and V.Dir(face) then
		Combat.Recover(m, face)
	end
end

-- REPORT: { Target = userId, Category, Note } about someone from their last match
function Handlers.Report(player, t)
	local ok, text = Reports.Send(player, t)
	if ok then
		Track.Reported(player, t.Category)
	end
	Net:FireClient(player, "ReportResult", { Ok = ok, Text = text })
end

-- FEEDBACK: { Kind, Text } to the makers of the game
function Handlers.Feedback(player, t)
	local ok, text = Feedback.Send(player, t)
	Net:FireClient(player, "FeedbackResult", { Ok = ok, Text = text })
end

-- ANALYTICS: what this player's screens saw (opened, looked at, pressed). Track checks every word of it, and takes
-- only what a screen may say: never a win, a purchase or a reward
function Handlers.Ui(player, t)
	Track.Ui(player, t)
end

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h and Security.Allow(player, msg) then
		if Security.Group(msg) == "Combat" then
			Fair.Input(player)
		end
		-- one failing request never stops the others; the reason goes to Output so it can be fixed
		Report.Run("request " .. msg .. " from " .. player.Name, h, player, ...)
	end
end)

Party.Init(Net, MatchManager)

-- who may queue: nil, or why not
local function allowed(player, mode)
	local d = Profile.Get(player)
	if not d then
		return "STILL LOADING YOUR DATA"
	end
	if mode.Ranked then
		if not Profile.Loaded(player) then
			return "RANKED IS OFF: YOUR DATA DID NOT LOAD"
		end
		if not d.TutorialDone then
			return "FINISH THE TUTORIAL FIRST"
		end
		if Progression.LevelOf(d.Prog.Xp) < Modes.RankedLevel then
			return "RANKED OPENS AT LEVEL " .. Modes.RankedLevel
		end
	end
	return Fair.Block(player, mode)
end

-- a rule that cost them something: counted with the behaviour score before and after it
local function fined(player, kind, mode, inst, fn, ...)
	local rec = Fair.Of(player)
	local before = rec and rec.Score
	fn(...)
	rec = Fair.Of(player)
	Track.Penalty(player, kind, mode and mode.Id, before, rec and rec.Score, inst and inst.Id)
end

local function startOnline(mode, seats)
	return MatchManager.Group("online", nil, seats, mode.Size, { Mode = mode, Level = "Normal" }) ~= nil
end
Matchmaker.Init(Net, {
	Allow = allowed,
	Skill = Ranks.Skill,
	Start = startOnline,
	Cross = CrossServer,
	Dodged = function(player, mode)
		if not closing then
			fined(player, "Dodge", mode, nil, Fair.Dodged, player, mode)
		end
	end,
	Pool = Fair.Pool,
	Delay = function(player)
		return Reports.Slow(player) and FairConfig.SlowSeconds or 0
	end,
})
local why = {} -- [player] = "afk" while they are being taken out for it
Fair.Init(Net, {
	Kick = function(player, inst)
		why[player] = "afk"
		local wait = FairConfig.Time(FairConfig.Cooldown(Fair.Of(player) or FairConfig.Blank(), FairConfig.Group(inst.Mode), Fair.Now()))
		leave(player, nil, "Away")
		why[player] = nil
		Net:FireClient(player, "Removed", "YOU WERE AWAY, SO THE MATCH WENT ON WITHOUT YOU. ONLINE OPENS AGAIN IN " .. wait)
		CrossServer.Home(player)
	end,
	Lost = Ranks.Lost,
	Snapshot = Ranks.Snapshot,
	Restore = Ranks.Restore,
})
CrossServer.Init(Net, Matchmaker, { Start = startOnline })
MatchManager.Init(Net, {
	PartyLeft = function(inst, player)
		Party.MatchEnded(inst, player)
	end,
	-- the player's cosmetics ride on the body, for the versus and results screens
	Spawned = function(player, _, _, m)
		dress(player, m)
	end,
	Started = function(inst)
		if inst.Kind == "online" then
			Fair.Start(inst)
			Ranks.Start(inst)
		end
		local cpu = inst.Kind ~= "online" and MatchManager.Cpu(inst)
		Track.Started(inst, cpu and cpu:GetAttribute("CpuLevel"))
	end,
	-- out of a running online match (never counted while the whole server is closing)
	Left = function(inst, player, _, phase, hold)
		for _, row in ipairs(inst.Log and inst.Log.Players or {}) do
			row.Left = row.Left or row.Id == player.UserId
		end
		if closing then
			return
		end
		if not inst.Ranked and phase == "intro" and inst.Match.st.Round == 1 and not why[player] then
			fined(player, "Dodge", inst.Mode, inst, Fair.Dodged, player, inst.Mode) -- (casual: gone before the first bell)
		else
			fined(player, why[player] and "Away" or hold and "Disconnect" or "Leave", inst.Mode, inst, Fair.Left, player, inst.Mode, why[player] or "leave", hold ~= nil)
		end
	end,
	Returned = function(inst, player)
		for _, row in ipairs(inst.Log and inst.Log.Players or {}) do
			if row.Id == player.UserId then
				row.Left = false
			end
		end
		Fair.Returned(player)
		Fair.Watch(inst, player)
	end,
	MatchOver = function(inst, champ, seconds, forfeit)
		if inst.Kind == "party" then
			Track.Finished(inst, champ, seconds, forfeit)
			return -- (friends: no rewards, nothing recorded)
		end
		for slot = 1, inst.Size or 2 do
			local o = inst.Slots[slot]
			if o and not MatchManager.IsCpu(o) then
				local side = DuelConfig.TeamOf(slot)
				local won = side == champ
				local f = DuelConfig.Roster[o:GetAttribute("Fighter") or 0]
				local perfects, low = inst.Match:Feats(side)
				local c = { Won = won, Seconds = seconds, Forfeit = forfeit, Fighter = f and f.Name, Perfects = perfects, Comeback = won and low }
				if inst.Kind == "online" then
					-- the players who started on the other side (also the ones who left since)
					local foes = {}
					for _, row in ipairs(inst.Log and inst.Log.Players or {}) do
						if row.Side ~= side then
							table.insert(foes, row.Id)
						end
					end
					table.sort(foes)
					if #foes > 0 then
						c.Mode, c.Online, c.Opponent = inst.Mode.Id, true, table.concat(foes, "+")
					else
						c.Mode, c.Cpu = "Cpu", "Normal" -- a casual match filled up with CPUs pays like one
					end
					Fair.Finished(o)
					if inst.Ranked and champ ~= 0 then
						local alone = false -- a teammate who left costs you no points
						for _, row in ipairs(inst.Log and inst.Log.Players or {}) do
							alone = alone or row.Left and row.Side == side and row.Id ~= o.UserId
						end
						Track.Ranked(o, inst.Mode, Ranks.Result(o, inst.Mode, won, alone))
					end
				else
					local cpu = MatchManager.Cpu(inst)
					c.Mode, c.Cpu = inst.Kind == "arcade" and "Arcade" or "Cpu", cpu and cpu:GetAttribute("CpuLevel")
				end
				local a = arcade[o]
				c.Clear = a ~= nil and won and a.Stage >= #a.Ladder
				if a then
					setArcade(o, a.Stage, #a.Ladder, c.Clear and "clear" or (won and "won" or "lost"))
				end
				local paid = Rewards.Match(o, c)
				if paid then
					Track.MatchPay(o, paid, c)
				end
				if a and won then
					Track.Arcade(o, a.Stage, c.Fighter)
				end
				boards(o)
				if c.Clear then
					Progress.Arcade(o, c.Fighter)
				end
			end
		end
		Track.Finished(inst, champ, seconds, forfeit)
	end,
})

local combatHooks = table.clone(MatchManager.Combat)
-- missions count damaging hits in real matches (not training, not the tutorial)
combatHooks.OnDamage = function(attacker, _, info, combo, amount)
	local p = MatchManager.Combat.PlayerOf(attacker)
	local inst = p and MatchManager.Of(p)
	if inst and Progress.Real[inst.Kind] then
		Progress.Hit(p, info, combo, attacker)
		Fair.Hit(p, amount)
		Track.Hit(p, info, combo, amount)
	end
end
combatHooks.OnParry = function(victim)
	local p = MatchManager.Combat.PlayerOf(victim)
	if p then
		Track.Parried(p)
	end
end
Combat.Init(Net, combatHooks)

-- a Roblox game invite (launch data, JSON { c = party code, j = server }) or a party teleport (teleport
-- data { c = code }) brought this player: into the party. Launch data can take a few seconds to arrive
local HttpService = game:GetService("HttpService")
local function joinData(player)
	for _ = 1, 10 do
		if not player.Parent then
			return
		end
		local ok, jd = pcall(function()
			return player:GetJoinData()
		end)
		if ok and type(jd) == "table" then
			local td = jd.TeleportData
			if type(td) == "table" and type(td.m) == "string" then -- a match across servers: this is its server
				CrossServer.Arrive(player, td.m)
				return
			end
			if type(td) == "table" and type(td.c) == "string" then
				Party.Join(player, td.c)
				return
			end
			local ld = jd.LaunchData
			if type(ld) == "string" and ld ~= "" and #ld <= 200 then
				local okJson, data = pcall(HttpService.JSONDecode, HttpService, ld)
				if okJson then
					Party.Arrived(player, data)
				end
				return
			end
		end
		task.wait(1)
	end
end

local function arrive(player)
	player:SetAttribute("Slot", 0)
	player:SetAttribute("MatchId", 0)
	task.spawn(Settings.Load, player)
	task.spawn(join, player)
	task.spawn(joinData, player)
	-- a ranked match held for them: on this server, or on another one
	if not MatchManager.Return(player) then
		task.spawn(CrossServer.Back, player)
	end
end
Players.PlayerAdded:Connect(arrive)
Players.PlayerRemoving:Connect(function(player)
	-- a ranked disconnect keeps their place for a while (never when the whole server is going down)
	local mid = MatchManager.Mid(player)
	local hold = mid and mid.Ranked and not closing and Modes.Hold or nil
	if hold then
		CrossServer.Remember(player.UserId, mid.Id)
	end
	leave(player, hold, not closing and mid and "Disconnect" or nil)
	Party.PlayerRemoving(player)
	Track.Leaving(player)
	Settings.Leave(player)
	Leaderboard.Flush(player)
	Profile.Leave(player)
	Security.Forget(player)
	Fair.Forget(player)
	Ranks.Forget(player)
	Reports.Forget(player)
	lastPick[player] = nil
	lastEmote[player] = nil
end)
-- whoever was here before this script (the first player of a match server or a party's new server often is)
for _, p in ipairs(Players:GetPlayers()) do
	arrive(p)
end
-- cosmetics changed in the shop: the body in the arena shows them too
Profile.OnChanged = function(player)
	local m = slotOf(player) and player.Character
	if m then
		dress(player, m)
	end
end

-- counting: once a second
local nextTrack = 0
local function trackStep()
	if os.clock() >= nextTrack then
		nextTrack = os.clock() + 1
		Track.Tick()
		Insights.Step()
	end
end

-- each part runs on its own: an error in one (reported, see Report) never freezes the matches
RunService.Heartbeat:Connect(function(dt)
	Report.Run("combat step", Combat.Step, dt)
	Report.Run("match step", MatchManager.Step, dt)
	Report.Run("matchmaking", Matchmaker.Step)
	Report.Run("tutorial step", Lessons.Step, dt)
	Report.Run("fair play", Fair.Step, dt, MatchManager.Of)
	Report.Run("leaderboard step", Leaderboard.Step)
	Report.Run("og step", OG.Step)
	Report.Run("tracking step", trackStep)
	Report.Run("ranks step", Ranks.Step, Players:GetPlayers())
end)
