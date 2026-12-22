--[[
	MATCH SCREENS  (StarterPlayerScripts.Duels.MatchScreens)   the match's cinematic moments, over the fight
	All driven by the server's match attributes (see server Match), so both players see the same beats:
	  VERSUS   before round 1 of a new match: the screen splits on a diagonal, both fighters' full showcase art
	           slides in from their sides with name and title, "VS" slams down in the middle (any key skips it)
	  STAGE    after the versus screen, the arena's name card slides in from the left (name, tagline, a red cut)
	  ROUND    "ROUND 2" / "FINAL ROUND" drops in, then "FIGHT!" flashes as control is handed over
	  ROUND END "K.O." / "PERFECT" / "TIME" / "DRAW", and who took the round
	  RESULTS  the winner's art in their victory pose, "<NAME> WINS", both players' max combo and damage,
	           what the match paid, line by line (RewardBox), and along the bottom REMATCH / CHARACTERS / MAIN MENU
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

local MatchScreens = {}
local C = DuelConfig.Ui
local R = DuelConfig.Rounds
local ui = {}
local router, net
local shownMatch, skipVs = "", false

-- our match instance's attributes (DuelPhase, DuelRound, ...) and bodies
local wsa = MatchLink.Get
local bodyIn = MatchLink.Fighter

function MatchScreens.Locked()
	local p = wsa("DuelPhase", "none")
	return p == "intro" or p == "over"
end

-- the 8-bit palette the results share with the fight HUD
local PX = {
	Black = Color3.fromRGB(8, 8, 14),
	Night = Color3.fromRGB(14, 12, 24),
	Panel = Color3.fromRGB(30, 26, 44),
	White = Color3.fromRGB(248, 248, 248),
	Grey = Color3.fromRGB(150, 146, 170),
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
	-- VERSUS
	local vs = Kit.make("Frame", { Name = "Versus", BackgroundColor3 = C.Ink, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 25, ClipsDescendants = true }, root)
	ui.Vs = vs
	ui.VsHalf = {}
	for slot = 1, 2 do
		local right = slot == 2
		local half = Kit.make("Frame", { Name = "Half" .. slot, BackgroundColor3 = right and C.Navy or C.Plum, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(right and 0.75 or 0.25, 0.5), Size = UDim2.fromScale(0.62, 1.6), Rotation = 12, ZIndex = 25, ClipsDescendants = true }, vs)
		Kit.make("UIGradient", { Rotation = right and 180 or 0, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 110, 140)) }, half)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = right and C.Cyan or C.Red, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 0 or 1, 0), Size = UDim2.fromScale(0.025, 1), ZIndex = 26 }, half)
		local art = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(right and 0.78 or 0.22, 0.95), Size = UDim2.fromScale(0.42, 0.85), ZIndex = 26 }, vs)
		local name = bigText(vs, { Name = "Name" .. slot, Text = "", TextColor3 = C.Paper, ZIndex = 28, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 0.96 or 0.04, 0.08), Size = UDim2.fromScale(0.4, 0.1), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left })
		local title = Kit.text(vs, { Name = "Title" .. slot, Text = "", TextColor3 = C.Gold, ZIndex = 28, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 0.96 or 0.04, 0.19), Size = UDim2.fromScale(0.36, 0.04), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		-- the PROFILE BORDER cosmetic frames the name and title
		local plate = Kit.make("Frame", { Name = "Plate" .. slot, BackgroundTransparency = 1, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 0.97 or 0.03, 0.065), Size = UDim2.fromScale(0.42, 0.175), ZIndex = 27 }, vs)
		ui.VsHalf[slot] = { Half = half, Edge = edge, ArtBox = art, Name = name, Title = title, Plate = plate }
	end
	ui.VsMark = bigText(vs, { Name = "VS", Text = "VS", TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.2, 0.2) })
	ui.VsStage = Kit.text(vs, { Name = "Stage", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.4, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.VsSkip = Kit.text(vs, { Name = "Skip", Text = "ANY KEY: SKIP", TextColor3 = C.Dim, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.975), Size = UDim2.fromScale(0.3, 0.04) })
	-- STAGE CARD: the arena's name over the opening of round 1
	local card = Kit.make("Frame", { Name = "StageCard", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.42, 0.13), ZIndex = 29 }, root)
	Kit.make("Frame", { Name = "Back", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 29 }, card)
	Kit.make("Frame", { Name = "Cut", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.04), ZIndex = 30 }, card)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0.012, 1), ZIndex = 30 }, card)
	ui.StageKicker = Kit.text(card, { Name = "Kicker", Text = "STAGE", TextColor3 = C.Dim, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.5, 0.16) })
	ui.StageName = bigText(card, { Name = "MapName", Text = "", TextColor3 = C.Gold, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.9, 0.42) })
	ui.StageTag = Kit.text(card, { Name = "Tagline", Text = "", TextColor3 = C.Paper, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.76), Size = UDim2.fromScale(0.9, 0.18) })
	ui.StageCard = card
	-- banners
	ui.Banner = bigText(root, { Name = "Banner", Text = "", Visible = false, TextColor3 = C.Paper, ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.13) })
	Kit.fixed(ui.Banner)
	ui.BannerScale = Kit.make("UIScale", { Scale = 1 }, ui.Banner)
	ui.Sub = Kit.text(root, { Name = "Sub", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.7, 0.042), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	Kit.fixed(ui.Sub)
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
	-- MATCH STATS: an 8-bit framed table, each row with the fighter's face and a bar for their share of damage
	local stats = Kit.make("Frame", { Name = "Stats", BackgroundColor3 = PX.Panel, BorderSizePixel = 0, Position = UDim2.fromScale(0.52, 0.325), Size = UDim2.fromScale(0.4, 0.23), ZIndex = 44 }, res)
	Kit.make("UIStroke", { Name = "Edge", Color = PX.Black, Thickness = 3 }, stats)
	local line = Kit.make("Frame", { Name = "Line", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 45 }, stats)
	Kit.make("UIStroke", { Color = PX.White, Thickness = 2 }, line)
	ui.ResStats = stats
	local headBar = Kit.make("Frame", { Name = "HeadBar", BackgroundColor3 = PX.Black, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.2), ZIndex = 45 }, stats)
	Kit.text(headBar, { Name = "Head", Text = "MATCH STATS", TextColor3 = C.Gold, ZIndex = 46, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.6, 0.6) })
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
	local function button(label, i, fn, primary)
		local x = 0.04 + (i - 1) * 0.232
		local base = primary and C.Red or PX.Panel
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = base, BorderSizePixel = 0, Position = UDim2.fromScale(x, 0.85), Size = UDim2.fromScale(0.222, 0.135), ZIndex = 44 }, res)
		Kit.make("UIStroke", { Name = "Edge", Color = PX.Black, Thickness = 3 }, b)
		local lineF = Kit.make("Frame", { Name = "Line", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 45 }, b)
		local ls = Kit.make("UIStroke", { Color = primary and PX.White or PX.Grey, Thickness = 2 }, lineF)
		Kit.make("Frame", { Name = "Shade", BackgroundColor3 = PX.Black, BackgroundTransparency = 0.6, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 5), ZIndex = 45 }, b)
		local l = Kit.text(b, { Name = "Label", Text = label, ZIndex = 46, Position = UDim2.fromScale(0.06, 0.3), Size = UDim2.fromScale(0.88, 0.4), TextStrokeTransparency = 0, TextStrokeColor3 = PX.Black })
		b.MouseEnter:Connect(function()
			ls.Color = C.Gold
			UISound.Play("Hover")
		end)
		b.MouseLeave:Connect(function()
			ls.Color = primary and PX.White or PX.Grey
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
	end)
	button("MAIN MENU", 3, function()
		router.ToHome()
	end)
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

function MatchScreens.Skip()
	skipVs = true
end

local lastPhase, lastAt = nil, nil
local function banner(text, color, sub)
	ui.Banner.Text = text
	ui.Banner.TextColor3 = color
	ui.Banner.Visible = true
	ui.Sub.Text = sub or ""
	ui.Sub.Visible = sub ~= nil
	Kit.anim(0.22, function(t)
		ui.BannerScale.Scale = 2.2 - 1.2 * t
		ui.Banner.TextTransparency = 1 - t
	end)
end

function MatchScreens.Step(now)
	if not ui.Root then
		return
	end
	local phase = wsa("DuelPhase", "none")
	local at = wsa("DuelPhaseAt", 0)
	local t = DuelConfig.Now() - at
	local matchId = wsa("DuelMatchId", 0)
	local active = phase == "intro" or phase == "fight" or phase == "ko" or phase == "over"
	-- VERSUS (round 1 of a new match)
	local round = wsa("DuelRound", 1)
	local showVs = active and phase == "intro" and round == 1 and t < R.VersusTime and not skipVs
	-- (a new match: its number and the moment its intro began; a match instance used again counts from 1 again)
	local vsKey = MatchLink.Id() .. ":" .. matchId .. ":" .. at
	if phase == "intro" and round == 1 and vsKey ~= shownMatch then
		shownMatch = vsKey
		skipVs = false
		showVs = t < R.VersusTime
		for slot = 1, 2 do
			local m = bodyIn(slot)
			local n = m and m:GetAttribute("FighterId") or slot
			local rr = DuelConfig.Roster[n]
			local h = ui.VsHalf[slot]
			h.Name.Text = rr.Name
			h.Name.TextColor3 = rr.Accent
			-- shop cosmetics: a BANNER colours their half, a TITLE replaces the fighter's line
			local banner = m and DuelConfig.ShopById[m:GetAttribute("Banner") or ""]
			local title = m and DuelConfig.ShopById[m:GetAttribute("Title") or ""]
			h.Half.BackgroundColor3 = banner and banner.Color or (slot == 2 and C.Navy or C.Plum)
			h.Title.Text = title and title.Name or rr.Title:upper()
			h.Edge.BackgroundColor3 = rr.Accent
			CosmeticFx.Border(h.Plate, m and DuelConfig.ShopById[m:GetAttribute("Border") or ""])
			setArt(h.ArtBox, "VsArt" .. slot, n, slot == 2, skinOf(m))
		end
		UISound.Play("Confirm")
	end
	ui.Vs.Visible = showVs
	local me = Players.LocalPlayer
	local stage, stages = me:GetAttribute("ArcadeStage") or 0, me:GetAttribute("ArcadeStages") or 0
	ui.VsStage.Visible = stage > 0
	ui.VsStage.Text = stage > 0 and (stage == stages and "ARCADE  FINAL STAGE" or ("ARCADE  STAGE " .. stage .. " / " .. stages)) or ""
	if showVs then
		local k = math.clamp(t / 0.35, 0, 1)
		local e = 1 - (1 - k) ^ 3
		for slot = 1, 2 do
			local h = ui.VsHalf[slot]
			local dir = slot == 1 and -1 or 1
			h.Half.Position = UDim2.fromScale((slot == 1 and 0.25 or 0.75) + dir * (1 - e) * 0.8, 0.5)
			h.ArtBox.Position = UDim2.fromScale((slot == 1 and 0.22 or 0.78) + dir * (1 - e) * 0.6 + dir * t * 0.01, 0.95)
		end
		local slam = math.clamp((t - 0.35) / 0.15, 0, 1)
		ui.VsMark.Visible = t > 0.35
		ui.VsMark.Size = UDim2.fromScale(0.2 * (2.5 - 1.5 * slam), 0.2 * (2.5 - 1.5 * slam))
		ui.VsMark.Rotation = math.sin(now * 30) * 3 * (1 - slam)
	end
	-- banners
	if phase ~= lastPhase or at ~= lastAt then
		lastPhase, lastAt = phase, at
		ui.Banner.Visible, ui.Sub.Visible = false, false
		if phase == "ko" then
			local res = wsa("DuelResult", "KO")
			local w = wsa("DuelRoundWinner", 0)
			local wm = w > 0 and bodyIn(w)
			local who = wm and DuelConfig.Roster[wm:GetAttribute("FighterId") or 1].Name or nil
			local label = ({ KO = "K.O.", PERFECT = "PERFECT", TIME = "TIME", DRAW = "DRAW" })[res] or res
			banner(label, res == "PERFECT" and C.Gold or C.Red, who and (who .. " TAKES THE ROUND") or "NO ONE TAKES IT")
			UISound.Play((res == "KO" or res == "PERFECT") and "Ko" or "Confirm")
		end
	end
	if phase == "intro" then
		local roundStart = round == 1 and (R.VersusTime + (R.EntranceTime or 0)) or 0 -- (after the entrances)
		local into = t - roundStart
		if into >= 0 then
			local need = wsa("DuelRoundsToWin", 2)
			local final = wsa("DuelWins1", 0) == need - 1 and wsa("DuelWins2", 0) == need - 1
			local text = final and "FINAL ROUND" or ("ROUND " .. round)
			if into < R.IntroTime - 0.5 then
				if ui.Banner.Text ~= text or not ui.Banner.Visible then
					banner(text, C.Paper)
					UISound.Play("Round")
				end
			elseif ui.Banner.Text ~= "FIGHT!" then
				banner("FIGHT!", C.Gold)
				UISound.Play("Fight")
			end
		end
	end
	-- the stage card: slides in as round 1 opens, holds, then slides back out before FIGHT!
	local into1 = t - R.VersusTime - (R.EntranceTime or 0)
	local cardOn = phase == "intro" and round == 1 and into1 >= 0 and into1 < R.IntroTime - 0.5
	ui.StageCard.Visible = cardOn
	if cardOn then
		local mapId = wsa("MapId", nil)
		local map = Maps.Get(mapId)
		ui.StageName.Text = map.Name
		ui.StageTag.Text = (map.Tagline or ""):upper()
		local inK = 1 - (1 - math.clamp(into1 / 0.3, 0, 1)) ^ 3
		local outK = math.clamp((into1 - (R.IntroTime - 0.8)) / 0.3, 0, 1)
		ui.StageCard.Position = UDim2.fromScale(0.04 - (1 - inK) * 0.5 - outK * 0.5, 0.2)
	end
	if phase == "fight" then
		if ui.Banner.Text == "FIGHT!" and t > 0.6 then
			ui.Banner.Visible = false
		end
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
			c.F.BackgroundColor3 = ({ rr.Accent, C.Gold, Color3.new(1, 1, 1) })[i % 3 + 1]
		end
		ui.ResAt = os.clock()
		for i, mark in ipairs(ui.ResRows) do
			mark.Visible = i == w
		end
		setArt(ui.ResArt, "ResArtRec", n, false, skinOf(wm))
		-- the winning pose, held on its last drawing (no drop back into the idle, which steps like a walk)
		ui.ResArtRec.NoSettle = true
		FighterArt.PlayHold(ui.ResArtRec, "victory", math.huge)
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
		ui.Second.Label.Text = online and not alone and "NEXT MATCH" or "CHARACTERS"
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
