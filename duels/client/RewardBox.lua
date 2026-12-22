--[[
	REWARD BOX  (StarterPlayerScripts.Duels.RewardBox)   what the match paid, on the results screen
	The server's lines (Net "Rewards", worked out with RewardConfig) come in one after another, each with a tick,
	while the totals count up. MENU MOTION: REDUCED shows them all at once.
	RewardBox.Build(parent)   RewardBox.Set(result | nil)   RewardBox.Step(now, showing)   RewardBox.Note(text)
	RewardBox.Rank(change)   ranked: the points won or lost (Net "Rank"), always the first line
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Rank = require(game:GetService("ReplicatedStorage"):WaitForChild("Duels"):WaitForChild("RankConfig"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local RewardBox = { Data = nil, Shown = 0 }
local C = Kit.C
local ui = {}
local GAP = 0.32 -- seconds between lines
local ROWS = 10
local startAt, note

function RewardBox.Build(parent)
	local box = Kit.make("Frame", { Name = "Rewards", BackgroundColor3 = Color3.fromRGB(30, 26, 44), BorderSizePixel = 0, Position = UDim2.fromScale(0.52, 0.575), Size = UDim2.fromScale(0.4, 0.25), ZIndex = 44 }, parent)
	Kit.make("UIStroke", { Color = Color3.fromRGB(8, 8, 14), Thickness = 3 }, box)
	local head = Kit.make("Frame", { Name = "Head", BackgroundColor3 = Color3.fromRGB(8, 8, 14), BorderSizePixel = 0, Size = UDim2.fromScale(1, 0.2), ZIndex = 45 }, box)
	Kit.text(head, { Name = "Title", Text = "REWARDS", TextColor3 = C.Gold, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.36, 0.6) })
	ui.Total = Kit.text(head, { Name = "Total", Text = "", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.4, 0.2), Size = UDim2.fromScale(0.56, 0.6) })
	ui.List = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.25), Size = UDim2.fromScale(0.92, 0.72), ZIndex = 45 }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local r = Kit.make("Frame", { Name = "Row" .. i, BackgroundTransparency = 1, Visible = false, ZIndex = 45 }, ui.List)
		local a = Kit.text(r, { Name = "What", Text = "", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.12), Size = UDim2.fromScale(0.64, 0.7) })
		local b = Kit.text(r, { Name = "Amount", Text = "", ZIndex = 46, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.65, 0.12), Size = UDim2.fromScale(0.35, 0.7) })
		Kit.cap(a, 24)
		Kit.cap(b, 24)
		ui.Rows[i] = { F = r, What = a, Amount = b }
	end
	ui.Box = box
	return box
end

-- nil = a new match: nothing to show yet
function RewardBox.Set(t)
	RewardBox.Data = type(t) == "table" and type(t.Lines) == "table" and t or nil
	RewardBox.Shown, startAt = 0, nil
	note = nil
	if t == nil then
		RewardBox.Ranked = nil
	end
	local c = RewardBox.Ranked
	if RewardBox.Data and c and c.Won ~= nil then
		local l = { Text = "RANK: " .. Rank.Name(c.Tier, c.Div), Coins = 0, Xp = 0, Amount = string.format("%+d RP", c.Delta or 0) }
		if c.Saved then
			l.Text, l.Amount = "YOUR TEAMMATE LEFT", "NO RP LOST"
		elseif c.Kept then
			l.Text = "RANK PROTECTED"
		elseif c.Revealed then
			l.Amount = c.To .. " RP"
		elseif (c.Placed or 0) > 0 then
			l.Text, l.Amount = "PLACEMENT MATCH", c.Placed .. " TO GO"
		end
		local copy = table.clone(RewardBox.Data)
		copy.Lines = table.clone(copy.Lines)
		table.insert(copy.Lines, 1, l)
		RewardBox.Data = copy
	end
end

function RewardBox.Rank(c)
	RewardBox.Ranked = type(c) == "table" and c or nil
end

function RewardBox.Note(text)
	note = text
end

local function amount(l)
	if l.Amount then
		return l.Amount
	end
	local s = (l.Coins or 0) ~= 0 and string.format("%+d", l.Coins) or ""
	if (l.Xp or 0) ~= 0 then
		s ..= (s ~= "" and "  " or "") .. string.format("%+d XP", l.Xp)
	end
	return s
end

function RewardBox.Step(now, showing)
	if not ui.Box then
		return
	end
	local d = RewardBox.Data
	ui.Box.Visible = showing and (d ~= nil or note ~= nil)
	if not showing then
		return
	end
	if not d then
		for i, r in ipairs(ui.Rows) do
			r.F.Visible = i == 1 and note ~= nil
		end
		if note then
			ui.Rows[1].F.Size = UDim2.fromScale(1, 0.25)
			ui.Rows[1].What.Text, ui.Rows[1].Amount.Text = note, ""
			ui.Total.Text = ""
		end
		return
	end
	startAt = startAt or now
	local n = math.min(#d.Lines, ROWS)
	local at = Kit.ReduceMotion and math.huge or (now - startAt - 0.5) / GAP
	local shown = math.clamp(math.floor(at) + 1, 0, n)
	if shown > RewardBox.Shown then
		UISound.Play("Hover")
	end
	RewardBox.Shown = shown
	local h = 1 / math.max(5, n)
	local coins, xp = 0, 0
	for i, r in ipairs(ui.Rows) do
		local l = d.Lines[i]
		r.F.Visible = i <= shown and l ~= nil
		if r.F.Visible then
			r.F.Position, r.F.Size = UDim2.fromScale(0, (i - 1) * h), UDim2.fromScale(1, h)
			r.What.Text, r.Amount.Text = l.Text, amount(l)
			r.What.TextColor3 = (l.Coins or 0) < 0 and C.Dim or C.Paper
			-- the newest line counts up into the totals
			local k = i == shown and math.clamp(at - (i - 1), 0, 1) or 1
			coins += math.floor((l.Coins or 0) * k + 0.5)
			xp += math.floor((l.Xp or 0) * k + 0.5)
		end
	end
	ui.Total.Text = coins .. " COINS  " .. xp .. " XP"
end

return RewardBox
