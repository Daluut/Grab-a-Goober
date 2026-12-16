--[[
	NAVIGATION  (ModuleScript: StarterPlayerScripts.UI.Navigation)
	The horizontal main bar across the top of every menu screen:
	  logo (top-left)  |  HOME CHARACTER INVENTORY ABILITIES RACES MULTIPLAYER RAIDS PVP STORY SETTINGS  |  wallet + PLAY

	Each tab is a pixel icon over a pixel label. States:
	  inactive  dimmed (CanvasGroup)        hover   brightens, lifts 2px, a dim underline shows
	  pressed   drops 2px + click sound     selected  full brightness, cyan label, the shared selector bar slides under it
	Controller: LB / RB step through the sections, every tab is Selectable for D-pad focus.
	Touch: the same row; labels shrink to fit (TextScaled with a cap) so ten tabs always fit.

	local nav = Navigation.Build(ctx, parent, {
		Sections = { { "HOME", "Home", "Home" }, ... },   -- label, screen, icon
		OnSelect = function(screen) end, OnPlay = function() end, OnShop = function() end,
		Register = function(id, inst) end,                -- tutorial targets: "NavBar", "Nav:<LABEL>", "Nav:PLAY", "Nav:SHOP"
	})
	nav:Select(screen)   nav:SetBadge(screen, n)   nav:SetWallet(gold, gems)   nav:SetPlayLocked(on)
	nav.Frame            nav:Height() -> design px from the top of the screen to the bar's bottom edge
]]
local UIS = game:GetService("UserInputService")
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Icons = require(script.Parent:WaitForChild("Icons"))

local new = Kit.new
local C = Theme.C
local Navigation = {}

local ROW = 84 -- the bar's own height (below Roblox's top buttons)
local LOGO_W = 252
local RIGHT_W = 372
local DIM = 0.5 -- inactive tab transparency
local HOVER = 0.15

local function pixelText(props)
	local l = Kit.Label(props)
	l.TextStrokeTransparency = 1
	Theme.Heading(l)
	return l
end

-- a label with a hard 2px drop shadow (pixel style, no blurred stroke)
local function shadowText(parent, props, shadowColor)
	local holder = new("Frame", { Name = props.Name or "Text", BackgroundTransparency = 1, Position = props.Position, Size = props.Size, AnchorPoint = props.AnchorPoint, ZIndex = props.ZIndex, Parent = parent })
	local base = { Text = props.Text, TextSize = props.TextSize, TextXAlignment = props.TextXAlignment, TextWrapped = false, ZIndex = props.ZIndex, Size = UDim2.fromScale(1, 1) }
	local sh = pixelText(table.clone(base))
	sh.Name = "Shadow"
	sh.Position = UDim2.fromOffset(2, 2)
	sh.TextColor3 = shadowColor or C.Shadow
	sh.Parent = holder
	local fg = pixelText(table.clone(base))
	fg.Name = "Face"
	fg.TextColor3 = props.TextColor3 or C.Text
	fg.ZIndex = (props.ZIndex or 1) + 1
	fg.Parent = holder
	return holder, fg, sh
end

-- the game's mark: a pixel rift diamond (no image needed)
local function emblem(parent, z)
	local e = new("Frame", { Name = "Emblem", BackgroundTransparency = 1, Size = UDim2.fromOffset(52, 52), ZIndex = z, Parent = parent })
	local rows = { -- 13x13 at 4px; o outline, c cyan, b blue, p purple, w white
		"......o......",
		".....oco.....",
		"....occbo....",
		"...occwbbo...",
		"..occwwbbbo..",
		".occbwbpbbbo.",
		"occbbwppbbppo",
		".obbbpwpbppo.",
		"..obbppwppo..",
		"...obbpppo...",
		"....obppo....",
		".....opo.....",
		"......o......",
	}
	local pal = { o = C.Line, c = C.Cyan, b = C.Blue, p = C.Purple, w = C.Text }
	for y, row in ipairs(rows) do
		for x = 1, #row do
			local col = pal[row:sub(x, x)]
			if col then
				new("Frame", { BorderSizePixel = 0, BackgroundColor3 = col, Position = UDim2.fromOffset((x - 1) * 4, (y - 1) * 4), Size = UDim2.fromOffset(4, 4), ZIndex = z, Parent = e })
			end
		end
	end
	return e
end

function Navigation.Build(ctx, parent, opts)
	local nav = { Tabs = {} }
	local sections = opts.Sections
	local register = opts.Register or function() end
	local z = 20
	local safeTop = 0

	local frame = new("Frame", { Name = "NavBar", BackgroundColor3 = C.Bg, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW), ZIndex = z, Parent = parent })
	nav.Frame = frame
	register("NavBar", frame)
	-- pixel edges: a dark line, then a navy rim, then a row of dither squares fading into the scene
	new("Frame", { Name = "EdgeLine", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Frame, ZIndex = z + 1, Parent = frame })
	new("Frame", { Name = "EdgeDark", BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Line, ZIndex = z + 1, Parent = frame })
	new("Frame", { Name = "TopLine", BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Panel2, ZIndex = z + 1, Parent = frame })
	local dither = new("Frame", { Name = "Dither", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, 2), Size = UDim2.new(1, 0, 0, 8), ZIndex = z, Parent = frame })
	for i = 0, 95 do
		local even = i % 2 == 0
		new("Frame", { BorderSizePixel = 0, BackgroundColor3 = C.Bg, Position = UDim2.new(i / 96, 0, 0, even and 0 or 4), Size = UDim2.fromOffset(4, 4), ZIndex = z, Parent = dither })
	end

	-- LOGO
	local logo = new("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(0, LOGO_W - 22, 1, 0), ZIndex = z + 1, Parent = frame })
	local mark = emblem(logo, z + 2)
	mark.AnchorPoint = Vector2.new(0, 0.5)
	mark.Position = UDim2.new(0, 0, 0.5, 0)
	shadowText(logo, { Name = "Title", Text = "RIFT", TextSize = 24, TextColor3 = C.Cyan, Position = UDim2.fromOffset(64, 16), Size = UDim2.fromOffset(160, 28), ZIndex = z + 2 }, C.Shadow)
	shadowText(logo, { Name = "Subtitle", Text = "ASCENSION", TextSize = 12, TextColor3 = C.Gold, Position = UDim2.fromOffset(66, 50), Size = UDim2.fromOffset(160, 16), ZIndex = z + 2 }, C.Line)
	new("Frame", { Name = "Divider", BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0, 2, 0, 52), BackgroundColor3 = C.Frame, ZIndex = z + 1, Parent = logo })

	-- TABS
	local strip = new("Frame", { Name = "TabStrip", BackgroundTransparency = 1, Position = UDim2.fromOffset(LOGO_W + 8, 0), Size = UDim2.new(1, -(LOGO_W + 8 + RIGHT_W), 1, 0), ZIndex = z + 1, Parent = frame })
	local row = new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = strip })
	Kit.List(row, 0, true)
	local n = #sections
	-- the shared selector: a cyan bar with a pixel notch that slides between tabs
	local selector = new("Frame", { Name = "Selector", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, 0), Size = UDim2.new(1 / n, -20, 0, 4), BackgroundColor3 = C.Cyan, Visible = false, ZIndex = z + 4, Parent = strip })
	new("Frame", { Name = "Notch", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(12, 4), BackgroundColor3 = C.Cyan, ZIndex = z + 4, Parent = selector })
	new("Frame", { Name = "Notch2", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = C.Cyan, ZIndex = z + 4, Parent = selector })
	local selected

	local function makeTab(i, s)
		local label, screen, iconName = s[1], s[2], s[3]
		local tab = {}
		local btn = new("TextButton", { Name = "Nav_" .. label, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Panel, BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = true, LayoutOrder = i, Size = UDim2.new(1 / n, 0, 1, 0), ZIndex = z + 2, Parent = row })
		local group = new("CanvasGroup", { Name = "Body", BackgroundTransparency = 1, GroupTransparency = DIM, Size = UDim2.fromScale(1, 1), ZIndex = z + 2, Parent = btn })
		local icon = Icons.Draw(group, iconName, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(36, 36), ZIndex = z + 3 })
		local text = pixelText({ Name = "Label", Text = label, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.new(1, -8, 0, 12), TextSize = 10, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, TextScaled = true, ZIndex = z + 3, Parent = group })
		new("UITextSizeConstraint", { MaxTextSize = 10, MinTextSize = 6, Parent = text })
		local hoverLine = new("Frame", { Name = "HoverLine", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -20, 0, 4), BackgroundColor3 = C.Frame, Visible = false, ZIndex = z + 3, Parent = btn })
		local badge = new("Frame", { Name = "Badge", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 22, 0, 14), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.Red, Visible = false, ZIndex = z + 5, Parent = btn })
		Kit.Stroke(badge, C.Line, 2)
		local badgeText = pixelText({ Name = "Count", Text = "", Size = UDim2.fromScale(1, 1), TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = z + 6, Parent = badge })
		tab.Instance, tab.Screen, tab.Index = btn, screen, i
		local hovered, isSel = false, false
		local function paint()
			group.GroupTransparency = isSel and 0 or (hovered and HOVER or DIM)
			text.TextColor3 = isSel and C.Cyan or (hovered and C.Text or C.Sub)
			hoverLine.Visible = hovered and not isSel
			group.Position = UDim2.fromOffset(0, (hovered and not isSel) and -2 or 0)
			btn.BackgroundTransparency = isSel and 0.55 or 1
		end
		function tab:SetSelected(on)
			isSel = on == true
			paint()
		end
		function tab:SetBadge(v)
			badge.Visible = v ~= nil and v ~= false and v ~= 0
			badgeText.Text = (type(v) == "number" and v > 1) and tostring(math.min(v, 9)) or ""
		end
		btn.MouseEnter:Connect(function()
			hovered = true
			ctx.Audio.Play("Hover", 0.15)
			paint()
		end)
		btn.MouseLeave:Connect(function()
			hovered = false
			paint()
		end)
		btn.SelectionGained:Connect(function()
			hovered = true
			paint()
		end)
		btn.SelectionLost:Connect(function()
			hovered = false
			paint()
		end)
		btn.MouseButton1Down:Connect(function()
			group.Position = UDim2.fromOffset(0, 2)
		end)
		btn.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.5)
			group.Position = UDim2.fromOffset(0, 2)
			task.delay(0.08, paint)
			if opts.OnSelect then
				opts.OnSelect(screen)
			end
		end)
		paint()
		nav.Tabs[screen] = tab
		register("Nav:" .. label, btn)
		return tab
	end
	local order = {}
	for i, s in ipairs(sections) do
		order[i] = makeTab(i, s)
	end

	-- WALLET + PLAY (right)
	local right = new("Frame", { Name = "Right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.new(0, RIGHT_W - 18, 1, 0), ZIndex = z + 1, Parent = frame })
	new("Frame", { Name = "Divider", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 2, 0, 52), BackgroundColor3 = C.Frame, ZIndex = z + 1, Parent = right })
	local wallet = new("Frame", { Name = "Currency", BackgroundColor3 = C.Inset, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(176, 60), ZIndex = z + 2, Parent = right })
	Kit.Stroke(wallet, C.Line, 2)
	register("Currency", wallet)
	Icons.Draw(wallet, "Gold", { Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(24, 24), ZIndex = z + 3 })
	local goldLabel = pixelText({ Name = "Gold", Text = "0", Position = UDim2.fromOffset(40, 9), Size = UDim2.fromOffset(100, 16), TextSize = 12, TextColor3 = C.Gold, TextWrapped = false, ZIndex = z + 3, Parent = wallet })
	Icons.Draw(wallet, "Gem", { Position = UDim2.fromOffset(8, 31), Size = UDim2.fromOffset(24, 24), ZIndex = z + 3 })
	local gemLabel = pixelText({ Name = "Gems", Text = "0", Position = UDim2.fromOffset(40, 35), Size = UDim2.fromOffset(100, 16), TextSize = 12, TextColor3 = C.Cyan, TextWrapped = false, ZIndex = z + 3, Parent = wallet })
	local plus = new("Frame", { Name = "Plus", BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.Green, ZIndex = z + 3, Parent = wallet })
	Kit.Stroke(plus, C.Line, 2)
	pixelText({ Text = "+", Size = UDim2.fromScale(1, 1), TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = z + 4, Parent = plus })
	local shopBtn = new("TextButton", { Name = "Btn_Shop", Text = "", BackgroundTransparency = 1, Selectable = true, Size = UDim2.fromScale(1, 1), ZIndex = z + 5, Parent = wallet })
	shopBtn.Activated:Connect(function()
		ctx.Audio.Play("Click", 0.5)
		if opts.OnShop then
			opts.OnShop()
		end
	end)
	register("Nav:SHOP", shopBtn)
	Kit.Tooltip(wallet, function()
		return "<b>SHOP</b> - click to open.\n<b>GOLD</b> - earned from fights, quests and daily rewards.\n<b>RIFT GEMS</b> - earned from daily streaks, the tutorial and raids. Never needed to win."
	end)
	local play = Kit.Button({ Parent = right, Name = "Btn_Play", Text = "Play", Icon = "Play", IconSize = 24, Style = "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(140, 56), TextSize = Theme.T.Small, ZIndex = z + 2, OnClick = function()
		if opts.OnPlay then
			opts.OnPlay()
		end
	end })
	register("Nav:PLAY", play.Instance)

	-- placement under Roblox's own top bar (SafeTop is set by Kit.AutoScale on the ScreenGui)
	local gui = parent:FindFirstAncestorWhichIsA("ScreenGui")
	local function place()
		local st = gui and gui:GetAttribute("SafeTop")
		safeTop = math.max(0, (type(st) == "number" and st or 0) - 12)
		frame.Position = UDim2.fromOffset(0, safeTop)
	end
	if gui then
		gui:GetAttributeChangedSignal("SafeTop"):Connect(function()
			place()
			if nav.OnResize then
				nav.OnResize(nav:Height())
			end
		end)
	end
	place()

	function nav:Height()
		return safeTop + ROW
	end
	function nav:Select(screen)
		local t = nav.Tabs[screen]
		for _, other in pairs(nav.Tabs) do
			other:SetSelected(other == t)
		end
		selector.Visible = t ~= nil
		if not t then
			selected = nil
			return
		end
		local goal = UDim2.new((t.Index - 1) / n, 10, 1, 0)
		if selected then
			Kit.Tween(selector, 0.16, { Position = goal })
		else
			selector.Position = goal
		end
		selected = t
	end
	function nav:SetBadge(screen, v)
		local t = nav.Tabs[screen]
		if t then
			t:SetBadge(v)
		end
	end
	function nav:SetWallet(gold, gems)
		goldLabel.Text = Kit.Fmt(gold or 0)
		gemLabel.Text = Kit.Fmt(gems or 0)
	end
	function nav:SetPlayLocked(on)
		play:SetDisabled(on, "Locked")
	end
	-- controller: LB / RB step through the sections while the bar is showing
	UIS.InputBegan:Connect(function(input)
		if not (frame.Visible and gui and gui.Enabled and selected) then
			return
		end
		local step = (input.KeyCode == Enum.KeyCode.ButtonL1 and -1) or (input.KeyCode == Enum.KeyCode.ButtonR1 and 1) or nil
		if step and opts.OnSelect then
			local i = ((selected.Index - 1 + step) % n) + 1
			opts.OnSelect(order[i].Screen)
		end
	end)
	return nav
end

return Navigation
