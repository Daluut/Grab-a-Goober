--[[
	CROSS SERVER  (ServerScriptService.Duels.CrossServer)   finding a match with players on other servers
	Players who have waited Modes.Cross.After seconds are put on a shared list per mode (MemoryStoreSortedMap,
	sorted by skill). Every Poll seconds each server with someone waiting reads the part of the list near them and
	runs the same Modes.Group. The server that makes a group:
	  1. writes a match record (MemoryStoreHashMap): the mode and each seat's UserId and fighter, not ready yet
	  2. claims every ticket with UpdateAsync (fails if another server was first: then it lets them all go)
	  3. marks the record ready
	Every server that sees one of its own tickets claimed by a ready record teleports its own players to a
	reserved server named by the record's id (TeleportOptions.ReservedServerId; ReserveServerAsync is deprecated).
	The reserved server reads the record itself: the id in the teleport data only says where to look, and only
	UserIds in the record get a seat. When everyone is there, or after Arrive seconds, the match starts (casual
	2V2: a CPU for anyone missing) or everyone is sent back with no penalty.

	COMING BACK (ranked): Remember(player, matchId) keeps where a dropped player's match is for Modes.Hold
	seconds; Back(player) when they join any server returns it, and teleports them if it is another server.

	Off in Studio (no other servers there). Every call is wrapped: if the service is down, players simply keep
	waiting on this server. No personal data: UserIds only, and every entry expires by itself.
]]
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Modes = require(RS.Duels:WaitForChild("Modes"))
local Track = require(script.Parent:WaitForChild("Track"))
local X = Modes.Cross

local Cross = { Busy = {}, Host = nil }
local net, MMk, hooks
local lists, matches, rejoin
local nextPoll = {}

function Cross.On()
	return not RunService:IsStudio()
end

-- a reserved server: a private server nobody owns
function Cross.IsReserved()
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

local function try(what, fn)
	local ok, a, b = pcall(fn)
	if not ok then
		warn("[Duels] cross-server " .. what .. ": " .. tostring(a))
	end
	return ok, a, b
end

local function list(mode)
	lists = lists or {}
	if not lists[mode.Id] then
		local ok, m = try("list", function()
			return MemoryStoreService:GetSortedMap("DuelQueue1_" .. mode.Id)
		end)
		lists[mode.Id] = ok and m or nil
	end
	return lists[mode.Id]
end

local function maps()
	if not matches then
		try("maps", function()
			matches = MemoryStoreService:GetHashMap("DuelMatch1")
			rejoin = MemoryStoreService:GetHashMap("DuelRejoin1")
		end)
	end
	return matches, rejoin
end

function Cross.Teleport(players, options, data)
	return try("teleport", function()
		local o = Instance.new("TeleportOptions")
		for k, v in pairs(options) do
			o[k] = v
		end
		if data then
			o:SetTeleportData(data)
		end
		TeleportService:TeleportAsync(game.PlaceId, players, o)
	end)
end

-- off the shared list (cancelled, or matched here)
function Cross.Withdraw(t)
	if t.Posted then
		t.Posted = nil
		local l = list(t.Mode)
		task.spawn(function()
			try("withdraw", function()
				l:RemoveAsync(t.Id)
			end)
		end)
	end
end

local function post(l, t, wall)
	local ids, fs = {}, {}
	for i, p in ipairs(t.Players) do
		ids[i], fs[i] = p.UserId, t.Fighters[p]
	end
	t.Wall = t.Wall or (wall - (DuelConfig.Now() - t.At))
	local ok = try("post", function()
		l:UpdateAsync(t.Id, function(old)
			local v = type(old) == "table" and old or {}
			v.U, v.F, v.S, v.T, v.J, v.P = ids, fs, t.Skill, t.Wall, game.JobId, t.Pool ~= "" and t.Pool or nil
			return v, math.floor(t.Skill)
		end, X.Expire)
	end)
	if ok then
		t.Posted = wall
	end
end

-- my ticket was claimed: go, once the record is ready
local function follow(t, id)
	local m = maps()
	local ok, rec = try("record", function()
		return m:GetAsync(id)
	end)
	if not (ok and type(rec) == "table" and rec.Ready) or t.Away then
		return
	end
	t.Away = true
	for _, p in ipairs(t.Players) do
		Track.Found(p, t.Mode.Id, DuelConfig.Now() - t.At, true)
		p:SetAttribute("QueueFound", true)
	end
	if not Cross.Teleport(t.Players, { ReservedServerId = id }, { m = id }) then
		task.wait(2)
		if not Cross.Teleport(t.Players, { ReservedServerId = id }, { m = id }) then
			t.Away = nil -- (back to waiting; the match server sends the others back)
			Cross.Withdraw(t)
			for _, p in ipairs(t.Players) do
				p:SetAttribute("QueueFound", false)
			end
		end
	end
end

local function claimed(v, wall)
	return v.C ~= nil and wall - (v.CT or 0) < X.Claim
end

-- one look at one mode's list
local function poll(mode, mine)
	local l, m = list(mode), maps()
	if not (l and m) then
		return
	end
	local wall = os.time()
	for _, t in ipairs(mine) do
		if not t.Posted or wall - t.Posted > X.Expire / 3 then
			post(l, t, wall)
		end
	end
	local anchor = mine[1]
	local w = Modes.Window(mode, DuelConfig.Now() - anchor.At)
	local ok, rows = try("read", function()
		return l:GetRangeAsync(Enum.SortDirection.Ascending, X.Rows, { sortKey = math.floor(anchor.Skill - w) - 1 }, { sortKey = math.ceil(anchor.Skill + w) + 1 })
	end)
	if not ok or type(rows) ~= "table" then
		return
	end
	local own, open = {}, {}
	for _, t in ipairs(mine) do
		own[t.Id] = t
	end
	for _, r in ipairs(rows) do
		local v = r.value
		if type(v) == "table" and type(v.U) == "table" and type(v.F) == "table" then
			if claimed(v, wall) then
				if own[r.key] then
					task.spawn(follow, own[r.key], v.C)
				end
			elseif (v.P or "") == anchor.Pool then
				table.insert(open, { Id = r.key, Players = v.U, Fighters = v.F, Skill = tonumber(v.S) or Modes.StartSkill, At = tonumber(v.T) or wall })
			end
		end
	end
	local teams = #open > 1 and Modes.Group(open, mode, wall)
	if not teams then
		return
	end
	local ours = false
	for _, team in ipairs(teams) do
		for _, t in ipairs(team) do
			ours = ours or own[t.Id] ~= nil
		end
	end
	if not ours then
		return -- (their own servers will make it)
	end
	local id = HttpService:GenerateGUID(false)
	local rec = { Mode = mode.Id, Seats = {}, At = wall, Ready = false }
	for team = 1, 2 do
		local slot = team
		for _, t in ipairs(teams[team]) do
			for i, uid in ipairs(t.Players) do
				table.insert(rec.Seats, { U = uid, F = t.Fighters[i], S = slot })
				slot += 2
			end
		end
	end
	if not try("record", function()
		m:SetAsync(id, rec, 300)
	end) then
		return
	end
	local got, all = {}, true
	for _, team in ipairs(teams) do
		for _, t in ipairs(team) do
			local okC, v = try("claim", function()
				return l:UpdateAsync(t.Id, function(old, key)
					if type(old) ~= "table" or claimed(old, wall) then
						return nil
					end
					old.C, old.CT = id, wall
					return old, key
				end, X.Expire)
			end)
			if okC and type(v) == "table" and v.C == id then
				table.insert(got, t.Id)
			else
				all = false
			end
			if not all then
				break
			end
		end
		if not all then
			break
		end
	end
	if all then
		rec.Ready = true
		all = try("ready", function()
			m:SetAsync(id, rec, 300)
		end)
	end
	if not all then
		for _, key in ipairs(got) do
			try("release", function()
				l:UpdateAsync(key, function(old, sk)
					if type(old) ~= "table" or old.C ~= id then
						return nil
					end
					old.C, old.CT = nil, nil
					return old, sk
				end, X.Expire)
			end)
		end
		return
	end
	for _, key in ipairs(got) do
		if own[key] then
			task.spawn(follow, own[key], id)
		end
	end
end
Cross.Poll = poll

function Cross.Step(at)
	Cross.StepHost(at)
	if not Cross.On() then
		return
	end
	for _, mode in ipairs(Modes.List) do
		for _, pool in ipairs(Modes.Pools) do
			local key = mode.Id .. pool
			if at >= (nextPoll[key] or 0) and not Cross.Busy[key] then
				local mine = {}
				for _, t in ipairs(MMk.Tickets(mode.Id)) do
					if not t.Found and not t.Away and t.Pool == pool and at - t.At >= math.max(X.After, t.Delay) then
						table.insert(mine, t)
					end
				end
				if #mine > 0 then
					nextPoll[key] = at + X.Poll + math.random() -- (servers drift apart, so they rarely claim together)
					Cross.Busy[key] = true
					task.spawn(function()
						try("poll", function()
							poll(mode, mine)
						end)
						Cross.Busy[key] = nil
					end)
				end
			end
		end
	end
end

-- ===== the match server =====
-- a player arrived with a match id: their seat if the record says so
function Cross.Arrive(player, id)
	if type(id) ~= "string" or #id > 64 then
		return false
	end
	if not Cross.Host then
		local m = maps()
		local ok, rec = try("record", function()
			return m:GetAsync(id)
		end)
		if not (ok and type(rec) == "table" and rec.Ready and type(rec.Seats) == "table" and Modes.Get(rec.Mode)) then
			return false
		end
		Cross.Host = Cross.Host or { Id = id, Rec = rec, Mode = Modes.Get(rec.Mode), Here = {}, At = DuelConfig.Now() }
	end
	local h = Cross.Host
	if h.Id ~= id or h.Started then
		return false
	end
	for _, s in ipairs(h.Rec.Seats) do
		if s.U == player.UserId then
			h.Here[player.UserId] = player
			Track.ServerReady(player, h.Mode.Id)
			player:SetAttribute("Queue", h.Mode.Id)
			player:SetAttribute("QueueAt", h.At)
			player:SetAttribute("QueueFound", true)
			return true
		end
	end
	return false
end

function Cross.StepHost(at)
	local h = Cross.Host
	if not h or h.Started then
		return
	end
	local here, seats = 0, {}
	for _, s in ipairs(h.Rec.Seats) do
		local p = h.Here[s.U]
		if p and p.Parent then
			here += 1
			table.insert(seats, { Player = p, Slot = s.S, Fighter = DuelConfig.Roster[s.F] and s.F or 1 })
		elseif not h.Mode.Ranked and h.Mode.Size > 2 then
			table.insert(seats, { Slot = s.S })
		end
	end
	if here < #h.Rec.Seats and at - h.At < X.Arrive then
		return
	end
	h.Started = true
	for _, s in ipairs(seats) do
		if s.Player then
			s.Player:SetAttribute("Queue", "")
			s.Player:SetAttribute("QueueFound", false)
		end
	end
	if here > 0 and #seats == h.Mode.Size and hooks.Start(h.Mode, seats, h.Id) then
		return
	end
	for _, s in ipairs(seats) do
		if s.Player then
			net:FireClient(s.Player, "PartyNote", "THE OTHERS DID NOT ARRIVE. NO PENALTY")
			Cross.Home(s.Player)
		end
	end
end

-- from a match server back to a normal one (the menus work here too, so nothing is lost if it fails)
function Cross.Home(player)
	if Cross.On() and Cross.IsReserved() and player.Parent then
		task.spawn(Cross.Teleport, { player }, { ForcePublicServer = true })
		return true
	end
	return false
end

-- ===== coming back to a ranked match =====
function Cross.Remember(userId, token)
	if not Cross.On() then
		return
	end
	local _, r = maps()
	local where = { M = token, T = os.time() + Modes.Hold }
	if Cross.IsReserved() and Cross.Host then
		where.R = Cross.Host.Id
	else
		where.J = game.JobId
	end
	task.spawn(try, "remember", function()
		r:SetAsync(tostring(userId), where, Modes.Hold)
	end)
end

function Cross.Forget(userId)
	if not Cross.On() then
		return
	end
	local _, r = maps()
	task.spawn(try, "forget", function()
		r:RemoveAsync(tostring(userId))
	end)
end

-- a player joined a server: is a ranked match waiting for them? true = on their way there
function Cross.Back(player)
	if not Cross.On() then
		return false
	end
	local _, r = maps()
	local ok, where = try("back", function()
		return r:GetAsync(tostring(player.UserId))
	end)
	if not ok or type(where) ~= "table" or os.time() >= (where.T or 0) then
		return false
	end
	if where.J == game.JobId or (Cross.Host and where.R == Cross.Host.Id) then
		return false -- (it is this server: the match manager seats them itself)
	end
	net:FireClient(player, "PartyNote", "YOUR RANKED MATCH IS WAITING. RECONNECTING")
	return Cross.Teleport({ player }, where.R and { ReservedServerId = where.R } or { ServerInstanceId = where.J }, { r = where.M })
end

function Cross.Init(remote, matchmaker, h)
	net, MMk, hooks = remote, matchmaker, h or {}
	pcall(function()
		TeleportService.TeleportInitFailed:Connect(function(player, result, message, _, options)
			warn("[Duels] teleport failed: " .. tostring(result) .. " " .. tostring(message))
			if player:GetAttribute("TeleportRetry") or not options then
				player:SetAttribute("TeleportRetry", nil)
				net:FireClient(player, "PartyNote", "COULD NOT CONNECT. TRY AGAIN")
				MMk.Leave(player)
				return
			end
			player:SetAttribute("TeleportRetry", true)
			task.wait(2)
			try("retry", function()
				TeleportService:TeleportAsync(game.PlaceId, { player }, options)
			end)
		end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("Queue", "")
	end
end

return Cross
