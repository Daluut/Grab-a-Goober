--[[
	PARTY  (ServerScriptService.Duels.Party)   play with friends: 1V1 or 2V2
	A party lives on this server: up to DuelConfig.Party.Max members, one HOST. Ways in:
	  a CODE (Party.Join), an INVITE from a member to a player on this server (Party.Invite, answered with
	  Party.Answer within InviteTime), or a Roblox GAME INVITE whose launch data names the code and this
	  server (Party.Arrived: on another server the friend is sent here first).
	Each member has a side (Team 1 left, 2 right) and a fighter. The host picks the mode ("1v1" | "2v2") and
	the stage, then starts: 1V1 needs exactly two members, one a side; 2V2 two a side at most, empty seats
	are CPU fighters (always shown as CPU). What the party is FOR is its plan: "Casual2" | "Ranked2" (one or two
	friends go online together, Party.Queue) or "Private" (the match described here, Party.Start). The match is a "party" match instance (MatchManager.Party);
	when anyone leaves it, everyone is back in the party lobby.
	Server -> client Net: "Party" snapshot | false (not in a party), "PartyInvite" { Code, From, Plan, Mode },
	  "PartyNote" text (someone joined / left, why a start was refused)
	Snapshot: { Code, Plan, Mode, MapId, InMatch, Host = userId, Members = { { UserId, Name, Team, Fighter, Host } } }

	Party.Init(net, MatchManager)   Party.Create(p)   Party.Join(p, code) -> ok, why   Party.Leave(p)
	Party.Invite(p, userId)   Party.Answer(p, code, yes)   Party.SetTeam(p, team)   Party.SetMode(p, mode)
	Party.SetPlan(p, plan)   Party.SetMap(p, mapId)   Party.SetFighter(p, n)   Party.Kick(p, userId)   Party.Start(p) -> ok, why
	Party.Of(p) -> party   Party.Seats(party) -> seats | nil, why   Party.MatchEnded(inst, leaver)
	Party.Arrived(p, launchData)   Party.Code() -> a new unused code
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Track = require(script.Parent:WaitForChild("Track"))

local Party = {}
local P = DuelConfig.Party
local net, MM
local parties = {} -- [code] = party
local of = {} -- [player] = party
local invites = {} -- [player] = { [code] = expires (os.clock) }
local asked = {} -- [player] = { [userId they invited] = when }

local function members(pt)
	return pt.Members
end

local function snapshot(pt)
	local list = {}
	for _, p in ipairs(members(pt)) do
		table.insert(list, { UserId = p.UserId, Name = p.DisplayName, Team = pt.Team[p], Fighter = pt.Fighter[p], Host = p == pt.Host })
	end
	return { Code = pt.Code, Plan = pt.Plan, Mode = pt.Mode, Rules = pt.Rules, MapId = pt.MapId, InMatch = pt.InMatch == true, Host = pt.Host.UserId, Members = list }
end

local function send(pt)
	local snap = snapshot(pt)
	for _, p in ipairs(members(pt)) do
		net:FireClient(p, "Party", snap)
	end
end

local function note(pt, text, except)
	for _, p in ipairs(members(pt)) do
		if p ~= except then
			net:FireClient(p, "PartyNote", text)
		end
	end
end

function Party.Code()
	for _ = 1, 200 do
		local c = ""
		for _ = 1, P.CodeLength do
			local i = math.random(1, #P.CodeChars)
			c ..= P.CodeChars:sub(i, i)
		end
		if not parties[c] then
			return c
		end
	end
	return nil
end

local function teamCount(pt, team)
	local n = 0
	for _, p in ipairs(members(pt)) do
		if pt.Team[p] == team then
			n += 1
		end
	end
	return n
end

local function fighterOf(p)
	local n = p:GetAttribute("Fighter")
	return (type(n) == "number" and DuelConfig.Roster[n]) and n or 1
end

local function add(pt, p)
	table.insert(pt.Members, p)
	of[p] = pt
	pt.Team[p] = teamCount(pt, 1) <= teamCount(pt, 2) and 1 or 2
	pt.Fighter[p] = pt.Fighter[p] or fighterOf(p)
	p:SetAttribute("PartyCode", pt.Code)
end

function Party.Of(p)
	return of[p]
end

function Party.Create(p, plan)
	Party.Leave(p)
	local code = Party.Code()
	if not code then
		return nil
	end
	local pt = { Code = code, Host = p, Members = {}, Team = {}, Fighter = {}, Plan = DuelConfig.Party.Plans[plan] and plan or "Casual2", Mode = "1v1", Rules = "Duel", MapId = "Random", InMatch = false }
	parties[code] = pt
	add(pt, p)
	send(pt)
	return pt
end

function Party.Join(p, code)
	if type(code) ~= "string" or #code > 12 then
		return false, "bad"
	end
	code = code:upper()
	local pt = parties[code]
	if not pt then
		net:FireClient(p, "PartyNote", "NO PARTY WITH CODE " .. code:gsub("[^%w]", ""))
		return false, "none"
	end
	if of[p] == pt then
		return true
	end
	if #pt.Members >= P.Max then
		net:FireClient(p, "PartyNote", "THAT PARTY IS FULL")
		return false, "full"
	end
	Party.Leave(p)
	add(pt, p)
	note(pt, p.DisplayName:upper() .. " JOINED", p)
	Track.PartyJoined(p)
	send(pt)
	return true
end

function Party.Leave(p)
	local pt = of[p]
	if not pt then
		return
	end
	of[p] = nil
	p:SetAttribute("PartyCode", "")
	for i = #pt.Members, 1, -1 do
		if pt.Members[i] == p then
			table.remove(pt.Members, i)
		end
	end
	pt.Team[p], pt.Fighter[p] = nil, nil
	if p.Parent then
		net:FireClient(p, "Party", false)
	end
	if #pt.Members == 0 then
		parties[pt.Code] = nil
		return
	end
	if pt.Host == p then
		pt.Host = pt.Members[1]
	end
	note(pt, p.DisplayName:upper() .. " LEFT THE PARTY")
	send(pt)
end

-- a member asks a player on this server to join
function Party.Invite(p, userId)
	local pt = of[p]
	if not pt or type(userId) ~= "number" then
		return false
	end
	local target = Players:GetPlayerByUserId(userId)
	if not target or target == p or of[target] == pt or #pt.Members >= P.Max then
		return false
	end
	-- one at a time from each player, and a pause after it (accepted, turned down or ignored): no pop-up spam
	local last = asked[p] and asked[p][userId]
	if last and os.clock() - last < P.InviteGap then
		net:FireClient(p, "PartyNote", "YOU JUST INVITED " .. target.DisplayName:upper())
		return false
	end
	asked[p] = asked[p] or {}
	asked[p][userId] = os.clock()
	invites[target] = invites[target] or {}
	invites[target][pt.Code] = os.clock() + P.InviteTime
	net:FireClient(target, "PartyInvite", { Code = pt.Code, From = p.DisplayName, Plan = pt.Plan, Mode = pt.Mode })
	net:FireClient(p, "PartyNote", "INVITE SENT TO " .. target.DisplayName:upper())
	Track.Invited(p, target)
	return true
end

function Party.Answer(p, code, yes)
	local list = invites[p]
	local t = type(code) == "string" and list and list[code]
	if not t then
		return false
	end
	list[code] = nil
	Track.InviteAnswer(p, os.clock() > t and "Expired" or yes and "Accepted" or "Declined")
	if not yes or os.clock() > t then
		return false
	end
	return Party.Join(p, code)
end

function Party.SetTeam(p, team)
	local pt = of[p]
	if not pt or pt.InMatch or (team ~= 1 and team ~= 2) or pt.Team[p] == team then
		return
	end
	if teamCount(pt, team) >= 2 then
		net:FireClient(p, "PartyNote", "THAT SIDE IS FULL")
		return
	end
	pt.Team[p] = team
	send(pt)
end

-- what the party is for (DuelConfig.Party.Plans): the host decides
function Party.SetPlan(p, plan)
	local pt = of[p]
	if pt and pt.Host == p and not pt.InMatch and type(plan) == "string" and DuelConfig.Party.Plans[plan] and pt.Plan ~= plan then
		pt.Plan = plan
		send(pt)
	end
end

function Party.SetMode(p, mode)
	local pt = of[p]
	-- "ko" is a 1V1 on the KNOCKOUT rules (private matches only)
	if pt and pt.Host == p and not pt.InMatch and (mode == "1v1" or mode == "2v2" or mode == "ko") then
		pt.Mode = mode == "ko" and "1v1" or mode
		pt.Rules = mode == "ko" and "Knockout" or "Duel"
		send(pt)
	end
end

-- mapId: "Random" or a fight stage (checked by the caller)
function Party.SetMap(p, mapId)
	local pt = of[p]
	if pt and pt.Host == p and not pt.InMatch and type(mapId) == "string" then
		pt.MapId = mapId
		send(pt)
	end
end

function Party.SetFighter(p, n)
	local pt = of[p]
	if pt and not pt.InMatch and type(n) == "number" and DuelConfig.Roster[n] then
		pt.Fighter[p] = n
		send(pt)
	end
end

function Party.Kick(p, userId)
	local pt = of[p]
	local target = type(userId) == "number" and Players:GetPlayerByUserId(userId)
	if pt and pt.Host == p and target and target ~= p and of[target] == pt and not pt.InMatch then
		Party.Leave(target)
		net:FireClient(target, "PartyNote", "THE HOST REMOVED YOU FROM THE PARTY")
	end
end

-- the seats of a match for the party's mode, or nil and why not
function Party.Seats(pt)
	local n1, n2 = teamCount(pt, 1), teamCount(pt, 2)
	if #pt.Members < P.MinPlayers then
		return nil, "INVITE A FRIEND FIRST"
	end
	if pt.Mode == "1v1" and not (n1 == 1 and n2 == 1 and #pt.Members == 2) then
		return nil, "1V1 NEEDS TWO PLAYERS, ONE ON EACH SIDE"
	end
	if n1 > 2 or n2 > 2 then
		return nil, "TWO PLAYERS A SIDE AT MOST"
	end
	local seats, used = {}, {}
	local nextSlot = { [1] = { 1, 3 }, [2] = { 2, 4 } }
	for _, p in ipairs(members(pt)) do
		local t = pt.Team[p]
		local slot = table.remove(nextSlot[t], 1)
		table.insert(seats, { Player = p, Slot = slot, Fighter = pt.Fighter[p] })
		used[pt.Fighter[p]] = true
	end
	if pt.Mode == "2v2" then -- empty seats: CPU fighters the party is not using
		for t = 1, 2 do
			for _, slot in ipairs(nextSlot[t]) do
				local pool = {}
				for i = 1, #DuelConfig.Roster do
					if not used[i] then
						table.insert(pool, i)
					end
				end
				local f = #pool > 0 and pool[math.random(1, #pool)] or math.random(1, #DuelConfig.Roster)
				used[f] = true
				table.insert(seats, { Slot = slot, Fighter = f })
			end
		end
	end
	table.sort(seats, function(a, b)
		return a.Slot < b.Slot
	end)
	return seats
end

function Party.Start(p, mapId)
	local pt = of[p]
	if not pt or pt.Host ~= p or pt.InMatch then
		return false
	end
	local seats, why = Party.Seats(pt)
	if not seats then
		net:FireClient(p, "PartyNote", why)
		return false, why
	end
	for _, q in ipairs(members(pt)) do
		if MM.Mid(q) then
			net:FireClient(p, "PartyNote", q.DisplayName:upper() .. " IS STILL IN A MATCH")
			return false, "mid"
		end
	end
	pt.InMatch = true
	local inst = MM.Party(p, seats, pt.Mode, mapId, pt.Rules)
	if not inst then
		pt.InMatch = false
		send(pt)
		return false, "busy"
	end
	inst.PartyCode = pt.Code
	send(pt)
	return true
end

-- the host puts the party in line for an online 2V2: one player (a partner is found) or two friends together
function Party.Queue(p, modeId, join)
	local pt = of[p]
	if not pt or pt.Host ~= p or pt.InMatch then
		return false
	end
	if #pt.Members > 2 then
		net:FireClient(p, "PartyNote", "ONLINE 2V2: TWO FRIENDS AT MOST")
		return false
	end
	for _, q in ipairs(members(pt)) do
		if MM.Mid(q) then
			net:FireClient(p, "PartyNote", q.DisplayName:upper() .. " IS STILL IN A MATCH")
			return false
		end
	end
	local fs = {}
	for i, q in ipairs(members(pt)) do
		fs[i] = pt.Fighter[q]
	end
	local ok, why = join(table.clone(members(pt)), modeId, fs)
	if not ok then
		note(pt, why)
	end
	return ok
end

-- the party match is over (someone left it): everyone is back in the lobby
function Party.MatchEnded(inst, leaver)
	local pt = inst and inst.PartyCode and parties[inst.PartyCode]
	if not pt then
		return
	end
	pt.InMatch = false
	if leaver and leaver.Parent and of[leaver] == pt then
		note(pt, leaver.DisplayName:upper() .. " LEFT THE MATCH", leaver)
	end
	send(pt)
end

-- a Roblox game invite brought this player: { c = code, j = server JobId }. Another server: go there first
-- (TeleportAsync with ServerInstanceId); this server: join the party
function Party.Arrived(p, data)
	if type(data) ~= "table" then
		return
	end
	local code, job = data.c, data.j
	if type(job) == "string" and #job > 0 and #job <= 64 and job:match("^[%w%-]+$") and job ~= game.JobId then
		local TeleportService = game:GetService("TeleportService")
		local ok = pcall(function()
			local opts = Instance.new("TeleportOptions")
			opts.ServerInstanceId = job
			opts:SetTeleportData({ c = type(code) == "string" and code:sub(1, 12) or nil })
			TeleportService:TeleportAsync(game.PlaceId, { p }, opts)
		end)
		if ok then
			return
		end
	end
	if type(code) == "string" then
		Party.Join(p, code)
	end
end

function Party.PlayerRemoving(p)
	invites[p], asked[p] = nil, nil
	Party.Leave(p)
end

function Party.Init(remote, matchManager)
	Track.Duo = function(p)
		return of[p] ~= nil and #of[p].Members > 1
	end
	net, MM = remote, matchManager
end

return Party
