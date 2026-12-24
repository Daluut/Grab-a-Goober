--[[
	PURCHASES  (ServerScriptService.Duels.Purchases)   every Robux grant, on the server only
	Products and passes are in DuelConfig.Products; an Id of 0 is not set up (never prompted, never shown).
	  ProcessReceipt   the game's ONE MarketplaceService.ProcessReceipt. A coin pack is granted through
	                   Profile.Receipt, which saves the coins together with the receipt's PurchaseId and only
	                   then answers PurchaseGranted. A receipt seen before is answered PurchaseGranted again
	                   without granting. Player gone, profile not loaded, unknown product or a failed save:
	                   NotProcessedYet (Roblox sends the receipt again later, nothing is lost or doubled).
	  Passes           checked on join with retries (Retries, Backoff); granted at once when Roblox reports a
	                   finished pass purchase.
	                   A check that keeps failing changes nothing: the last known ownership (saved in the
	                   profile) stays, so a Roblox outage never takes a perk away.
	  Bundles          (Cosmetics.Bundles) developer products: every item in it is granted for good with its Coins;
	                   if every item was already owned, Refund coins instead (nothing paid for is ever lost).
	  Season premium   (Cosmetics.Season.PremiumProduct) unlocks the premium track of the CURRENT season and pays
	                   every premium tier already reached; bought again (or after the season), Refund coins instead.
	  Tier skip        (Cosmetics.Season.TierSkip) one tier of the current season; at the top or with no season
	                   running, its Refund coins instead.
	  The club         (Cosmetics.Club.Id, a Roblox subscription "EXP-..."): checked on join with retries and
	                   whenever Players.UserSubscriptionStatusChanged fires; a check that fails changes nothing.
	Prices are never stored or shown from here: the shop asks MarketplaceService for each player's live price.
	There are no paid random items. If any are ever added they must use PolicyService and show exact odds.

	Purchases.Init()   Purchases.CheckPasses(player)   Purchases.CheckClub(player)
	Purchases.ProcessReceipt(receipt) -> decision   Purchases.ProductOf(productId) -> entry, kind | nil
	  kind "coins" | "bundle" | "season" | "skip" | "item" (a Robux exclusive cosmetic: Shop item with Robux = { Key, Id })
	Purchases.ByKey(key)   Purchases.Simulate(player, key) (the admin panel's test purchase)
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Purchases = { Retries = 3, Backoff = 2, SeasonRefund = 800 }
local PRODUCTS = DuelConfig.Products
local Cosmetics = DuelConfig.Cosmetics
local Season = require(script.Parent:WaitForChild("Season"))
local Track = require(script.Parent:WaitForChild("Track"))

function Purchases.ProductOf(productId)
	if type(productId) ~= "number" or productId <= 0 then
		return nil
	end
	for _, c in ipairs(PRODUCTS.Coins) do
		if c.Id == productId then
			return c, "coins"
		end
	end
	for _, b in ipairs(PRODUCTS.Bundles or {}) do
		if b.Id == productId then
			return b, "bundle"
		end
	end
	local sp = Cosmetics.Season.PremiumProduct
	if sp and (tonumber(sp.Id) or 0) > 0 and sp.Id == productId then
		return sp, "season"
	end
	local sk = Cosmetics.Season.TierSkip
	if sk and (tonumber(sk.Id) or 0) > 0 and sk.Id == productId then
		return sk, "skip"
	end
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Robux and (tonumber(it.Robux.Id) or 0) > 0 and it.Robux.Id == productId then
			return it, "item"
		end
	end
	return nil
end

-- every product, pass and the club by its Key (the ADMIN panel's test purchases: ids may still be 0)
-- -> entry, kind ("coins" | "bundle" | "season" | "item" | "pass" | "club")
function Purchases.ByKey(key)
	if type(key) ~= "string" then
		return nil
	end
	for _, c in ipairs(PRODUCTS.Coins) do
		if c.Key == key then
			return c, "coins"
		end
	end
	for _, b in ipairs(PRODUCTS.Bundles or {}) do
		if b.Key == key then
			return b, "bundle"
		end
	end
	if Cosmetics.Season.PremiumProduct.Key == key then
		return Cosmetics.Season.PremiumProduct, "season"
	end
	if Cosmetics.Season.TierSkip and Cosmetics.Season.TierSkip.Key == key then
		return Cosmetics.Season.TierSkip, "skip"
	end
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Robux and it.Robux.Key == key then
			return it, "item"
		end
	end
	for _, p in ipairs(PRODUCTS.Passes) do
		if p.Key == key then
			return p, "pass"
		end
	end
	if key == "Club" then
		return Cosmetics.Club, "club"
	end
	return nil
end

-- what a receipt grants (runs inside Profile.Receipt: saved together with the receipt id, rolled back on failure)
local function grant(player, entry, kind, d)
	if kind == "coins" then
		assert(Profile.Grant(player, entry.Coins, "robux:" .. entry.Key))
	elseif kind == "bundle" then
		local new = 0
		for _, id in ipairs(entry.Grants or {}) do
			if DuelConfig.ShopById[id] and not d.Owned[id] then
				d.Owned[id] = true
				Profile.ToWheel(d, id, false) -- (an emote: on the wheel if there is room)
				new += 1
			end
		end
		if (entry.Coins or 0) > 0 then
			assert(Profile.Grant(player, entry.Coins, "robux:" .. entry.Key))
		end
		if new == 0 and (entry.Refund or 0) > 0 then
			assert(Profile.Grant(player, entry.Refund, "refund:" .. entry.Key))
		end
	elseif kind == "item" then -- a Robux exclusive: yours for good (owned already: its coins instead)
		if d.Owned[entry.Id] then
			assert(Profile.Grant(player, entry.Robux.Refund or 0, "refund:" .. entry.Robux.Key))
		else
			d.Owned[entry.Id] = true
			Profile.ToWheel(d, entry.Id, false) -- (an emote: on the wheel if there is room)
		end
	elseif kind == "season" then
		if not Season.Unlock(player, d) then -- already premium, or no season running: the Robux still buys something
			assert(Profile.Grant(player, Purchases.SeasonRefund, "refund:" .. entry.Key))
		end
	elseif kind == "skip" then
		if not Season.Skip(player, d) then
			assert(Profile.Grant(player, entry.Refund or 0, "refund:" .. entry.Key))
		end
	end
end

function Purchases.ProcessReceipt(receipt)
	local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
	if type(receipt) ~= "table" then
		return NOT_YET
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return NOT_YET -- left mid-purchase: granted on their next visit
	end
	local entry, kind = Purchases.ProductOf(receipt.ProductId)
	if not entry then
		warn("[Duels] receipt for unknown product " .. tostring(receipt.ProductId) .. ": kept for later")
		return NOT_YET
	end
	if kind == "season" or kind == "skip" then
		Season.Ensure(player) -- the profile is on this season before premium is set
	end
	local key = kind == "item" and entry.Robux.Key or entry.Key
	local new = false -- (the same receipt can come again: counted once)
	local res = Profile.Receipt(player, tostring(receipt.PurchaseId), function(d)
		new = true
		Track.Paid(player, key)
		grant(player, entry, kind, d)
	end)
	if res == "granted" then
		if new then
			Track.Granted(player, key, kind, receipt.CurrencySpent)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return NOT_YET
end

-- A TEST PURCHASE (admin panel only: Duels.Admin checks who asks). Runs exactly what a real purchase runs: a
-- product through Profile.Receipt and grant() with a "test:" receipt id, a pass through Profile.SetPass, the club
-- through Profile.SetClub. No Robux, no Roblox window. -> "granted" | "retry" | nil (unknown key)
function Purchases.Simulate(player, key)
	local entry, kind = Purchases.ByKey(key)
	if not entry then
		return nil
	end
	if kind == "pass" then
		Profile.SetPass(player, entry.Key, true)
		return "granted"
	elseif kind == "club" then
		Profile.SetClub(player, true)
		return "granted"
	end
	if kind == "season" or kind == "skip" then
		Season.Ensure(player)
	end
	return Profile.Receipt(player, "test:" .. game:GetService("HttpService"):GenerateGUID(false), function(d)
		grant(player, entry, kind, d)
	end)
end

local function owns(player, id)
	local wait = Purchases.Backoff
	for attempt = 1, Purchases.Retries do
		local ok, res = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok then
			return true, res == true
		end
		if attempt < Purchases.Retries then
			task.wait(wait)
			wait *= 2
		end
	end
	return false
end

-- every pass with an id: ask Roblox (with retries); a definite answer updates the profile, a failure does not
function Purchases.CheckPasses(player, onlyId)
	for _, pass in ipairs(PRODUCTS.Passes) do
		local id = tonumber(pass.Id) or 0
		if id > 0 and (not onlyId or onlyId == id) and player.Parent then
			local ok, has = owns(player, id)
			if ok and player.Parent then
				Profile.SetPass(player, pass.Key, has)
			elseif not ok then
				warn("[Duels] could not check pass " .. pass.Key .. " for " .. player.UserId .. ": keeping what the profile says")
			end
		end
	end
end

-- THE CLUB: is this player subscribed? (retries; a failure keeps what the profile says)
function Purchases.CheckClub(player)
	if not Cosmetics.ClubOn() or not player.Parent then
		return
	end
	local wait = Purchases.Backoff
	for attempt = 1, Purchases.Retries do
		local ok, res = pcall(function()
			return MarketplaceService:GetUserSubscriptionStatusAsync(player, Cosmetics.Club.Id)
		end)
		if ok and type(res) == "table" then
			if player.Parent then
				Profile.SetClub(player, res.IsSubscribed == true)
			end
			return
		end
		if attempt < Purchases.Retries then
			task.wait(wait)
			wait *= 2
		end
	end
	warn("[Duels] could not check the club for " .. player.UserId .. ": keeping what the profile says")
end

function Purchases.Init()
	MarketplaceService.ProcessReceipt = Purchases.ProcessReceipt
	-- the club: Roblox says a subscription changed (bought, renewed, cancelled, expired): ask again
	pcall(function()
		Players.UserSubscriptionStatusChanged:Connect(function(player, subscriptionId)
			if subscriptionId == Cosmetics.Club.Id then
				task.spawn(Purchases.CheckClub, player)
			end
		end)
	end)
	-- bought: Roblox's own server-side event says so, so grant now (an ownership check right after a purchase
	-- can still answer from an old cache)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		for _, pass in ipairs(PRODUCTS.Passes) do
			if (tonumber(pass.Id) or 0) > 0 and pass.Id == passId then
				if bought then
					Profile.SetPass(player, pass.Key, true)
					Track.Paid(player, pass.Key)
					Track.Granted(player, pass.Key, "pass", 0) -- (Roblox does not say what a pass was sold for)
				else
					Track.PromptCancelled(player, pass.Key)
				end
			end
		end
	end)
	-- a product's window closed without buying (only counted: what was bought comes as a receipt)
	pcall(function()
		MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, bought)
			local player = not bought and Players:GetPlayerByUserId(userId)
			local entry, kind = Purchases.ProductOf(productId)
			if player and entry then
				Track.PromptCancelled(player, kind == "item" and entry.Robux.Key or entry.Key)
			end
		end)
	end)
end

return Purchases
