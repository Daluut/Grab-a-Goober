--[[
	UI KIT  (StarterPlayerScripts.Duels.UIKit)   - the shared parts of every duel screen
	Everything sits on the 640 x 360 pixel canvas (DuelConfig.UiCanvas); Kit.Unit says how many screen pixels one UI
	pixel is. The pixel font is set only at 8, 16, 24, 32 or 48 UI pixels; words that do not fit at 8, and sentences,
	are set in the readable font. No text is ever TextScaled.

	Kit.make(class, props, parent)          Kit.panel(parent, props)
	Kit.text(parent, props)                 a label: the largest pixel size that fits its box (else the readable font)
	Kit.prose(parent, props)                a sentence: the readable font, 8 to 12 UI pixels
	Kit.icon(parent, name, color, props)    names: see Kit.Icons (11 x 11, three tones, an Ink outline)
	Kit.place(o, x, y, w, h)                puts o at UI pixels inside its parent (whose size in UI pixels is its Canvas)
	Kit.canvas(o, w, h)                     says how many UI pixels wide and high o is
	Kit.keycap(parent, "ENTER", x, y, props) -> cap, width   a key at UI pixels; shows the pad's button when one is used
	Kit.anim(duration, fn(t), done)         t eases 0 -> 1 (out-cubic); returns a handle with :Cancel()
	Kit.step(now)                           the menu router calls this every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}
Kit.Theme = Theme
Kit.C = DuelConfig.Ui
local C = Kit.C

local okFace, PIXEL = pcall(function()
	return Font.new("rbxasset://fonts/families/PressStart2P.json")
end)
-- the readable typeface: Montserrat, heavy for labels, lighter for sentences (it ships with Roblox)
local okUi, CLEAN, SOFT = pcall(function()
	local family = "rbxasset://fonts/families/Montserrat.json"
	return Font.new(family, Enum.FontWeight.ExtraBold), Font.new(family, Enum.FontWeight.SemiBold)
end)

function Kit.make(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	if class == "UIStroke" then
		o.LineJoinMode = Enum.LineJoinMode.Miter
		if parent and parent:IsA("GuiObject") then
			Kit.stroke(o, parent)
		end
	end
	return o
end

-- an outline is one UI pixel (round a word) or as many as it was given for (round a box: 3 at 1080 high = 1 UI pixel)
local strokes = Theme.Notes()
local function strokeSize(s, isText)
	s.Thickness = isText and Theme.Px() or math.max(1, math.floor((strokes[s] or 3) * Theme.U / 3 + 0.5))
end
function Kit.stroke(s, parent)
	local isText = (parent:IsA("TextLabel") or parent:IsA("TextButton")) and s.ApplyStrokeMode ~= Enum.ApplyStrokeMode.Border and parent.Text ~= ""
	strokes[s] = s.Thickness
	s:SetAttribute("Word", isText or nil)
	strokeSize(s, isText)
end

local function setFace(t, face)
	if t:GetAttribute("Now") == face then
		return
	end
	t:SetAttribute("Now", face)
	t:SetAttribute("Pixel", face == "pixel" or nil)
	t:SetAttribute("Clean", face == "clean" or nil)
	t:SetAttribute("Prose", face == "prose" or nil)
	if Kit.PlainFont then
		t.Font = face == "prose" and Enum.Font.GothamMedium or Enum.Font.GothamBold
		return
	end
	pcall(function()
		t.FontFace = face == "pixel" and PIXEL or (face == "clean" and CLEAN or SOFT)
	end)
end
Kit.setFace = setFace
-- words that change their font for good or for one layout (Phone): "prose", "auto"
function Kit.useFace(t, face)
	if t:GetAttribute("Face") ~= face then
		t:SetAttribute("Face", face)
		setFace(t, (face == "clean" or face == "prose") and face or "pixel")
		Kit.sizeText(t)
	end
end

-- THE PIXEL FONT'S REAL SIZE. Roblox's TextSize is the height of a line; the pixel font's letters are only Theme.Em of it
-- wide and tall. All sizes here are the letters' own; this turns one into the TextSize that draws it (Roblox stops at 100)
Theme.Em = DuelConfig.UiType.Em -- (measured again on the device: Kit.CheckFont)
function Kit.wordSize(t, size)
	if Kit.PlainFont or not t:GetAttribute("Pixel") then
		return size
	end
	return math.min(100, math.floor(size / Theme.Em + 0.5))
end

-- a label. It takes the largest step of the pixel font that fits its box; when 8 UI pixels do not fit, the readable
-- font (Pixel = true: never, the pixel font then goes smaller; Face = "clean" / "prose": always)
function Kit.text(parent, props)
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextWrapped = false, Font = Enum.Font.Arcade }, nil)
	t:SetAttribute("Face", props.Face or (props.Pixel and "only") or "auto")
	setFace(t, (props.Face == "clean" or props.Face == "prose") and props.Face or "pixel")
	local sized = props.TextScaled ~= false
	for k, v in pairs(props) do
		if k ~= "Pixel" and k ~= "Face" and k ~= "TextScaled" then
			t[k] = v
		end
	end
	if sized then
		t:SetAttribute("Sized", true)
	elseif props.TextSize then
		t.TextSize = Kit.wordSize(t, props.TextSize)
	end
	t.Parent = parent
	Kit.watchWords(t)
	return t
end

-- the words a label shows, without the marks of RichText (NameTag): what is measured, and what a shadow repeats
function Kit.words(t)
	if not t.RichText then
		return t.Text
	end
	return (t.Text:gsub("<[^>]*>", ""):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&"))
end

-- a box people type in
function Kit.field(t)
	t:SetAttribute("Clean", true)
	pcall(function()
		t.FontFace = CLEAN
	end)
	return t
end

-- a sentence people read (a story, a note, a description)
function Kit.prose(parent, props)
	local p = { TextXAlignment = Enum.TextXAlignment.Left, Face = "prose", TextWrapped = true }
	for k, v in pairs(props) do
		p[k] = v
	end
	return Kit.text(parent, p)
end

-- PLACES IN UI PIXELS. The stage is 640 x 360; a part placed with Kit.place knows its own size, so what is in it is
-- placed in UI pixels too. It is written as shares of the parent, so it holds at every scale.
local canvas = Theme.Notes()
function Kit.canvas(o, w, h)
	canvas[o] = { w, h }
	return o
end
function Kit.sizeOf(o)
	local c = canvas[o]
	return c and c[1] or DuelConfig.UiCanvas.W, c and c[2] or DuelConfig.UiCanvas.H
end
function Kit.at(parent, x, y, w, h) -- Position, Size
	local W, H = Kit.sizeOf(parent)
	return UDim2.fromScale(x / W, y / H), UDim2.fromScale(w / W, h / H)
end
function Kit.place(o, x, y, w, h)
	o.Position, o.Size = Kit.at(o.Parent, x, y, w, h)
	canvas[o] = { w, h }
	return o
end

-- a panel in its pixel frame (Theme.Frame). Kind = Panel, Raised, Inset, Accent (Bar = its colour)
function Kit.panel(parent, props)
	local kind, bar = props.Kind, props.Bar
	props.Kind, props.Bar = nil, nil
	local f = Kit.make("Frame", { BackgroundColor3 = kind == "Inset" and Theme.Tone.WoodDark or (kind == "Raised" and C.Plum or C.Coal) }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Theme.Frame(f, { Kind = kind or "Panel", Bar = bar })
	return f
end

-- a whole menu page: its box, and in it (drawn first) the holder of the shade and the panels its layout names (Desk)
function Kit.page(stage, props)
	local box = Kit.panel(stage, props)
	Kit.make("Frame", { Name = "PageBack", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1) }, box)
	return box
end

-- a big title: a hard drop shadow one UI pixel down (its own outline is a UIStroke)
function Kit.shadow(t)
	local s = Kit.make("TextLabel", { Name = t.Name .. "Shadow", BackgroundTransparency = 1, TextColor3 = C.Ink, ZIndex = t.ZIndex }, t.Parent)
	s:SetAttribute("Shadow", true)
	local k = Kit.make("UIStroke", { Color = C.Ink }, s)
	k:SetAttribute("Word", true)
	local function follow()
		local u = Theme.Px()
		s.Text, s.TextSize, s.FontFace, s.TextWrapped = Kit.words(t), t.TextSize, t.FontFace, t.TextWrapped
		s.TextXAlignment, s.TextYAlignment, s.AnchorPoint = t.TextXAlignment, t.TextYAlignment, t.AnchorPoint
		s.Size, s.Position = t.Size, t.Position + UDim2.fromOffset(0, 2 * u)
		s.Visible, s.TextTransparency, k.Transparency = t.Visible, t.TextTransparency, t.TextTransparency
		s:SetAttribute("Pixel", t:GetAttribute("Pixel"))
		s:SetAttribute("Clean", t:GetAttribute("Clean"))
		k.Thickness = u
	end
	for _, p in ipairs({ "Text", "TextSize", "Position", "Size", "Visible", "TextTransparency", "FontFace" }) do
		t:GetPropertyChangedSignal(p):Connect(follow)
	end
	t.ZIndex += 1
	follow()
	return s
end

-- the one header every panel screen uses: a pixel icon, the title, an optional dim line under it and an
-- accent rule that fades to the right. Aspect = the box's width / height in pixels (keeps the icon square).
-- Kit.header(box, { Title = "SETTINGS", Icon = "Gear", Color = C.Gold, Sub = "...", Aspect = 1.27 }) -> parts
function Kit.header(box, o)
	local h = o.Height or 0.065
	local w = h / (o.Aspect or 1)
	local x, y = o.X or 0.05, o.Y or 0.035
	local col = o.Color or C.Gold
	local parts = {}
	-- (the title is cream on its red slab, the icon keeps the colour)
	parts.Icon = Kit.icon(box, o.Icon or "Star", col, { Name = "HeadIcon", Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) })
	parts.Title = Kit.text(box, { Name = o.Name or "Title", Text = o.Title, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + w + 0.015, y + h * 0.08), Size = UDim2.fromScale(o.Width or 0.6, h * 0.84) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, parts.Title)
	parts.Slab = Theme.Hang(box, parts.Title, parts.Icon)
	local ry = y + h + 0.02
	if o.Sub then
		parts.Sub = Kit.text(box, { Name = "Note", Text = o.Sub, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x, ry), Size = UDim2.fromScale(0.8, 0.028) })
		ry += 0.042
	end
	if o.NoRule then
		parts.Bottom = ry
		return parts
	end
	parts.Rule = Kit.make("Frame", { Name = "Rule", BackgroundColor3 = o.Rule or C.Red, Position = UDim2.fromScale(x, ry), Size = UDim2.fromScale(1 - 2 * x, 0.005) }, box)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.3), NumberSequenceKeypoint.new(1, 1) }) }, parts.Rule)
	parts.Bottom = ry + 0.005
	return parts
end

-- a title that hangs over the top edge of a big panel, on its red slab (phones have no room for it: Phone.lua
-- puts "HeadTitle" and "HeadIcon" away)
function Kit.headline(box, title, icon)
	local ic = Kit.icon(box, icon, C.Gold, { Name = "HeadIcon", Position = UDim2.new(0, 22, 0, -46), Size = UDim2.fromOffset(30, 30), ZIndex = 3 })
	local t = Kit.text(box, { Name = "HeadTitle", Text = title, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 64, 0, -44), Size = UDim2.fromOffset(#title * 26, 26), ZIndex = 3 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, t)
	return Theme.Hang(box, t, ic)
end

-- a panel's entrance: it rises a little into place and settles (every screen's Box, from Menu.Go)
function Kit.enter(obj)
	local home = obj:GetAttribute("HomeY")
	if home == nil then
		home = obj.Position.Y.Scale
		obj:SetAttribute("HomeY", home)
	end
	local p = obj.Position
	if Kit.ReduceMotion then
		obj.Position = UDim2.new(p.X.Scale, p.X.Offset, home, p.Y.Offset)
		return
	end
	if obj:GetAttribute("Entering") then
		return
	end
	obj:SetAttribute("Entering", true)
	Kit.anim(Theme.Motion.Enter, function(t) -- (8 UI pixels, in whole pixels)
		obj.Position = UDim2.new(p.X.Scale, p.X.Offset, home, p.Y.Offset + math.floor(Theme.Motion.Slide * (1 - t) + 0.5) * Theme.Px())
	end, function()
		obj:SetAttribute("Entering", nil)
	end)
end

-- 11 x 11 two-tone pixel icons: "#" = the colour, "+" = its shade, "*" = a shine pixel, "." = empty
Kit.Icons = {
	Fight = {
		"#.........#",
		"##*.....*##",
		".##*...*##.",
		"..##*.*##..",
		"...##*##...",
		"....###....",
		"...##+##...",
		".+##...##+.",
		".##.....##.",
		"##.......##",
		"#.........#",
	},
	Select = {
		"..###......",
		".#*###.....",
		".#####.###.",
		"..###.#*###",
		".#####+###.",
		"#*#####+##.",
		"#####.#####",
		"#####+#*###",
		"#####+#####",
		"#+++#.#+++#",
		"...........",
	},
	Train = {
		"...#####...",
		"..#+++++#..",
		".#+#####+#.",
		"#+#.....#+#",
		"#+#.###.#+#",
		"#+#.#*#.#+#",
		"#+#.###.#+#",
		"#+#.....#+#",
		".#+#####+#.",
		"..#+++++#..",
		"...#####...",
	},
	Tutorial = {
		"...........",
		"##*##.##*##",
		"#+++#.#+++#",
		"#####.#####",
		"#+++#.#+++#",
		"#####.#####",
		"#+++#.#+++#",
		"#####.#####",
		"######*####",
		".####+####.",
		"...........",
	},
	Medal = {
		"#+#.....#+#",
		".#+#...#+#.",
		"..#+#.#+#..",
		"...#+#+#...",
		"...#####...",
		"..#*####...",
		".#*#++###..",
		".##+###+#..",
		".##+###+#..",
		"..##+++##..",
		"...#####...",
	},
	Profile = {
		"...#####...",
		"..#*####...",
		"..##.#.##..",
		"..#######..",
		"...##+##...",
		"....###....",
		"..#######..",
		".#*########",
		".##########",
		".####+####.",
		"...........",
	},
	Coin = {
		"...#####...",
		"..#*####+..",
		".#*##+##++.",
		"#*###+###+#",
		"#####+###+#",
		"#####+###+#",
		"#####+###+#",
		"#+###+###+#",
		".#+##+##+#.",
		"..#+++++#..",
		"...#####...",
	},
	Shop = {
		"...........",
		".#########.",
		"##*#*#*#*##",
		"#+#+#+#+#+#",
		".#########.",
		".#.......#.",
		".#.###...#.",
		".#.#*#.#.#.",
		".#.###...#.",
		".#########.",
		"...........",
	},
	Gear = {
		"....###....",
		".#.#####.#.",
		"..#+###+#..",
		".##+...+##.",
		"####.*.####",
		"###..#..###",
		"####...####",
		".##+...+##.",
		"..#+###+#..",
		".#.#####.#.",
		"....###....",
	},
	Credits = {
		"...........",
		".###...###.",
		"#*###.#####",
		"#*#########",
		"###########",
		"#########+#",
		".#######+#.",
		"..#####+#..",
		"...#####...",
		"....###....",
		".....#.....",
	},
	Chat = {
		".#########.",
		"#*#######+#",
		"###########",
		"##.##.##.##",
		"##.##.##.##",
		"###########",
		"#########+#",
		".#########.",
		"...###.....",
		"..##.......",
		"..#........",
	},
	-- touch buttons
	Fist = {
		"...........",
		"...#######.",
		"..#*#*#*###",
		"..#########",
		".####+#+###",
		".#########.",
		".#########.",
		"..#######..",
		"...#####...",
		"...#+++#...",
		"...#####...",
	},
	Heavy = {
		".....#.....",
		".#...#...#.",
		"..#.###.#..",
		"...#####...",
		"..##*#*##..",
		"#####*#####",
		"..#######..",
		"...#####...",
		"..#.###.#..",
		".#...#...#.",
		".....#.....",
	},
	Shield = {
		".#########.",
		"##*######+#",
		"#*#######+#",
		"#########+#",
		"#########+#",
		".########+.",
		".#######+#.",
		"..######+..",
		"...####+...",
		"....##+....",
		".....#.....",
	},
	Up = {
		".....#.....",
		"....###....",
		"...##*##...",
		"..##*.*##..",
		".##.....##.",
		"##...#...##",
		"....###....",
		"...##*##...",
		"..##...##..",
		".##.....##.",
		"##.......##",
	},
	Grab = {
		"...........",
		".#.#.#.....",
		".#*#*#.#...",
		".#####.#...",
		".#####*#...",
		".#######...",
		"##++++##...",
		"#*#####....",
		".#####.....",
		"..###......",
		"...........",
	},
	Burst = {
		"#....#....#",
		".#...#...#.",
		"..#.....#..",
		"....###....",
		"...#*++#...",
		"##.#+.+#.##",
		"...#+++#...",
		"....###....",
		"..#.....#..",
		".#...#...#.",
		"#....#....#",
	},
	Arrow = {
		"##.........",
		"#*##.......",
		"####++.....",
		"#######....",
		"#########..",
		"###########",
		"#########..",
		"#######....",
		"####++.....",
		"#+##.......",
		"##.........",
	},
	Map = {
		"...........",
		"........**.",
		".......****",
		"........**.",
		"....#......",
		"...#*#.....",
		"..#####.#..",
		".######+##.",
		"#######+###",
		"###########",
		"+++++++++++",
	},
	Lock = {
		"...#####...",
		"..#+...+#..",
		".#+.....+#.",
		".#+.....+#.",
		"###########",
		"#*#########",
		"#*###+#####",
		"#####+#####",
		"#####+#####",
		"#+++++++++#",
		"###########",
	},
	Trophy = {
		"..#######..",
		"##*#####+##",
		"#.*#####+.#",
		"#.#*####+.#",
		".######+##.",
		"...####+...",
		"....###....",
		".....#.....",
		"....###....",
		"...##*##...",
		"..#######..",
	},
	Back = {
		".....##....",
		"....#*#....",
		"...##+#....",
		"..#*######.",
		".##########",
		"###########",
		".##########",
		"..#+######.",
		"...##+#....",
		"....###....",
		".....##....",
	},
	Dash = {
		"......##...",
		".......##..",
		"#.##.######",
		"..##*######",
		"#.##+######",
		".......##..",
		"......##...",
		"...........",
		"...........",
		"...........",
		"...........",
	},
	Beam = {
		"...........",
		"...........",
		"##.........",
		"#*#........",
		"#**########",
		"#**********",
		"#**########",
		"#+#........",
		"##.........",
		"...........",
		"...........",
	},
	Trap = {
		"...........",
		".....#.....",
		"....#*#....",
		"...#*.*#...",
		"..#*...*#..",
		".#*..#..*#.",
		"..#+...+#..",
		"...#+.+#...",
		"....#+#....",
		"###########",
		".+++++++++.",
	},
	Blink = {
		"...##......",
		"..#..#.....",
		"...##...##.",
		".#.##..#**#",
		"..#..#..##.",
		"......#.##.",
		"..#..#.####",
		".#.#..#.##.",
		"........##.",
		".#.#...#..#",
		"......##..#",
	},
	Slam = {
		"....###....",
		"....#*#....",
		"....#*#....",
		"....#*#....",
		"..##***##..",
		"...#***#...",
		"....#*#....",
		".#...#...#.",
		"..#.....#..",
		"###########",
		"+++++++++++",
	},
	Wall = {
		"...........",
		".####.####.",
		".#*##.#*##.",
		".####.####.",
		"...........",
		"####.##.###",
		"#*##.##.#*#",
		"####.##.###",
		"...........",
		".####.####.",
		".++++.++++.",
	},
	Wave = {
		"...........",
		"...####....",
		".##*####...",
		"#*##++###..",
		"##+#..+##..",
		"#+#....##..",
		"##.....##..",
		"......##...",
		"...####....",
		"..##+......",
		"...........",
	},
	Rise = {
		".....#.....",
		"....#*#....",
		"...#*###...",
		"..#*#####..",
		".#########.",
		"###+###+###",
		"...#####...",
		"...##+##...",
		"...#####...",
		"...##+##...",
		"...#####...",
	},
	Star = {
		".....#.....",
		"....#*#....",
		"....#*#....",
		"###########",
		".##*######.",
		"..#######..",
		"...#####...",
		"..###+###..",
		"..##...##..",
		".##.....##.",
		"...........",
	},
	Pause = {
		"...........",
		".###...###.",
		".#*#...#*#.",
		".###...###.",
		".###...###.",
		".###...###.",
		".###...###.",
		".###...###.",
		".#+#...#+#.",
		".###...###.",
		"...........",
	},
}

-- mirrored / flipped versions: LEFT from the (right-pointing) Arrow, DOWN from Up
do
	local left, down = {}, {}
	for i, row in ipairs(Kit.Icons.Arrow) do
		left[i] = string.reverse(row)
	end
	for i, row in ipairs(Kit.Icons.Up) do
		down[#Kit.Icons.Up + 1 - i] = row
	end
	Kit.Icons.Left, Kit.Icons.Down = left, down
end

local function tone(color, t)
	if t == "+" then
		return color:Lerp(C.Ink, 0.45)
	elseif t == "*" then
		return color:Lerp(Color3.new(1, 1, 1), 0.65)
	end
	return color
end

-- the bitmap with an Ink outline of one pixel round it (13 x 13), drawn at a whole number of screen pixels per art pixel.
-- Pixels of one tone side by side are one Frame.
local runsOf = {}
local function runs(name)
	if runsOf[name] then
		return runsOf[name]
	end
	local bmp = Kit.Icons[name]
	local n, out = #bmp, {}
	local function at(x, y)
		local row = bmp[y]
		local ch = row and x >= 1 and row:sub(x, x) or ""
		return ch ~= "" and ch ~= "." and ch or nil
	end
	local function scan(kind, get)
		for y = 0, n + 1 do
			local x = 0
			while x <= n + 1 do
				local ch = get(x, y)
				local x0 = x
				x += 1
				if ch then
					while x <= n + 1 and get(x, y) == ch do
						x += 1
					end
					table.insert(out, { x0, y, x - x0, kind or ch })
				end
			end
		end
	end
	scan("o", function(x, y)
		for dy = -1, 1 do
			for dx = -1, 1 do
				if at(x + dx, y + dy) then
					return "o"
				end
			end
		end
		return nil
	end)
	scan(nil, at)
	runsOf[name] = { N = n + 2, List = out }
	return runsOf[name]
end

function Kit.icon(parent, name, color, props)
	name = Kit.Icons[name] and name or "Star"
	local box = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	box:SetAttribute("Icon", name)
	box:SetAttribute("Round", true)
	local art = Kit.make("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = box.ZIndex }, box)
	Kit.drawIcon(box, name, color)
	local n = runs(name).N
	local function fit()
		local s = math.min(box.AbsoluteSize.X, box.AbsoluteSize.Y)
		if s > 0 then
			local k = math.max(1, math.floor(s * 1.12 / n))
			local a = box.AbsoluteSize
			art.Size = UDim2.fromOffset(n * k, n * k)
			art.Position = UDim2.fromOffset(math.floor((a.X - n * k) / 2 + 0.5), math.floor((a.Y - n * k) / 2 + 0.5))
		end
	end
	Theme.Follow(box, fit)
	fit()
	return box
end
function Kit.drawIcon(box, name, color)
	local r = runs(name)
	local n = r.N
	for _, e in ipairs(r.List) do
		local px = Kit.make("Frame", {
			Name = e[4] == "o" and "Rim" or "Px",
			BackgroundColor3 = e[4] == "o" and C.Ink or tone(color, e[4]),
			Position = UDim2.fromScale(e[1] / n, e[2] / n),
			Size = UDim2.fromScale(e[3] / n, 1 / n),
			ZIndex = box.ZIndex, -- (the menus sort by ZIndex alone: a lower one is drawn behind the icon's own chip)
		}, box.Art)
		if e[4] ~= "#" and e[4] ~= "o" then
			px:SetAttribute("Tone", e[4])
		end
	end
end

function Kit.tint(iconBox, color)
	for _, px in ipairs(iconBox.Art:GetChildren()) do
		if px.Name == "Px" then
			px.BackgroundColor3 = tone(color, px:GetAttribute("Tone"))
		end
	end
end

-- PIXEL PLACEMENT: draw w x h art pixels at a WHOLE-NUMBER scale (every art pixel the same number of screen
-- pixels) with the top-left corner on a whole screen pixel. spec = { Box = UDim2 (the space it may fill,
-- relative to the parent), Pos = UDim2, Anchor = Vector2, Scale = n (fixed) | Max = n | Min = n }.
-- Reads the parent's real on-screen rect, so call it again when the screen or the parent changes (the art
-- loops do it every frame). Returns the scale used.
-- Settings > SCREEN SHAKE: when true the camera never shakes (Fx reads it)
Kit.ReduceMotion = false
-- Settings > ACCESS: softer full-screen flashes, larger text, colour-safe player colours
Kit.ReduceFlash = false
Kit.StillMenus = false -- SETTINGS > ACCESS > MENU MOTION STILL: menus without movement (reduced motion)
Kit.ShakeScale = 1 -- SETTINGS: how much the screen shakes, 0..1 (0 also stills the menus: ReduceMotion)
Kit.LiteFx = false -- SETTINGS > ACCESS > EFFECTS LITE: fewer stage particles, fewer effects at once (older phones)
Kit.LargeText = false
Kit.SafeColors = false
Kit.MinText = 15 -- LARGE TEXT: no label smaller than this (pixels)

-- a flash's strongest opacity: softer with REDUCE FLASHES (transparency, 0 = solid)
function Kit.flash(t)
	return Kit.ReduceFlash and math.max(t, 0.75) or t
end

-- P1 / P2 colour (Settings > ACCESS > PLAYER COLOURS)
function Kit.playerColor(slot)
	local set = DuelConfig.PlayerColors[Kit.SafeColors and "Safe" or "Standard"]
	return set[slot] or set[1]
end

-- one UITextSizeConstraint per label ("A11yText") does both jobs: LARGE TEXT's minimum, and an optional cap
-- (Kit.cap) that keeps a group of labels the same size. A cap is given in pixels at 1080 high and follows
-- the screen's height, so the group stays even on a phone too.
Kit.ViewScale = 1
-- THE CLEAN FACE, MEASURED. Its letters differ in width, so a label's size is worked out from the real widths
-- (thousandths of the text size, characters 32 to 126) instead of TextScaled: the same everywhere, words are
-- never broken, and a one-line label may fill its box's whole height (the letters are only 58% of the text size).
local WIDE = { 239,247,379,599,531,736,617,199,303,303,372,500,232,318,232,340,562,332,491,495,574,498,532,518,549,532,232,232,500,500,500,490,850,645,631,599,678,551,527,632,661,278,457,617,500,783,661,694,605,694,607,531,521,645,628,971,605,568,557,319,340,319,500,410,492,515,570,495,573,527,333,578,571,257,263,555,257,857,571,546,570,570,363,449,367,568,509,784,508,509,456,340,258,340,500 }
local function widthOf(s) -- in text sizes
	local w = 0
	for _, code in utf8.codes(s) do
		w += WIDE[code - 31] or 700
	end
	return w / 1000
end
Kit.WidthOf = widthOf
Kit.Grow = 1.36 -- how much taller than its box a one-line label's text size may be
-- the size text gets in a w x h box, and in how many lines
local function measure(text, w, h, most, tall)
	local lines = {}
	for line in string.gmatch(text .. "\n", "(.-)\n") do
		table.insert(lines, line)
	end
	local widest = 0.001
	for _, l in ipairs(lines) do
		widest = math.max(widest, widthOf(l))
	end
	local grow = #lines == 1 and Kit.Grow or 1.1
	local one = math.min(h * grow / #lines, w / widest, most)
	-- more lines, when that makes the words bigger
	local words = 0
	for _ in string.gmatch(text, "%S+") do
		words += 1
	end
	if words < 2 or #lines > 1 or h < 24 then
		return one, #lines
	end
	local best, count = one, 1
	local space = widthOf(" ")
	for size = math.min(math.floor(h / 2.05), math.floor(most)), math.max(6, math.floor(one * ((tall or one < 15 and Kit.Compact()) and 1 or 1.25)) + 1), -1 do
		local n, at, fits = 1, 0, true
		for word in string.gmatch(text, "%S+") do
			local len = widthOf(word) * size
			if len > w then
				fits = false
				break
			end
			if at > 0 and at + space * size + len > w then
				n += 1
				at = len
			else
				at += (at > 0 and space * size or 0) + len
			end
		end
		if fits and n * size <= h then
			best, count = size, n
			break
		end
	end
	return best, count
end
Kit.measure = measure
Theme.WidthOf = function(t) -- how wide a label's words are drawn, in pixels
	local words = Kit.words(t)
	return (t:GetAttribute("Pixel") and (utf8.len(words) or #words) or widthOf(words)) * t.TextSize * (t:GetAttribute("Pixel") and Theme.Em or 1)
end
-- the pixel font in a w x h box: the size of its largest step that fits (every letter is one size wide), and the lines
-- it takes. nil = not even the smallest does
local function pixelFit(text, w, h, most, wrap, only)
	local u = Theme.U
	local em = Theme.Em
	most = math.min(most, 100 * em)
	local list = {}
	for line in string.gmatch(text .. "\n", "(.-)\n") do
		table.insert(list, line)
	end
	local widest, words, longest = 1, 0, 1
	for _, l in ipairs(list) do
		widest = math.max(widest, utf8.len(l) or #l)
	end
	for word in string.gmatch(text, "%S+") do
		words += 1
		longest = math.max(longest, utf8.len(word) or #word)
	end
	local function try(size)
		if (#list - 1) * size / em + size * 0.86 <= h + 0.5 and widest * size <= w + 1 then
			return #list
		end
		if not wrap or words < 2 or #list > 1 or longest * size > w + 1 then
			return nil
		end
		local n, at = 1, 0
		for word in string.gmatch(text, "%S+") do
			local len = (utf8.len(word) or #word) * size
			if at > 0 and at + size + len > w then
				n += 1
				at = len
			else
				at += (at > 0 and size or 0) + len
			end
		end
		n = math.max(n, 2) -- (one line did not fit: double spaces count too)
		return n * size / em <= h + 0.5 and n or nil
	end
	if Kit.Compact() then -- a phone: any whole size a thumb's length away can read
		for size = math.floor(math.min(most, 48 * u)), only and 6 or 14, -1 do
			local n = try(size)
			if n then
				return size, n
			end
		end
		return nil
	end
	local steps = DuelConfig.UiType.Steps
	for i, s in ipairs(steps) do
		local size = math.min(math.floor(s * u + 0.5), 100 * em) -- (a bigger step than Roblox draws: as big as it draws)
		if size <= most + 0.5 or i == #steps then
			local n = try(size)
			if n then
				return size, n
			end
		end
	end
	if only then
		for size = math.floor(math.min(most, 8 * u)), 6, -1 do
			if try(size) == 1 then
				return size, 1
			end
		end
	end
	return nil
end
Kit.pixelFit = pixelFit

local function fitText(t, most)
	local a = t.AbsoluteSize
	if a.X <= 0 or a.Y <= 0 then
		return
	end
	local face, u = t:GetAttribute("Face") or "auto", Theme.U
	local wrap = t.TextWrapped or t:GetAttribute("Wraps") == true
	if t.TextWrapped then
		t:SetAttribute("Wraps", true)
	end
	local size, lines
	if face == "auto" or face == "only" then
		if not Kit.PlainFont then
			size, lines = pixelFit(Kit.words(t), a.X, a.Y, most, wrap, face == "only")
		end
		if size then
			setFace(t, "pixel")
		elseif face == "only" then
			size, lines = 6, 1
		end
	end
	if not size then
		setFace(t, face == "prose" and "prose" or "clean")
		local top = face == "auto" and math.max(10 * u, Kit.Compact() and 17 or 0) or (face == "prose" and math.max(DuelConfig.UiType.Prose[2] * u, 14) or 100)
		size, lines = measure(Kit.words(t), a.X, a.Y, math.min(most, top), wrap and t:GetAttribute("Tall"))
		if face == "prose" and lines == 1 then
			size = math.min(size, a.Y / 1.05)
		end
		size = math.max(Kit.LargeText and math.min(Kit.MinText, most) or 1, math.floor(size))
	end
	local two = lines > 1
	if t.TextWrapped ~= two then
		t.TextWrapped = two
	end
	size = Kit.wordSize(t, size)
	if t.TextSize ~= size then
		t.TextSize = size
	end
end
local function sizeText(t)
	local cap, px = t:GetAttribute("MaxText"), t:GetAttribute("MaxPx")
	local most = 100
	if px then
		most = px
	elseif cap then
		most = math.max(math.floor(cap * Kit.ViewScale + 0.5), Kit.Compact() and 15 or math.floor(10 * Theme.U)) -- (a cap never makes words too small to read)
	end
	if t:GetAttribute("Sized") then
		fitText(t, most)
	end
end
Kit.Labels = Theme.Notes() -- every label sized by its box
local function watchWords(t)
	local function again()
		sizeText(t)
	end
	Kit.Labels[t] = true
	t:GetPropertyChangedSignal("AbsoluteSize"):Connect(again)
	t:GetPropertyChangedSignal("Text"):Connect(again)
	again()
end
Kit.watchWords = watchWords
-- cap one label (or every text under a frame) at px pixels tall on a 1080-high screen
function Kit.cap(target, px)
	local list = { target }
	if not (target:IsA("TextLabel") or target:IsA("TextButton")) then
		list = {}
		for _, d in ipairs(target:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				table.insert(list, d)
			end
		end
	end
	for _, t in ipairs(list) do
		t:SetAttribute("MaxText", px)
		sizeText(t)
	end
end
-- how many screen pixels one UI pixel is on a w x h screen: a whole number. A half step only when the whole number would
-- leave too much of the screen unused (DuelConfig.UiCanvas.Half), and on screens under 1280 x 720
function Kit.Unit(w, h)
	local canvasOf = DuelConfig.UiCanvas
	local k = math.min(w / canvasOf.W, h / canvasOf.H)
	local whole = math.max(1, math.floor(k + 1e-6))
	local half = math.floor(k * 2 + 1e-6) / 2
	if canvasOf.Half < 1 and half > whole and (whole < 2 or 1 - whole / k > canvasOf.Half) then
		return half
	end
	return whole
end
-- the screen changed: one UI pixel is measured again, and everything in UI pixels follows
Kit.ViewHeight = 0
function Kit.setViewHeight(h)
	Kit.ViewHeight = h
	Theme.U = Kit.Compact() and math.max(1, math.min((Kit.ViewWidth or 1920) / 640, h / 360, 1.4)) or Kit.Unit(Kit.ViewWidth or h * 16 / 9, h)
	Theme.Stale = true
	-- never below 0.75: a small window or a phone still gets readable labels (a cap only stops text growing
	-- past it; the box it sits in still bounds it)
	Kit.ViewScale = math.max(Theme.U / 3, 0.75)
	for s in pairs(strokes) do
		if s.Parent then
			strokeSize(s, s:GetAttribute("Word"))
		end
	end
	for t in pairs(Kit.Labels) do
		if t.Parent then
			Kit.sizeText(t)
		end
	end
end
-- the screen's height, read every frame (Kit.step): at start-up the camera can report a 1-pixel viewport,
-- and Roblox may swap in a new camera later, so one early read is not enough
local function watchView()
	local cam = workspace.CurrentCamera
	local h = cam and cam.ViewportSize.Y or 0
	local w = h >= 100 and cam.ViewportSize.X or 0
	if h >= 100 and (h ~= Kit.ViewHeight or w ~= Kit.ViewWidth) then
		Kit.ViewWidth = w
		Kit.setViewHeight(h)
	end
end
pcall(watchView)
Kit.sizeText = sizeText

-- a cap in real pixels for one label (Phone: words in a row stay one size); nil takes it away
function Kit.wordCap(t, px)
	if t:GetAttribute("MaxPx") ~= px then
		t:SetAttribute("MaxPx", px)
		sizeText(t)
	end
end

-- FIGHT TEXT: no TextScaled while a match runs (it is measured again at every change). The size is worked out once
-- from the label's box and its longest text (letters; the pixel font is one em wide), and again only when the box
-- changes. Without `longest` it follows the text itself.
local fits = Theme.Notes()
function Kit.refit() -- (after a new layout: Phone.Step)
	Theme.Refit()
	for t, fit in pairs(fits) do
		if t.Parent then
			fit()
		end
	end
end
function Kit.fixed(t, longest)
	t:SetAttribute("Sized", nil)
	t.TextWrapped = false
	local face = t:GetAttribute("Face") or "auto"
	local function fit()
		local a = t.AbsoluteSize
		if a.X > 0 and a.Y > 0 then
			local px
			if face ~= "clean" and face ~= "prose" and not Kit.PlainFont then
				px = pixelFit(longest and string.rep("W", longest) or Kit.words(t), a.X, a.Y, 200, false, face == "only")
				if px then
					setFace(t, "pixel")
				end
			end
			if not px then
				setFace(t, face == "prose" and "prose" or "clean")
				px = math.max(6, math.floor(math.min(a.Y * 1.25, a.X / (longest and longest * 0.66 or math.max(0.3, widthOf(Kit.words(t)))))))
			end
			px = Kit.wordSize(t, px)
			if t.TextSize ~= px then
				t.TextSize = px
			end
		end
	end
	if not fits[t] then -- (fit holds t, so a weak table alone would never let a destroyed label go)
		t.Destroying:Connect(function()
			fits[t] = nil
		end)
	end
	fits[t] = fit
	t:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	if not longest then
		t:GetPropertyChangedSignal("Text"):Connect(fit)
	end
	fit()
	return t
end

-- FONT CHECK: the pixel font ships with Roblox, but if a device cannot load it every word would be invisible.
-- Kit.CheckFont loads it once at the start; if that fails, every text (made already or later) uses a plain font
-- that is always there.
function Kit.CheckFont(root)
	local bad = false
	local probe = Instance.new("TextLabel")
	probe.Text = "A"
	pcall(function()
		probe.FontFace = PIXEL
	end)
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({ probe }, function(_, status)
			if status == Enum.AssetFetchStatus.Failure then
				bad = true
			end
		end)
	end)
	probe:Destroy()
	-- a "failed" there is not always true: the font is measured too. Its letters are all one width, so if a thin and
	-- a wide word come out equal it is there and drawing
	if bad then
		pcall(function()
			local TextService = game:GetService("TextService")
			local wide = {}
			for i, word in ipairs({ "iiii", "WWWW" }) do
				local q = Instance.new("GetTextBoundsParams")
				q.Font, q.Size, q.Text, q.Width = PIXEL, 20, word, 1000
				wide[i] = TextService:GetTextBoundsAsync(q).X
			end
			bad = not (wide[1] > 0 and math.abs(wide[1] - wide[2]) < 1)
		end)
	end
	if bad or not okFace then
		Kit.UsePlainFont(root)
	else -- how big its letters really are here
		local em
		pcall(function()
			local q = Instance.new("GetTextBoundsParams")
			q.Font, q.Size, q.Text, q.Width = PIXEL, 50, "WWWWWWWWWW", 4000
			em = game:GetService("TextService"):GetTextBoundsAsync(q).X / 500
		end)
		if em and em > 0.4 and em < 1.1 and math.abs(em - Theme.Em) > 0.01 then
			Theme.Em = em
			for t in pairs(Kit.Labels) do
				if t.Parent then
					Kit.sizeText(t)
				end
			end
			Kit.refit()
		end
	end
	return not bad
end
function Kit.UsePlainFont(root)
	Kit.PlainFont = true
	for _, t in ipairs(root:GetDescendants()) do
		if t:IsA("TextLabel") or t:IsA("TextButton") or t:IsA("TextBox") then
			t.Font = Enum.Font.GothamBold
			Kit.sizeText(t)
		end
	end
end

-- everything under a raised window has to be raised with it: every ScreenGui here sorts by ZIndex over the whole
-- screen, so a child left at ZIndex 1 is drawn BEHIND a panel at 40 (the empty JOIN button)
function Kit.raise(root, z)
	root.ZIndex = z
	for _, c in ipairs(root:GetChildren()) do
		if c:IsA("GuiObject") and (c.Name == "SkinSlab" or c.Name == "TitleSlab" or c:GetAttribute("Frame")) then
			c.ZIndex = z -- (a slab or a rail stays under what lies on it)
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("GuiObject") then
					d.ZIndex = z
				end
			end
		elseif c:IsA("GuiObject") then
			Kit.raise(c, z + 1)
		end
	end
	return root
end

-- THE WHOLE SCREEN on a phone or a tablet: a page keeps clear of the camera notch, and its full-size backgrounds run
-- under it to the glass edge (Roblox stretches those by itself once the gui does not clip them). A phone has no height
-- to spare, so its pages start at the very top, beside Roblox's buttons (Phone.HeadX); a tablet stays below them.
-- Kit.Insets() looks again whenever the screen changes: at start-up its size is not known yet.
local whole = {}
function Kit.Whole(gui, always)
	whole[gui] = always and "always" or "phone"
	pcall(function()
		gui.ClipToDeviceSafeArea = false
	end)
	Kit.Insets()
end
function Kit.Left() -- where the pages begin, counted like Roblox counts its own buttons (the notch is left of it)
	for gui in pairs(whole) do
		if gui.Parent and gui.Name == "DuelMenu" then
			return gui.AbsolutePosition.X
		end
	end
	return 0
end
function Kit.Insets()
	if not game:GetService("UserInputService").TouchEnabled then
		return -- (a computer: the pages keep the area they were made with)
	end
	for gui, how in pairs(whole) do
		local want = (how == "always" or Kit.Compact()) and Enum.ScreenInsets.DeviceSafeInsets or Enum.ScreenInsets.CoreUISafeInsets
		pcall(function()
			if gui.ScreenInsets ~= want then
				gui.ScreenInsets = want
			end
		end)
	end
end

-- THE MOBILE UI (Mobile.lua, Phone.lua): a screen too small for the regular one. A phone held sideways, a small window,
-- or a touch screen so narrow that a 16:9 page on it would be as small (a phone that unfolds). Tablets and computers
-- have the regular UI; a tablet has the touch buttons in a fight, and no key hints (Kit.TouchOnly)
Kit.SmallScreen = 560 -- pixels high
function Kit.Compact()
	local h = Kit.ViewHeight or 1080
	return h > 0 and (h < Kit.SmallScreen or (Kit.TouchOnly() and (Kit.ViewWidth or 1920) * 9 / 16 < Kit.SmallScreen))
end
function Kit.TouchOnly()
	local ok, v = pcall(function()
		local UIS = game:GetService("UserInputService")
		return UIS.TouchEnabled and not UIS.KeyboardEnabled
	end)
	return ok and v == true
end
function Kit.applyText(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			sizeText(d)
		end
	end
end

function Kit.pixelPlace(img, w, h, spec)
	local par = img.Parent
	if not (par and par:IsA("GuiBase2d")) or w <= 0 or h <= 0 then
		return 1
	end
	local pa, ps = par.AbsolutePosition, par.AbsoluteSize
	local s = spec.Scale
	if not s then
		local box = spec.Box or UDim2.fromScale(1, 1)
		local bw = box.X.Scale * ps.X + box.X.Offset
		local bh = box.Y.Scale * ps.Y + box.Y.Offset
		local raw = math.min(bw / w, bh / h)
		s = math.floor(raw + 1e-6)
		if raw < 1 and not spec.Min and w % 4 == 0 and h % 2 == 0 then
			-- big art (the sharp 128 px frames, drawn at twice the arena's pixel size) in a small box: half
			-- (or a quarter) size, so nearest-neighbour takes every other art pixel and it stays crisp and even
			s = (raw >= 0.5 or h % 4 ~= 0) and 0.5 or 0.25
		end
		s = math.max(s, spec.Min or (s > 0 and s or 1))
		if spec.Max then
			s = math.min(s, spec.Max)
		end
	end
	local W, H = math.floor(w * s + 0.5), math.floor(h * s + 0.5)
	local pos, an = spec.Pos or UDim2.new(), spec.Anchor or Vector2.new(0, 0)
	local x = pa.X + pos.X.Scale * ps.X + pos.X.Offset - an.X * W
	local y = pa.Y + pos.Y.Scale * ps.Y + pos.Y.Offset - an.Y * H
	img.AnchorPoint = Vector2.new(0, 0)
	img.Size = UDim2.fromOffset(W, H)
	img.Position = UDim2.fromOffset(math.floor(x + 0.5) - pa.X, math.floor(y + 0.5) - pa.Y)
	return s
end

-- ANIMATION RUNNER --------------------------------------------------------------------------------------
local running = {}
local function outCubic(t)
	return 1 - (1 - t) ^ 3
end

function Kit.anim(duration, fn, done)
	local h = { T0 = os.clock(), D = math.max(duration, 1e-3), Fn = fn, Done = done }
	function h:Cancel()
		self.Dead = true
	end
	table.insert(running, h)
	fn(0)
	return h
end

Theme.Anim = Kit.anim

function Kit.step(now)
	watchView()
	for i = #running, 1, -1 do
		local h = running[i]
		if h.Dead then
			table.remove(running, i)
		else
			local t = math.clamp((now - h.T0) / h.D, 0, 1)
			h.Fn(outCubic(t))
			if t >= 1 then
				table.remove(running, i)
				if h.Done then
					h.Done()
				end
			end
		end
	end
end

-- a plate in a strong colour, with the pixel bevel. Recolour it with Kit.slantColor.
function Kit.slant(parent, props)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	f.BackgroundColor3 = Theme.Fill(f.BackgroundColor3)
	Theme.Frame(f, { Kind = "Raised" })
	return f
end
function Kit.slantColor(f, color, transparency)
	f.BackgroundColor3 = Theme.Fill(color)
	if transparency then
		f.BackgroundTransparency = transparency
	end
end

-- A KEYCAP: a pale key with a dark foot, as wide as its word. ENTER / BKSP / ARROWS / a letter; with a pad in hand it shows
-- the button that does the same (Kit.setDevice, from Input), with touch it goes away
local PAD = { ENTER = "A", BKSP = "B", ARROWS = "D-PAD", ESC = "START", Q = "LB", E = "RB", R = "Y", L = "X", TAB = "Y" }
local caps, device = Theme.Notes(), "Keys"
local function capText(cap, key)
	cap.Label.Text = device == "Pad" and PAD[key] or key
	cap.Visible = device ~= "Touch"
end
function Kit.keycap(parent, key, x, y, props)
	local w = math.max(14, #key * 8 + 6)
	local cap = Kit.make("Frame", { Name = "Key_" .. key:gsub("%W", ""), BackgroundColor3 = C.Paper }, parent)
	for k, v in pairs(props or {}) do
		cap[k] = v
	end
	Kit.place(cap, x, y, w, 12)
	Theme.Frame(cap, { Kind = "Raised", Thin = true })
	Kit.place(Kit.text(cap, { Name = "Label", Text = key, TextColor3 = C.Ink, ZIndex = cap.ZIndex + 1 }), 0, 2, w, 9)
	caps[cap] = key
	capText(cap, key)
	return cap, w
end
function Kit.setDevice(d)
	device = d
	for cap, key in pairs(caps) do
		capText(cap, key)
	end
end

-- a cluster of square pixel particles rising around a fighter (aura). Returns an object with :Step and :SetColor
function Kit.aura(parent, color, count)
	local a = { Bits = {}, Color = color }
	local rng = Random.new(7)
	for i = 1, count or 18 do
		local b = Kit.make("Frame", { Name = "AuraPx", BackgroundColor3 = color, Size = UDim2.fromScale(0.018, 0.012), ZIndex = 2 }, parent)
		table.insert(a.Bits, { F = b, X = rng:NextNumber(0.15, 0.85), Speed = rng:NextNumber(0.08, 0.2), Phase = rng:NextNumber(0, 1), Wob = rng:NextNumber(0, 6) })
	end
	-- fixed-size motes (in screen pixels, scaled with the screen) instead of a share of the parent
	function a:SetPixel(px)
		self.Px = px
		for _, b in ipairs(self.Bits) do
			b.F.Size = UDim2.fromOffset(px, px)
			b.F.BorderSizePixel = 0
		end
	end
	function a:SetColor(c)
		self.Color = c
		for _, b in ipairs(self.Bits) do
			b.F.BackgroundColor3 = c
		end
	end
	function a:Step(now)
		for _, b in ipairs(self.Bits) do
			local p = (b.Phase + now * b.Speed) % 1 -- 0 at the feet, 1 above the head
			local x = b.X + math.sin(now * 1.3 + b.Wob) * 0.02
			-- snap to a coarse grid so they move in pixel steps
			b.F.Position = UDim2.fromScale(math.floor(x * 120) / 120, math.floor((0.95 - p * 0.9) * 120) / 120)
			b.F.BackgroundTransparency = 0.25 + 0.75 * p
		end
	end
	return a
end

return Kit
