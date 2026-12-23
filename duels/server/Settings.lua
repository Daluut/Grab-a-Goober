--[[
	SETTINGS  (ServerScriptService.Duels.Settings)   per-player settings that persist between sessions
	Keybinds (keyboard + gamepad) and volume levels, kept in a DataStore. On join the saved copy is sent to the
	player (Net "Settings", t); the client sends a changed copy back (Net "SaveSettings", t), which is checked
	(known actions, short key names, volumes 0..1) and written at most once every SaveGap seconds.

	Settings.Init(net)   Settings.Load(player)   Settings.Save(player, t)   Settings.Clean(t) -> t | nil
	Saved through SafeStore (session lock, retries). If the load fails, nothing is ever written this session,
	so a failed read can never replace the saved keybinds with defaults.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local TouchConfig = require(RS.Duels:WaitForChild("TouchConfig"))
local SafeStore = require(script.Parent:WaitForChild("SafeStore"))

local Settings = { SaveGap = 6 }
local store = SafeStore.new("DuelSettings_v1", { Version = 1 })
local net
local pending, lastWrite, cache, loaded = {}, {}, {}, {}

-- only what we understand survives: { Keys = {action = keyName}, Pad = {...}, Sfx = n, Music = n, Ui = n, Voice = n,
-- ReduceMotion, ReduceFlash, BlockToggle, LargeText, SafeColors, LiteFx, StillMenus = bool,
-- Shake = 0..1, Quality = "Auto" | "Low" | "High", Touch = { Buttons, Opacity, Simple, Haptics, Arrows } }  (Ui and Voice are newer: a record without them keeps using its Sfx level for them)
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
	if type(t.KeysVersion) == "number" and t.KeysVersion == math.floor(t.KeysVersion) and t.KeysVersion >= 1 and t.KeysVersion <= 99 then
		out.KeysVersion = t.KeysVersion
	end
	-- favourite fighters (the CHARACTERS gallery's star): roster numbers, each once, at most one per fighter
	if type(t.Favs) == "table" then
		local favs, seen = {}, {}
		for _, n in ipairs(t.Favs) do
			if type(n) == "number" and n == math.floor(n) and DuelConfig.Roster[n] and not seen[n] and #favs < #DuelConfig.Roster then
				seen[n] = true
				table.insert(favs, n)
			end
		end
		out.Favs = favs
	end
	for _, v in ipairs({ "Sfx", "Music", "Ui", "Voice" }) do
		if type(t[v]) == "number" and t[v] == t[v] then
			out[v] = math.clamp(t[v], 0, 1)
		end
	end
	for _, k in ipairs({ "ReduceMotion", "ReduceFlash", "BlockToggle", "LargeText", "SafeColors", "LiteFx", "StillMenus", "SeenTitle" }) do
		if type(t[k]) == "boolean" then
			out[k] = t[k]
		end
	end
	-- the touch buttons (TouchConfig), how much the screen shakes, and the graphics quality
	if type(t.Touch) == "table" then
		local O = TouchConfig.Opacity
		out.Touch = { Buttons = TouchConfig.Clean(t.Touch.Buttons) }
		if type(t.Touch.Opacity) == "number" and t.Touch.Opacity == t.Touch.Opacity then
			out.Touch.Opacity = math.clamp(t.Touch.Opacity, O.Min, O.Max)
		end
		for _, k in ipairs({ "Simple", "Haptics", "Arrows" }) do
			if type(t.Touch[k]) == "boolean" then
				out.Touch[k] = t.Touch[k]
			end
		end
	end
	if type(t.Shake) == "number" and t.Shake == t.Shake then
		out.Shake = math.clamp(t.Shake, 0, 1)
	end
	if type(t.Quality) == "string" and DuelConfig.Quality[t.Quality] then
		out.Quality = t.Quality
	end
	return out
end

function Settings.Load(player)
	local ok, v = store:Load(player.UserId)
	local data = ok and v and Settings.Clean(v) or nil
	if not player.Parent then
		if ok then
			store:Save(player.UserId, data or {}, true)
		end
		return nil
	end
	loaded[player] = ok
	cache[player] = data
	if data and player.Parent then
		net:FireClient(player, "Settings", data)
	end
	return data
end

local function write(player, release)
	local data = pending[player] or cache[player]
	pending[player] = nil
	if not loaded[player] then
		return
	end
	lastWrite[player] = os.clock()
	store:Save(player.UserId, data or {}, release)
end

function Settings.Save(player, t)
	local data = Settings.Clean(t)
	if not data then
		return false
	end
	data.SeenTitle = data.SeenTitle or (cache[player] ~= nil and cache[player].SeenTitle) or nil
	cache[player] = data
	local first = pending[player] == nil
	pending[player] = data
	if first then
		local wait = math.max(0, Settings.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, write, player)
	end
	return true
end

-- they have watched the long title screen: the short one from now on
function Settings.SeenTitle(player)
	if loaded[player] ~= true or (cache[player] and cache[player].SeenTitle) then
		return false
	end
	local t = table.clone(cache[player] or {})
	t.SeenTitle = true
	return Settings.Save(player, t)
end

function Settings.Get(player)
	return cache[player]
end

function Settings.Init(remote)
	net = remote
	game:BindToClose(Settings.Shutdown)
end

function Settings.Leave(player)
	write(player, true) -- also gives the session lock back
	cache[player], lastWrite[player], loaded[player], pending[player] = nil, nil, nil, nil
end

function Settings.Shutdown()
	local left = 0
	for player in pairs(loaded) do
		left += 1
		task.spawn(function()
			write(player, true)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 25 do -- (the server closes as soon as this returns)
		task.wait(0.1)
	end
end

return Settings
