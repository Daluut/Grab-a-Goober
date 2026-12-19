--[[
	SHOP SCREEN  (StarterPlayerScripts.Duels.ShopScreen)   - ShopController
	Coins (earned in matches, saved on the server) buy BANNERS (your colour on the versus and results screens)
	and TITLES (a line under your name there). Each card: BUY <price> (press again to CONFIRM) / EQUIP /
	EQUIPPED (press again to take it off). Items that are not for coins show where they come from, once owned.
	ROBUX (DuelConfig.Products): a COINS tab and a PASSES tab appear only when at least one product in them has
	an id; a product with Id 0 is never shown. Robux prices are read live from Roblox for this player (never
	written in the game) and buying uses Roblox's own prompt; the server grants (Duels.Purchases).
	The server decides everything (Net "Buy" / "Equip"); the screen redraws from Net "Profile".
	ShopScreen.Build(router, stage, net) -> screen object    ShopScreen.Apply(profile)    ShopScreen.Data
	ShopScreen.Tabs() -> the tab keys shown now
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local ShopScreen = { Data = nil, Tab = "Banner" }
local C = Kit.C
local SHOP = DuelConfig.Shop
local ui = {}
local router, net

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	return b
end

local PRODUCTS = DuelConfig.Products
local prices = {} -- [id] = robux, read live from Roblox (nil while asking or when it failed)
local asked = {}

-- the live price of a product or pass, for this player (asks once; the screen redraws when it arrives)
local function price(id, kind)
	if prices[id] == nil and not asked[id] then
		asked[id] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, kind == "pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[id] = info.PriceInRobux
			else
				asked[id] = nil -- ask again next time the screen opens
			end
			if ui.Coins then
				ShopScreen.Refresh()
			end
		end)
	end
	return prices[id]
end

local function coinPacks()
	local out = {}
	for _, c in ipairs(PRODUCTS.Coins) do
		if (tonumber(c.Id) or 0) > 0 then
			table.insert(out, { Product = "coins", Pack = c })
		end
	end
	return out
end

local function passes()
	local d = ShopScreen.Data
	local out = {}
	for _, p in ipairs(PRODUCTS.Passes) do
		local owned = d and d.Passes and d.Passes[p.Key]
		if (tonumber(p.Id) or 0) > 0 and (owned or DuelConfig.PassOnSale(p)) then
			table.insert(out, { Product = "pass", Pass = p })
		end
	end
	return out
end

-- the tabs: cosmetics always; COINS and PASSES only when something in them is set up
function ShopScreen.Tabs()
	local t = { "Banner", "Title", "Spark" }
	if #coinPacks() > 0 then
		table.insert(t, "Coins")
	end
	if #passes() > 0 then
		table.insert(t, "Passes")
	end
	return t
end

local TAB_LABEL = { Banner = "BANNERS", Title = "TITLES", Spark = "HIT SPARKS", Coins = "COINS", Passes = "PASSES" }
local TAB_ICON = { Banner = "Star", Title = "Medal", Spark = "Fight", Coins = "Coin", Passes = "Shop" }

-- the tier label of an item (DuelConfig.Shop.Tiers: by price; no price = Special)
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

-- the preview nameplate: what your name looks like with this banner or title on the versus screen
local function drawPlate(card, it, d)
	local equippedBanner = d and DuelConfig.ShopById[d.Equipped.Banner or ""]
	local equippedTitle = d and DuelConfig.ShopById[d.Equipped.Title or ""]
	local banner = it.Kind == "Banner" and it or equippedBanner
	local title = it.Kind == "Title" and it or equippedTitle
	card.Swatch.BackgroundColor3 = banner and banner.Color or C.Plum
	card.PlateName.Text = myName()
	card.TitleText.Text = title and title.Name or "FIGHTER"
	card.TitleText.TextColor3 = it.Kind == "Title" and C.Gold or C.Paper
	card.TitleText.TextTransparency = (it.Kind == "Title" or title) and 0 or 0.4
	if it.Kind == "Spark" then -- the plate shows the spark colour as a burst of pixels
		card.Swatch.BackgroundColor3 = it.Color
		card.TitleText.Text = "YOUR HITS SPARK " .. it.Name:gsub(" SPARKS", "")
		card.TitleText.TextColor3 = it.Color
	end
end

local function setButton(card, label, color, ink)
	card.Btn.Label.Text = label
	card.Btn.BackgroundColor3 = color
	card.Btn.Label.TextColor3 = ink and C.Ink or C.Paper
end

local function refresh()
	local d = ShopScreen.Data
	ui.Coins.Text = d and tostring(d.Coins) or "..."
	ui.Record.Text = d and ("WINS " .. d.Wins .. "   LOSSES " .. d.Losses) or ""
	local tabs = ShopScreen.Tabs()
	local shown = {}
	for i, key in ipairs(tabs) do
		shown[key] = true
		local b = ui.Tabs[key]
		local on = key == ShopScreen.Tab
		b.Visible = true
		b.Position = UDim2.fromScale(0.035 + (i - 1) * 0.165, 0.155)
		b.BackgroundColor3 = on and C.Red or C.Ink
		b.Label.TextColor3 = on and C.Paper or C.Dim
		Kit.tint(b.Icon, on and C.Gold or C.Dim)
		b.Under.Visible = on
	end
	for key, b in pairs(ui.Tabs) do
		if not shown[key] then
			b.Visible = false
		end
	end
	if not shown[ShopScreen.Tab] then
		ShopScreen.Tab = "Banner"
	end
	local entries = {}
	if ShopScreen.Tab == "Coins" then
		entries = coinPacks()
	elseif ShopScreen.Tab == "Passes" then
		entries = passes()
	else
		for _, it in ipairs(SHOP.Items) do
			-- coin items always; items that come from elsewhere only once you have them
			if it.Kind == ShopScreen.Tab and (it.Price or (d and d.Owned[it.Id])) then
				table.insert(entries, { Item = it })
			end
		end
	end
	ui.Empty.Visible = #entries == 0
	-- PAGES: more items than cards: < and > turn the page (kept per tab)
	local per = #ui.Cards
	local pages = math.max(1, math.ceil(#entries / per))
	ShopScreen.Pages = ShopScreen.Pages or {}
	local page = math.clamp(ShopScreen.Pages[ShopScreen.Tab] or 1, 1, pages)
	ShopScreen.Pages[ShopScreen.Tab] = page
	if ui.PageText then
		ui.PageText.Text = page .. " / " .. pages
		ui.PageText.Visible = pages > 1
		ui.Prev.Visible = pages > 1
		ui.Next.Visible = pages > 1
	end
	for i, card in ipairs(ui.Cards) do
		local e = entries[(page - 1) * per + i]
		card.Frame.Visible = e ~= nil
		card.Entry = e
		if card.Item ~= (e and (e.Item or e.Pack or e.Pass)) then
			card.Confirm = nil
		end
		card.Item = e and (e.Item or e.Pack or e.Pass)
		card.Ribbon.Visible = false
		card.Edge.Color = C.Ink
		if e and e.Item then
			local it = e.Item
			local tier = ShopScreen.TierOf(it)
			card.Name.Text = it.Name
			card.Swatch.Visible = true
			card.TitleText.Visible = true
			card.Big.Visible = false
			drawPlate(card, it, d)
			card.Tier.Text = tier.Name
			card.Tier.TextColor3 = tier.Color
			card.TierBar.BackgroundColor3 = tier.Color
			card.Source.Text = it.Price and "" or ("FROM: " .. string.upper(it.Source or ""))
			local owned = d and d.Owned[it.Id]
			local equipped = d and d.Equipped[it.Kind] == it.Id
			card.Ribbon.Visible = equipped == true
			card.Edge.Color = equipped and C.Gold or (owned and C.Plum or C.Ink)
			if equipped then
				setButton(card, "EQUIPPED", C.Gold, true)
			elseif owned then
				setButton(card, "EQUIP", C.Blue)
			elseif card.Confirm and os.clock() < card.Confirm then
				setButton(card, "CONFIRM " .. it.Price .. "?", C.Gold, true)
			else
				setButton(card, "BUY " .. it.Price, (d and d.Coins >= it.Price) and C.Red or C.Coal)
			end
			card.BtnCoin.Visible = not owned and it.Price ~= nil
			card.Btn.Label.Position = UDim2.fromScale(card.BtnCoin.Visible and 0.2 or 0.08, 0.24)
			card.Btn.Label.Size = UDim2.fromScale(card.BtnCoin.Visible and 0.76 or 0.84, 0.52)
		elseif e then
			local pack, pass = e.Pack, e.Pass
			local owned = pass and d and d.Passes and d.Passes[pass.Key]
			card.Swatch.Visible = false
			card.Big.Visible = true
			card.Big.Text = pack and ("+" .. pack.Coins) or pass.Name
			card.TitleText.Visible = false
			card.Name.Text = pass and table.concat(pass.Lines or {}, " ") or "ADDED TO YOUR COINS"
			card.Tier.Text = pack and "COINS" or "PASS"
			card.Tier.TextColor3 = C.Gold
			card.TierBar.BackgroundColor3 = C.Gold
			card.Source.Text = ""
			card.BtnCoin.Visible = false
			card.Btn.Label.Position = UDim2.fromScale(0.08, 0.24)
			card.Btn.Label.Size = UDim2.fromScale(0.84, 0.52)
			local r = price(pack and pack.Id or pass.Id, pass and "pass" or "product")
			if owned then
				card.Ribbon.Visible = true
				card.Edge.Color = C.Gold
				setButton(card, "OWNED", C.Gold, true)
			else
				setButton(card, r and ("R$ " .. r) or "...", C.Red)
			end
		end
	end
end
ShopScreen.Refresh = function()
	refresh()
end

function ShopScreen.Apply(t)
	if type(t) == "table" then
		ShopScreen.Data = t
		if ui.Coins then
			refresh()
		end
	end
end

-- a small hover lift for any button or card
local function lift(target, scaleObj)
	target.MouseEnter:Connect(function()
		UISound.Play("Hover")
		Kit.anim(0.1, function(t)
			scaleObj.Scale = 1 + 0.035 * t
		end)
	end)
	target.MouseLeave:Connect(function()
		local from = scaleObj.Scale
		Kit.anim(0.1, function(t)
			scaleObj.Scale = from + (1 - from) * t
		end)
	end)
end

local COLS, ROWS = 4, 2
function ShopScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86) })
	-- header: a red rule, the shop icon and title, your coins and record
	Kit.make("Frame", { Name = "TopRule", BackgroundColor3 = C.Red, Size = UDim2.new(1, 0, 0.012, 0) }, box)
	Kit.icon(box, "Shop", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.035, 0.035), Size = UDim2.fromScale(0.045, 0.08) })
	Kit.text(box, { Name = "Title", Text = "SHOP", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.09, 0.04), Size = UDim2.fromScale(0.25, 0.07) })
	Kit.text(box, { Name = "Tag", Text = "COSMETICS ONLY: NOTHING HERE CHANGES A FIGHT", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.09, 0.112), Size = UDim2.fromScale(0.4, 0.025) })
	local purse = Kit.make("Frame", { Name = "Purse", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.965, 0.04), Size = UDim2.fromScale(0.2, 0.075) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, purse)
	Kit.icon(purse, "Coin", C.Gold, { Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.2, 0.72) })
	ui.Coins = Kit.text(purse, { Name = "Coins", Text = "...", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.64, 0.6) })
	ui.Record = Kit.text(box, { Name = "Record", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.965, 0.122), Size = UDim2.fromScale(0.25, 0.025) })
	-- tabs (COINS / PASSES only show when something in them is set up)
	ui.Tabs = {}
	for i, kind in ipairs({ "Banner", "Title", "Spark", "Coins", "Passes" }) do
		local b = Kit.make("TextButton", { Name = "Tab_" .. kind:upper(), Text = "", AutoButtonColor = true, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.035 + (i - 1) * 0.165, 0.155), Size = UDim2.fromScale(0.15, 0.065) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, b)
		b:SetAttribute("Icon", true)
		local ic = Kit.icon(b, TAB_ICON[kind], C.Dim, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.2, 0.64) })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ic)
		Kit.text(b, { Name = "Label", Text = TAB_LABEL[kind], Position = UDim2.fromScale(0.3, 0.26), Size = UDim2.fromScale(0.64, 0.48), TextXAlignment = Enum.TextXAlignment.Left })
		Kit.make("Frame", { Name = "Under", BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.08), Visible = false }, b)
		b.Activated:Connect(function()
			ShopScreen.Tab = kind
			UISound.Play("Move")
			refresh()
		end)
		ui.Tabs[kind] = b
	end
	Kit.make("Frame", { Name = "TabRule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.035, 0.226), Size = UDim2.fromScale(0.93, 0.004) }, box)
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "NOTHING HERE YET", Visible = false, TextColor3 = C.Dim, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.4, 0.04) })
	-- cards: 4 x 2, each a nameplate preview, a tier, a name and one button
	ui.Cards = {}
	local cw, ch, gx, gy, x0, y0 = 0.215, 0.29, 0.02, 0.025, 0.035, 0.25
	for i = 1, COLS * ROWS do
		local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
		local f = Kit.make("Frame", { Name = "Card" .. i, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(x0 + col * (cw + gx), y0 + row * (ch + gy)), Size = UDim2.fromScale(cw, ch) }, box)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, f)
		local scale = Kit.make("UIScale", { Scale = 1 }, f)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 175)) }, f)
		-- tier strip along the top
		local tierBar = Kit.make("Frame", { Name = "TierBar", BackgroundColor3 = C.Dim, Size = UDim2.fromScale(1, 0.025) }, f)
		local tier = Kit.text(f, { Name = "Tier", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.05), Size = UDim2.fromScale(0.5, 0.06) })
		-- the preview: a nameplate in the banner's colour with your name and a title line
		local sw = Kit.make("Frame", { Name = "Swatch", BackgroundColor3 = C.Plum, ClipsDescendants = true, Position = UDim2.fromScale(0.07, 0.14), Size = UDim2.fromScale(0.86, 0.36) }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, sw)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 105, 130)) }, sw)
		for k = 0, 3 do
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.86, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55 + k * 0.13, 0.5), Size = UDim2.fromScale(0.05, 1.8), Rotation = 20 }, sw)
		end
		Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.3, Size = UDim2.fromScale(0.03, 1) }, sw)
		local plateName = Kit.text(sw, { Name = "PlateName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.16), Size = UDim2.fromScale(0.86, 0.34), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local tt = Kit.text(sw, { Name = "TitleText", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.58), Size = UDim2.fromScale(0.86, 0.24), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		-- the coin and pass cards: one big line instead of the plate
		local big = Kit.text(f, { Name = "Big", Text = "", Visible = false, TextColor3 = C.Gold, TextWrapped = true, Position = UDim2.fromScale(0.07, 0.16), Size = UDim2.fromScale(0.86, 0.3), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local name = Kit.text(f, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.07, 0.54), Size = UDim2.fromScale(0.86, 0.1) })
		local src = Kit.text(f, { Name = "Source", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.07, 0.655), Size = UDim2.fromScale(0.86, 0.05) })
		-- the EQUIPPED ribbon across the top-right corner
		local ribbon = Kit.make("Frame", { Name = "Ribbon", BackgroundColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.045), Size = UDim2.fromScale(0.34, 0.075) }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, ribbon)
		Kit.text(ribbon, { Name = "Label", Text = "ON", TextColor3 = C.Ink, Position = UDim2.fromScale(0.1, 0.15), Size = UDim2.fromScale(0.8, 0.7) })
		local card = { Home = f.Position, Frame = f, Edge = edge, Swatch = sw, PlateName = plateName, TitleText = tt, Big = big, Name = name, Source = src, Tier = tier, TierBar = tierBar, Ribbon = ribbon }
		card.Btn = button(f, "Btn_ITEM", "", { Position = UDim2.fromScale(0.07, 0.74), Size = UDim2.fromScale(0.86, 0.19) })
		card.Btn.Label.Position = UDim2.fromScale(0.08, 0.24)
		card.Btn.Label.Size = UDim2.fromScale(0.84, 0.52)
		card.BtnCoin = Kit.icon(card.Btn, "Coin", C.Gold, { Name = "Coin", Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.14, 0.6), Visible = false })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, card.BtnCoin)
		lift(card.Btn, scale)
		card.Btn.Activated:Connect(function()
			local e, d = card.Entry, ShopScreen.Data
			if not (e and d) then
				return
			end
			if e.Pack then
				UISound.Play("Select")
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, e.Pack.Id) -- Roblox's own confirm
				return
			elseif e.Pass then
				if not (d.Passes and d.Passes[e.Pass.Key]) then
					UISound.Play("Select")
					MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, e.Pass.Id)
				end
				return
			end
			local it = e.Item
			if d.Equipped[it.Kind] == it.Id then
				net:FireServer("Equip", it.Kind) -- take it off
				UISound.Play("Back")
			elseif d.Owned[it.Id] then
				net:FireServer("Equip", it.Id)
				UISound.Play("Select")
			elseif not it.Price then
				UISound.Play("Locked")
			elseif d.Coins < it.Price then
				UISound.Play("Locked")
				router.Toast("NOT ENOUGH COINS: WIN MATCHES TO EARN MORE")
			elseif card.Confirm and os.clock() < card.Confirm then
				card.Confirm = nil
				net:FireServer("Buy", it.Id)
				UISound.Play("Confirm")
			else
				card.Confirm = os.clock() + 3 -- a coin purchase needs a second press
				UISound.Play("Select")
				refresh()
				task.delay(3.05, refresh)
			end
		end)
		ui.Cards[i] = card
	end
	local function turn(d)
		ShopScreen.Pages = ShopScreen.Pages or {}
		ShopScreen.Pages[ShopScreen.Tab] = (ShopScreen.Pages[ShopScreen.Tab] or 1) + d
		UISound.Play("Move")
		refresh()
	end
	ui.Prev = button(box, "Btn_PREV", "<", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.74, 0.93), Size = UDim2.fromScale(0.06, 0.065), Visible = false })
	ui.Next = button(box, "Btn_NEXT", ">", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.92, 0.93), Size = UDim2.fromScale(0.06, 0.065), Visible = false })
	ui.PageText = Kit.text(box, { Name = "Page", Text = "", Visible = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.83, 0.93), Size = UDim2.fromScale(0.1, 0.03) })
	ui.Prev.Activated:Connect(function()
		turn(-1)
	end)
	ui.Next.Activated:Connect(function()
		turn(1)
	end)
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.93), Size = UDim2.fromScale(0.18, 0.065) })
	Kit.icon(back, "Back", C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.14, 0.6) })
	back.Label.Position = UDim2.fromScale(0.22, 0.22)
	back.Label.Size = UDim2.fromScale(0.7, 0.56)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	return {
		OnShow = function()
			refresh()
			-- the cards rise in one after another
			for i, card in ipairs(ui.Cards) do
				local home = card.Home
				Kit.anim(0.18 + i * 0.03, function(t)
					card.Frame.Position = home + UDim2.fromScale(0, 0.04 * (1 - t))
				end, function()
					card.Frame.Position = home
				end)
			end
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				router.Go("Main")
			end
		end,
	}
end

return ShopScreen
