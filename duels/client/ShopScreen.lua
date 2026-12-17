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
	local t = { "Banner", "Title" }
	if #coinPacks() > 0 then
		table.insert(t, "Coins")
	end
	if #passes() > 0 then
		table.insert(t, "Passes")
	end
	return t
end

local TAB_LABEL = { Banner = "BANNERS", Title = "TITLES", Coins = "COINS", Passes = "PASSES" }

local function refresh()
	local d = ShopScreen.Data
	ui.Coins.Text = d and tostring(d.Coins) or "..."
	ui.Record.Text = d and ("WINS " .. d.Wins .. "   LOSSES " .. d.Losses) or ""
	local tabs = ShopScreen.Tabs()
	local shown = {}
	for i, key in ipairs(tabs) do
		shown[key] = true
		local b = ui.Tabs[key]
		b.Visible = true
		b.Position = UDim2.fromScale(0.04 + (i - 1) * 0.17, 0.16)
		b.BackgroundColor3 = key == ShopScreen.Tab and C.Red or C.Coal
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
	for i, card in ipairs(ui.Cards) do
		local e = entries[i]
		card.Frame.Visible = e ~= nil
		card.Entry = e
		if card.Item ~= (e and (e.Item or e.Pack or e.Pass)) then
			card.Confirm = nil
		end
		card.Item = e and (e.Item or e.Pack or e.Pass)
		if e and e.Item then
			local it = e.Item
			card.Name.Text = it.Name
			card.Swatch.Visible = it.Kind == "Banner"
			card.Swatch.BackgroundColor3 = it.Color or C.Coal
			card.TitleText.Visible = it.Kind == "Title"
			card.TitleText.Text = it.Name
			card.Source.Text = it.Price and "" or ("FROM: " .. string.upper(it.Source or ""))
			local owned = d and d.Owned[it.Id]
			local equipped = d and d.Equipped[it.Kind] == it.Id
			local label, color
			if equipped then
				label, color = "EQUIPPED", C.Gold
			elseif owned then
				label, color = "EQUIP", C.Navy
			elseif card.Confirm and os.clock() < card.Confirm then
				label, color = "CONFIRM " .. it.Price .. "?", C.Gold
			else
				label = "BUY " .. it.Price
				color = (d and d.Coins >= it.Price) and C.Red or C.Coal
			end
			card.Btn.Label.Text = label
			card.Btn.BackgroundColor3 = color
			card.Btn.Label.TextColor3 = (equipped or (card.Confirm and not owned)) and C.Ink or C.Paper
		elseif e then
			local pack, pass = e.Pack, e.Pass
			local owned = pass and d and d.Passes and d.Passes[pass.Key]
			card.Swatch.Visible = false
			card.TitleText.Visible = true
			card.TitleText.Text = pack and ("+" .. pack.Coins .. " COINS") or pass.Name
			card.Name.Text = pass and table.concat(pass.Lines or {}, " ") or "ADDED TO YOUR COINS"
			card.Source.Text = ""
			local r = price(pack and pack.Id or pass.Id, pass and "pass" or "product")
			if owned then
				card.Btn.Label.Text, card.Btn.BackgroundColor3 = "OWNED", C.Gold
				card.Btn.Label.TextColor3 = C.Ink
			else
				card.Btn.Label.Text = r and ("R$ " .. r) or "..."
				card.Btn.BackgroundColor3 = C.Red
				card.Btn.Label.TextColor3 = C.Paper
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

function ShopScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.8) })
	Kit.text(box, { Name = "Title", Text = "SHOP", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.04), Size = UDim2.fromScale(0.3, 0.09) })
	-- coins
	local purse = Kit.make("Frame", { Name = "Purse", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.5, 0.045), Size = UDim2.fromScale(0.2, 0.08) }, box)
	Kit.icon(purse, "Coin", C.Gold, { Position = UDim2.fromScale(0.05, 0.15), Size = UDim2.fromScale(0.2, 0.7) })
	ui.Coins = Kit.text(purse, { Name = "Coins", Text = "...", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.3, 0.18), Size = UDim2.fromScale(0.64, 0.64) })
	ui.Record = Kit.text(box, { Name = "Record", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.72, 0.06), Size = UDim2.fromScale(0.24, 0.05) })
	-- tabs (COINS / PASSES only show when something in them is set up)
	ui.Tabs = {}
	for i, kind in ipairs({ "Banner", "Title", "Coins", "Passes" }) do
		local b = button(box, "Tab_" .. kind:upper(), TAB_LABEL[kind], { Position = UDim2.fromScale(0.04 + (i - 1) * 0.17, 0.16), Size = UDim2.fromScale(0.15, 0.07) })
		b.Activated:Connect(function()
			ShopScreen.Tab = kind
			UISound.Play("Move")
			refresh()
		end)
		ui.Tabs[kind] = b
	end
	-- cards: 4 x 2
	ui.Cards = {}
	for i = 1, 8 do
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local f = Kit.make("Frame", { Name = "Card" .. i, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.04 + col * 0.235, 0.27 + row * 0.33), Size = UDim2.fromScale(0.215, 0.3) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, f)
		local sw = Kit.make("Frame", { Name = "Swatch", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.36) }, f)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, sw)
		local tt = Kit.text(f, { Name = "TitleText", Text = "", TextColor3 = C.Gold, TextWrapped = true, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.28), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local name = Kit.text(f, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.06, 0.48), Size = UDim2.fromScale(0.88, 0.13) })
		local src = Kit.text(f, { Name = "Source", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.06, 0.62), Size = UDim2.fromScale(0.88, 0.07) })
		local card = { Frame = f, Swatch = sw, TitleText = tt, Name = name, Source = src }
		card.Btn = button(f, "Btn_ITEM", "", { Position = UDim2.fromScale(0.1, 0.72), Size = UDim2.fromScale(0.8, 0.2) })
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
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.935), Size = UDim2.fromScale(0.2, 0.075) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	return {
		OnShow = function()
			refresh()
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				router.Go("Main")
			end
		end,
	}
end

return ShopScreen
