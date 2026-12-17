--[[
	SHOP SCREEN  (StarterPlayerScripts.Duels.ShopScreen)   - ShopController
	Coins (earned in matches, saved on the server) buy BANNERS (your colour on the versus and results screens)
	and TITLES (a line under your name there). Each card: BUY <price> / EQUIP / EQUIPPED (press again to take it
	off). VIP (a game pass: +50% coins from matches) shows as unavailable while DuelConfig.Shop.VipPassId is 0.
	The server decides everything (Net "Buy" / "Equip"); the screen redraws from Net "Profile".
	ShopScreen.Build(router, stage, net) -> screen object    ShopScreen.Apply(profile)    ShopScreen.Data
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

local function refresh()
	local d = ShopScreen.Data
	ui.Coins.Text = d and tostring(d.Coins) or "..."
	ui.Record.Text = d and ("WINS " .. d.Wins .. "   LOSSES " .. d.Losses) or ""
	for kind, tab in pairs(ui.Tabs) do
		tab.BackgroundColor3 = kind == ShopScreen.Tab and C.Red or C.Coal
	end
	local items = {}
	for _, it in ipairs(SHOP.Items) do
		if it.Kind == ShopScreen.Tab then
			table.insert(items, it)
		end
	end
	for i, card in ipairs(ui.Cards) do
		local it = items[i]
		card.Frame.Visible = it ~= nil
		card.Item = it
		if it then
			card.Name.Text = it.Name
			card.Swatch.Visible = it.Kind == "Banner"
			card.Swatch.BackgroundColor3 = it.Color or C.Coal
			card.TitleText.Visible = it.Kind == "Title"
			card.TitleText.Text = it.Name
			local owned = d and d.Owned[it.Id]
			local equipped = d and d.Equipped[it.Kind] == it.Id
			local label, color
			if equipped then
				label, color = "EQUIPPED", C.Gold
			elseif owned then
				label, color = "EQUIP", C.Navy
			else
				label = "BUY " .. it.Price
				color = (d and d.Coins >= it.Price) and C.Red or C.Coal
			end
			card.Btn.Label.Text = label
			card.Btn.BackgroundColor3 = color
			card.Btn.Label.TextColor3 = equipped and C.Ink or C.Paper
		end
	end
	local pass = tonumber(SHOP.VipPassId) or 0
	if pass <= 0 then
		ui.Vip.Label.Text = "COMING SOON"
		ui.Vip.BackgroundColor3 = C.Coal
		ui.Vip.AutoButtonColor = false
		ui.Vip.Label.TextColor3 = C.Dim
	elseif d and d.Vip then
		ui.Vip.Label.Text = "VIP ACTIVE"
		ui.Vip.BackgroundColor3 = C.Gold
		ui.Vip.Label.TextColor3 = C.Ink
	else
		ui.Vip.Label.Text = "GET VIP"
		ui.Vip.BackgroundColor3 = C.Red
		ui.Vip.Label.TextColor3 = C.Paper
	end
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
	-- tabs
	ui.Tabs = {}
	for i, kind in ipairs({ "Banner", "Title" }) do
		local b = button(box, "Tab_" .. kind:upper(), kind:upper() .. "S", { Position = UDim2.fromScale(0.04 + (i - 1) * 0.17, 0.16), Size = UDim2.fromScale(0.15, 0.07) })
		b.Activated:Connect(function()
			ShopScreen.Tab = kind
			UISound.Play("Move")
			refresh()
		end)
		ui.Tabs[kind] = b
	end
	-- cards: 3 x 2
	ui.Cards = {}
	for i = 1, 6 do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local f = Kit.make("Frame", { Name = "Card" .. i, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.04 + col * 0.21, 0.27 + row * 0.33), Size = UDim2.fromScale(0.19, 0.3) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, f)
		local sw = Kit.make("Frame", { Name = "Swatch", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.36) }, f)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, sw)
		local tt = Kit.text(f, { Name = "TitleText", Text = "", TextColor3 = C.Gold, TextWrapped = true, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.28), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local name = Kit.text(f, { Name = "ItemName", Text = "", Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.88, 0.13) })
		local card = { Frame = f, Swatch = sw, TitleText = tt, Name = name }
		card.Btn = button(f, "Btn_ITEM", "", { Position = UDim2.fromScale(0.1, 0.7), Size = UDim2.fromScale(0.8, 0.22) })
		card.Btn.Activated:Connect(function()
			local it, d = card.Item, ShopScreen.Data
			if not (it and d) then
				return
			end
			if d.Equipped[it.Kind] == it.Id then
				net:FireServer("Equip", it.Kind) -- take it off
				UISound.Play("Back")
			elseif d.Owned[it.Id] then
				net:FireServer("Equip", it.Id)
				UISound.Play("Select")
			elseif d.Coins >= it.Price then
				net:FireServer("Buy", it.Id)
				UISound.Play("Confirm")
			else
				UISound.Play("Locked")
				router.Toast("NOT ENOUGH COINS: WIN MATCHES TO EARN MORE")
			end
		end)
		ui.Cards[i] = card
	end
	-- VIP
	local vip = Kit.make("Frame", { Name = "VipCard", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.68, 0.16), Size = UDim2.fromScale(0.28, 0.74) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 3 }, vip)
	Kit.text(vip, { Name = "VipTitle", Text = "VIP", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.14) })
	local perks = { "+50% COINS FROM", "EVERY MATCH", "", "A GAME PASS: ONE", "ROBUX PURCHASE" }
	for i, p in ipairs(perks) do
		Kit.text(vip, { Name = "Perk" .. i, Text = p, TextColor3 = i <= 2 and C.Paper or C.Dim, Position = UDim2.fromScale(0.06, 0.25 + (i - 1) * 0.08), Size = UDim2.fromScale(0.88, 0.06) })
	end
	ui.Vip = button(vip, "Btn_VIP", "", { Position = UDim2.fromScale(0.1, 0.78), Size = UDim2.fromScale(0.8, 0.14) })
	ui.Vip.Activated:Connect(function()
		local pass = tonumber(SHOP.VipPassId) or 0
		if pass <= 0 then
			UISound.Play("Locked")
			router.Toast("VIP IS NOT AVAILABLE YET")
			return
		end
		if not (ShopScreen.Data and ShopScreen.Data.Vip) then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass)
		end
	end)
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
