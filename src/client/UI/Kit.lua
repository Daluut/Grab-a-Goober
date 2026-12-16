--[[
	UI KIT  (ModuleScript: StarterPlayerScripts.UI.Kit)
	Every screen is built from these pieces so the whole game shares one pixel look:
	  Kit.Panel      framed pixel panel with corner rivets (returns panel, body)
	  Kit.Ribbon     gold title plate on top of a panel
	  Kit.Button     solid block button with a darker lip: hover / press / selected / disabled / click
	  Kit.Tile       square icon tile with a label and a notification badge (nav bars, HUD rail)
	  Kit.Bar        progress bar (XP, HP, mastery ...)
	  Kit.Tabs       row of tab buttons
	  Kit.Scroll     scrolling list or grid that sizes itself
	  Kit.Tooltip    hover tooltip on any element
	  Kit.Toast      short message at the top of the screen
	  Kit.Modal      dimmed popup with a ribbon title and buttons (Kit.Confirm for yes / no)
	  Kit.Particles  drifting pixel particles (menus, roll reveal, auras)
	Kit.Init(overlayGui) must be called once with the ScreenGui used for popups.
]]
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local root = script.Parent.Parent
local Theme = require(script.Parent:WaitForChild("Theme"))
local Icons = require(script.Parent:WaitForChild("Icons"))
local Audio = require(root:WaitForChild("Core"):WaitForChild("Audio"))

local C, F, T = Theme.C, Theme.F, Theme.T
local Kit = {}
Kit.Theme = Theme

----------------------------------------------------------------
-- basics
----------------------------------------------------------------
function Kit.new(class, props, children)
	local o = Instance.new(class)
	if class == "Frame" or class == "TextLabel" or class == "TextButton" or class == "ImageLabel" or class == "ScrollingFrame" or class == "TextBox" or class == "CanvasGroup" then
		o.BorderSizePixel = 0
	end
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			o[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = o
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local new = Kit.new

function Kit.Tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- 1234567 -> "1,234,567"
function Kit.Fmt(n)
	n = math.floor(tonumber(n) or 0)
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (n < 0 and "-" or "") .. out
end

function Kit.Stroke(parent, color, thickness)
	return new("UIStroke", { Color = color or C.Line, Thickness = thickness or Theme.Border, LineJoinMode = Enum.LineJoinMode.Miter, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

function Kit.Padding(parent, px)
	return new("UIPadding", { PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px), Parent = parent })
end

function Kit.List(parent, px, horizontal, align)
	return new("UIListLayout", {
		Padding = UDim.new(0, px or 8), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left, Parent = parent,
	})
end

-- Text: pixel font with a dark drop outline, never scaled by default (sizes come from Theme.T)
function Kit.Label(props)
	local p = {
		BackgroundTransparency = 1, Font = F.Pixel, TextSize = T.Body, TextColor3 = C.Text, Text = "",
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextStrokeColor3 = C.Line, TextStrokeTransparency = 0.35, TextWrapped = true, Size = UDim2.new(1, 0, 0, 28),
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("TextLabel", p)
end

-- pixel corner brackets (an L in each corner) - the decorative mark on every frame
function Kit.Rivets(parent, color, size, inset)
	size, inset = size or 12, inset or 4
	local th = 2
	local z = (parent:IsA("GuiObject") and parent.ZIndex or 1) + 1
	for _, a in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local px, py = a[1] == 0 and inset or -inset, a[2] == 0 and inset or -inset
		new("Frame", { Name = "Rivet", AnchorPoint = Vector2.new(a[1], a[2]), Size = UDim2.fromOffset(size, th), Position = UDim2.new(a[1], px, a[2], py), BorderSizePixel = 0, BackgroundColor3 = color or C.Cyan, ZIndex = z, Parent = parent })
		new("Frame", { Name = "Rivet", AnchorPoint = Vector2.new(a[1], a[2]), Size = UDim2.fromOffset(th, size), Position = UDim2.new(a[1], px, a[2], py), BorderSizePixel = 0, BackgroundColor3 = color or C.Cyan, ZIndex = z, Parent = parent })
	end
end

--[[ Panel: outer frame colour, dark outline, inner body.
     opts: Parent, Size, Position, AnchorPoint, Frame (Color3, default gold), Color (body), Inset (px), Rivets (bool), Name
     returns panel, body ]]
function Kit.Panel(opts)
	local inset = opts.Inset or 2
	local panel = new("Frame", {
		Name = opts.Name or "Panel", Size = opts.Size or UDim2.fromOffset(400, 300), Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero, BackgroundColor3 = opts.Frame or C.Frame, ZIndex = opts.ZIndex or 1,
		Visible = opts.Visible ~= false, LayoutOrder = opts.LayoutOrder or 0, Parent = opts.Parent,
	})
	Kit.Stroke(panel, C.Line, 3)
	local body = new("Frame", {
		Name = "Body", Size = UDim2.new(1, -inset * 2, 1, -inset * 2), Position = UDim2.fromOffset(inset, inset),
		BackgroundColor3 = opts.Color or C.Panel, ZIndex = opts.ZIndex or 1, ClipsDescendants = opts.Clip == true, Parent = panel,
	})
	if inset > 0 then
		Kit.Stroke(body, C.Line, 2)
	end
	if opts.Rivets ~= false then
		Kit.Rivets(body, opts.RivetColor or Theme.Darker(C.Cyan, 0.75), 12, 5)
		-- 2 px lighter line along the top edge: light from above, the pixel-art way
		new("Frame", { Name = "TopLight", Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0, BackgroundColor3 = Theme.Lighter(opts.Color or C.Panel, 0.08), ZIndex = opts.ZIndex or 1, Parent = body })
	end
	return panel, body
end

-- Titled section: a panel with an icon + title strip. opts like Panel plus Title, Icon, TitleColor.
-- returns panel, content (the area under the title strip)
function Kit.Section(opts)
	local panel, body = Kit.Panel(opts)
	local z = opts.ZIndex or 1
	local strip = new("Frame", { Name = "TitleStrip", Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = opts.StripColor or C.Bg2, ZIndex = z, Parent = body })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.Line, ZIndex = z, Parent = strip })
	local x = 16
	if opts.Icon then
		Icons.Draw(strip, opts.Icon, { Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(30, 30), ZIndex = z })
		x = 54
	end
	local title = Kit.Label({ Name = "Title", Text = string.upper(opts.Title or ""), Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 12, 1, -3), TextSize = T.H3, TextColor3 = opts.TitleColor or C.Gold, TextWrapped = false, ZIndex = z, Parent = strip })
	local content = new("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), ZIndex = z, ClipsDescendants = opts.Clip == true, Parent = body })
	return panel, content, title
end

-- a plain dark well (slots, bars, insets)
function Kit.Well(props)
	local p = { BackgroundColor3 = C.Inset, Size = UDim2.fromOffset(100, 40) }
	for k, v in pairs(props) do
		p[k] = v
	end
	local f = new("Frame", p)
	Kit.Stroke(f, C.Line, 2)
	return f
end

-- gold title plate centred on the top edge of `parent`
function Kit.Ribbon(parent, text, width, color)
	local plate = new("Frame", {
		Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(width or 420, 58), BackgroundColor3 = color or C.Gold, ZIndex = 6, Parent = parent,
	})
	Kit.Stroke(plate, C.Line, 3)
	new("Frame", { Size = UDim2.new(1, 0, 0, 8), Position = UDim2.new(0, 0, 1, -8), BackgroundColor3 = Theme.Darker(color or C.Gold, 0.72), ZIndex = 6, Parent = plate })
	for _, side in ipairs({ 0, 1 }) do -- dark brackets on both ends
		new("Frame", { AnchorPoint = Vector2.new(side, 0.5), Position = UDim2.new(side, side == 0 and -18 or 18, 0.5, 0), Size = UDim2.fromOffset(18, 40), BackgroundColor3 = C.FrameD, ZIndex = 5, Parent = plate }, {
			new("UIStroke", { Color = C.Line, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter }),
		})
	end
	local label = Kit.Label({ Text = string.upper(text), Size = UDim2.new(1, 0, 1, -8), TextXAlignment = Enum.TextXAlignment.Center, TextSize = T.H2, TextColor3 = C.Text, TextStrokeTransparency = 0, ZIndex = 7, Parent = plate })
	return plate, label
end

----------------------------------------------------------------
-- BUTTON
----------------------------------------------------------------
local LIP = 6
--[[ opts: Parent, Text, Style ("Green" | "Gold" | "Blue" | "Red" | "Purple" | "Cyan" | "Dark"), Size, Position,
           AnchorPoint, Icon, TextSize, OnClick, Name, LayoutOrder, Disabled, DisabledText, ZIndex, Sound
     returns an object: .Instance (the TextButton), :SetText, :SetStyle, :SetDisabled, :SetSelected, :Click() ]]
function Kit.Button(opts)
	local btn = {}
	local style = opts.Style or "Blue"
	local z = opts.ZIndex or 2
	local inst = new("TextButton", {
		Name = opts.Name or ("Btn_" .. (opts.Text or "")), Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = opts.Size or UDim2.fromOffset(220, 60), Position = opts.Position or UDim2.new(), AnchorPoint = opts.AnchorPoint or Vector2.zero,
		LayoutOrder = opts.LayoutOrder or 0, ZIndex = z, Parent = opts.Parent,
	})
	local lip = new("Frame", { Name = "Lip", Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = inst })
	local outline = Kit.Stroke(lip, C.Line, 3)
	local face = new("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -LIP), ZIndex = z, Parent = lip })
	new("Frame", { Name = "Shine", Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.72, ZIndex = z, Parent = face })
	local holder = new("Frame", { Name = "Content", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z, Parent = face })
	local list = Kit.List(holder, 10, true, Enum.HorizontalAlignment.Center)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	local icon
	if opts.Icon then
		local s = opts.IconSize or 30
		icon = Icons.Draw(holder, opts.Icon, { Size = UDim2.fromOffset(s, s), LayoutOrder = 1, ZIndex = z })
	end
	local label = Kit.Label({
		Name = "Label", Text = string.upper(opts.Text or ""), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
		TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, TextSize = opts.TextSize or T.H3, TextStrokeTransparency = 0,
		LayoutOrder = 2, ZIndex = z, Parent = holder,
	})
	if opts.Text == nil or opts.Text == "" then
		label.Visible = false
	end
	btn.Instance, btn.Face, btn.Label, btn.Icon = inst, face, label, icon
	local disabled, selected, hovered, pressed = false, false, false, false
	local baseText = opts.Text or ""

	local function paint()
		local cols = Theme.Buttons[disabled and "Disabled" or style] or Theme.Buttons.Blue
		local faceC = cols[1]
		if not disabled and hovered then
			faceC = Theme.Lighter(faceC, 0.14)
		end
		face.BackgroundColor3 = faceC
		lip.BackgroundColor3 = cols[2]
		label.TextColor3 = disabled and C.Dim or C.Text
		face.Position = UDim2.fromOffset(0, (pressed and not disabled) and (LIP - 2) or 0)
		-- dark face, accent edge: the style's colour is the 2 px border (cyan when selected / focused)
		outline.Color = selected and C.Cyan or (disabled and C.Line or (Theme.ButtonEdge[style] or C.Frame))
		outline.Thickness = selected and 3 or 2
	end
	function btn:SetText(s)
		baseText = s
		label.Text = string.upper(s)
		label.Visible = s ~= ""
	end
	function btn:SetStyle(s)
		style = s
		paint()
	end
	function btn:SetDisabled(on, why)
		disabled = on == true
		label.Text = string.upper((disabled and why) or baseText)
		paint()
	end
	function btn:SetSelected(on)
		selected = on == true
		paint()
	end
	function btn:IsDisabled()
		return disabled
	end
	function btn:Click()
		if disabled then
			Audio.Play("Error", 0.4)
			return
		end
		Audio.Play(opts.Sound or "Click", 0.5)
		pressed = true
		paint()
		task.delay(0.09, function()
			pressed = false
			paint()
		end)
		if opts.OnClick then
			opts.OnClick(btn)
		end
	end
	inst.MouseEnter:Connect(function()
		hovered = true
		if not disabled then
			Audio.Play("Hover", 0.2)
		end
		paint()
	end)
	inst.MouseLeave:Connect(function()
		hovered, pressed = false, false
		paint()
	end)
	inst.MouseButton1Down:Connect(function()
		pressed = true
		paint()
	end)
	inst.MouseButton1Up:Connect(function()
		pressed = false
		paint()
	end)
	inst.Activated:Connect(function()
		btn:Click()
	end)
	if opts.Disabled then
		btn:SetDisabled(true, opts.DisabledText)
	end
	paint()
	return btn
end

-- small square close button (red X) for the top-right corner of panels
function Kit.CloseButton(parent, onClick)
	local b = Kit.Button({ Parent = parent, Name = "Btn_Close", Style = "Red", Icon = "Close", IconSize = 26, Size = UDim2.fromOffset(58, 58), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 14, 0, -14), ZIndex = 8, OnClick = onClick })
	return b
end

----------------------------------------------------------------
-- TILE (icon + label + red badge) for nav bars and the HUD rail
----------------------------------------------------------------
function Kit.Tile(opts)
	local tile = {}
	local z = opts.ZIndex or 2
	local inst = new("TextButton", {
		Name = opts.Name or ("Tile_" .. (opts.Text or "")), Text = "", AutoButtonColor = false, BackgroundColor3 = opts.Color or C.Panel,
		Size = opts.Size or UDim2.fromOffset(110, 100), LayoutOrder = opts.LayoutOrder or 0, ZIndex = z, Parent = opts.Parent,
	})
	local stroke = Kit.Stroke(inst, C.Line, 3)
	local under = new("Frame", { Name = "Underline", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.8, 0, 0, 5), BackgroundColor3 = C.Cyan, Visible = false, ZIndex = z, Parent = inst })
	local iconSize = opts.IconSize or 40
	local icon = Icons.Draw(inst, opts.Icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, opts.IconTop or 8), Size = UDim2.fromOffset(iconSize, iconSize), ZIndex = z })
	local label = Kit.Label({ Text = string.upper(opts.Text or ""), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -4, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextSize = opts.TextSize or T.Small, TextStrokeTransparency = 0, TextWrapped = false, ZIndex = z, Parent = inst })
	local badge = new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = C.Red, Visible = false, ZIndex = z + 2, Parent = inst })
	Kit.Stroke(badge, C.Line, 2)
	local badgeText = Kit.Label({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = T.Tiny, Text = "", TextStrokeTransparency = 0, ZIndex = z + 3, Parent = badge })
	tile.Instance, tile.Icon, tile.Label = inst, icon, label
	local selected, hovered = false, false
	local base = opts.Color or C.Panel
	local function paint()
		inst.BackgroundColor3 = selected and (opts.SelectedColor or C.Raised) or (hovered and Theme.Lighter(base, 0.08) or base)
		stroke.Color = selected and C.Frame or C.Line
		under.Visible = selected
		label.TextColor3 = selected and C.Text or C.Sub
	end
	local bob
	function tile:SetSelected(on)
		selected = on == true
		paint()
		if bob then
			bob:Disconnect()
			bob = nil
		end
		icon.Position = UDim2.new(0.5, 0, 0, opts.IconTop or 8)
		if selected then -- the selected section's icon bobs gently
			local t0 = os.clock()
			bob = RunService.Heartbeat:Connect(function()
				if not inst.Parent then
					bob:Disconnect()
					return
				end
				icon.Position = UDim2.new(0.5, 0, 0, (opts.IconTop or 8) + math.floor(math.sin((os.clock() - t0) * 5) * 2.5 + 0.5))
			end)
		end
	end
	function tile:SetBadge(n)
		badge.Visible = n ~= nil and n ~= false and n ~= 0
		badgeText.Text = (type(n) == "number" and n > 1) and tostring(math.min(n, 99)) or ""
	end
	inst.MouseEnter:Connect(function()
		hovered = true
		Audio.Play("Hover", 0.2)
		paint()
	end)
	inst.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	inst.Activated:Connect(function()
		Audio.Play("Click", 0.5)
		if opts.OnClick then
			opts.OnClick(tile)
		end
	end)
	paint()
	return tile
end

----------------------------------------------------------------
-- BAR
----------------------------------------------------------------
function Kit.Bar(opts)
	local bar = {}
	local well = Kit.Well({ Name = opts.Name or "Bar", Size = opts.Size or UDim2.fromOffset(300, 28), Position = opts.Position or UDim2.new(), AnchorPoint = opts.AnchorPoint or Vector2.zero, LayoutOrder = opts.LayoutOrder or 0, ZIndex = opts.ZIndex or 2, Parent = opts.Parent })
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = opts.Color or C.Purple, ZIndex = opts.ZIndex or 2, Parent = well })
	new("Frame", { Size = UDim2.new(1, 0, 0.3, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, ZIndex = opts.ZIndex or 2, Parent = fill })
	-- segment ticks every 10%: reads as a pixel-art gauge, not a web progress bar
	for i = 1, 9 do
		new("Frame", { Name = "Tick", Position = UDim2.new(i / 10, -1, 0, 0), Size = UDim2.new(0, 2, 1, 0), BorderSizePixel = 0, BackgroundColor3 = C.Line, BackgroundTransparency = 0.35, ZIndex = (opts.ZIndex or 2) + 1, Parent = well })
	end
	local label = Kit.Label({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = opts.TextSize or T.Small, TextStrokeTransparency = 0, ZIndex = (opts.ZIndex or 2) + 2, Parent = well })
	bar.Instance, bar.Fill, bar.Label = well, fill, label
	function bar:Set(frac, text, animate)
		frac = math.clamp(tonumber(frac) or 0, 0, 1)
		if animate then
			Kit.Tween(fill, 0.35, { Size = UDim2.fromScale(frac, 1) })
		else
			fill.Size = UDim2.fromScale(frac, 1)
		end
		label.Text = text or ""
	end
	function bar:SetColor(c)
		fill.BackgroundColor3 = c
	end
	return bar
end

----------------------------------------------------------------
-- TABS
----------------------------------------------------------------
-- opts: Parent, Items = { "A", "B" }, OnSelect(name, index), Size (per tab), Selected (index), Position
function Kit.Tabs(opts)
	local tabs = { Buttons = {} }
	local row = new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Size = opts.FrameSize or UDim2.new(1, 0, 0, 62), Position = opts.Position or UDim2.new(), Parent = opts.Parent })
	Kit.List(row, 8, true)
	local current
	function tabs:Select(i, silent)
		current = i
		for j, b in ipairs(tabs.Buttons) do
			b:SetStyle(j == i and (opts.SelectedStyle or "Purple") or "Dark")
			b:SetSelected(j == i)
		end
		if not silent and opts.OnSelect then
			opts.OnSelect(opts.Items[i], i)
		end
	end
	function tabs:Current()
		return current, opts.Items[current]
	end
	for i, name in ipairs(opts.Items) do
		tabs.Buttons[i] = Kit.Button({
			Parent = row, Text = name, Style = "Dark", Name = "Tab_" .. name, LayoutOrder = i, Size = opts.Size or UDim2.fromOffset(190, 56),
			TextSize = opts.TextSize or T.Body, OnClick = function()
				tabs:Select(i)
			end,
		})
	end
	tabs.Instance = row
	tabs:Select(opts.Selected or 1, true)
	return tabs
end

----------------------------------------------------------------
-- SCROLL
----------------------------------------------------------------
-- opts: Parent, Size, Position, Grid (CellSize UDim2) or list, Padding, Horizontal
function Kit.Scroll(opts)
	local s = new("ScrollingFrame", {
		Name = opts.Name or "Scroll", Size = opts.Size or UDim2.fromScale(1, 1), Position = opts.Position or UDim2.new(), BackgroundTransparency = 1,
		ScrollBarThickness = 10, ScrollBarImageColor3 = C.Frame, CanvasSize = UDim2.new(), ScrollingDirection = opts.Horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = opts.Horizontal and Enum.AutomaticSize.X or Enum.AutomaticSize.Y, ZIndex = opts.ZIndex or 2, Parent = opts.Parent,
	})
	if opts.Grid then
		new("UIGridLayout", { CellSize = opts.Grid, CellPadding = UDim2.fromOffset(opts.Padding or 12, opts.Padding or 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	else
		Kit.List(s, opts.Padding or 10, opts.Horizontal)
	end
	Kit.Padding(s, opts.Inner or 8)
	return s
end

function Kit.Clear(frame)
	for _, c in ipairs(frame:GetChildren()) do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIStroke") then
			c:Destroy()
		end
	end
end

----------------------------------------------------------------
-- OVERLAY LAYER: tooltips, toasts, modals
----------------------------------------------------------------
local layer, tipFrame, tipLabel, toastList
function Kit.Init(overlayGui)
	layer = overlayGui
	tipFrame = new("Frame", { Name = "Tooltip", Visible = false, Size = UDim2.fromOffset(340, 10), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.Bg2, ZIndex = 200, Parent = layer })
	Kit.Stroke(tipFrame, C.Frame, 3)
	Kit.Padding(tipFrame, 10)
	tipLabel = Kit.Label({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, RichText = true, ZIndex = 201, Parent = tipFrame })
	toastList = new("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, Theme.SideWidth / 2, 0, 24), Size = UDim2.fromOffset(700, 400), BackgroundTransparency = 1, ZIndex = 150, Parent = layer })
	Kit.List(toastList, 8, false, Enum.HorizontalAlignment.Center)
	UIS.InputChanged:Connect(function(i)
		if tipFrame.Visible and i.UserInputType == Enum.UserInputType.MouseMovement then
			Kit.MoveTooltip()
		end
	end)
end

function Kit.MoveTooltip()
	local m = UIS:GetMouseLocation()
	local scale = layer and layer:FindFirstChildOfClass("UIScale")
	local s = scale and scale.Scale or 1
	tipFrame.Position = UDim2.fromOffset(m.X / s + 18, m.Y / s - 10)
end

-- text: string or function returning a string (RichText allowed)
function Kit.Tooltip(guiObject, text)
	guiObject.MouseEnter:Connect(function()
		local s = type(text) == "function" and text() or text
		if not s or s == "" or not tipFrame then
			return
		end
		tipLabel.Text = s
		tipFrame.Visible = true
		Kit.MoveTooltip()
	end)
	guiObject.MouseLeave:Connect(function()
		if tipFrame then
			tipFrame.Visible = false
		end
	end)
end

function Kit.HideTooltip()
	if tipFrame then
		tipFrame.Visible = false
	end
end

function Kit.Toast(text, color, icon)
	if not toastList then
		return
	end
	local f = new("Frame", { Name = "Toast", Size = UDim2.fromOffset(640, 52), BackgroundColor3 = C.Bg2, ZIndex = 151, Parent = toastList })
	Kit.Stroke(f, color or C.Cyan, 3)
	local x = 14
	if icon then
		Icons.Draw(f, icon, { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(32, 32), ZIndex = 152 })
		x = 54
	end
	Kit.Label({ Text = string.upper(text), Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 10, 1, 0), TextSize = T.Small, TextColor3 = color or C.Text, ZIndex = 152, Parent = f })
	local kids = 0
	for _, c in ipairs(toastList:GetChildren()) do
		if c.Name == "Toast" then
			kids += 1
		end
	end
	if kids > 4 then -- keep the stack short
		for _, c in ipairs(toastList:GetChildren()) do
			if c.Name == "Toast" and c ~= f then
				c:Destroy()
				break
			end
		end
	end
	task.delay(3.2, function()
		if f.Parent then
			f:Destroy()
		end
	end)
	return f
end

--[[ Modal popup. opts: Title, Body (text), Width, Height, Buttons = { { Text, Style, OnClick, Keep } }, Content (fn(body) to add custom content),
     Icon, NoClose. Returns { Close = fn, Body = frame }. A button closes the modal unless Keep = true. ]]
function Kit.Modal(opts)
	local m = {}
	local dim = new("TextButton", { Name = "Modal_" .. (opts.Title or ""), Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Void, BackgroundTransparency = 1, ZIndex = 100, Parent = layer })
	Kit.Tween(dim, 0.2, { BackgroundTransparency = 0.35 })
	local w, h = opts.Width or 760, opts.Height or 380
	local panel, body = Kit.Panel({ Parent = dim, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w * 0.9, h * 0.9), ZIndex = 101 })
	Kit.Tween(panel, 0.22, { Size = UDim2.fromOffset(w, h) }, Enum.EasingStyle.Back)
	for _, d in ipairs(panel:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = 101
		end
	end
	if opts.Title then
		local plate = Kit.Ribbon(panel, opts.Title, math.min(w - 120, 520))
		for _, d in ipairs(plate:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 105
			end
		end
		plate.ZIndex = 104
	end
	local closed = false
	function m.Close()
		if closed then
			return
		end
		closed = true
		dim:Destroy()
		if opts.OnClose then
			opts.OnClose()
		end
	end
	local top = opts.Title and 46 or 20
	if opts.Body then
		Kit.Label({ Name = "BodyText", Text = string.upper(opts.Body), Position = UDim2.fromOffset(30, top), Size = UDim2.new(1, -60, 1, -top - 110), TextSize = opts.BodySize or T.Body, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, RichText = true, ZIndex = 102, Parent = body })
	end
	if opts.Content then
		local holder = new("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(20, top), Size = UDim2.new(1, -40, 1, -top - ((opts.Buttons and #opts.Buttons > 0) and 100 or 20)), ZIndex = 102, Parent = body })
		opts.Content(holder, m)
	end
	if opts.Buttons and #opts.Buttons > 0 then
		local row = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.new(1, -40, 0, 66), ZIndex = 102, Parent = body })
		local l = Kit.List(row, 18, true, Enum.HorizontalAlignment.Center)
		l.VerticalAlignment = Enum.VerticalAlignment.Center
		for i, b in ipairs(opts.Buttons) do
			Kit.Button({
				Parent = row, Text = b.Text, Style = b.Style or "Green", LayoutOrder = i, ZIndex = 103, Size = b.Size or UDim2.fromOffset(260, 64),
				Icon = b.Icon, OnClick = function()
					if not b.Keep then
						m.Close()
					end
					if b.OnClick then
						b.OnClick(m)
					end
				end,
			})
		end
	end
	if not opts.NoClose then
		local cb = Kit.CloseButton(panel, m.Close)
		cb.Instance.ZIndex = 106
		for _, d in ipairs(cb.Instance:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 106
			end
		end
	end
	m.Body, m.Panel, m.Instance = body, panel, dim
	return m
end

function Kit.Confirm(title, bodyText, yesText, onYes, style)
	return Kit.Modal({
		Title = title, Body = bodyText, Width = 720, Height = 340,
		Buttons = { { Text = "Cancel", Style = "Dark" }, { Text = yesText or "Confirm", Style = style or "Green", OnClick = onYes } },
	})
end

----------------------------------------------------------------
-- PARTICLES: square pixels drifting upward inside `parent` (runs while parent is visible)
----------------------------------------------------------------
-- opts: Color (Color3 or list), Count, Speed, Size, ZIndex. Returns a stop function.
function Kit.Particles(parent, opts)
	opts = opts or {}
	local colors = typeof(opts.Color) == "Color3" and { opts.Color } or (opts.Color or { C.Cyan, C.Purple, C.Gold })
	local bits = {}
	local rng = Random.new()
	for i = 1, opts.Count or 24 do
		local s = rng:NextInteger(opts.MinSize or 3, opts.Size or 7)
		local f = new("Frame", { Name = "Particle", Size = UDim2.fromOffset(s, s), BackgroundColor3 = colors[rng:NextInteger(1, #colors)], BackgroundTransparency = 0.2, ZIndex = opts.ZIndex or 1, Parent = parent })
		bits[i] = { f = f, x = rng:NextNumber(), y = rng:NextNumber(), v = rng:NextNumber(0.03, 0.09) * (opts.Speed or 1), w = rng:NextNumber(0, 6.28) }
	end
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not parent.Parent then
			conn:Disconnect()
			return
		end
		if not parent.Visible then
			return
		end
		for _, b in ipairs(bits) do
			b.y -= b.v * dt
			if b.y < -0.05 then
				b.y, b.x = 1.05, rng:NextNumber()
			end
			b.w += dt * 2
			b.f.Position = UDim2.fromScale(b.x + math.sin(b.w) * 0.006, b.y)
			b.f.BackgroundTransparency = 0.15 + 0.6 * (1 - math.clamp(b.y * 1.4, 0, 1))
		end
	end)
	return function()
		conn:Disconnect()
		for _, b in ipairs(bits) do
			b.f:Destroy()
		end
	end
end

-- set ZIndex on an element and everything inside it
function Kit.Lift(guiRoot, z)
	if guiRoot:IsA("GuiObject") then
		guiRoot.ZIndex = z
	end
	for _, d in ipairs(guiRoot:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = z
		end
	end
end

-- UIScale that keeps a 1920x1080 layout fitting any screen. setting: 0 auto, 1 small, 2 normal, 3 large
-- Scales a 1920x1080 design to fit any screen (phone, tablet, PC, console). Roblox already sizes
-- scale-based frames against the scaled-down layer, so a UIScale on the ScreenGui is all it takes.
-- Everything sits in a "Scaled" root frame so it can be found in one place.
function Kit.AutoScale(gui, getSetting, designW, designH, minS, maxS)
	designW, designH = designW or 1920, designH or 1080
	local scale = gui:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = gui })
	local root = new("Frame", { Name = "Scaled", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = gui })
	local function adopt(child)
		if child ~= root and child:IsA("GuiObject") then
			child.Parent = root
		end
	end
	for _, child in ipairs(gui:GetChildren()) do
		adopt(child)
	end
	gui.ChildAdded:Connect(function(child)
		task.defer(adopt, child)
	end)
	local cam = workspace.CurrentCamera
	local function update()
		local v = cam.ViewportSize
		local s = math.min(v.X / designW, v.Y / designH)
		local pick = getSetting and getSetting() or 0
		local mult = ({ [0] = 1, [1] = 0.88, [2] = 1, [3] = 1.12 })[pick] or 1
		s *= mult
		-- phones and tablets: a third bigger so thumbs can hit buttons, while still showing 820 design px of height
		local UIS = game:GetService("UserInputService")
		if UIS.TouchEnabled and not UIS.KeyboardEnabled then
			s = math.min(s * 1.35, v.Y / 820)
		end
		s = math.clamp(s, minS or 0.2, maxS or 1.6) -- low floor: small phones must still fit everything
		scale.Scale = s
		-- design px hidden under Roblox's own top-left buttons; screens read this to sit below them
		local ok, inset = pcall(function()
			return game:GetService("GuiService"):GetGuiInset()
		end)
		local top = (ok and typeof(inset) == "Vector2") and inset.Y or 0
		gui:SetAttribute("SafeTop", math.ceil(math.max(top, 36) / s) + 12)
	end
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
	return update
end

return Kit
