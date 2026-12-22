--[[
	MAIN MENU  (StarterPlayerScripts.Duels.MainMenu)   - MainMenuController + MainMenuAnimations
	Drawn over the live Moonlit Shrine arena (Maps.Default) (sky, shrine and platform layers at different depths; the menu
	pans the camera slowly so they slide past each other in real parallax, with the clouds, fog, embers and
	lantern flicker already animating), plus petals and twinkling stars of its own.
	  left edge    a soft dark fade from the real screen edge (not the 16:9 stage's edge) so the type reads
	  upper left   the PIXEL CLASH logo (Logo.lua), big: it slams in with a small screen shake and a burst of
	               sparks; a gold shine sweeps across every 5 s; the gold tagline under it
	  left         PLAY as a big slanted red banner with gold type and a pulsing glow; CHARACTERS, TRAINING and
	               SHOP mid-sized; TUTORIAL, PROGRESS, PROFILE, SETTINGS and CREDITS small. The pointed-at
	               option slides 12 px right, a wipe in your fighter's colour fills it, its icon bounces, a
	               blip plays. On load the options slide in 40 ms apart.
	  right        a live exhibition bout (MenuFight): two random fighters, no health bars. Under it a slanted
	               NEWS / DAILY MISSIONS banner slides in with the next line every 8 s.
	  right edge   TODAY (the daily missions with bars) and, while a season runs, your tier in it
	  top right    the profile card (with your rank's emblem): portrait, name, your main, level badge with XP bar, coins and wins
	  bottom       key hints as pixel keycaps
	MENU MOTION STILL (Kit.StillMenus) draws all of it settled, with nothing moving.
	TRAINING: pick a fighter, then spar with a CPU partner in the arena.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local Phone = require(script.Parent:WaitForChild("Phone"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local Logo = require(script.Parent:WaitForChild("Logo"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local Progression = require(RS.Duels:WaitForChild("Progression"))

local MainMenu = {}
local C = Kit.C
local Theme = Kit.Theme

-- Size: 1 = the big PLAY banner, 2 = mid, 3 = small. Keys W / S go down the list in this order.
MainMenu.Options = {
	{ Id = "Play", Label = "PLAY", Icon = "Fight", Size = 1 },
	{ Id = "Select", Tint = Color3.fromRGB(92, 232, 246), Label = "CHARACTERS", Icon = "Select", Size = 2 },
	{ Id = "Train", Tint = Color3.fromRGB(111, 203, 92), Label = "TRAINING", Icon = "Train", Size = 2 },
	{ Id = "Shop", Tint = Color3.fromRGB(246, 196, 72), Label = "SHOP", Icon = "Shop", Size = 2 },
	{ Id = "Tutorial", Tint = Color3.fromRGB(255, 168, 62), Label = "TUTORIAL", Icon = "Tutorial", Size = 3 },
	{ Id = "Progress", Tint = Color3.fromRGB(232, 90, 82), Label = "PROGRESS", Icon = "Medal", Size = 3 },
	{ Id = "Profile", Tint = Color3.fromRGB(176, 140, 240), Label = "PROFILE", Icon = "Profile", Size = 3 },
	{ Id = "Settings", Tint = Color3.fromRGB(205, 180, 138), Label = "SETTINGS", Icon = "Gear", Size = 3 },
	{ Id = "Credits", Tint = Color3.fromRGB(240, 132, 172), Label = "CREDITS", Icon = "Credits", Size = 3 },
}
MainMenu.NewsEvery = 8 -- seconds each news / mission line stays before the next slides in
MainMenu.HoverShift = 12 -- pixels the pointed-at option slides right

local ROW_H = { 0.19, 0.115, 0.075 } -- row height by size (share of the nav's height)
local GAP = 0.035 -- space between the groups

local function layoutRows()
	local ys, y, last = {}, 0, nil
	for i, o in ipairs(MainMenu.Options) do
		if last and o.Size ~= last then
			y += GAP
		end
		ys[i] = y
		y += ROW_H[o.Size]
		last = o.Size
	end
	return ys
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function moving()
	return not Kit.StillMenus
end

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {}, Enter = true }
	local ys = layoutRows()
	-- WIDE PHONES: the menu reaches both edges. The stage (logo, menu, hints) is pinned to the left edge and a
	-- twin 16:9 frame on the right edge carries the card, the bout and the news. On a 16:9 screen the two frames
	-- are the same rectangle; wider, they slide apart instead of leaving empty bands at the sides.
	local root = stage.Parent
	stage.AnchorPoint = Vector2.new(0, 0.5)
	stage.Position = UDim2.fromScale(0, 0.5)
	local right = root and Kit.make("Frame", { Name = "StageRight", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromScale(1, 1) }, root) or stage
	if right ~= stage then
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, right)
	end
	self.Right = right

	-- BACKDROP: a soft dark fade from the real left edge of the screen (it reaches past the 16:9 stage on a wide
	-- window, so there is no hard edge), the top and bottom edges faded
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(-1.5, 0), Size = UDim2.fromScale(2.1, 1) }, stage)
	-- (stage x 0 is at 1.5 / 2.1 = 0.714 of the frame; the fade runs from there to stage x 0.6)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.714, 0.12), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(0.9, 0.8), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	for _, edge in ipairs({ { "TopFade", 0, 90 }, { "BottomFade", 0.86, -90 } }) do
		local f = Kit.make("Frame", { Name = edge[1], BackgroundColor3 = C.Ink, Position = UDim2.fromScale(-1.5, edge[2]), Size = UDim2.fromScale(4, 0.14) }, stage)
		Kit.make("UIGradient", { Rotation = edge[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, f)
	end
	-- twinkling stars in the sky and drifting petals (square pixels, moving in pixel steps)
	local sky = Kit.make("Frame", { Name = "Stars", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, right)
	self.Stars = {}
	local rng = Random.new(5)
	for i = 1, 26 do
		local s = Kit.make("Frame", { Name = "Star" .. i, BackgroundColor3 = i % 4 == 0 and C.Cyan or Color3.fromRGB(255, 250, 230), BorderSizePixel = 0, Position = UDim2.fromScale(rng:NextNumber(0.3, 0.98), rng:NextNumber(0.02, 0.34)), Size = UDim2.fromOffset(2, 2) }, sky)
		table.insert(self.Stars, { F = s, Ph = rng:NextNumber(0, 10), Sp = rng:NextNumber(0.6, 1.6) })
	end
	local petals = Kit.make("Frame", { Name = "Petals", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, root or stage)
	self.Petals = {}
	for i = 1, 22 do
		local pf = Kit.make("Frame", { Name = "Petal" .. i, BackgroundColor3 = i % 3 == 0 and Color3.fromRGB(255, 214, 226) or Color3.fromRGB(240, 132, 172), BackgroundTransparency = 0.2, BorderSizePixel = 0, Size = UDim2.fromOffset(4, 2) }, petals)
		table.insert(self.Petals, { F = pf, X = rng:NextNumber(0, 1), Sp = rng:NextNumber(0.035, 0.08), Ph = rng:NextNumber(0, 1), Sw = rng:NextNumber(0, 6) })
	end
	-- embers drifting up behind the menu
	local embers = Kit.make("Frame", { Name = "Embers", BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.42, 0.85) }, stage)
	self.Embers = Kit.aura(embers, C.Gold, 22)
	self.Embers:SetPixel(3) -- motes a few pixels across, not blocks

	-- THE BOUT, on the right: two random fighters really fighting (MenuFight), no health bars. A new random
	-- pair every bout.
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.53, 0.82), Size = UDim2.fromScale(0.38, 0.36) }, right)
	self.Bout = MenuFight.new(show, { Plain = true })

	-- NEWS / DAILY MISSIONS: a slanted banner under the fighter; the next line slides in every 8 s
	local news = Kit.make("Frame", { Name = "News", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.49, 0.885), Size = UDim2.fromScale(0.485, 0.06) }, right)
	local newsPlate = Kit.slant(news, { Name = "Plate", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.1, Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.94, 0.84) }, 0.35, 4)
	local tag = Kit.slant(newsPlate, { Name = "Tag", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.24, 1) }, 0.35, 4)
	self.NewsTag = Kit.text(tag, { Name = "Kind", Text = "NEWS", TextColor3 = C.Gold, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	self.NewsText = Kit.text(newsPlate, { Name = "Line", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.28, 0.24), Size = UDim2.fromScale(0.7, 0.52) })
	self.News, self.NewsPlate, self.NewsTagPlate = news, newsPlate, tag
	self.NewsI = 0

	-- LOGO (Logo.lua: the pixel image once uploaded, else the same design in type), 1.3x the old size
	local LOGO_POS, LOGO_SIZE = UDim2.fromScale(0.045, 0.04), UDim2.fromScale(0.44, 0.26)
	local logo = Logo.Build(stage, { Position = LOGO_POS, Size = LOGO_SIZE })
	self.Shine = logo:FindFirstChild("Title") and logo.Title:FindFirstChild("Shine")
	self.Logo = logo
	self.Tag = Kit.text(stage, { Name = "Tagline", Text = "ANIME PIXEL FIGHTING", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.052, 0.296), Size = UDim2.fromScale(0.3, 0.034) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, self.Tag)
	-- the sparks of the slam
	local sparkBox = Kit.make("Frame", { Name = "LogoSparks", BackgroundTransparency = 1, Position = LOGO_POS, Size = LOGO_SIZE }, stage)
	self.LogoSparks = {}
	for i = 1, 18 do
		local a = (i - 1) / 18 * math.pi * 2
		local sp = Kit.make("Frame", { Name = "Px" .. i, BackgroundColor3 = i % 3 == 0 and C.Paper or C.Gold, BorderSizePixel = 0, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6) }, sparkBox)
		table.insert(self.LogoSparks, { F = sp, A = a, R = 0.3 + (i % 4) * 0.08 })
	end

	-- NAVIGATION: PLAY big, three mid options, five small ones; thin rules between the groups
	local nav = Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, Position = UDim2.fromScale(0.045, 0.35), Size = UDim2.fromScale(0.32, 0.55) }, stage)
	self.Nav = nav
	local sep = 0
	for i = 2, #MainMenu.Options do
		if MainMenu.Options[i].Size ~= MainMenu.Options[i - 1].Size then
			sep += 1
			Kit.make("Frame", { Name = "Sep" .. sep, BackgroundColor3 = C.Dim, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0.05, ys[i] - GAP / 2 - 0.002), Size = UDim2.fromScale(0.55, 0.004) }, nav)
		end
	end
	for i, o in ipairs(MainMenu.Options) do
		local h = ROW_H[o.Size]
		local big = o.Size == 1
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0, ys[i]), Size = UDim2.fromScale(big and 0.86 or 0.9, h * 0.9) }, nav)
		local glow, banner
		if big then
			-- PLAY: a slanted red banner with a pulsing glow behind it
			glow = Kit.slant(row, { Name = "Glow", BackgroundColor3 = C.Red, BackgroundTransparency = 0.6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 12, 1, 12) }, 0.35, 4)
			banner = Kit.slant(row, { Name = "Banner", BackgroundColor3 = C.Red, Size = UDim2.fromScale(1, 1) }, 0.35, 4)
			Kit.make("Frame", { Name = "Lip", BackgroundColor3 = Color3.fromRGB(255, 120, 110), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3) }, banner)
			Kit.make("Frame", { Name = "Under", BackgroundColor3 = Color3.fromRGB(120, 20, 40), BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 4) }, banner)
		end
		-- every other option: a lacquered slab with a seal in its own colour behind the icon
		local slab, chip
		if not big then
			slab = Theme.Slab(row, { Name = "Plate", Color = C.Navy, Lip = Theme.Tone.GoldDark, Lean = 0.3, Size = UDim2.fromScale(o.Size == 2 and 0.92 or 0.7, 1) })
			chip = Theme.Slab(row, { Name = "Chip", Color = o.Tint, Lean = 0.3, Edge = 0, Size = UDim2.fromScale(o.Size == 2 and 0.2 or 0.155, 1) })
		end
		-- the wipe in your fighter's colour that fills the pointed-at option, left to right
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Cyan, BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Position = UDim2.fromScale(big and 0 or 0.035, 0), Size = UDim2.fromScale(0, 1) }, row)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, big and 0.6 or 0.35), NumberSequenceKeypoint.new(0.75, big and 0.8 or 0.7), NumberSequenceKeypoint.new(1, 1) }) }, bar)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.014, 1) }, row)
		local sweep = Kit.make("Frame", { Name = "Sweep", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, Position = UDim2.fromScale(-0.2, 0), Size = UDim2.fromScale(0.05, 1) }, bar)
		local arrow = Kit.icon(row, "Arrow", C.Gold, { Name = "Arrow", Position = UDim2.fromScale(0.025, 0.25), Size = UDim2.fromScale(0.05, 0.5), Visible = false })
		local body = Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0), Size = UDim2.fromScale(0.92, 1) }, row)
		local col = big and C.Gold or C.Paper
		local icon = Kit.icon(body, o.Icon, big and C.Gold or C.Ink, { Position = UDim2.fromScale(0, big and 0.2 or 0.2), Size = UDim2.fromScale(big and 0.11 or 0.075, 0.6) })
		local label = Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(big and 0.15 or 0.16, big and 0.16 or 0.25), Size = UDim2.fromScale(0.78, big and 0.68 or 0.5) })
		if big then
			Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, label)
		end
		local item = { Row = row, Bar = bar, Edge = edge, Sweep = sweep, Arrow = arrow, Body = body, Icon = icon, Label = label, Opt = o, Y = ys[i], Glow = glow, Banner = banner, Slab = slab, Chip = chip, IconY = 0.2 }
		self.Items[i] = item
		row.MouseEnter:Connect(function()
			if router.Current == "Main" then
				self:SetCursor(i)
			end
		end)
		row.Activated:Connect(function()
			if router.Current == "Main" then
				self:SetCursor(i, true)
				self:Activate()
			end
		end)
	end

	-- THE PROFILE CARD, top right: portrait, name, your main, level badge with XP bar, coins and wins
	local card = Kit.make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.12, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.975, 0.03), Size = UDim2.fromScale(0.27, 0.14) }, right)
	Kit.make("UIStroke", { Name = "Ring", Color = C.Ink, Thickness = 3 }, card)
	self.CardEdge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Cyan, Size = UDim2.fromScale(0.018, 1) }, card)
	local faceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.04, 0.08), Size = UDim2.fromScale(0.245, 0.84) }, card)
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 2 }, faceBox)
	self.Face = FighterArt.Sprite(faceBox, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
	self.Face.Fill = true
	self.Face.Still = true
	local lp = game:GetService("Players").LocalPlayer
	self.CardName = Kit.text(card, { Name = "Player", Text = string.upper(lp and lp.DisplayName or "PLAYER"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.32, 0.08), Size = UDim2.fromScale(0.62, 0.22) })
	self.CardMain = Kit.text(card, { Name = "Main", Text = "", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.32, 0.34), Size = UDim2.fromScale(0.62, 0.15) })
	-- level badge and the XP bar to the next level
	local lvl = Kit.slant(card, { Name = "LevelBadge", BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.33, 0.57), Size = UDim2.fromScale(0.16, 0.17) }, 0.3, 3)
	self.CardLevel = Kit.text(lvl, { Name = "Level", Text = "LV 1", TextColor3 = C.Ink, Position = UDim2.fromScale(0.06, 0.14), Size = UDim2.fromScale(0.88, 0.72) })
	local xpTrack = Kit.make("Frame", { Name = "XpBar", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.52, 0.61), Size = UDim2.fromScale(0.43, 0.09) }, card)
	self.CardXp = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, xpTrack)
	-- coins and wins (there is no ranked ladder yet: the trophy counts your wins)
	Kit.icon(card, "Coin", C.Gold, { Name = "CoinIcon", Position = UDim2.fromScale(0.33, 0.78), Size = UDim2.fromScale(0.06, 0.15) })
	self.CardCoins = Kit.text(card, { Name = "Coins", Text = "...", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.4, 0.79), Size = UDim2.fromScale(0.24, 0.13) })
	Kit.icon(card, "Trophy", C.Cyan, { Name = "RankIcon", Position = UDim2.fromScale(0.66, 0.78), Size = UDim2.fromScale(0.06, 0.15) })
	self.CardWins = Kit.text(card, { Name = "Wins", Text = "...", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.73, 0.79), Size = UDim2.fromScale(0.24, 0.13) })
	self.CardRank = RankView.Emblem(card, 0, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.03), Size = UDim2.fromScale(0.2, 0.52) })
	-- THE PARTY PANEL, under the card: who is with you and what for, or the way to bring a friend
	local party = Kit.make("TextButton", { Name = "Btn_PARTY", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.12, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.975, 0.185), Size = UDim2.fromScale(0.27, 0.085) }, right)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, party)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0.018, 1) }, party)
	Kit.icon(party, "Select", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.045, 0.2), Size = UDim2.fromScale(0.13, 0.6) })
	self.PartyHead = Kit.text(party, { Name = "Head", Text = "PLAY WITH FRIENDS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.21, 0.14), Size = UDim2.fromScale(0.75, 0.34) })
	self.PartyLine = Kit.text(party, { Name = "Line", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.21, 0.56), Size = UDim2.fromScale(0.75, 0.28) })
	self.PartyBox = party
	party.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Party")
		end
	end)
	-- snap: the party as the server sent it (PartyScreen.Apply), or nil
	function self:ShowParty(snap)
		if not snap then
			self.PartyHead.Text, self.PartyLine.Text = "PLAY WITH FRIENDS", "MAKE A PARTY"
			return
		end
		local names = {}
		for _, m in ipairs(snap.Members) do
			table.insert(names, string.upper(tostring(m.Name)))
		end
		self.PartyHead.Text = "PARTY " .. #snap.Members .. "/" .. (snap.Plan == "Private" and DuelConfig.Party.Max or 2) .. ": " .. (DuelConfig.Party.Plans[snap.Plan] or "")
		self.PartyLine.Text = #names > 1 and table.concat(names, ", ") or "INVITE A FRIEND"
	end
	self:ShowParty(nil)

	-- TODAY: the three daily missions with their bars; and, while a season runs, how far you are in it
	local function board(name, title, y, h, go)
		local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.06, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.975, y), Size = UDim2.fromScale(0.27, h) }, right)
		b:SetAttribute("NoSkin", true)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		Theme.Board(b)
		local px = 0.03 / h
		local tab = Theme.Slab(b, { Name = "Tab", Color = C.Red, Lean = 0.3, Position = UDim2.fromScale(0.06, -px * 0.45), Size = UDim2.fromScale(math.min(0.8, 0.12 + #title * 0.045), px) })
		local t = Kit.text(tab, { Name = "T", Text = title, ZIndex = 2, Position = UDim2.fromScale(0.08, 0.25), Size = UDim2.fromScale(0.84, 0.5) })
		b.Activated:Connect(function()
			if router.Current == "Main" then
				UISound.Play("Select")
				router.Go(go)
			end
		end)
		return b, t
	end
	local function meter(parent, x, y, w, h)
		local back = Kit.make("Frame", { Name = "Meter", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) }, parent)
		return Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, back)
	end
	self.Day = board("Today", "TODAY", 0.305, 0.3, "Progress")
	self.DayRows = {}
	for i = 1, 3 do
		local f = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.05, 0.12 + (i - 1) * 0.285), Size = UDim2.fromScale(0.9, 0.255) }, self.Day)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = Theme.Tone.GoldDark, Size = UDim2.fromScale(0.015, 1) }, f)
		local what = Kit.text(f, { Name = "What", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.2), Size = UDim2.fromScale(0.74, 0.3) })
		local pay = Kit.text(f, { Name = "Pay", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.8, 0.2), Size = UDim2.fromScale(0.17, 0.3) })
		local n = Kit.text(f, { Name = "Count", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.7, 0.6), Size = UDim2.fromScale(0.27, 0.26) })
		self.DayRows[i] = { F = f, Edge = edge, What = what, Pay = pay, Count = n, Fill = meter(f, 0.05, 0.66, 0.6, 0.16) }
	end
	self.SeasonBox, self.SeasonTitle = board("SeasonBox", "SEASON", 0.655, 0.16, "Season")
	self.SeasonTier = Kit.text(self.SeasonBox, { Name = "Tier", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.27), Size = UDim2.fromScale(0.5, 0.17) })
	self.SeasonLeft = Kit.text(self.SeasonBox, { Name = "Left", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.62, 0.29), Size = UDim2.fromScale(0.32, 0.13) })
	self.SeasonFill = meter(self.SeasonBox, 0.06, 0.56, 0.88, 0.12)
	self.SeasonLine = Kit.text(self.SeasonBox, { Name = "Line", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.76), Size = UDim2.fromScale(0.88, 0.13) })
	function self:ShowDay(prog)
		local compact = Kit.Compact()
		local daily = prog and prog.Daily or {}
		self.Day.Visible = #daily > 0 and not compact
		for i, row in ipairs(self.DayRows) do
			local e = daily[i]
			local m = e and Progression.Mission(e.Id)
			row.F.Visible = m ~= nil
			if m then
				local done = e.N >= m.Goal
				row.What.Text, row.Pay.Text = m.Text, "+" .. m.Coins
				row.Count.Text = done and "DONE" or e.N .. " / " .. m.Goal
				row.Fill.Size = UDim2.fromScale(math.clamp(e.N / m.Goal, 0, 1), 1)
				local c = done and Color3.fromRGB(111, 203, 92) or C.Gold
				row.Fill.BackgroundColor3, row.Edge.BackgroundColor3 = c, done and c or Theme.Tone.GoldDark
				row.Count.TextColor3 = done and c or C.Dim
			end
		end
		local SeasonScreen = require(script.Parent:WaitForChild("SeasonScreen"))
		local s = SeasonScreen.Available() and SeasonScreen.Progress and SeasonScreen.Progress()
		self.SeasonBox.Visible = s ~= nil and s ~= false and not compact
		if s and not compact then
			self.SeasonTitle.Text = s.Name
			self.SeasonTier.Text = "TIER " .. s.Tier .. " / " .. s.Tiers
			self.SeasonLeft.Text = s.Left
			self.SeasonFill.Size = UDim2.fromScale(math.clamp(s.Into / math.max(s.Need, 1), 0, 1), 1)
			self.SeasonLine.Text = s.Claim > 0 and s.Claim .. " TO CLAIM" or s.Into .. " / " .. s.Need .. " XP"
			self.SeasonLine.TextColor3 = s.Claim > 0 and C.Gold or C.Dim
		end
	end

	card.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Profile")
		end
	end)
	self.Card = card

	-- FOOTER: key hints as pixel keycaps, bigger and brighter
	local hint = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.045, 0.918), Size = UDim2.fromScale(0.4, 0.048) }, stage)
	local x = 0
	for _, pair in ipairs({ { "W S", "CHOOSE" }, { "ENTER", "OK" } }) do
		local w = 0.05 + #pair[1] * 0.028
		local chip = Kit.make("Frame", { Name = "Key_" .. pair[1]:gsub("%W", ""), BackgroundColor3 = C.Coal, Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(w, 0.92) }, hint)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, chip)
		Kit.make("Frame", { Name = "Lip", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.2) }, chip)
		Kit.text(chip, { Name = "Label", Text = pair[1], TextColor3 = C.Paper, Position = UDim2.fromScale(0.1, 0.14), Size = UDim2.fromScale(0.8, 0.6) })
		Kit.text(hint, { Name = "Do_" .. pair[2], Text = pair[2], TextColor3 = Color3.fromRGB(235, 220, 186), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + w + 0.02, 0.18), Size = UDim2.fromScale(0.22, 0.6) })
		x += w + 0.27
	end
	self.Hint = hint

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	function self:SetFighter(n)
		self.Shown = n -- (the bout stays random)
		local f = DuelConfig.Roster[n or 1]
		if not f then
			return
		end
		local accent = f.Accent or C.Cyan
		FighterArt.Set(self.Face, n)
		self.CardMain.Text = "MAIN  " .. f.Name
		self.CardMain.TextColor3 = accent
		self.CardEdge.BackgroundColor3 = accent
		self.Accent = accent
		for _, it in ipairs(self.Items) do
			it.Bar.BackgroundColor3 = it.Opt.Size == 1 and C.Gold or accent
		end
	end

	-- the profile card's numbers, from the saved profile once it arrives
	function self:RefreshCard()
		local prof = require(script.Parent:WaitForChild("ShopScreen")).Data
		local prog = require(script.Parent:WaitForChild("ProgressScreen")).Data
		local xp = prog and prog.Xp or 0
		local level, into, need = Progression.LevelOf(xp)
		self.CardLevel.Text = "LV " .. level
		self.CardXp.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
		self.CardCoins.Text = prof and prof.Coins and tostring(prof.Coins) or "..."
		local r = prof and prof.Rank
		local best = math.max(r and r.One and r.One.Tier or 0, r and r.Two and r.Two.Tier or 0)
		RankView.Set(self.CardRank, best)
		self.CardRank.Visible = best > 0 and not Kit.Compact()
		self:ShowDay(prog)
		self.CardWins.Text = prof and prof.Wins and (tostring(prof.Wins) .. " W") or "..."
	end

	-- the lines the news banner rotates through: today's daily missions, then the news
	function self:NewsLines()
		local out = {}
		local prog = require(script.Parent:WaitForChild("ProgressScreen")).Data
		for _, e in ipairs(prog and prog.Daily or {}) do
			local m = Progression.Mission(e.Id)
			if m and e.N < m.Goal then
				table.insert(out, { "DAILY", m.Text .. "  " .. e.N .. "/" .. m.Goal .. "  +" .. m.Coins })
			end
		end
		for _, line in ipairs(DuelConfig.News or {}) do
			table.insert(out, { "NEWS", line })
		end
		return out
	end

	function self:NextNews()
		local lines = self:NewsLines()
		if #lines == 0 then
			self.News.Visible = false
			return
		end
		self.News.Visible = true
		self.NewsI = self.NewsI % #lines + 1
		local l = lines[self.NewsI]
		self.NewsTag.Text = l[1]
		Kit.slantColor(self.NewsTagPlate, l[1] == "DAILY" and C.Blue or C.Red)
		self.NewsText.Text = Kit.Compact() and l[2]:gsub("%s%s+", " ") or l[2]
	end

	function self:SetCursor(i, silent)
		i = (i - 1) % #self.Items + 1
		if i == self.Cursor and self.Init then
			return
		end
		self.Init = true
		self.Cursor = i
		for k, it in ipairs(self.Items) do
			local on = k == i
			local big = it.Opt.Size == 1
			it.Label.TextColor3 = on and (big and Color3.fromRGB(255, 236, 150) or C.Gold) or (big and C.Gold or C.Paper)
			Kit.tint(it.Icon, big and (on and C.Paper or C.Gold) or C.Ink)
			if it.Slab then
				Theme.Paint(it.Slab, on and Theme.Tone.WoodDark or C.Navy, 0, on and Theme.Tone.Fire or C.Ink)
			end
			it.Arrow.Visible = on and not big
			it.Edge.Visible = on
			it.Sweep.Visible = false -- the glint only crosses the lit row (Step shows it there)
			if on then
				it.SweepT = nil
				local function set(t, bounce)
					it.Body.Position = UDim2.new(0.08, math.floor(MainMenu.HoverShift * t + 0.5), 0, 0)
					it.Arrow.Position = UDim2.fromScale(0.0 + 0.025 * t, 0.25)
					it.Icon.Position = UDim2.fromScale(0, it.IconY - (bounce and 0.16 * math.abs(math.sin(t * math.pi * 1.5)) * (1 - t * 0.6) or 0))
					it.Bar.BackgroundTransparency = 1 - t
					it.Bar.Size = UDim2.fromScale(t, 1)
					it.Edge.Size = UDim2.fromScale(0.014, t)
					it.Edge.Position = UDim2.fromScale(0, 0.5 - 0.5 * t)
				end
				if moving() then
					Kit.anim(0.18, function(t)
						set(t, true)
					end)
				else
					set(1, false)
				end
			else
				it.Body.Position = UDim2.fromScale(0.08, 0)
				it.Icon.Position = UDim2.fromScale(0, it.IconY)
				it.Bar.BackgroundTransparency = 1
				it.Bar.Size = UDim2.fromScale(0, 1)
			end
		end
		if not silent then
			UISound.Play("Hover")
		end
	end

	function self:Activate()
		local o = MainMenu.Options[self.Cursor]
		if o.Locked then
			UISound.Play("Locked")
			router.Toast(o.Label .. ": " .. o.Locked)
			return
		end
		UISound.Play("Select")
		if o.Id == "Play" then
			router.Go("Play")
		elseif o.Id == "Tutorial" then
			router.StartTutorial()
		elseif o.Id == "Select" then
			router.Go("Select", "choose")
		elseif o.Id == "Train" then
			router.Go("Select", "train")
		else
			router.Go(o.Id)
		end
	end

	function self:OnShow()
		self:SetFighter(router.Chosen)
		self:SetCursor(self.Cursor, true)
		self:RefreshCard()
		self.Enter = true -- the entrance plays from the next frame
	end

	function self:OnKey(k)
		local K = Enum.KeyCode
		if k == K.W or k == K.Up or k == K.DPadUp then
			self:SetCursor(self.Cursor - 1)
		elseif k == K.S or k == K.Down or k == K.DPadDown then
			self:SetCursor(self.Cursor + 1)
		elseif k == K.Return or k == K.Z or k == K.ButtonA or k == K.KeypadEnter then
			self:Activate()
		end
	end

	-- ENTRANCE: the logo slams in (a small screen shake and a spark burst), the options slide in 40 ms apart,
	-- your fighter rises onto the platform, the card drops in, the news slides in.
	-- AMBIENT: the logo shine every 5 s, the PLAY glow pulses, stars twinkle, petals and embers drift.
	function self:Step(now)
		self:Layout()
		local move = moving()
		if self.Enter then
			self.Enter = false
			self.T0 = (Kit.ReduceMotion or not move) and now - 10 or now
			self.NewsAt = nil
		end
		local e = now - (self.T0 or now - 10)
		local L = self.LayoutNow
		-- the logo slam: big, then down to size about its centre (its real size changes, so the text stays sharp)
		local lt = math.clamp(e / 0.24, 0, 1)
		local sc = lt < 1 and (1.9 - 0.9 * lt * lt) or 1
		self.LogoNow = sc
		local ls = L.LogoSize
		self.Logo.Size = UDim2.fromScale(ls.X.Scale * sc, ls.Y.Scale * sc)
		local base = L.LogoPos - UDim2.fromScale(ls.X.Scale * (sc - 1) / 2, ls.Y.Scale * (sc - 1) / 2)
		self.Logo.Visible = e >= 0
		self.Logo.Position = base
		-- the slam's screen shake (the arena camera and the logo) and its sparks
		local sk = e - 0.24
		if move and sk >= 0 and sk < 0.3 then
			local a = (1 - sk / 0.3) * 0.35
			Kit.MenuShake = Vector3.new(math.sin(now * 90) * a, math.cos(now * 77) * a, 0)
			local px = math.floor(math.sin(now * 90) * 4 * (1 - sk / 0.3) + 0.5)
			self.Logo.Position = base + UDim2.fromOffset(px, -px)
		else
			Kit.MenuShake = nil
		end
		for _, s in ipairs(self.LogoSparks) do
			local k = (sk / 0.45)
			s.F.Visible = move and k >= 0 and k < 1
			if s.F.Visible then
				local d = ease(k)
				s.F.Position = UDim2.fromScale(math.floor((0.5 + math.cos(s.A) * s.R * 1.2 * d) * 120) / 120, math.floor((0.55 + math.sin(s.A) * s.R * 1.6 * d) * 120) / 120)
				s.F.BackgroundTransparency = math.floor(d * 3) / 4
			end
		end
		self.Tag.TextTransparency = 1 - ease((e - 0.3) / 0.3)
		-- options slide in 40 ms apart
		for i, it in ipairs(self.Items) do
			local rt = ease((e - 0.3 - (i - 1) * 0.04) / 0.28)
			it.Row.Position = UDim2.fromScale((it.X or 0) - 0.4 * (1 - rt), it.Y)
		end
		-- the card drops in
		local ct = ease((e - 0.55) / 0.35)
		self.Card.Position = UDim2.fromScale(self.CardAt[1], self.CardAt[2] - 0.25 * (1 - ct))
		-- the news banner: in at 1 s, then the next line every 8 s (it slides out and the next slides in)
		if e >= 1 and not self.NewsAt then
			self.NewsAt = now
			self:NextNews()
		end
		if self.NewsAt then
			local nt = now - self.NewsAt
			if move and nt >= MainMenu.NewsEvery then
				self.NewsAt = now
				self:NextNews()
				nt = 0
			end
			local inT = move and ease(nt / 0.3) or 1
			local outT = move and ease((nt - (MainMenu.NewsEvery - 0.25)) / 0.25) or 0
			self.NewsPlate.Position = UDim2.fromScale(0.03 - 1.1 * (1 - inT) + 1.1 * outT, 0.08)
		else
			self.NewsPlate.Position = UDim2.fromScale(-1.1, 0.08)
		end
		self.CardTick = (self.CardTick or 0) + 1
		if self.CardTick % 30 == 1 then
			self:RefreshCard()
		end
		self.Bout:Step(now)
		if not move then
			Kit.MenuShake = nil
			return
		end
		Logo.Step(self.Logo, now) -- the gold shine sweeps every 5 s
		self.Embers:Step(now)
		-- PLAY's glow pulses (in steps)
		local play = self.Items[1]
		if play and play.Glow then
			Kit.slantColor(play.Glow, C.Red, 0.45 + (math.floor(now * 3) % 3) * 0.15)
		end
		local it = self.Items[self.Cursor]
		if it then
			it.SweepT = it.SweepT or now
			local p = ((now - it.SweepT) % 2.2) / 0.7 -- a glint every couple of seconds
			it.Sweep.Position = UDim2.fromScale(-0.1 + 1.2 * math.min(p, 1), 0)
			it.Sweep.Visible = p < 1
		end
		for _, s in ipairs(self.Stars) do -- twinkle in hard steps
			local k = math.floor((now * s.Sp + s.Ph) * 2) % 5
			s.F.BackgroundTransparency = k == 0 and 0 or (k == 1 and 0.4 or 0.75)
		end
		for _, p in ipairs(self.Petals) do
			local k = (p.Ph + now * p.Sp) % 1
			local px = (p.X + k * 0.3 + math.sin(now * 0.9 + p.Sw) * 0.02) % 1
			p.F.Position = UDim2.fromScale(math.floor(px * 320) / 320, math.floor((k * 1.1 - 0.05) * 180) / 180)
		end
	end

	-- LAYOUT: PHONE moves the logo down out of Roblox's corner buttons and shrinks it a little; the menu rows
	-- get bigger (easy to tap); key hints go when there is no keyboard. Slanted plates refit to their height.
	function self:Layout()
		local st = stage.AbsoluteSize
		local compact = Kit.Compact()
		if compact == self.CompactShown and st == self.LaidFor then
			return
		end
		self.CompactShown, self.LaidFor = compact, st
		local L = {}
		local f = compact and select(2, Phone.Fit(st)) or 1 -- (a tablet: the same buttons, not blown up to fill it)
		if compact then
			-- a phone: the logo between Roblox's corner buttons and the card, PLAY big under it, the other eight
			-- options in two columns of buttons a thumb can hit (48 of 360)
			local k = Phone.Fit(st)
			local x = f < 1 and 0.2 or math.max(0.2, Phone.HeadX(k) * k / st.X)
			L.LogoPos, L.LogoSize = UDim2.fromScale(x, 0.01), UDim2.fromScale(math.min(0.3 * f, 0.54 - x), 0.18 * f)
			nav.Position, nav.Size = UDim2.fromScale(0.02, 0.2 + 0.4 * (1 - f)), UDim2.fromScale(0.62 * f, 0.79 * f)
		else
			L.LogoPos, L.LogoSize = LOGO_POS, LOGO_SIZE
			self.Tag.Position = UDim2.fromScale(0.052, 0.296)
			nav.Position, nav.Size = UDim2.fromScale(0.045, 0.35), UDim2.fromScale(0.32, 0.55)
		end
		self.Tag.Visible = not compact
		for i, it in ipairs(self.Items) do
			local big = it.Opt.Size == 1
			local r, c = math.floor((i - 2) / 2), (i - 2) % 2
			it.X = compact and not big and c * 0.5 or 0
			it.Y = compact and (big and 0 or 0.265 + r * 0.185) or ys[i]
			it.Row.Position = UDim2.fromScale(it.X, it.Y)
			it.Row.Size = compact and UDim2.fromScale(big and 0.9 or 0.48, big and 0.215 or 0.172) or UDim2.fromScale(big and 0.86 or 0.9, ROW_H[it.Opt.Size] * 0.9)
			-- (a phone shows them as buttons: there is no pointer to light them up)
			it.Row.BackgroundColor3 = C.Coal
			it.Row.BackgroundTransparency = 1
			if it.Slab then
				it.Slab.Size = UDim2.fromScale(compact and 1 or (it.Opt.Size == 2 and 0.92 or 0.7), 1)
				it.Chip.Size = UDim2.fromScale(compact and 0.2 or (it.Opt.Size == 2 and 0.2 or 0.155), 1)
			end
			it.Icon.Size = UDim2.fromScale(big and 0.11 or (compact and 0.13 or 0.075), 0.6)
			it.Label.Position = compact and not big and UDim2.fromScale(0.185, 0.32) or UDim2.fromScale(big and 0.15 or 0.16, big and 0.16 or 0.25)
			it.Label.Size = compact and big and UDim2.fromScale(0.6, 0.62) or compact and UDim2.fromScale(0.815, 0.36) or UDim2.fromScale(0.78, big and 0.68 or 0.5)
		end
		for i = 1, 3 do
			local s = nav:FindFirstChild("Sep" .. i)
			if s then
				s.Visible = not compact
			end
		end
		-- the card: bigger, its words readable
		self.CardAt = compact and { 0.985, 0.015 } or { 0.975, 0.03 }
		self.Card.Size = compact and UDim2.fromScale(0.44 * f, 0.23 * f) or UDim2.fromScale(0.27, 0.14)
		self.CardMain.Visible = not compact
		self.PartyBox.Position = UDim2.fromScale(self.CardAt[1], compact and 0.04 + 0.23 * f or 0.185)
		self.PartyBox.Size = compact and UDim2.fromScale(0.335 * f, 0.16 * f) or UDim2.fromScale(0.27, 0.085)
		self.PartyHead.TextWrapped = compact
		self.PartyHead.Position, self.PartyHead.Size = UDim2.fromScale(0.21, compact and 0.1 or 0.14), UDim2.fromScale(0.77, compact and 0.8 or 0.34)
		self.PartyLine.Visible = not compact
		show.Position, show.Size = UDim2.fromScale(compact and 0.82 or 0.53, compact and 0.985 - 0.195 * f or 0.82), compact and UDim2.fromScale(0.34, 0.33) or UDim2.fromScale(0.38, 0.36)
		self.CardName.Size = UDim2.fromScale(0.62, compact and 0.24 or 0.22)
		lvl.Position, lvl.Size = UDim2.fromScale(0.33, compact and 0.36 or 0.57), UDim2.fromScale(compact and 0.24 or 0.16, compact and 0.25 or 0.17)
		xpTrack.Position, xpTrack.Size = UDim2.fromScale(compact and 0.61 or 0.52, compact and 0.44 or 0.61), UDim2.fromScale(compact and 0.35 or 0.43, 0.09)
		for _, t in ipairs({ self.CardCoins, self.CardWins }) do
			t.Position = UDim2.fromScale(t == self.CardCoins and 0.4 or 0.73, compact and 0.71 or 0.79)
			t.Size = UDim2.fromScale(0.24, compact and 0.19 or 0.13)
		end
		news.Visible = true
		news.Position, news.Size = UDim2.fromScale(compact and 1 - 0.355 * f or 0.49, compact and 0.995 - 0.195 * f or 0.885), UDim2.fromScale(compact and 0.355 * f or 0.485, compact and 0.195 * f or 0.06)
		self.NewsTagPlate.Visible = not compact
		self.NewsText.TextWrapped = compact
		self.NewsText.Position, self.NewsText.Size = UDim2.fromScale(compact and 0.04 or 0.28, compact and 0.01 or 0.24), UDim2.fromScale(compact and 0.96 or 0.7, compact and 0.98 or 0.52)
		sparkBox.Position, sparkBox.Size = L.LogoPos, L.LogoSize
		logo.Size = L.LogoSize
		self.LayoutNow = L
		hint.Visible = not Kit.TouchOnly()
		local px = math.max(2, math.floor(st.Y / 270))
		for _, s in ipairs(self.Stars) do
			s.F.Size = UDim2.fromOffset(px, px)
		end
		for _, p in ipairs(self.Petals) do
			p.F.Size = UDim2.fromOffset(px * 2, px)
		end
		for _, s in ipairs(self.LogoSparks) do
			s.F.Size = UDim2.fromOffset(px * 3, px * 3)
		end
		for _, it in ipairs(self.Items) do
			if it.Banner then
				Kit.slantFit(it.Banner, 0.35, 4)
				Kit.slantFit(it.Glow, 0.35, 4)
			end
		end
		for _, f in ipairs({ self.NewsPlate, self.NewsTagPlate }) do
			Kit.slantFit(f, 0.35, 4)
		end
		Kit.slantFit(self.Card.LevelBadge, 0.3, 3)
	end
	self:Layout()

	return self
end

return MainMenu
