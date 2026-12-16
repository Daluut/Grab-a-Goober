--[[
	SCREEN: CHARACTER
	Left: form tabs (base + race transformations), your fighter in that form, level + XP, race passive and awakenings.
	Right: the five stats with +1 / +5 upgrade buttons (server validated), derived combat numbers,
	stat reset (respec), equipped gear slots.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local view, formTabs, formNote, lvlL, xpBar, passiveL, passiveDesc, awakenList
local statRows, derivedRows, pointsL, respecBtn, ratingL, gearSlots
local stage = 0
local data

local STAT_ICON = { STR = "Fist", SPD = "Wing", DEF = "Shield", ENG = "Bolt", POT = "Star" }
local STAT_COLOR

local function effFor(d, st)
	return Config.EffectiveStats(d.Stats, d.Race, d.Level, st)
end

local function buildForms(d)
	Kit.Clear(formTabs)
	local forms = { { Name = "Base form", Level = 1 } }
	for _, tr in ipairs(Config.Transformations[d.Race] or {}) do
		table.insert(forms, tr)
	end
	if stage >= #forms then
		stage = 0
	end
	for i, f in ipairs(forms) do
		local locked = d.Level < (f.Level or 1)
		Kit.Button({
			Parent = formTabs, Name = "Form_" .. (i - 1), Text = f.Name, Icon = locked and "Lock" or nil, IconSize = 20, LayoutOrder = i,
			Style = (stage == i - 1) and "Gold" or "Dark", Size = UDim2.fromOffset(i == 1 and 190 or 230, 52), TextSize = T.Small, ZIndex = 4,
			OnClick = function()
				stage = i - 1
				Screen.Refresh(data)
			end,
		})
	end
	local f = forms[stage + 1]
	if stage == 0 then
		formNote.Text = "YOUR NATURAL FORM"
		formNote.TextColor3 = C.Sub
	elseif d.Level < f.Level then
		formNote.Text = "PREVIEW - UNLOCKS AT LEVEL " .. f.Level .. "  (x" .. f.Mult .. " STATS)"
		formNote.TextColor3 = C.Red
	else
		formNote.Text = "PRESS F IN BATTLE  -  x" .. f.Mult .. " STATS, DRAINS " .. f.Drain .. " ENERGY/S"
		formNote.TextColor3 = C.Cyan
	end
end

local function statRow(parent, k, i)
	local info = Config.StatInfo[k]
	local row = Kit.Well({ Name = "Stat_" .. k, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = i, ZIndex = 3, Parent = parent })
	Icons.Draw(row, STAT_ICON[k], { Position = UDim2.fromOffset(14, 19), Size = UDim2.fromOffset(36, 36), ZIndex = 4 })
	Kit.Label({ Text = string.upper(info.Name), Position = UDim2.fromOffset(62, 6), Size = UDim2.fromOffset(240, 32), TextSize = T.Body, TextColor3 = STAT_COLOR[k], ZIndex = 4, Parent = row })
	Kit.Label({ Text = string.upper(info.Desc), Position = UDim2.fromOffset(62, 36), Size = UDim2.fromOffset(420, 32), TextSize = T.Tiny, TextColor3 = C.Sub, TextWrapped = true, ZIndex = 4, Parent = row })
	local value = Kit.Label({ Name = "Value", Text = "0", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -170, 0, 0), Size = UDim2.fromOffset(150, 74), TextSize = T.H2, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = row })
	local plus1 = Kit.Button({ Parent = row, Name = "Btn_Add1_" .. k, Text = "+1", Style = "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -86, 0.5, 0), Size = UDim2.fromOffset(72, 52), TextSize = T.Body, ZIndex = 4, OnClick = function()
		ctx.Store.Send("Alloc", k, 1)
	end })
	local plus5 = Kit.Button({ Parent = row, Name = "Btn_Add5_" .. k, Text = "+5", Style = "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(70, 52), TextSize = T.Body, ZIndex = 4, OnClick = function()
		ctx.Store.Send("Alloc", k, 5)
	end })
	Kit.Tooltip(row, function()
		local d = data
		if not d then
			return ""
		end
		local g = d.GearBonus and d.GearBonus[k] or 0
		return string.format("<b>%s</b>\nRolled: %d\nStat points: %d\nTraining: %d\nGear: %+d\n<b>With race + form: %d</b>%s",
			string.upper(info.Name), d.Base[k] or 0, d.Invested[k] or 0, d.Trained[k] or 0, g, effFor(d, stage)[k] or 0,
			k == "POT" and "\n\nPotential costs 2 points." or "")
	end)
	return { value = value, plus1 = plus1, plus5 = plus5 }
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	STAT_COLOR = { STR = C.Red, SPD = C.Cyan, DEF = C.Blue, ENG = C.Gold, POT = C.Purple }
	local new = Kit.new

	-- LEFT
	local _, left = Kit.Panel({ Parent = frame, Name = "FighterPanel", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(0, 760, 1, -44), ZIndex = 3 })
	formTabs = new("Frame", { Name = "Forms", BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 18), Size = UDim2.new(1, -36, 0, 56), ZIndex = 4, Parent = left })
	Kit.List(formTabs, 10, true)
	local stageWell = Kit.Well({ Position = UDim2.fromOffset(18, 84), Size = UDim2.new(1, -36, 0, 440), ZIndex = 3, Parent = left, BackgroundColor3 = C.Bg2 })
	view = ctx.CharacterView.new(stageWell, { Name = "CharacterFighter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(330, 420), ZIndex = 4 })
	formNote = Kit.Label({ Name = "FormNote", Text = "", Position = UDim2.fromOffset(18, 530), Size = UDim2.new(1, -36, 0, 30), TextSize = T.Small, ZIndex = 4, Parent = left })
	local lvBox = Kit.Well({ Position = UDim2.fromOffset(18, 566), Size = UDim2.new(1, -36, 0, 82), ZIndex = 3, Parent = left })
	Kit.Label({ Text = "LEVEL", Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(120, 26), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = lvBox })
	lvlL = Kit.Label({ Name = "Level", Text = "", Position = UDim2.fromOffset(14, 28), Size = UDim2.fromOffset(190, 46), TextSize = T.H2, TextColor3 = C.Gold, ZIndex = 4, Parent = lvBox })
	xpBar = Kit.Bar({ Parent = lvBox, Position = UDim2.fromOffset(210, 22), Size = UDim2.new(1, -230, 0, 40), Color = C.Purple, ZIndex = 4 })
	local pBox = Kit.Well({ Name = "Passive", Position = UDim2.fromOffset(18, 660), Size = UDim2.new(1, -36, 1, -678), ZIndex = 3, Parent = left })
	Kit.Button({ Parent = pBox, Name = "Btn_Race", Text = "Race", Icon = "Crest", IconSize = 20, Style = "Purple", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(130, 40), TextSize = T.Small, ZIndex = 5, OnClick = function()
		ctx.App.Go("Races")
	end })
	passiveL = Kit.Label({ Text = "", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -170, 0, 30), TextSize = T.Body, TextColor3 = C.Gold, ZIndex = 4, Parent = pBox })
	passiveDesc = Kit.Label({ Text = "", Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 56), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = pBox })
	awakenList = Kit.Label({ Text = "", Position = UDim2.fromOffset(14, 98), Size = UDim2.new(1, -28, 1, -104), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, RichText = true, ZIndex = 4, Parent = pBox })

	-- RIGHT: stats
	local _, stats = Kit.Section({ Parent = frame, Name = "Stats", Title = "Stats", Icon = "Star", Position = UDim2.fromOffset(808, 22), Size = UDim2.new(1, -836, 0, 560), ZIndex = 3 })
	pointsL = Kit.Label({ Name = "Points", Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, -44), Size = UDim2.fromOffset(420, 40), TextSize = T.Body, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = stats })
	local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 1, -96), ZIndex = 3, Parent = stats })
	Kit.List(list, 8)
	statRows = {}
	for i, k in ipairs(Config.StatOrder) do
		statRows[k] = statRow(list, k, i)
	end
	ratingL = Kit.Label({ Name = "Rating", Text = "", Position = UDim2.new(0, 16, 1, -74), Size = UDim2.fromOffset(500, 60), TextSize = T.H3, TextColor3 = C.Orange, ZIndex = 4, Parent = stats })
	respecBtn = Kit.Button({ Parent = stats, Name = "Btn_Respec", Text = "Reset stats", Style = "Red", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.fromOffset(330, 58), TextSize = T.Small, ZIndex = 4, OnClick = function()
		local d = data
		local cost = d and d.RespecCost or 0
		Kit.Confirm("Reset stats?", "Refund every stat point you spent." .. (cost > 0 and ("\nCost: " .. cost .. " Gold") or "\nFree until level " .. Config.RespecFreeUntil .. "."), "Reset", function()
			ctx.Store.Send("Respec")
		end, "Red")
	end })

	-- RIGHT BOTTOM: derived numbers + gear
	local _, combat = Kit.Section({ Parent = frame, Name = "Combat", Title = "Combat", Icon = "Swords", Position = UDim2.fromOffset(808, 600), Size = UDim2.new(0.5, -420, 1, -622), ZIndex = 3 })
	local dl = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 1, -20), ZIndex = 3, Parent = combat })
	Kit.List(dl, 6)
	derivedRows = {}
	for i, it in ipairs({ { "HP", "Potion" }, { "Energy", "Bolt" }, { "Run speed", "Wing" }, { "Attack speed", "Fist" } }) do
		local r = Kit.Well({ Size = UDim2.new(1, 0, 0, 52), LayoutOrder = i, ZIndex = 3, Parent = dl })
		Icons.Draw(r, it[2], { Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(30, 30), ZIndex = 4 })
		Kit.Label({ Text = string.upper(it[1]), Position = UDim2.fromOffset(50, 0), Size = UDim2.fromOffset(220, 52), TextSize = T.Small, ZIndex = 4, Parent = r })
		derivedRows[it[1]] = Kit.Label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(160, 52), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = r })
	end
	local _, gear = Kit.Section({ Parent = frame, Name = "Gear", Title = "Gear", Icon = "Shield", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 600), Size = UDim2.new(0.5, -436, 1, -622), ZIndex = 3 })
	local gl = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 1, -20), ZIndex = 3, Parent = gear })
	Kit.List(gl, 6)
	gearSlots = {}
	for i, slot in ipairs(Content.Slots) do
		local b = Kit.new("TextButton", { Name = "Gear_" .. slot, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Inset, Size = UDim2.new(1, 0, 0, 42), LayoutOrder = i, ZIndex = 3, Parent = gl })
		Kit.Stroke(b, C.Line, 2)
		local icon = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(32, 32), ZIndex = 4, Parent = b })
		local label = Kit.Label({ Text = "", Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -56, 1, 0), TextSize = T.Tiny, ZIndex = 4, Parent = b })
		b.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			ctx.App.Go("Inventory", { Slot = slot })
		end)
		gearSlots[slot] = { button = b, icon = icon, label = label }
	end
end

function Screen.Refresh(d)
	data = d
	if not view then
		return
	end
	buildForms(d)
	local eff = effFor(d, stage)
	view:Set(d.Look, d.Race, stage)
	local race = Config.Races[d.Race] or {}
	lvlL.Text = d.Level .. "/" .. Config.MaxLevel
	xpBar:Set((d.XP or 0) / math.max(1, d.XPNext or 1), Kit.Fmt(d.XP) .. " / " .. Kit.Fmt(d.XPNext) .. " XP")
	passiveL.Text = "PASSIVE: " .. string.upper(race.Passive or "")
	passiveDesc.Text = string.upper(race.PassiveDesc or "")
	local aw = {}
	for i, need in ipairs(Config.AwakeningLevels) do
		local a = Config.Awakenings[d.Race] and Config.Awakenings[d.Race][i]
		if a then
			local got = d.Awakened and d.Awakened[tostring(need)]
			table.insert(aw, (got and '<font color="#50E696">' or '<font color="#7468A8">') .. "AWAKENING " .. i .. " (POT " .. need .. "): " .. string.upper(got and (a.Name .. " - " .. a.Desc) or "???") .. "</font>")
		end
	end
	awakenList.Text = table.concat(aw, "\n")
	local pts = d.StatPoints or 0
	pointsL.Text = pts > 0 and ("POINTS TO SPEND: " .. pts) or "NO POINTS - LEVEL UP FOR MORE"
	pointsL.TextColor3 = pts > 0 and C.Gold or C.Sub
	for k, row in pairs(statRows) do
		row.value.Text = tostring(eff[k] or 0)
		local cost = (k == "POT") and 2 or 1
		row.plus1:SetDisabled(pts < cost, "+1")
		row.plus5:SetDisabled(pts < cost * 5, "+5")
	end
	ratingL.Text = "COMBAT RATING " .. Kit.Fmt(Config.PowerLevel(eff, d.Level))
	local spent = 0
	for _, v in pairs(d.Invested or {}) do
		spent += v
	end
	respecBtn:SetDisabled(spent == 0, "Nothing to reset")
	respecBtn:SetText("Reset stats" .. ((d.RespecCost or 0) > 0 and (" (" .. Kit.Fmt(d.RespecCost) .. "g)") or " (free)"))
	derivedRows["HP"].Text = Kit.Fmt(Config.MaxHP(eff, d.Level))
	derivedRows["Energy"].Text = Kit.Fmt(Config.MaxEnergy(eff))
	derivedRows["Run speed"].Text = string.format("%.1f", Config.WalkSpeed(eff))
	derivedRows["Attack speed"].Text = string.format("x%.2f", Config.AttackSpeed(eff))
	for slot, g in pairs(gearSlots) do
		Kit.Clear(g.icon)
		local key = d.Gear and d.Gear[slot]
		local entry = key and d.Inventory and d.Inventory[key]
		local item = entry and Content.Items[entry.Id]
		if item then
			Icons.Draw(g.icon, item.Icon, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
			g.label.Text = string.upper(item.Name)
			g.label.TextColor3 = Theme.RarityColor(item.Rarity)
		else
			Icons.Draw(g.icon, "Plus", { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, C.Dim)
			g.label.Text = string.upper(slot) .. ": EMPTY - CLICK TO EQUIP"
			g.label.TextColor3 = C.Dim
		end
	end
end

return Screen
