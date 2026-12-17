--[[
	PROFILE SCREEN  (StarterPlayerScripts.Duels.ProfileScreen)
	  CARD          level, equipped title and banner, favourite fighter, wins / losses / win rate, best combo,
	                best win streak, endings seen, achievements earned
	  ACHIEVEMENTS  every one in DuelConfig.Achievements: done, or how far along (x / goal)
	  ENDINGS       the gallery: one tile per fighter; an ending you have seen plays again (EndingScreen)
	Everything comes from the server (Net "Profile": Wins, Losses, Equipped, TutorialDone, Prog); this screen
	asks for nothing. LEADERBOARDS opens the global boards (BoardScreen). There is no rank yet: RANKED arrives with online matchmaking (master plan 8).
	ProfileScreen.Build(router, stage) -> screen object    ProfileScreen.Apply(profile)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Endings = require(RS.Duels:WaitForChild("Endings"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))

local ProfileScreen = { Data = nil }
local C = Kit.C
local ui = {}
local router

local function line(parent, name, y)
	local row = Kit.make("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.075) }, parent)
	Kit.text(row, { Name = "Key", Text = string.upper(name), TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.15), Size = UDim2.fromScale(0.48, 0.7) })
	return Kit.text(row, { Name = "Value", Text = "-", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.fromScale(0.5, 0.7) })
end

local function itemName(id)
	local it = id and DuelConfig.ShopById[id]
	return it and it.Name or "NONE"
end

local function refresh()
	local d = ProfileScreen.Data
	if not (d and ui.Card) then
		return
	end
	local g = type(d.Prog) == "table" and d.Prog or Progression.Blank()
	local st = g.Stats or { Played = {}, BestCombo = 0, BestStreak = 0, Streak = 0 }
	local wins, losses = tonumber(d.Wins) or 0, tonumber(d.Losses) or 0
	local level = Progression.LevelOf(g.Xp or 0)
	local fav, n = Progression.Favourite(g)
	local eq = type(d.Equipped) == "table" and d.Equipped or {}
	ui.Card.Level.Text = "LEVEL " .. level
	ui.Card.Title.Text = itemName(eq.Title)
	ui.Card.Banner.Text = itemName(eq.Banner)
	ui.Card.Favourite.Text = fav and (fav .. "  (" .. n .. ")") or "-"
	ui.Card.Record.Text = wins .. " W  /  " .. losses .. " L"
	ui.Card.WinRate.Text = (wins + losses) > 0 and (math.floor(wins / (wins + losses) * 100 + 0.5) .. "%") or "-"
	ui.Card.BestCombo.Text = (st.BestCombo or 0) > 0 and (st.BestCombo .. " HITS") or "-"
	ui.Card.Streak.Text = (st.Streak or 0) .. " NOW  /  " .. (st.BestStreak or 0) .. " BEST"
	local seen = 0
	for _ in pairs(g.Endings or {}) do
		seen += 1
	end
	ui.Card.Endings.Text = seen .. " / " .. #DuelConfig.Roster
	local got = 0
	for i, a in ipairs(DuelConfig.Achievements) do
		local row = ui.Ach[i]
		local done = g.Ach and g.Ach[a.Id] == true
		got += done and 1 or 0
		local v = math.min(Progression.AchValue(a.Stat, g, wins, d.TutorialDone == true), a.Goal)
		row.State.Text = done and "DONE" or (v .. " / " .. a.Goal)
		row.State.TextColor3 = done and C.Gold or C.Dim
		row.Name_.TextColor3 = done and C.Paper or C.Dim
	end
	ui.Card.Achievements.Text = got .. " / " .. #DuelConfig.Achievements
	for i, r in ipairs(DuelConfig.Roster) do
		local tile = ui.Endings[i]
		local has = g.Endings and g.Endings[r.Name] == true
		tile.Label.Text = has and r.Name or "???"
		tile.Label.TextColor3 = has and r.Accent or C.Dim
		tile.AutoButtonColor = has
		tile:SetAttribute("Seen", has)
	end
end

function ProfileScreen.Apply(d)
	if type(d) == "table" then
		ProfileScreen.Data = d
		refresh()
	end
end

function ProfileScreen.Build(r, stage)
	router = r
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.86) })
	Kit.text(box, { Name = "Head", Text = "PROFILE", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.03), Size = UDim2.fromScale(0.3, 0.07) })
	-- the card
	local card = Kit.make("Frame", { Name = "Card", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.4, 0.74) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, card)
	local inner = Kit.make("Frame", { Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromScale(0.06, 0.04), Size = UDim2.fromScale(0.88, 0.92) }, card)
	ui.Card = {}
	for i, k in ipairs({ "Level", "Title", "Banner", "Favourite", "Record", "WinRate", "BestCombo", "Streak", "Endings", "Achievements" }) do
		ui.Card[k] = line(inner, k, (i - 1) * 0.1)
	end
	ui.Card.Level.TextColor3 = C.Gold
	-- achievements
	Kit.text(box, { Name = "AchHead", Text = "ACHIEVEMENTS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.48, 0.11), Size = UDim2.fromScale(0.3, 0.04) })
	local list = Kit.make("Frame", { Name = "Achievements", BackgroundTransparency = 1, Position = UDim2.fromScale(0.48, 0.16), Size = UDim2.fromScale(0.48, 0.42) }, box)
	ui.Ach = {}
	local n = #DuelConfig.Achievements
	for i, a in ipairs(DuelConfig.Achievements) do
		local row = Kit.make("Frame", { Name = a.Id, BackgroundColor3 = C.Coal, BackgroundTransparency = i % 2 == 0 and 0.6 or 0.3, Position = UDim2.fromScale(0, (i - 1) / n), Size = UDim2.fromScale(1, 1 / n) }, list)
		local nm = Kit.text(row, { Name = "Name_", Text = a.Name, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.12), Size = UDim2.fromScale(0.34, 0.76) })
		Kit.text(row, { Name = "Desc", Text = string.upper(a.Text), TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.38, 0.12), Size = UDim2.fromScale(0.44, 0.76) })
		Kit.text(row, { Name = "State", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.82, 0.12), Size = UDim2.fromScale(0.16, 0.76) })
		ui.Ach[i] = { Name_ = nm, State = row.State }
	end
	-- endings gallery
	Kit.text(box, { Name = "EndHead", Text = "ARCADE ENDINGS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.48, 0.61), Size = UDim2.fromScale(0.3, 0.04) })
	local gallery = Kit.make("Frame", { Name = "Endings", BackgroundTransparency = 1, Position = UDim2.fromScale(0.48, 0.66), Size = UDim2.fromScale(0.48, 0.2) }, box)
	ui.Endings = {}
	local cols = 6
	local rows = math.ceil(#DuelConfig.Roster / cols)
	for i, row in ipairs(DuelConfig.Roster) do
		local c, rr = (i - 1) % cols, math.floor((i - 1) / cols)
		local tile = Kit.make("TextButton", { Name = "End_" .. row.Name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(c / cols + 0.005, rr / rows + 0.02), Size = UDim2.fromScale(1 / cols - 0.01, 1 / rows - 0.04) }, gallery)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, tile)
		Kit.text(tile, { Name = "Label", Text = "???", Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.88, 0.6) })
		tile.Activated:Connect(function()
			if tile:GetAttribute("Seen") and Endings[row.Name] then
				EndingScreen.Show(row.Name)
			else
				UISound.Play("Back")
			end
		end)
		ui.Endings[i] = tile
	end
	local lb = Kit.make("TextButton", { Name = "Btn_BOARDS", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.04, 0.97), Size = UDim2.fromScale(0.2, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, lb)
	Kit.text(lb, { Name = "Label", Text = "LEADERBOARDS", Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	lb.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Boards")
	end)
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.97), Size = UDim2.fromScale(0.14, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Main")
		end
	end
	return self
end

return ProfileScreen
