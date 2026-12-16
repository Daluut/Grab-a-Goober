--[[
	SYSTEM: SHOP  (ModuleScript in ServerScriptService.Systems)
	Buys Content.Shop offers with Gold or Rift Gems. The server checks the offer, the price
	(including today's Daily Deal discount), the wallet, and the deal's once-a-day limit.
	  ShopBuy(offerId)          Net message. Answers "ShopResult" (ok, offerId, message).
	  Fn "Shop"                 -> { Deal = offerId, DealPrice, DealBought, EndsIn = seconds }
]]
local Shop = {}
local ctx

local function offer(id)
	for _, o in ipairs(ctx.Content.Shop.Offers) do
		if o.Id == id then
			return o
		end
	end
end

function Shop.DealId(day)
	local pool = ctx.Content.Shop.DealPool
	return pool[day % #pool + 1] -- a different pick each day, cycling through the pool
end

function Shop.PriceOf(o, day)
	if o.Id == Shop.DealId(day) then
		return math.max(1, math.floor(o.Price * (1 - ctx.Content.Shop.Discount)))
	end
	return o.Price
end

function Shop.Init(c)
	ctx = c

	function ctx.Handlers.ShopBuy(player, F, id)
		local prof = ctx.Profiles[player]
		local o = type(id) == "string" and offer(id)
		if not prof or not prof.Created or not o then
			return
		end
		local day = ctx.today()
		local isDeal = o.Id == Shop.DealId(day)
		if isDeal and prof.ShopDealDay == day then
			ctx.Net:FireClient(player, "ShopResult", false, o.Id, "You already took today's deal")
			return
		end
		local price = Shop.PriceOf(o, day)
		local wallet = o.Currency == "Gems" and "Gems" or "Gold"
		if (prof[wallet] or 0) < price then
			ctx.Net:FireClient(player, "ShopResult", false, o.Id, "Not enough " .. (wallet == "Gems" and "Rift Gems" or "Gold"))
			return
		end
		if o.Item and not ctx.giveItem(prof, o.Item, o.N or 1) then
			ctx.Net:FireClient(player, "ShopResult", false, o.Id, "Your bag is full")
			return
		end
		if o.Grant then
			prof[o.Grant] = (prof[o.Grant] or 0) + (o.N or 1)
		end
		prof[wallet] -= price
		if isDeal then
			prof.ShopDealDay = day
		end
		local name = o.Name or ctx.Content.Items[o.Item].Name
		ctx.Net:FireClient(player, "ShopResult", true, o.Id, "Bought " .. ((o.N or 1) > 1 and (o.N .. "x ") or "") .. name)
		ctx.syncStats(prof)
		ctx.sendData(player)
	end

	ctx.FnHandlers.Shop = function(player)
		local prof = ctx.Profiles[player]
		local day = ctx.today()
		local deal = Shop.DealId(day)
		return {
			Deal = deal, DealPrice = Shop.PriceOf(offer(deal), day), DealBought = prof ~= nil and prof.ShopDealDay == day,
			EndsIn = (day + 1) * 86400 - os.time(),
		}
	end
end

return Shop
