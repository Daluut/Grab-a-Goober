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
	  Season premium   (Cosmetics.Season.PremiumProduct) unlocks the premium track of the CURRENT season; bought
	                   again (or after the season), Refund coins instead.
	  The club         (Cosmetics.Club.Id, a Roblox subscription "EXP-..."): checked on join with retries and
	                   whenever Players.UserSubscriptionStatusChanged fires; a check that fails changes nothing.
	Prices are never stored or shown from here: the shop asks MarketplaceService for each player's live price.
	There are no paid random items. If any are ever added they must use PolicyService and show exact odds.

	Purchases.Init()   Purchases.CheckPasses(player)   Purchases.CheckClub(player)
	Purchases.ProcessReceipt(receipt) -> decision   Purchases.ProductOf(productId) -> entry, kind | nil
	  kind "coins" | "bundle" | "season"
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
				new += 1
			end
		end
		if (entry.Coins or 0) > 0 then
			assert(Profile.Grant(player, entry.Coins, "robux:" .. entry.Key))
		end
		if new == 0 and (entry.Refund or 0) > 0 then
			assert(Profile.Grant(player, entry.Refund, "refund:" .. entry.Key))
		end
	elseif kind == "season" then
		local S = Cosmetics.Season
		if Cosmetics.SeasonActive(os.time()) and d.Season.Id == S.Id and not d.Season.Premium then
			d.Season.Premium = true
		else -- already premium, or no season running: the Robux still buys something
			assert(Profile.Grant(player, Purchases.SeasonRefund, "refund:" .. entry.Key))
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
	if kind == "season" then
		Season.Ensure(player) -- the profile is on this season before premium is set
	end
	local res = Profile.Receipt(player, tostring(receipt.PurchaseId), function(d)
		grant(player, entry, kind, d)
	end)
	if res == "granted" then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return NOT_YET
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
		if not bought then
			return
		end
		for _, pass in ipairs(PRODUCTS.Passes) do
			if (tonumber(pass.Id) or 0) > 0 and pass.Id == passId then
				Profile.SetPass(player, pass.Key, true)
			end
		end
	end)
end

return Purchases
