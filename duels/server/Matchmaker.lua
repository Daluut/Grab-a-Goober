--[[
	MATCHMAKER  (ServerScriptService.Duels.Matchmaker)   the four online queues, on this server
	A ticket is one player, or two friends from a party, waiting for one mode. Every Modes.Tick seconds the
	tickets of each mode are paired by Modes.Group: the longest wait first, the nearest skill, and a window that
	widens as they wait. This server's own players come first; a ticket that has waited Modes.Cross.After
	seconds is also offered to other servers (Duels.CrossServer).
	"MATCH FOUND" shows for Modes.FoundTime seconds, then the match starts. If someone goes away in that time
	the others go back in line and keep the time they had waited.
	CASUAL offers CPU fighters after Modes.CpuAfter seconds (Matchmaker.FillCpu), always labelled CPU. RANKED
	never has one from the start.

	Shown to the client by the player's attributes: Queue (mode id, "" = not waiting), QueueAt (server time),
	QueueFound (true while MATCH FOUND shows).

	Matchmaker.Join(players, modeId, fighters) -> ok, why   Matchmaker.Leave(player, why)   Matchmaker.Of(player)
	Matchmaker.FillCpu(player)   Matchmaker.Step()   Matchmaker.Tickets(modeId) -> list
	Init(net, matchManager, hooks): Skill(player, mode) -> number, Allow(player, mode) -> nil | why not,
	Pool(player) -> "" | "Low" (only meet inside their pool), Delay(player) -> seconds before they are paired,
	Start(mode, seats) -> true when the match started, Dodged(player, mode), Cross (Duels.CrossServer, optional)
]]
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Modes = require(RS.Duels:WaitForChild("Modes"))

local Matchmaker = {}
local net, hooks
local queues, of, found = {}, {}, {}
for _, m in ipairs(Modes.List) do
	queues[m.Id] = {}
end
local nextTick = 0

local function now()
	return DuelConfig.Now()
end

local function show(t, on)
	for _, p in ipairs(t.Players) do
		p:SetAttribute("Queue", on and t.Mode.Id or "")
		p:SetAttribute("QueueAt", on and t.At or 0)
		p:SetAttribute("QueueFound", on and t.Found == true)
	end
end

local function drop(t)
	local q = queues[t.Mode.Id]
	local i = table.find(q, t)
	if i then
		table.remove(q, i)
	end
	for _, p in ipairs(t.Players) do
		if of[p] == t then
			of[p] = nil
		end
	end
	show(t, false)
end

function Matchmaker.Of(player)
	return of[player]
end

function Matchmaker.Tickets(id)
	return queues[id]
end

function Matchmaker.Join(players, modeId, fighters)
	local mode = Modes.Get(modeId)
	if not mode or #players < 1 or #players > mode.Size / 2 then
		return false, "NOT POSSIBLE"
	end
	for _, p in ipairs(players) do
		local why = hooks.Allow and hooks.Allow(p, mode)
		if why then
			return false, #players > 1 and (p.DisplayName:upper() .. ": " .. why) or why
		end
	end
	local skills = {}
	for i, p in ipairs(players) do
		Matchmaker.Leave(p)
		skills[i] = hooks.Skill and hooks.Skill(p, mode) or Modes.StartSkill
	end
	local t = { Id = HttpService:GenerateGUID(false), Mode = mode, Players = table.clone(players), Fighters = {}, Skill = Modes.Strength(skills), At = now(), Pool = "", Delay = 0 }
	for i, p in ipairs(players) do
		t.Fighters[p] = fighters[i]
		of[p] = t
		if hooks.Pool and hooks.Pool(p) ~= "" then
			t.Pool = hooks.Pool(p)
		end
		t.Delay = math.max(t.Delay, hooks.Delay and hooks.Delay(p) or 0)
	end
	table.insert(queues[mode.Id], t)
	show(t, true)
	return true
end

-- a new fighter for the wait that is on
function Matchmaker.SetFighter(player, n)
	local t = of[player]
	if t then
		t.Fighters[player] = n
	end
end

local function note(p, text)
	if net and p.Parent then
		net:FireClient(p, "PartyNote", text)
	end
end

-- out of line. A friend waiting with them comes out too; a match already found counts as a dodge
function Matchmaker.Leave(player, why)
	local t = of[player]
	if not t then
		return false
	end
	local f = t.Found and found[t]
	drop(t)
	Analytics.Event(player, "QueueSeconds", math.floor(now() - t.At), t.Mode.Id, "Left")
	for _, p in ipairs(t.Players) do
		if p ~= player then
			note(p, player.DisplayName:upper() .. (why or " LEFT THE QUEUE"))
		end
	end
	if hooks.Cross then
		hooks.Cross.Withdraw(t)
	end
	if f then -- the others go back in line with the time they had
		if hooks.Dodged then
			hooks.Dodged(player, t.Mode)
		end
		for _, o in ipairs(f.All) do
			found[o] = nil
			o.Found = false
			if o ~= t then
				show(o, true)
				for _, p in ipairs(o.Players) do
					note(p, "A PLAYER LEFT. LOOKING AGAIN")
				end
			end
		end
	end
	return true
end

-- seats for the match: the first team in slots 1 and 3, the second in 2 and 4; empty ones are CPU fighters
local function seatsOf(teams, size)
	local seats = {}
	for team = 1, 2 do
		local slot = team
		for _, t in ipairs(teams[team] or {}) do
			for _, p in ipairs(t.Players) do
				table.insert(seats, { Player = p, Slot = slot, Fighter = t.Fighters[p] })
				slot += 2
			end
		end
		while slot <= size do
			table.insert(seats, { Slot = slot })
			slot += 2
		end
	end
	return seats
end
Matchmaker.SeatsOf = seatsOf

local function announce(teams)
	local all = {}
	for team = 1, 2 do
		for _, t in ipairs(teams[team] or {}) do
			table.insert(all, t)
		end
	end
	local f = { Teams = teams, All = all, At = now() }
	for _, t in ipairs(all) do
		t.Found = true
		found[t] = f
		show(t, true)
	end
	return f
end

local function start(f)
	local mode = f.All[1].Mode
	local seats = seatsOf(f.Teams, mode.Size)
	for _, t in ipairs(f.All) do
		found[t] = nil
		t.Found = false
		drop(t)
		if hooks.Cross then
			hooks.Cross.Withdraw(t)
		end
	end
	local waited = now()
	local ok = hooks.Start(mode, seats)
	for _, t in ipairs(ok and f.All or {}) do
		for _, p in ipairs(t.Players) do
			Analytics.Event(p, "QueueSeconds", math.floor(waited - t.At), mode.Id, "Found")
		end
	end
	if not ok then -- every arena is in use: back in line, same waiting time
		for _, t in ipairs(f.All) do
			table.insert(queues[mode.Id], t)
			for _, p in ipairs(t.Players) do
				of[p] = t
			end
			show(t, true)
		end
	end
end

-- CASUAL: stop waiting and fill the empty seats with CPU fighters, as long as the offer is up
function Matchmaker.FillCpu(player)
	local t = of[player]
	if not t or t.Found or t.Mode.Ranked or now() - t.At < Modes.CpuAfter then
		return false
	end
	announce({ { t }, {} })
	return true
end

function Matchmaker.Step()
	local at = now()
	for t, f in pairs(table.clone(found)) do
		if found[t] == f and at - f.At >= Modes.FoundTime then
			start(f)
		end
	end
	if at < nextTick then
		return
	end
	nextTick = at + Modes.Tick
	for _, mode in ipairs(Modes.List) do
		for _, pool in ipairs(Modes.Pools) do
			for _ = 1, 20 do
				local free = {}
				for _, t in ipairs(queues[mode.Id]) do
					if not t.Found and not t.Away and t.Pool == pool and at - t.At >= t.Delay then
						table.insert(free, t)
					end
				end
				local teams = #free > 1 and Modes.Group(free, mode, at)
				if not teams then
					break
				end
				announce(teams)
			end
		end
	end
	if hooks.Cross then
		hooks.Cross.Step(at)
	end
end

function Matchmaker.Init(remote, h)
	net, hooks = remote, h or {}
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("Queue", "")
	end
end

return Matchmaker
