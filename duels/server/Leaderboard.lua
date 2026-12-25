--[[
	LEADERBOARD  (ServerScriptService.Duels.Leaderboard)   global boards, kept in OrderedDataStores
	Boards (DuelConfig.Online.Boards): RANKED 1V1 and 2V2 (rank points, a new store each season), CASUAL WINS (a
	new store each week), ARCADE CLEARS and BEST WIN STREAK. The key is the player's UserId (as a string); nothing
	else about them is stored. A Packed board's value also carries the win rate and the main fighter in its last
	six digits (points * 1000000 + rate * 1000 + fighter), so a row never needs a second read.
	Writes are gentle: a new value waits in Pending and goes out at most every BoardWriteGap seconds per
	player, and always when they leave. Reads are cached for BoardRefresh seconds per board (the board's Depth:
	the first 500 on the ranked ones, for LANTERN MASTER). Every DataStore call is wrapped: a failure keeps the
	last good board and is tried again later; it never stops a match.
	Never shown: players on the review list (Leaderboard.Flagged) and players who chose to hide.
	  Leaderboard.Submit(player, boardId, value, { Rate = 0..1, Fighter = name })
	  Leaderboard.Flush(player)  write now (leaving)    Leaderboard.Remove(userId)    Leaderboard.Step()
	  Leaderboard.Get(boardId) -> rows { { Rank, UserId, Value, Rate, Fighter } }   (cached; fetches when stale)
	  Leaderboard.Position(boardId, userId) -> place | nil   (from the cache, never fetches)
	  Leaderboard.Send(player, boardId, own, friends) -> Net "Board" { Id, Name, Friends, Rows, Mine, MyRank, Depth }
]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local RankConfig = require(RS.Duels:WaitForChild("RankConfig"))

local Leaderboard = { Pending = {}, Writes = 0, Now = os.time, Flagged = nil }
local O = DuelConfig.Online
local PACK = 1000000
local boards, stores, cache, names, lastWrite, sent, friendCache = {}, {}, {}, {}, {}, {}, {}
for _, b in ipairs(O.Boards) do
	boards[b.Id] = b
end
local fighterId = {}
for i, r in ipairs(DuelConfig.Roster) do
	fighterId[r.Name] = i
end
local net

-- weeks start on Monday, 00:00 UTC
function Leaderboard.Week()
	return (Leaderboard.Now() + 3 * 86400) // (7 * 86400)
end

-- which store a board uses right now
function Leaderboard.StoreName(id)
	local b = boards[id]
	if b.Per == "Season" then
		return b.Store .. RankConfig.SeasonAt(Leaderboard.Now())
	elseif b.Per == "Week" then
		return b.Store .. Leaderboard.Week()
	end
	return b.Store
end

local function store(id)
	if not boards[id] then
		return nil
	end
	local name = Leaderboard.StoreName(id)
	if not stores[name] then
		local ok, s = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		stores[name] = ok and s or nil
	end
	return stores[name], name
end

local function pack(b, value, extra)
	if not b.Packed then
		return value
	end
	extra = extra or {}
	return value * PACK + math.clamp(math.floor((extra.Rate or 0) * 100 + 0.5), 0, 100) * 1000 + (fighterId[extra.Fighter] or 0)
end

local function unpackRow(b, v)
	v = tonumber(v) or 0
	if not b.Packed then
		return v
	end
	local r = DuelConfig.Roster[v % 1000]
	return v // PACK, v % PACK // 1000, r and r.Name
end

function Leaderboard.Submit(player, id, value, extra)
	local b = boards[id]
	if not b or type(value) ~= "number" or value ~= value then
		return
	end
	local v = pack(b, math.max(0, math.floor(value)), extra)
	local _, name = store(id)
	sent[player] = sent[player] or {}
	if name and sent[player][name] == v then
		return
	end
	sent[player][name or id] = v
	Leaderboard.Pending[player] = Leaderboard.Pending[player] or {}
	Leaderboard.Pending[player][id] = v
end

local function write(player)
	local p = Leaderboard.Pending[player]
	Leaderboard.Pending[player] = nil
	if not p then
		return
	end
	lastWrite[player] = os.clock()
	local key = tostring(player.UserId)
	for id, value in pairs(p) do
		local s = store(id)
		if s then
			Leaderboard.Writes += 1
			task.spawn(function()
				local ok, err = pcall(function()
					s:SetAsync(key, value)
				end)
				if not ok then
					warn("[Duels] leaderboard " .. id .. " write failed: " .. tostring(err))
				end
			end)
		end
	end
end

function Leaderboard.Flush(player)
	write(player)
	lastWrite[player], sent[player], friendCache[player] = nil, nil, nil
end

-- off every board that is running now (hidden by choice, or banned)
function Leaderboard.Remove(userId)
	for player in pairs(sent) do
		if player.UserId == userId then
			sent[player], Leaderboard.Pending[player] = nil, nil
		end
	end
	for id in pairs(boards) do
		local s = store(id)
		if s then
			task.spawn(function()
				local ok, err = pcall(function()
					s:RemoveAsync(tostring(userId))
				end)
				if not ok then
					warn("[Duels] leaderboard " .. id .. " remove failed: " .. tostring(err))
				end
			end)
		end
		cache[id] = nil
	end
end

function Leaderboard.Step()
	local now = os.clock()
	for player in pairs(Leaderboard.Pending) do
		if not player.Parent then
			write(player)
		elseif now - (lastWrite[player] or -math.huge) >= O.BoardWriteGap then
			write(player)
		end
	end
end

-- names for a page of rows, asked for all together
local function nameRows(rows)
	local ask = {}
	for _, r in ipairs(rows) do
		if not names[r.UserId] then
			local p = Players:GetPlayerByUserId(r.UserId)
			if p then
				names[r.UserId] = p.DisplayName
			else
				table.insert(ask, r.UserId)
			end
		end
	end
	if #ask > 0 then
		local ok, list = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(ask)
		end)
		for _, u in ipairs(ok and type(list) == "table" and list or {}) do
			names[u.Id] = u.DisplayName
		end
	end
	for _, r in ipairs(rows) do
		r.Name = names[r.UserId] or "PLAYER"
		r.OG = Leaderboard.OG ~= nil and Leaderboard.OG(r.UserId) or nil
	end
	return rows
end

function Leaderboard.Get(id)
	local b = boards[id]
	local s, name = store(id)
	local c = cache[id]
	if c and c.Store ~= name then
		c = nil -- (a new week or season)
	end
	if c and os.clock() - c.At < O.BoardRefresh then
		return c.Rows
	end
	if not (b and s) then
		return c and c.Rows or {}
	end
	if c then
		c.At = os.clock() -- (one reader at a time: the others keep the last board while this one asks)
	end
	local rows, place = {}, {}
	local hidden = Leaderboard.Flagged and Leaderboard.Flagged() or {}
	local ok = pcall(function()
		local depth = b.Depth or O.BoardSize
		local pages = s:GetSortedAsync(false, 100)
		while true do
			for _, e in ipairs(pages:GetCurrentPage()) do
				local uid = tonumber(e.key)
				if uid and not hidden[uid] and #rows < depth then
					local value, rate, fighter = unpackRow(b, e.value)
					table.insert(rows, { Rank = #rows + 1, UserId = uid, Value = value, Rate = rate, Fighter = fighter })
					place[uid] = #rows
				end
			end
			if pages.IsFinished or #rows >= depth then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if not ok then
		return c and c.Rows or {} -- keep the last good board; try again next time
	end
	cache[id] = { At = os.clock(), Rows = rows, Place = place, Store = name }
	return rows
end

function Leaderboard.Position(id, userId)
	local c = cache[id]
	return c and c.Place[userId] or nil
end

-- the friends of a player who are on this board (their friends list is asked for once every few minutes)
local function friendRows(player, id)
	local b = boards[id]
	local f = friendCache[player]
	if not f or os.clock() - f.At > O.FriendsRefresh then
		f = { At = os.clock(), Ids = {}, Rows = {} }
		friendCache[player] = f
		pcall(function()
			local pages = Players:GetFriendsAsync(player.UserId)
			while true do
				for _, e in ipairs(pages:GetCurrentPage()) do
					table.insert(f.Ids, e.Id)
					names[e.Id] = names[e.Id] or e.DisplayName
				end
				if pages.IsFinished or #f.Ids >= 200 then
					break
				end
				pages:AdvanceToNextPageAsync()
			end
		end)
	end
	if f.Rows[id] then
		return f.Rows[id]
	end
	local all = Leaderboard.Get(id)
	local hidden = Leaderboard.Flagged and Leaderboard.Flagged() or {}
	local rows, asked = {}, 0
	local s = store(id)
	local ids = table.clone(f.Ids)
	table.insert(ids, 1, player.UserId)
	for _, uid in ipairs(ids) do
		local at = Leaderboard.Position(id, uid)
		if at then
			table.insert(rows, table.clone(all[at]))
		elseif s and asked < O.FriendsAsk and not hidden[uid] then
			asked += 1
			local ok, v = pcall(function()
				return s:GetAsync(tostring(uid))
			end)
			if ok and type(v) == "number" then
				local value, rate, fighter = unpackRow(b, v)
				table.insert(rows, { UserId = uid, Value = value, Rate = rate, Fighter = fighter })
			end
		end
	end
	table.sort(rows, function(a, c)
		if a.Value ~= c.Value then
			return a.Value > c.Value
		end
		return a.UserId < c.UserId
	end)
	for i, r in ipairs(rows) do
		r.Rank = i
	end
	f.Rows[id] = rows
	return rows
end

-- the client's request: one board, with your own value
function Leaderboard.Send(player, id, own, friends)
	local b = boards[id]
	if not b or not net then
		return false
	end
	local rows = friends and friendRows(player, id) or Leaderboard.Get(id)
	local out = {}
	for i = 1, math.min(#rows, O.BoardSize) do
		out[i] = rows[i]
	end
	nameRows(out)
	if player.Parent then
		net:FireClient(player, "Board", { Id = id, Name = b.Name, Friends = friends == true, Rows = out, Mine = own, MyRank = Leaderboard.Position(id, player.UserId), Depth = b.Depth or O.BoardSize })
	end
	return true
end

function Leaderboard.Init(remote)
	net = remote
end

return Leaderboard
