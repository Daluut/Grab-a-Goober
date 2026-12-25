--[[
	MENU  (StarterPlayerScripts.Duels.Menu)   - the router between every screen around the duel
	  Main       MainMenu (logo, PLAY / CHARACTERS / TRAINING / SETTINGS / CREDITS, big fighter)
	  Select     CharacterSelect (4 x 3 roster, big animated fighter, info panel)
	  Settings   SettingsScreen: AUDIO volumes and CONTROLS (rebind every key; saved per player)
	  Credits    who made it
	  Progress   ProgressScreen: level, daily / weekly missions (REROLL), login gifts, mastery
	  Game       in the arena: the fight HUD; the pause button (or the Pause key) opens the PAUSE menu over it
	             (RESUME, RESET POSITIONS / CPU MODE / CPU LEVEL / INFINITE METER / TRAINING DATA / HITBOXES in training,
	             CONTROLS, QUIT TO MENU)
	Screens change behind a pixel wipe (bars sweep across, the screen swaps under them, they sweep off).
	While a menu is up the camera pans slowly so the arena layers slide past each other (parallax).
	The server decides who fights: the client only sends Net "Queue" mode n / "Leave" and follows "Entered"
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
local NameTag = require(script.Parent:WaitForChild("NameTag"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MainMenu = require(script.Parent:WaitForChild("MainMenu"))
local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchScreens = require(script.Parent:WaitForChild("MatchScreens"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local FxPool = require(script.Parent:WaitForChild("FxPool"))
local TitleScreen = require(script.Parent:WaitForChild("TitleScreen"))
local LoadGate = require(script.Parent:WaitForChild("LoadGate"))
local BootTransition = require(script.Parent:WaitForChild("BootTransition"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local TutorialPrompt = require(script.Parent:WaitForChild("TutorialPrompt"))
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel"))
local DuelMusic = require(script.Parent:WaitForChild("DuelMusic"))
local ShopScreen = require(script.Parent:WaitForChild("ShopScreen"))
local AdminPanel = require(script.Parent:WaitForChild("AdminPanel"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local SeasonScreen = require(script.Parent:WaitForChild("SeasonScreen"))
local MasteryScreen = require(script.Parent:WaitForChild("MasteryScreen"))
local MapSelect = require(script.Parent:WaitForChild("MapSelect"))
local ProgressScreen = require(script.Parent:WaitForChild("ProgressScreen"))
local ProfileScreen = require(script.Parent:WaitForChild("ProfileScreen"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))
local QueueBox = require(script.Parent:WaitForChild("QueueBox"))
local Modes = require(RS.Duels:WaitForChild("Modes"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local BoardScreen = require(script.Parent:WaitForChild("BoardScreen"))
local PartyScreen = require(script.Parent:WaitForChild("PartyScreen"))
local Toast = require(script.Parent:WaitForChild("Toast"))
local Confirm = require(script.Parent:WaitForChild("Confirm"))
local MoveList = require(script.Parent:WaitForChild("MoveList"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local RankScreen = require(script.Parent:WaitForChild("RankScreen"))
local ReportScreen = require(script.Parent:WaitForChild("ReportScreen"))
local FeedbackScreen = require(script.Parent:WaitForChild("FeedbackScreen"))
local RewardBox = require(script.Parent:WaitForChild("RewardBox"))
local FairConfig = require(RS.Duels:WaitForChild("FairConfig"))
local PlayScreen = require(script.Parent:WaitForChild("PlayScreen"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local Mobile = require(script.Parent:WaitForChild("Mobile"))
for _, page in ipairs({ "MobileHome", "MobilePlay", "MobileSelect" }) do -- (each registers itself with Mobile)
	require(script.Parent:WaitForChild(page))
end

local Input = require(script.Parent:WaitForChild("Input"))

local Menu = { Current = nil, Chosen = 1, Screens = {}, Busy = false, Paused = false, CpuLevel = DuelConfig.Ai.Default, LastIntent = "queue" }
local C = Kit.C
local player = Players.LocalPlayer
local net, gui, hud, wipeBars

local function screen(name, dim)
	local f = Kit.make("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = dim or 1, Visible = false }, gui)
	local stage = Kit.make("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, f)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	return f, stage
end

-- the stage of a screen: 640 x 360 UI pixels at a whole-number scale in the middle of the window (Kit.Unit); the art
-- behind fills the rest. A phone's pages use the whole glass (Phone.Wide).
function Menu.Letterbox(f)
	local stage = f and f:FindFirstChild("Stage")
	local size = f and f.AbsoluteSize
	if not stage or size.Y <= 0 then
		return
	end
	local shape = stage:FindFirstChildOfClass("UIAspectRatioConstraint")
	if Kit.Compact() then
		local want = math.clamp(size.X / size.Y, 16 / 9, 16 / 9 * Phone.Wide)
		if shape and math.abs(shape.AspectRatio - want) > 0.001 then
			shape.AspectRatio = want
		end
		stage.Size, stage.Position = UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5)
		return
	end
	if shape and shape.AspectRatio ~= 16 / 9 then
		shape.AspectRatio = 16 / 9
	end
	local u = Kit.Theme.U
	local w, h = math.floor(DuelConfig.UiCanvas.W * u), math.floor(DuelConfig.UiCanvas.H * u)
	if stage.Size.X.Offset ~= w or stage.Size.X.Scale ~= 0 then
		stage.Size = UDim2.fromOffset(w, h)
	end
	-- (on a whole screen pixel, so nothing in it falls between two)
	local pos = UDim2.fromOffset(math.floor((size.X - w) / 2) + w / 2, math.floor((size.Y - h) / 2) + h / 2)
	if stage.Position ~= pos then
		stage.Position = pos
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

local function buildMastery()
	local f, st = screen("Mastery", 0.4)
	return f, MasteryScreen.Build(Menu, st)
end
local function buildSeason()
	local f, st = screen("Season", 0.4)
	return f, SeasonScreen.Build(Menu, st, net)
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

local function buildRank()
	local f, st = screen("Rank", 0.4)
	return f, RankScreen.Build(Menu, st)
end

local function buildMaps()
	local f, st = screen("MapSelect", 0.35)
	return f, MapSelect.Build(Menu, st, net)
end

local function buildSettings()
	local f, st = screen("Settings", 0.4)
	return f, SettingsScreen.Build(Menu, st, net)
end

-- PLAY: PlayScreen.lua (a feature panel for the mode under the cursor, the modes as slanted tiles, CPU LEVEL)
Menu.Rules = "Duel" -- the ruleset VS CPU plays: "Duel" or "Knockout" (MapSelect sends it)
Menu.PlayModes = PlayScreen.Modes
local function buildPlay()
	local f, st = screen("Play", 0.4)
	return f, PlayScreen.Build(Menu, st)
end

-- CREDITS: an end-credits reel (Duels.Credits) rolling up a dark screen, like the end of a film. It loops; SPACE
-- (a toggle) or holding the screen rolls it faster, UP / DOWN scroll it by hand, and with MENU MOTION reduced it waits for that.
local CreditsData = require(RS.Duels:WaitForChild("Credits"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local function buildCredits()
	local f, st = screen("Credits", 0.55)
	local box = Kit.page(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.88) })
	box.BackgroundColor3 = Color3.fromRGB(8, 6, 14)
	box.BackgroundTransparency = 0.02 -- a near-black card: the reel reads like film credits
	local aspect = (0.6 * 16) / (0.88 * 9)
	Kit.header(box, { Title = "CREDITS", Icon = "Credits", Aspect = aspect })
	-- the reel window, faded top and bottom so lines rise out of the dark and sink back into it
	local roll = Kit.make("Frame", { Name = "Roll", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.04, 0.13), Size = UDim2.fromScale(0.92, 0.58) }, box)
	local reel = Kit.make("Frame", { Name = "Reel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, roll)
	for _, side in ipairs({ "Top", "Bottom" }) do
		local top = side == "Top"
		local fade = Kit.make("Frame", { Name = "Fade" .. side, BackgroundColor3 = box.BackgroundColor3, BorderSizePixel = 0, ZIndex = 5, AnchorPoint = Vector2.new(0, top and 0 or 1), Position = UDim2.fromScale(0, top and 0 or 1), Size = UDim2.fromScale(1, 0.16) }, roll)
		Kit.make("UIGradient", { Rotation = top and 90 or -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }) }, fade)
	end
	-- lay the reel out in rows (ROW = one row's share of the window's height)
	local ROW = 0.075
	local rows = 0
	local items = {}
	local function line(name, text, color, h, x, w, align)
		local t = Kit.text(reel, { Name = name, Text = text, TextColor3 = color, TextXAlignment = align or Enum.TextXAlignment.Center, Position = UDim2.fromScale(x or 0.05, 0), Size = UDim2.fromScale(w or 0.9, 0) })
		table.insert(items, { T = t, Row = rows, H = h })
		return t
	end
	local n = 0
	local function id()
		n += 1
		return "Credit" .. n
	end
	for _, e in ipairs(CreditsData) do
		if e.Title then
			line("TitleCard", e.Title, C.Gold, 2.2)
			rows += 2.4
			if e.Sub then
				line(id(), e.Sub, C.Cyan, 0.7)
				rows += 1
			end
		elseif e.Section then
			line(id(), e.Section, C.Cyan, 0.75, 0.2, 0.6)
			for k, x in ipairs({ 0.05, 0.8 }) do
				local r = Kit.make("Frame", { Name = "Rule" .. k, BackgroundColor3 = C.Cyan, BackgroundTransparency = 0.4, BorderSizePixel = 0, Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(0.15, 0) }, reel)
				table.insert(items, { T = r, Row = rows + 0.36, H = 0.04 })
			end
			rows += 1.5
		elseif e.Role then
			line(id(), e.Role, C.Gold, 0.5)
			rows += 0.65
			for _, who in ipairs(e.Names or {}) do
				line(id(), who, C.Paper, 0.75)
				rows += 0.9
			end
			rows += 0.5
		elseif e.Cast then -- name on the left, their title on the right, as film casts are listed
			for k, ftr in ipairs(DuelConfig.Roster) do
				line("Cast" .. k, ftr.Name, ftr.Accent or C.Paper, 0.7, 0.05, 0.42, Enum.TextXAlignment.Right)
				line("CastTitle" .. k, string.upper(ftr.Title or ""), C.Dim, 0.5, 0.53, 0.42, Enum.TextXAlignment.Left).Name = "CastTitle" .. k
				items[#items].Row = rows + 0.12
				rows += 0.95
			end
		elseif e.Stages then
			for k, m in ipairs(Maps.List()) do
				line("Stage" .. k, m.Name, C.Paper, 0.65)
				rows += 0.85
			end
		elseif e.Line then
			line(id(), e.Line, C[e.Color or "Paper"] or C.Paper, 0.55)
			rows += 0.85
		elseif e.Gap then
			rows += e.Gap
		end
	end
	local reelH = rows * ROW -- the reel's height in window heights
	reel.Size = UDim2.fromScale(1, reelH)
	for _, it in ipairs(items) do
		it.T.Position = UDim2.fromScale(it.T.Position.X.Scale, it.Row / rows)
		it.T.Size = UDim2.fromScale(it.T.Size.X.Scale, it.H / rows)
	end
	-- THE ROSTER: every fighter's face drifting past under the reel, on a loop
	local clip = Kit.make("Frame", { Name = "Roster", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, ClipsDescendants = true, Position = UDim2.fromScale(0.05, 0.725), Size = UDim2.fromScale(0.9, 0.1) }, box)
	local count = #DuelConfig.Roster
	local fw = 0.1 / (0.9 * aspect) -- a square face, as a share of the strip's width
	local step = fw * 1.18
	local strip = Kit.make("Frame", { Name = "Strip", BackgroundTransparency = 1, Size = UDim2.fromScale(step * count * 2, 1) }, clip)
	for k = 1, count * 2 do
		local fid = (k - 1) % count + 1
		local cell = Kit.make("Frame", { Name = "Cell" .. k, BackgroundColor3 = DuelConfig.Roster[fid].Accent, BackgroundTransparency = 0.7, Position = UDim2.fromScale((k - 1) / (count * 2), 0.08), Size = UDim2.fromScale(fw / (step * count * 2), 0.84) }, strip)
		local face = FighterArt.Sprite(cell, fid, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
		face.Still = true
	end
	local thanks = Kit.text(box, { Name = "Thanks", Text = "THANK YOU FOR PLAYING!", TextColor3 = C.Gold, Position = UDim2.fromScale(0.08, 0.84), Size = UDim2.fromScale(0.84, 0.035) })
	local hint = Kit.text(box, { Name = "Hint", Text = Kit.TouchOnly() and "HOLD TO ROLL FASTER" or "SPACE: FAST FORWARD    UP / DOWN: SCROLL", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.955), Size = UDim2.fromScale(0.84, 0.025) })
	hint.ZIndex = box.ZIndex + 1
	plainButton(box, "BACK", UDim2.fromScale(0.5, 0.905), UDim2.fromScale(0.3, 0.06)).Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	local held = false
	roll.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			held = true
		end
	end)
	roll.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			held = false
		end
	end)
	local loop = step * count -- one full roster, in strip-widths of the clip
	local SPEED = 0.07 -- window heights per second
	-- a phone's window is short: the same rows over more window heights (names stay 14 px or more), and the title card
	-- is in the window from the start instead of a long empty page
	local function grow()
		return Kit.Compact() and 1.85 or 1
	end
	local function first()
		return Kit.Compact() and 0.75 or 0
	end
	return f, {
		Reel = reel,
		ReelHeight = reelH,
		OnShow = function(self)
			self.Enter = true
			self.Offset = first() -- how far the reel has risen (window heights); it starts just below the window
			reel.Size = UDim2.fromScale(1, reelH * grow())
			self.ReelHeight = reelH * grow()
			if Kit.Compact() then
				Kit.wordCap(reel.TitleCard, 40)
			end
			self.Last = nil
			self.Fast = false
		end,
		Step = function(self, now)
			if self.Enter then
				self.Enter = false
				self.T0 = Kit.ReduceMotion and now - 10 or now
			end
			local dt = math.clamp(now - (self.Last or now), 0, 0.1)
			self.Last = now
			local e = now - (self.T0 or now - 10)
			local k = 1 - (1 - math.clamp((e - 0.1) / 0.35, 0, 1)) ^ 3
			thanks.TextTransparency = 1 - k
			-- the roll: steady, faster while SPACE or the screen is held; still under MENU MOTION: REDUCED
			local still = Kit.ReduceMotion and not (self.Fast or held)
			if not still then
				self.Offset += dt * SPEED * ((self.Fast or held) and 5 or 1)
			end
			if self.Offset > self.ReelHeight + 1 then
				self.Offset = 0 -- the end: roll again from the title card
			end
			local y = Kit.ReduceMotion and 0.02 - self.Offset or 1 - self.Offset
			reel.Position = UDim2.fromScale(0, math.floor(y * 600) / 600) -- whole-pixel-ish steps, no shimmer
			local x = -((now * 0.04) % loop)
			strip.Position = UDim2.fromScale(math.floor(x * 400) / 400, 0)
		end,
		OnKey = function(self, k)
			if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Menu.Go("Main")
			elseif k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonA then
				self.Fast = not self.Fast -- (a toggle: menus get key presses only)
			elseif k == Enum.KeyCode.Up or k == Enum.KeyCode.W or k == Enum.KeyCode.DPadUp then
				self.Offset = math.max(0, (self.Offset or 0) - 0.3)
			elseif k == Enum.KeyCode.Down or k == Enum.KeyCode.S or k == Enum.KeyCode.DPadDown then
				self.Offset = math.min(self.ReelHeight + 1, (self.Offset or 0) + 0.3)
			end
		end,
	}
end

-- in-game HUD: its own ScreenGui that respects the top-bar inset, so the button never sits under Roblox's icons
local function buildGame()
	hud = Kit.make("ScreenGui", { Name = "DuelHud", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 5, Enabled = false }, player:WaitForChild("PlayerGui"))
	CombatHud.Build(hud)
	TrainingPanel.Build(hud)
	TouchControls.Build(hud)
	-- the keyboard line means nothing on a phone, and it would sit under the thumb buttons
	CombatHud.Keys.Visible = not TouchControls.Root.Visible
	CombatHud.Touch = TouchControls.Root.Visible
	Fx.Init(hud)
	MatchScreens.Build(hud, Menu, net)
	Tutorial.Build(hud, Menu, net)
	CombatHud.OnPause(function()
		Menu.Pause(not Menu.Paused)
	end)
	-- PAUSE: a dark veil and a column of buttons. The fight itself keeps running for the other player (it is
	-- online), but your fighter stands still and no key reaches it until you resume.
	local veil = Kit.make("Frame", { Name = "PauseMenu", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20 }, hud)
	local _, wing = Kit.Theme.Wing(veil, { From = 0.5, To = 0.34, Color = C.Coal, Transparency = 0.1, Position = UDim2.fromOffset(0, -120), Size = UDim2.new(1, 0, 1, 120), ZIndex = 20 })
	wing.Rows[1].Parent.Name = "Sheet"
	local box = Kit.make("Frame", { Name = "Box", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 21 }, veil)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 5 }, Kit.text(box, { Name = "Title", Text = "PAUSED", Pixel = true, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 }))
	local moves = MoveList.Build(box)
	local rows = {}
	local cursor = 1
	local function row(label, fn, only)
		local b = plainButton(box, label, UDim2.new(), UDim2.fromOffset(10, 10), C.Plum)
		b.ZIndex = 22
		for _, d in ipairs(b:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
			Menu.PausePoint(b)
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b)
		end)
		table.insert(rows, { B = b, Only = only, Go = fn })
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
	row("RESET POSITIONS", function()
		net:FireServer("Reset")
		Menu.Pause(false)
	end, "training")
	-- TRAINING: pick another fighter without leaving (same stage, same partner)
	row("SWAP FIGHTER", function()
		Menu.Pause(false, true)
		Menu.Go("Select", "trainswap")
	end, "partner").Name = "Btn_SWAPFIGHTER"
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
		if TrainingPanel.Hitboxes then
			UiTrack.Step("Training", "HitboxesOn")
		end
	end, "partner").Name = "Btn_HITBOXES"
	row("CONTROLS", function()
		Menu.ReturnTo = "Game"
		Menu.Pause(false, true)
		Menu.Go("Settings", "controls")
	end)
	row("SETTINGS", function()
		Menu.ReturnTo = "Game"
		Menu.Pause(false, true)
		Menu.Go("Settings")
	end)
	row("REPORT A PLAYER", function()
		Menu.Pause(false, true)
		ReportScreen.Show("Pause")
	end, "online").Name = "Btn_REPORT"
	row("LEAVE TUTORIAL", function()
		Menu.Pause(false)
		Menu.ToHome()
	end, "tutorial")
	local quit = row("QUIT TO MENU", function()
		Menu.Pause(false)
		Menu.ToHome() -- (asks first, with the exact cost, when leaving costs something)
	end)
	Menu.PauseVeil = veil
	local shown = {}
	-- the lit row (mouse, keys or pad)
	function Menu.PausePoint(b)
		cursor = table.find(shown, b) or 1
		for i, o in ipairs(shown) do
			o:SetAttribute("Focus", i == cursor and not Kit.TouchOnly() or nil)
		end
	end
	function Menu.PauseKey(k)
		local K = Enum.KeyCode
		local step = (k == K.S or k == K.Down or k == K.DPadDown) and 1 or ((k == K.W or k == K.Up or k == K.DPadUp) and -1 or 0)
		if step ~= 0 then
			UISound.Play("Hover")
			Menu.PausePoint(shown[(cursor - 1 + step) % #shown + 1])
		elseif k == K.Return or k == K.KeypadEnter or k == K.ButtonA then
			for _, r in ipairs(rows) do
				if r.B == shown[cursor] then
					UISound.Play("Select")
					r.Go(r.B)
					return
				end
			end
		end
	end
	local isTraining = false
	function Menu.LayoutPause(training) -- (nil: as it was)
		if training ~= nil then
			isTraining = training
		end
		training = isTraining
		local tut = Tutorial.Active
		shown = {}
		for _, r in ipairs(rows) do
			local show = r.Only == nil or (r.Only == "online" and MatchLink.Get("Kind", "") == "online" and ReportScreen.Any()) or (r.Only == "tutorial" and tut) or (r.Only == "training" and training)
				or (r.Only == "partner" and training and not tut)
			if r.B == quit and tut then
				show = false
			end
			r.B.Visible = show
			if show then
				table.insert(shown, r.B)
			end
		end
		quit.BackgroundColor3 = C.Red
		quit.Label.Text = MatchLink.Get("Kind", "") == "online" and "LEAVE MATCH" or "QUIT TO MENU"
		local phone = Kit.Compact()
		moves.Visible = not phone
		if phone then -- two columns of thumb-sized rows
			for i, b in ipairs(shown) do
				local k = Phone.Fit(b.Parent.AbsoluteSize)
				b.Position = UDim2.new(0.5, (i % 2 == 1 and -147 or 147) * k, 0.5, (74 + math.floor((i - 1) / 2) * 54 - 180) * k)
				b.Size = UDim2.fromOffset(282 * k, 49 * k)
				Phone.WholeWords(b.Label, 15 * k) -- (every row's words the same size)
				b.Label.Position, b.Label.Size = UDim2.fromScale(0.03, 0.3), UDim2.fromScale(0.94, 0.4)
			end
		else
			-- a leaning column on the left, the move list on the right (UI pixels, from the middle of the screen)
			local u = Kit.Theme.U
			local W, H = box.AbsoluteSize.X / u, box.AbsoluteSize.Y / u
			local function put(o, x, y, w, h)
				o.AnchorPoint = Vector2.zero
				o.Position, o.Size = UDim2.fromOffset(math.floor(x * u + 0.5), math.floor(y * u + 0.5)), UDim2.fromOffset(math.floor(w * u + 0.5), math.floor(h * u + 0.5))
			end
			put(box.Title, 32, 20, 200, 25)
			local step = math.min(38, (H - 72) / math.max(#shown, 1))
			for i, b in ipairs(shown) do
				put(b, 32 - (i - 1) * step * 0.09, 58 + (i - 1) * step, 196, step - 5)
				put(b.Label, 6, math.floor((step - 5 - 9) / 2 + 0.5), 184, 9)
			end
			local mx, my = W - 340, math.floor((H - 300) / 2)
			put(moves, mx, my, 316, 300)
			put(moves.Fighter, 12, 10, 200, 17)
			put(moves.Well, 164, 34, 140, 140)
			put(moves.Well.Stage, 2, 4, 136, 132)
			put(moves.Kind, 164, 182, 140, 9)
			put(moves.Says, 164, 196, 140, 92)
			for i = 1, 8 do
				local b = moves["Move" .. i]
				put(b, 8, 34 + (i - 1) * 32, 150, 27)
				put(b.Key, 4, 7, 32, 13)
				put(b.MoveName, 40, 9, 107, 9)
			end
		end
		Menu.PausePoint(shown[math.min(cursor, #shown)])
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
	if name == "Game" then
		LoadGate.Close()
		TitleScreen.Close() -- (straight into a match: no title over it)
	end
	hud.Enabled = name == "Game"
	gui.Enabled = name ~= "Game" and not TitleScreen.Playing and not LoadGate.Busy
	local s = Menu.Screens[name]
	if s and s.OnShow then
		s:OnShow(arg)
	end
	local st = s and s.Frame and s.Frame:FindFirstChild("Stage")
	local box = st and st:FindFirstChild("Box")
	Kit.Theme.Stale = true
	if s and s.Frame and name ~= "Game" then
		Kit.Theme.Dress(s.Frame) -- (rows a screen made since)
	end
	if box then
		Kit.enter(box)
	end
	Phone.Apply(name, s and s.Frame)
	local page = s and s.Frame and Mobile.Open(name, s, Menu)
	if page and page.Show then
		page.Show()
	end
	if page then
		page.Step(os.clock())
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

function Menu.Toast(msg, seconds, kind)
	Toast.Show(msg, seconds, kind, Menu.Current == "Game")
end

-- a fighter was confirmed on the select screen
function Menu.Picked(n, intent)
	-- the second pick (TRAINING / VS CPU): who the CPU plays; then the stage (MapSelect starts the match)
	if intent == "cpuvs" or intent == "trainvs" then
		Menu.Opponent = n
		Menu.Go("MapSelect", intent)
		return
	end
	if intent == "trainswap" then -- training: the server swaps your fighter in place
		Menu.Chosen = n
		Menu.Swapping = true
		net:FireServer("TrainSwap", n)
		Menu.Go("Game")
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
	elseif intent == "queue" then
		net:FireServer("Queue", Menu.QueueMode or "Casual1", n)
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
		if on then
			Menu.PausePoint(nil) -- (RESUME is lit first)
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

-- why the ranked modes are closed for you right now (nil = open). The server checks the same things
function Menu.RankedLock()
	local d = Menu.Data
	if not d then
		return nil
	end
	if not d.TutorialDone then
		return "FINISH THE TUTORIAL FIRST"
	end
	if d.Prog and Progression.LevelOf(d.Prog.Xp) < Modes.RankedLevel then
		return "OPENS AT LEVEL " .. Modes.RankedLevel
	end
	if type(d.Fair) == "table" then
		return FairConfig.Block(FairConfig.Clean(d.Fair), Modes.Get("Ranked1"), os.time())
	end
	return nil
end

-- what leaving right now would cost (nil = nothing): a running online match with players still in it
function Menu.LeaveCost()
	local phase = MatchLink.Get("DuelPhase", "none")
	local mode = Modes.Get(MatchLink.Get("Mode", ""))
	if not mode or MatchLink.Get("Kind", "") ~= "online" or MatchLink.Get("DuelPausedUntil", 0) > 0 or not (phase == "intro" or phase == "fight" or phase == "ko") then
		return nil
	end
	local rec = FairConfig.Clean(Menu.Data and Menu.Data.Fair)
	if phase == "intro" and not mode.Ranked and MatchLink.Get("DuelRound", 1) == 1 then
		return "LEAVING A MATCH YOU JUST FOUND LOWERS YOUR BEHAVIOUR SCORE. LEAVE?"
	end
	return FairConfig.LeaveText(rec, mode, os.time())
end

-- the online results: straight back in line for the same mode with the same fighter
function Menu.NextMatch(modeId)
	-- a party looks for its next match together: the leader asks for both
	local pt = PartyScreen.State
	if pt and #pt.Members > 1 and Modes.Get(modeId) and Modes.Get(modeId).Size == 4 then
		if pt.Host == game:GetService("Players").LocalPlayer.UserId then
			net:FireServer("PartyQueue", modeId)
		else
			Menu.Toast("THE PARTY LEADER STARTS THE NEXT MATCH", 3)
		end
		return
	end
	Menu.QueueMode = modeId
	net:FireServer("Queue", modeId, Menu.Chosen)
end

-- is something still over the menus (the loading lantern, the title, the wipe into the menu)?
function Menu.Covered()
	return LoadGate.Busy or TitleScreen.Playing or BootTransition.Playing or not gui.Enabled
end

function Menu.ToHome(sure)
	local cost = not sure and Menu.LeaveCost()
	if cost then
		Confirm.Ask({ Title = "LEAVE THE MATCH?", Text = cost, Yes = "LEAVE", No = "KEEP FIGHTING" }, function()
			Menu.ToHome(true)
		end, function()
			UiTrack.Step("Leave", "Stayed", MatchLink.Get("Mode", ""))
		end)
		UiTrack.Step("Leave", "Pressed", MatchLink.Get("Mode", ""))
		UiTrack.Step("Leave", "Warned", MatchLink.Get("Mode", ""))
		return
	end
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
	Menu.Net = remote -- the character select wears skins with it ("Equip")
	Menu.Screens, Menu.Current, Menu.Busy = {}, nil, false
	local pg = player:WaitForChild("PlayerGui")
	for _, n in ipairs({ "DuelMenu", "DuelHud" }) do
		local old = pg:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	Menu.Chosen = player:GetAttribute("Fighter") or Menu.Chosen
	UiTrack.Init(pg, net)
	gui = Kit.make("ScreenGui", { Name = "DuelMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10 }, pg)
	-- PHONES AND TABLETS: landscape only (sideways either way, following the device), and the menu kept inside
	-- the safe area, clear of the camera notch and of Roblox's top-bar buttons (Kit.Whole). A desktop keeps the
	-- whole window.
	pcall(function()
		pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	if UIS.TouchEnabled then
		Kit.Whole(gui)
		Kit.SafeInsets = true
	end
	task.spawn(Kit.CheckFont, pg) -- (a device without the pixel font gets a plain one instead of no words)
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
	for name, build in pairs({ Settings = buildSettings, Credits = buildCredits, Play = buildPlay, Shop = buildShop, Season = buildSeason, Mastery = buildMastery, MapSelect = buildMaps, Progress = buildProgress, Profile = buildProfile, Boards = buildBoards, Rank = buildRank, Party = buildParty }) do
		local fr, obj = build()
		obj.Frame = fr
		Menu.Screens[name] = obj
	end
	buildGame()
	Phone.Watch("Hud", hud.Top)
	Phone.Watch("Pause", Menu.PauseVeil.Box)
	Phone.Watch("Results", hud.Match.Results)
	Phone.Watch("StageCard", hud.Match.StageCard)
	Phone.Watch("Tutorial", hud.Tutorial)
	Phone.Watch("TrainingPanel", hud.TrainingPanel)
	Menu.Screens.Game = { Frame = Kit.make("Frame", { Name = "Game", BackgroundTransparency = 1, Visible = false }, gui) }

	wipeBars = {}
	for i = 1, 8 do
		table.insert(wipeBars, Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = i % 2 == 0 and C.Navy or C.Ink, Visible = false, ZIndex = 50, Position = UDim2.fromScale(-1, (i - 1) / 8), Size = UDim2.fromScale(1, 1 / 8 + 0.002) }, gui))
	end
	-- over the menus AND the fight: the online queue and the short notes
	local over = Kit.make("ScreenGui", { Name = "DuelOver", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 20 }, pg)
	Menu.Over = over
	QueueBox.Build(over, Menu, net)
	ReportScreen.Build(over, net)
	FeedbackScreen.Build(over, net)
	RankView.Build(over)
	Confirm.Build(over)
	Toast.Build(over)

	Phone.Watch("Report", over.Report.Box)
	Phone.Watch("Feedback", over.Feedback.Box)
	Phone.Watch("Confirm", over.Confirm.Box)
	if Kit.SafeInsets then -- the fight and the windows over it use the whole phone too
		Kit.Whole(hud)
		Kit.Whole(over)
	end
	Kit.setDevice(Input.Device) -- the keycaps follow what is in your hands
	Input.OnChanged(function()
		Kit.setDevice(Input.Device)
	end)
	TutorialPrompt.Build(gui, Menu, net) -- the first-visit "play the tutorial?" window over the home page
	Phone.Watch("TutorialPrompt", gui.TutorialPrompt.Box)
	for _, root in ipairs({ gui, over, Menu.PauseVeil, hud.Match }) do
		Kit.Theme.Dress(root)
	end
	AdminPanel.Build(pg, net, ShopScreen) -- admins only (the server decides who, and checks every request)

	net.OnClientEvent:Connect(function(msg, a, b)
		if msg == "Entered" then
			if Menu.Swapping then -- a training swap keeps the partner as it was
				Menu.Swapping = false
			elseif Menu.ResetCpuMode then
				Menu.ResetCpuMode()
			end
			Menu.Go("Game")
		elseif msg == "Party" then
			PartyScreen.Apply(a)
		elseif msg == "PartyInvite" then
			PartyScreen.Invite(over, a)
		elseif msg == "PartyNote" and type(a) == "string" then
			Menu.Toast(a, 3)
		elseif msg == "Rewards" then
			RewardBox.Set(a)
		elseif msg == "Rank" then
			RewardBox.Rank(a)
			RankView.Show(a)
		elseif msg == "RankSeason" then
			RankView.Season(a)
		elseif msg == "People" or msg == "ReportResult" then
			ReportScreen.Net(msg, a)
		elseif msg == "FeedbackResult" then
			FeedbackScreen.Net(msg, a)
		elseif msg == "Review" then
			AdminPanel.Review(a)
		elseif msg == "FeedbackList" then
			AdminPanel.Feedback(a)
		elseif msg == "Stats" then
			AdminPanel.StatsData(a)
		elseif msg == "Removed" and type(a) == "string" then -- taken out of a match for being away
			Menu.Go("Main")
			Confirm.Ask({ Title = "YOU WERE AWAY", Text = a, Yes = "OK", No = false })
		elseif msg == "Settings" then
			SettingsScreen.Apply(a)
			TitleScreen.Seen(type(a) == "table" and a.SeenTitle == true)
		elseif msg == "AdminResult" and type(a) == "table" then
			AdminPanel.Result(a)
			Menu.Toast(tostring(a.Text or ""))
		elseif msg == "Profile" then
			Menu.Data = type(a) == "table" and a or Menu.Data
			ShopScreen.Apply(a)
			AdminPanel.Apply(a)
			if Menu.Screens.Select and Menu.Screens.Select.ShowSkins then
				Menu.Screens.Select:ShowSkins() -- the SKINS strip and the roster follow what you own and wear
			end
			SeasonScreen.Apply(a)
			TutorialPrompt.Apply(a)
			if type(a) == "table" then
				ProgressScreen.Apply(a.Prog)
				ProfileScreen.Apply(a)
				RankScreen.Apply(a)
				BoardScreen.Profile(a)
			end
		elseif msg == "Board" then
			BoardScreen.Apply(a)
		elseif msg == "Progress" then
			ProgressScreen.Event(a)
			if type(a) == "table" and a.Kind == "Ending" then
				EndingScreen.Show(a.Fighter) -- the arcade ending plays over the results
			end
		elseif msg == "Coins" and type(a) == "number" and a > 0 and b == "IntroRefund" then
			Menu.Toast("EVERY FIGHTER HAS THEIR OWN ENTRANCE NOW: YOUR INTROS ARE REFUNDED, +" .. a .. " COINS")
		elseif msg == "Coins" and type(a) == "number" and a > 0 and b == "EmoteRefund" then
			Menu.Toast("GG, WOW! AND HMM? ARE FREE FOR EVERYONE NOW: YOUR COINS ARE BACK, +" .. a .. " COINS")
		elseif msg == "Coins" and type(a) == "number" and a > 0 then
			Menu.Toast("+" .. a .. " COINS")
			if b == "Tutorial" then
				Tutorial.Reward()
			end
		elseif msg == "Busy" then -- every match instance on this server is in use
			Menu.Toast("ALL ARENAS ARE IN USE - TRY AGAIN IN A MOMENT")
			if Menu.Current == "Game" then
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
	-- one of the first players (Duels.OG): said once, the visit they got it
	local told = false
	local function ogCheck()
		if me:GetAttribute("OGNew") == true and not told then
			told = true
			Menu.Toast("YOU ARE PLAYER " .. tostring(me:GetAttribute("OG")) .. " OF THE FIRST " .. DuelConfig.OG.Limit .. ": THE OG TAG IS YOURS FOR GOOD", 6, "Reward")
		end
	end
	me:GetAttributeChangedSignal("OGNew"):Connect(ogCheck)
	ogCheck()
	NameTag.Chat()
	net:FireServer("GetProfile")
	UIS.InputBegan:Connect(function(io, processed)
		if LoadGate.Busy or TitleScreen.Press() then -- (still loading) or PRESS ANY KEY
			return
		end
		if BootTransition.Playing then -- any key, click or tap skips the 8-bit wipe
			BootTransition.Skip()
			return
		end
		if processed then
			return
		end
		if Confirm.OnKey(io.KeyCode) or PartyScreen.OnKey(io.KeyCode) or RankView.OnKey(io.KeyCode) or ReportScreen.OnKey(io.KeyCode) or FeedbackScreen.OnKey(io.KeyCode) then -- (a window over everything takes the keys)
			return
		end
		if Menu.Current == "Game" then
			local k = io.KeyCode
			if k.Name == Input.Key("Pause") or k == Enum.KeyCode.ButtonStart or k == Enum.KeyCode.M then
				Menu.Pause(not Menu.Paused)
			elseif Menu.Paused and (k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB) then
				Menu.Pause(false)
			elseif Menu.Paused then
				Menu.PauseKey(k)
			end
			return
		end
		if TutorialPrompt.OnKey(io.KeyCode) then -- the window takes the keys while it is open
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
		RankView.Step(os.clock())
		FighterArt.Step(now)
		CosmeticFx.Step(now, Menu.Current == "Game" and CosmeticFx.Views or nil)
		if Menu.Current == "Game" then
			MatchScreens.Step(now)
			Tutorial.Step(now)
			if Menu.Paused and not Kit.Compact() then
				local mine = MatchLink.Fighter(player:GetAttribute("Slot") or 0)
				MoveList.Step(now, mine and mine:GetAttribute("FighterId") or Menu.Chosen, mine and mine:GetAttribute("Skin") ~= "" and mine:GetAttribute("Skin") or nil)
			end
			-- the key line: your first two matches, after that they are in PAUSE
			local d = Menu.Data
			CombatHud.Keys.Visible = not CombatHud.Touch and (not d or (d.Wins or 0) + (d.Losses or 0) < 2)
		end
		Cutscene.Gui().Enabled = Menu.Current == "Game"
		UiTrack.Run(now, Menu)
		QueueBox.Step()
		if not FxPool.Ready() then -- the fight's effects are made while the menus are up, a few a frame
			FxPool.Warm()
		end
		TutorialPrompt.Step(now, Menu.Current == "Main" and not Menu.Busy and not BootTransition.Playing and not TitleScreen.Playing and not LoadGate.Busy)
		DuelMusic.Volume = SettingsScreen.Music
		DuelMusic.Step(Menu.Current, now - (Menu.LastStep or now))
		Quality.Step(now - (Menu.LastStep or now), Menu.Current == "Game")
		Menu.LastStep = now
		local sc = Menu.Screens[Menu.Current]
		local page = sc and sc.Frame and Mobile.Open(Menu.Current, sc, Menu) -- (a phone's own page, or nil)
		if page then
			page.Step(now)
		else
			if sc and sc.Step then
				sc:Step(now)
			end
			Menu.Letterbox(sc and sc.Frame)
		end
		local cam = workspace.CurrentCamera
		local view = cam and cam.ViewportSize
		if now >= (Menu.NextPhone or 0) or view ~= Menu.LaidView then -- (at once when the window or a foldable changes)
			Menu.LaidView = view
			Kit.Insets()
			Menu.NextPhone = now + 0.25
			Phone.Step()
			if Menu.Paused then
				Menu.LayoutPause()
			end
			AdminPanel.Seat(Menu.Current, sc and sc.Tab)
			if sc and sc.Frame then
				Phone.Apply(Menu.Current, sc.Frame)
			end
		end
	end)
	Menu.Go("Main")
	-- then the title screen over the empty shrine, then the 8-bit wipe into the menu; the menu's entrance (the logo slam)
	-- starts again as the wipe begins
	gui.Enabled = false
	local function title()
		UiTrack.Step("Onboarding", "Loaded")
		TitleScreen.Play(pg, function()
			gui.Enabled = true
			UiTrack.Step("Onboarding", "TitlePassed")
			if not TitleScreen.WasSeen then -- (next time: the short one)
				TitleScreen.Seen(true)
				net:FireServer("SeenTitle")
			end
			BootTransition.Play(pg, function()
				local m = Menu.Screens.Main
				if Menu.Current == "Main" and m and m.OnShow then
					m:OnShow()
				end
			end)
		end)
	end
	LoadGate.Run(pg, FighterArt.First(), title) -- (the lantern first, while the first pictures load)
end

return Menu
