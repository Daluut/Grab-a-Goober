--[[
	THEME  (StarterPlayerScripts.Duels.Theme)   one look for every screen: an arcade cabinet at a night shrine
	Lacquered wood, gold corner fittings, slanted slabs with stepped (pixel) ends, red seals, cream type. The
	drawings it follows are docs/ui (tools/ui_design.py). Nothing here needs an uploaded picture.

	Theme.Size / Grid / Motion / Tone     type sizes (multiples of 8), the 8 px grid, timings, extra colours
	Theme.Button(b)      dress a button as a slab: idle, hover, pressed, selected and off. The screen keeps setting
	                     b.BackgroundColor3 and its UIStroke as before; the slab follows them.
	Theme.Dress(root)    dress every solid button under root (Menu does this for each screen it builds)
	Theme.Board(f)       wood frame and gold corners on a panel (Kit.panel does this)
	Theme.Slab(parent, { Position, Size, Color, Lean }) -> frame      a loose slab (titles, banners); Theme.Paint
	Theme.Meter(f, { Right, Lean, Layers }) -> meter:Draw({ { share, color }, ... })   a slanted health / meter bar
	Theme.Octagon(button, ring)            a pixel octagon for the touch buttons
	Theme.Seal(parent, props) -> frame                                a stamped red seal (put an icon in it)
	Theme.Hang(box, title, icon)                                      the red title slab behind a panel's title
	Theme.Refit()        a few times a second: sizes everything in whole pixels for the screen it is on
	Set the attribute NoSkin = true on a button (or a frame above it) that draws itself.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Theme = {}
local C = DuelConfig.Ui
Theme.Size = { 8, 16, 24, 32, 48 }
Theme.Grid = 8
Theme.Motion = DuelConfig.UiMotion
Theme.Tone = {
	Wood = Color3.fromRGB(126, 74, 48),
	WoodDark = Color3.fromRGB(59, 33, 28),
	GoldDark = Color3.fromRGB(180, 122, 36),
	RedDark = Color3.fromRGB(140, 29, 46),
	RedLight = Color3.fromRGB(232, 90, 82),
	Fire = Color3.fromRGB(255, 168, 62),
	Tan = Color3.fromRGB(205, 180, 138),
	Off = Color3.fromRGB(74, 66, 80),
}
local T = Theme.Tone
local STEPS = 4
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

-- one step of the lean in pixels, for a slab h pixels high
local function stepOf(w, h, lean)
	if lean == 0 or h < 8 or w < h * 1.7 then
		return 0
	end
	return math.max(1, math.floor(h * (lean or 0.24) / (STEPS - 1) + 0.5))
end

-- the pieces of a slab: a dark outline, the body, a lip along the top and a foot along the bottom
local function pieces(parent, z)
	local s = { Out = {}, Body = {} }
	for i = 1, STEPS do
		s.Out[i] = make("Frame", { Name = "Out" .. i, ZIndex = z }, parent)
	end
	for i = 1, STEPS do
		s.Body[i] = make("Frame", { Name = "Body" .. i, ZIndex = z }, parent)
	end
	s.Lip = make("Frame", { Name = "Lip", ZIndex = z }, parent)
	s.Foot = make("Frame", { Name = "Foot", ZIndex = z }, parent)
	return s
end

local function shape(s, w, h, lean, edge)
	local st = stepOf(w, h, lean)
	for i = 1, STEPS do
		local y0, y1 = math.floor(h * (i - 1) / STEPS), math.floor(h * i / STEPS)
		local x0, x1 = (STEPS - i) * st, w - (i - 1) * st
		s.Body[i].Position, s.Body[i].Size = UDim2.fromOffset(x0, y0), UDim2.fromOffset(x1 - x0, y1 - y0)
		local top, bot = i == 1 and edge or 0, i == STEPS and edge or 0
		s.Out[i].Position = UDim2.fromOffset(x0 - edge, y0 - math.max(top, st > 0 and i > 1 and edge or 0))
		s.Out[i].Size = UDim2.fromOffset(x1 - x0 + edge * 2, y1 - y0 + math.max(top, st > 0 and i > 1 and edge or 0) + bot)
	end
	local px = math.max(2, math.floor(h / 22))
	local tl = (STEPS - 1) * st
	s.Lip.Position, s.Lip.Size = UDim2.fromOffset(tl, 0), UDim2.fromOffset(w - tl, px)
	s.Foot.Position, s.Foot.Size = UDim2.fromOffset(0, h - px), UDim2.fromOffset(w - tl, px)
end

local function paint(s, color, edge, t, lip)
	for i = 1, STEPS do
		s.Body[i].BackgroundColor3, s.Body[i].BackgroundTransparency = color, t
		s.Out[i].BackgroundColor3, s.Out[i].BackgroundTransparency = edge, t
	end
	local dark = light(color) < 0.24
	s.Lip.BackgroundColor3 = lip or (dark and T.GoldDark or mix(color, WHITE, 0.4))
	s.Foot.BackgroundColor3 = mix(color, BLACK, 0.45)
	s.Lip.BackgroundTransparency, s.Foot.BackgroundTransparency = t, t
end

-- A LOOSE SLAB --------------------------------------------------------------------------------------------
function Theme.Slab(parent, o)
	local f = make("Frame", { Name = o.Name or "Slab", BackgroundTransparency = 1, Position = o.Position or UDim2.new(), Size = o.Size or UDim2.fromScale(1, 1), AnchorPoint = o.AnchorPoint or Vector2.zero, ZIndex = o.ZIndex or 1 }, parent)
	local s = pieces(f, o.ZIndex or 1)
	s.Lean, s.Edge = o.Lean, o.Edge or 2
	Theme.Slabs[f] = s
	paint(s, o.Color or C.Red, o.EdgeColor or C.Ink, o.Transparency or 0, o.Lip)
	local lw, lh
	follow(f, function()
		local a = f.AbsoluteSize
		if a.X ~= lw or a.Y ~= lh then
			lw, lh = a.X, a.Y
			shape(s, math.floor(a.X), math.floor(a.Y), s.Lean, s.Edge)
		end
	end)
	all[f]()
	return f
end
Theme.Slabs = setmetatable({}, { __mode = "k" })
function Theme.Paint(f, color, transparency, edge)
	local s = Theme.Slabs[f]
	if s then
		paint(s, color, edge or C.Ink, transparency or 0)
	end
end

-- A BUTTON ------------------------------------------------------------------------------------------------
function Theme.Button(b, lean)
	if b:GetAttribute("Skinned") then
		return
	end
	b:SetAttribute("Skinned", true)
	local z = b.ZIndex
	for _, c in ipairs(b:GetDescendants()) do -- what the button holds goes over the slab
		if c:IsA("GuiObject") then
			c.ZIndex += 1
		end
	end
	local see = b.BackgroundTransparency
	local stroke = b:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = false
	end
	local hold = make("Frame", { Name = "SkinSlab", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, b)
	local s = pieces(hold, z)
	local over, down = false, false
	local lw, lh, lc, ls, le, lt
	local function draw()
		if b.BackgroundTransparency ~= 1 then -- the screen made it more or less solid: the slab does that
			see = b.BackgroundTransparency
			b.BackgroundTransparency = 1
		end
		local a = b.AbsoluteSize
		local th = stroke and math.clamp(math.floor(stroke.Thickness + 0.5), 2, 4) or 2
		if a.X ~= lw or a.Y ~= lh or th ~= lt then
			lw, lh, lt = a.X, a.Y, th
			shape(s, math.floor(a.X), math.floor(a.Y), lean, th)
		end
		local state = (over and 1 or 0) + (down and 2 or 0)
		local edge = stroke and stroke.Color or C.Ink
		if b.BackgroundColor3 ~= lc or state ~= ls or edge ~= le or see ~= s.See then
			lc, ls, le, s.See = b.BackgroundColor3, state, edge, see
			local col = down and mix(lc, BLACK, 0.3) or (over and mix(lc, T.Fire, light(lc) < 0.24 and 0.28 or 0.18) or lc)
			paint(s, col, over and T.Fire or edge, see, over and C.Gold or nil)
			hold.Position = UDim2.fromOffset(0, down and 2 or 0)
		end
	end
	all[b] = draw
	Theme.Stale = true
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency", "AbsoluteSize" }) do
		b:GetPropertyChangedSignal(p):Connect(draw)
	end
	if stroke then
		stroke:GetPropertyChangedSignal("Color"):Connect(draw)
	end
	local function set(o, d)
		return function()
			if o ~= nil then
				over = o
			end
			down = d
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

-- A PANEL ---------------------------------------------------------------------------------------------------
-- wood rails inside the dark edge and a gold fitting with a red stud on each corner (none on a small panel)
function Theme.Board(f)
	local rails, corners = {}, {}
	for i = 1, 4 do
		rails[i] = make("Frame", { Name = "Rail" .. i, BackgroundColor3 = i % 2 == 0 and T.WoodDark or T.Wood, ZIndex = f.ZIndex }, f)
		rails[i]:SetAttribute("Frame", true)
	end
	for i = 1, 4 do
		local g = make("Frame", { Name = "Fit" .. i, BackgroundColor3 = T.GoldDark, ZIndex = f.ZIndex }, f)
		make("Frame", { Name = "Top", BackgroundColor3 = C.Gold, Size = UDim2.new(1, -2, 1, -2), ZIndex = f.ZIndex }, g)
		make("Frame", { Name = "Stud", BackgroundColor3 = T.RedDark, Position = UDim2.fromScale(0.34, 0.34), Size = UDim2.fromScale(0.32, 0.32), ZIndex = f.ZIndex }, g)
		g:SetAttribute("Frame", true)
		corners[i] = g
	end
	local lw, lh
	follow(f, function()
		local a = f.AbsoluteSize
		if a.X == lw and a.Y == lh then
			return
		end
		lw, lh = a.X, a.Y
		local r = a.Y < 120 and 2 or 4
		local g = math.clamp(math.floor(a.Y / 60) * 2, 10, 18)
		rails[1].Position, rails[1].Size = UDim2.new(), UDim2.new(1, 0, 0, r)
		rails[2].Position, rails[2].Size = UDim2.new(0, 0, 1, -r), UDim2.new(1, 0, 0, r)
		rails[3].Position, rails[3].Size = UDim2.new(), UDim2.new(0, r, 1, 0)
		rails[4].Position, rails[4].Size = UDim2.new(1, -r, 0, 0), UDim2.new(0, r, 1, 0)
		for i, c in ipairs(corners) do
			local right, low = i % 2 == 0, i > 2
			c.Visible = a.Y >= 120
			c.Position = UDim2.new(right and 1 or 0, right and -g or 0, low and 1 or 0, low and -g or 0)
			c.Size = UDim2.fromOffset(g, g)
		end
	end)
	all[f]()
end

-- A SLANTED BAR (health, meter): four stepped rows inside f, which stays as the place it takes. Draw it with
-- m:Draw({ { share, color }, ... }), the lowest layer first; nothing is touched while nothing changed.
-- o = { Right = grows from the right edge and leans the other way, Lean, Layers, Track, Edge = colour }
function Theme.Meter(f, o)
	local m = { K = {}, Col = {}, Rows = {} }
	local n, z = o.Layers or 1, o.ZIndex or f.ZIndex
	local hold = make("Frame", { Name = "Slant", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, f)
	for i = 1, STEPS do
		m.Rows[i] = { Out = make("Frame", { Name = "Out" .. i, BackgroundColor3 = o.Edge or C.Ink, ZIndex = z }, hold), Fill = {} }
	end
	for i = 1, STEPS do
		m.Rows[i].Track = make("Frame", { Name = "Track" .. i, BackgroundColor3 = o.Track or T.WoodDark, ZIndex = z }, hold)
	end
	for l = 1, n do
		for i = 1, STEPS do
			m.Rows[i].Fill[l] = make("Frame", { Name = "Fill" .. l .. "_" .. i, BackgroundColor3 = C.Gold, ZIndex = z }, hold)
		end
	end
	m.Lip = make("Frame", { Name = "Lit", BackgroundColor3 = WHITE, BackgroundTransparency = 0.45, ZIndex = z }, hold)
	local lw, lh, st = 0, 0, 0
	local function fill(l)
		local k = m.K[l] or 0
		for i, r in ipairs(m.Rows) do
			local w = lw - (STEPS - 1) * st
			local x0 = o.Right and (i - 1) * st or (STEPS - i) * st
			local len = math.floor(w * k + 0.5)
			local y0, y1 = math.floor(lh * (i - 1) / STEPS), math.floor(lh * i / STEPS)
			r.Fill[l].Position = UDim2.fromOffset(o.Right and x0 + w - len or x0, y0)
			r.Fill[l].Size = UDim2.fromOffset(len, y1 - y0)
			if l == n and i == 1 then
				m.Lip.Position, m.Lip.Size = r.Fill[l].Position, UDim2.fromOffset(len, math.max(2, math.floor(lh / 9)))
			end
		end
	end
	function m:Fit()
		local a = f.AbsoluteSize
		local w, h = math.floor(a.X), math.floor(a.Y)
		if w == lw and h == lh then
			return
		end
		lw, lh = w, h
		st = math.max(1, math.floor(h * (o.Lean or 0.6) / (STEPS - 1) + 0.5))
		for i, r in ipairs(self.Rows) do
			local x0 = o.Right and (i - 1) * st or (STEPS - i) * st
			local y0, y1 = math.floor(h * (i - 1) / STEPS), math.floor(h * i / STEPS)
			local bw = w - (STEPS - 1) * st
			r.Track.Position, r.Track.Size = UDim2.fromOffset(x0, y0), UDim2.fromOffset(bw, y1 - y0)
			r.Out.Position, r.Out.Size = UDim2.fromOffset(x0 - 3, y0 - 3), UDim2.fromOffset(bw + 6, y1 - y0 + 6)
		end
		for l = 1, n do
			fill(l)
		end
	end
	function m:Draw(layers)
		if lw == 0 then
			self:Fit()
		end
		for l, e in ipairs(layers) do
			if self.K[l] ~= e[1] then
				self.K[l] = e[1]
				fill(l)
			end
			if self.Col[l] ~= e[2] then
				self.Col[l] = e[2]
				for _, r in ipairs(self.Rows) do
					r.Fill[l].BackgroundColor3 = e[2]
				end
			end
		end
	end
	follow(f, function()
		m:Fit()
	end)
	return m
end

-- A PIXEL OCTAGON (the touch buttons): three rows and a stepped rim that never lie on top of each other, so they
-- can be see-through. b keeps its colours as data; ring is its UIStroke (colour, thickness and transparency are read)
function Theme.Octagon(b, ring)
	local z = b.ZIndex
	local hold = make("Frame", { Name = "Oct", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, b)
	local rows, rim = {}, {}
	for i = 1, 3 do
		rows[i] = make("Frame", { Name = "Row" .. i, ZIndex = z }, hold)
	end
	for i = 1, 12 do
		rim[i] = make("Frame", { Name = "Rim" .. i, ZIndex = z }, hold)
	end
	b:SetAttribute("NoSkin", true)
	ring.Enabled = false
	local see, lw, lh, lt = b.BackgroundTransparency, 0, 0, 0
	local function draw()
		if b.BackgroundTransparency ~= 1 then
			see = b.BackgroundTransparency
			b.BackgroundTransparency = 1
		end
		local w, h = math.floor(b.AbsoluteSize.X), math.floor(b.AbsoluteSize.Y)
		local t = math.max(2, math.floor(ring.Thickness + 0.5))
		if w ~= lw or h ~= lh or t ~= lt then
			lw, lh, lt = w, h, t
			local c = math.floor(math.min(w, h) * 0.17)
			for i, r in ipairs({ { c, 0, w - 2 * c, c }, { 0, c, w, h - 2 * c }, { c, h - c, w - 2 * c, c } }) do
				rows[i].Position, rows[i].Size = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(r[3], r[4])
			end
			local e = {
				{ c - t, -t, w - 2 * c + 2 * t, t }, { c - t, h, w - 2 * c + 2 * t, t }, -- top, foot
				{ -t, c - t, t, h - 2 * c + 2 * t }, { w, c - t, t, h - 2 * c + 2 * t }, -- sides
				{ 0, c - t, c, t }, { w - c, c - t, c, t }, { 0, h - c, c, t }, { w - c, h - c, c, t }, -- the steps
				{ c - t, 0, t, c - t }, { w - c, 0, t, c - t }, { c - t, h - c + t, t, c - t }, { w - c, h - c + t, t, c - t },
			}
			for i, r in ipairs(e) do
				rim[i].Position, rim[i].Size = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(r[3], r[4])
			end
		end
		for _, f in ipairs(rows) do
			f.BackgroundColor3, f.BackgroundTransparency = b.BackgroundColor3, see
		end
		for _, f in ipairs(rim) do
			f.BackgroundColor3, f.BackgroundTransparency = ring.Color, ring.Transparency
		end
	end
	follow(b, draw)
	for _, p in ipairs({ "BackgroundColor3", "BackgroundTransparency" }) do
		b:GetPropertyChangedSignal(p):Connect(draw)
	end
	for _, p in ipairs({ "Color", "Thickness", "Transparency" }) do
		ring:GetPropertyChangedSignal(p):Connect(draw)
	end
	draw()
	return hold
end

function Theme.Seal(parent, props)
	local f = make("Frame", { Name = "Seal", BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	make("Frame", { Name = "Lip", BackgroundColor3 = T.RedLight, Size = UDim2.fromScale(1, 0.08), ZIndex = f.ZIndex }, f)
	make("Frame", { Name = "Foot", BackgroundColor3 = T.RedDark, Position = UDim2.fromScale(0, 0.9), Size = UDim2.fromScale(1, 0.1), ZIndex = f.ZIndex }, f)
	make("UIStroke", { Color = C.Ink, Thickness = 2 }, f)
	return f
end

-- the red slab a panel's title hangs on: it goes wherever the title and its icon are (phone layouts move them)
function Theme.Hang(box, title, icon)
	local slab = Theme.Slab(box, { Name = "TitleSlab", Color = C.Red, Lean = 0.3, ZIndex = title.ZIndex })
	title.ZIndex += 1
	if icon then
		icon.ZIndex += 1
		for _, p in ipairs(icon:GetDescendants()) do
			if p:IsA("GuiObject") then
				p.ZIndex += 1
			end
		end
	end
	local fit = all[slab]
	all[slab] = function()
		local n = math.max(1, utf8.len(title.Text) or #title.Text)
		local a, b = title.AbsolutePosition - box.AbsolutePosition, title.AbsoluteSize
		local px = math.min(b.Y, b.X / n)
		local x0, y0, h = a.X, a.Y, b.Y
		if icon and icon.Visible and icon.Parent and icon.AbsoluteSize.X > 0 and icon:IsDescendantOf(box) then
			local i = icon.AbsolutePosition - box.AbsolutePosition
			if i.X <= x0 and i.X >= x0 - icon.AbsoluteSize.X * 3 then
				x0 = i.X
			end
		end
		local pad = math.floor(h * 0.5)
		local pos = UDim2.fromOffset(math.floor(x0 - pad), math.floor(y0 - h * 0.28))
		local size = UDim2.fromOffset(math.floor(a.X + px * n - x0 + pad * 2.2), math.floor(h * 1.56))
		if slab.Position ~= pos then
			slab.Position = pos
		end
		if slab.Size ~= size then
			slab.Size = size
		end
		slab.Visible = title.Visible and title.Parent ~= nil and title:IsDescendantOf(box) and title:FindFirstAncestor("PhoneAside") == nil -- (put away on a phone)
		fit()
	end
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
