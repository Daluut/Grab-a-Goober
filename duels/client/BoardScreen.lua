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
			row.Rank.TextColor3 = e.Rank <= 3 and C.Gold or C.Dim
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
	Kit.text(box, { Name = "Head", Text = "LEADERBOARDS", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.03), Size = UDim2.fromScale(0.5, 0.06) })
	Kit.text(box, { Name = "Note", Text = "ONLINE DUELS AGAINST PLAYERS ONLY", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.095), Size = UDim2.fromScale(0.6, 0.03) })
	ui.Tabs = {}
	for i, b in ipairs(DuelConfig.Online.Boards) do
		local t = Kit.make("TextButton", { Name = "Tab_" .. b.Id, Text = "", AutoButtonColor = true, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.05 + (i - 1) * 0.46, 0.14), Size = UDim2.fromScale(0.44, 0.06) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, t)
		Kit.text(t, { Name = "Label", Text = b.Name, Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.88, 0.6) })
		t.Activated:Connect(function()
			UISound.Play("Select")
			ask(b.Id)
		end)
		ui.Tabs[b.Id] = t
	end
	local list = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.23), Size = UDim2.fromScale(0.9, 0.58) }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local row = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Coal, BackgroundTransparency = i % 2 == 0 and 0.6 or 0.25, Position = UDim2.fromScale(0, (i - 1) / ROWS), Size = UDim2.fromScale(1, 1 / ROWS), Visible = false }, list)
		Kit.text(row, { Name = "Rank", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.15), Size = UDim2.fromScale(0.12, 0.7) })
		Kit.text(row, { Name = "Who", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.16, 0.15), Size = UDim2.fromScale(0.6, 0.7) })
		Kit.text(row, { Name = "Value", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.78, 0.15), Size = UDim2.fromScale(0.2, 0.7) })
		ui.Rows[i] = row
	end
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.1) })
	ui.Mine = Kit.text(box, { Name = "Mine", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.84), Size = UDim2.fromScale(0.5, 0.05) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.95, 0.97), Size = UDim2.fromScale(0.24, 0.06) }, box)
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
