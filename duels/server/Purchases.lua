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
	Prices are never stored or shown from here: the shop asks MarketplaceService for each player's live price.
	There are no paid random items. If any are ever added they must use PolicyService and show exact odds.

	Purchases.Init()   Purchases.CheckPasses(player)   Purchases.ProcessReceipt(receipt) -> decision
	Purchases.ProductOf(productId) -> coin pack entry | nil
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Purchases = { Retries = 3, Backoff = 2 }
local PRODUCTS = DuelConfig.Products

function Purchases.ProductOf(productId)
	if type(productId) ~= "number" or productId <= 0 then
		return nil
	end
	for _, c in ipairs(PRODUCTS.Coins) do
		if c.Id == productId then
			return c
		end
	end
	return nil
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
	local pack = Purchases.ProductOf(receipt.ProductId)
	if not pack then
		warn("[Duels] receipt for unknown product " .. tostring(receipt.ProductId) .. ": kept for later")
		return NOT_YET
	end
	local res = Profile.Receipt(player, tostring(receipt.PurchaseId), function()
		assert(Profile.Grant(player, pack.Coins, "robux:" .. pack.Key))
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

function Purchases.Init()
	MarketplaceService.ProcessReceipt = Purchases.ProcessReceipt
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
