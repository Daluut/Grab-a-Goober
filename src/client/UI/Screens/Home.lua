--[[
	SCREEN: HOME
	Asymmetric layout over the living menu scene (UI.MenuScene):
	  left    who you are: name, level, race, XP, combat rating, gold, gems
	          then the activity menu: ENTER WORLD, MULTIPLAYER, RAID BOSSES, PVP ARENA, TRAINING
	  bottom  UPDATES & EVENTS: daily reward, today's featured activity, latest news
	  right   your fighter, animated, standing on the terrace (no card around it)
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T, new
local root, view, nameL, lvlL, raceL, raceIcon, powerL, formL, goldL, gemL, xpBar, pointsBtn
local dailyPips, claimBtn, streakL, featuredHolder, featured
local leftScale, figure, tag, rows
local shown = {}

local COL_X, COL_W = 72, 600
local STRIP_H = 168

local function px(props)
	local l = Kit.Label(props)
	l.TextStrokeTransparency = 1
	Theme.Heading(l)
	return l
end

-- pixel heading with a hard drop shadow
local function heading(parent, props, shadow)
	local holder = new("Frame", { Name = props.Name or "Heading", BackgroundTransparency = 1, Position = props.Position, Size = props.Size, ZIndex = props.ZIndex, Parent = parent })
	px({ Name = "Shadow", Text = props.Text or "", Position = UDim2.fromOffset(3, 3), Size = UDim2.fromScale(1, 1), TextSize = props.TextSize, TextColor3 = shadow or C.Shadow, TextWrapped = false, ZIndex = props.ZIndex, Parent = holder })
	px({ Name = "Face", Text = props.Text or "", Size = UDim2.fromScale(1, 1), TextSize = props.TextSize, TextColor3 = props.TextColor3 or C.Text, TextWrapped = false, ZIndex = props.ZIndex + 1, Parent = holder })
	return holder
end

local function setHeading(h, text)
	h.Face.Text = text
	h.Shadow.Text = text
end

-- a dark pixel plate: flat fill, 2px black outline, 2px lit top edge
local function plate(parent, props)
	local f = new("Frame", { BackgroundColor3 = props.Color or C.Panel, BackgroundTransparency = props.Transparency or 0.08, BorderSizePixel = 0, Name = props.Name, Position = props.Position or UDim2.new(), Size = props.Size, AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, ZIndex = props.ZIndex, Parent = parent })
	Kit.Stroke(f, C.Line, 2)
	new("Frame", { Name = "TopLight", BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Raised, ZIndex = props.ZIndex, Parent = f })
	return f
end

local function chip(parent, name, icon, color, x, w)
	local f = plate(parent, { Name = name, Color = C.Inset, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, 40), ZIndex = 4 })
	Icons.Draw(f, icon, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(24, 24), ZIndex = 5 })
	return px({ Name = "Value", Text = "0", Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -46, 1, 0), TextSize = 12, TextColor3 = color, TextWrapped = false, ZIndex = 5, Parent = f })
end

-- an activity row: accent bar, icon slot, title + subtitle, chevron. Hover slides it right.
local function activity(parent, i, it)
	local id, title, sub, icon, accent, onClick = it[1], it[2], it[3], it[4], it[5], it[6]
	local btn = new("TextButton", { Name = "Btn_" .. id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Selectable = true, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 76), ZIndex = 4, Parent = parent })
	local body = plate(btn, { Name = "Body", Color = C.Panel, Transparency = 0.12, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local bar = new("Frame", { Name = "Accent", BorderSizePixel = 0, Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = accent, ZIndex = 5, Parent = body })
	local slot = new("Frame", { Name = "IconSlot", BorderSizePixel = 0, BackgroundColor3 = C.Inset, Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(56, 56), ZIndex = 5, Parent = body })
	Kit.Stroke(slot, C.Line, 2)
	Icons.Draw(slot, icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(36, 36), ZIndex = 6 })
	local titleL = px({ Name = "Title", Text = title, Position = UDim2.fromOffset(90, 16), Size = UDim2.new(1, -150, 0, 18), TextSize = 14, TextColor3 = C.Text, TextWrapped = false, ZIndex = 5, Parent = body })
	Kit.Label({ Name = "Sub", Text = string.upper(sub), Position = UDim2.fromOffset(90, 40), Size = UDim2.new(1, -150, 0, 22), TextSize = T.Small, TextColor3 = C.Sub, TextStrokeTransparency = 1, TextWrapped = false, ZIndex = 5, Parent = body })
	local chev = px({ Name = "Chevron", Text = ">", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), Size = UDim2.fromOffset(20, 20), TextSize = 16, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = body })
	local hovered = false
	local function paint()
		body.BackgroundColor3 = hovered and C.Panel2 or C.Panel
		bar.BackgroundColor3 = hovered and C.Cyan or accent
		chev.TextColor3 = hovered and C.Cyan or C.Dim
		titleL.TextColor3 = hovered and C.Cyan or C.Text
		Kit.Tween(body, 0.1, { Position = UDim2.fromOffset(hovered and 12 or 0, 0) })
	end
	local function enter()
		hovered = true
		ctx.Audio.Play("Hover", 0.15)
		paint()
	end
	local function leave()
		hovered = false
		paint()
	end
	btn.MouseEnter:Connect(enter)
	btn.MouseLeave:Connect(leave)
	btn.SelectionGained:Connect(enter)
	btn.SelectionLost:Connect(leave)
	btn.MouseButton1Down:Connect(function()
		body.Position = UDim2.fromOffset(hovered and 14 or 2, 2)
	end)
	btn.Activated:Connect(function()
		ctx.Audio.Play("Click", 0.5)
		task.delay(0.06, paint)
		onClick()
	end)
	ctx.App.Register("Home:" .. id, btn)
	return btn
end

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

-- the fighter stands on the scene's ground line, which is a fraction of the WHOLE screen height,
-- while this frame starts under the nav bar: y = g*H - top = g*frameH - (1-g)*top
local function placeFigure()
	local top = ctx.App.ContentTop and ctx.App.ContentTop() or 0
	local g = Config.UIArt.Ground
	figure.Position = UDim2.new(0.73, 0, g, -(1 - g) * top + 6)
	tag.Position = UDim2.new(0.73, 0, g, -(1 - g) * top + 16)
	-- shrink the left column on short screens (phones) so it never runs into the updates strip
	local gui = root:FindFirstAncestorWhichIsA("ScreenGui")
	local scale = gui and gui:FindFirstChildOfClass("UIScale")
	local cam = workspace.CurrentCamera
	if scale and cam and typeof(cam.ViewportSize) == "Vector2" and scale.Scale > 0 then
		local h = cam.ViewportSize.Y / scale.Scale - top
		leftScale.Scale = math.clamp((h - STRIP_H - 64) / 700, 0.6, 1)
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T, new = Theme.C, Theme.T, Kit.new
	root = frame

	-- RIGHT: the fighter on the terrace (built first so the left column draws over it on narrow screens)
	figure = new("Frame", { Name = "HomeFigure", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.new(0.26, 0, 0.7, 0), ZIndex = 2, Parent = frame })
	new("Frame", { Name = "Shadow", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(0.32, 0, 0, 8), BackgroundColor3 = C.Line, BackgroundTransparency = 0.45, ZIndex = 2, Parent = figure })
	view = ctx.CharacterView.new(figure, { Name = "HomeFighter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1.04), Size = UDim2.fromScale(1, 1), ZIndex = 3, Pedestal = false, Particles = false })
	tag = new("Frame", { Name = "FormTag", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(364, 48), ZIndex = 4, Parent = frame })
	local formPlate = plate(tag, { Name = "Plate", Color = C.Inset, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(170, 40), ZIndex = 4 })
	formL = px({ Name = "Form", Text = "", Size = UDim2.fromScale(1, 1), TextSize = 10, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, ZIndex = 5, Parent = formPlate })
	pointsBtn = Kit.Button({ Parent = tag, Name = "Btn_Points", Text = "Stats", Style = "Dark", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(180, 44), TextSize = T.Small, ZIndex = 4, OnClick = function()
		ctx.App.Go("Character")
	end })

	-- LEFT: identity, then activities
	local leftCol = new("Frame", { Name = "Left", BackgroundTransparency = 1, Position = UDim2.fromOffset(COL_X, 20), Size = UDim2.fromOffset(COL_W, 700), ZIndex = 4, Parent = frame })
	leftScale = new("UIScale", { Parent = leftCol })
	local welcome = new("Frame", { Name = "Welcome", BackgroundTransparency = 1, Size = UDim2.fromOffset(COL_W, 14), ZIndex = 4, Parent = leftCol })
	new("Frame", { BorderSizePixel = 0, Position = UDim2.fromOffset(0, 3), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.Cyan, ZIndex = 4, Parent = welcome })
	px({ Text = "WELCOME BACK, FIGHTER", Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0), TextSize = 10, TextColor3 = C.Sub, TextWrapped = false, ZIndex = 4, Parent = welcome })
	nameL = heading(leftCol, { Name = "FighterName", Text = "", Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(COL_W, 40), TextSize = 32, ZIndex = 4 }, C.Shadow)
	-- level badge + race
	local lvl = new("Frame", { Name = "LevelBadge", BorderSizePixel = 0, BackgroundColor3 = C.GoldD, Position = UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(112, 30), ZIndex = 4, Parent = leftCol })
	Kit.Stroke(lvl, C.Line, 2)
	new("Frame", { BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Gold, ZIndex = 4, Parent = lvl })
	lvlL = px({ Name = "Level", Text = "", Size = UDim2.fromScale(1, 1), TextSize = 12, TextColor3 = C.Text, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, ZIndex = 5, Parent = lvl })
	raceIcon = new("Frame", { Name = "RaceIcon", BackgroundTransparency = 1, Position = UDim2.fromOffset(126, 83), Size = UDim2.fromOffset(24, 24), ZIndex = 4, Parent = leftCol })
	raceL = px({ Name = "Race", Text = "", Position = UDim2.fromOffset(160, 80), Size = UDim2.new(1, -160, 0, 30), TextSize = 12, TextWrapped = false, ZIndex = 4, Parent = leftCol })
	xpBar = Kit.Bar({ Parent = leftCol, Name = "XPBar", Position = UDim2.fromOffset(0, 124), Size = UDim2.fromOffset(COL_W, 28), Color = C.Purple, TextSize = T.Tiny, ZIndex = 4 })
	local chips = new("Frame", { Name = "Stats", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 166), Size = UDim2.fromOffset(COL_W, 40), ZIndex = 4, Parent = leftCol })
	powerL = chip(chips, "Rating", "Flame", C.Orange, 0, 216)
	goldL = chip(chips, "Gold", "Gold", C.Gold, 228, 180)
	gemL = chip(chips, "Gems", "Gem", C.Cyan, 420, 180)
	Kit.Tooltip(powerL.Parent, "COMBAT RATING sums your effective stats, level and race. Raise it by levelling, training and gear.")
	-- pixel divider: a dashed line
	local div = new("Frame", { Name = "Divider", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 226), Size = UDim2.fromOffset(COL_W, 2), ZIndex = 4, Parent = leftCol })
	for i = 0, COL_W / 12 - 1 do
		new("Frame", { BorderSizePixel = 0, Position = UDim2.fromOffset(i * 12, 0), Size = UDim2.fromOffset(6, 2), BackgroundColor3 = C.Frame, ZIndex = 4, Parent = div })
	end
	px({ Name = "ActivitiesTitle", Text = "ACTIVITIES", Position = UDim2.fromOffset(0, 244), Size = UDim2.fromOffset(COL_W, 12), TextSize = 10, TextColor3 = C.Dim, TextWrapped = false, ZIndex = 4, Parent = leftCol })
	local list = new("Frame", { Name = "Activities", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 268), Size = UDim2.fromOffset(COL_W, 430), ZIndex = 4, Parent = leftCol })
	Kit.List(list, 8)
	rows = {}
	local items = {
		{ "EnterWorld", "ENTER WORLD", "Pick a world and fight", "Map", C.Green, function() ctx.Worlds.Open(ctx) end },
		{ "Multiplayer", "MULTIPLAYER", "Party up with friends", "Group", C.Blue, function() ctx.App.Go("Multiplayer") end },
		{ "Raids", "RAID BOSSES", "Team up against rift bosses", "Skull", C.Purple, function() ctx.App.Go("Raids") end },
		{ "PvP", "PVP ARENA", "Duel other fighters", "Swords", C.Red, function() ctx.App.Go("PvP") end },
		{ "Training", "TRAINING", "Raise your stats at the stations", "Dumbbell", C.Orange, function() ctx.Flow.Training() end },
	}
	for i, it in ipairs(items) do
		rows[i] = activity(list, i, it)
	end

	-- BOTTOM: updates & events
	local strip = new("Frame", { Name = "Updates", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, COL_X, 1, -24), Size = UDim2.fromOffset(960, STRIP_H), ZIndex = 4, Parent = frame })
	px({ Name = "Title", Text = "UPDATES & EVENTS", Size = UDim2.fromOffset(400, 12), TextSize = 10, TextColor3 = C.Dim, TextWrapped = false, ZIndex = 4, Parent = strip })
	local cards = new("Frame", { Name = "Cards", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 1, -22), ZIndex = 4, Parent = strip })
	Kit.List(cards, 12, true)
	-- daily reward
	local daily = plate(cards, { Name = "Daily", LayoutOrder = 1, Size = UDim2.fromOffset(312, STRIP_H - 22), ZIndex = 4 })
	Icons.Draw(daily, "Gift", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(24, 24), ZIndex = 5 })
	px({ Text = "DAILY REWARD", Position = UDim2.fromOffset(46, 18), Size = UDim2.fromOffset(240, 14), TextSize = 10, TextColor3 = C.Gold, TextWrapped = false, ZIndex = 5, Parent = daily })
	local pips = new("Frame", { Name = "Days", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 48), Size = UDim2.fromOffset(284, 20), ZIndex = 5, Parent = daily })
	Kit.List(pips, 6, true)
	dailyPips = {}
	for i, r in ipairs(Config.DailyRewards) do
		local p = new("Frame", { Name = "Day" .. i, BorderSizePixel = 0, BackgroundColor3 = C.Inset, LayoutOrder = i, Size = UDim2.fromOffset(34, 20), ZIndex = 5, Parent = pips })
		Kit.Stroke(p, C.Line, 2)
		Kit.Tooltip(p, function()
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
		dailyPips[i] = p
	end
	streakL = Kit.Label({ Name = "Streak", Text = "", Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(284, 20), TextSize = T.Tiny, TextColor3 = C.Sub, TextStrokeTransparency = 1, ZIndex = 5, Parent = daily })
	claimBtn = Kit.Button({ Parent = daily, Name = "Btn_ClaimDaily", Text = "Claim", Style = "Green", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.new(1, -28, 0, 40), TextSize = T.Small, ZIndex = 5, OnClick = function()
		ctx.Store.Send("ClaimDaily")
	end })
	-- featured today
	featuredHolder = plate(cards, { Name = "Featured", LayoutOrder = 2, Size = UDim2.fromOffset(312, STRIP_H - 22), ZIndex = 4 })
	-- latest news
	local n = Content.News[1]
	local news = plate(cards, { Name = "News", LayoutOrder = 3, Size = UDim2.fromOffset(312, STRIP_H - 22), ZIndex = 4 })
	new("Frame", { BorderSizePixel = 0, Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = n.Color, ZIndex = 5, Parent = news })
	Icons.Draw(news, "Scroll", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(24, 24), ZIndex = 5 })
	px({ Text = n.Tag, Position = UDim2.fromOffset(46, 18), Size = UDim2.fromOffset(240, 14), TextSize = 10, TextColor3 = n.Color, TextWrapped = false, ZIndex = 5, Parent = news })
	px({ Name = "NewsTitle", Text = string.upper(n.Title), Position = UDim2.fromOffset(14, 48), Size = UDim2.fromOffset(284, 14), TextSize = 10, TextWrapped = false, ZIndex = 5, Parent = news })
	Kit.Label({ Text = n.Body, Position = UDim2.fromOffset(14, 70), Size = UDim2.new(1, -28, 1, -78), TextSize = T.Tiny, TextColor3 = C.Sub, TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5, Parent = news })

	placeFigure()
	local gui = frame:FindFirstAncestorWhichIsA("ScreenGui")
	if gui then
		gui:GetAttributeChangedSignal("SafeTop"):Connect(placeFigure)
	end

	ctx.Store.On("DailyClaimed", function(index, reward)
		local got = {}
		if reward.Gold then
			table.insert(got, { Icon = "Gold", Text = "+" .. reward.Gold, Color = C.Gold })
		end
		if reward.Gems then
			table.insert(got, { Icon = "Gem", Text = "+" .. reward.Gems, Color = C.Cyan })
		end
		if reward.RaceSpins then
			table.insert(got, { Icon = "Dice", Text = "+" .. reward.RaceSpins, Color = C.Purple })
		end
		ctx.Overlays.Reward("Day " .. tostring(index) .. " reward!", got, "Come back tomorrow to keep your streak going.", "Nice!")
	end)
end

local function buildFeatured()
	local f = featuredToday()
	if featured == f then
		return
	end
	featured = f
	for _, ch in ipairs(featuredHolder:GetChildren()) do
		if ch.Name ~= "TopLight" and not ch:IsA("UIStroke") then
			ch:Destroy()
		end
	end
	Icons.Draw(featuredHolder, f.Icon, { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(24, 24), ZIndex = 5 })
	px({ Text = "FEATURED TODAY", Position = UDim2.fromOffset(46, 18), Size = UDim2.fromOffset(240, 14), TextSize = 10, TextColor3 = C.Orange, TextWrapped = false, ZIndex = 5, Parent = featuredHolder })
	px({ Name = "FeaturedName", Text = string.upper(f.Name), Position = UDim2.fromOffset(14, 48), Size = UDim2.fromOffset(284, 14), TextSize = 10, TextWrapped = false, ZIndex = 5, Parent = featuredHolder })
	Kit.Label({ Text = f.Desc, Position = UDim2.fromOffset(14, 68), Size = UDim2.fromOffset(284, 22), TextSize = T.Tiny, TextColor3 = C.Sub, TextStrokeTransparency = 1, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5, Parent = featuredHolder })
	Kit.Button({ Parent = featuredHolder, Name = "Btn_Featured", Text = "Go", Style = "Gold", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.new(1, -28, 0, 40), TextSize = T.Small, ZIndex = 5, OnClick = function()
		runAction(f.Action)
	end })
end

-- slide the activity rows in one after another
function Screen.OnShow()
	if not rows then
		return
	end
	placeFigure()
	for i, r in ipairs(rows) do
		local body = r:FindFirstChild("Body")
		if body then
			body.Position = UDim2.fromOffset(-40, 0)
			task.delay(0.03 * i, function()
				Kit.Tween(body, 0.18, { Position = UDim2.fromOffset(0, 0) })
			end)
		end
	end
end

function Screen.Refresh(d)
	if not view then
		return
	end
	local race = Config.Races[d.Race] or {}
	view:Set(d.Look, d.Race, d.Transform or 0)
	setHeading(nameL, string.upper(d.Name or ""))
	lvlL.Text = "LV " .. d.Level
	Kit.Clear(raceIcon)
	Icons.Draw(raceIcon, race.Symbol or "Crest", { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local rank = Config.RaceRank and Config.RaceRank(d.Level) and race.Ranks and race.Ranks[Config.RaceRank(d.Level)]
	raceL.Text = string.upper((race.Name or "?") .. "  " .. (rank or race.Rarity or ""))
	raceL.TextColor3 = Theme.RarityColor(race.Rarity)
	powerL.Text = Kit.Fmt(d.Power or 0)
	local tr = (d.Transform or 0) > 0 and Config.Transformations[d.Race] and Config.Transformations[d.Race][d.Transform]
	formL.Text = string.upper(tr and tr.Name or "Base") .. " FORM"
	local to = d.Gold or 0
	if shown.gold and shown.gold ~= to then -- count up to the new amount
		local from = shown.gold
		task.spawn(function()
			for k = 1, 8 do
				if shown.gold ~= to then
					return
				end
				goldL.Text = Kit.Fmt(math.floor(from + (to - from) * k / 8))
				task.wait(0.03)
			end
		end)
	else
		goldL.Text = Kit.Fmt(to)
	end
	shown.gold = to
	gemL.Text = Kit.Fmt(d.Gems or 0)
	xpBar:Set((d.XP or 0) / math.max(1, d.XPNext or 1), Kit.Fmt(d.XP) .. " / " .. Kit.Fmt(d.XPNext) .. " XP", true)
	pointsBtn:SetText((d.StatPoints or 0) > 0 and ("+" .. d.StatPoints .. " points") or "Stats")
	pointsBtn:SetStyle((d.StatPoints or 0) > 0 and "Gold" or "Dark")
	-- daily
	local daily = d.Daily or { CanClaim = false, Streak = 0, Next = 1 }
	local doneCount = daily.Streak % #dailyPips
	if doneCount == 0 and daily.Streak > 0 and not daily.CanClaim then
		doneCount = #dailyPips
	end
	for i, p in ipairs(dailyPips) do
		local isNext = daily.CanClaim and i == daily.Next
		p.BackgroundColor3 = isNext and C.Gold or (i <= doneCount and C.Green or C.Inset)
	end
	streakL.Text = "STREAK " .. daily.Streak .. (daily.Streak == 1 and " DAY" or " DAYS") .. (daily.CanClaim and " - READY!" or " - BACK TOMORROW")
	claimBtn:SetDisabled(not daily.CanClaim, "Claimed")
	buildFeatured()
end

return Screen
