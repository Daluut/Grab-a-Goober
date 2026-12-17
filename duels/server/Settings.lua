--[[
	SETTINGS  (ServerScriptService.Duels.Settings)   per-player settings that persist between sessions
	Keybinds (keyboard + gamepad) and volume levels, kept in a DataStore. On join the saved copy is sent to the
	player (Net "Settings", t); the client sends a changed copy back (Net "SaveSettings", t), which is checked
	(known actions, short key names, volumes 0..1) and written at most once every SaveGap seconds.

	Settings.Init(net)   Settings.Load(player)   Settings.Save(player, t)   Settings.Clean(t) -> t | nil
]]
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Settings = { SaveGap = 6 }
local store
local net
local pending, lastWrite, cache = {}, {}, {}

local function getStore()
	if store == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore("DuelSettings_v1")
		end)
		store = ok and s or false -- false: no DataStore (Studio without API access) - settings live this session only
	end
	return store or nil
end

-- only what we understand survives: { Keys = {action = keyName}, Pad = {...}, Sfx = n, Music = n }
function Settings.Clean(t)
	if type(t) ~= "table" then
		return nil
	end
	local out = { Keys = {}, Pad = {} }
	for _, kind in ipairs({ "Keys", "Pad" }) do
		if type(t[kind]) == "table" then
			for _, a in ipairs(DuelConfig.Controls.Order) do
				local k = t[kind][a]
				if type(k) == "string" and #k <= 24 and k:match("^%w+$") then
					out[kind][a] = k
				end
			end
		end
	end
	for _, v in ipairs({ "Sfx", "Music" }) do
		if type(t[v]) == "number" and t[v] == t[v] then
			out[v] = math.clamp(t[v], 0, 1)
		end
	end
	return out
end

function Settings.Load(player)
	local s = getStore()
	local data
	if s then
		local ok, v = pcall(function()
			return s:GetAsync("u" .. player.UserId)
		end)
		if ok then
			data = Settings.Clean(v)
		end
	end
	cache[player] = data
	if data and player.Parent then
		net:FireClient(player, "Settings", data)
	end
	return data
end

local function write(player)
	local data = pending[player]
	pending[player] = nil
	local s = getStore()
	if not (s and data) then
		return
	end
	lastWrite[player] = os.clock()
	pcall(function()
		s:SetAsync("u" .. player.UserId, data)
	end)
end

function Settings.Save(player, t)
	local data = Settings.Clean(t)
	if not data then
		return false
	end
	cache[player] = data
	local first = pending[player] == nil
	pending[player] = data
	if first then
		local wait = math.max(0, Settings.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, write, player)
	end
	return true
end

function Settings.Get(player)
	return cache[player]
end

function Settings.Init(remote)
	net = remote
end

function Settings.Leave(player)
	if pending[player] then
		write(player)
	end
	cache[player], lastWrite[player] = nil, nil
end

return Settings
