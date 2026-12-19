--[[
	MENU  (StarterPlayerScripts.Duels.Menu)   - the router between every screen around the duel
	  Main       MainMenu (logo, PLAY / CHARACTERS / TRAINING / SETTINGS / CREDITS, big fighter)
	  Select     CharacterSelect (4 x 3 roster, big animated fighter, info panel)
	  Settings   SettingsScreen: AUDIO volumes and CONTROLS (rebind every key; saved per player)
	  Credits    who made it
	  Progress   ProgressScreen: level, daily / weekly missions (REROLL), login gifts, mastery
	  Waiting    both places taken: you are in line (CANCEL leaves it)
	  Game       in the arena: the fight HUD; the pause button (or the Pause key) opens the PAUSE menu over it
	             (RESUME, RESET POSITIONS / CPU MODE / CPU LEVEL / INFINITE METER / TRAINING DATA / HITBOXES in training,
	             CONTROLS, QUIT TO MENU)
	Screens change behind a pixel wipe (bars sweep across, the screen swaps under them, they sweep off).
	While a menu is up the camera pans slowly so the arena layers slide past each other (parallax).
	The server decides who fights: the client only sends Net "Pick" n / "Leave" and follows "Queued" / "Entered"
	("Busy": no free match instance; "DataWarning": the profile did not load, nothing will be saved).

	Menu.Init(net)   Menu.Go(name, arg)   Menu.CameraOffset(now) -> Vector3 (Main.client feeds it to CameraRig)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MainMenu = require(script.Parent:WaitForChild("MainMenu"))
local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchScreens = require(script.Parent:WaitForChild("MatchScreens"))
local IntroScene = require(script.Parent:WaitForChild("IntroScene"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel"))
local DuelMusic = require(script.Parent:WaitForChild("DuelMusic"))
local ShopScreen = require(script.Parent:WaitForChild("ShopScreen"))
local MapSelect = require(script.Parent:WaitForChild("MapSelect"))
local ProgressScreen = require(script.Parent:WaitForChild("ProgressScreen"))
local ProfileScreen = require(script.Parent:WaitForChild("ProfileScreen"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))
local OnlineWait = require(script.Parent:WaitForChild("OnlineWait"))
local BoardScreen = require(script.Parent:WaitForChild("BoardScreen"))
local PartyScreen = require(script.Parent:WaitForChild("PartyScreen"))

local Input = require(script.Parent:WaitForChild("Input"))

local Menu = { Current = nil, Chosen = 1, Screens = {}, Busy = false, Paused = false, CpuLevel = DuelConfig.Ai.Default, LastIntent = "fight" }
local C = Kit.C
local player = Players.LocalPlayer
local net, gui, hud, wipeBars, toast, toastHide

local function screen(name, dim)
	local f = Kit.make("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = dim or 1, Visible = false }, gui)
	local stage = Kit.make("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, f)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	-- taller screens (tablets, 4:3) get cinema bars in the spare space above and below the 16:9 stage
	for _, side in ipairs({ "Top", "Bottom" }) do
		local top = side == "Top"
		local bar = Kit.make("Frame", { Name = "Bar" .. side, AnchorPoint = Vector2.new(0, top and 0 or 1), Position = UDim2.fromScale(0, top and 0 or 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.fromRGB(10, 8, 16), BorderSizePixel = 0, Visible = false }, f)
		Kit.make("Frame", { Name = "Rule", AnchorPoint = Vector2.new(0, top and 1 or 0), Position = UDim2.fromScale(0, top and 1 or 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(150, 80, 255), BorderSizePixel = 0 }, bar)
	end
	return f, stage
end

-- size the cinema bars of a screen to the space its 16:9 stage leaves free
function Menu.Letterbox(f)
	local top, bottom = f and f:FindFirstChild("BarTop"), f and f:FindFirstChild("BarBottom")
	if not (top and bottom) then
		return
	end
	local size = f.AbsoluteSize
	local band = size.Y > 0 and math.floor((size.Y - math.min(size.Y, size.X * 9 / 16)) / 2) or 0
	for _, bar in ipairs({ top, bottom }) do
		bar.Visible = band >= 4
		bar.Size = UDim2.new(1, 0, 0, band)
	end
end

local function plainButton(parent, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.08, 0.25), Size = UDim2.fromScale(0.84, 0.5) })
	return b
end

-- small panels: Settings, Credits, Waiting ----------------------------------------------------------------
local function buildShop()
	local f, st = screen("Shop", 0.4)
	return f, ShopScreen.Build(Menu, st, net)
end

local function buildProgress()
	local f, st = screen("Progress", 0.4)
	return f, ProgressScreen.Build(Menu, st, net)
end

local function buildProfile()
	local f, st = screen("Profile", 0.4)
	return f, ProfileScreen.Build(Menu, st)
end

local function buildParty()
	local f, st = screen("Party", 0.4)
	return f, PartyScreen.Build(Menu, st, net)
end

local function buildBoards()
	local f, st = screen("Boards", 0.4)
	return f, BoardScreen.Build(Menu, st, net)
end

local function buildMaps()
	local f, st = screen("MapSelect", 0.35)
	return f, MapSelect.Build(Menu, st, net)
end

local function buildSettings()
	local f, st = screen("Settings", 0.4)
	return f, SettingsScreen.Build(Menu, st, net)
end

-- PLAY: large mode panels (two rows of three). Each says what it is in one line; the CPU level toggle under
-- them is used by VS CPU and KNOCKOUT. The last mode you chose is framed in gold when you come back.
Menu.Rules = "Duel" -- the ruleset VS CPU plays: "Duel" or "Knockout" (MapSelect sends it)
Menu.PlayModes = {
	{ Id = "Arcade", Label = "ARCADE", Icon = "Trophy", Color = "Gold", Ink = true, Text = DuelConfig.Arcade.Stages .. " RIVALS IN A ROW" },
	{ Id = "Cpu", Label = "VS CPU", Icon = "Fight", Color = "Red", Text = "BEST OF 3 VS A CPU" },
	{ Id = "Knockout", Label = "KNOCKOUT", Icon = "Rise", Color = "Plum", Text = DuelConfig.Knockout.Lives .. " LIVES: KNOCK THEM OFF" },
	{ Id = "Online", Label = "ONLINE DUEL", Icon = "Select", Color = "Navy", Text = "FIGHT A REAL PLAYER" },
	{ Id = "Party", Label = "PARTY", Icon = "Fight", Color = "Red", Text = "FRIENDS: 1V1 OR 2V2" },
	{ Id = "Train", Label = "TRAINING", Icon = "Train", Color = "Coal", Text = "PRACTISE YOUR COMBOS" },
	{ Id = "Tutorial", Label = "TUTORIAL", Icon = "Tutorial", Color = "Coal", Text = "LEARN EVERY MOVE" },
}
local function buildPlay()
	local f, st = screen("Play", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.8) })
	Kit.header(box, { Title = "PLAY", Icon = "Fight", X = 0.04, Y = 0.04, Height = 0.07, Width = 0.4, Aspect = (0.78 * 16) / (0.8 * 9) })
	local panels = {}
	local function frameLast()
		for id, p in pairs(panels) do
			local on = id == Menu.LastMode
			p.Stroke.Color = on and C.Gold or C.Ink
			p.Stroke.Thickness = on and 4 or 3
		end
	end
	local COLS = 4
	local cw, gap = 0.215, 0.025
	for i, mode in ipairs(Menu.PlayModes) do
		local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
		local inRow = math.min(COLS, #Menu.PlayModes - r * COLS) -- a short last row sits in the middle
		local x0 = 0.5 - (inRow * cw + (inRow - 1) * gap) / 2
		local col = C[mode.Color] or C.Coal
		local b = Kit.make("TextButton", { Name = "Btn_" .. mode.Label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = col:Lerp(C.Ink, 0.55), Position = UDim2.fromScale(x0 + c * (cw + gap), 0.16 + r * 0.33), Size = UDim2.fromScale(cw, 0.3) }, box)
		local stroke = Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		local scale = Kit.make("UIScale", { Scale = 1 }, b)
		local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = col, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.fromScale(1, 0.56) }, b)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 160, 180)) }, band)
		-- slanted light stripes across the band, and the mode's big icon
		for k = 0, 2 do
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55 + k * 0.14, 0.5), Size = UDim2.fromScale(0.05, 1.6), Rotation = 20 }, band)
		end
		Kit.icon(band, mode.Icon, mode.Ink and C.Ink or C.Paper, { Name = "Art", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.4, 0.7) })
		local label = Kit.text(b, { Name = "Label", Text = mode.Label, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.6), Size = UDim2.fromScale(0.88, 0.15) })
		Kit.text(b, { Name = "Desc", Text = mode.Text, TextColor3 = C.Paper, TextTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.8), Size = UDim2.fromScale(0.88, 0.1) })
		panels[mode.Id] = { B = b, Stroke = stroke }
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
			label.TextColor3 = C.Gold
			Kit.anim(0.1, function(t)
				scale.Scale = 1 + 0.04 * t
			end)
		end)
		b.MouseLeave:Connect(function()
			label.TextColor3 = C.Paper
			scale.Scale = 1
		end)
		b.Activated:Connect(function()
			UISound.Play("Confirm")
			Menu.LastMode = mode.Id
			frameLast()
			if mode.Id == "Arcade" then
				Menu.Go("Select", "arcade")
			elseif mode.Id == "Cpu" or mode.Id == "Knockout" then
				Menu.Rules = mode.Id == "Knockout" and "Knockout" or "Duel"
				Menu.Go("Select", "cpu")
			elseif mode.Id == "Online" then
				Menu.Go("Select", "fight")
			elseif mode.Id == "Party" then
				Menu.Go("Party")
			elseif mode.Id == "Train" then
				Menu.Go("Select", "train")
			else
				Menu.StartTutorial()
			end
		end)
	end
	local lvl = plainButton(box, "CPU LEVEL: NORMAL", UDim2.fromScale(0.35, 0.9), UDim2.fromScale(0.34, 0.075), C.Navy)
	lvl.Name = "Btn_LEVEL"
	local back = plainButton(box, "BACK", UDim2.fromScale(0.75, 0.9), UDim2.fromScale(0.2, 0.075))
	local function show()
		lvl.Label.Text = "CPU LEVEL: " .. string.upper(Menu.CpuLevel)
	end
	show()
	lvl.Activated:Connect(function()
		local order = DuelConfig.Ai.Order
		Menu.CpuLevel = order[(table.find(order, Menu.CpuLevel) or 1) % #order + 1]
		UISound.Play("Select")
		show()
	end)
	back.Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	return f, {
		OnShow = function()
			show()
			frameLast()
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Menu.Go("Main")
			end
		end,
	}
end

local function buildCredits()
	local f, st = screen("Credits", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.8) })
	local aspect = (0.46 * 16) / (0.8 * 9)
	Kit.header(box, { Title = "CREDITS", Icon = "Credits", Aspect = aspect })
	local lines = {
		{ "PIXEL CLASH", C.Gold },
		{ "GAME AND FIGHTER ART", C.Cyan },
		{ "fretflamingkai", C.Paper },
		{ "PROGRAMMING", C.Cyan },
		{ "fretflamingkai with Claude", C.Paper },
		{ "MADE IN ROBLOX STUDIO", C.Dim },
	}
	local shown = {}
	local y = 0.16
	for i, l in ipairs(lines) do
		local head = l[2] ~= C.Paper
		local t = Kit.text(box, { Name = "Line" .. i, Text = l[1], TextColor3 = l[2], Position = UDim2.fromScale(0.08, y), Size = UDim2.fromScale(0.84, head and 0.035 or 0.05) })
		table.insert(shown, { T = t, X = 0.08 })
		y += head and 0.05 or 0.085
	end
	-- THE ROSTER: every fighter's face drifting past, on a loop
	Kit.text(box, { Name = "RosterKey", Text = "THE ROSTER", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.565), Size = UDim2.fromScale(0.84, 0.03) })
	local clip = Kit.make("Frame", { Name = "Roster", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, ClipsDescendants = true, Position = UDim2.fromScale(0.05, 0.61), Size = UDim2.fromScale(0.9, 0.14) }, box)
	local n = #DuelConfig.Roster
	local fw = 0.14 / (0.9 * aspect) -- a square face, as a share of the strip's width
	local step = fw * 1.18
	local strip = Kit.make("Frame", { Name = "Strip", BackgroundTransparency = 1, Size = UDim2.fromScale(step * n * 2, 1) }, clip)
	for k = 1, n * 2 do
		local id = (k - 1) % n + 1
		local cell = Kit.make("Frame", { Name = "Cell" .. k, BackgroundColor3 = DuelConfig.Roster[id].Accent, BackgroundTransparency = 0.7, Position = UDim2.fromScale((k - 1) / (n * 2), 0.08), Size = UDim2.fromScale(fw / (step * n * 2), 0.84) }, strip)
		local face = FighterArt.Sprite(cell, id, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
		face.Still = true
	end
	local thanks = Kit.text(box, { Name = "Thanks", Text = "THANK YOU FOR PLAYING!", TextColor3 = C.Gold, Position = UDim2.fromScale(0.08, 0.78), Size = UDim2.fromScale(0.84, 0.04) })
	table.insert(shown, { T = thanks, X = 0.08 })
	plainButton(box, "BACK", UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.34, 0.075)).Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	local loop = step * n -- one full roster, in strip-widths of the clip
	return f, {
		OnShow = function(self)
			self.Enter = true
		end,
		Step = function(self, now)
			if self.Enter then
				self.Enter = false
				self.T0 = Kit.ReduceMotion and now - 10 or now
			end
			local e = now - (self.T0 or now - 10)
			for i, l in ipairs(shown) do -- the lines arrive one after another
				local k = math.clamp((e - 0.1 - i * 0.07) / 0.25, 0, 1)
				k = 1 - (1 - k) ^ 3
				l.T.TextTransparency = 1 - k
				l.T.Position = UDim2.fromScale(l.X + 0.04 * (1 - k), l.T.Position.Y.Scale)
			end
			local x = -((now * 0.04) % loop)
			strip.Position = UDim2.fromScale(math.floor(x * 400) / 400, 0) -- in pixel-ish steps
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Menu.Go("Main")
			end
		end,
	}
end

local waitLine
local function buildWaiting()
	local f, st = screen("Waiting", 0.45)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.34) })
	Kit.text(box, { Name = "Title", Text = "ARENA FULL", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.16) })
	waitLine = Kit.text(box, { Name = "Line", Text = "", Position = UDim2.fromScale(0.08, 0.36), Size = UDim2.fromScale(0.84, 0.1) })
	Kit.text(box, { Name = "Line2", Text = "You step in when a fighter leaves", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.5), Size = UDim2.fromScale(0.84, 0.08) })
	plainButton(box, "CANCEL", UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.42, 0.18)).Activated:Connect(function()
		net:FireServer("Leave")
		Menu.Go("Select", "fight")
	end)
	return f, {}
end

-- in-game HUD: its own ScreenGui that respects the top-bar inset, so the button never sits under Roblox's icons
local function buildGame()
	hud = Kit.make("ScreenGui", { Name = "DuelHud", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 5, Enabled = false }, player:WaitForChild("PlayerGui"))
	CombatHud.Build(hud)
	TrainingPanel.Build(hud)
	TouchControls.Build(hud)
	-- the keyboard line means nothing on a phone, and it would sit under the thumb buttons
	CombatHud.Keys.Visible = not TouchControls.Root.Visible
	Fx.Init(hud)
	MatchScreens.Build(hud, Menu, net)
	OnlineWait.Build(hud, Menu, net)
	Tutorial.Build(hud, Menu, net)
	CombatHud.OnPause(function()
		Menu.Pause(not Menu.Paused)
	end)
	-- PAUSE: a dark veil and a column of buttons. The fight itself keeps running for the other player (it is
	-- online), but your fighter stands still and no key reaches it until you resume.
	local veil = Kit.make("Frame", { Name = "PauseMenu", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20 }, hud)
	local box = Kit.panel(veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.3, 0.62), ZIndex = 21 })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 0.8 }, box)
	box.BackgroundColor3 = Color3.fromRGB(24, 14, 20)
	Kit.shrine(box, 7)
	Kit.text(box, { Name = "Title", Text = "PAUSED", TextColor3 = Kit.Brass, ZIndex = 22, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.09) })
	local rows = {}
	local function row(label, fn, only)
		local b = plainButton(box, label, UDim2.fromScale(0.5, 0), UDim2.fromScale(0.84, 0.095), Kit.Wood)
		b.ZIndex = 22
		for _, d in ipairs(b:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
			b.BackgroundColor3 = Kit.LacquerDark
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundColor3 = Kit.Wood
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b)
		end)
		table.insert(rows, { B = b, Only = only })
		return b
	end
	local modes, modeI = DuelConfig.Ai.Modes, 1
	local function modeName(m)
		return "CPU: " .. (DuelConfig.Ai.ModeNames[m] or string.upper(m))
	end
	local levels, levelI = DuelConfig.Ai.Order, table.find(DuelConfig.Ai.Order, DuelConfig.Ai.Default) or 2
	row("RESUME", function()
		Menu.Pause(false)
	end)
	row("RESTART LESSON", function()
		Tutorial.Restart()
		Menu.Pause(false)
	end, "tutorial")
	row("SKIP LESSON", function()
		Tutorial.Skip()
		Menu.Pause(false)
	end, "tutorial")
	row("RESET POSITIONS", function()
		net:FireServer("Reset")
		Menu.Pause(false)
	end, "training")
	local modeRow = row(modeName(modes[1]), function(b)
		modeI = modeI % #modes + 1
		b.Label.Text = modeName(modes[modeI])
		net:FireServer("PartnerMode", modes[modeI])
	end, "partner")
	modeRow.Name = "Btn_CPUMODE"
	-- a new training session starts with a still dummy (the server's default): the row says so again
	function Menu.ResetCpuMode()
		modeI = 1
		modeRow.Label.Text = modeName(modes[1])
	end
	row("CPU LEVEL: " .. string.upper(levels[levelI]), function(b)
		levelI = levelI % #levels + 1
		b.Label.Text = "CPU LEVEL: " .. string.upper(levels[levelI])
		net:FireServer("PartnerLevel", levels[levelI])
	end, "partner")
	-- training tools: the meter (the server's), the read-outs and the hitboxes (this machine's view)
	local infinite = false
	row("INFINITE METER: OFF", function(b)
		infinite = not infinite
		b.Label.Text = "INFINITE METER: " .. (infinite and "ON" or "OFF")
		net:FireServer("TrainingOption", "InfiniteMeter", infinite)
	end, "partner").Name = "Btn_INFINITEMETER"
	row("TRAINING DATA: ON", function(b)
		TrainingPanel.Data = not TrainingPanel.Data
		b.Label.Text = "TRAINING DATA: " .. (TrainingPanel.Data and "ON" or "OFF")
	end, "partner").Name = "Btn_TRAININGDATA"
	row("HITBOXES: OFF", function(b)
		TrainingPanel.Hitboxes = not TrainingPanel.Hitboxes
		b.Label.Text = "HITBOXES: " .. (TrainingPanel.Hitboxes and "ON" or "OFF")
	end, "partner").Name = "Btn_HITBOXES"
	row("CONTROLS", function()
		Menu.ReturnTo = "Game"
		Menu.Pause(false, true)
		Menu.Go("Settings", "controls")
	end)
	row("LEAVE TUTORIAL", function()
		Menu.Pause(false)
		Menu.ToHome()
	end, "tutorial")
	row("QUIT TO MENU", function()
		Menu.Pause(false)
		Menu.ToHome()
	end)
	Menu.PauseVeil = veil
	function Menu.LayoutPause(training)
		local tut = Tutorial.Active
		local shown = {}
		for _, r in ipairs(rows) do
			local show = r.Only == nil or (r.Only == "tutorial" and tut) or (r.Only == "training" and training)
				or (r.Only == "partner" and training and not tut)
			if r.B.Name == "Btn_QUITTOMENU" and tut then
				show = false
			end
			r.B.Visible = show
			if show then
				table.insert(shown, r.B)
			end
		end
		-- the column fits the box however many rows show (TRAINING has the most)
		local step = math.min(0.105, 0.78 / math.max(#shown, 1))
		for i, b in ipairs(shown) do
			b.Position = UDim2.fromScale(0.5, 0.19 + (i - 1) * step)
			b.Size = UDim2.fromScale(0.84, math.min(0.095, step * 0.9))
		end
	end
	return hud
end

-- transitions -------------------------------------------------------------------------------------------
local function swap(name, arg)
	Menu.Current = name
	if name ~= "Game" and Menu.Paused then
		Menu.Paused = false
		Menu.PauseVeil.Visible = false
	end
	for n, s in pairs(Menu.Screens) do
		s.Frame.Visible = n == name
	end
	hud.Enabled = name == "Game"
	gui.Enabled = name ~= "Game"
	local s = Menu.Screens[name]
	if s and s.OnShow then
		s:OnShow(arg)
	end
	local st = s and s.Frame and s.Frame:FindFirstChild("Stage")
	local box = st and st:FindFirstChild("Box")
	if box then
		Kit.enter(box)
	end
end

function Menu.Go(name, arg)
	if Menu.Current == nil or name == "Game" then
		swap(name, arg) -- first screen / entering the arena: no wipe
		return
	end
	if Menu.Busy then
		return
	end
	Menu.Busy = true
	UISound.Play("Wipe")
	for i, bar in ipairs(wipeBars) do
		bar.Visible = true
		Kit.anim(0.16 + i * 0.012, function(t)
			bar.Position = UDim2.fromScale(-1 + t, (i - 1) / #wipeBars)
		end)
	end
	task.delay(0.16 + #wipeBars * 0.012 + 0.02, function()
		swap(name, arg)
		for i, bar in ipairs(wipeBars) do
			Kit.anim(0.16 + i * 0.012, function(t)
				bar.Position = UDim2.fromScale(t, (i - 1) / #wipeBars)
			end, function()
				bar.Visible = false
				if i == #wipeBars then
					Menu.Busy = false
				end
			end)
		end
	end)
end

function Menu.Toast(msg, seconds)
	toast.Text = msg
	toast.Visible = true
	if toastHide then
		task.cancel(toastHide)
	end
	toastHide = task.delay(seconds or 2, function()
		toast.Visible = false
		toastHide = nil
	end)
end

-- a fighter was confirmed on the select screen
function Menu.Picked(n, intent)
	-- the second pick (TRAINING / VS CPU): who the CPU plays; then the stage (MapSelect starts the match)
	if intent == "cpuvs" or intent == "trainvs" then
		Menu.Opponent = n
		Menu.Go("MapSelect", intent)
		return
	end
	Menu.Chosen = n
	if intent ~= "choose" then
		Menu.LastIntent = intent
	end
	if intent == "cpu" or intent == "train" then
		Menu.Go("Select", intent .. "vs") -- now choose the opponent
	elseif intent == "arcade" then
		net:FireServer("Arcade", n)
	elseif intent == "fight" then
		net:FireServer("Pick", n)
	elseif intent == "party" then -- your fighter for the party's next match
		net:FireServer("PartyFighter", n)
		Menu.Go("Party")
	else
		Menu.Go("Main")
	end
end

-- open / close the pause menu (quiet = no sound, used when another screen takes over)
function Menu.Pause(on, quiet)
	if Menu.Current ~= "Game" and on then
		return
	end
	Menu.Paused = on and true or false
	if Menu.PauseVeil then
		local training = false
		for _, m in ipairs(MatchLink.Fighters()) do
			if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
				training = true
			end
		end
		Menu.LayoutPause(training)
		Menu.PauseVeil.Visible = Menu.Paused
	end
	if not quiet then
		UISound.Play(on and "Confirm" or "Back")
	end
end

-- TUTORIAL: into the arena with your fighter and a dummy, lesson 1
function Menu.StartTutorial()
	Tutorial.Start(Menu.Chosen)
end

function Menu.ToHome()
	Tutorial.Stop()
	net:FireServer("Leave")
	UISound.Play("Back")
	Menu.Go(PartyScreen.State and "Party" or "Main") -- in a party: back to its lobby
end

function Menu.InParty()
	return PartyScreen.State ~= nil
end

function Menu.CameraOffset(now)
	if Menu.Current == "Game" or Menu.Current == nil then
		return Vector3.zero
	end
	if Kit.StillMenus then -- MENU MOTION: STILL
		return Vector3.zero
	end
	-- (plus the main menu's logo-slam shake, for a moment on load)
	return Vector3.new(math.sin(now * 0.12) * 2.4, 0, 0) + (Kit.MenuShake or Vector3.zero)
end

function Menu.Init(remote)
	net = remote
	Menu.Screens, Menu.Current, Menu.Busy = {}, nil, false
	local pg = player:WaitForChild("PlayerGui")
	for _, n in ipairs({ "DuelMenu", "DuelHud" }) do
		local old = pg:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	Menu.Chosen = player:GetAttribute("Fighter") or Menu.Chosen
	gui = Kit.make("ScreenGui", { Name = "DuelMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10 }, pg)
	EndingScreen.Build(pg)
	FighterArt.Preload()

	local f, st = screen("Main", 1)
	local m = MainMenu.Build(Menu, st)
	m.Frame = f
	Menu.Screens.Main = m
	f, st = screen("Select", 0.35)
	local s = CharacterSelect.Build(Menu, st)
	s.Frame = f
	Menu.Screens.Select = s
	for name, build in pairs({ Settings = buildSettings, Credits = buildCredits, Waiting = buildWaiting, Play = buildPlay, Shop = buildShop, MapSelect = buildMaps, Progress = buildProgress, Profile = buildProfile, Boards = buildBoards, Party = buildParty }) do
		local fr, obj = build()
		obj.Frame = fr
		Menu.Screens[name] = obj
	end
	buildGame()
	Menu.Screens.Game = { Frame = Kit.make("Frame", { Name = "Game", BackgroundTransparency = 1, Visible = false }, gui) }

	wipeBars = {}
	for i = 1, 8 do
		table.insert(wipeBars, Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = i % 2 == 0 and C.Navy or C.Ink, Visible = false, ZIndex = 50, Position = UDim2.fromScale(-1, (i - 1) / 8), Size = UDim2.fromScale(1, 1 / 8 + 0.002) }, gui))
	end
	toast = Kit.text(gui, { Name = "Toast", Text = "", Visible = false, TextColor3 = C.Gold, BackgroundTransparency = 0.15, BackgroundColor3 = C.Ink, ZIndex = 40, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.5, 0.04) })

	net.OnClientEvent:Connect(function(msg, a)
		if msg == "Queued" then
			waitLine.Text = "In line: #" .. tostring(a)
			Menu.Go("Waiting")
		elseif msg == "Entered" then
			if Menu.ResetCpuMode then
				Menu.ResetCpuMode()
			end
			Menu.Go("Game")
		elseif msg == "Party" then
			PartyScreen.Apply(a)
		elseif msg == "PartyInvite" then
			PartyScreen.Invite(gui, a)
		elseif msg == "PartyNote" and type(a) == "string" then
			Menu.Toast(a)
		elseif msg == "Settings" then
			SettingsScreen.Apply(a)
		elseif msg == "Profile" then
			ShopScreen.Apply(a)
			if type(a) == "table" then
				ProgressScreen.Apply(a.Prog)
				ProfileScreen.Apply(a)
			end
		elseif msg == "Board" then
			BoardScreen.Apply(a)
		elseif msg == "Progress" then
			ProgressScreen.Event(a)
			if type(a) == "table" and a.Kind == "Ending" then
				EndingScreen.Show(a.Fighter) -- the arcade ending plays over the results
			end
		elseif msg == "Coins" and type(a) == "number" and a > 0 then
			Menu.Toast("+" .. a .. " COINS")
		elseif msg == "Busy" then -- every match instance on this server is in use
			Menu.Toast("ALL ARENAS ARE IN USE - TRY AGAIN IN A MOMENT")
			if Menu.Current == "Game" or Menu.Current == "Waiting" then
				Menu.Go("Main")
			end
		elseif msg == "DataWarning" and type(a) == "string" then
			Menu.Toast(a, 10)
		end
	end)
	-- the warning may have come before we listened: the attribute stays
	local me = game:GetService("Players").LocalPlayer
	local function dataCheck()
		if me:GetAttribute("DataLoaded") == false then
			Menu.Toast("DATA NOT LOADED: PROGRESS WILL NOT SAVE THIS SESSION", 10)
		end
	end
	me:GetAttributeChangedSignal("DataLoaded"):Connect(dataCheck)
	dataCheck()
	net:FireServer("GetProfile")
	UIS.InputBegan:Connect(function(io, processed)
		if IntroScene.Playing then -- any key, click or tap skips the intro
			IntroScene.Skip()
			return
		end
		if processed then
			return
		end
		if Menu.Current == "Game" then
			local k = io.KeyCode
			MatchScreens.Skip() -- any key skips the versus screen
			if k.Name == Input.Key("Pause") or k == Enum.KeyCode.ButtonStart or k == Enum.KeyCode.M then
				Menu.Pause(not Menu.Paused)
			elseif Menu.Paused and (k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB) then
				Menu.Pause(false)
			end
			return
		end
		local sc = Menu.Screens[Menu.Current]
		if sc and sc.OnKey and not Menu.Busy then
			sc:OnKey(io.KeyCode)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		Kit.InMenu = Menu.Current ~= "Game" and Menu.Current ~= nil
		Kit.step(now)
		FighterArt.Step(now)
		if Menu.Current == "Game" then
			MatchScreens.Step(now)
			OnlineWait.Step(now)
			Tutorial.Step(now, now - (Menu.LastStep or now))
		end
		DuelMusic.Volume = SettingsScreen.Music
		DuelMusic.Step(Menu.Current, now - (Menu.LastStep or now))
		Menu.LastStep = now
		local sc = Menu.Screens[Menu.Current]
		if sc and sc.Step then
			sc:Step(now)
		end
		Menu.Letterbox(sc and sc.Frame)
	end)
	Menu.Go("Main")
	IntroScene.Play(pg)
end

return Menu
