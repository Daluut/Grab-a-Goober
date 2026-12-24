--[[
	MAIN MENU  (StarterPlayerScripts.Duels.MainMenu)
	  left      the logo and its tagline, a big slanted PLAY, CHARACTERS / BATTLE PASS / SHOP, a row of six icon buttons
	  middle    your fighter, large, on a lit platform (press them: their taunt), with their name and title
	  right     your card (tap: PROFILE) and your party (faces, INVITE)
	  bottom    one banner that takes turns: today's missions, the battle pass, the news
	After DuelConfig.UiMotion.Away seconds without a touch the menu slides off and an exhibition bout plays; any input
	brings it back. Everything is placed in UI pixels (Kit.place). The phone has its own page (MobileHome.lua), which
	reads the words from here.
	MainMenu.Build(router, stage) -> self; self:Step(now) runs every frame while the menu is on screen.
	Keys: W/S up and down the list, A/D along the icons, Enter / Z / pad A picks.
]]
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Shared = RS:WaitForChild("Duels")
local DuelConfig = require(Shared:WaitForChild("DuelConfig"))
local Progression = require(Shared:WaitForChild("Progression"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local Logo = require(script.Parent:WaitForChild("Logo"))

local MainMenu = {}
local C, Theme = Kit.C, Kit.Theme
local Motion = DuelConfig.UiMotion
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- Size: 1 = the big PLAY banner, 2 = a row, 3 = an icon in the strip. Keys W / S go down the list in this order.
MainMenu.Options = {
	{ Id = "Play", Label = "PLAY", Icon = "Fight", Size = 1 },
	{ Id = "Select", Label = "CHARACTERS", Icon = "Select", Size = 2 },
	{ Id = "Season", Label = "BATTLE PASS", Icon = "Star", Size = 2 },
	{ Id = "Shop", Label = "SHOP", Icon = "Shop", Size = 2 },
	{ Id = "Boards", Label = "LEADERBOARDS", Icon = "Trophy", Size = 3 },
	{ Id = "Profile", Label = "PROFILE", Icon = "Profile", Size = 3 },
	{ Id = "Progress", Label = "MISSIONS", Icon = "Medal", Size = 3 },
	{ Id = "Settings", Label = "SETTINGS", Icon = "Gear", Size = 3 },
	{ Id = "Tutorial", Label = "TUTORIAL", Icon = "Tutorial", Size = 3 },
	{ Id = "Credits", Label = "CREDITS", Icon = "Credits", Size = 3 },
}
MainMenu.NewsEvery = 8 -- seconds each line of the banner stays

-- WHERE THINGS SIT (UI pixels, on 640 x 360)
local AT = {
	Logo = { 16, 18, 220, 90 }, Tag = { 18, 98, 300, 16 }, Play = { 16, 124, 240, 56 },
	Row = { 16, 188, 192, 28, 34 }, Tile = { 16, 294, 29, 28, 33 }, -- (the last: from one to the next)
	News = { 18, 328, 276, 20 }, Card = { 474, 26, 148, 54 }, Party = { 474, 228, 148, 88 },
	Plate = { 306, 320, 156, 24 }, Hint = { 474, 328, 148, 20 }, HeroX = 384, FloorY = 300,
}
local TILES, first = 0, nil
for i, o in ipairs(MainMenu.Options) do
	if o.Size == 3 then
		TILES += 1
		first = first or i
	end
end
MainMenu.FirstTile = first

local function placeOf(i)
	local o = MainMenu.Options[i]
	if o.Size == 1 then
		return AT.Play[1], AT.Play[2], AT.Play[3], AT.Play[4]
	elseif o.Size == 2 then
		return AT.Row[1], AT.Row[2] + (i - 2) * AT.Row[5], AT.Row[3], AT.Row[4]
	end
	return AT.Tile[1] + (i - first) * AT.Tile[5], AT.Tile[2], AT.Tile[3], AT.Tile[4]
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function back(t) -- lands with a small overshoot
	t = math.clamp(t, 0, 1) - 1
	return 1 + 2.7 * t ^ 3 + 1.7 * t ^ 2
end
local function moving()
	return not Kit.StillMenus and not Kit.ReduceMotion
end

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {}, Enter = true, AwayK = 0, Touched = os.clock() }
	Kit.canvas(stage, 640, 360)
	local function layer(name)
		return Kit.place(Kit.make("Frame", { Name = name, BackgroundTransparency = 1 }, stage), 0, 0, 640, 360)
	end

	-- THE BACK: a soft dark fade from the left edge of the screen, petals, stars
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(-1, -1), Size = UDim2.fromScale(1.62, 3) }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.617, 0.3), NumberSequenceKeypoint.new(0.75, 0.5), NumberSequenceKeypoint.new(0.9, 0.85), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	local sky = layer("Sky")
	self.Stars, self.Petals = {}, {}
	local rng = Random.new(5)
	for i = 1, 16 do
		local s = Kit.make("Frame", { Name = "Star" .. i, BackgroundColor3 = i % 4 == 0 and C.Cyan or C.Paper }, sky)
		Kit.place(s, rng:NextInteger(190, 630), rng:NextInteger(4, 110), 1, 1)
		table.insert(self.Stars, { F = s, Ph = rng:NextNumber(0, 10), Sp = rng:NextNumber(0.6, 1.6) })
	end
	for i = 1, 14 do
		local pf = Kit.make("Frame", { Name = "Petal" .. i, BackgroundColor3 = i % 3 == 0 and Color3.fromRGB(255, 214, 226) or Color3.fromRGB(240, 132, 172), BackgroundTransparency = 0.1 }, sky)
		Kit.place(pf, 0, 0, 2, 1)
		table.insert(self.Petals, { F = pf, X = rng:NextNumber(0, 1), Sp = rng:NextNumber(0.035, 0.08), Ph = rng:NextNumber(0, 1), Sw = rng:NextNumber(0, 6) })
	end

	-- YOUR FIGHTER: a cone of light, a platform in their colour, their aura, their name
	local mid = layer("Mid")
	self.Mid = mid
	local cone, STRIPS = {}, 16
	for i = 1, STRIPS do
		local w = 44 + math.floor(100 * (i / STRIPS) + 0.5)
		cone[i] = Kit.place(Kit.make("Frame", { Name = "Light" .. i, BackgroundTransparency = 0.93 - 0.05 * i / STRIPS }, mid), AT.HeroX - w / 2, AT.FloorY - (STRIPS - i + 1) * 17, w, 17)
	end
	local steps = {}
	for i, w in ipairs({ 152, 144, 128, 104 }) do
		steps[i] = Kit.place(Kit.make("Frame", { Name = "Step" .. i }, mid), AT.HeroX - w / 2, AT.FloorY - 4 + (i - 1) * 4, w, 4)
	end
	local auraBox = Kit.place(Kit.make("Frame", { Name = "Aura", BackgroundTransparency = 1 }, mid), AT.HeroX - 80, 100, 160, 200)
	self.Embers = Kit.aura(auraBox, C.Gold, 14)
	local press = Kit.make("TextButton", { Name = "Hero", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, ZIndex = 3 }, mid)
	press:SetAttribute("NoSkin", true)
	Kit.place(press, AT.HeroX - 80, 116, 160, 184)
	-- (its frame is 128 art pixels with the feet on row 120, drawn at two UI pixels each)
	self.Hero = FighterArt.Sprite(press, router.Chosen or 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, 200 / 184), Size = UDim2.fromScale(256 / 160, 256 / 184), ZIndex = 3 })
	press.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			FighterArt.Taunt(self.Hero)
		end
	end)
	local plate = Kit.panel(mid, { Name = "NamePlate", ZIndex = 4 })
	Kit.place(plate, table.unpack(AT.Plate))
	self.PlateBar = Kit.place(Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Cyan, ZIndex = 4 }, plate), 0, 0, 4, 24)
	self.PlateName = Kit.place(Kit.text(plate, { Name = "Who", Text = "", ZIndex = 5 }), 8, 2, 144, 10)
	self.PlateTitle = Kit.place(Kit.text(plate, { Name = "Title", Text = "", TextColor3 = C.Dim, ZIndex = 5 }), 8, 13, 144, 9)

	-- THE EXHIBITION: a real bout (MenuFight) that has the screen while nobody touches the menu
	local show = Kit.place(Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, Visible = false }, stage), 100, 96, 440, 208)
	self.Bout = MenuFight.new(show, { Plain = true })
	self.Show = show
	local call = Kit.place(Kit.text(show, { Name = "Tag", Text = "EXHIBITION", TextColor3 = C.Gold, ZIndex = 9 }), 120, -76, 200, 17)
	Kit.make("UIStroke", { Color = C.Ink }, call)

	-- THE LEFT: logo, tagline, the options
	local left, right = layer("Left"), layer("Right")
	left.ZIndex, right.ZIndex = 4, 4
	self.Left, self.Right = left, right
	local logo = Logo.Build(left, {}, { ZIndex = 5 })
	Kit.place(logo, table.unpack(AT.Logo))
	self.Logo = logo
	self.Tag = Kit.place(Kit.text(left, { Name = "Tagline", Text = "WIN THE WISH", TextColor3 = C.Gold, TextXAlignment = LEFT, ZIndex = 6 }), table.unpack(AT.Tag))
	Kit.make("UIStroke", { Color = C.Ink }, self.Tag)
	local sparkBox = Kit.place(Kit.make("Frame", { Name = "LogoSparks", BackgroundTransparency = 1, ZIndex = 6 }, left), table.unpack(AT.Logo))
	self.LogoSparks = {}
	for i = 1, 18 do
		local a = (i - 1) / 18 * math.pi * 2
		local sp = Kit.place(Kit.make("Frame", { Name = "Px" .. i, BackgroundColor3 = i % 3 == 0 and C.Paper or C.Gold, Visible = false, ZIndex = 6 }, sparkBox), 0, 0, 2, 2)
		table.insert(self.LogoSparks, { F = sp, A = a, R = 60 + (i % 4) * 16 })
	end

	local nav = Kit.place(Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, ZIndex = 5 }, left), 0, 0, 640, 360)
	self.Nav = nav
	for i, o in ipairs(MainMenu.Options) do
		local x, y, w, h = placeOf(i)
		local big, tile = o.Size == 1, o.Size == 3
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, BackgroundTransparency = big and 1 or 0, ZIndex = 5 }, nav)
		Kit.place(row, x, y, w, h)
		local body = Kit.place(Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, ZIndex = 5 }, row), 0, 0, w, h)
		local item = { Row = row, Body = body, Opt = o, X = x, Y = y, Tile = tile }
		if big then
			row:SetAttribute("NoSkin", true)
			local banner, slant = Theme.Slant(body, { Name = "Banner", Color = C.Red, ZIndex = 5 })
			Kit.place(banner, 0, 0, w, h)
			item.Slant = slant
			item.Icon = Kit.place(Kit.icon(body, o.Icon, C.Gold, { Name = "Icon", ZIndex = 6 }), 22, 9, 38, 38)
			item.Label = Kit.place(Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = C.Gold, TextXAlignment = LEFT, ZIndex = 7 }), 76, 12, 150, 33)
			Kit.make("UIStroke", { Color = C.Ink }, item.Label)
			Kit.shadow(item.Label)
		elseif tile then
			item.Icon = Kit.place(Kit.icon(body, o.Icon, C.Paper, { Name = "Icon", ZIndex = 6 }), 8, 7, 13, 13)
			-- its name, on a small plate over it while it is pointed at
			local tw = #o.Label * 8 + 10
			local tip = Kit.panel(nav, { Name = "Tip_" .. o.Id, BackgroundColor3 = C.Ink, Visible = false, ZIndex = 12 })
			Kit.place(tip, math.max(x, 16), y - 15, tw, 12)
			Kit.place(Kit.text(tip, { Name = "Label", Text = o.Label, ZIndex = 13 }), 0, 2, tw, 9)
			item.Tip = tip
		else
			item.Icon = Kit.place(Kit.icon(body, o.Icon, C.Gold, { Name = "Icon", ZIndex = 6 }), 8, 7, 13, 13)
			item.Label = Kit.place(Kit.text(body, { Name = "Label", Text = o.Label, TextXAlignment = LEFT, ZIndex = 6 }), 30, 9, w - 34, 10)
		end
		-- a red dot with a number when something waits there
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = Theme.Fill(C.Red), Visible = false, ZIndex = 8 }, body)
		Kit.place(dot, w - 9, -4, 12, 12)
		Theme.Frame(dot, { Kind = "Raised", Thin = true })
		item.Dot, item.DotN = dot, Kit.place(Kit.text(dot, { Name = "N", Text = "", ZIndex = 9 }), 0, 2, 12, 9)
		self.Items[i] = item
		row.MouseEnter:Connect(function()
			if router.Current == "Main" and self.AwayK == 0 then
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

	-- THE BANNER: one line at a time
	local news = Kit.panel(left, { Name = "News", ZIndex = 5 })
	Kit.place(news, table.unpack(AT.News))
	local tag = Kit.place(Kit.make("Frame", { Name = "Tag", BackgroundColor3 = C.Red, ZIndex = 6 }, news), 0, 0, 44, 20)
	self.NewsTagPlate = tag
	self.NewsTag = Kit.place(Kit.text(tag, { Name = "Kind", Text = "NEWS", ZIndex = 7 }), 0, 6, 44, 9)
	local slot = Kit.place(Kit.make("Frame", { Name = "Slot", BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6 }, news), 48, 0, 224, 20)
	self.NewsRow = Kit.place(Kit.make("Frame", { Name = "Row", BackgroundTransparency = 1, ZIndex = 6 }, slot), 0, 0, 224, 20)
	self.NewsText = Kit.place(Kit.text(self.NewsRow, { Name = "Line", Text = "", TextXAlignment = LEFT, ZIndex = 7 }), 4, 5, 186, 10)
	self.NewsPay = Kit.place(Kit.text(self.NewsRow, { Name = "Pay", Text = "", TextColor3 = C.Gold, TextXAlignment = RIGHT, ZIndex = 7 }), 188, 5, 34, 10)
	self.News, self.NewsI = news, 0

	-- YOUR CARD, top right
	local card = Kit.make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, ZIndex = 5 }, right)
	Kit.place(card, table.unpack(AT.Card))
	local faceBox = Kit.panel(card, { Name = "FaceBox", BackgroundColor3 = C.Plum, Kind = "Inset", ZIndex = 6 })
	Kit.place(faceBox, 5, 6, 42, 42)
	self.Face = FighterArt.Sprite(faceBox, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 6 }, "face", false)
	self.Face.Fill, self.Face.Still = true, true
	local lp = game:GetService("Players").LocalPlayer
	local function line(name, color, x, y, w, words)
		return Kit.place(Kit.text(card, { Name = name, Text = words or "...", TextColor3 = color, TextXAlignment = LEFT, ZIndex = 6 }), x, y, w, 10)
	end
	self.CardName = line("Player", C.Paper, 54, 5, 90, string.upper(lp and lp.DisplayName or "PLAYER"))
	self.CardLevel = line("Level", C.Gold, 54, 17, 62, "LV 1")
	local track = Kit.panel(card, { Name = "XpBar", Kind = "Inset", ZIndex = 6 })
	Kit.place(track, 55, 29, 60, 4)
	self.CardXp = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1), ZIndex = 7 }, track)
	Kit.place(Kit.icon(card, "Coin", C.Gold, { Name = "CoinIcon", ZIndex = 6 }), 54, 38, 11, 11)
	self.CardCoins = line("Coins", C.Gold, 69, 39, 48)
	-- (your best rank; until you have one, your wins)
	self.CardRank = RankView.Emblem(card, 0, { ZIndex = 6 })
	Kit.place(self.CardRank, 116, 15, 28, 28)
	self.WinIcon = Kit.place(Kit.icon(card, "Trophy", C.Dim, { Name = "RankIcon", ZIndex = 6 }), 124, 20, 11, 11)
	self.CardWins = Kit.place(Kit.text(card, { Name = "Wins", Text = "...", ZIndex = 6 }), 114, 39, 32, 10)
	card.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Profile")
		end
	end)
	self.Card = card

	-- YOUR PARTY, bottom right: who is with you, and the way to bring a friend
	local party = Kit.panel(right, { Name = "Party", Kind = "Accent", Bar = C.Plum, ZIndex = 5 })
	Kit.place(party, table.unpack(AT.Party))
	self.PartyHead = Kit.place(Kit.text(party, { Name = "Head", Text = "PARTY", TextColor3 = C.Dim, TextXAlignment = LEFT, ZIndex = 6 }), 6, 8, 100, 9)
	self.PartyCount = Kit.place(Kit.text(party, { Name = "Count", Text = "", TextColor3 = C.Dim, TextXAlignment = RIGHT, ZIndex = 6 }), 100, 8, 42, 9)
	self.PartySlots = {}
	local SEATS = DuelConfig.Party.Max
	for i = 1, SEATS do
		local s = Kit.panel(party, { Name = "Seat" .. i, Kind = "Inset", ZIndex = 6 })
		Kit.place(s, 7 + (i - 1) * 34, 22, 31, 31)
		local face = FighterArt.Sprite(s, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 6 }, "face", false)
		face.Fill, face.Still = true, true
		local plus = Kit.place(Kit.text(s, { Name = "Plus", Text = "+", TextColor3 = C.Dim, ZIndex = 7 }), 0, 11, 31, 10)
		local lead = Kit.place(Kit.icon(s, "Star", C.Gold, { Name = "Leader", ZIndex = 8 }), 21, -4, 11, 11)
		self.PartySlots[i] = { F = s, Face = face, Plus = plus, Lead = lead }
	end
	local invite = Kit.make("TextButton", { Name = "Btn_PARTY", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Gold, ZIndex = 6 }, party)
	Kit.place(invite, 6, 61, 136, 20)
	Kit.place(Kit.icon(invite, "Select", C.Ink, { Name = "Icon", ZIndex = 7 }), 22, 4, 11, 11)
	self.PartyLine = Kit.place(Kit.text(invite, { Name = "Label", Text = "INVITE", TextColor3 = C.Ink, ZIndex = 7 }), 38, 5, 82, 10)
	self.PartyBox = party
	invite.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Party")
		end
	end)
	-- snap: the party as the server sent it (PartyScreen.Apply), or nil
	function self:ShowParty(snap)
		local seats = snap and (snap.Plan == "Private" and SEATS or 2) or 2
		local members = snap and snap.Members or { { Fighter = DuelConfig.Roster[router.Chosen or 1].Name } }
		self.Snap = snap
		self.PartyHead.Text = snap and (DuelConfig.Party.Plans[snap.Plan] or "PARTY") or "PARTY"
		self.PartyCount.Text = #members .. "/" .. seats
		self.PartyLine.Text = snap and (#members < seats and "INVITE" or "OPEN") or "INVITE"
		for i, s in ipairs(self.PartySlots) do
			local m = members[i]
			s.F.Visible = i <= seats
			s.Plus.Visible = m == nil
			s.Lead.Visible = snap ~= nil and m ~= nil and m.Host == true
			s.Face.Label.Visible = m ~= nil
			if m then
				local n = type(m.Fighter) == "number" and m.Fighter or nil
				for k, r in ipairs(DuelConfig.Roster) do
					n = n or (r.Name == m.Fighter and k or nil)
				end
				if s.Face.Fighter ~= (n or 1) then
					FighterArt.Set(s.Face, n or 1)
				end
			end
		end
	end

	-- THE KEY: what Enter does now
	local hint = Kit.place(Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, ZIndex = 5 }, right), table.unpack(AT.Hint))
	local keyW
	self.Key, keyW = Kit.keycap(hint, "ENTER", 0, 3, { ZIndex = 5 })
	self.HintText = Kit.place(Kit.text(hint, { Name = "Do", Text = "", TextXAlignment = LEFT, ZIndex = 6 }), keyW + 6, 5, 148 - keyW - 6, 10)
	Kit.make("UIStroke", { Color = C.Ink }, self.HintText)
	self.Hint = hint

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	function self:SetFighter(n)
		n = n or 1
		self.Shown = n
		local f = DuelConfig.Roster[n]
		if not f then
			return
		end
		local accent = f.Accent or C.Cyan
		local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))
		FighterArt.Set(self.Hero, n, CharacterSelect.WornSkin and CharacterSelect.WornSkin(f.Name))
		FighterArt.Set(self.Face, n)
		self.PlateName.Text, self.PlateTitle.Text = f.Name, string.upper(f.Title or "")
		self.PlateBar.BackgroundColor3 = accent
		for i, s in ipairs(steps) do
			s.BackgroundColor3 = i == 1 and Theme.Light(accent) or accent:Lerp(C.Ink, (i - 2) * 0.22)
		end
		for _, s in ipairs(cone) do
			s.BackgroundColor3 = accent:Lerp(C.Paper, 0.35)
		end
		self.Embers:SetColor(accent)
		self.Accent = accent
		self:ShowParty(self.Snap)
	end

	-- the profile card's numbers, from the saved profile once it arrives
	function self:RefreshCard()
		local prof = require(script.Parent:WaitForChild("ShopScreen")).Data
		local prog = require(script.Parent:WaitForChild("ProgressScreen")).Data
		local level, into, need = Progression.LevelOf(prog and prog.Xp or 0)
		self.CardLevel.Text = "LV " .. level
		self.CardXp.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
		self.CardCoins.Text = prof and prof.Coins and tostring(prof.Coins) or "..."
		local r = prof and prof.Rank
		local best = math.max(r and r.One and r.One.Tier or 0, r and r.Two and r.Two.Tier or 0)
		RankView.Set(self.CardRank, best)
		self.CardRank.Visible, self.WinIcon.Visible = best > 0, best <= 0
		self.CardWins.Text = prof and prof.Wins and prof.Wins .. " W" or "..."
		self.CardWins.Visible = best <= 0
		local s = self:SeasonNow()
		self:SetDot("Season", s and s.Claim or 0)
	end

	function self:SeasonNow()
		local SeasonScreen = require(script.Parent:WaitForChild("SeasonScreen"))
		return SeasonScreen.Available() and SeasonScreen.Progress and SeasonScreen.Progress() or nil
	end

	function self:SetDot(id, n)
		for _, it in ipairs(self.Items) do
			if it.Opt.Id == id then
				it.Dot.Visible = n > 0
				it.DotN.Text = n > 9 and "9+" or tostring(n)
			end
		end
	end

	-- the lines the banner takes in turn: today's missions, the battle pass, the news -> { kind, words, pay }
	function self:NewsLines()
		local out = {}
		local prog = require(script.Parent:WaitForChild("ProgressScreen")).Data
		for _, e in ipairs(prog and prog.Daily or {}) do
			local m = Progression.Mission(e.Id)
			if m and e.N < m.Goal then
				table.insert(out, { "DAILY", m.Text .. "  " .. e.N .. "/" .. m.Goal, "+" .. m.Coins })
			end
		end
		local s = self:SeasonNow()
		if s then
			table.insert(out, { "PASS", s.Claim > 0 and s.Claim .. " REWARDS TO CLAIM" or "TIER " .. s.Tier .. "/" .. s.Tiers .. "  " .. s.Into .. "/" .. s.Need .. " XP", "" })
		end
		for _, words in ipairs(DuelConfig.News or {}) do
			table.insert(out, { "NEWS", words, "" })
		end
		return out
	end

	function self:NextNews()
		local lines = self:NewsLines()
		self.News.Visible = #lines > 0
		if #lines == 0 then
			return
		end
		self.NewsI = self.NewsI % #lines + 1
		local l = lines[self.NewsI]
		self.NewsTag.Text, self.NewsText.Text, self.NewsPay.Text = l[1], l[2], l[3]
		local col = l[1] == "DAILY" and C.Ember or l[1] == "PASS" and C.Gold or Theme.Fill(C.Red)
		self.NewsTagPlate.BackgroundColor3, self.NewsTag.TextColor3 = col, Theme.On(col)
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
			if it.Slant then
				it.Slant.Set(nil, nil, on and C.Paper or C.Ink)
				Kit.place(it.Body, 0, on and -2 or 0, 240, 56)
			else
				it.Row:SetAttribute("Focus", on or nil)
			end
			if it.Tip then
				it.Tip.Visible = on
			end
		end
		self.HintText.Text = self.Items[i].Opt.Label
		if not silent then
			UISound.Play("Hover")
		end
	end

	function self:Activate()
		local o = MainMenu.Options[self.Cursor]
		if o.Id == "Season" and not self:SeasonNow() then
			UISound.Play("Locked")
			router.Toast("NO SEASON IS RUNNING RIGHT NOW")
			return
		end
		UISound.Play("Select")
		if o.Id == "Tutorial" then
			router.StartTutorial()
		elseif o.Id == "Select" then
			router.Go("Select", "choose")
		else
			router.Go(o.Id)
		end
	end

	function self:OnShow()
		self:SetFighter(router.Chosen)
		self:SetCursor(self.Cursor, true)
		self:RefreshCard()
		self:Wake()
		self.Enter = true -- the entrance plays from the next frame
	end

	function self:Wake() -- somebody is there: the menu comes back
		self.Touched = os.clock()
		if self.Away then
			self.Away = false
			UISound.Play("Back")
			return true
		end
		return false
	end

	function self:OnKey(k)
		if self:Wake() then
			return
		end
		local K = Enum.KeyCode
		local tile = self.Items[self.Cursor].Tile
		if tile and (k == K.W or k == K.Up or k == K.DPadUp) then -- (up from the strip: back to the last row)
			self:SetCursor(first - 1)
		elseif tile and (k == K.A or k == K.Left or k == K.DPadLeft) then
			self:SetCursor(self.Cursor - 1)
		elseif tile and (k == K.D or k == K.Right or k == K.DPadRight) then
			self:SetCursor(self.Cursor + 1)
		elseif k == K.W or k == K.Up or k == K.DPadUp then
			self:SetCursor(self.Cursor - 1)
		elseif k == K.S or k == K.Down or k == K.DPadDown then
			self:SetCursor(self.Cursor + 1)
		elseif k == K.Return or k == K.Z or k == K.ButtonA or k == K.KeypadEnter then
			self:Activate()
		end
	end
	local function touched(io)
		local t = io.UserInputType
		if router.Current == "Main" and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2) then
			self:Wake()
		end
	end
	UIS.InputBegan:Connect(touched)
	UIS.InputChanged:Connect(touched)

	-- LAYOUT: on a window wider than 16:9 the left and right columns move out to its edges (at most 120 UI pixels)
	function self:Layout()
		local st, all = stage.AbsoluteSize, stage.Parent and stage.Parent.AbsoluteSize or stage.AbsoluteSize
		if st == self.LaidFor and all == self.LaidIn then
			return
		end
		self.LaidFor, self.LaidIn = st, all
		local u = math.max(st.X / 640, 0.01)
		self.Out = math.floor(math.clamp((all.X - st.X) / 2 / u, 0, 120))
		self.Down = math.max(0, (all.Y - st.Y) / 2 / u) + 8 -- (so far below the canvas a thing is off the screen)
		self.Embers:SetPixel(math.max(1, math.floor(2 * u)))
		hint.Visible = not Kit.TouchOnly()
	end

	-- ENTRANCE: the logo slams in (a small shake, sparks), the options slide in one after another, the card and the
	-- party come from the right. AMBIENT: the logo's shine every 5 s, PLAY's pulse, stars, petals, the aura.
	function self:Step(now)
		self:Layout()
		local move = moving()
		if self.Enter then
			self.Enter = false
			self.T0 = not move and now - 10 or now
			self.NewsAt = nil
		end
		local e = now - (self.T0 or now - 10)

		-- nobody there: the menu slides off, the exhibition has the screen
		if not self.Away and now - self.Touched > Motion.Away and move and not (router.Busy or router.Over and router.Over:FindFirstChild("QueueBox") and router.Over.QueueBox.Visible) then
			self.Away = true
			self.Bout:Start()
		end
		local want = self.Away and 1 or 0
		if self.AwayK ~= want then
			local dt = math.clamp(now - (self.LastStep or now), 0, 1)
			self.AwayK = want > self.AwayK and math.min(1, self.AwayK + dt / Motion.Long) or math.max(0, self.AwayK - dt / Motion.Medium)
		end
		self.LastStep = now
		local off = math.floor(ease(self.AwayK) * 330 + 0.5)
		local side = math.floor((1 - back((e - 0.45) / Motion.Long)) * 60 + 0.5)
		Kit.place(left, -self.Out - off, 0, 640, 360)
		Kit.place(right, self.Out + off + math.max(0, side), 0, 640, 360)
		mid.Visible, left.Visible, right.Visible = self.AwayK < 0.5, self.AwayK < 1, self.AwayK < 1 and e > 0.3
		shade.Visible = self.AwayK == 0
		show.Visible = self.AwayK >= 0.5
		if show.Visible then
			self.Bout:Step(now)
		end

		-- the logo comes down from twice its size, about its centre
		local lt = math.clamp(e / 0.24, 0, 1)
		local sc = lt < 1 and 1.9 - 0.9 * lt * lt or 1
		local A = AT.Logo
		local sk = e - 0.24
		local px = 0
		if move and sk >= 0 and sk < 0.3 then
			local a = 1 - sk / 0.3
			Kit.MenuShake = Vector3.new(math.sin(now * 90) * a * 0.35, math.cos(now * 77) * a * 0.35, 0)
			px = math.floor(math.sin(now * 90) * 2 * a + 0.5)
		else
			Kit.MenuShake = nil
		end
		if self.LogoAt ~= sc or self.LogoPx ~= px then
			self.LogoAt, self.LogoPx = sc, px
			Kit.place(logo, math.floor(A[1] - A[3] * (sc - 1) / 2) + px, math.floor(A[2] - A[4] * (sc - 1) / 2) - px, math.floor(A[3] * sc), math.floor(A[4] * sc))
		end
		for _, s in ipairs(self.LogoSparks) do
			local k = sk / 0.45
			s.F.Visible = move and k >= 0 and k < 1
			if s.F.Visible then
				local d = ease(k)
				Kit.place(s.F, math.floor(110 + math.cos(s.A) * s.R * 1.5 * d), math.floor(45 + math.sin(s.A) * s.R * 0.8 * d), 2, 2)
				s.F.BackgroundTransparency = math.floor(d * 3) / 4
			end
		end
		self.Tag.Visible = e > 0.3
		if e < 1.2 or self.RowsMoving then
			self.RowsMoving = e < 1.2
			for i, it in ipairs(self.Items) do
				local rt = (e - 0.3 - (i - 1) * Motion.Stagger) / Motion.Medium
				it.Row.Visible = rt > 0
				local _, _, w, h = placeOf(i)
				Kit.place(it.Row, it.X - math.floor(Motion.Slide * 2 * (1 - ease(rt)) + 0.5), it.Y, w, h)
			end
		end

		-- the banner's next line every 8 s: out to the left, the next one in from the right
		if e >= 0.6 and not self.NewsAt then
			self.NewsAt = now
			self:NextNews()
		end
		local nt = now - (self.NewsAt or now)
		if nt >= MainMenu.NewsEvery then
			self.NewsAt, nt = now, 0
			self:NextNews()
		end
		news.Visible = self.NewsAt ~= nil and self.NewsText.Text ~= ""
		local nx = move and math.floor(228 * (1 - ease(nt / Motion.Medium)) - 228 * ease((nt - MainMenu.NewsEvery + 0.2) / 0.2) + 0.5) or 0
		if nx ~= self.NewsX then
			self.NewsX = nx
			Kit.place(self.NewsRow, nx, 0, 224, 20)
		end

		self.CardTick = (self.CardTick or 0) + 1
		if self.CardTick % 30 == 1 then
			self:RefreshCard()
		end
		if not move then
			return
		end
		Logo.Step(logo, now)
		if mid.Visible then
			self.Embers:Step(now)
		end
		-- PLAY breathes (four steps of light)
		local beat = math.floor((math.sin(now * 2.6) + 1) * 2) / 4
		self.Items[1].Slant.Set(C.Red:Lerp(Color3.new(1, 1, 1), 0.12 * beat))
		for _, s in ipairs(self.Stars) do -- twinkle in hard steps
			local k = math.floor((now * s.Sp + s.Ph) * 2) % 5
			s.F.BackgroundTransparency = k == 0 and 0 or (k == 1 and 0.4 or 0.75)
		end
		local W = 640 + 2 * self.Out
		for _, p in ipairs(self.Petals) do
			local k = (p.Ph + now * p.Sp) % 1
			local x = (p.X + k * 0.3 + math.sin(now * 0.9 + p.Sw) * 0.02) % 1
			Kit.place(p.F, math.floor(x * W) - self.Out, math.floor(k * (360 + 2 * self.Down) - self.Down), 2, 1)
		end
	end
	self:SetCursor(1, true)
	self:SetFighter(router.Chosen)
	self:Layout()
	return self
end

return MainMenu
