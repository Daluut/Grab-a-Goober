--[[
	PROFILE  (ServerScriptService.Duels.Profile)   coins, record and cosmetics, saved per player
	DataStore "DuelProfile_v1": { Coins, Wins, Losses, Owned = { itemId = true }, Equipped = { Banner, Title },
	TutorialDone }. The server is the only one that changes it:
	  Profile.Reward(player, kind, cpuLevel)   kind "Win" | "Loss" | "Tutorial" (once); VIP earns x VipBonus
	  Profile.Buy(player, itemId)               enough coins, not owned yet -> owned (and equipped)
	  Profile.Equip(player, itemId | kind)      an owned item, or a kind ("Banner" / "Title") to take it off
	Every change is mirrored to the player: attributes Coins, Banner (item id), Title (item id), Vip, and the
	whole profile in Net "Profile" t (the shop reads it). Saves at most once every SaveGap seconds, and on leave.
	VIP: DuelConfig.Shop.VipPassId; 0 = not set up, so nobody is VIP and the shop shows it as unavailable.
]]
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Profile = { SaveGap = 8 }
local SHOP = DuelConfig.Shop
local store
local net
local data, dirty, lastWrite = {}, {}, {}

local function getStore()
	if store == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore("DuelProfile_v1")
		end)
		store = ok and s or false -- no DataStore (Studio without API access): this session only
	end
	return store or nil
end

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
	}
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
	net:FireClient(player, "Profile", { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, Vip = d.Vip == true, TutorialDone = d.TutorialDone })
	if Profile.OnChanged then
		Profile.OnChanged(player)
	end
end

local function write(player)
	dirty[player] = nil
	local d = data[player]
	local s = getStore()
	if not (s and d) then
		return
	end
	lastWrite[player] = os.clock()
	local saved = { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, TutorialDone = d.TutorialDone }
	pcall(function()
		s:SetAsync("u" .. player.UserId, saved)
	end)
end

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
	local saved
	local s = getStore()
	if s then
		local ok, v = pcall(function()
			return s:GetAsync("u" .. player.UserId)
		end)
		if ok then
			saved = v
		end
	end
	if not player.Parent then
		return nil
	end
	data[player] = Profile.Clean(saved)
	Profile.CheckVip(player)
	return data[player]
end

-- the client asks once its screens are ready (the copy sent at join may arrive before anyone listens)
function Profile.Send(player)
	publish(player)
end

function Profile.Get(player)
	return data[player]
end

function Profile.Reward(player, kind, cpuLevel)
	local d = data[player]
	if not d then
		return 0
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
	d.Coins += coins
	changed(player)
	net:FireClient(player, "Coins", coins, kind)
	return coins
end

function Profile.Buy(player, id)
	local d = data[player]
	local it = DuelConfig.ShopById[id]
	if not (d and it) or d.Owned[id] or d.Coins < it.Price then
		return false
	end
	d.Coins -= it.Price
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
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if bought and passId == SHOP.VipPassId then
			Profile.CheckVip(player)
		end
	end)
end

function Profile.Leave(player)
	if dirty[player] then
		write(player)
	end
	data[player], dirty[player], lastWrite[player] = nil, nil, nil
end

return Profile
