--[[
	SCREEN: RACES
	Left: the selected race (yours by default): symbol, rarity, description, passive, stat multipliers,
	rank path and transformation path. Bottom: all six bloodlines; click one to read about it.
	Right: the Bloodline Rift - roll for a new race (server rolls, with pity), see the odds.
	Rolls are earned by playing (quests, daily streak, tutorial); they are never sold for power.
	OnShow({ First = true }) is the first roll right after creating a fighter.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local info, codex, rollsL, pityBar, rollBtn, firstBanner, continueBtn, riftView
local viewing -- race id shown on the left (nil = yours)
local first = false
local data

local function stars(n)
	return string.rep("*", n)
end

local function showRace(id)
	Kit.Clear(info)
	local d = data
	local r = Config.Races[id]
	if not r then
		return
	end
	local rc = Theme.RarityColor(r.Rarity)
	local mine = d and d.Race == id
	local symBox = Kit.Well({ Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(130, 130), ZIndex = 4, Parent = info })
	symBox:FindFirstChildOfClass("UIStroke").Color = rc
	Icons.Draw(symBox, r.Symbol, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(96, 96), ZIndex = 5 })
	Kit.Label({ Name = "RaceName", Text = string.upper(r.Name), Position = UDim2.fromOffset(170, 14), Size = UDim2.new(1, -190, 0, 50), TextSize = T.H1, TextColor3 = rc, TextStrokeTransparency = 0, ZIndex = 4, Parent = info })
	Kit.Label({ Text = stars(Config.Rarities[r.Rarity].Order) .. "  " .. string.upper(r.Rarity) .. (mine and "  -  YOUR BLOODLINE" or ""), Position = UDim2.fromOffset(170, 64), Size = UDim2.new(1, -190, 0, 30), TextSize = T.Body, TextColor3 = mine and C.Cyan or C.Sub, ZIndex = 4, Parent = info })
	Kit.Label({ Text = string.upper(r.Desc or ""), Position = UDim2.fromOffset(170, 98), Size = UDim2.new(1, -190, 0, 60), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = info })
	local pbox = Kit.Well({ Position = UDim2.fromOffset(20, 166), Size = UDim2.new(1, -40, 0, 96), ZIndex = 4, Parent = info })
	Kit.Label({ Text = "PASSIVE: " .. string.upper(r.Passive), Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 30), TextSize = T.Body, TextColor3 = C.Gold, ZIndex = 5, Parent = pbox })
	Kit.Label({ Text = string.upper(r.PassiveDesc), Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 54), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5, Parent = pbox })
	-- multipliers
	local mrow = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 274), Size = UDim2.new(1, -40, 0, 56), ZIndex = 4, Parent = info })
	Kit.List(mrow, 8, true)
	for i, k in ipairs(Config.StatOrder) do
		local m = r.Mult and r.Mult[k] or 1
		local cell = Kit.Well({ Size = UDim2.new(0.2, -7, 1, 0), LayoutOrder = i, ZIndex = 4, Parent = mrow })
		Kit.Label({ Text = k .. " x" .. string.format("%.2f", m), Size = UDim2.fromScale(1, 1), TextSize = T.Small, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = m > 1 and C.Green or (m < 1 and C.Red or C.Text), ZIndex = 5, Parent = cell })
	end
	-- progression path (ranks) + transformations
	Kit.Label({ Text = "PROGRESSION PATH", Position = UDim2.fromOffset(20, 340), Size = UDim2.fromOffset(400, 28), TextSize = T.Small, TextColor3 = C.Cyan, ZIndex = 4, Parent = info })
	local path = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 372), Size = UDim2.new(1, -40, 0, 70), ZIndex = 4, Parent = info })
	Kit.List(path, 6, true)
	local myRank = d and mine and Config.RaceRank(d.Level) or 0
	for i, name in ipairs(r.Ranks or {}) do
		local got = i <= myRank
		local cell = Kit.Well({ Size = UDim2.new(1 / #r.Ranks, -5, 1, 0), LayoutOrder = i, ZIndex = 4, Parent = path, BackgroundColor3 = got and Color3.fromRGB(34, 64, 74) or C.Inset })
		Kit.Label({ Text = string.upper(name), Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 36), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = got and C.Cyan or C.Sub, ZIndex = 5, Parent = cell })
		Kit.Label({ Text = "LV " .. Config.RaceRankLevels[i], Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 22), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Dim, ZIndex = 5, Parent = cell })
	end
	Kit.Label({ Text = "TRANSFORMATIONS", Position = UDim2.fromOffset(20, 452), Size = UDim2.fromOffset(400, 28), TextSize = T.Small, TextColor3 = C.Cyan, ZIndex = 4, Parent = info })
	local tl = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 484), Size = UDim2.new(1, -40, 0, 64), ZIndex = 4, Parent = info })
	Kit.List(tl, 8, true)
	for i, tr in ipairs(Config.Transformations[id] or {}) do
		local unlocked = mine and d.Level >= tr.Level
		local cell = Kit.Well({ Size = UDim2.new(0.5, -4, 1, 0), LayoutOrder = i, ZIndex = 4, Parent = tl })
		local sw = Kit.new("Frame", { Position = UDim2.fromOffset(10, 14), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = tr.Aura, ZIndex = 5, Parent = cell })
		Kit.Stroke(sw, C.Line, 2)
		Kit.Label({ Text = string.upper(tr.Name), Position = UDim2.fromOffset(56, 4), Size = UDim2.new(1, -64, 0, 30), TextSize = T.Small, TextColor3 = unlocked and C.Text or C.Sub, ZIndex = 5, Parent = cell })
		Kit.Label({ Text = "LV " .. tr.Level .. "  -  x" .. tr.Mult .. " STATS", Position = UDim2.fromOffset(56, 32), Size = UDim2.new(1, -64, 0, 26), TextSize = T.Tiny, TextColor3 = unlocked and C.Green or C.Dim, ZIndex = 5, Parent = cell })
	end
end

local function rebuildCodex()
	Kit.Clear(codex)
	local d = data
	for i, id in ipairs(Config.RaceOrder) do
		local r = Config.Races[id]
		local rc = Theme.RarityColor(r.Rarity)
		local sel = (viewing or (d and d.Race)) == id
		local card = Kit.new("TextButton", { Name = "Race_" .. id, Text = "", AutoButtonColor = false, BackgroundColor3 = sel and C.Raised or C.Inset, Size = UDim2.new(1 / #Config.RaceOrder, -10, 1, 0), LayoutOrder = i, ZIndex = 3, Parent = codex })
		Kit.Stroke(card, sel and C.Frame or rc, sel and 5 or 3)
		Icons.Draw(card, r.Symbol, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(54, 54), ZIndex = 4 })
		Kit.Label({ Text = string.upper(r.Name), Position = UDim2.fromOffset(4, 70), Size = UDim2.new(1, -8, 0, 44), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = card })
		Kit.Label({ Text = string.upper(r.Rarity), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -6), Size = UDim2.new(1, -8, 0, 22), TextSize = T.Tiny, TextColor3 = rc, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = card })
		if d and d.Race == id then
			Icons.Draw(card, "Check", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(22, 22), ZIndex = 5 })
		end
		card.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			viewing = id
			showRace(id)
			rebuildCodex()
		end)
	end
end

local function showOdds()
	local total = 0
	for _, id in ipairs(Config.RaceOrder) do
		total += Config.Races[id].Weight
	end
	Kit.Modal({
		Title = "Odds", Width = 760, Height = 620,
		Content = function(holder)
			local l = Kit.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 102, Parent = holder })
			Kit.List(l, 8)
			for i, id in ipairs(Config.RaceOrder) do
				local r = Config.Races[id]
				local row = Kit.Well({ Size = UDim2.new(1, 0, 0, 56), LayoutOrder = i, ZIndex = 102, Parent = l })
				Icons.Draw(row, r.Symbol, { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(36, 36), ZIndex = 103 })
				Kit.Label({ Text = string.upper(r.Name), Position = UDim2.fromOffset(58, 0), Size = UDim2.fromOffset(320, 56), TextSize = T.Body, TextColor3 = Theme.RarityColor(r.Rarity), ZIndex = 103, Parent = row })
				Kit.Label({ Text = string.format("%.1f%%", r.Weight / total * 100), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.fromOffset(200, 56), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 103, Parent = row })
			end
			Kit.Label({ Text = "PITY: EVERY " .. Config.RacePity .. " ROLLS WITHOUT EPIC OR BETTER GUARANTEES EPIC OR BETTER.", Size = UDim2.new(1, 0, 0, 60), TextSize = T.Tiny, TextColor3 = C.Gold, LayoutOrder = 99, ZIndex = 103, Parent = l })
		end,
	})
end

local function doRoll()
	local d = data
	if not d or (d.RaceSpins or 0) <= 0 then
		Kit.Toast("No rolls left - earn them from quests, daily streaks and the tutorial", C.Red, "Dice")
		return
	end
	local cur = Config.Races[d.Race]
	local function go()
		rollBtn:SetDisabled(true, "Rolling...")
		ctx.Store.Send("SpinRace")
	end
	if not first and cur and Config.Rarities[cur.Rarity].Order >= 4 then
		Kit.Confirm("Roll again?", "You are " .. cur.Rarity .. " " .. cur.Name .. ".\nA new roll replaces your bloodline.", "Roll", go, "Red")
	else
		go()
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new
	local _, left = Kit.Section({ Parent = frame, Name = "RaceInfo", Title = "Bloodline", Icon = "Crest", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -700, 1, -260), ZIndex = 3 })
	info = left
	local _, cbody = Kit.Section({ Parent = frame, Name = "Codex", Title = "All races", Icon = "Book", Position = UDim2.new(0, 28, 1, -222), Size = UDim2.new(1, -700, 0, 200), ZIndex = 3 })
	codex = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -18, 1, -20), ZIndex = 3, Parent = cbody })
	Kit.List(codex, 10, true)
	-- the rift
	local _, rift = Kit.Section({ Parent = frame, Name = "BloodlineRift", Title = "Bloodline Rift", Icon = "Dice", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.new(0, 640, 1, -44), ZIndex = 3, StripColor = Color3.fromRGB(40, 20, 70) })
	local portal = Kit.Well({ Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, 420), ZIndex = 3, Parent = rift, BackgroundColor3 = Color3.fromRGB(22, 12, 48) })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(80, 40, 160), Color3.fromRGB(10, 30, 60)), Parent = portal })
	riftView = ctx.CharacterView.new(portal, { Name = "RiftFighter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(300, 390), ZIndex = 4, ParticleCount = 26 })
	firstBanner = Kit.Label({ Name = "FirstRoll", Text = "", Position = UDim2.fromOffset(24, 446), Size = UDim2.new(1, -48, 0, 60), TextSize = T.Small, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = rift })
	rollsL = Kit.Label({ Name = "Rolls", Text = "", Position = UDim2.fromOffset(24, 506), Size = UDim2.new(1, -48, 0, 36), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = rift })
	Kit.Label({ Text = "EPIC+ GUARANTEED", Position = UDim2.fromOffset(24, 546), Size = UDim2.new(1, -48, 0, 26), TextSize = T.Tiny, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = rift })
	pityBar = Kit.Bar({ Parent = rift, Name = "Pity", Position = UDim2.fromOffset(40, 574), Size = UDim2.new(1, -80, 0, 30), Color = C.Red, ZIndex = 4 })
	rollBtn = Kit.Button({ Parent = rift, Name = "Btn_Roll", Text = "Roll x1", Icon = "Dice", Style = "Gold", Position = UDim2.fromOffset(24, 620), Size = UDim2.new(0.62, -30, 0, 76), TextSize = T.H3, ZIndex = 4, OnClick = doRoll })
	Kit.Button({ Parent = rift, Name = "Btn_Odds", Text = "Odds", Style = "Blue", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 620), Size = UDim2.new(0.38, -12, 0, 76), ZIndex = 4, OnClick = showOdds })
	continueBtn = Kit.Button({ Parent = rift, Name = "Btn_KeepContinue", Text = "Keep & continue", Style = "Green", Icon = "Check", Position = UDim2.fromOffset(24, 712), Size = UDim2.new(1, -48, 0, 70), ZIndex = 4, OnClick = function()
		first = false
		continueBtn.Instance.Visible = false
		ctx.Flow.AfterFirstRoll()
	end })
	continueBtn.Instance.Visible = false
	Kit.Label({ Text = "ROLLS COME FROM QUESTS, DAILY STREAKS AND THE TUTORIAL. NEVER SOLD FOR POWER.", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -12), Size = UDim2.new(1, -48, 0, 50), TextSize = T.Tiny, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = rift })
end

-- called by the flow after the reveal overlay closes
function Screen.AfterReveal()
	viewing = nil
	if rollBtn then
		rollBtn:SetDisabled(false)
		if data then
			Screen.Refresh(data)
		end
	end
end

function Screen.OnShow(arg)
	first = type(arg) == "table" and arg.First == true
	viewing = nil
	continueBtn.Instance.Visible = first
	rollBtn:SetDisabled(false)
end

function Screen.Refresh(d)
	data = d
	if not info then
		return
	end
	riftView:Set(d.Look, d.Race, 0)
	showRace(viewing or d.Race)
	rebuildCodex()
	local spins = d.RaceSpins or 0
	rollsL.Text = "ROLLS LEFT: " .. spins
	rollsL.TextColor3 = spins > 0 and C.Text or C.Red
	pityBar:Set((d.SpinPity or 0) / Config.RacePity, (d.SpinPity or 0) .. " / " .. Config.RacePity)
	if not Screen.Rolling then
		rollBtn:SetDisabled(spins <= 0, "No rolls left")
	end
	firstBanner.Text = first and "YOUR BLOODLINE DECIDES YOUR PASSIVE AND TRANSFORMATIONS. ROLL OR KEEP " .. string.upper(Config.Races[d.Race].Name) .. "." or ""
end

return Screen
