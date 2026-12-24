--[[
	PLAY SCREEN  (StarterPlayerScripts.Duels.PlayScreen)   choose a mode
	Left: the PREVIEW of the mode under the cursor. A head in its group's colour with its icon and name, three short lines
	(format, opponent, reward or rank), its tags, and a window onto a real stage with health bars, where a short, fast bout on
	its floor (MenuFight with a Map: half a match's size) shows what the mode is: 1V1, 2V2 with four fighters (their shadows in the side's colour), your own fighter against a CPU,
	or your fighter practising on a dummy. MENU MOTION STILL: a still picture of it. Under it a wide START.
	Modes that use it (Level) show the CPU LEVEL there too; the others do not have it.
	Right: the modes as cards in groups: ONLINE (casual blue, ranked gold), SOLO (red), PRACTICE AND FRIENDS (plum), each
	with its own icon, a fighter's whole head, and a line that is true now (your rank, stages cleared, why it is
	closed). The chosen card rises, fills with its colour and gets a white edge.
	The mode you played last wears a gold LAST tag.
	Arrows / d-pad move, ENTER / A starts, L / Y changes the CPU level, BACKSPACE / B goes back (Esc is Roblox's own menu).
	Everything is placed in UI pixels (Kit.place). The phone has its own page (MobilePlay.lua).

	PlayScreen.Build(router, stage) -> screen object (OnShow, Step, OnKey)
	PlayScreen.Modes   the modes, in tile order
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local RankScreen = require(script.Parent:WaitForChild("RankScreen"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local MapSelect = require(script.Parent:WaitForChild("MapSelect"))
local Maps = require(RS.Duels:WaitForChild("Maps"))

local C, Theme = Kit.C, Kit.Theme
local PlayScreen = {}

-- THE GROUPS' COLOURS (DuelConfig.UiGroups): one per kind of mode
local G = {}
for k, name in pairs(DuelConfig.UiGroups) do
	G[k] = C[name]
end
G.Practice = DuelConfig.UiPlumLight -- (plum on a dark card would not be seen)
local STAGES = DuelConfig.Arcade.Stages
-- Row = which row of cards; Level = uses the CPU level; Short = its name on a small card; Info = format, opponent, reward
PlayScreen.Modes = {
	{ Id = "Casual1", Face = 9, Label = "CASUAL 1V1", Icon = "Fight", Accent = G.Casual, Row = 1, Queue = true,
		Text = "ONE AGAINST ONE", Sub = "NO RANK",
		Info = { "Best of 3, one against one", "A real player: the first one free", "Coins and XP. No rank on the line" }, Tags = { "ONLINE", "1V1", "BEST OF 3" } },
	{ Id = "Casual2", Face = 10, Label = "CASUAL 2V2", Icon = "Select", Accent = G.Casual, Row = 1, Queue = true,
		Text = "TWO AGAINST TWO", Sub = "NO RANK",
		Info = { "Two against two, on one stage", "Go alone or bring a friend", "Coins and XP. No rank on the line" }, Tags = { "ONLINE", "2V2" } },
	{ Id = "Ranked1", Face = 15, Label = "RANKED 1V1", Icon = "Trophy", Accent = G.Ranked, Row = 2, Queue = true, Ranked = true,
		Text = "CLIMB THE LADDER",
		Info = { "", "Players of your skill, never a CPU", "Leaving costs rank points" }, Tags = { "ONLINE", "1V1", "RANKED" } },
	{ Id = "Ranked2", Face = 12, Label = "RANKED 2V2", Icon = "Medal", Accent = G.Ranked, Row = 2, Queue = true, Ranked = true,
		Text = "CLIMB TOGETHER",
		Info = { "", "Its own ladder, alone or as a pair", "Leaving costs rank points" }, Tags = { "ONLINE", "2V2", "RANKED" } },
	{ Id = "Arcade", Face = 5, Label = "ARCADE", Icon = "Star", Accent = G.Solo, Row = 3,
		Text = STAGES .. " RIVALS IN A ROW", Sub = STAGES .. " RIVALS",
		Info = { STAGES .. " CPU rivals, one after another", "They get tougher: easy to hard", "Every clear counts on the Arcade board" }, Tags = { "SOLO", "CPU" } },
	{ Id = "Cpu", Face = 8, Label = "VS CPU", Icon = "Burst", Accent = G.Solo, Row = 3, Level = true,
		Text = "BEST OF 3 VS A CPU", Sub = "YOUR RULES",
		Info = { "One fight, best of 3 rounds", "You pick the rival and the stage", "Set how good the CPU is below" }, Tags = { "SOLO", "CPU" } },
	{ Id = "Train", Face = 3, Label = "TRAINING", Icon = "Train", Accent = G.Practice, Row = 4, Level = true,
		Text = "PRACTISE YOUR COMBOS", Sub = "COMBOS",
		Info = { "Practise your combos in your own time", "Any fighter against a CPU partner", "The pause menu sets what it does" }, Tags = { "SOLO" } },
	{ Id = "Tutorial", Face = 13, Label = "TUTORIAL", Icon = "Tutorial", Accent = G.Practice, Row = 4,
		Text = "LEARN TO PLAY", Sub = "BASICS",
		Info = { "Every button, one step at a time", "A CPU partner stands still for you", "Start here if you are new" }, Tags = { "SOLO", "GUIDE" } },
	{ Id = "Party", Face = 1, Label = "PRIVATE MATCH", Short = "PRIVATE", Icon = "Lock", Accent = G.Practice, Row = 4,
		Text = "FRIENDS, WITH A CODE", Sub = "BY CODE",
		Info = { "1v1, 2v2 or Knockout, your rules", "Friends join with a code", "Just for fun: no rewards" }, Tags = { "FRIENDS" } },
}

-- THE SNIPPET of each mode: Kind "1v1" | "2v2" | "you" (your fighter against someone) | "dummy"; Rate = speed, Hp and
-- Timeout keep it short, Hold = seconds from the K.O. to the next one
PlayScreen.Snippet = { Rate = 1.5, Hp = 55, Timeout = 14, Hold = 1.7, Pause = 0.35, Room = 2.2 }
PlayScreen.Shows = { Casual1 = "1v1", Casual2 = "2v2", Ranked1 = "1v1", Ranked2 = "2v2", Arcade = "you", Cpu = "you", Party = "1v1", Train = "dummy", Tutorial = "dummy" }
local rng = Random.new()

-- WHERE THE CARDS SIT (UI pixels): one entry per row = x, y, width, height, step to the next
local ROWS = { { 266, 52, 174, 60, 182 }, { 266, 116, 174, 60, 182 }, { 266, 191, 174, 60, 182 }, { 266, 266, 116, 60, 120 } }
local HEADS = { { "ONLINE", 39 }, { "SOLO", 178 }, { "PRACTICE AND FRIENDS", 253 } }
local PANEL = { 18, 50, 236, 276 }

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
	local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
	Kit.canvas(stage, 640, 360)

	-- the whole screen lives in "Box" (the router gives it its small entrance lift)
	local box = Kit.canvas(Kit.make("Frame", { Name = "Box", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage), 640, 360)
	Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Position = UDim2.fromScale(-1.5, -1), Size = UDim2.fromScale(4, 3) }, box)

	-- HEADER
	local title = Kit.place(Kit.text(box, { Name = "Title", Text = "PLAY", TextXAlignment = LEFT, ZIndex = 2 }), 16, 14, 200, 26)
	Kit.make("UIStroke", { Color = C.Ink }, title)
	Kit.shadow(title)
	self.Sub = Kit.place(Kit.text(box, { Name = "Sub", Text = "CHOOSE A MODE", TextXAlignment = RIGHT, ZIndex = 2 }), 424, 24, 200, 9)
	Kit.make("UIStroke", { Color = C.Ink }, self.Sub)

	-- THE PREVIEW ---------------------------------------------------------------------------------------------------
	local feat = Kit.panel(box, { Name = "Feature", ZIndex = 2 })
	Kit.place(feat, table.unpack(PANEL))
	local head = Kit.place(Kit.make("Frame", { Name = "Head", BackgroundColor3 = C.Blue, ZIndex = 3 }, feat), 0, 0, 236, 24)
	self.Head = head
	self.HeadTop = Kit.place(Kit.make("Frame", { Name = "Top", ZIndex = 3 }, head), 0, 0, 236, 1)
	self.HeadFoot = Kit.place(Kit.make("Frame", { Name = "Foot", ZIndex = 3 }, head), 0, 23, 236, 1)
	local art = Kit.place(Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, ZIndex = 4 }, feat), 6, 6, 13, 13)
	self.ArtIcons = {}
	for _, m in ipairs(modes) do
		self.ArtIcons[m.Id] = Kit.icon(art, m.Icon, Theme.On(Theme.Fill(m.Accent)), { Name = "Art_" .. m.Id, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	end
	self.ArtBox = art
	self.ModeName = Kit.place(Kit.text(feat, { Name = "ModeName", Text = "", TextXAlignment = LEFT, ZIndex = 4 }), 25, 4, 209, 17)
	self.InfoLines = {}
	for i = 1, 3 do
		self.InfoLines[i] = Kit.place(Kit.prose(feat, { Name = "Info" .. i, Text = "", TextWrapped = false, ZIndex = 3 }), 8, 28 + (i - 1) * 13, 222, 13)
	end
	local tags = Kit.place(Kit.make("Frame", { Name = "Tags", BackgroundTransparency = 1, ZIndex = 3 }, feat), 8, 70, 222, 16)
	self.Chips = {}
	for i = 1, 3 do
		local chip = Kit.panel(tags, { Name = "Chip" .. i, Kind = "Inset", ZIndex = 3 })
		self.Chips[i] = { F = chip, T = Kit.text(chip, { Name = "T", Text = "", ZIndex = 4 }) }
	end
	-- CPU LEVEL, for the modes that use it
	local lvl = Kit.make("TextButton", { Name = "Btn_LEVEL", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, Visible = false, ZIndex = 5 }, feat)
	Kit.place(lvl, 104, 69, 124, 18)
	Kit.keycap(lvl, "L", 4, 3, { ZIndex = 6 })
	local lvlLabel = Kit.place(Kit.text(lvl, { Name = "Label", Text = "", TextXAlignment = LEFT, ZIndex = 6 }), 24, 5, 58, 9)
	self.Pips = {}
	for i = 1, #DuelConfig.Ai.Order do
		self.Pips[i] = Kit.place(Kit.panel(lvl, { Name = "Pip" .. i, BackgroundColor3 = C.Gold, Kind = "Inset", ZIndex = 6 }), 83 + (i - 1) * 13, 5, 9, 8)
	end
	self.LevelBtn, self.LevelLabel = lvl, lvlLabel
	lvl.Activated:Connect(function()
		self:CycleLevel()
	end)

	-- the small arena: a stage, two bars, and a short fast bout
	local view = Kit.panel(feat, { Name = "Snippet", BackgroundColor3 = C.Ink, Kind = "Inset", ClipsDescendants = true, ZIndex = 3 })
	Kit.place(view, 8, 92, 220, 122)
	local set = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, view)
	Kit.make("Frame", { Name = "Veil", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.8, Size = UDim2.fromScale(1, 1), ZIndex = 14 }, view)
	local ring = Kit.place(Kit.make("Frame", { Name = "Ring", BackgroundTransparency = 1, ZIndex = 15 }, view), 0, 0, 220, 122)
	local SN = PlayScreen.Snippet
	-- one picture pixel of a fighter is a whole number of screen pixels, one of the stage twice that, as in a match
	local function ground()
		local a = view.AbsoluteSize
		local s = math.max(1, math.floor(a.X / 550 + 0.02))
		local stud = 2 * s / DuelConfig.Pixel
		return { X = a.X / 2, Floor = math.floor(a.Y * 0.86), Stud = stud, Scale = s, Wall = math.max(3, a.X / 2 / stud - 2.2) }
	end
	self.Ground = ground
	self.Bout = MenuFight.new(ring, { Plain = true, Four = true, Z = 15, Map = ground, Calls = true, Rate = SN.Rate, Hold = SN.Hold, Pick = function()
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
		return a, all[2], { Partners = kind == "2v2" and { all[3], all[4] } or nil, Dummy = kind == "dummy", Hp = SN.Hp, Timeout = SN.Timeout, Room = SN.Room }
	end })
	Kit.place(Kit.make("Frame", { Name = "Strip", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, ZIndex = 28 }, view), 0, 0, 220, 14)
	self.Bars = {}
	for i = 1, 2 do
		local b = Kit.place(Kit.make("Frame", { Name = "Hp" .. i, BackgroundTransparency = 1, ZIndex = 29 }, view), i == 1 and 4 or 126, 4, 90, 6)
		self.Bars[i] = Theme.Meter(b, { Right = i == 2, Layers = 2, Thin = true })
	end
	local demo = Kit.place(Kit.make("Frame", { Name = "Demo", BackgroundColor3 = Theme.Fill(C.Red), ZIndex = 30 }, view), 96, 1, 28, 12)
	Kit.place(Kit.text(demo, { Name = "T", Text = "CPU", ZIndex = 31 }), 0, 2, 28, 9)
	self.Demo, self.View = demo, view
	-- the stage behind it: each mode has its own (made the first time it is shown), its floor under the fighters' feet
	local sets, stages = {}, Maps.List()
	local function fitStage(s)
		local M, art = ground(), s.Art
		local k = 2 * M.Scale
		for _, p in ipairs(s.Parts) do
			local r = p.Rect
			p.F.Size = UDim2.fromOffset(r[3] * k, r[4] * k)
			p.F.Position = UDim2.fromOffset(math.floor(M.X - r[3] * k / 2), M.Floor - (art.SkyTop + art.FeetRow - p.Y) * k)
		end
	end
	function self:SetStage(i)
		if not sets[i] then
			local map = stages[(i - 1) % #stages + 1]
			local art = Maps.Layout(map)
			local atlas = tonumber(art.Atlas) or 0
			local s = { Art = art, Parts = {} }
			if atlas > 0 then
				s.F = Kit.make("Frame", { Name = "Set" .. i, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, set)
				local parts = { { art.Sky, 0 }, { art.Floor, art.SkyTop } }
				if not art.Painted then -- (a painting is one picture; the others have a middle)
					table.insert(parts, 2, { art.Mid, art.SkyTop - art.Mid[4] })
				end
				for n, p in ipairs(parts) do
					local r = p[1]
					local img = Kit.make("ImageLabel", { Name = "Part" .. n, BackgroundTransparency = 1, Image = "rbxassetid://" .. atlas, ImageRectOffset = Vector2.new(r[1], r[2]), ImageRectSize = Vector2.new(r[3], r[4]), ResampleMode = Enum.ResamplerMode.Pixelated, ZIndex = 4 + n }, s.F)
					s.Parts[n] = { F = img, Rect = r, Y = p[2] }
				end
			else -- (no picture yet: its shapes)
				s.F = MapSelect.Thumb(set, map, "Set" .. i, 2)
				s.F.ZIndex += 2
				for _, d in ipairs(s.F:GetDescendants()) do
					if d:IsA("GuiObject") then
						d.ZIndex += 2
					end
				end
			end
			sets[i] = s
		end
		for k, s in pairs(sets) do
			s.F.Visible = k == i
		end
		fitStage(sets[i])
	end
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, s in pairs(sets) do
			fitStage(s)
		end
		self.BoutDrawn = false
	end)

	-- START, and for a ranked mode the ladder and its rewards beside it
	self.LadderBtn = Kit.make("TextButton", { Name = "Btn_LADDER", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Plum, ZIndex = 5 }, feat)
	Kit.place(self.LadderBtn, 154, 226, 74, 40)
	Kit.place(Kit.text(self.LadderBtn, { Name = "Label", Text = "REWARDS", ZIndex = 6 }), 4, 15, 66, 10)
	self.LadderBtn.Activated:Connect(function()
		UISound.Play("Select")
		RankScreen.Ladder = modes[self.Cursor].Id == "Ranked2" and "Two" or "One"
		router.Go("Rank", "Play")
	end)
	local start = Kit.make("TextButton", { Name = "Btn_START", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Gold, ZIndex = 5 }, feat)
	Kit.place(start, 8, 226, 220, 40)
	self.StartLabel = Kit.text(start, { Name = "Label", Text = "START", TextColor3 = C.Ink, ZIndex = 6 })
	self.StartKey, self.StartKeyW = Kit.keycap(start, "ENTER", 140, 14, { ZIndex = 6 })
	start.Activated:Connect(function()
		self:Activate(self.Cursor)
	end)
	self.Start = start
	self.Feature = feat

	-- THE CARDS -------------------------------------------------------------------------------------------------------
	local grid = Kit.canvas(Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, box), 640, 360)
	self.Grid = grid
	for _, h in ipairs(HEADS) do
		local t = Kit.place(Kit.text(grid, { Name = "Head_" .. h[1]:sub(1, 4), Text = h[1], TextXAlignment = LEFT, ZIndex = 2 }), 266, h[2], 260, 9)
		Kit.make("UIStroke", { Color = C.Ink }, t)
	end
	local rows = {}
	for i, m in ipairs(modes) do
		rows[m.Row] = rows[m.Row] or {}
		table.insert(rows[m.Row], i)
	end
	self.Rows = rows
	for r, list in ipairs(rows) do
		local x0, y, w, h, step = table.unpack(ROWS[r])
		local big = r < 4
		for k, i in ipairs(list) do
			local m = modes[i]
			local x = x0 + (k - 1) * step
			local b = Kit.make("TextButton", { Name = "Btn_" .. m.Label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundTransparency = 1, ZIndex = 3 }, grid)
			b:SetAttribute("NoSkin", true)
			Kit.place(b, x, y, w, h)
			local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Coal, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, b)
			local frame = Theme.Frame(plate, { Kind = "Accent", Bar = m.Accent })
			-- the fighter who stands for it: the whole head, on the card's floor
			local fw = big and 56 or 46
			local fh = fw
			local who = Kit.place(Kit.make("Frame", { Name = "WhoBox", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 }, b), w - fw - 1, h - fh, fw, fh)
			local face = FighterArt.Sprite(who, m.Face, { Name = "Who", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 0), ZIndex = 3 }, "face", true)
			face.Spec.Box = UDim2.fromScale(1, 1)
			face.Fill, face.Still = true, true
			self.Faces[i] = face
			local a, z = m.Label:match("^(%S+) (%S+)$")
			local label, sub, icon
			if big then
				icon = Kit.place(Kit.icon(b, m.Icon, m.Accent, { Name = "Art", ZIndex = 4 }), 7, 27, 13, 13)
				label = Kit.place(Kit.text(b, { Name = "Label", Text = m.Queue and a or m.Label, TextXAlignment = LEFT, ZIndex = 5 }), 7, 8, 108, 17)
				if m.Queue then
					Kit.place(Kit.text(b, { Name = "Kind", Text = z, TextXAlignment = LEFT, ZIndex = 5 }), 25, 29, 60, 9)
				end
				sub = Kit.place(Kit.text(b, { Name = "Desc", Text = "", TextXAlignment = LEFT, ZIndex = 5 }), m.Queue and 7 or 25, m.Queue and 45 or 29, m.Queue and 109 or 90, 9)
			else
				icon = Kit.place(Kit.icon(b, m.Icon, m.Accent, { Name = "Art", ZIndex = 4 }), 7, 39, 13, 13)
				label = Kit.place(Kit.text(b, { Name = "Label", Text = m.Short or m.Label, TextXAlignment = LEFT, ZIndex = 5 }), 6, 10, 72, 9)
				sub = Kit.place(Kit.text(b, { Name = "Desc", Text = "", TextXAlignment = LEFT, ZIndex = 5 }), 6, 24, 62, 9)
			end
			for _, t in ipairs({ label, sub, b:FindFirstChild("Kind") }) do
				Kit.make("UIStroke", { Color = C.Ink }, t)
			end
			local lock = Kit.place(Kit.icon(b, "Lock", C.Gold, { Name = "Lock", Visible = false, ZIndex = 6 }), 100, 26, 13, 13)
			local emblem = m.Ranked and Kit.place(RankView.Emblem(b, 0, { Name = "Rank", ZIndex = 6 }), 89, 24, 20, 20) or nil
			-- LAST: the mode you played last
			local last = Kit.place(Kit.make("Frame", { Name = "Last", BackgroundColor3 = C.Gold, Visible = false, ZIndex = 7 }, b), w - 38, -4, 36, 11)
			Kit.place(Kit.text(last, { Name = "T", Text = "LAST", TextColor3 = C.Ink, ZIndex = 8 }), 0, 2, 36, 9)
			Theme.Frame(last, { Kind = "Raised", Thin = true })
			local tile = { B = b, I = i, X = x, Y = y, W = w, H = h, Plate = plate, Frame = frame, Icon = icon, Label = label, Kind = b:FindFirstChild("Kind"), Desc = sub, Last = last, Lock = lock, Emblem = emblem, Who = who, FaceW = fw, FaceH = fh, Face = face }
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
	end

	-- FOOTER: the keys, and BACK
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, ZIndex = 6 }, box)
	Kit.place(back, 544, 334, 78, 20)
	Kit.place(Kit.icon(back, "Back", C.Paper, { Name = "Icon", ZIndex = 7 }), 12, 4, 11, 11)
	Kit.place(Kit.text(back, { Name = "Label", Text = "BACK", ZIndex = 7 }), 28, 6, 40, 9)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	self.BackBtn = back
	local hints = Kit.place(Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, ZIndex = 3 }, box), 18, 336, 500, 16)
	local x = 0
	for i, h in ipairs({ { "ARROWS", "CHOOSE" }, { "ENTER", "START" }, { "BKSP", "BACK" } }) do
		local cap, kw = Kit.keycap(hints, h[1], x, 2, { ZIndex = 3 })
		cap.Name = "Cap" .. i
		local t = Kit.place(Kit.text(hints, { Name = "Do" .. i, Text = h[2], TextXAlignment = LEFT, ZIndex = 3 }), x + kw + 6, 4, #h[2] * 8 + 2, 9)
		Kit.make("UIStroke", { Color = C.Ink }, t)
		x += kw + #h[2] * 8 + 22
	end
	self.Hints = hints

	-- BEHAVIOUR ---------------------------------------------------------------------------------------------------
	function self:ShowLevel()
		local order = DuelConfig.Ai.Order
		local at = table.find(order, router.CpuLevel) or 1
		lvlLabel.Text = string.upper(router.CpuLevel)
		for i, p in ipairs(self.Pips) do
			p.BackgroundColor3 = i <= at and C.Gold or Theme.Tone.WoodDark
		end
		lvl.Visible = modes[self.Cursor] ~= nil and modes[self.Cursor].Level == true
	end

	function self:CycleLevel()
		if not modes[self.Cursor].Level then
			return
		end
		local order = DuelConfig.Ai.Order
		router.CpuLevel = order[(table.find(order, router.CpuLevel) or 1) % #order + 1]
		UISound.Play("Select")
		self:ShowLevel()
	end

	-- the line on a card that is true now: why it is closed, your rank, how often you cleared it
	local function lineOf(m, lock)
		if m.Ranked then
			local r = router.Data and router.Data.Rank
			return lock or RankView.Text(r and r[m.Id == "Ranked1" and "One" or "Two"])
		elseif m.Id == "Arcade" then
			local prog = router.Data and router.Data.Prog
			local n = prog and prog.Stats and prog.Stats.ArcadeClears or 0
			return n > 0 and n .. (n == 1 and " CLEAR" or " CLEARS") or m.Sub
		end
		return m.Sub
	end

	function self:Mark()
		local shut = router.RankedLock and router.RankedLock() or nil
		for i, t in ipairs(self.Tiles) do
			local on, m = i == self.Cursor, modes[i]
			local lock = m.Ranked and shut or nil
			local fill = Theme.Fill(m.Accent)
			local ink = on and Theme.On(fill) or C.Paper
			t.On = on
			t.Plate.BackgroundColor3 = on and fill or C.Coal
			t.Frame.SetEdge(on and C.Paper or C.Ink)
			t.Label.TextColor3 = on and ink or C.Paper
			t.Desc.Text = lineOf(m, lock)
			t.Desc.TextColor3 = on and ink or (lock and C.Gold or C.Dim)
			if t.Kind then
				t.Kind.TextColor3 = on and ink or Theme.Light(m.Accent)
			end
			for _, l in ipairs({ t.Label, t.Desc, t.Kind }) do -- (dark words on a light card need no dark edge)
				l:FindFirstChildOfClass("UIStroke").Enabled = l.TextColor3 ~= C.Ink
			end
			Kit.tint(t.Icon, on and (ink == C.Ink and C.Paper or ink) or m.Accent)
			t.Lock.Visible = lock ~= nil
			t.Face.Label.ImageTransparency = lock and 0.55 or 0
			if t.Emblem then
				local r = router.Data and router.Data.Rank
				local l = r and r[m.Id == "Ranked1" and "One" or "Two"]
				RankView.Set(t.Emblem, not lock and l and l.Tier or 0)
			end
			t.Last.Visible = m.Id == router.LastMode
			if not on then
				Kit.place(t.B, t.X, t.Y, t.W, t.H)
				Kit.place(t.Who, t.W - t.FaceW - 1, t.H - t.FaceH, t.FaceW, t.FaceH)
			end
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
		local fill = Theme.Fill(m.Accent)
		head.BackgroundColor3, self.HeadTop.BackgroundColor3, self.HeadFoot.BackgroundColor3 = fill, Theme.Light(fill), Theme.Dark(fill)
		self.ModeName.Text, self.ModeName.TextColor3 = m.Label, Theme.On(fill)
		local lock = m.Ranked and router.RankedLock and router.RankedLock()
		for k, l in ipairs(self.InfoLines) do
			l.Text = k == 2 and lock or m.Info[k] or ""
			l.TextColor3 = k == 2 and lock and C.Gold or C.Paper
		end
		if m.Ranked then -- (your rank there, and the way to the ladder)
			local r = router.Data and router.Data.Rank
			self.InfoLines[1].Text = "Your rank: " .. RankView.Text(r and r[m.Id == "Ranked1" and "One" or "Two"])
		end
		self.LadderBtn.Visible = m.Ranked == true
		Kit.place(start, 8, 226, m.Ranked and 138 or 220, 40)
		local word = lock and "LOCKED" or "START"
		self.StartLabel.Text = word
		start:SetAttribute("Off", lock and true or nil)
		start.BackgroundColor3 = lock and C.Coal or C.Gold
		self.StartLabel.TextColor3 = lock and C.Paper or C.Ink
		local keyed = not m.Ranked and not Kit.TouchOnly()
		local ww = #word * 16
		local x0 = math.floor(((m.Ranked and 138 or 220) - ww - (keyed and self.StartKeyW + 8 or 0)) / 2)
		Kit.place(self.StartLabel, x0, 12, ww + 2, 17)
		Kit.place(self.StartKey, x0 + ww + 8, 14, self.StartKeyW, 12)
		self.StartKey.BackgroundTransparency = 0
		self.StartKey.Visible = keyed
		if was ~= i or not self.BoutFor then
			self.BoutFor, self.BoutAt = i, os.clock() + PlayScreen.Snippet.Pause
			self:SetStage(i)
			self.Bout:Start()
			self.BoutDrawn = false
		end
		local cx = 0
		for k, chip in ipairs(self.Chips) do
			local t = m.Tags[k]
			chip.F.Visible = t ~= nil
			chip.T.Text = t or ""
			if t then
				local w = #t * 8 + 10
				chip.F.BackgroundColor3 = Theme.Dark(m.Accent):Lerp(C.Ink, 0.35)
				Kit.place(chip.F, cx, 0, w, 16)
				Kit.place(chip.T, 0, 4, w, 9)
				cx += w + 5
			end
		end
		for id, ic in pairs(self.ArtIcons) do
			ic.Visible = id == m.Id
		end
		self.SwitchAt = os.clock()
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
			UiTrack.Step("Match", "ModePicked", m.Id)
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
		local best, bd = nil, math.huge -- (the row below or above, the card nearest to this one)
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
		UiTrack.Step("Session", "PlayOpened")
		if router.RankedLock and router.RankedLock() then
			UiTrack.Step("Ranked", "LockedSeen")
		end
		local at = 1
		for i, m in ipairs(modes) do
			if m.Id == router.LastMode then
				at = i
			end
		end
		self.BoutFor = nil -- (a new snippet, with the fighter picked now)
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
		-- load-in: the preview from the left, the cards from the right one after another
		if e < 1 or self.Moving then
			self.Moving = e < 1
			Kit.place(feat, PANEL[1] - math.floor(24 * (1 - ease(e / 0.25)) + 0.5), PANEL[2], PANEL[3], PANEL[4])
			for i, t in ipairs(self.Tiles) do
				local k = outBack((e - 0.05 - (i - 1) * 0.03) / 0.25)
				t.In = math.floor(24 * (1 - k) + 0.5)
				if not t.On then
					Kit.place(t.B, t.X + t.In, t.Y, t.W, t.H)
				end
			end
		end
		-- the chosen card rises 2 pixels (clear of the heading over it) and its fighter slides in
		local t = self.Tiles[self.Cursor]
		local sk = settled() and 1 or outBack((now - (self.SwitchAt or 0)) / 0.15)
		Kit.place(t.B, t.X + (t.In or 0), t.Y - math.floor(2 * sk + 0.5), t.W, t.H)
		Kit.place(t.Who, t.W - t.FaceW - 1 + math.floor(10 * (1 - sk) + 0.5), t.H - t.FaceH, t.FaceW, t.FaceH)
		-- the snippet: a still picture first, then it goes (reduced motion keeps the picture)
		if self.Feature.Visible and (not self.BoutDrawn or not settled() and now >= self.BoutAt) then
			self.BoutDrawn = true
			self.Bout:Step(now)
			-- the two bars over it: how much each side has left, the rest runs after it
			local sim = self.Bout.Sim
			local team = DuelConfig.PlayerColors[Kit.SafeColors and "Safe" or "Standard"]
			for side = 1, 2 do
				local hp, n = 0, 0
				for _, f in ipairs(sim.F) do
					if f.Team == side then
						hp, n = hp + f.Hp / sim.MaxHp, n + 1
					end
				end
				local k = math.clamp(hp / math.max(n, 1), 0, 1)
				local pale = self.Pale and self.Pale[side] or 1
				pale = pale < k and k or math.max(k, pale - 0.012)
				self.Pale = self.Pale or {}
				self.Pale[side] = pale
				self.Bars[side]:Draw({ { pale, C.Dim }, { k, team[side] } })
			end
		end
	end

	function self:Layout(force)
		local st = stage.AbsoluteSize
		if not force and st == self.LaidFor then
			return
		end
		self.LaidFor = st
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
