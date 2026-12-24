--[[
	UI KIT  (StarterPlayerScripts.Duels.UIKit)   - the shared look of every duel screen (UIEffects)
	Smooth panels (Duels.Theme), one clean typeface sized to its box by Kit.text, the pixel font for the game's own
	voice (Kit.text with Pixel = true: the logo, fighter names, the clock, K.O.), pixel icons drawn from small
	bitmaps (one Frame per pixel, so they stay razor sharp at any size), and a tiny animation runner.

	Kit.make(class, props, parent)          Kit.text(parent, props)      Kit.panel(parent, props)
	Kit.icon(parent, name, color, props)    names: see Kit.Icons (11 x 11, two-tone)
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
-- the interface's typeface: Montserrat, heavy for labels, lighter for sentences (both ship with Roblox)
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
	if class == "UIStroke" and parent and parent:GetAttribute("Clean") and props.ApplyStrokeMode == nil then
		o.Thickness, o.Transparency = 1, 0.55 -- (a heavy outline is for pixel type; clean type gets a hairline)
	end
	o.Parent = parent
	return o
end

-- a label. Pixel = true: the pixel font. Otherwise the clean face, sized by Kit.sizeText to fill its box
function Kit.text(parent, props)
	local pixel = props.Pixel == true
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextScaled = true, Font = (pixel and not Kit.PlainFont) and Enum.Font.Arcade or Enum.Font.GothamBold }, nil)
	if pixel then
		if okFace and PIXEL and not Kit.PlainFont then
			pcall(function()
				t.FontFace = PIXEL
			end)
		end
		t:SetAttribute("Pixel", true)
	else
		if okUi and CLEAN then
			pcall(function()
				t.FontFace = CLEAN
			end)
		end
		t:SetAttribute("Clean", true)
	end
	for k, v in pairs(props) do
		if k ~= "Pixel" then
			t[k] = v
		end
	end
	if not pixel and t.TextScaled then
		t:SetAttribute("Sized", true)
	end
	t.Parent = parent
	Kit.watchWords(t)
	return t
end

-- a box people type in, in the same face
function Kit.field(t)
	pcall(function()
		t.FontFace = CLEAN
	end)
	return t
end

-- a sentence people read (a story, a note, a description): the lighter weight
function Kit.prose(parent, props)
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextScaled = true, TextWrapped = true, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	if okUi and SOFT then
		pcall(function()
			t.FontFace = SOFT
		end)
	end
	for k, v in pairs(props) do
		t[k] = v
	end
	t:SetAttribute("Prose", true)
	Kit.watchWords(t)
	return t
end

-- a panel: soft corners, a hairline edge (Theme.Board)
function Kit.panel(parent, props)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Coal, BackgroundTransparency = 0.06 }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 1 }, f)
	Theme.Board(f)
	return f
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
	local sc = obj:FindFirstChild("EnterScale") or Kit.make("UIScale", { Name = "EnterScale", Scale = 1 }, obj)
	if Kit.ReduceMotion then
		obj.Position = UDim2.new(p.X.Scale, p.X.Offset, home, p.Y.Offset)
		sc.Scale = 1
		return
	end
	if obj:GetAttribute("Entering") then
		return
	end
	obj:SetAttribute("Entering", true)
	Kit.anim(0.24, function(t)
		obj.Position = UDim2.new(p.X.Scale, p.X.Offset, home + 0.035 * (1 - t), p.Y.Offset)
		sc.Scale = 0.96 + 0.04 * t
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

function Kit.icon(parent, name, color, props)
	local bmp = Kit.Icons[name] or Kit.Icons.Star
	local box = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	box:SetAttribute("Icon", name)
	box:SetAttribute("Round", true)
	local n = #bmp
	for y, row in ipairs(bmp) do
		for x = 1, #row do
			local ch = row:sub(x, x)
			if ch ~= "." then
				local px = Kit.make("Frame", {
					Name = "Px",
					BackgroundColor3 = tone(color, ch),
					Position = UDim2.fromScale((x - 1) / n, (y - 1) / n),
					Size = UDim2.fromScale(1 / n + 0.002, 1 / n + 0.002),
					ZIndex = box.ZIndex, -- (the menus sort by ZIndex alone: a lower one is drawn behind the icon's own chip)
				}, box)
				if ch ~= "#" then
					px:SetAttribute("Tone", ch)
				end
			end
		end
	end
	return box
end

function Kit.tint(iconBox, color)
	for _, px in ipairs(iconBox:GetChildren()) do
		if px:IsA("Frame") then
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
local capped = setmetatable({}, { __mode = "k" })
-- how wide one letter of its font is, as a share of the text size (the pixel font: every letter 1)
local function letter(t)
	return (not t:GetAttribute("Pixel") or Kit.PlainFont) and 0.66 or 1
end

Kit.CapGrow = 1.25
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
	for size = math.min(math.floor(h / 2.05), math.floor(most)), math.max(6, math.floor(one * (tall and 1 or 1.25)) + 1), -1 do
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
	if t:GetAttribute("Pixel") then
		return math.min(t.AbsoluteSize.Y, t.AbsoluteSize.X / math.max(1, #t.Text)) * #t.Text
	end
	return widthOf(t.Text) * (t.TextScaled and t.AbsoluteSize.Y or t.TextSize)
end
local function sizeClean(t, most)
	local a = t.AbsoluteSize
	if a.X <= 0 or a.Y <= 0 then
		return
	end
	local size, lines = measure(t.Text, a.X, a.Y, most, t.TextWrapped and t:GetAttribute("Tall"))
	size = math.max(Kit.LargeText and math.min(Kit.MinText, most) or 1, math.floor(size))
	if t.TextScaled then
		t.TextScaled = false
	end
	local wrap = lines > 1
	if t.TextWrapped ~= wrap then
		t.TextWrapped = wrap
	end
	if t.TextSize ~= size then
		t.TextSize = size
	end
end
local function sizeText(t)
	local c = t:FindFirstChild("A11yText")
	local cap, px = t:GetAttribute("MaxText"), t:GetAttribute("MaxPx")
	local a = t.AbsoluteSize
	local most, large = 100, Kit.LargeText and t.TextScaled
	if px then
		most = px
	elseif cap then
		most = math.max(math.floor(cap * Kit.ViewScale + 0.5), Kit.Compact() and 15 or 1)
	end
	if t:GetAttribute("Sized") then
		sizeClean(t, (px or cap) and most * 1.2 or most)
		return
	end
	-- WHOLE WORDS: scaled text always wraps, and Roblox breaks a word that is too long for the label over two lines:
	-- the longest word has to fit on one
	if t.TextScaled and a.X > 0 then
		local longest = 1
		for word in string.gmatch(t.Text, "%S+") do
			longest = math.max(longest, utf8.len(word) or #word)
		end
		most = math.min(most, math.max(6, math.floor(a.X / longest / letter(t))))
	end
	if t.TextScaled and (large or most < (a.Y > 0 and math.min(100, a.Y) or 100)) or cap or px then
		if not c then
			c = Instance.new("UITextSizeConstraint")
			c.Name = "A11yText"
			c.Parent = t
		end
		local low = large and math.min(Kit.MinText, most) or 1
		if c.MinTextSize ~= low or c.MaxTextSize ~= most then
			c.MinTextSize = 1 -- (never above the new most, not even for a moment)
			c.MaxTextSize = most
			c.MinTextSize = low
		end
	elseif c then
		c:Destroy()
	end
end
local function watchWords(t)
	local function again()
		if t.TextScaled or t:GetAttribute("Sized") then
			sizeText(t)
		end
	end
	t:GetPropertyChangedSignal("AbsoluteSize"):Connect(again)
	t:GetPropertyChangedSignal("Text"):Connect(again)
	again()
end
Kit.watchWords = watchWords
-- cap one label (or every text under a frame) at px pixels tall on a 1080-high screen
function Kit.cap(target, px)
	px *= Kit.CapGrow -- (the caps were set for the pixel font: a clean letter is smaller at the same size)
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
		capped[t] = true
		sizeText(t)
	end
end
-- the screen changed height: every cap follows
Kit.ViewHeight = 0
function Kit.setViewHeight(h)
	Kit.ViewHeight = h
	-- never below 0.75: a small window or a phone still gets readable labels (a cap only stops text growing
	-- past it; the box it sits in still bounds it)
	Kit.ViewScale = math.max(h / 1080, 0.75)
	for t in pairs(capped) do
		if t.Parent then
			sizeText(t)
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
local fits = setmetatable({}, { __mode = "k" })
function Kit.refit() -- (after a new layout: Phone.Step)
	Theme.Refit()
	for t, fit in pairs(fits) do
		if t.Parent then
			fit()
		end
	end
end
function Kit.fixed(t, longest)
	t.TextScaled, t.TextWrapped = false, false
	t:SetAttribute("Sized", nil)
	local clean = not t:GetAttribute("Pixel")
	local function fit()
		local a = t.AbsoluteSize
		if a.X > 0 and a.Y > 0 then
			local n = longest or math.max(1, utf8.len(t.Text) or #t.Text)
			local px = clean and math.max(6, math.floor(math.min(a.Y * 1.25, a.X / (longest and n * 0.66 or math.max(0.3, widthOf(t.Text))))))
				or math.max(6, math.floor(math.min(a.Y, a.X / n)))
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
	end
	return not bad
end
function Kit.UsePlainFont(root)
	Kit.PlainFont = true
	for _, t in ipairs(root:GetDescendants()) do
		if t:IsA("TextLabel") or t:IsA("TextButton") or t:IsA("TextBox") then
			t.Font = Enum.Font.GothamBold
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

-- a loose plate in a strong colour: soft corners and a faint light from above. Recolour it with Kit.slantColor.
function Kit.slant(parent, props)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	f:SetAttribute("Round", true)
	Theme.Corner(f)
	Kit.make("UIGradient", { Name = "Light", Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(206, 206, 218)) }, f)
	return f
end
function Kit.slantColor(f, color, transparency)
	f.BackgroundColor3 = color
	if transparency then
		f.BackgroundTransparency = transparency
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
