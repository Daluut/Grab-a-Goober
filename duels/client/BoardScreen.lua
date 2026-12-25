--[[
	BOARD SCREEN  (StarterPlayerScripts.Duels.BoardScreen)   the global LEADERBOARDS (from PROFILE and RANKED)
	One tab per board in DuelConfig.Online.Boards. WORLD shows the top 100, FRIENDS the friends who are on it.
	Each row: place, portrait, name, rank emblem (ranked boards), the number, win rate, main fighter.
	Opening a tab asks the server (Net "Board" id, friends), which answers from a copy it refreshes every minute.
	SHOW ME / HIDE ME takes your own entry off every board (Net "BoardHide").
	BoardScreen.Build(router, stage, net) -> screen object    BoardScreen.Apply(t)    BoardScreen.Tab
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local NameTag = require(script.Parent:WaitForChild("NameTag"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))

local BoardScreen = { Tab = DuelConfig.Online.Boards[1].Id, Friends = false, Page = 1, Data = {} }
local C = Kit.C
local ROWS = 7
local MEDALS = { C.Gold, Color3.fromRGB(196, 204, 220), Color3.fromRGB(205, 127, 70) } -- first, second, third
local ui = {}
local router, net

-- a long name on a narrow step of the podium: two lines, broken at an underscore when it has one near the middle
local function twoLines(name)
	if #name <= 11 then
		return name
	end
	local cut = math.ceil(#name / 2)
	local at = string.find(name, "_", 5, true)
	cut = at and at >= 5 and #name - at <= 11 and at <= 11 and at or cut
	return string.sub(name, 1, cut) .. "\n" .. string.sub(name, cut + 1)
end

local function fighterOf(name)
	for i, f in ipairs(DuelConfig.Roster) do
		if f.Name == name then
			return i
		end
	end
	return nil
end

local function board()
	for _, b in ipairs(DuelConfig.Online.Boards) do
		if b.Id == BoardScreen.Tab then
			return b
		end
	end
end

local function refresh()
	if not ui.Rows then
		return
	end
	local b = board()
	local t = BoardScreen.Data[b.Id .. (BoardScreen.Friends and "/F" or "")]
	local rows = t and t.Rows or {}
	local pages = math.max(1, math.ceil(#rows / ROWS))
	BoardScreen.Page = math.clamp(BoardScreen.Page, 1, pages)
	for id, tab in pairs(ui.Tabs) do
		tab.BackgroundColor3 = id == b.Id and C.Red or C.Plum
	end
	ui.World.BackgroundColor3 = BoardScreen.Friends and C.Plum or C.Red
	ui.Mates.BackgroundColor3 = BoardScreen.Friends and C.Red or C.Plum
	local me = Players.LocalPlayer
	for i, row in ipairs(ui.Rows) do
		local e = rows[(BoardScreen.Page - 1) * ROWS + i]
		row.F.Visible = e ~= nil
		if e then
			row.Rank.Text = "#" .. tostring(e.Rank)
			NameTag.Set(row.Who, tostring(e.Name), e.OG == true)
			row.Value.Text = tostring(e.Value)
			row.Rate.Text = e.Rate and e.Rate .. "%" or "-"
			row.Main.Text = e.Fighter or "-"
			local you = me and e.UserId == me.UserId
			row.Who.TextColor3 = you and C.Gold or C.Paper
			row.You.Visible = you == true
			local medal = MEDALS[e.Rank]
			row.Chip.BackgroundColor3 = medal or C.Coal
			row.Rank.TextColor3 = medal and C.Ink or C.Dim
			local face = e.UserId > 0 and "rbxthumb://type=AvatarHeadShot&id=" .. e.UserId .. "&w=48&h=48" or ""
			if row.Face.Image ~= face then
				row.Face.Image = face
			end
			RankView.Set(row.Emblem, b.Ladder and Rank.Tier({ Placed = 0, Rp = e.Value }, not BoardScreen.Friends and e.Rank or nil) or 0)
		end
	end
	for place, p in ipairs(ui.Podium) do
		local e = rows[place]
		local id = e and fighterOf(e.Fighter)
		NameTag.Set(p.Who, e and (e.OG and "\n" or "") .. twoLines(tostring(e.Name)) or "-", e ~= nil and e.OG == true)
		p.Art.Label.Visible = id ~= nil
		if id and p.Id ~= id then
			p.Id = id
			FighterArt.Set(p.Art, id)
		end
	end
	ui.ValueHead.Text = b.Unit
	ui.PageText.Text = BoardScreen.Page .. " / " .. pages
	ui.Empty.Visible = #rows == 0
	ui.Empty.Text = not t and "LOADING..." or (BoardScreen.Friends and "NONE OF YOUR FRIENDS IS ON THIS BOARD YET" or "NOBODY IS ON THIS BOARD YET. BE THE FIRST")
	local hide = BoardScreen.Hidden
	ui.Mine.Text = not t and "" or (hide and "YOU ARE HIDDEN" or "YOU: " .. tostring(t.Mine or 0) .. " " .. b.Unit .. "   " .. (t.MyRank and "PLACE #" .. t.MyRank or "NOT IN THE TOP " .. tostring(t.Depth or 100)))
	ui.Hide.Label.Text = hide and "SHOW ME" or "HIDE ME"
end

function BoardScreen.Apply(t)
	if type(t) == "table" and type(t.Id) == "string" then
		BoardScreen.Data[t.Id .. (t.Friends and "/F" or "")] = t
		refresh()
		if t.MyRank and router and router.Current == "Boards" and t.Id == BoardScreen.Tab then
			UiTrack.Step("Board", "OwnRowSeen", t.Id)
		end
	end
end

function BoardScreen.Profile(d)
	BoardScreen.Hidden = type(d) == "table" and type(d.Rank) == "table" and d.Rank.Hide == true
	refresh()
end

local function ask(id, friends)
	BoardScreen.Tab, BoardScreen.Friends, BoardScreen.Page = id, friends, 1
	refresh()
	if net then
		net:FireServer("Board", id, friends)
	end
end

local function turn(by)
	BoardScreen.Page += by
	UISound.Play("Hover")
	refresh()
end

function BoardScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.92, 0.84) })
	Kit.headline(box, "LEADERBOARDS", "Trophy")
	local function button(name, label, x, y, w, h, color, fn)
		local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) }, box)
		Kit.cap(Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.27), Size = UDim2.fromScale(0.88, 0.46) }), 22)
		b.Activated:Connect(fn)
		return b
	end
	ui.Tabs = {}
	local n = #DuelConfig.Online.Boards
	for i, b in ipairs(DuelConfig.Online.Boards) do
		ui.Tabs[b.Id] = button("Tab_" .. b.Id, b.Name, 0.025 + (i - 1) * 0.95 / n, 0.03, 0.95 / n - 0.008, 0.085, C.Plum, function()
			UISound.Play("Select")
			UiTrack.Step("Board", "TabChanged", b.Id)
			ask(b.Id, BoardScreen.Friends)
		end)
	end
	ui.World = button("Btn_WORLD", "WORLD", 0.025, 0.14, 0.16, 0.085, C.Red, function()
		UISound.Play("Select")
		ask(BoardScreen.Tab, false)
	end)
	ui.Mates = button("Btn_FRIENDS", "FRIENDS", 0.193, 0.14, 0.16, 0.085, C.Plum, function()
		UISound.Play("Select")
		ask(BoardScreen.Tab, true)
	end)
	ui.Hide = button("Btn_HIDE", "HIDE ME", 0.815, 0.14, 0.16, 0.085, C.Plum, function()
		UISound.Play("Select")
		net:FireServer("BoardHide", not BoardScreen.Hidden)
	end)
	ui.Mine = Kit.text(box, { Name = "Mine", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.365, 0.163), Size = UDim2.fromScale(0.44, 0.04) })
	-- the columns: where each one starts and how wide it is
	local COL = { Rank = { 0.01, 0.085 }, Who = { 0.19, 0.3 }, Emblem = { 0.5, 0.07 }, Value = { 0.585, 0.11 }, Rate = { 0.705, 0.1 }, Main = { 0.815, 0.18 } }
	local cols = Kit.make("Frame", { Name = "Cols", BackgroundTransparency = 1, Position = UDim2.fromScale(0.335, 0.262), Size = UDim2.fromScale(0.64, 0.027) }, box)
	for k, label in pairs({ Rank = "PLACE", Who = "PLAYER", Value = "", Rate = "WINS", Main = "FIGHTER" }) do
		local t = Kit.text(cols, { Name = k, Text = label, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(COL[k][1], 0), Size = UDim2.fromScale(COL[k][2], 1) })
		if k == "Value" then
			ui.ValueHead = t
		end
	end
	local list = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.335, 0.305), Size = UDim2.fromScale(0.64, 0.56) }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local f = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 0 and 0.75 or 0.45, Position = UDim2.fromScale(0, (i - 1) / ROWS), Size = UDim2.fromScale(1, 0.94 / ROWS), Visible = false }, list)
		local row = { F = f }
		row.Chip = Kit.make("Frame", { Name = "Chip", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.008, 0.14), Size = UDim2.fromScale(0.08, 0.72) }, f)
		row.Face = Kit.make("ImageLabel", { Name = "Face", BackgroundColor3 = C.Coal, Image = "", Position = UDim2.fromScale(0.105, 0.08), Size = UDim2.fromScale(0.1, 0.84) }, f)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, row.Face)
		row.You = Kit.make("Frame", { Name = "You", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.005, 1) }, f)
		for _, k in ipairs({ "Rank", "Who", "Value", "Rate", "Main" }) do
			local t = Kit.text(f, { Name = k, Text = "", TextXAlignment = k == "Rank" and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left, Position = UDim2.fromScale(COL[k][1], 0.3), Size = UDim2.fromScale(COL[k][2], 0.4) })
			Kit.cap(t, 22)
			row[k] = t
		end
		row.Emblem = RankView.Emblem(f, 0, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(COL.Emblem[1], 0.5), Size = UDim2.fromScale(COL.Emblem[2], 0.95) })
		ui.Rows[i] = row
	end
	-- THE PODIUM: the best three, as the fighter each plays most
	local pod = Kit.make("Frame", { Name = "Podium", BackgroundTransparency = 1, Position = UDim2.fromScale(0.025, 0.275), Size = UDim2.fromScale(0.295, 0.585) }, box)
	ui.Podium = {}
	for place, d in ipairs({ { 0.5, 0.4 }, { 0.17, 0.28 }, { 0.83, 0.2 } }) do
		local col = MEDALS[place]
		local blk = Kit.make("Frame", { Name = "Step" .. place, BackgroundColor3 = col:Lerp(C.Navy, 0.72), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(d[1], 1), Size = UDim2.fromScale(0.31, d[2]) }, pod)
		Kit.make("Frame", { Name = "Lip", BackgroundColor3 = col, Size = UDim2.new(1, 0, 0, 3) }, blk)
		Kit.text(blk, { Name = "Place", Text = tostring(place), TextColor3 = col, Position = UDim2.new(0.2, 0, 0, 12), Size = UDim2.new(0.6, 0, 0, 26) })
		local who = Kit.text(blk, { Name = "Who", Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.03, 0.95), Size = UDim2.fromScale(0.94, 0.1 / d[2]), TextWrapped = true })
		local art = FighterArt.Sprite(pod, place, { Name = "Art" .. place, Position = UDim2.fromScale(d[1], 1 - d[2]), Size = UDim2.fromScale(0.62, 0.6), ZIndex = 3 }, nil, false)
		ui.Podium[place] = { F = blk, Who = who, Art = art }
	end
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.4, 0.5), Size = UDim2.fromScale(0.5, 0.08) })
	button("Btn_PREV", "<", 0.025, 0.885, 0.1, 0.085, C.Plum, function()
		turn(-1)
	end)
	ui.PageText = Kit.text(box, { Name = "Page", Text = "", Position = UDim2.fromScale(0.13, 0.907), Size = UDim2.fromScale(0.1, 0.04) })
	button("Btn_NEXT", ">", 0.235, 0.885, 0.1, 0.085, C.Plum, function()
		turn(1)
	end)
	button("Btn_RANKED", "RANKED", 0.5, 0.885, 0.23, 0.085, C.Plum, function()
		UISound.Play("Select")
		router.Go("Rank", "Boards")
	end)
	button("Btn_BACK", "BACK", 0.745, 0.885, 0.23, 0.085, C.Coal, function()
		UISound.Play("Back")
		router.Go("Profile")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		UiTrack.Step("Board", "Opened")
		ask(BoardScreen.Tab, BoardScreen.Friends)
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			UISound.Play("Back")
			router.Go("Profile")
		elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
			turn(1)
		elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
			turn(-1)
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.Right or k == Enum.KeyCode.A or k == Enum.KeyCode.D or k == Enum.KeyCode.DPadLeft or k == Enum.KeyCode.DPadRight then
			local by = (k == Enum.KeyCode.Left or k == Enum.KeyCode.A or k == Enum.KeyCode.DPadLeft) and -1 or 1
			for i, b in ipairs(DuelConfig.Online.Boards) do
				if b.Id == BoardScreen.Tab then
					ask(DuelConfig.Online.Boards[(i - 1 + by) % n + 1].Id, BoardScreen.Friends)
					break
				end
			end
			UISound.Play("Select")
		end
	end
	return self
end

return BoardScreen
