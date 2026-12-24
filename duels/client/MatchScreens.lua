--[[
	MATCH SCREENS  (StarterPlayerScripts.Duels.MatchScreens)   the match's cinematic moments, over the fight
	All driven by the server's match attributes (see server Match), so both players see the same beats:
	  VERSUS, ROUND n / FINAL ROUND, FIGHT!, K.O. / PERFECT / TIME / DRAW: the scenes of Scenes.lua, driven by the
	           phase and its server time, so both players see the same frame of the same scene
	           (no scene can be skipped: not by a key, not by a button, not by asking the server)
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
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local RewardBox = require(script.Parent:WaitForChild("RewardBox"))
local ReportScreen = require(script.Parent:WaitForChild("ReportScreen"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local Scenes = require(script.Parent:WaitForChild("Scenes"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local Story = require(RS.Duels:WaitForChild("Story"))

local MatchScreens = {}
local C = DuelConfig.Ui
local R = DuelConfig.Rounds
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
	Black = Color3.fromRGB(10, 11, 22),
	Night = Color3.fromRGB(14, 15, 28),
	Panel = Color3.fromRGB(20, 22, 40),
	White = Color3.fromRGB(245, 247, 255),
	Grey = Color3.fromRGB(154, 162, 194),
}

local function bigText(parent, props)
	props.Pixel = true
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
	-- STAGE CARD: the arena's name over the opening of round 1
	local card = Kit.make("Frame", { Name = "StageCard", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.42, 0.13), ZIndex = 29 }, root)
	Kit.make("Frame", { Name = "Back", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 29 }, card)
	Kit.make("Frame", { Name = "Cut", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.04), ZIndex = 30 }, card)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0.012, 1), ZIndex = 30 }, card)
	ui.StageKicker = Kit.text(card, { Name = "Kicker", Text = "STAGE", TextColor3 = C.Dim, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.5, 0.16) })
	ui.StageName = bigText(card, { Name = "MapName", Text = "", TextColor3 = C.Gold, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.9, 0.42) })
	ui.StageTag = Kit.text(card, { Name = "Tagline", Text = "", TextColor3 = C.Paper, ZIndex = 31, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.76), Size = UDim2.fromScale(0.9, 0.18) })
	ui.StageCard = card
	-- RESULTS: on the left the winner on a podium in front of a slanted sheet of their colour (petals falling), the loser
	-- small behind; on the right who won, what they say, the match in numbers (you against your rival), what it paid, and
	-- what next. Places: Desk.Specs.Results / Phone.Specs.Results. Every part sits at a higher ZIndex than the part it
	-- is in, so it draws right however the ScreenGui sorts (Global in Studio).
	local res = Kit.make("Frame", { Name = "Results", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 31 }, root)
	ui.Res = res
	-- (the sheets reach over Roblox's own bar at the top)
	local dark = Kit.make("Frame", { Name = "Dark", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, Position = UDim2.fromOffset(-120, -120), Size = UDim2.new(1, 240, 1, 240), ZIndex = 31 }, res)
	dark:SetAttribute("Raw", true)
	local wing = Kit.make("Frame", { Name = "Wing", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, -120), Size = UDim2.new(1, 0, 1, 120), ZIndex = 32 }, res)
	ui.ResWing = {}
	-- (whole pixels, so no row overlaps the next: seen through, that would be a line)
	local function rows()
		local a = wing.AbsoluteSize
		for i, r in ipairs(ui.ResWing) do
			local y0, y1 = math.floor((i - 1) * a.Y / 40 + 0.5), math.floor(i * a.Y / 40 + 0.5)
			r.Position, r.Size = UDim2.fromOffset(0, y0), UDim2.fromOffset(math.floor(a.X * (0.58 - 0.215 * i / 40) + 0.5), y1 - y0)
		end
	end
	wing:GetPropertyChangedSignal("AbsoluteSize"):Connect(rows)
	for i = 1, 40 do
		ui.ResWing[i] = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Red, BackgroundTransparency = 0.5, ZIndex = 32 }, wing)
	end
	ui.ResRows = rows
	-- petals, falling across the whole screen (moved in Step)
	ui.Confetti = {}
	local confetti = Kit.make("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 33 }, res)
	for i = 1, 24 do
		local c = Kit.make("Frame", { Name = "Bit" .. i, BackgroundColor3 = PX.White, BorderSizePixel = 0, Size = UDim2.fromOffset(i % 3 == 0 and 8 or 6, i % 3 == 0 and 8 or 6), ZIndex = 33 }, confetti)
		ui.Confetti[i] = { F = c, X = ((i * 37) % 100) / 100, Speed = 0.12 + ((i * 13) % 10) / 60, Phase = ((i * 29) % 100) / 100, Sway = ((i * 7) % 5) / 200 }
	end
	-- a stepped spotlight behind the winner
	local spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, ZIndex = 33 }, res)
	ui.ResBeam = {}
	for k = 0, 6 do
		ui.ResBeam[k + 1] = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.94 - k * 0.02, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, k / 7), Size = UDim2.fromScale(0.34 + k * 0.1, 1 / 7 + 0.002), ZIndex = 34 }, spot)
	end
	ui.ResPodium = {}
	for i = 1, 3 do
		local blk = Kit.make("Frame", { Name = "Step" .. i, BackgroundColor3 = C.Red, BorderSizePixel = 0, ZIndex = 35 + (4 - i) }, res)
		Kit.Theme.Frame(blk, { Kind = "Panel", Thin = true })
		ui.ResPodium[i] = blk
	end
	-- the winner's VICTORY ANIMATION cosmetic plays behind them
	ui.ResVictory = Kit.make("Frame", { Name = "VictoryFx", BackgroundTransparency = 1, ZIndex = 41 }, res)
	ui.ResArt = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, ZIndex = 40 }, res)
	ui.ResLoser = Kit.make("Frame", { Name = "LoserBox", BackgroundTransparency = 1, ZIndex = 35 }, res)
	-- VICTORY / DEFEAT, and the band with the winner's name and title
	ui.ResOutcome = bigText(res, { Name = "Outcome", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 45 })
	ui.ResBand, ui.ResBandS = Kit.Theme.Slant(res, { Name = "Band", Color = C.Red, ZIndex = 44 })
	ui.ResWinner = bigText(ui.ResBand, { Name = "Winner", Text = "", TextColor3 = C.Paper, ZIndex = 46 })
	ui.ResTitle = Kit.text(ui.ResBand, { Name = "WinnerTitle", Text = "", TextColor3 = C.Paper, ZIndex = 46 })
	-- what the winner has to say
	local quote = Kit.make("Frame", { Name = "Quote", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, ZIndex = 47 }, res)
	ui.ResQuote = Kit.prose(quote, { Name = "Line", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 48 })
	ui.ResQuoteBox = quote
	-- THIS MATCH: you (gold) against your rival, a line per number, each with the higher of the two lit
	local stats = Kit.panel(res, { Name = "Stats", ZIndex = 44 })
	ui.ResStats = stats
	ui.Stats = {}
	for row = 1, 5 do
		if row > 1 and row % 2 == 1 then
			Kit.make("Frame", { Name = "Row" .. row, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.5, ZIndex = 45 }, stats)
		end
		for col = 1, 3 do
			ui.Stats[row * 10 + col] = Kit.text(stats, { Name = "S" .. row .. col, Text = "", ZIndex = 48, TextColor3 = row == 1 and C.Dim or C.Paper, TextXAlignment = col == 1 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right })
		end
	end
	for row, t in ipairs({ "THIS MATCH", "MAX COMBO", "DAMAGE", "GRABS", "PERFECT BLOCKS" }) do
		ui.Stats[row * 10 + 1].Text = t
	end
	RewardBox.Build(res, function()
		return router.Data and router.Data.Prog and router.Data.Prog.Xp
	end)
	-- the buttons: one row along the bottom, each big enough for a thumb
	ui.ResButtons = {}
	local function button(label, _, fn, primary, says)
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = primary and C.Gold or C.Plum, BorderSizePixel = 0, ZIndex = 44 }, res)
		local l = Kit.text(b, { Name = "Label", Text = says or label, TextColor3 = primary and C.Ink or C.Paper, ZIndex = 46 })
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b, l)
		end)
		table.insert(ui.ResButtons, { B = b })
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
	ui.ArcadeLine = Kit.text(res, { Name = "ArcadeLine", Text = "", Visible = false, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 46, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- (over the first button, once the other player has asked for the rematch)
	ui.RivalReady = Kit.text(res, { Name = "RivalReady", Text = "RIVAL IS READY", Visible = false, TextColor3 = C.Ink, BackgroundColor3 = C.Jade, BackgroundTransparency = 0, ZIndex = 50 })
	Kit.Theme.Frame(ui.RivalReady, { Kind = "Raised", Thin = true })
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
	end, false, "FIGHTER")
	button("MAIN MENU", 3, function()
		router.ToHome()
	end, false, "HOME")
	ui.ReportBtn = button("REPORT", 4, function()
		ReportScreen.Show()
	end)
	-- the way in: a sheet of the winner's colour is pulled off to the right, slanted
	ui.ResWipe = {}
	for i = 1, 12 do
		ui.ResWipe[i] = Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = C.Red, Visible = false, Position = UDim2.fromScale(0, (i - 1) / 12), Size = UDim2.new(1, 0, 1 / 12, 1), ZIndex = 60 }, res)
	end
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
		ui.ResBandS.Set(Kit.Theme.Fill(banner and banner.Color or rr.Accent))
		for _, b in ipairs(ui.ResWing) do
			b.BackgroundColor3 = rr.Accent:Lerp(C.Ink, 0.35)
		end
		for _, b in ipairs(ui.ResBeam) do
			b.BackgroundColor3 = rr.Accent
		end
		local title = wm and DuelConfig.ShopById[wm:GetAttribute("Title") or ""]
		ui.ResTitle.Text = teams and "" or (title and title.Name or string.upper(rr.Title or ""))
		CosmeticFx.Stop(ui.VictoryFx)
		local victory = wm and DuelConfig.ShopById[wm:GetAttribute("Victory") or ""]
		ui.VictoryFx = victory and victory.Kind == "Victory" and CosmeticFx.Play(ui.ResVictory, victory, { ZIndex = 41 }) or nil
		for i, p in ipairs(ui.ResPodium) do
			p.BackgroundColor3 = rr.Accent:Lerp(C.Ink, (i - 1) * 0.3)
		end
		for i, c in ipairs(ui.Confetti) do
			c.F.BackgroundColor3 = ({ rr.Accent, Color3.fromRGB(255, 170, 200), Color3.fromRGB(255, 222, 232) })[i % 3 + 1] -- petals, and the winner's colour
		end
		ui.ResAt = os.clock()
		ui.ResRows()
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
		-- the two columns: you and your rival (or, watching, the two fighters)
		ui.ResLeft = me == 2 and 2 or 1
		for col = 2, 3 do
			local slot = col == 2 and ui.ResLeft or 3 - ui.ResLeft
			local m = bodyIn(slot)
			local nm = m and DuelConfig.Roster[m:GetAttribute("FighterId") or 1].Name or "-"
			ui.Stats[10 + col].Text = teams and (slot == 1 and "RED" or "BLUE") or (col == 2 and mine and "YOU" or nm)
			ui.Stats[10 + col].TextColor3 = col == 2 and C.Gold or C.Dim
		end
		ui.Rematch.Label.Text = "REMATCH"
		-- entrance: the sheet is pulled away, row by row
		for i, b in ipairs(ui.ResWipe) do
			b.Visible, b.BackgroundColor3 = not Kit.ReduceMotion, rr.Accent
			if b.Visible then
				Kit.anim(0.2 + i * 0.02, function(k)
					b.Position = UDim2.fromScale(k, (i - 1) / 12)
				end, function()
					b.Visible = false
				end)
			end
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
		-- petals fall (not with REDUCE MOTION)
		local still = Kit.ReduceMotion
		local age = os.clock() - ui.ResAt
		-- the numbers count up, the quote is typed out
		local up = still and 1 or math.clamp((age - 0.35) / 0.8, 0, 1)
		if up < 1 or ui.ResCounted ~= ui.ResAt then
			for col = 2, 3 do
				local slot = col == 2 and ui.ResLeft or 3 - ui.ResLeft
				local tally = CombatHud.Tally[slot]
				for row, v in ipairs({ wsa("DuelMaxCombo" .. slot, 0), wsa("DuelDamage" .. slot, 0), tally.Grabs, tally.Blocks }) do
					ui.Stats[(row + 1) * 10 + col].Text = tostring(math.floor(v * up + (row == 2 and 0 or 0.5)))
				end
			end
			ui.ResCounted = up >= 1 and ui.ResAt or nil
		end
		local said = ui.ResSaid or ""
		local n = still and #said or math.clamp(math.floor((age - 0.8) * 36), 0, #said)
		ui.ResQuoteBox.Visible = n > 0
		ui.ResQuote.Text = said
		ui.ResQuote.MaxVisibleGraphemes = n >= #said and -1 or n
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
		ui.Second.Label.Text = online and not alone and "NEXT MATCH" or "FIGHTER"
	end
	if over and ui.Rematch.Label.Text ~= "NEXT MATCH" then
		local me = DuelConfig.TeamOf(Players.LocalPlayer:GetAttribute("Slot") or 0)
		local other = 3 - me
		if wsa("DuelRematch" .. me, false) then
			ui.Rematch.Label.Text = wsa("DuelRematch" .. other, false) and "STARTING..." or "WAITING..."
		end
		ui.RivalReady.Visible = wsa("DuelRematch" .. other, false) == true and wsa("DuelRematch" .. me, false) ~= true
	else
		ui.RivalReady.Visible = false
	end
end

return MatchScreens
