--[[
	SHOP SCREEN  (StarterPlayerScripts.Duels.ShopScreen)   - the PIXEL CLASH shop and locker
	CATEGORIES down the left (Duels.Cosmetics.Categories): FEATURED, the ROBUX STORE (chips: COINS / EXCLUSIVES /
	BUNDLES / PASSES: coin packs, Robux-only cosmetics, bundles, the club, the season's premium track and the game
	passes), CHARACTER SKINS, WEAPON EFFECTS, VICTORY ANIMATIONS, EMOTES, PROFILE COSMETICS, then the LOCKER
	(everything you own, with loadout presets). A category with nothing in it is not shown (a product with Id 0
	is never shown, except in TEST MODE).
	TEST MODE (ShopScreen.SetTest, from the admin panel; the server only obeys admins): every Robux product is
	listed, ids or not, and BUY runs the server's own grant through Duels.Admin instead of Roblox's window.
	Across the top: your Clash Coins, a SEARCH box and the OWNED filter (ALL / OWNED / NOT OWNED); under it the
	kind chips of the open category (e.g. TRAILS / HIT EFFECTS / ULTIMATE FX), or the loadout slots in the LOCKER.
	A grid of cards; pressing one shows it in the PREVIEW panel on the right (animated: the trail swings, the
	victory plays, the emote pops) with what it is, where it comes from and one button:
	  BUY (coins) -> a confirmation window with the price and your coins after; EQUIP / UNEQUIP once owned;
	  Robux items (bundles, passes, coin packs, the club, the season's premium track) show their live price from
	  Roblox and open Roblox's own purchase window. The server grants everything (Duels.Purchases, Duels.Profile).
	Everything sold for Robux has its own pixel picture (ShopArt, drawn by tools/shop_art.py: coins, stacks, a sack, a
	chest...); the PREVIEW of a pack also shows each item in it.
	Nothing here changes a fight, and there are no random rewards: every price and every bundle's contents are
	shown before buying.
	ShopScreen.Build(router, stage, net) -> screen    ShopScreen.Apply(profile)    ShopScreen.Data
	ShopScreen.Tabs() -> the category keys shown now   ShopScreen.Entries() -> what the grid lists now
	ShopScreen.Select(i) (tests)   ShopScreen.TierOf(item)   ShopScreen.SetTest(on)   ShopScreen.Test
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local ShopArt = require(script.Parent:WaitForChild("ShopArt"))

local ShopScreen = { Data = nil, Tab = "Featured", Chip = "All", Owned = "All", Query = "", Pages = {}, Slot = 1, Test = false }
local C = Kit.C
local SHOP = DuelConfig.Shop
local COS = DuelConfig.Cosmetics
local PRODUCTS = DuelConfig.Products
local byId = DuelConfig.ShopById

-- THE LOOK: a framed pixel window (indigo, a gold frame with corner studs), a gold title banner, a red X,
-- chunky buttons with a light top line and a dark lip. All text white with a black outline.
local WIN = Color3.fromRGB(53, 34, 44)
local WIN_DARK = Color3.fromRGB(28, 18, 26)
local CARD = Color3.fromRGB(59, 33, 28)
local SLATE = Color3.fromRGB(92, 50, 36)
local GREEN = Color3.fromRGB(64, 186, 84)
local PURPLE = Color3.fromRGB(150, 90, 236)
local DEEP_GOLD = Color3.fromRGB(150, 104, 24)
local MUTED = Color3.fromRGB(205, 180, 138)

local ui = {}
local router, net

local function stroke(t, px)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = px or 2 }, t)
	return t
end

local function lips(b)
	Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, Size = UDim2.new(1, 0, 0, 3), ZIndex = b.ZIndex }, b)
	Kit.make("Frame", { Name = "Lip", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), ZIndex = b.ZIndex }, b)
end

local function studs(f, color, px)
	for _, a in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		Kit.make("Frame", { Name = "Stud", BackgroundColor3 = color, AnchorPoint = Vector2.new(a[1], a[2]), Position = UDim2.new(a[1], a[1] == 0 and 3 or -3, a[2], a[2] == 0 and 3 or -3), Size = UDim2.fromOffset(px or 4, px or 4), ZIndex = f.ZIndex + 2 }, f)
	end
end

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	lips(b)
	stroke(Kit.text(b, { Name = "Label", Text = label, ZIndex = b.ZIndex + 1, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) }))
	return b
end

-- LIVE PRICES: asked from Roblox once per product for this player (never written in the game): "R$ 99", or
-- for the club subscription the local price and period Roblox gives ("$4.99 /MONTH")
local prices, asked = {}, {}
local function price(id, kind)
	if prices[id] == nil and not asked[id] then
		asked[id] = true
		task.spawn(function()
			local ok, info = pcall(function()
				if kind == "sub" then -- a subscription is priced in the player's own money ("$4.99" "/month")
					return MarketplaceService:GetSubscriptionProductInfoAsync(id)
				end
				return MarketplaceService:GetProductInfo(id, kind == "pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
			end)
			local shown
			if ok and type(info) == "table" then
				if kind == "sub" and type(info.DisplayPrice) == "string" then
					shown = info.DisplayPrice .. " " .. string.upper(tostring(info.DisplaySubscriptionPeriod or ""))
				elseif type(info.PriceInRobux) == "number" then
					shown = "R$ " .. info.PriceInRobux
				end
			end
			if shown then
				prices[id] = shown
			else
				asked[id] = nil -- ask again next time
			end
			if ui.Box then
				ShopScreen.Refresh()
			end
		end)
	end
	return prices[id]
end

-- the tier label of an item (DuelConfig.Shop.Tiers by price; no price = Special)
function ShopScreen.TierOf(it)
	if not it.Price then
		return SHOP.Special
	end
	for _, t in ipairs(SHOP.Tiers) do
		if it.Price >= t.Min then
			return t
		end
	end
	return SHOP.Tiers[#SHOP.Tiers]
end

local function myName()
	local lp = Players.LocalPlayer
	return string.upper(lp and lp.DisplayName or "PLAYER")
end

local function fighterName(it)
	local r = it.Fighter and DuelConfig.Roster[it.Fighter]
	return r and r.Name
end

-- OWNERSHIP AND EQUIPPED (from the profile the server sent)
local function owns(it)
	local d = ShopScreen.Data
	return d ~= nil and d.Owned[it.Id] == true
end

local function equipped(it)
	local d = ShopScreen.Data
	if not d then
		return false
	end
	if it.Kind == "Skin" then
		return (d.Equipped.Skins or {})[fighterName(it) or ""] == it.Id
	end
	if it.Kind == "Emote" then -- emotes: on the EMOTE WHEEL (up to Cosmetics.WheelSize of them)
		local club = d.Club ~= nil and d.Club.Active == true
		return table.find(DuelConfig.Cosmetics.Wheel(d.Equipped, d.Owned, club), it.Id) ~= nil
	end
	return d.Equipped[it.Kind] == it.Id
end

local function clubOn()
	local d = ShopScreen.Data
	return d ~= nil and d.Club ~= nil and d.Club.Active == true
end

-- ENTRIES: what a category lists. { Kind = "item" | "bundle" | "pass" | "coins" | "club" | "season", Item, Def, Name }
local function itemEntry(it)
	return { Kind = "item", Item = it, Name = it.Name, Key = it.Id }
end

local function listed(it)
	-- coin items that are really on sale (skins: once their art is uploaded); anything else once you own it.
	-- (what everyone has for nothing is not shop goods: it is in the LOCKER, to take off the wheel or put back)
	return not it.Free and (COS.ForSale(it) or owns(it))
end

-- a Robux product is listed once its id is set (or in TEST MODE, for admins)
local function live(id)
	return (tonumber(id) or 0) > 0 or ShopScreen.Test
end

local function bundleEntries()
	local out = {}
	for _, b in ipairs(PRODUCTS.Bundles or {}) do
		if live(b.Id) then
			table.insert(out, { Kind = "bundle", Def = b, Name = b.Name, Key = b.Key, Group = "Bundles" })
		end
	end
	return out
end

local function vipEntries()
	local out = {}
	local d = ShopScreen.Data
	if COS.ClubOn() or ShopScreen.Test then
		table.insert(out, { Kind = "club", Def = COS.Club, Name = COS.Club.Name, Key = "Club", Group = "Passes" })
	end
	local S = COS.Season
	if ShopScreen.Test or COS.SeasonActive(os.time()) and COS.PremiumOnSale(S) then
		table.insert(out, { Kind = "season", Def = S, Name = S.Name .. " PREMIUM", Key = "Season", Group = "Passes" })
	end
	for _, p in ipairs(PRODUCTS.Passes) do
		local mine = d and d.Passes and d.Passes[p.Key]
		if live(p.Id) and (mine or DuelConfig.PassOnSale(p) or ShopScreen.Test) then
			table.insert(out, { Kind = "pass", Def = p, Name = p.Name, Key = p.Key, Group = "Passes" })
		end
	end
	return out
end

local function coinEntries()
	local out = {}
	for _, c in ipairs(PRODUCTS.Coins) do
		if live(c.Id) then
			table.insert(out, { Kind = "coins", Def = c, Name = "+" .. c.Coins .. " CLASH COINS", Key = c.Key, Group = "Coins" })
		end
	end
	return out
end

-- ROBUX EXCLUSIVES: cosmetics only sold for Robux (each its own developer product); owned ones stay listed
local function exclusiveEntries()
	local out = {}
	for _, it in ipairs(SHOP.Items) do
		if it.Robux and (COS.RobuxOnSale(it) or ShopScreen.Test or owns(it)) then
			local e = itemEntry(it)
			e.Group = "Exclusive"
			table.insert(out, e)
		end
	end
	return out
end

local CATS = {}
for _, c in ipairs(COS.Categories) do
	CATS[c.Key] = c
end
CATS.Locker = { Key = "Locker", Label = "LOCKER", Icon = "Trophy", Kinds = { "Skin", "Trail", "Spark", "UltFx", "Victory", "Ko", "Emote", "Border", "Banner", "Title" } }
local ORDER = {}
for _, c in ipairs(COS.Categories) do
	table.insert(ORDER, c.Key)
end
table.insert(ORDER, "Locker")
local SHORT = { Featured = "FEATURED", Skins = "SKINS", Weapon = "WEAPON FX", Victory = "VICTORY", Emotes = "EMOTES", Profile = "PROFILE", Robux = "ROBUX", Locker = "LOCKER" }
local GROUPS = { Coins = "COINS", Exclusive = "EXCLUSIVES", Bundles = "BUNDLES", Passes = "PASSES" }

-- everything a category holds, before the chips, the search and the owned filter
local function raw(key)
	local cat = CATS[key]
	if key == "Featured" then
		local out = {}
		for _, id in ipairs(COS.Featured) do
			local it = byId[id]
			if it then
				if COS.ForSale(it) then
					table.insert(out, itemEntry(it))
				end
			else
				for _, b in ipairs(bundleEntries()) do
					if b.Def.Key == id then
						table.insert(out, b)
					end
				end
			end
		end
		return out
	elseif key == "Robux" then
		local out = coinEntries()
		for _, list in ipairs({ exclusiveEntries(), bundleEntries(), vipEntries() }) do
			table.move(list, 1, #list, #out + 1, out)
		end
		return out
	end
	local kinds = {}
	for _, k in ipairs(cat.Kinds or {}) do
		kinds[k] = true
	end
	local out = {}
	for _, it in ipairs(SHOP.Items) do
		if kinds[it.Kind] and (it.Kind ~= "Skin" or COS.SkinOut(it)) and (key == "Locker" and owns(it) or key ~= "Locker" and listed(it)) then
			table.insert(out, itemEntry(it))
		end
	end
	return out
end

function ShopScreen.Tabs()
	local t = {}
	for _, key in ipairs(ORDER) do
		if key == "Locker" or #raw(key) > 0 then
			table.insert(t, key)
		end
	end
	return t
end

local function entryOwned(e)
	if e.Kind == "item" then
		return owns(e.Item)
	elseif e.Kind == "pass" then
		local d = ShopScreen.Data
		return d and d.Passes and d.Passes[e.Def.Key] == true or false
	elseif e.Kind == "bundle" then
		for _, id in ipairs(e.Def.Grants or {}) do
			if not (byId[id] and owns(byId[id])) then
				return false
			end
		end
		return true
	elseif e.Kind == "club" then
		return clubOn()
	elseif e.Kind == "season" then
		local d = ShopScreen.Data
		return d and d.Season and d.Season.Premium == true or false
	end
	return false
end

function ShopScreen.Entries()
	local q = string.lower(ShopScreen.Query or "")
	local out = {}
	for _, e in ipairs(raw(ShopScreen.Tab)) do
		local ok = true
		if ShopScreen.Chip ~= "All" and not (e.Group == ShopScreen.Chip or e.Group == nil and e.Item and e.Item.Kind == ShopScreen.Chip) then
			ok = false
		end
		if q ~= "" and not string.find(string.lower(e.Name), q, 1, true) then
			ok = false
		end
		local mine = entryOwned(e)
		if ShopScreen.Owned == "Owned" and not mine or ShopScreen.Owned == "New" and mine then
			ok = false
		end
		if ok then
			table.insert(out, e)
		end
	end
	return out
end

-- PREVIEW CONTENT for a card or the big panel (rebuilt only when the entry changes)
local function clear(well)
	for _, c in ipairs(well:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function plate(well, banner, title, z)
	local p = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = banner and banner.Color or C.Plum, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.88, 0.46), ZIndex = z }, well)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, p)
	CosmeticFx.Banner(p, banner)
	Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.3, Size = UDim2.fromScale(0.03, 1), ZIndex = z }, p)
	Kit.text(p, { Name = "PlateName", Text = myName(), ZIndex = z + 1, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.14), Size = UDim2.fromScale(0.86, 0.36), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	Kit.text(p, { Name = "TitleText", Text = title and title.Name or "FIGHTER", TextColor3 = title and C.Gold or C.Paper, TextTransparency = title and 0 or 0.4, ZIndex = z + 1, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.58), Size = UDim2.fromScale(0.86, 0.26), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	return p
end

-- a product's picture (ShopArt), the biggest square that fits the box: pixel rectangles, or the uploaded sheet
local function picture(well, key, props)
	local px = ShopArt[key]
	if not px then
		return nil
	end
	local box = Kit.make("Frame", { Name = "Art", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) }, well)
	for k, v in pairs(props) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	local n = ShopArt.Size
	if (tonumber(SHOP.ArtSheet) or 0) > 0 then
		Kit.make("ImageLabel", { Name = "Px", BackgroundTransparency = 1, Image = "rbxassetid://" .. SHOP.ArtSheet, ResampleMode = Enum.ResamplerMode.Pixelated, ImageRectSize = Vector2.new(n, n), ImageRectOffset = Vector2.new((table.find(ShopArt.Order, key) - 1) * n, 0), Size = UDim2.fromScale(1, 1), ZIndex = box.ZIndex }, box)
		return box
	end
	for _, r in ipairs(px) do
		local c = r[5]
		Kit.make("Frame", { Name = "Px", BorderSizePixel = 0, ZIndex = box.ZIndex + (c == px[1][5] and 0 or 1), BackgroundColor3 = Color3.fromRGB(c // 65536, c // 256 % 256, c % 256), Position = UDim2.fromScale(r[1] / n, r[2] / n), Size = UDim2.fromScale(r[3] / n + 0.003, r[4] / n + 0.003) }, box)
	end
	return box
end

local drawItem
local function draw(well, e, live)
	for w, fx in pairs(ui.LiveFx) do -- (this box's effect, and those of the small boxes in it)
		if w == well or w:IsDescendantOf(well) then
			CosmeticFx.Stop(fx)
			ui.LiveFx[w] = nil
		end
	end
	clear(well)
	if not e then
		return
	end
	local z = well.ZIndex + 1
	local d = ShopScreen.Data
	if e.Kind == "item" then
		local it = e.Item
		if it.Robux and not live and ShopArt[it.Robux.Key] then -- (a card; the preview shows the real thing, moving)
			picture(well, it.Robux.Key, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.9), ZIndex = z })
		elseif it.Kind == "Banner" or it.Kind == "Title" then
			local banner = it.Kind == "Banner" and it or (d and byId[d.Equipped.Banner or ""])
			local title = it.Kind == "Title" and it or (d and byId[d.Equipped.Title or ""])
			plate(well, banner, title, z)
		elseif it.Kind == "Border" then
			local sq = Kit.make("Frame", { Name = "Portrait", BackgroundColor3 = WIN_DARK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = z }, well)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, sq)
			Kit.icon(sq, "Profile", MUTED, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.6), ZIndex = z })
			CosmeticFx.Border(sq, it)
		elseif it.Kind == "Emote" then
			CosmeticFx.Bubble(well, it.Sticker, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.5, 0.62), ZIndex = z })
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, well:FindFirstChild("Bubble"))
		elseif it.Kind == "Skin" then
			local rec = FighterArt.Sprite(well, it.Fighter, { Name = "SkinArt", Size = UDim2.fromScale(0.9, 0.96), ZIndex = z }, not live and "bust" or nil)
			rec.Skin = it.Id
			rec.Still = not live
		else
			ui.LiveFx[well] = CosmeticFx.Play(well, it, { ZIndex = z, Still = not live, Clip = true })
		end
	else -- sold for Robux: its own picture on a glow of its colour, and (in the preview) what is inside
		local tint = e.Kind == "coins" and DEEP_GOLD or e.Kind == "bundle" and SLATE or PURPLE
		local glow = Kit.make("Frame", { Name = "Glow", BackgroundColor3 = tint, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = well.ZIndex }, well)
		Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(1, 0.35) }) }, glow)
		local key = e.Kind == "club" and "Club" or e.Kind == "season" and "Season" or e.Def.Key
		local grants = live and e.Def.Grants or {}
		local big = e.Kind == "coins"
		local h = big and 0.72 or #grants > 0 and 0.62 or 0.9
		picture(well, key, { Position = UDim2.fromScale(0.5, big and 0.39 or #grants > 0 and 0.34 or 0.5), Size = UDim2.fromScale(0.94, h), ZIndex = z })
		if big then
			stroke(Kit.text(well, { Name = "Big", Text = "+" .. e.Def.Coins, TextColor3 = C.Gold, ZIndex = z + 2, Position = UDim2.fromScale(0.05, 0.76), Size = UDim2.fromScale(0.9, 0.2) }))
		end
		-- the row of items: each one drawn as on its own card
		local list = {}
		for _, id in ipairs(grants) do
			table.insert(list, byId[id])
		end
		if #grants > 0 and (e.Def.Coins or 0) > 0 then
			table.insert(list, "coins")
		end
		local step = math.min(0.2, 0.96 / math.max(1, #list))
		for i, it in ipairs(list) do
			local slot = Kit.make("Frame", { Name = "Inside" .. i, BackgroundColor3 = WIN_DARK, ClipsDescendants = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (i - (#list + 1) / 2) * step, 0.82), Size = UDim2.fromScale(step * 0.9, 0.28), ZIndex = z + 2 }, well)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, slot)
			Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, slot)
			if it == "coins" then
				picture(slot, "Coins500", { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), ZIndex = z + 3 })
			elseif it.Kind == "Title" then -- (a name is too small to read in here: a medal stands for it)
				Kit.icon(slot, "Medal", C.Gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), ZIndex = z + 3 })
			elseif it.Kind == "Banner" then
				local p = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = it.Color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.44), ZIndex = z + 3 }, slot)
				Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, p)
				CosmeticFx.Banner(p, it)
			else
				drawItem(slot, it)
			end
		end
		if e.Kind == "club" and live then
			ui.LiveFx[well] = CosmeticFx.Play(well, { Style = "Lanterns", Color = C.Gold, Color2 = Color3.fromRGB(255, 240, 200) }, { ZIndex = z, Clip = true })
		end
	end
end
function drawItem(well, it)
	draw(well, itemEntry(it), false)
end

-- a cosmetic's picture on another screen (the battle pass): the same drawing as here
function ShopScreen.DrawItem(well, it, alive)
	ui.LiveFx = ui.LiveFx or {}
	draw(well, it and itemEntry(it), alive)
end

-- what one card or the panel says about an entry: price line, button label, button colour, enabled
local function status(e)
	local d = ShopScreen.Data
	if e.Kind == "item" then
		local it = e.Item
		if equipped(it) then
			if it.Kind == "Emote" then
				return "ON WHEEL", "TAKE OFF", C.Gold, true
			end
			return "EQUIPPED", "UNEQUIP", C.Gold, true
		elseif owns(it) then
			if it.Club and not clubOn() then
				return "CLUB ONLY", "CLUB ONLY", SLATE, false
			end
			if it.Kind == "Emote" then
				return "OWNED", "ADD TO WHEEL", C.Blue, true
			end
			return "OWNED", "EQUIP", C.Blue, true
		elseif it.Robux then
			if ShopScreen.Test then
				return "TEST: FREE", "TEST BUY", PURPLE, true
			end
			return price(it.Robux.Id, "product") or "...", "BUY", PURPLE, true
		elseif it.Price then
			local can = d and d.Coins >= it.Price
			return tostring(it.Price), "BUY", can and GREEN or SLATE, true
		end
		return "FROM: " .. string.upper(it.Source or "?"), "NOT FOR SALE", SLATE, false
	end
	local mine = entryOwned(e)
	local id = e.Def.Id
	if ShopScreen.Test and not mine then -- an admin's test purchase: no Robux, no Roblox window
		return "TEST: FREE", "TEST BUY", e.Kind == "coins" and GREEN or PURPLE, true
	end
	if e.Kind == "club" then
		local r = price(id, "sub")
		if mine then
			return "SUBSCRIBED", "SUBSCRIBED", C.Gold, false
		end
		return r or "...", "SUBSCRIBE", PURPLE, true
	elseif e.Kind == "season" then
		local pid = e.Def.PremiumProduct.Id
		local r = price(pid, "product")
		if mine then
			return "UNLOCKED", "UNLOCKED", C.Gold, false
		end
		return r or "...", "UNLOCK", PURPLE, true
	elseif e.Kind == "pass" then
		local r = price(id, "pass")
		if mine then
			return "OWNED", "OWNED", C.Gold, false
		end
		return r or "...", "BUY", PURPLE, true
	elseif e.Kind == "bundle" then
		local r = price(id, "product")
		if mine then -- every item owned already: it would only refund coins, so it is not offered
			return "ALL OWNED", "ALL OWNED", C.Gold, false
		end
		return r or "...", "BUY", PURPLE, true
	elseif e.Kind == "coins" then
		local r = price(id, "product")
		return r or "...", "BUY", GREEN, true
	end
	return "", "", SLATE, false
end

-- the panel's description lines
local function describe(e)
	if e.Kind == "item" then
		local it = e.Item
		local kind = COS.Kinds[it.Kind]
		local lines = {}
		if it.Desc then
			table.insert(lines, string.upper(it.Desc))
		end
		if it.Kind == "Skin" then
			table.insert(lines, "COSTUME COLOURS FOR " .. (fighterName(it) or "?") .. " (WEAPON INCLUDED)")
		elseif it.Kind == "Trail" then
			table.insert(lines, "THE COLOUR OF EVERY SWING YOU MAKE")
		elseif it.Kind == "Spark" then
			table.insert(lines, "THE SPARKS YOUR HITS THROW")
		elseif it.Kind == "UltFx" then
			table.insert(lines, "YOUR ULTIMATE CUT-IN IN THESE COLOURS")
		elseif it.Kind == "Victory" then
			table.insert(lines, "PLAYS ROUND YOU ON THE PODIUM WHEN YOU WIN")
		elseif it.Kind == "Ko" then
			table.insert(lines, "PLAYS OVER ANYONE YOUR TEAM KNOCKS OUT")
		elseif it.Kind == "Emote" then
			table.insert(lines, "PRESS " .. "EMOTE IN A MATCH TO SHOW IT")
		elseif it.Kind == "Border" then
			table.insert(lines, "FRAMES YOUR NAME ON THE VERSUS SCREEN")
		end
		if it.Club then
			table.insert(lines, "WORKS WHILE YOU ARE IN THE CLUB")
		end
		if it.Robux then
			table.insert(lines, "ROBUX EXCLUSIVE: NEVER SOLD FOR COINS")
		elseif not it.Price and it.Source and not it.Free then
			table.insert(lines, "FROM: " .. string.upper(it.Source))
		end
		return (kind and kind.Label or it.Kind), lines
	elseif e.Kind == "bundle" then
		local lines = {}
		for _, id in ipairs(e.Def.Grants or {}) do
			local it = byId[id]
			if it then
				table.insert(lines, (owns(it) and "OWNED: " or "") .. it.Name)
			end
		end
		if (e.Def.Coins or 0) > 0 then
			table.insert(lines, "+" .. e.Def.Coins .. " CLASH COINS")
		end
		return "BUNDLE", lines
	elseif e.Kind == "pass" then
		return "GAME PASS (FOR GOOD)", e.Def.Lines or {}
	elseif e.Kind == "club" then
		local lines = table.clone(COS.Club.Lines or {})
		table.insert(lines, "A MONTHLY SUBSCRIPTION: CANCEL ANY TIME")
		return "SUBSCRIPTION", lines
	elseif e.Kind == "season" then
		return "SEASON PREMIUM TRACK", { "UNLOCKS THE PREMIUM REWARDS OF THIS SEASON", "SEE EVERY REWARD FIRST: PROGRESS > SEASON", "TIERS YOU REACHED ALREADY ARE GIVEN AT ONCE", "COSMETICS AND COINS ONLY" }
	elseif e.Kind == "coins" then
		return "CLASH COINS", { "SPEND THEM ON ANY COSMETIC IN THE SHOP", "COINS ARE ALSO EARNED BY PLAYING" }
	end
	return "", {}
end

local refresh

local function act(e)
	local d = ShopScreen.Data
	if not (e and d) then
		return
	end
	local lp = Players.LocalPlayer
	if e.Kind == "item" then
		local it = e.Item
		if equipped(it) then
			if it.Kind == "Skin" then
				net:FireServer("Equip", "Skin", fighterName(it))
			elseif it.Kind == "Emote" then
				net:FireServer("Equip", "Wheel", it.Id)
			else
				net:FireServer("Equip", it.Kind)
			end
			UISound.Play("Back")
		elseif owns(it) then
			if it.Club and not clubOn() then
				UISound.Play("Locked")
				return
			end
			net:FireServer("Equip", it.Id)
			UISound.Play("Select")
		elseif it.Robux then
			UISound.Play("Select")
			if ShopScreen.Test then
				net:FireServer("Admin", "Product", it.Robux.Key)
			else
				MarketplaceService:PromptProductPurchase(lp, it.Robux.Id)
			end
		elseif it.Price then
			if d.Coins < it.Price then
				UISound.Play("Locked")
				router.Toast("NOT ENOUGH CLASH COINS: PLAY MATCHES AND MISSIONS TO EARN MORE")
			else
				ShopScreen.Confirm(it)
			end
		else
			UISound.Play("Locked")
		end
		return
	end
	local _, _, _, on = status(e)
	if not on then
		UISound.Play("Locked")
		return
	end
	UISound.Play("Select")
	if ShopScreen.Test then -- the server checks the sender is an admin, then runs the real grant
		local key = e.Kind == "club" and "Club" or e.Kind == "season" and e.Def.PremiumProduct.Key or e.Def.Key
		net:FireServer("Admin", "Product", key)
		return
	end
	-- Roblox's own purchase window is the confirmation; the server grants after Roblox says it is paid
	if e.Kind == "club" then
		MarketplaceService:PromptSubscriptionPurchase(lp, e.Def.Id)
	elseif e.Kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(lp, e.Def.Id)
	elseif e.Kind == "season" then
		MarketplaceService:PromptProductPurchase(lp, e.Def.PremiumProduct.Id)
	else
		MarketplaceService:PromptProductPurchase(lp, e.Def.Id)
	end
end

-- THE CONFIRMATION WINDOW for a coin purchase
function ShopScreen.Confirm(it)
	local d = ShopScreen.Data
	ui.Pending = it
	ui.Modal.Visible = true
	ui.ModalText.Text = "BUY " .. it.Name .. "?"
	ui.ModalPrice.Text = it.Price .. " CLASH COINS"
	ui.ModalAfter.Text = d and ("YOU HAVE " .. d.Coins .. ", AFTER: " .. (d.Coins - it.Price)) or ""
	UISound.Play("Select")
end

local function closeModal()
	ui.Pending = nil
	ui.Modal.Visible = false
end

refresh = function()
	if not ui.Box then
		return
	end
	local d = ShopScreen.Data
	ui.Coins.Text = d and tostring(d.Coins) or "..."
	-- categories
	local tabs = ShopScreen.Tabs()
	local shown = {}
	for i, key in ipairs(tabs) do
		shown[key] = true
		local b = ui.Tabs[key]
		local on = key == ShopScreen.Tab
		b.Visible = true
		if not Kit.Compact() then -- (a phone's places: Duels.Phone)
			b.Position = UDim2.fromScale(0.02, 0.09 + (i - 1) * 0.083)
		end
		b.BackgroundColor3 = on and (key == "Robux" and PURPLE or key == "Locker" and C.Blue or C.Gold) or SLATE
		b.Label.TextColor3 = on and C.Paper or MUTED
		Kit.tint(ui.TabIcons[key], on and C.Paper or MUTED)
	end
	for key, b in pairs(ui.Tabs) do
		if not shown[key] then
			b.Visible = false
		end
	end
	if not shown[ShopScreen.Tab] then
		ShopScreen.Tab = tabs[1]
	end
	-- chips: the kinds in the open category (or the loadout slots in the LOCKER)
	local cat = CATS[ShopScreen.Tab]
	local list = cat and (cat.Groups or cat.Kinds)
	local kinds = (list and #list > 1) and list or nil
	local locker = ShopScreen.Tab == "Locker"
	if not kinds or not table.find(kinds, ShopScreen.Chip) then
		ShopScreen.Chip = "All"
	end
	local chipList = { "All" }
	for _, k in ipairs(kinds or {}) do
		table.insert(chipList, k)
	end
	ui.ChipList = kinds and chipList or nil
	for key, b in pairs(ui.Chips) do
		local i = table.find(chipList, key)
		b.Visible = kinds ~= nil and i ~= nil and not locker
		if b.Visible then
			b.Position = UDim2.fromScale(0.19 + (i - 1) * 0.088, 0.185)
			b.BackgroundColor3 = key == ShopScreen.Chip and C.Gold or SLATE
		end
	end
	ui.TestTag.Visible = ShopScreen.Test
	-- loadouts (LOCKER only): pick a slot, then WEAR it or SAVE what you have on into it
	local slots = d and d.LoadoutSlots or COS.Loadouts.Base
	ShopScreen.Slot = math.clamp(ShopScreen.Slot, 1, slots)
	for i, b in ipairs(ui.Loads) do
		b.Visible = locker and i <= slots
		local l = d and d.Loadouts and d.Loadouts[i]
		b.Label.Text = l and l.Name or ("SLOT " .. i)
		b.BackgroundColor3 = i == ShopScreen.Slot and C.Blue or SLATE
	end
	ui.LoadWear.Visible = locker
	ui.LoadSave.Visible = locker
	local phone = Kit.Compact() -- a phone has no room for the chips: the KIND button turns through them
	ui.LoadKinds.Visible = locker or phone and kinds ~= nil
	if ui.LoadKinds.Visible then
		ui.LoadKinds.Text = (phone and "" or "KIND: ") .. (ShopScreen.Chip == "All" and (phone and "ALL KINDS" or "ALL") or GROUPS[ShopScreen.Chip] or COS.Kinds[ShopScreen.Chip].Plural)
	end
	ui.OwnedBtn.Label.Text = ({ All = "SHOW: ALL", Owned = "SHOW: OWNED", New = "SHOW: NOT OWNED" })[ShopScreen.Owned]
	ui.OwnedBtn.Visible = not locker
	-- the grid, in pages
	local entries = ShopScreen.Entries()
	ui.Empty.Visible = #entries == 0
	ui.Empty.Text = ShopScreen.Query ~= "" and "NOTHING MATCHES YOUR SEARCH" or (locker and "NOTHING OWNED HERE YET" or "NOTHING HERE YET")
	local per = #ui.Cards
	local pages = math.max(1, math.ceil(#entries / per))
	local pk = ShopScreen.Tab .. ":" .. ShopScreen.Chip
	local page = math.clamp(ShopScreen.Pages[pk] or 1, 1, pages)
	ShopScreen.Pages[pk] = page
	ui.PageText.Text = page .. " / " .. pages
	ui.PageText.Visible = pages > 1
	ui.Prev.Visible = pages > 1
	ui.Next.Visible = pages > 1
	for i, card in ipairs(ui.Cards) do
		local e = entries[(page - 1) * per + i]
		card.Frame.Visible = e ~= nil
		card.Entry = e
		if e then
			local key = e.Kind .. ":" .. e.Key .. (d and (d.Equipped.Banner or "") .. (d.Equipped.Title or "") or "")
			if card.Shown ~= key then
				card.Shown = key
				draw(card.Well, e, false)
			end
			local line, _, color = status(e)
			local tier = e.Item and ShopScreen.TierOf(e.Item)
			card.Name.Text = e.Name
			card.Name.TextColor3 = tier and tier.Color or C.Paper
			card.Kind.Text = e.Item and COS.Kinds[e.Item.Kind].Label or (e.Kind == "pass" and "GAME PASS" or e.Kind == "club" and "SUBSCRIPTION" or e.Kind == "season" and "SEASON" or e.Kind == "coins" and "CLASH COINS" or "BUNDLE")
			card.Price.Text = line
			card.PriceCoin.Visible = e.Item ~= nil and e.Item.Price ~= nil and not owns(e.Item)
			card.Price.TextColor3 = (line == "EQUIPPED" or line == "OWNED") and C.Gold or C.Paper
			card.Ribbon.Visible = line == "EQUIPPED" or line == "OWNED" or line == "SUBSCRIBED" or line == "UNLOCKED"
			card.Ribbon.Label.Text = line == "EQUIPPED" and "ON" or "OWNED"
			local sel = ui.Selected and ui.Selected.Key == e.Key and ui.Selected.Kind == e.Kind
			card.Edge.Color = sel and C.Paper or (tier and tier.Color or color)
			card.Edge.Thickness = sel and 5 or 3
		else
			card.Shown = nil
		end
	end
	-- the preview panel
	local sel = ui.Selected
	if sel then
		local still = false
		for _, e in ipairs(entries) do -- still in the open category and its chip
			if e.Key == sel.Key and e.Kind == sel.Kind then
				still = true
			end
		end
		if not still and not (sel.Kind == "item" and owns(sel.Item)) then
			sel = nil
		end
	end
	if not sel then
		sel = entries[1]
	end
	if ui.PanelShown ~= (sel and (sel.Kind .. sel.Key) or "") then
		ui.PanelShown = sel and (sel.Kind .. sel.Key) or ""
		draw(ui.PanelWell, sel, true)
	end
	ui.Selected = sel
	ui.Panel.Visible = sel ~= nil
	if sel then
		local kindLabel, lines = describe(sel)
		local line, label, color, on = status(sel)
		local tier = sel.Item and ShopScreen.TierOf(sel.Item)
		if sel.Item and Kit.Compact() then -- (a phone: the short name, so the line stays big enough to read)
			kindLabel = COS.Kinds[sel.Item.Kind].Plural
		end
		ui.PanelName.Text = sel.Name
		ui.PanelKind.Text = kindLabel .. (tier and ("  /  " .. tier.Name) or "")
		ui.PanelKind.TextColor3 = tier and tier.Color or C.Gold
		ui.PanelDesc.Text = table.concat(lines, "\n")
		ui.PanelPrice.Text = line
		ui.PanelCoin.Visible = sel.Item ~= nil and sel.Item.Price ~= nil and not owns(sel.Item)
		ui.Action.Label.Text = label == "BUY" and sel.Item and sel.Item.Price and ("BUY " .. sel.Item.Price) or label
		ui.Action.BackgroundColor3 = color
		ui.Action.AutoButtonColor = on
	end
end
ShopScreen.Refresh = function()
	refresh()
end

function ShopScreen.Apply(t)
	if type(t) == "table" then
		ShopScreen.Data = t
		refresh()
	end
end

function ShopScreen.SetTest(on)
	ShopScreen.Test = on == true
	if ui.Box then
		refresh()
	end
end

function ShopScreen.Select(i)
	local card = ui.Cards[i]
	if card and card.Entry then
		ui.Selected = card.Entry
		UISound.Play("Move")
		refresh()
	end
end

function ShopScreen.Build(r, stage, remote)
	router, net = r, remote
	ui.LiveFx = ui.LiveFx or {}
	-- THE WINDOW
	local box = Kit.make("Frame", { Name = "Box", BackgroundColor3 = WIN, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.535), Size = UDim2.fromScale(0.9, 0.86) }, stage)
	ui.Box = box
	Kit.make("UIStroke", { Name = "Edge", Color = C.Gold, Thickness = 5 }, box)
	local trim = Kit.make("Frame", { Name = "Trim", BackgroundTransparency = 1, Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10) }, box)
	Kit.make("UIStroke", { Color = DEEP_GOLD, Thickness = 2 }, trim)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 176, 170)) }, box)
	studs(box, C.Paper, 5)
	local banner = Kit.make("Frame", { Name = "TitleBanner", BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, -0.01), Size = UDim2.fromScale(0.3, 0.09), ZIndex = 4 }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, banner)
	lips(banner)
	stroke(Kit.text(banner, { Name = "Title", Text = "SHOP", ZIndex = 5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.8, 0.62) }), 3)
	-- CATEGORIES down the left
	ui.Tabs, ui.TabIcons = {}, {} -- (the icons by reference: a phone's layout takes them off their tabs)
	for _, key in ipairs(ORDER) do
		local cat = CATS[key]
		local b = Kit.make("TextButton", { Name = "Tab_" .. key:upper(), Text = "", AutoButtonColor = true, BackgroundColor3 = SLATE, Size = UDim2.fromScale(0.15, 0.07), Visible = false }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		lips(b)
		local ic = Kit.icon(b, cat.Icon or "Star", C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.05, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ic)
		stroke(Kit.text(b, { Name = "Label", Text = SHORT[key] or cat.Label, Position = UDim2.fromScale(0.3, 0.24), Size = UDim2.fromScale(0.66, 0.5), TextXAlignment = Enum.TextXAlignment.Left }))
		b.Activated:Connect(function()
			if ShopScreen.Tab ~= key then
				ShopScreen.Tab = key
				ShopScreen.Chip = "All"
				ui.Selected = nil
			end
			UISound.Play("Move")
			refresh()
		end)
		ui.Tabs[key], ui.TabIcons[key] = b, ic
	end
	-- THE TOP BAR: your coins, search, the owned filter
	local bar = Kit.make("Frame", { Name = "TopBar", BackgroundColor3 = WIN_DARK, Position = UDim2.fromScale(0.19, 0.09), Size = UDim2.fromScale(0.79, 0.075) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 3 }, bar)
	local purse = Kit.make("Frame", { Name = "Purse", BackgroundTransparency = 1, Position = UDim2.fromScale(0.01, 0.1), Size = UDim2.fromScale(0.25, 0.8) }, bar)
	local coin = Kit.icon(purse, "Coin", C.Gold, { Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(0.2, 0.8) })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, coin)
	ui.Coins = stroke(Kit.text(purse, { Name = "Coins", Text = "...", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.2, 0.08), Size = UDim2.fromScale(0.45, 0.6) }))
	Kit.text(purse, { Name = "CoinName", Text = "CLASH COINS", TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.2, 0.66), Size = UDim2.fromScale(0.6, 0.3) })
	ui.Search = Kit.make("TextBox", { Name = "Search", Text = "", PlaceholderText = "SEARCH...", ClearTextOnFocus = false, Font = Enum.Font.Arcade, TextScaled = true, TextColor3 = C.Paper, PlaceholderColor3 = MUTED, BackgroundColor3 = CARD, Position = UDim2.fromScale(0.3, 0.16), Size = UDim2.fromScale(0.4, 0.68), TextXAlignment = Enum.TextXAlignment.Left }, bar)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.Search)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0.03, 0), PaddingTop = UDim.new(0.15, 0), PaddingBottom = UDim.new(0.15, 0) }, ui.Search)
	ui.Search:GetPropertyChangedSignal("Text"):Connect(function()
		ShopScreen.Query = string.sub(ui.Search.Text, 1, 30)
		ui.Selected = nil
		refresh()
	end)
	ui.OwnedBtn = button(bar, "Btn_OWNED", "SHOW: ALL", { Position = UDim2.fromScale(0.73, 0.12), Size = UDim2.fromScale(0.26, 0.76) }, SLATE)
	ui.OwnedBtn.Activated:Connect(function()
		ShopScreen.Owned = ({ All = "Owned", Owned = "New", New = "All" })[ShopScreen.Owned]
		UISound.Play("Move")
		refresh()
	end)
	-- CHIPS: the kinds in the open category
	ui.Chips = {}
	for _, key in ipairs({ "All", "Skin", "Trail", "Spark", "UltFx", "Victory", "Ko", "Emote", "Border", "Banner", "Title", "Coins", "Exclusive", "Bundles", "Passes" }) do
		local label = key == "All" and "ALL" or GROUPS[key] or COS.Kinds[key].Plural
		local b = button(box, "Chip_" .. key:upper(), label, { Size = UDim2.fromScale(0.083, 0.05), Visible = false }, SLATE)
		b.Activated:Connect(function()
			ShopScreen.Chip = key
			UISound.Play("Move")
			refresh()
		end)
		ui.Chips[key] = b
	end
	-- TEST MODE tag (admins only: see AdminPanel)
	ui.TestTag = stroke(Kit.text(box, { Name = "TestTag", Text = "TEST MODE: ROBUX BUYS ARE FREE (ADMIN)", TextColor3 = Color3.fromRGB(255, 110, 110), Position = UDim2.fromScale(0.02, 0.035), Size = UDim2.fromScale(0.31, 0.028), TextXAlignment = Enum.TextXAlignment.Left, Visible = false }))
	-- LOADOUTS (LOCKER): slots, WEAR, SAVE, and a kind cycle for the owned list
	ui.Loads = {}
	for i = 1, COS.Loadouts.Base + COS.Loadouts.Extra do
		local b = button(box, "Load" .. i, "SLOT " .. i, { Position = UDim2.fromScale(0.19 + (i - 1) * 0.068, 0.185), Size = UDim2.fromScale(0.064, 0.05), Visible = false }, SLATE)
		b.Activated:Connect(function()
			ShopScreen.Slot = i
			UISound.Play("Move")
			refresh()
		end)
		ui.Loads[i] = b
	end
	ui.LoadWear = button(box, "Btn_WEAR", "WEAR", { Position = UDim2.fromScale(0.535, 0.185), Size = UDim2.fromScale(0.06, 0.05), Visible = false }, C.Blue)
	ui.LoadSave = button(box, "Btn_SAVE", "SAVE", { Position = UDim2.fromScale(0.6, 0.185), Size = UDim2.fromScale(0.055, 0.05), Visible = false }, GREEN)
	ui.LoadWear.Activated:Connect(function()
		local d = ShopScreen.Data
		if d and d.Loadouts and d.Loadouts[ShopScreen.Slot] then
			net:FireServer("UseLoadout", ShopScreen.Slot)
			UISound.Play("Confirm")
		else
			UISound.Play("Locked")
			router.Toast("NOTHING SAVED IN THIS SLOT: PRESS SAVE FIRST")
		end
	end)
	ui.LoadSave.Activated:Connect(function()
		net:FireServer("SaveLoadout", ShopScreen.Slot)
		UISound.Play("Confirm")
		router.Toast("LOADOUT " .. ShopScreen.Slot .. " SAVED: EVERYTHING YOU HAVE ON")
	end)
	ui.LoadKinds = Kit.make("TextButton", { Name = "Btn_KIND", Text = "", BackgroundColor3 = SLATE, Position = UDim2.fromScale(0.665, 0.185), Size = UDim2.fromScale(0.16, 0.05), Visible = false }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, ui.LoadKinds)
	ui.LoadKinds.Font = Enum.Font.Arcade
	ui.LoadKinds.TextScaled = true
	ui.LoadKinds.TextColor3 = C.Paper
	ui.LoadKinds.Activated:Connect(function()
		local list = { "All", "Skin", "Trail", "Spark", "UltFx", "Victory", "Ko", "Emote", "Border", "Banner", "Title" }
		if ShopScreen.Tab ~= "Locker" then
			list = ui.ChipList or { "All" }
		end
		local i = table.find(list, ShopScreen.Chip) or 1
		ShopScreen.Chip = list[i % #list + 1]
		if ShopScreen.Chip == "Skin" and #COS.SkinsOut == 0 then -- (no skins released yet)
			ShopScreen.Chip = list[(i + 1) % #list + 1]
		end
		UISound.Play("Move")
		refresh()
	end)
	-- PAGES
	local function turn(dir)
		local pk = ShopScreen.Tab .. ":" .. ShopScreen.Chip
		ShopScreen.Pages[pk] = (ShopScreen.Pages[pk] or 1) + dir
		UISound.Play("Move")
		refresh()
		local page = ui.Cards[1].Frame:FindFirstAncestorWhichIsA("ScrollingFrame")
		if page then -- (a phone: the new page starts at its top)
			page.CanvasPosition = Vector2.zero
		end
	end
	ui.Prev = button(box, "Btn_PREV", "<", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.85, 0.21), Size = UDim2.fromScale(0.035, 0.05), Visible = false }, SLATE)
	ui.Next = button(box, "Btn_NEXT", ">", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.96, 0.21), Size = UDim2.fromScale(0.035, 0.05), Visible = false }, SLATE)
	ui.PageText = stroke(Kit.text(box, { Name = "Page", Text = "", Visible = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.905, 0.21), Size = UDim2.fromScale(0.07, 0.03) }))
	ui.Prev.Activated:Connect(function()
		turn(-1)
	end)
	ui.Next.Activated:Connect(function()
		turn(1)
	end)
	-- THE GRID: 3 x 2 cards
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "NOTHING HERE YET", Visible = false, TextColor3 = MUTED, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.42, 0.55), Size = UDim2.fromScale(0.4, 0.04) })
	ui.Cards = {}
	local cw, ch, gx, gy, x0, y0 = 0.148, 0.325, 0.012, 0.02, 0.19, 0.255
	for i = 1, 6 do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local f = Kit.make("TextButton", { Name = "Card" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = CARD, Position = UDim2.fromScale(x0 + col * (cw + gx), y0 + row * (ch + gy)), Size = UDim2.fromScale(cw, ch) }, box)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Dim, Thickness = 3 }, f)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 160, 150)) }, f)
		studs(f, C.Paper, 3)
		local well = Kit.make("Frame", { Name = "Well", BackgroundColor3 = WIN_DARK, ClipsDescendants = true, Position = UDim2.fromScale(0.06, 0.05), Size = UDim2.fromScale(0.88, 0.52), ZIndex = 2 }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, well)
		local name = stroke(Kit.text(f, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.05, 0.6), Size = UDim2.fromScale(0.9, 0.12) }))
		local kind = Kit.text(f, { Name = "Kind", Text = "", TextColor3 = MUTED, Position = UDim2.fromScale(0.05, 0.73), Size = UDim2.fromScale(0.9, 0.06) })
		local priceBox = Kit.make("Frame", { Name = "PriceBox", BackgroundColor3 = WIN_DARK, Position = UDim2.fromScale(0.06, 0.82), Size = UDim2.fromScale(0.88, 0.13) }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, priceBox)
		local pc = Kit.icon(priceBox, "Coin", C.Gold, { Name = "Coin", Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.2, 0.76), Visible = false })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, pc)
		local pr = stroke(Kit.text(priceBox, { Name = "Price", Text = "", Position = UDim2.fromScale(0.08, 0.16), Size = UDim2.fromScale(0.84, 0.68) }))
		local ribbon = Kit.make("Frame", { Name = "Ribbon", BackgroundColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.03), Size = UDim2.fromScale(0.42, 0.09), ZIndex = 6 }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, ribbon)
		stroke(Kit.text(ribbon, { Name = "Label", Text = "OWNED", ZIndex = 7, Position = UDim2.fromScale(0.08, 0.15), Size = UDim2.fromScale(0.84, 0.7) }))
		local scale = Kit.make("UIScale", { Scale = 1 }, f)
		f.MouseEnter:Connect(function()
			UISound.Play("Hover")
			Kit.anim(0.1, function(t)
				scale.Scale = 1 + 0.03 * t
			end)
		end)
		f.MouseLeave:Connect(function()
			local from = scale.Scale
			Kit.anim(0.1, function(t)
				scale.Scale = from + (1 - from) * t
			end)
		end)
		local card = { Frame = f, Home = f.Position, Edge = edge, Well = well, Name = name, Kind = kind, Price = pr, PriceCoin = pc, Ribbon = ribbon }
		f.Activated:Connect(function()
			ShopScreen.Select(i)
		end)
		ui.Cards[i] = card
	end
	-- THE PREVIEW PANEL
	local panel = Kit.make("Frame", { Name = "Panel", BackgroundColor3 = WIN_DARK, Position = UDim2.fromScale(0.665, 0.255), Size = UDim2.fromScale(0.315, 0.67) }, box)
	ui.Panel = panel
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 3 }, panel)
	studs(panel, C.Gold, 4)
	ui.PanelWell = Kit.make("Frame", { Name = "Well", BackgroundColor3 = Color3.fromRGB(20, 13, 28), ClipsDescendants = true, Position = UDim2.fromScale(0.05, 0.04), Size = UDim2.fromScale(0.9, 0.44), ZIndex = 2 }, panel)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, ui.PanelWell)
	ui.PanelName = stroke(Kit.text(panel, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.05, 0.5), Size = UDim2.fromScale(0.9, 0.07) }))
	ui.PanelKind = Kit.text(panel, { Name = "Kind", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.05, 0.575), Size = UDim2.fromScale(0.9, 0.04) })
	ui.PanelDesc = Kit.text(panel, { Name = "Desc", Text = "", TextColor3 = C.Paper, TextWrapped = true, TextScaled = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.06, 0.625), Size = UDim2.fromScale(0.88, 0.15) })
	local pp = Kit.make("Frame", { Name = "PriceLine", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.795), Size = UDim2.fromScale(0.9, 0.05) }, panel)
	ui.PanelCoin = Kit.icon(pp, "Coin", C.Gold, { Name = "Coin", Position = UDim2.fromScale(0.28, 0), Size = UDim2.fromScale(0.1, 1), Visible = false })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ui.PanelCoin)
	ui.PanelPrice = stroke(Kit.text(pp, { Name = "Price", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0), Size = UDim2.fromScale(0.8, 1) }))
	ui.Action = button(panel, "Btn_ACTION", "", { Position = UDim2.fromScale(0.08, 0.86), Size = UDim2.fromScale(0.84, 0.11) }, GREEN)
	ui.Action.Activated:Connect(function()
		act(ui.Selected)
	end)
	Kit.text(box, { Name = "Foot", Text = "COSMETICS ONLY: NOTHING HERE CHANGES A FIGHT  /  NO RANDOM REWARDS  /  BKSP TO CLOSE", TextColor3 = MUTED, Position = UDim2.fromScale(0.19, 0.95), Size = UDim2.fromScale(0.79, 0.026) })
	-- CLOSE: the red X on the top-right corner (Backspace / B too; Esc is Roblox's own menu)
	local back = button(box, "Btn_BACK", "X", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.985, -0.005), Size = UDim2.fromScale(0.058, 0.1), ZIndex = 6 }, C.Red)
	for _, d in ipairs(back:GetDescendants()) do -- Studio sorts ZIndex across the screen: all above the red face
		if d:IsA("GuiObject") then
			d.ZIndex = 7
		end
	end
	back.Label.ZIndex = 8
	back.Label.Text = ""
	for _, rot in ipairs({ 45, -45 }) do -- the X: two thick pixel bars crossed
		local x = Kit.make("Frame", { Name = "Cross", BackgroundColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromScale(0.62, 0.16), Rotation = rot, ZIndex = 8 }, back)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, x)
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, back)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	-- THE CONFIRMATION WINDOW (coins): over everything in the shop
	local modal = Kit.make("TextButton", { Name = "Modal", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20 }, box)
	ui.Modal = modal
	local mb = Kit.make("Frame", { Name = "Window", BackgroundColor3 = WIN, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.42), ZIndex = 21 }, modal)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 5 }, mb)
	studs(mb, C.Paper, 5)
	ui.ModalText = stroke(Kit.text(mb, { Name = "Question", Text = "", TextWrapped = true, ZIndex = 22, Position = UDim2.fromScale(0.06, 0.1), Size = UDim2.fromScale(0.88, 0.2) }))
	local mp = Kit.make("Frame", { Name = "PriceLine", BackgroundTransparency = 1, Position = UDim2.fromScale(0.1, 0.36), Size = UDim2.fromScale(0.8, 0.14), ZIndex = 22 }, mb)
	local mc = Kit.icon(mp, "Coin", C.Gold, { Position = UDim2.fromScale(0.02, 0), Size = UDim2.fromScale(0.15, 1), ZIndex = 22 })
	for _, px in ipairs(mc:GetChildren()) do
		if px:IsA("GuiObject") then
			px.ZIndex = 22
		end
	end
	ui.ModalPrice = stroke(Kit.text(mp, { Name = "Price", Text = "", TextColor3 = C.Gold, ZIndex = 22, Position = UDim2.fromScale(0.15, 0), Size = UDim2.fromScale(0.85, 1) }))
	ui.ModalAfter = Kit.text(mb, { Name = "After", Text = "", TextColor3 = MUTED, ZIndex = 22, Position = UDim2.fromScale(0.06, 0.53), Size = UDim2.fromScale(0.88, 0.08) })
	local yes = button(mb, "Btn_YES", "BUY", { Position = UDim2.fromScale(0.08, 0.7), Size = UDim2.fromScale(0.38, 0.2), ZIndex = 22 }, GREEN)
	local no = button(mb, "Btn_NO", "CANCEL", { Position = UDim2.fromScale(0.54, 0.7), Size = UDim2.fromScale(0.38, 0.2), ZIndex = 22 }, SLATE)
	for _, b in ipairs({ yes, no }) do
		for _, d in ipairs(b:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
	end
	yes.Activated:Connect(function()
		local it = ui.Pending
		closeModal()
		if it then
			net:FireServer("Buy", it.Id)
			UISound.Play("Buy")
		end
	end)
	no.Activated:Connect(function()
		closeModal()
		UISound.Play("Back")
	end)
	refresh()
	return {
		OnShow = function()
			closeModal()
			refresh()
			for i, card in ipairs(ui.Cards) do -- the cards rise in one after another
				local home = card.Home
				Kit.anim(0.18 + i * 0.03, function(t)
					card.Frame.Position = home + UDim2.fromScale(0, 0.04 * (1 - t))
				end, function()
					card.Frame.Position = home
				end)
			end
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				if ui.Search:IsFocused() then
					return
				end
				if ui.Modal.Visible then
					closeModal()
					UISound.Play("Back")
				else
					router.Go("Main")
				end
			elseif (k == Enum.KeyCode.Return or k == Enum.KeyCode.ButtonA) and ui.Modal.Visible and ui.Pending then
				local it = ui.Pending
				closeModal()
				net:FireServer("Buy", it.Id)
				UISound.Play("Buy")
			end
		end,
	}
end

return ShopScreen
