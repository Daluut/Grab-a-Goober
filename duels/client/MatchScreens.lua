--[[
	MATCH SCREENS  (StarterPlayerScripts.Duels.MatchScreens)   the match's cinematic moments, over the fight
	All driven by the server's match attributes (see server Match), so both players see the same beats:
	  VERSUS, ROUND n / FINAL ROUND, FIGHT!, K.O. / PERFECT / TIME / DRAW: the scenes of Scenes.lua, driven by the
	           phase and its server time, so both players see the same frame of the same scene
	  SKIP     after half a second: any key on the versus screen, ENTER at a K.O. or an ultimate, or the button.
	           The server moves on once every player in the match wants it
	  STAGE    after the entrances, the arena's name card slides in from the left (name, tagline, a red cut)
	  RESULTS  the winner's art in their victory pose, "<NAME> WINS", both players' max combo and damage,
	           what the match paid, line by line (RewardBox), and along the bottom REMATCH / CHANGE FIGHTER / HOME
	           and, online, REPORT (the rematch waits for both players)

	MatchScreens.Build(hud, router, net)   MatchScreens.Step(now)
	MatchScreens.Locked() -> true while the fighters may not move (intro, round end, results)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local RewardBox = require(script.Parent:WaitForChild("RewardBox"))
local ReportScreen = require(script.Parent:WaitForChild("ReportScreen"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local Scenes = require(script.Parent:WaitForChild("Scenes"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local Story = require(RS.Duels:WaitForChild("Story"))

local MatchScreens = {}
local C = DuelConfig.Ui
local R, U = DuelConfig.Rounds, DuelConfig.UltCine
local ui = {}
local router, net

-- our match instance's attributes (DuelPhase, DuelRound, ...) and bodies
local wsa = MatchLink.Get
local bodyIn = MatchLink.Fighter

function MatchScreens.Locked()
	local p = wsa("DuelPhase", "none")
	return p == "intro" or p == "over"
end

-- the 8-bit palette the results share with the fight HUD
local PX = {
	Black = Color3.fromRGB(20, 13, 28),
	Night = Color3.fromRGB(28, 18, 26),
	Panel = Color3.fromRGB(35, 22, 32),
	White = Color3.fromRGB(246, 235, 210),
	Grey = Color3.fromRGB(185, 172, 148),
}

local function bigText(parent, props)
	local t = Kit.text(parent, props)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 5 }, t)
	return t
end

function MatchScreens.Build(hud, r, remote)
	router, net = r, remote
	ui.Hud = hud
	local root = Kit.make("Frame", { Name = "Match", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 25 }, hud)
	ui.Root = root
	-- the scenes (Scenes.lua, played by Cutscene.lua): versus, the rounds, the round's end
	local over = Cutscene.Gui()
	ui.Scenes = {}
	for i, name in ipairs({ "Versus", "Versus4", "Round", "Final", "Fight", "Ko", "Perfect", "Time" }) do
		ui.Scenes[name] = Cutscene.Build(over, Scenes[name], 40 + i)
	end
	ui.Plates = {}
	for slot = 1, 2 do -- the PROFILE BORDER cosmetic frames the name card
		local right = slot == 2
		ui.Plates[slot] = Kit.make("Frame", { Name = "Border" .. slot, BackgroundTransparency = 1, AnchorPoint = Vector2.new(right and 1 or 0, 0.5), Position = UDim2.fromScale((right and 470 or 10) / 480, 221 / 270), Size = UDim2.fromScale(196 / 480, 62 / 270), ZIndex = 52 }, ui.Scenes.Versus.Root)
	end
	-- how to skip, and who else still has to (every player must want it)
	ui.Skip = Kit.make("TextButton", { Name = "Skip", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.24), Size = UDim2.fromOffset(190, 48), ZIndex = 80 }, over)
	Kit.make("UIStroke", { Color = C.Dim, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ui.Skip)
	ui.SkipText = Kit.fixed(Kit.text(ui.Skip, { Name = "Label", Text = "SKIP", ZIndex = 81, Position = UDim2.fromScale(0.05, 0.35), Size = UDim2.fromScale(0.9, 0.3) }))
	ui.Skip.Activated:Connect(function()
		MatchScreens.Skip()
	end)
	-- STAGE CARD: the arena's name over the opening of round 1
	local card = Kit.make("Frame", { Name = "StageCard", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.42, 0.13), ZIndex = 29 }, root)
	Kit.make("Frame", { Name = "Back", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 29 }, card)
	Kit.make("Frame", { Name = "Cut", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.04), ZIndex = 30 }, card)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0.012, 1), ZIndex = 30 }, card)
	ui.StageKicker = Kit.text(card, { Name = "Kicker", Text = "STAGE", TextColor3 = C.Dim, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.5, 0.16) })
	ui.StageName = bigText(card, { Name = "MapName", Text = "", TextColor3 = C.Gold, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.9, 0.42) })
	ui.StageTag = Kit.text(card, { Name = "Tagline", Text = "", TextColor3 = C.Paper, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.76), Size = UDim2.fromScale(0.9, 0.18) })
	ui.StageCard = card
	-- RESULTS: who won (and whether that is you), the winner in a spotlight, the match stats, what next
	-- RESULTS (8-bit): the winner on a stepped pixel podium under a spotlight, square rings pulsing out behind
	-- them, twinkles and pixel confetti in their colour; the name on a band with the fighter's title; a framed
	-- MATCH STATS table with each fighter's face and a damage bar; chunky framed buttons. Every part sits at a
	-- higher ZIndex than the part it is in, so it draws right however the ScreenGui sorts (Global in Studio).
	local res = Kit.make("Frame", { Name = "Results", BackgroundColor3 = PX.Night, BackgroundTransparency = 0.22, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 31 }, root)
	ui.Res = res
	-- pixel confetti, falling across the whole screen (moved in Step)
	ui.Confetti = {}
	local confetti = Kit.make("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 32 }, res)
	for i = 1, 28 do
		local c = Kit.make("Frame", { Name = "Bit" .. i, BackgroundColor3 = PX.White, BorderSizePixel = 0, Size = UDim2.fromOffset(i % 3 == 0 and 8 or 6, i % 3 == 0 and 8 or 6), ZIndex = 32 }, confetti)
		ui.Confetti[i] = { F = c, X = ((i * 37) % 100) / 100, Speed = 0.12 + ((i * 13) % 10) / 60, Phase = ((i * 29) % 100) / 100, Sway = ((i * 7) % 5) / 200 }
	end
	-- a stepped pixel spotlight behind the winner, in their colour
	local spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.3), Size = UDim2.fromScale(0.4, 0.6), ZIndex = 33 }, res)
	ui.ResBeam = {}
	for k = 0, 6 do
		ui.ResBeam[k + 1] = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.86 - k * 0.04, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, k / 7), Size = UDim2.fromScale(0.34 + k * 0.1, 1 / 7 + 0.002), ZIndex = 34 }, spot)
	end
	-- square rings pulsing out from behind the winner
	local rings = Kit.make("Frame", { Name = "Rings", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.27, 0.6), Size = UDim2.fromScale(0.3, 0.5), ZIndex = 33 }, res)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, rings)
	ui.ResRings = {}
	for i = 1, 4 do
		local r = Kit.make("Frame", { Name = "Ring" .. i, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), ZIndex = 34 }, rings)
		ui.ResRings[i] = Kit.make("UIStroke", { Color = PX.White, Thickness = 4, Transparency = 0.5 }, r)
		ui.ResRings[i].Parent.Name = "Ring" .. i
	end
	-- the podium: three stepped blocks, the top one in the winner's colour with a white lip
	ui.ResPodium = {}
	for i, d in ipairs({ { 0.2, 0.035 }, { 0.26, 0.035 }, { 0.32, 0.04 } }) do
		local y = 0.775 + (i - 1) * 0.03
		local blk = Kit.make("Frame", { Name = "Step" .. i, BackgroundColor3 = i == 1 and C.Red or (i == 2 and PX.Panel or PX.Night), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.27, y), Size = UDim2.fromScale(d[1], d[2] + 0.002), ZIndex = 35 + (4 - i) }, res)
		Kit.make("UIStroke", { Color = PX.Black, Thickness = 3 }, blk)
		Kit.make("Frame", { Name = "Lip", BackgroundColor3 = PX.White, BackgroundTransparency = i == 1 and 0 or 0.7, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3), ZIndex = 39 }, blk)
		ui.ResPodium[i] = blk
	end
	-- the winner's VICTORY ANIMATION cosmetic plays behind them
	ui.ResVictory = Kit.make("Frame", { Name = "VictoryFx", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.27, 0.81), Size = UDim2.fromScale(0.5, 0.66), ZIndex = 41 }, res)
	ui.ResArt = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.27, 0.785), Size = UDim2.fromScale(0.34, 0.5), ZIndex = 40 }, res)
	-- twinkles round the winner: little pixel crosses that blink
	ui.Twinkles = {}
	for i, pos in ipairs({ { 0.12, 0.42 }, { 0.42, 0.38 }, { 0.09, 0.66 }, { 0.45, 0.6 }, { 0.17, 0.33 }, { 0.38, 0.75 } }) do
		local t = Kit.make("Frame", { Name = "Twinkle" .. i, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromOffset(15, 15), ZIndex = 42 }, res)
		for _, q in ipairs({ { 5, 0, 5, 15 }, { 0, 5, 15, 5 } }) do
			Kit.make("Frame", { BackgroundColor3 = PX.White, BorderSizePixel = 0, Position = UDim2.fromOffset(q[1], q[2]), Size = UDim2.fromOffset(q[3], q[4]), ZIndex = 43 }, t)
		end
		ui.Twinkles[i] = t
	end
	-- top: VICTORY / DEFEAT, then the band with the winner's name and their title
	ui.ResOutcome = Kit.text(res, { Name = "Outcome", Text = "", TextColor3 = C.Gold, ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.075), Size = UDim2.fromScale(0.4, 0.06), TextStrokeTransparency = 0, TextStrokeColor3 = PX.Black })
	local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1.2, 0.16), Rotation = -4, ZIndex = 44 }, res)
	ui.ResBand = band
	for k, y in ipairs({ 0, 1 }) do -- 8-bit trim: a black rule and a white rule along each edge
		Kit.make("Frame", { Name = "Trim" .. k, BackgroundColor3 = PX.Black, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 6), ZIndex = 45 }, band)
		Kit.make("Frame", { Name = "Rule" .. k, BackgroundColor3 = PX.White, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, y), Position = UDim2.new(0, 0, y, y == 0 and 9 or -9), Size = UDim2.new(1, 0, 0, 3), ZIndex = 45 }, band)
	end
	ui.ResBandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), Size = UDim2.fromScale(1.2, 0.012), Rotation = -4, ZIndex = 44 }, res)
	ui.ResWinner = bigText(res, { Name = "Winner", Text = "", TextColor3 = C.Paper, ZIndex = 46, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.185), Size = UDim2.fromScale(0.7, 0.09), Rotation = -4 })
	ui.ResTitle = Kit.text(res, { Name = "WinnerTitle", Text = "", TextColor3 = C.Gold, ZIndex = 46, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.258), Size = UDim2.fromScale(0.4, 0.035), Rotation = -4, TextStrokeTransparency = 0, TextStrokeColor3 = PX.Black })
	-- the loser, small and dark at the podium's foot, and what the winner has to say
	ui.ResLoser = Kit.make("Frame", { Name = "LoserBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.09, 0.845), Size = UDim2.fromScale(0.17, 0.26), ZIndex = 35 }, res)
	local quote = Kit.make("Frame", { Name = "Quote", BackgroundColor3 = PX.Black, BackgroundTransparency = 0.1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.27, 0.788), Size = UDim2.fromScale(0.46, 0.05), ZIndex = 47 }, res)
	Kit.make("UIStroke", { Color = PX.White, Thickness = 2 }, quote)
	ui.ResQuote = Kit.text(quote, { Name = "Line", Text = "", TextColor3 = C.Paper, ZIndex = 48, Position = UDim2.fromScale(0.03, 0.2), Size = UDim2.fromScale(0.94, 0.6) })
	ui.ResQuoteBox = quote
	-- MATCH STATS: an 8-bit framed table, each row with the fighter's face and a bar for their share of damage
	local stats = Kit.make("Frame", { Name = "Stats", BackgroundColor3 = PX.Panel, BorderSizePixel = 0, Position = UDim2.fromScale(0.52, 0.325), Size = UDim2.fromScale(0.4, 0.23), ZIndex = 44 }, res)
	Kit.make("UIStroke", { Name = "Edge", Color = PX.Black, Thickness = 3 }, stats)
	Kit.Theme.Board(stats)
	local line = Kit.make("Frame", { Name = "Line", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 45 }, stats)
	Kit.make("UIStroke", { Color = Kit.Theme.Tone.WoodDark, Thickness = 1 }, line)
	ui.ResStats = stats
	local headBar = Kit.make("Frame", { Name = "HeadBar", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.2), ZIndex = 45 }, stats)
	Kit.text(headBar, { Name = "Head", Text = "THIS MATCH", TextColor3 = C.Paper, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.6, 0.6) })
	ui.ResRows, ui.ResFaceBox, ui.ResDmgBar = {}, {}, {}
	for row = 2, 3 do
		local y = 0.42 + (row - 2) * 0.29
		local band2 = Kit.make("Frame", { Name = "Row" .. row, BackgroundColor3 = PX.Night, BackgroundTransparency = 0.2, BorderSizePixel = 0, Position = UDim2.fromScale(0.03, y), Size = UDim2.fromScale(0.94, 0.25), ZIndex = 45 }, stats)
		ui.ResRows[row - 1] = Kit.make("Frame", { Name = "Win", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Visible = false, Size = UDim2.fromScale(0.012, 1), ZIndex = 47 }, band2)
		local face = Kit.make("Frame", { Name = "Face", BackgroundColor3 = PX.Black, BorderSizePixel = 0, ClipsDescendants = true, Position = UDim2.fromScale(0.02, 0.06), Size = UDim2.fromScale(0.1, 0.88), ZIndex = 46 }, band2)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, face)
		Kit.make("UIStroke", { Color = PX.White, Thickness = 2 }, face)
		ui.ResFaceBox[row - 1] = face
		local track = Kit.make("Frame", { Name = "DmgTrack", BackgroundColor3 = PX.Black, BorderSizePixel = 0, Position = UDim2.fromScale(0.15, 0.84), Size = UDim2.fromScale(0.8, 0.1), ZIndex = 46 }, band2)
		ui.ResDmgBar[row - 1] = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 47 }, track)
	end
	ui.Stats = {}
	for row = 1, 3 do
		for col = 1, 3 do
			local y = row == 1 and 0.235 or (0.44 + (row - 2) * 0.29)
			local x = col == 1 and 0.16 or (0.45 + (col - 2) * 0.27)
			local t = Kit.text(stats, { Name = "S" .. row .. col, Text = "", ZIndex = 48, TextColor3 = row == 1 and PX.Grey or C.Paper, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(col == 1 and 0.3 or 0.24, row == 1 and 0.09 or 0.15), TextXAlignment = col == 1 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center })
			Kit.cap(t, row == 1 and 18 or 30)
			ui.Stats[row * 10 + col] = t
		end
	end
	ui.Stats[11].Text = "FIGHTER"
	ui.Stats[12].Text = "MAX COMBO"
	ui.Stats[13].Text = "DAMAGE"
	RewardBox.Build(res)
	-- the buttons: one row along the bottom, each big enough for a thumb
	ui.ResButtons = {}
	local function button(label, i, fn, primary, says)
		local x = 0.04 + (i - 1) * 0.232
		local base = primary and C.Red or C.Navy
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = base, BorderSizePixel = 0, Position = UDim2.fromScale(x, 0.85), Size = UDim2.fromScale(0.222, 0.135), ZIndex = 44 }, res)
		Kit.make("UIStroke", { Name = "Edge", Color = PX.Black, Thickness = 3 }, b)
		local l = Kit.text(b, { Name = "Label", Text = says or label, ZIndex = 46, Position = UDim2.fromScale(0.06, 0.3), Size = UDim2.fromScale(0.88, 0.4), TextStrokeTransparency = 0, TextStrokeColor3 = PX.Black })
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b, l)
		end)
		table.insert(ui.ResButtons, { B = b, X = x })
		return b
	end
	ui.Rematch = button("REMATCH", 1, function(_, l)
		if l.Text == "NEXT MATCH" then
			router.NextMatch(wsa("Mode", "Casual1"))
			return
		end
		local res = Players.LocalPlayer:GetAttribute("ArcadeResult") or ""
		if res == "won" or res == "lost" then
			net:FireServer("ArcadeNext") -- ARCADE: the next stage, or this one again
			l.Text = "GET READY..."
		elseif res ~= "clear" then
			net:FireServer("Rematch")
			l.Text = "WAITING..."
		end
	end, true)
	ui.ArcadeLine = Kit.text(res, { Name = "ArcadeLine", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 46, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.6, 0.04), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.Second = button("CHARACTERS", 2, function(_, l)
		if l.Text == "NEXT MATCH" then
			router.NextMatch(wsa("Mode", "Casual1"))
			return
		end
		net:FireServer("Leave")
		if router.InParty and router.InParty() then
			router.Go("Party") -- a party match: back to the party lobby
			return
		end
		router.Go("Select", router.LastIntent or "queue")
	end, false, "CHANGE FIGHTER")
	button("MAIN MENU", 3, function()
		router.ToHome()
	end, false, "HOME")
	ui.ReportBtn = button("REPORT", 4, function()
		ReportScreen.Show()
	end)
	return root
end

-- the skin a body wears (an id, or nil for the fighter's own colours)
local function skinOf(m)
	local s = m and m:GetAttribute("Skin")
	return (s ~= nil and s ~= "") and s or nil
end

local function setArt(box, key, n, mirrored, skin)
	if not ui[key] then
		-- one above its box: with Global sorting (Studio) a lower ZIndex would draw under the dark results sheet
		ui[key] = FighterArt.Sprite(box, n, { Name = "Art", ZIndex = box.ZIndex + 1, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1) }, nil, mirrored)
	end
	FighterArt.Set(ui[key], n, skin) -- in the skin they wear
end

-- WHAT CAN BE SKIPPED NOW: "versus" (also the entrances), "ko", "cine" (an ultimate's cut-in), or nil; and since when
local function skippable(phase, t, round)
	if phase == "intro" and round == 1 and t < R.VersusTime + R.EntranceTime then
		return "versus", t < R.VersusTime and t or t - R.VersusTime
	elseif phase == "ko" and t < R.KoTime then
		return "ko", t
	end
	for _, m in ipairs(MatchLink.Fighters()) do
		local at = m:GetAttribute("CineAt") or 0
		if at > 0 and DuelConfig.Now() - at < U.Cut then
			return "cine", DuelConfig.Now() - at
		end
	end
	return nil
end

-- a key was pressed (nil: the SKIP button). Any key skips the versus screen and the entrances; in the middle of a
-- fight the fingers are busy, so there it takes ENTER / BACK (or the button)
function MatchScreens.Skip(key)
	local phase = wsa("DuelPhase", "none")
	local what, since = skippable(phase, DuelConfig.Now() - wsa("DuelPhaseAt", 0), wsa("DuelRound", 1))
	if not what or since < U.SkipAfter then
		return false
	end
	if key and what ~= "versus" and key ~= Enum.KeyCode.Return and key ~= Enum.KeyCode.ButtonSelect then
		return false
	end
	net:FireServer("Skip") -- (the server moves everyone on together, once every player wants it)
	return true
end

-- who stands where, for the versus screen
local function side(slot)
	local m = bodyIn(slot)
	if not m then
		return nil
	end
	local n = m:GetAttribute("FighterId") or 1
	local r = DuelConfig.Roster[n]
	local banner = DuelConfig.ShopById[m:GetAttribute("Banner") or ""]
	local title = DuelConfig.ShopById[m:GetAttribute("Title") or ""]
	local owner = Players:GetPlayerFromCharacter(m)
	local out = {
		Id = n, Name = r.Name, Title = title and title.Name or r.Title:upper(), Accent = r.Accent, Skin = skinOf(m),
		Dark = banner and banner.Color or r.Accent:Lerp(C.Ink, 0.62), Motif = r.Kit.UltFx, C1 = r.Kit.UltColor, C2 = r.Kit.UltColor2,
		Who = owner and owner.DisplayName or (m:GetAttribute("Partner") and "CPU" or "PLAYER " .. slot),
	}
	if wsa("Ranked", false) == true and owner then
		local ladder = (wsa("Size", 2) or 2) > 2 and "Two" or "One"
		local tier, div = RankView.Decode(owner:GetAttribute("Rank" .. ladder))
		out.Tier = tier
		out.RankText = tier > 0 and (Rank.Name(tier, div) .. "  " .. (owner:GetAttribute("RankRp" .. ladder) or 0) .. " RP") or "PLACEMENTS"
	end
	return out
end

local function play(name, ctx, t)
	local s = ui.Scenes[name]
	for k, o in pairs(ui.Scenes) do
		if k ~= name then
			Cutscene.Hide(o)
		end
	end
	if ctx then
		Cutscene.Bind(s, ctx)
	end
	ui.Now = name
	return Cutscene.At(s, t)
end

local lastPhase, lastAt, bound = nil, nil, nil

local function scenes(phase, at, t, round)
	if phase ~= lastPhase or at ~= lastAt then
		-- (skipped ahead: the same beat, further along; anything else starts its scene from the top)
		lastPhase, lastAt = phase, at
	end
	local me = Players.LocalPlayer
	local size = wsa("Size", 2) or 2
	if phase == "intro" and round == 1 and t < R.VersusTime + 0.3 then
		local name = size > 2 and "Versus4" or "Versus"
		local key = "vs" .. MatchLink.Id() .. ":" .. wsa("DuelMatchId", 0)
		for slot = 1, size do -- (who they are too: a body that still had its last fighter is shown right once it changes)
			local b = bodyIn(slot)
			key = key .. ":" .. (b and tostring(b:GetAttribute("FighterId")) .. tostring(b:GetAttribute("Skin") or "") or "-")
		end
		-- (bound again if the bodies came in late)
		local here = (bodyIn(1) and 1 or 0) + (bodyIn(2) and 1 or 0)
		if here < 2 then
			return
		end
		local ctx
		if bound ~= key then
			bound = key
			ctx = { P = { side(1), side(2), size > 2 and side(3) or nil, size > 2 and side(4) or nil }, Map = Maps.Get(wsa("MapId", nil)).Name }
			ctx.Rival = size == 2 and Story.Rivalry(ctx.P[1].Name, ctx.P[2].Name) or nil
			local stage, stages = me:GetAttribute("ArcadeStage") or 0, me:GetAttribute("ArcadeStages") or 0
			ctx.Line = stage > 0 and (stage == stages and "ARCADE  FINAL STAGE" or ("ARCADE  STAGE " .. stage .. " / " .. stages)) or nil
			if size == 2 then
				for slot = 1, 2 do
					CosmeticFx.Border(ui.Plates[slot], DuelConfig.ShopById[bodyIn(slot):GetAttribute("Border") or ""])
				end
			end
		end
		play(name, ctx, t)
		if size == 2 then -- (the borders keep to the cards: Cutscene.Fit)
			local kx, ky = Cutscene.Fit(ui.Scenes.Versus)
			for slot, plate in ipairs(ui.Plates) do
				plate.Position = UDim2.fromScale(0.5 + ((slot == 2 and 470 or 10) / 480 - 0.5) * kx, 0.5 + (221 / 270 - 0.5) * ky)
				plate.Size = UDim2.fromScale(196 / 480 * kx, 62 / 270 * ky)
			end
		end
		return
	end
	if phase == "intro" then
		local into = t - (round == 1 and (R.VersusTime + R.EntranceTime) or 0) -- (after the entrances)
		if into >= 0 then
			local need = wsa("DuelRoundsToWin", 2)
			local final = need > 1 and wsa("DuelWins1", 0) == need - 1 and wsa("DuelWins2", 0) == need - 1
			local name = final and "Final" or "Round"
			local key = name .. MatchLink.Id() .. ":" .. wsa("DuelMatchId", 0) .. ":" .. round
			play(name, bound ~= key and { Text = final and "FINAL ROUND" or ("ROUND " .. round) } or nil, into)
			bound = key
			return
		end
	elseif phase == "fight" and t < Scenes.Fight.Length then
		play("Fight", bound ~= "fight" .. at and {} or nil, t)
		bound = "fight" .. at
		return
	elseif phase == "ko" then
		local res = wsa("DuelResult", "KO")
		local name = ({ KO = "Ko", PERFECT = "Perfect" })[res] or "Time"
		local ctx
		if bound ~= "ko" .. round .. ":" .. MatchLink.Id() .. ":" .. wsa("DuelMatchId", 0) then
			bound = "ko" .. round .. ":" .. MatchLink.Id() .. ":" .. wsa("DuelMatchId", 0)
			local w = wsa("DuelRoundWinner", 0)
			local wm = w > 0 and bodyIn(w)
			local who = wm and (size > 2 and (w == 1 and "RED TEAM" or "BLUE TEAM") or DuelConfig.Roster[wm:GetAttribute("FighterId") or 1].Name) or nil
			ctx = { Text = ({ KO = "K.O.", PERFECT = "PERFECT", TIME = "TIME", DRAW = "DRAW" })[res] or res, Sub = who and (who .. " TAKES THE ROUND") or "NO ONE TAKES IT" }
			if wm and size <= 2 then
				local lm = bodyIn(3 - w)
				ctx.Winner = { Id = wm:GetAttribute("FighterId"), Skin = skinOf(wm), Side = w == 1 and -1 or 1 }
				ctx.Loser = lm and { Id = lm:GetAttribute("FighterId"), Skin = skinOf(lm), Side = -ctx.Winner.Side } or nil
			end
		end
		play(name, ctx, math.max(t, 0))
		return
	end
	if ui.Now then
		for _, s in pairs(ui.Scenes) do
			Cutscene.Hide(s)
		end
		ui.Now = nil
	end
end

function MatchScreens.Playing()
	return ui.Now, ui.Now and ui.Scenes[ui.Now] or nil
end

function MatchScreens.Step(now)
	if not ui.Root then
		return
	end
	local phase = wsa("DuelPhase", "none")
	local at = wsa("DuelPhaseAt", 0)
	local t = DuelConfig.Now() - at
	local round = wsa("DuelRound", 1)
	local me = Players.LocalPlayer
	local stage, stages = me:GetAttribute("ArcadeStage") or 0, me:GetAttribute("ArcadeStages") or 0
	scenes(phase, at, t, round)
	-- SKIP: shown once a scene may be skipped
	local what, since = skippable(phase, t, round)
	local can = what ~= nil and since >= U.SkipAfter
	ui.Skip.Visible = can
	if can then
		local n, of = wsa("DuelSkips", 0) or 0, wsa("DuelSkipOf", 1) or 1
		local touch = Kit.TouchOnly()
		ui.Skip.Position = UDim2.fromScale(0.985, what == "versus" and 0.08 or 0.24) -- (the versus screen has no bars on top: clear of the faces)
		ui.SkipText.Text = n > 0 and (n .. " / " .. of .. " WANT TO SKIP") or (touch and "SKIP" or (what == "versus" and "ANY KEY: SKIP" or "ENTER: SKIP"))
	end
	-- the stage card: slides in as round 1 opens, holds, then slides back out before FIGHT!
	local into1 = t - R.VersusTime - (R.EntranceTime or 0)
	local cardOn = phase == "intro" and round == 1 and into1 >= 0 and into1 < R.IntroTime
	ui.StageCard.Visible = cardOn
	if cardOn then
		local map = Maps.Get(wsa("MapId", nil))
		ui.StageName.Text = map.Name
		ui.StageTag.Text = (map.Tagline or ""):upper()
		local inK = 1 - (1 - math.clamp(into1 / 0.3, 0, 1)) ^ 3
		local outK = math.clamp((into1 - (R.IntroTime - 0.3)) / 0.3, 0, 1)
		ui.StageCard.Position = UDim2.fromScale(0.04 - (1 - inK) * 0.5 - outK * 0.5, 0.2)
	end
	-- RESULTS
	local over = phase == "over"
	if over and not ui.Res.Visible then
		local w = wsa("DuelWinner", 1)
		local wm = bodyIn(w)
		local n = wm and wm:GetAttribute("FighterId") or 1
		local rr = DuelConfig.Roster[n]
		local me = DuelConfig.TeamOf(Players.LocalPlayer:GetAttribute("Slot") or 0) -- (2V2: your side)
		local teams = (MatchLink.Get("Size", 2) or 2) > 2
		ui.ResWinner.Text = (teams and (w == 1 and "RED TEAM" or "BLUE TEAM") or rr.Name) .. " WINS" .. ((me == w) and "!" or "")
		local mine = me == 1 or me == 2
		ui.ResOutcome.Text = not mine and "MATCH OVER" or (me == w and (wsa("DuelForfeit", false) and "OPPONENT LEFT: VICTORY" or "VICTORY") or "DEFEAT")
		ui.ResOutcome.TextColor3 = not mine and C.Paper or (me == w and C.Gold or C.Red)
		local banner = wm and DuelConfig.ShopById[wm:GetAttribute("Banner") or ""]
		ui.ResBand.BackgroundColor3 = banner and banner.Color or rr.Accent
		CosmeticFx.Banner(ui.ResBand, banner)
		for _, b in ipairs(ui.ResBeam) do
			b.BackgroundColor3 = rr.Accent
		end
		local title = wm and DuelConfig.ShopById[wm:GetAttribute("Title") or ""]
		ui.ResTitle.Text = teams and "" or (title and title.Name or string.upper(rr.Title or ""))
		CosmeticFx.Stop(ui.VictoryFx)
		local victory = wm and DuelConfig.ShopById[wm:GetAttribute("Victory") or ""]
		ui.VictoryFx = victory and victory.Kind == "Victory" and CosmeticFx.Play(ui.ResVictory, victory, { ZIndex = 41 }) or nil
		ui.ResPodium[1].BackgroundColor3 = rr.Accent
		for _, rg in ipairs(ui.ResRings) do
			rg.Color = rr.Accent
		end
		for i, c in ipairs(ui.Confetti) do
			c.F.BackgroundColor3 = ({ rr.Accent, Color3.fromRGB(255, 170, 200), Color3.fromRGB(255, 222, 232) })[i % 3 + 1] -- petals, and the winner's colour
		end
		ui.ResAt = os.clock()
		for i, mark in ipairs(ui.ResRows) do
			mark.Visible = i == w
		end
		setArt(ui.ResArt, "ResArtRec", n, false, skinOf(wm))
		-- the winning pose, held on its last drawing (no drop back into the idle, which steps like a walk)
		ui.ResArtRec.NoSettle = true
		FighterArt.PlayHold(ui.ResArtRec, "victory", math.huge)
		local lm = bodyIn(3 - w)
		local ln = lm and lm:GetAttribute("FighterId") or nil
		if ln then
			setArt(ui.ResLoser, "ResLoserRec", ln, true, skinOf(lm))
			ui.ResLoserRec.NoSettle = true
			FighterArt.PlayHold(ui.ResLoserRec, "defeat", math.huge)
			ui.ResLoserRec.Label.ImageColor3 = Color3.fromRGB(120, 112, 144)
		end
		ui.ResLoser.Visible = ln ~= nil
		-- (the match's own number picks the line, so every screen shows the same one)
		ui.ResSaid, ui.ResRival = Story.Quote(rr.Name, ln and DuelConfig.Roster[ln].Name or "", wsa("DuelMatchId", 0) + MatchLink.Id() + math.floor(wsa("DuelDamage1", 0)))
		ui.ResQuote.TextColor3 = ui.ResRival and C.Gold or C.Paper
		local total = math.max(1, wsa("DuelDamage1", 0) + wsa("DuelDamage2", 0))
		for slot = 1, 2 do
			local m = bodyIn(slot)
			local fid = m and (m:GetAttribute("FighterId") or 1)
			local nm = fid and DuelConfig.Roster[fid].Name or "-"
			ui.Stats[(slot + 1) * 10 + 1].Text = nm
			ui.Stats[(slot + 1) * 10 + 2].Text = tostring(wsa("DuelMaxCombo" .. slot, 0))
			ui.Stats[(slot + 1) * 10 + 3].Text = tostring(math.floor(wsa("DuelDamage" .. slot, 0)))
			ui.ResDmgBar[slot].Size = UDim2.fromScale(math.clamp(wsa("DuelDamage" .. slot, 0) / total, 0, 1), 1)
			ui.ResDmgBar[slot].BackgroundColor3 = fid and DuelConfig.Roster[fid].Accent or C.Gold
			if fid then
				local key = "ResFace" .. slot
				if not ui[key] then
					local box = ui.ResFaceBox[slot]
					ui[key] = FighterArt.Sprite(box, fid, { Name = "Art", ZIndex = box.ZIndex + 1, Size = UDim2.fromScale(1, 1) }, "face", false)
					ui[key].Fill, ui[key].Still = true, true -- the same head-and-shoulders framing as the roster tiles
				end
				FighterArt.Set(ui[key], fid, skinOf(m)) -- in the skin they wore
			end
		end
		ui.Stats[12].Text = Kit.Compact() and "COMBO" or "MAX COMBO"
		ui.Rematch.Label.Text = "REMATCH"
		-- entrance: the band sweeps across, the outcome drops in, the stats slide in from the right, the buttons from below
		local quick = Kit.ReduceMotion
		Kit.anim(quick and 0.01 or 0.4, function(k)
			ui.ResBand.Size = UDim2.fromScale(1.2 * k, 0.16)
			ui.ResBandEdge.Size = UDim2.fromScale(1.2 * k, 0.012)
			ui.ResOutcome.Position = Kit.Compact() and ui.ResOutcome.Position or UDim2.fromScale(0.5, 0.075 - 0.06 * (1 - k))
			if not Kit.Compact() then -- (a phone has its own places: Phone.lua)
				ui.ResStats.Position = UDim2.fromScale(0.52 + 0.5 * (1 - k), 0.325)
			end
		end)
		for i, rb in ipairs(Kit.Compact() and {} or ui.ResButtons) do
			Kit.anim(quick and 0.01 or (0.35 + i * 0.08), function(k)
				local kk = math.clamp(k * (1 + i * 0.25) - i * 0.25, 0, 1)
				rb.B.Position = UDim2.fromScale(rb.X, 0.85 + 0.2 * (1 - kk))
			end)
		end
		-- the fight HUD and the touch buttons step aside for the results
		local top = ui.Hud and ui.Hud:FindFirstChild("Top")
		if top then
			top.Visible = false
		end
		local touch = ui.Hud and ui.Hud:FindFirstChild("Touch")
		if touch and touch.Visible then
			touch.Visible = false
			ui.TouchHidden = touch
		end
		UISound.Play("Confirm")
	end
	if ui.Res.Visible and not over then -- results closed: the HUD comes back
		CosmeticFx.Stop(ui.VictoryFx)
		ui.VictoryFx = nil
		local top = ui.Hud and ui.Hud:FindFirstChild("Top")
		if top then
			top.Visible = true
		end
		if ui.TouchHidden then
			ui.TouchHidden.Visible = true
			ui.TouchHidden = nil
		end
	end
	ui.Res.Visible = over
	RewardBox.Step(os.clock(), over)
	if over and ui.RankWide ~= RewardBox.Wide and not Kit.Compact() then -- a ranked match: three boards instead of two
		ui.RankWide = RewardBox.Wide
		local wide = RewardBox.Wide
		ui.ResStats.Size = UDim2.fromScale(0.4, wide and 0.185 or 0.23)
		ui.Res.Rewards.Position, ui.Res.Rewards.Size = UDim2.fromScale(0.52, wide and 0.67 or 0.575), UDim2.fromScale(0.4, wide and 0.165 or 0.25)
	end
	if phase == "intro" or phase == "fight" then
		RewardBox.Set(nil)
	end
	if over and ui.ResAt then
		-- the celebration: rings pulse out, twinkles blink, confetti falls (all still with REDUCE MOTION)
		local still = Kit.ReduceMotion
		local age = os.clock() - ui.ResAt
		for i, rg in ipairs(ui.ResRings) do
			local k = still and (i / 4) or ((age * 0.5 + i / 4) % 1)
			local sz = 0.3 + 0.9 * k
			rg.Parent.Size = UDim2.fromScale(sz, sz)
			rg.Transparency = 0.25 + 0.75 * k
		end
		-- the numbers count up, the quote is typed out
		local up = still and 1 or math.clamp((age - 0.35) / 0.8, 0, 1)
		if up < 1 or ui.ResCounted ~= ui.ResAt then
			for slot = 1, 2 do
				local dmg = wsa("DuelDamage" .. slot, 0)
				ui.Stats[(slot + 1) * 10 + 2].Text = tostring(math.floor(wsa("DuelMaxCombo" .. slot, 0) * up + 0.5))
				ui.Stats[(slot + 1) * 10 + 3].Text = tostring(math.floor(dmg * up))
				ui.ResDmgBar[slot].Size = UDim2.fromScale(math.clamp(dmg / math.max(1, wsa("DuelDamage1", 0) + wsa("DuelDamage2", 0)), 0, 1) * up, 1)
			end
			ui.ResCounted = up >= 1 and ui.ResAt or nil
		end
		local said = ui.ResSaid or ""
		local n = still and #said or math.clamp(math.floor((age - 0.8) * 36), 0, #said)
		ui.ResQuoteBox.Visible = n > 0
		ui.ResQuote.Text = said
		ui.ResQuote.MaxVisibleGraphemes = n >= #said and -1 or n
		for i, tw in ipairs(ui.Twinkles) do
			tw.Visible = still or math.floor(age * 3 + i * 0.7) % 3 ~= 0
		end
		for _, c in ipairs(ui.Confetti) do
			c.F.Visible = not still
			if not still then
				local y = (c.Phase + age * c.Speed) % 1.1 - 0.05
				-- whole steps sideways, like an 8-bit sprite, never a smooth drift
				local x = c.X + (math.floor(age * 4 + c.Phase * 8) % 2 == 0 and c.Sway or -c.Sway)
				c.F.Position = UDim2.fromScale(x, y)
			end
		end
	end
	if over then
		-- ARCADE: the first button moves the run on
		local res = me:GetAttribute("ArcadeResult") or ""
		local busy = ui.Rematch.Label.Text == "WAITING..." or ui.Rematch.Label.Text == "GET READY..."
		ui.ArcadeLine.Visible = res ~= ""
		if res == "won" then
			ui.ArcadeLine.Text = "STAGE " .. stage .. " / " .. stages .. " CLEARED"
			if not busy then
				ui.Rematch.Label.Text = "NEXT FIGHT"
			end
		elseif res == "lost" then
			ui.ArcadeLine.Text = "STAGE " .. stage .. " / " .. stages .. ": TRY AGAIN?"
			if not busy then
				ui.Rematch.Label.Text = "CONTINUE"
			end
		elseif res == "clear" then
			ui.ArcadeLine.Text = "ARCADE CLEAR!"
			ui.Rematch.Label.Text = "ARCADE CLEAR!"
		end
	end
	if over then
		-- ONLINE: NEXT MATCH, first when there is nobody to rematch (ranked, or the opponent left)
		local online = wsa("Kind", "") == "online"
		local alone = online and wsa("NoRematch", false)
		if alone then
			ui.Rematch.Label.Text = "NEXT MATCH"
		end
		ui.ReportBtn.Visible = online and ReportScreen.Any()
		if wsa("Kind", "") == "party" then
			RewardBox.Note("PRIVATE MATCH: NO REWARDS")
		end
		ui.Second.Label.Text = online and not alone and "NEXT MATCH" or (Kit.Compact() and "FIGHTERS" or "CHANGE FIGHTER")
	end
	if over and ui.Rematch.Label.Text ~= "NEXT MATCH" then
		local me = DuelConfig.TeamOf(Players.LocalPlayer:GetAttribute("Slot") or 0)
		local other = 3 - me
		if wsa("DuelRematch" .. me, false) then
			ui.Rematch.Label.Text = wsa("DuelRematch" .. other, false) and "STARTING..." or "WAITING..."
		end
	end
end

return MatchScreens
