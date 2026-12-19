--[[
	MAIN MENU  (StarterPlayerScripts.Duels.MainMenu)   - MainMenuController + MainMenuAnimations
	Drawn over the live Lantern Shrine arena (sky, shrine and platform layers at different depths; the menu
	pans the camera slowly so they slide past each other in real parallax, with the clouds, fog, petals,
	embers and lantern flicker already animating).
	  upper left   the ANIME DUELS logo: layered pixel type, a shine that sweeps across, a red slash accent
	  left         PLAY / CHARACTERS / TRAINING / SETTINGS / CREDITS with pixel icons; the highlighted
	               option slides right, its arrow slides in and its icon hops; a blip plays
	  right        a live exhibition bout (MenuFight): two fighters really fight (chains, launchers, air
	               combos, abilities, ultimates, guards, dodges) with random odds that decide who usually
	               wins; K.O., victory pose, then a new pair. Your pick stars in the next bout
	TRAINING: pick a fighter, then spar with a CPU partner in the arena.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MainMenu = {}
local C = Kit.C

MainMenu.Options = {
	{ Id = "Play", Label = "PLAY", Icon = "Fight" },
	{ Id = "Select", Label = "CHARACTERS", Icon = "Select" },
	{ Id = "Train", Label = "TRAINING", Icon = "Train" },
	{ Id = "Tutorial", Label = "TUTORIAL", Icon = "Tutorial" },
	{ Id = "Progress", Label = "PROGRESS", Icon = "Medal" },
	{ Id = "Profile", Label = "PROFILE", Icon = "Profile" },
	{ Id = "Shop", Label = "SHOP", Icon = "Shop" },
	{ Id = "Settings", Label = "SETTINGS", Icon = "Gear" },
	{ Id = "Credits", Label = "CREDITS", Icon = "Credits" },
}

local GROUPS = { 4, 3, 2 } -- PLAY..TUTORIAL / PROGRESS..SHOP / SETTINGS..CREDITS
local ROW_H, GAP = 0.088, 0.05

local function rowY(i)
	local y, k = 0, 0
	for g, n in ipairs(GROUPS) do
		for _ = 1, n do
			k += 1
			if k == i then
				return y
			end
			y += ROW_H
		end
		y += GAP
	end
	return y
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {}, Enter = true }
	-- darken the left so the type reads over the scenery, and fade the top and bottom edges
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(0.58, 1), BackgroundTransparency = 0 }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	for _, edge in ipairs({ { "TopFade", 0, 90 }, { "BottomFade", 0.86, -90 } }) do
		local f = Kit.make("Frame", { Name = edge[1], BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0, edge[2]), Size = UDim2.fromScale(1, 0.14) }, stage)
		Kit.make("UIGradient", { Rotation = edge[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, f)
	end
	-- embers drifting up behind the menu
	local embers = Kit.make("Frame", { Name = "Embers", BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.42, 0.85) }, stage)
	self.Embers = Kit.aura(embers, C.Gold, 16)

	-- LOGO
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.07), Size = UDim2.fromScale(0.34, 0.2) }, stage)
	for i = 0, 2 do -- stepped red slash behind the word, built from hard blocks
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = i == 0 and C.Red or Color3.fromRGB(150, 36, 48), Position = UDim2.fromScale(0.05 + i * 0.06, 0.6 - i * 0.06), Size = UDim2.fromScale(0.82 - i * 0.1, 0.06) }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.5, 0.2) })
	Kit.text(logo, { Name = "Shadow", Text = "DUELS", TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.27), Size = UDim2.fromScale(1, 0.48) })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.23), Size = UDim2.fromScale(1, 0.48) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, title)
	self.Shine = Kit.make("UIGradient", {
		Name = "Shine",
		Rotation = 20,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.Gold),
			ColorSequenceKeypoint.new(0.42, C.Gold),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 0.92)),
			ColorSequenceKeypoint.new(0.58, C.Gold),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 130, 50)),
		}),
	}, title)
	Kit.text(logo, { Name = "Tag", Text = "PIXEL FIGHTING  1 VS 1", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.84), Size = UDim2.fromScale(0.6, 0.09) })
	self.Logo = logo

	-- NAVIGATION: three groups split by thin rules; the highlighted row gets a lit plate with a gold edge
	local nav = Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.35), Size = UDim2.fromScale(0.3, 0.54) }, stage)
	self.Nav = nav
	local k = 0
	for g = 1, #GROUPS - 1 do
		k += GROUPS[g]
		Kit.make("Frame", { Name = "Sep" .. g, BackgroundColor3 = C.Dim, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0.07, rowY(k + 1) - GAP / 2 - 0.002), Size = UDim2.fromScale(0.55, 0.004) }, nav)
	end
	for i, o in ipairs(MainMenu.Options) do
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0, rowY(i)), Size = UDim2.fromScale(1, ROW_H * 0.92) }, nav)
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Cyan, BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, row)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.7, 0.92), NumberSequenceKeypoint.new(1, 1) }) }, bar)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.014, 1) }, row)
		local sweep = Kit.make("Frame", { Name = "Sweep", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, Position = UDim2.fromScale(-0.2, 0), Size = UDim2.fromScale(0.05, 1) }, bar)
		local arrow = Kit.icon(row, "Arrow", C.Gold, { Name = "Arrow", Position = UDim2.fromScale(0.03, 0.25), Size = UDim2.fromScale(0.05, 0.5), Visible = false })
		local body = Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0), Size = UDim2.fromScale(0.92, 1) }, row)
		local col = o.Locked and C.Dim or C.Paper
		local icon = Kit.icon(body, o.Icon, col, { Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(0.075, 0.56) })
		local big = i == 1
		local label = Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.12, big and 0.12 or 0.24), Size = UDim2.fromScale(0.85, big and 0.76 or 0.52) })
		if o.Locked then
			Kit.icon(body, "Lock", C.Dim, { Name = "LockMark", Position = UDim2.fromScale(0.12 + 0.055 * #o.Label * (0.52 / 0.6) * 0.9, 0.3), Size = UDim2.fromScale(0.05, 0.4) })
		end
		local item = { Row = row, Bar = bar, Edge = edge, Sweep = sweep, Arrow = arrow, Body = body, Icon = icon, Label = label, Opt = o, Y = rowY(i) }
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

	-- YOUR MAIN: a small card at the top right (face, your name, the fighter you play); click it to change
	local card = Kit.make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.15, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.95, 0.07), Size = UDim2.fromScale(0.22, 0.1) }, stage)
	Kit.make("UIStroke", { Name = "Ring", Color = C.Ink, Thickness = 3 }, card)
	self.CardEdge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Cyan, Size = UDim2.fromScale(0.02, 1) }, card)
	local faceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.23, 0.8) }, card)
	self.Face = FighterArt.Sprite(faceBox, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
	local lp = game:GetService("Players").LocalPlayer
	self.CardName = Kit.text(card, { Name = "Player", Text = string.upper(lp and lp.DisplayName or "PLAYER"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.33, 0.16), Size = UDim2.fromScale(0.62, 0.3) })
	self.CardMain = Kit.text(card, { Name = "Main", Text = "", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.33, 0.56), Size = UDim2.fromScale(0.62, 0.24) })
	card.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Select", "choose")
		end
	end)
	self.Card = card

	-- footer: key chips
	local hint = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.925), Size = UDim2.fromScale(0.5, 0.032) }, stage)
	local x = 0
	for _, pair in ipairs({ { "W S", "CHOOSE" }, { "ENTER", "OK" } }) do
		local w = 0.03 + #pair[1] * 0.018
		local chip = Kit.make("Frame", { Name = "Key_" .. pair[1]:gsub("%W", ""), BackgroundColor3 = C.Coal, Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(w, 1) }, hint)
		Kit.make("UIStroke", { Color = C.Dim, Thickness = 2 }, chip)
		Kit.text(chip, { Name = "Label", Text = pair[1], TextColor3 = C.Paper, Position = UDim2.fromScale(0.1, 0.2), Size = UDim2.fromScale(0.8, 0.6) })
		Kit.text(hint, { Name = "Do_" .. pair[2], Text = pair[2], TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + w + 0.015, 0.2), Size = UDim2.fromScale(0.15, 0.6) })
		x += w + 0.2
	end

	-- SHOWCASE: two random fighters really fighting on the arena floor behind the menu, with their own
	-- animations (MenuFight). No card, no health bars, no odds: just the fight. A new random pair every bout.
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.80), Size = UDim2.fromScale(0.52, 0.46) }, stage)
	self.Bout = MenuFight.new(show, { Plain = true })

	function self:SetFighter(n)
		self.Shown = n -- (the bout stays random)
		local f = DuelConfig.Roster[n or 1]
		if f then
			FighterArt.Set(self.Face, n)
			self.CardMain.Text = "MAIN  " .. f.Name
			self.CardMain.TextColor3 = f.Accent or C.Cyan
			self.CardEdge.BackgroundColor3 = f.Accent or C.Cyan
		end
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
			local base = it.Opt.Locked and C.Dim or C.Paper
			it.Label.TextColor3 = on and (it.Opt.Locked and C.Paper or C.Gold) or base
			Kit.tint(it.Icon, on and (it.Opt.Locked and C.Paper or C.Cyan) or base)
			it.Arrow.Visible = on
			it.Edge.Visible = on
			if on then
				it.SweepT = nil
				Kit.anim(0.16, function(t)
					it.Body.Position = UDim2.fromScale(0.08 + 0.04 * t, 0)
					it.Arrow.Position = UDim2.fromScale(0.0 + 0.03 * t, 0.25)
					it.Icon.Position = UDim2.fromScale(0, 0.22 - 0.1 * math.sin(t * math.pi))
					it.Bar.BackgroundTransparency = 1 - t
					it.Bar.Size = UDim2.fromScale(0.4 + 0.6 * t, 1)
					it.Edge.Size = UDim2.fromScale(0.014, t)
					it.Edge.Position = UDim2.fromScale(0, 0.5 - 0.5 * t)
				end)
			else
				it.Body.Position = UDim2.fromScale(0.08, 0)
				it.Bar.BackgroundTransparency = 1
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
			local it = self.Items[self.Cursor]
			Kit.anim(0.25, function(t)
				it.Body.Position = UDim2.fromScale(0.11 + 0.012 * math.sin(t * 30) * (1 - t), 0)
			end)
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

	-- ENTRANCE: the logo slides in, then the rows follow one after another, then the card drops in.
	-- AMBIENT: the logo shine sweeps and rests, embers drift up, a light glint crosses the lit row.
	function self:Step(now)
		if self.Enter then
			self.Enter = false
			self.T0 = Kit.ReduceMotion and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		local lt = ease(e / 0.45)
		local bob = (math.floor(now * 1.2) % 2) * 0.005 -- the logo breathes by one step
		self.Logo.Position = UDim2.fromScale(0.05 - 0.08 * (1 - lt), (self.CompactShown and 0.13 or 0.07) + bob)
		self.Logo.Visible = e >= 0
		for i, it in ipairs(self.Items) do
			local rt = ease((e - 0.12 - i * 0.04) / 0.3)
			it.Row.Position = UDim2.fromScale(-0.35 * (1 - rt), it.Y)
		end
		local ct = ease((e - 0.35) / 0.35)
		self.Card.Position = UDim2.fromScale(0.95, 0.07 - 0.15 * (1 - ct))
		self.Shine.Offset = Vector2.new(((now * 0.35) % 1.6) - 0.8, 0) -- the shine sweeps, then rests off the word
		self.Embers:Step(now)
		local it = self.Items[self.Cursor]
		if it then
			it.SweepT = it.SweepT or now
			local p = ((now - it.SweepT) % 2.2) / 0.7 -- a glint every couple of seconds
			it.Sweep.Position = UDim2.fromScale(-0.1 + 1.2 * math.min(p, 1), 0)
			it.Sweep.Visible = p < 1
		end
		self.Bout:Step(now)
		self:Layout()
	end

	-- PHONE: the logo moves down out of Roblox's corner buttons and shrinks a little; the menu rows get
	-- bigger (easy to tap); key hints go when there is no keyboard
	function self:Layout()
		local compact = Kit.Compact()
		if compact == self.CompactShown then
			return
		end
		self.CompactShown = compact
		if compact then
			logo.Position, logo.Size = UDim2.fromScale(0.05, 0.13), UDim2.fromScale(0.27, 0.16)
			nav.Position, nav.Size = UDim2.fromScale(0.05, 0.31), UDim2.fromScale(0.4, 0.66)
		else
			logo.Position, logo.Size = UDim2.fromScale(0.05, 0.07), UDim2.fromScale(0.34, 0.2)
			nav.Position, nav.Size = UDim2.fromScale(0.05, 0.35), UDim2.fromScale(0.3, 0.54)
		end
		hint.Visible = not Kit.TouchOnly()
	end
	self:Layout()

	return self
end

return MainMenu
