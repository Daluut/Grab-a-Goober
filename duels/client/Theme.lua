--[[
	THEME  (StarterPlayerScripts.Duels.Theme)   the pixel design system's frames, buttons and bars
	Everything is measured in UI PIXELS on a 640 x 360 canvas. Theme.U = screen pixels in one UI pixel; it changes with
	the window (Kit.Unit) and every frame here follows it. Frames are drawn in code as stand-ins for the 9-slice pictures
	of DuelConfig.UiArt: an Ink outline of 2 whose corners are missing (the notch), a light bevel of 1 at the top and a
	dark one at the foot.

	Theme.U / Size / Grid / Motion / Tone     one UI pixel, type sizes, the 8 grid, timings, shades
	Theme.Light(c) Theme.Dark(c)              a colour's two shades (bevels)
	Theme.Fill(c)                             the colour a plate with words on it is filled with (words stay 4.5 : 1)
	Theme.On(c)                               the colour of words on a plate of colour c: Ink or Paper
	Theme.Frame(f, { Kind, Color, Edge })     the pixel frame round any box; Kind: Panel, Raised, Inset, Accent, Button
	Theme.Button(b)      dress a button: idle, hover / focus, pressed, selected and off. The screen keeps setting
	                     b.BackgroundColor3 and its UIStroke; the plate follows them. Attribute Off = true: disabled look
	Theme.Dress(root)    dress every solid button under root (Menu does this for each screen)
	Theme.Board(f)       a standard panel (Kit.panel does this)
	Theme.Slab(parent, { Position, Size, Color }) -> frame      a loose plate; Theme.Paint(f, color) recolours it
	Theme.Slant(parent, { Position, Size, Color, Lean }) -> frame   a banner with 12 degree cut ends, in pixel steps
	Theme.Meter(f, { Right, Layers, Slant }) -> meter:Draw({ { share, color }, ... })   a health / meter bar
	Theme.Octagon(button, ring)            a touch button: a pixel plate with cut corners
	Theme.Seal(parent, props) -> frame     a small accent tile (put an icon in it)
	Theme.Hang(box, title, icon)           the accent mark before a panel's title
	Theme.Refit()        a few times a second: sizes what is measured in pixels for the screen it is on
	Set the attribute NoSkin = true on a button (or a frame above it) that draws itself, Pix = true on pixel art.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Theme = {}
local C = DuelConfig.Ui
local WHITE = Color3.new(1, 1, 1)
Theme.U = 3
Theme.Size = { 8, 16, 24, 32, 48 }
Theme.Grid = 8
Theme.Motion = DuelConfig.UiMotion
function Theme.Light(c)
	return c:Lerp(WHITE, 0.28)
end
function Theme.Dark(c)
	return c:Lerp(C.Ink, 0.42)
end
Theme.Tone = {
	Wood = C.Plum, -- the bevel of a panel
	WoodDark = Color3.fromRGB(20, 19, 27), -- the empty part of a bar, an inset well
	GoldDark = C.Ember,
	RedDark = Theme.Dark(C.Red),
	RedLight = Theme.Light(C.Red),
	Fire = Color3.fromRGB(255, 190, 92),
	Tan = C.Dim,
	Off = Color3.fromRGB(42, 41, 51),
}
Theme.Anim = nil -- (Kit gives its animation runner here)
local T = Theme.Tone
-- A NOTE PER OBJECT: { [Instance] = anything }, forgotten when the object is destroyed. Never a weak table: Roblox lets go of
-- an Instance's Lua side while the object is still on the screen, and its note is gone with it (words shrank, rows moved)
function Theme.Notes()
	return setmetatable({}, { __newindex = function(t, o, v)
		if v ~= nil then
			rawset(t, o, v)
			o.Destroying:Connect(function()
				rawset(t, o, nil)
			end)
		end
	end })
end
local all = Theme.Notes() -- [object] = its refit function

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
Theme.Follow = follow

-- how light a colour is (0-1)
local function light(c)
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end
local function like(a, b)
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.012
end
-- Red and Blue are a touch too light for Paper words: a plate that carries words is filled with a deeper one
local DEEP = { { C.Red, Color3.fromRGB(196, 44, 56) }, { C.Blue, Color3.fromRGB(42, 99, 214) } }
function Theme.Fill(c)
	for _, d in ipairs(DEEP) do
		if like(c, d[1]) then
			return d[2]
		end
	end
	return c
end
function Theme.On(c)
	return light(c) > 0.47 and C.Ink or C.Paper
end

-- THE FRAME -------------------------------------------------------------------------------------------------
-- four strips outside the box (no corners: the notch), two bevels inside it. n = how thick the outline is
local SIDES = { "Up", "Low", "West", "East" }
local function strips(hold, z, color)
	local s = {}
	for _, n in ipairs(SIDES) do
		s[n] = make("Frame", { Name = n, BackgroundColor3 = color, ZIndex = z }, hold)
	end
	return s
end
local function fit(s, u, n, far) -- far = how far outside the box it starts
	local w, d = n * u, (far or 0) * u
	s.Up.Position, s.Up.Size = UDim2.new(0, -d, 0, -d - w), UDim2.new(1, 2 * d, 0, w)
	s.Low.Position, s.Low.Size = UDim2.new(0, -d, 1, d), UDim2.new(1, 2 * d, 0, w)
	s.West.Position, s.West.Size = UDim2.new(0, -d - w, 0, -d), UDim2.new(0, w, 1, 2 * d)
	s.East.Position, s.East.Size = UDim2.new(1, d, 0, -d), UDim2.new(0, w, 1, 2 * d)
end
local function tint(s, color, see)
	for _, n in ipairs(SIDES) do
		s[n].BackgroundColor3, s[n].BackgroundTransparency = color, see or 0
	end
end
local function px() -- one UI pixel, in whole screen pixels
	return math.max(1, math.floor(Theme.U + 0.5))
end
Theme.Px = px

-- o = { Kind, Color (the bevel's own colour), Edge (outline), Bar (accent), Thin (outline of 1) }
function Theme.Frame(f, o)
	o = o or {}
	local z = o.ZIndex or f.ZIndex
	local old = f:FindFirstChild("PixFrame")
	if old then
		old:Destroy()
	end
	f:SetAttribute("Round", true)
	local hold = make("Frame", { Name = "PixFrame", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, f)
	hold:SetAttribute("Frame", true)
	hold:SetAttribute("Pix", true)
	local s = { Hold = hold, Edge = strips(hold, z, o.Edge or C.Ink) }
	local inset = o.Kind == "Inset"
	s.Top = make("Frame", { Name = "Top", ZIndex = z }, hold)
	s.Foot = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = z }, hold)
	if o.Kind == "Accent" or o.Bar then
		s.Bar = make("Frame", { Name = "AccentBar", BackgroundColor3 = o.Bar or C.Red, ZIndex = z }, hold)
	end
	local function place()
		local u = px()
		fit(s.Edge, u, (o.Thin or inset) and 1 or 2)
		s.Top.Size = UDim2.new(1, 0, 0, u)
		s.Foot.Size = UDim2.new(1, 0, 0, u)
		if s.Bar then
			s.Bar.Size = UDim2.new(1, 0, 0, 4 * u)
		end
	end
	local function color()
		local c = f.BackgroundColor3
		local dark = like(c, C.Coal) or like(c, C.Navy)
		s.Top.BackgroundColor3 = inset and C.Ink or (dark and C.Plum or Theme.Light(c))
		s.Foot.BackgroundColor3 = inset and C.Plum or Theme.Dark(c)
		local see = f.BackgroundTransparency
		for _, b in ipairs({ s.Top, s.Foot }) do
			b.BackgroundTransparency = see >= 1 and 1 or 0
		end
		tint(s.Edge, o.Edge or C.Ink, see >= 1 and 1 or 0)
	end
	function s.SetEdge(c)
		o.Edge = c
		color()
	end
	follow(f, place)
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency" }) do
		f:GetPropertyChangedSignal(p):Connect(color)
	end
	place()
	color()
	Theme.Frames[f] = s
	return s
end
Theme.Frames = Theme.Notes()

-- (soft corners are gone: kept so that old calls do nothing)
function Theme.Corner() end
function Theme.Round() end

function Theme.Board(f)
	local e = f:FindFirstChild("Edge")
	if e and e:IsA("UIStroke") then
		e.Enabled = false
	end
	return Theme.Frame(f, { Kind = "Panel" })
end

-- A LOOSE PLATE -------------------------------------------------------------------------------------------
function Theme.Slab(parent, o)
	local f = make("Frame", { Name = o.Name or "Slab", BackgroundColor3 = o.Color or C.Red, Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1), AnchorPoint = o.AnchorPoint or Vector2.zero, ZIndex = o.ZIndex or 1 }, parent)
	Theme.Paint(f, o.Color or C.Red, o.Transparency or 0)
	Theme.Frame(f, { Kind = "Raised", Edge = o.EdgeColor })
	return f
end
function Theme.Paint(f, color, transparency, edge)
	f.BackgroundColor3, f.BackgroundTransparency = Theme.Fill(color), transparency or 0
	local s = Theme.Frames[f]
	if s and edge then
		s.SetEdge(edge)
	end
end

-- A BANNER with cut ends: rows of pixels, each a step further left than the one above (12 degrees)
function Theme.Slant(parent, o)
	local z = o.ZIndex or 1
	local f = make("Frame", { Name = o.Name or "Banner", BackgroundTransparency = 1, Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1), AnchorPoint = o.AnchorPoint or Vector2.zero, ZIndex = z }, parent)
	f:SetAttribute("Round", true)
	local hold = make("Frame", { Name = "PixFrame", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, f)
	hold:SetAttribute("Frame", true)
	hold:SetAttribute("Pix", true)
	local s = { Rows = {}, Color = o.Color or C.Red, See = o.Transparency or 0, Edge = o.Edge or C.Ink }
	local function draw()
		local a, u = f.AbsoluteSize, px()
		if a.X <= 0 or a.Y <= 0 then
			return
		end
		local tall = 4 * u -- one step of the stair
		local n = math.max(2, math.ceil(a.Y / tall - 0.2))
		if n * u > a.X / 2 then
			n = 1
		end
		for i = 1, math.max(n, #s.Rows) do
			local r = s.Rows[i]
			if i <= n and not r then
				r = { Ink = make("Frame", { Name = "RowInk", ZIndex = z }, hold), Fill = make("Frame", { Name = "RowFill", ZIndex = z }, hold) }
				s.Rows[i] = r
			end
			if r then
				r.Ink.Visible, r.Fill.Visible = i <= n, i <= n
			end
			if i <= n then
				local y0, y1 = math.floor((i - 1) * a.Y / n + 0.5), math.floor(i * a.Y / n + 0.5)
				local x, w = (n - i) * u, a.X - (n - 1) * u
				local top, foot = i == 1 and 2 * u or 0, i == n and 2 * u or 0
				r.Ink.Position, r.Ink.Size = UDim2.fromOffset(x, y0), UDim2.fromOffset(w, y1 - y0)
				r.Fill.Position, r.Fill.Size = UDim2.fromOffset(x + 2 * u, y0 + top), UDim2.fromOffset(w - 4 * u, y1 - y0 - top - foot)
				local col = s.Color
				r.Ink.BackgroundColor3, r.Fill.BackgroundColor3 = s.Edge, i == n and n > 2 and Theme.Dark(col):Lerp(col, 0.35) or col
				r.Ink.BackgroundTransparency, r.Fill.BackgroundTransparency = s.See, s.See
			end
		end
		if not s.Shine then
			s.Shine = make("Frame", { Name = "Top", ZIndex = z }, hold)
		end
		s.Shine.BackgroundColor3, s.Shine.BackgroundTransparency = Theme.Light(s.Color), s.See
		s.Shine.Position, s.Shine.Size = UDim2.fromOffset((n + 1) * u, 2 * u), UDim2.fromOffset(a.X - (n + 3) * u, u)
	end
	s.Draw = draw
	function s.Set(color, see, edge)
		color = color or s.Color
		if s.Color ~= color or s.See ~= (see or s.See) or (edge and edge ~= s.Edge) then
			s.Color, s.See, s.Edge = color, see or s.See, edge or s.Edge
			draw()
		end
	end
	Theme.Slants[f] = s
	follow(f, draw)
	draw()
	return f, s
end
-- a big sheet of colour on the left with a slanted edge, in steps (results, pause). From, To = its width at the top and
-- at the foot (shares of the parent). Whole pixels: rows that overlap would show as lines where it is seen through
function Theme.Wing(parent, o)
	local n = o.Rows or 40
	local f = make("Frame", { Name = o.Name or "Wing", BackgroundTransparency = 1, Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1), ZIndex = o.ZIndex }, parent)
	local s = { Rows = {} }
	for i = 1, n do
		s.Rows[i] = make("Frame", { Name = "Row" .. i, BackgroundColor3 = o.Color or C.Ink, BackgroundTransparency = o.Transparency or 0, ZIndex = o.ZIndex }, f)
	end
	function s.Draw()
		local a = f.AbsoluteSize
		for i, r in ipairs(s.Rows) do
			local y0, y1 = math.floor((i - 1) * a.Y / n + 0.5), math.floor(i * a.Y / n + 0.5)
			r.Position, r.Size = UDim2.fromOffset(0, y0), UDim2.fromOffset(math.floor(a.X * (o.From + (o.To - o.From) * i / n) + 0.5), y1 - y0)
		end
	end
	function s.Set(color)
		for _, r in ipairs(s.Rows) do
			r.BackgroundColor3 = color
		end
	end
	follow(f, s.Draw)
	s.Draw()
	return f, s
end
Theme.Slants = Theme.Notes()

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
	-- the whole button rises and sinks with what is on it (padding moves the children, never the button itself, so the
	-- screens stay free to move it)
	local pad = b:FindFirstChildOfClass("UIPadding") or make("UIPadding", { Name = "Rise" }, b)
	local hold = make("Frame", { Name = "SkinSlab", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, b)
	hold:SetAttribute("Frame", true)
	hold:SetAttribute("Pix", true)
	local body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = z }, hold)
	local edge = strips(hold, z, C.Ink)
	local top = make("Frame", { Name = "Top", ZIndex = z }, body)
	local foot = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = z }, body)
	local ring, sweep, run -- (made the first time they are needed)
	local over, down = false, false
	local function draw()
		if b.BackgroundTransparency ~= 1 then -- the screen made it more or less solid: the plate does that
			see = b.BackgroundTransparency
			b.BackgroundTransparency = 1
		end
		local u = px()
		local off = b:GetAttribute("Off") == true
		local over = over or b:GetAttribute("Focus") == true -- (the keyboard's or the pad's choice looks like the pointer's)
		local base = off and T.Off or Theme.Fill(b.BackgroundColor3)
		local col = down and base:Lerp(C.Ink, 0.25) or (over and base:Lerp(WHITE, 0.08) or base)
		body.BackgroundColor3, body.BackgroundTransparency = col, see
		local flat = off or down
		top.BackgroundColor3, foot.BackgroundColor3 = flat and Theme.Dark(col) or Theme.Light(col), Theme.Dark(col)
		top.BackgroundTransparency, foot.BackgroundTransparency = math.max(see, off and 1 or 0), math.max(see, off and 1 or 0)
		top.Size, foot.Size = UDim2.new(1, 0, 0, u), UDim2.new(1, 0, 0, 2 * u)
		fit(edge, u, 2)
		local picked = stroke and stroke.Color ~= C.Ink and stroke.Transparency < 0.5
		tint(edge, C.Ink, see >= 0.95 and 1 or 0)
		local lit = (over and not off) and C.Cyan or (picked and stroke.Color) or nil
		if lit and not ring then
			ring = strips(hold, z, lit)
		end
		if ring then
			fit(ring, u, 1, 2)
			tint(ring, lit or C.Cyan, lit and 0 or 1)
		end
		local lift = off and 0 or (down and 2 * u) or (over and -2 * u) or 0
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, lift), UDim.new(0, -lift)
	end
	all[b] = draw
	b.Destroying:Connect(function()
		all[b] = nil
	end)
	Theme.Stale = true
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency" }) do
		b:GetPropertyChangedSignal(p):Connect(draw)
	end
	pcall(function()
		b:GetAttributeChangedSignal("Off"):Connect(draw)
		b:GetAttributeChangedSignal("Focus"):Connect(draw)
	end)
	if stroke then
		stroke:GetPropertyChangedSignal("Color"):Connect(draw)
	end
	-- the light that runs over the plate once when the pointer comes
	local function shine()
		if not Theme.Anim or Theme.Still or b:GetAttribute("Off") then
			return
		end
		sweep = sweep or make("Frame", { Name = "Sweep", BackgroundColor3 = WHITE, BackgroundTransparency = 0.75, Visible = false, ZIndex = z }, body)
		if run then
			run:Cancel()
		end
		sweep.Visible = true
		run = Theme.Anim(Theme.Motion.Medium, function(t)
			sweep.Size = UDim2.new(0, 8 * px(), 1, 0)
			sweep.Position = UDim2.new(t * 1.1 - 0.05, 0, 0, 0)
		end, function()
			sweep.Visible = false
		end)
	end
	local function set(o, d)
		return function()
			down = d
			if o ~= nil and o ~= over then
				over = o
				if o then
					shine()
				end
			end
			draw()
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
end

-- A BAR (health, meter): layers inside f, which stays as the place it takes. Draw it with m:Draw({ { share, color }, ... }),
-- the lowest layer first; nothing is touched while nothing changed.
-- o = { Right = grows from the right edge, Layers, Track, Edge = colours, Slant = cut ends, Chunks = n (gaps between n parts) }
local function steps(list) -- hard steps of light: a bar's bevel in one gradient
	local k = {}
	for i, e in ipairs(list) do
		table.insert(k, ColorSequenceKeypoint.new(e[1], e[3]))
		table.insert(k, ColorSequenceKeypoint.new(i == #list and 1 or e[2] - 0.001, e[3]))
	end
	return ColorSequence.new(k)
end
local GLOSS = steps({ { 0, 0.22, Color3.new(1, 1, 1) }, { 0.22, 0.72, Color3.fromRGB(222, 222, 222) }, { 0.72, 1, Color3.fromRGB(158, 156, 166) } })
function Theme.Meter(f, o)
	local m = { K = {}, Col = {}, Fill = {} }
	local n, z = o.Layers or 1, o.ZIndex or f.ZIndex
	local hold = make("Frame", { Name = "Slant", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, f)
	hold:SetAttribute("Pix", true)
	-- cut ends: the bar is made of ROWS strips, each a pixel further out than the one above it
	local ROWS = o.Slant and 3 or 1
	local track, edge = o.Track or T.WoodDark, o.Edge or C.Ink
	m.Rows, m.Ink = {}, {}
	for r = 1, ROWS do
		m.Ink[r] = make("Frame", { Name = "Ink", BackgroundColor3 = edge, ZIndex = z }, hold)
	end
	if ROWS == 1 then
		m.Ink[2] = make("Frame", { Name = "Ink", BackgroundColor3 = edge, ZIndex = z }, hold)
	end
	for r = 1, ROWS do
		m.Rows[r] = make("Frame", { Name = "Row", BackgroundColor3 = track, ZIndex = z }, hold)
	end
	m.Track = m.Rows[1]
	for l = 1, n do
		m.Fill[l] = {}
		for r = 1, ROWS do
			local e = make("Frame", { Name = "Fill" .. l, BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(o.Right and 1 or 0, 0), Position = UDim2.fromScale(o.Right and 1 or 0, 0), Size = UDim2.fromScale(0, 1), ZIndex = z }, m.Rows[r])
			if l == n and ROWS == 1 then
				make("UIGradient", { Name = "Gloss", Rotation = 90, Color = GLOSS }, e)
			end
			m.Fill[l][r] = e
		end
	end
	local gaps = {}
	for i = 1, (o.Chunks or 1) - 1 do
		gaps[i] = make("Frame", { Name = "Gap", BackgroundColor3 = edge, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(i / o.Chunks, 0), ZIndex = z }, hold)
	end
	local function place()
		local u = px()
		local w = (o.Thin and 1 or 2) * u
		if ROWS == 1 then -- (two crossing plates: the notched corners)
			m.Ink[1].Position, m.Ink[1].Size = UDim2.fromOffset(-w, 0), UDim2.new(1, 2 * w, 1, 0)
			m.Ink[2].Position, m.Ink[2].Size = UDim2.fromOffset(0, -w), UDim2.new(1, 0, 1, 2 * w)
			m.Rows[1].Size = UDim2.fromScale(1, 1)
		else
			local tall = math.max(3, math.floor(f.AbsoluteSize.Y + 0.5))
			for r = 1, ROWS do
				local x = (o.Right and r - 1 or ROWS - r) * u
				local y0, y1 = math.floor((r - 1) * tall / ROWS + 0.5), math.floor(r * tall / ROWS + 0.5)
				m.Rows[r].Position, m.Rows[r].Size = UDim2.fromOffset(x, y0), UDim2.new(1, -(ROWS - 1) * u, 0, y1 - y0)
				local up, low = r == 1 and w or 0, r == ROWS and w or 0
				m.Ink[r].Position, m.Ink[r].Size = UDim2.fromOffset(x - w, y0 - up), UDim2.new(1, 2 * w - (ROWS - 1) * u, 0, y1 - y0 + up + low)
			end
		end
		for _, g in ipairs(gaps) do
			g.Size = UDim2.new(0, 2 * u, 1, 0)
		end
	end
	function m:Edge(color)
		if self.EdgeNow ~= color then
			self.EdgeNow = color
			for _, i in ipairs(self.Ink) do
				i.BackgroundColor3 = color
			end
		end
	end
	function m:Draw(layers)
		for l, e in ipairs(layers) do
			local k = math.clamp(e[1], 0, 1)
			if self.K[l] ~= k then
				self.K[l] = k
				for _, row in ipairs(self.Fill[l]) do
					row.Size = UDim2.fromScale(k, 1)
					row.Visible = k > 0.002
				end
			end
			if self.Col[l] ~= e[2] then
				self.Col[l] = e[2]
				for r, row in ipairs(self.Fill[l]) do
					row.BackgroundColor3 = (ROWS == 1 or l < n) and e[2] or (r == 1 and Theme.Light(e[2]) or (r == ROWS and e[2]:Lerp(C.Ink, 0.28) or e[2]))
				end
			end
		end
	end
	follow(f, place)
	place()
	return m
end

-- A TOUCH BUTTON: a square plate with cut corners. b keeps its colours as data, and ring, its UIStroke, is the rim
function Theme.Octagon(b, ring)
	b:SetAttribute("NoSkin", true)
	b:SetAttribute("Round", true)
	ring.Enabled = false
	local z = b.ZIndex
	local hold = make("Frame", { Name = "PixFrame", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, b)
	hold:SetAttribute("Frame", true)
	hold:SetAttribute("Pix", true)
	local see = b.BackgroundTransparency
	-- five bands make the cut corners: the rim behind, the plate in front
	local rim, plate = {}, {}
	for i = 1, 5 do
		rim[i] = make("Frame", { Name = "Rim", ZIndex = z }, hold)
	end
	for i = 1, 5 do
		plate[i] = make("Frame", { Name = "Plate", ZIndex = z }, hold)
	end
	local shine = make("Frame", { Name = "Top", ZIndex = z }, hold)
	local function bands(list, e, c) -- e = inset, c = half the cut
		local y = { e, e + c, e + 2 * c, -e - 2 * c, -e - c }
		for i, x in ipairs({ e + 2 * c, e + c, e, e + c, e + 2 * c }) do
			list[i].Position = UDim2.new(0, x, i > 3 and 1 or 0, y[i])
			list[i].Size = i == 3 and UDim2.new(1, -2 * x, 1, -2 * e - 4 * c) or UDim2.new(1, -2 * x, 0, c)
		end
	end
	local function draw()
		if b.BackgroundTransparency ~= 1 then
			see = b.BackgroundTransparency
			b.BackgroundTransparency = 1
		end
		local u = px()
		local c = math.max(1, math.floor(b.AbsoluteSize.X * 0.07 / u + 0.5)) * u
		bands(rim, 0, c)
		bands(plate, 2 * u, c)
		for i = 1, 5 do
			rim[i].BackgroundColor3, rim[i].BackgroundTransparency = ring.Color, ring.Transparency
			plate[i].BackgroundColor3, plate[i].BackgroundTransparency = b.BackgroundColor3, see
		end
		shine.BackgroundColor3, shine.BackgroundTransparency = Theme.Light(b.BackgroundColor3), see
		shine.Position, shine.Size = UDim2.fromOffset(2 * u + 2 * c, 2 * u), UDim2.new(1, -4 * u - 4 * c, 0, u)
	end
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency" }) do
		b:GetPropertyChangedSignal(p):Connect(draw)
	end
	for _, p in ipairs({ "Color", "Transparency" }) do
		ring:GetPropertyChangedSignal(p):Connect(draw)
	end
	follow(b, draw)
	draw()
	return b
end

function Theme.Seal(parent, props)
	local f = make("Frame", { Name = "Seal", BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Theme.Frame(f, { Kind = "Raised" })
	return f
end

-- the red mark before a panel's title: it goes wherever the title and its icon are (phone layouts move them)
function Theme.Hang(box, title, icon)
	local slab = make("Frame", { Name = "TitleSlab", BackgroundColor3 = C.Red, ZIndex = title.ZIndex }, box)
	slab:SetAttribute("Round", true)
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
		local a, b = title.AbsolutePosition - box.AbsolutePosition, title.AbsoluteSize
		local x0, y0, h = a.X, a.Y, b.Y
		if icon and icon.Visible and icon.Parent and icon.AbsoluteSize.X > 0 and icon:IsDescendantOf(box) then
			local i = icon.AbsolutePosition - box.AbsolutePosition
			if i.X <= x0 and i.X >= x0 - icon.AbsoluteSize.X * 3 then
				x0 = i.X
			end
		end
		local wide = 4 * px()
		local pos = UDim2.fromOffset(math.max(0, math.floor(x0 - wide * 2)), math.floor(y0))
		local size = UDim2.fromOffset(wide, math.floor(h))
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
local homeOf = Theme.Notes()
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
