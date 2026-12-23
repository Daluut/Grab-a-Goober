--[[
	UI KIT  (StarterPlayerScripts.Duels.UIKit)   - the shared look of every duel screen (UIEffects)
	Hard-edged pixel panels (no rounded corners), the Press Start 2P pixel font, pixel icons drawn from small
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

function Kit.make(class, props, parent)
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

function Kit.text(parent, props)
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextScaled = true, Font = Kit.PlainFont and Enum.Font.GothamBold or Enum.Font.Arcade }, parent)
	if okFace and PIXEL and not Kit.PlainFont then
		pcall(function()
			t.FontFace = PIXEL
		end)
	end
	for k, v in pairs(props) do
		t[k] = v
	end
	Kit.watchWords(t)
	return t
end

-- a sentence people read (a story, a note, a description): the plain readable font, not the pixel one
function Kit.prose(parent, props)
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextScaled = true, TextWrapped = true, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	for k, v in pairs(props) do
		t[k] = v
	end
	t:SetAttribute("Prose", true)
	Kit.watchWords(t)
	return t
end

-- a panel: lacquer in a wood frame with gold corners and a hard dark edge (Theme.Board)
function Kit.panel(parent, props)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Coal, BackgroundTransparency = 0.08 }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2 }, f)
	Theme.Board(f)
	return f
end

-- in-fight fittings, matching the stages' gates and lanterns: lacquer red, old gold, dark wood
Kit.Lacquer, Kit.LacquerDark, Kit.Brass, Kit.Wood = Color3.fromRGB(176, 40, 46), Color3.fromRGB(70, 14, 24), Color3.fromRGB(222, 182, 92), Color3.fromRGB(34, 20, 18)

-- dress a panel as a shrine plaque: a lacquered mat a few pixels larger behind it and brass studs on its
-- corners (both siblings, so a clipping panel does not cut them). Returns the mat.
function Kit.shrine(f, pad)
	pad = pad or 5
	local mat = Kit.make("Frame", { Name = f.Name .. "Mat", BackgroundColor3 = Kit.Lacquer, AnchorPoint = f.AnchorPoint, Position = f.Position + UDim2.fromOffset(-pad + f.AnchorPoint.X * pad * 2, -pad + f.AnchorPoint.Y * pad * 2), Size = f.Size + UDim2.fromOffset(pad * 2, pad * 2), ZIndex = math.max(0, f.ZIndex - 1), Visible = f.Visible }, f.Parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, mat)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Kit.Lacquer, Kit.LacquerDark) }, mat)
	local ar = f:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar then
		Kit.make("UIAspectRatioConstraint", { AspectRatio = ar.AspectRatio }, mat)
	end
	for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local st = Kit.make("Frame", { Name = "Stud" .. i, BackgroundColor3 = Kit.Brass, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(c[1], c[1] == 0 and pad or -pad, c[2], c[2] == 0 and pad or -pad), Size = UDim2.fromOffset(pad + 3, pad + 3), ZIndex = f.ZIndex + 2 }, mat)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 1 }, st)
	end
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		mat.Visible = f.Visible
	end)
	f:GetPropertyChangedSignal("Position"):Connect(function() -- follows the panel's slide-ins
		mat.Position = f.Position + UDim2.fromOffset(-pad + f.AnchorPoint.X * pad * 2, -pad + f.AnchorPoint.Y * pad * 2)
	end)
	return mat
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
	local ic = Kit.icon(box, icon, C.Gold, { Name = "HeadIcon", Position = UDim2.new(0, 34, 0, -34), Size = UDim2.fromOffset(28, 28), ZIndex = 3 })
	local t = Kit.text(box, { Name = "HeadTitle", Text = title, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 74, 0, -32), Size = UDim2.fromOffset(#title * 24, 24), ZIndex = 3 })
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
	return (t:GetAttribute("Prose") or Kit.PlainFont) and 0.72 or 1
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
		if t.TextScaled then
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
	local function fit()
		local a = t.AbsoluteSize
		if a.X > 0 and a.Y > 0 then
			local n = longest or math.max(1, utf8.len(t.Text) or #t.Text)
			local px = math.max(6, math.floor(math.min(a.Y, a.X / n)))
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

-- a slanted pixel plate (a parallelogram leaning right, its two short sides drawn as pixel stairs): the frame
-- itself is the middle; "Stair" frames stick out left at the bottom and right at the top. lean = how far the
-- stairs reach, as a share of the frame's height (in pixels when the frame has a size; scale until then).
-- Returns the frame; recolour it (stairs too) with Kit.slantColor.
function Kit.slant(parent, props, lean, steps)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Red }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	steps = steps or 4
	lean = lean or 0.5
	for i = 1, steps do
		-- left stairs: widest at the bottom row
		Kit.make("Frame", { Name = "StairL" .. i, BackgroundColor3 = f.BackgroundColor3, BackgroundTransparency = f.BackgroundTransparency, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0, 1 - (i - 1) / steps), Size = UDim2.new(0, 0, 1 / steps, 0), ZIndex = f.ZIndex }, f)
		-- right stairs: widest at the top row
		Kit.make("Frame", { Name = "StairR" .. i, BackgroundColor3 = f.BackgroundColor3, BackgroundTransparency = f.BackgroundTransparency, BorderSizePixel = 0,
			Position = UDim2.fromScale(1, (i - 1) / steps), Size = UDim2.new(0, 0, 1 / steps, 0), ZIndex = f.ZIndex }, f)
	end
	-- its dark outline: a line along the top edge and one along the bottom
	Kit.make("Frame", { Name = "LineT", BackgroundColor3 = C.Ink, BackgroundTransparency = f.BackgroundTransparency, Position = UDim2.new(0, 0, 0, -2), Size = UDim2.new(1, 0, 0, 2), ZIndex = f.ZIndex }, f)
	Kit.make("Frame", { Name = "LineB", BackgroundColor3 = C.Ink, BackgroundTransparency = f.BackgroundTransparency, Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), ZIndex = f.ZIndex }, f)
	Kit.slantFit(f, lean, steps)
	return f
end

-- size the stairs of a slanted plate from its height on screen (call again when the screen size changes)
function Kit.slantFit(f, lean, steps)
	steps = steps or 4
	lean = lean or 0.5
	local h = f.AbsoluteSize.Y
	local far = h > 0 and math.max(1, math.floor(h * lean + 0.5)) or 0
	if f:FindFirstChild("LineT") then
		f.LineT.Size = UDim2.new(1, far, 0, 2)
		f.LineB.Position, f.LineB.Size = UDim2.new(0, -far, 1, 0), UDim2.new(1, far, 0, 2)
	end
	for i = 1, steps do
		local reach = lean * (steps - i + 1) / steps
		local px = h > 0 and math.max(1, math.floor(h * reach + 0.5)) or 0
		local l, r = f:FindFirstChild("StairL" .. i), f:FindFirstChild("StairR" .. i)
		if l then
			l.Size = UDim2.new(0, px, 1 / steps, 0)
		end
		if r then
			r.Size = UDim2.new(0, px, 1 / steps, 0)
		end
	end
end

function Kit.slantColor(f, color, transparency)
	f.BackgroundColor3 = color
	if transparency then
		f.BackgroundTransparency = transparency
	end
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("Frame") and c.Name:sub(1, 5) == "Stair" then
			c.BackgroundColor3 = color
			c.BackgroundTransparency = f.BackgroundTransparency
		elseif c.Name == "LineT" or c.Name == "LineB" then
			c.BackgroundTransparency = f.BackgroundTransparency
		end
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
