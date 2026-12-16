--[[
	SCREEN: INVENTORY
	Category tabs, a grid of item cards (rarity border, count, equipped tick, hover tooltip) and a detail
	panel with a stat comparison against what you have equipped. Equip / Unequip / Use go to the server.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local tabs, grid, detail, countL
local filter = "All"
local selectedKey
local data

local SLOT_CATEGORY = { Clothing = "Clothing", Armour = "Armour", Accessory = "Accessories", Weapon = "Weapons", Cosmetic = "Cosmetics" }
local STAT_NAMES = { STR = "STR", SPD = "SPD", DEF = "DEF", ENG = "ENG", POT = "POT" }

local function isEquipped(d, key)
	for _, k in pairs(d.Gear or {}) do
		if k == key then
			return true
		end
	end
	return false
end

local function sortedEntries(d)
	local list = {}
	for key, e in pairs(d.Inventory or {}) do
		local item = Content.Items[e.Id]
		if item and (filter == "All" or item.Category == filter) then
			table.insert(list, { key = key, entry = e, item = item })
		end
	end
	table.sort(list, function(a, b)
		local ra = Config.Rarities[a.item.Rarity].Order
		local rb = Config.Rarities[b.item.Rarity].Order
		if ra ~= rb then
			return ra > rb
		end
		return a.item.Name < b.item.Name
	end)
	return list
end

local function statLines(stats)
	local parts = {}
	for _, k in ipairs(Config.StatOrder) do
		local v = stats and stats[k]
		if v and v ~= 0 then
			table.insert(parts, string.format("%+d %s", v, STAT_NAMES[k]))
		end
	end
	return #parts > 0 and table.concat(parts, "  ") or "NO STATS"
end

local function equippedIn(d, slot)
	local key = d.Gear and d.Gear[slot]
	local e = key and d.Inventory[key]
	return e and Content.Items[e.Id], key
end

local function showDetail()
	Kit.Clear(detail)
	local d = data
	local e = selectedKey and d.Inventory[selectedKey]
	local item = e and Content.Items[e.Id]
	if not item then
		Kit.Label({ Text = "SELECT AN ITEM TO SEE IT HERE", Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 200), TextSize = T.Body, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
		return
	end
	local rc = Theme.RarityColor(item.Rarity)
	local box = Kit.Well({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(150, 150), ZIndex = 4, Parent = detail })
	box:FindFirstChildOfClass("UIStroke").Color = rc
	box:FindFirstChildOfClass("UIStroke").Thickness = 4
	Icons.Draw(box, item.Icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(108, 108), ZIndex = 5 })
	Kit.Label({ Name = "ItemName", Text = string.upper(item.Name), Position = UDim2.fromOffset(16, 178), Size = UDim2.new(1, -32, 0, 40), TextSize = T.H3, TextColor3 = rc, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
	Kit.Label({ Text = string.upper(item.Rarity .. "  -  " .. item.Category) .. ((e.N or 1) > 1 and ("  -  x" .. e.N) or ""), Position = UDim2.fromOffset(16, 218), Size = UDim2.new(1, -32, 0, 28), TextSize = T.Small, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
	Kit.Label({ Text = string.upper(item.Desc or ""), Position = UDim2.fromOffset(20, 256), Size = UDim2.new(1, -40, 0, 80), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = detail })
	local y = 340
	if item.Slot then
		Kit.Label({ Text = statLines(item.Stats), Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 30), TextSize = T.Body, TextColor3 = C.Green, ZIndex = 4, Parent = detail })
		y += 40
		-- comparison with what is in that slot now
		local current, curKey = equippedIn(d, item.Slot)
		local cmp = Kit.Well({ Name = "Compare", Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 150), ZIndex = 4, Parent = detail })
		if curKey == selectedKey then
			Kit.Label({ Text = "EQUIPPED IN YOUR " .. string.upper(item.Slot) .. " SLOT", Size = UDim2.fromScale(1, 1), TextSize = T.Small, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = cmp })
		else
			Kit.Label({ Text = "VS " .. (current and string.upper(current.Name) or "EMPTY SLOT"), Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 28), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 5, Parent = cmp })
			local lines = {}
			for _, k in ipairs(Config.StatOrder) do
				local diff = ((item.Stats or {})[k] or 0) - (current and (current.Stats or {})[k] or 0)
				if diff ~= 0 then
					table.insert(lines, string.format('<font color="%s">%+d %s</font>', diff > 0 and "#50E696" or "#FF4860", diff, k))
				end
			end
			Kit.Label({ Text = #lines > 0 and table.concat(lines, "   ") or "NO STAT CHANGE", RichText = true, Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 100), TextSize = T.Body, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5, Parent = cmp })
		end
		y += 166
		local equipped = isEquipped(d, selectedKey)
		Kit.Button({ Parent = detail, Name = equipped and "Btn_Unequip" or "Btn_Equip", Text = equipped and "Unequip" or "Equip", Style = equipped and "Red" or "Green", Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 66), ZIndex = 4, OnClick = function()
			if equipped then
				ctx.Store.Send("UnequipItem", item.Slot)
			elseif current then
				Kit.Confirm("Swap gear?", "Replace " .. current.Name .. " with " .. item.Name .. "?", "Equip", function()
					ctx.Store.Send("EquipItem", selectedKey)
				end)
			else
				ctx.Store.Send("EquipItem", selectedKey)
			end
		end })
	elseif item.Use then
		Kit.Button({ Parent = detail, Name = "Btn_Use", Text = (item.Use and item.Use.Ability) and "Learn ability" or "Use", Style = "Gold", Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 66), ZIndex = 4, OnClick = function()
			ctx.Store.Send("UseItem", selectedKey)
		end })
		Kit.Label({ Text = "WORKS WHILE YOU ARE IN A WORLD", Position = UDim2.fromOffset(20, y + 74), Size = UDim2.new(1, -40, 0, 28), TextSize = T.Tiny, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
	else
		Kit.Label({ Text = "CRAFTING MATERIAL - CRAFTING ARRIVES IN PHASE 7", Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 60), TextSize = T.Small, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
	end
end

local function rebuildGrid()
	local d = data
	Kit.Clear(grid)
	local list = sortedEntries(d)
	local total = 0
	for _ in pairs(d.Inventory or {}) do
		total += 1
	end
	countL.Text = total .. " ITEMS"
	if #list == 0 then
		Kit.Label({ Text = "NOTHING HERE YET", Size = UDim2.fromOffset(300, 60), TextSize = T.Body, TextColor3 = C.Dim, ZIndex = 4, Parent = grid })
	end
	for i, it in ipairs(list) do
		local rc = Theme.RarityColor(it.item.Rarity)
		local sel = it.key == selectedKey
		local card = Kit.new("TextButton", { Name = "Item_" .. it.entry.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = sel and C.Raised or C.Inset, LayoutOrder = i, ZIndex = 3, Parent = grid })
		local stroke = Kit.Stroke(card, rc, sel and 5 or 3)
		Kit.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rc, ZIndex = 4, Parent = card })
		Icons.Draw(card, it.item.Icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(72, 72), ZIndex = 4 })
		if (it.entry.N or 1) > 1 then
			Kit.Label({ Text = "x" .. it.entry.N, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -8), Size = UDim2.fromOffset(80, 24), TextSize = T.Small, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5, Parent = card })
		end
		if isEquipped(data, it.key) then
			Icons.Draw(card, "Check", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(26, 26), ZIndex = 5 })
		end
		card.MouseEnter:Connect(function()
			stroke.Thickness = 5
		end)
		card.MouseLeave:Connect(function()
			stroke.Thickness = (it.key == selectedKey) and 5 or 3
		end)
		Kit.Tooltip(card, function()
			return "<b>" .. string.upper(it.item.Name) .. "</b>\n" .. string.upper(it.item.Rarity .. " " .. it.item.Category) .. (it.item.Slot and ("\n" .. statLines(it.item.Stats)) or "")
		end)
		card.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			selectedKey = it.key
			rebuildGrid()
			showDetail()
		end)
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local items = { "All" }
	for _, cat in ipairs(Content.ItemCategories) do
		table.insert(items, cat)
	end
	local _, main = Kit.Section({ Parent = frame, Name = "Bag", Title = "Inventory", Icon = "Bag", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -560, 1, -44), ZIndex = 3 })
	countL = Kit.Label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, -44), Size = UDim2.fromOffset(300, 40), TextSize = T.Small, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = main })
	tabs = Kit.Tabs({ Parent = main, Items = items, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(150, 50), TextSize = T.Tiny, OnSelect = function(name)
		filter = name
		rebuildGrid()
	end })
	grid = Kit.Scroll({ Parent = main, Name = "ItemGrid", Position = UDim2.fromOffset(10, 76), Size = UDim2.new(1, -20, 1, -86), Grid = UDim2.fromOffset(128, 128), Padding = 14, ZIndex = 3 })
	local _, side = Kit.Section({ Parent = frame, Name = "ItemDetail", Title = "Details", Icon = "Star", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.new(0, 500, 1, -44), ZIndex = 3 })
	detail = side
	ctx.Store.On("ItemResult", function(kind, what)
		if kind == "Equipped" then
			Kit.Toast("Equipped " .. tostring(what), C.Green, "Check")
		elseif kind == "Unequipped" then
			Kit.Toast("Unequipped " .. tostring(what), C.Sub)
		elseif kind == "Used" then
			Kit.Toast("Used " .. tostring(what), C.Gold, "Potion")
		end
	end)
end

function Screen.OnShow(arg)
	if type(arg) == "table" and arg.Slot then
		local cat = SLOT_CATEGORY[arg.Slot]
		for i, b in ipairs(tabs.Buttons) do
			if b.Instance.Name == "Tab_" .. cat then
				tabs:Select(i)
			end
		end
	end
end

function Screen.Refresh(d)
	data = d
	if not grid then
		return
	end
	if selectedKey and not (d.Inventory or {})[selectedKey] then
		selectedKey = nil
	end
	rebuildGrid()
	showDetail()
end

return Screen
