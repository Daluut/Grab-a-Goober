--[[
	PLAY SCREEN  (StarterPlayerScripts.Duels.PlayScreen)   choose a mode
	Left: the FEATURE panel for the mode under the cursor. Its name, what it is, two
	true lines about it, its tags (SOLO / CPU / ONLINE / FRIENDS), its icon, a big START, and THE SNIPPET: a short, fast
	bout on a stage that shows what the mode is (MenuFight): 1V1, 2V2 with four fighters (their shadows in the
	side's colour), your own fighter against a CPU, or your fighter practising on a dummy. MENU MOTION STILL: a
	still picture of it.
	Right: the modes as cards, a fighter on each: the four online ones, then ARCADE / VS CPU / PRIVATE MATCH,
	then TRAINING / TUTORIAL. A ranked mode that is still closed says why. The tile under the cursor rises, lights up in its colour; the others dim.
	The mode you played last wears a gold LAST PLAYED tag.
	Bottom: CPU LEVEL (EASY / NORMAL / HARD, lit for the modes that use it), BACK, and keycap hints.
	Arrows / d-pad move, ENTER / A starts, L / Y changes the CPU level, BACKSPACE / B goes back (Esc is Roblox's own menu).
	Load-in: the panel slides in from the left, the tiles from the right 40 ms apart. MENU MOTION STILL
	(Kit.StillMenus) and REDUCE FLASHES (Kit.ReduceMotion) draw it settled.

	PlayScreen.Build(router, stage) -> screen object (OnShow, Step, OnKey)
	PlayScreen.Modes   the modes, in tile order
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local RankScreen = require(script.Parent:WaitForChild("RankScreen"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local MapSelect = require(script.Parent:WaitForChild("MapSelect"))
local Maps = require(RS.Duels:WaitForChild("Maps"))

local C = Kit.C
local PlayScreen = {}

-- Row = which tile row; Level = uses the CPU level
PlayScreen.Modes = {
	{ Id = "Casual1", Face = 9, Label = "CASUAL 1V1", Icon = "Fight", Accent = Color3.fromRGB(92, 232, 246), Row = 1, Queue = true,
		Text = "ONE AGAINST ONE",
		Info = { "BEST OF 3 AGAINST A REAL PLAYER", "NO RANK ON THE LINE" }, Tags = { "ONLINE", "1V1" } },
	{ Id = "Casual2", Face = 10, Label = "CASUAL 2V2", Icon = "Select", Accent = Color3.fromRGB(96, 214, 110), Row = 1, Queue = true,
		Text = "TWO AGAINST TWO",
		Info = { "ALONE OR WITH A FRIEND", "NO RANK ON THE LINE" }, Tags = { "ONLINE", "2V2" } },
	{ Id = "Ranked1", Face = 15, Label = "RANKED 1V1", Icon = "Trophy", Accent = Color3.fromRGB(255, 200, 92), Row = 1, Queue = true, Ranked = true,
		Text = "CLIMB THE LADDER",
		Info = { "PLAYERS OF YOUR SKILL, NEVER A CPU", "LEAVING COSTS RANK POINTS" }, Tags = { "ONLINE", "1V1", "RANKED" } },
	{ Id = "Ranked2", Face = 12, Label = "RANKED 2V2", Icon = "Trophy", Accent = Color3.fromRGB(240, 150, 60), Row = 1, Queue = true, Ranked = true,
		Text = "CLIMB TOGETHER",
		Info = { "ITS OWN LADDER, ALONE OR AS A PAIR", "LEAVING COSTS RANK POINTS" }, Tags = { "ONLINE", "2V2", "RANKED" } },
	{ Id = "Arcade", Face = 5, Label = "ARCADE", Icon = "Star", Accent = Color3.fromRGB(226, 64, 72), Row = 2,
		Text = DuelConfig.Arcade.Stages .. " RIVALS IN A ROW",
		Info = { DuelConfig.Arcade.Stages .. " CPU RIVALS, ONE AFTER ANOTHER", "THEY GET TOUGHER: EASY TO HARD" }, Tags = { "SOLO", "CPU" } },
	{ Id = "Cpu", Face = 8, Label = "VS CPU", Icon = "Fight", Accent = Color3.fromRGB(170, 96, 240), Row = 2, Level = true,
		Text = "BEST OF 3 VS A CPU",
		Info = { "ONE FIGHT, BEST OF 3 ROUNDS", "YOU PICK THE RIVAL AND THE STAGE" }, Tags = { "SOLO", "CPU" } },
	{ Id = "Party", Face = 1, Label = "PRIVATE MATCH", Icon = "Select", Accent = Color3.fromRGB(240, 100, 170), Row = 2,
		Text = "FRIENDS, WITH A CODE",
		Info = { "1V1, 2V2 OR KNOCKOUT, YOUR RULES", "JUST FOR FUN: NO REWARDS" }, Tags = { "FRIENDS" } },
	{ Id = "Train", Face = 3, Label = "TRAINING", Icon = "Train", Accent = Color3.fromRGB(120, 150, 250), Row = 3, Level = true,
		Text = "PRACTISE YOUR COMBOS",
		Info = { "ANY FIGHTER AGAINST A CPU PARTNER", "THE PAUSE MENU SETS WHAT IT DOES" }, Tags = { "SOLO", "PRACTICE" } },
	{ Id = "Tutorial", Face = 13, Label = "TUTORIAL", Icon = "Tutorial", Accent = Color3.fromRGB(240, 150, 60), Row = 3,
		Text = "LEARN TO PLAY",
		Info = { "EVERY BUTTON, ONE STEP AT A TIME", "START HERE IF YOU ARE NEW" }, Tags = { "SOLO", "GUIDE" } },
}

-- THE SNIPPET of each mode: Kind "1v1" | "2v2" | "you" (your fighter against someone) | "dummy"; Rate = speed, Hp and
-- Timeout keep it short, Hold = seconds from the K.O. to the next one
PlayScreen.Snippet = { Rate = 1.5, Hp = 55, Timeout = 14, Hold = 1.7, Pause = 0.35, Lift = 0.5, Inset = 1.6, Room = 3 }
PlayScreen.Shows = { Casual1 = "1v1", Casual2 = "2v2", Ranked1 = "1v1", Ranked2 = "2v2", Arcade = "you", Cpu = "you", Party = "1v1", Train = "dummy", Tutorial = "dummy" }
local rng = Random.new()

local ROW_H = { 0.4, 0.31, 0.22 } -- shares of the grid's height
local ROW_GAP, COL_GAP = 0.035, 0.022

local function ease(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function outBack(t)
	t = math.clamp(t, 0, 1)
	return 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2
end
local function settled()
	return Kit.StillMenus or Kit.ReduceMotion
end

function PlayScreen.Build(router, stage)
	local self = { Cursor = 1, Tiles = {}, Faces = {}, Enter = true }
	local modes = PlayScreen.Modes

	-- the whole screen lives in "Box" (the router gives it its small entrance lift)
	local box = Kit.make("Frame", { Name = "Box", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage)

	-- BACKDROP: a midnight veil and one soft wide light in the mode's colour -----------------------------------
	Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, Position = UDim2.fromScale(-1.5, -0.5), Size = UDim2.fromScale(4, 2) }, box)
	self.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0.2, -0.1), Size = UDim2.fromScale(1.1, 1.2) }, box)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.62), NumberSequenceKeypoint.new(1, 1) }) }, self.Band)

	-- HEADER ------------------------------------------------------------------------------------------------------
	Kit.text(box, { Name = "Title", Text = "PLAY", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.035, 0.05), Size = UDim2.fromScale(0.13, 0.06) })
	self.Sub = Kit.text(box, { Name = "Sub", Text = "CHOOSE A MODE", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.43, 0.075), Size = UDim2.fromScale(0.3, 0.026) })

	-- FEATURE panel ---------------------------------------------------------------------------------------------
	local feat = Kit.make("Frame", { Name = "Feature", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.12, Position = UDim2.fromScale(0.035, 0.165), Size = UDim2.fromScale(0.36, 0.69) }, box)
	Kit.Theme.Board(feat)
	self.ModeName = Kit.text(feat, { Name = "ModeName", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.06), Size = UDim2.fromScale(0.72, 0.08) })
	self.ModeLine = Kit.text(feat, { Name = "Line", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.17), Size = UDim2.fromScale(0.86, 0.04) })
	self.InfoLines = {}
	for i = 1, 2 do
		self.InfoLines[i] = Kit.text(feat, { Name = "Info" .. i, Text = "", TextColor3 = Color3.fromRGB(206, 212, 236), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.24 + (i - 1) * 0.05), Size = UDim2.fromScale(0.86, 0.034) })
	end
	local tags = Kit.make("Frame", { Name = "Tags", BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.365), Size = UDim2.fromScale(0.86, 0.05) }, feat)
	self.Chips = {}
	for i = 1, 3 do
		local chip = Kit.slant(tags, { Name = "Chip" .. i, BackgroundColor3 = C.Plum, Position = UDim2.fromScale((i - 1) * 0.29, 0), Size = UDim2.fromScale(0.26, 1) })
		local t = Kit.text(chip, { Name = "T", Text = "", TextColor3 = C.Paper, Position = UDim2.fromScale(0.08, 0.27), Size = UDim2.fromScale(0.84, 0.46) })
		self.Chips[i] = { F = chip, T = t }
	end
	-- the mode's icon, beside its name
	local art = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, Position = UDim2.fromScale(0.835, 0.045), Size = UDim2.fromScale(0.13, 0.13) }, feat)
	self.ArtIcons = {}
	for _, m in ipairs(modes) do
		self.ArtIcons[m.Id] = Kit.icon(art, m.Icon, m.Accent, { Name = "Art_" .. m.Id, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), ZIndex = 3 })
	end
	self.ArtBox = art
	-- THE SNIPPET: a window onto a stage, and a short fast bout in it
	local view = Kit.make("Frame", { Name = "Snippet", BackgroundColor3 = C.Ink, ClipsDescendants = true, Position = UDim2.fromScale(0.07, 0.45), Size = UDim2.fromScale(0.86, 0.39), ZIndex = 2 }, feat)
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 1 }, view)
	local set = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, view)
	local veil = Kit.make("Frame", { Name = "Veil", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), ZIndex = 14 }, view)
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.55, 0), NumberSequenceKeypoint.new(1, 0.4) }) }, veil)
	local ring = Kit.make("Frame", { Name = "Ring", BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.03), Size = UDim2.fromScale(0.96, 0.92), ZIndex = 15 }, view)
	local SN = PlayScreen.Snippet
	self.Bout = MenuFight.new(ring, { Plain = true, Four = true, Z = 15, Lift = SN.Lift, Calls = true, Rate = SN.Rate, Hold = SN.Hold, Pick = function()
		local kind = PlayScreen.Shows[modes[self.Cursor].Id]
		local n = #DuelConfig.Roster
		local a = (kind == "you" or kind == "dummy") and router.Chosen or rng:NextInteger(1, n)
		local all = { a }
		while #all < 4 do -- (four different fighters)
			local x = rng:NextInteger(1, n)
			if not table.find(all, x) then
				table.insert(all, x)
			end
		end
		return a, all[2], { Partners = kind == "2v2" and { all[3], all[4] } or nil, Dummy = kind == "dummy", Hp = SN.Hp, Timeout = SN.Timeout, Inset = SN.Inset, Room = SN.Room }
	end })
	local demo = Kit.slant(view, { Name = "Demo", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, Position = UDim2.fromScale(0.02, 0.035), Size = UDim2.fromScale(0.2, 0.095), ZIndex = 30 })
	Kit.text(demo, { Name = "T", Text = "CPU DEMO", TextColor3 = C.Paper, ZIndex = 31, Position = UDim2.fromScale(0.1, 0.22), Size = UDim2.fromScale(0.8, 0.56) })
	self.Demo, self.View = demo, view
	-- the stage behind it: each mode has its own (made the first time it is shown)
	local sets, stages = {}, Maps.List()
	function self:SetStage(i)
		if not sets[i] then
			sets[i] = MapSelect.Thumb(set, stages[(i - 1) % #stages + 1], "Set" .. i, 2)
			sets[i].ZIndex += 2 -- (over the window's dark ground, under the veil and the fighters)
			for _, d in ipairs(sets[i]:GetDescendants()) do
				if d:IsA("GuiObject") then
					d.ZIndex += 2
				end
			end
		end
		for k, s in pairs(sets) do
			s.Visible = k == i
		end
	end
	-- RANKED only: the ladder and its rewards
	self.LadderBtn = Kit.make("TextButton", { Name = "Btn_LADDER", Text = "", AutoButtonColor = true, Visible = false, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.65, 0.87), Size = UDim2.fromScale(0.28, 0.095), ZIndex = 5 }, feat)
	Kit.text(self.LadderBtn, { Name = "Label", Text = "REWARDS", ZIndex = 6, Position = UDim2.fromScale(0.08, 0.32), Size = UDim2.fromScale(0.84, 0.36) })
	self.LadderBtn.Activated:Connect(function()
		UISound.Play("Select")
		RankScreen.Ladder = modes[self.Cursor].Id == "Ranked2" and "Two" or "One"
		router.Go("Rank", "Play")
	end)
	-- START: the big button
	local start = Kit.make("TextButton", { Name = "Btn_START", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.87), Size = UDim2.fromScale(0.86, 0.095), ZIndex = 5 }, feat)
	start:SetAttribute("NoSkin", true)
	self.StartPlate = Kit.slant(start, { Name = "Plate", BackgroundColor3 = C.Red, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	self.StartLabel = Kit.text(start, { Name = "Label", Text = "START", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.27), Size = UDim2.fromScale(0.5, 0.46), ZIndex = 6 })
	local skc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.96, 0.5), Size = UDim2.fromScale(0.18, 0.5), ZIndex = 6 }, start)
	Kit.text(skc, { Name = "K", Text = "ENTER", ZIndex = 7, Position = UDim2.fromScale(0.1, 0.25), Size = UDim2.fromScale(0.8, 0.5) })
	start.Activated:Connect(function()
		self:Activate(self.Cursor)
	end)
	self.Start = start
	self.Feature = feat

	-- MODE TILES --------------------------------------------------------------------------------------------------
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.43, 0.165), Size = UDim2.fromScale(0.535, 0.69) }, box)
	self.Grid = grid
	local rows = {}
	for i, m in ipairs(modes) do
		rows[m.Row] = rows[m.Row] or {}
		table.insert(rows[m.Row], i)
	end
	self.Rows = rows
	local y = 0
	for r, list in ipairs(rows) do
		local h = ROW_H[r]
		local n = #list
		local w = (1 - COL_GAP * (n - 1)) / n
		for k, i in ipairs(list) do
			local m = modes[i]
			local x = (k - 1) * (w + COL_GAP)
			local big = n <= 2
			local b = Kit.make("TextButton", { Name = "Btn_" .. m.Label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) }, grid)
			b:SetAttribute("NoSkin", true)
			local R = UDim.new(0, 12)
			local glow = Kit.make("Frame", { Name = "Glow", BackgroundColor3 = m.Accent, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 12, 1, 12) }, b)
			Kit.make("UICorner", { CornerRadius = UDim.new(0, 18) }, glow)
			local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Navy, Size = UDim2.fromScale(1, 1) }, b)
			Kit.make("UICorner", { CornerRadius = R }, plate)
			-- the mode's colour as a light from the right, and a fighter who stands for the mode in it
			local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = m.Accent, ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, b)
			Kit.make("UICorner", { CornerRadius = R }, band)
			Kit.make("UIGradient", { Rotation = n > 3 and -90 or 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.9), NumberSequenceKeypoint.new(1, 0.45) }) }, band)
			local tall = n > 3
			if m.Face then
				local who = FighterArt.Sprite(band, m.Face, { Name = "Who", Position = tall and UDim2.fromScale(0.55, 1.2) or UDim2.fromScale(big and 0.84 or 0.8, big and 1.75 or 1.2), Size = tall and UDim2.fromScale(1.8, 1.05) or UDim2.fromScale(0.8, big and 1.7 or 1.15) }, nil, false)
				who.NoSettle, who.Still = true, true
				self.Faces[i] = who
			end
			local foot = Kit.make("Frame", { Name = "Foot", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0, tall and 0.4 or 0), Size = UDim2.fromScale(tall and 1 or 0.75, tall and 0.6 or 1) }, b)
			Kit.make("UICorner", { CornerRadius = R }, foot)
			Kit.make("UIGradient", { Rotation = tall and 90 or 180, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.3), NumberSequenceKeypoint.new(1, 0.08) }) }, foot)
			local icon = Kit.icon(b, m.Icon, m.Accent, { Name = "Art", Position = tall and UDim2.fromScale(0.08, 0.06) or UDim2.fromScale(0.06, big and 0.16 or 0.14), Size = tall and UDim2.fromScale(0.2, 0.15) or UDim2.fromScale(0.14, big and 0.3 or 0.24) })
			local label = Kit.text(b, { Name = "Label", Text = m.Label, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(tall and 0.08 or 0.06, tall and 0.76 or (big and 0.55 or 0.6)), Size = UDim2.fromScale(tall and 0.86 or 0.64, tall and 0.09 or (big and 0.17 or 0.13)) })
			local desc = Kit.text(b, { Name = "Desc", Text = m.Text, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(tall and 0.08 or 0.06, tall and 0.875 or (big and 0.76 or 0.77)), Size = UDim2.fromScale(tall and 0.86 or 0.6, tall and 0.06 or (big and 0.13 or 0.09)) })
			-- the cursor's edge, and the dim veil on the others
			local veil = Kit.make("Frame", { Name = "Veil", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, b)
			Kit.make("UICorner", { CornerRadius = R }, veil)
			local edge = Kit.make("UIStroke", { Name = "EdgeLine", Color = C.Plum, Thickness = 1 }, plate)
			-- LAST PLAYED: a gold tag on the corner
			local last = Kit.slant(b, { Name = "Last", BackgroundColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromScale(big and 0.3 or 0.5, big and 0.19 or (tall and 0.1 or 0.13)), ZIndex = 4 })
			Kit.text(last, { Name = "T", Text = "LAST PLAYED", TextColor3 = C.Ink, ZIndex = 4, Position = UDim2.fromScale(0.08, 0.27), Size = UDim2.fromScale(0.84, 0.46) })
			local tile = { B = b, I = i, Home = b.Position, Band = band, Glow = glow, Plate = plate, Icon = icon, IconHome = icon.Position, Label = label, Desc = desc, Edge = edge, Veil = veil, Last = last, BigTile = big }
			self.Tiles[i] = tile
			b.MouseEnter:Connect(function()
				if router.Current == "Play" and self.Cursor ~= i then
					self:SetCursor(i)
				end
			end)
			b.Activated:Connect(function()
				self:SetCursor(i, true)
				self:Activate(i)
			end)
		end
		y += h + ROW_GAP
	end

	-- BOTTOM: CPU LEVEL, BACK, key hints ------------------------------------------------------------------------
	local function btn(name, label, key, x, w, color)
		local b = Kit.make("TextButton", { Name = "Btn_" .. name, Text = "", AutoButtonColor = true, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.93), Size = UDim2.fromScale(w, 0.06), ZIndex = 6 }, box)
		b:SetAttribute("NoSkin", true)
		local plate = Kit.slant(b, { Name = "Plate", BackgroundColor3 = color, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
		local t = Kit.text(b, { Name = "Label", Text = label, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.3), Size = UDim2.fromScale(0.62, 0.4) })
		local kc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(#key > 1 and 0.27 or 0.12, 0.56), ZIndex = 7 }, b)
		Kit.text(kc, { Name = "K", Text = key, ZIndex = 8, TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.24), Size = UDim2.fromScale(0.8, 0.52) })
		return b, plate, t
	end
	local lvl, lvlPlate, lvlLabel = btn("LEVEL", "CPU LEVEL: NORMAL", "L", 0.675, 0.25, C.Navy)
	lvlLabel.Size = UDim2.fromScale(0.5, 0.4)
	self.Pips = {}
	for i = 1, #DuelConfig.Ai.Order do
		self.Pips[i] = Kit.make("Frame", { Name = "Pip" .. i, BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.6 + (i - 1) * 0.05, 0.36), Size = UDim2.fromScale(0.035, 0.28), ZIndex = 7 }, lvl)
	end
	self.LevelBtn, self.LevelPlate, self.LevelLabel = lvl, lvlPlate, lvlLabel
	lvl.Activated:Connect(function()
		self:CycleLevel()
	end)
	local back = btn("BACK", "BACK", "BKSP", 0.89, 0.15, C.Navy)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	self.BackBtn = back
	local hints = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.035, 0.913), Size = UDim2.fromScale(0.45, 0.034) }, box)
	local x = 0
	for i, h in ipairs({ { "ARROWS", "CHOOSE" }, { "ENTER", "PLAY" }, { "L", "CPU LEVEL" }, { "BKSP", "BACK" } }) do
		local kw = 0.025 + #h[1] * 0.012
		local cap = Kit.make("Frame", { Name = "Cap" .. i, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(x, 0.05), Size = UDim2.fromScale(kw, 0.9) }, hints)
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 6) }, cap)
		Kit.text(cap, { Name = "K", Text = h[1], Position = UDim2.fromScale(0.1, 0.24), Size = UDim2.fromScale(0.8, 0.52) })
		local lw = 0.015 + #h[2] * 0.0135
		Kit.text(hints, { Name = "Do" .. i, Text = h[2], TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + kw + 0.01, 0.22), Size = UDim2.fromScale(lw, 0.56) })
		x += kw + lw + 0.025
	end
	self.Hints = hints

	-- BEHAVIOUR ---------------------------------------------------------------------------------------------------
	local function paint(c)
		self.Band.BackgroundColor3 = c
	end
	self.Paint = paint

	function self:ShowLevel()
		local order = DuelConfig.Ai.Order
		local at = table.find(order, router.CpuLevel) or 1
		lvlLabel.Text = "CPU LEVEL: " .. string.upper(router.CpuLevel)
		for i, p in ipairs(self.Pips) do
			p.BackgroundTransparency = i <= at and 0 or 0.75
		end
		-- lit for the modes that use it
		local uses = modes[self.Cursor] and modes[self.Cursor].Level
		Kit.slantColor(lvlPlate, uses and C.Navy or C.Coal, uses and 0 or 0.35)
		lvlLabel.TextTransparency = uses and 0 or 0.45
	end

	function self:CycleLevel()
		local order = DuelConfig.Ai.Order
		router.CpuLevel = order[(table.find(order, router.CpuLevel) or 1) % #order + 1]
		UISound.Play("Select")
		self:ShowLevel()
	end

	function self:Mark()
		for i, t in ipairs(self.Tiles) do
			local on = i == self.Cursor
			t.Edge.Color, t.Edge.Thickness = on and C.Paper or C.Plum, on and 3 or 1
			t.Veil.BackgroundTransparency = on and 1 or 0.7
			t.Desc.TextColor3 = on and C.Paper or C.Dim
			t.Last.Visible = modes[i].Id == router.LastMode
			t.B.Position = t.Home + (on and UDim2.fromOffset(0, -4) or UDim2.fromOffset(0, 0))
			t.Glow.BackgroundTransparency = on and 0.7 or 1
		end
	end

	function self:SetCursor(i, quiet)
		i = math.clamp(i, 1, #modes)
		local was = self.Cursor
		self.Cursor = i
		local m = modes[i]
		if not quiet and was ~= i then
			UISound.Play("Hover")
		end
		self.ModeName.Text = m.Label
		self.ModeName.TextColor3 = C.Paper
		self.ModeLine.Text = m.Text
		local lock = m.Ranked and router.RankedLock and router.RankedLock()
		for k, l in ipairs(self.InfoLines) do
			l.Text = k == 2 and lock or m.Info[k] or ""
		end
		if m.Ranked then -- (your rank there, and the way to the ladder)
			local r = router.Data and router.Data.Rank
			self.InfoLines[1].Text = "YOUR RANK: " .. RankView.Text(r and r[m.Id == "Ranked1" and "One" or "Two"])
		end
		self.LadderBtn.Visible = m.Ranked == true
		local wide = m.Ranked and 0.54 or 0.86 -- (a ranked mode has REWARDS beside START)
		if self.Start.Size.X.Scale ~= wide then
			self.Start.Size = UDim2.fromScale(wide, 0.095)
		end
		if was ~= i or not self.BoutFor then
			self.BoutFor, self.BoutAt = i, os.clock() + PlayScreen.Snippet.Pause
			self:SetStage(i)
			self.Bout:Start()
			self.BoutDrawn = false
		end
		self.StartLabel.Text = lock and "LOCKED" or "START"
		for k, chip in ipairs(self.Chips) do
			local t = m.Tags[k] or (k == #m.Tags + 1 and m.Level and "CPU: " .. string.upper(router.CpuLevel)) or nil
			chip.F.Visible = t ~= nil
			chip.T.Text = t or ""
		end
		for id, ic in pairs(self.ArtIcons) do
			ic.Visible = id == m.Id
		end
		self.ColorFrom = self.ColorNow or m.Accent
		self.ColorTo = m.Accent
		self.ColorAt = os.clock()
		self.SwitchAt = os.clock()
		if settled() then
			self.ColorFrom = m.Accent
		end
		self:Mark()
		self:ShowLevel()
	end

	function self:Activate(i)
		local m = modes[i]
		if not m or router.Current ~= "Play" then
			return
		end
		local lock = m.Ranked and router.RankedLock and router.RankedLock()
		if lock then
			UISound.Play("Back")
			router.Toast("RANKED: " .. lock)
			return
		end
		UISound.Play("Confirm")
		router.LastMode = m.Id
		self:Mark()
		if m.Id == "Arcade" then
			router.Go("Select", "arcade")
		elseif m.Id == "Cpu" then
			router.Rules = "Duel"
			router.Go("Select", "cpu")
		elseif m.Queue then
			router.QueueMode = m.Id
			router.Go("Select", "queue")
		elseif m.Id == "Party" then
			router.Go("Party", "Private")
		elseif m.Id == "Train" then
			router.Go("Select", "train")
		else
			router.StartTutorial()
		end
	end

	-- arrows: left / right walk the tiles in order, up / down jump to the nearest tile in the next row
	function self:Move(dx, dy)
		local m = modes[self.Cursor]
		if dx ~= 0 then
			self:SetCursor((self.Cursor - 1 + dx) % #modes + 1)
			return
		end
		local r = math.clamp(m.Row + dy, 1, #self.Rows)
		if r == m.Row then
			return
		end
		local mine = self.Tiles[self.Cursor].B
		local cx = mine.Position.X.Scale + mine.Size.X.Scale / 2
		local best, bd = nil, math.huge
		for _, i in ipairs(self.Rows[r]) do
			local b = self.Tiles[i].B
			local d = math.abs(b.Position.X.Scale + b.Size.X.Scale / 2 - cx)
			if d < bd then
				best, bd = i, d
			end
		end
		self:SetCursor(best)
	end

	function self:OnShow()
		local at = 1
		for i, m in ipairs(modes) do
			if m.Id == router.LastMode then
				at = i
			end
		end
		self.ColorNow, self.BoutFor = nil, nil -- (a new snippet, with the fighter picked now)
		self:SetCursor(at, true)
		self.Enter = true
		self:Layout(true)
	end

	function self:OnKey(k)
		local K = Enum.KeyCode
		if k == K.Backspace or k == K.ButtonB then
			UISound.Play("Back")
			router.Go("Main")
		elseif k == K.Left or k == K.A or k == K.DPadLeft then
			self:Move(-1, 0)
		elseif k == K.Right or k == K.D or k == K.DPadRight then
			self:Move(1, 0)
		elseif k == K.Up or k == K.W or k == K.DPadUp then
			self:Move(0, -1)
		elseif k == K.Down or k == K.S or k == K.DPadDown then
			self:Move(0, 1)
		elseif k == K.Return or k == K.KeypadEnter or k == K.ButtonA then
			self:Activate(self.Cursor)
		elseif k == K.L or k == K.ButtonY then
			self:CycleLevel()
			self:SetCursor(self.Cursor, true)
		end
	end

	function self:Step(now)
		self:Layout()
		if self.Enter then
			self.Enter = false
			self.T0 = settled() and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		-- load-in: the panel from the left, the tiles from the right one after another
		local fk = ease(e / 0.28)
		feat.Position = UDim2.fromScale(0.035 - 0.42 * (1 - fk), 0.165)
		for i, t in ipairs(self.Tiles) do
			local k = outBack((e - 0.08 - (i - 1) * 0.04) / 0.26)
			local lift = i == self.Cursor and UDim2.fromOffset(0, -4) or UDim2.fromOffset(0, 0)
			t.B.Position = t.Home + lift + UDim2.fromScale(0.7 * (1 - k), 0)
		end
		-- the colour glides to the new mode's over 0.3 s
		if self.ColorTo then
			local k = settled() and 1 or ease((now - (self.ColorAt or 0)) / 0.3)
			self.ColorNow = (self.ColorFrom or self.ColorTo):Lerp(self.ColorTo, k)
			paint(self.ColorNow)
		end
		-- the icon pops on a switch
		local sk = settled() and 1 or outBack((now - (self.SwitchAt or 0)) / 0.22)
		local ic = self.ArtIcons[modes[self.Cursor].Id]
		ic.Size = UDim2.fromScale(0.9 * (0.7 + 0.3 * sk), 0.9 * (0.7 + 0.3 * sk))
		-- the snippet: a still picture first, then it goes (reduced motion keeps the picture)
		if self.Feature.Visible and (not self.BoutDrawn or not settled() and now >= self.BoutAt) then
			self.BoutDrawn = true
			self.Bout:Step(now)
		end
		if settled() then
			return
		end
		-- moving: the cursor card's glow breathes
		local t = self.Tiles[self.Cursor]
		t.Glow.BackgroundTransparency = 0.72 + 0.1 * math.sin(now * 3)
	end

	-- slanted plates refit to their height on screen
	function self:Layout(force)
		local st = stage.AbsoluteSize
		if not force and st == self.LaidFor then
			return
		end
		self.LaidFor = st
		for _, b in ipairs({ self.LevelBtn, self.BackBtn }) do
			b.KeyCap.Visible = not Kit.TouchOnly()
		end
		self.Hints.Visible = not Kit.TouchOnly()
	end
	stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Layout()
	end)

	self:SetCursor(1, true)
	self:Layout(true)
	return self
end

return PlayScreen
