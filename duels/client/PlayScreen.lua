--[[
	PLAY SCREEN  (StarterPlayerScripts.Duels.PlayScreen)   choose a mode
	Left: the FEATURE panel for the mode under the cursor. Its colour on a slanted banner, what it is, two
	true lines about it, its tags (SOLO / CPU / ONLINE / FRIENDS), its icon, a big START, and THE SNIPPET: a short, fast
	bout on a stage that shows what the mode is (MenuFight): 1V1, 2V2 with four fighters (their shadows in the
	side's colour), your own fighter against a CPU, or your fighter practising on a dummy. MENU MOTION STILL: a
	still picture of it.
	Right: the modes as tiles with slanted light stripes: the four online ones, then ARCADE / VS CPU / PRIVATE MATCH,
	then TRAINING / TUTORIAL. A ranked mode that is still closed says why. The tile under the cursor rises, gets a white edge and a glow; the others dim.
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
local Phone = require(script.Parent:WaitForChild("Phone"))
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
	{ Id = "Ranked1", Face = 15, Label = "RANKED 1V1", Icon = "Trophy", Accent = Color3.fromRGB(246, 196, 72), Row = 1, Queue = true, Ranked = true,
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

local ROW_H = { 0.36, 0.29, 0.21 } -- shares of the grid's height
local ROW_GAP, COL_GAP = 0.05, 0.035
local LEAN = 0.3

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

	-- BACKDROP: a dark fade from the left edge and a wide diagonal band in the mode's colour -------------------
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, Position = UDim2.fromScale(-1.5, 0), Size = UDim2.fromScale(2.1, 1) }, box)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.72, 0.1), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	local bandClip = Kit.make("Frame", { Name = "BandClip", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, box)
	self.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BackgroundTransparency = 0.82, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.7, 0.5), Size = UDim2.fromScale(0.3, 1.8), Rotation = 14 }, bandClip)
	self.BandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Red, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.79, 0.5), Size = UDim2.fromScale(0.008, 1.8), Rotation = 14 }, bandClip)

	-- HEADER: a slanted red PLAY tag, the line under it and a light running along it -----------------------------
	local tag = Kit.slant(box, { Name = "TitleTag", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.035, 0.04), Size = UDim2.fromScale(0.13, 0.075) }, LEAN, 4)
	Kit.icon(tag, "Fight", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.2, 0.64) })
	Kit.text(tag, { Name = "Title", Text = "PLAY", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.32, 0.18), Size = UDim2.fromScale(0.64, 0.64) })
	self.Sub = Kit.text(box, { Name = "Sub", Text = "CHOOSE A MODE", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.185, 0.062), Size = UDim2.fromScale(0.3, 0.032) })
	self.Rule = Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Red, BackgroundTransparency = 0.3, Position = UDim2.fromScale(0.035, 0.135), Size = UDim2.fromScale(0.93, 0.004) }, box)
	self.Runner = Kit.make("Frame", { Name = "Runner", BackgroundColor3 = C.Paper, Size = UDim2.fromScale(0.06, 1) }, self.Rule)
	self.TitleTag = tag

	-- FEATURE panel ---------------------------------------------------------------------------------------------
	local feat = Kit.make("Frame", { Name = "Feature", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.12, Position = UDim2.fromScale(0.035, 0.165), Size = UDim2.fromScale(0.36, 0.69) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, feat)
	Kit.Theme.Board(feat)
	self.FeatEdge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Red, Size = UDim2.fromScale(0.014, 1) }, feat)
	local banner = Kit.slant(feat, { Name = "Banner", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.07, 0.05), Size = UDim2.fromScale(0.74, 0.12) }, LEAN, 4)
	self.ModeName = Kit.text(banner, { Name = "ModeName", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.18), Size = UDim2.fromScale(0.9, 0.64) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, self.ModeName)
	self.Banner = banner
	self.ModeLine = Kit.text(feat, { Name = "Line", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.205), Size = UDim2.fromScale(0.86, 0.045) })
	self.InfoLines = {}
	for i = 1, 2 do
		self.InfoLines[i] = Kit.text(feat, { Name = "Info" .. i, Text = "", TextColor3 = Color3.fromRGB(235, 220, 186), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.27 + (i - 1) * 0.055), Size = UDim2.fromScale(0.86, 0.036) })
	end
	local tags = Kit.make("Frame", { Name = "Tags", BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.395), Size = UDim2.fromScale(0.86, 0.05) }, feat)
	self.Chips = {}
	for i = 1, 3 do
		local chip = Kit.slant(tags, { Name = "Chip" .. i, BackgroundColor3 = C.Ink, Position = UDim2.fromScale((i - 1) * 0.3, 0), Size = UDim2.fromScale(0.26, 1) }, LEAN, 3)
		local t = Kit.text(chip, { Name = "T", Text = "", TextColor3 = C.Paper, Position = UDim2.fromScale(0.08, 0.2), Size = UDim2.fromScale(0.84, 0.6) })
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
	local view = Kit.make("Frame", { Name = "Snippet", BackgroundColor3 = C.Ink, ClipsDescendants = true, Position = UDim2.fromScale(0.045, 0.465), Size = UDim2.fromScale(0.91, 0.39), ZIndex = 2 }, feat)
	self.ViewEdge = Kit.make("UIStroke", { Color = C.Red, Thickness = 3 }, view)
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
	local demo = Kit.slant(view, { Name = "Demo", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, Position = UDim2.fromScale(0.02, 0.035), Size = UDim2.fromScale(0.2, 0.095), ZIndex = 30 }, LEAN, 3)
	Kit.text(demo, { Name = "T", Text = "CPU DEMO", TextColor3 = C.Paper, ZIndex = 31, Position = UDim2.fromScale(0.1, 0.22), Size = UDim2.fromScale(0.8, 0.56) })
	self.Demo, self.View = demo, view
	-- the stage behind it: each mode has its own (made the first time it is shown)
	local sets, stages = {}, Maps.List()
	function self:SetStage(i)
		if not sets[i] then
			sets[i] = MapSelect.Thumb(set, stages[(i - 1) % #stages + 1], "Set" .. i, 2)
		end
		for k, s in pairs(sets) do
			s.Visible = k == i
		end
	end
	-- RANKED only: the ladder and its rewards
	self.LadderBtn = Kit.make("TextButton", { Name = "Btn_LADDER", Text = "", AutoButtonColor = true, Visible = false, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.65, 0.885), Size = UDim2.fromScale(0.28, 0.075), ZIndex = 5 }, feat)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, self.LadderBtn)
	Kit.text(self.LadderBtn, { Name = "Label", Text = "REWARDS", ZIndex = 6, Position = UDim2.fromScale(0.08, 0.26), Size = UDim2.fromScale(0.84, 0.48) })
	self.LadderBtn.Activated:Connect(function()
		UISound.Play("Select")
		RankScreen.Ladder = modes[self.Cursor].Id == "Ranked2" and "Two" or "One"
		router.Go("Rank", "Play")
	end)
	-- START: the big button
	local start = Kit.make("TextButton", { Name = "Btn_START", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.875), Size = UDim2.fromScale(0.86, 0.095), ZIndex = 5 }, feat)
	self.StartPlate = Kit.slant(start, { Name = "Plate", BackgroundColor3 = C.Red, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, LEAN, 4)
	self.StartLabel = Kit.text(start, { Name = "Label", Text = "START", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.5, 0.6), ZIndex = 6 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, self.StartLabel)
	local skc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(0.24, 0.6), ZIndex = 6 }, start)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, skc)
	Kit.text(skc, { Name = "K", Text = "ENTER", ZIndex = 7, Position = UDim2.fromScale(0.1, 0.18), Size = UDim2.fromScale(0.8, 0.64) })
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
			-- straight panels (a slant as tall as these would reach into the next tile); the angle is in the stripes
			local glow = Kit.make("Frame", { Name = "Glow", BackgroundColor3 = m.Accent, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 12, 1, 12) }, b)
			local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = m.Accent:Lerp(C.Ink, 0.55), Size = UDim2.fromScale(1, 1) }, b)
			Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, plate)
			Kit.make("Frame", { Name = "Corner", BackgroundColor3 = m.Accent, Position = UDim2.fromScale(0, 0.58), Size = UDim2.new(0, 6, 0.42, 0) }, plate)
			-- the mode's colour on the top half, fading down into the dark
			local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = m.Accent, ClipsDescendants = true, Size = UDim2.fromScale(1, 0.58) }, b)
			Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 156, 150)) }, band)
			for s = 0, 2 do
				Kit.make("Frame", { Name = "Stripe" .. s, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.86, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62 + s * 0.11, 0.5), Size = UDim2.fromScale(0.04, 1.8), Rotation = 20 }, band)
			end
			local iconSize = big and 0.62 or 0.66
			local icon = Kit.icon(band, m.Icon, C.Paper, { Name = "Art", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(big and 0.2 or 0.22, 0.52), Size = UDim2.fromScale(0.4, iconSize) })
			if m.Face then -- a fighter stands for the mode, cut off by the band like on a poster
				local who = FighterArt.Sprite(band, m.Face, { Name = "Who", Position = UDim2.fromScale(big and 0.74 or 0.68, big and 1.9 or 1.5), Size = UDim2.fromScale(big and 0.7 or 1, big and 2 or 1.5) }, nil, false)
				who.NoSettle, who.Still = true, true
				self.Faces[i] = who
			end
			local label = Kit.text(b, { Name = "Label", Text = m.Label, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.63), Size = UDim2.fromScale(0.86, big and 0.17 or 0.15) })
			Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, label)
			local desc = Kit.text(b, { Name = "Desc", Text = m.Text, TextColor3 = Color3.fromRGB(235, 220, 186), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, big and 0.84 or 0.83), Size = UDim2.fromScale(0.86, big and 0.09 or 0.1) })
			-- the cursor's white edge (top and bottom lines) and the dim veil on the others
			local edgeT = Kit.make("Frame", { Name = "EdgeTop", BackgroundColor3 = C.Paper, Visible = false, Position = UDim2.new(0, 0, 0, -2), Size = UDim2.new(1, 0, 0, 3), ZIndex = 3 }, b)
			local edgeB = Kit.make("Frame", { Name = "EdgeBottom", BackgroundColor3 = C.Paper, Visible = false, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 3), ZIndex = 3 }, b)
			local veil = Kit.make("Frame", { Name = "Veil", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, b)
			-- LAST PLAYED: a gold tag on the corner
			local last = Kit.slant(b, { Name = "Last", BackgroundColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromScale(big and 0.4 or 0.6, big and 0.12 or 0.15), ZIndex = 4 }, LEAN, 3)
			Kit.text(last, { Name = "T", Text = "LAST PLAYED", TextColor3 = C.Ink, ZIndex = 4, Position = UDim2.fromScale(0.08, 0.2), Size = UDim2.fromScale(0.84, 0.6) })
			local tile = { B = b, I = i, Home = b.Position, Band = band, IconSize = icon.Size, IconWide = icon.Position, Glow = glow, Plate = plate, Icon = icon, IconHome = icon.Position, Label = label, Desc = desc, EdgeT = edgeT, EdgeB = edgeB, Veil = veil, Last = last, BigTile = big }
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
		local b = Kit.make("TextButton", { Name = "Btn_" .. name, Text = "", AutoButtonColor = true, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.93), Size = UDim2.fromScale(w, 0.072), ZIndex = 6 }, box)
		local plate = Kit.slant(b, { Name = "Plate", BackgroundColor3 = color, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, LEAN, 4)
		local t = Kit.text(b, { Name = "Label", Text = label, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.26), Size = UDim2.fromScale(0.62, 0.48) })
		local kc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(0.16, 0.6), ZIndex = 7 }, b)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, kc)
		Kit.text(kc, { Name = "K", Text = key, ZIndex = 8, Position = UDim2.fromScale(0.1, 0.18), Size = UDim2.fromScale(0.8, 0.64) })
		return b, plate, t
	end
	local lvl, lvlPlate, lvlLabel = btn("LEVEL", "CPU LEVEL: NORMAL", "L", 0.64, 0.25, C.Navy)
	lvlLabel.Size = UDim2.fromScale(0.5, 0.48)
	self.Pips = {}
	for i = 1, #DuelConfig.Ai.Order do
		self.Pips[i] = Kit.make("Frame", { Name = "Pip" .. i, BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.6 + (i - 1) * 0.05, 0.36), Size = UDim2.fromScale(0.035, 0.28), ZIndex = 7 }, lvl)
	end
	self.LevelBtn, self.LevelPlate, self.LevelLabel = lvl, lvlPlate, lvlLabel
	lvl.Activated:Connect(function()
		self:CycleLevel()
	end)
	local back = btn("BACK", "BACK", "BKSP", 0.885, 0.13, C.Coal)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	self.BackBtn = back
	local hints = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.035, 0.913), Size = UDim2.fromScale(0.45, 0.034) }, box)
	local x = 0
	for i, h in ipairs({ { "ARROWS", "CHOOSE" }, { "ENTER", "PLAY" }, { "L", "CPU LEVEL" }, { "BKSP", "BACK" } }) do
		local kw = 0.025 + #h[1] * 0.012
		local cap = Kit.make("Frame", { Name = "Cap" .. i, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(x, 0.05), Size = UDim2.fromScale(kw, 0.9) }, hints)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, cap)
		Kit.make("Frame", { Name = "Lip", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0, 0.82), Size = UDim2.fromScale(1, 0.18) }, cap)
		Kit.text(cap, { Name = "K", Text = h[1], Position = UDim2.fromScale(0.1, 0.16), Size = UDim2.fromScale(0.8, 0.58) })
		local lw = 0.015 + #h[2] * 0.0135
		Kit.text(hints, { Name = "Do" .. i, Text = h[2], TextColor3 = Color3.fromRGB(235, 220, 186), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + kw + 0.01, 0.22), Size = UDim2.fromScale(lw, 0.56) })
		x += kw + lw + 0.025
	end
	self.Hints = hints

	-- BEHAVIOUR ---------------------------------------------------------------------------------------------------
	local function paint(c)
		self.Band.BackgroundColor3 = c
		self.BandEdge.BackgroundColor3 = c
		self.Rule.BackgroundColor3 = c
		self.FeatEdge.BackgroundColor3 = c
		self.ViewEdge.Color = c
		Kit.slantColor(self.Banner, c)
		Kit.slantColor(self.StartPlate, c)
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
			t.EdgeT.Visible, t.EdgeB.Visible = on, on
			t.Veil.BackgroundTransparency = on and 1 or 0.55
			t.Label.TextColor3 = on and C.Gold or C.Paper
			t.Last.Visible = modes[i].Id == router.LastMode
			t.B.Position = t.Home + (on and UDim2.fromOffset(0, -4) or UDim2.fromOffset(0, 0))
			t.Glow.BackgroundTransparency = on and 0.55 or 1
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
			Kit.slantFit(self.StartPlate, LEAN, 4)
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
		self.StartLabel.TextColor3 = C.Gold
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
		-- moving: the light along the rule, the motes, the cursor tile's glow and icon bob
		self.Runner.Position = UDim2.fromScale(((now * 0.35) % 1.1) - 0.06, 0)
		local t = self.Tiles[self.Cursor]
		t.Glow.BackgroundTransparency = 0.5 + 0.2 * math.sin(now * 5)
		t.Icon.Position = t.IconHome + UDim2.fromOffset(0, math.floor(math.sin(now * 4) * 2 + 0.5))
	end

	-- slanted plates refit to their height on screen
	function self:Layout(force)
		local st = stage.AbsoluteSize
		if not force and st == self.LaidFor and Kit.Compact() == self.CompactShown then
			return
		end
		self.LaidFor, self.CompactShown = st, Kit.Compact()
		Kit.slantFit(self.TitleTag, LEAN, 4)
		Kit.slantFit(self.Banner, LEAN, 4)
		Kit.slantFit(self.StartPlate, LEAN, 4)
		Kit.slantFit(self.LevelPlate, LEAN, 4)
		Kit.slantFit(self.Demo, LEAN, 3)
		for _, c in ipairs(self.Chips) do
			Kit.slantFit(c.F, LEAN, 3)
		end
		for _, t in ipairs(self.Tiles) do
			t.Last.Size = Kit.Compact() and UDim2.fromOffset(90, 26) or UDim2.fromScale(t.BigTile and 0.4 or 0.6, t.BigTile and 0.12 or 0.15)
			t.Last.T.Text = Kit.Compact() and "LAST" or "LAST PLAYED"
			Kit.slantFit(t.Last, LEAN, 3)
		end
		-- a phone: the tiles keep just their names, bigger (the panel on the left says what each mode is)
		local compact = Kit.Compact()
		for i, t in ipairs(self.Tiles) do
			local big = modes[i].Row == 1
			t.Wide = t.Wide or { t.Home, t.B.Size }
			t.Desc.Visible = not compact
			t.Label.TextWrapped = compact and modes[i].Label:find(" ") ~= nil and modes[i].Id ~= "Cpu"
			t.Label.Position = UDim2.fromScale(compact and 0.3 or 0.07, compact and 0.2 or 0.63)
			t.Label.Size = UDim2.fromScale(compact and 0.67 or 0.86, compact and 0.6 or (big and 0.17 or 0.15))
			-- a phone: nine tiles, three by three, over the whole width; one tap plays
			t.Home = compact and UDim2.fromScale(((i - 1) % 3) * 0.336, math.floor((i - 1) / 3) * 0.34) or t.Wide[1]
			t.B.Size = compact and UDim2.fromScale(0.328, 0.315) or t.Wide[2]
			t.B.Position = t.Home
			t.Band.Size = UDim2.fromScale(compact and 0.27 or 1, compact and 1 or 0.58)
			t.Icon.Size = compact and UDim2.fromScale(0.8, 0.8) or t.IconSize
			t.IconHome = compact and UDim2.fromScale(0.5, 0.5) or t.IconWide
			t.Icon.Position = t.IconHome
		end
		self.Feature.Visible = not compact
		self.Rule.Visible = not compact
		local f = compact and select(2, Phone.Fit(st)) or 1 -- (a tablet: the same page, not blown up to fill it)
		local function at(x, y)
			return UDim2.fromScale(0.5 + (x - 0.5) * f, 0.5 + (y - 0.5) * f)
		end
		self.TitleTag.Position, self.TitleTag.Size = compact and at(f < 1 and 0.24 or math.max(0.24, Phone.HeadX(Phone.Fit(st)) * Phone.Fit(st) / st.X), 0.025) or UDim2.fromScale(0.035, 0.04), compact and UDim2.fromScale(0.2 * f, 0.11 * f) or UDim2.fromScale(0.13, 0.075)
		self.Sub.Visible = not compact
		self.Grid.Position, self.Grid.Size = compact and at(0.0125, 0.165) or UDim2.fromScale(0.43, 0.165), compact and UDim2.fromScale(0.975 * f, 0.665 * f) or UDim2.fromScale(0.535, 0.69)
		self.LevelBtn.Position, self.LevelBtn.Size = compact and at(0.32, 0.92) or UDim2.fromScale(0.64, 0.93), compact and UDim2.fromScale(0.6 * f, 0.135 * f) or UDim2.fromScale(0.25, 0.072)
		self.LevelLabel.Size = UDim2.fromScale(compact and 0.72 or 0.5, compact and 0.36 or 0.48)
		for i, p in ipairs(self.Pips) do
			p.Position = UDim2.fromScale((compact and 0.82 or 0.6) + (i - 1) * 0.05, 0.36)
		end
		self.BackBtn.Position, self.BackBtn.Size = compact and at(0.885, 0.078) or UDim2.fromScale(0.885, 0.93), compact and UDim2.fromScale(0.19 * f, 0.135 * f) or UDim2.fromScale(0.13, 0.072)
		for _, b in ipairs({ self.LevelBtn, self.BackBtn }) do
			b.KeyCap.Visible = not Kit.TouchOnly() and not compact
			Kit.slantFit(b.Plate, LEAN, 4)
		end
		self.Hints.Visible = not Kit.TouchOnly() and not compact
	end
	stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Layout()
	end)

	self:SetCursor(1, true)
	self:Layout(true)
	return self
end

return PlayScreen
