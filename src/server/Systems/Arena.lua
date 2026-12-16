--[[
	SYSTEM: ARENA  (ModuleScript in ServerScriptService.Systems)
	Matchmade PvP in the Colosseum: Ranked 1v1, Casual 2v2 and Ranked 2v2 (Content.PvPModes).
	Solo queue per mode; when enough players are waiting a match starts:
	  everyone is moved to the Colosseum and healed, a 3 s countdown runs, then only the two teams
	  can hurt each other (and nobody outside the match can touch them). A team is out when all its
	  fighters are K.O.'d. Ranked matches move rating (Elo); casual ones only pay gold and XP.
	Leaving the game or the queue mid-match counts as a loss. A match ends as a draw after MaxTime.
	Client messages: ArenaQueue(modeId), ArenaLeave()
	Server -> client: "ArenaQueue" (modeId or nil, waiting, needed), "MatchStart" (modeId, countdown, teamNames),
	                  "MatchEnd" ({ Win, Draw, Delta, Mode })
	Casual 1v1 is the free-for-all Colosseum itself (no queue, no rating).
]]
local Players = game:GetService("Players")

local Arena = {}
local COUNTDOWN, MAX_TIME = 3, 180
local Queues = {} -- [modeId] = { player, ... }
local QueuedIn = {} -- [player] = modeId
local MatchOf = {} -- [player] = match
local ctx

local function mode(id)
	for _, m in ipairs(ctx.Content.PvPModes) do
		if m.Id == id then
			return m
		end
	end
end

local function removeFromQueue(player)
	local id = QueuedIn[player]
	if not id then
		return
	end
	QueuedIn[player] = nil
	local q = Queues[id]
	for i = #q, 1, -1 do
		if q[i] == player then
			table.remove(q, i)
		end
	end
	ctx.Net:FireClient(player, "ArenaQueue", nil)
	for _, p in ipairs(q) do
		ctx.Net:FireClient(p, "ArenaQueue", id, #q, mode(id).Players)
	end
end

local function teamOf(match, player)
	for t, team in ipairs(match.Teams) do
		for _, p in ipairs(team) do
			if p == player then
				return t
			end
		end
	end
end

-- PvP rule used by the combat code: true / false, or nil = not a match fight (normal rules)
function Arena.Hostile(a, b)
	local ma, mb = MatchOf[a], MatchOf[b]
	if not ma and not mb then
		return nil
	end
	if ma ~= mb or not ma.Started or ma.Over then
		return false
	end
	return teamOf(ma, a) ~= teamOf(ma, b)
end

function Arena.InMatch(player)
	return MatchOf[player] ~= nil
end

local function finish(match, winTeam)
	if match.Over then
		return
	end
	match.Over = true
	local m = mode(match.Mode)
	local Profiles = ctx.Profiles
	local deltas = {}
	if winTeam and m.Ranked then
		-- every winner against the matching loser (1v1: one pair, 2v2: two pairs)
		local w, l = match.Teams[winTeam], match.Teams[3 - winTeam]
		for i = 1, #w do
			local pw, pl = w[i], l[i] or l[1]
			if Profiles[pw] and Profiles[pl] then
				local d = ctx.pvpRating(pw, pl)
				deltas[pw], deltas[pl] = d, -d
			end
		end
	end
	for t, team in ipairs(match.Teams) do
		for _, p in ipairs(team) do
			MatchOf[p] = nil
			local prof = Profiles[p]
			if prof and p.Parent then
				local win = winTeam == t
				if win then
					prof.Gold += ctx.Config.PvP.WinGold
					ctx.addXP(p, ctx.Config.PvP.WinXP)
				end
				ctx.Net:FireClient(p, "MatchEnd", { Win = win, Draw = winTeam == nil, Delta = deltas[p] or 0, Mode = match.Mode })
				ctx.sendData(p)
			end
		end
	end
end

-- called by the combat code when a player is K.O.'d; returns true if it was a match K.O.
function Arena.OnKO(victim)
	local match = MatchOf[victim]
	if not match or match.Over then
		return false
	end
	match.Out[victim] = true
	local t = teamOf(match, victim)
	for _, p in ipairs(match.Teams[t]) do
		if not match.Out[p] then
			return true -- a teammate is still standing
		end
	end
	finish(match, 3 - t)
	return true
end

local function start(id)
	local m = mode(id)
	local q = Queues[id]
	local players = {}
	for i = 1, m.Players do
		players[i] = table.remove(q, 1)
		QueuedIn[players[i]] = nil
	end
	local per = m.Players / 2
	local match = { Mode = id, Teams = { {}, {} }, Out = {}, Started = false, Over = false }
	for i, p in ipairs(players) do
		table.insert(match.Teams[i <= per and 1 or 2], p)
		MatchOf[p] = match
	end
	local names = {}
	for t, team in ipairs(match.Teams) do
		names[t] = {}
		for _, p in ipairs(team) do
			local prof = ctx.Profiles[p]
			table.insert(names[t], prof and prof.Name ~= "" and prof.Name or p.DisplayName)
		end
	end
	for _, p in ipairs(players) do
		ctx.Net:FireClient(p, "ArenaQueue", nil)
		ctx.teleportTo(p, m.World)
		local F = ctx.PF[p]
		if F and not F.dead then
			F.hp, F.energy = F.maxHp, F.maxEnergy
			F.model:SetAttribute("HP", F.hp)
		end
		ctx.Net:FireClient(p, "MatchStart", id, COUNTDOWN, names)
	end
	task.delay(COUNTDOWN, function()
		match.Started = true
	end)
	task.delay(COUNTDOWN + MAX_TIME, function()
		finish(match, nil)
	end)
end

function Arena.Init(c)
	ctx = c
	local Handlers, Profiles = ctx.Handlers, ctx.Profiles
	for _, m in ipairs(ctx.Content.PvPModes) do
		if m.Queue then
			Queues[m.Id] = {}
		end
	end

	function Handlers.ArenaQueue(player, F, id)
		local prof = Profiles[player]
		local m = type(id) == "string" and mode(id)
		if not m or not m.Queue or not prof or not prof.Created or MatchOf[player] then
			return
		end
		local w = ctx.WorldById[m.World]
		if prof.Level < (w and w.Level or 1) then
			ctx.notify(player, m.Name .. " needs level " .. w.Level, Color3.fromRGB(255, 120, 120))
			return
		end
		removeFromQueue(player)
		QueuedIn[player] = id
		local q = Queues[id]
		table.insert(q, player)
		if #q >= m.Players then
			start(id)
		else
			for _, p in ipairs(q) do
				ctx.Net:FireClient(p, "ArenaQueue", id, #q, m.Players)
			end
		end
	end

	function Handlers.ArenaLeave(player)
		removeFromQueue(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		removeFromQueue(player)
		if MatchOf[player] then
			Arena.OnKO(player) -- leaving is a forfeit
			MatchOf[player] = nil
		end
	end)
end

return Arena
