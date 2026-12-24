--[[
	RANK SCREEN  (StarterPlayerScripts.Duels.RankScreen)   the ranked ladder
	Left: your rank on the ladder picked (1V1 or 2V2): emblem, points, record, best this season, season end.
	Middle: all nine ranks from LAST LANTERN down to PAPER, yours marked.
	Right: what the rank under the cursor gives: the first time (coins and a frame) and at the season's end,
	each OWNED, NEXT or still LOCKED. Everything comes from Net "Profile" (Rank); nothing here is a request.
	RankScreen.Build(router, stage) -> screen object    RankScreen.Apply(profile)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local RankScreen = { Ladder = "One", Cursor = 3 }
local C = Kit.C
local ui = {}
local router
local N = #Rank.Tiers

local function left(s)
	if s >= 86400 then
		return math.floor(s / 86400) .. " DAYS"
	end
	return math.max(1, math.ceil(s / 3600)) .. " HOURS"
end

local function refresh()
	local d = RankScreen.Data
	if not (ui.Rows and d) then
		return
	end
	local r = d.Rank or {}
	local l = r[RankScreen.Ladder] or { Tier = 0, Div = 0, In = 0, Rp = 0, Placed = Rank.Placements, Wins = 0, Losses = 0, Best = 0 }
	for id, b in pairs(ui.Tabs) do
		b.BackgroundColor3 = id == RankScreen.Ladder and C.Red or C.Plum
	end
	RankView.Set(ui.Emblem, l.Tier)
	ui.NoRank.Visible = l.Tier == 0
	local t = Rank.Tiers[l.Tier]
	ui.Name.Text = l.Tier > 0 and Rank.Name(l.Tier, l.Div) or "UNRANKED"
	ui.Name.TextColor3 = t and t.Color or C.Paper
	local placing = l.Placed > 0
	local top = l.Rp >= Rank.TopRp
	ui.Points.Text = placing and (Rank.Placements - l.Placed) .. " OF " .. Rank.Placements .. " PLACEMENT MATCHES" or (top and l.Rp .. " RP" or l.In .. " / " .. Rank.PerDivision .. " RP")
	ui.Bar.Size = UDim2.fromScale(placing and (Rank.Placements - l.Placed) / Rank.Placements or (top and 1 or l.In / Rank.PerDivision), 1)
	ui.Bar.BackgroundColor3 = t and t.Color or C.Gold
	local games = l.Wins + l.Losses
	ui.Record.Text = l.Wins .. " W  /  " .. l.Losses .. " L" .. (games > 0 and "   " .. math.floor(l.Wins / games * 100 + 0.5) .. "%" or "")
	ui.Best.Text = "BEST THIS SEASON: " .. (l.Best > 0 and Rank.Name(l.Best, 0) or "-")
	ui.Ends.Text = r.Ends and "SEASON " .. r.Season .. " ENDS IN " .. left(math.max(0, r.Ends - os.time())) or "SEASON " .. tostring(r.Season or 1)
	ui.Shield.Text = (l.Shield or 0) > 0 and "PROTECTED: " .. l.Shield .. (l.Shield == 1 and " MATCH" or " MATCHES") or ""
	for i, row in ipairs(ui.Rows) do
		local mine = i == l.Tier
		row.B.BackgroundColor3 = mine and C.Plum or C.Coal
		row.Edge.Color = i == RankScreen.Cursor and C.Paper or (mine and Rank.Tiers[i].Color or C.Ink)
		row.Edge.Thickness = i == RankScreen.Cursor and 3 or 2
		row.You.Visible = mine
		row.Label.TextTransparency = (l.Best or 0) >= i and 0 or 0.35
	end
	-- the rewards of the rank under the cursor
	local i = RankScreen.Cursor
	local def = Rank.Tiers[i]
	ui.InfoName.Text, ui.InfoName.TextColor3 = def.Name, def.Color
	ui.InfoNeed.Text = i == Rank.Index.Last and "TOP " .. Rank.LastPlace .. " PLAYERS" or i == Rank.Index.Master and "TOP " .. Rank.MasterPlace .. " PLAYERS" or "FROM " .. (i - 1) * 3 * Rank.PerDivision .. " RP"
	local list = {}
	local best = math.max(d.Rank and d.Rank.One and d.Rank.One.Best or 0, d.Rank and d.Rank.Two and d.Rank.Two.Best or 0)
	local owned = d.Owned or {}
	if def.First then
		local got = r.First and r.First[def.Id] == true
		table.insert(list, { "FIRST TIME: " .. def.First .. " COINS", got and "OWNED" })
		local frame = DuelConfig.ShopById["BorderRank" .. def.Id]
		if frame then
			table.insert(list, { "FIRST TIME: " .. frame.Name, owned[frame.Id] and "OWNED" })
		end
	end
	for _, id in ipairs(Rank.SeasonItems(r.Season or 1, i)) do
		local it = DuelConfig.ShopById[id]
		if it then
			table.insert(list, { string.find(it.Name, "^SEASON") and it.Name or "SEASON " .. it.Name, owned[id] and "OWNED" or (best == i and "NEXT") })
		end
	end
	for k, g in ipairs(ui.Gifts) do
		local e = list[k]
		g.F.Visible = e ~= nil
		if e then
			g.What.Text = e[1]
			g.State.Text = e[2] or "LOCKED"
			g.State.TextColor3 = e[2] == "OWNED" and C.Gold or (e[2] == "NEXT" and C.Cyan or C.Dim)
		end
	end
	ui.NoGifts.Visible = #list == 0
end

function RankScreen.Apply(d)
	if type(d) == "table" then
		RankScreen.Data = d
		refresh()
	end
end

function RankScreen.Build(r, stage)
	router = r
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.535), Size = UDim2.fromScale(0.92, 0.86) })
	Kit.headline(box, "RANKED", "Trophy")
	local function text(parent, name, label, x, y, w, h, color, align)
		return Kit.text(parent, { Name = name, Text = label, TextColor3 = color or C.Paper, TextXAlignment = align or Enum.TextXAlignment.Center, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) })
	end
	local function button(name, label, x, y, w, h, color, fn)
		local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		Kit.cap(text(b, "Label", label, 0.06, 0.25, 0.88, 0.5), 24)
		b.Activated:Connect(fn)
		return b
	end
	-- left: you
	ui.Tabs = {}
	for i, id in ipairs({ "One", "Two" }) do
		ui.Tabs[id] = button("Tab_" .. id, Rank.Ladders[id], 0.025 + (i - 1) * 0.165, 0.035, 0.158, 0.11, C.Plum, function()
			RankScreen.Ladder = id
			UISound.Play("Select")
			refresh()
		end)
	end
	local you = Kit.make("Frame", { Name = "You", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.025, 0.175), Size = UDim2.fromScale(0.323, 0.655) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, you)
	ui.Emblem = RankView.Emblem(you, 0, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromScale(0.9, 0.42) })
	ui.NoRank = text(you, "NoRank", "?", 0.3, 0.1, 0.4, 0.26, C.Dim)
	ui.Name = text(you, "RankName", "", 0.05, 0.47, 0.9, 0.09)
	ui.Points = text(you, "Points", "", 0.05, 0.585, 0.9, 0.045)
	local bar = Kit.make("Frame", { Name = "BarBack", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.08, 0.65), Size = UDim2.fromScale(0.84, 0.03) }, you)
	ui.Bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, bar)
	ui.Record = text(you, "Record", "", 0.05, 0.715, 0.9, 0.045)
	ui.Best = text(you, "Best", "", 0.05, 0.785, 0.9, 0.04, C.Dim)
	ui.Shield = text(you, "Shield", "", 0.05, 0.85, 0.9, 0.04, C.Cyan)
	ui.Ends = text(you, "Ends", "", 0.05, 0.915, 0.9, 0.045, C.Gold)
	-- middle: the ladder, the top rank at the top
	ui.Rows = {}
	local ladder = Kit.make("Frame", { Name = "Ladder", BackgroundTransparency = 1, Position = UDim2.fromScale(0.365, 0.035), Size = UDim2.fromScale(0.285, 0.795) }, box)
	for i, t in ipairs(Rank.Tiers) do
		local b = Kit.make("TextButton", { Name = "Tier_" .. t.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0, (N - i) / N), Size = UDim2.fromScale(1, 0.9 / N) }, ladder)
		local edge = Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		Kit.make("Frame", { Name = "Strip", BackgroundColor3 = t.Color, Size = UDim2.fromScale(0.02, 1) }, b)
		RankView.Emblem(b, i, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.045, 0.5), Size = UDim2.fromScale(0.2, 0.92) })
		local label = text(b, "Label", t.Name, 0.27, 0.32, 0.55, 0.36, t.Color, Enum.TextXAlignment.Left)
		Kit.cap(label, 20)
		local mine = text(b, "You", "YOU", 0.84, 0.34, 0.13, 0.32, C.Gold)
		mine.Visible = false
		b.Activated:Connect(function()
			RankScreen.Cursor = i
			UISound.Play("Hover")
			refresh()
		end)
		ui.Rows[i] = { B = b, Edge = edge, Label = label, You = mine }
	end
	-- right: what a rank gives
	local info = Kit.make("Frame", { Name = "Info", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.667, 0.035), Size = UDim2.fromScale(0.308, 0.795) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, info)
	ui.InfoName = text(info, "TierName", "", 0.05, 0.04, 0.9, 0.07)
	ui.InfoNeed = text(info, "Need", "", 0.05, 0.13, 0.9, 0.04, C.Dim)
	ui.Gifts = {}
	for k = 1, 6 do
		local f = Kit.make("Frame", { Name = "Gift" .. k, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, Position = UDim2.fromScale(0.04, 0.21 + (k - 1) * 0.128), Size = UDim2.fromScale(0.92, 0.115) }, info)
		local what = Kit.text(f, { Name = "What", Text = "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.92, 0.42) })
		local state = text(f, "State", "", 0.04, 0.62, 0.92, 0.28, C.Dim, Enum.TextXAlignment.Left)
		Kit.cap(what, 17)
		Kit.cap(state, 14)
		ui.Gifts[k] = { F = f, What = what, State = state }
	end
	ui.NoGifts = Kit.text(info, { Name = "NoGifts", Text = "REWARDS START AT BRONZE", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.1) })
	-- bottom
	text(box, "Rules", "WIN: ABOUT +" .. Rank.Win .. " RP   LOSS: ABOUT -" .. Rank.Loss .. "   LEAVING: " .. Rank.LeaveExtra .. " MORE", 0.36, 0.89, 0.4, 0.035, C.Dim)
	button("Btn_BOARDS", "LEADERBOARDS", 0.025, 0.855, 0.3, 0.115, C.Plum, function()
		UISound.Play("Select")
		router.Go("Boards")
	end)
	button("Btn_BACK", "BACK", 0.785, 0.855, 0.19, 0.115, C.Coal, function()
		UISound.Play("Back")
		router.Go(RankScreen.From or "Play")
	end)
	refresh()
	local self = {}
	function self:OnShow(from)
		RankScreen.From = type(from) == "string" and from or RankScreen.From
		local d = RankScreen.Data
		local l = d and d.Rank and d.Rank[RankScreen.Ladder]
		RankScreen.Cursor = math.clamp(l and l.Tier + 1 or 3, 3, N)
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			UISound.Play("Back")
			router.Go(RankScreen.From or "Play")
		elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
			RankScreen.Cursor = math.min(N, RankScreen.Cursor + 1)
			UISound.Play("Hover")
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
			RankScreen.Cursor = math.max(1, RankScreen.Cursor - 1)
			UISound.Play("Hover")
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.A or k == Enum.KeyCode.D or k == Enum.KeyCode.DPadLeft or k == Enum.KeyCode.DPadRight then
			RankScreen.Ladder = RankScreen.Ladder == "One" and "Two" or "One"
			UISound.Play("Select")
		end
		refresh()
	end
	return self
end

return RankScreen
