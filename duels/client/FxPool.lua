--[[
	FX POOL  (StarterPlayerScripts.Duels.FxPool)   every world-space effect of a fight is drawn on something from here
	Boards (a flipbook of PixelFx), bits (single flying pixels), numbers and ghosts (afterimages) are made once, a few a
	frame while the menus are up (Warm), then switched on and off: nothing is created or destroyed in a fight.
	They sit between the stage and the fighters (FxConfig.Depth), on the stage's own pixel grid, so an effect never covers
	a fighter's outline; only the damage numbers are in front.

	FxPool.Play(pos, shape, color, { Mirror, Scale, Fps, Loop, Front }) -> board   FxPool.Stop(board)   FxPool.Place(board, pos)
	FxPool.Bit(pos, pixels, color, vx, vy, gravity, life)   FxPool.Number(pos, text, color, scale)
	FxPool.Ghost(view, color, life, clear)   a copy of the picture a FighterView shows now, fading out behind it
	FxPool.Body() -> b   FxPool.Draw(b, image, rect offset, rect size, x, y, w, h, depth)   FxPool.Undraw(b)
	                                         a picture that stays until it is taken away (Partner), from the same shelf
	FxPool.Step(now, dt)   FxPool.Warm()   FxPool.Ready() -> bool
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FxConfig = require(RS.Duels:WaitForChild("FxConfig"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local FxPool = {}
local P = DuelConfig.Pixel
local SIZE = FxConfig.Pool
local INK = Color3.fromRGB(20, 13, 28)
local free = { Board = {}, Bit = {}, Number = {}, Ghost = {} }
local made = { Board = 0, Bit = 0, Number = 0, Ghost = 0 }
local bits, numbers, ghosts = {}, {}, {} -- the ones in use, oldest first
local anchor

local function getAnchor()
	if anchor and anchor.Parent then
		return anchor
	end
	anchor = Instance.new("Part")
	anchor.Name = "FxAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.CFrame = CFrame.new(0, 0, 0)
	anchor.Parent = workspace
	return anchor
end
FxPool.Anchor = getAnchor

local function billboard(name, depth)
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.Enabled = false
	bb.Adornee = getAnchor()
	bb.StudsOffsetWorldSpace = Vector3.new(0, 0, depth)
	bb.Parent = getAnchor()
	return bb
end

-- a thing in front of the stage would be drawn a little bigger and further out than the stage's own pixels: pull it in
-- toward the camera by the same factor (as FighterView does)
local function put(e, x, y, depth)
	local v = CameraRig.Last
	local k = 1
	if v then
		k = (v.Distance - depth) / v.Distance
		x, y = v.CenterX + (x - v.CenterX) * k, v.CenterY + (y - v.CenterY) * k
	end
	e.Gui.StudsOffsetWorldSpace = Vector3.new(x, y, depth)
	return k
end
local function snap(v)
	return math.floor(v / P + 0.5) * P
end

local MAKE = {}
function MAKE.Board()
	local e = { Gui = billboard("PixelFx", FxConfig.Depth), Canvas = PixelFx.Canvas(0), Want = made.Board <= SIZE.BigBoards and SIZE.BigCells or SIZE.Cells }
	e.Canvas.Box.Parent = e.Gui
	return e
end
function MAKE.Number()
	local e = { Gui = billboard("Number", FxConfig.TopDepth), Canvas = PixelFx.Canvas(0), Want = SIZE.NumberCells }
	e.Canvas.Box.Parent = e.Gui
	return e
end
function MAKE.Bit()
	local e = { Gui = billboard("Bit", FxConfig.Depth) }
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = e.Gui
	e.Frame = f
	return e
end
function MAKE.Ghost()
	local e = { Gui = billboard("Ghost", FxConfig.Depth) }
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Parent = e.Gui
	e.Image = img
	return e
end
local function take(kind)
	local e = table.remove(free[kind])
	if not e or not e.Gui.Parent then
		e = MAKE[kind]()
		made[kind] += 1
	end
	return e
end
-- the free board with the fewest pixels that is still enough
local most = {} -- [shape] = the most pixels any of its frames needs
local function takeBoard(shape)
	if not most[shape] then
		local n = 0
		for f = 1, PixelFx.Frames(shape) do
			n = math.max(n, #PixelFx.Runs(shape, f))
		end
		most[shape] = n
	end
	local need, best = most[shape], nil
	for i, b in ipairs(free.Board) do
		local n = #b.Canvas.Pool
		local m = best and #free.Board[best].Canvas.Pool
		if not best or (n >= need and (m < need or n < m)) or (n < need and m < need and n > m) then
			best = i
		end
	end
	return best and table.remove(free.Board, best) or take("Board")
end
FxPool.Most = most
local function back(kind, e)
	e.Gui.Enabled = false
	table.insert(free[kind], e)
end

-- make the pool ahead of time, at most PerFrame instances a call
function FxPool.Warm()
	local left = SIZE.PerFrame
	for kind, want in pairs({ Board = SIZE.Boards, Bit = SIZE.Bits, Number = SIZE.Numbers, Ghost = SIZE.Ghosts }) do
		while made[kind] < want and left > 0 do
			made[kind] += 1
			left -= 3
			table.insert(free[kind], MAKE[kind]())
		end
	end
	for _, kind in ipairs({ "Board", "Number" }) do
		for _, e in ipairs(free[kind]) do
			while #e.Canvas.Pool < e.Want and left > 0 do
				left -= 1
				PixelFx.Cell(e.Canvas)
			end
		end
	end
	FxPool.Warmed = left > 0
	return FxPool.Warmed
end
function FxPool.Ready()
	return FxPool.Warmed == true
end

-- FLIPBOOKS ---------------------------------------------------------------------------------------------
function FxPool.Place(board, pos)
	put(board, snap(pos.X), snap(pos.Y), FxConfig.Depth)
end
local function done(fx)
	local b = fx.Board
	if b.Fx == fx then
		b.Fx = nil
		back("Board", b)
	end
end
function FxPool.Play(pos, shape, color, o)
	o = o or {}
	local b = takeBoard(shape)
	local side = PixelFx.Shapes[shape].N * P * (o.Scale or 1)
	local k = put(b, snap(pos.X), snap(pos.Y), o.Front and FxConfig.CoreDepth or FxConfig.Depth)
	b.Gui.Size = UDim2.new(side * k, 0, side * k, 0)
	b.Gui.Enabled = true
	local fx = PixelFx.Play(b.Gui, shape, color, { Mirror = o.Mirror, Fps = o.Fps, Loop = o.Loop, Canvas = b.Canvas, Done = done })
	fx.Board, b.Fx = b, fx
	return b
end
function FxPool.Stop(b)
	if b.Fx then
		PixelFx.Stop(b.Fx)
	end
end

-- SINGLE PIXELS -----------------------------------------------------------------------------------------
function FxPool.Bit(pos, pixels, color, vx, vy, gravity, life)
	local cap = PixelFx.Lite and SIZE.Bits // 2 or SIZE.Bits
	while #bits >= cap do
		back("Bit", table.remove(bits, 1))
	end
	local b = take("Bit")
	b.X, b.Y, b.VX, b.VY, b.G, b.Life, b.Born = pos.X, pos.Y, vx, vy, gravity, life, os.clock()
	b.Frame.BackgroundColor3, b.Frame.BackgroundTransparency = color, 0
	b.Gui.Size = UDim2.new(pixels * P, 0, pixels * P, 0)
	put(b, snap(b.X), snap(b.Y), FxConfig.Depth)
	b.Gui.Enabled = true
	table.insert(bits, b)
end

-- NUMBERS -----------------------------------------------------------------------------------------------
function FxPool.Number(pos, text, color, scale)
	if #numbers >= SIZE.Numbers then
		back("Number", table.remove(numbers, 1))
	end
	local n = take("Number")
	local w, h = PixelFx.Print(n.Canvas, text, color)
	n.X, n.Y, n.VY, n.Born = pos.X, pos.Y, FxConfig.Number.Rise, os.clock()
	n.Gui.Size = UDim2.new(w * P * (scale or 2), 0, h * P * (scale or 2), 0)
	put(n, snap(n.X), snap(n.Y), FxConfig.TopDepth)
	n.Gui.Enabled = true
	table.insert(numbers, n)
end

-- AFTERIMAGES -------------------------------------------------------------------------------------------
function FxPool.Ghost(view, color, life, clear)
	if not view.Gui or not view.Image then
		return
	end
	if #ghosts >= SIZE.Ghosts then
		back("Ghost", table.remove(ghosts, 1))
	end
	local g = take("Ghost")
	local from, img = view.Gui, view.Image
	g.Image.Image, g.Image.ImageRectOffset, g.Image.ImageRectSize = img.Image, img.ImageRectOffset, img.ImageRectSize
	g.Image.ImageColor3 = color:Lerp(INK, 0.25)
	g.Image.ImageTransparency = clear
	g.Gui.Size = from.Size
	local at = view.Root.Position + from.StudsOffsetWorldSpace
	g.Gui.StudsOffsetWorldSpace = Vector3.new(at.X, at.Y, FxConfig.Depth)
	g.Gui.Enabled = true
	g.Born, g.Life, g.Clear = os.clock(), life, clear
	table.insert(ghosts, g)
end

-- BODIES ------------------------------------------------------------------------------------------------
function FxPool.Body()
	local b = take("Ghost")
	b.Image.ImageColor3, b.Image.ImageTransparency = Color3.new(1, 1, 1), 0
	return b
end
function FxPool.Draw(b, image, off, size, x, y, w, h, depth)
	b.Image.Image, b.Image.ImageRectOffset, b.Image.ImageRectSize = image, off, size
	local k = put(b, x, y, depth)
	b.Gui.Size = UDim2.new(w * k, 0, h * k, 0)
	b.Gui.Enabled = true
end
function FxPool.Undraw(b)
	back("Ghost", b)
end

function FxPool.Step(now, dt)
	if not FxPool.Warmed then
		FxPool.Warm()
	end
	for i = #bits, 1, -1 do
		local b = bits[i]
		local age = now - b.Born
		if age >= b.Life then
			table.remove(bits, i)
			back("Bit", b)
		else
			b.VY -= b.G * dt
			b.X += b.VX * dt
			b.Y += b.VY * dt
			put(b, snap(b.X), snap(b.Y), FxConfig.Depth)
			b.Frame.BackgroundTransparency = age > b.Life * 0.7 and 0.5 or 0 -- one step, not a soft fade
		end
	end
	local N = FxConfig.Number
	for i = #numbers, 1, -1 do
		local n = numbers[i]
		local age = now - n.Born
		if age >= N.Life then
			table.remove(numbers, i)
			back("Number", n)
		else
			n.VY = math.max(n.VY - N.Fall * dt, 0)
			n.Y += n.VY * dt
			put(n, snap(n.X), snap(n.Y), FxConfig.TopDepth)
			n.Gui.Enabled = age < N.Life - N.Blink or math.floor(age * 30) % 2 == 0
		end
	end
	for i = #ghosts, 1, -1 do
		local g = ghosts[i]
		local age = now - g.Born
		if age >= g.Life then
			table.remove(ghosts, i)
			back("Ghost", g)
		else
			g.Image.ImageTransparency = g.Clear + (1 - g.Clear) * math.floor(age / g.Life * 4) / 4
		end
	end
end

function FxPool.Clear() -- a match ended: nothing hangs in the air
	for kind, list in pairs({ Bit = bits, Number = numbers, Ghost = ghosts }) do
		for i = #list, 1, -1 do
			back(kind, table.remove(list, i))
		end
	end
end

return FxPool
