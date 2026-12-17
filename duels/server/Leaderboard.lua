--[[
	LEADERBOARD  (ServerScriptService.Duels.Leaderboard)   global boards, kept in OrderedDataStores
	Boards (DuelConfig.Online.Boards): ONLINE WINS and BEST WIN STREAK (online matches against real players
	only, so a CPU can never be farmed onto a board). The key is the player's UserId (as a string) and the value
	their number; nothing else about them is stored.
	Writes are gentle: a new value waits in Pending and goes out at most every BoardWriteGap seconds per
	player, and always when they leave. Reads are cached for BoardRefresh seconds per board, with names looked
	up once and remembered. Every DataStore call is wrapped: a failure keeps the last good board and is
	tried again later; it never stops a match.
	  Leaderboard.Submit(player, boardId, value)    a new value (only ever goes up: best streak, total wins)
	  Leaderboard.Flush(player)                     write now (leaving)       Leaderboard.Step()   every Heartbeat
	  Leaderboard.Get(boardId) -> rows { { Rank, UserId, Name, Value } } (cached; fetches when stale)
	  Leaderboard.Send(player, boardId, own) -> Net "Board" { Id, Name, Rows, Mine = own (your saved value) }
	A friends board is not built yet (it needs the friends list from Players:GetFriendsAsync): master plan 8.
]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Leaderboard = { Pending = {}, Writes = 0 }
local O = DuelConfig.Online
local boards, stores, cache, names, lastWrite, mine = {}, {}, {}, {}, {}, {}
for _, b in ipairs(O.Boards) do
	boards[b.Id] = b
end
local net

local function store(id)
	local b = boards[id]
	if not b then
		return nil
	end
	if not stores[id] then
		local ok, s = pcall(function()
			return DataStoreService:GetOrderedDataStore(b.Store)
		end)
		stores[id] = ok and s or nil
	end
	return stores[id]
end

function Leaderboard.Submit(player, id, value)
	if not boards[id] or type(value) ~= "number" or value ~= value then
		return
	end
	value = math.max(0, math.floor(value))
	mine[player] = mine[player] or {}
	if (mine[player][id] or -1) >= value then
		return
	end
	mine[player][id] = value
	Leaderboard.Pending[player] = Leaderboard.Pending[player] or {}
	Leaderboard.Pending[player][id] = value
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
	lastWrite[player], mine[player] = nil, nil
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

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = p and p.Name
	if not name then
		local ok, n = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = ok and n or nil
	end
	if name then
		names[userId] = name
	end
	return name or "?"
end

function Leaderboard.Get(id)
	local c = cache[id]
	if c and os.clock() - c.At < O.BoardRefresh then
		return c.Rows
	end
	local s = store(id)
	if not s then
		return c and c.Rows or {}
	end
	local ok, page = pcall(function()
		return s:GetSortedAsync(false, O.BoardSize):GetCurrentPage()
	end)
	if not ok or type(page) ~= "table" then
		return c and c.Rows or {} -- keep the last good board; try again next time
	end
	local rows = {}
	for i, e in ipairs(page) do
		local uid = tonumber(e.key)
		if uid then
			table.insert(rows, { Rank = i, UserId = uid, Name = nameOf(uid), Value = tonumber(e.value) or 0 })
		end
	end
	cache[id] = { At = os.clock(), Rows = rows }
	return rows
end

-- the client's request: one board, with your own value
function Leaderboard.Send(player, id, own)
	local b = boards[id]
	if not b or not net then
		return false
	end
	local rows = Leaderboard.Get(id)
	net:FireClient(player, "Board", { Id = id, Name = b.Name, Rows = rows, Mine = own })
	return true
end

function Leaderboard.Init(remote)
	net = remote
end

return Leaderboard
