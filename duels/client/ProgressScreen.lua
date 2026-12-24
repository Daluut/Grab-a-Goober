--[[
	PROGRESS SCREEN  (StarterPlayerScripts.Duels.ProgressScreen)
	Your account level and XP bar, today's three DAILY missions (with REROLL, free once a day), this week's
	WEEKLY missions, the login gift track, and mastery for the fighter you have picked (ALL MASTERY: every fighter). Everything here comes
	from the server (the profile's Prog, Net "Profile"); the only request is Net "Reroll" i.
	Net "Progress" events (level up, mission done, login gift, mastery) are queued as toasts so none is lost.
	ProgressScreen.Build(router, stage, net) -> screen object    ProgressScreen.Apply(prog)
	ProgressScreen.Event(t)    ProgressScreen.Data
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))

local ProgressScreen = { Data = nil }
local C = Kit.C
local P = DuelConfig.Progression
local ui = {}
local MasteryScreen = require(script.Parent:WaitForChild("MasteryScreen"))
local router, net
local queue, showing = {}, false

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.cap(Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) }), 24)
	return b
end

local function bar(parent, name, props)
	local back = Kit.make("Frame", { Name = name, BackgroundColor3 = C.Ink }, parent)
	for k, v in pairs(props) do
		back[k] = v
	end
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, back)
	return back
end

local function setBar(b, into, need)
	b.Fill.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
end

local function missionRow(parent, name, y, accent)
	local row = Kit.make("Frame", { Name = name, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.25) }, parent)
	Kit.make("Frame", { Name = "Accent", BackgroundColor3 = accent or C.Cyan, Size = UDim2.fromScale(0.006, 1) }, row)
	local star = Kit.icon(row, "Star", C.Plum, { Name = "Star", Position = UDim2.fromScale(0.015, 0.18), Size = UDim2.fromScale(0.04, 0.64) })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, star)
	Kit.cap(Kit.text(row, { Name = "Desc", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.065, 0.06), Size = UDim2.fromScale(0.55, 0.44) }), 20)
	Kit.cap(Kit.text(row, { Name = "Reward", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.065, 0.54), Size = UDim2.fromScale(0.55, 0.38) }), 16)
	Kit.cap(Kit.text(row, { Name = "Count", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.62, 0.15), Size = UDim2.fromScale(0.15, 0.4) }), 16)
	bar(row, "Bar", { Position = UDim2.fromScale(0.62, 0.64), Size = UDim2.fromScale(0.15, 0.16) })
	return row
end

local function fillMissions(rows, list, reroll)
	local g = ProgressScreen.Data
	for i, row in ipairs(rows) do
		local e = list and list[i]
		local m = e and Progression.Mission(e.Id)
		row.Visible = m ~= nil
		if m then
			local done = e.N >= m.Goal
			row.Desc.Text = m.Text
			row.Desc.TextColor3 = done and C.Dim or C.Paper
			row.Reward.Text = "+" .. m.Coins .. " COINS   +" .. m.Xp .. " XP"
			row.Count.Text = done and "DONE" or (e.N .. " / " .. m.Goal)
			row.Count.TextColor3 = done and C.Gold or C.Paper
			Kit.tint(row.Star, done and C.Gold or C.Plum)
			setBar(row.Bar, e.N, m.Goal)
			if reroll then
				reroll[i].Visible = not done and g.Rerolls > 0
			end
		elseif reroll then
			reroll[i].Visible = false
		end
	end
end

local function refresh()
	local g = ProgressScreen.Data
	if not (g and ui.Level) then
		return
	end
	local level, into, need = Progression.LevelOf(g.Xp)
	ui.Level.Text = "LEVEL " .. level
	ui.Xp.Text = need > 0 and (into .. " / " .. need .. " XP") or "MAX LEVEL"
	setBar(ui.XpBar, into, need)
	-- the next reward on the level track
	local nextTitle
	for l = level + 1, P.MaxLevel do
		if P.LevelTitles[l] then
			nextTitle = l
			break
		end
	end
	local it = nextTitle and DuelConfig.ShopById[P.LevelTitles[nextTitle]]
	ui.Next.Text = it and ("LEVEL " .. nextTitle .. ": TITLE " .. it.Name) or ""
	local function headline(what, list, paid, b, tail)
		local done, of = Progression.Done(list)
		return what .. "  " .. done .. "/" .. of .. "   " .. (paid and "ALL DONE: BONUS PAID" or "ALL " .. of .. ": +" .. b.Coins .. " COINS") .. tail
	end
	ui.DailyHead.Text = headline("DAILY", g.Daily, g.AllDaily, P.Missions.AllDaily, "   REROLLS: " .. g.Rerolls)
	ui.WeeklyHead.Text = headline("WEEKLY", g.Weekly, g.AllWeekly, P.Missions.AllWeekly, "")
	fillMissions(ui.Daily, g.Daily, ui.Reroll)
	fillMissions(ui.Weekly, g.Weekly)
	-- login gifts: the steps, the one you got today lit
	for i, cell in ipairs(ui.Gifts) do
		local got = i <= g.LoginStep
		cell.BackgroundColor3 = i == g.LoginStep and C.Gold or (got and C.Navy or C.Coal)
		cell.Amount.TextColor3 = i == g.LoginStep and C.Ink or C.Paper
	end
	local nextStep = g.LoginStep % #P.Login + 1
	ui.GiftNext.Text = "TOMORROW: +" .. P.Login[nextStep] .. " COINS (MISSED DAYS NEVER RESET IT)"
	-- mastery of the fighter you picked
	local r = DuelConfig.Roster[router and router.Chosen or 1] or DuelConfig.Roster[1]
	local ml, mi, mn = Progression.MasteryOf(g.Mastery[r.Name] or 0)
	ui.Mastery.Text = r.Name .. " MASTERY  LV " .. ml .. (mn > 0 and ("   " .. mi .. " / " .. mn) or "   MAX")
	setBar(ui.MasteryBar, mi, mn)
end

function ProgressScreen.Apply(g)
	if type(g) == "table" then
		ProgressScreen.Data = g
		refresh()
		MasteryScreen.Apply(g)
	end
end

-- toasts one after another (several can arrive at once after a match)
local function pump()
	if showing or #queue == 0 or not router then
		return
	end
	showing = true
	local e = table.remove(queue, 1)
	router.Toast(e.Text, 2.2)
	UISound.Play(e.Sound)
	task.delay(2.3, function()
		showing = false
		pump()
	end)
end

function ProgressScreen.Event(t)
	if type(t) ~= "table" then
		return
	end
	local msg
	if t.Kind == "Level" then -- (a match's own XP is on the results screen: RewardBox)
		local it = t.Title and DuelConfig.ShopById[t.Title]
		msg = "LEVEL " .. tostring(t.Level) .. "!  +" .. tostring(t.Coins) .. " COINS" .. (it and ("  TITLE: " .. it.Name) or "")
	elseif t.Kind == "Mission" then
		msg = "MISSION DONE: " .. tostring(t.Text) .. "  +" .. tostring(t.Coins) .. " COINS"
	elseif t.Kind == "Gift" then
		msg = "LOGIN GIFT (DAY " .. tostring(t.Step) .. "): +" .. tostring(t.Coins) .. " COINS"
	elseif t.Kind == "Achievement" then
		msg = "ACHIEVEMENT: " .. tostring(t.Name)
	elseif t.Kind == "Ending" and t.First then
		msg = "NEW ENDING IN YOUR PROFILE: " .. tostring(t.Fighter)
	elseif t.Kind == "Season" then
		msg = "SEASON TIER " .. tostring(t.Level) .. " REACHED"
	elseif t.Kind == "SeasonMission" then
		msg = "SEASON MISSION DONE: " .. tostring(t.Text) .. "  +" .. tostring(t.Xp) .. " SEASON XP"
	elseif t.Kind == "SeasonPaid" then
		msg = "LAST SEASON'S UNCLAIMED REWARDS ARE YOURS (" .. tostring(t.Count) .. ")"
	elseif t.Kind == "Mastery" then
		msg = tostring(t.Fighter) .. " MASTERY " .. tostring(t.Level) .. (t.Coins and ("  +" .. t.Coins .. " COINS") or "")
	end
	if msg then
		table.insert(queue, { Text = msg, Sound = (t.Kind == "Level" or t.Kind == "Season" or t.Kind == "Mastery") and "LevelUp" or t.Kind == "Gift" and "Claim" or "Mission" })
		ProgressScreen.Queue = queue
		pump()
	end
end

function ProgressScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.86) })
	Kit.header(box, { Title = "PROGRESS", Icon = "Medal", X = 0.04, Y = 0.03, Height = 0.06, Width = 0.35, NoRule = true, Aspect = (0.78 * 16) / (0.86 * 9) })
	-- level
	ui.Level = Kit.text(box, { Name = "Level", Text = "LEVEL 1", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.11), Size = UDim2.fromScale(0.2, 0.05) })
	ui.XpBar = bar(box, "XpBar", { Position = UDim2.fromScale(0.24, 0.12), Size = UDim2.fromScale(0.4, 0.03) })
	ui.Xp = Kit.text(box, { Name = "Xp", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.66, 0.115), Size = UDim2.fromScale(0.3, 0.04) })
	ui.Next = Kit.text(box, { Name = "Next", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.24, 0.16), Size = UDim2.fromScale(0.6, 0.03) })
	-- daily missions
	ui.DailyHead = Kit.text(box, { Name = "DailyHead", Text = "DAILY MISSIONS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.21), Size = UDim2.fromScale(0.6, 0.04) })
	local daily = Kit.make("Frame", { Name = "Daily", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.26), Size = UDim2.fromScale(0.92, 0.25) }, box)
	ui.Daily, ui.Reroll = {}, {}
	for i = 1, P.Missions.Daily do
		local row = missionRow(daily, "Mission" .. i, (i - 1) * 0.34)
		ui.Daily[i] = row
		local rb = button(row, "Btn_REROLL", "REROLL", { Position = UDim2.fromScale(0.8, 0.15), Size = UDim2.fromScale(0.18, 0.7), Visible = false }, C.Plum)
		rb.Activated:Connect(function()
			UISound.Play("Select")
			net:FireServer("Reroll", i)
		end)
		ui.Reroll[i] = rb
	end
	-- weekly missions
	ui.WeeklyHead = Kit.text(box, { Name = "WeeklyHead", Text = "WEEKLY MISSIONS     NEW EVERY MONDAY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.53), Size = UDim2.fromScale(0.6, 0.04) })
	local weekly = Kit.make("Frame", { Name = "Weekly", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.575), Size = UDim2.fromScale(0.92, 0.22) }, box)
	ui.Weekly = {}
	for i = 1, P.Missions.Weekly do
		local r = missionRow(weekly, "Mission" .. i, math.floor((i - 1) / 2) * 0.34, C.Plum) -- (two columns)
		r.Position = UDim2.fromScale((i - 1) % 2 * 0.505, r.Position.Y.Scale)
		r.Size = UDim2.fromScale(0.495, 0.29)
		r.Star.Size, r.Star.Position = UDim2.fromScale(0.07, 0.64), UDim2.fromScale(0.02, 0.18)
		r.Desc.Position, r.Desc.Size = UDim2.fromScale(0.1, 0.04), UDim2.fromScale(0.62, 0.46)
		r.Reward.Position, r.Reward.Size = UDim2.fromScale(0.1, 0.54), UDim2.fromScale(0.62, 0.4)
		r.Count.Position, r.Count.Size = UDim2.fromScale(0.74, 0.15), UDim2.fromScale(0.23, 0.4)
		r.Bar.Position, r.Bar.Size = UDim2.fromScale(0.74, 0.64), UDim2.fromScale(0.23, 0.16)
		ui.Weekly[i] = r
	end
	-- login gifts
	Kit.text(box, { Name = "GiftHead", Text = "LOGIN GIFTS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.8), Size = UDim2.fromScale(0.2, 0.035) })
	ui.Gifts = {}
	for i, coins in ipairs(P.Login) do
		local cell = Kit.make("Frame", { Name = "Gift" .. i, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.04 + (i - 1) * 0.062, 0.845), Size = UDim2.fromScale(0.056, 0.05) }, box)
		Kit.text(cell, { Name = "Amount", Text = tostring(coins), Position = UDim2.fromScale(0.08, 0.2), Size = UDim2.fromScale(0.84, 0.6) })
		ui.Gifts[i] = cell
	end
	ui.GiftNext = Kit.text(box, { Name = "GiftNext", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.905), Size = UDim2.fromScale(0.44, 0.03) })
	-- mastery
	ui.Mastery = Kit.text(box, { Name = "Mastery", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.5, 0.81), Size = UDim2.fromScale(0.3, 0.035) })
	ui.MasteryBar = bar(box, "MasteryBar", { Position = UDim2.fromScale(0.5, 0.855), Size = UDim2.fromScale(0.3, 0.02) })
	for _, n in ipairs({ "DailyHead", "WeeklyHead", "GiftHead" }) do
		Kit.cap(box[n], 24)
	end
	Kit.cap(ui.Next, 16)
	Kit.cap(ui.Xp, 26)
	Kit.cap(ui.GiftNext, 17)
	Kit.cap(ui.Mastery, 20)
	for _, cell in ipairs(ui.Gifts) do
		Kit.cap(cell.Amount, 20)
	end
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.97), Size = UDim2.fromScale(0.14, 0.06) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	-- THE SEASON: its button only while a season runs (no half-made pass on screen)
	ui.Season = button(box, "Btn_SEASON", "SEASON", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.96, 0.03), Size = UDim2.fromScale(0.18, 0.06), Visible = false }, C.Gold)
	ui.Season.Label.TextColor3 = C.Ink
	ui.Season.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Season")
	end)
	local all = button(box, "Btn_MASTERY", "ALL MASTERY", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.96, 0.8), Size = UDim2.fromScale(0.14, 0.06) })
	all.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Mastery")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		UiTrack.Step("Missions", "Viewed")
		ui.Season.Visible = DuelConfig.Cosmetics.SeasonActive(os.time())
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Main")
		end
	end
	return self
end

return ProgressScreen
