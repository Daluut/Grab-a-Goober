--[[
	PROFILE  (ServerScriptService.Duels.Profile)   coins, record and cosmetics, saved per player
	DataStore "DuelProfile_v1": { Coins, Wins, Losses, Owned = { itemId = true }, Equipped = { Banner, Title },
	TutorialDone }. The server is the only one that changes it:
	  Profile.Reward(player, kind, cpuLevel)   kind "Win" | "Loss" | "Tutorial" (once); VIP earns x VipBonus
	  Profile.Buy(player, itemId)               enough coins, not owned yet -> owned (and equipped)
	  Profile.Equip(player, itemId | kind)      an owned item, or a kind ("Banner" / "Title") to take it off
	  Profile.Grant(player, coins, reason)      THE one way coins change (rewards, buys, later Robux): logged
	Every change is mirrored to the player: attributes Coins, Banner (item id), Title (item id), Vip, and the
	whole profile in Net "Profile" t (the shop reads it).
	SAVING (SafeStore): session-locked UpdateAsync with retries; saves SaveGap seconds after a change, every
	AutoSave seconds, on leave (releasing the lock) and when the server shuts down (BindToClose).
	IF THE LOAD FAILS the player plays on a blank profile that is NEVER saved (so their real data is safe),
	purchases are off, and the client is told (attribute DataLoaded = false, Net "DataWarning").
	SchemaVersion 2 (v1 = the old record without it; every field carries over unchanged).
	REWARD FARMING: a match shorter than MinRewardSeconds pays nothing; the same real opponent again and again
	on one server pays less each time (FarmFree matches a day at full rate, then -FarmStep each, down to FarmMin).
	VIP: DuelConfig.Shop.VipPassId; 0 = not set up, so nobody is VIP and the shop shows it as unavailable.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local SafeStore = require(script.Parent:WaitForChild("SafeStore"))

local Profile = { SaveGap = 8, AutoSave = 60, Version = 2, MinRewardSeconds = 20, FarmFree = 3, FarmStep = 0.25, FarmMin = 0.25 }
local SHOP = DuelConfig.Shop
local net
local data, dirty, lastWrite, loaded, farm = {}, {}, {}, {}, {}

-- v1 records had no SchemaVersion; every field is kept as it was
local function migrate(t)
	local v = tonumber(t.SchemaVersion) or 1
	if v < 2 then
		t.SchemaVersion = 2
	end
	return t
end
local store = SafeStore.new("DuelProfile_v1", { Version = Profile.Version, Migrate = migrate })
Profile.Store = store

local function int(v, default)
	return (type(v) == "number" and v == v and v >= 0) and math.floor(v) or default
end

function Profile.Clean(t)
	t = type(t) == "table" and t or {}
	local out = {
		Coins = int(t.Coins, SHOP.StartCoins),
		Wins = int(t.Wins, 0),
		Losses = int(t.Losses, 0),
		Owned = {},
		Equipped = {},
		TutorialDone = t.TutorialDone == true,
		Log = {},
	}
	if type(t.Log) == "table" then
		for i = math.max(1, #t.Log - 24), #t.Log do
			local e = t.Log[i]
			if type(e) == "table" and type(e.R) == "string" and type(e.N) == "number" then
				table.insert(out.Log, { R = e.R, N = e.N, T = tonumber(e.T) or 0 })
			end
		end
	end
	if type(t.Owned) == "table" then
		for id, v in pairs(t.Owned) do
			if v == true and DuelConfig.ShopById[id] then
				out.Owned[id] = true
			end
		end
	end
	if type(t.Equipped) == "table" then
		for _, kind in ipairs({ "Banner", "Title" }) do
			local id = t.Equipped[kind]
			local it = DuelConfig.ShopById[id]
			if it and it.Kind == kind and out.Owned[id] then
				out.Equipped[kind] = id
			end
		end
	end
	return out
end

local function publish(player)
	local d = data[player]
	if not d or not player.Parent then
		return
	end
	player:SetAttribute("Coins", d.Coins)
	player:SetAttribute("Banner", d.Equipped.Banner or "")
	player:SetAttribute("Title", d.Equipped.Title or "")
	player:SetAttribute("Vip", d.Vip == true)
	player:SetAttribute("DataLoaded", loaded[player] == true)
	net:FireClient(player, "Profile", { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, Vip = d.Vip == true, TutorialDone = d.TutorialDone, DataLoaded = loaded[player] == true })
	if Profile.OnChanged then
		Profile.OnChanged(player)
	end
end

local function write(player, release)
	dirty[player] = nil
	local d = data[player]
	if not d or not loaded[player] then
		return false -- never write a profile that did not load: the real one stays safe
	end
	lastWrite[player] = os.clock()
	local saved = { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, TutorialDone = d.TutorialDone, Log = d.Log }
	if release then
		-- the last save of this session: nothing after it may write (a queued save would take the lock back)
		loaded[player] = nil
	end
	return store:Save(player.UserId, saved, release)
end
Profile.Write = write

local function changed(player)
	publish(player)
	if not dirty[player] then
		dirty[player] = true
		local wait = math.max(0, Profile.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, function()
			if dirty[player] then
				write(player)
			end
		end)
	end
end

function Profile.CheckVip(player)
	local d = data[player]
	if not d then
		return false
	end
	local id = tonumber(SHOP.VipPassId) or 0
	local vip = false
	if id > 0 then
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		vip = ok and owns == true
	end
	d.Vip = vip
	publish(player)
	return vip
end

function Profile.Load(player)
	local ok, saved = store:Load(player.UserId)
	if not player.Parent then
		if ok then
			store:Save(player.UserId, Profile.Clean(saved), true) -- left while loading: give the lock back
		end
		return nil
	end
	loaded[player] = ok
	data[player] = Profile.Clean(ok and saved or nil)
	if not ok then
		warn("[Duels] profile for " .. player.UserId .. " did not load: playing on a blank profile that will NOT be saved")
		net:FireClient(player, "DataWarning", "DATA NOT LOADED: PROGRESS WILL NOT SAVE THIS SESSION")
	end
	Profile.CheckVip(player)
	return data[player]
end

function Profile.Loaded(player)
	return loaded[player] == true
end

-- THE one way coins change: every grant and spend is logged with its reason (the last 25 are saved)
function Profile.Grant(player, coins, reason)
	local d = data[player]
	if not d or type(coins) ~= "number" or coins ~= coins or type(reason) ~= "string" then
		return false
	end
	coins = math.floor(coins)
	if d.Coins + coins < 0 then
		return false
	end
	d.Coins += coins
	table.insert(d.Log, { R = reason, N = coins, T = os.time() })
	while #d.Log > 25 do
		table.remove(d.Log, 1)
	end
	changed(player)
	return true
end

-- the farming rate against one real opponent: full for FarmFree matches a day, then less each time
function Profile.FarmRate(player, opponentId)
	if not opponentId then
		return 1
	end
	local day = math.floor(os.time() / 86400)
	farm[player] = farm[player] or {}
	local f = farm[player][opponentId]
	if not f or f.Day ~= day then
		f = { Day = day, N = 0 }
		farm[player][opponentId] = f
	end
	f.N += 1
	if f.N <= Profile.FarmFree then
		return 1
	end
	return math.max(Profile.FarmMin, 1 - Profile.FarmStep * (f.N - Profile.FarmFree))
end

-- the client asks once its screens are ready (the copy sent at join may arrive before anyone listens)
function Profile.Send(player)
	publish(player)
end

function Profile.Get(player)
	return data[player]
end

-- opts (match results): { Seconds = match length, Opponent = userId of a real opponent }
function Profile.Reward(player, kind, cpuLevel, opts)
	local d = data[player]
	if not d then
		return 0
	end
	opts = opts or {}
	local rate = 1
	if (kind == "Win" or kind == "Loss") then
		if opts.Seconds and opts.Seconds < Profile.MinRewardSeconds then
			rate = 0 -- an instant forfeit or a walkover pays nothing (the record still counts)
		elseif opts.Opponent then
			rate = Profile.FarmRate(player, opts.Opponent)
		end
	end
	local R = SHOP.Rewards
	local coins = 0
	if kind == "Win" then
		coins = cpuLevel and (R.Cpu[cpuLevel] or R.Cpu.Normal) or R.Win
		d.Wins += 1
	elseif kind == "Loss" then
		coins = cpuLevel and R.CpuLoss or R.Loss
		d.Losses += 1
	elseif kind == "Arcade" then
		coins = R.Arcade
	elseif kind == "Tutorial" then
		if d.TutorialDone then
			return 0
		end
		d.TutorialDone = true
		coins = R.Tutorial
	end
	if d.Vip and kind ~= "Tutorial" then
		coins = math.floor(coins * SHOP.VipBonus + 0.5)
	end
	coins = math.floor(coins * rate + 0.5)
	if coins > 0 then
		Profile.Grant(player, coins, "reward:" .. kind)
	else
		changed(player)
	end
	net:FireClient(player, "Coins", coins, kind)
	return coins
end

function Profile.Buy(player, id)
	local d = data[player]
	local it = DuelConfig.ShopById[id]
	if not (d and it) or not loaded[player] or d.Owned[id] or d.Coins < it.Price then
		return false -- purchases are off while the profile is not loaded
	end
	if not Profile.Grant(player, -it.Price, "buy:" .. id) then
		return false
	end
	d.Owned[id] = true
	d.Equipped[it.Kind] = id
	changed(player)
	return true
end

function Profile.Equip(player, id)
	local d = data[player]
	if not d then
		return false
	end
	if id == "Banner" or id == "Title" then
		d.Equipped[id] = nil
	else
		local it = DuelConfig.ShopById[id]
		if not (it and d.Owned[id]) then
			return false
		end
		d.Equipped[it.Kind] = id
	end
	changed(player)
	return true
end

function Profile.Init(remote)
	net = remote
	-- autosave, and save everyone (releasing their locks) when the server shuts down
	task.spawn(function()
		while true do
			task.wait(Profile.AutoSave)
			for player in pairs(data) do
				if loaded[player] and player.Parent then
					task.spawn(write, player, false)
				end
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in pairs(data) do
			left += 1
			task.spawn(function()
				write(player, true)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if bought and passId == SHOP.VipPassId then
			Profile.CheckVip(player)
		end
	end)
end

function Profile.Leave(player)
	if data[player] then
		write(player, true) -- always on leave: also gives the session lock back
	end
	data[player], dirty[player], lastWrite[player], loaded[player], farm[player] = nil, nil, nil, nil, nil
end

return Profile
