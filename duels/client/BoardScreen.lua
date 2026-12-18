--[[
	BOARD SCREEN  (StarterPlayerScripts.Duels.BoardScreen)   the global LEADERBOARDS (opened from PROFILE)
	One tab per board in DuelConfig.Online.Boards (ONLINE WINS, BEST WIN STREAK). Opening a tab asks the
	server (Net "Board" id); the answer (Net "Board" { Id, Name, Rows, Mine }) fills the top rows and your
	own number. Boards count online matches against real players only. Boards refresh every couple of
	minutes on the server, so a new win can take a moment to show.
	BoardScreen.Build(router, stage, net) -> screen object    BoardScreen.Apply(t)    BoardScreen.Tab
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local BoardScreen = { Tab = DuelConfig.Online.Boards[1].Id, Data = {} }
local C = Kit.C
local ROWS = 12
local MEDALS = { C.Gold, Color3.fromRGB(196, 204, 220), Color3.fromRGB(205, 127, 70) } -- first, second, third
local ui = {}
local router, net

local function refresh()
	if not ui.Rows then
		return
	end
	local t = BoardScreen.Data[BoardScreen.Tab]
	for id, b in pairs(ui.Tabs) do
		b.BackgroundColor3 = id == BoardScreen.Tab and C.Red or C.Navy
	end
	local me = Players.LocalPlayer
	for i, row in ipairs(ui.Rows) do
		local e = t and t.Rows and t.Rows[i]
		row.Visible = e ~= nil
		if e then
			row.Rank.Text = "#" .. tostring(e.Rank)
			row.Who.Text = tostring(e.Name)
			row.Value.Text = tostring(e.Value)
			local you = me and e.UserId == me.UserId
			row.Who.TextColor3 = you and C.Gold or C.Paper
			row.You.Visible = you == true
			local medal = MEDALS[e.Rank]
			row.Chip.BackgroundColor3 = medal or C.Coal
			row.Rank.TextColor3 = medal and C.Ink or C.Dim
		end
	end
	for _, b in ipairs(DuelConfig.Online.Boards) do
		if b.Id == BoardScreen.Tab then
			ui.ValueHead.Text = b.Name
		end
	end
	ui.Empty.Visible = not (t and t.Rows and #t.Rows > 0)
	ui.Empty.Text = t and "NO ONE ON THIS BOARD YET. WIN AN ONLINE DUEL TO BE THE FIRST." or "LOADING..."
	ui.Mine.Text = t and ("YOU: " .. tostring(t.Mine or 0)) or ""
end

function BoardScreen.Apply(t)
	if type(t) == "table" and type(t.Id) == "string" then
		BoardScreen.Data[t.Id] = t
		refresh()
	end
end

local function ask(id)
	BoardScreen.Tab = id
	refresh()
	if net then
		net:FireServer("Board", id)
	end
end

function BoardScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.86) })
	Kit.header(box, { Title = "LEADERBOARDS", Icon = "Trophy", Sub = "ONLINE DUELS AGAINST PLAYERS ONLY", Aspect = (0.5 * 16) / (0.86 * 9) })
	ui.Tabs = {}
	for i, b in ipairs(DuelConfig.Online.Boards) do
		local t = Kit.make("TextButton", { Name = "Tab_" .. b.Id, Text = "", AutoButtonColor = true, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.05 + (i - 1) * 0.46, 0.175), Size = UDim2.fromScale(0.44, 0.055) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, t)
		Kit.text(t, { Name = "Label", Text = b.Name, Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.88, 0.6) })
		t.Activated:Connect(function()
			UISound.Play("Select")
			ask(b.Id)
		end)
		ui.Tabs[b.Id] = t
	end
	local cols = Kit.make("Frame", { Name = "Cols", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.25), Size = UDim2.fromScale(0.9, 0.03) }, box)
	Kit.text(cols, { Name = "Rank", Text = "RANK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0), Size = UDim2.fromScale(0.14, 1) })
	Kit.text(cols, { Name = "Who", Text = "PLAYER", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.19, 0), Size = UDim2.fromScale(0.4, 1) })
	ui.ValueHead = Kit.text(cols, { Name = "Value", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.6, 0), Size = UDim2.fromScale(0.38, 1) })
	local list = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.29), Size = UDim2.fromScale(0.9, 0.54) }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local row = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 0 and 0.75 or 0.45, Position = UDim2.fromScale(0, (i - 1) / ROWS), Size = UDim2.fromScale(1, 0.92 / ROWS), Visible = false }, list)
		Kit.make("Frame", { Name = "Chip", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.01, 0.1), Size = UDim2.fromScale(0.14, 0.8) }, row)
		Kit.text(row, { Name = "Rank", Text = "", Position = UDim2.fromScale(0.02, 0.2), Size = UDim2.fromScale(0.12, 0.6) })
		Kit.make("Frame", { Name = "You", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.008, 1) }, row)
		Kit.text(row, { Name = "Who", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.19, 0.2), Size = UDim2.fromScale(0.55, 0.6) })
		Kit.text(row, { Name = "Value", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.78, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
		ui.Rows[i] = row
	end
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.1) })
	local mine = Kit.make("Frame", { Name = "MineBar", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Position = UDim2.fromScale(0.05, 0.85), Size = UDim2.fromScale(0.62, 0.065) }, box)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0.012, 1) }, mine)
	ui.Mine = Kit.text(box, { Name = "Mine", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.865), Size = UDim2.fromScale(0.55, 0.035) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.95, 0.915), Size = UDim2.fromScale(0.24, 0.065) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Profile")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		ask(BoardScreen.Tab)
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Profile")
		end
	end
	return self
end

return BoardScreen
