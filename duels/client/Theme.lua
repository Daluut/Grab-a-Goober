--[[
	THEME  (StarterPlayerScripts.Duels.Theme)   one look for every screen: calm, smooth and modern
	Deep midnight panels with soft corners and a hairline edge, one crimson accent, gold for rewards, plenty of
	room. The pixel font is kept for the game's voice (the logo, fighter names, the clock, K.O.); everything
	else is set in one clean typeface (Kit.text). Nothing here needs an uploaded picture.

	Theme.Size / Grid / Motion / Tone / Radius     type sizes, the 8 px grid, timings, extra colours, corner sizes
	Theme.Button(b)      dress a button: idle, hover, pressed, selected and off. The screen keeps setting
	                     b.BackgroundColor3 and its UIStroke as before; the plate follows them.
	Theme.Dress(root)    dress every solid button under root and round its boxes (Menu does this for each screen)
	Theme.Round(root)    soft corners on every solid box under root (never on pixel art or icons)
	Theme.Corner(o, r)   one UICorner on o, r pixels (default Theme.Radius.Box)
	Theme.Board(f)       a panel: soft corners, a hairline edge, a faint light from above (Kit.panel does this)
	Theme.Slab(parent, { Position, Size, Color }) -> frame      a loose plate (titles, banners); Theme.Paint
	Theme.Meter(f, { Right, Layers }) -> meter:Draw({ { share, color }, ... })   a health / meter bar
	Theme.Octagon(button, ring)            a round touch button
	Theme.Seal(parent, props) -> frame     a small accent tile (put an icon in it)
	Theme.Hang(box, title, icon)           the accent plate behind a panel's title
	Theme.Refit()        a few times a second: sizes what is measured in pixels for the screen it is on
	Set the attribute NoSkin = true on a button (or a frame above it) that draws itself, Pix = true on pixel art.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Theme = {}
local C = DuelConfig.Ui
Theme.Size = { 8, 16, 24, 32, 48 }
Theme.Grid = 8
Theme.Motion = DuelConfig.UiMotion
Theme.Tone = {
	Wood = Color3.fromRGB(62, 68, 108), -- the hairline round a panel
	WoodDark = Color3.fromRGB(36, 40, 66), -- the empty part of a bar
	GoldDark = Color3.fromRGB(196, 146, 52),
	RedDark = Color3.fromRGB(150, 28, 56),
	RedLight = Color3.fromRGB(255, 116, 122),
	Fire = Color3.fromRGB(255, 190, 92),
	Tan = Color3.fromRGB(190, 198, 226),
	Off = Color3.fromRGB(58, 62, 88),
}
Theme.Radius = { Panel = 14, Box = 8, Button = 10 }
Theme.Anim = nil -- (Kit gives its animation runner here)
local T = Theme.Tone
local all = setmetatable({}, { __mode = "k" }) -- [object] = its refit function

local function make(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

-- keep fn's drawing fitted to o
local function follow(o, fn)
	if not all[o] then -- (fn holds o, so a weak table alone would never let a destroyed one go)
		o.Destroying:Connect(function()
			all[o] = nil
		end)
	end
	all[o] = fn
	o:GetPropertyChangedSignal("AbsoluteSize"):Connect(fn)
	Theme.Stale = true
end

local function mix(a, b, k)
	return a:Lerp(b, k)
end
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- how light a colour is (0-1): decides whether a slab gets a light or a dark lip
local function light(c)
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end

function Theme.Corner(o, r)
	local c = o:FindFirstChildOfClass("UICorner") or make("UICorner", {}, o)
	c.CornerRadius = UDim.new(0, r or Theme.Radius.Box)
	return c
end

-- the light on a plate: a touch brighter at the top, a touch deeper at the foot
local LIGHT = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(206, 206, 218))
local function plate(parent, z, r)
	local s = { Body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), ZIndex = z }, parent) }
	Theme.Corner(s.Body, r)
	make("UIGradient", { Name = "Light", Rotation = 90, Color = LIGHT }, s.Body)
	s.Line = make("UIStroke", { Name = "Line", Thickness = 1 }, s.Body)
	return s
end

-- a plate's hairline: its own colour, a little lighter (a coloured edge given by the screen wins)
local function lineOf(color, edge)
	return (edge and edge ~= C.Ink) and edge or mix(color, WHITE, light(color) < 0.3 and 0.14 or 0.24)
end

-- A LOOSE PLATE -------------------------------------------------------------------------------------------
function Theme.Slab(parent, o)
	local f = make("Frame", { Name = o.Name or "Slab", BackgroundTransparency = 1, Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1), AnchorPoint = o.AnchorPoint or Vector2.zero, ZIndex = o.ZIndex or 1 }, parent)
	Theme.Slabs[f] = plate(f, o.ZIndex or 1, o.Radius or Theme.Radius.Box)
	Theme.Paint(f, o.Color or C.Red, o.Transparency or 0, o.EdgeColor)
	return f
end
Theme.Slabs = setmetatable({}, { __mode = "k" })
function Theme.Paint(f, color, transparency, edge)
	local s = Theme.Slabs[f]
	if s then
		local t = transparency or 0
		s.Body.BackgroundColor3, s.Body.BackgroundTransparency = color, t
		s.Line.Color, s.Line.Transparency = lineOf(color, edge), math.clamp(t + 0.25, 0, 1)
	end
end

-- A BUTTON ------------------------------------------------------------------------------------------------
function Theme.Button(b)
	if b:GetAttribute("Skinned") then
		return
	end
	b:SetAttribute("Skinned", true)
	local z = b.ZIndex
	for _, c in ipairs(b:GetDescendants()) do -- what the button holds goes over the plate
		if c:IsA("GuiObject") then
			c.ZIndex += 1
		end
	end
	local see = b.BackgroundTransparency
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = false
	end
	b.AutoButtonColor = false
	local hold = make("Frame", { Name = "SkinSlab", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, b)
	local s = plate(hold, z, Theme.Radius.Button)
	local over, down, heat = false, false, 0 -- (heat: how far the pointer's glow has faded in, 0-1)
	local base, run
	local function draw()
		if b.BackgroundTransparency ~= 1 then -- the screen made it more or less solid: the plate does that
			see = b.BackgroundTransparency
			b.BackgroundTransparency = 1
		end
		base = b.BackgroundColor3
		local col = base:Lerp(WHITE, 0.13 * heat)
		s.Body.BackgroundColor3 = down and mix(col, BLACK, 0.2) or col
		s.Body.BackgroundTransparency = see
		local picked = stroke and stroke.Color ~= C.Ink
		s.Line.Color = lineOf(base, stroke and stroke.Color):Lerp(WHITE, 0.45 * heat)
		s.Line.Thickness = picked and math.clamp(stroke.Thickness, 1, 3) or 1
		s.Line.Transparency = picked and 0 or math.clamp(see + 0.3 - 0.3 * heat, 0, 1)
		hold.Position = UDim2.fromOffset(0, down and 1 or 0)
	end
	all[b] = draw
	Theme.Stale = true
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency" }) do
		b:GetPropertyChangedSignal(p):Connect(draw)
	end
	if stroke then
		stroke:GetPropertyChangedSignal("Color"):Connect(draw)
	end
	local function glow()
		local from, to = heat, over and 1 or 0
		if run then
			run:Cancel()
		end
		if not Theme.Anim or from == to then
			heat = to
			draw()
			return
		end
		run = Theme.Anim(0.12, function(t)
			heat = from + (to - from) * t
			draw()
		end)
	end
	local function set(o, d)
		return function()
			down = d
			if o ~= nil and o ~= over then
				over = o
				glow()
			else
				draw()
			end
		end
	end
	b.MouseEnter:Connect(set(true, false))
	b.MouseLeave:Connect(set(false, false))
	pcall(function()
		b.SelectionGained:Connect(set(true, false))
		b.SelectionLost:Connect(set(false, false))
		b.MouseButton1Down:Connect(set(nil, true))
		b.MouseButton1Up:Connect(set(nil, false))
	end)
	draw()
end

-- SOFT CORNERS on the boxes a screen is made of: rows, chips, bars, tiles. Pixel art (icons, sprites, petals,
-- sparks) keeps its square pixels, and so does whatever covers the whole page.
local PIXELS = { Petal = true, Star = true, Px = true, AuraPx = true, Spark = true, Mote = true, Ember = true, Beam = true, Band = true, BandEdge = true, Shade = true, Dim = true, Veil = true, Mark = true, Line = true, Rule = true, Sep = true, Sweep = true, Fade = true, TopFade = true, BottomFade = true }
local function covers(o)
	local s = o.Size
	return s.X.Scale >= 1 and s.Y.Scale >= 1
end
function Theme.Round(root, top)
	for _, o in ipairs(root:GetChildren()) do
		if o:IsA("GuiObject") and not o:GetAttribute("Icon") and not o:GetAttribute("Pix") and o.Name ~= "SkinSlab" then
			local plain = PIXELS[(o.Name:gsub("%d+$", ""))]
			if not plain and not o:GetAttribute("Round") and o.BackgroundTransparency < 1 and not o:IsA("ScrollingFrame") and not (top ~= false and covers(o)) then
				o:SetAttribute("Round", true)
				if o.Name == "Edge" and o.Size.X.Scale > 0 and o.Size.X.Scale <= 0.03 and o.Size.Y.Scale == 1 and o.Position.Y.Scale == 0 then
					o.Position, o.Size = UDim2.new(o.Position.X.Scale, o.Position.X.Offset + 5, 0.24, 0), UDim2.new(0, 3, 0.52, 0) -- (an accent tick inside the box, not a slab along its side)
				end
				if not o:FindFirstChildOfClass("UICorner") then
					Theme.Corner(o)
				end
			end
			if not plain then
				Theme.Round(o, top ~= false and covers(o) and o.BackgroundTransparency >= 1)
			end
		end
	end
end

local function free(o, root)
	while o and o ~= root do
		if o:GetAttribute("NoSkin") then
			return false
		end
		o = o.Parent
	end
	return true
end

function Theme.Dress(root)
	for _, o in ipairs(root:GetDescendants()) do
		if o:IsA("TextButton") and not o:GetAttribute("Skinned") and o.BackgroundTransparency < 0.6 and free(o, root.Parent) then
			Theme.Button(o)
		end
	end
	Theme.Round(root)
end

-- A PANEL ---------------------------------------------------------------------------------------------------
function Theme.Board(f)
	f:SetAttribute("Round", true)
	Theme.Corner(f, Theme.Radius.Panel)
	local edge = f:FindFirstChild("Edge")
	if not (edge and edge:IsA("UIStroke")) then
		edge = f:FindFirstChildOfClass("UIStroke") or make("UIStroke", { Name = "Edge" }, f)
	end
	edge.Color, edge.Thickness, edge.Transparency = T.Wood, 1, 0.2
	if not f:FindFirstChildOfClass("UIGradient") then
		make("UIGradient", { Name = "Light", Rotation = 90, Color = LIGHT }, f)
	end
end

-- A BAR (health, meter): soft-ended layers inside f, which stays as the place it takes. Draw it with
-- m:Draw({ { share, color }, ... }), the lowest layer first; nothing is touched while nothing changed.
-- o = { Right = grows from the right edge, Layers, Track, Edge = colours, Radius }
local GLOSS = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(236, 236, 240)), ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 172, 190)) })
function Theme.Meter(f, o)
	local m = { K = {}, Col = {}, Fill = {} }
	local n, z, r = o.Layers or 1, o.ZIndex or f.ZIndex, o.Radius or 6
	local hold = make("Frame", { Name = "Slant", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, f)
	m.Track = make("Frame", { Name = "Track", BackgroundColor3 = o.Track or T.WoodDark, BackgroundTransparency = o.See or 0, Size = UDim2.fromScale(1, 1), ZIndex = z }, hold)
	Theme.Corner(m.Track, r)
	make("UIStroke", { Name = "Line", Color = o.Edge or C.Ink, Thickness = 2, Transparency = 0.15 }, m.Track)
	for l = 1, n do
		local e = make("Frame", { Name = "Fill" .. l, BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(o.Right and 1 or 0, 0), Position = UDim2.fromScale(o.Right and 1 or 0, 0), Size = UDim2.fromScale(0, 1), ZIndex = z }, hold)
		Theme.Corner(e, r)
		if l == n then
			make("UIGradient", { Name = "Gloss", Rotation = 90, Color = GLOSS }, e)
		end
		m.Fill[l] = e
	end
	function m:Draw(layers)
		for l, e in ipairs(layers) do
			if self.K[l] ~= e[1] then
				self.K[l] = e[1]
				self.Fill[l].Size = UDim2.fromScale(math.clamp(e[1], 0, 1), 1)
				self.Fill[l].Visible = e[1] > 0.002
			end
			if self.Col[l] ~= e[2] then
				self.Col[l] = e[2]
				self.Fill[l].BackgroundColor3 = e[2]
			end
		end
	end
	return m
end

-- A ROUND TOUCH BUTTON: b keeps its colours as data, and ring, its UIStroke, is the rim
function Theme.Octagon(b, ring)
	b:SetAttribute("NoSkin", true)
	b:SetAttribute("Round", true)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
	make("UIGradient", { Name = "Light", Rotation = 90, Color = LIGHT }, b)
	ring.Enabled = true
	pcall(function()
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end)
	return b
end

function Theme.Seal(parent, props)
	local f = make("Frame", { Name = "Seal", BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Theme.Corner(f)
	make("UIGradient", { Name = "Light", Rotation = 90, Color = LIGHT }, f)
	return f
end

-- the red accent mark before a panel's title: it goes wherever the title and its icon are (phone layouts move them)
function Theme.Hang(box, title, icon)
	local slab = Theme.Slab(box, { Name = "TitleSlab", Color = C.Red, ZIndex = title.ZIndex })
	title.ZIndex += 1
	if icon then
		icon.ZIndex += 1
		for _, p in ipairs(icon:GetDescendants()) do
			if p:IsA("GuiObject") then
				p.ZIndex += 1
			end
		end
	end
	follow(slab, function()
		local n = math.max(1, utf8.len(title.Text) or #title.Text)
		local a, b = title.AbsolutePosition - box.AbsolutePosition, title.AbsoluteSize
		local w = Theme.WidthOf and Theme.WidthOf(title) or math.min(b.Y, b.X / n) * n
		local x0, y0, h = a.X, a.Y, b.Y
		if icon and icon.Visible and icon.Parent and icon.AbsoluteSize.X > 0 and icon:IsDescendantOf(box) then
			local i = icon.AbsolutePosition - box.AbsolutePosition
			if i.X <= x0 and i.X >= x0 - icon.AbsoluteSize.X * 3 then
				x0 = i.X
			end
		end
		local wide = math.max(3, math.floor(h * 0.14))
		local pos = UDim2.fromOffset(math.max(0, math.floor(x0 - wide * 3.2)), math.floor(y0 + h * 0.06))
		local size = UDim2.fromOffset(wide, math.floor(h * 0.88))
		if slab.Position ~= pos then
			slab.Position = pos
		end
		if slab.Size ~= size then
			slab.Size = size
		end
		slab.Visible = title.Visible and title.Parent ~= nil and title:IsDescendantOf(box) and title:FindFirstAncestor("PhoneAside") == nil -- (put away on a phone)
	end)
	all[slab]()
	return slab
end

-- Studio tells each piece when its size changes; this is the safety net. Only what is on a screen that shows is
-- looked at: all of it when that screen opens or the window changes (Theme.Stale), else a small share each time.
Theme.Stale = true
local turn, groups = 0, {} -- [the screen or window] = { Items, Was }
local homeOf = setmetatable({}, { __mode = "k" })
local function home(o)
	local top = o
	while top.Parent and not top.Parent:IsA("ScreenGui") do
		top = top.Parent
	end
	return top.Parent and top or nil
end
function Theme.Refit()
	local cam = workspace.CurrentCamera
	local view = cam and cam.ViewportSize
	if view ~= Theme.View then
		Theme.View, Theme.Stale = view, true
	end
	local whole = Theme.Stale
	Theme.Stale = false
	if whole then
		for o in pairs(all) do
			if not homeOf[o] then
				local h = home(o)
				if h then
					homeOf[o] = h
					groups[h] = groups[h] or { Items = {} }
					table.insert(groups[h].Items, o)
				end
			end
		end
	end
	turn = (turn + 1) % 12
	for h, g in pairs(groups) do
		if not h.Parent then
			groups[h] = nil
		else
			local shown = h.Visible and h.Parent.Enabled
			if shown then
				local every = whole or not g.Was
				for i = #g.Items, 1, -1 do
					if every or i % 12 == turn then
						local o = g.Items[i]
						if all[o] and o.Parent then
							all[o]()
						else
							all[o] = nil
							table.remove(g.Items, i)
						end
					end
				end
			end
			g.Was = shown
		end
	end
end

return Theme
