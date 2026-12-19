--[[
	MATCH SCREENS  (StarterPlayerScripts.Duels.MatchScreens)   the match's cinematic moments, over the fight
	All driven by the server's match attributes (see server Match), so both players see the same beats:
	  VERSUS   before round 1 of a new match: the screen splits on a diagonal, both fighters' full showcase art
	           slides in from their sides with name and title, "VS" slams down in the middle (any key skips it)
	  STAGE    after the versus screen, the arena's name card slides in from the left (name, tagline, a red cut)
	  ROUND    "ROUND 2" / "FINAL ROUND" drops in, then "FIGHT!" flashes as control is handed over
	  ROUND END "K.O." / "PERFECT" / "TIME" / "DRAW", and who took the round
	  RESULTS  the winner's art in their victory pose, "<NAME> WINS", both players' max combo and damage,
	           and REMATCH / CHARACTERS / MAIN MENU (online, the rematch waits for both players)

	MatchScreens.Build(hud, router, net)   MatchScreens.Step(now)
	MatchScreens.Locked() -> true while the fighters may not move (intro, round end, results)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local Maps = require(RS.Duels:WaitForChild("Maps"))

local MatchScreens = {}
local C = DuelConfig.Ui
local R = DuelConfig.Rounds
local ui = {}
local router, net
local shownMatch, skipVs = -1, false

-- our match instance's attributes (DuelPhase, DuelRound, ...) and bodies
local wsa = MatchLink.Get
local bodyIn = MatchLink.Fighter

function MatchScreens.Locked()
	local p = wsa("DuelPhase", "none")
	return p == "intro" or p == "over"
end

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
		ui.VsHalf[slot] = { Half = half, Edge = edge, ArtBox = art, Name = name, Title = title }
	end
	ui.VsMark = bigText(vs, { Name = "VS", Text = "VS", TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.2, 0.2) })
	ui.VsStage = Kit.text(vs, { Name = "Stage", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.4, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.VsSkip = Kit.text(vs, { Name = "Skip", Text = "ANY KEY: SKIP", TextColor3 = C.Dim, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.2, 0.025) })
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
	ui.BannerScale = Kit.make("UIScale", { Scale = 1 }, ui.Banner)
	ui.Sub = Kit.text(root, { Name = "Sub", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.4, 0.04), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- RESULTS: who won (and whether that is you), the winner in a spotlight, the match stats, what next
	local res = Kit.make("Frame", { Name = "Results", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.18, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 31 }, root)
	ui.Res = res
	ui.ResOutcome = Kit.text(res, { Name = "Outcome", Text = "", TextColor3 = C.Gold, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.075), Size = UDim2.fromScale(0.4, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1.2, 0.16), Rotation = -4, ZIndex = 31 }, res)
	ui.ResBand = band
	ui.ResBandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), Size = UDim2.fromScale(1.2, 0.012), Rotation = -4, ZIndex = 31 }, res)
	ui.ResWinner = bigText(res, { Name = "Winner", Text = "", TextColor3 = C.Paper, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.7, 0.1), Rotation = -4 })
	-- a stepped pixel spotlight behind the winner, in their colour
	local spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.32), Size = UDim2.fromScale(0.4, 0.66), ZIndex = 31 }, res)
	ui.ResBeam = {}
	for k = 0, 6 do
		local strip = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.88 - k * 0.05, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, k / 7), Size = UDim2.fromScale(0.4 + k * 0.09, 1 / 7), ZIndex = 31 }, spot)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.15), NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 1) }) }, strip)
		ui.ResBeam[k + 1] = strip
	end
	ui.ResArt = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.27, 0.95), Size = UDim2.fromScale(0.36, 0.62), ZIndex = 32 }, res)
	-- MATCH STATS: a small table, the winner's row marked in gold
	local stats = Kit.panel(res, { Name = "Stats", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromScale(0.52, 0.35), Size = UDim2.fromScale(0.4, 0.27), ZIndex = 32 })
	ui.ResStats = stats
	ui.StatsMat = Kit.shrine(stats, 6)
	Kit.text(stats, { Name = "Head", Text = "MATCH STATS", TextColor3 = Kit.Brass, ZIndex = 33, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.07), Size = UDim2.fromScale(0.6, 0.11) })
	ui.ResRows = {}
	for row = 2, 3 do
		local band2 = Kit.make("Frame", { Name = "Row" .. row, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Position = UDim2.fromScale(0.03, 0.43 + (row - 2) * 0.27), Size = UDim2.fromScale(0.94, 0.23), ZIndex = 32 }, stats)
		ui.ResRows[row - 1] = Kit.make("Frame", { Name = "Win", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.012, 1), ZIndex = 33 }, band2)
	end
	ui.Stats = {}
	for row = 1, 3 do
		for col = 1, 3 do
			local y = row == 1 and 0.25 or (0.46 + (row - 2) * 0.27)
			local t = Kit.text(stats, { Name = "S" .. row .. col, Text = "", ZIndex = 33, TextColor3 = row == 1 and C.Dim or C.Paper, Position = UDim2.fromScale(0.06 + (col - 1) * 0.31, y), Size = UDim2.fromScale(0.28, row == 1 and 0.1 or 0.17), TextXAlignment = col == 1 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center })
			Kit.cap(t, row == 1 and 18 or 30)
			ui.Stats[row * 10 + col] = t
		end
	end
	ui.Stats[11].Text = "FIGHTER"
	ui.Stats[12].Text = "MAX COMBO"
	ui.Stats[13].Text = "DAMAGE"
	ui.ResButtons = {}
	local function button(label, y, fn, primary)
		local base = primary and C.Red or Kit.Wood
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = base, Position = UDim2.fromScale(0.52, y), Size = UDim2.fromScale(0.4, 0.07), ZIndex = 32 }, res)
		Kit.make("UIStroke", { Color = primary and C.Gold or Color3.fromRGB(120, 84, 52), Thickness = 3 }, b)
		local l = Kit.text(b, { Name = "Label", Text = label, ZIndex = 33, Position = UDim2.fromScale(0.06, 0.25), Size = UDim2.fromScale(0.88, 0.5) })
		b.MouseEnter:Connect(function()
			b.BackgroundColor3 = primary and C.Red:Lerp(C.Gold, 0.25) or Kit.LacquerDark
			UISound.Play("Hover")
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundColor3 = base
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b, l)
		end)
		table.insert(ui.ResButtons, { B = b, Y = y })
		return b
	end
	ui.Rematch = button("REMATCH", 0.68, function(_, l)
		local res = Players.LocalPlayer:GetAttribute("ArcadeResult") or ""
		if res == "won" or res == "lost" then
			net:FireServer("ArcadeNext") -- ARCADE: the next stage, or this one again
			l.Text = "GET READY..."
		elseif res ~= "clear" then
			net:FireServer("Rematch")
			l.Text = "WAITING..."
		end
	end, true)
	ui.ArcadeLine = Kit.text(res, { Name = "ArcadeLine", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.6, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	button("CHARACTERS", 0.76, function()
		net:FireServer("Leave")
		if router.InParty and router.InParty() then
			router.Go("Party") -- a party match: back to the party lobby
			return
		end
		router.Go("Select", router.LastIntent or "fight")
	end)
	button("MAIN MENU", 0.84, function()
		router.ToHome()
	end)
	return root
end

local function setArt(box, key, n, mirrored)
	if ui[key] then
		FighterArt.Set(ui[key], n)
	else
		ui[key] = FighterArt.Sprite(box, n, { Name = "Art", ZIndex = 27, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1) }, nil, mirrored)
	end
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
	if phase == "intro" and round == 1 and matchId ~= shownMatch then
		shownMatch = matchId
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
			setArt(h.ArtBox, "VsArt" .. slot, n, slot == 2)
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
		local roundStart = round == 1 and R.VersusTime or 0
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
	local into1 = t - R.VersusTime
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
		ui.ResWinner.Text = (teams and (w == 1 and "LEFT SIDE" or "RIGHT SIDE") or rr.Name) .. " WINS" .. ((me == w) and "!" or "")
		local mine = me == 1 or me == 2
		ui.ResOutcome.Text = not mine and "MATCH OVER" or (me == w and "VICTORY" or "DEFEAT")
		ui.ResOutcome.TextColor3 = not mine and C.Paper or (me == w and C.Gold or C.Red)
		local banner = wm and DuelConfig.ShopById[wm:GetAttribute("Banner") or ""]
		ui.ResBand.BackgroundColor3 = banner and banner.Color or rr.Accent
		for _, b in ipairs(ui.ResBeam) do
			b.BackgroundColor3 = rr.Accent
		end
		for i, mark in ipairs(ui.ResRows) do
			mark.Visible = i == w
		end
		setArt(ui.ResArt, "ResArtRec", n, false)
		FighterArt.Play(ui.ResArtRec, "victory")
		for slot = 1, 2 do
			local m = bodyIn(slot)
			local nm = m and DuelConfig.Roster[m:GetAttribute("FighterId") or 1].Name or "-"
			ui.Stats[(slot + 1) * 10 + 1].Text = nm
			ui.Stats[(slot + 1) * 10 + 2].Text = tostring(wsa("DuelMaxCombo" .. slot, 0))
			ui.Stats[(slot + 1) * 10 + 3].Text = tostring(math.floor(wsa("DuelDamage" .. slot, 0)))
		end
		ui.Rematch.Label.Text = "REMATCH"
		-- entrance: the band sweeps across, the outcome drops in, the stats and buttons slide in from the right
		local quick = Kit.ReduceMotion
		Kit.anim(quick and 0.01 or 0.4, function(k)
			ui.ResBand.Size = UDim2.fromScale(1.2 * k, 0.16)
			ui.ResBandEdge.Size = UDim2.fromScale(1.2 * k, 0.012)
			ui.ResOutcome.Position = UDim2.fromScale(0.5, 0.075 - 0.06 * (1 - k))
			ui.ResStats.Position = UDim2.fromScale(0.52 + 0.5 * (1 - k), 0.35)
		end)
		for i, rb in ipairs(ui.ResButtons) do
			Kit.anim(quick and 0.01 or (0.35 + i * 0.08), function(k)
				local kk = math.clamp(k * (1 + i * 0.25) - i * 0.25, 0, 1)
				rb.B.Position = UDim2.fromScale(0.52 + 0.5 * (1 - kk), rb.Y)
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
			ui.ArcadeLine.Text = "ARCADE CLEAR!  +" .. DuelConfig.Shop.Rewards.Arcade .. " COINS"
			ui.Rematch.Label.Text = "ARCADE CLEAR!"
		end
	end
	if over then
		local me = DuelConfig.TeamOf(Players.LocalPlayer:GetAttribute("Slot") or 0)
		local other = 3 - me
		if wsa("DuelRematch" .. me, false) then
			ui.Rematch.Label.Text = wsa("DuelRematch" .. other, false) and "STARTING..." or "WAITING..."
		end
	end
end

return MatchScreens
