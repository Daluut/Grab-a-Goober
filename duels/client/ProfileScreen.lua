--[[
	PROFILE SCREEN  (StarterPlayerScripts.Duels.ProfileScreen)
	  CARD          level, equipped title and banner, favourite fighter, wins / losses / win rate, best combo,
	                best win streak, endings seen, achievements earned, BEHAVIOUR score
	  REPORT        report someone from your last online match (ReportScreen)
	  ACHIEVEMENTS  every one in DuelConfig.Achievements: done, or how far along (x / goal)
	  ENDINGS       the gallery: one tile per fighter; an ending you have seen plays again (EndingScreen)
	Everything comes from the server (Net "Profile": Wins, Losses, Equipped, TutorialDone, Prog); this screen
	asks for nothing. LEADERBOARDS opens the global boards (BoardScreen). RANKED the ladder (RankScreen).
	ProfileScreen.Build(router, stage) -> screen object    ProfileScreen.Apply(profile)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local FairConfig = require(RS.Duels:WaitForChild("FairConfig"))
local Endings = require(RS.Duels:WaitForChild("Endings"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local NameTag = require(script.Parent:WaitForChild("NameTag"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))
local ReportScreen = require(script.Parent:WaitForChild("ReportScreen"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))

local ProfileScreen = { Data = nil }
local C = Kit.C
local ui = {}
local router

local LABEL = { RankOne = "RANK 1V1", RankTwo = "RANK 2V2", Behaviour = "BEHAVIOUR", WinRate = "WIN RATE", BestCombo = "BEST COMBO", Streak = "WIN STREAK" }
local function line(parent, name, y)
	local row = Kit.make("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.076) }, parent)
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, BackgroundTransparency = 0.4, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1) }, row)
	local key = Kit.text(row, { Name = "Key", Text = LABEL[name] or string.upper(name), TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.2), Size = UDim2.fromScale(0.42, 0.6) })
	local value = Kit.text(row, { Name = "Value", Text = "-", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.44, 0.2), Size = UDim2.fromScale(0.56, 0.6) })
	Kit.cap(key, 19)
	Kit.cap(value, 19)
	return value
end

local function myName()
	local lp = game:GetService("Players").LocalPlayer
	return string.upper(lp and lp.DisplayName or "PLAYER")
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
	local banner = DuelConfig.ShopById[eq.Banner or ""]
	local title = DuelConfig.ShopById[eq.Title or ""]
	ui.Plate.BackgroundColor3 = banner and banner.Color or C.Plum
	CosmeticFx.Banner(ui.Plate, banner)
	NameTag.Set(ui.PlateName, myName(), NameTag.Is(game:GetService("Players").LocalPlayer))
	ui.PlateTitle.Text = title and title.Name or "NO TITLE YET"
	ui.PlateTitle.TextColor3 = title and C.Gold or C.Paper
	ui.PlateTitle.TextTransparency = title and 0 or 0.35
	ui.PlateLevel.Text = tostring(level)
	ui.Card.Title.Text = itemName(eq.Title)
	ui.Card.Banner.Text = itemName(eq.Banner)
	ui.Card.Favourite.Text = fav and (fav .. "  (" .. n .. ")") or "-"
	for i, r in ipairs(DuelConfig.Roster) do
		if r.Name == fav or (not fav and i == 1) then
			FighterArt.Set(ui.Face, i)
		end
	end
	ui.Card.Record.Text = wins .. " W  /  " .. losses .. " L"
	ui.Card.WinRate.Text = (wins + losses) > 0 and (math.floor(wins / (wins + losses) * 100 + 0.5) .. "%") or "-"
	ui.Card.BestCombo.Text = (st.BestCombo or 0) > 0 and (st.BestCombo .. " HITS") or "-"
	ui.Card.Streak.Text = (st.Streak or 0) .. "  (BEST " .. (st.BestStreak or 0) .. ")"
	local score = type(d.Fair) == "table" and tonumber(d.Fair.Score) or FairConfig.Start
	ui.Card.Behaviour.Text = score .. (score < FairConfig.Start and "  (+1 A MATCH)" or " / " .. FairConfig.Start)
	ui.Card.Behaviour.TextColor3 = score < FairConfig.RankedScore and C.Red or C.Paper
	for _, id in ipairs({ "One", "Two" }) do
		ui.Card["Rank" .. id].Text = RankView.Text(type(d.Rank) == "table" and d.Rank[id])
	end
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
		Kit.tint(row.Medal, done and C.Gold or C.Plum)
	end
	ui.Card.Achievements.Text = got .. " / " .. #DuelConfig.Achievements
	for i, r in ipairs(DuelConfig.Roster) do
		local tile = ui.Endings[i]
		local has = g.Endings and g.Endings[r.Name] == true
		tile.Label.Text = has and r.Name or "???"
		tile.Label.TextColor3 = has and r.Accent or C.Dim
		tile.Strip.BackgroundColor3 = has and r.Accent or C.Plum
		tile.BackgroundColor3 = has and C.Navy or C.Ink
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
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.86) })
	Kit.header(box, { Title = "PROFILE", Name = "Head", Icon = "Profile", X = 0.04, Y = 0.03, Height = 0.06, Width = 0.35, NoRule = true, Aspect = (0.84 * 16) / (0.86 * 9) })
	-- the card
	local card = Kit.make("Frame", { Name = "Card", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.4, 0.74) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, card)
	-- your nameplate: banner colour, name, title and a level badge (what others see on the versus screen)
	local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Plum, ClipsDescendants = true, Position = UDim2.fromScale(0.04, 0.03), Size = UDim2.fromScale(0.92, 0.19) }, card)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, plate)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(130, 110, 104)) }, plate)
	for k = 0, 3 do
		Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.86, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + k * 0.08, 0.5), Size = UDim2.fromScale(0.03, 1.8), Rotation = 20 }, plate)
	end
	Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.3, Size = UDim2.fromScale(0.015, 1) }, plate)
	ui.Plate = plate
	local face = Kit.make("Frame", { Name = "Face", BackgroundColor3 = Kit.Theme.Tone.WoodDark, ClipsDescendants = true, Size = UDim2.fromScale(0.2, 0.8) }, plate)
	ui.Face = FighterArt.Sprite(face, 1, { Name = "Art", Size = UDim2.fromScale(1, 1) }, "face", false)
	ui.PlateName = Kit.text(plate, { Name = "PlateName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.7, 0.4), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.PlateTitle = Kit.text(plate, { Name = "PlateTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.6), Size = UDim2.fromScale(0.7, 0.25), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local badge = Kit.make("Frame", { Name = "LevelBadge", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.96, 0.5), Size = UDim2.fromScale(0.2, 0.74) }, plate)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, badge)
	Kit.text(badge, { Name = "Lv", Text = "LV", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.28) })
	ui.PlateLevel = Kit.text(badge, { Name = "Level", Text = "1", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.52) })
	local inner = Kit.make("Frame", { Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromScale(0.06, 0.25), Size = UDim2.fromScale(0.88, 0.73) }, card)
	ui.Card = {}
	for i, k in ipairs({ "Level", "Title", "Banner", "Favourite", "Record", "WinRate", "BestCombo", "Streak", "Endings", "Achievements", "RankOne", "RankTwo", "Behaviour" }) do
		ui.Card[k] = line(inner, k, (i - 1) * 0.077)
	end
	ui.Card.Level.TextColor3 = C.Gold
	-- achievements
	Kit.text(box, { Name = "AchHead", Text = "ACHIEVEMENTS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.48, 0.11), Size = UDim2.fromScale(0.3, 0.04) })
	local list = Kit.make("Frame", { Name = "Achievements", BackgroundTransparency = 1, Position = UDim2.fromScale(0.48, 0.16), Size = UDim2.fromScale(0.48, 0.42) }, box)
	ui.Ach = {}
	local n = #DuelConfig.Achievements
	for i, a in ipairs(DuelConfig.Achievements) do
		local row = Kit.make("Frame", { Name = a.Id, BackgroundColor3 = C.Coal, BackgroundTransparency = i % 2 == 0 and 0.6 or 0.3, Position = UDim2.fromScale(0, (i - 1) / n), Size = UDim2.fromScale(1, 1 / n) }, list)
		local medal = Kit.icon(row, "Medal", C.Plum, { Name = "Medal", Position = UDim2.fromScale(0.01, 0.1), Size = UDim2.fromScale(0.04, 0.8) })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, medal)
		local nm = Kit.text(row, { Name = "Name_", Text = a.Name, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.15), Size = UDim2.fromScale(0.31, 0.7) })
		Kit.text(row, { Name = "Desc", Text = a.Text, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.39, 0.15), Size = UDim2.fromScale(0.44, 0.7) })
		Kit.text(row, { Name = "State", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.83, 0.15), Size = UDim2.fromScale(0.15, 0.7) })
		ui.Ach[i] = { Name_ = nm, State = row.State, Medal = medal }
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
		Kit.make("Frame", { Name = "Strip", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 0.1) }, tile)
		Kit.cap(Kit.text(tile, { Name = "Label", Text = "???", Position = UDim2.fromScale(0.06, 0.24), Size = UDim2.fromScale(0.88, 0.6) }), 18)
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
	Kit.icon(lb, "Medal", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.04, 0.18), Size = UDim2.fromScale(0.1, 0.64) })
	Kit.text(lb, { Name = "Label", Text = "LEADERBOARDS", Position = UDim2.fromScale(0.17, 0.24), Size = UDim2.fromScale(0.78, 0.52) })
	lb.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Boards")
	end)
	local rp = Kit.make("TextButton", { Name = "Btn_REPORT", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.26, 0.97), Size = UDim2.fromScale(0.18, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, rp)
	Kit.text(rp, { Name = "Label", Text = "REPORT", Position = UDim2.fromScale(0.08, 0.24), Size = UDim2.fromScale(0.84, 0.52) })
	rp.Activated:Connect(function()
		ReportScreen.Show("Profile")
	end)
	local rk = Kit.make("TextButton", { Name = "Btn_RANK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.46, 0.97), Size = UDim2.fromScale(0.18, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, rk)
	Kit.text(rk, { Name = "Label", Text = "RANKED", Position = UDim2.fromScale(0.08, 0.24), Size = UDim2.fromScale(0.84, 0.52) })
	rk.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Rank", "Profile")
	end)
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.97), Size = UDim2.fromScale(0.14, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.icon(back, "Back", C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.14, 0.64) })
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.24, 0.24), Size = UDim2.fromScale(0.68, 0.52) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		UiTrack.Step("Profile", "Opened")
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Main")
		end
	end
	return self
end

return ProfileScreen
