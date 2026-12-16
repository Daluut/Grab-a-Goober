--[[
	SCREEN: ABILITIES
	Top: your loadout (keys 1-4 + ultimate on R). Pick a slot, then pick an ability to put in it.
	Middle: every ability by category - unlocked ones show mastery, locked ones show how to unlock.
	Right: full details (damage, cost, cooldown, scaling, mastery, unlock requirement).
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local slotRow, grid, detail, tabs
local slotWidgets = {}
local filter = "All"
local selectedSlot = 1 -- 1-4 or "U"
local selectedId
local data

local KEYS = { "1", "2", "3", "4" }

local function sortedAbilities()
	local list = {}
	for id, ab in pairs(Config.Abilities) do
		if filter == "All" or ab.Category == filter or (filter == "Ultimate" and ab.Ultimate) then
			table.insert(list, { id = id, ab = ab })
		end
	end
	table.sort(list, function(a, b)
		local ua, ub = a.ab.Ultimate and 1 or 0, b.ab.Ultimate and 1 or 0
		if ua ~= ub then
			return ua < ub
		end
		return a.ab.Name < b.ab.Name
	end)
	return list
end

local function iconFor(ab)
	return ab.Ultimate and "Ultimate" or (ab.Category or "Energy")
end

local function raceLocked(ab, d)
	return ab.Race ~= nil and not ab.Race[d.Race]
end

local function masteryText(d, id)
	local lv = d.Mastery and d.Mastery[id] or 0
	return "MASTERY " .. lv .. "/" .. Config.Mastery.MaxLevel
end

local function drawSlots()
	local d = data
	for i, w in ipairs(slotWidgets) do
		local key = (i <= 4) and i or "U"
		local id = (i <= 4) and d.Equipped[i] or d.Ultimate
		local ab = id and id ~= "" and Config.Abilities[id]
		Kit.Clear(w.icon)
		if ab then
			Icons.Draw(w.icon, iconFor(ab), { Size = UDim2.fromScale(1, 1), ZIndex = 5 }, ab.Color)
			w.name.Text = string.upper(ab.Name)
			w.name.TextColor3 = C.Text
		else
			Icons.Draw(w.icon, "Plus", { Size = UDim2.fromScale(1, 1), ZIndex = 5 }, C.Dim)
			w.name.Text = "EMPTY"
			w.name.TextColor3 = C.Dim
		end
		local sel = selectedSlot == key
		w.stroke.Color = sel and C.Frame or C.Line
		w.stroke.Thickness = sel and 5 or 3
		w.frame.BackgroundColor3 = sel and C.Raised or C.Inset
	end
end

local function showDetail()
	Kit.Clear(detail)
	local d = data
	local ab = selectedId and Config.Abilities[selectedId]
	if not ab then
		Kit.Label({ Text = "PICK A SLOT ABOVE, THEN AN ABILITY TO EQUIP IT", Position = UDim2.fromOffset(20, 200), Size = UDim2.new(1, -40, 0, 90), TextSize = T.Body, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
		return
	end
	local owned = d.Abilities[selectedId] ~= nil
	local iconBox = Kit.Well({ Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(110, 110), ZIndex = 4, Parent = detail })
	Icons.Draw(iconBox, iconFor(ab), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(80, 80), ZIndex = 5 }, owned and ab.Color or C.Dim)
	Kit.Label({ Name = "AbilityName", Text = string.upper(ab.Name), Position = UDim2.fromOffset(146, 16), Size = UDim2.new(1, -160, 0, 40), TextSize = T.H3, TextColor3 = ab.Color, ZIndex = 4, Parent = detail })
	Kit.Label({ Text = string.upper((ab.Ultimate and "Ultimate" or ab.Category or "") .. "  -  " .. (ab.Kind or "")), Position = UDim2.fromOffset(146, 58), Size = UDim2.new(1, -160, 0, 28), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 4, Parent = detail })
	Kit.Label({ Text = owned and masteryText(d, selectedId) or "LOCKED", Position = UDim2.fromOffset(146, 90), Size = UDim2.new(1, -160, 0, 28), TextSize = T.Small, TextColor3 = owned and C.Gold or C.Red, ZIndex = 4, Parent = detail })
	Kit.Label({ Text = string.upper(ab.Desc or ""), Position = UDim2.fromOffset(20, 140), Size = UDim2.new(1, -40, 0, 84), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = detail })
	local rows = {
		{ "Damage", ab.Power and ab.Power > 0 and (string.format("x%.2f", ab.Power) .. (ab.Ticks and (" x" .. ab.Ticks .. " HITS") or "")) or "NONE" },
		{ "Scales with", ab.Scale and Config.StatInfo[ab.Scale] and Config.StatInfo[ab.Scale].Name or "-" },
		{ "Energy cost", tostring(ab.Cost or 0) },
		{ "Cooldown", string.format("%.1fs", ab.Cooldown or 0) },
		{ "Unlock", ab.Source or "-" },
	}
	-- mastery milestones: Refined at 5, Mastered at 10 (the server applies the same Config.AbilityAt)
	local mlv = owned and (d.Mastery and d.Mastery[selectedId] or 0) or 0
	local M = Config.MasteryMilestones
	local perk = Config.MasteryPerks.Mastered[ab.Kind]
	table.insert(rows, { "Mastery " .. M.Refined, (mlv >= M.Refined and "ON - " or "") .. Config.MasteryPerks.Refined.Desc:gsub("^Refined: ", "") })
	if perk then
		table.insert(rows, { "Mastery " .. M.Mastered, (mlv >= M.Mastered and "ON - " or "") .. perk.Desc:gsub("^Mastered: ", "") })
	end
	if mlv >= M.Refined then
		rows[4][2] = string.format("%.1fs", Config.AbilityAt(selectedId, mlv).Cooldown) .. " (REFINED)"
	end
	if ab.Race then
		local names = {}
		for r in pairs(ab.Race) do
			table.insert(names, Config.Races[r] and Config.Races[r].Name or r)
		end
		table.sort(names)
		table.insert(rows, { "Race only", table.concat(names, ", ") })
	end
	local list = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 232), Size = UDim2.new(1, -40, 0, 320), ZIndex = 4, Parent = detail })
	Kit.List(list, 4)
	for i, r in ipairs(rows) do
		local w = Kit.Well({ Size = UDim2.new(1, 0, 0, 34), LayoutOrder = i, ZIndex = 4, Parent = list })
		Kit.Label({ Text = string.upper(r[1]), Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(180, 34), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 5, Parent = w })
		local on = r[2]:sub(1, 5) == "ON - "
		Kit.Label({ Text = string.upper(r[2]), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(1, -200, 0, 34), TextSize = T.Tiny, TextColor3 = on and C.Gold or C.Text, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5, Parent = w })
	end
	if not owned then
		return
	end
	-- equip / unequip
	local inSlot
	for i = 1, 4 do
		if d.Equipped[i] == selectedId then
			inSlot = i
		end
	end
	if d.Ultimate == selectedId then
		inSlot = "U"
	end
	if inSlot and inSlot ~= "U" then
		Kit.Button({ Parent = detail, Name = "Btn_Remove", Text = "Remove from slot " .. inSlot, Style = "Red", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -40, 0, 64), ZIndex = 4, OnClick = function()
			ctx.Store.Send("Equip", inSlot, "")
		end })
	elseif inSlot == "U" then
		Kit.Label({ Text = "EQUIPPED AS YOUR ULTIMATE (R)", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.new(1, -40, 0, 40), TextSize = T.Small, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = detail })
	else
		local target = ab.Ultimate and "U" or (type(selectedSlot) == "number" and selectedSlot or 1)
		Kit.Button({ Parent = detail, Name = "Btn_EquipAbility", Text = ab.Ultimate and "Set as ultimate (R)" or ("Equip to slot " .. target), Style = "Green", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -40, 0, 64), ZIndex = 4, OnClick = function()
			ctx.Store.Send("Equip", target, selectedId)
		end })
	end
end

local function rebuildGrid()
	local d = data
	Kit.Clear(grid)
	for i, it in ipairs(sortedAbilities()) do
		local ab = it.ab
		local owned = d.Abilities[it.id] ~= nil
		local wrongRace = raceLocked(ab, d)
		local sel = it.id == selectedId
		local card = Kit.new("TextButton", { Name = "Ability_" .. it.id, Text = "", AutoButtonColor = false, BackgroundColor3 = sel and C.Raised or (owned and C.Inset or C.Bg2), LayoutOrder = i, ZIndex = 3, Parent = grid })
		local stroke = Kit.Stroke(card, sel and C.Frame or (owned and ab.Color or C.Line), sel and 5 or 3)
		Icons.Draw(card, iconFor(ab), { Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(56, 56), ZIndex = 4 }, owned and ab.Color or C.Dim)
		Kit.Label({ Text = string.upper(ab.Name), Position = UDim2.fromOffset(78, 8), Size = UDim2.new(1, -86, 0, 30), TextSize = T.Small, TextColor3 = owned and C.Text or C.Dim, TextWrapped = false, ZIndex = 4, Parent = card })
		Kit.Label({ Text = string.upper(ab.Ultimate and "Ultimate" or ab.Category or ""), Position = UDim2.fromOffset(78, 36), Size = UDim2.new(1, -86, 0, 22), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = card })
		local sub = owned and masteryText(d, it.id) or (wrongRace and "OTHER RACES ONLY" or ("LOCKED: " .. string.upper(ab.Source or "")))
		Kit.Label({ Text = sub, Position = UDim2.fromOffset(78, 58), Size = UDim2.new(1, -86, 0, 22), TextSize = T.Tiny, TextColor3 = owned and C.Gold or C.Red, TextWrapped = false, ZIndex = 4, Parent = card })
		if not owned then
			Icons.Draw(card, "Lock", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22), ZIndex = 5 })
		end
		card.MouseEnter:Connect(function()
			stroke.Thickness = 5
		end)
		card.MouseLeave:Connect(function()
			stroke.Thickness = (it.id == selectedId) and 5 or 3
		end)
		card.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			selectedId = it.id
			rebuildGrid()
			showDetail()
		end)
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new
	-- loadout
	local _, load = Kit.Section({ Parent = frame, Name = "Loadout", Title = "Equipped", Icon = "Bolt", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -580, 0, 200), ZIndex = 3 })
	slotRow = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 1, -24), ZIndex = 3, Parent = load })
	local l = Kit.List(slotRow, 12, true)
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	for i = 1, 5 do
		local isUlt = i == 5
		local b = new("TextButton", { Name = isUlt and "Slot_U" or ("Slot_" .. i), Text = "", AutoButtonColor = false, BackgroundColor3 = C.Inset, Size = UDim2.fromOffset(isUlt and 260 or 220, 124), LayoutOrder = i, ZIndex = 3, Parent = slotRow })
		local stroke = Kit.Stroke(b, C.Line, 3)
		local key = Kit.new("Frame", { Size = UDim2.fromOffset(40, 34), BackgroundColor3 = isUlt and C.Gold or C.Blue, ZIndex = 5, Parent = b })
		Kit.Stroke(key, C.Line, 2)
		Kit.Label({ Text = isUlt and "R" or KEYS[i], Size = UDim2.fromScale(1, 1), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6, Parent = key })
		local icon = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(60, 60), ZIndex = 4, Parent = b })
		local name = Kit.Label({ Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -12, 0, 30), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, ZIndex = 4, Parent = b })
		slotWidgets[i] = { frame = b, stroke = stroke, icon = icon, name = name }
		b.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			selectedSlot = isUlt and "U" or i
			local id = isUlt and data.Ultimate or data.Equipped[i]
			if id and id ~= "" then
				selectedId = id
			end
			drawSlots()
			rebuildGrid()
			showDetail()
		end)
		Kit.Tooltip(b, isUlt and "ULTIMATE - press R in battle. Needs a full energy bar's worth of power." or ("SLOT " .. i .. " - press " .. i .. " in battle."))
	end
	-- list
	local cats = { "All" }
	for _, cat in ipairs(Config.AbilityCategories) do
		table.insert(cats, cat)
	end
	local _, body = Kit.Section({ Parent = frame, Name = "AbilityList", Title = "Abilities", Icon = "Star", Position = UDim2.fromOffset(28, 240), Size = UDim2.new(1, -580, 1, -262), ZIndex = 3 })
	tabs = Kit.Tabs({ Parent = body, Items = cats, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(160, 50), TextSize = T.Tiny, OnSelect = function(name)
		filter = name
		rebuildGrid()
	end })
	grid = Kit.Scroll({ Parent = body, Name = "AbilityGrid", Position = UDim2.fromOffset(10, 76), Size = UDim2.new(1, -20, 1, -86), Grid = UDim2.fromOffset(392, 92), Padding = 12, ZIndex = 3 })
	local _, side = Kit.Section({ Parent = frame, Name = "AbilityDetail", Title = "Details", Icon = "Book", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.new(0, 520, 1, -44), ZIndex = 3 })
	detail = side
end

function Screen.Refresh(d)
	data = d
	if not grid then
		return
	end
	drawSlots()
	rebuildGrid()
	showDetail()
end

return Screen
