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

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {} }
	-- darken the left so the type reads over the scenery
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(0.62, 1), BackgroundTransparency = 0 }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, shade)

	-- LOGO
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromScale(0.045, 0.06), Size = UDim2.fromScale(0.44, 0.25) }, stage)
	for i = 0, 2 do -- stepped red slash behind the word, built from hard blocks
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.02 + i * 0.05, 0.56 - i * 0.07), Size = UDim2.fromScale(0.86, 0.07) }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.5, 0.2) })
	Kit.text(logo, { Name = "Shadow", Text = "DUELS", TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.018, 0.25), Size = UDim2.fromScale(1, 0.5) })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.21), Size = UDim2.fromScale(1, 0.5) })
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
	Kit.text(logo, { Name = "Tag", Text = "PIXEL FIGHTING  1 VS 1", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.82), Size = UDim2.fromScale(0.62, 0.1) })
	self.Logo = logo

	-- NAVIGATION
	local nav = Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.37), Size = UDim2.fromScale(0.4, 0.52) }, stage)
	for i, o in ipairs(MainMenu.Options) do
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0, (i - 1) / #MainMenu.Options), Size = UDim2.fromScale(1, 0.9 / #MainMenu.Options) }, nav)
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Blue, BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.88), Size = UDim2.fromScale(0, 0.08) }, row)
		local arrow = Kit.icon(row, "Arrow", C.Gold, { Name = "Arrow", Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(0.06, 0.56), Visible = false })
		local body = Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0), Size = UDim2.fromScale(0.92, 1) }, row)
		local col = o.Locked and C.Dim or C.Paper
		local icon = Kit.icon(body, o.Icon, col, { Position = UDim2.fromScale(0, 0.2), Size = UDim2.fromScale(0.08, 0.6) })
		local label = Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.13, i == 1 and 0.12 or 0.22), Size = UDim2.fromScale(0.85, i == 1 and 0.72 or 0.52) })
		if o.Locked then
			Kit.icon(body, "Lock", C.Dim, { Name = "LockMark", Position = UDim2.fromScale(0.13 + 0.055 * #o.Label * (0.52 / 0.6) * 0.9, 0.3), Size = UDim2.fromScale(0.05, 0.4) })
		end
		local item = { Row = row, Bar = bar, Arrow = arrow, Body = body, Icon = icon, Label = label, Opt = o }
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
	Kit.text(stage, { Name = "Hint", Text = "W S / ARROWS  CHOOSE     ENTER  OK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.92), Size = UDim2.fromScale(0.36, 0.025) })

	-- SHOWCASE: an exhibition bout on the arena floor behind the menu: two fighters really fighting with their
	-- own animations (MenuFight). A new random pair every bout; after you pick, the next bout stars your fighter.
	-- It sits in a framed card (a broadcast panel) so it reads as one thing over the arena behind it.
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, ClipsDescendants = true, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.965, 0.53), Size = UDim2.fromScale(0.45, 0.7) }, stage)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 3, Transparency = 0.35 }, show)
	Kit.make("Frame", { Name = "TopRule", BackgroundColor3 = C.Red, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0.012) }, show)
	Kit.text(show, { Name = "BoutTag", Text = "EXHIBITION BOUT", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.045), Size = UDim2.fromScale(0.6, 0.05) })
	self.Live = Kit.text(show, { Name = "Live", Text = "LIVE", TextColor3 = C.Paper, BackgroundColor3 = C.Red, BackgroundTransparency = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.95, 0.04), Size = UDim2.fromScale(0.13, 0.06) })
	Kit.make("Frame", { Name = "Floor", BackgroundColor3 = C.Plum, BorderSizePixel = 0, Position = UDim2.fromScale(0.03, 0.83), Size = UDim2.fromScale(0.94, 0.008) }, show)
	self.Bout = MenuFight.new(show)
	-- the fight itself fills the middle of the card, under its health bars and odds
	self.Bout.Frame.Position = UDim2.fromScale(0.11, 0.27)
	self.Bout.Frame.Size = UDim2.fromScale(0.78, 0.56)
	local plate = Kit.panel(show, { Name = "Plate", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.965), Size = UDim2.fromScale(0.86, 0.1), ZIndex = 6 })
	self.PlateName = Kit.text(plate, { Name = "PlateName", Text = "", ZIndex = 7, Position = UDim2.fromScale(0.05, 0.2), Size = UDim2.fromScale(0.9, 0.6) })
	self.Bout.OnStart = function(a, b)
		local ra, rb = DuelConfig.Roster[a], DuelConfig.Roster[b]
		self.PlateName.Text = ra.Name .. "   VS   " .. rb.Name
	end
	self.Bout.OnStart(self.Bout.A, self.Bout.B, self.Bout.Odds)

	function self:SetFighter(n)
		if self.Shown ~= n then
			self.Shown = n
			self.Bout:Start(n) -- your fighter steps into the next bout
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
			if on then
				Kit.anim(0.14, function(t)
					it.Body.Position = UDim2.fromScale(0.08 + 0.03 * t, 0)
					it.Arrow.Position = UDim2.fromScale(-0.03 + 0.03 * t, 0.22)
					it.Icon.Position = UDim2.fromScale(0, 0.2 - 0.08 * math.sin(t * math.pi))
					it.Bar.BackgroundTransparency = 0
					it.Bar.Size = UDim2.fromScale(0.9 * t, 0.08)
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

	function self:Step(now)
		self.Shine.Offset = Vector2.new(((now * 0.35) % 1.6) - 0.8, 0) -- the shine sweeps, then rests off the word
		self.Bout:Step(now)
		self.Live.BackgroundTransparency = (math.floor(now * 1.5) % 2 == 0) and 0 or 0.6 -- the LIVE tag blinks
		-- the logo breathes by one step every couple of seconds
		local bob = (math.floor(now * 1.2) % 2) * 0.006
		self.Logo.Position = UDim2.fromScale(0.045, 0.06 + bob)
	end

	return self
end

return MainMenu
