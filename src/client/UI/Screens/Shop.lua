--[[
	SCREEN: SHOP  (opened from the wallet in the nav bar or "Shop" on Home)
	Gold-framed SHOP ribbon, tabs down the left, a grid of item cards framed in their rarity colour,
	and the Daily Deal card on the right (half price, once a day, rotates at midnight UTC).
	Every price is Gold or Rift Gems earned in play. The server (Systems/Shop) checks every buy.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local grid, dealBox, tabs
local data, shopInfo
local tabName = "Featured"

local function offer(id)
	for _, o in ipairs(Content.Shop.Offers) do
		if o.Id == id then
			return o
		end
	end
end

local function info(o)
	local item = o.Item and Content.Items[o.Item]
	return {
		Name = o.Name or item.Name, Icon = o.Icon or (item and item.Icon) or "Gift",
		Rarity = o.Rarity or (item and item.Rarity) or "Common", Desc = o.Desc or (item and item.Desc) or "",
	}
end

local function priceButton(parent, o, price, bought, size, pos, anchor)
	local gems = o.Currency == "Gems"
	local afford = data and (data[gems and "Gems" or "Gold"] or 0) >= price
	local b = Kit.Button({ Parent = parent, Name = "Btn_Buy_" .. o.Id, Text = bought and "Sold out" or Kit.Fmt(price), Icon = gems and "Gem" or "Gold", IconSize = 26,
		Style = bought and "Dark" or (afford and (gems and "Cyan" or "Gold") or "Dark"), Disabled = bought, DisabledText = "Sold out",
		AnchorPoint = anchor or Vector2.new(0.5, 1), Position = pos, Size = size, TextSize = T.Body, ZIndex = 6, OnClick = function()
			if not afford then
				ctx.Audio.Play("Error", 0.5)
				Kit.Toast("Not enough " .. (gems and "Rift Gems" or "Gold"), C.Red)
				return
			end
			ctx.Store.Send("ShopBuy", o.Id)
		end })
	return b
end

local function card(o, i)
	local inf = info(o)
	local rc = Config.Rarities[inf.Rarity].Color
	local isDeal = shopInfo and shopInfo.Deal == o.Id
	local price = isDeal and shopInfo.DealPrice or o.Price
	local panel, body = Kit.Panel({ Parent = grid, Name = "Offer_" .. o.Id, LayoutOrder = i, Frame = rc, ZIndex = 4 })
	-- rarity strip + icon well
	Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Darker(rc, 0.55), ZIndex = 4, Parent = body })
	Kit.Label({ Text = string.upper(inf.Rarity), Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 26), TextSize = T.Tiny, TextColor3 = rc, ZIndex = 5, Parent = body })
	local well = Kit.Well({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 36), Size = UDim2.fromOffset(110, 110), ZIndex = 5, Parent = body })
	Icons.Draw(well, inf.Icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(78, 78), ZIndex = 6 })
	if (o.N or 1) > 1 then
		Kit.Label({ Text = "x" .. o.N, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -2), Size = UDim2.fromOffset(60, 30), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, ZIndex = 7, Parent = well })
	end
	local badge = isDeal and "-" .. math.floor(Content.Shop.Discount * 100) .. "%" or o.Badge
	if badge then
		local tag = Kit.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, 30), Size = UDim2.fromOffset(78, 30), BackgroundColor3 = isDeal and C.Red or C.Gold, Rotation = 8, ZIndex = 8, Parent = body })
		Kit.Stroke(tag, C.Line, 2)
		Kit.Label({ Text = string.upper(badge), Size = UDim2.fromScale(1, 1), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 9, Parent = tag })
	end
	Kit.Label({ Text = string.upper(inf.Name), Position = UDim2.fromOffset(10, 154), Size = UDim2.new(1, -20, 0, 50), TextSize = T.Small, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = body })
	priceButton(body, o, price, isDeal and shopInfo.DealBought, UDim2.new(1, -20, 0, 56), UDim2.new(0.5, 0, 1, -10))
	Kit.Tooltip(panel, function()
		local item = o.Item and Content.Items[o.Item]
		local stats = {}
		for k, v in pairs(item and item.Stats or {}) do
			table.insert(stats, "+" .. v .. " " .. k)
		end
		return "<b>" .. string.upper(inf.Name) .. "</b>\n" .. inf.Desc .. (#stats > 0 and ("\n" .. table.concat(stats, "  ")) or "")
	end)
end

local function drawDeal()
	Kit.Clear(dealBox)
	if not shopInfo then
		return
	end
	local o = offer(shopInfo.Deal)
	if not o then
		return
	end
	local inf = info(o)
	local rc = Config.Rarities[inf.Rarity].Color
	local well = Kit.Well({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(200, 200), BackgroundColor3 = Theme.Darker(rc, 0.75), ZIndex = 5, Parent = dealBox })
	Kit.Particles(well, { Count = 10, Color = { rc, C.Gold }, ZIndex = 5, Speed = 0.6, Size = 6 })
	Icons.Draw(well, inf.Icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(140, 140), ZIndex = 6 })
	Kit.Label({ Text = string.upper(inf.Name) .. ((o.N or 1) > 1 and (" x" .. o.N) or ""), Position = UDim2.fromOffset(14, 226), Size = UDim2.new(1, -28, 0, 40), TextSize = T.H3, TextColor3 = rc, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 5, Parent = dealBox })
	Kit.Label({ Text = "WAS " .. Kit.Fmt(o.Price) .. "  -  NOW " .. Kit.Fmt(shopInfo.DealPrice), Position = UDim2.fromOffset(14, 268), Size = UDim2.new(1, -28, 0, 30), TextSize = T.Small, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = dealBox })
	local h = math.floor((shopInfo.EndsIn or 0) / 3600)
	Kit.Label({ Text = "NEW DEAL IN " .. h .. "H " .. math.floor(((shopInfo.EndsIn or 0) % 3600) / 60) .. "M  -  ONCE PER DAY", Position = UDim2.fromOffset(14, 300), Size = UDim2.new(1, -28, 0, 30), TextSize = T.Tiny, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = dealBox })
	local b = priceButton(dealBox, o, shopInfo.DealPrice, shopInfo.DealBought, UDim2.new(1, -28, 0, 76), UDim2.new(0.5, 0, 1, -14))
	b.Instance.Name = "Btn_BuyDeal"
end

local function drawGrid()
	Kit.Clear(grid)
	local list = {}
	if tabName == "Featured" then
		for _, id in ipairs(Content.Shop.Featured) do
			table.insert(list, offer(id))
		end
	else
		for _, o in ipairs(Content.Shop.Offers) do
			if o.Tab == tabName then
				table.insert(list, o)
			end
		end
	end
	for i, o in ipairs(list) do
		card(o, i)
	end
	drawDeal()
end

local function reload()
	shopInfo = ctx.Store.Ask("Shop")
	drawGrid()
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new
	-- the shop board: gold frame with the SHOP ribbon on its top edge
	local board, body = Kit.Panel({ Parent = frame, Name = "ShopBoard", Position = UDim2.fromOffset(28, 50), Size = UDim2.new(1, -520, 1, -74), ZIndex = 3 })
	body.BackgroundColor3 = C.Bg2
	Kit.Ribbon(board, "Shop", 380)
	-- tabs down the left
	local side = new("Frame", { Name = "ShopTabs", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 44), Size = UDim2.new(0, 200, 1, -60), ZIndex = 4, Parent = body })
	local icons = { Featured = "Star", Gear = "Sword", Items = "Potion", Special = "Gem" }
	local buttons = {}
	for i, name in ipairs(Content.Shop.Tabs) do
		buttons[i] = Kit.Button({ Parent = side, Name = "Tab_" .. name, Text = name, Icon = icons[name], Style = i == 1 and "Purple" or "Dark", Position = UDim2.fromOffset(0, (i - 1) * 84), Size = UDim2.new(1, 0, 0, 72), TextSize = T.Body, ZIndex = 4, OnClick = function()
			tabName = name
			for j, b in ipairs(buttons) do
				b:SetStyle(j == i and "Purple" or "Dark")
			end
			drawGrid()
		end })
	end
	Kit.Label({ Text = "EVERYTHING HERE IS BOUGHT WITH GOLD OR RIFT GEMS YOU EARN BY PLAYING.", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 110), TextSize = T.Tiny, TextColor3 = C.Dim, TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 4, Parent = side })
	grid = Kit.Scroll({ Parent = body, Name = "Offers", Position = UDim2.fromOffset(232, 40), Size = UDim2.new(1, -248, 1, -52), Grid = UDim2.fromOffset(230, 290), Padding = 16, ZIndex = 4 })
	-- daily deal on the right
	local _, deal = Kit.Section({ Parent = frame, Name = "DailyDeal", Title = "Daily deal", Icon = "Gift", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 50), Size = UDim2.new(0, 460, 1, -74), Frame = C.Red, StripColor = Color3.fromRGB(70, 16, 30), ZIndex = 3 })
	dealBox = deal
	tabs = buttons
	ctx.Store.On("ShopResult", function(ok, _, msg)
		ctx.Audio.Play(ok and "Coin" or "Error", 0.7)
		Kit.Toast(tostring(msg), ok and C.Green or C.Red)
		if ok then
			task.defer(reload)
		end
	end)
end

local prevMusic
function Screen.OnShow()
	prevMusic = ctx.Audio.CurrentMusic()
	ctx.Audio.PlayMusic("Music_Shop")
	task.spawn(reload)
end

function Screen.OnHide()
	if prevMusic then
		ctx.Audio.PlayMusic(prevMusic)
	end
end

function Screen.Refresh(d)
	local first = data == nil
	data = d
	if grid and not first and shopInfo then
		drawGrid() -- wallet changed: re-check what you can afford
	end
end

return Screen
