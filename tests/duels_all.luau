SRC_MOCK = [==[--!nocheck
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
	return 0, 0, math.max(c.R, c.G, c.B)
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
local Rect = simple("Rect", {})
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
local seed = 1
function Random.new(s)
	return setmetatable({ s = s or seed }, Random)
end
function Random.NextNumber(self, a, b)
	a, b = a or 0, b or 1
	return a + math.random() * (b - a)
end
function Random.NextInteger(self, a, b)
	return math.random(a, b)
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
		return GUIOBJ[c]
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
		return { Enabled = true, AbsoluteSize = Vector2.new(1920, 1080), AbsolutePosition = Vector2.new(0, 0) }
	end,
	GuiObject = function()
		return { Size = UDim2.new(), Position = UDim2.new(), AbsolutePosition = Vector2.new(0, 0), AbsoluteSize = Vector2.new(100, 100), Visible = true, Text = "", TextSize = 14, Rotation = 0, BackgroundTransparency = 0, ZIndex = 1 }
	end,
	Attachment = function()
		return { Position = Vector3.new(), CFrame = CFrame.new(), WorldPosition = Vector3.new() }
	end,
	Sound = function()
		return { Volume = 0.5, IsPlaying = false, TimeLength = 1, PlaybackSpeed = 1, SoundId = "" }
	end,
}
local InstMT = {}
local ALL = {}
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
	self.__attrs[k] = v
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
function methods:Move() end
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
function methods:Play() end
function methods:Stop() end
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
function methods:GetNetworkPing()
	return 0
end
-- gui
function methods:TweenSize() end
function methods:TweenPosition() end
function methods:TweenSizeAndPosition() end
function methods:CaptureFocus() end
function methods:ReleaseFocus() end

InstMT.__index = function(o, k)
	local m = methods[k]
	if m then
		return m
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
		p[k] = v
		local s = rawget(o, "__propSignals")[k]
		if s then
			s:Fire()
		end
	else
		rawset(o, k, v)
	end
end
InstMT.__tostring = function(o)
	return o.Name
end
function Instance.new(class, parent)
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
game.PlaceId = 1
game.GameId = 1
game.JobId = "test"
game.CreatorId = 1
game.CreatorType = Enum.CreatorType.User
function methods:BindToClose() end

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
	local st = { name = name, data = {} }
	function st:GetAsync(k)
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
		local v = fn(self.data[k])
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
	function st:GetSortedAsync(asc, n)
		local list = {}
		for k, v in pairs(self.data) do
			table.insert(list, { key = k, value = v })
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

-- Marketplace
local MPS = service("MarketplaceService")
function methods:UserOwnsGamePassAsync()
	return false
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
function methods:GenerateGUID()
	return "guid"
end
function methods:RegisterCollisionGroup() end
function methods:CollisionGroupSetCollidable() end
function methods:CollisionGroupsAreCollidable()
	return true
end
function methods:IsCollisionGroupRegistered()
	return false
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
function methods:FilterStringAsync(s)
	return { GetNonChatStringForBroadcastAsync = function()
		return s
	end }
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
	Enum = Enum, Random = Random, Instance = Instance, game = game, workspace = Workspace, task = task, wait = wait, delay = delay, spawn = spawn,
	tick = function() return now end, time = function() return now end, os = setmetatable({ clock = function() return now end, time = function() return 1700000000 + math.floor(now) end }, { __index = os }),
	warn = function(...) log("WARN", ...) end, print = function(...) log("PRINT", ...) end,
	typeof = function(v)
		local mt = type(v) == "table" and getmetatable(v)
		if mt == Vector3 then return "Vector3" elseif mt == CFrame then return "CFrame" elseif mt == Color3 then return "Color3"
		elseif mt == InstMT then return "Instance" elseif mt == EnumItemMT then return "EnumItem" end
		return type(v)
	end,
	DateTime = { now = function() return { UnixTimestamp = 1700000000 + math.floor(now), ToUniversalTime = function() return { Year = 2026, Month = 1, Day = 1, Hour = 0 } end } end },
}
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
]==]
DUEL_SHARED = {
["DuelConfig"] = [==[--[[
	DUEL CONFIG  (ReplicatedStorage.Duels.DuelConfig)
	Every number the duel mode runs on. Art is drawn on one grid: 1 art pixel = 0.1 stud, for the fighters
	and the arena alike, so both share the same pixel size on screen.
]]
local DuelConfig = {}

DuelConfig.Pixel = 0.1 -- studs per art pixel

-- Uploaded images (Creator Hub > Development Items > Decals: upload the png, copy the asset id). 0 = not yet.
--   Arena     assets/duels/arena.png
--   Sheets    assets/duels/fighters_1.png .. fighters_9.png   (in-game frames from the user's 17 animation sheets,
--             2 fighters per sheet, built by tools/duel_fighters.py; index = DuelSheet's Sheet number)
--   Showcase  assets/duels/showcase.png                         (detailed select / menu art)
DuelConfig.Art = {
	Arena = 137449630362939,
	Sheets = { 128010211908558, 121570175019299, 94079567186944, 107980446618578, 92478791161581, 78509861843427, 128425996319020, 135649579860165, 140030332946322 },
	Showcase = 127662209254224,
}

-- The arena: "Lantern Shrine". Rects are { x, y, w, h } in arena.png (tools/arena_art.py prints them).
DuelConfig.Arena = {
	Name = "Lantern Shrine",
	HalfWidth = 19, -- invisible walls at x = +-HalfWidth (fighters' centres stop this far from them)
	FloorY = 0, -- feet stand on y = 0
	Spawns = { -7, 7 }, -- x for slot 1 (left) and slot 2 (right)
	KillY = -20, -- fell out somehow: put back on a spawn
	Sky = { 0, 0, 576, 256 },
	Mid = { 0, 256, 576, 192 },
	Floor = { 0, 448, 576, 64 },
	Cloud = { 576, 0, 448, 40 },
	Fog = { 576, 40, 448, 24 },
	FeetRow = 9, -- the row of the floor image feet stand on
	SkyTop = 195, -- sky image rows above the floor image's top edge
	-- light sources in MID image pixels: stone lantern windows, paper lanterns
	StoneLights = { { 150, 151 }, { 426, 151 } },
	PaperLights = { { 124, 93 }, { 152, 96 }, { 180, 89 }, { 397, 88 }, { 427, 94 }, { 456, 90 } },
	PetalTree = { 526, 54, 34 }, -- cherry crown centre + radius (MID pixels): petals fall from here
	Moon = { 404, 64 },
}

-- Movement. Gravity and jump are tuned for a short, snappy hop (about 4.4 studs, 0.37 s up).
DuelConfig.Move = {
	WalkSpeed = 12,
	Gravity = 260,
	JumpHeight = 4.4,
	JumpCut = 0.45, -- releasing Space while rising keeps this much of the upward speed (short hops)
	CoyoteTime = 0.08, -- a jump pressed just after walking off an edge still counts
	JumpBuffer = 0.12, -- a jump pressed just before landing fires on landing
	RootSize = Vector3.new(2, 2, 1),
	HipHeight = 1.6, -- root centre sits HipHeight + RootSize.Y/2 above the feet
}
function DuelConfig.JumpPower()
	return math.sqrt(2 * DuelConfig.Move.Gravity * DuelConfig.Move.JumpHeight)
end
function DuelConfig.RootHeight()
	return DuelConfig.Move.HipHeight + DuelConfig.Move.RootSize.Y / 2
end

-- Combat (phase B). The server decides every hit; clients only ask ("Attack", "Block", "Dodge") and draw.
-- Attack timings line up with the sheets' strike row: 2 wind-up frames, the impact frame, 3 recovery frames.
DuelConfig.Combat = {
	MaxHealth = 100,
	Attack = {
		Damage = 8,
		Startup = 0.125, -- wind-up before the hit can land (attack frames 1-2)
		Active = 0.07, -- the impact frame: the hit lands in this window
		Recovery = 0.2, -- follow-through: can't act again until it ends
		Reach = 3.6, -- studs in front of the attacker's centre
		Height = 3.6, -- how far above or below the attacker the opponent can be and still be hit
		HitStun = 0.34, -- the victim can't act for this long
		Knock = 9, -- knockback speed, studs/s
		KoKnock = 16, -- the finishing hit sends them flying
	},
	Block = {
		Chip = 0.2, -- blocked hits still do this share of the damage
		Stun = 0.16,
		Push = 5,
	},
	Dodge = {
		Time = 0.28, -- the whole dash
		Invuln = 0.24, -- attacks pass through for this long
		Speed = 26,
		Cooldown = 0.75, -- from the start of one dodge to the next
	},
	KoTime = 3.2, -- the loser stays down this long, then both are set back up (round flow arrives in phase D)
	VictoryDelay = 0.6, -- the winner celebrates this long after the KO
	Lag = 0.25, -- how old a client's timestamp may be (network delay) before the server uses its own time
}
function DuelConfig.AttackTime()
	local A = DuelConfig.Combat.Attack
	return A.Startup + A.Active + A.Recovery
end
-- one clock every machine agrees on, for when actions started
function DuelConfig.Now()
	return workspace:GetServerTimeNow()
end

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- studs visible top to bottom (243 art pixels: classic 16-bit height)
	FieldOfView = 30,
	FloorAt = 0.22,
}

-- The roster, in DuelSheet.Fighters order (the user's own character drawings, cut by tools/cut_roster.py).
-- Title, Style and Bio fill the select screen's info panel; Accent tints their portrait frame, aura and name.
-- Every fighter moves the same until combat (Phase B) gives them their own numbers, so no stat bars yet.
-- Slots past the drawn fighters are shown locked until their art exists.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
DuelConfig.Roster = {
	{ Name = "KAZE", Title = "Wandering Staff", Style = "Staff fighting", Bio = "Walked every road in the valley. Never put the staff down.", Accent = rgb(214, 58, 64) },
	{ Name = "VOLT", Title = "Steel Visor", Style = "Armoured striking", Bio = "Reads your next move on the visor before you make it.", Accent = rgb(80, 200, 240) },
	{ Name = "GANTO", Title = "Iron Prayer", Style = "Temple boxing", Bio = "Counts his beads between rounds. Counts your teeth during them.", Accent = rgb(232, 176, 60) },
	{ Name = "ODO", Title = "Forest Warden", Style = "Hooked-staff tricks", Bio = "Talks to trees. They talk back about you.", Accent = rgb(120, 170, 70) },
	{ Name = "BRAKKA", Title = "Fur and Iron", Style = "Great cleaver", Bio = "Carries the cleaver his grandmother forged. Swings it like her too.", Accent = rgb(236, 112, 40) },
	{ Name = "SEIRYU", Title = "Silver Sage", Style = "Scroll arts", Bio = "Old scrolls, older patience.", Accent = rgb(170, 160, 230) },
	{ Name = "MARLO", Title = "Lantern Runner", Style = "Street scrapping", Bio = "Lost his map. Found a fight instead.", Accent = rgb(60, 130, 220) },
	{ Name = "NYX", Title = "Night Signal", Style = "Gadget glove", Bio = "Headphones on, world off.", Accent = rgb(150, 90, 230) },
	{ Name = "HAYATE", Title = "Glaive of the Pass", Style = "Polearm", Bio = "Guards the mountain pass. Lets nobody through twice.", Accent = rgb(200, 200, 210) },
	{ Name = "LIN", Title = "Charm Keeper", Style = "Talisman palm", Bio = "Her charms ring before trouble arrives.", Accent = rgb(80, 180, 120) },
	{ Name = "TINK", Title = "Spark Wrench", Style = "Gauntlet brawling", Bio = "Built his own gauntlets. Rebuilt them twice since.", Accent = rgb(200, 130, 60) },
	{ Name = "AUREL", Title = "Sunwing Knight", Style = "Longsword", Bio = "Polishes the armour every morning. Dents it every night.", Accent = rgb(240, 200, 80) },
	{ Name = "PIP", Title = "Inkbound", Style = "Book and lantern", Bio = "Wrote down every fight he has seen. Now he is in one.", Accent = rgb(210, 160, 70) },
	{ Name = "GRIMHOLD", Title = "The Anvil", Style = "War hammer", Bio = "Slow to start. Impossible to stop.", Accent = rgb(150, 160, 170) },
	{ Name = "TESSHIN", Title = "Red Thread", Style = "Iaido", Bio = "Draws, strikes and sheathes in one breath.", Accent = rgb(190, 50, 60) },
	{ Name = "KAGE", Title = "Twin Shadow", Style = "Dual blades", Bio = "You hear the cloak. Then nothing.", Accent = rgb(70, 110, 190) },
	{ Name = "VESPER", Title = "Dusk Dealer", Style = "Thrown knives", Bio = "Smiles at the wrong moments, on purpose.", Accent = rgb(190, 80, 200) },
}
DuelConfig.RosterSlots = 18 -- the select grid; slots without a fighter show as locked
DuelConfig.RosterCols = 6

-- interface sounds (assets/duels/sfx/*.wav, made by tools/ui_sfx.py). 0 = not uploaded yet: silent
DuelConfig.Sfx = { Hover = 0, Move = 0, Select = 0, Confirm = 0, Locked = 0, Wipe = 0, Back = 0 }

-- interface colours (pixel UI)
DuelConfig.Ui = {
	Ink = Color3.fromRGB(14, 13, 20), -- black
	Coal = Color3.fromRGB(30, 29, 38), -- deep charcoal
	Navy = Color3.fromRGB(18, 24, 52),
	Plum = Color3.fromRGB(58, 42, 82), -- muted purple
	Blue = Color3.fromRGB(46, 110, 236), -- electric blue
	Cyan = Color3.fromRGB(92, 232, 246),
	Red = Color3.fromRGB(214, 52, 64),
	Gold = Color3.fromRGB(246, 196, 72),
	Paper = Color3.fromRGB(240, 236, 226),
	Dim = Color3.fromRGB(126, 122, 150),
}
DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

DuelConfig.LandTime = 0.1 -- how long the landing squat holds (DuelSheet's "land" animation)

return DuelConfig
]==],
["DuelSheet"] = [==[--[[ GENERATED by tools/duel_fighters.py from the user's own animation sheets: do not edit by hand.
	Sheets: assets/duels/fighters_N.png, FrameW x FrameH frames, Cols per row.
	Fighters[n] = { Sheet, Start (0-based slot), Count; slot Start + Count + i is frame i mirrored (facing left),
	Head = head square inside a game frame, Anims = { name -> { Fps, Loop, Frames, Impact? } },
	Show = { Start (0-based cell in showcase.png), Head = head square inside a showcase cell } }.
	idle walk walkback jump fall land are in use now; attack block dodge hurt knockback victory defeat are
	drawn and wait for combat (phases B-E). Impact = the attack frame where the hit lands. ]]
return {
	FrameW = 68,
	FrameH = 72,
	Cols = 15,
	Sheets = 9,
	FootY = 70, -- the floor line under the soles
	Showcase = { W = 128, H = 128, Cols = 8, Frames = 3, Fps = 4 },
	Fighters = {
		{ -- 01_kaze
			Sheet = 1, Start = 0, Count = 52,
			Head = { X = 24, Y = 9, Size = 26 },
			Show = { Start = 0, Head = { X = 44, Y = 13, Size = 48 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 02_volt
			Sheet = 1, Start = 104, Count = 52,
			Head = { X = 22, Y = 7, Size = 26 },
			Show = { Start = 3, Head = { X = 40, Y = 10, Size = 49 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 03_ganto
			Sheet = 2, Start = 0, Count = 52,
			Head = { X = 21, Y = 7, Size = 26 },
			Show = { Start = 6, Head = { X = 41, Y = 17, Size = 46 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 04_odo
			Sheet = 2, Start = 104, Count = 52,
			Head = { X = 24, Y = 7, Size = 26 },
			Show = { Start = 9, Head = { X = 44, Y = 9, Size = 50 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 05_brakka
			Sheet = 3, Start = 0, Count = 52,
			Head = { X = 26, Y = 7, Size = 26 },
			Show = { Start = 12, Head = { X = 47, Y = 9, Size = 50 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 06_seiryu
			Sheet = 3, Start = 104, Count = 52,
			Head = { X = 19, Y = 7, Size = 26 },
			Show = { Start = 15, Head = { X = 36, Y = 10, Size = 49 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 07_marlo
			Sheet = 4, Start = 0, Count = 52,
			Head = { X = 19, Y = 8, Size = 26 },
			Show = { Start = 18, Head = { X = 36, Y = 16, Size = 47 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 08_nyx
			Sheet = 4, Start = 104, Count = 52,
			Head = { X = 21, Y = 8, Size = 26 },
			Show = { Start = 21, Head = { X = 40, Y = 10, Size = 49 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 09_hayate
			Sheet = 5, Start = 0, Count = 52,
			Head = { X = 26, Y = 7, Size = 26 },
			Show = { Start = 24, Head = { X = 52, Y = 18, Size = 46 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 10_lin
			Sheet = 5, Start = 104, Count = 52,
			Head = { X = 20, Y = 7, Size = 26 },
			Show = { Start = 27, Head = { X = 41, Y = 18, Size = 46 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 11_tink
			Sheet = 6, Start = 0, Count = 52,
			Head = { X = 21, Y = 8, Size = 26 },
			Show = { Start = 30, Head = { X = 38, Y = 11, Size = 49 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 12_aurel
			Sheet = 6, Start = 104, Count = 52,
			Head = { X = 22, Y = 8, Size = 26 },
			Show = { Start = 33, Head = { X = 42, Y = 16, Size = 47 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 13_pip
			Sheet = 7, Start = 0, Count = 52,
			Head = { X = 21, Y = 8, Size = 26 },
			Show = { Start = 36, Head = { X = 40, Y = 12, Size = 48 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 14_grimhold
			Sheet = 7, Start = 104, Count = 52,
			Head = { X = 21, Y = 8, Size = 26 },
			Show = { Start = 39, Head = { X = 40, Y = 17, Size = 46 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 15_tesshin
			Sheet = 8, Start = 0, Count = 52,
			Head = { X = 23, Y = 7, Size = 26 },
			Show = { Start = 42, Head = { X = 42, Y = 8, Size = 50 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 16_kage
			Sheet = 8, Start = 104, Count = 52,
			Head = { X = 21, Y = 7, Size = 26 },
			Show = { Start = 45, Head = { X = 40, Y = 15, Size = 47 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
		{ -- 17_vesper
			Sheet = 9, Start = 0, Count = 52,
			Head = { X = 18, Y = 8, Size = 26 },
			Show = { Start = 48, Head = { X = 36, Y = 11, Size = 49 } },
			Anims = {
				idle = { Fps = 8, Loop = true, Frames = { 1, 2, 3, 4, 5, 6 } },
				walk = { Fps = 12, Loop = true, Frames = { 7, 8, 9, 10, 11, 12, 13, 14 } },
				walkback = { Fps = 10, Loop = true, Frames = { 14, 13, 12, 11, 10, 9, 8, 7 } },
				jump = { Fps = 14, Loop = false, Frames = { 15, 16, 17, 18 } },
				fall = { Fps = 8, Loop = true, Frames = { 19, 20 } },
				land = { Fps = 16, Loop = false, Frames = { 21, 22 } },
				attack = { Fps = 14, Loop = false, Frames = { 23, 24, 25, 26, 27, 28 }, Impact = 3 },
				block = { Fps = 12, Loop = false, Frames = { 29, 30, 31 } },
				dodge = { Fps = 14, Loop = false, Frames = { 32, 33, 34, 35 } },
				hurt = { Fps = 12, Loop = false, Frames = { 36, 37, 38 } },
				knockback = { Fps = 10, Loop = false, Frames = { 39, 40, 41, 42 } },
				victory = { Fps = 8, Loop = false, Frames = { 43, 44, 45, 46, 47, 48 } },
				defeat = { Fps = 8, Loop = false, Frames = { 49, 50, 51, 52 } },
			},
		},
	},
}
]==],
["Motion"] = [==[--[[
	MOTION  (ReplicatedStorage.Duels.Motion)
	Pure rules shared by every client so all players see a fighter the same way, derived only from what
	replicates (position and velocity): grounded or not, which animation state, which way it faces.

	Motion.Grounded(feetY, vy)                     -> bool
	Motion.State(prev, grounded, vx, vy, now)      -> state table { Name, Since, LandUntil }
	Motion.Facing(x, vx, opponentX, current)       -> 1 (right) or -1 (left)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))
local Motion = {}

local WALK_V = 0.6 -- slower than this on the ground reads as standing still

function Motion.Grounded(feetY, vy)
	return feetY <= DuelConfig.Arena.FloorY + 0.15 and math.abs(vy) < 2
end

-- states: idle, walk, jump (rising), fall, land (a short squat after touching down)
function Motion.State(prev, grounded, vx, vy, now)
	prev = prev or { Name = "idle", Since = now }
	local name
	if not grounded then
		name = vy > 0 and "jump" or "fall"
		if prev.Name == "jump" and vy > -2 then
			name = "jump" -- hold the rise pose through the apex
		end
	elseif prev.Name == "jump" or prev.Name == "fall" then
		return { Name = "land", Since = now, LandUntil = now + DuelConfig.LandTime }
	elseif prev.Name == "land" and now < (prev.LandUntil or 0) then
		return prev
	else
		name = math.abs(vx) > WALK_V and "walk" or "idle"
	end
	if name == prev.Name then
		return prev
	end
	return { Name = name, Since = now }
end

-- face the opponent when there is one (fighting-game rule), otherwise the way you are moving
function Motion.Facing(x, vx, opponentX, current)
	-- moving: face the way you move (the user's call: no moonwalking away)
	if math.abs(vx) > WALK_V then
		return vx > 0 and 1 or -1
	end
	-- standing: turn to the opponent
	if opponentX and math.abs(opponentX - x) > 0.25 then
		return opponentX > x and 1 or -1
	end
	return current or 1
end

return Motion
]==]
}
DUEL_SERVER = {
["Arena"] = [==[--[[
	ARENA  (ServerScriptService.Duels.Arena)
	The physical stage only: an invisible floor and two walls. Everything you see is drawn by the client
	(Duels.ArenaView) from the arena art, so the server never streams decoration.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Arena = {}

local function block(parent, name, size, pos)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.Transparency = 1
	p.CastShadow = false
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Parent = parent
	return p
end

function Arena.Build()
	local A = DuelConfig.Arena
	local old = workspace:FindFirstChild("DuelArena")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DuelArena"
	local w = A.HalfWidth
	block(folder, "Floor", Vector3.new(w * 2 + 20, 4, 12), Vector3.new(0, A.FloorY - 2, 0))
	-- walls: a fighter's root is 2 wide, so its centre stops 1 stud inside the wall face at +-HalfWidth
	block(folder, "WallL", Vector3.new(4, 60, 12), Vector3.new(-(w + 1) - 2, 30, 0))
	block(folder, "WallR", Vector3.new(4, 60, 12), Vector3.new(w + 1 + 2, 30, 0))
	folder.Parent = workspace
	return folder
end

return Arena
]==],
["Combat"] = [==[--[[
	COMBAT  (ServerScriptService.Duels.Combat)   phase B: attack, block, dodge, damage
	The server decides everything: a client only asks, with Net "Attack" (face), "Block" (on) and "Dodge" (dir).
	Each request is checked (alive, not stunned, not mid-action, cooldowns, argument types) before it happens,
	and the hit itself is tested here at the impact frame against where the bodies are on the server.

	What every client sees is written on the fighter's model:
	  Health     0 .. MaxHealth
	  Action     "" | "attack" | "block" | "dodge" | "hurt" | "ko" | "victory"
	  ActionAt   DuelConfig.Now() when it started (animations play from this, so every screen agrees)
	  Face       1 right / -1 left (the way the action points)
	  ActionDir  dodge direction
	Knockback is sent to the victim's own machine (Net "Knock", vx, vy, stun), which owns its body's physics.
	A fighter with no player (the training partner) is pushed here instead.

	Combat.Init(net, hooks)   hooks.Opponent(model) -> model?, hooks.PlayerOf(model) -> player?,
	                          hooks.Ko(loser, winner) (the server resets the pair after KoTime)
	Combat.Setup(model)       full health, no action
	Combat.Attack(model, face) / Combat.Block(model, on) / Combat.Dodge(model, dir)   -> true if it happened
	Combat.Busy(model) -> bool   Combat.Free(model) -> forget a model
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy = t, NextDodge = t, Invuln = t, Push = { vx, until } }

local function st(model)
	local s = state[model]
	if not s then
		s = { Busy = 0, NextDodge = 0, Invuln = 0 }
		state[model] = s
	end
	return s
end

local function setAction(model, action, face, dir)
	model:SetAttribute("Action", action)
	model:SetAttribute("ActionAt", DuelConfig.Now())
	if face then
		model:SetAttribute("Face", face)
	end
	if dir then
		model:SetAttribute("ActionDir", dir)
	end
end

local function alive(model)
	return model.Parent ~= nil and (model:GetAttribute("Health") or 0) > 0 and model:GetAttribute("Action") ~= "ko"
end

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

function Combat.Init(remote, h)
	net, hooks = remote, h
end

function Combat.Setup(model)
	state[model] = nil
	model:SetAttribute("Health", C.MaxHealth)
	model:SetAttribute("MaxHealth", C.MaxHealth)
	setAction(model, "")
end

function Combat.Free(model)
	state[model] = nil
end

function Combat.Busy(model)
	return os.clock() < st(model).Busy or not alive(model)
end

-- push a body: its owner's machine moves it (no lag for them); the server moves player-less bodies itself
local function knock(model, vx, vy, stun)
	local p = hooks.PlayerOf(model)
	if p then
		net:FireClient(p, "Knock", vx, vy, stun)
	else
		st(model).Push = { vx, os.clock() + stun }
		local root = rootOf(model)
		if root then
			root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
		end
	end
end

-- a training partner's current push, if any (its brain moves it with this instead of walking)
function Combat.Push(model)
	local p = st(model).Push
	if p and os.clock() < p[2] then
		return p[1]
	end
	return nil
end

local function hit(attacker, face, startedAt)
	if attacker:GetAttribute("Action") ~= "attack" or attacker:GetAttribute("ActionAt") ~= startedAt or not alive(attacker) then
		return -- interrupted (hit out of it, KO'd, left)
	end
	local victim = hooks.Opponent(attacker)
	local ra, rv = rootOf(attacker), victim and rootOf(victim)
	if not (ra and rv) or not alive(victim) then
		return
	end
	local A = C.Attack
	local dx = (rv.Position.X - ra.Position.X) * face
	if dx < -0.6 or dx > A.Reach or math.abs(rv.Position.Y - ra.Position.Y) > A.Height then
		return -- whiffed
	end
	local vs = st(victim)
	if os.clock() < vs.Invuln then
		return -- dodged through it
	end
	local now = os.clock()
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	-- blocking works facing the attacker (a block held with your back turned does nothing)
	if victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face then
		hp = math.max(hp - math.max(1, math.floor(A.Damage * C.Block.Chip + 0.5)), 0)
		victim:SetAttribute("Health", hp)
		victim:SetAttribute("BlockedAt", DuelConfig.Now()) -- clients flash the guard
		vs.Busy = now + C.Block.Stun
		if hp > 0 then
			knock(victim, face * C.Block.Push, 0, C.Block.Stun)
			return
		end
	else
		hp = math.max(hp - A.Damage, 0)
		victim:SetAttribute("Health", hp)
	end
	victim:SetAttribute("HitAt", DuelConfig.Now())
	if hp <= 0 then
		setAction(victim, "ko", -face)
		vs.Busy = math.huge
		knock(victim, face * A.KoKnock, 22, 0.5)
		local winner = attacker
		task.delay(C.VictoryDelay, function()
			if winner.Parent and alive(winner) then
				setAction(winner, "victory")
				st(winner).Busy = math.huge
			end
		end)
		hooks.Ko(victim, winner)
	else
		setAction(victim, "hurt", -face)
		vs.Busy = now + A.HitStun
		knock(victim, face * A.Knock, 0, A.HitStun)
	end
end

function Combat.Attack(model, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	if Combat.Busy(model) then
		return false
	end
	local s = st(model)
	s.Busy = os.clock() + DuelConfig.AttackTime()
	setAction(model, "attack", face)
	local startedAt = model:GetAttribute("ActionAt")
	task.delay(C.Attack.Startup, hit, model, face, startedAt)
	return true
end

function Combat.Block(model, on)
	if type(on) ~= "boolean" then
		return false
	end
	if not on then
		if model:GetAttribute("Action") == "block" then
			setAction(model, "")
		end
		return true
	end
	if Combat.Busy(model) or model:GetAttribute("Action") == "block" then
		return false
	end
	-- block toward the opponent
	local opp = hooks.Opponent(model)
	local ra, ro = rootOf(model), opp and rootOf(opp)
	local face = (ra and ro) and (ro.Position.X >= ra.Position.X and 1 or -1) or model:GetAttribute("Face") or 1
	setAction(model, "block", face)
	return true
end

function Combat.Dodge(model, dir)
	if dir ~= 1 and dir ~= -1 then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if Combat.Busy(model) or now < s.NextDodge then
		return false
	end
	local D = C.Dodge
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	setAction(model, "dodge", nil, dir)
	return true
end

-- the Action attribute of a finished timed action is cleared, so late joiners and the HUD see the truth
function Combat.Step()
	local now = os.clock()
	for model, s in pairs(state) do
		if not model.Parent then
			state[model] = nil
		else
			local a = model:GetAttribute("Action")
			if (a == "attack" or a == "dodge" or a == "hurt") and now >= s.Busy then
				setAction(model, "")
			end
		end
	end
end

return Combat
]==],
["Main.server"] = [==[--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Builds the stage and keeps every body on the 2D plane and inside the arena.
	Players arrive on the home screen with no body. Picking a fighter (Net "Pick", n) puts them in a free slot
	(slot 1 left, slot 2 right) as that fighter; with both slots taken they queue and step in when one frees.
	Net "Leave" takes them back out (home menu). Server -> client: "Queued" (waiting), "Entered" (slot).
	Net "Train", n: like Pick, and a CPU sparring partner takes the other slot if it is free (a real player
	who picks later takes the partner's place).
	Combat (phase B): Net "Attack" face, "Block" on, "Dodge" dir -> Combat checks and resolves them.
	A KO keeps the loser down for KoTime, then both are healed and put back on their marks (rounds: phase D).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))

Players.CharacterAutoLoads = false
workspace.Gravity = DuelConfig.Move.Gravity
-- a fresh Baseplate place ships with these; the duel has its own stage
for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
	local p = workspace:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		p:Destroy()
	end
end
Arena.Build()
Rig.Init()

-- one RemoteEvent for the whole duel, first argument = message name
local Net = Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = RS.Duels

local slots = {} -- [1] = player, [2] = player, or a partner record { Partner = true, Character = model, Owner = player }
local queue = {} -- players waiting for a slot, in order: { player = p, fighter = n }
local lastPick = {}

local function freeSlot()
	for i = 1, 2 do
		if not slots[i] then
			return i
		end
	end
	return nil
end

local function slotOf(player)
	for i = 1, 2 do
		if slots[i] == player then
			return i
		end
	end
	return nil
end

local function unqueue(player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end

local function enter(player, slot, fighter)
	slots[slot] = player
	player:SetAttribute("Slot", slot)
	player:SetAttribute("Fighter", fighter)
	Combat.Setup(Rig.Spawn(player, slot, fighter))
	Net:FireClient(player, "Entered", slot)
end

local function partnerSlot()
	for i = 1, 2 do
		if slots[i] and slots[i].Partner then
			return i
		end
	end
	return nil
end

local function removePartner()
	local i = partnerSlot()
	if i then
		local m = slots[i].Character
		Sparring.Free(m)
		Combat.Free(m)
		m:Destroy()
		slots[i] = nil
	end
end

local function addPartner(owner, mine)
	local slot = freeSlot()
	if not slot then
		return
	end
	-- a different fighter from yours, picked at random
	local n = math.random(1, #DuelConfig.Roster - 1)
	if n >= mine then
		n += 1
	end
	local m = Rig.SpawnPartner(slot, n)
	Combat.Setup(m)
	slots[slot] = { Partner = true, Character = m, Owner = owner }
end

local function fillFromQueue()
	while #queue > 0 and freeSlot() do
		local q = table.remove(queue, 1)
		if q.player.Parent then
			enter(q.player, freeSlot(), q.fighter)
		end
	end
end

local function leave(player)
	unqueue(player)
	local slot = slotOf(player)
	local pi = partnerSlot()
	if pi and slots[pi].Owner == player then
		removePartner() -- training is over when its player leaves
	end
	if slot then
		slots[slot] = nil
		if player.Character then
			player.Character:Destroy()
		end
		player.Character = nil
	end
	player:SetAttribute("Slot", 0)
	fillFromQueue()
end

local Handlers = {}

function Handlers.Pick(player, n)
	if type(n) ~= "number" or n ~= math.floor(n) or not DuelConfig.Roster[n] then
		return
	end
	local now = os.clock()
	if now - (lastPick[player] or -math.huge) < DuelConfig.PickCooldown then
		return
	end
	lastPick[player] = now
	local slot = slotOf(player)
	if slot then -- already in: swap fighter in place
		enter(player, slot, n)
		return
	end
	unqueue(player)
	slot = freeSlot()
	if not slot and partnerSlot() then
		removePartner() -- a real opponent beats a sparring partner
		slot = freeSlot()
	end
	if slot then
		enter(player, slot, n)
	else
		table.insert(queue, { player = player, fighter = n })
		player:SetAttribute("Fighter", n)
		Net:FireClient(player, "Queued", #queue)
	end
end

function Handlers.Leave(player)
	leave(player)
end

function Handlers.Train(player, n)
	if type(n) ~= "number" or n ~= math.floor(n) or not DuelConfig.Roster[n] then
		return
	end
	Handlers.Pick(player, n)
	if slotOf(player) and not partnerSlot() then
		addPartner(player, n)
	end
end

local function myBody(player)
	if not slotOf(player) then
		return nil
	end
	return player.Character
end

function Handlers.Attack(player, face)
	local m = myBody(player)
	if m then
		Combat.Attack(m, face)
	end
end

function Handlers.Block(player, on)
	local m = myBody(player)
	if m then
		Combat.Block(m, on)
	end
end

function Handlers.Dodge(player, dir)
	local m = myBody(player)
	if m then
		Combat.Dodge(m, dir)
	end
end

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h then
		h(player, ...)
	end
end)

local function bodyIn(slot)
	local o = slots[slot]
	local m = o and o.Character
	return m and m.Parent and m or nil
end

Combat.Init(Net, {
	Opponent = function(model)
		for i = 1, 2 do
			local m = bodyIn(i)
			if m and m ~= model then
				return m
			end
		end
		return nil
	end,
	PlayerOf = function(model)
		for i = 1, 2 do
			local o = slots[i]
			if o and not o.Partner and o.Character == model then
				return o
			end
		end
		return nil
	end,
	Ko = function(loser, winner)
		task.delay(DuelConfig.Combat.KoTime, function()
			for i = 1, 2 do
				local m = bodyIn(i)
				if m and (m == loser or m == winner) then
					Combat.Setup(m)
					Rig.Reset(m, i)
				end
			end
		end)
	end,
})

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Slot", 0)
end)
Players.PlayerRemoving:Connect(function(player)
	leave(player)
	lastPick[player] = nil
end)
for _, p in ipairs(Players:GetPlayers()) do
	p:SetAttribute("Slot", 0)
end

-- keep bodies honest: on the plane, inside the walls, never lost below the stage
local A = DuelConfig.Arena
RunService.Heartbeat:Connect(function(dt)
	Combat.Step()
	local pi = partnerSlot()
	if pi then
		Sparring.Step(slots[pi].Character, bodyIn(3 - pi), dt)
	end
	for slot = 1, 2 do
		local p = slots[slot]
		local char = p and p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local pos = root.Position
			if pos.Y < A.KillY then
				root.CFrame = CFrame.new(A.Spawns[slot], A.FloorY + DuelConfig.RootHeight(), 0)
				root.AssemblyLinearVelocity = Vector3.zero
			elseif math.abs(pos.Z) > 0.5 or math.abs(pos.X) > A.HalfWidth + 0.5 then
				root.CFrame = CFrame.new(math.clamp(pos.X, -A.HalfWidth, A.HalfWidth), pos.Y, 0)
			end
		end
	end
end)
]==],
["Rig"] = [==[--[[
	RIG  (ServerScriptService.Duels.Rig)
	Every fighter gets the same invisible body, whatever their Roblox avatar: one root part and a Humanoid,
	so jump height, speed and foot position are identical for everyone. The client draws the pixel sprite.

	Rig.Spawn(player, slot, fighter) -> model   (slot 1 stands left facing right, slot 2 right facing left;
	fighter = DuelConfig.Roster index, which drawing the clients show)
	Rig.SpawnPartner(slot, fighter) -> model    the server-run TRAINING partner
	Rig.Reset(model, slot)                      back on its mark
]]
local RS = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Rig = {}
local GROUP = "Fighters"

function Rig.Init()
	-- fighters pass through each other (spacing is handled by combat, not by bodies shoving)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
end

local function build(name, slot, fighter)
	local M = DuelConfig.Move
	local x = DuelConfig.Arena.Spawns[slot] or 0
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = M.RootSize
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.CollisionGroup = GROUP
	root.CFrame = CFrame.new(x, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
	root.Parent = model
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15 -- R15 rules: the root floats HipHeight above the floor, no legs needed
	hum.HipHeight = M.HipHeight
	hum.WalkSpeed = M.WalkSpeed
	hum.UseJumpPower = true
	hum.JumpPower = DuelConfig.JumpPower()
	hum.AutoRotate = false
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = model
	for _, st in ipairs({ "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated", "Flying" }) do
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType[st], false)
		end)
	end
	model.PrimaryPart = root
	model:SetAttribute("Fighter", true)
	model:SetAttribute("Slot", slot)
	model:SetAttribute("FighterId", fighter or 1)
	model:SetAttribute("Face", slot == 2 and -1 or 1)
	return model, root
end

function Rig.Spawn(player, slot, fighter)
	if player.Character then
		player.Character:Destroy()
	end
	local model, root = build(player.Name, slot, fighter)
	model:SetAttribute("UserId", player.UserId)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player) -- the owner simulates its own movement: no input lag
	end)
	return model
end

-- the TRAINING partner: the same body, run by the server
function Rig.SpawnPartner(slot, fighter)
	local model, root = build("Sparring Partner", slot, fighter)
	model:SetAttribute("UserId", 0)
	model:SetAttribute("Partner", true)
	model.Parent = workspace
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model
end

-- back on the starting mark, standing still
function Rig.Reset(model, slot)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(DuelConfig.Arena.Spawns[slot] or 0, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	model:SetAttribute("Face", slot == 2 and -1 or 1)
end

return Rig
]==],
["Sparring"] = [==[--[[
	SPARRING  (ServerScriptService.Duels.Sparring)   the TRAINING partner
	A CPU fighter for practising alone. It goes through the same Combat rules as a player (same requests,
	same checks), so whatever works on it works on a person. It walks in, swings when you are in reach,
	sometimes blocks when you swing, sometimes dodges back, and gets back up after a KO like anyone else.
	A real player who picks a fighter while it holds a slot takes its place.

	Sparring.Step(model, opponent, dt)   every Heartbeat while it is in the arena
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Combat = require(script.Parent:WaitForChild("Combat"))

local Sparring = {}
local brain = {} -- [model] = { NextSwing, BlockUntil, Think }
local rng = Random.new()

function Sparring.Step(model, opponent, dt)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	local b = brain[model]
	if not b then
		b = { NextSwing = os.clock() + 1, BlockUntil = 0, Think = 0 }
		brain[model] = b
	end
	local now = os.clock()
	local push = Combat.Push(model)
	local function drive(vx)
		local v = root.AssemblyLinearVelocity
		hum.WalkSpeed = math.max(math.abs(vx), 0.01)
		hum:Move(Vector3.new(vx > 0 and 1 or -1, 0, 0), false)
		root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
	end
	if push then
		drive(push)
		return
	end
	if model:GetAttribute("Action") == "dodge" then
		drive((model:GetAttribute("ActionDir") or 1) * DuelConfig.Combat.Dodge.Speed)
		return
	end
	hum.WalkSpeed = DuelConfig.Move.WalkSpeed
	local oroot = opponent and opponent:FindFirstChild("HumanoidRootPart")
	if not oroot or (opponent:GetAttribute("Health") or 0) <= 0 then
		hum:Move(Vector3.zero, false)
		if model:GetAttribute("Action") == "block" then
			Combat.Block(model, false)
		end
		return
	end
	local dx = oroot.Position.X - root.Position.X
	local face = dx >= 0 and 1 or -1
	local dist = math.abs(dx)
	local A = DuelConfig.Combat.Attack
	-- holding a block: keep it a moment, then let go
	if model:GetAttribute("Action") == "block" then
		hum:Move(Vector3.zero, false)
		if now >= b.BlockUntil then
			Combat.Block(model, false)
		end
		return
	end
	if Combat.Busy(model) then
		hum:Move(Vector3.zero, false)
		return
	end
	-- react to a swing in reach: block or slip back, not every time
	if opponent:GetAttribute("Action") == "attack" and dist < A.Reach + 1 and now >= b.Think then
		b.Think = now + 0.5
		local roll = rng:NextNumber()
		if roll < 0.4 then
			b.BlockUntil = now + 0.45
			Combat.Block(model, true)
			return
		elseif roll < 0.55 then
			Combat.Dodge(model, -face)
			return
		end
	end
	if dist > A.Reach * 0.8 then
		hum:Move(Vector3.new(face, 0, 0), false)
	else
		hum:Move(Vector3.zero, false)
		if now >= b.NextSwing then
			b.NextSwing = now + rng:NextNumber(0.7, 1.5)
			Combat.Attack(model, face)
		end
	end
	model:SetAttribute("Face", face)
end

function Sparring.Free(model)
	brain[model] = nil
end

return Sparring
]==]
}
DUEL_CLIENT = {
["ArenaView"] = [==[--[[
	ARENA VIEW  (StarterPlayerScripts.Duels.ArenaView)
	Draws the Lantern Shrine from one image (assets/duels/arena.png -> DuelConfig.Art.Arena) on three flat
	layers behind the fighters - sky, shrine, platform - each sized so one art pixel is exactly as big on
	screen as one fighter pixel. Then animates it, always in whole art pixels so nothing smears:
	  drifting clouds and valley fog, twinkling stars, flickering stone and paper lanterns,
	  cherry petals falling from the tree, embers rising from the lanterns.
	Until the image id is set, flat colour bands stand in so the stage is still playable.

	ArenaView.Build()   (re)builds for the current screen shape; called again if the window changes shape
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local ArenaView = {}
local A, P = DuelConfig.Arena, DuelConfig.Pixel
local folder, conn

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function frame(parent, x, y, w, h, color, transparency, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.ZIndex = z or 2
	f.Parent = parent
	return f
end

local function image(parent, rect, x, y, z, transparency)
	local id = tonumber(DuelConfig.Art.Arena) or 0
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = "rbxassetid://" .. id
	img.ImageRectOffset = Vector2.new(rect[1], rect[2])
	img.ImageRectSize = Vector2.new(rect[3], rect[4])
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Position = UDim2.fromOffset(x or 0, y or 0)
	img.Size = UDim2.fromOffset(rect[3], rect[4])
	img.ImageTransparency = transparency or 0
	img.ZIndex = z or 1
	img.Parent = parent
	return img
end

-- One flat layer: a w x h art-pixel canvas whose top-left sits at (left, top) in stage studs, pushed back
-- to depth z and scaled up so it still covers the same screen area at the same pixel size.
local function layer(name, w, h, left, top, z, view)
	local k = (view.Distance - z) / view.Distance -- z < 0 is further away
	local cx, cy = (left + w * P / 2) * k, view.CenterY + ((top - h * P / 2) - view.CenterY) * k
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(w * P * k, h * P * k, 0.05)
	part.CFrame = CFrame.new(cx, cy, z)
	part.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Canvas"
	gui.Face = Enum.NormalId.Back -- the +Z face, toward the camera
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 1 / (P * k) -- one GUI pixel = one art pixel
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	return gui
end

function ArenaView.Build()
	if folder then
		folder:Destroy()
	end
	if conn then
		conn:Disconnect()
	end
	folder = Instance.new("Folder")
	folder.Name = "ArenaView"
	local view = CameraRig.View()
	local hasArt = (tonumber(DuelConfig.Art.Arena) or 0) > 0
	local W = A.Sky[3]
	local left = -W / 2 * P
	local floorTop = A.FloorY + A.FeetRow * P -- the floor image's top edge (feet stand FeetRow rows below it)

	local sky = layer("Sky", W, A.Sky[4], left, floorTop + A.SkyTop * P, -6, view)
	local mid = layer("Shrine", W, A.Mid[4], left, floorTop + A.Mid[4] * P, -3, view)
	local floor = layer("Platform", W, A.Floor[4], left, floorTop, -0.3, view)

	local clouds, fogs, stars, glows, petals, embers = {}, {}, {}, {}, {}, {}
	local rng = Random.new(7)
	if hasArt then
		image(sky, A.Sky, 0, 0, 1)
		image(mid, A.Mid, 0, 0, 2)
		image(floor, A.Floor, 0, 0, 1)
		for i = 0, 2 do -- three copies of each strip wrap seamlessly as they drift
			clouds[i + 1] = image(sky, A.Cloud, i * A.Cloud[3], 52, 3, 0.25)
			fogs[i + 1] = image(sky, A.Fog, i * A.Fog[3], A.SkyTop - 30, 4, 0.2)
		end
	else
		warn("[Duels] DuelConfig.Art.Arena is 0: upload assets/duels/arena.png and paste its id. Drawing stand-in colours.")
		local bands = { rgb(11, 10, 30), rgb(26, 22, 66), rgb(56, 33, 94), rgb(122, 44, 98), rgb(194, 69, 90), rgb(23, 14, 44) }
		for i, c in ipairs(bands) do
			frame(sky, 0, (i - 1) * 43, W, 43, c, 0, 1)
		end
		frame(floor, 0, 0, W, 16, rgb(67, 61, 96), 0, 1)
		frame(floor, 0, 16, W, 4, rgb(138, 132, 178), 0, 1)
		frame(floor, 0, 20, W, 44, rgb(38, 34, 58), 0, 1)
	end
	-- twinkling stars: a few single pixels that blink on their own rhythm
	for i = 1, 14 do
		stars[i] = { f = frame(sky, rng:NextInteger(0, W - 1), rng:NextInteger(2, 110), 1, 1, Color3.new(1, 1, 1), 0, 2), r = rng:NextNumber(1.5, 4), p = rng:NextNumber(0, 6) }
	end
	-- lantern glows: warm squares in two rings that breathe and flicker
	local function glow(x, y, size, strength)
		local outer = frame(mid, x - size, y - size, size * 2, size * 2, rgb(255, 150, 60), 0.9, 3)
		local inner = frame(mid, x - size // 2, y - size // 2, size, size, rgb(255, 214, 130), 0.82, 3)
		table.insert(glows, { outer = outer, inner = inner, x = x, y = y, s = size, k = strength, seed = rng:NextNumber(0, 100) })
	end
	for _, l in ipairs(A.StoneLights) do
		glow(l[1], l[2], 9, 1)
	end
	for _, l in ipairs(A.PaperLights) do
		glow(l[1], l[2], 6, 0.7)
	end
	-- cherry petals (falling from the tree, drifting left on the wind) and embers (rising from the lanterns)
	local tree = A.PetalTree
	local function resetPetal(p, anywhere)
		p.x = tree[1] + rng:NextNumber(-tree[3], tree[3])
		p.y = anywhere and rng:NextNumber(tree[2], A.Mid[4]) or tree[2] + rng:NextNumber(-tree[3] / 2, tree[3] / 2)
		p.vx, p.vy = rng:NextNumber(-9, -4), rng:NextNumber(6, 11)
		p.ph = rng:NextNumber(0, 6.28)
	end
	for i = 1, 12 do
		local p = { f = frame(mid, 0, 0, 1, 1, i % 3 == 0 and rgb(255, 196, 220) or rgb(226, 122, 172), 0, 4) }
		resetPetal(p, true)
		petals[i] = p
	end
	local function resetEmber(e)
		local l = A.StoneLights[rng:NextInteger(1, #A.StoneLights)]
		e.x, e.y = l[1] + rng:NextNumber(-3, 3), l[2] - 6
		e.vy, e.life, e.age = rng:NextNumber(-6, -3), rng:NextNumber(1.5, 3), 0
	end
	for i = 1, 6 do
		local e = { f = frame(mid, 0, 0, 1, 1, rgb(255, 190, 90), 0, 4) }
		resetEmber(e)
		e.age = rng:NextNumber(0, e.life)
		embers[i] = e
	end
	folder.Parent = workspace

	local t = 0
	local cw, fw = A.Cloud[3], A.Fog[3]
	conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		t += dt
		local cOff = math.floor(t * 3) % cw -- clouds 3 px/s, fog 6 px/s: whole pixels only
		local fOff = math.floor(t * 6) % fw
		for i, c in ipairs(clouds) do
			c.Position = UDim2.fromOffset((i - 1) * cw - cOff, 52)
		end
		for i, f in ipairs(fogs) do
			f.Position = UDim2.fromOffset((i - 1) * fw - fOff, A.SkyTop - 30)
		end
		for _, s in ipairs(stars) do
			s.f.BackgroundTransparency = math.sin(t * s.r + s.p) > 0.6 and 0.7 or 0
		end
		for _, g in ipairs(glows) do
			local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
			g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * g.k, 0.82, 0.96)
			g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * g.k, 0.66, 0.92)
			local grow = n > 0.45 and 1 or 0 -- the flame swells by one pixel now and then
			g.outer.Position = UDim2.fromOffset(g.x - g.s - grow, g.y - g.s - grow)
			g.outer.Size = UDim2.fromOffset((g.s + grow) * 2, (g.s + grow) * 2)
		end
		for _, p in ipairs(petals) do
			p.x += (p.vx + math.sin(t * 2 + p.ph) * 6) * dt
			p.y += p.vy * dt
			if p.y > A.Mid[4] - 2 or p.x < -2 then
				resetPetal(p, false)
			end
			p.f.Position = UDim2.fromOffset(math.floor(p.x), math.floor(p.y))
		end
		for _, e in ipairs(embers) do
			e.age += dt
			e.y += e.vy * dt
			if e.age > e.life then
				resetEmber(e)
			end
			e.f.BackgroundTransparency = math.clamp(e.age / e.life, 0, 1)
			e.f.Position = UDim2.fromOffset(math.floor(e.x + math.sin(e.age * 3) * 1.5), math.floor(e.y))
		end
	end)
	return folder
end

return ArenaView
]==],
["CameraRig"] = [==[--[[
	CAMERA RIG  (StarterPlayerScripts.Duels.CameraRig)
	A fixed side-on camera that always shows the whole stage, with the floor 22 % up the screen.
	On narrow screens (4:3 tablets) it pulls back just enough to keep both walls in view.

	CameraRig.View()   -> { Height, Distance, CenterY }   (ArenaView uses this to keep pixels square)
	CameraRig.Apply()  call every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local CameraRig = {}
local Cam = DuelConfig.Camera

function CameraRig.View()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	local aspect = (vp and vp.Y > 0) and vp.X / vp.Y or 16 / 9
	local needW = DuelConfig.Arena.HalfWidth * 2 + 4 -- both walls plus a little air
	local height = math.max(Cam.ViewHeight, needW / aspect)
	local dist = height / 2 / math.tan(math.rad(Cam.FieldOfView) / 2)
	local centerY = DuelConfig.Arena.FloorY + (0.5 - Cam.FloorAt) * height
	return { Height = height, Distance = dist, CenterY = centerY }
end

function CameraRig.Apply(shake)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = CameraRig.View()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = Cam.FieldOfView
	local off = shake or Vector3.zero
	cam.CFrame = CFrame.new(Vector3.new(off.X, v.CenterY + off.Y, v.Distance), Vector3.new(off.X, v.CenterY + off.Y, 0))
end

return CameraRig
]==],
["CharacterSelect"] = [==[--[[
	CHARACTER SELECT  (StarterPlayerScripts.Duels.CharacterSelect)
	CharacterSelectController + CharacterRoster + CharacterShowcase + CharacterInformationPanel.
	Arcade versus-screen layout on a 16:9 stage:
	  left     roster grid of face portraits (DuelConfig.RosterSlots, RosterCols across). Drawn fighters are bright;
	           empty slots show a lock until their fighter is drawn. The cursor tile brightens, its border
	           pulses and a P1 marker sits on it.
	  behind   the arena, dimmed, with a slanted slash band in the highlighted fighter's colour
	  centre   the highlighted fighter, full body and large, on a spotlit stage: their name huge behind them,
	           drifting speed lines, a glowing floor and corner brackets, all in their colour, plus a rising
	           aura. Switching fighters: the old one slides out and fades, the new one slides in, wipe bars
	           cross and pixel sparks burst.
	  right    name (revealed by a wipe), title, fighting style, a line about them, and their real moves
	           (damage, block, dodge numbers from DuelConfig.Combat).
	Keys: arrows / WASD / d-pad move, Enter / Z / A confirm, Esc / Backspace / B back. Mouse: hover previews,
	click confirms. Touch: tap previews, tap again confirms.
	Confirm: tile flash, the fighter's jump-and-land intro, READY!, then the router enters the arena
	(FIGHT) or returns to the main menu with the fighter chosen (CHARACTER SELECT).
	The cursor lives per player index (Markers[1]) so a second player's marker can be added later.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local CharacterSelect = {}
local C = Kit.C

function CharacterSelect.Build(router, stage)
	local Roster = DuelConfig.Roster
	local slots = DuelConfig.RosterSlots
	local COLS = DuelConfig.RosterCols
	local ROWS = math.ceil(slots / COLS)
	local self = { Cursor = 1, Tiles = {}, Locked = false, Intent = "choose" }

	-- BACKDROP: the arena dimmed, darker at the edges, and a slanted band in the fighter's colour
	local dim = Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1) }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0.1) }) }, dim)
	self.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BackgroundTransparency = 0.78, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.52, 0.5), Size = UDim2.fromScale(0.2, 1.6), Rotation = 14 }, stage)
	self.BandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Red, BackgroundTransparency = 0.4, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.645, 0.5), Size = UDim2.fromScale(0.006, 1.6), Rotation = 14 }, stage)

	-- HEADER: P1 badge, the title, a slanted accent underline and the mode you are picking for
	local head = Kit.make("Frame", { Name = "Header", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 0.1) }, stage)
	self.HeadRule = Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.92), Size = UDim2.fromScale(1, 0.08) }, head)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, self.HeadRule)
	local badge = Kit.make("Frame", { Name = "P1Badge", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.025, 0.2), Size = UDim2.fromScale(0.05, 0.58) }, head)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, badge)
	Kit.text(badge, { Text = "P1", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.095, 0.27), Size = UDim2.fromScale(0.4, 0.44) })
	self.Mode = Kit.text(head, { Name = "Mode", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.6, 0.32), Size = UDim2.fromScale(0.375, 0.34) })

	-- CENTRE: showcase
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.375, 0.12), Size = UDim2.fromScale(0.3, 0.76) }, stage)
	-- the stage: a spotlight in the fighter's colour fading to ink, their name huge behind them, speed lines
	local back = Kit.make("Frame", { Name = "Backdrop", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, Size = UDim2.fromScale(1, 1) }, show)
	self.Spot = Kit.make("Frame", { Name = "Spot", BackgroundColor3 = C.Red, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, back)
	self.SpotGrad = Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.55, 0.7), NumberSequenceKeypoint.new(1, 0.35) }) }, self.Spot)
	self.BigName = Kit.text(show, { Name = "BigName", Text = "", TextColor3 = C.Red, TextTransparency = 0.82, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(1.5, 0.24), Rotation = -8, ZIndex = 1 })
	self.Lines = {}
	for i = 1, 7 do -- speed lines that drift upward, in pixel steps
		local ln = Kit.make("Frame", { Name = "Line" .. i, BackgroundColor3 = C.Paper, BackgroundTransparency = 0.82, BorderSizePixel = 0, Size = UDim2.fromScale(0.012, 0.18 + (i % 3) * 0.06), ZIndex = 1 }, show)
		table.insert(self.Lines, ln)
	end
	self.Aura = Kit.aura(show, Roster[1].Accent, 26)
	-- glowing floor disc under the feet, then the shadow
	self.Floor = {}
	for r = 0, 3 do
		local w = 0.9 - r * 0.17
		local f = Kit.make("Frame", { Name = "Floor" .. r, BackgroundColor3 = C.Red, BackgroundTransparency = 0.82 - r * 0.12, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(w, 0.05 - r * 0.009), ZIndex = 2 }, show)
		table.insert(self.Floor, f)
	end
	for r = 0, 2 do
		local w = 0.5 - r * 0.12
		Kit.make("Frame", { Name = "Shadow" .. r, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.905 + r * 0.01), Size = UDim2.fromScale(w, 0.012), ZIndex = 2 }, show)
	end
	-- corner brackets
	self.Corners = {}
	for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local ax = Vector2.new(c[1], c[2])
		local h = Kit.make("Frame", { Name = "CornerH" .. i, BackgroundColor3 = C.Red, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromScale(0.16, 0.012), ZIndex = 8 }, show)
		local v = Kit.make("Frame", { Name = "CornerV" .. i, BackgroundColor3 = C.Red, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromScale(0.02, 0.09), ZIndex = 8 }, show)
		table.insert(self.Corners, h)
		table.insert(self.Corners, v)
	end
	self.Fighter = FighterArt.Sprite(show, 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(1, 0.9), ZIndex = 3 }, nil, false)
	self.Ghost = FighterArt.Sprite(show, 1, { Name = "Ghost", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(1, 0.9), ZIndex = 3, Visible = false }, nil, false)
	self.LockBig = Kit.icon(show, "Lock", C.Dim, { Name = "LockBig", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.36, 0.36), Visible = false, ZIndex = 3 })
	self.Wipes = {}
	for i = 1, 3 do
		table.insert(self.Wipes, Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = C.Paper, Visible = false, ZIndex = 6, Position = UDim2.fromScale(0, 0.2 + i * 0.18), Size = UDim2.fromScale(0.3, 0.025) }, show))
	end
	self.Sparks = {}
	for i = 1, 12 do
		table.insert(self.Sparks, Kit.make("Frame", { Name = "Spark", BackgroundColor3 = C.Gold, Visible = false, ZIndex = 6, Size = UDim2.fromScale(0.025, 0.016) }, show))
	end
	self.Ready = Kit.text(show, { Name = "Ready", Text = "READY!", TextColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.9, 0.1), ZIndex = 7 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, self.Ready)
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, show)

	-- LEFT: roster grid
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.025, 0.16), Size = UDim2.fromScale(0.33, 0.66) }, stage)
	for n = 1, slots do
		local c, r = (n - 1) % COLS, math.floor((n - 1) / COLS)
		local tile = Kit.make("ImageButton", {
			Name = "Tile" .. n,
			Image = "",
			AutoButtonColor = false,
			BackgroundColor3 = C.Coal,
			Position = UDim2.fromScale(c / COLS + 0.012, r / ROWS + 0.012),
			Size = UDim2.fromScale(1 / COLS - 0.024, 1 / ROWS - 0.024),
		}, grid)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, tile)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 115, 140)) }, tile)
		local t = { Tile = tile, Edge = edge, Open = Roster[n] ~= nil, Scale = Kit.make("UIScale", { Scale = 1 }, tile) }
		if t.Open then
			t.Face = FighterArt.Sprite(tile, n, { Name = "Face", Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.fromRGB(150, 145, 170) }, "face", false)
			Kit.make("Frame", { Name = "Accent", BackgroundColor3 = Roster[n].Accent, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.93), Size = UDim2.fromScale(1, 0.07), ZIndex = 2 }, tile)
		else
			tile.BackgroundColor3 = C.Navy
			Kit.icon(tile, "Lock", C.Plum, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.42, 0.42) })
		end
		t.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, tile)
		local p1 = Kit.make("Frame", { Name = "P1", BackgroundColor3 = C.Red, Visible = false, Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.4, 0.24), ZIndex = 5 }, tile)
		Kit.text(p1, { Text = "P1", ZIndex = 6, Position = UDim2.fromScale(0.12, 0.15), Size = UDim2.fromScale(0.76, 0.7) })
		t.Marker = p1
		tile.MouseEnter:Connect(function()
			if router.Current == "Select" and not self.Locked then
				self:SetCursor(n)
			end
		end)
		tile.Activated:Connect(function()
			if router.Current ~= "Select" or self.Locked then
				return
			end
			if self.Cursor ~= n then
				self:SetCursor(n) -- touch: first tap previews
			else
				self:Confirm()
			end
		end)
		self.Tiles[n] = t
	end
	self.Markers = { [1] = function()
		return self.Cursor
	end }
	Kit.text(stage, { Name = "Hint", Text = "ARROWS MOVE   ENTER PICK   ESC BACK", TextColor3 = C.Dim, Position = UDim2.fromScale(0.025, 0.84), Size = UDim2.fromScale(0.33, 0.025) })

	-- RIGHT: information panel
	local info = Kit.panel(stage, { Name = "Info", Position = UDim2.fromScale(0.695, 0.15), Size = UDim2.fromScale(0.28, 0.7), ClipsDescendants = true })
	local nameClip = Kit.make("Frame", { Name = "NameClip", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.06, 0.07), Size = UDim2.fromScale(0.88, 0.14) }, info)
	self.NameClip = nameClip
	self.Name = Kit.text(nameClip, { Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1 / 0.88 * 0.88, 0, 1, 0) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, self.Name)
	self.TitleText = Kit.text(info, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.24), Size = UDim2.fromScale(0.88, 0.06) })
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.06, 0.34), Size = UDim2.fromScale(0.88, 0.012) }, info)
	Kit.text(info, { Name = "StyleKey", Text = "STYLE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.39), Size = UDim2.fromScale(0.4, 0.045) })
	self.Style = Kit.text(info, { Name = "FighterStyle", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.45), Size = UDim2.fromScale(0.88, 0.05) })
	self.Bio = Kit.text(info, { Name = "FighterBio", Text = "", TextColor3 = C.Paper, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.06, 0.53), Size = UDim2.fromScale(0.88, 0.17) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 16 }, self.Bio)
	self.InfoEdge = Kit.make("Frame", { Name = "AccentEdge", BackgroundColor3 = C.Red, BorderSizePixel = 0, Size = UDim2.fromScale(0.018, 1) }, info)
	-- MOVES: the real numbers every fighter fights with (fighters get their own in a later update)
	local CB = DuelConfig.Combat
	Kit.make("Frame", { Name = "Rule2", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.06, 0.73), Size = UDim2.fromScale(0.88, 0.008) }, info)
	Kit.text(info, { Name = "MovesKey", Text = "MOVES", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.76), Size = UDim2.fromScale(0.4, 0.04) })
	local moves = {
		{ "J", "ATTACK", CB.Attack.Damage .. " DMG" },
		{ "K", "BLOCK", "TAKE " .. math.floor(CB.Block.Chip * 100 + 0.5) .. "%" },
		{ "L", "DODGE", "DASH + I-FRAMES" },
	}
	for i, m in ipairs(moves) do
		local y = 0.815 + (i - 1) * 0.055
		local key = Kit.make("Frame", { Name = "Key" .. m[2], BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.06, y), Size = UDim2.fromScale(0.08, 0.045) }, info)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 1 }, key)
		Kit.text(key, { Text = m[1], Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
		Kit.text(info, { Name = "Move" .. m[2], Text = m[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.18, y + 0.008), Size = UDim2.fromScale(0.36, 0.03) })
		Kit.text(info, { Name = "Value" .. m[2], Text = m[3], TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, y + 0.008), Size = UDim2.fromScale(0.44, 0.03) })
	end
	self.Info = info

	-- BOTTOM: buttons
	local function btn(label, x, color, icon)
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.93), Size = UDim2.fromScale(0.16, 0.075) }, stage)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		Kit.icon(b, icon, C.Paper, { Position = UDim2.fromScale(0.07, 0.22), Size = UDim2.fromScale(0.2, 0.56) })
		Kit.text(b, { Text = label, Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.62, 0.5) })
		return b
	end
	btn("BACK", 0.41, C.Coal, "Back").Activated:Connect(function()
		self:Back()
	end)
	btn("CONFIRM", 0.6, C.Red, "Fight").Activated:Connect(function()
		self:Confirm()
	end)

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	local function burst()
		for i, s in ipairs(self.Sparks) do
			local ang = (i / #self.Sparks) * math.pi * 2
			s.Visible = true
			Kit.anim(0.35, function(t)
				local r = 0.05 + 0.3 * t
				local x = math.floor((0.5 + math.cos(ang) * r * 0.9) * 80) / 80
				local y = math.floor((0.5 + math.sin(ang) * r * 0.6) * 80) / 80
				s.Position = UDim2.fromScale(x, y)
				s.BackgroundTransparency = t
			end, function()
				s.Visible = false
			end)
		end
	end

	function self:Show(n, instant)
		local r = Roster[n]
		local accent = r and r.Accent or C.Dim
		self.Aura:SetColor(accent)
		for _, o in ipairs({ self.Spot, self.Band, self.BandEdge, self.HeadRule, self.InfoEdge, self.BigName }) do
			if o:IsA("TextLabel") then
				o.TextColor3 = accent
			else
				o.BackgroundColor3 = accent
			end
		end
		for _, o in ipairs(self.Floor) do
			o.BackgroundColor3 = accent
		end
		for _, o in ipairs(self.Corners) do
			o.BackgroundColor3 = accent
		end
		self.BigName.Text = r and r.Name or "???"
		-- info panel
		self.Name.Text = r and r.Name or "???"
		self.Name.TextColor3 = accent
		self.TitleText.Text = r and r.Title:upper() or "LOCKED"
		self.Style.Text = r and r.Style or "-"
		self.Bio.Text = r and r.Bio or "This fighter is still being drawn. They join in a roster update."
		-- the old fighter slides out as a ghost, the new one slides in
		local had = self.Fighter.Label.Visible
		if had and not instant then
			FighterArt.Set(self.Ghost, self.Fighter.Fighter)
			self.Ghost.Label.Visible = true
			Kit.anim(0.14, function(t)
				self.Ghost.Label.Position = UDim2.fromScale(0.5 - 0.25 * t, 0.92)
				self.Ghost.Label.ImageTransparency = t
			end, function()
				self.Ghost.Label.Visible = false
			end)
		end
		self.LockBig.Visible = r == nil
		self.Fighter.Label.Visible = r ~= nil
		if r then
			FighterArt.Set(self.Fighter, n)
			if not instant then
				Kit.anim(0.16, function(t)
					self.Fighter.Label.Position = UDim2.fromScale(0.5 + 0.25 * (1 - t), 0.92)
					self.Fighter.Label.ImageTransparency = 1 - t
				end)
			else
				self.Fighter.Label.Position = UDim2.fromScale(0.5, 0.92)
				self.Fighter.Label.ImageTransparency = 0
			end
		end
		if not instant then
			for i, w in ipairs(self.Wipes) do
				w.Visible = true
				w.BackgroundColor3 = i == 2 and accent or C.Paper
				Kit.anim(0.18 + i * 0.03, function(t)
					w.Position = UDim2.fromScale(-0.3 + 1.4 * t, 0.2 + i * 0.18)
				end, function()
					w.Visible = false
				end)
			end
			if r then
				burst()
			end
			Kit.anim(0.2, function(t) -- name wipes in, panel lines nudge
				self.NameClip.Size = UDim2.fromScale(0.88 * t, 0.14)
				self.TitleText.Position = UDim2.fromScale(0.06 + 0.04 * (1 - t), 0.24)
			end)
		end
	end

	function self:SetCursor(n, silent)
		n = math.clamp(n, 1, slots)
		local changed = n ~= self.Cursor or not self.Shown
		self.Cursor = n
		for i, t in ipairs(self.Tiles) do
			local on = i == n
			t.Marker.Visible = on
			t.Edge.Color = on and (Roster[i] and Roster[i].Accent or C.Dim) or C.Ink
			t.Tile.ZIndex = on and 3 or 1
			if t.Face then
				t.Face.Label.ImageColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(150, 145, 170)
			end
			local target = on and 1.1 or 1
			if t.Scale.Scale ~= target then
				local from = t.Scale.Scale
				Kit.anim(0.12, function(k)
					t.Scale.Scale = from + (target - from) * k
				end)
			end
		end
		if changed then
			self:Show(n, not self.Shown)
			self.Shown = true
			if not silent then
				UISound.Play("Move")
			end
		end
	end

	function self:Move(dx, dy)
		local c, r = (self.Cursor - 1) % COLS, math.floor((self.Cursor - 1) / COLS)
		c = (c + dx) % COLS
		r = (r + dy) % ROWS
		self:SetCursor(r * COLS + c + 1)
	end

	function self:Confirm()
		if router.Current ~= "Select" or self.Locked then
			return
		end
		local n = self.Cursor
		local t = self.Tiles[n]
		if not Roster[n] then
			UISound.Play("Locked")
			router.Toast("LOCKED: THIS FIGHTER IS STILL BEING DRAWN")
			Kit.anim(0.25, function(k)
				t.Edge.Thickness = 3 + 3 * math.abs(math.sin(k * 12)) * (1 - k)
			end)
			return
		end
		self.Locked = true
		UISound.Play("Confirm")
		Kit.anim(0.4, function(k)
			t.Flash.BackgroundTransparency = 0.1 + 0.9 * k
		end)
		FighterArt.Play(self.Fighter, "jump", "land")
		Kit.anim(0.45, function(k) -- the intro hop
			self.Fighter.Label.Position = UDim2.fromScale(0.5, 0.92 - 0.08 * math.sin(k * math.pi))
		end)
		self.Ready.Visible = true
		Kit.anim(0.2, function(k)
			self.Ready.Size = UDim2.fromScale(0.9 * (0.4 + 0.6 * k), 0.1)
		end)
		task.delay(0.9, function()
			if router.Current == "Select" and self.Locked then
				router.Picked(n, self.Intent)
			end
		end)
	end

	function self:Back()
		if self.Locked then
			return
		end
		UISound.Play("Back")
		router.Go("Main")
	end

	function self:OnShow(intent)
		self.Intent = intent or "choose"
		self.Mode.Text = ({ fight = "MODE: FIGHT", train = "MODE: TRAINING VS CPU", choose = "CHOOSE YOUR MAIN" })[self.Intent] or ""
		self.Locked = false
		self.Ready.Visible = false
		self.Shown = false
		self:SetCursor(router.Chosen, true)
	end

	function self:OnKey(k)
		if self.Locked then
			return
		end
		local K = Enum.KeyCode
		if k == K.A or k == K.Left or k == K.DPadLeft then
			self:Move(-1, 0)
		elseif k == K.D or k == K.Right or k == K.DPadRight then
			self:Move(1, 0)
		elseif k == K.W or k == K.Up or k == K.DPadUp then
			self:Move(0, -1)
		elseif k == K.S or k == K.Down or k == K.DPadDown then
			self:Move(0, 1)
		elseif k == K.Return or k == K.Z or k == K.ButtonA or k == K.KeypadEnter then
			self:Confirm()
		elseif k == K.Escape or k == K.Backspace or k == K.ButtonB then
			self:Back()
		end
	end

	function self:Step(now)
		self.Aura:Step(now)
		-- the cursor border pulses in two hard steps
		local t = self.Tiles[self.Cursor]
		if t and not self.Locked then
			t.Edge.Thickness = (math.floor(now * 4) % 2 == 0) and 4 or 6
		end
		for i, ln in ipairs(self.Lines) do -- speed lines rise, in pixel steps
			local y = 1.1 - ((now * (0.35 + (i % 3) * 0.12) + i * 0.37) % 1.4)
			ln.Position = UDim2.fromScale((i * 0.137) % 0.95 + 0.02, math.floor(y * 60) / 60)
		end
		-- the floor glow breathes in two steps
		local glow = (math.floor(now * 2) % 2) * 0.06
		for r, f in ipairs(self.Floor) do
			f.BackgroundTransparency = 0.82 - (r - 1) * 0.12 - glow
		end
	end

	return self
end

return CharacterSelect
]==],
["CombatHud"] = [==[--[[
	COMBAT HUD  (StarterPlayerScripts.Duels.CombatHud)   phase B
	Health bars for both slots (name, fighter, a bar that drains with a trailing white chunk), the K.O. banner,
	a TRAINING tag when the opponent is the sparring partner, and the combat keys along the bottom.
	The full fight HUD (round pips, timer, countdown, results) is phase E.

	CombatHud.Build(hud)   once, into the in-game ScreenGui
	CombatHud.Step(now)    every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local CombatHud = {}
local C = DuelConfig.Ui
local bars = {}
local ko, tag

local function bodyIn(slot)
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Fighter") and m:GetAttribute("Slot") == slot then
			return m
		end
	end
	return nil
end

function CombatHud.Build(hud)
	bars = {}
	for slot = 1, 2 do
		local right = slot == 2
		local box = Kit.make("Frame", {
			Name = "Health" .. slot,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(right and 1 or 0, 0),
			Position = right and UDim2.new(1, -136, 0, 10) or UDim2.new(0, 12, 0, 10),
			Size = UDim2.new(0.3, 0, 0, 44),
		}, hud)
		local name = Kit.text(box, {
			Name = "FighterName",
			Text = "",
			TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 14),
		})
		local frame = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Ink, Position = UDim2.new(0, 0, 0, 20), Size = UDim2.new(1, 0, 0, 20) }, box)
		Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, frame)
		local anchor = Vector2.new(right and 1 or 0, 0)
		local pos = UDim2.fromScale(right and 1 or 0, 0)
		local drain = Kit.make("Frame", { Name = "Drain", BorderSizePixel = 0, BackgroundColor3 = C.Paper, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, frame)
		local fill = Kit.make("Frame", { Name = "Fill", BorderSizePixel = 0, BackgroundColor3 = C.Gold, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, frame)
		Kit.make("Frame", { Name = "Shine", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, Size = UDim2.new(1, 0, 0, 4) }, fill)
		bars[slot] = { Box = box, Name = name, Fill = fill, Drain = drain, Shown = 1, Trail = 1 }
	end
	ko = Kit.text(hud, {
		Name = "KO",
		Text = "K.O.",
		Visible = false,
		TextColor3 = C.Red,
		TextStrokeColor3 = C.Ink,
		TextStrokeTransparency = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromScale(0.5, 0.14),
	})
	tag = Kit.text(hud, {
		Name = "TrainingTag",
		Text = "TRAINING  /  CPU PARTNER",
		Visible = false,
		TextColor3 = C.Cyan,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(0.3, 0, 0, 14),
	})
	Kit.text(hud, {
		Name = "Keys",
		Text = "A D MOVE   SPACE JUMP   J ATTACK   K BLOCK   L DODGE   M MENU",
		TextColor3 = C.Paper,
		TextTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0.6, 0, 0, 12),
	})
end

function CombatHud.Step(now, dt)
	local anyKo = false
	local partner = false
	for slot, b in pairs(bars) do
		local m = bodyIn(slot)
		b.Box.Visible = m ~= nil
		if m then
			local max = m:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth
			local k = math.clamp((m:GetAttribute("Health") or max) / max, 0, 1)
			local r = DuelConfig.Roster[m:GetAttribute("FighterId") or 1]
			b.Name.Text = (r and r.Name or "?") .. (m:GetAttribute("Partner") and "  CPU" or "")
			b.Name.TextColor3 = r and r.Accent or C.Paper
			-- the bar snaps down; the white chunk behind it follows after a beat
			b.Shown = k
			if k >= b.Trail then
				b.Trail = k
			else
				b.Trail = math.max(k, b.Trail - (dt or 1 / 60) * 0.6)
			end
			b.Fill.Size = UDim2.fromScale(b.Shown, 1)
			b.Drain.Size = UDim2.fromScale(b.Trail, 1)
			b.Fill.BackgroundColor3 = k > 0.5 and C.Gold or (k > 0.25 and Color3.fromRGB(240, 140, 50) or C.Red)
			if m:GetAttribute("Action") == "ko" then
				anyKo = true
			end
			if m:GetAttribute("Partner") then
				partner = true
			end
		end
	end
	if ko then
		ko.Visible = anyKo
		ko.Rotation = anyKo and math.sin(now * 20) * 2 or 0
		tag.Visible = partner
	end
end

return CombatHud
]==],
["FighterArt"] = [==[--[[
	FIGHTER ART  (StarterPlayerScripts.Duels.FighterArt)   - CharacterPortraits + CharacterAnimationController
	Animated fighter pictures for the menus. They come from the detailed showcase art (assets/duels/showcase.png,
	twice the in-game resolution, its own breathing idle with flowing cloth), not from the small arena sprite:
	  whole body (kind nil), head square ("face", roster tiles) or head-to-belt ("bust").
	Until the showcase image is uploaded (DuelConfig.Art.Showcase = 0) they fall back to the in-game frames.
	Every picture is a record updated each frame by FighterArt.Step; an animation can be queued to play once
	and then fall back to idle (used for the pick intro).

	FighterArt.Sprite(parent, n, props, kind, mirrored) -> rec
	FighterArt.Set(rec, n)            FighterArt.Play(rec, "jump", "land")  (one-shots in order, then idle)    FighterArt.Step(now)
	FighterArt.Preload()              loads both sheets up front so switching fighters never flashes empty
]]
local RS = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))

local FighterArt = {}
local recs = {}

local function useShow()
	return (tonumber(DuelConfig.Art.Showcase) or 0) > 0
end
FighterArt.UsesShowcase = useShow

function FighterArt.ImageOf(n)
	if useShow() then
		return "rbxassetid://" .. tostring(DuelConfig.Art.Showcase)
	end
	local ch = Sheet.Fighters[n]
	return "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
end

function FighterArt.Offset(ch, frame, mirrored)
	local i = ch.Start + frame - 1 + (mirrored and ch.Count or 0)
	return Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
end

function FighterArt.Crop(ch, kind, mirrored, fw, fh, head)
	fw, fh = fw or Sheet.FrameW, fh or Sheet.FrameH
	local h = head or ch.Head
	local x, y, w = h.X, h.Y, h.Size
	if kind == "bust" then
		w = math.floor(h.Size * 1.9)
		x = math.floor(h.X + h.Size / 2 - w / 2)
		y = h.Y - 1
	end
	x = math.clamp(x, 0, fw - w)
	y = math.clamp(y, 0, fh - w)
	if mirrored then
		x = fw - x - w
	end
	return Vector2.new(x, y), Vector2.new(w, w)
end

local function apply(rec, now)
	local ch = Sheet.Fighters[rec.Fighter]
	if useShow() then
		-- detailed art: its own idle loop; one-shot intros are played by the screens as motion
		local S = Sheet.Showcase
		local i = ch.Show.Start + math.floor(math.max(now - rec.T0, 0) * S.Fps) % S.Frames
		local base = Vector2.new((i % S.Cols) * S.W, math.floor(i / S.Cols) * S.H)
		if rec.Kind then
			local off, size = FighterArt.Crop(ch, rec.Kind, false, S.W, S.H, ch.Show.Head)
			rec.Label.ImageRectOffset = base + off
			rec.Label.ImageRectSize = size
		else
			rec.Label.ImageRectOffset = base
			rec.Label.ImageRectSize = Vector2.new(S.W, S.H)
		end
		return
	end
	local def = ch.Anims[rec.Anim] or ch.Anims.idle
	local k = math.floor(math.max(now - rec.T0, 0) * def.Fps)
	if not def.Loop and k >= #def.Frames and rec.Queue and #rec.Queue > 0 then
		rec.Anim, rec.T0 = table.remove(rec.Queue, 1), now
		return apply(rec, now)
	end
	local f = def.Frames[def.Loop and (k % #def.Frames + 1) or math.min(k + 1, #def.Frames)]
	local base = FighterArt.Offset(ch, f, rec.Mirrored)
	if rec.Kind then
		local off, size = FighterArt.Crop(ch, rec.Kind, rec.Mirrored)
		rec.Label.ImageRectOffset = base + off
		rec.Label.ImageRectSize = size
	else
		rec.Label.ImageRectOffset = base
		rec.Label.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
	end
end

function FighterArt.Sprite(parent, n, props, kind, mirrored)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.ResampleMode = Enum.ResamplerMode.Pixelated -- nearest neighbour: crisp pixels at any size
	img.ScaleType = Enum.ScaleType.Fit
	img.Image = FighterArt.ImageOf(n)
	for k, v in pairs(props) do
		img[k] = v
	end
	if not kind then
		-- full body: keep the frame's shape and stand on the bottom edge (Fit alone centres it: floating feet).
		-- Callers position full-body sprites by their bottom centre.
		img.ScaleType = Enum.ScaleType.Stretch
		img.AnchorPoint = Vector2.new(0.5, 1)
		local S = useShow() and Sheet.Showcase or nil
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = S and S.W / S.H or Sheet.FrameW / Sheet.FrameH
		ar.Parent = img
	end
	img.Parent = parent
	local rec = { Label = img, Fighter = n, Anim = "idle", Kind = kind, Mirrored = mirrored, T0 = os.clock() + n * 0.13 }
	table.insert(recs, rec)
	apply(rec, os.clock())
	return rec
end

function FighterArt.Set(rec, n)
	rec.Fighter = n
	rec.Anim, rec.Queue = "idle", nil
	rec.T0 = os.clock()
	rec.Label.Image = FighterArt.ImageOf(n)
	apply(rec, os.clock())
end

-- play one-shot animations in order, then idle: FighterArt.Play(rec, "jump", "land")
function FighterArt.Play(rec, first, ...)
	rec.Anim, rec.T0 = first, os.clock()
	rec.Queue = { ... }
	table.insert(rec.Queue, "idle")
	apply(rec, os.clock())
end

function FighterArt.Step(now)
	for i = #recs, 1, -1 do
		local rec = recs[i]
		if not rec.Label.Parent then
			table.remove(recs, i)
		elseif rec.Label.Visible then
			apply(rec, now)
		end
	end
end

function FighterArt.Preload()
	task.spawn(function()
		local list = {}
		for i = 1, #DuelConfig.Art.Sheets do
			table.insert(list, "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[i]))
		end
		table.insert(list, "rbxassetid://" .. tostring(DuelConfig.Art.Showcase))
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

return FighterArt
]==],
["FighterView"] = [==[--[[
	FIGHTER VIEW  (StarterPlayerScripts.Duels.FighterView)
	Draws one fighter as an animated pixel sprite on a billboard at its body, from DuelSheet frames
	(the user's own drawings, animated by tools/duel_fighters.py).
	The sprite is snapped to the art-pixel grid so it lines up with the arena's pixels, and its feet sit
	exactly on the floor row. Fighters face the way they move, and turn to the opponent when they stop.
	Combat (phase B): the model's Action / ActionAt attributes (set by the server) pick the attack, block,
	dodge, hurt, knockback + defeat (KO) and victory animations; the attack's impact frame lands exactly when
	the server tests the hit. A hit flashes the sprite red, a blocked hit flashes it blue.

	local v = FighterView.new(model)
	v:Update(now, opponentX)   every frame; returns the current state name
	v:Destroy()
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Motion = require(RS.Duels:WaitForChild("Motion"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))

local FighterView = {}
FighterView.__index = FighterView
local P = DuelConfig.Pixel

local function animDef(ch, name)
	return ch.Anims[name] or ch.Anims.idle
end

local CB = DuelConfig.Combat
-- how long each timed action shows (held ones: block, ko, victory, last until the attribute changes)
local TIMED = {
	attack = DuelConfig.AttackTime(),
	dodge = CB.Dodge.Time,
	hurt = CB.Attack.HitStun,
}

-- the attack's frames follow the real timings: wind-up frames over Startup, the impact frame for Active,
-- the follow-through frames over Recovery
function FighterView.AttackFrame(def, t)
	local A = CB.Attack
	local n, imp = #def.Frames, def.Impact or math.ceil(#def.Frames / 2)
	local i
	if t < A.Startup then
		i = 1 + math.floor(t / A.Startup * (imp - 1))
	elseif t < A.Startup + A.Active then
		i = imp
	else
		local rest = n - imp
		i = imp + 1 + math.floor((t - A.Startup - A.Active) / A.Recovery * rest)
	end
	return def.Frames[math.clamp(i, 1, n)]
end

-- the action the model is in right now: anim name and seconds into it, or nil
function FighterView:Action()
	local m = self.Model
	local a = m:GetAttribute("Action")
	if not a or a == "" then
		return nil
	end
	local age = DuelConfig.Now() - (m:GetAttribute("ActionAt") or 0)
	if TIMED[a] and age > TIMED[a] then
		return nil
	end
	if a == "ko" then
		local kb = animDef(self.Char, "knockback")
		local kbT = #kb.Frames / kb.Fps
		if age < kbT then
			return "knockback", age
		end
		return "defeat", age - kbT
	end
	return a, math.max(age, 0)
end

-- frame number for an animation t seconds in (loops wrap, one-shots hold their last frame)
function FighterView.FrameAt(def, t, reverse)
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	if def.Loop then
		i = i % n + 1
	else
		i = math.min(i + 1, n)
	end
	if reverse then
		i = n + 1 - i
	end
	return def.Frames[i]
end

function FighterView.new(model)
	local self = setmetatable({}, FighterView)
	self.Model = model
	self.Root = model:WaitForChild("HumanoidRootPart")
	self.Char = Sheet.Fighters[model:GetAttribute("FighterId") or 1] or Sheet.Fighters[1]
	local id = tonumber(DuelConfig.Art.Sheets[self.Char.Sheet]) or 0
	if id <= 0 then
		warn("[Duels] DuelConfig.Art.Sheets[" .. self.Char.Sheet .. "] is 0: upload assets/duels/fighters_" .. self.Char.Sheet .. ".png and paste its id")
	end
	self.Face = model:GetAttribute("Face") or 1
	self.State = nil
	local bb = Instance.new("BillboardGui")
	bb.Name = "Sprite"
	bb.Size = UDim2.new(Sheet.FrameW * P, 0, Sheet.FrameH * P, 0) -- studs: 1 sprite pixel = 1 art pixel
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.ClipsDescendants = false
	bb.ResetOnSpawn = false
	bb.Adornee = self.Root
	local img = Instance.new("ImageLabel")
	img.Name = "Frame"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
	img.Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[self.Char.Sheet] or 0)
	img.Parent = bb
	bb.Parent = self.Root
	self.Gui, self.Image = bb, img
	return self
end

function FighterView:Update(now, opponentX)
	local root = self.Root
	if not root.Parent then
		return nil
	end
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local feetY = pos.Y - DuelConfig.RootHeight()
	local grounded = Motion.Grounded(feetY, vel.Y)
	self.State = Motion.State(self.State, grounded, vel.X, vel.Y, now)
	local st = self.State
	local act, age = self:Action()
	local def, f
	if act then
		-- in an action: it points where the server says (a dodge keeps the way you faced)
		if act ~= "dodge" then
			self.Face = self.Model:GetAttribute("Face") or self.Face
		end
		def = animDef(self.Char, act)
		f = act == "attack" and FighterView.AttackFrame(def, age) or FighterView.FrameAt(def, age, false)
	else
		self.Face = Motion.Facing(pos.X, vel.X, opponentX, self.Face)
		def = animDef(self.Char, st.Name)
		f = FighterView.FrameAt(def, now - st.Since, false)
	end
	self.Action_ = act
	-- hit flashes
	local tnow = DuelConfig.Now()
	local hitAge = tnow - (self.Model:GetAttribute("HitAt") or -math.huge)
	local blockAge = tnow - (self.Model:GetAttribute("BlockedAt") or -math.huge)
	if hitAge >= 0 and hitAge < 0.12 then
		self.Image.ImageColor3 = Color3.fromRGB(255, 110, 110)
	elseif blockAge >= 0 and blockAge < 0.1 then
		self.Image.ImageColor3 = Color3.fromRGB(150, 200, 255)
	else
		self.Image.ImageColor3 = Color3.new(1, 1, 1)
	end
	local i = self.Char.Start + f - 1 + (self.Face < 0 and self.Char.Count or 0) -- mirrored copies follow the originals
	self.Image.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	-- place the frame so its foot row is on the feet, snapped to the art-pixel grid
	local feetOnFloor = grounded and DuelConfig.Arena.FloorY or feetY
	local cx = math.floor(pos.X / P + 0.5) * P
	local cy = math.floor(feetOnFloor / P + 0.5) * P + (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P
	self.Gui.StudsOffsetWorldSpace = Vector3.new(cx - pos.X, cy - pos.Y, 0.6)
	return act or st.Name
end

function FighterView:Destroy()
	if self.Gui then
		self.Gui:Destroy()
	end
end

return FighterView
]==],
["Input"] = [==[--[[
	INPUT  (StarterPlayerScripts.Duels.Input)
	Turns devices into one intent the game reads each frame, so touch / gamepad controls can be added later
	by pushing into the same intent (Input.Press / Input.Release) without touching movement code.

	Input.Move()               -> -1, 0 or 1 (left / none / right; both held = none)
	Input.JumpHeld()           -> bool
	Input.TakeJump(window)     -> true once if Jump was pressed within `window` seconds (input buffer)
	Input.TakeAttack(window) / Input.TakeDodge(window)   same buffering for the attack and dodge buttons
	Input.BlockHeld()          -> bool
	Input.Press(action) / Input.Release(action)   actions: "Left", "Right", "Jump", "Attack", "Block", "Dodge"
	Keys: A/D or arrows move, Space jump, J / Z / left click attack, K / C block (hold), L / Shift dodge.
	Gamepad: d-pad move, A jump, X attack, L2 / R1 block, B dodge.
]]
local UIS = game:GetService("UserInputService")

local Input = {}
local held = { Left = false, Right = false, Jump = false, Attack = false, Block = false, Dodge = false }
local pressedAt = { Jump = -math.huge, Attack = -math.huge, Dodge = -math.huge }

local KEYS = {
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.D] = "Right",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Space] = "Jump",
	[Enum.KeyCode.J] = "Attack",
	[Enum.KeyCode.Z] = "Attack",
	[Enum.KeyCode.K] = "Block",
	[Enum.KeyCode.C] = "Block",
	[Enum.KeyCode.L] = "Dodge",
	[Enum.KeyCode.LeftShift] = "Dodge",
	[Enum.KeyCode.DPadLeft] = "Left",
	[Enum.KeyCode.DPadRight] = "Right",
	[Enum.KeyCode.ButtonA] = "Jump",
	[Enum.KeyCode.ButtonX] = "Attack",
	[Enum.KeyCode.ButtonL2] = "Block",
	[Enum.KeyCode.ButtonR1] = "Block",
	[Enum.KeyCode.ButtonB] = "Dodge",
}

function Input.Press(action)
	if pressedAt[action] and not held[action] then
		pressedAt[action] = os.clock()
	end
	held[action] = true
end

function Input.Release(action)
	held[action] = false
end

function Input.Move()
	return (held.Right and 1 or 0) - (held.Left and 1 or 0)
end

function Input.JumpHeld()
	return held.Jump
end

local function take(action, window)
	if os.clock() - pressedAt[action] <= window then
		pressedAt[action] = -math.huge
		return true
	end
	return false
end

function Input.TakeJump(window)
	return take("Jump", window)
end

function Input.TakeAttack(window)
	return take("Attack", window)
end

function Input.TakeDodge(window)
	return take("Dodge", window)
end

function Input.BlockHeld()
	return held.Block
end

function Input.Init()
	UIS.InputBegan:Connect(function(io, processed)
		local action = KEYS[io.KeyCode] or (io.UserInputType == Enum.UserInputType.MouseButton1 and "Attack")
		if action and not processed then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = KEYS[io.KeyCode] or (io.UserInputType == Enum.UserInputType.MouseButton1 and "Attack")
		if action then
			Input.Release(action) -- always release, even if the key went down while chat had focus
		end
	end)
	-- losing window focus must not leave a key stuck down
	UIS.WindowFocusReleased:Connect(function()
		for k in pairs(held) do
			held[k] = false
		end
	end)
end

return Input
]==],
["Main.client"] = [==[--[[
	ANIME DUELS: client  (StarterPlayerScripts.Duels.Main)
	The fixed duel camera, the animated arena, the menus (home, controls, character select), pixel sprites
	for every fighter and responsive movement for your own fighter once you have picked one:
	  A / D or arrows  move        Space  jump (hold for a full jump, tap for a short hop)
	  J / Z / click  attack    K / C (hold)  block    L / Shift  dodge
	Your body is simulated on your machine (no input lag); the server keeps it on the 2D plane and in bounds.
	Combat requests go to the server, which decides them; the action shows here at once (the same attribute
	the server then confirms), and knockback the server sends ("Knock") is applied to our own body.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Input = require(script.Parent:WaitForChild("Input"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local FighterView = require(script.Parent:WaitForChild("FighterView"))
local Menu = require(script.Parent:WaitForChild("Menu"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))

local player = Players.LocalPlayer
local M = DuelConfig.Move
local CB = DuelConfig.Combat
local Net = RS.Duels:WaitForChild("Net")

-- Roblox's own walk controls would also move the body (and in 3D); the duel reads its own keys instead
task.spawn(function()
	local ok, controls = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)):GetControls()
	end)
	if ok and controls then
		controls:Disable()
	end
end)
for _, t in ipairs({ Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health }) do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(t, false)
	end)
end

Input.Init()
ArenaView.Build()
Menu.Init(RS.Duels:WaitForChild("Net"))
local cam = workspace.CurrentCamera
if cam then
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		ArenaView.Build()
	end)
end

-- sprites for every fighter in the arena (ours and the opponent's)
local views = {}
local function track(model)
	if model:IsA("Model") and model:GetAttribute("Fighter") and not views[model] then
		views[model] = FighterView.new(model)
	end
end
workspace.ChildAdded:Connect(function(c)
	task.defer(track, c)
end)
workspace.ChildRemoved:Connect(function(c)
	if views[c] then
		views[c]:Destroy()
		views[c] = nil
	end
end)
for _, c in ipairs(workspace:GetChildren()) do
	track(c)
end

local function opponentOf(model)
	for m, v in pairs(views) do
		if m ~= model and v.Root.Parent then
			return v.Root.Position.X
		end
	end
	return nil
end

-- knockback from the server: our machine owns our body, so it moves it
local knock = { Vx = 0, Until = 0, Stun = 1 }
Net.OnClientEvent:Connect(function(msg, vx, vy, stun)
	if msg ~= "Knock" or type(vx) ~= "number" or type(vy) ~= "number" or type(stun) ~= "number" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	knock.Vx, knock.Stun, knock.Until = vx, math.max(stun, 0.05), os.clock() + math.max(stun, 0.05)
	if vy > 0 then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end)

-- show an action right away on our own model (the server sets the same attribute when it agrees)
local function predict(char, action, face, dir)
	char:SetAttribute("Action", action)
	char:SetAttribute("ActionAt", DuelConfig.Now())
	if face then
		char:SetAttribute("Face", face)
	end
	if dir then
		char:SetAttribute("ActionDir", dir)
	end
end

local nextDodge = 0
-- push the body sideways at vx: the Humanoid is told to walk that way at that speed (so it doesn't brake
-- against us) and the velocity is set too, for this frame
local function drive(hum, root, vx)
	local v = root.AssemblyLinearVelocity
	hum.WalkSpeed = math.max(math.abs(vx), 0.01)
	hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
	root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
end
-- combat: returns true when an action owns the body this frame (no walking or jumping)
local function fight(char, root, hum, now, grounded)
	local act = char:GetAttribute("Action") or ""
	local age = DuelConfig.Now() - (char:GetAttribute("ActionAt") or 0)
	if now < knock.Until then -- pushed back: the push fades out over the stun
		drive(hum, root, knock.Vx * (knock.Until - now) / knock.Stun)
		return true
	end
	hum.WalkSpeed = M.WalkSpeed
	if act == "ko" or act == "victory" then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "dodge" and age < CB.Dodge.Time then
		drive(hum, root, (char:GetAttribute("ActionDir") or 1) * CB.Dodge.Speed)
		return true
	end
	if act == "hurt" and age < CB.Attack.HitStun then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "attack" and age < DuelConfig.AttackTime() then
		if grounded then
			hum:Move(Vector3.zero, false) -- planted swing; in the air you keep your momentum
		end
		return true
	end
	local view = views[char]
	local face = view and view.Face or char:GetAttribute("Face") or 1
	-- block: hold to keep the guard up
	local blocking = act == "block"
	if Input.BlockHeld() and grounded then
		if not blocking then
			predict(char, "block", face)
			Net:FireServer("Block", true)
		end
		hum:Move(Vector3.zero, false)
		Input.TakeAttack(0) -- no swings out of a held guard
		return true
	elseif blocking then
		predict(char, "")
		Net:FireServer("Block", false)
	end
	if Input.TakeDodge(0.12) and now >= nextDodge then
		local mv = Input.Move()
		local dir = mv ~= 0 and mv or -face -- no direction held: slip back
		nextDodge = now + CB.Dodge.Cooldown
		predict(char, "dodge", nil, dir)
		Net:FireServer("Dodge", dir)
		return true
	end
	if Input.TakeAttack(0.15) then
		local mv = Input.Move()
		face = mv ~= 0 and mv or face -- swing the way you are pushing
		predict(char, "attack", face)
		Net:FireServer("Attack", face)
		return true
	end
	return false
end

-- our own movement
local lastGrounded = -math.huge
local rising = false -- true from take-off until we let go of Space or start falling
local function control(now)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	-- stay on the fighting plane, upright
	local p = root.Position
	if math.abs(p.Z) > 0.001 or root.CFrame.LookVector.Z > -0.999 then
		root.CFrame = CFrame.new(p.X, p.Y, 0)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		root.AssemblyAngularVelocity = Vector3.zero
	end
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		lastGrounded = now
	end
	if fight(char, root, hum, now, grounded) then
		Input.TakeJump(0) -- a jump pressed mid-action is dropped, not saved for later
		rising = false
		return
	end
	hum:Move(Vector3.new(Input.Move(), 0, 0), false)
	local vel = root.AssemblyLinearVelocity
	-- a press up to JumpBuffer before landing still counts; so does one just after walking off an edge
	local coyote = not grounded and now - lastGrounded <= M.CoyoteTime and vel.Y <= 0
	if (grounded or coyote) and Input.TakeJump(M.JumpBuffer) then
		if grounded then
			hum.Jump = true
		else
			root.AssemblyLinearVelocity = Vector3.new(vel.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			lastGrounded = -math.huge
		end
		rising = true
	end
	-- let go early for a short hop
	if rising and not Input.JumpHeld() and vel.Y > 0 then
		root.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y * M.JumpCut, 0)
		rising = false
	elseif vel.Y <= 0 and not grounded then
		rising = false
	end
end

RunService:BindToRenderStep("DuelControl", Enum.RenderPriority.Input.Value + 1, function()
	control(os.clock())
end)
local lastView = os.clock()
RunService:BindToRenderStep("DuelView", Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	CombatHud.Step(now, now - lastView)
	lastView = now
	CameraRig.Apply(Menu.CameraOffset(now)) -- menus pan the camera slowly: the arena layers slide in parallax
	for model, v in pairs(views) do
		v:Update(now, opponentOf(model))
	end
end)
]==],
["MainMenu"] = [==[--[[
	MAIN MENU  (StarterPlayerScripts.Duels.MainMenu)   - MainMenuController + MainMenuAnimations
	Drawn over the live Lantern Shrine arena (sky, shrine and platform layers at different depths; the menu
	pans the camera slowly so they slide past each other in real parallax, with the clouds, fog, petals,
	embers and lantern flicker already animating).
	  upper left   the ANIME DUELS logo: layered pixel type, a shine that sweeps across, a red slash accent
	  left         FIGHT / CHARACTER SELECT / TRAINING / SETTINGS / CREDITS with pixel icons; the highlighted
	               option slides right, its arrow slides in and its icon hops; a blip plays
	  right        an exhibition bout (MenuFight): two fighters fight on the arena floor behind the menu, a new
	               random pair each time; after you pick, the next bout stars your fighter
	TRAINING: pick a fighter, then spar with a CPU partner in the arena.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MainMenu = {}
local C = Kit.C

MainMenu.Options = {
	{ Id = "Fight", Label = "FIGHT", Icon = "Fight" },
	{ Id = "Select", Label = "CHARACTER SELECT", Icon = "Select" },
	{ Id = "Train", Label = "TRAINING", Icon = "Train" },
	{ Id = "Settings", Label = "SETTINGS", Icon = "Gear" },
	{ Id = "Credits", Label = "CREDITS", Icon = "Credits" },
}

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {} }
	-- darken the left so the type reads over the scenery
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(0.62, 1), BackgroundTransparency = 0 }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, shade)

	-- LOGO
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromScale(0.045, 0.06), Size = UDim2.fromScale(0.44, 0.25) }, stage)
	for i = 0, 2 do -- stepped red slash behind the word, built from hard blocks
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.02 + i * 0.05, 0.56 - i * 0.07), Size = UDim2.fromScale(0.86, 0.07) }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.5, 0.2) })
	Kit.text(logo, { Name = "Shadow", Text = "DUELS", TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.018, 0.25), Size = UDim2.fromScale(1, 0.5) })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.21), Size = UDim2.fromScale(1, 0.5) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, title)
	self.Shine = Kit.make("UIGradient", {
		Name = "Shine",
		Rotation = 20,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.Gold),
			ColorSequenceKeypoint.new(0.42, C.Gold),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 0.92)),
			ColorSequenceKeypoint.new(0.58, C.Gold),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 130, 50)),
		}),
	}, title)
	Kit.text(logo, { Name = "Tag", Text = "PIXEL FIGHTING  1 VS 1", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.82), Size = UDim2.fromScale(0.62, 0.1) })
	self.Logo = logo

	-- NAVIGATION
	local nav = Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.4), Size = UDim2.fromScale(0.4, 0.46) }, stage)
	for i, o in ipairs(MainMenu.Options) do
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0, (i - 1) * 0.2), Size = UDim2.fromScale(1, 0.17) }, nav)
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Blue, BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.88), Size = UDim2.fromScale(0, 0.08) }, row)
		local arrow = Kit.icon(row, "Arrow", C.Gold, { Name = "Arrow", Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(0.06, 0.56), Visible = false })
		local body = Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0), Size = UDim2.fromScale(0.92, 1) }, row)
		local col = o.Locked and C.Dim or C.Paper
		local icon = Kit.icon(body, o.Icon, col, { Position = UDim2.fromScale(0, 0.2), Size = UDim2.fromScale(0.08, 0.6) })
		local label = Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.13, i == 1 and 0.12 or 0.22), Size = UDim2.fromScale(0.85, i == 1 and 0.72 or 0.52) })
		if o.Locked then
			Kit.icon(body, "Lock", C.Dim, { Name = "LockMark", Position = UDim2.fromScale(0.13 + 0.055 * #o.Label * (0.52 / 0.6) * 0.9, 0.3), Size = UDim2.fromScale(0.05, 0.4) })
		end
		local item = { Row = row, Bar = bar, Arrow = arrow, Body = body, Icon = icon, Label = label, Opt = o }
		self.Items[i] = item
		row.MouseEnter:Connect(function()
			if router.Current == "Main" then
				self:SetCursor(i)
			end
		end)
		row.Activated:Connect(function()
			if router.Current == "Main" then
				self:SetCursor(i, true)
				self:Activate()
			end
		end)
	end
	Kit.text(stage, { Name = "Hint", Text = "W S / ARROWS  CHOOSE     ENTER  OK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.92), Size = UDim2.fromScale(0.36, 0.025) })

	-- SHOWCASE: an exhibition bout on the arena floor behind the menu: two fighters really fighting with their
	-- own animations (MenuFight). A new random pair every bout; after you pick, the next bout stars your fighter.
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.69, 0.8), Size = UDim2.fromScale(0.58, 0.5) }, stage)
	self.Bout = MenuFight.new(show)
	local plate = Kit.panel(show, { Name = "Plate", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.06), Size = UDim2.fromScale(0.62, 0.1), ZIndex = 6 })
	self.PlateName = Kit.text(plate, { Name = "PlateName", Text = "", ZIndex = 7, Position = UDim2.fromScale(0.05, 0.18), Size = UDim2.fromScale(0.9, 0.64) })
	Kit.text(show, { Name = "BoutTag", Text = "EXHIBITION BOUT", TextColor3 = C.Gold, ZIndex = 7, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.0), Size = UDim2.fromScale(0.5, 0.045) })
	self.Bout.OnStart = function(a, b)
		local ra, rb = DuelConfig.Roster[a], DuelConfig.Roster[b]
		self.PlateName.Text = ra.Name .. "   VS   " .. rb.Name
	end
	self.Bout.OnStart(self.Bout.A, self.Bout.B)

	function self:SetFighter(n)
		if self.Shown ~= n then
			self.Shown = n
			self.Bout:Start(n) -- your fighter steps into the next bout
		end
	end

	function self:SetCursor(i, silent)
		i = (i - 1) % #self.Items + 1
		if i == self.Cursor and self.Init then
			return
		end
		self.Init = true
		self.Cursor = i
		for k, it in ipairs(self.Items) do
			local on = k == i
			local base = it.Opt.Locked and C.Dim or C.Paper
			it.Label.TextColor3 = on and (it.Opt.Locked and C.Paper or C.Gold) or base
			Kit.tint(it.Icon, on and (it.Opt.Locked and C.Paper or C.Cyan) or base)
			it.Arrow.Visible = on
			if on then
				Kit.anim(0.14, function(t)
					it.Body.Position = UDim2.fromScale(0.08 + 0.03 * t, 0)
					it.Arrow.Position = UDim2.fromScale(-0.03 + 0.03 * t, 0.22)
					it.Icon.Position = UDim2.fromScale(0, 0.2 - 0.08 * math.sin(t * math.pi))
					it.Bar.BackgroundTransparency = 0
					it.Bar.Size = UDim2.fromScale(0.9 * t, 0.08)
				end)
			else
				it.Body.Position = UDim2.fromScale(0.08, 0)
				it.Bar.BackgroundTransparency = 1
			end
		end
		if not silent then
			UISound.Play("Hover")
		end
	end

	function self:Activate()
		local o = MainMenu.Options[self.Cursor]
		if o.Locked then
			UISound.Play("Locked")
			router.Toast(o.Label .. ": " .. o.Locked)
			local it = self.Items[self.Cursor]
			Kit.anim(0.25, function(t)
				it.Body.Position = UDim2.fromScale(0.11 + 0.012 * math.sin(t * 30) * (1 - t), 0)
			end)
			return
		end
		UISound.Play("Select")
		if o.Id == "Fight" then
			router.Go("Select", "fight")
		elseif o.Id == "Select" then
			router.Go("Select", "choose")
		elseif o.Id == "Train" then
			router.Go("Select", "train")
		else
			router.Go(o.Id)
		end
	end

	function self:OnShow()
		self:SetFighter(router.Chosen)
		self:SetCursor(self.Cursor, true)
	end

	function self:OnKey(k)
		local K = Enum.KeyCode
		if k == K.W or k == K.Up or k == K.DPadUp then
			self:SetCursor(self.Cursor - 1)
		elseif k == K.S or k == K.Down or k == K.DPadDown then
			self:SetCursor(self.Cursor + 1)
		elseif k == K.Return or k == K.Z or k == K.ButtonA or k == K.KeypadEnter then
			self:Activate()
		end
	end

	function self:Step(now)
		self.Shine.Offset = Vector2.new(((now * 0.35) % 1.6) - 0.8, 0) -- the shine sweeps, then rests off the word
		self.Bout:Step(now)
		-- the logo breathes by one step every couple of seconds
		local bob = (math.floor(now * 1.2) % 2) * 0.006
		self.Logo.Position = UDim2.fromScale(0.045, 0.06 + bob)
	end

	return self
end

return MainMenu
]==],
["Menu"] = [==[--[[
	MENU  (StarterPlayerScripts.Duels.Menu)   - the router between every screen around the duel
	  Main       MainMenu (logo, FIGHT / CHARACTER SELECT / TRAINING / SETTINGS / CREDITS, big fighter)
	  Select     CharacterSelect (4 x 3 roster, big animated fighter, info panel)
	  Settings   sound volume
	  Credits    who made it
	  Waiting    both places taken: you are in line (CANCEL leaves it)
	  Game       in the arena: a MENU button at the top right, under Roblox's top bar (or press M)
	Screens change behind a pixel wipe (bars sweep across, the screen swaps under them, they sweep off).
	While a menu is up the camera pans slowly so the arena layers slide past each other (parallax).
	The server decides who fights: the client only sends Net "Pick" n / "Leave" and follows "Queued" / "Entered".

	Menu.Init(net)   Menu.Go(name, arg)   Menu.CameraOffset(now) -> Vector3 (Main.client feeds it to CameraRig)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MainMenu = require(script.Parent:WaitForChild("MainMenu"))
local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))

local Menu = { Current = nil, Chosen = 1, Screens = {}, Busy = false }
local C = Kit.C
local player = Players.LocalPlayer
local net, gui, hud, wipeBars, toast, toastHide

local function screen(name, dim)
	local f = Kit.make("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Ink, BackgroundTransparency = dim or 1, Visible = false }, gui)
	local stage = Kit.make("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, f)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	return f, stage
end

local function plainButton(parent, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.08, 0.25), Size = UDim2.fromScale(0.84, 0.5) })
	return b
end

-- small panels: Settings, Credits, Waiting ----------------------------------------------------------------
local function buildSettings()
	local f, st = screen("Settings", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.5) })
	Kit.text(box, { Name = "Title", Text = "SETTINGS", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.12) })
	Kit.text(box, { Name = "SfxKey", Text = "MENU SOUNDS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.36), Size = UDim2.fromScale(0.5, 0.08) })
	local levels = { { "OFF", 0 }, { "LOW", 0.3 }, { "HIGH", 0.7 } }
	local lvl = 3
	local sfx = plainButton(box, "HIGH", UDim2.fromScale(0.76, 0.4), UDim2.fromScale(0.3, 0.14), C.Navy)
	sfx.Name = "Btn_Sfx"
	local function apply()
		UISound.Volume = levels[lvl][2]
		sfx.Label.Text = levels[lvl][1]
	end
	apply()
	sfx.Activated:Connect(function()
		lvl = lvl % #levels + 1
		apply()
		UISound.Play("Select")
	end)
	plainButton(box, "BACK", UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.4, 0.14)).Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	return f, { OnKey = function(_, k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			Menu.Go("Main")
		end
	end }
end

local function buildCredits()
	local f, st = screen("Credits", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.6) })
	Kit.text(box, { Name = "Title", Text = "CREDITS", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.06), Size = UDim2.fromScale(0.8, 0.1) })
	local lines = {
		{ "GAME AND FIGHTER ART", C.Cyan },
		{ "fretflamingkai", C.Paper },
		{ "PROGRAMMING", C.Cyan },
		{ "fretflamingkai with Claude", C.Paper },
		{ "MADE IN ROBLOX STUDIO", C.Dim },
	}
	for i, l in ipairs(lines) do
		Kit.text(box, { Name = "Line" .. i, Text = l[1], TextColor3 = l[2], Position = UDim2.fromScale(0.08, 0.22 + (i - 1) * 0.11), Size = UDim2.fromScale(0.84, 0.06) })
	end
	plainButton(box, "BACK", UDim2.fromScale(0.5, 0.86), UDim2.fromScale(0.36, 0.12)).Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	return f, { OnKey = function(_, k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			Menu.Go("Main")
		end
	end }
end

local waitLine
local function buildWaiting()
	local f, st = screen("Waiting", 0.45)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.34) })
	Kit.text(box, { Name = "Title", Text = "ARENA FULL", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.16) })
	waitLine = Kit.text(box, { Name = "Line", Text = "", Position = UDim2.fromScale(0.08, 0.36), Size = UDim2.fromScale(0.84, 0.1) })
	Kit.text(box, { Name = "Line2", Text = "You step in when a fighter leaves", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.5), Size = UDim2.fromScale(0.84, 0.08) })
	plainButton(box, "CANCEL", UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.42, 0.18)).Activated:Connect(function()
		net:FireServer("Leave")
		Menu.Go("Select", "fight")
	end)
	return f, {}
end

-- in-game HUD: its own ScreenGui that respects the top-bar inset, so the button never sits under Roblox's icons
local function buildGame()
	hud = Kit.make("ScreenGui", { Name = "DuelHud", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 5, Enabled = false }, player:WaitForChild("PlayerGui"))
	local b = Kit.make("TextButton", { Name = "Btn_MENU", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(112, 38) }, hud)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, b)
	Kit.icon(b, "Gear", C.Paper, { Position = UDim2.fromOffset(8, 9), Size = UDim2.fromOffset(20, 20) })
	Kit.text(b, { Name = "Label", Text = "MENU", Position = UDim2.fromOffset(36, 11), Size = UDim2.new(1, -44, 0, 16) })
	b.Activated:Connect(function()
		Menu.ToHome()
	end)
	CombatHud.Build(hud)
	return hud
end

-- transitions -------------------------------------------------------------------------------------------
local function swap(name, arg)
	Menu.Current = name
	for n, s in pairs(Menu.Screens) do
		s.Frame.Visible = n == name
	end
	hud.Enabled = name == "Game"
	gui.Enabled = name ~= "Game"
	local s = Menu.Screens[name]
	if s and s.OnShow then
		s:OnShow(arg)
	end
end

function Menu.Go(name, arg)
	if Menu.Current == nil or name == "Game" then
		swap(name, arg) -- first screen / entering the arena: no wipe
		return
	end
	if Menu.Busy then
		return
	end
	Menu.Busy = true
	UISound.Play("Wipe")
	for i, bar in ipairs(wipeBars) do
		bar.Visible = true
		Kit.anim(0.16 + i * 0.012, function(t)
			bar.Position = UDim2.fromScale(-1 + t, (i - 1) / #wipeBars)
		end)
	end
	task.delay(0.16 + #wipeBars * 0.012 + 0.02, function()
		swap(name, arg)
		for i, bar in ipairs(wipeBars) do
			Kit.anim(0.16 + i * 0.012, function(t)
				bar.Position = UDim2.fromScale(t, (i - 1) / #wipeBars)
			end, function()
				bar.Visible = false
				if i == #wipeBars then
					Menu.Busy = false
				end
			end)
		end
	end)
end

function Menu.Toast(msg)
	toast.Text = msg
	toast.Visible = true
	if toastHide then
		task.cancel(toastHide)
	end
	toastHide = task.delay(2, function()
		toast.Visible = false
		toastHide = nil
	end)
end

-- a fighter was confirmed on the select screen
function Menu.Picked(n, intent)
	Menu.Chosen = n
	if intent == "fight" then
		net:FireServer("Pick", n)
	elseif intent == "train" then
		net:FireServer("Train", n)
	else
		Menu.Go("Main")
	end
end

function Menu.ToHome()
	net:FireServer("Leave")
	UISound.Play("Back")
	Menu.Go("Main")
end

function Menu.CameraOffset(now)
	if Menu.Current == "Game" or Menu.Current == nil then
		return Vector3.zero
	end
	return Vector3.new(math.sin(now * 0.12) * 2.4, 0, 0)
end

function Menu.Init(remote)
	net = remote
	Menu.Screens, Menu.Current, Menu.Busy = {}, nil, false
	local pg = player:WaitForChild("PlayerGui")
	for _, n in ipairs({ "DuelMenu", "DuelHud" }) do
		local old = pg:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	Menu.Chosen = player:GetAttribute("Fighter") or Menu.Chosen
	gui = Kit.make("ScreenGui", { Name = "DuelMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10 }, pg)
	FighterArt.Preload()

	local f, st = screen("Main", 1)
	local m = MainMenu.Build(Menu, st)
	m.Frame = f
	Menu.Screens.Main = m
	f, st = screen("Select", 0.35)
	local s = CharacterSelect.Build(Menu, st)
	s.Frame = f
	Menu.Screens.Select = s
	for name, build in pairs({ Settings = buildSettings, Credits = buildCredits, Waiting = buildWaiting }) do
		local fr, obj = build()
		obj.Frame = fr
		Menu.Screens[name] = obj
	end
	buildGame()
	Menu.Screens.Game = { Frame = Kit.make("Frame", { Name = "Game", BackgroundTransparency = 1, Visible = false }, gui) }

	wipeBars = {}
	for i = 1, 8 do
		table.insert(wipeBars, Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = i % 2 == 0 and C.Navy or C.Ink, Visible = false, ZIndex = 50, Position = UDim2.fromScale(-1, (i - 1) / 8), Size = UDim2.fromScale(1, 1 / 8 + 0.002) }, gui))
	end
	toast = Kit.text(gui, { Name = "Toast", Text = "", Visible = false, TextColor3 = C.Gold, BackgroundTransparency = 0.15, BackgroundColor3 = C.Ink, ZIndex = 40, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.5, 0.04) })

	net.OnClientEvent:Connect(function(msg, a)
		if msg == "Queued" then
			waitLine.Text = "In line: #" .. tostring(a)
			Menu.Go("Waiting")
		elseif msg == "Entered" then
			Menu.Go("Game")
		end
	end)
	UIS.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		if Menu.Current == "Game" then
			if io.KeyCode == Enum.KeyCode.M or io.KeyCode == Enum.KeyCode.ButtonStart then
				Menu.ToHome()
			end
			return
		end
		local sc = Menu.Screens[Menu.Current]
		if sc and sc.OnKey and not Menu.Busy then
			sc:OnKey(io.KeyCode)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		Kit.step(now)
		FighterArt.Step(now)
		local sc = Menu.Screens[Menu.Current]
		if sc and sc.Step then
			sc:Step(now)
		end
	end)
	Menu.Go("Main")
end

return Menu
]==],
["MenuFight"] = [==[--[[
	MENU FIGHT  (StarterPlayerScripts.Duels.MenuFight)
	The home screen's background bout: two fighters from the roster trade blows on the arena floor behind the
	menu, using their real animation frames (walk in, attack, block, dodge, hurt, a knockback finish, victory
	and defeat), with hit sparks and hit flashes. Every bout is a new random pair and a random winner; after
	you pick a fighter, the next bout stars them.

	local f = MenuFight.new(parent)    builds the scene (fighter labels "Fighter" (left) and "Rival" (right))
	f:Start(a, b)                       new bout (nil = random)
	f:Step(now)                         every frame
	f.A, f.B                            the fighters in the current bout (roster numbers)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local MenuFight = {}
MenuFight.__index = MenuFight

local H = 0.86 -- fighter height, share of the scene's height
local rng = Random.new()

-- the bout, written for the left fighter ("W") winning; mirrored when the right one wins.
-- each beat: seconds, then for W and L: animation, how far they move (share of the scene width, + = toward
-- the other fighter), and optionally Hit = seconds into the beat when a blow lands on them (they stand idle,
-- or keep their guard up, until then), Guard (it is blocked) and Arc (knocked into the air)
local IMPACT = 0.17 -- the attacker's impact frame, seconds into its attack
local BOUT = {
	{ 0.7, { "idle", 0 }, { "idle", 0 } },
	{ 0.9, { "walk", 0.16 }, { "walk", 0.16 } },
	{ 0.45, { "attack", 0 }, { "block", -0.02, Hit = IMPACT, Guard = true } },
	{ 0.45, { "dodge", -0.09 }, { "attack", 0.03 } },
	{ 0.5, { "walk", 0.08 }, { "idle", 0 } },
	{ 0.45, { "attack", 0.01 }, { "hurt", -0.04, Hit = IMPACT } },
	{ 0.45, { "block", -0.02, Hit = IMPACT, Guard = true }, { "attack", 0.02 } },
	{ 0.45, { "attack", 0.02 }, { "hurt", -0.04, Hit = IMPACT } },
	{ 0.75, { "idle", 0 }, { "knockback", -0.2, Hit = 0, Arc = 0.16 } },
	{ 1.8, { "victory", 0 }, { "defeat", 0 } },
}
local START = { 0.2, 0.8 } -- left / right starting x
local FADE = 0.35

local function frameOf(ch, anim, t)
	local def = ch.Anims[anim] or ch.Anims.idle
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	i = def.Loop and (i % n + 1) or math.min(i + 1, n)
	return def.Frames[i]
end

function MenuFight.new(parent)
	local self = setmetatable({}, MenuFight)
	self.Frame = Kit.make("Frame", { Name = "Bout", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	self.Labels = {}
	for i, name in ipairs({ "Fighter", "Rival" }) do
		-- a soft shadow under each fighter
		local sh = Kit.make("Frame", { Name = name .. "Shadow", BackgroundColor3 = DuelConfig.Ui.Ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.13, 0.022), ZIndex = 2 }, self.Frame)
		local img = Kit.make("ImageLabel", {
			Name = name,
			BackgroundTransparency = 1,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromScale(1, H),
			ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH),
			ZIndex = 3 + i,
		}, self.Frame)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = Sheet.FrameW / Sheet.FrameH }, img)
		self.Labels[i] = { Img = img, Shadow = sh }
	end
	self.Spark = Kit.make("Frame", { Name = "Spark", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Visible = false, ZIndex = 8 }, self.Frame)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, self.Spark)
	self:Start()
	return self
end

function MenuFight:Start(a, b)
	local n = #DuelConfig.Roster
	a = a or rng:NextInteger(1, n)
	if not b then
		b = rng:NextInteger(1, n - 1)
		if b >= a then
			b += 1
		end
	end
	self.A, self.B = a, b
	self.WinnerLeft = rng:NextNumber() < 0.5
	self.T0 = os.clock()
	self.Total = 0
	for _, beat in ipairs(BOUT) do
		self.Total += beat[1]
	end
	for i, n2 in ipairs({ a, b }) do
		local ch = Sheet.Fighters[n2]
		self.Labels[i].Ch = ch
		self.Labels[i].Img.Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
	end
	if self.OnStart then
		self.OnStart(a, b)
	end
end

-- where each fighter is and what they show at t seconds into the bout
function MenuFight:Pose(t)
	local x = { START[1], START[2] }
	local out = {}
	local start = 0
	for _, beat in ipairs(BOUT) do
		local dur = beat[1]
		for side = 1, 2 do
			-- side 1 = left fighter; the winner's lines go to the winner
			local winner = (side == 1) == self.WinnerLeft
			local line = winner and beat[2] or beat[3]
			local dir = side == 1 and 1 or -1 -- toward the other fighter
			local hit = line.Hit or 0
			local age = t - start
			local k = math.clamp((age - hit) / math.max(dur - hit, 1e-3), 0, 1)
			if t >= start then
				local current = t < start + dur
				if current then
					local anim, animAge = line[1], age - hit
					if age < hit then -- waiting for the blow: guard up, or standing
						anim, animAge = line.Guard and "block" or "idle", age
					end
					out[side] = { Anim = anim, Age = animAge, X = x[side] + line[2] * dir * k, K = k, Line = line, Face = dir, SinceHit = line.Hit and age - hit or nil }
				end
				x[side] += line[2] * dir * k
			end
		end
		start += dur
	end
	return out
end

function MenuFight:Step(now)
	local t = now - self.T0
	if t > self.Total + FADE then
		self:Start()
		t = 0
	end
	local pose = self:Pose(math.min(t, self.Total - 1e-3))
	local fade = math.clamp((t - self.Total) / FADE, 0, 1)
	local spark
	for side = 1, 2 do
		local L, p = self.Labels[side], pose[side]
		if p then
			local ch = L.Ch
			local f = frameOf(ch, p.Anim, p.Age)
			local i = ch.Start + f - 1 + (p.Face < 0 and ch.Count or 0)
			L.Img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
			local lift = p.Line.Arc and math.sin(math.min(p.K * 1.6, 1) * math.pi) * p.Line.Arc or 0
			L.Img.Position = UDim2.fromScale(p.X, 1 - lift)
			L.Img.ImageTransparency = fade
			L.Shadow.Position = UDim2.fromScale(p.X, 0.995)
			L.Shadow.BackgroundTransparency = 0.45 + 0.55 * math.max(fade, lift * 4)
			-- a hit: red flash (blue on a guard) and a spark where it lands, for the first instant
			local since = p.SinceHit
			if since and since >= 0 and since < 0.12 then
				L.Img.ImageColor3 = p.Line.Guard and Color3.fromRGB(170, 210, 255) or Color3.fromRGB(255, 110, 110)
				spark = { X = p.X + p.Face * 0.05, S = 0.07 * (1 - since / 0.12) + 0.02, Guard = p.Line.Guard }
			else
				L.Img.ImageColor3 = Color3.new(1, 1, 1)
			end
		end
	end
	self.Spark.Visible = spark ~= nil
	if spark then
		self.Spark.Position = UDim2.fromScale(spark.X, 1 - H * 0.55)
		self.Spark.Size = UDim2.fromScale(spark.S, spark.S)
		self.Spark.BackgroundColor3 = spark.Guard and Color3.fromRGB(150, 210, 255) or Color3.fromRGB(255, 236, 150)
		self.Spark.Rotation = 45 + now * 400 % 90
	end
end

return MenuFight
]==],
["UIKit"] = [==[--[[
	UI KIT  (StarterPlayerScripts.Duels.UIKit)   - the shared look of every duel screen (UIEffects)
	Hard-edged pixel panels (no rounded corners), the Press Start 2P pixel font, pixel icons drawn from small
	bitmaps (one Frame per pixel, so they stay razor sharp at any size), and a tiny animation runner.

	Kit.make(class, props, parent)          Kit.text(parent, props)      Kit.panel(parent, props)
	Kit.icon(parent, name, color, props)    names: Fight Select Train Gear Credits Arrow Lock Back
	Kit.anim(duration, fn(t), done)         t eases 0 -> 1 (out-cubic); returns a handle with :Cancel()
	Kit.step(now)                           the menu router calls this every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Kit = {}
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
	local t = Kit.make("TextLabel", { BackgroundTransparency = 1, TextColor3 = C.Paper, TextScaled = true, Font = Enum.Font.Arcade }, parent)
	if okFace and PIXEL then
		pcall(function()
			t.FontFace = PIXEL
		end)
	end
	for k, v in pairs(props) do
		t[k] = v
	end
	return t
end

-- a panel: flat dark fill, a 2-px hard border and a 1-px light line inside the top edge (pixel bevel)
function Kit.panel(parent, props)
	local f = Kit.make("Frame", { BackgroundColor3 = C.Coal, BackgroundTransparency = 0.08 }, parent)
	for k, v in pairs(props) do
		f[k] = v
	end
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2 }, f)
	Kit.make("Frame", { Name = "Bevel", BackgroundColor3 = C.Plum, Size = UDim2.new(1, -4, 0, 2), Position = UDim2.fromOffset(2, 2) }, f)
	return f
end

-- 7 x 7 pixel icons ("#" = filled)
Kit.Icons = {
	Fight = { ".###...", "#####..", "######.", "######.", ".#####.", "..###..", "..###.." },
	Select = { "##.##.#", "##.##.#", ".......", "##.##.#", "##.##.#", ".......", "##.##.#" },
	Train = { ".#####.", "#.....#", "#.###.#", "#.#.#.#", "#.###.#", "#.....#", ".#####." },
	Gear = { "..#.#..", ".#####.", "##...##", ".#...#.", "##...##", ".#####.", "..#.#.." },
	Credits = { "...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##" },
	Arrow = { "#......", "###....", "#####..", "#######", "#####..", "###....", "#......" },
	Lock = { "..###..", ".#...#.", ".#...#.", "#######", "###.###", "###.###", "#######" },
	Back = { "...#...", "..##...", ".######", "#######", ".######", "..##...", "...#..." },
}

function Kit.icon(parent, name, color, props)
	local bmp = Kit.Icons[name]
	local box = Kit.make("Frame", { Name = "Icon", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	for y, row in ipairs(bmp) do
		for x = 1, #row do
			if row:sub(x, x) == "#" then
				Kit.make("Frame", {
					Name = "Px",
					BackgroundColor3 = color,
					Position = UDim2.fromScale((x - 1) / 7, (y - 1) / 7),
					Size = UDim2.fromScale(1 / 7 + 0.002, 1 / 7 + 0.002),
				}, box)
			end
		end
	end
	return box
end

function Kit.tint(iconBox, color)
	for _, px in ipairs(iconBox:GetChildren()) do
		if px:IsA("Frame") then
			px.BackgroundColor3 = color
		end
	end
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

-- a cluster of square pixel particles rising around a fighter (aura). Returns an object with :Step and :SetColor
function Kit.aura(parent, color, count)
	local a = { Bits = {}, Color = color }
	local rng = Random.new(7)
	for i = 1, count or 18 do
		local b = Kit.make("Frame", { Name = "AuraPx", BackgroundColor3 = color, Size = UDim2.fromScale(0.018, 0.012), ZIndex = 2 }, parent)
		table.insert(a.Bits, { F = b, X = rng:NextNumber(0.15, 0.85), Speed = rng:NextNumber(0.08, 0.2), Phase = rng:NextNumber(0, 1), Wob = rng:NextNumber(0, 6) })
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
]==],
["UISound"] = [==[--[[
	UI SOUND  (StarterPlayerScripts.Duels.UISound)   - UISoundController
	Plays the interface blips (DuelConfig.Sfx: Hover, Move, Select, Confirm, Locked, Wipe, Back).
	Ids of 0 stay silent, so nothing breaks before the wavs from tools/ui_sfx.py are uploaded.
	UISound.Play(name)    UISound.Volume (0..1, the Settings screen changes it)
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local UISound = { Volume = 0.6, Last = nil }
local cache = {}

function UISound.Play(name)
	UISound.Last = name
	local id = tonumber(DuelConfig.Sfx[name]) or 0
	if id <= 0 or UISound.Volume <= 0 then
		return
	end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Ui" .. name
		s.SoundId = "rbxassetid://" .. id
		s.Parent = SoundService
		cache[name] = s
	end
	s.Volume = UISound.Volume
	s:Play()
end

return UISound
]==]
}
--!nocheck
-- Anime Duels smoke test: boots the duel server and a client in one mock world and checks Phase A:
-- the stage, fighter bodies and slots, the arena view, sprites, animation states, facing and input.
local E = loadstring(SRC_MOCK, "mock")()
local env = setmetatable({}, { __index = function(_, k)
	local v = E[k]
	if v ~= nil then
		return v
	end
	return _G[k]
end })
for k, v in pairs(E) do
	env[k] = v
end
local modules = {}
env.require = function(m)
	local rec = modules[m]
	if not rec then
		error("require of a non-module: " .. tostring(m))
	end
	if not rec.value then
		local f = assert(loadstring(rec.src, m.Name))
		setfenv(f, setmetatable({ script = m }, { __index = env, __newindex = env }))
		rec.value = f()
	end
	return rec.value
end
local function mount(parent, name, tbl)
	local f = E.__inst("Folder")
	f.Name = name
	f.Parent = parent
	local scripts = {}
	for n, src in pairs(tbl) do
		if n:find("%.") then
			scripts[n] = src
		else
			local m = E.__inst("ModuleScript")
			m.Name = n
			m.Parent = f
			modules[m] = { src = src }
		end
	end
	return f, scripts
end
local function run(folder, name, src, class)
	local s = E.__inst(class)
	s.Name = name
	s.Parent = folder
	local fn = assert(loadstring(src, name))
	setfenv(fn, setmetatable({ script = s }, { __index = env, __newindex = env }))
	local co = coroutine.create(fn)
	local ok, err = coroutine.resume(co)
	return ok, err
end

local FAILS = 0
local function check(cond, msg)
	print((cond and "PASS  " or "FAIL  ") .. msg)
	if not cond then
		FAILS += 1
	end
end
local function errors(tag)
	local errs = E.__shared.ERRORS
	print(string.format("---- %s: %d errors", tag, #errs))
	for _, e in ipairs(errs) do
		print("ERR", e:sub(1, 700))
	end
	if #errs > 0 then
		FAILS += 1
	end
	table.clear(errs)
end

local RS = E.__service("ReplicatedStorage")
mount(RS, "Duels", DUEL_SHARED)
local DuelConfig = env.require(RS.Duels.DuelConfig)
local Motion = env.require(RS.Duels.Motion)
local Sheet = env.require(RS.Duels.DuelSheet)

-- template parts a fresh Baseplate place has
local bp = E.__inst("Part")
bp.Name = "Baseplate"
bp.Parent = E.workspace

-- SERVER
local sss = E.__service("ServerScriptService")
local sfolder, sscripts = mount(sss, "Duels", DUEL_SERVER)
local ok, err = run(sfolder, "Main", sscripts["Main.server"], "Script")
check(ok, "server script loads" .. (ok and "" or ": " .. tostring(err)))
E.__STEP(0.5)
errors("server boot")
local arena = E.workspace:FindFirstChild("DuelArena")
check(arena and arena:FindFirstChild("Floor") and arena:FindFirstChild("WallL") and arena:FindFirstChild("WallR"), "stage colliders built")
check(arena and math.abs(arena.Floor.Position.Y + arena.Floor.Size.Y / 2 - DuelConfig.Arena.FloorY) < 1e-6, "floor top is at FloorY")
local wallFace = arena.WallR.Position.X - arena.WallR.Size.X / 2
check(math.abs(wallFace - (DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "right wall stops a fighter centre at HalfWidth")
check(E.workspace:FindFirstChild("Baseplate") == nil, "template baseplate removed")
check(E.workspace.Gravity == DuelConfig.Move.Gravity, "duel gravity set")
check(E.__service("Players").CharacterAutoLoads == false, "Roblox avatars are not spawned")

local Players = E.__service("Players")
local function addPlayer(name, id)
	local p = E.__inst("Player")
	p.Name = name
	p.DisplayName = name
	p.UserId = id
	local pg = E.__inst("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = p
	local ps = E.__inst("PlayerScripts")
	ps.Name = "PlayerScripts"
	ps.Parent = p
	p.Parent = Players
	table.insert(E.__players, p)
	Players.PlayerAdded:Fire(p)
	E.__STEP(0.2)
	return p
end
local p1 = addPlayer("Kai", 1)
local p2 = addPlayer("Ren", 2)
local p3 = addPlayer("Watcher", 3)
check(p1:GetAttribute("Slot") == 0 and p2:GetAttribute("Slot") == 0 and p1.Character == nil, "players arrive on the home screen with no body")
local Net = RS.Duels:FindFirstChild("Net")
check(Net and Net:IsA("RemoteEvent"), "duel remote made by the server")
local function send(p, ...)
	Net.OnServerEvent:Fire(p, ...)
	E.__STEP(0.1)
end
send(p1, "Pick", 99)
send(p1, "Pick", "1")
send(p1, "Pick", 1.5)
send(p1, "Pick", 0)
send(p1, "Nonsense", 1)
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "bad picks are refused")
send(p1, "Pick", 1)
send(p2, "Pick", 4)
send(p3, "Pick", 3)
check(p1:GetAttribute("Slot") == 1 and p2:GetAttribute("Slot") == 2 and p3:GetAttribute("Slot") == 0, "two fighters take slots 1 and 2, the third queues")
local c1, c2 = p1.Character, p2.Character
check(c1 and c1:GetAttribute("FighterId") == 1 and c2:GetAttribute("FighterId") == 4, "bodies carry the picked fighter")
check(p3.Character == nil and p3:GetAttribute("Fighter") == 3, "the queued player has no body yet but keeps their pick")
check(c1 and c1:GetAttribute("Fighter") and c1.PrimaryPart and c1:FindFirstChildOfClass("Humanoid"), "fighter body has a root and a Humanoid")
local r1 = c1.HumanoidRootPart
check(math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6 and r1.Position.Z == 0, "slot 1 spawns on its mark on the 2D plane")
check(math.abs(r1.Position.Y - DuelConfig.RootHeight()) < 1e-6, "feet start on the floor")
local hum = c1.Humanoid
check(hum.AutoRotate == false and hum.WalkSpeed == DuelConfig.Move.WalkSpeed and math.abs(hum.JumpPower - DuelConfig.JumpPower()) < 1e-6, "humanoid tuned for the duel")
check(math.abs(DuelConfig.JumpPower() ^ 2 / (2 * DuelConfig.Move.Gravity) - DuelConfig.Move.JumpHeight) < 1e-6, "jump power reaches JumpHeight")
check(r1.CollisionGroup == "Fighters", "fighters pass through each other")
check(c1:GetAttribute("Face") == 1 and c2:GetAttribute("Face") == -1, "starting facing")
-- the server pulls a body that drifted off the plane, out of the walls or below the stage back
r1.CFrame = E.CFrame.new(40, 3, 2)
E.__STEP(0.1)
check(r1.Position.Z == 0 and r1.Position.X <= DuelConfig.Arena.HalfWidth, "server keeps the body on the plane and inside the walls")
r1.CFrame = E.CFrame.new(0, -50, 0)
E.__STEP(0.1)
check(math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6 and r1.Position.Y > 0, "fell out: back on the spawn")
-- picking again while in swaps the fighter in place; picks are rate limited
E.__STEP(0.5)
send(p1, "Pick", 2)
check(p1:GetAttribute("Slot") == 1 and p1.Character:GetAttribute("FighterId") == 2, "re-pick swaps fighter, same slot")
send(p1, "Pick", 5)
check(p1.Character:GetAttribute("FighterId") == 2, "picks too fast are ignored")
E.__STEP(0.5)
send(p1, "Pick", 1)
c1 = p1.Character
r1 = c1.HumanoidRootPart
-- a fighter leaves: the queued player steps in as the fighter they picked
Players.PlayerRemoving:Fire(p2)
E.__STEP(0.2)
check(p3:GetAttribute("Slot") == 2 and p3.Character ~= nil and p3.Character:GetAttribute("FighterId") == 3, "queued player takes the free slot")
errors("server")

-- MOTION RULES
local s = Motion.State(nil, true, 0, 0, 0)
check(s.Name == "idle", "standing still = idle")
s = Motion.State(s, true, 5, 0, 0.1)
check(s.Name == "walk", "moving = walk")
s = Motion.State(s, false, 5, 20, 0.2)
check(s.Name == "jump", "rising = jump")
s = Motion.State(s, false, 5, -1, 0.3)
check(s.Name == "jump", "jump pose held through the apex")
s = Motion.State(s, false, 5, -10, 0.4)
check(s.Name == "fall", "dropping = fall")
s = Motion.State(s, true, 0, 0, 0.5)
check(s.Name == "land", "touching down = land")
check(Motion.State(s, true, 0, 0, 0.55).Name == "land", "land holds for LandTime")
check(Motion.State(s, true, 0, 0, 0.5 + DuelConfig.LandTime + 0.01).Name == "idle", "then idle")
check(Motion.Facing(0, -5, 4, 1) == -1, "moving away from the opponent: faces the way it moves")
check(Motion.Facing(0, 0, 4, -1) == 1, "standing still: turns to the opponent")
check(Motion.Facing(0, -5, nil, 1) == -1, "alone: faces the way it moves")
check(Motion.Facing(0, 0, nil, -1) == -1, "alone and still: keeps facing")
check(Motion.Grounded(0.05, 0) and not Motion.Grounded(1, 0) and not Motion.Grounded(0, 10), "grounded test")

-- CLIENT (as player 1)
E.__shared.CLIENT_PLAYER = p1
Players.LocalPlayer = p1
local cam = E.workspace.CurrentCamera
cam.ViewportSize = E.Vector2.new(1920, 1080)
local cfolder, cscripts = mount(p1.PlayerScripts, "Duels", DUEL_CLIENT)
ok, err = run(cfolder, "Main", cscripts["Main.client"], "LocalScript")
check(ok, "client script loads" .. (ok and "" or ": " .. tostring(err)))
E.__STEP(0.5)
errors("client boot")
local view = E.workspace:FindFirstChild("ArenaView")
check(view and view:FindFirstChild("Sky") and view:FindFirstChild("Shrine") and view:FindFirstChild("Platform"), "arena drawn as three layers")
for _, n in ipairs({ "Sky", "Shrine", "Platform" }) do
	local part = view[n]
	local gui = part:FindFirstChild("Canvas")
	local wpx = part.Size.X * gui.PixelsPerStud
	check(math.abs(wpx - DuelConfig.Arena.Sky[3]) < 1e-3, n .. ": one GUI pixel per art pixel (" .. wpx .. ")")
	check(part.Position.Z < 0, n .. " sits behind the fighters")
end
check(view.Sky.Position.Z < view.Shrine.Position.Z and view.Shrine.Position.Z < view.Platform.Position.Z, "layers ordered sky, shrine, platform")
-- the platform's feet row lands on y = 0 on screen: project it through the camera
local CameraRig = env.require(cfolder.CameraRig)
local v = CameraRig.View()
local plat = view.Platform
local k = (v.Distance - plat.Position.Z) / v.Distance
local rowY = plat.Position.Y + plat.Size.Y / 2 - DuelConfig.Arena.FeetRow * DuelConfig.Pixel * k
local onScreen = v.CenterY + (rowY - v.CenterY) / k
check(math.abs(onScreen - DuelConfig.Arena.FloorY) < 1e-6, "platform's feet row appears exactly at the floor height")
check(cam.CameraType == E.Enum.CameraType.Scriptable and cam.FieldOfView == DuelConfig.Camera.FieldOfView, "fixed side camera")
local halfW = v.Height / 2 * (1920 / 1080)
check(halfW >= DuelConfig.Arena.HalfWidth + 1, "whole stage visible at 16:9")
cam.ViewportSize = E.Vector2.new(1024, 768)
local v43 = CameraRig.View()
check(v43.Height / 2 * (1024 / 768) >= DuelConfig.Arena.HalfWidth + 1, "whole stage visible at 4:3")
cam.ViewportSize = E.Vector2.new(1920, 1080)
E.__STEP(0.1)
errors("arena view")

-- sprites
local spr = r1:FindFirstChild("Sprite")
check(spr and spr:IsA("BillboardGui") and spr.LightInfluence == 0, "fighter 1 drawn as a sprite billboard")
local img = spr and spr:FindFirstChild("Frame")
check(img and img.ResampleMode == E.Enum.ResamplerMode.Pixelated, "pixelated sprite")
local ch = Sheet.Fighters[c1:GetAttribute("FighterId")]
check(img.Image == "rbxassetid://" .. DuelConfig.Art.Sheets[ch.Sheet], "fighter 1 uses its fighter's sheet")
local ch2 = Sheet.Fighters[p3.Character:GetAttribute("FighterId")]
check(ch ~= ch2, "the two sides play their own picks")
check(#DuelConfig.Roster == #Sheet.Fighters, "a roster entry for every drawn fighter")
for n, f in ipairs(Sheet.Fighters) do
	check(f.Show and f.Show.Head.X >= 0 and f.Show.Head.X + f.Show.Head.Size <= Sheet.Showcase.W and f.Show.Start + Sheet.Showcase.Frames <= Sheet.Showcase.Cols * math.floor(1024 / Sheet.Showcase.H), "fighter " .. n .. " has detailed showcase art")
	check(f.Head and f.Head.X >= 0 and f.Head.Y >= 0 and f.Head.X + f.Head.Size <= Sheet.FrameW, "fighter " .. n .. " has a portrait square")
	for _, a in ipairs({ "idle", "walk", "walkback", "jump", "fall", "land", "attack", "block", "dodge", "hurt", "knockback", "victory", "defeat" }) do
		check(f.Anims[a] ~= nil and #f.Anims[a].Frames > 0, "fighter " .. n .. " has " .. a)
	end
	check(f.Start + 2 * f.Count <= Sheet.Cols * math.floor(1024 / Sheet.FrameH), "fighter " .. n .. " fits its sheet")
	check(f.Sheet <= #DuelConfig.Art.Sheets, "fighter " .. n .. " has an asset id slot for its sheet")
	check(f.Anims.attack.Impact ~= nil and f.Anims.attack.Impact <= #f.Anims.attack.Frames, "fighter " .. n .. " marks the attack's impact frame")
end
local r3 = p3.Character.HumanoidRootPart
check(r3:FindFirstChild("Sprite") ~= nil, "opponent drawn too")
-- feet: sprite centre minus the foot offset = floor
local P = DuelConfig.Pixel
local feet = r1.Position.Y + spr.StudsOffsetWorldSpace.Y - (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P
check(math.abs(feet - DuelConfig.Arena.FloorY) < 1e-6, "sprite feet on the floor (" .. feet .. ")")
local sx = r1.Position.X + spr.StudsOffsetWorldSpace.X
check(math.abs(sx / P - math.floor(sx / P + 0.5)) < 1e-6, "sprite snapped to the art-pixel grid")
-- facing: slot 1 is left of the opponent -> faces right -> unmirrored frames
local function frameIndex(im)
	local o = im.ImageRectOffset
	return o.Y / Sheet.FrameH * Sheet.Cols + o.X / Sheet.FrameW
end
local i1 = frameIndex(img)
check(i1 >= ch.Start and i1 < ch.Start + ch.Count, "left fighter faces right (frame " .. i1 .. ")")
local i3 = frameIndex(r3.Sprite.Frame)
check(i3 >= ch2.Start + ch2.Count and i3 < ch2.Start + 2 * ch2.Count, "right fighter faces left, mirrored (frame " .. i3 .. ")")
-- walking: velocity drives the walk cycle; stepping back plays it in reverse
r1.AssemblyLinearVelocity = E.Vector3.new(12, 0, 0)
E.__STEP(0.2)
local FighterView = env.require(cfolder.FighterView)
local walkDef = ch.Anims.walk
check(table.find(walkDef.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "moving plays the walk cycle")
check(FighterView.FrameAt(walkDef, 0, true) == walkDef.Frames[#walkDef.Frames] and FighterView.FrameAt(walkDef, 0, false) == walkDef.Frames[1], "FrameAt can play a cycle in reverse")
r1.AssemblyLinearVelocity = E.Vector3.new(-12, 0, 0)
E.__STEP(0.2)
local ib = frameIndex(img)
check(ib >= ch.Start + ch.Count and table.find(ch.Anims.walk.Frames, ib - ch.Start - ch.Count + 1) ~= nil, "walking left: walks facing left (mirrored walk)")
r1.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
r1.CFrame = E.CFrame.new(r1.Position.X, DuelConfig.RootHeight() + 3, 0)
r1.AssemblyLinearVelocity = E.Vector3.new(0, 20, 0)
E.__STEP(0.1)
local jf = frameIndex(img) - ch.Start + 1
check(table.find(ch.Anims.jump.Frames, jf) ~= nil, "in the air rising: jump frames (" .. jf .. ")")
check(math.abs(r1.Position.Y + spr.StudsOffsetWorldSpace.Y - (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P - (r1.Position.Y - DuelConfig.RootHeight())) < 0.051, "airborne sprite follows the body")
r1.AssemblyLinearVelocity = E.Vector3.new(0, -20, 0)
E.__STEP(0.1)
check(table.find(ch.Anims.fall.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "dropping: fall frames")
r1.CFrame = E.CFrame.new(r1.Position.X, DuelConfig.RootHeight(), 0)
r1.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
E.__STEP(1 / 30)
check(table.find(ch.Anims.land.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "touch down: landing squat")
E.__STEP(0.3)
check(table.find(ch.Anims.idle.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "then back to idle")
errors("sprites")

-- input
local Input = env.require(cfolder.Input)
Input.Press("Right")
check(Input.Move() == 1, "D / Right moves right")
Input.Press("Left")
check(Input.Move() == 0, "both held cancels")
Input.Release("Right")
check(Input.Move() == -1, "A / Left moves left")
Input.Release("Left")
Input.Press("Jump")
check(Input.TakeJump(0.12) == true and Input.TakeJump(0.12) == false, "a jump press is used once")
Input.Release("Jump")
-- the client pulls its own body back onto the plane every frame
r1.CFrame = E.CFrame.new(1, DuelConfig.RootHeight(), 0.7)
E.__STEP(1 / 30)
check(r1.Position.Z == 0, "client keeps its body on the 2D plane")
errors("input")

-- MENUS
local Menu = env.require(cfolder.Menu)
local UISound = env.require(cfolder.UISound)
local gui = p1.PlayerGui:FindFirstChild("DuelMenu")
local hud = p1.PlayerGui:FindFirstChild("DuelHud")
check(gui ~= nil and hud ~= nil, "menu and hud guis built")
check(hud.IgnoreGuiInset == false, "in-game HUD stays below Roblox's top bar")
local mb = hud:FindFirstChild("Btn_MENU")
check(mb and mb.AnchorPoint.X == 1 and mb.Position.X.Scale == 1, "MENU button sits at the top right")
local main = gui.Main
local function click(b)
	b.Activated:Fire()
	E.__STEP(0.05)
end
local function settle()
	E.__STEP(0.6)
end
check(main.Visible and Menu.Current == "Main", "starts on the main menu")
local ms = main.Stage
check(ms.Logo.Title.Text == "DUELS" and ms.Logo:FindFirstChild("Slash0") ~= nil, "pixel logo with slash accent")
local shine0 = ms.Logo.Title.Shine.Offset
E.__STEP(0.3)
check(ms.Logo.Title.Shine.Offset ~= shine0, "logo shine sweeps")
for _, id in ipairs({ "Fight", "Select", "Train", "Settings", "Credits" }) do
	check(ms.Nav:FindFirstChild("Opt_" .. id) ~= nil, "main menu option " .. id)
end
check(#ms.Nav.Opt_Fight.Body.Icon:GetChildren() > 10, "options have pixel icons")
local mm = Menu.Screens.Main
check(mm.Cursor == 1 and ms.Nav.Opt_Fight.Arrow.Visible, "FIGHT highlighted first")
mm:OnKey(E.Enum.KeyCode.S)
E.__STEP(0.2)
check(mm.Cursor == 2 and ms.Nav.Opt_Select.Arrow.Visible and not ms.Nav.Opt_Fight.Arrow.Visible, "down moves the highlight")
check(UISound.Last == "Hover", "hover blip")
check(ms.Nav.Opt_Select.Body.Position.X.Scale > 0.1, "highlighted option slides right")
local cam0 = E.workspace.CurrentCamera.CFrame.Position.X
E.__STEP(1)
check(E.workspace.CurrentCamera.CFrame.Position.X ~= cam0, "menu camera pans for parallax")
local fo = ms.Showcase.Bout.Fighter.ImageRectOffset
E.__STEP(0.3)
check(ms.Showcase.Bout.Fighter.ImageRectOffset ~= fo, "menu fighter animates")
check(ms.Showcase.Bout.Fighter.ResampleMode == E.Enum.ResamplerMode.Pixelated, "nearest-neighbour scaling")
local bout = Menu.Screens.Main.Bout
check(ms.Showcase.Bout:FindFirstChild("Rival") ~= nil and bout.A ~= bout.B, "home screen bout: two different fighters")
check(ms.Showcase.Plate.PlateName.Text == DuelConfig.Roster[bout.A].Name .. "   VS   " .. DuelConfig.Roster[bout.B].Name, "plate names the bout")
local sawAttack, sawHurt, sawKo = false, false, false
for k = 0, 80 do
	local pose = bout:Pose(k * 0.1)
	for side = 1, 2 do
		local p = pose[side]
		if p then
			sawAttack = sawAttack or p.Anim == "attack"
			sawHurt = sawHurt or p.Anim == "hurt"
			sawKo = sawKo or p.Anim == "defeat"
		end
	end
end
check(sawAttack and sawHurt and sawKo, "the bout has attacks, hits and a knockout")
local p0 = bout:Pose(0)
local pMid = bout:Pose(1.5)
check(p0[1].X < pMid[1].X and p0[2].X > pMid[2].X, "they walk in toward each other")
local a0, b0 = bout.A, bout.B
local tries = 0
repeat
	E.__STEP(bout.Total + 0.5)
	tries += 1
until bout.A ~= a0 or bout.B ~= b0 or tries > 5
check(bout.A ~= a0 or bout.B ~= b0, "a new pair steps in after the bout")
-- training: pick a fighter first
click(ms.Nav.Opt_Train)
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "train", "TRAINING opens character select to pick a fighter")
Menu.Go("Main")
settle()
-- settings and credits, through the wipe
click(ms.Nav.Opt_Settings)
settle()
check(gui.Settings.Visible and not main.Visible, "SETTINGS opens")
click(gui.Settings.Stage.Box.Btn_Sfx)
check(UISound.Volume == 0, "sound level cycles (HIGH -> OFF)")
click(gui.Settings.Stage.Box.Btn_Sfx)
settle()
click(gui.Settings.Stage.Box.Btn_BACK)
settle()
click(ms.Nav.Opt_Credits)
settle()
check(gui.Credits.Visible, "CREDITS opens")
Menu.Screens.Credits:OnKey(E.Enum.KeyCode.Escape)
settle()
check(main.Visible, "Esc returns to the main menu")
-- character select
click(ms.Nav.Opt_Select)
settle()
local sel = Menu.Screens.Select
local ss = gui.Select.Stage
check(gui.Select.Visible and Menu.Current == "Select", "CHARACTER SELECT opens")
check(#ss.Grid:GetChildren() == DuelConfig.RosterSlots and DuelConfig.RosterSlots == 18 and DuelConfig.RosterCols == 6, "6 x 3 roster grid")
check(#DuelConfig.Roster == 17, "17 drawn fighters")
check(ss.Grid.Tile18:FindFirstChild("Lock") ~= nil and ss.Grid.Tile17:FindFirstChild("Face") ~= nil, "drawn fighters have faces, the empty slot a lock")
check(ss.Grid.Tile1.Face.ImageRectSize.X == (DuelConfig.Art.Showcase > 0 and Sheet.Fighters[1].Show.Head.Size or Sheet.Fighters[1].Head.Size), "roster portraits crop the head")
check(sel.Cursor == Menu.Chosen and ss.Info.NameClip.FighterName.Text == DuelConfig.Roster[Menu.Chosen].Name, "cursor starts on the chosen fighter")
sel:OnKey(E.Enum.KeyCode.Right)
E.__STEP(0.05)
check(sel.Cursor == 2 and ss.Grid.Tile2.P1.Visible and not ss.Grid.Tile1.P1.Visible, "right moves the P1 marker")
check(ss.Showcase.Ghost.Visible, "old fighter slides out as the new one enters")
E.__STEP(0.4)
check(not ss.Showcase.Ghost.Visible and ss.Showcase.Fighter.ImageTransparency == 0, "transition finishes quickly")
check(ss.Info.NameClip.FighterName.Text == DuelConfig.Roster[2].Name and ss.Info.FighterStyle.Text == DuelConfig.Roster[2].Style, "info panel follows the cursor")
check(ss.Info.NameClip.Size.X.Scale > 0.8, "name wipes into view")
check(ss.Showcase.BigName.Text == DuelConfig.Roster[2].Name and ss.Band.BackgroundColor3 == DuelConfig.Roster[2].Accent, "stage takes the fighter's name and colour")
check(ss.Info.ValueATTACK.Text == DuelConfig.Combat.Attack.Damage .. " DMG" and ss.Info:FindFirstChild("StatsNote") == nil, "info panel shows the real move numbers")
check(ss.Grid.Tile2.UIScale.Scale > 1.05 and ss.Grid.Tile1.UIScale.Scale < 1.01, "the highlighted tile pops forward")
check(ss.Header.Mode.Text == "CHOOSE YOUR MAIN", "header says what you are picking for")
sel:OnKey(E.Enum.KeyCode.Down)
E.__STEP(0.05)
check(sel.Cursor == 8, "down moves a row (6 columns)")
sel:OnKey(E.Enum.KeyCode.Down)
for _ = 1, 4 do
	sel:OnKey(E.Enum.KeyCode.Right)
end
E.__STEP(0.3)
check(sel.Cursor == 18 and ss.Showcase.LockBig.Visible and not ss.Showcase.Fighter.Visible, "locked slot shows a lock, not a fake fighter")
sel:Confirm()
check(UISound.Last == "Locked" and not sel.Locked, "locked slot cannot be picked")
sel:OnKey(E.Enum.KeyCode.Down) -- wraps to the top row
sel:OnKey(E.Enum.KeyCode.Right) -- wraps to the first column
sel:OnKey(E.Enum.KeyCode.Right)
E.__STEP(0.3)
check(sel.Cursor == 2, "rows and columns wrap; back on a fighter")
local bo = ss.Showcase.Fighter.ImageRectOffset
E.__STEP(0.3)
check(ss.Showcase.Fighter.ImageRectOffset ~= bo, "big fighter idles")
-- touch: first tap previews, second confirms
click(ss.Grid.Tile4)
check(sel.Cursor == 4 and not sel.Locked, "tap previews a fighter")
click(ss.Grid.Tile4)
check(sel.Locked and ss.Showcase.Ready.Visible and UISound.Last == "Confirm", "second tap confirms: READY!")
E.__STEP(1.6)
check(Menu.Current == "Main" and Menu.Chosen == 4, "CHARACTER SELECT returns to the menu with the fighter chosen")
check(ms.Showcase.Plate.PlateName.Text:find(DuelConfig.Roster[4].Name) ~= nil, "menu shows the chosen fighter")
-- FIGHT: leave the arena first, then pick through FIGHT
Menu.ToHome()
settle()
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "leaving the arena despawns")
click(ms.Nav.Opt_Fight)
settle()
check(Menu.Current == "Select" and sel.Intent == "fight", "FIGHT goes through character select")
sel:OnKey(E.Enum.KeyCode.Return)
E.__STEP(1.6)
check(p1:GetAttribute("Slot") == 1 and p1.Character and p1.Character:GetAttribute("FighterId") == 4, "FIGHT puts you in as the chosen fighter")
check(Menu.Current == "Game" and hud.Enabled and not gui.Enabled, "in the arena: only the HUD shows")
check(Menu.CameraOffset(10) == E.Vector3.zero, "no camera pan in a fight")
click(mb)
settle()
check(Menu.Current == "Main" and p1:GetAttribute("Slot") == 0, "MENU button leaves the arena")
-- queue
Net:FireClient(p1, "Queued", 2)
settle()
check(gui.Waiting.Visible and gui.Waiting.Stage.Box.Line.Text:find("#2") ~= nil, "arena full: waiting panel")
click(gui.Waiting.Stage.Box.Btn_CANCEL)
settle()
check(gui.Select.Visible, "CANCEL goes back to select")
errors("menus")

-- COMBAT (phase B)
Players.PlayerRemoving:Fire(p3) -- free slot 2
E.__STEP(0.6)
send(p1, "Train", 2)
c1 = p1.Character
local partnerModel
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		partnerModel = m
	end
end
check(p1:GetAttribute("Slot") == 1 and partnerModel ~= nil and partnerModel:GetAttribute("Slot") == 2, "TRAINING: you in slot 1, a CPU partner in slot 2")
check(partnerModel and partnerModel:GetAttribute("FighterId") ~= 2 and partnerModel:GetAttribute("Health") == DuelConfig.Combat.MaxHealth, "partner is another fighter at full health")
E.__STEP(1.5)
check(math.abs(partnerModel.HumanoidRootPart.Position.X - DuelConfig.Arena.Spawns[2]) > 0 or partnerModel:GetAttribute("Action") ~= nil, "partner is alive (moves / acts)")
local p4 = addPlayer("Mika", 4)
send(p4, "Pick", 6)
check(p4:GetAttribute("Slot") == 2 and partnerModel.Parent == nil, "a real player takes the partner's place")
local c4 = p4.Character
r1, c1 = p1.Character.HumanoidRootPart, p1.Character
local r4 = c4.HumanoidRootPart
local function placeAt(r, x)
	r.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
	r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
end
local CB = DuelConfig.Combat
local function settleCombat()
	E.__STEP(DuelConfig.AttackTime() + 0.1)
end
placeAt(r1, 0)
placeAt(r4, 2)
check(c1:GetAttribute("Health") == CB.MaxHealth and c4:GetAttribute("Health") == CB.MaxHealth, "both start at full health")
-- bad requests do nothing
send(p1, "Attack", "1")
send(p1, "Attack", 2)
send(p1, "Dodge", 0)
send(p1, "Block", "yes")
check((c1:GetAttribute("Action") or "") == "", "bad combat requests are refused")
send(p3, "Attack", 1)
check(c4:GetAttribute("Health") == CB.MaxHealth, "a player without a body cannot attack")
-- a hit
send(p1, "Attack", 1)
local at1 = c1:GetAttribute("ActionAt")
check(c1:GetAttribute("Action") == "attack" and c1:GetAttribute("Face") == 1, "attack starts, pointing right")
send(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") == at1, "no second attack mid-swing")
E.__STEP(0.1)
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "the hit lands at the impact frame: " .. tostring(c4:GetAttribute("Health")))
check(c4:GetAttribute("Action") == "hurt" and c4:GetAttribute("Face") == -1 and c4:GetAttribute("HitAt") ~= nil, "victim is hurt, turned toward the hit")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "hurt", "a hurt fighter cannot attack (hit stun)")
settleCombat()
check((c1:GetAttribute("Action") or "") == "" and (c4:GetAttribute("Action") or "") == "", "actions clear when they end")
-- out of reach / wrong way
placeAt(r4, 2 + CB.Attack.Reach + 1)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "out of reach: a whiff")
placeAt(r4, -2)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "swinging the other way misses")
-- block
placeAt(r4, 2)
send(p4, "Block", true)
check(c4:GetAttribute("Action") == "block" and c4:GetAttribute("Face") == -1, "block raises the guard toward the opponent")
local hp = c4:GetAttribute("Health")
send(p1, "Attack", 1)
E.__STEP(0.1)
local chip = math.max(1, math.floor(CB.Attack.Damage * CB.Block.Chip + 0.5))
check(c4:GetAttribute("Health") == hp - chip and c4:GetAttribute("Action") == "block" and c4:GetAttribute("BlockedAt") ~= nil, "blocked: only chip damage, guard holds")
settleCombat()
send(p4, "Block", false)
check((c4:GetAttribute("Action") or "") == "", "letting go drops the guard")
-- dodge through an attack
hp = c4:GetAttribute("Health")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
Net.OnServerEvent:Fire(p1, "Attack", 1)
local dodgeAt = c4:GetAttribute("ActionAt")
check(c4:GetAttribute("Action") == "dodge" and c4:GetAttribute("ActionDir") == 1, "dodge starts")
E.__STEP(CB.Attack.Startup + 0.05)
check(c4:GetAttribute("Health") == hp, "attacks pass through a dodge")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
check(c4:GetAttribute("ActionAt") == dodgeAt, "dodge has a cooldown")
settleCombat()
E.__STEP(CB.Dodge.Cooldown)
-- KO and reset
placeAt(r4, 2)
c4:SetAttribute("Health", 5)
send(p1, "Attack", 1)
E.__STEP(0.1)
check(c4:GetAttribute("Health") == 0 and c4:GetAttribute("Action") == "ko", "the last hit is a K.O.")
check(hud.KO.Visible, "K.O. banner")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "ko", "a KO'd fighter cannot act")
E.__STEP(CB.VictoryDelay + 0.1)
check(c1:GetAttribute("Action") == "victory", "the winner celebrates")
E.__STEP(CB.KoTime)
check(c4:GetAttribute("Health") == CB.MaxHealth and c1:GetAttribute("Health") == CB.MaxHealth and (c4:GetAttribute("Action") or "") == "", "both are set back up after the KO")
check(math.abs(r4.Position.X - DuelConfig.Arena.Spawns[2]) < 1e-6 and math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6, "back on their marks")
errors("combat server")

-- combat on the client: our keys, our sprite, the HUD
Menu.Go("Game")
E.__STEP(0.1)
placeAt(r1, 0)
placeAt(r4, 2)
E.__STEP(0.2)
Input.Press("Attack")
E.__STEP(1 / 60)
Input.Release("Attack")
check(c1:GetAttribute("Action") == "attack", "J attacks (shown at once)")
E.__STEP(1 / 60)
local FighterView = env.require(cfolder.FighterView)
img = r1.Sprite.Frame
local function myFrame()
	local i = frameIndex(img)
	local ch1 = Sheet.Fighters[c1:GetAttribute("FighterId")]
	if i >= ch1.Start + ch1.Count then
		i -= ch1.Count
	end
	return i - ch1.Start + 1, ch1
end
local fr, ch1 = myFrame()
check(table.find(ch1.Anims.attack.Frames, fr) ~= nil, "attack animation plays (frame " .. fr .. ")")
check(FighterView.AttackFrame(ch1.Anims.attack, CB.Attack.Startup + 0.01) == ch1.Anims.attack.Frames[ch1.Anims.attack.Impact], "the impact frame shows exactly when the hit is tested")
E.__STEP(0.15)
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "the client's attack reaches the server and hits")
E.__STEP(1 / 60)
check(hud.Health2.Bar.Fill.Size.X.Scale < 1, "opponent's health bar drops")
check(hud.Health1.FighterName.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Name, "health bars carry the fighters' names")
settleCombat()
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic -- standing on the floor (the guard is a ground move)
Input.Press("Block")
E.__STEP(1 / 60)
check(c1:GetAttribute("Action") == "block", "K holds the guard")
Input.Release("Block")
E.__STEP(1 / 60)
check((c1:GetAttribute("Action") or "") == "", "releasing K drops it")
E.__STEP(0.2)
Input.Press("Dodge")
E.__STEP(1 / 60)
Input.Release("Dodge")
check(c1:GetAttribute("Action") == "dodge" and c1:GetAttribute("ActionDir") == -1, "L dodges back (away from the way you face)")
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X < -1, "the dodge dashes the body")
settleCombat()
Net:FireClient(p1, "Knock", 9, 0, 0.3)
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X > 1, "server knockback moves our own body")
errors("combat client")

print(FAILS == 0 and "DUELS: ALL CHECKS PASSED" or ("DUELS: " .. FAILS .. " CHECK(S) FAILED"))
