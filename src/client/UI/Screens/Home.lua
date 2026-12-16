--[[
	SCREEN: HOME
	Left: activities (Enter World, Multiplayer, Raid Bosses, PvP Arena, Training) + today's featured activity.
	Centre-right: your fighter on a pedestal with name, level, race, combat rating, form, currency and XP.
	Right: daily rewards (7-day streak) and the updates feed.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local view, nameL, lvlL, raceL, raceIcon, powerL, formL, goldL, gemL, xpBar, pointsBtn
local dailyCells, claimBtn, streakL
local featured, featuredHolder

local function featuredToday()
	local day = math.floor(os.time() / 86400)
	return Content.Featured[(day % #Content.Featured) + 1]
end

local function runAction(action)
	if action == "Training" then
		ctx.Flow.Training()
	elseif action == "PvP" then
		ctx.App.Go("PvP")
	elseif action == "Raids" then
		ctx.App.Go("Raids")
	elseif type(action) == "string" and action:sub(1, 6) == "World:" then
		ctx.Worlds.Open(ctx, action:sub(7))
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new

	-- LEFT: activities
	local _, acts = Kit.Section({ Parent = frame, Name = "Activities", Title = "Activities", Icon = "Play", Position = UDim2.fromOffset(28, 22), Size = UDim2.fromOffset(440, 560), ZIndex = 3 })
	local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 1, -26), ZIndex = 3, Parent = acts })
	Kit.List(list, 14)
	local items = {
		{ "Enter World", "Green", "Map", function() ctx.Worlds.Open(ctx) end, "EnterWorld" },
		{ "Multiplayer", "Blue", "Group", function() ctx.App.Go("Multiplayer") end, "Multiplayer" },
		{ "Raid Bosses", "Purple", "Skull", function() ctx.App.Go("Raids") end, "Raids" },
		{ "PvP Arena", "Red", "Swords", function() ctx.App.Go("PvP") end, "PvP" },
		{ "Training", "Cyan", "Dumbbell", function() ctx.Flow.Training() end, "Training" },
		{ "Shop", "Gold", "Gold", function() ctx.App.Go("Shop") end, "Shop" },
	}
	for i, it in ipairs(items) do
		local b = Kit.Button({ Parent = list, Name = "Btn_" .. it[5], Text = it[1], Style = it[2], Icon = it[3], Size = UDim2.new(1, 0, 0, 72), TextSize = T.H3, LayoutOrder = i, ZIndex = 3, OnClick = it[4] })
		ctx.App.Register("Home:" .. it[5], b.Instance)
	end

	-- LEFT BOTTOM: featured activity
	local _, feat = Kit.Section({ Parent = frame, Name = "Featured", Title = "Featured today", Icon = "Star", Position = UDim2.fromOffset(28, 600), Size = UDim2.new(0, 440, 1, -622), ZIndex = 3, StripColor = Color3.fromRGB(70, 40, 20) })
	featuredHolder = feat

	-- CENTRE: the fighter
	view = ctx.CharacterView.new(frame, { Name = "HomeFighter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 70, 1, -235), Size = UDim2.fromOffset(470, 610), ZIndex = 3, ParticleCount = 20 })
	local _, info = Kit.Panel({ Parent = frame, Name = "FighterInfo", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 70, 1, -22), Size = UDim2.fromOffset(780, 206), ZIndex = 3 })
	nameL = Kit.Label({ Name = "FighterName", Text = "", Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(470, 46), TextSize = T.H1, TextStrokeTransparency = 0, TextWrapped = false, ZIndex = 4, Parent = info })
	lvlL = Kit.Label({ Name = "Level", Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 10), Size = UDim2.fromOffset(260, 46), TextSize = T.H2, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = info })
	raceIcon = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 62), Size = UDim2.fromOffset(30, 30), ZIndex = 4, Parent = info })
	raceL = Kit.Label({ Name = "Race", Text = "", Position = UDim2.fromOffset(58, 60), Size = UDim2.fromOffset(330, 34), TextSize = T.Body, ZIndex = 4, Parent = info })
	formL = Kit.Label({ Name = "Form", Text = "", Position = UDim2.fromOffset(390, 60), Size = UDim2.fromOffset(360, 34), TextSize = T.Small, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = info })
	Icons.Draw(info, "Flame", { Position = UDim2.fromOffset(20, 102), Size = UDim2.fromOffset(30, 30), ZIndex = 4 })
	powerL = Kit.Label({ Name = "Power", Text = "", Position = UDim2.fromOffset(58, 100), Size = UDim2.fromOffset(260, 34), TextSize = T.Body, TextColor3 = C.Orange, ZIndex = 4, Parent = info })
	Kit.Tooltip(powerL, "COMBAT RATING sums your effective stats, level and race. Raise it by levelling, training and gear.")
	Icons.Draw(info, "Gold", { Position = UDim2.fromOffset(330, 102), Size = UDim2.fromOffset(30, 30), ZIndex = 4 })
	goldL = Kit.Label({ Text = "", Position = UDim2.fromOffset(366, 100), Size = UDim2.fromOffset(170, 34), TextSize = T.Body, TextColor3 = C.Gold, ZIndex = 4, Parent = info })
	Icons.Draw(info, "Gem", { Position = UDim2.fromOffset(540, 102), Size = UDim2.fromOffset(30, 30), ZIndex = 4 })
	gemL = Kit.Label({ Text = "", Position = UDim2.fromOffset(576, 100), Size = UDim2.fromOffset(180, 34), TextSize = T.Body, TextColor3 = C.Cyan, ZIndex = 4, Parent = info })
	xpBar = Kit.Bar({ Parent = info, Name = "XPBar", Position = UDim2.fromOffset(20, 146), Size = UDim2.new(1, -250, 0, 38), Color = C.Purple, ZIndex = 4 })
	pointsBtn = Kit.Button({ Parent = info, Name = "Btn_Points", Text = "Stats", Style = "Gold", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 140), Size = UDim2.fromOffset(200, 50), TextSize = T.Small, ZIndex = 4, OnClick = function()
		ctx.App.Go("Character")
	end })

	-- RIGHT: daily rewards
	local _, daily = Kit.Section({ Parent = frame, Name = "Daily", Title = "Daily rewards", Icon = "Gift", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.fromOffset(520, 330), ZIndex = 3 })
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 150), ZIndex = 3, Parent = daily })
	Kit.List(row, 6, true)
	dailyCells = {}
	for i, r in ipairs(Config.DailyRewards) do
		local cell = Kit.Well({ Name = "Day" .. i, Size = UDim2.fromOffset(64, 146), LayoutOrder = i, ZIndex = 3, Parent = row })
		Kit.Label({ Text = "DAY " .. i, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 4), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = cell })
		local icon = (r.RaceSpins and "Dice") or (r.Gems and "Gem") or "Gold"
		Icons.Draw(cell, icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(40, 40), ZIndex = 4 })
		local amount = r.RaceSpins and ("+" .. r.RaceSpins .. " ROLL") or (r.Gems and ("+" .. r.Gems)) or ("+" .. r.Gold)
		Kit.Label({ Text = amount, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 24), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = r.Gems and C.Cyan or C.Gold, ZIndex = 4, Parent = cell })
		local check = Icons.Draw(cell, "Check", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(28, 28), Visible = false, ZIndex = 5 })
		Kit.Tooltip(cell, function()
			local parts = {}
			if r.Gold then
				table.insert(parts, r.Gold .. " Gold")
			end
			if r.Gems then
				table.insert(parts, r.Gems .. " Rift Gems")
			end
			if r.RaceSpins then
				table.insert(parts, r.RaceSpins .. " Race Roll")
			end
			return "<b>DAY " .. i .. "</b>\n" .. table.concat(parts, " + ")
		end)
		dailyCells[i] = { frame = cell, check = check }
	end
	streakL = Kit.Label({ Text = "", Position = UDim2.fromOffset(16, 172), Size = UDim2.new(1, -32, 0, 30), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 3, Parent = daily })
	claimBtn = Kit.Button({ Parent = daily, Name = "Btn_ClaimDaily", Text = "Claim", Style = "Green", Icon = "Gift", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -28, 0, 64), ZIndex = 3, OnClick = function()
		ctx.Store.Send("ClaimDaily")
	end })

	-- RIGHT: updates feed
	local _, news = Kit.Section({ Parent = frame, Name = "Updates", Title = "Updates", Icon = "Scroll", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 370), Size = UDim2.new(0, 520, 1, -392), ZIndex = 3 })
	local feed = Kit.Scroll({ Parent = news, Padding = 10, ZIndex = 3 })
	for i, n in ipairs(Content.News) do
		local card = Kit.Well({ Name = "News" .. i, Size = UDim2.new(1, -16, 0, 112), LayoutOrder = i, ZIndex = 3, Parent = feed })
		new("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = n.Color, ZIndex = 4, Parent = card })
		Kit.Label({ Text = n.Tag, Position = UDim2.fromOffset(18, 6), Size = UDim2.fromOffset(160, 24), TextSize = T.Tiny, TextColor3 = n.Color, ZIndex = 4, Parent = card })
		Kit.Label({ Text = string.upper(n.Title), Position = UDim2.fromOffset(18, 28), Size = UDim2.new(1, -30, 0, 28), TextSize = T.Body, ZIndex = 4, Parent = card })
		Kit.Label({ Text = string.upper(n.Body), Position = UDim2.fromOffset(18, 58), Size = UDim2.new(1, -30, 0, 50), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = card })
	end

	ctx.Store.On("DailyClaimed", function(index, reward)
		local rows = {}
		if reward.Gold then
			table.insert(rows, { Icon = "Gold", Text = "+" .. reward.Gold, Color = C.Gold })
		end
		if reward.Gems then
			table.insert(rows, { Icon = "Gem", Text = "+" .. reward.Gems, Color = C.Cyan })
		end
		if reward.RaceSpins then
			table.insert(rows, { Icon = "Dice", Text = "+" .. reward.RaceSpins, Color = C.Purple })
		end
		ctx.Overlays.Reward("Day " .. tostring(index) .. " reward!", rows, "Come back tomorrow to keep your streak going.", "Nice!")
	end)
end

local function buildFeatured()
	local f = featuredToday()
	if featured == f then
		return
	end
	featured = f
	Kit.Clear(featuredHolder)
	Icons.Draw(featuredHolder, f.Icon, { Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(56, 56), ZIndex = 4 })
	Kit.Label({ Text = string.upper(f.Name), Position = UDim2.fromOffset(88, 12), Size = UDim2.new(1, -100, 0, 34), TextSize = T.H3, TextColor3 = C.Orange, ZIndex = 4, Parent = featuredHolder })
	Kit.Label({ Text = string.upper(f.Desc), Position = UDim2.fromOffset(18, 80), Size = UDim2.new(1, -36, 0, 120), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = featuredHolder })
	Kit.Button({ Parent = featuredHolder, Name = "Btn_Featured", Text = "Go", Style = "Gold", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -36, 0, 60), ZIndex = 4, OnClick = function()
		runAction(f.Action)
	end })
end

function Screen.Refresh(d)
	if not view then
		return
	end
	local race = Config.Races[d.Race] or {}
	view:Set(d.Look, d.Race, d.Transform or 0)
	nameL.Text = string.upper(d.Name or "")
	lvlL.Text = "LV " .. d.Level .. " / " .. Config.MaxLevel
	Kit.Clear(raceIcon)
	ctx.Icons.Draw(raceIcon, race.Symbol or "Crest", { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	raceL.Text = string.upper((race.Name or "?") .. "  -  " .. (Config.RaceRank and Config.RaceRank(d.Level) and race.Ranks and race.Ranks[Config.RaceRank(d.Level)] or race.Rarity or ""))
	raceL.TextColor3 = Theme.RarityColor(race.Rarity)
	powerL.Text = "RATING " .. Kit.Fmt(d.Power or 0)
	local tr = (d.Transform or 0) > 0 and Config.Transformations[d.Race] and Config.Transformations[d.Race][d.Transform]
	formL.Text = "FORM: " .. string.upper(tr and tr.Name or "Base")
	goldL.Text = Kit.Fmt(d.Gold)
	gemL.Text = Kit.Fmt(d.Gems or 0)
	xpBar:Set((d.XP or 0) / math.max(1, d.XPNext or 1), Kit.Fmt(d.XP) .. " / " .. Kit.Fmt(d.XPNext) .. " XP", true)
	pointsBtn:SetText((d.StatPoints or 0) > 0 and ("+" .. d.StatPoints .. " points") or "Stats")
	pointsBtn:SetStyle((d.StatPoints or 0) > 0 and "Gold" or "Dark")
	-- daily
	local daily = d.Daily or { CanClaim = false, Streak = 0, Next = 1 }
	-- days already claimed in the current 7-day cycle
	local doneCount = daily.Streak % #dailyCells
	if doneCount == 0 and daily.Streak > 0 and not daily.CanClaim then
		doneCount = #dailyCells
	end
	for i, cell in ipairs(dailyCells) do
		local isDone = i <= doneCount
		cell.check.Visible = isDone
		local isNext = daily.CanClaim and i == daily.Next
		cell.frame.BackgroundColor3 = isNext and C.Raised or (isDone and Color3.fromRGB(30, 60, 50) or C.Inset)
		local stroke = cell.frame:FindFirstChildOfClass("UIStroke")
		stroke.Color = isNext and C.Frame or C.Line
	end
	streakL.Text = "STREAK: " .. daily.Streak .. (daily.Streak == 1 and " DAY" or " DAYS") .. (daily.CanClaim and "  -  READY TO CLAIM!" or "  -  COME BACK TOMORROW")
	claimBtn:SetDisabled(not daily.CanClaim, "Claimed today")
	buildFeatured()
end

return Screen
