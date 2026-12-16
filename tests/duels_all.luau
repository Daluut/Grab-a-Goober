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

-- Asset ids. Upload assets/duels/arena.png and paste its id into Arena.
-- Sheets: assets/duels/fighters_1.png and fighters_2.png (the user's six fighters, animated by
-- tools/duel_fighters.py), indexed by DuelSheet's Sheet number.
DuelConfig.Art = {
	Arena = 137449630362939,
	Sheets = { 112510411823555, 135143431231412 },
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

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- studs visible top to bottom (243 art pixels: classic 16-bit height)
	FieldOfView = 30,
	FloorAt = 0.22,
}

-- the six fighters, in DuelSheet.Fighters order (the user's drawings). Name and a one-line look for the
-- select screen; Accent tints their name plate and portrait frame. Every fighter moves the same for now.
DuelConfig.Roster = {
	{ Name = "SORU", Tag = "White storm, red headband", Accent = Color3.fromRGB(214, 58, 70) },
	{ Name = "AMANE", Tag = "Long black hair, gold sash", Accent = Color3.fromRGB(236, 186, 58) },
	{ Name = "HOKU", Tag = "Wild flame hair, blue gi", Accent = Color3.fromRGB(236, 110, 40) },
	{ Name = "MIRA", Tag = "Pink ponytail, teal sash", Accent = Color3.fromRGB(236, 120, 180) },
	{ Name = "TOMA", Tag = "Black spikes, orange gi", Accent = Color3.fromRGB(240, 140, 50) },
	{ Name = "ZURI", Tag = "Golden bun, red headband", Accent = Color3.fromRGB(70, 190, 180) },
}
DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

DuelConfig.LandTime = 0.1 -- how long the landing squat holds (DuelSheet's "land" animation)

return DuelConfig
]==],
["DuelSheet"] = [==[--[[ GENERATED by tools/duel_fighters.py from the user's own fighter drawings: do not edit by hand.
	Sheets: assets/duels/fighters_N.png, FrameW x FrameH frames, Cols per row.
	Fighters[n] = { Sheet, Start (0-based slot), Count; slot Start + Count + i is frame i mirrored (facing left),
	Anims = { name -> { Fps, Loop, Frames } } }. Drawings face right. ]]
return {
	FrameW = 64,
	FrameH = 72,
	Cols = 16,
	Sheets = 2,
	FootY = 68, -- the floor line under the soles
	Fighters = {
		{ -- fighter_1
			Sheet = 1, Start = 0, Count = 32,
			Head = { X = 18, Y = 4, Size = 26 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
			},
		},
		{ -- fighter_2
			Sheet = 1, Start = 64, Count = 32,
			Head = { X = 20, Y = 8, Size = 22 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
			},
		},
		{ -- fighter_3
			Sheet = 1, Start = 128, Count = 32,
			Head = { X = 14, Y = 1, Size = 29 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
			},
		},
		{ -- fighter_4
			Sheet = 2, Start = 0, Count = 32,
			Head = { X = 21, Y = 8, Size = 22 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
			},
		},
		{ -- fighter_5
			Sheet = 2, Start = 64, Count = 32,
			Head = { X = 17, Y = 5, Size = 25 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
			},
		},
		{ -- fighter_6
			Sheet = 2, Start = 128, Count = 32,
			Head = { X = 18, Y = 4, Size = 26 }, -- head square inside a frame (portraits)
			Anims = {
				idle = { Fps = 9, Loop = true, Frames = { 1, 2, 3, 4, 5, 6, 7, 8 } },
				walk = { Fps = 12, Loop = true, Frames = { 9, 10, 11, 12, 13, 14, 15, 16 } },
				walkback = { Fps = 10, Loop = true, Frames = { 17, 18, 19, 20, 21, 22, 23, 24 } },
				jump = { Fps = 14, Loop = false, Frames = { 25, 26, 27, 28 } },
				fall = { Fps = 8, Loop = true, Frames = { 29, 30 } },
				land = { Fps = 20, Loop = false, Frames = { 31, 32 } },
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
	if opponentX and math.abs(opponentX - x) > 0.25 then
		return opponentX > x and 1 or -1
	end
	if math.abs(vx) > WALK_V then
		return vx > 0 and 1 or -1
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
["Main.server"] = [==[--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Builds the stage and keeps every body on the 2D plane and inside the arena.
	Players arrive on the home screen with no body. Picking a fighter (Net "Pick", n) puts them in a free slot
	(slot 1 left, slot 2 right) as that fighter; with both slots taken they queue and step in when one frees.
	Net "Leave" takes them back out (home menu). Server -> client: "Queued" (waiting), "Entered" (slot).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))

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

local slots = {} -- [1] = player, [2] = player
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
	Rig.Spawn(player, slot, fighter)
	Net:FireClient(player, "Entered", slot)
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

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h then
		h(player, ...)
	end
end)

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
RunService.Heartbeat:Connect(function()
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

function Rig.Spawn(player, slot, fighter)
	local M = DuelConfig.Move
	local x = DuelConfig.Arena.Spawns[slot] or 0
	if player.Character then
		player.Character:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = player.Name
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
	model:SetAttribute("UserId", player.UserId)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player) -- the owner simulates its own movement: no input lag
	end)
	return model
end

return Rig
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
["FighterView"] = [==[--[[
	FIGHTER VIEW  (StarterPlayerScripts.Duels.FighterView)
	Draws one fighter as an animated pixel sprite on a billboard at its body, from DuelSheet frames
	(the user's own drawings, animated by tools/duel_fighters.py).
	The sprite is snapped to the art-pixel grid so it lines up with the arena's pixels, and its feet sit
	exactly on the floor row. Each fighter idles in their own stance; walking away from the opponent plays
	the guarded back-step ("walkback") instead of the forward walk.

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
	self.Face = Motion.Facing(pos.X, vel.X, opponentX, self.Face)
	local st = self.State
	local def = animDef(self.Char, st.Name)
	-- moving away from the way we face: the guarded back-step (its own cycle, weight kept back)
	if st.Name == "walk" and (vel.X > 0 and 1 or -1) ~= self.Face then
		def = animDef(self.Char, "walkback")
	end
	local f = FighterView.FrameAt(def, now - st.Since, false)
	local i = self.Char.Start + f - 1 + (self.Face < 0 and self.Char.Count or 0) -- mirrored copies follow the originals
	self.Image.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	-- place the frame so its foot row is on the feet, snapped to the art-pixel grid
	local feetOnFloor = grounded and DuelConfig.Arena.FloorY or feetY
	local cx = math.floor(pos.X / P + 0.5) * P
	local cy = math.floor(feetOnFloor / P + 0.5) * P + (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P
	self.Gui.StudsOffsetWorldSpace = Vector3.new(cx - pos.X, cy - pos.Y, 0.6)
	return st.Name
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
	Input.Press(action) / Input.Release(action)   actions: "Left", "Right", "Jump"
]]
local UIS = game:GetService("UserInputService")

local Input = {}
local held = { Left = false, Right = false, Jump = false }
local jumpPressedAt = -math.huge

local KEYS = {
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.D] = "Right",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Space] = "Jump",
}

function Input.Press(action)
	if action == "Jump" and not held.Jump then
		jumpPressedAt = os.clock()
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

function Input.TakeJump(window)
	if os.clock() - jumpPressedAt <= window then
		jumpPressedAt = -math.huge
		return true
	end
	return false
end

function Input.Init()
	UIS.InputBegan:Connect(function(io, processed)
		local action = KEYS[io.KeyCode]
		if action and not processed then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = KEYS[io.KeyCode]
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
	Your body is simulated on your machine (no input lag); the server keeps it on the 2D plane and in bounds.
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

local player = Players.LocalPlayer
local M = DuelConfig.Move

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
	hum:Move(Vector3.new(Input.Move(), 0, 0), false)
	local vel = root.AssemblyLinearVelocity
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if grounded then
		lastGrounded = now
	end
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
	-- stay on the fighting plane, upright
	local p = root.Position
	if math.abs(p.Z) > 0.001 or root.CFrame.LookVector.Z > -0.999 then
		root.CFrame = CFrame.new(p.X, p.Y, 0)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

RunService:BindToRenderStep("DuelControl", Enum.RenderPriority.Input.Value + 1, function()
	control(os.clock())
end)
RunService:BindToRenderStep("DuelView", Enum.RenderPriority.Camera.Value + 1, function()
	CameraRig.Apply()
	local now = os.clock()
	for model, v in pairs(views) do
		v:Update(now, opponentOf(model))
	end
end)
]==],
["Menu"] = [==[--[[
	MENU  (StarterPlayerScripts.Duels.Menu)
	The screens around the duel, drawn over the live arena:
	  Home      ANIME DUELS logo, the six fighters standing in their stances, PLAY and CONTROLS
	  Controls  the keys (moves that are not built yet say which phase brings them)
	  Select    arcade versus-style character select: big animated bust on the left (face and gi in detail),
	            3 x 2 face grid in the middle, full-body stance on the right, name and look under them.
	            A/D/W/S or arrows move, Z or Enter picks, Esc goes back. Mouse / touch: click a face, FIGHT!.
	  Waiting   both places are taken: you queue and step in when one frees (CANCEL leaves the queue)
	  In game   a small MENU button (or M) takes you out of the arena, back home.
	The server decides who fights: the client only sends Net "Pick" n / "Leave" and follows "Queued" / "Entered".

	Menu.Init(net)    net = the duel RemoteEvent
	Menu.Show(name)   "Home" | "Select" | "Controls" | "Waiting" | "Game"
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))

local Menu = {}
Menu.Current = nil
Menu.Cursor = 1

local player = Players.LocalPlayer
local Roster = DuelConfig.Roster
local INK = Color3.fromRGB(16, 12, 26)
local PAPER = Color3.fromRGB(246, 238, 220)
local RED = Color3.fromRGB(214, 58, 70)
local GOLD = Color3.fromRGB(246, 196, 80)

local okFace, PIXEL = pcall(function()
	return Font.new("rbxasset://fonts/families/PressStart2P.json")
end)

local gui, screens, net
local anim = {} -- { label, fighter, anim name, mirrored, crop fn or nil, t0 }

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function text(parent, props)
	local t = make("TextLabel", {
		BackgroundTransparency = 1,
		TextColor3 = PAPER,
		TextScaled = true,
		Font = Enum.Font.Arcade,
	}, parent)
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

-- a pixel-art button: dark plate, light border, the label; Activated works for mouse, touch and gamepad
local function button(parent, label, pos, size, color)
	local b = make("TextButton", {
		Name = "Btn_" .. label:gsub("%W", ""),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos,
		Size = size,
		BackgroundColor3 = color or INK,
		AutoButtonColor = true,
		Text = "",
	}, parent)
	make("UIStroke", { Color = PAPER, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	text(b, { Name = "Label", Text = label, Size = UDim2.fromScale(0.86, 0.5), Position = UDim2.fromScale(0.07, 0.25) })
	return b
end

-- sheet frame -> where it sits in the sheet image (mirrored copies follow the originals)
local function frameOffset(ch, frame, mirrored)
	local i = ch.Start + frame - 1 + (mirrored and ch.Count or 0)
	return Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
end

-- the crop of a fighter frame used for portraits. "face" = the head square; "bust" = head down to the belt
local function crop(ch, kind, mirrored)
	local h = ch.Head
	local x, y, w = h.X, h.Y, h.Size
	if kind == "bust" then
		w = math.floor(h.Size * 1.9)
		x = math.floor(h.X + h.Size / 2 - w / 2)
		y = h.Y - 1
	end
	x = math.clamp(x, 0, Sheet.FrameW - w)
	y = math.clamp(y, 0, Sheet.FrameH - w)
	if mirrored then
		x = Sheet.FrameW - x - w
	end
	return Vector2.new(x, y), Vector2.new(w, w)
end

-- an animated sprite label for fighter n. kind = nil (whole frame) | "face" | "bust"
local function sprite(parent, n, props, kind, mirrored)
	local ch = Sheet.Fighters[n]
	local img = make("ImageLabel", {
		BackgroundTransparency = 1,
		ResampleMode = Enum.ResamplerMode.Pixelated,
		Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0),
		ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH),
	}, parent)
	for k, v in pairs(props) do
		img[k] = v
	end
	local rec = { Label = img, Fighter = n, Anim = "idle", Mirrored = mirrored, Kind = kind, T0 = os.clock() + n * 0.13 }
	table.insert(anim, rec)
	return img, rec
end

local function setFighter(rec, n)
	local ch = Sheet.Fighters[n]
	rec.Fighter = n
	rec.Label.Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
end

local function tick(now)
	for _, rec in ipairs(anim) do
		local img = rec.Label
		if img.Parent and img.Visible then
			local ch = Sheet.Fighters[rec.Fighter]
			local def = ch.Anims[rec.Anim] or ch.Anims.idle
			local f = def.Frames[math.floor(math.max(now - rec.T0, 0) * def.Fps) % #def.Frames + 1]
			local base = frameOffset(ch, f, rec.Mirrored)
			if rec.Kind then
				local off, size = crop(ch, rec.Kind, rec.Mirrored)
				img.ImageRectOffset = base + off
				img.ImageRectSize = size
			else
				img.ImageRectOffset = base
			end
		end
	end
end

-- every screen is a full-screen frame; the content sits on a centred 16:9 stage so it lays out on any screen
local function screen(name, dim)
	local f = make("Frame", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BackgroundTransparency = dim or 1,
		Visible = false,
	}, gui)
	local stage = make("Frame", {
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, f)
	make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	screens[name] = f
	return stage
end

local function logo(parent, pos, height)
	local box = make("Frame", { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromScale(0.86, height), BackgroundTransparency = 1 }, parent)
	text(box, { Name = "Shadow", Text = "ANIME DUELS", TextColor3 = RED, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.008, 0.08) })
	local t = text(box, { Name = "Title", Text = "ANIME DUELS", TextColor3 = PAPER, Size = UDim2.fromScale(1, 1) })
	make("UIStroke", { Color = INK, Thickness = 3 }, t)
	return box
end

-- HOME ----------------------------------------------------------------------------------------------------
local function buildHome()
	local st = screen("Home", 0.5)
	logo(st, UDim2.fromScale(0.5, 0.17), 0.13)
	text(st, { Name = "Sub", Text = "1 VS 1  PIXEL FIGHTING", TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), Size = UDim2.fromScale(0.4, 0.035) })
	-- the six fighters in a row, each in their own stance
	local row = make("Frame", { Name = "Lineup", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromScale(0.84, 0.36), BackgroundTransparency = 1 }, st)
	for n = 1, #Roster do
		local w = 1 / #Roster
		sprite(row, n, {
			Name = "Fighter" .. n,
			Size = UDim2.fromScale(w * 1.2, 1),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(w * (n - 0.5), 0),
			ScaleType = Enum.ScaleType.Fit,
		}, nil, n > #Roster / 2)
	end
	local play = button(st, "PLAY", UDim2.fromScale(0.5, 0.78), UDim2.fromScale(0.22, 0.085), RED)
	local ctl = button(st, "CONTROLS", UDim2.fromScale(0.5, 0.89), UDim2.fromScale(0.22, 0.07))
	play.Activated:Connect(function()
		Menu.Show("Select")
	end)
	ctl.Activated:Connect(function()
		Menu.Show("Controls")
	end)
end

-- CONTROLS ------------------------------------------------------------------------------------------------
local KEYS = {
	{ "A / D", "Move", true },
	{ "SPACE", "Jump (hold = higher)", true },
	{ "Z", "Attack  (Phase B)", false },
	{ "X", "Block  (Phase B)", false },
	{ "SHIFT", "Dodge  (Phase B)", false },
	{ "M", "Menu", true },
}
local function buildControls()
	local st = screen("Controls", 0.35)
	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.7), BackgroundColor3 = INK, BackgroundTransparency = 0.1 }, st)
	make("UIStroke", { Color = PAPER, Thickness = 3 }, box)
	text(box, { Name = "Title", Text = "CONTROLS", TextColor3 = GOLD, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.09) })
	for i, k in ipairs(KEYS) do
		local y = 0.18 + (i - 1) * 0.105
		local col = k[3] and PAPER or Color3.fromRGB(120, 112, 132)
		text(box, { Name = "Key" .. i, Text = k[1], TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.05, y), Size = UDim2.fromScale(0.3, 0.06) })
		text(box, { Name = "Does" .. i, Text = k[2], TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.42, y), Size = UDim2.fromScale(0.54, 0.06) })
	end
	local back = button(box, "BACK", UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.4, 0.1))
	back.Activated:Connect(function()
		Menu.Show(Menu.Back or "Home")
	end)
end

-- SELECT --------------------------------------------------------------------------------------------------
local sel = {}
local function frameBox(parent, name, pos, size, color)
	local f = make("Frame", { Name = name, Position = pos, Size = size, BackgroundColor3 = INK, BackgroundTransparency = 0.15 }, parent)
	local s = make("UIStroke", { Name = "Edge", Color = color or PAPER, Thickness = 4 }, f)
	return f, s
end

local function buildSelect()
	local st = screen("Select", 0.3)
	text(st, { Name = "Title", Text = "CHOOSE YOUR FIGHTER", TextColor3 = PAPER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.035), Size = UDim2.fromScale(0.6, 0.06) })
	-- left: the bust, big
	local bust, bustEdge = frameBox(st, "Bust", UDim2.fromScale(0.03, 0.13), UDim2.fromScale(0.32, 0.57))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 40, 80), INK) }, bust)
	sel.BustImg, sel.BustRec = sprite(bust, 1, { Name = "Portrait", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit }, "bust", false)
	sel.BustEdge = bustEdge
	sel.Flash = make("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = PAPER, BackgroundTransparency = 1, ZIndex = 5 }, bust)
	sel.Name = text(st, { Name = "FighterName", Text = "", Position = UDim2.fromScale(0.03, 0.72), Size = UDim2.fromScale(0.32, 0.08) })
	sel.Tag = text(st, { Name = "FighterTag", Text = "", TextColor3 = GOLD, Position = UDim2.fromScale(0.03, 0.81), Size = UDim2.fromScale(0.32, 0.035) })
	-- middle: the face grid, 3 x 2
	local grid = make("Frame", { Name = "Grid", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.27, 0.36), BackgroundTransparency = 1 }, st)
	sel.Tiles = {}
	for n = 1, #Roster do
		local c, r = (n - 1) % 3, math.floor((n - 1) / 3)
		local tile = make("ImageButton", {
			Name = "Tile" .. n,
			Position = UDim2.fromScale(c / 3 + 0.01, r / 2 + 0.01),
			Size = UDim2.fromScale(1 / 3 - 0.02, 1 / 2 - 0.02),
			BackgroundColor3 = Color3.fromRGB(44, 34, 60),
			AutoButtonColor = false,
			Image = "",
		}, grid)
		local edge = make("UIStroke", { Name = "Edge", Color = Color3.fromRGB(90, 80, 110), Thickness = 3 }, tile)
		sprite(tile, n, { Name = "Face", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit }, "face", false)
		local tag = text(tile, { Name = "P1", Text = "P1", TextColor3 = RED, Visible = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.04, 0.98), Size = UDim2.fromScale(0.42, 0.22), ZIndex = 3 })
		make("UIStroke", { Color = INK, Thickness = 2 }, tag)
		tile.MouseEnter:Connect(function()
			if Menu.Current == "Select" and not sel.Locked then
				Menu.SetCursor(n)
			end
		end)
		tile.Activated:Connect(function()
			if Menu.Current == "Select" and not sel.Locked then
				Menu.SetCursor(n)
				Menu.Confirm()
			end
		end)
		sel.Tiles[n] = { Tile = tile, Edge = edge, Tag = tag }
	end
	text(st, { Name = "Hint", Text = "A D W S MOVE   Z PICK   ESC BACK", TextColor3 = Color3.fromRGB(190, 180, 200), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.27, 0.025) })
	-- right: the whole fighter in stance, facing the middle
	local body, bodyEdge = frameBox(st, "Body", UDim2.fromScale(0.65, 0.13), UDim2.fromScale(0.32, 0.72))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 40, 80), INK) }, body)
	sel.BodyImg, sel.BodyRec = sprite(body, 1, { Name = "Stance", Size = UDim2.fromScale(1, 0.96), ScaleType = Enum.ScaleType.Fit }, nil, true)
	sel.BodyEdge = bodyEdge
	sel.Ready = text(body, { Name = "Ready", Text = "READY!", TextColor3 = GOLD, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.8, 0.09), ZIndex = 4 })
	make("UIStroke", { Color = INK, Thickness = 3 }, sel.Ready)
	local back = button(st, "BACK", UDim2.fromScale(0.41, 0.92), UDim2.fromScale(0.13, 0.07))
	local fight = button(st, "FIGHT!", UDim2.fromScale(0.59, 0.92), UDim2.fromScale(0.15, 0.08), RED)
	back.Activated:Connect(function()
		if not sel.Locked then
			Menu.Show("Home")
		end
	end)
	fight.Activated:Connect(function()
		Menu.Confirm()
	end)
end

function Menu.SetCursor(n)
	n = math.clamp(n, 1, #Roster)
	Menu.Cursor = n
	local r = Roster[n]
	for i, t in ipairs(sel.Tiles) do
		local on = i == n
		t.Edge.Color = on and r.Accent or Color3.fromRGB(90, 80, 110)
		t.Edge.Thickness = on and 5 or 3
		t.Tag.Visible = on
		t.Tile.BackgroundColor3 = on and Color3.fromRGB(80, 58, 100) or Color3.fromRGB(44, 34, 60)
	end
	setFighter(sel.BustRec, n)
	setFighter(sel.BodyRec, n)
	sel.BustRec.T0, sel.BodyRec.T0 = os.clock(), os.clock()
	sel.BodyRec.Anim = "idle"
	sel.BustEdge.Color = r.Accent
	sel.BodyEdge.Color = r.Accent
	sel.Name.Text = r.Name
	sel.Name.TextColor3 = r.Accent
	sel.Tag.Text = r.Tag
	tick(os.clock())
end

function Menu.Move(dx, dy)
	local n = Menu.Cursor
	local c, r = (n - 1) % 3, math.floor((n - 1) / 3)
	c = (c + dx) % 3
	r = (r + dy) % 2
	Menu.SetCursor(r * 3 + c + 1)
end

-- pick: the portrait flashes, READY!, then ask the server for a place
function Menu.Confirm()
	if Menu.Current ~= "Select" or sel.Locked then
		return
	end
	sel.Locked = true
	sel.Ready.Visible = true
	sel.Flash.BackgroundTransparency = 0.1
	sel.BodyRec.Anim = "walk"
	sel.BodyRec.T0 = os.clock()
	sel.ConfirmAt = os.clock()
	task.delay(0.55, function()
		if Menu.Current == "Select" and sel.Locked then
			net:FireServer("Pick", Menu.Cursor)
		end
	end)
end

-- WAITING -------------------------------------------------------------------------------------------------
local wait = {}
local function buildWaiting()
	local st = screen("Waiting", 0.45)
	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.34), BackgroundColor3 = INK, BackgroundTransparency = 0.1 }, st)
	make("UIStroke", { Color = PAPER, Thickness = 3 }, box)
	text(box, { Name = "Title", Text = "ARENA FULL", TextColor3 = GOLD, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.16) })
	wait.Line = text(box, { Name = "Line", Text = "", Position = UDim2.fromScale(0.08, 0.36), Size = UDim2.fromScale(0.84, 0.1) })
	text(box, { Name = "Line2", Text = "You step in when a fighter leaves", TextColor3 = Color3.fromRGB(190, 180, 200), Position = UDim2.fromScale(0.08, 0.5), Size = UDim2.fromScale(0.84, 0.08) })
	local cancel = button(box, "CANCEL", UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.42, 0.18))
	cancel.Activated:Connect(function()
		net:FireServer("Leave")
		Menu.Show("Select")
	end)
end

-- IN GAME -------------------------------------------------------------------------------------------------
local function buildGame()
	local f = make("Frame", { Name = "Game", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	screens.Game = f
	local b = button(f, "MENU", UDim2.new(0, 70, 0, 34), UDim2.new(0, 116, 0, 40))
	b.Activated:Connect(function()
		Menu.ToHome()
	end)
end

function Menu.ToHome()
	net:FireServer("Leave")
	Menu.Show("Home")
end

function Menu.Show(name)
	if name == "Controls" then
		Menu.Back = Menu.Current
	end
	Menu.Current = name
	for n, f in pairs(screens) do
		f.Visible = n == name
	end
	if name == "Select" then
		sel.Locked = false
		sel.Ready.Visible = false
		sel.Flash.BackgroundTransparency = 1
		Menu.SetCursor(player:GetAttribute("Fighter") or Menu.Cursor)
	end
end

function Menu.Init(remote)
	net = remote
	screens, anim = {}, {}
	local pg = player:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("DuelMenu")
	if old then
		old:Destroy()
	end
	gui = make("ScreenGui", { Name = "DuelMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10 }, pg)
	buildHome()
	buildControls()
	buildSelect()
	buildWaiting()
	buildGame()
	net.OnClientEvent:Connect(function(msg, a)
		if msg == "Queued" then
			wait.Line.Text = "In line: #" .. tostring(a)
			Menu.Show("Waiting")
		elseif msg == "Entered" then
			Menu.Show("Game")
		end
	end)
	UIS.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		local k = io.KeyCode
		local cur = Menu.Current
		if cur == "Select" and not sel.Locked then
			if k == Enum.KeyCode.A or k == Enum.KeyCode.Left then
				Menu.Move(-1, 0)
			elseif k == Enum.KeyCode.D or k == Enum.KeyCode.Right then
				Menu.Move(1, 0)
			elseif k == Enum.KeyCode.W or k == Enum.KeyCode.Up or k == Enum.KeyCode.S or k == Enum.KeyCode.Down then
				Menu.Move(0, 1)
			elseif k == Enum.KeyCode.Z or k == Enum.KeyCode.Return then
				Menu.Confirm()
			elseif k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace then
				Menu.Show("Home")
			end
		elseif cur == "Home" and (k == Enum.KeyCode.Return or k == Enum.KeyCode.Z) then
			Menu.Show("Select")
		elseif cur == "Controls" and (k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace) then
			Menu.Show(Menu.Back or "Home")
		elseif cur == "Game" and k == Enum.KeyCode.M then
			Menu.ToHome()
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		tick(now)
		if sel.ConfirmAt then -- the pick flash fades out
			local a = math.clamp((now - sel.ConfirmAt) / 0.35, 0, 1)
			sel.Flash.BackgroundTransparency = 0.1 + 0.9 * a
			if a >= 1 then
				sel.ConfirmAt = nil
			end
		end
	end)
	Menu.Show("Home")
end

return Menu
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
check(Motion.Facing(0, -5, 4, 1) == 1, "faces the opponent even while stepping back")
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
	check(f.Head and f.Head.X >= 0 and f.Head.Y >= 0 and f.Head.X + f.Head.Size <= Sheet.FrameW, "fighter " .. n .. " has a portrait square")
	for _, a in ipairs({ "idle", "walk", "walkback", "jump", "fall", "land" }) do
		check(f.Anims[a] ~= nil and #f.Anims[a].Frames > 0, "fighter " .. n .. " has " .. a)
	end
	check(f.Start + 2 * f.Count <= Sheet.Cols * math.floor(1024 / Sheet.FrameH), "fighter " .. n .. " fits its sheet")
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
check(table.find(ch.Anims.walkback.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "stepping away from the opponent: guarded back-step")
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
local gui = p1.PlayerGui:FindFirstChild("DuelMenu")
check(gui ~= nil, "menu gui built")
local home = gui.Home
check(home.Visible and Menu.Current == "Home", "starts on the home screen")
check(home.Stage.Logo and home.Stage.Logo.Title.Text == "ANIME DUELS", "logo")
local lineup = home.Stage.Lineup
check(#lineup:GetChildren() == #DuelConfig.Roster, "all six fighters on the home screen")
local o1 = lineup.Fighter1.ImageRectOffset
E.__STEP(0.4)
check(lineup.Fighter1.ImageRectOffset ~= o1, "home fighters animate in their stance")
local function click(b)
	b.Activated:Fire()
	E.__STEP(0.05)
end
click(home.Stage.Btn_CONTROLS)
check(gui.Controls.Visible and not home.Visible, "CONTROLS opens the key list")
check(gui.Controls.Stage.Box:FindFirstChild("Key1").Text == "A / D", "key list rows")
click(gui.Controls.Stage.Box.Btn_BACK)
check(home.Visible, "BACK returns home")
click(home.Stage.Btn_PLAY)
local selS = gui.Select.Stage
check(gui.Select.Visible and Menu.Current == "Select", "PLAY opens character select")
check(#selS.Grid:GetChildren() == 6, "3 x 2 face grid")
check(Menu.Cursor == 1 and selS.FighterName.Text == DuelConfig.Roster[1].Name, "cursor starts on your fighter")
local bust = selS.Bust.Portrait
local hd = Sheet.Fighters[1].Head
check(bust.ImageRectSize.X > hd.Size and bust.ImageRectSize.X == bust.ImageRectSize.Y, "bust portrait crops head and body")
local face = selS.Grid.Tile2.Face
check(face.ImageRectSize.X == Sheet.Fighters[2].Head.Size, "face tiles crop the head")
Menu.Move(1, 0)
check(Menu.Cursor == 2 and selS.FighterName.Text == "AMANE", "right moves the cursor")
Menu.Move(0, 1)
check(Menu.Cursor == 5, "down moves a row")
Menu.Move(1, 0)
Menu.Move(1, 0)
check(Menu.Cursor == 4, "the row wraps")
check(selS.Grid.Tile4.P1.Visible and not selS.Grid.Tile1.P1.Visible, "P1 marker on the cursor tile")
local bo = selS.Body.Stance.ImageRectOffset
E.__STEP(0.3)
check(selS.Body.Stance.ImageRectOffset ~= bo, "full-body stance animates")
-- leave the arena from the game, pick again
click(gui.Game.Btn_MENU)
E.__STEP(0.1)
check(p1.Character == nil and p1:GetAttribute("Slot") == 0 and home.Visible, "MENU leaves the arena and goes home")
click(home.Stage.Btn_PLAY)
Menu.SetCursor(4)
click(selS.Btn_FIGHT)
check(selS.Body.Ready.Visible, "READY! on pick")
E.__STEP(0.8)
check(p1:GetAttribute("Slot") == 1 and p1.Character and p1.Character:GetAttribute("FighterId") == 4, "FIGHT! puts you in as the fighter you chose")
check(Menu.Current == "Game" and gui.Game.Visible and not gui.Select.Visible, "into the arena with the MENU button")
Net:FireClient(p1, "Queued", 2)
check(gui.Waiting.Visible and gui.Waiting.Stage.Box.Line.Text:find("#2") ~= nil, "arena full: waiting panel with place in line")
click(gui.Waiting.Stage.Box.Btn_CANCEL)
check(gui.Select.Visible and p1:GetAttribute("Slot") == 0, "CANCEL leaves the line")
errors("menus")

print(FAILS == 0 and "DUELS: ALL CHECKS PASSED" or ("DUELS: " .. FAILS .. " CHECK(S) FAILED"))
