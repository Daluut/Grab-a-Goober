--[[
	SCREEN: PVP
	Your rating and division, the four modes (1v1 Casual = walk into the Colosseum; the others are
	matchmade queues run by Systems/Arena), the leaderboard for this server and your last 10 ranked fights.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local divL, ratingL, divBar, nextL, board, history
local data
local modeBtns, queued, qWait, qNeed = {}, nil, nil, nil

local function refreshQueue()
	for id, b in pairs(modeBtns) do
		local m = b.Mode
		if queued == id then
			b:SetText("Searching " .. (qWait or 1) .. "/" .. (qNeed or m.Players) .. " - Cancel")
			b:SetStyle("Gold")
		elseif m.Available then
			b:SetText(m.Queue and "Find match" or "Enter arena")
			b:SetStyle("Red")
		end
	end
end

local function modeCard(parent, mode, i)
	local panel, body = Kit.Panel({ Parent = parent, Name = "Mode_" .. mode.Id, LayoutOrder = i, Size = UDim2.new(0.25, -12, 1, 0), Frame = mode.Available and C.Frame or C.Dim, ZIndex = 3 })
	local art = Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = mode.Available and Color3.fromRGB(90, 24, 40) or C.Bg2, ZIndex = 3, Parent = body })
	local two = mode.Id:find("2v2") ~= nil
	Icons.Draw(art, "Swords", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(76, 76), ZIndex = 4 }, not mode.Available and C.Dim or nil)
	if two then
		Icons.Draw(art, "Group", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(36, 36), ZIndex = 4 })
	end
	if mode.Id:find("Ranked") then
		Icons.Draw(art, "Trophy", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(36, 36), ZIndex = 4 })
	end
	Kit.Label({ Text = string.upper(mode.Name), Position = UDim2.fromOffset(12, 128), Size = UDim2.new(1, -24, 0, 34), TextSize = T.H3, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = body })
	Kit.Label({ Text = string.upper(mode.Desc), Position = UDim2.fromOffset(12, 166), Size = UDim2.new(1, -24, 0, 90), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = body })
	local b = Kit.Button({ Parent = body, Name = "Btn_Mode_" .. mode.Id, Text = not mode.Available and "Locked" or (mode.Queue and "Find match" or "Enter arena"), Style = mode.Available and "Red" or "Dark", Disabled = not mode.Available, DisabledText = mode.Note or "Locked", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 60), TextSize = mode.Available and T.Body or T.Tiny, ZIndex = 4, OnClick = function()
		if not mode.Queue then
			ctx.Worlds.Enter(ctx, mode.World)
		elseif queued == mode.Id then
			ctx.Store.Send("ArenaLeave")
		else
			ctx.Store.Send("ArenaQueue", mode.Id)
		end
	end })
	b.Mode = mode
	modeBtns[mode.Id] = b
	return panel
end

local function refreshBoard()
	Kit.Clear(board)
	local rows = ctx.Store.Ask("Leaderboard") or {}
	for i, r in ipairs(rows) do
		if i > 20 then
			break
		end
		local div = Content.DivisionFor(r.Rating)
		local row = Kit.Well({ Size = UDim2.new(1, -16, 0, 50), LayoutOrder = i, ZIndex = 3, Parent = board, BackgroundColor3 = r.Me and C.Raised or C.Inset })
		Kit.Label({ Text = "#" .. i, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(60, 50), TextSize = T.Body, TextColor3 = i <= 3 and C.Gold or C.Sub, ZIndex = 4, Parent = row })
		Kit.Label({ Text = string.upper(r.Name), Position = UDim2.fromOffset(70, 0), Size = UDim2.new(1, -300, 1, 0), TextSize = T.Small, TextColor3 = r.Me and C.Cyan or C.Text, ZIndex = 4, Parent = row })
		Kit.Label({ Text = string.upper(div.Name) .. " " .. r.Rating, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(220, 50), TextSize = T.Small, TextColor3 = div.Color, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = row })
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new
	-- rating card
	local _, card = Kit.Section({ Parent = frame, Name = "Rating", Title = "Your rank", Icon = "Trophy", Position = UDim2.fromOffset(28, 22), Size = UDim2.fromOffset(520, 330), ZIndex = 3 })
	divL = Kit.Label({ Name = "Division", Text = "", Position = UDim2.fromOffset(20, 16), Size = UDim2.new(1, -40, 0, 60), TextSize = T.H1, TextStrokeTransparency = 0, ZIndex = 4, Parent = card })
	ratingL = Kit.Label({ Text = "", Position = UDim2.fromOffset(20, 80), Size = UDim2.new(1, -40, 0, 36), TextSize = T.Body, ZIndex = 4, Parent = card })
	divBar = Kit.Bar({ Parent = card, Position = UDim2.fromOffset(20, 126), Size = UDim2.new(1, -40, 0, 34), ZIndex = 4 })
	nextL = Kit.Label({ Text = "", Position = UDim2.fromOffset(20, 166), Size = UDim2.new(1, -40, 0, 30), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = card })
	Kit.Label({ Text = "WIN RANKED MATCHES TO GAIN RATING, LOSE AND YOU DROP. BEAT STRONGER PLAYERS FOR MORE. DIVISIONS: BRONZE, SILVER, GOLD, PLATINUM, DIAMOND, MYTHIC.", Position = UDim2.fromOffset(20, 200), Size = UDim2.new(1, -40, 0, 70), TextSize = T.Tiny, TextColor3 = C.Dim, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = card })
	-- modes
	local modes = new("Frame", { Name = "Modes", BackgroundTransparency = 1, Position = UDim2.fromOffset(570, 22), Size = UDim2.new(1, -598, 0, 330), ZIndex = 3, Parent = frame })
	Kit.List(modes, 14, true)
	for i, mode in ipairs(Content.PvPModes) do
		modeCard(modes, mode, i)
	end
	ctx.Store.On("ArenaQueue", function(id, waiting, need)
		queued, qWait, qNeed = id, waiting, need
		refreshQueue()
	end)
	-- leaderboard
	local _, lb = Kit.Section({ Parent = frame, Name = "Leaderboard", Title = "Leaderboard (this server)", Icon = "Crown", Position = UDim2.fromOffset(28, 372), Size = UDim2.new(0.5, -40, 1, -394), ZIndex = 3 })
	board = Kit.Scroll({ Parent = lb, Name = "Board", Padding = 6, ZIndex = 3 })
	-- history
	local _, hb = Kit.Section({ Parent = frame, Name = "History", Title = "Match history", Icon = "Scroll", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 372), Size = UDim2.new(0.5, -40, 1, -394), ZIndex = 3 })
	history = Kit.Scroll({ Parent = hb, Name = "HistoryList", Padding = 6, ZIndex = 3 })
end

function Screen.OnShow()
	refreshQueue()
	task.spawn(refreshBoard)
end

function Screen.Refresh(d)
	data = d
	if not divL then
		return
	end
	local div, nextD = Content.DivisionFor(d.Rating or 0)
	divL.Text = string.upper(div.Name)
	divL.TextColor3 = div.Color
	ratingL.Text = "RATING " .. (d.Rating or 0) .. "  -  " .. (d.Kills or 0) .. " KOS"
	if nextD then
		divBar:Set(((d.Rating or 0) - div.Rating) / (nextD.Rating - div.Rating), (d.Rating or 0) .. " / " .. nextD.Rating)
		divBar:SetColor(nextD.Color)
		nextL.Text = "NEXT: " .. string.upper(nextD.Name) .. " AT " .. nextD.Rating
	else
		divBar:Set(1, "TOP DIVISION")
		divBar:SetColor(div.Color)
		nextL.Text = "YOU ARE AT THE TOP"
	end
	Kit.Clear(history)
	local list = d.PvPHistory or {}
	if #list == 0 then
		Kit.Label({ Text = "NO RANKED FIGHTS YET. QUEUE 1V1 OR 2V2 RANKED TO CLIMB!", Size = UDim2.new(1, -16, 0, 60), TextSize = T.Small, TextColor3 = C.Dim, ZIndex = 3, Parent = history })
	end
	for i, h in ipairs(list) do
		local row = Kit.Well({ Size = UDim2.new(1, -16, 0, 50), LayoutOrder = i, ZIndex = 3, Parent = history })
		Kit.Label({ Text = h.Win and "WIN" or "LOSS", Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(90, 50), TextSize = T.Body, TextColor3 = h.Win and C.Green or C.Red, ZIndex = 4, Parent = row })
		Kit.Label({ Text = "VS " .. string.upper(tostring(h.Opp)), Position = UDim2.fromOffset(100, 0), Size = UDim2.new(1, -260, 1, 0), TextSize = T.Small, ZIndex = 4, Parent = row })
		Kit.Label({ Text = string.format("%+d", h.Delta or 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.fromOffset(120, 50), TextSize = T.Body, TextColor3 = (h.Delta or 0) >= 0 and C.Green or C.Red, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = row })
	end
end

return Screen
