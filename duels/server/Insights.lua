--[[
	INSIGHTS  (ServerScriptService.Duels.Insights)   today's numbers for the owner, inside the game
	Listens to everything Duels.Analytics counts and keeps simple totals: this server's own, and today's for every
	server together. Only an admin can read them (Duels.Admin checks who asks: F8, the STATS page); nothing here can
	change the game, and there is not one name or user id in it.

	Each server adds what it counted since the last time to ONE shared record a day (MemoryStore hash map "DuelStats1",
	key "d<day>", UTC days), every Every seconds. If that fails the numbers are kept and added the next time. Once an
	hour the day's record is saved for good (DataStore "DuelStats_v1", key "d<day>").

	A total is a short key: F/<funnel>/<step>  P/<mode>/<fighter> picked  W/ won  N/ played  M/<map>  G/<mode> matches
	Q/<mode> queue seconds  q/<mode> found  L/<mode> left  R/<category> reports  X/<penalty>
	Insights.Init(Admin, now)   Insights.Step()   Insights.Live() -> this server now   Insights.Read(force) -> what is sent
	Net "Stats" t = { Today = { [key] = n }, Server = { ... }, At, Age, Shared = bool }
]]
local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local DataStoreService = game:GetService("DataStoreService")
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local Insights = { Every = 60, Save = 3600, Keep = 48 * 3600, Now = os.time, Total = {}, Matches = nil }
local fresh = {} -- counted since the last share
local shared, store, net
local nextShare, nextSave = 0, nil
local cache

local function add(key, n)
	fresh[key] = (fresh[key] or 0) + n
	Insights.Total[key] = (Insights.Total[key] or 0) + n
end

local HEAR = {
	FighterPicked = function(_, f)
		add("P/" .. f[2] .. "/" .. f[1], 1)
	end,
	FighterResult = function(_, f)
		add("N/" .. f[2] .. "/" .. f[1], 1)
		if f[3] == "Win" then
			add("W/" .. f[2] .. "/" .. f[1], 1)
		end
	end,
	MapPicked = function(_, f)
		add("M/" .. f[1], 1)
	end,
	MatchFinished = function(_, f)
		add("G/" .. f[1], 1)
	end,
	QueueTime = function(v, f)
		add("Q/" .. f[1], v)
		add("q/" .. f[1], 1)
	end,
	Leave = function(_, f)
		add("L/" .. f[1], 1)
	end,
	ReportSubmitted = function(_, f)
		add("R/" .. f[1], 1)
	end,
	PenaltyApplied = function(_, f)
		add("X/" .. f[1], 1)
	end,
}
local SHOWN = { Onboarding = true, Tutorial = true, Shop = true, Group = true, Match = true, Robux = true }
function Insights.Hear(kind, name, value, fields)
	if kind == "Funnel" and SHOWN[name] then
		add("F/" .. name .. "/" .. value, 1)
	elseif kind == "Event" and HEAR[name] then
		HEAR[name](value, fields)
	end
end

local function try(what, fn)
	local ok, a = pcall(fn)
	if not ok and not Insights.Told then
		Insights.Told = true
		warn("[Duels] stats, " .. what .. ": " .. tostring(a) .. " (the numbers are kept and tried again)")
	end
	return ok, a
end
local function map()
	if not shared then
		local ok, m = try("open", function()
			return MemoryStoreService:GetHashMap("DuelStats1")
		end)
		shared = ok and m or nil
	end
	return shared
end
local function day(ago)
	return "d" .. (Insights.Now() // 86400 - (ago or 0))
end

-- what was counted here since the last time, added to the day's shared record -> the whole day
function Insights.Share()
	local m = map()
	local mine = fresh
	if not m then
		return nil
	end
	fresh = {}
	local ok, all = try("share", function()
		return m:UpdateAsync(day(), function(old)
			local t = type(old) == "table" and old or {}
			for k, n in pairs(mine) do
				t[k] = (tonumber(t[k]) or 0) + n
			end
			return t
		end, Insights.Keep)
	end)
	if not ok or type(all) ~= "table" then
		for k, n in pairs(mine) do -- (not added: it counts the next time)
			fresh[k] = (fresh[k] or 0) + n
		end
		return nil
	end
	return all
end

-- the day's record, kept for good (and yesterday's last hour, once, after midnight)
function Insights.Store()
	local m = map()
	for ago = 0, Insights.Now() % 86400 < 2 * Insights.Save and 1 or 0 do
		local ok, all = try("read", function()
			return m:GetAsync(day(ago))
		end)
		if ok and type(all) == "table" and next(all) then
			try("save", function()
				store = store or DataStoreService:GetDataStore("DuelStats_v1")
				store:SetAsync(day(ago), all)
			end)
		end
	end
end

function Insights.Live()
	local queue = 0
	for _, p in ipairs(Players:GetPlayers()) do
		queue += (p:GetAttribute("Queue") or "") ~= "" and 1 or 0
	end
	return { Players = #Players:GetPlayers(), Queue = queue, Matches = Insights.Matches and Insights.Matches() or 0 }
end

function Insights.Read()
	local now = Insights.Now()
	if not cache or now - cache.At >= Insights.Every then
		local all = Insights.Share()
		cache = { Today = all or table.clone(Insights.Total), Shared = all ~= nil, At = now }
	end
	return { Today = cache.Today, Shared = cache.Shared, At = cache.At, Server = Insights.Live(), Here = Insights.Total }
end

function Insights.Step()
	local at = os.clock()
	if at >= nextShare then
		nextShare = at + Insights.Every
		if next(fresh) then
			task.spawn(Insights.Share)
		end
	end
	nextSave = nextSave or at + math.random(Insights.Save // 2, Insights.Save) -- (the servers do not all save at once)
	if at >= nextSave then
		nextSave = at + Insights.Save
		task.spawn(Insights.Store)
	end
end

function Insights.Init(Admin, remote)
	net = remote
	Analytics.Listen = Insights.Hear
	Admin.Add("Stats", function(player)
		net:FireClient(player, "Stats", Insights.Read())
		return true, "TODAY'S NUMBERS"
	end)
	game:BindToClose(function()
		Insights.Share()
	end)
end

return Insights
