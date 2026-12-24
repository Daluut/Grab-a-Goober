--[[
	ANALYTICS  (ServerScriptService.Duels.Analytics)   the one module that talks to Roblox's AnalyticsService
	What may be sent, and with which words, is Duels.AnalyticsConfig; what happened in the game is told by
	Duels.Track. Counting never touches the game: every send is in a pcall, and nothing waits for it.

	Analytics.Onboarding(player, stepNumber, stepName, fields)
	Analytics.Funnel(player, funnelName, sessionId, stepNumber, stepName, fields)
	Analytics.Event(player, eventName, value, fields)          fields = up to three words, in the event's own order
	Analytics.Economy(player, flow, currency, amount, balanceAfter, transactionType, itemSku)   flow "Source" | "Sink"
	Analytics.Progression(player, kind, level, name, fields)
	Analytics.Step()   every second: sends what had to wait       Analytics.Leaving(player)   what is left of theirs, now
	Analytics.Listen = fn(kind, name, value, fields)   told of everything counted (Duels.Insights: the owner's page)
	Analytics.Sink = fn(player, kind, ...)   what really sends (replaced in the tests)

	RATE   Roblox takes 120 + 20 a player each minute. This sends at most PerMinute + PerPlayer each; over that, an
	event waits its turn: funnels and coins first, screen counts last. The line is Queue long; then the least
	important ones go (Analytics.Lost says how many).
	Nothing is sent from Studio (Roblox does not take it); with AnalyticsConfig.Debug on, all of it is printed.
]]
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Duels"):WaitForChild("AnalyticsConfig"))

local Analytics = { PerMinute = 100, PerPlayer = 18, Queue = 600, Lost = 0, Refused = 0 }
local FIELD = {}
for i = 1, 3 do
	FIELD[i] = Enum.AnalyticsCustomFieldKeys["CustomField0" .. i].Name
end
local known = {} -- [list name] = { [value] = true }
local function isKnown(list, v)
	local set = known[list]
	if not set then
		set = {}
		for _, x in ipairs(Config.Lists[list]) do
			set[x] = true
		end
		known[list] = set
	end
	return set[v] == true
end
function Analytics.Allow(list, values) -- (Duels.Track: the names of the game's scripts, found when the server starts)
	Config.Lists[list] = values
	known[list] = nil
end

-- the words of an event, each one from its list: anything else is "Other"
local function words(lists, fields)
	local out = {}
	for i, list in ipairs(lists or {}) do
		local v = fields and fields[i]
		if v ~= nil then
			v = tostring(v)
			out[FIELD[i]] = isKnown(list, v) and v or "Other"
		end
	end
	return out
end

function Analytics.Sink(player, kind, ...)
	if RunService:IsStudio() then
		return
	end
	if kind == "Onboarding" then
		AnalyticsService:LogOnboardingFunnelStepEvent(player, ...)
	elseif kind == "Funnel" then
		AnalyticsService:LogFunnelStepEvent(player, ...)
	elseif kind == "Event" then
		AnalyticsService:LogCustomEvent(player, ...)
	elseif kind == "Economy" then
		AnalyticsService:LogEconomyEvent(player, ...)
	elseif kind == "Progression" then
		AnalyticsService:LogProgressionEvent(player, ...)
	end
end

local tokens, filled = nil, 0
local line = { {}, {}, {} } -- waiting, by how much they matter
local function share()
	return Analytics.PerMinute + Analytics.PerPlayer * #Players:GetPlayers()
end
local function take()
	local now = os.clock()
	local full = share()
	tokens = math.min(full, (tokens or full) + (now - filled) * full / 60)
	filled = now
	if tokens < 1 then
		return false
	end
	tokens -= 1
	return true
end
local function out(e)
	pcall(Analytics.Sink, e.Player, e.Kind, table.unpack(e.Args, 1, e.N))
end

local function say(kind, args, n)
	local parts = {}
	for i = 1, n do
		local v = args[i]
		if type(v) == "table" then
			local f = {}
			for k = 1, 3 do
				table.insert(f, v[FIELD[k]])
			end
			v = "[" .. table.concat(f, ", ") .. "]"
		end
		table.insert(parts, tostring(v))
	end
	print("[Analytics] " .. kind .. "  " .. table.concat(parts, "  "))
end

local function send(player, rank, kind, ...)
	local n = select("#", ...)
	local args = { ... }
	if Config.Debug then
		say(kind, args, n)
	end
	local e = { Player = player, Kind = kind, Args = args, N = n }
	if #line[1] + #line[2] + #line[3] == 0 and take() then
		out(e)
		return
	end
	table.insert(line[rank], e)
	if #line[1] + #line[2] + #line[3] > Analytics.Queue then
		for r = 3, 1, -1 do
			if line[r][1] then
				table.remove(line[r], 1)
				Analytics.Lost += 1
				return
			end
		end
	end
end

local function heard(kind, name, value, fields)
	if Analytics.Listen then
		pcall(Analytics.Listen, kind, name, value, fields)
	end
end

local function refuse(what)
	Analytics.Refused += 1
	warn("[Duels] analytics: " .. what .. " is not in AnalyticsConfig")
end

local function real(player)
	return typeof(player) == "Instance" and player.Parent ~= nil
end

function Analytics.Funnel(player, name, session, step, stepName, fields)
	local f = Config.Funnels[name]
	if not f or f.Steps[step] ~= stepName then
		return refuse("funnel step " .. tostring(name) .. " " .. tostring(step))
	end
	if real(player) then
		send(player, 1, "Funnel", name, session, step, stepName, words(f.Fields, fields))
		heard("Funnel", name, step, fields)
	end
end

function Analytics.Onboarding(player, step, stepName, fields)
	local f = Config.Funnels.Onboarding
	if f.Steps[step] ~= stepName then
		return refuse("onboarding step " .. tostring(step))
	end
	if real(player) then
		send(player, 1, "Onboarding", step, stepName, words(f.Fields, fields))
		heard("Funnel", "Onboarding", step, fields)
	end
end

local QUIET = { ButtonClicked = true, ScreenViewed = true, ScreenTime = true, PerformanceBand = true, DeviceInfo = true }
function Analytics.Event(player, name, value, fields)
	local lists = Config.Events[name]
	if not lists then
		return refuse("event " .. tostring(name))
	end
	value = tonumber(value) or 1
	if real(player) and value == value then
		send(player, QUIET[name] and 3 or 2, "Event", name, value, words(lists, fields))
		heard("Event", name, value, fields)
	end
end

function Analytics.Economy(player, flow, currency, amount, after, transaction, sku)
	amount = math.floor(tonumber(amount) or 0)
	if (flow ~= "Source" and flow ~= "Sink") or not isKnown("Currency", currency) then
		return refuse("economy " .. tostring(flow) .. " " .. tostring(currency))
	end
	if real(player) and amount > 0 then -- (Roblox: always above 0, the flow says which way)
		send(player, 1, "Economy", Enum.AnalyticsEconomyFlowType[flow], currency, amount, math.max(0, math.floor(tonumber(after) or 0)), tostring(transaction), sku and tostring(sku) or nil)
		heard("Economy", flow .. " " .. currency, amount, { transaction, sku })
	end
end

function Analytics.Progression(player, kind, level, name, fields)
	if not table.find(Config.Paths, kind) then
		return refuse("progression " .. tostring(kind))
	end
	if real(player) then
		send(player, 1, "Progression", kind, Enum.AnalyticsProgressionType.Complete, math.floor(tonumber(level) or 0), tostring(name or level), fields and words({ "Fighter" }, fields) or nil)
		heard("Progression", kind, level, fields)
	end
end

local function nextUp(player)
	for r = 1, 3 do
		for i, e in ipairs(line[r]) do
			if not player or e.Player == player then
				return r, i, e
			end
		end
	end
end

function Analytics.Waiting()
	return #line[1] + #line[2] + #line[3]
end

function Analytics.Step()
	while Analytics.Waiting() > 0 and take() do
		local r, i, e = nextUp()
		table.remove(line[r], i)
		out(e)
	end
end

-- they are leaving: theirs go first, and what does not fit any more is let go
function Analytics.Leaving(player)
	while true do
		local r, i, e = nextUp(player)
		if not r then
			return
		end
		table.remove(line[r], i)
		if take() then
			out(e)
		else
			Analytics.Lost += 1
		end
	end
end

return Analytics
