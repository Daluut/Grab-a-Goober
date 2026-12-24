--[[
	REWARD BOX  (StarterPlayerScripts.Duels.RewardBox)   what the match paid, on the results screen
	The server's lines (Net "Rewards", worked out with RewardConfig) come in one after another, each with a tick,
	while the totals count up. MENU MOTION: REDUCED shows them all at once.
	RewardBox.Build(parent)   RewardBox.Set(result | nil)   RewardBox.Step(now, showing)   RewardBox.Note(text)
	RewardBox.Rank(change)   ranked: the points won or lost (Net "Rank"), always the first line; on a wide screen also a
	                         panel with the emblem and a bar that moves (RewardBox.Wide is true while it shows)
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Rank = require(game:GetService("ReplicatedStorage"):WaitForChild("Duels"):WaitForChild("RankConfig"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local Progression = require(game:GetService("ReplicatedStorage").Duels:WaitForChild("Progression"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local RewardBox = { Data = nil, Shown = 0 }
local C = Kit.C
local ui = {}
local GAP = 0.32 -- seconds between lines
local ROWS = 10
local startAt, note

function RewardBox.Build(parent, xpOf)
	ui.XpOf = xpOf
	local box = Kit.panel(parent, { Name = "Rewards", ZIndex = 44 })
	local head = Kit.make("Frame", { Name = "Head", BackgroundTransparency = 1, ZIndex = 45 }, box)
	Kit.text(head, { Name = "Title", Text = "REWARDS", TextColor3 = C.Dim, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left })
	-- the total, and your level with the bar that has grown
	ui.Total = Kit.text(box, { Name = "Total", Text = "", ZIndex = 46, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right })
	ui.TotalXp = Kit.text(box, { Name = "TotalXp", Text = "", ZIndex = 46, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right })
	ui.TotalWord = Kit.text(box, { Name = "TotalWord", Text = "TOTAL", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left })
	ui.Coin = Kit.icon(box, "Coin", C.Gold, { Name = "TotalCoin", ZIndex = 46 })
	ui.LevelText = Kit.text(box, { Name = "Level", Text = "", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left })
	local lv = Kit.make("Frame", { Name = "LevelBar", BackgroundTransparency = 1, ZIndex = 45 }, box)
	ui.LevelBox, ui.LevelBar = lv, Kit.Theme.Meter(lv, { Layers = 2 })
	ui.List = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, ZIndex = 45 }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local r = Kit.make("Frame", { Name = "Row" .. i, BackgroundTransparency = 1, Visible = false, ZIndex = 45 }, ui.List)
		local a = Kit.text(r, { Name = "What", Text = "", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.08), Size = UDim2.fromScale(0.72, 0.86) })
		local b = Kit.text(r, { Name = "Amount", Text = "", ZIndex = 46, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.72, 0.08), Size = UDim2.fromScale(0.28, 0.86) })
		Kit.cap(a, 24)
		Kit.cap(b, 24)
		ui.Rows[i] = { F = r, What = a, Amount = b }
	end
	-- RANKED: your rank's emblem, its name and the points moving from where they were to where they are
	local rk = Kit.panel(parent, { Name = "RankUp", Visible = false, ZIndex = 44 })
	ui.RankBox = rk
	ui.RankIcon = RankView.Emblem(rk, 1, { ZIndex = 46 })
	ui.RankName = Kit.text(rk, { Name = "RankName", Text = "", TextColor3 = C.Gold, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left })
	ui.RankDelta = Kit.text(rk, { Name = "Delta", Text = "", ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Right })
	local back = Kit.make("Frame", { Name = "Back", BackgroundTransparency = 1, ZIndex = 45 }, rk)
	ui.RankBar = Kit.Theme.Meter(back, { Layers = 2 })
	ui.RankLine = Kit.text(rk, { Name = "Line", Text = "", TextColor3 = C.Dim, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left })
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
	if s ~= "" then -- (the XP has its own total, beside your level)
		return s
	end
	if (l.Xp or 0) ~= 0 then
		s = string.format("%+d XP", l.Xp)
	end
	return s
end

-- the ranked panel (a wide screen; a phone has the line in the list): t = how far the points have moved, 0 to 1
local function rankPanel(showing, t)
	local c = RewardBox.Ranked
	local on = showing and c ~= nil and c.Won ~= nil and (c.Placed or 0) <= 0 and (c.Tier or 0) > 0 and not Kit.Compact()
	if ui.RankBox.Visible ~= on then
		ui.RankBox.Visible = on
	end
	RewardBox.Wide = on
	if not on then
		return
	end
	local per, from, to = Rank.PerDivision, c.From or 0, c.To or 0
	local at = math.floor(from + (to - from) * t + 0.5)
	RankView.Set(ui.RankIcon, c.Tier)
	ui.RankName.Text = Rank.Name(c.Tier, c.Div)
	ui.RankDelta.Text = c.Saved and "SAFE" or string.format("%+d RP", to - from)
	local up = to >= from
	ui.RankDelta.TextColor3 = up and Color3.fromRGB(111, 203, 92) or C.Red
	local top = at >= Rank.TopRp
	local base = math.floor(math.min(from, to) / per) * per
	local function share(v)
		return top and 1 or math.clamp((v - base) / per, 0, 1)
	end
	-- what was won shows light at the end of the bar; what was lost shows red
	ui.RankBar:Draw({ { share(math.max(at, from)), up and C.Paper or C.Red }, { share(math.min(at, from)), C.Gold } })
	ui.RankLine.Text = at .. " RP" .. (top and "" or "   " .. (math.floor(at / per) + 1) * per - at .. " TO THE NEXT STEP")
end

-- your level, with the bar growing by what this match gave (gain = how much of it has been counted so far)
local function level(gain, whole)
	local xp = ui.XpOf and ui.XpOf()
	local on = xp ~= nil and RewardBox.Data ~= nil
	ui.LevelBox.Visible, ui.LevelText.Visible = on, on
	if not on then
		return
	end
	local was = math.max(0, xp - whole)
	local lv, into, need = Progression.LevelOf(was + gain)
	local up = lv > Progression.LevelOf(was)
	if up and not ui.Levelled then -- LEVEL UP: once, with a burst
		PixelFx.Play(ui.LevelBox, "Lantern", C.Gold, { Fps = 12, ZIndex = 49 }).Box.Size = UDim2.fromScale(1, 8)
		UISound.Play("Lantern")
	end
	ui.Levelled = up
	ui.LevelText.Text = (up and "LEVEL UP " or "LEVEL ") .. lv
	ui.LevelText.TextColor3 = up and C.Gold or C.Paper
	ui.LevelBar:Draw({ { need > 0 and into / need or 1, C.Gold } })
end

function RewardBox.Step(now, showing)
	if not ui.Box then
		return
	end
	rankPanel(showing, (Kit.ReduceMotion or not startAt) and 1 or math.clamp((now - startAt - 0.6) / 1.2, 0, 1))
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
			ui.Rows[1].F.Position, ui.Rows[1].F.Size = UDim2.new(), UDim2.fromScale(1, 0.2)
			ui.Rows[1].What.Text, ui.Rows[1].Amount.Text = note, ""
			ui.Total.Text, ui.TotalXp.Text = "", ""
		end
		ui.Coin.Visible, ui.TotalWord.Visible = false, false
		level(0, 0)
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
	-- five lines at a readable size; it scrolls up as more come, then goes round so each one can be read
	local h = 1 / 5
	local off = math.max(0, shown - 5)
	if shown >= n and n > 5 and not Kit.ReduceMotion then
		local extra = n - 5
		local k = math.floor((now - startAt - 0.5 - n * GAP) / 1.5) % (2 * extra)
		off = extra - (k <= extra and k or 2 * extra - k)
	end
	local coins, xp = 0, 0
	for i, r in ipairs(ui.Rows) do
		local l = d.Lines[i]
		r.F.Visible = i > off and i <= off + 5 and i <= shown and l ~= nil
		if i <= shown and l ~= nil then
			r.F.Position, r.F.Size = UDim2.fromScale(0, (i - 1 - off) * h), UDim2.fromScale(1, h)
			r.What.Text, r.Amount.Text = l.Text, amount(l)
			r.What.Size = UDim2.fromScale(r.Amount.Text == "" and 1 or (Kit.Compact() and 0.76 or 0.72), 0.86)
			r.What.TextColor3 = (l.Coins or 0) < 0 and C.Dim or C.Paper
			-- the newest line counts up into the totals
			local k = i == shown and math.clamp(at - (i - 1), 0, 1) or 1
			coins += math.floor((l.Coins or 0) * k + 0.5)
			xp += math.floor((l.Xp or 0) * k + 0.5)
		end
	end
	ui.Total.Text, ui.TotalXp.Text = tostring(coins), string.format("+%d XP", xp)
	ui.Coin.Visible, ui.TotalWord.Visible = true, true
	level(xp, d.Xp or xp)
end

return RewardBox
