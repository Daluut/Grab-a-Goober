--[[
	MOBILE HOME  (StarterPlayerScripts.Duels.MobileHome)   the main menu on a phone (Mobile.lua)
	  top     the logo in the middle, clear of Roblox's buttons
	  left    a big PLAY, under it rows of buttons for everything else
	  right   your card (level, coins, wins; tap: PROFILE), PLAY WITH FRIENDS (or your party), a live CPU bout, and the
	          news and daily missions in turn
	What is written there comes from MainMenu, which reads it from your profile.
]]
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Mobile = require(script.Parent:WaitForChild("Mobile"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local Logo = require(script.Parent:WaitForChild("Logo"))
local MainMenu = require(script.Parent:WaitForChild("MainMenu"))

local C = Kit.C
local SIDE = 222 -- units: the right column

local function build(P, screen, router)
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(-0.2, 0), Size = UDim2.fromScale(0.95, 1) }, P.F)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.65, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	local function left(W)
		return W - SIDE - 24
	end
	local logo = Logo.Build(P.F, {})
	P:Put(logo, function(W)
		-- the middle of the screen, as big as fits between Roblox's buttons and your card
		local room = W - SIDE - 14
		local w = math.min(200, 2 * (room - W / 2))
		local x = Mobile.Middle(P, W, w)
		return x, 2, math.min(w, room - x), 62
	end)
	local function press(i)
		return function()
			if router.Current == "Main" then
				screen:SetCursor(i, true)
				screen:Activate()
			end
		end
	end
	for i, o in ipairs(MainMenu.Options) do
		local big = i == 1
		local b = P:Button(P.F, "Opt_" .. o.Id, nil, big and C.Red or C.Plum, function(W, H)
			local w = left(W)
			if big then
				return 8, 66, w, 75
			end
			local n, gap = i - 2, 5
			local h = (H - 146 - 4 - gap * 2) / 3
			local row = math.min(2, math.floor(n / 3))
			local across = row < 2 and 3 or #MainMenu.Options - 7 -- (the bottom row takes the rest)
			return 8 + (n - row * 3) * ((w + gap) / across), 146 + row * (h + gap), (w - gap * (across - 1)) / across, h
		end, press(i))
		local chip = Kit.make("Frame", { Name = "Chip", BackgroundTransparency = 1, ZIndex = 2 }, b)
		P:Put(chip, function(W)
			return big and 22 or W / 2 - 15, big and 14 or 6, big and 48 or 30, big and 48 or 30
		end)
		Kit.icon(chip, o.Icon, C.Gold, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		P:Text(b, { Name = "Label", Text = o.Label, Face = big and "only" or "clean", TextColor3 = big and C.Gold or C.Paper, TextXAlignment = big and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center, ZIndex = 2 }, big and 40 or 14, function(W, H)
			return big and 88 or 2, big and 0 or 38, W - (big and 92 or 4), big and H or H - 42
		end)
	end
	local function right(y, h)
		return function(W)
			return W - SIDE - 6, y, SIDE, h
		end
	end
	-- your card
	local card = P:Button(P.F, "Card", nil, C.Coal, right(4, 72), function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Profile")
		end
	end)
	local box = Kit.make("Frame", { Name = "FaceBox", BackgroundColor3 = C.Ink, ZIndex = 2 }, card)
	P:Put(box, function()
		return 10, 6, 60, 60
	end)
	local face = FighterArt.Sprite(box, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 2 }, "face", false)
	face.Fill, face.Still = true, true
	local function line(name, color, x, y, w, size)
		return P:Text(card, { Name = name, Text = "", TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2 }, size, function(W)
			return x, y, w or W - x - 8, 16
		end)
	end
	local who, level = line("Player", C.Paper, 78, 8, nil, 14), line("Level", C.Gold, 78, 28, 72, 14)
	local track = Kit.make("Frame", { Name = "XpBar", BackgroundColor3 = C.Ink, ZIndex = 2 }, card)
	P:Put(track, function(W)
		return 78, 47, W - 92, 5
	end)
	local xp = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1), ZIndex = 2 }, track)
	P:Put(Kit.icon(card, "Coin", C.Gold, { Name = "Coin", ZIndex = 2 }), function()
		return 78, 54, 14, 14
	end)
	local coins, wins = line("Coins", C.Gold, 98, 53, nil, 14), line("Wins", C.Paper, 152, 28, nil, 14)
	-- friends
	local party = P:Button(P.F, "Btn_PARTY", nil, C.Coal, right(82, 52), function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Party")
		end
	end)
	P:Put(Kit.icon(party, "Select", C.Gold, { Name = "Icon", ZIndex = 2 }), function()
		return 14, 12, 28, 28
	end)
	local head = P:Text(party, { Name = "Head", Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 2 }, 14, function(W, H)
		return 52, 0, W - 58, H
	end)
	-- the bout, and the news under it
	local ring = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1 }, P.F)
	P:Put(ring, function(W, H)
		return W - SIDE - 6, 146, SIDE, H - 146 - 74
	end)
	local bout = MenuFight.new(ring, { Plain = true })
	local news = Kit.make("Frame", { Name = "News", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2 }, P.F)
	P:Put(news, function(W, H)
		return W - SIDE - 6, H - 70, SIDE, 64
	end)
	local tag = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Red }, news)
	P:Put(tag, function(_, H)
		return 0, 0, 5, H
	end)
	local says = P:Text(news, { Name = "Line", Text = "", Face = "clean", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, 19, function(W, H)
		return 12, 0, W - 14, H
	end)

	local tick, newsAt = 0, 0
	function P.Show()
		newsAt, tick = 0, 0
	end
	function P.Step(now)
		Kit.MenuShake = nil
		if now >= newsAt then
			newsAt = now + MainMenu.NewsEvery
			screen:NextNews()
			says.Text = (screen.NewsText.Text .. " " .. screen.NewsPay.Text):gsub("%s%s+", " "):gsub("%s+$", "")
			news.Visible = says.Text ~= ""
			tag.BackgroundColor3 = screen.NewsTagPlate.BackgroundColor3
		end
		if now >= tick then
			tick = now + 0.5
			screen:RefreshCard()
			if face.Fighter ~= (router.Chosen or 1) then
				FighterArt.Set(face, router.Chosen or 1)
			end
			who.RichText = screen.CardName.RichText -- (the [OG] tag: narrower letters, so a long name keeps its room)
			Kit.setFace(who, who.RichText and "clean" or "pixel")
			P:Resize(who, who.RichText and 15 or 14)
			who.Text, level.Text = screen.CardName.Text, screen.CardLevel.Text
			coins.Text, wins.Text = screen.CardCoins.Text, (screen.CardWins.Text:gsub("%s*WINS?", "W"))
			xp.Size = screen.CardXp.Size
			head.Text = screen.Snap and screen.PartyHead.Text .. " " .. screen.PartyCount.Text or "PLAY WITH FRIENDS"
		end
		bout:Step(now)
		if not Kit.StillMenus then
			Logo.Step(logo, now)
		end
	end
end

Mobile.Register("Main", build)
return build
