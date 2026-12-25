--!nocheck
-- Minimal Roblox engine stand-in, enough to boot the Grab a Goober server and push purchases through it.
local SHARED = {}
local LOG = {}
local function log(...)
	local t = {}
	for i = 1, select("#", ...) do
		t[i] = tostring((select(i, ...)))
	end
	table.insert(LOG, table.concat(t, " "))
end
SHARED.LOG = LOG

-- ===== math types =====
local Vector3 = {}
Vector3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		if m == 0 then
			return Vector3.new(0, 0, 0)
		end
		return Vector3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(Vector3, k)
end
function Vector3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
Vector3.yAxis = Vector3.new(0, 1, 0)
Vector3.xAxis = Vector3.new(1, 0, 0)
Vector3.zAxis = Vector3.new(0, 0, 1)
local function isV(v)
	return type(v) == "table" and getmetatable(v) == Vector3
end
Vector3.__add = function(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
Vector3.__sub = function(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
Vector3.__mul = function(a, b)
	if type(a) == "number" then
		return Vector3.new(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
Vector3.__div = function(a, b)
	if type(b) == "number" then
		return Vector3.new(a.X / b, a.Y / b, a.Z / b)
	end
	return Vector3.new(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
Vector3.__unm = function(a)
	return Vector3.new(-a.X, -a.Y, -a.Z)
end
Vector3.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
Vector3.__tostring = function(v)
	return ("%g, %g, %g"):format(v.X, v.Y, v.Z)
end
function Vector3.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function Vector3.Cross(a, b)
	return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
function Vector3.Lerp(a, b, t)
	return a + (b - a) * t
end
function Vector3.Min(a, b)
	return Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
end
function Vector3.Max(a, b)
	return Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
end
function Vector3.Abs(a)
	return Vector3.new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
end
function Vector3.FuzzyEq(a, b, e)
	return (a - b).Magnitude <= (e or 1e-5)
end

-- CFrame: position p + rotation columns (right r, up u, back b) stored as a 3x3 row-major matrix m
local CFrame = {}
local function mk(px, py, pz, m)
	return setmetatable({ p = Vector3.new(px, py, pz), m = m }, CFrame)
end
local I3 = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
CFrame.__index = function(c, k)
	local m = c.m
	if k == "Position" or k == "p" then
		return rawget(c, "p")
	elseif k == "X" then
		return c.p.X
	elseif k == "Y" then
		return c.p.Y
	elseif k == "Z" then
		return c.p.Z
	elseif k == "LookVector" then
		return Vector3.new(-m[3], -m[6], -m[9])
	elseif k == "RightVector" then
		return Vector3.new(m[1], m[4], m[7])
	elseif k == "UpVector" then
		return Vector3.new(m[2], m[5], m[8])
	elseif k == "Rotation" then
		return mk(0, 0, 0, m)
	end
	return rawget(CFrame, k)
end
local function mmul(a, b)
	local r = {}
	for i = 0, 2 do
		for j = 0, 2 do
			r[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
		end
	end
	return r
end
local function mvec(m, v)
	return Vector3.new(m[1] * v.X + m[2] * v.Y + m[3] * v.Z, m[4] * v.X + m[5] * v.Y + m[6] * v.Z, m[7] * v.X + m[8] * v.Y + m[9] * v.Z)
end
local function mT(m)
	return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
end
function CFrame.new(a, b, c, ...)
	if a == nil then
		return mk(0, 0, 0, I3)
	end
	if isV(a) then
		if isV(b) then
			return CFrame.lookAt(a, b)
		end
		return mk(a.X, a.Y, a.Z, I3)
	end
	local rest = { ... }
	if #rest == 9 then
		return mk(a, b, c, rest)
	end
	return mk(a, b, c, I3)
end
local function rotX(t)
	local c, s = math.cos(t), math.sin(t)
	return { 1, 0, 0, 0, c, -s, 0, s, c }
end
local function rotY(t)
	local c, s = math.cos(t), math.sin(t)
	return { c, 0, s, 0, 1, 0, -s, 0, c }
end
local function rotZ(t)
	local c, s = math.cos(t), math.sin(t)
	return { c, -s, 0, s, c, 0, 0, 0, 1 }
end
function CFrame.Angles(x, y, z)
	return mk(0, 0, 0, mmul(mmul(rotX(x or 0), rotY(y or 0)), rotZ(z or 0)))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromOrientation(x, y, z)
	return mk(0, 0, 0, mmul(mmul(rotY(y or 0), rotX(x or 0)), rotZ(z or 0)))
end
function CFrame.fromAxisAngle(axis, a)
	return CFrame.Angles(0, a, 0)
end
function CFrame.lookAt(pos, target, up)
	up = up or Vector3.new(0, 1, 0)
	local look = (target - pos)
	if look.Magnitude < 1e-9 then
		return mk(pos.X, pos.Y, pos.Z, I3)
	end
	look = look.Unit
	local back = -look
	local right = up:Cross(back)
	if right.Magnitude < 1e-6 then
		right = Vector3.new(1, 0, 0)
	end
	right = right.Unit
	local u = back:Cross(right).Unit
	return mk(pos.X, pos.Y, pos.Z, { right.X, u.X, back.X, right.Y, u.Y, back.Y, right.Z, u.Z, back.Z })
end
function CFrame.fromMatrix(pos, rx, ry, rz)
	rz = rz or rx:Cross(ry)
	return mk(pos.X, pos.Y, pos.Z, { rx.X, ry.X, rz.X, rx.Y, ry.Y, rz.Y, rx.Z, ry.Z, rz.Z })
end
CFrame.__mul = function(a, b)
	if isV(b) then
		return a.p + mvec(a.m, b)
	end
	local p = a.p + mvec(a.m, b.p)
	return mk(p.X, p.Y, p.Z, mmul(a.m, b.m))
end
CFrame.__add = function(a, v)
	local p = a.p + v
	return mk(p.X, p.Y, p.Z, a.m)
end
CFrame.__sub = function(a, v)
	local p = a.p - v
	return mk(p.X, p.Y, p.Z, a.m)
end
CFrame.__tostring = function(c)
	return "CFrame(" .. tostring(c.p) .. ")"
end
function CFrame.Inverse(c)
	local t = mT(c.m)
	local p = -mvec(t, c.p)
	return mk(p.X, p.Y, p.Z, t)
end
function CFrame.ToObjectSpace(a, b)
	return a:Inverse() * b
end
function CFrame.ToWorldSpace(a, b)
	return a * b
end
function CFrame.PointToWorldSpace(a, v)
	return a * v
end
function CFrame.PointToObjectSpace(a, v)
	return a:Inverse() * v
end
function CFrame.VectorToWorldSpace(a, v)
	return mvec(a.m, v)
end
function CFrame.VectorToObjectSpace(a, v)
	return mvec(mT(a.m), v)
end
function CFrame.Lerp(a, b, t)
	local p = a.p:Lerp(b.p, t)
	return mk(p.X, p.Y, p.Z, t < 0.5 and a.m or b.m)
end
function CFrame.GetComponents(c)
	local m = c.m
	return c.p.X, c.p.Y, c.p.Z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
end
function CFrame.ToEulerAnglesXYZ(c)
	return 0, math.atan2(c.m[3], c.m[1]), 0
end
CFrame.ToOrientation = CFrame.ToEulerAnglesXYZ
CFrame.identity = mk(0, 0, 0, I3)

local Color3 = {}
Color3.__index = Color3
function Color3.new(r, g, b)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3)
end
function Color3.fromRGB(r, g, b)
	return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end
function Color3.fromHSV(h, s, v)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	i = i % 6
	local r, g, b
	if i == 0 then
		r, g, b = v, t, p
	elseif i == 1 then
		r, g, b = q, v, p
	elseif i == 2 then
		r, g, b = p, v, t
	elseif i == 3 then
		r, g, b = p, q, v
	elseif i == 4 then
		r, g, b = t, p, v
	else
		r, g, b = v, p, q
	end
	return Color3.new(r, g, b)
end
function Color3.fromHex()
	return Color3.new(1, 1, 1)
end
function Color3.Lerp(a, b, t)
	return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
function Color3.ToHSV(c)
	local r, g, b = c.R, c.G, c.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then
			h = ((g - b) / d) % 6
		elseif mx == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, mx > 0 and d / mx or 0, mx
end
Color3.__eq = function(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end

local function simple(name, fields)
	local T = {}
	T.__index = T
	T.__tostring = function()
		return name
	end
	T.new = function(...)
		local o = { ... }
		local r = setmetatable({}, T)
		for i, f in ipairs(fields) do
			r[f] = o[i]
		end
		r._args = o
		return r
	end
	return T
end
local UDim = simple("UDim", { "Scale", "Offset" })
local UDim2 = {}
UDim2.__index = UDim2
function UDim2.new(xs, xo, ys, yo)
	return setmetatable({ X = UDim.new(xs or 0, xo or 0), Y = UDim.new(ys or 0, yo or 0), Width = UDim.new(xs or 0, xo or 0), Height = UDim.new(ys or 0, yo or 0) }, UDim2)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
UDim2.__add = function(a, b)
	return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
end
UDim2.__sub = function(a, b)
	return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset)
end
local Vector2 = simple("Vector2", { "X", "Y" })
Vector2.zero = Vector2.new(0, 0)
-- (like Roblox: two values that are the same are equal)
Vector2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
UDim.__eq = function(a, b)
	return a.Scale == b.Scale and a.Offset == b.Offset
end
UDim2.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y
end
Vector2.__add = function(a, b)
	return Vector2.new(a.X + b.X, a.Y + b.Y)
end
Vector2.__sub = function(a, b)
	return Vector2.new(a.X - b.X, a.Y - b.Y)
end
Vector2.__mul = function(a, b)
	return type(b) == "number" and Vector2.new(a.X * b, a.Y * b) or Vector2.new(a * b.X, a * b.Y)
end
Vector2.__div = function(a, b)
	return Vector2.new(a.X / b, a.Y / b)
end
local NumberRange = simple("NumberRange", { "Min", "Max" })
local NumberSequence = simple("NumberSequence", { "Keypoints" })
local ColorSequence = simple("ColorSequence", { "Keypoints" })
local NumberSequenceKeypoint = simple("NSK", { "Time", "Value" })
local ColorSequenceKeypoint = simple("CSK", { "Time", "Value" })
local TweenInfo = simple("TweenInfo", { "Time" })
local PhysicalProperties = simple("PhysicalProperties", {})
local Rect = simple("Rect", { "Min", "Max" })
local Ray = simple("Ray", { "Origin", "Direction" })
local Region3 = simple("Region3", {})
local OverlapParams = simple("OverlapParams", {})
local RaycastParams = simple("RaycastParams", {})
local Font = simple("Font", {})
Font.fromEnum = function()
	return Font.new()
end

-- Enum: any Enum.X.Y works
local EnumItemMT = { __tostring = function(e)
	return "Enum." .. e.EnumType .. "." .. e.Name
end }
local Enum = setmetatable({}, {
	__index = function(t, k)
		local list = setmetatable({}, {
			__index = function(t2, k2)
				local e = setmetatable({ Name = k2, EnumType = k, Value = 0 }, EnumItemMT)
				rawset(t2, k2, e)
				return e
			end,
		})
		list.GetEnumItems = function()
			return {}
		end
		rawset(t, k, list)
		return list
	end,
})

local Random = {}
Random.__index = Random
function Random.new(s)
	-- (a seed gives the same numbers every time, as in Roblox; without one they are anybody's guess)
	return setmetatable({ s = s and (math.floor(s) * 7919 + 12345) % 2147483647 }, Random)
end
local function roll(self)
	if not self.s then
		return math.random()
	end
	self.s = (self.s * 48271 + 11) % 2147483647
	return self.s / 2147483647
end
function Random.NextNumber(self, a, b)
	a, b = a or 0, b or 1
	return a + roll(self) * (b - a)
end
function Random.NextInteger(self, a, b)
	return math.min(a + math.floor(roll(self) * (b - a + 1)), b)
end

-- ===== scheduler =====
local now = 0
local queue = {} -- { at = time, co = coroutine, args }
local function schedule(at, co, ...)
	table.insert(queue, { at = at, co = co, args = table.pack(...) })
end
local errors = {}
SHARED.ERRORS = errors
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(errors, tostring(err) .. "\n" .. debug.traceback(co))
	end
end
local task = {}
function task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	schedule(now, co, ...)
	return co
end
function task.delay(t, f, ...)
	local co = coroutine.create(f)
	schedule(now + (t or 0), co, ...)
	return co
end
function task.wait(t)
	local co = coroutine.running()
	schedule(now + math.max(t or 0.03, 0.03), co)
	coroutine.yield()
	return t or 0.03, now
end
function task.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].co == co then
			table.remove(queue, i)
		end
	end
end
function task.synchronize() end
function task.desynchronize() end
local function wait(t)
	return task.wait(t)
end
local function delay(t, f)
	return task.delay(t, f)
end
local function spawn(f)
	return task.defer(f)
end

-- ===== signals =====
local Signal = {}
Signal.__index = Signal
local function newSignal(name)
	return setmetatable({ handlers = {}, name = name }, Signal)
end
function Signal:Connect(fn)
	local h = { fn = fn, connected = true }
	table.insert(self.handlers, h)
	return { Disconnect = function()
		h.connected = false
	end, Connected = true }
end
Signal.connect = Signal.Connect
function Signal:Once(fn)
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		fn(...)
	end)
	return c
end
function Signal:Fire(...)
	-- like Roblox: handlers connected while firing wait for the next Fire; dead ones are dropped
	local list = self.handlers
	local live = {}
	for _, h in ipairs(list) do
		if h.connected then
			table.insert(live, h)
		end
	end
	self.handlers = live
	local snapshot = table.clone(live)
	for _, h in ipairs(snapshot) do
		if h.connected then
			task.spawn(h.fn, ...)
		end
	end
end
function Signal:Wait()
	local co = coroutine.running()
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		task.spawn(co, ...)
	end)
	return coroutine.yield()
end

-- ===== instances =====
local Instance = {}
local BASEPART = { Part = true, WedgePart = true, MeshPart = true, TrussPart = true, SpawnLocation = true, UnionOperation = true, CornerWedgePart = true, Seat = true }
local GUIOBJ = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, TextBox = true, ViewportFrame = true, CanvasGroup = true }
local ISA = {
	BasePart = function(c)
		return BASEPART[c]
	end,
	PVInstance = function(c)
		return BASEPART[c] or c == "Model"
	end,
	GuiObject = function(c)
		return GUIOBJ[c]
	end,
	GuiBase2d = function(c)
		return GUIOBJ[c] or c == "ScreenGui"
	end,
	GuiButton = function(c)
		return c == "TextButton" or c == "ImageButton"
	end,
	LayerCollector = function(c)
		return c == "ScreenGui" or c == "BillboardGui" or c == "SurfaceGui"
	end,
	JointInstance = function(c)
		return c == "Weld" or c == "Motor6D" or c == "ManualWeld"
	end,
	Constraint = function(c)
		return c:find("Constraint") ~= nil
	end,
	LuaSourceContainer = function(c)
		return c == "Script" or c == "LocalScript" or c == "ModuleScript"
	end,
	ValueBase = function(c)
		return c:find("Value") ~= nil
	end,
	Clothing = function(c)
		return c == "Shirt" or c == "Pants"
	end,
	Light = function(c)
		return c:find("Light") ~= nil
	end,
	PostEffect = function(c)
		return c:find("Effect") ~= nil
	end,
	Instance = function()
		return true
	end,
}
local EVENTS = {
	Touched = true, TouchEnded = true, Triggered = true, TriggerEnded = true, PromptButtonHoldBegan = true, Activated = true, MouseButton1Click = true,
	MouseButton1Down = true, MouseButton1Up = true, MouseEnter = true, MouseLeave = true, Destroying = true, ChildAdded = true, ChildRemoved = true,
	DescendantAdded = true, DescendantRemoving = true, AncestryChanged = true, Changed = true, OnServerEvent = true, OnClientEvent = true,
	Event = true, Died = true, StateChanged = true, Running = true, HealthChanged = true, CharacterAdded = true, CharacterRemoving = true,
	Chatted = true, Equipped = true, Unequipped = true, FocusLost = true, MoveToFinished = true, Ended = true, Completed = true,
	OnServerInvoke = false, AttributeChanged = true, Seated = true, Jumping = true, Died2 = true, CharacterAppearanceLoaded = true,
	Idled = true, InputBegan = true, DidLoop = true, Played = true, Stopped = true, Loaded = true,
	PromptGamePassPurchaseFinished = true, PromptProductPurchaseFinished = true, UserSubscriptionStatusChanged = true,
}
local DEFAULTS = {
	BasePart = function(o)
		return { Size = Vector3.new(4, 1, 2), CFrame = CFrame.new(), Anchored = false, CanCollide = true, CanTouch = true, CanQuery = true, Transparency = 0, Reflectance = 0, Color = Color3.new(0.6, 0.6, 0.6), Material = Enum.Material.Plastic, Shape = Enum.PartType.Block, Massless = false, CastShadow = true, AssemblyLinearVelocity = Vector3.new(), Velocity = Vector3.new(), LocalTransparencyModifier = 0, CollisionGroup = "Default", Locked = false, BrickColor = { Name = "Medium stone grey" } }
	end,
	Humanoid = function()
		return { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = true, HipHeight = 2, AutoRotate = true, PlatformStand = false, Sit = false, RigType = Enum.HumanoidRigType.R6, DisplayName = "", MoveDirection = Vector3.new(), RootPart = nil, FloorMaterial = Enum.Material.Air }
	end,
	Model = function()
		return { WorldPivot = CFrame.new() }
	end,
	LayerCollector = function()
		return { Enabled = true }
	end,
	GuiObject = function()
		return { Size = UDim2.new(), Position = UDim2.new(), AnchorPoint = Vector2.new(0, 0), Visible = true, Text = "", TextSize = 14, Rotation = 0, BackgroundTransparency = 0, ZIndex = 1 }
	end,
	UIStroke = function()
		return { Thickness = 1, Transparency = 0, Enabled = true, Color = Color3.new(0, 0, 0) }
	end,
	TextLabel = function()
		return { TextTransparency = 0, TextWrapped = false, TextScaled = false, TextColor3 = Color3.new(0, 0, 0) }
	end,
	TextButton = function()
		return { TextTransparency = 0, TextWrapped = false, TextScaled = false, TextColor3 = Color3.new(0, 0, 0) }
	end,
	UIPadding = function()
		return { PaddingTop = UDim.new(0, 0), PaddingBottom = UDim.new(0, 0), PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 0) }
	end,
	Attachment = function()
		return { Position = Vector3.new(), CFrame = CFrame.new(), WorldPosition = Vector3.new() }
	end,
	Sound = function()
		return { Volume = 0.5, IsPlaying = false, TimeLength = 1, PlaybackSpeed = 1, SoundId = "" }
	end,
}
local InstMT = {}
local ALL = setmetatable({}, { __mode = "v" }) -- (weak: the stand-in must not keep destroyed objects alive, or the leak check sees itself)
local function inst(class, props)
	local o = setmetatable({ __props = {}, __children = {}, __attrs = {}, __signals = {}, __attrSignals = {}, __propSignals = {}, ClassName = class }, InstMT)
	local p = o.__props
	p.Name = class
	p.Archivable = true
	for k, f in pairs(DEFAULTS) do
		if k == class or (ISA[k] and ISA[k](class)) then
			for kk, vv in pairs(f(o)) do
				p[kk] = vv
			end
		end
	end
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	table.insert(ALL, o)
	return o
end
local methods = {}
function methods:IsA(c)
	if self.ClassName == c then
		return true
	end
	local f = ISA[c]
	return f and f(self.ClassName) or false
end
function methods:GetChildren()
	local t = {}
	for _, c in ipairs(self.__children) do
		table.insert(t, c)
	end
	return t
end
function methods:GetDescendants()
	local t = {}
	local function rec(o)
		for _, c in ipairs(o.__children) do
			table.insert(t, c)
			rec(c)
		end
	end
	rec(self)
	return t
end
function methods:FindFirstChild(name, recursive)
	for _, c in ipairs(self.__children) do
		if c.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in ipairs(self.__children) do
			local r = c:FindFirstChild(name, true)
			if r then
				return r
			end
		end
	end
	return nil
end
function methods:FindFirstChildOfClass(cn)
	for _, c in ipairs(self.__children) do
		if c.ClassName == cn then
			return c
		end
	end
end
function methods:FindFirstChildWhichIsA(cn, rec)
	for _, c in ipairs(rec and self:GetDescendants() or self.__children) do
		if c:IsA(cn) then
			return c
		end
	end
end
function methods:FindFirstAncestorOfClass(cn)
	local p = self.Parent
	while p do
		if p.ClassName == cn then
			return p
		end
		p = p.Parent
	end
end
function methods:FindFirstAncestorWhichIsA(cn)
	local p = self.Parent
	while p do
		if p:IsA(cn) then
			return p
		end
		p = p.Parent
	end
end
function methods:FindFirstAncestor(n)
	local p = self.Parent
	while p do
		if p.Name == n then
			return p
		end
		p = p.Parent
	end
end
function methods:IsDescendantOf(a)
	local p = self.Parent
	while p do
		if p == a then
			return true
		end
		p = p.Parent
	end
	return false
end
function methods:IsAncestorOf(d)
	return d:IsDescendantOf(self)
end
function methods:WaitForChild(name, t)
	local c = self:FindFirstChild(name)
	if c then
		return c
	end
	for _ = 1, 50 do
		task.wait(0.1)
		c = self:FindFirstChild(name)
		if c then
			return c
		end
	end
	return nil
end
function methods:Destroy()
	if self.__destroyed then
		return
	end
	self.__destroyed = true
	local s = rawget(self, "__signals").Destroying
	if s then
		s:Fire()
	end
	for _, c in ipairs(self:GetChildren()) do
		c:Destroy()
	end
	self.Parent = nil
end
methods.Remove = methods.Destroy
function methods:IsFocused() -- (TextBox: nothing types here)
	return false
end
function methods:ClearAllChildren()
	for _, c in ipairs(self:GetChildren()) do
		c:Destroy()
	end
end
function methods:Clone()
	local c = inst(self.ClassName)
	for k, v in pairs(self.__props) do
		if k ~= "Parent" then
			c.__props[k] = v
		end
	end
	for k, v in pairs(self.__attrs) do
		c.__attrs[k] = v
	end
	for _, ch in ipairs(self.__children) do
		ch:Clone().Parent = c
	end
	return c
end
function methods:GetAttribute(k)
	return self.__attrs[k]
end
function methods:GetAttributes()
	return self.__attrs
end
function methods:SetAttribute(k, v)
	-- as strict as Roblox: a bad name or a value type attributes cannot hold throws
	if type(k) ~= "string" or #k == 0 or #k > 100 or not k:match("^[%w_]+$") or k:sub(1, 3) == "RBX" then
		error("SetAttribute: invalid attribute name " .. tostring(k), 2)
	end
	local tv = type(v)
	if tv == "function" or tv == "thread" or tv == "userdata" or (tv == "table" and (getmetatable(v) == nil or getmetatable(v) == InstMT)) then
		error("SetAttribute: " .. k .. " cannot hold a " .. (tv == "table" and (getmetatable(v) == InstMT and "Instance" or "table") or tv), 2)
	end
	local same = self.__attrs[k] == v
	self.__attrs[k] = v
	if same then -- (like Roblox: writing the value already there tells nobody)
		return
	end
	local s = self.__attrSignals[k]
	if s then
		s:Fire()
	end
	local any = rawget(self, "__signals").AttributeChanged
	if any then
		any:Fire(k)
	end
end
function methods:GetAttributeChangedSignal(k)
	self.__attrSignals[k] = self.__attrSignals[k] or newSignal()
	return self.__attrSignals[k]
end
function methods:GetPropertyChangedSignal(k)
	self.__propSignals[k] = self.__propSignals[k] or newSignal()
	return self.__propSignals[k]
end
function methods:GetFullName()
	return self.Name
end
-- parts / models
function methods:GetPivot()
	if BASEPART[self.ClassName] then
		return self.CFrame
	end
	local pp = self.PrimaryPart
	if pp then
		return pp.CFrame
	end
	return self.WorldPivot
end
function methods:PivotTo(cf)
	local old = self:GetPivot()
	local delta = cf * old:Inverse()
	if BASEPART[self.ClassName] then
		self.CFrame = cf
		return
	end
	for _, d in ipairs(self:GetDescendants()) do
		if BASEPART[d.ClassName] then
			d.CFrame = delta * d.CFrame
		end
	end
	self.WorldPivot = cf
end
function methods:SetPrimaryPartCFrame(cf)
	self:PivotTo(cf)
end
function methods:GetExtentsSize()
	return Vector3.new(4, 4, 4)
end
function methods:GetBoundingBox()
	return self:GetPivot(), Vector3.new(4, 4, 4)
end
function methods:ScaleTo() end
function methods:GetScale()
	return 1
end
function methods:MoveTo() end
function methods:Move(dir)
	rawget(self, "__props").MoveDirection = dir or Vector3.new() -- (no physics here: the walk direction is what tests read)
end
function methods:BreakJoints() end
function methods:GetMass()
	return 1
end
function methods:SetNetworkOwner() end
function methods:GetNetworkOwner() end
function methods:ApplyImpulse() end
function methods:GetConnectedParts()
	return {}
end
function methods:GetTouchingParts()
	return {}
end
-- humanoid
function methods:TakeDamage(n)
	self.Health = self.Health - n
end
function methods:ChangeState() end
function methods:SetStateEnabled() end
function methods:GetState()
	return Enum.HumanoidStateType.Running
end
function methods:AddAccessory(a)
	a.Parent = self.Parent
end
function methods:ApplyDescription() end
function methods:GetAppliedDescription()
	return inst("HumanoidDescription")
end
function methods:EquipTool(t)
	t.Parent = self.Parent
end
function methods:UnequipTools() end
function methods:LoadAnimation()
	return { Play = function() end, Stop = function() end, AdjustSpeed = function() end }
end
-- sounds / fx / tweens
function methods:Play()
	if self.ClassName == "Sound" then
		self.IsPlaying = true
	end
end
function methods:Stop()
	if self.ClassName == "Sound" then
		self.IsPlaying = false
	end
end
function methods:Pause() end
function methods:Resume() end
function methods:Cancel() end
function methods:Emit() end
function methods:Clear() end
-- remotes
function methods:FireClient(plr, ...)
	log("FireClient", self.Name, plr and plr.Name, ...)
	if SHARED.CLIENT_PLAYER and plr == SHARED.CLIENT_PLAYER then
		self.OnClientEvent:Fire(...)
	end
end
function methods:FireAllClients(...)
	log("FireAllClients", self.Name, ...)
end
function methods:Fire(...)
	local s = self.Event
	s:Fire(...)
end
function methods:InvokeClient() end
function methods:FireServer(...)
	log("FireServer", self.Name, ...)
	self.OnServerEvent:Fire(SHARED.CLIENT_PLAYER, ...)
end
function methods:InvokeServer(...)
	local f = self.OnServerInvoke
	if type(f) == "function" then
		return f(SHARED.CLIENT_PLAYER, ...)
	end
	return nil
end
function methods:Invoke(...)
	local f = rawget(self, "OnInvoke") or self.OnInvoke
	if type(f) == "function" then
		return f(...)
	end
end
-- player
function methods:Kick(msg)
	log("Kick", self.Name, msg)
end
function methods:LoadCharacter()
	SHARED.spawnCharacter(self)
end
function methods:GetRankInGroup()
	return 0
end
function methods:IsInGroup()
	return false
end
function methods:GetFriendsOnline()
	return {}
end
function methods:GetJoinData()
	return {}
end
function methods:DistanceFromCharacter()
	return 0
end
function methods:GetMouse()
	return {}
end
function methods:GetGroupsAsync(userId) -- (tests: SHARED.GROUPS[userId] = { { Id = n } })
	return (SHARED.GROUPS or {})[userId] or {}
end
function methods:GetNetworkPing()
	return 0
end
-- gui
function methods:TweenSize() end
function methods:TweenPosition() end
function methods:TweenSizeAndPosition() end
function methods:CaptureFocus() end
function methods:ReleaseFocus() end

-- real GUI layout: AbsoluteSize / AbsolutePosition from Size, Position, AnchorPoint and an aspect-ratio
-- constraint, down from the screen (VIEWPORT) or a billboard's own size (studs x 50 px)
local VIEWPORT = { X = 1920, Y = 1080 }
local INSETS = { L = 0, T = 0, R = 0, B = 0, Bar = 0 } -- a phone's notch, and Roblox's own top bar
local layoutOf
local function guiRect(o)
	local p = rawget(o, "__props")
	local c = o.ClassName
	if c == "ScreenGui" then
		local how = p.ScreenInsets and p.ScreenInsets.Name or (p.IgnoreGuiInset and "DeviceSafeInsets" or "CoreUISafeInsets")
		if how == "None" then
			return 0, 0, VIEWPORT.X, VIEWPORT.Y
		end
		local top = INSETS.T + (how == "CoreUISafeInsets" and INSETS.Bar or 0)
		return INSETS.L, top, VIEWPORT.X - INSETS.L - INSETS.R, VIEWPORT.Y - top - INSETS.B
	end
	if c == "BillboardGui" or c == "SurfaceGui" then
		local sz = p.Size
		return 0, 0, sz and (sz.X.Offset + sz.X.Scale * 50) or 100, sz and (sz.Y.Offset + sz.Y.Scale * 50) or 100
	end
	if not GUIOBJ[c] then
		return 0, 0, VIEWPORT.X, VIEWPORT.Y
	end
	local par = p.Parent
	local px, py, pw, ph = 0, 0, VIEWPORT.X, VIEWPORT.Y
	if par then
		px, py, pw, ph = layoutOf(par)
		if par.ClassName == "TextButton" then -- (a button rises and sinks by its padding)
			for _, ch in ipairs(rawget(par, "__children")) do
				if ch.ClassName == "UIPadding" then
					local q = rawget(ch, "__props")
					py += q.PaddingTop.Offset
					ph -= q.PaddingTop.Offset + q.PaddingBottom.Offset
				end
			end
		end
	end
	local sz, pos, an = p.Size or UDim2.new(), p.Position or UDim2.new(), p.AnchorPoint or Vector2.new(0, 0)
	local yy, xx = p.SizeConstraint == Enum.SizeConstraint.RelativeYY, p.SizeConstraint == Enum.SizeConstraint.RelativeXX
	local w = sz.X.Scale * (yy and ph or pw) + sz.X.Offset
	local h = sz.Y.Scale * (xx and pw or ph) + sz.Y.Offset
	for _, ch in ipairs(rawget(o, "__children")) do
		if ch.ClassName == "UIAspectRatioConstraint" then
			local ar = rawget(ch, "__props").AspectRatio or 1
			if w / math.max(h, 1e-6) > ar then
				w = h * ar
			else
				h = w / ar
			end
		end
	end
	local x = px + pos.X.Scale * pw + pos.X.Offset - an.X * w
	local y = py + pos.Y.Scale * ph + pos.Y.Offset - an.Y * h
	return x, y, w, h
end
layoutOf = guiRect

STRICT_MEMBERS = {}
local function members(class, list)
	local t = {}
	for _, k in ipairs(list) do
		t[k] = true
	end
	for _, k in ipairs({ "Name", "Parent", "ClassName", "Archivable" }) do
		t[k] = true
	end
	STRICT_MEMBERS[class] = t
end
members("Model", { "PrimaryPart", "WorldPivot", "ModelStreamingMode", "LevelOfDetail", "Scale" })
members("Humanoid", { "Health", "MaxHealth", "WalkSpeed", "JumpPower", "JumpHeight", "UseJumpPower", "HipHeight", "AutoRotate", "PlatformStand", "Sit", "RigType", "DisplayName", "MoveDirection", "RootPart", "FloorMaterial", "DisplayDistanceType", "HealthDisplayType", "NameDisplayDistance", "HealthDisplayDistance", "BreakJointsOnDeath", "RequiresNeck", "AutoJumpEnabled", "EvaluateStateMachine", "Jump", "MaxSlopeAngle", "WalkToPoint", "WalkToPart", "TargetPoint", "SeatPart", "CameraOffset" })
PLAYER_MEMBERS = {}
for _, k in ipairs({ "UserId", "Name", "DisplayName", "Team", "TeamColor", "Neutral", "MembershipType", "AccountAge", "FollowUserId", "LocaleId", "CameraMode", "CameraMaxZoomDistance", "CameraMinZoomDistance", "DevComputerMovementMode", "DevTouchMovementMode", "ReplicationFocus", "RespawnLocation", "GameplayPaused", "CharacterAppearanceId", "AutoJumpEnabled", "HealthDisplayDistance", "NameDisplayDistance", "Archivable", "ClassName" }) do
	PLAYER_MEMBERS[k] = true
end
InstMT.__index = function(o, k)
	local m = methods[k]
	if m then
		return m
	end
	if k == "AbsoluteSize" or k == "AbsolutePosition" then
		local x, y, w, h = guiRect(o)
		if k == "AbsoluteSize" then
			return Vector2.new(w, h)
		end
		return Vector2.new(x, y)
	end
	if k == "ViewportSize" and o.ClassName == "Camera" then
		return Vector2.new(VIEWPORT.X, VIEWPORT.Y)
	end
	local p = rawget(o, "__props")
	if k == "Parent" then
		return p.Parent
	end
	if k == "Position" and BASEPART[o.ClassName] then
		return p.CFrame.Position
	end
	if k == "Orientation" and BASEPART[o.ClassName] then
		return Vector3.new()
	end
	if k == "Rotation" and BASEPART[o.ClassName] then
		return Vector3.new()
	end
	if k == "PrimaryPart" or k == "Character" then
		return p[k]
	end
	local v = p[k]
	if v ~= nil then
		return v
	end
	if EVENTS[k] or (type(k) == "string" and (k:match("Added$") or k:match("Removing$") or k:match("Removed$") or k:match("Finished$") or k:match("Changed$") or k:match("Stepped$") or k == "Heartbeat" or k:match("Simulation$") or k:match("Began$") or k:match("Ended$") or k:match("Released$") or k:match("Gained$") or k:match("Lost$") or k:match("Close$") or k:match("Fired$"))) then
		local s = rawget(o, "__signals")
		s[k] = s[k] or newSignal(k)
		return s[k]
	end
	-- a child with that name?
	for _, c in ipairs(rawget(o, "__children")) do
		if c.Name == k then
			return c
		end
	end
	-- a Player is strict, as in Roblox: reading a member it does not have throws
	-- (e.g. player.Partner: "Partner is not a valid member of Player")
	if rawget(o, "ClassName") == "Player" and type(k) == "string" and not PLAYER_MEMBERS[k] then
		error(k .. " is not a valid member of Player \"Players." .. tostring(p.Name) .. "\"", 2)
	end
	-- Models and Humanoids too: anything that is not a property or a child throws, as in Roblox
	local strict = STRICT_MEMBERS[rawget(o, "ClassName")]
	if strict and type(k) == "string" and not strict[k] and k:sub(1, 2) ~= "__" then
		error(k .. " is not a valid member of " .. rawget(o, "ClassName") .. " \"" .. tostring(p.Name) .. "\"", 2)
	end
	return nil
end
-- layout / style objects only have a few properties; real Roblox errors on anything else
local UI_PROPS = {
	UIAspectRatioConstraint = { AspectRatio = 1, DominantAxis = 1, AspectType = 1 },
	UICorner = { CornerRadius = 1 },
	UIGradient = { Color = 1, Offset = 1, Rotation = 1, Transparency = 1, Enabled = 1 },
	UIGridLayout = { CellPadding = 1, CellSize = 1, SortOrder = 1, FillDirection = 1, HorizontalAlignment = 1, VerticalAlignment = 1, StartCorner = 1 },
	UIListLayout = { FillDirection = 1, HorizontalAlignment = 1, VerticalAlignment = 1, Padding = 1, SortOrder = 1, Wraps = 1 },
	UIPadding = { PaddingBottom = 1, PaddingLeft = 1, PaddingRight = 1, PaddingTop = 1 },
	UIScale = { Scale = 1 },
	UIStroke = { ApplyStrokeMode = 1, Color = 1, LineJoinMode = 1, Thickness = 1, Transparency = 1, Enabled = 1 },
}
-- GUI objects: real Roblox rejects any field that is not a property ("Who is not a valid member of Frame"),
-- so the harness does too (a Frame used as a table stopped the real client while the tests passed)
do
	local common = {}
	for _, k in ipairs({ "Active", "AnchorPoint", "AutomaticSize", "BackgroundColor3", "BackgroundTransparency", "BorderColor3",
		"BorderMode", "BorderSizePixel", "ClipsDescendants", "Interactable", "LayoutOrder", "Position", "Rotation", "Selectable",
		"Size", "SizeConstraint", "Visible", "ZIndex", "Archivable" }) do
		common[k] = 1
	end
	local text = { "Font", "FontFace", "LineHeight", "MaxVisibleGraphemes", "RichText", "Text", "TextColor3", "TextScaled", "TextSize",
		"TextStrokeColor3", "TextStrokeTransparency", "TextTransparency", "TextTruncate", "TextWrapped", "TextXAlignment", "TextYAlignment" }
	local image = { "Image", "ImageColor3", "ImageRectOffset", "ImageRectSize", "ImageTransparency", "ResampleMode", "ScaleType",
		"SliceCenter", "SliceScale", "TileSize" }
	local button = { "AutoButtonColor", "Modal", "Selected", "Style" }
	local function cls(...)
		local t = table.clone(common)
		for _, list in ipairs({ ... }) do
			for _, k in ipairs(list) do
				t[k] = 1
			end
		end
		return t
	end
	UI_PROPS.Frame = cls({ "Style" })
	UI_PROPS.TextLabel = cls(text)
	UI_PROPS.TextButton = cls(text, button)
	UI_PROPS.TextBox = cls(text, { "ClearTextOnFocus", "MultiLine", "PlaceholderColor3", "PlaceholderText", "TextEditable", "CursorPosition" })
	UI_PROPS.ImageLabel = cls(image)
	UI_PROPS.ImageButton = cls(image, button, { "HoverImage", "PressedImage" })
	UI_PROPS.ScrollingFrame = cls({ "CanvasPosition", "CanvasSize", "AutomaticCanvasSize", "ScrollBarThickness", "ScrollBarImageColor3",
		"ScrollingDirection", "ScrollingEnabled", "ElasticBehavior", "ScrollBarImageTransparency", "VerticalScrollBarInset" })
	UI_PROPS.CanvasGroup = cls({ "GroupColor3", "GroupTransparency" })
end
InstMT.__newindex = function(o, k, v)
	local allowed = UI_PROPS[rawget(o, "ClassName")]
	if allowed and type(k) == "string" and k:sub(1, 2) ~= "__" and k ~= "Parent" and k ~= "Name" and not allowed[k] then
		error(k .. " is not a valid member of " .. rawget(o, "ClassName"), 2)
	end
	local p = rawget(o, "__props")
	if k == "Parent" then
		local old = p.Parent
		if old == v then
			return
		end
		if old then
			local ch = rawget(old, "__children")
			for i, c in ipairs(ch) do
				if c == o then
					table.remove(ch, i)
					break
				end
			end
		end
		p.Parent = v
		if v then
			table.insert(rawget(v, "__children"), o)
			local a = v
			while a do
				local s = rawget(a, "__signals").DescendantAdded
				if s then
					s:Fire(o)
				end
				a = a.Parent
			end
			local s = rawget(v, "__signals").ChildAdded
			if s then
				s:Fire(o)
			end
		end
		return
	end
	if k == "Position" and BASEPART[o.ClassName] then
		local cf = p.CFrame
		p.CFrame = CFrame.new(v.X, v.Y, v.Z) * cf.Rotation
		return
	end
	if k == "Orientation" and BASEPART[o.ClassName] then
		return
	end
	if type(k) == "string" and k:sub(1, 2) ~= "__" then
		local same = p[k] == v
		p[k] = v
		-- (Roblox: scaled text always wraps, and turning the wrap off turns the scaling off: the words fall to 8 px)
		if k == "TextScaled" and v == true then
			p.TextWrapped = true
		elseif k == "TextWrapped" and v == false and p.TextScaled then
			p.TextScaled = false
			p.TextSize = p.TextSize or 8
		end
		local s = rawget(o, "__propSignals")[k]
		if s and not same then -- (like Roblox: writing the value already there tells nobody)
			s:Fire()
		end
	else
		rawset(o, k, v)
	end
end
InstMT.__tostring = function(o)
	return o.Name
end
local MADE = {} -- [class] = how many a script made (tests read E.__MADE)
function Instance.new(class, parent)
	MADE[class] = (MADE[class] or 0) + 1
	MADE.All = (MADE.All or 0) + 1
	if MADE.Trace then
		MADE.Trace(class)
	end
	local o = inst(class)
	if parent then
		o.Parent = parent
	end
	return o
end

-- ===== services =====
local game = inst("DataModel")
game.Name = "Game"
local services = {}
local function service(name)
	if not services[name] then
		local s = inst(name)
		s.Name = name
		s.Parent = game
		services[name] = s
	end
	return services[name]
end
function methods:GetService(name)
	return service(name)
end
function methods:IsLoaded()
	return true
end
game.PlaceId = 1
game.GameId = 1
game.JobId = "test"
game.PrivateServerId = ""
game.PrivateServerOwnerId = 0
game.CreatorId = 1
game.CreatorType = Enum.CreatorType.User
SHARED.CLOSE = {}
function methods:BindToClose(fn)
	table.insert(SHARED.CLOSE, fn)
end

local Workspace = service("Workspace")
Workspace.Gravity = 196.2
Workspace.CurrentCamera = inst("Camera")
function methods:GetServerTimeNow()
	return 1700000000 + now
end
function methods:Raycast()
	return nil
end
function methods:GetPartBoundsInBox()
	return {}
end
function methods:GetPartBoundsInRadius()
	return {}
end
function methods:GetPartsInPart()
	return {}
end

-- Players
local Players = service("Players")
local plist = {}
function methods:GetPlayers()
	local t = {}
	for _, p in ipairs(plist) do
		table.insert(t, p)
	end
	return t
end
function methods:GetPlayerByUserId(id)
	for _, p in ipairs(plist) do
		if p.UserId == id then
			return p
		end
	end
end
function methods:GetPlayerFromCharacter(c)
	for _, p in ipairs(plist) do
		if p.Character == c then
			return p
		end
	end
end
SHARED.BANS = {}
function methods:BanAsync(c)
	for _, id in ipairs(c.UserIds) do
		SHARED.BANS[id] = c
	end
end
function methods:UnbanAsync(c)
	for _, id in ipairs(c.UserIds) do
		SHARED.BANS[id] = nil
	end
end
function methods:FilterStringAsync(text, from) -- TextService: "badword" stands for anything Roblox would hide
	assert(type(text) == "string" and type(from) == "number", "FilterStringAsync: bad arguments")
	assert(not SHARED.FILTER_DOWN, "FilterStringAsync: no answer")
	return { GetNonChatStringForBroadcastAsync = function()
		return (text:gsub("badword", "#######"))
	end }
end
SHARED.FRIENDS = {} -- [userId] = { friend ids }
local function onePage(list)
	return { IsFinished = true, AdvanceToNextPageAsync = function() end, GetCurrentPage = function()
		return list
	end }
end
function methods:GetFriendsAsync(id)
	local out = {}
	for _, f in ipairs(SHARED.FRIENDS[id] or {}) do
		table.insert(out, { Id = f, Username = "Friend" .. f, DisplayName = "Friend" .. f })
	end
	return onePage(out)
end
function methods:GetUserInfosByUserIdsAsync(ids)
	assert(#ids <= 200, "GetUserInfosByUserIdsAsync: too many")
	local out = {}
	for _, id in ipairs(ids) do
		table.insert(out, { Id = id, Username = "User" .. id, DisplayName = "User" .. id, HasVerifiedBadge = false })
	end
	return out
end
function methods:GetNameFromUserIdAsync(id)
	return "User" .. id
end
function methods:GetUserThumbnailAsync()
	return "rbxthumb://", true
end
function methods:GetHumanoidDescriptionFromUserId()
	return inst("HumanoidDescription")
end
function methods:CreateHumanoidModelFromDescription()
	return inst("Model")
end
function methods:GetUserIdFromNameAsync()
	return 1
end
Players.RespawnTime = 5
Players.CharacterAutoLoads = true

-- RunService
local RunService = service("RunService")
function methods:IsStudio()
	return true
end
function methods:IsServer()
	return true
end
function methods:IsClient()
	return false
end
function methods:IsRunning()
	return true
end
SHARED.RENDER = {}
function methods:BindToRenderStep(name, prio, fn)
	SHARED.RENDER[name] = fn
end
function methods:UnbindFromRenderStep(name)
	SHARED.RENDER[name] = nil
end

-- CollectionService
local tags = {}
function methods:AddTag(o, t)
	tags[t] = tags[t] or {}
	tags[t][o] = true
	local s = rawget(service("CollectionService"), "__signals")["Added_" .. t]
	if s then
		s:Fire(o)
	end
end
function methods:RemoveTag(o, t)
	if tags[t] then
		tags[t][o] = nil
	end
end
function methods:HasTag(o, t)
	return tags[t] ~= nil and tags[t][o] == true
end
function methods:GetTagged(t)
	local r = {}
	for o in pairs(tags[t] or {}) do
		if not o.__destroyed then
			table.insert(r, o)
		end
	end
	return r
end
function methods:GetInstanceAddedSignal(t)
	local s = rawget(service("CollectionService"), "__signals")
	s["Added_" .. t] = s["Added_" .. t] or newSignal()
	return s["Added_" .. t]
end
function methods:GetInstanceRemovedSignal()
	return newSignal()
end

-- DataStores (in memory)
local stores = {}
SHARED.STORES = stores
local function newStore(name, ordered)
	local st = { name = name, data = {}, Fail = 0 }
	local function maybeFail(self)
		if self.Fail > 0 then
			self.Fail -= 1
			error("DataStore request failed (simulated)")
		end
	end
	function st:GetAsync(k)
		maybeFail(self)
		if self.data[k] == nil then
			return -- like Roblox: NO values at all (not even nil) for a missing key
		end
		return self.data[k]
	end
	function st:SetAsync(k, v)
		self.data[k] = v
		log("SetAsync", name, k, type(v) == "table" and "{table}" or v)
	end
	function st:UpdateAsync(k, fn)
		maybeFail(self)
		local cur = self.data[k]
		if type(cur) == "table" then
			cur = table.clone(cur) -- the callback gets a copy, like the real service
		end
		local v = fn(cur)
		if v ~= nil then
			self.data[k] = v
		end
		return v
	end
	function st:RemoveAsync(k)
		self.data[k] = nil
	end
	function st:IncrementAsync(k, d)
		self.data[k] = (self.data[k] or 0) + (d or 1)
		return self.data[k]
	end
	function st:GetSortedAsync(asc, n, lo, hi)
		local list = {}
		for k, v in pairs(self.data) do
			if (not lo or v >= lo) and (not hi or v <= hi) then
				table.insert(list, { key = k, value = v })
			end
		end
		table.sort(list, function(a, b)
			if asc then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		local page = {}
		for i = 1, math.min(n, #list) do
			page[i] = list[i]
		end
		return { GetCurrentPage = function()
			return page
		end, IsFinished = true, AdvanceToNextPageAsync = function() end }
	end
	stores[name] = st
	return st
end
function methods:GetDataStore(name, scope)
	return stores[name] or newStore(name)
end
function methods:GetOrderedDataStore(name)
	return stores[name] or newStore(name, true)
end
function methods:GetRequestBudgetForRequestType()
	return 100
end

-- MemoryStores: shared by "every server", values copied in and out like the real thing (SHARED.MEM[name].data).
-- SHARED.MEM_FAIL = n makes the next n calls error
SHARED.MEM = {}
local function memCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for a, b in pairs(v) do
		out[a] = memCopy(b)
	end
	return out
end
local function memMap(name)
	local m = SHARED.MEM[name]
	if m then
		return m
	end
	m = { data = {}, sort = {}, till = {} }
	SHARED.MEM[name] = m
	local function guard(key)
		if (SHARED.MEM_FAIL or 0) > 0 then
			SHARED.MEM_FAIL -= 1
			error("MemoryStore: request failed (mock)")
		end
		if key ~= nil then
			assert(type(key) == "string" and #key > 0 and #key <= 128, "MemoryStore: bad key")
			if m.till[key] and now >= m.till[key] then
				m.data[key], m.sort[key], m.till[key] = nil, nil, nil
			end
		end
	end
	function m:GetAsync(key)
		guard(key)
		return memCopy(m.data[key]), m.sort[key]
	end
	function m:SetAsync(key, value, expiration, sortKey)
		guard(key)
		assert(type(expiration) == "number" and expiration > 0, "MemoryStore: expiration needed")
		local had = m.data[key] ~= nil
		m.data[key], m.sort[key], m.till[key] = memCopy(value), sortKey, now + expiration
		return had
	end
	function m:UpdateAsync(key, fn, expiration)
		guard(key)
		assert(type(expiration) == "number" and expiration > 0, "MemoryStore: expiration needed")
		local v, s = fn(memCopy(m.data[key]), m.sort[key])
		if v == nil then
			return nil
		end
		m.data[key], m.sort[key], m.till[key] = memCopy(v), s, now + expiration
		return memCopy(v), s
	end
	function m:RemoveAsync(key)
		guard(key)
		m.data[key], m.sort[key], m.till[key] = nil, nil, nil
	end
	function m:GetRangeAsync(dir, count, lower, upper)
		guard()
		assert(count <= 200, "MemoryStore: 200 rows at most")
		local rows = {}
		for key, v in pairs(m.data) do
			local s = m.sort[key]
			if (not m.till[key] or now < m.till[key]) and (not lower or s > lower.sortKey) and (not upper or s < upper.sortKey) then
				table.insert(rows, { key = key, value = memCopy(v), sortKey = s })
			end
		end
		table.sort(rows, function(a, b)
			return a.sortKey < b.sortKey
		end)
		return rows
	end
	return m
end
function methods:GetSortedMap(name)
	return memMap(name)
end
function methods:GetHashMap(name)
	return memMap(name)
end
-- teleports: SHARED.TELEPORTS gets { Players, Options, Data }; SHARED.TELEPORT_FAIL = n makes the next n error
SHARED.TELEPORTS = {}
service("TeleportService").TeleportInitFailed = newSignal()
function methods:SetTeleportData(d)
	rawset(self, "__tpdata", d)
end
function methods:TeleportAsync(place, players, options)
	if (SHARED.TELEPORT_FAIL or 0) > 0 then
		SHARED.TELEPORT_FAIL -= 1
		error("Teleport failed (mock)")
	end
	table.insert(SHARED.TELEPORTS, { Place = place, Players = players, Options = options, Data = options and rawget(options, "__tpdata") })
end

-- Marketplace
local MPS = service("MarketplaceService")
-- tests: SHARED.OWNS["userId:passId"] = true owns a pass; SHARED.PASS_FAIL = n makes the next n checks error
function methods:UserOwnsGamePassAsync(uid, id)
	if (SHARED.PASS_FAIL or 0) > 0 then
		SHARED.PASS_FAIL -= 1
		error("HTTP 500 (mock)")
	end
	return (SHARED.OWNS or {})[tostring(uid) .. ":" .. tostring(id)] == true
end
function methods:PlayerOwnsAsset()
	return false
end
function methods:GetProductInfo()
	return { PriceInRobux = 10, Name = "x" }
end
function methods:PromptGamePassPurchase(p, id)
	log("PromptGamePassPurchase", p.Name, id)
end
function methods:PromptProductPurchase(p, id)
	log("PromptProductPurchase", p.Name, id)
end
-- tests: SHARED.SUBS["userId:EXP-id"] = true is subscribed; SHARED.SUB_FAIL = n makes the next n checks error
function methods:GetUserSubscriptionStatusAsync(p, id)
	if (SHARED.SUB_FAIL or 0) > 0 then
		SHARED.SUB_FAIL -= 1
		error("HTTP 500 (mock)")
	end
	local on = (SHARED.SUBS or {})[tostring(p.UserId) .. ":" .. tostring(id)] == true
	return { IsSubscribed = on, IsRenewing = on }
end
function methods:GetSubscriptionProductInfoAsync()
	return { Name = "x", DisplayPrice = "$4.99", DisplaySubscriptionPeriod = "/month", IsForSale = true }
end
function methods:PromptSubscriptionPurchase(p, id)
	log("PromptSubscriptionPurchase", p.Name, id)
end

-- misc services
function methods:Create(obj, info, props)
	return { Play = function()
		for k, v in pairs(props) do
			obj[k] = v
		end
	end, Cancel = function() end, Pause = function() end, Completed = newSignal() }
end
function methods:AddItem(o, t)
	task.delay(t or 10, function()
		o:Destroy()
	end)
end
function methods:JSONEncode()
	return "{}"
end
function methods:JSONDecode()
	return {}
end
local guids = 0
function methods:GenerateGUID() -- unique each time, like Roblox
	guids += 1
	return string.format("guid-%08d", guids)
end
function methods:RegisterCollisionGroup(name)
	if rawget(self, "__groups") == nil then
		rawset(self, "__groups", {})
	end
	self.__groups[name] = true
end
function methods:CollisionGroupSetCollidable() end
function methods:CollisionGroupsAreCollidable()
	return true
end
function methods:IsCollisionGroupRegistered(name)
	return rawget(self, "__groups") ~= nil and self.__groups[name] == true
end
function methods:CreateCollisionGroup() end
function methods:SetPartCollisionGroup() end
function methods:SubscribeAsync()
	return { Disconnect = function() end }
end
function methods:PublishAsync() end
function methods:UserHasBadgeAsync()
	return false
end
function methods:AwardBadge() end
function methods:LoadAsset()
	return inst("Model")
end
function methods:DisplaySystemMessage() end
function methods:GetAsync()
	return nil
end

local env = {
	Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, UDim = UDim, UDim2 = UDim2, Vector2 = Vector2,
	NumberRange = NumberRange, NumberSequence = NumberSequence, ColorSequence = ColorSequence,
	NumberSequenceKeypoint = NumberSequenceKeypoint, ColorSequenceKeypoint = ColorSequenceKeypoint,
	TweenInfo = TweenInfo, PhysicalProperties = PhysicalProperties, Rect = Rect, Ray = Ray, Region3 = Region3,
	OverlapParams = OverlapParams, RaycastParams = RaycastParams, Font = Font, BrickColor = { new = function() return {} end, Random = function() return {} end },
	__MADE = MADE,
	Enum = Enum, Random = Random, Instance = Instance, game = game, workspace = Workspace, task = task, wait = wait, delay = delay, spawn = spawn,
	tick = function() return now end, time = function() return now end, os = setmetatable({ clock = function() return now end, time = function(t) return t and os.time(t) or 1700000000 + math.floor(now) end }, { __index = os }),
	warn = function(...) log("WARN", ...) end, print = function(...) log("PRINT", ...) end,
	typeof = function(v)
		local mt = type(v) == "table" and getmetatable(v)
		if mt == Vector3 then return "Vector3" elseif mt == CFrame then return "CFrame" elseif mt == Color3 then return "Color3" elseif mt == Rect then return "Rect"
		elseif mt == InstMT then return "Instance" elseif mt == EnumItemMT then return "EnumItem" end
		return type(v)
	end,
	DateTime = { now = function() return { UnixTimestamp = 1700000000 + math.floor(now), UnixTimestampMillis = 1700000000000 + math.floor(now * 1000), ToUniversalTime = function() return { Year = 2026, Month = 1, Day = 1, Hour = 0 } end } end },
}
env.__VIEWPORT = function(w, h)
	VIEWPORT.X, VIEWPORT.Y = w, h
	local cam = Workspace.CurrentCamera
	local sig = rawget(cam, "__propSignals")
	if sig and sig.ViewportSize then
		sig.ViewportSize:Fire()
	end
end
-- a real phone: what its camera notch and home bar take from each side, and Roblox's top bar (none: all zero)
env.__INSETS = function(l, top, r, b, bar)
	INSETS.L, INSETS.T, INSETS.R, INSETS.B, INSETS.Bar = l or 0, top or 0, r or 0, b or 0, bar or 0
end
-- Roblox tells whoever asked when a part's size on screen has changed; here a test asks for it (it is slow to watch)
env.__RESIZED = function(root)
	local function walk(o)
		local s = rawget(o, "__propSignals")
		s = s and s.AbsoluteSize
		if s then
			local a = o.AbsoluteSize
			local key = math.floor(a.X * 10) .. "x" .. math.floor(a.Y * 10)
			if rawget(o, "__sized") ~= key then
				rawset(o, "__sized", key)
				s:Fire()
			end
		end
		for _, c in ipairs(o:GetChildren()) do
			local p = rawget(c, "__props")
			if p.Visible ~= false then
				walk(c)
			end
		end
	end
	walk(root)
end
env.__STEP = function(seconds)
	local target = now + seconds
	local hb = rawget(RunService, "__signals")
	while now < target do
		now = now + 1 / 30
		local s = hb.Heartbeat
		if s then
			s:Fire(1 / 30)
		end
		local st = hb.Stepped
		if st then
			st:Fire(now, 1 / 30)
		end
		local rs = hb.RenderStepped
		if rs then
			rs:Fire(1 / 30)
		end
		for name, fn in pairs(SHARED.RENDER) do
			local co = coroutine.create(fn)
			resume(co, 1 / 30)
		end
		local ran = true
		local guard = 0
		while ran and guard < 20 do
			ran = false
			guard += 1
			table.sort(queue, function(a, b)
				return a.at < b.at
			end)
			local due = {}
			for i = #queue, 1, -1 do
				if queue[i].at <= now then
					table.insert(due, 1, table.remove(queue, i))
				end
			end
			for _, q in ipairs(due) do
				if coroutine.status(q.co) == "suspended" then
					ran = true
					resume(q.co, table.unpack(q.args, 1, q.args.n))
				end
			end
		end
	end
end
env.__service = service
env.__shared = SHARED
env.__inst = inst
env.__players = plist
env.__signal = newSignal
env.__now = function()
	return now
end
return env
