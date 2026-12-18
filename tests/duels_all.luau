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
	PromptGamePassPurchaseFinished = true,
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
	-- as strict as Roblox: a bad name or a value type attributes cannot hold throws
	if type(k) ~= "string" or #k == 0 or #k > 100 or not k:match("^[%w_]+$") or k:sub(1, 3) == "RBX" then
		error("SetAttribute: invalid attribute name " .. tostring(k), 2)
	end
	local tv = type(v)
	if tv == "function" or tv == "thread" or tv == "userdata" or (tv == "table" and (getmetatable(v) == nil or getmetatable(v) == InstMT)) then
		error("SetAttribute: " .. k .. " cannot hold a " .. (tv == "table" and (getmetatable(v) == InstMT and "Instance" or "table") or tv), 2)
	end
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

-- real GUI layout: AbsoluteSize / AbsolutePosition from Size, Position, AnchorPoint and an aspect-ratio
-- constraint, down from the screen (VIEWPORT) or a billboard's own size (studs x 50 px)
local VIEWPORT = { X = 1920, Y = 1080 }
local layoutOf
local function guiRect(o)
	local p = rawget(o, "__props")
	local c = o.ClassName
	if c == "ScreenGui" then
		return 0, 0, VIEWPORT.X, VIEWPORT.Y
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
	end
	local sz, pos, an = p.Size or UDim2.new(), p.Position or UDim2.new(), p.AnchorPoint or Vector2.new(0, 0)
	local w = sz.X.Scale * pw + sz.X.Offset
	local h = sz.Y.Scale * ph + sz.Y.Offset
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
env.__VIEWPORT = function(w, h)
	VIEWPORT.X, VIEWPORT.Y = w, h
	local cam = Workspace.CurrentCamera
	local sig = rawget(cam, "__propSignals")
	if sig and sig.ViewportSize then
		sig.ViewportSize:Fire()
	end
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
--   Stage atlases are set per map: duels/shared/Maps/<Id>.lua, Art.Atlas (the Lantern Shrine's is uploaded)
--   Sheets    assets/duels/fighters_1.png .. fighters_9.png   (in-game frames from the user's 17 animation sheets,
--             2 fighters per sheet, built by tools/duel_fighters.py; index = DuelSheet's Sheet number)
--   Showcase  assets/duels/showcase.png                         (detailed select / menu art)
DuelConfig.Art = {
	Sheets = { 71388623147513, 99874923029970, 110733894807326, 77253482565973, 129154766847453, 99398881039121, 115289900958454, 71502925289904, 72808438310659 },
	Showcase = 74786327962889,
	-- HUD faces per damage state (assets/duels/portraits.png from tools/duel_portraits.py): Id 0 = not
	-- uploaded yet, the HUD then shows the showcase bust with drawn-on marks instead
	Portraits = { Id = 107317126991191, Cell = 64, PerRow = 2 },
	-- NEW fighter art (ART_SPEC.md, tools/duel_fighters_v2.py prints these): V2[n] = { Sheets = { id, id, ... } }
	-- per fighter n. A fighter switches to the new art once DuelSheet2 has them and every id here is uploaded
	-- (not 0); until then the old sheets above are used. UseV2 = false turns the new art off everywhere.
	V2 = { [1] = { Sheets = { 103983668811237 } } }, -- KAZE (fighter_01_1.png, 26 frames)
	UseV2 = true,
}

-- The fight geometry every stage shares (the server's walls, floor and spawns). What each stage LOOKS like -
-- its atlas, palette, effects, music - lives in its own module in duels/shared/Maps/ (ReplicatedStorage.Duels.Maps).
DuelConfig.Arena = {
	HalfWidth = 19, -- invisible walls at x = +-HalfWidth (fighters' centres stop this far from them)
	FloorY = 0, -- feet stand on y = 0
	Spawns = { -7, 7 }, -- x for slot 1 (left) and slot 2 (right)
	KillY = -20, -- fell out somehow: put back on a spawn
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
	ChainWindow = 0.32, -- after a light attack's impact, the next press within its follow-through + this chains
	ComboScale = 0.9, -- each extra hit in a combo does this much of the one before (never below MinScale)
	MinScale = 0.5,
	MeterMax = 100, -- full meter = ultimate ready
	MeterOnHurt = 4, -- meter for taking a hit
	-- TRAINING: the partner heals and your meter refills a moment after the action stops
	TrainingRefill = 2,
	AirJuggle = 6, -- after this many hits in the air in one combo the victim drops out (no infinite juggles)
	HitStop = 0.06, -- both fighters freeze this long on a clean hit (the default; HitStops by kind)
	-- HIT-STOP by kind of hit (seconds both fighters hold their frame): the bigger the blow, the longer
	HitStops = { Light = 0.05, Air = 0.05, Heavy = 0.09, Special = 0.08, Shot = 0.06, UltFinal = 0.14, Final = 0.1, Throw = 0.1, Ko = 0.2 },
	-- COUNTER: hit them while they are still winding up an attack: a longer stagger and a longer stop.
	-- PUNISH: hit them in an attack's follow-through. FIRST HIT: the round's first clean hit. All three are
	-- called out on the HUD (attributes CounterAt, PunishAt, FirstHitAt on the one who hit)
	Counter = { HitStun = 0.12, Stop = 0.04 },
	RunSpeed = 19, -- double-tap a direction to run
	RunTap = 0.25,
	-- DEFENCE DEPTH (master plan 3.4). New mechanics only: no old move value changed.
	-- GUARD: blocking costs guard (per point of the blocked hit's damage, and per second held); it comes back
	-- once you stop blocking. Empty: the guard breaks and you cannot act for BreakTime.
	Guard = { Max = 100, PerDamage = 2.2, PerSecond = 6, Regen = 30, RegenDelay = 0.8, BreakTime = 0.8, Refill = 60 },
	-- PARRY: a block pressed at most Window before the hit lands: no damage, Meter for you, the attacker reels
	-- for Stun. Tapping block (let go within Tap) without parrying leaves you unable to block for Whiff.
	Parry = { Window = 0.1, Meter = 8, Stun = 0.3, Tap = 0.2, Whiff = 0.25 },
	-- THROW: Light while holding Block, on the ground, at close range. Beats block, loses to an attack (or a
	-- dodge); the victim escapes by pressing Light or Block within Tech.
	Throw = { Range = 2.6, Startup = 0.1, Recovery = 0.4, Tech = 0.15, Damage = 12, Knock = 16, KnockUp = 14, HitStun = 0.6, Meter = 6, TechPush = 12 },
	-- BURST: once per match, while being hit, spend Meter to throw the attacker off.
	Burst = { Meter = 50, Push = 24, PushUp = 10, Stun = 0.45, Invuln = 0.45 },
	-- KNOCKDOWN: after a finisher sends you down, you are untouchable for this long once you get up
	GetupInvuln = 0.3,
	-- SUPER FLASH: when an ultimate starts, the other fighter is held this long (of its 0.6 s wind-up), so it
	-- cannot be walked away from while the cut-in plays; what is left of the wind-up is the window to dodge it
	UltFreeze = 0.45,
}
function DuelConfig.AttackTime()
	local A = DuelConfig.Combat.Attack
	return A.Startup + A.Active + A.Recovery
end
function DuelConfig.MoveTime(m)
	return m.Startup + m.Active + m.Recovery
end
-- one clock every machine agrees on, for when actions started
function DuelConfig.Now()
	return workspace:GetServerTimeNow()
end

-- Moves (shared by server, client prediction, sprites and the CPU). Times in seconds, distances in studs.
-- Pre / Hit / Post: the sheet frames shown during wind-up, the active part and the follow-through
-- ({ animation, frame number }). Light attacks chain J1 -> J2 -> J3 when the next press comes after the
-- impact and before the chain window closes. Specials and the ultimate cancel a light attack after its impact.
DuelConfig.Moves = {
	J1 = { Light = true, Damage = 5, Startup = 0.09, Active = 0.06, Recovery = 0.16, Reach = 3.4, Height = 3.4, Knock = 3, HitStun = 0.4, Lunge = 1.5, Meter = 6,
		Pre = { { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 } } },
	J2 = { Light = true, Damage = 6, Startup = 0.08, Active = 0.06, Recovery = 0.18, Reach = 3.5, Height = 3.4, Knock = 4, HitStun = 0.42, Lunge = 2, Meter = 6,
		Pre = { { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 5 }, { "attack", 6 } } },
	J3 = { Light = true, Final = true, Damage = 10, Startup = 0.13, Active = 0.08, Recovery = 0.3, Reach = 3.8, Height = 3.6, Knock = 15, KnockUp = 16, HitStun = 0.6, Lunge = 4, Meter = 10,
		Pre = { { "dodge", 1 }, { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 }, { "attack", 5 }, { "attack", 6 } } },
	Air = { Light = true, Air = true, Damage = 7, Startup = 0.08, Active = 0.1, Recovery = 0.2, Reach = 3.4, Height = 4.5, Knock = 6, KnockUp = 4, HitStun = 0.45, Meter = 6,
		Pre = { { "jump", 3 } }, Hit = { { "attack", 3 } }, Post = { { "fall", 1 } } },
	Air2 = { Light = true, Air = true, Damage = 6, Startup = 0.07, Active = 0.08, Recovery = 0.2, Reach = 3.4, Height = 4.5, Knock = 5, KnockUp = 7, HitStun = 0.45, Meter = 6,
		Pre = { { "jump", 4 } }, Hit = { { "attack", 4 } }, Post = { { "fall", 2 } } },
	-- heavies (K): slower, harder. On the ground a LAUNCHER (jump straight after it hits to follow them up);
	-- in the air a SPIKE that slams them down. A light string can be cancelled into either.
	Launch = { Heavy = true, Damage = 9, Startup = 0.16, Active = 0.1, Recovery = 0.32, Reach = 3.6, Height = 4, Knock = 2, KnockUp = 31, HitStun = 0.75, Lunge = 1.2, Meter = 10, Launcher = true,
		Pre = { { "land", 1 }, { "attack", 1 } }, Hit = { { "jump", 2 }, { "attack", 3 } }, Post = { { "jump", 3 }, { "attack", 6 } } },
	Spike = { Heavy = true, Air = true, Damage = 10, Startup = 0.12, Active = 0.1, Recovery = 0.28, Reach = 3.6, Height = 5, Knock = 9, KnockUp = -26, HitStun = 0.6, Meter = 10,
		Pre = { { "jump", 4 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 5 }, { "fall", 1 } } },
	Dash = { Special = true, Damage = 12, Startup = 0.12, Active = 0.22, Recovery = 0.28, Reach = 2.8, Height = 3.4, Knock = 14, KnockUp = 8, HitStun = 0.55, Lunge = 11, Sweep = true, Cooldown = 2.5, Meter = 8,
		Pre = { { "dodge", 1 }, { "dodge", 2 } }, Hit = { { "dodge", 3 }, { "attack", 3 } }, Post = { { "attack", 5 }, { "attack", 6 } } },
	Wave = { Special = true, Damage = 10, Startup = 0.14, Active = 0.06, Recovery = 0.3, Knock = 10, KnockUp = 6, HitStun = 0.5, Cooldown = 3, Meter = 8,
		Shot = { Speed = 30, Range = 26, Radius = 1.1 },
		Pre = { { "attack", 1 }, { "attack", 2 } }, Hit = { { "attack", 3 } }, Post = { { "attack", 4 }, { "attack", 5 } } },
	Rise = { Special = true, Damage = 11, Startup = 0.08, Active = 0.16, Recovery = 0.34, Reach = 3.2, Height = 5, Knock = 4, KnockUp = 30, HitStun = 0.7, Jump = 22, Sweep = true, Cooldown = 3.5, Meter = 8,
		Pre = { { "jump", 1 } }, Hit = { { "attack", 3 }, { "jump", 3 } }, Post = { { "jump", 4 }, { "fall", 1 } } },
	Ult = { Ultimate = true, Damage = 4, Hits = 7, FinalDamage = 12, Startup = 0.6, Active = 1.05, Recovery = 0.35, Reach = 9, Height = 5, Knock = 1, FinalKnock = 22, FinalKnockUp = 20, HitStun = 0.5,
		Pre = { { "victory", 2 }, { "victory", 3 } }, Hit = { { "attack", 2 }, { "attack", 3 }, { "attack", 4 }, { "dodge", 3 } }, Post = { { "attack", 6 } } },
}

-- Camera: fixed side view showing the whole stage, the floor 22 % up from the bottom of the screen.
DuelConfig.Camera = {
	ViewHeight = 24.3, -- (old fixed height; the view is now sized by MinRows and a whole-number pixel scale)
	MinRows = 200, -- at least this many art pixels of height on screen; the scale is the biggest whole number that keeps them
	FieldOfView = 30,
	FloorAt = 0.22,
}

-- The roster, in DuelSheet.Fighters order (the user's own character drawings, cut by tools/cut_roster.py).
-- Title, Style and Bio fill the select screen's info panel; Accent tints their portrait frame, aura and name.
-- Stats and Difficulty (further down) fill the stat pips; the stats change real combat numbers.
-- Slots past the drawn fighters are shown locked until their art exists.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
-- Kit: their two specials (U, I) and ultimate (O). Each special is one of the shared move types in
-- DuelConfig.Moves (Dash = a rushing strike, Wave = a projectile, Rise = a launching uppercut); the names are theirs.
-- Lore: shown on the select screen. The Lantern Shrine Tournament is held once a decade on the shrine's
-- platform; whoever lights the Last Lantern is granted one wish.
DuelConfig.Tournament = "The Lantern Shrine Tournament"
DuelConfig.Roster = {
	{ Name = "KAZE", Title = "Wandering Staff", Style = "Staff fighting", Accent = rgb(214, 58, 64),
		Kit = { S1 = "Dash", S1Name = "GALE RUSH", S2 = "Rise", S2Name = "WIND PILLAR", Ult = "THOUSAND GUSTS" },
		Lore = "Raised by travelling monks after a storm took his village. He wants the Last Lantern to bring that village back. GANTO trained beside him as a boy and still calls him little brother. HAYATE once refused him passage; Kaze has not forgotten." },
	{ Name = "VOLT", Title = "Steel Visor", Style = "Armoured striking", Accent = rgb(80, 200, 240),
		Kit = { S1 = "Dash", S1Name = "OVERCLOCK", S2 = "Wave", S2Name = "VISOR BEAM", Ult = "FULL DISCHARGE" },
		Lore = "A city guard whose visor was built by TINK. It predicts punches, and it also records every fight for a buyer he will not name. He entered to pay off the suit. NYX keeps hacking his feed, and he cannot prove it." },
	{ Name = "GANTO", Title = "Iron Prayer", Style = "Temple boxing", Accent = rgb(232, 176, 60),
		Kit = { S1 = "Rise", S1Name = "RISING PRAYER", S2 = "Dash", S2Name = "TEMPLE RUSH", Ult = "HUNDRED PALM SUTRA" },
		Lore = "The temple sent him to stop the wish being misused. He prays before every match and apologises after. He keeps an eye on KAZE, and on GRIMHOLD, who broke the temple gate twenty years ago." },
	{ Name = "ODO", Title = "Forest Warden", Style = "Hooked-staff tricks", Accent = rgb(120, 170, 70),
		Kit = { S1 = "Wave", S1Name = "SEED SHOT", S2 = "Rise", S2Name = "SPROUT UPPER", Ult = "FOREST'S WRATH" },
		Lore = "Keeper of the old wood behind the shrine. Loggers are coming, and he means to wish the forest out of every map. LIN brings him charms; BRAKKA's family cut his trees for three generations." },
	{ Name = "BRAKKA", Title = "Fur and Iron", Style = "Great cleaver", Accent = rgb(236, 112, 40),
		Kit = { S1 = "Dash", S1Name = "CLEAVER CHARGE", S2 = "Rise", S2Name = "SKYWARD CHOP", Ult = "GRANDMOTHER'S FURY" },
		Lore = "Fights with the cleaver his grandmother carried to the last tournament. She lost in the final to someone in a silver robe. He thinks it was SEIRYU. SEIRYU will not say." },
	{ Name = "SEIRYU", Title = "Silver Sage", Style = "Scroll arts", Accent = rgb(170, 160, 230),
		Kit = { S1 = "Wave", S1Name = "SCROLL SEAL", S2 = "Rise", S2Name = "SAGE ASCENT", Ult = "SILVER SUTRA STORM" },
		Lore = "Older than anyone guesses. Has watched four tournaments and won one. This time Seiryu enters to make sure the wish is not used the way theirs was. PIP follows them around with a notebook." },
	{ Name = "MARLO", Title = "Lantern Runner", Style = "Street scrapping", Accent = rgb(60, 130, 220),
		Kit = { S1 = "Wave", S1Name = "LANTERN TOSS", S2 = "Dash", S2Name = "STREET RUSH", Ult = "LIGHTS OUT" },
		Lore = "Delivered lanterns to the shrine and walked into the bracket by mistake. He is still winning. TINK fixes his lantern for free; VESPER keeps trying to buy it." },
	{ Name = "NYX", Title = "Night Signal", Style = "Gadget glove", Accent = rgb(150, 90, 230),
		Kit = { S1 = "Wave", S1Name = "SIGNAL PULSE", S2 = "Rise", S2Name = "STATIC HOP", Ult = "FEEDBACK LOOP" },
		Lore = "A runaway who taps every signal in the city. Nyx heard VOLT's visor is sending fight data somewhere and followed the signal to the shrine, to find out who is listening." },
	{ Name = "HAYATE", Title = "Glaive of the Pass", Style = "Polearm", Accent = rgb(200, 200, 210),
		Kit = { S1 = "Dash", S1Name = "PASS THRUST", S2 = "Rise", S2Name = "GLAIVE LIFT", Ult = "NO ONE PASSES" },
		Lore = "Guards the only mountain road to the shrine. Every fighter here walked past him, except KAGE, who did not. He came down to find out how." },
	{ Name = "LIN", Title = "Charm Keeper", Style = "Talisman palm", Accent = rgb(80, 180, 120),
		Kit = { S1 = "Wave", S1Name = "CHARM TOSS", S2 = "Dash", S2Name = "LOTUS PALM", Ult = "RINGING BELLS" },
		Lore = "Her charms ring before trouble arrives, and this year they have not stopped. She came to find what is coming. ODO is her oldest friend; TESSHIN's sword makes her bells go silent, which frightens her more." },
	{ Name = "TINK", Title = "Spark Wrench", Style = "Gauntlet brawling", Accent = rgb(200, 130, 60),
		Kit = { S1 = "Dash", S1Name = "PISTON PUNCH", S2 = "Rise", S2Name = "SPRING UPPER", Ult = "GEAR GRINDER" },
		Lore = "Built VOLT's visor and both of his own gauntlets. Entered to show his inventions to the world, and maybe sell a few. He feels guilty about whatever that visor is doing now." },
	{ Name = "AUREL", Title = "Sunwing Knight", Style = "Longsword", Accent = rgb(240, 200, 80),
		Kit = { S1 = "Dash", S1Name = "SUNWING LUNGE", S2 = "Wave", S2Name = "RADIANT ARC", Ult = "DAWNBREAKER" },
		Lore = "The kingdom's champion, sent to bring the wish home for the crown. He has never lost a duel and has never fought anyone like VESPER. GRIMHOLD trained him, and fought for the other side." },
	{ Name = "PIP", Title = "Inkbound", Style = "Book and lantern", Accent = rgb(210, 160, 70),
		Kit = { S1 = "Wave", S1Name = "INKBLOT", S2 = "Dash", S2Name = "CHAPTER RUSH", Ult = "THE FINAL CHAPTER" },
		Lore = "A young scribe writing the history of the tournament. SEIRYU told him the only way to write it true is to fight in it. He has three pages on each of you already." },
	{ Name = "GRIMHOLD", Title = "The Anvil", Style = "War hammer", Accent = rgb(150, 160, 170),
		Kit = { S1 = "Rise", S1Name = "ANVIL DROP", S2 = "Wave", S2Name = "SHOCKWAVE", Ult = "FORGE QUAKE" },
		Lore = "An old soldier who broke the temple gate in the war and has carried it since. He wants to wish that day undone. AUREL was his student; GANTO has not forgiven him." },
	{ Name = "TESSHIN", Title = "Red Thread", Style = "Iaido", Accent = rgb(190, 50, 60),
		Kit = { S1 = "Dash", S1Name = "IAI FLASH", S2 = "Wave", S2Name = "THREAD CUT", Ult = "ONE BREATH" },
		Lore = "Draws, strikes and sheathes in one breath. A red thread on his sword ties him to someone he lost. He is looking for KAGE, who wears the other end." },
	{ Name = "KAGE", Title = "Twin Shadow", Style = "Dual blades", Accent = rgb(70, 110, 190),
		Kit = { S1 = "Dash", S1Name = "SHADOW STEP", S2 = "Rise", S2Name = "TWIN RISE", Ult = "NIGHT WITHOUT MOON" },
		Lore = "Slipped past HAYATE's road unseen. Nobody knows what Kage wants. TESSHIN knows who Kage was, and has not decided whether to say it out loud." },
	{ Name = "VESPER", Title = "Dusk Dealer", Style = "Thrown knives", Accent = rgb(190, 80, 200),
		Kit = { S1 = "Wave", S1Name = "KNIFE FAN", S2 = "Dash", S2Name = "DUSK STEP", Ult = "LAST CALL" },
		Lore = "Runs the betting tables under the shrine and fixes the odds by fighting in them. Vesper is the buyer of VOLT's fight data, which NYX is about to find out." },
}
-- ULTIMATE looks: each fighter's cinematic uses one of the Fx patterns (Gust = wind streaks, Bolt = lightning,
-- Palm = a wall of palm rings, Leaf = whirling leaves, Cleave = huge slash arcs, Scroll = sutra glyph rain,
-- Lantern = lantern-light rays, Glitch = signal static, Pierce = spear thrusts, Bell = ringing shockwaves,
-- Gear = spinning cogs, Dawn = a sunrise burst, Ink = ink splashes, Quake = cracking ground, Iai = one cut
-- across the screen, Shadow = night closing in, Cards = a storm of knives) and two colours of their own.
local ULT = {
	KAZE = { "Gust", rgb(220, 240, 255), rgb(214, 58, 64) },
	VOLT = { "Bolt", rgb(120, 230, 255), rgb(255, 255, 255) },
	GANTO = { "Palm", rgb(255, 210, 90), rgb(255, 250, 220) },
	ODO = { "Leaf", rgb(140, 210, 80), rgb(80, 140, 50) },
	BRAKKA = { "Cleave", rgb(255, 140, 50), rgb(255, 230, 180) },
	SEIRYU = { "Scroll", rgb(200, 190, 255), rgb(250, 245, 230) },
	MARLO = { "Lantern", rgb(255, 200, 90), rgb(90, 150, 240) },
	NYX = { "Glitch", rgb(170, 100, 255), rgb(90, 255, 220) },
	HAYATE = { "Pierce", rgb(230, 230, 240), rgb(140, 170, 220) },
	LIN = { "Bell", rgb(120, 230, 160), rgb(255, 230, 140) },
	TINK = { "Gear", rgb(230, 150, 70), rgb(255, 230, 120) },
	AUREL = { "Dawn", rgb(255, 230, 120), rgb(255, 160, 60) },
	PIP = { "Ink", rgb(40, 30, 60), rgb(230, 190, 110) },
	GRIMHOLD = { "Quake", rgb(170, 180, 190), rgb(255, 120, 60) },
	TESSHIN = { "Iai", rgb(255, 60, 70), rgb(255, 250, 250) },
	KAGE = { "Shadow", rgb(40, 50, 110), rgb(150, 180, 255) },
	VESPER = { "Cards", rgb(220, 110, 230), rgb(255, 220, 120) },
}
for _, r in ipairs(DuelConfig.Roster) do
	local u = ULT[r.Name]
	r.Kit.UltFx, r.Kit.UltColor, r.Kit.UltColor2 = u[1], u[2], u[3]
end

-- the line under each fighter's name on the select screen
for _, r in ipairs(DuelConfig.Roster) do
	r.Bio = r.Lore
end

-- STATS (1-5, every fighter's add up to 12) and how hard they are to play. They are real: each point away
-- from 3 is StatStep more or less: Power = damage dealt, Defence = damage taken (less), Speed = walk speed,
-- Technique = ultimate meter gained from hits.
DuelConfig.StatNames = { "Power", "Speed", "Defence", "Technique" }
DuelConfig.StatStep = 0.06
local STATS = { -- Power, Speed, Defence, Technique, Difficulty
	KAZE = { 3, 4, 2, 3, "Medium" }, VOLT = { 3, 3, 3, 3, "Easy" }, GANTO = { 4, 2, 4, 2, "Easy" },
	ODO = { 2, 3, 3, 4, "Hard" }, BRAKKA = { 5, 2, 3, 2, "Medium" }, SEIRYU = { 3, 3, 3, 3, "Hard" },
	MARLO = { 3, 4, 2, 3, "Easy" }, NYX = { 2, 4, 2, 4, "Hard" }, HAYATE = { 4, 3, 3, 2, "Medium" },
	LIN = { 2, 3, 3, 4, "Medium" }, TINK = { 4, 2, 3, 3, "Medium" }, AUREL = { 4, 3, 3, 2, "Easy" },
	PIP = { 2, 5, 2, 3, "Hard" }, GRIMHOLD = { 5, 1, 4, 2, "Medium" }, TESSHIN = { 4, 3, 2, 3, "Hard" },
	KAGE = { 3, 5, 1, 3, "Hard" }, VESPER = { 3, 3, 2, 4, "Medium" },
}
for _, r in ipairs(DuelConfig.Roster) do
	local t = STATS[r.Name] or { 3, 3, 3, 3, "Medium" }
	r.Stats = { Power = t[1], Speed = t[2], Defence = t[3], Technique = t[4] }
	r.Difficulty = t[5]
end

-- the multiplier a fighter's stat gives (1 at 3 points)
function DuelConfig.StatMul(fighterId, stat)
	local r = DuelConfig.Roster[fighterId or 0]
	local v = r and r.Stats and r.Stats[stat] or 3
	return 1 + (v - 3) * DuelConfig.StatStep
end
-- STANCES (master plan 3.3). Every fighter has two: A is how they always fought (nothing changes), B trades
-- a little of one thing for a little of another, never more than MaxShift (8 %) each way and always with an
-- equal cost. Switch with the Stance action (Q / L3 / the touch button): on the ground, takes SwitchTime,
-- Cooldown between switches; it can cut short a J1 or J2 that has hit. The server owns the stance (fighter
-- attribute "Stance" = "A" | "B", "StanceAt" = when it last changed).
-- Mods (multipliers; 1 = unchanged). Upside when above 1: Power (damage dealt), Speed (walk and run), Meter
-- (meter from hits), Reach (melee reach), Shot (projectile damage), Dodge (dodge speed), Air (air attack
-- damage), Finisher (J3 damage). Upside when BELOW 1: Guard (damage taken), Recovery and Startup (move
-- times), Chip (chip damage taken through block). Armor = true: the first light hit of a combo does not
-- stagger them (worth Armor points of upside in the balance check).
-- Special = the special slot whose animation changes in B (special1_B / special2_B, falling back to the A one).
-- Animation names in B: idleB, walkB, walkbackB, J3_B, plus "switch" while changing (ART_SPEC.md; each
-- falls back to the A animation until it is drawn).
DuelConfig.Stances = {
	SwitchTime = 0.2,
	Cooldown = 1,
	MaxShift = 0.08,
	Armor = 0.08,
	-- the CPU (Normal and Hard only) thinks about switching this often, seconds
	CpuEvery = { Normal = 9, Hard = 5 },
	Fighters = {
		KAZE = { A = "FLOWING STAFF", B = "BROKEN WIND", Special = 1, Mods = { Startup = 0.94, Speed = 1.06, Reach = 0.92, Power = 0.96 } },
		VOLT = { A = "GUARD PROTOCOL", B = "OVERLOAD", Special = 1, Mods = { Meter = 1.08, Guard = 1.08 } },
		GANTO = { A = "OPEN PALM", B = "IRON PRAYER", Special = 2, Mods = { Armor = true, Speed = 0.92 } },
		ODO = { A = "ROOTED", B = "VINE STEP", Special = 1, Mods = { Dodge = 1.08, Shot = 0.92 } },
		BRAKKA = { A = "CLEAVER LOW", B = "CLEAVER HIGH", Special = 2, Mods = { Power = 1.06, Recovery = 1.06 } },
		SEIRYU = { A = "CLOSED SCROLL", B = "OPEN SCROLL", Special = 1, Mods = { Shot = 1.08, Chip = 1.08 } },
		MARLO = { A = "STREET GUARD", B = "LANTERN SWING", Special = 2, Mods = { Reach = 1.08, Startup = 1.08 } },
		NYX = { A = "SIGNAL", B = "STATIC", Special = 2, Mods = { Power = 1.06, Meter = 1.02, Reach = 0.92 } },
		HAYATE = { A = "PASS GUARD", B = "HALF-GRIP", Special = 1, Mods = { Startup = 0.94, Power = 1.02, Reach = 0.92 } },
		LIN = { A = "STILL BELL", B = "RINGING BELL", Special = 2, Mods = { Power = 1.04, Meter = 1.04, Chip = 1.08 } },
		TINK = { A = "WORKSHOP", B = "PISTONS HOT", Special = 1, Mods = { Power = 1.08, Recovery = 1.08 } },
		AUREL = { A = "KNIGHT'S GUARD", B = "SUNWING", Special = 2, Mods = { Air = 1.08, Guard = 1.08 } },
		PIP = { A = "NOTE-TAKING", B = "FINAL DRAFT", Special = 2, Mods = { Finisher = 1.08, Dodge = 0.92 } },
		GRIMHOLD = { A = "ANVIL", B = "FORGE", Special = 1, Mods = { Power = 1.08, Speed = 0.92 } },
		TESSHIN = { A = "SHEATHED", B = "DRAWN", Special = 1, Mods = { Recovery = 0.94, Meter = 1.02, Startup = 1.08 } },
		KAGE = { A = "TWIN GUARD", B = "SHADOW", Special = 1, Mods = { Speed = 1.08, Power = 0.92 } },
		VESPER = { A = "DEALER", B = "ALL IN", Special = 2, Mods = { Power = 1.06, Reach = 1.02, Shot = 0.92 } },
	},
}
-- which way is better for each mod: 1 = higher is better, -1 = lower is better
DuelConfig.StanceGood = { Power = 1, Speed = 1, Meter = 1, Reach = 1, Shot = 1, Dodge = 1, Air = 1, Finisher = 1, Guard = -1, Recovery = -1, Startup = -1, Chip = -1 }

-- a stance's multiplier for one mod (1 in stance A, for an unknown fighter or a mod it does not change)
function DuelConfig.StanceMod(fighterId, stance, key)
	if stance ~= "B" then
		return 1
	end
	local r = DuelConfig.Roster[fighterId or 0]
	local f = r and DuelConfig.Stances.Fighters[r.Name]
	local v = f and f.Mods[key]
	return type(v) == "number" and v or 1
end
-- the stance data of a fighter (names, special slot, mods)
function DuelConfig.StanceOf(fighterId)
	local r = DuelConfig.Roster[fighterId or 0]
	return r and DuelConfig.Stances.Fighters[r.Name]
end

DuelConfig.RosterSlots = 18 -- the select grid; slots without a fighter show as locked
DuelConfig.RosterCols = 6

-- interface sounds (assets/duels/sfx/*.wav, made by tools/ui_sfx.py). 0 = not uploaded yet: silent
DuelConfig.Sfx = { Hover = 128062630497183, Move = 108561024002096, Select = 136438113574230, Confirm = 72437118662549, Locked = 115003738913160, Wipe = 113516481560617, Back = 107362224004426,
	-- fight sounds: assets/duels/audio/sfx/*.ogg from tools/duel_audio.py (hit_light -> HitLight, ...)
	HitLight = 84137447913392, HitHeavy = 111568886594647, Block = 96342804967027, Swing = 101613155750161, Step = 123016558972341, Dash = 73356776909119, Jump = 89650251440912, Land = 112334633578499, Shot = 105839099227065, Ult = 126757445128545, Ko = 91910027581226, Round = 130286986253135, Fight = 98947599524982,
	-- defence: parry.ogg, guard_break.ogg, throw.ogg, tech.ogg, burst.ogg
	Parry = 100051021613100, GuardBreak = 88364589662137, Throw = 108940262905337, Tech = 98767070257446, Burst = 103323818067255 }
-- SHOP: coins are earned in matches (saved per player, ServerScriptService.Duels.Profile) and spent on
-- cosmetics everyone sees: a BANNER (your colour on the versus and results screens) or a TITLE (a line under
-- your name there). Robux products are in DuelConfig.Products below.
DuelConfig.Shop = {
	VipBonus = 1.5, -- VIP: coins from matches x1.5
	StartCoins = 50,
	Rewards = { Win = 60, Loss = 15, Cpu = { Easy = 20, Normal = 35, Hard = 55 }, CpuLoss = 5, Tutorial = 100, Arcade = 300 },
	-- the label and colour on a shop card, by price (the first tier whose Min the price reaches). Items with no
	-- price (from a pass or a level) show Special. Only a label: every item is a cosmetic, none is random.
	Tiers = {
		{ Min = 300, Name = "EPIC", Color = rgb(246, 196, 72) },
		{ Min = 150, Name = "RARE", Color = rgb(92, 232, 246) },
		{ Min = 0, Name = "COMMON", Color = rgb(126, 122, 150) },
	},
	Special = { Name = "SPECIAL", Color = rgb(214, 52, 64) },
	Items = {
		{ Id = "BannerEmber", Kind = "Banner", Name = "EMBER BANNER", Price = 120, Color = rgb(226, 92, 40) },
		{ Id = "BannerTide", Kind = "Banner", Name = "TIDE BANNER", Price = 120, Color = rgb(40, 130, 210) },
		{ Id = "BannerJade", Kind = "Banner", Name = "JADE BANNER", Price = 160, Color = rgb(60, 170, 110) },
		{ Id = "BannerDusk", Kind = "Banner", Name = "DUSK BANNER", Price = 200, Color = rgb(130, 70, 200) },
		{ Id = "BannerGold", Kind = "Banner", Name = "GOLD BANNER", Price = 400, Color = rgb(236, 188, 60) },
		{ Id = "BannerNight", Kind = "Banner", Name = "MIDNIGHT BANNER", Price = 300, Color = rgb(30, 34, 70) },
		{ Id = "TitleRookie", Kind = "Title", Name = "SHRINE ROOKIE", Price = 60 },
		{ Id = "TitleLantern", Kind = "Title", Name = "LANTERN BEARER", Price = 150 },
		{ Id = "TitleStorm", Kind = "Title", Name = "EYE OF THE STORM", Price = 250 },
		{ Id = "TitleUnbroken", Kind = "Title", Name = "THE UNBROKEN", Price = 350 },
		{ Id = "TitleLast", Kind = "Title", Name = "LAST LANTERN", Price = 600 },
		-- not for coins: Source says where they come from (shown in the shop once owned)
		{ Id = "TitleVip", Kind = "Title", Name = "VIP", Source = "VIP pass" },
		{ Id = "BannerVip", Kind = "Banner", Name = "VIP BANNER", Color = rgb(246, 196, 72), Source = "VIP pass" },
		{ Id = "TitleFounder", Kind = "Title", Name = "FOUNDER", Source = "Founder Pack" },
		{ Id = "BannerFounder", Kind = "Banner", Name = "FOUNDER BANNER", Color = rgb(214, 52, 64), Source = "Founder Pack" },
	},
}

-- ROBUX PRODUCTS (master plan Phase 10). Every Id is 0 until you create it on the Creator Hub (Monetization >
-- Passes / Developer Products) and paste its id here. A product whose Id is 0 is HIDDEN: no button, no
-- "coming soon". Prices are never written here: the shop reads each player's live price from Roblox.
-- The server grants everything (ServerScriptService.Duels.Purchases: one ProcessReceipt, never twice).
-- No paid random items, ever. Nothing sold changes damage, health, speed, meter or matchmaking.
DuelConfig.Products = {
	Passes = {
		{ Key = "Vip", Id = 0, Name = "VIP", Lines = { "+50% COINS FROM EVERY MATCH", "VIP TITLE AND BANNER" }, Grants = { "TitleVip", "BannerVip" } },
		{ Key = "FighterPass", Id = 0, Name = "FIGHTER PASS", Lines = { "EVERY FUTURE FIGHTER", "ON RELEASE DAY", "(ALL 17 FIGHTERS STAY FREE)" } },
		-- RetireAt: os.time() after which it is no longer sold (owners keep it). 0 = no date set: not sold
		{ Key = "Founder", Id = 0, Name = "FOUNDER PACK", RetireAt = 0, Lines = { "FOUNDER TITLE AND BANNER" }, Grants = { "TitleFounder", "BannerFounder" } },
	},
	Coins = {
		{ Key = "Coins500", Id = 0, Coins = 500 },
		{ Key = "Coins1400", Id = 0, Coins = 1400 },
		{ Key = "Coins3200", Id = 0, Coins = 3200 },
		{ Key = "Coins7000", Id = 0, Coins = 7000 },
	},
}
-- is a pass on sale right now? (an id, and for a retiring one a date in the future)
function DuelConfig.PassOnSale(pass, now)
	if (tonumber(pass.Id) or 0) <= 0 then
		return false
	end
	if pass.RetireAt ~= nil then
		return (tonumber(pass.RetireAt) or 0) > (now or os.time())
	end
	return true
end
-- PROGRESSION (master plan Phase 9). Every number you may want to tune is here.
-- Pace: a 30-minute session (about 8 VS CPU matches, half won) earns about 160 coins from matches, about 100
-- from the three daily missions and 20-150 from the login gift: a 120-coin banner every session or so, the
-- dearest items over a week. Account level 2 needs one session; level 10 about two weeks of play.
DuelConfig.Progression = {
	-- account XP per finished match (no XP for a match under Profile.MinRewardSeconds, like coins)
	Xp = { Win = 120, Loss = 60, Cpu = { Easy = 60, Normal = 90, Hard = 120 }, CpuLoss = 30, ArcadeClear = 250, Tutorial = 150 },
	-- XP from level L to L+1 = LevelBase + (L - 1) * LevelStep
	LevelBase = 300,
	LevelStep = 60,
	MaxLevel = 100,
	LevelCoins = 25, -- every level up
	BigLevelEvery = 5, -- every 5th level: BigLevelCoins more
	BigLevelCoins = 75,
	LevelTitles = { [10] = "TitleLevel10", [25] = "TitleLevel25", [50] = "TitleLevel50" },
	-- fighter mastery: XP per match with that fighter; level L to L+1 costs MasteryBase + (L - 1) * MasteryStep
	Mastery = { Max = 20, Win = 100, Loss = 50, Base = 200, Step = 40, Coins = { [5] = 50, [10] = 75, [15] = 100 } },
	-- missions count in real matches (online, VS CPU, arcade); never "lose" or "buy"
	Missions = {
		Daily = 3,
		Weekly = 3,
		Rerolls = 1, -- free rerolls per day (daily missions only)
		Pool = {
			{ Id = "D_Play3", Every = "Daily", Text = "PLAY 3 MATCHES", Stat = "Matches", Goal = 3, Coins = 30, Xp = 100 },
			{ Id = "D_Win2", Every = "Daily", Text = "WIN 2 MATCHES", Stat = "Wins", Goal = 2, Coins = 40, Xp = 120 },
			{ Id = "D_Hits40", Every = "Daily", Text = "LAND 40 HITS", Stat = "Hits", Goal = 40, Coins = 30, Xp = 100 },
			{ Id = "D_Combo5", Every = "Daily", Text = "LAND A 5-HIT COMBO", Stat = "Combo5", Goal = 1, Coins = 35, Xp = 100 },
			{ Id = "D_Ult2", Every = "Daily", Text = "LAND 2 ULTIMATES", Stat = "Ults", Goal = 2, Coins = 40, Xp = 120 },
			{ Id = "D_Special10", Every = "Daily", Text = "HIT WITH ABILITIES 10 TIMES", Stat = "Specials", Goal = 10, Coins = 35, Xp = 100 },
			{ Id = "D_Stance15", Every = "Daily", Text = "LAND 15 HITS IN STANCE B", Stat = "StanceHits", Goal = 15, Coins = 35, Xp = 100 },
			{ Id = "D_Fighters2", Every = "Daily", Text = "PLAY 2 DIFFERENT FIGHTERS", Stat = "Fighters", Goal = 2, Coins = 30, Xp = 100 },
			{ Id = "W_Play15", Every = "Weekly", Text = "PLAY 15 MATCHES", Stat = "Matches", Goal = 15, Coins = 150, Xp = 500 },
			{ Id = "W_Win8", Every = "Weekly", Text = "WIN 8 MATCHES", Stat = "Wins", Goal = 8, Coins = 175, Xp = 600 },
			{ Id = "W_Hits300", Every = "Weekly", Text = "LAND 300 HITS", Stat = "Hits", Goal = 300, Coins = 150, Xp = 500 },
			{ Id = "W_Ult10", Every = "Weekly", Text = "LAND 10 ULTIMATES", Stat = "Ults", Goal = 10, Coins = 150, Xp = 500 },
			{ Id = "W_Fighters5", Every = "Weekly", Text = "PLAY 5 DIFFERENT FIGHTERS", Stat = "Fighters", Goal = 5, Coins = 150, Xp = 500 },
			{ Id = "W_Arcade", Every = "Weekly", Text = "CLEAR ARCADE MODE", Stat = "ArcadeClears", Goal = 1, Coins = 200, Xp = 600 },
			{ Id = "W_Combo5x5", Every = "Weekly", Text = "LAND 5 COMBOS OF 5+ HITS", Stat = "Combo5", Goal = 5, Coins = 150, Xp = 500 },
		},
	},
	-- login gifts: one step per day you play; the cycle never resets after a missed day
	Login = { 20, 25, 30, 40, 50, 60, 150 },
}
-- titles from progression (not for coins)
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel10", Kind = "Title", Name = "SHRINE REGULAR", Source = "Account level 10" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel25", Kind = "Title", Name = "LANTERN VETERAN", Source = "Account level 25" })
table.insert(DuelConfig.Shop.Items, { Id = "TitleLevel50", Kind = "Title", Name = "KEEPER OF THE FLAME", Source = "Account level 50" })
for _, r in ipairs(DuelConfig.Roster) do
	table.insert(DuelConfig.Shop.Items, { Id = "TitleMastery_" .. r.Name, Kind = "Title", Name = r.Name .. " MASTER", Source = r.Name .. " mastery 20" })
end

DuelConfig.ShopById = {}
for _, it in ipairs(DuelConfig.Shop.Items) do
	DuelConfig.ShopById[it.Id] = it
end
-- ARCADE: one fighter against a ladder of CPU opponents (all different, never yourself), each a full
-- best-of-three; a win moves you up, a loss lets you CONTINUE that stage. Clearing it pays Shop.Rewards.Arcade.
DuelConfig.Arcade = { Stages = 6, Levels = { "Easy", "Easy", "Normal", "Normal", "Hard", "Hard" } }

-- 8-bit music: assets/duels/audio/music/*.ogg from tools/duel_audio.py; 0 = not uploaded yet (silent)
-- music/*.ogg: menu, battle, victory, danger (the low-health heartbeat layer). A stage's own track goes in
-- its Maps/<Id>.lua Music (0 = it plays Battle).
DuelConfig.Music = { Menu = 100076501870659, Battle = 100975938417669, Victory = 137412367105791, Danger = 124465934085683 }

-- interface colours (pixel UI)
-- who is who: P1 / P2 tags over the fighters and their outlines. COLOUR-SAFE swaps to a pair told apart
-- with any colour vision (orange / sky blue); the tags always carry the text too, never colour alone
DuelConfig.PlayerColors = {
	Standard = { Color3.fromRGB(232, 64, 72), Color3.fromRGB(72, 132, 240) },
	Safe = { Color3.fromRGB(230, 159, 0), Color3.fromRGB(86, 180, 233) },
}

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
-- GAME-START INTRO (StarterPlayerScripts.Duels.IntroScene): plays once when you join, before the main menu.
-- Any key, click or tap skips it. The lines are typed one after the other; Heroes fighters flash past
-- (picked at random each time); the logo slams in; then the menu.
DuelConfig.Intro = {
	Enabled = true,
	Lines = { "EVERY SHRINE KEEPS A LANTERN.", "EVERY LANTERN WAITS FOR A FIGHTER." },
	Heroes = 3,
	Length = 7.2, -- seconds before it ends by itself
}
-- CPU opponents. React = seconds before it answers a swing; Guard / Evade = chance it blocks / dodges it;
-- Think = pause range between decisions; Finish = chance it carries a combo on to the next hit;
-- Plans = how many of its combo routes it knows; Ult = chance it fires a ready ultimate when close.
DuelConfig.Ai = {
	Default = "Normal",
	Order = { "Easy", "Normal", "Hard" },
	-- TRAINING: what the partner does (the pause menu cycles through these in this order)
	Modes = { "fight", "stand", "block", "guardafter", "guardrandom", "jump" },
	ModeNames = { fight = "FIGHT", stand = "STAND", block = "BLOCK ALL", guardafter = "BLOCK AFTER HIT", guardrandom = "BLOCK RANDOM", jump = "JUMP", swing = "SWING" },
	Levels = {
		-- Throw: chance to grab you when you sit in your guard at close range; Parry: share of its blocks that may
		-- parry (if the timing is right); Tech: chance to escape a throw; Burst: chance to burst out of a long combo
		Easy = { React = 0.6, Guard = 0.15, Evade = 0.05, Think = { 0.7, 1.4 }, Finish = 0.55, Plans = 2, Ult = 0.3, Throw = 0.15, Parry = 0, Tech = 0.1, Burst = 0 },
		Normal = { React = 0.4, Guard = 0.35, Evade = 0.12, Think = { 0.35, 0.9 }, Finish = 0.8, Plans = 4, Ult = 0.6, Throw = 0.45, Parry = 0.15, Tech = 0.3, Burst = 0.35 },
		Hard = { React = 0.22, Guard = 0.55, Evade = 0.2, Think = { 0.15, 0.5 }, Finish = 0.95, Plans = 6, Ult = 0.9, Throw = 0.75, Parry = 0.3, Tech = 0.55, Burst = 0.7 },
	},
}

-- Controls: default bindings for every action (players rebind them in SETTINGS > CONTROLS; saved per player).
-- Each action has a keyboard key and a gamepad button. Order = the list shown in the controls screen.
DuelConfig.Controls = {
	Order = { "Left", "Right", "Jump", "Down", "Light", "Heavy", "Block", "Dodge", "Ability1", "Ability2", "Ultimate", "Stance", "Burst", "Interact", "Pause" },
	Names = { Left = "MOVE LEFT", Right = "MOVE RIGHT", Jump = "JUMP", Down = "CROUCH", Light = "LIGHT ATTACK", Heavy = "HEAVY ATTACK",
		Block = "BLOCK", Dodge = "DASH / DODGE", Ability1 = "ABILITY 1", Ability2 = "ABILITY 2", Ultimate = "ULTIMATE", Stance = "SWITCH STANCE", Burst = "BURST (ESCAPE A COMBO)", Interact = "INTERACT", Pause = "PAUSE" },
	Keys = { Left = "A", Right = "D", Jump = "Space", Down = "S", Light = "J", Heavy = "K", Block = "L", Dodge = "LeftShift",
		Ability1 = "U", Ability2 = "I", Ultimate = "O", Stance = "Q", Burst = "G", Interact = "E", Pause = "P" },
	Pad = { Left = "DPadLeft", Right = "DPadRight", Jump = "ButtonA", Down = "DPadDown", Light = "ButtonX", Heavy = "ButtonY",
		Block = "ButtonL2", Dodge = "ButtonB", Ability1 = "ButtonR1", Ability2 = "ButtonL1", Ultimate = "ButtonR2", Stance = "ButtonL3", Burst = "ButtonR3", Interact = "ButtonSelect", Pause = "ButtonStart" },
	-- SETTINGS > ACCESS > ONE-HANDED KEYS: everything under the left hand (the gamepad is unchanged)
	OneHanded = { Left = "A", Right = "D", Jump = "W", Down = "S", Light = "F", Heavy = "R", Block = "LeftShift", Dodge = "Space",
		Ability1 = "One", Ability2 = "Two", Ultimate = "Three", Stance = "Q", Burst = "G", Interact = "E", Pause = "T" },
	-- keys nobody may bind (Roblox uses them)
	Reserved = { Escape = true, F9 = true, F10 = true, F11 = true, F12 = true, Slash = true, Backquote = true, Tab = true },
}

-- Match flow (online duels and VS CPU; TRAINING has no rounds). Seconds.
DuelConfig.Rounds = {
	ToWin = 2, -- best of three
	RoundTime = 60,
	VersusTime = 2.4, -- the versus screen before round 1
	IntroTime = 1.8, -- "ROUND n" ... "FIGHT!"
	KoTime = 3.2, -- the round's end: K.O. / TIME, the winner's pose
}

DuelConfig.PickCooldown = 0.4 -- seconds between fighter picks a player may send

-- Many matches on one server: each match instance (online pair, VS CPU, arcade, training, tutorial) gets its
-- own invisible stage, Spacing studs along X from the last, so up to Max run side by side.
DuelConfig.Matches = { Max = 20, Spacing = 500 }

-- ONLINE: waiting alone for an opponent, after this many seconds you are offered a CPU match instead
-- (always shown as a CPU). LEADERBOARDS: online wins and the best online win streak (Duels.Leaderboard)
DuelConfig.Online = {
	CpuOfferAfter = 20,
	Boards = { { Id = "Wins", Name = "ONLINE WINS", Store = "DuelBoardWins_v1" }, { Id = "Streak", Name = "BEST WIN STREAK", Store = "DuelBoardStreak_v1" } },
	BoardSize = 50, -- rows shown
	BoardRefresh = 120, -- seconds a fetched board is kept before asking the DataStore again
	BoardWriteGap = 60, -- seconds between one player's leaderboard writes (the last value always goes out)
}

-- KNOCKOUT: the second ruleset (Duel stays the default). Platforms, ring-outs, damage percent and lives.
-- Every Knockout number lives here, so tuning it never changes Duel. A map may give its own Knockout =
-- { HalfWidth, Platforms = { { X, Y, W } } }; otherwise Stage below is used.
DuelConfig.Knockout = {
	Lives = 3,
	Time = 240, -- seconds; at time: more lives wins, then lower damage, then sudden death
	SuddenDeath = { Percent = 150, Time = 60 }, -- one life each from this damage; still level after Time: a draw
	Growth = 80, -- knockback = knock * (1 + damage / Growth)
	Lift = 9, -- extra upward speed per step of growth, so heavy damage sends fighters up and out
	StunGrowth = 0.4, -- how much of the growth also lengthens the flight (the push), not the hitstun
	MaxScale = 4.5, -- knockback never grows past this many times the base
	MinFly = 0.25, -- shortest flight a hit gives at high damage (seconds)
	Stage = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 6 }, { X = 8, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 7 } } },
	Blast = { Side = 16, Top = 34, Bottom = -14 }, -- past the stage edge, above, below: a lost life
	Respawn = { Height = 12, Protect = 2, Sink = 1.5 }, -- the lantern platform: height over the stage, seconds, studs/s
	Air = { Jumps = 1, FastFall = 70, DodgeSpeed = 22, DropTime = 0.3 }, -- extra jumps, fast fall speed, air dodge, drop-through
	Recover = { Up = 56, Drift = 8 }, -- the recovery special (Rise, or an equal updraft): once per airtime
	RecoverName = "UPDRAFT", -- what fighters without Rise call their recovery
	Heat = { { 0, { 255, 255, 255 } }, { 60, { 255, 200, 60 } }, { 120, { 230, 50, 40 } } }, -- damage colours on the HUD
	Camera = { Margin = 8, MinScale = 2, MaxScale = 4 }, -- whole-number zoom steps between these pixel scales
}

-- Server checks on what clients send (Duels.Security)
DuelConfig.Security = {
	-- messages per second (refill) and burst, per player; extra messages are dropped
	Rates = {
		Combat = { 30, 60 }, -- Attack, Heavy, Special, Ultimate, Block, Dodge, Stance, Throw, Burst
		Menu = { 4, 10 }, -- picks, modes, shop, settings, rematch
		Default = { 10, 20 },
	},
	MaxStringLength = 40,
	-- a body its owner moves faster than this (studs/s, plus Slack studs per step) is put back where it was
	MaxSpeed = 70,
	Slack = 2,
	-- the tutorial pays only after this long in it with this many hits landed on the dummy
	TutorialMinSeconds = 45,
	TutorialMinHits = 8,
}

DuelConfig.LandTime = 0.1 -- how long the landing squat holds (DuelSheet's "land" animation)

-- ACHIEVEMENTS (PROFILE). Earned in the game from the saved numbers; Badge is the Roblox badge to award as
-- well (0 = not created yet: the achievement still counts in game, no badge is given). Stat:
--   Wins (all match wins)  BestCombo  BestStreak (real matches won in a row)  Endings (arcade endings seen)
--   Played (different fighters used in real matches)  Mastered (highest mastery level)  Level  Tutorial (0 / 1)
DuelConfig.Achievements = {
	{ Id = "FirstWin", Name = "FIRST LIGHT", Text = "Win a match", Stat = "Wins", Goal = 1, Badge = 0 },
	{ Id = "Wins10", Name = "TEN LANTERNS", Text = "Win 10 matches", Stat = "Wins", Goal = 10, Badge = 0 },
	{ Id = "Wins50", Name = "FIFTY LANTERNS", Text = "Win 50 matches", Stat = "Wins", Goal = 50, Badge = 0 },
	{ Id = "Combo10", Name = "TEN-HIT STRING", Text = "Land a 10-hit combo", Stat = "BestCombo", Goal = 10, Badge = 0 },
	{ Id = "Streak5", Name = "ON A ROLL", Text = "Win 5 matches in a row", Stat = "BestStreak", Goal = 5, Badge = 0 },
	{ Id = "Arcade1", Name = "FIRST ENDING", Text = "Clear ARCADE once", Stat = "Endings", Goal = 1, Badge = 0 },
	{ Id = "ArcadeAll", Name = "EVERY STORY TOLD", Text = "See every fighter's ending", Stat = "Endings", Goal = #DuelConfig.Roster, Badge = 0 },
	{ Id = "Played", Name = "WELL TRAVELLED", Text = "Play a match with every fighter", Stat = "Played", Goal = #DuelConfig.Roster, Badge = 0 },
	{ Id = "Master", Name = "TRUE MASTER", Text = "Reach mastery " .. DuelConfig.Progression.Mastery.Max .. " with a fighter", Stat = "Mastered", Goal = DuelConfig.Progression.Mastery.Max, Badge = 0 },
	{ Id = "Level10", Name = "RISING FLAME", Text = "Reach level 10", Stat = "Level", Goal = 10, Badge = 0 },
	{ Id = "Level50", Name = "ETERNAL FLAME", Text = "Reach level 50", Stat = "Level", Goal = 50, Badge = 0 },
	{ Id = "Student", Name = "GOOD STUDENT", Text = "Finish the TUTORIAL", Stat = "Tutorial", Goal = 1, Badge = 0 },
}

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
			Head = { X = 16, Y = 7, Size = 26 },
			Show = { Start = 12, Head = { X = 31, Y = 9, Size = 50 } },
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
["DuelSheet2"] = [==[--[[ GENERATED by tools/duel_fighters_v2.py from assets/duels/source/v2 (ART_SPEC.md): do not edit by hand.
	v2 fighter art: FrameW x FrameH frames, Cols x Cols per 1024 sheet (assets/duels/v2/fighter_NN_K.png), soles on
	row FootY, body on column CenterX, Ratio fighter pixels per arena pixel. No mirrored copies (SpriteSet flips).
	Fighters[n] = { Sheets = count, Scale (drawn size: the idle stands as tall as everyone), Head, Anims = { name -> { Loop, Impact?, Frames = { { sheet, cell } },
	Durations = { seconds per frame }, Events? = { [frame] = { "hit" | "step" | "swing" | "trail_on" | "trail_off" } } } } }
	Only fighters with the whole must-have list are here; the rest keep the old art. ]]
return {
	FrameW = 128,
	FrameH = 128,
	Cols = 8,
	FootY = 120,
	CenterX = 64,
	Ratio = 2,
	Fighters = {
		[1] = { -- 01_kaze
			Sheets = 1,
			Scale = 1.26, -- drawn this much larger so the idle stands 126 px tall like everyone
			Head = { X = 27, Y = 21, Size = 70 },
			Anims = {
				idleA = { Loop = true, Frames = { { 1, 0 }, { 1, 1 }, { 1, 2 }, { 1, 3 } }, Durations = { 0.125, 0.125, 0.125, 0.125 } },
				walkA = { Loop = true, Frames = { { 1, 4 }, { 1, 5 }, { 1, 6 }, { 1, 7 } }, Durations = { 0.0833, 0.0833, 0.0833, 0.0833 }, Events = { [1] = { "step" }, [3] = { "step" } } },
				walkbackA = { Loop = true, Frames = { { 1, 8 }, { 1, 9 }, { 1, 10 }, { 1, 11 } }, Durations = { 0.1, 0.1, 0.1, 0.1 }, Events = { [1] = { "step" }, [3] = { "step" } } },
				jump_start = { Loop = false, Frames = { { 1, 12 }, { 1, 13 }, { 1, 14 }, { 1, 15 } }, Durations = { 0.0625, 0.0625, 0.0625, 0.0625 } },
				rise = { Loop = false, Frames = { { 1, 16 } }, Durations = { 0.1 } },
				fall = { Loop = true, Frames = { { 1, 17 } }, Durations = { 0.125 } },
				land = { Loop = false, Frames = { { 1, 18 }, { 1, 19 }, { 1, 20 }, { 1, 21 } }, Durations = { 0.0625, 0.0625, 0.0625, 0.0625 } },
				crouch_idle = { Loop = true, Frames = { { 1, 22 }, { 1, 23 }, { 1, 24 }, { 1, 25 } }, Durations = { 0.1667, 0.1667, 0.1667, 0.1667 } },
				dodge_forward = { Loop = false, Frames = { { 1, 26 } }, Durations = { 0.0714 } },
				dodge_back = { Loop = false, Frames = { { 1, 27 } }, Durations = { 0.0714 } },
				J1 = { Loop = false, Impact = 1, Frames = { { 1, 28 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				J2 = { Loop = false, Impact = 1, Frames = { { 1, 29 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				J3 = { Loop = false, Impact = 2, Frames = { { 1, 30 }, { 1, 31 } }, Durations = { 0.0714, 0.0714 }, Events = { [1] = { "swing", "trail_on" }, [2] = { "hit" } } },
				Air = { Loop = false, Impact = 1, Frames = { { 1, 32 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				Air2 = { Loop = false, Impact = 1, Frames = { { 1, 33 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				Launch = { Loop = false, Impact = 1, Frames = { { 1, 34 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				Spike = { Loop = false, Impact = 1, Frames = { { 1, 35 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				special1 = { Loop = false, Impact = 1, Frames = { { 1, 36 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				special2 = { Loop = false, Impact = 1, Frames = { { 1, 37 } }, Durations = { 0.0714 }, Events = { [1] = { "hit" } } },
				ult_start = { Loop = false, Frames = { { 1, 38 } }, Durations = { 0.1 } },
				ult_loop = { Loop = true, Frames = { { 1, 39 }, { 1, 40 } }, Durations = { 0.0625, 0.0625 } },
				ult_end = { Loop = false, Impact = 2, Frames = { { 1, 41 }, { 1, 42 } }, Durations = { 0.0833, 0.0833 }, Events = { [1] = { "swing", "trail_on" }, [2] = { "hit" } } },
				block_hold = { Loop = true, Frames = { { 1, 43 } }, Durations = { 0.125 } },
				block_hit = { Loop = false, Frames = { { 1, 44 } }, Durations = { 0.0714 } },
				hurt_light = { Loop = false, Frames = { { 1, 45 } }, Durations = { 0.0833 } },
				hurt_heavy = { Loop = false, Frames = { { 1, 46 } }, Durations = { 0.0833 } },
				hurt_air = { Loop = false, Frames = { { 1, 47 } }, Durations = { 0.1 } },
				knockdown = { Loop = false, Frames = { { 1, 48 } }, Durations = { 0.1 } },
				getup = { Loop = false, Frames = { { 1, 49 } }, Durations = { 0.1 } },
				victory = { Loop = false, Frames = { { 1, 50 } }, Durations = { 0.125 } },
				defeat = { Loop = false, Frames = { { 1, 51 } }, Durations = { 0.125 } },
			},
		},
	},
}
]==],
["Endings"] = [==[--[[
	ENDINGS  (ReplicatedStorage.Duels.Endings)   each fighter's ARCADE ending: a few lines of story shown after
	clearing the ladder, then kept in the PROFILE gallery (Prog.Endings). Original writing; it follows each
	fighter's Lore in DuelConfig.Roster and the tournament's prize, the Last Lantern that grants one wish.
	Endings[NAME] = { Title = "...", Lines = { "...", "...", "..." } }
	Art: none yet. A still for each ending (ART_SPEC 3) would sit behind the text; until then the fighter's
	select art is shown.
]]
return {
	KAZE = { Title = "THE VILLAGE IN THE LANTERN", Lines = {
		"Kaze holds the Last Lantern up to the storm clouds and sees his village inside the flame, whole again.",
		"He does not make the wish. Ganto finds him at dawn, still holding it, and sits beside him without a word.",
		"\"It was already rebuilt,\" Kaze says at last. \"By the people who lived. I just never went back to look.\"",
	} },
	VOLT = { Title = "PAID IN FULL", Lines = {
		"The prize money clears the debt on the suit to the last coin.",
		"Volt opens the visor's memory and finds every fight he ever had, sent somewhere he does not recognise.",
		"He pulls the recorder out with his own hands. The visor still predicts punches. It just keeps them to itself now.",
	} },
	GANTO = { Title = "THE KEPT VOW", Lines = {
		"Ganto carries the Lantern back to the temple and sets it on the altar, unlit.",
		"\"A wish is a fist that never opens,\" he tells the young monks. \"We will keep this one closed.\"",
		"Outside, he catches sight of Grimhold at the broken gate, and for the first time, he walks over to talk.",
	} },
	ODO = { Title = "ROOTS", Lines = {
		"Odo plants the Lantern's ash in the heart of the forest, where the oldest tree fell last winter.",
		"By spring a sapling stands there, glowing faintly at night.",
		"Lin's charms hang from its first branch. For one whole season, none of them ring.",
	} },
	BRAKKA = { Title = "GRANDMOTHER'S TABLE", Lines = {
		"Brakka wins, and the first thing he does is cook for everyone he beat.",
		"Seiryu stays for seconds, and at last tells him about his grandmother's final: \"She won. I only stayed standing.\"",
		"The cleaver goes up above the hearth. Next spring Brakka plants trees in the wood his family cut, and Odo lets him.",
	} },
	SEIRYU = { Title = "THE LAST PAGE", Lines = {
		"Seiryu reads Pip's history of the tournament by lantern light, all the way through.",
		"They correct one word, then cross out the correction.",
		"\"Leave it,\" Seiryu says. \"The mistakes are how they will know it was true.\"",
	} },
	MARLO = { Title = "LIGHTS ON", Lines = {
		"Marlo spends the prize on lamps, one for every dark corner of the lantern district.",
		"The streets he used to run at night are full of people walking slowly.",
		"He still runs. Now it is only because he likes it.",
	} },
	NYX = { Title = "SIGNAL FOUND", Lines = {
		"Nyx traces Volt's stolen fight data to the betting tables under the shrine.",
		"Every rigged bet goes up on every screen in the city at once.",
		"Vesper watches the feed, laughs, and sends Nyx a job offer. Nyx deletes it. Twice.",
	} },
	HAYATE = { Title = "THE PASS STAYS OPEN", Lines = {
		"Hayate returns to the mountain pass with the Lantern strapped to the glaive.",
		"He hangs it at the top of the road, so travellers can find their way in the dark.",
		"For the first time, no one has to pass him. He waves them through.",
	} },
	LIN = { Title = "THE QUIET BELLS", Lines = {
		"Lin finally learns what the charms were warning her about: the wish itself.",
		"She seals the Lantern with a talisman of her own making and gives the key to Odo.",
		"Her bells are quiet now. Near Tesshin, they have started to ring softly, as if to say hello.",
	} },
	TINK = { Title = "OPEN WORKSHOP", Lines = {
		"Tink's inventions sell out on the first day. He gives the plans away on the second.",
		"Every child in the city builds a spark wrench that summer. Most of them work.",
		"He builds Volt a new visor, and this one records nothing at all.",
	} },
	AUREL = { Title = "FOR THE CROWN", Lines = {
		"Aurel kneels before the throne and offers the Lantern to the crown, as he swore he would.",
		"The queen asks what he would wish for. He finds he has no answer.",
		"He asks for leave instead, and rides out to find Grimhold, to finish a conversation they never started.",
	} },
	PIP = { Title = "THE HISTORY", Lines = {
		"Pip wins the tournament he came to write about, which makes for a very awkward final chapter.",
		"He writes it anyway, in the third person, and gives himself no dialogue at all.",
		"Seiryu reads it and says it is the best history ever written. Pip does not believe him.",
	} },
	GRIMHOLD = { Title = "THE GATE", Lines = {
		"Grimhold holds the Lantern and the old war burns in it, the gate breaking again and again.",
		"He does not wish it undone. He goes to the temple and rebuilds the gate, stone by stone, by hand.",
		"On the last day, Ganto lifts the final stone into place beside him.",
	} },
	TESSHIN = { Title = "THE RED THREAD", Lines = {
		"Tesshin follows the red thread to its end and finds Kage waiting at the edge of the shrine.",
		"Neither draws. The thread is cut clean between them, and Tesshin ties the two ends together again.",
		"He never says out loud who Kage was. He does not need to anymore.",
	} },
	KAGE = { Title = "SHADOW AND SHADOW", Lines = {
		"Kage takes the Lantern and walks into the shadows, and nobody sees which way.",
		"Days later, the Lantern turns up on Tesshin's doorstep, cold and unused.",
		"Tied around it is the other end of a red thread.",
	} },
	VESPER = { Title = "THE HOUSE ALWAYS WINS", Lines = {
		"Vesper wins, as the odds always said. Vesper set the odds.",
		"No wish is made. The Lantern goes back to the shrine, for twice its weight in gold.",
		"Then every fighter Vesper ever cheated is paid back in full, and left to wonder why.",
	} },
}
]==],
["FrameData"] = [==[--[[
	FRAME DATA  (ReplicatedStorage.Duels.FrameData)   the numbers TRAINING shows for each move
	Worked out from DuelConfig.Moves (never typed in by hand), in frames at 60 per second:
	  Startup   frames before the hit can land        Active   frames the hit can land in
	  Recovery  frames after, before you can act       Total
	  OnHit     your advantage if it hits at its first active frame (victim's hitstun minus what you still
	            have left of the move); + means you act first
	  OnBlock   the same when it is blocked (DuelConfig.Combat.Block.Stun)
	FrameData.Of(name) -> table | nil     FrameData.Text(name) -> "STARTUP 5  ACTIVE 4  ..." | ""
	FrameData.Sign(n) -> "+3" | "-7" | "0"
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local FrameData = {}
local FPS = 60

local function f(t)
	return math.floor((t or 0) * FPS + 0.5)
end

function FrameData.Of(name)
	local m = type(name) == "string" and DuelConfig.Moves[name]
	if not m then
		return nil
	end
	local left = m.Active + m.Recovery -- still to play once the first active frame connects
	local damage = m.Damage
	if m.Hits then
		damage = m.Damage * (m.Hits - 1) + (m.FinalDamage or m.Damage)
	end
	return {
		Name = name,
		Startup = f(m.Startup),
		Active = f(m.Active),
		Recovery = f(m.Recovery),
		Total = f(m.Startup) + f(m.Active) + f(m.Recovery),
		OnHit = f(m.HitStun) - f(left),
		OnBlock = f(DuelConfig.Combat.Block.Stun) - f(left),
		Damage = damage,
		Reach = m.Reach,
		Projectile = m.Shot ~= nil,
	}
end

function FrameData.Sign(n)
	if n > 0 then
		return "+" .. n
	end
	return tostring(n)
end

function FrameData.Text(name)
	local d = FrameData.Of(name)
	if not d then
		return ""
	end
	return string.format("STARTUP %d   ACTIVE %d   RECOVERY %d\nON HIT %s   ON BLOCK %s   DAMAGE %d",
		d.Startup, d.Active, d.Recovery, FrameData.Sign(d.OnHit), FrameData.Sign(d.OnBlock), d.Damage)
end

return FrameData
]==],
["Knockout"] = [==[--[[
	KNOCKOUT  (ReplicatedStorage.Duels.Knockout)   the shapes and sums of the KNOCKOUT ruleset, shared by the
	server (lives, ring-outs, knockback) and the clients (platforms, HUD, camera). Numbers: DuelConfig.Knockout.
	Positions are local to a match instance (x measured from its OriginX); the floor top is DuelConfig.Arena.FloorY.

	Knockout.Stage(mapId) -> { HalfWidth, Platforms = { { X, Y, W } } }   the map's own, or the default stage
	Knockout.Ground(stage, x, footY) -> surface y | nil   what the feet at (x, footY) stand on (floor or platform)
	Knockout.PlatformAt(stage, x, footY) -> platform | nil   the platform (not the floor) under those feet
	Knockout.Out(stage, x, y) -> bool   past a blast line: a lost life
	Knockout.Scale(percent) -> knockback multiplier   Knockout.Launch(info, percent) -> vx, vy, flight seconds
	Knockout.Heat(percent) -> Color3 (white, gold, red)   Knockout.Recovery(fighterId) -> the recovery's name
	Knockout.Leader(lives1, lives2, pct1, pct2) -> 1 | 2 | 0   who leads at time (0 = level: sudden death)
	Knockout.Zoom(spanX, spanY, viewW, viewH, pixel) -> whole-number pixel scale that keeps both in view
]]
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Maps = require(Duels:WaitForChild("Maps"))

local Knockout = {}
local K = DuelConfig.Knockout
local FEET = 0.35 -- how close above a surface the feet must be to stand on it

function Knockout.Stage(mapId)
	local m = Maps.Valid(mapId) and Maps.Get(mapId) or nil
	return (m and m.Knockout) or K.Stage
end

function Knockout.PlatformAt(stage, x, footY)
	for _, p in ipairs(stage.Platforms or {}) do
		if math.abs(x - p.X) <= p.W / 2 + 0.5 and footY >= p.Y - FEET and footY <= p.Y + FEET then
			return p
		end
	end
	return nil
end

function Knockout.Ground(stage, x, footY)
	local floor = DuelConfig.Arena.FloorY
	if math.abs(x) <= stage.HalfWidth + 1 and footY >= floor - FEET and footY <= floor + FEET then
		return floor
	end
	local p = Knockout.PlatformAt(stage, x, footY)
	return p and p.Y or nil
end

function Knockout.Out(stage, x, y)
	local B = K.Blast
	return math.abs(x) > stage.HalfWidth + B.Side or y > B.Top or y < B.Bottom
end

function Knockout.Scale(percent)
	return math.min(K.MaxScale, 1 + math.max(percent or 0, 0) / K.Growth)
end

-- the push a hit gives at this damage: sideways speed, upward speed, and how long the flight lasts
function Knockout.Launch(info, percent)
	local s = Knockout.Scale(percent)
	local grow = s - 1
	local vx = (info.Knock or 0) * s
	local up = info.KnockUp or 0
	local vy = up < 0 and up * s or up * s + K.Lift * grow -- spikes drive down harder; everything else lifts
	local fly = (info.HitStun or 0.4) * (1 + grow * K.StunGrowth)
	if grow > 0.5 then
		fly = math.max(fly, K.MinFly)
	end
	return vx, vy, fly
end

function Knockout.Heat(percent)
	local h = K.Heat
	percent = math.max(percent or 0, 0)
	local function col(c)
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	for i = 1, #h - 1 do
		local a, b = h[i], h[i + 1]
		if percent <= b[1] then
			local t = (percent - a[1]) / (b[1] - a[1])
			return col(a[2]):Lerp(col(b[2]), math.clamp(t, 0, 1))
		end
	end
	return col(h[#h][2])
end

function Knockout.Recovery(fighterId)
	local f = DuelConfig.Roster[fighterId or 0]
	local kit = f and f.Kit
	if kit then
		if kit.S1 == "Rise" then
			return kit.S1Name
		elseif kit.S2 == "Rise" then
			return kit.S2Name
		end
	end
	return K.RecoverName
end

function Knockout.Leader(l1, l2, p1, p2)
	if l1 ~= l2 then
		return l1 > l2 and 1 or 2
	end
	if math.abs((p1 or 0) - (p2 or 0)) > 1e-6 then
		return (p1 or 0) < (p2 or 0) and 1 or 2
	end
	return 0
end

function Knockout.Zoom(spanX, spanY, viewW, viewH, pixel)
	local C = K.Camera
	local best = C.MinScale
	for s = C.MaxScale, C.MinScale, -1 do
		local studsW = viewW / (s / pixel) -- (s screen pixels per art pixel; pixel studs per art pixel)
		local studsH = viewH / (s / pixel)
		if spanX + C.Margin * 2 <= studsW and spanY + C.Margin * 2 <= studsH then
			best = s
			break
		end
	end
	return best
end

return Knockout
]==],
["Maps"] = {
["GreatForge"] = [=[-- THE GREAT FORGE (atlas: assets/duels/maps/GreatForge.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "GreatForge",
	Name = "THE GREAT FORGE",
	Tagline = "Where the hammers never rest",
	Order = 6,
	Home = { "BRAKKA" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 139072693344357,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 20, 12, 12 }, { 48, 20, 16 }, { 96, 30, 20 }, { 170, 60, 24 }, { 240, 120, 40 }, { 30, 16, 14 } },
		Mid = { 40, 20, 18 },
		Floor = { { 70, 60, 60 }, { 250, 150, 50 }, { 36, 30, 30 } },
		Accent = { 250, 120, 40 },
		Backdrop = { 20, 12, 12 },
		Underfloor = { 24, 14, 12 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 16, Platforms = {} }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Panels", Layer = "Sky", Every = 96, W = 10, Color = { 38, 18, 16 } },
		{ Kind = "Band", Layer = "Sky", Y = 18, H = 8, Color = { 32, 16, 14 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 70, Max = 150, MinW = 10, MaxW = 16, Gap = { 40, 80 }, Color = { 42, 20, 18 }, Seed = 6, Z = 1 },
		{ Kind = "Blocks", Layer = "Mid", Min = 40, Max = 72, MinW = 50, MaxW = 80, Gap = { 40, 70 }, Color = { 52, 26, 22 }, Windows = { { 255, 150, 50 }, { 255, 204, 96 } }, Lit = 0.6, Seed = 2 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Flow", At = { { 108, 20, 5, 185 }, { 298, 20, 5, 185 }, { 468, 20, 5, 185 } }, Color = { 255, 240, 160 }, Speed = 40 },
		{ Kind = "Pulse", At = { { 52, 118, 56, 48 } }, Color = { 252, 120, 40 } },
		{ Kind = "Glow", Size = 14, Strength = 1, At = { { 80, 140 } } },
		{ Kind = "Sparks", From = { { 452, 147 }, { 460, 147 } }, Count = 14 },
		{ Kind = "Embers", Count = 12 },
	},
	Hazards = {},
}
]=],
["LanternShrine"] = [=[-- LANTERN SHRINE (ART_SPEC.md 2: assets/duels/source/maps/<folder>/atlas.png; Atlas 0 = flat-colour stand-ins below)
return {
	Id = "LanternShrine",
	Name = "LANTERN SHRINE",
	Tagline = "Where the Last Lantern waits",
	Order = 1,
	Home = { "KAZE", "TESSHIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 137449630362939,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 11, 10, 30 }, { 26, 22, 66 }, { 56, 33, 94 }, { 122, 44, 98 }, { 194, 69, 90 }, { 23, 14, 44 } },
		Mid = { 30, 18, 52 },
		Floor = { { 67, 61, 96 }, { 138, 132, 178 }, { 38, 34, 58 } },
		Accent = { 214, 52, 64 },
		Backdrop = { 11, 10, 30 },
		Underfloor = { 23, 14, 44 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = -8, Y = 4.5, W = 6 }, { X = 8, Y = 4.5, W = 6 }, { X = 0, Y = 9, W = 7 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Effects = {
		{ Kind = "Stars", Count = 14 },
		{ Kind = "Glow", Size = 9, Strength = 1, At = { { 150, 151 }, { 426, 151 } } }, -- stone lantern windows (MID pixels)
		{ Kind = "Glow", Size = 6, Strength = 0.7, At = { { 124, 93 }, { 152, 96 }, { 180, 89 }, { 397, 88 }, { 427, 94 }, { 456, 90 } } }, -- paper lanterns
		{ Kind = "Petals", Tree = { 526, 54, 34 }, Count = 12 }, -- cherry crown centre + radius (MID pixels)
		{ Kind = "Embers", From = { { 150, 151 }, { 426, 151 } }, Count = 6 },
	},
	Hazards = {},
}
]=],
["MountainPass"] = [=[-- MOUNTAIN PASS (atlas: assets/duels/maps/MountainPass.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "MountainPass",
	Name = "MOUNTAIN PASS",
	Tagline = "Cold dawn over the rope bridge",
	Order = 2,
	Home = { "HAYATE", "KAGE" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 111267528469669,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 40, 52, 92 }, { 78, 96, 148 }, { 150, 160, 196 }, { 226, 196, 186 }, { 244, 222, 200 }, { 60, 66, 96 } },
		Mid = { 52, 60, 90 },
		Floor = { { 120, 96, 72 }, { 176, 150, 112 }, { 64, 52, 44 } },
		Accent = { 220, 70, 60 },
		Backdrop = { 40, 52, 92 },
		Underfloor = { 30, 32, 48 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 15, Platforms = { { X = -6, Y = 5, W = 8 }, { X = 9, Y = 7.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 390, Y = 150, R = 20, Color = { 255, 238, 214 }, Halo = { 250, 200, 170 } },
		{ Kind = "Clouds", Layer = "Sky", Base = 118, Count = 5, R = 14, Color = { 246, 226, 214 }, T = 0.4 },
		{ Kind = "Ridge", Layer = "Sky", Height = 112, Freq = 0.018, Seed = 2, Color = { 104, 112, 156 }, Cap = { 232, 230, 242 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 70, Freq = 0.03, Seed = 7, Color = { 76, 84, 124 }, Cap = { 196, 200, 222 }, Z = 2 },
		{ Kind = "Ridge", Layer = "Mid", Height = 46, Freq = 0.025, Seed = 4, Color = { 52, 60, 90 } },
		{ Kind = "Trees", Layer = "Mid", Base = 188, Every = 34, H = 56, Color = { 34, 42, 64 }, Seed = 3 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Banners", At = { { 198, 99 }, { 374, 99 } }, H = 34, W = 7, Color = { 216, 74, 58 }, Trim = { 246, 226, 200 } },
		{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 514, 30 } } },
		{ Kind = "Snow", Count = 50 },
	},
	Hazards = {},
}
]=],
["NeonRooftops"] = [=[-- NEON ROOFTOPS (atlas: assets/duels/maps/NeonRooftops.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "NeonRooftops",
	Name = "NEON ROOFTOPS",
	Tagline = "Rain on the signs, trains below",
	Order = 3,
	Home = { "VOLT", "NYX", "TINK" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 75735030464540,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 10, 12, 28 }, { 18, 22, 48 }, { 30, 30, 72 }, { 56, 30, 90 }, { 26, 60, 96 }, { 14, 16, 34 } },
		Mid = { 22, 24, 52 },
		Floor = { { 52, 56, 80 }, { 92, 240, 246 }, { 28, 30, 44 } },
		Accent = { 92, 232, 246 },
		Backdrop = { 10, 12, 28 },
		Underfloor = { 14, 14, 24 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -9, Y = 5, W = 5 }, { X = 0, Y = 5, W = 5 }, { X = 9, Y = 5, W = 5 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 120, Y = 60, R = 14, Color = { 222, 228, 255 }, Halo = { 110, 100, 190 } },
		{ Kind = "Blocks", Layer = "Sky", Min = 50, Max = 130, MinW = 16, MaxW = 34, Gap = { 0, 4 }, Color = { 32, 34, 74 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 }, { 246, 210, 120 } }, Lit = 0.18, Seed = 11, Z = 1 },
		{ Kind = "Blocks", Layer = "Mid", Min = 30, Max = 100, MinW = 26, MaxW = 60, Gap = { 6, 20 }, Color = { 20, 22, 48 }, Windows = { { 92, 232, 246 }, { 246, 120, 200 } }, Lit = 0.12, Seed = 4 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Train", Y = 168, Length = 150, Speed = 70, Gap = 6, Color = { 40, 30, 70 }, Light = { 255, 226, 150 } },
		{ Kind = "Blink", Layer = "Sky", At = { { 50, 145 }, { 224, 121 }, { 261, 148 }, { 370, 146 }, { 476, 142 } }, Color = { 255, 60, 80 } },
		{ Kind = "Pulse", At = { { 149, 29, 28, 122 } }, Color = { 255, 90, 168 }, Flicker = true },
		{ Kind = "Pulse", At = { { 409, 49, 66, 36 } }, Color = { 90, 232, 246 } },
		{ Kind = "Blink", Layer = "Mid", At = { { 541, 18 } }, Color = { 255, 60, 80 } },
		{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 101, 88 }, { 125, 86 } } },
		{ Kind = "Glow", Size = 6, Strength = 0.8, At = { { 230, 84 }, { 275, 92 }, { 320, 92 }, { 365, 84 } }, Color = { 90, 232, 246 }, Core = { 210, 250, 255 } },
		{ Kind = "Rain", Count = 70 },
	},
	Hazards = {},
}
]=],
["OldWood"] = [=[-- THE OLD WOOD (atlas: assets/duels/maps/OldWood.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "OldWood",
	Name = "THE OLD WOOD",
	Tagline = "Roots older than the shrines",
	Order = 4,
	Home = { "ODO", "LIN" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 75802180340705,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 10, 24, 20 }, { 18, 44, 32 }, { 30, 70, 46 }, { 58, 104, 60 }, { 110, 150, 80 }, { 14, 26, 20 } },
		Mid = { 20, 40, 28 },
		Floor = { { 70, 52, 36 }, { 112, 150, 70 }, { 40, 30, 22 } },
		Accent = { 170, 230, 110 },
		Backdrop = { 10, 24, 20 },
		Underfloor = { 20, 16, 12 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -7, Y = 4.5, W = 6 }, { X = 7, Y = 4.5, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 440, Y = 52, R = 26, Color = { 200, 232, 150 }, T = 0.45, Halo = { 150, 200, 110 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 92, Freq = 0.05, Seed = 3, Color = { 26, 58, 40 } },
		{ Kind = "Trees", Layer = "Sky", Every = 22, H = 72, Color = { 20, 46, 32 }, Seed = 2, Z = 2 },
		{ Kind = "Trees", Layer = "Mid", Every = 110, H = 120, Shape = "Round", Color = { 16, 34, 24 }, Trunk = { 44, 32, 24 }, Seed = 8 },
		{ Kind = "Band", Layer = "Mid", Y = 178, H = 14, Color = { 24, 46, 30 } },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glow", Size = 7, Strength = 0.9, At = { { 322, 163 } } },
		{ Kind = "Glow", Size = 4, Strength = 0.7, At = { { 96, 182 }, { 112, 184 }, { 462, 183 }, { 476, 180 }, { 220, 184 } }, Color = { 90, 232, 200 }, Core = { 200, 255, 240 } },
		{ Kind = "Petals", Tree = { 500, 10, 40 }, Count = 8, Colours = { { 110, 180, 90 }, { 170, 230, 110 } } },
		{ Kind = "Fireflies", Count = 22 },
	},
	Hazards = {},
}
]=],
["PracticeHall"] = [=[-- PRACTICE HALL (atlas: assets/duels/maps/PracticeHall.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "PracticeHall",
	Name = "PRACTICE HALL",
	Tagline = "Distance markers every two studs",
	Order = 99,
	Training = true, -- TRAINING only
	Home = {  }, -- arcade: these fighters' home stage
	Rulesets = { Training = true },
	Art = {
		Atlas = 110531017652346,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 26, 28, 40 }, { 30, 32, 46 }, { 34, 36, 52 }, { 38, 40, 58 }, { 42, 44, 64 }, { 22, 24, 34 } },
		Mid = { 46, 48, 68 },
		Floor = { { 60, 62, 84 }, { 120, 124, 160 }, { 36, 38, 52 } },
		Accent = { 92, 232, 246 },
		Backdrop = { 26, 28, 40 },
		Underfloor = { 20, 20, 30 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Panels", Layer = "Sky", Every = 72, W = 8, Color = { 30, 32, 46 } },
		{ Kind = "Band", Layer = "Sky", Y = 120, H = 4, Color = { 50, 52, 74 } },
		{ Kind = "Band", Layer = "Mid", Y = 150, H = 42, Color = { 40, 42, 60 } },
		{ Kind = "Band", Layer = "Mid", Y = 150, H = 2, Color = { 92, 232, 246 }, T = 0.5 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glow", Size = 9, Strength = 0.8, At = { { 226, 169 }, { 364, 169 } } },
		{ Kind = "Grid", Every = 20 },
	},
	Hazards = {},
}
]=],
["SunwingKeep"] = [=[-- SUNWING KEEP (atlas: assets/duels/maps/SunwingKeep.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "SunwingKeep",
	Name = "SUNWING KEEP",
	Tagline = "Banners above the clouds",
	Order = 8,
	Home = { "AUREL", "SEIRYU", "PIP" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 98240996543953,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 120, 170, 230 }, { 160, 200, 240 }, { 200, 224, 246 }, { 236, 240, 250 }, { 250, 246, 236 }, { 140, 160, 190 } },
		Mid = { 210, 214, 226 },
		Floor = { { 200, 196, 186 }, { 246, 240, 228 }, { 150, 146, 140 } },
		Accent = { 246, 196, 72 },
		Backdrop = { 120, 170, 230 },
		Underfloor = { 110, 120, 140 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 14, Platforms = { { X = -8, Y = 6, W = 6 }, { X = 8, Y = 6, W = 6 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 470, Y = 60, R = 22, Color = { 255, 250, 232 }, Halo = { 250, 240, 200 } },
		{ Kind = "Clouds", Layer = "Sky", Base = 150, Count = 4, R = 12, Color = { 255, 255, 255 }, T = 0.3, Seed = 12 },
		{ Kind = "Clouds", Layer = "Sky", Base = 172, Count = 10, R = 24, Color = { 222, 230, 248 }, Seed = 4, Z = 2 },
		{ Kind = "Blocks", Layer = "Mid", Min = 60, Max = 140, MinW = 18, MaxW = 28, Gap = { 50, 110 }, Color = { 168, 174, 200 }, Windows = { { 90, 100, 132 } }, Lit = 0.3, Flags = { 246, 196, 72 }, Seed = 7 },
		{ Kind = "Band", Layer = "Mid", Y = 172, H = 20, Color = { 150, 156, 182 } },
		{ Kind = "Blocks", Layer = "Mid", Base = 172, Min = 6, Max = 6, MinW = 8, MaxW = 8, Gap = { 6, 6 }, Color = { 150, 156, 182 }, Seed = 1 },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glint", At = { { 422, 51 }, { 482, 51 } }, Color = { 255, 248, 200 } },
		{ Kind = "Banners", At = { { 198, 63 }, { 342, 63 } }, H = 46, W = 9, Color = { 36, 66, 140 }, Trim = { 232, 196, 90 } },
		{ Kind = "Petals", Tree = { 288, 10, 280 }, Count = 10, Colours = { { 255, 255, 255 }, { 246, 220, 140 } } },
	},
	Hazards = {},
}
]=],
["TempleGate"] = [=[-- BROKEN TEMPLE GATE (atlas: assets/duels/maps/TempleGate.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "TempleGate",
	Name = "BROKEN TEMPLE GATE",
	Tagline = "The bells still ring at sunset",
	Order = 5,
	Home = { "GANTO", "GRIMHOLD" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 111705874285843,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 60, 30, 50 }, { 140, 60, 60 }, { 214, 110, 60 }, { 246, 170, 80 }, { 250, 210, 120 }, { 70, 40, 40 } },
		Mid = { 90, 44, 44 },
		Floor = { { 150, 110, 80 }, { 230, 190, 120 }, { 80, 56, 44 } },
		Accent = { 246, 196, 72 },
		Backdrop = { 60, 30, 50 },
		Underfloor = { 40, 24, 24 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 13, Platforms = { { X = 0, Y = 5, W = 10 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Disc", Layer = "Sky", X = 288, Y = 150, R = 36, Color = { 255, 226, 140 }, Halo = { 250, 170, 90 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 62, Freq = 0.02, Seed = 5, Color = { 122, 58, 66 } },
		{ Kind = "Ridge", Layer = "Sky", Height = 36, Freq = 0.035, Seed = 9, Color = { 92, 42, 52 }, Z = 2 },
		{ Kind = "Trees", Layer = "Mid", Every = 90, H = 60, Shape = "Round", Color = { 62, 30, 34 }, Seed = 3 },
		{ Kind = "Pagoda", Layer = "Mid", X = 96, W = 84, Tiers = 4, Color = { 72, 34, 36 }, Roof = { 48, 22, 26 }, Window = { 246, 196, 72 } },
		{ Kind = "Gate", Layer = "Mid", X = 430, W = 110, H = 118, Color = { 112, 40, 36 }, Roof = { 60, 26, 26 } },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glint", At = { { 478, 96 } }, Color = { 255, 236, 170 } },
		{ Kind = "Petals", Tree = { 56, 52, 34 }, Count = 12, Colours = { { 232, 90, 42 }, { 252, 160, 74 }, { 168, 42, 30 } } },
		{ Kind = "Glow", Size = 8, Strength = 1, At = { { 140, 158 } } },
		{ Kind = "Embers", Count = 10 },
	},
	Hazards = {},
}
]=],
["Undershrine"] = [=[-- THE UNDERSHRINE (atlas: assets/duels/maps/Undershrine.png from tools/map_art.py; Scenery below is the stand-in if Atlas is 0)
return {
	Id = "Undershrine",
	Name = "THE UNDERSHRINE",
	Tagline = "Every lantern hides a wager",
	Order = 7,
	Home = { "VESPER", "MARLO" }, -- arcade: these fighters' home stage
	Rulesets = { Duel = true, Knockout = true },
	Art = {
		Atlas = 139684677934869,
		Sky = { 0, 0, 576, 256 },
		Mid = { 0, 256, 576, 192 },
		Floor = { 0, 448, 576, 64 },
		Cloud = { 576, 0, 448, 40 },
		Fog = { 576, 40, 448, 24 },
		FeetRow = 9, -- the floor image row feet stand on
		SkyTop = 195, -- sky image rows above the floor image's top edge
	},
	Palette = {
		Sky = { { 16, 10, 18 }, { 36, 20, 34 }, { 60, 30, 48 }, { 96, 44, 56 }, { 140, 70, 56 }, { 24, 14, 22 } },
		Mid = { 40, 24, 36 },
		Floor = { { 80, 46, 40 }, { 200, 150, 80 }, { 40, 24, 24 } },
		Accent = { 240, 180, 80 },
		Backdrop = { 16, 10, 18 },
		Underfloor = { 18, 10, 14 },
	},
	Preview = { Thumb = 0 },
	Music = 0,
	Ambience = 0,
	Duel = { HalfWidth = 19, FloorY = 0, Spawns = { -7, 7 }, Platforms = {} },
	Knockout = { HalfWidth = 12, Platforms = { { X = -7, Y = 4, W = 5 }, { X = 7, Y = 4, W = 5 }, { X = -3, Y = 8.5, W = 4 }, { X = 3, Y = 8.5, W = 4 } } }, -- platforms { X, Y, W } (Duels.Knockout)
	Scenery = { -- drawn while Atlas = 0 (Duels.Scenery)
		{ Kind = "Ridge", Layer = "Sky", Height = 50, Freq = 0.04, Seed = 6, Color = { 46, 26, 40 } },
		{ Kind = "Ridge", Layer = "Sky", Down = true, Height = 70, Freq = 0.07, Seed = 2, Color = { 20, 12, 20 }, Z = 2 },
		{ Kind = "Panels", Layer = "Mid", Every = 144, W = 14, Color = { 48, 28, 38 } },
		{ Kind = "Lanterns", Layer = "Mid", At = { { 100, 60 }, { 200, 50 }, { 288, 44 }, { 376, 50 }, { 476, 60 } }, Color = { 170, 70, 50 }, Rope = { 60, 34, 30 } },
	},
	Effects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)
		{ Kind = "Glint", At = { { 472, 86 } }, Color = { 255, 250, 220 } },
		{ Kind = "Glow", Size = 6, Strength = 0.9, At = { { 181, 93 }, { 233, 103 }, { 287, 106 }, { 338, 102 }, { 390, 91 }, { 193, 128 }, { 255, 132 }, { 316, 132 }, { 378, 127 } } },
		{ Kind = "Fireflies", Count = 12 },
	},
	Hazards = {},
}
]=],
["__init"] = [==[--[[
	MAPS  (ReplicatedStorage.Duels.Maps)   every stage, one module per map (children of this module)
	Each map module returns:
	  Id, Name, Tagline, Order, Training (only for TRAINING), Home = { fighter names whose arcade stage it is }
	  Rulesets = { Duel = true, Knockout = true }
	  Art = { Atlas = image id (0 = not uploaded: flat-colour stand-ins in Palette), plus the atlas rects
	          Sky Mid Floor Cloud Fog (the shared ART_SPEC layout unless a map says otherwise) }
	  Palette = { Sky = { 6 colours, top to bottom }, Mid, Floor = { top, edge, under }, Accent, Backdrop, Underfloor }
	  Preview = { Thumb = image id (0 = drawn from the palette) }   Music, Ambience = sound ids (0 = silent)
	  Duel = { HalfWidth, FloorY, Spawns, Platforms = {} }   (Ranked duels are flat with walls)
	  Knockout = { HalfWidth, Platforms = { { X, Y, W } } }   the KNOCKOUT stage: a floor HalfWidth each side of the
	             centre with open edges, and thin platforms you can jump up through and drop down through
	  Scenery = { shapes }   what is drawn while Atlas = 0 (Duels.Scenery: Disc, Ridge, Blocks, Trees, Gate, Pagoda...)
	  Effects = { { Kind = "Petals" | "Embers" | "Glow" | "Rain" | "Snow" | "Fireflies" | "Sparks" | "Stars", ... } }
	  Hazards = {}   (off by default; Phase 7)
	The server builds collision from Duel; the client draws from Art / Palette / Effects.

	Maps.Get(id) -> map (the default for an unknown id)   Maps.Valid(id) -> bool   Maps.List(opts) -> { maps }
	  opts: { Training = true } includes the practice hall; otherwise only fight stages, by Order
	Maps.HomeOf(fighterName) -> map id   Maps.Default
]]
local Maps = { Default = "LanternShrine", ById = {} }

for _, m in ipairs(script:GetChildren()) do
	if m:IsA("ModuleScript") then
		local d = require(m)
		Maps.ById[d.Id] = d
	end
end

function Maps.Valid(id)
	return type(id) == "string" and Maps.ById[id] ~= nil
end

function Maps.Get(id)
	return Maps.ById[id] or Maps.ById[Maps.Default]
end

function Maps.List(opts)
	local out = {}
	for _, m in pairs(Maps.ById) do
		if not m.Training or (opts and opts.Training) then
			table.insert(out, m)
		end
	end
	table.sort(out, function(a, b)
		return a.Order < b.Order
	end)
	return out
end

function Maps.HomeOf(name)
	for _, m in pairs(Maps.ById) do
		for _, h in ipairs(m.Home or {}) do
			if h == name then
				return m.Id
			end
		end
	end
	return Maps.Default
end

return Maps
]==]
},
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
]==],
["Moves"] = [==[--[[
	MOVES  (ReplicatedStorage.Duels.Moves)
	The move rules every machine agrees on: which attack a press becomes (the J1 -> J2 -> J3 chain, air
	attack), what may cancel what, which sheet frame a move shows at a moment, and how a move carries the body.
	The server uses it to decide; the client uses it to show the move at once; the CPU partner uses it to play.

	Moves.Get(name) -> move def (DuelConfig.Moves)
	Moves.Special(fighterId, slot) -> move name ("Dash" | "Wave" | "Rise"), display name
	Moves.NextLight(prevMove, sincePrev, airborne) -> "J1" | "J2" | "J3" | "Air" | "Air2"
	Moves.Heavy(airborne) -> "Launch" (ground launcher) | "Spike" (air slam)
	Moves.CanCancel(prevMove, sincePrev, newMove) -> bool   (a light attack's follow-through can be cut short)
	Moves.Frame(anims, name, age) -> sheet frame number
	Moves.Drive(name, age) -> forward speed (studs/s) the attacker moves at, and an upward kick (once, at Startup)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local Moves = {}
local M = DuelConfig.Moves
local CB = DuelConfig.Combat

function Moves.Get(name)
	return M[name]
end

function Moves.Special(fighterId, slot)
	local r = DuelConfig.Roster[fighterId] or DuelConfig.Roster[1]
	if slot == 1 then
		return r.Kit.S1, r.Kit.S1Name
	end
	return r.Kit.S2, r.Kit.S2Name
end

-- the next light attack: J2 after J1 and J3 after J2, if the press lands after the impact and before the
-- follow-through plus the chain window ends; otherwise the chain starts over
function Moves.NextLight(prev, since, airborne)
	local m = prev and M[prev]
	local chained = m and m.Light and not m.Final and since
		and since >= m.Startup + m.Active - 0.02 and since <= DuelConfig.MoveTime(m) + CB.ChainWindow
	if airborne then
		return (chained and prev == "Air") and "Air2" or "Air"
	end
	if chained and not m.Air then
		return prev == "J1" and "J2" or "J3"
	end
	return "J1"
end

function Moves.Heavy(airborne)
	return airborne and "Spike" or "Launch"
end

-- may newMove start while prevMove is still going? Light chains, and specials / the ultimate out of a light
-- attack, once its hit has had its chance
function Moves.CanCancel(prev, since, new)
	local m, n = M[prev], M[new]
	if not (m and n and since) then
		return false
	end
	if since >= DuelConfig.MoveTime(m) then
		return true
	end
	if not m.Light or since < m.Startup + m.Active - 0.02 then
		return false
	end
	if n.Light then
		return (new == "J2" or new == "J3" or new == "Air2") and Moves.NextLight(prev, since, m.Air) == new
	end
	return n.Heavy or n.Special or n.Ultimate or false
end

local function pick(list, k)
	return list[math.clamp(math.floor(k * #list) + 1, 1, #list)]
end

function Moves.Frame(anims, name, age)
	local m = M[name]
	local entry
	if age < m.Startup then
		entry = pick(m.Pre, age / m.Startup)
	elseif age < m.Startup + m.Active then
		local into = age - m.Startup
		entry = m.Hit[math.floor(into * 16) % #m.Hit + 1] -- active frames cycle at 16 fps (ultimate flurry)
	else
		entry = pick(m.Post, (age - m.Startup - m.Active) / m.Recovery)
	end
	local def = anims[entry[1]] or anims.attack
	return def.Frames[math.clamp(entry[2], 1, #def.Frames)]
end

function Moves.Drive(name, age)
	local m = M[name]
	if not m then
		return 0, 0
	end
	local speed = 0
	if m.Lunge and age < m.Startup + m.Active then
		local dur = m.Sweep and m.Active or (m.Startup + m.Active)
		local from = m.Sweep and m.Startup or 0
		if age >= from then
			speed = m.Lunge / dur
		end
	end
	return speed, m.Jump or 0
end

return Moves
]==],
["Progression"] = [==[--[[
	PROGRESSION  (ReplicatedStorage.Duels.Progression)   the rules of levels, mastery, missions and login gifts
	Pure functions: the server (Duels.Progress) changes the numbers, the client only shows them. Tuning is in
	DuelConfig.Progression.

	Saved in the profile as Prog (SchemaVersion 4; older profiles start from Progression.Blank()):
	  Xp            total account XP (the level is worked out from it, never saved twice)
	  Mastery       { FIGHTERNAME = total XP with that fighter }
	  Day, Daily    the UTC day the daily missions are for, and { { Id, N, F = { NAME = true } } }
	  Week, Weekly  the week (Monday to Sunday, UTC) the weekly missions are for, and the same list
	  Rerolls       free daily rerolls left today
	  LoginDay      the last UTC day a login gift was given;  LoginStep  1..#Login, the last gift given
	  Stats         { Played = { NAME = real matches }, BestCombo, Streak, BestStreak,      (PROFILE card)
	                  OnlineWins, OnlineStreak, OnlineBest }  (online against players only: the LEADERBOARDS)
	  Endings       { NAME = true } arcade endings seen      Ach   { achievementId = true } earned
	  (Stats, Endings and Ach are newer fields: a record without them starts them empty; nothing else changes)

	Progression.LevelOf(xp)   -> level, xp into this level, xp needed for the next (0 at max)
	Progression.MasteryOf(xp) -> the same for fighter mastery
	Progression.Day(t), Progression.Week(day)
	Progression.Mission(id)   -> pool entry
	Progression.Pick(every, n, avoid) -> n mission ids from the pool (none in avoid)
	Progression.Clean(t)      -> a safe Prog table from anything saved
	Progression.Favourite(g)  -> the most-played fighter's name (or nil), matches
	Progression.AchValue(stat, g, wins, tutorialDone) -> the number an achievement compares with its Goal
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))

local Progression = {}
local P = DuelConfig.Progression

local byId = {}
for _, m in ipairs(P.Missions.Pool) do
	byId[m.Id] = m
end
local names = {}
for _, r in ipairs(DuelConfig.Roster) do
	names[r.Name] = true
end

function Progression.Mission(id)
	return byId[id]
end

local function curve(xp, base, step, max)
	xp = math.max(0, math.floor(tonumber(xp) or 0))
	local level = 1
	while level < max do
		local need = base + (level - 1) * step
		if xp < need then
			return level, xp, need
		end
		xp -= need
		level += 1
	end
	return max, 0, 0
end

function Progression.LevelOf(xp)
	return curve(xp, P.LevelBase, P.LevelStep, P.MaxLevel)
end

function Progression.MasteryOf(xp)
	local M = P.Mastery
	return curve(xp, M.Base, M.Step, M.Max)
end

function Progression.Day(t)
	return math.floor((t or os.time()) / 86400)
end

-- day 0 (1 Jan 1970) was a Thursday: +3 makes weeks start on Monday
function Progression.Week(day)
	return math.floor((day + 3) / 7)
end

function Progression.Pick(every, n, avoid, rng)
	local bag = {}
	for _, m in ipairs(P.Missions.Pool) do
		if m.Every == every and not (avoid and avoid[m.Id]) then
			table.insert(bag, m.Id)
		end
	end
	local out = {}
	for _ = 1, math.min(n, #bag) do
		local i = rng and rng:NextInteger(1, #bag) or math.random(1, #bag)
		table.insert(out, table.remove(bag, i))
	end
	return out
end

function Progression.Blank()
	return { Xp = 0, Mastery = {}, Day = -1, Daily = {}, Week = -1, Weekly = {}, Rerolls = 0, LoginDay = -1, LoginStep = 0,
		Stats = { Played = {}, BestCombo = 0, Streak = 0, BestStreak = 0, OnlineWins = 0, OnlineStreak = 0, OnlineBest = 0 }, Endings = {}, Ach = {} }
end

local achById = {}
for _, a in ipairs(DuelConfig.Achievements) do
	achById[a.Id] = a
end

function Progression.Favourite(g)
	local best, n = nil, 0
	for name, c in pairs(g.Stats and g.Stats.Played or {}) do
		if c > n or (c == n and best and name < best) then
			best, n = name, c
		end
	end
	return best, n
end

local function size(t)
	local n = 0
	for _ in pairs(t or {}) do
		n += 1
	end
	return n
end

function Progression.AchValue(stat, g, wins, tutorialDone)
	local st = g.Stats or {}
	if stat == "Wins" then
		return wins or 0
	elseif stat == "BestCombo" then
		return st.BestCombo or 0
	elseif stat == "BestStreak" then
		return st.BestStreak or 0
	elseif stat == "Endings" then
		return size(g.Endings)
	elseif stat == "Played" then
		return size(st.Played)
	elseif stat == "Mastered" then
		local top = 0
		for _, xp in pairs(g.Mastery or {}) do
			top = math.max(top, (Progression.MasteryOf(xp)))
		end
		return top
	elseif stat == "Level" then
		return (Progression.LevelOf(g.Xp or 0))
	elseif stat == "Tutorial" then
		return tutorialDone and 1 or 0
	end
	return 0
end

local function int(v, lo, hi, default)
	if type(v) ~= "number" or v ~= v then
		return default
	end
	return math.clamp(math.floor(v), lo, hi)
end

local function cleanList(list, every, max)
	local out, seen = {}, {}
	if type(list) ~= "table" then
		return out
	end
	for _, e in ipairs(list) do
		local m = type(e) == "table" and byId[e.Id]
		if m and m.Every == every and not seen[m.Id] and #out < max then
			seen[m.Id] = true
			local c = { Id = m.Id, N = int(e.N, 0, m.Goal, 0) }
			if m.Stat == "Fighters" then
				c.F = {}
				if type(e.F) == "table" then
					for k, v in pairs(e.F) do
						if v == true and names[k] then
							c.F[k] = true
						end
					end
				end
			end
			table.insert(out, c)
		end
	end
	return out
end

function Progression.Clean(t)
	local out = Progression.Blank()
	if type(t) ~= "table" then
		return out
	end
	local BIG = 2 ^ 40
	out.Xp = int(t.Xp, 0, BIG, 0)
	if type(t.Mastery) == "table" then
		for k, v in pairs(t.Mastery) do
			if names[k] then
				out.Mastery[k] = int(v, 0, BIG, 0)
			end
		end
	end
	out.Day = int(t.Day, -1, BIG, -1)
	out.Week = int(t.Week, -1, BIG, -1)
	out.Daily = cleanList(t.Daily, "Daily", P.Missions.Daily)
	out.Weekly = cleanList(t.Weekly, "Weekly", P.Missions.Weekly)
	out.Rerolls = int(t.Rerolls, 0, P.Missions.Rerolls, 0)
	out.LoginDay = int(t.LoginDay, -1, BIG, -1)
	out.LoginStep = int(t.LoginStep, 0, #P.Login, 0)
	local s = type(t.Stats) == "table" and t.Stats or {}
	out.Stats.BestCombo = int(s.BestCombo, 0, 9999, 0)
	out.Stats.Streak = int(s.Streak, 0, BIG, 0)
	out.Stats.BestStreak = math.max(int(s.BestStreak, 0, BIG, 0), out.Stats.Streak)
	out.Stats.OnlineWins = int(s.OnlineWins, 0, BIG, 0)
	out.Stats.OnlineStreak = int(s.OnlineStreak, 0, BIG, 0)
	out.Stats.OnlineBest = math.max(int(s.OnlineBest, 0, BIG, 0), out.Stats.OnlineStreak)
	if type(s.Played) == "table" then
		for k, v in pairs(s.Played) do
			if names[k] then
				out.Stats.Played[k] = int(v, 0, BIG, 0)
			end
		end
	end
	for _, field in ipairs({ "Endings", "Ach" }) do
		if type(t[field]) == "table" then
			for k, v in pairs(t[field]) do
				if v == true and (field == "Endings" and names[k] or field == "Ach" and achById[k]) then
					out[field][k] = true
				end
			end
		end
	end
	return out
end

return Progression
]==],
["Scenery"] = [==[--[[
	SCENERY  (ReplicatedStorage.Duels.Scenery)   a stage drawn from shapes, for maps whose atlas is not uploaded
	Each map's Scenery list (Maps/<Id>.lua) names shapes; this module turns them into flat rectangles in art
	pixels, so the stage looks like a place (mountains, a city, a forest, a gate...) instead of colour bands.
	It makes no instances: ArenaView draws the rectangles at full detail behind the fighters, MapSelect draws
	the same rectangles coarser for its previews. The same map always gives the same picture (no randomness).

	Scenery.Rects(map, detail) -> { { Layer = "Sky" | "Mid" | "Floor", X, Y, W, H, Color = {r, g, b}, T, Z }, ... }
	  detail 1 = every pixel column (the arena); 2, 3... = coarser (previews). Z: 0 sky, 1 far, 2 near.
	Rows: Sky rows run from the top of the sky image (the horizon, where the floor starts, is Art.SkyTop);
	Mid rows from the top of the middle layer (its bottom row, Art.Mid[4], is the floor line).

	Shapes (every field but Kind has a default):
	  Disc     { Layer, X, Y, R, Color, Halo }                 a sun or moon (Halo: a soft ring around it)
	  Ridge    { Layer, Base, Height, Freq, Seed, Color, Cap, Down }   mountains / hills / tree lines; Cap tints
	           the peaks (snow); Down hangs it from the top (stalactites)
	  Blocks   { Layer, Base, Min, Max, MinW, MaxW, Gap, Color, Windows, Lit, Seed, Flags }   buildings, towers;
	           Windows = { colours } lights a share (Lit) of them; Flags = colour puts a pennant on each roof
	  Trees    { Layer, Base, Every, H, Color, Shape = "Pine" | "Round", Trunk, Seed }
	  Gate     { Layer, X, Base, W, H, Color, Roof }           two posts and two beams
	  Pagoda   { Layer, X, Base, W, Tiers, Color, Roof, Window }
	  Clouds   { Layer, Base, Count, R, Color, T, Seed }
	  Band     { Layer, Y, H, Color, T }                       a plain strip (haze, a wall, a rope)
	  Panels   { Layer, Every, W, Color, T }                   upright beams across the whole layer
	  Lanterns { Layer, At = { { x, y } }, Color, Rope }       hanging lanterns on strings from the top
]]
local Scenery = {}

local function lerp(a, b, t)
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
Scenery.Lerp = lerp

-- smooth, repeatable bumps in -1..1
local function wave(x, freq, seed)
	return (math.sin(x * freq + seed) + 0.5 * math.sin(x * freq * 2.3 + seed * 1.7) + 0.25 * math.sin(x * freq * 5.1 + seed * 0.3)) / 1.75
end

-- a tiny repeatable random stream (no Random object: shared code, same picture everywhere)
local function stream(seed)
	local s = (seed or 1) * 7919 % 2147483647
	if s == 0 then
		s = 1
	end
	return function(a, b)
		s = s * 16807 % 2147483647
		local u = s / 2147483647
		return a + (b - a) * u
	end
end

function Scenery.Rects(map, detail)
	detail = math.max(1, math.floor(detail or 1))
	local out = {}
	local art, pal = map.Art, map.Palette
	local W, SH, MH, FH = art.Sky[3], art.Sky[4], art.Mid[4], art.Floor[4]
	local horizon = art.SkyTop
	local size = { Sky = { W, SH }, Mid = { art.Mid[3], MH }, Floor = { art.Floor[3], FH } }
	local function rect(layer, x, y, w, h, c, t, z)
		local sz = size[layer]
		if not (sz and w > 0 and h > 0) then
			return
		end
		local X, Y = math.floor(x), math.floor(y)
		local Wd, Hd = math.max(1, math.floor(w + 0.5)), math.max(1, math.floor(h + 0.5))
		-- pieces wholly off their layer are dropped (the canvas clips the ones that hang over an edge)
		if X < sz[1] and Y < sz[2] and X + Wd > 0 and Y + Hd > 0 then
			table.insert(out, { Layer = layer, X = X, Y = Y, W = Wd, H = Hd, Color = c, T = t or 0, Z = z or 2 })
		end
	end

	-- the sky: a smooth gradient through the palette down to the horizon, then the last colour below it
	local sky = pal.Sky
	local step = 4 * detail
	for y = 0, horizon - 1, step do
		local f = (y / horizon) * (#sky - 2)
		local i = math.min(math.floor(f) + 1, #sky - 2)
		rect("Sky", 0, y, W, math.min(step, horizon - y), lerp(sky[i], sky[i + 1], f - (i - 1)), 0, 0)
	end
	rect("Sky", 0, horizon, W, SH - horizon, sky[#sky], 0, 0)

	for _, e in ipairs(map.Scenery or {}) do
		local L = e.Layer or "Mid"
		local base = e.Base or (L == "Sky" and horizon or MH)
		local c = e.Color or pal.Mid
		local kind = e.Kind
		if kind == "Disc" then
			local x, y, r = e.X or W / 2, e.Y or horizon - 60, e.R or 20
			if e.Halo then
				local hr = r * 1.5
				for dy = -hr, hr, 2 * detail do
					local half = math.sqrt(math.max(hr * hr - dy * dy, 0))
					rect(L, x - half, y + dy, half * 2, 2 * detail, e.Halo, 0.82, 1)
				end
			end
			for dy = -r, r, detail do
				local half = math.floor(math.sqrt(math.max(r * r - dy * dy, 0)))
				rect(L, x - half, y + dy, half * 2, detail, c, e.T or 0, 1)
			end
		elseif kind == "Ridge" then
			local H, freq, seed = e.Height or 40, e.Freq or 0.02, e.Seed or 1
			local col = 3 * detail
			local runX, runH = 0, nil
			local function flush(x)
				if runH and runH > 0 then
					if e.Down then
						rect(L, runX, 0, x - runX, runH, c, e.T or 0, e.Z or 1)
					else
						rect(L, runX, base - runH, x - runX, runH, c, e.T or 0, e.Z or 1)
						if e.Cap and runH > H * 0.78 then
							rect(L, runX, base - runH, x - runX, math.max(2, (runH - H * 0.78) * 0.8), e.Cap, 0, e.Z or 1)
						end
					end
				end
			end
			for x = 0, W, col do
				local h = math.floor(H * (0.55 + 0.45 * wave(x, freq, seed)) / detail + 0.5) * detail
				if h ~= runH then
					flush(x)
					runX, runH = x, h
				end
			end
			flush(W)
		elseif kind == "Blocks" then
			local rnd = stream(e.Seed or 3)
			local x = rnd(-10, 0)
			while x < W do
				local w = math.floor(rnd(e.MinW or 18, e.MaxW or 40))
				local h = math.floor(rnd(e.Min or 30, e.Max or 90))
				rect(L, x, base - h, w, h, c, e.T or 0, e.Z or 2)
				if e.Flags then
					rect(L, x + w / 2, base - h - 12, 1, 12, c, 0, e.Z or 2)
					rect(L, x + w / 2 + 1, base - h - 12, 6, 4, e.Flags, 0, e.Z or 2)
				end
				if e.Windows and detail <= 2 then
					for wy = base - h + 5, base - 8, 7 do
						for wx = x + 4, x + w - 6, 6 do
							if rnd(0, 1) < (e.Lit or 0.25) then
								local wc = e.Windows[math.floor(rnd(1, #e.Windows + 0.999))]
								rect(L, wx, wy, 2, 3, wc, 0, e.Z or 2)
							end
						end
					end
				end
				x += w + math.floor(rnd(e.Gap and e.Gap[1] or 2, e.Gap and e.Gap[2] or 10))
			end
		elseif kind == "Trees" then
			local rnd = stream(e.Seed or 5)
			local every, H = e.Every or 40, e.H or 50
			local x = rnd(0, every)
			while x < W + every do
				local h = H * rnd(0.7, 1.15)
				local trunk = e.Trunk or c
				local th = (e.Shape == "Round") and h * 0.45 or h * 0.22
				rect(L, x - 1, base - th, 3, th, trunk, 0, e.Z or 2)
				if (e.Shape or "Pine") == "Pine" then
					for r = 0, h * 0.82, 2 * detail do
						local wdt = (1 - r / (h * 0.82)) * h * 0.42 + 2
						rect(L, x - wdt / 2, base - h * 0.18 - r - 2 * detail, wdt, 2 * detail, c, 0, e.Z or 2)
					end
				else
					local r = h * 0.34
					local cy = base - h + r
					for dy = -r, r, detail do
						local half = math.sqrt(math.max(r * r - dy * dy, 0))
						rect(L, x - half, cy + dy, half * 2, detail, c, 0, e.Z or 2)
					end
				end
				x += every * rnd(0.7, 1.3)
			end
		elseif kind == "Gate" then
			local x, w, h = e.X or W / 2, e.W or 80, e.H or 90
			local roof = e.Roof or c
			rect(L, x - w / 2, base - h, 6, h, c, 0, e.Z or 2)
			rect(L, x + w / 2 - 6, base - h, 6, h, c, 0, e.Z or 2)
			rect(L, x - w / 2 - 12, base - h - 6, w + 24, 6, roof, 0, e.Z or 2)
			rect(L, x - w / 2 - 6, base - h - 9, w + 12, 3, roof, 0, e.Z or 2)
			rect(L, x - w / 2 - 2, base - h + 12, w + 4, 4, c, 0, e.Z or 2)
		elseif kind == "Pagoda" then
			local x, w, tiers = e.X or W / 2, e.W or 70, e.Tiers or 3
			local roof = e.Roof or c
			local y = base
			for i = 1, tiers do
				local bw = w * (1 - (i - 1) * 0.22)
				local bh = 18 - i * 2
				rect(L, x - bw / 2 + 6, y - bh, bw - 12, bh, c, 0, e.Z or 2)
				if e.Window and detail <= 2 then
					rect(L, x - 3, y - bh + 4, 6, bh - 8, e.Window, 0, e.Z or 2)
				end
				rect(L, x - bw / 2 - 4, y - bh - 4, bw + 8, 4, roof, 0, e.Z or 2)
				rect(L, x - bw / 2 - 8, y - bh - 2, 4, 2, roof, 0, e.Z or 2)
				rect(L, x + bw / 2 + 4, y - bh - 2, 4, 2, roof, 0, e.Z or 2)
				y -= bh + 4
			end
			rect(L, x - 1, y - 14, 2, 14, roof, 0, e.Z or 2)
		elseif kind == "Clouds" then
			local rnd = stream(e.Seed or 9)
			for _ = 1, e.Count or 6 do
				local cx, r = rnd(0, W), (e.R or 16) * rnd(0.7, 1.3)
				for k = -1, 1 do
					local rr = r * (k == 0 and 1 or 0.7)
					local ox = cx + k * r * 0.9
					for dy = -rr, 0, detail do
						local half = math.sqrt(math.max(rr * rr - dy * dy, 0))
						rect(L, ox - half, base + dy, half * 2, detail, c, e.T or 0, e.Z or 1)
					end
				end
			end
		elseif kind == "Band" then
			rect(L, 0, e.Y or base - 4, W, e.H or 4, c, e.T or 0, e.Z or 2)
		elseif kind == "Lanterns" then
			for _, at in ipairs(e.At or {}) do
				local x, y = at[1], at[2]
				rect(L, x, 0, 1, y - 5, e.Rope or c, 0, e.Z or 2)
				rect(L, x - 4, y - 6, 9, 2, e.Rope or c, 0, e.Z or 2)
				rect(L, x - 3, y - 4, 7, 9, c, 0, e.Z or 2)
				rect(L, x - 4, y + 5, 9, 2, e.Rope or c, 0, e.Z or 2)
			end
		elseif kind == "Panels" then
			local every, w = e.Every or 64, e.W or 6
			for x = every / 2, W, every do
				rect(L, x - w / 2, 0, w, L == "Sky" and SH or MH, c, e.T or 0, e.Z or 1)
			end
		end
	end

	-- the floor: a lit top row, tile seams, the edge colour, then a darker underside
	local fl = pal.Floor
	rect("Floor", 0, 0, W, 16, fl[1], 0, 1)
	rect("Floor", 0, 0, W, 2, lerp(fl[1], { 255, 255, 255 }, 0.18), 0, 2)
	for x = 12, W - 1, 24 * detail do
		rect("Floor", x, 3, 1, 12, lerp(fl[1], fl[3], 0.5), 0, 2)
	end
	rect("Floor", 0, 16, W, 4, fl[2], 0, 1)
	rect("Floor", 0, 20, W, FH - 20, fl[3], 0, 1)
	for x = 0, W - 1, 48 * detail do
		rect("Floor", x, 28, 24, 2, lerp(fl[3], { 0, 0, 0 }, 0.25), 0, 2)
	end
	return out
end

return Scenery
]==],
["SpriteSet"] = [==[--[[
	SPRITE SET  (ReplicatedStorage.Duels.SpriteSet)   one way to get a fighter's frames, old or new art
	Two formats live side by side, so fighters can be upgraded one at a time:
	  v1  DuelSheet (generated by tools/duel_fighters.py): 68 x 72 frames on the arena's pixel grid, mirrored
	      copies stored after the originals, a few shared animations (idle walk jump attack ...).
	  v2  DuelSheet2 (generated by tools/duel_fighters_v2.py from ART_SPEC.md strips): 128 x 128 frames, feet on
	      row FootY, body on column CenterX, about 112 px tall, drawn at Ratio fighter pixels per arena pixel
	      (2: the body keeps its size in studs). No mirrored copies: facing left flips the frame with a negative
	      ImageRectSize.X. Per-frame durations and per-frame events (hit step swing trail_on trail_off).
	A fighter uses v2 once DuelSheet2 has them AND every one of their sheet ids in DuelConfig.Art.V2[n] is
	uploaded (not 0) AND DuelConfig.Art.UseV2 is not false. Otherwise v1, exactly as before.

	SpriteSet.For(fighterId) -> set   { V = 1 | 2, Id, FrameW, FrameH, FootY, CenterX, Pixel (studs per art
	  pixel), Ratio (arena pixels per art pixel... 1 for v1), Anims, Sheets (image ids) }
	SpriteSet.Def(set, name) -> def, resolvedName   the animation, or the closest one it has (FALLBACK chain)
	SpriteSet.Index(def, t) -> i   frame i (1-based) t seconds in: loops wrap, one-shots hold their last frame
	SpriteSet.Events(def, t0, t1) -> { event names }   events on frames that started in (t0, t1]
	SpriteSet.Length(def) -> seconds
	SpriteSet.MoveFrame(set, name, age, stance) -> def, i   an attack's frame: v2 plays the move's own animation
	  with its impact frame on the move's Active window (the move's Startup / Active / Recovery, with the
	  stance's small Startup / Recovery change in stance "B"); v1 = Moves.Frame
	SpriteSet.MoveAnim(set, name, stance) -> animation name for a move (J1 ... Spike, special1 / special2,
	  ult_*; in stance B the J3 finisher is J3_B and the stance's special specialN_B, each falling back to A)
	SpriteSet.Rect(set, def, i, mirrored) -> image, offset, size   (size.X < 0 = flipped)
	SpriteSet.Missing(n) -> { anim names } the v2 must-have list still lacks (empty = complete)
]]
local DuelConfig = require(script.Parent:WaitForChild("DuelConfig"))
local Sheet = require(script.Parent:WaitForChild("DuelSheet"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local ok2, Sheet2 = pcall(function()
	return require(script.Parent:WaitForChild("DuelSheet2", 5))
end)
if not ok2 or type(Sheet2) ~= "table" then
	Sheet2 = { Fighters = {} }
end

local SpriteSet = {}
SpriteSet.Sheet2 = Sheet2

-- ART_SPEC.md 1.3: a fighter is fully upgraded with just these
SpriteSet.MustHave = {
	"idleA", "walkA", "walkbackA", "jump_start", "rise", "fall", "land", "crouch_idle", "dodge_forward",
	"dodge_back", "J1", "J2", "J3", "Air", "Air2", "Launch", "Spike", "special1", "special2", "ult_start",
	"ult_loop", "ult_end", "block_hold", "block_hit", "hurt_light", "hurt_heavy", "hurt_air", "knockdown",
	"getup", "victory", "defeat",
}

-- what to show when a fighter does not have an animation: the next name in its chain (v2 names first, then
-- the v1 name the old sheets use, so a v1 fighter asked for "hurt_air" shows its "knockback")
SpriteSet.FALLBACK = {
	idleA = "idle", idleB = "idleA", idle_bored = "idleA", idle_lowhp = "idleA", idle_charged = "idleA",
	walkA = "walk", walkB = "walkA", walkbackA = "walkback", walkbackB = "walkbackA", walkback = "walk",
	run = "walkA", run_stop = "land", turn = "idleA", switch = "idleA",
	jump_start = "jump", rise = "jump", apex = "rise", doublejump = "rise", fall = "fall", fastfall = "fall",
	land = "land", crouch_idle = "land", crouch_down = "crouch_idle",
	dodge_forward = "dodge", dodge_back = "dodge_forward", air_dodge = "dodge_forward",
	block_hold = "block", block_start = "block_hold", block_hit = "block_hold", parry = "block_hit",
	guard_break = "hurt_heavy",
	hurt_light = "hurt", hurt_heavy = "knockback", hurt_air = "hurt_heavy", hurt_low = "hurt_light",
	knockdown = "knockback", getup = "land", getup_roll = "getup", thrown = "hurt_air",
	J1 = "attack", J2 = "J1", J3 = "J1", J3_B = "J3", Air = "attack", Air2 = "Air", Launch = "attack",
	Spike = "Air", special1 = "attack", special2 = "special1", special1_B = "special1", special2_B = "special2",
	ult_start = "special1", ult_loop = "ult_start", ult_end = "ult_start",
	crouch_light = "J1", forward_light = "J1", up_light = "J1", forward_heavy = "Launch", sweep = "Launch",
	air_up = "Air", throw = "J1", throw_whiff = "throw", burst = "ult_start",
	intro = "idleA", taunt = "victory", timeover = "defeat", victory = "victory", defeat = "defeat",
	hurt = "idle", knockback = "hurt", block = "idle", dodge = "idle", attack = "idle", jump = "idle", idle = "idleA",
}

local cache = {}

local function v2Ready(n)
	local entry = Sheet2.Fighters[n]
	if not entry or DuelConfig.Art.UseV2 == false then
		return nil
	end
	local ids = DuelConfig.Art.V2 and DuelConfig.Art.V2[n]
	if not ids or type(ids.Sheets) ~= "table" or #ids.Sheets < entry.Sheets then
		return nil
	end
	for i = 1, entry.Sheets do
		if (tonumber(ids.Sheets[i]) or 0) <= 0 then
			return nil -- not uploaded yet: keep the old art
		end
	end
	return entry, ids
end

function SpriteSet.For(n)
	n = (type(n) == "number" and Sheet.Fighters[n]) and n or 1
	local key = n .. ":" .. tostring(DuelConfig.Art.UseV2)
	local set = cache[key]
	if set then
		return set
	end
	local entry, ids = v2Ready(n)
	if entry then
		local P = DuelConfig.Pixel / (Sheet2.Ratio or 2) * (entry.Scale or 1) -- (Scale: as tall as everyone)
		local sheets = {}
		for i = 1, entry.Sheets do
			sheets[i] = "rbxassetid://" .. tostring(ids.Sheets[i])
		end
		set = {
			V = 2, Id = n, FrameW = Sheet2.FrameW, FrameH = Sheet2.FrameH, FootY = Sheet2.FootY, CenterX = Sheet2.CenterX,
			Cols = Sheet2.Cols, Pixel = P, Ratio = Sheet2.Ratio or 2, Anims = entry.Anims, Sheets = sheets, Head = entry.Head,
		}
	else
		local ch = Sheet.Fighters[n]
		set = {
			V = 1, Id = n, FrameW = Sheet.FrameW, FrameH = Sheet.FrameH, FootY = Sheet.FootY, CenterX = Sheet.FrameW / 2,
			Cols = Sheet.Cols, Pixel = DuelConfig.Pixel, Ratio = 1, Anims = ch.Anims, Char = ch, Head = ch.Head,
			Sheets = { "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0) },
		}
	end
	cache[key] = set
	return set
end

-- forget cached sets (ids pasted in at runtime, or UseV2 toggled)
function SpriteSet.Reset()
	table.clear(cache)
end

function SpriteSet.Def(set, name)
	local seen = 0
	local n = name
	while n and seen < 12 do
		local d = set.Anims[n]
		if d then
			return d, n
		end
		n = SpriteSet.FALLBACK[n]
		seen += 1
	end
	return set.Anims.idleA or set.Anims.idle, set.Anims.idleA and "idleA" or "idle"
end

local function durations(def)
	if def.Durations then
		return def.Durations
	end
	local d = 1 / (def.Fps or 10)
	local t = {}
	for i = 1, #def.Frames do
		t[i] = d
	end
	def.Durations = t
	return t
end

function SpriteSet.Length(def)
	local s = 0
	for _, d in ipairs(durations(def)) do
		s += d
	end
	return s
end

function SpriteSet.Index(def, t)
	local ds = durations(def)
	local n = #ds
	t = math.max(t or 0, 0)
	if def.Loop then
		local len = SpriteSet.Length(def)
		if len > 0 then
			t = t % len
		end
	end
	for i = 1, n do
		if t < ds[i] then
			return i
		end
		t -= ds[i]
	end
	return n
end

-- frame start times (seconds) of a one-shot play
local function starts(def)
	local out, t = {}, 0
	for i, d in ipairs(durations(def)) do
		out[i] = t
		t += d
	end
	return out
end

function SpriteSet.Events(def, t0, t1)
	local out = {}
	if not def.Events or t1 <= t0 then
		return out
	end
	local st = starts(def)
	local len = SpriteSet.Length(def)
	local function collect(a, b, base)
		for i, s in ipairs(st) do
			local at = base + s
			if at > a and at <= b and def.Events[i] then
				for _, e in ipairs(def.Events[i]) do
					table.insert(out, e)
				end
			end
		end
	end
	if def.Loop and len > 0 then
		local k0 = math.floor(t0 / len)
		for k = k0, math.floor(t1 / len) do
			collect(t0, t1, k * len)
		end
	else
		collect(t0, t1, 0)
	end
	return out
end

function SpriteSet.MoveAnim(set, name, stance)
	local m = Moves.Get(name)
	if not m then
		return nil
	end
	local sd = stance == "B" and DuelConfig.StanceOf(set.Id) or nil
	if m.Special then
		for slot = 1, 2 do
			if Moves.Special(set.Id, slot) == name then
				return (sd and sd.Special == slot) and ("special" .. slot .. "_B") or ("special" .. slot)
			end
		end
		return "special1"
	end
	if m.Ultimate then
		return "ult_start" -- with ult_loop and ult_end (MoveFrame picks by phase)
	end
	if sd and name == "J3" then
		return "J3_B"
	end
	return name -- J1 J2 J3 Air Air2 Launch Spike
end

-- the frame of a one-shot animation at fraction p of a span, the span covering frames a..b
local function spanFrame(a, b, p)
	if b < a then
		return a
	end
	return math.clamp(a + math.floor(math.clamp(p, 0, 0.9999) * (b - a + 1)), a, b)
end

function SpriteSet.MoveFrame(set, name, age, stance)
	local m = Moves.Get(name)
	if set.V == 1 or not m then
		local def = set.Anims.attack
		return def, m and Moves.Frame(set.Anims, name, age) or 1, true
	end
	local su, rc = DuelConfig.StanceMod(set.Id, stance, "Startup"), DuelConfig.StanceMod(set.Id, stance, "Recovery")
	if (su ~= 1 or rc ~= 1) and not m.Ultimate then -- the server times this move the same way (Combat.use)
		m = table.clone(m)
		m.Startup, m.Recovery = m.Startup * su, m.Recovery * rc
	end
	if m.Ultimate then
		local phase, t, p
		if age < m.Startup then
			phase, p = "ult_start", age / m.Startup
		elseif age < m.Startup + m.Active then
			phase, t = "ult_loop", age - m.Startup
		else
			phase, p = "ult_end", (age - m.Startup - m.Active) / m.Recovery
		end
		local def = SpriteSet.Def(set, phase)
		if t then
			local loop = table.clone(def)
			loop.Loop = true
			return def, SpriteSet.Index(loop, t)
		end
		return def, spanFrame(1, #def.Frames, p)
	end
	local def = SpriteSet.Def(set, SpriteSet.MoveAnim(set, name, stance))
	local n = #def.Frames
	local impact = math.clamp(def.Impact or math.ceil(n / 2), 1, n)
	-- wind-up frames over Startup, the impact frame on Active, the rest over Recovery
	if age < m.Startup then
		return def, spanFrame(1, impact - 1, age / m.Startup)
	elseif age < m.Startup + m.Active then
		return def, impact
	end
	return def, spanFrame(impact + 1, n, (age - m.Startup - m.Active) / m.Recovery)
end

function SpriteSet.Rect(set, def, i, mirrored)
	local fw, fh = set.FrameW, set.FrameH
	if set.V == 1 then
		local ch = set.Char
		local f = def.Frames[math.clamp(i, 1, #def.Frames)]
		local k = ch.Start + f - 1 + (mirrored and ch.Count or 0) -- v1 stores mirrored copies after the originals
		return set.Sheets[1], Vector2.new((k % set.Cols) * fw, math.floor(k / set.Cols) * fh), Vector2.new(fw, fh)
	end
	local cell = def.Frames[math.clamp(i, 1, #def.Frames)] -- { sheet, cell }
	local off = Vector2.new((cell[2] % set.Cols) * fw, math.floor(cell[2] / set.Cols) * fh)
	if mirrored then
		return set.Sheets[cell[1]], off + Vector2.new(fw, 0), Vector2.new(-fw, fh)
	end
	return set.Sheets[cell[1]], off, Vector2.new(fw, fh)
end

function SpriteSet.Missing(n)
	local entry = Sheet2.Fighters[n]
	local out = {}
	for _, name in ipairs(SpriteSet.MustHave) do
		if not (entry and entry.Anims[name]) then
			table.insert(out, name)
		end
	end
	return out
end

return SpriteSet
]==]
}
DUEL_SERVER = {
["Arena"] = [==[--[[
	ARENA  (ServerScriptService.Duels.Arena)
	The physical stage only: an invisible floor and two walls. Everything you see is drawn by the client
	(Duels.ArenaView) from the arena art, so the server never streams decoration.
	KNOCKOUT (stage = Knockout.Stage(map)): a floor HalfWidth each side with open edges and no walls, and thin
	platforms. Each platform is built twice: "Platform" (group DuelPlat) for players, whose own machines switch
	it solid only while their feet are above it (jump up through, drop down through), and "CpuPlatform"
	(group DuelCpuPlat) that only the server-run CPU touches, switched the same way by the server.
	Arena.Lantern(folder, ox, slot) -> the respawn platform (it sinks; the match removes it)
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

local PLATFORM = 0.6 -- platform thickness (its top is the platform's Y)

-- Arena.Build(parent, ox, stage): the stage of one match instance, centred on x = ox (default: workspace, 0).
-- stage (a Knockout stage) builds the open Knockout layout instead of the walled duel floor.
function Arena.Build(parent, ox, stage)
	local A = DuelConfig.Arena
	parent = parent or workspace
	ox = ox or 0
	local old = parent:FindFirstChild("DuelArena")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DuelArena"
	if stage then
		local hw = stage.HalfWidth
		block(folder, "Floor", Vector3.new(hw * 2, 6, 12), Vector3.new(ox, A.FloorY - 3, 0))
		for i, p in ipairs(stage.Platforms or {}) do
			for _, kind in ipairs({ "Platform", "CpuPlatform" }) do
				local part = block(folder, kind, Vector3.new(p.W, PLATFORM, 12), Vector3.new(ox + p.X, p.Y - PLATFORM / 2, 0))
				part.CollisionGroup = kind == "Platform" and "DuelPlat" or "DuelCpuPlat"
				part:SetAttribute("Top", p.Y)
				part:SetAttribute("Index", i)
			end
		end
		folder:SetAttribute("Knockout", true)
		folder.Parent = parent
		return folder
	end
	local w = A.HalfWidth
	block(folder, "Floor", Vector3.new(w * 2 + 20, 4, 12), Vector3.new(ox, A.FloorY - 2, 0))
	-- walls: a fighter's root is 2 wide, so its centre stops 1 stud inside the wall face at +-HalfWidth
	block(folder, "WallL", Vector3.new(4, 60, 12), Vector3.new(ox - (w + 1) - 2, 30, 0))
	block(folder, "WallR", Vector3.new(4, 60, 12), Vector3.new(ox + w + 1 + 2, 30, 0))
	folder.Parent = parent
	return folder
end

function Arena.Lantern(folder, ox, slot)
	local K = DuelConfig.Knockout
	local old = folder:FindFirstChild("Lantern" .. slot)
	if old then
		old:Destroy()
	end
	return block(folder, "Lantern" .. slot, Vector3.new(3, PLATFORM, 12), Vector3.new(ox, DuelConfig.Arena.FloorY + K.Respawn.Height - PLATFORM / 2, 0))
end

return Arena
]==],
["Combat"] = [==[--[[
	COMBAT  (ServerScriptService.Duels.Combat)
	The server decides everything. Clients only ask:
	  "Attack" face        light attack: J1 -> J2 -> J3 chain on the ground, Air -> Air2 in the air (Moves.NextLight)
	  "Heavy" face         heavy attack: a launcher on the ground (free to jump after it lands), a spike in the air
	  "Special" slot face  the fighter's special 1 or 2 (a Dash, Wave or Rise move, see their Kit); cooldowns
	  "Ultimate" face      needs a full meter: a lock-on flurry that ends in a big launch
	  "Block" on           hold the guard (chip damage only; the ultimate goes through)
	  "Dodge" dir          dash with invulnerable frames
	  "Stance"             switch between the fighter's two stances (DuelConfig.Stances): on the ground,
	                       SwitchTime long, Cooldown apart; may cut short a J1 / J2 that has hit
	  "Throw" face         grab at close range (beats block, loses to attacks); while being thrown, escapes
	  "Burst"              once per match, while being hit: spend meter to throw the attacker off
	DEFENCE (DuelConfig.Combat.Guard / Parry / Throw / Burst): blocking drains Guard, an empty guard breaks
	(Action "guardbreak"); a block pressed just before the hit parries it (ParryAt); a quick block tap that
	parries nothing leaves you unable to block for a moment. After a finisher or a throw knocks you down, you
	are untouchable for GetupInvuln once you are up.
	Each request is checked (alive, not stunned, cancel rules, cooldowns, meter, argument types). Hits are tested
	here, at the move's active frames, against where the bodies are on the server. Projectiles fly here.
	Combos: a hit on someone still reeling from the last one adds to the attacker's Combo count; each extra hit
	does a bit less damage (ComboScale), so combos reward skill without killing in one string.

	Attributes clients read (on the fighter model):
	  Health, MaxHealth, Meter            numbers
	  Action  "" | attack | block | dodge | hurt | ko | victory      Move = the move name while attacking
	  ActionAt  DuelConfig.Now() when it started      Face  1 / -1      ActionDir  dodge direction
	  HitAt / BlockedAt / HitConfirmAt    when this fighter was hit / blocked a hit / landed a hit
	  LastDamage                          damage of the last hit taken (damage numbers)
	  Combo, ComboAt, ComboDamage         the attacker's current combo: hits, when the last landed, total damage
	  Cd1, Cd2                            when the specials are ready again (DuelConfig.Now() time)
	  Stance "A" | "B", StanceAt          the current stance and when it changed (Action "stance" while switching)
	  Guard (0..Max), GuardBreakAt, ParryAt, ThrowAt, TechAt, BurstAt, BurstUsed
	  Action also: throw | thrown | guardbreak | burst
	Knockback goes to the victim's own machine (Net "Knock", vx, vy, stun); player-less bodies are pushed here.
	Projectiles are parts in workspace.DuelShots with attributes Color, Face, Radius, MatchId.

	Combat.Init(net, hooks)  hooks: Opponent(model), PlayerOf(model), Ko(loser, winner), Training(model) -> bool,
	  CanAct(model) -> bool (that fighter's match allows fighting now). Every hook is asked about one body,
	  so one Combat serves every match instance on the server.
	Combat.Setup(model, keepMeter)  Combat.Free(model)  Combat.Busy(model)  Combat.Push(model)  Combat.Step(dt)
	Combat.Attack(model, face)  Combat.Heavy(model, face)  Combat.Special(model, slot, face)  Combat.Ultimate(model, face)
	Combat.Block(model, on, parry)  Combat.Dodge(model, dir)  Combat.Stance(model) -> bool
	Combat.Throw(model, face)  Combat.Burst(model) -> bool  (parry: the CPU may parry only when it says so)
	Combat.Mod(model, key) -> the multiplier its current stance gives (DuelConfig.StanceMod)
	KNOCKOUT bodies (attribute Rules = "Knockout", stage from hooks.Stage(model)): hits add to Percent instead
	of taking Health (nobody is knocked out by damage), and push harder the higher it is (Knockout.Launch).
	In the air: one dodge and one recovery (Combat.Recover: the Rise special, or an equal updraft) per airtime.
	Combat.Protect(model, seconds): untouchable after a respawn, until it runs out or they attack.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local Report = require(script.Parent:WaitForChild("Report"))

local Combat = {}
local C = DuelConfig.Combat
local net, hooks
local state = {} -- [model] = { Busy, NextDodge, Invuln, Push, Move, MoveAt, Token, Combo, Cd = {}, Quiet }
local shots = {}
local shotFolder

local function st(model)
	local s = state[model]
	if not s then
		s = { Busy = 0, NextDodge = 0, Invuln = 0, Token = 0, Combo = 0, Cd = { 0, 0 }, Quiet = os.clock(), Guard = C.Guard.Max }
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

function Combat.Mod(model, key)
	return DuelConfig.StanceMod(model:GetAttribute("FighterId"), model:GetAttribute("Stance"), key)
end
local mod = Combat.Mod

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart")
end

-- can't be hit now: dodging, or just up after a knockdown
local function untouchable(model)
	local s = st(model)
	local now = os.clock()
	return now < s.Invuln or now < (s.Protect or 0) or (s.GetupFrom ~= nil and now >= s.GetupFrom and now < s.GetupTo)
end
Combat.Untouchable = untouchable

local function setGuard(model, s, g)
	s.Guard = math.clamp(g, 0, C.Guard.Max)
	local shown = math.floor(s.Guard + 0.5)
	if model:GetAttribute("Guard") ~= shown then
		model:SetAttribute("Guard", shown)
	end
end

local function addMeter(model, n)
	if hooks.Training(model) then
		n *= 3
	end
	model:SetAttribute("Meter", math.clamp((model:GetAttribute("Meter") or 0) + n, 0, C.MeterMax))
end

function Combat.Init(remote, h)
	net, hooks = remote, h
	hooks.Training = hooks.Training or function()
		return false
	end
	hooks.CanAct = hooks.CanAct or function()
		return true
	end
	shotFolder = workspace:FindFirstChild("DuelShots") or Instance.new("Folder")
	shotFolder.Name = "DuelShots"
	shotFolder.Parent = workspace
end

function Combat.Setup(model, keepMeter)
	state[model] = nil
	model:SetAttribute("Health", C.MaxHealth)
	model:SetAttribute("MaxHealth", C.MaxHealth)
	if not keepMeter then
		model:SetAttribute("Meter", 0)
	end
	model:SetAttribute("Cd1", 0)
	model:SetAttribute("Cd2", 0)
	model:SetAttribute("Guard", C.Guard.Max)
	if not keepMeter then
		model:SetAttribute("BurstUsed", false) -- once per match (rounds keep it)
	end
	model:SetAttribute("Combo", 0)
	model:SetAttribute("Move", "")
	if model:GetAttribute("Rules") == "Knockout" then
		model:SetAttribute("Percent", 0)
	end
	model:SetAttribute("ProtectUntil", 0)
	if model:GetAttribute("Stance") ~= "B" then -- the stance carries over between rounds
		model:SetAttribute("Stance", "A")
	end
	setAction(model, "")
end

function Combat.Free(model)
	state[model] = nil
end

function Combat.Busy(model)
	local s = st(model)
	local now = os.clock()
	return now < s.Busy or now < (s.Frozen or 0) or not alive(model)
end

local function airborne(model)
	local r = rootOf(model)
	if not r then
		return false
	end
	local foot = r.Position.Y - DuelConfig.RootHeight()
	local stage = hooks and hooks.Stage and hooks.Stage(model)
	if stage then -- KNOCKOUT: standing on the floor or on a platform
		return Knockout.Ground(stage, r.Position.X - (model:GetAttribute("OriginX") or 0), foot) == nil
	end
	return foot > DuelConfig.Arena.FloorY + 0.6
end
Combat.Airborne = airborne

-- the Knockout stage this body fights on (nil in a Duel)
function Combat.StageOf(model)
	return hooks and hooks.Stage and hooks.Stage(model) or nil
end

-- push a body: its owner's machine moves it (no lag for them); the server moves player-less bodies itself
local function knock(model, vx, vy, stun)
	if math.abs(vx) > 40 then -- (a Knockout launch: the movement check lets the body fly this fast for a moment)
		model:SetAttribute("FastSpeed", math.abs(vx) + 10)
		model:SetAttribute("FastUntil", DuelConfig.Now() + stun + 0.3)
	end
	local p = hooks.PlayerOf(model)
	if p then
		net:FireClient(p, "Knock", vx, vy, stun)
	else
		st(model).Push = { vx, os.clock() + stun }
		local root = rootOf(model)
		if root then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(vx, vy ~= 0 and vy or v.Y, 0)
		end
	end
end

function Combat.Push(model)
	local p = st(model).Push
	if p and os.clock() < p[2] then
		return p[1]
	end
	return nil
end

-- one blow lands (or is blocked). info: Damage, Knock, KnockUp, HitStun, Unblockable, Meter
-- how long both fighters hold their frame for this hit (DuelConfig.Combat.HitStops)
function Combat.HitStopOf(info)
	local H = C.HitStops
	if info.Ultimate then -- (set on the flurry's last blow; the ones before it stop like light hits)
		return H.UltFinal
	elseif info.Throw then
		return H.Throw
	elseif info.Shot then
		return H.Shot
	elseif info.Final then
		return H.Final
	elseif info.Special then
		return H.Special
	elseif info.Heavy then
		return H.Heavy
	elseif info.Air then
		return H.Air
	end
	return H.Light
end

local function breakGuard(model)
	local s = st(model)
	local now = os.clock()
	setGuard(model, s, 0)
	s.GuardAt = now
	s.Busy = now + C.Guard.BreakTime
	s.Token += 1
	model:SetAttribute("GuardBreakAt", DuelConfig.Now())
	setAction(model, "guardbreak")
end

local function land(attacker, victim, face, info)
	local now = os.clock()
	if hooks.OnHit then
		hooks.OnHit(attacker, victim, info)
	end
	local vs, as = st(victim), st(attacker)
	vs.Quiet, as.Quiet = now, now
	local armored = false
	local hp = victim:GetAttribute("Health") or C.MaxHealth
	local ko = victim:GetAttribute("Rules") == "Knockout" -- damage percent, not health
	if not info.Unblockable and victim:GetAttribute("Action") == "block" and (victim:GetAttribute("Face") or 1) ~= face then
		-- PARRY: the guard went up just in time: nothing gets through, and a swing (not a shot) is thrown off
		if vs.CanParry and now - (vs.BlockAt or -math.huge) <= C.Parry.Window then
			vs.Parried = true
			victim:SetAttribute("ParryAt", DuelConfig.Now())
			addMeter(victim, C.Parry.Meter)
			if not info.Shot then
				as.Token += 1
				as.Busy = math.max(as.Busy, now + C.Parry.Stun)
				attacker:SetAttribute("Move", "")
				setAction(attacker, "hurt")
			end
			return
		end
		-- the guard wears down; empty, it breaks
		vs.GuardAt = now
		setGuard(victim, vs, vs.Guard - info.Damage * C.Guard.PerDamage)
		if vs.Guard <= 0 then
			breakGuard(victim)
			return
		end
		local chip = math.max(1, math.floor(info.Damage * C.Block.Chip * mod(victim, "Chip") + 0.5))
		if ko then
			victim:SetAttribute("Percent", (victim:GetAttribute("Percent") or 0) + chip)
		else
			hp = math.max(hp - chip, 0)
			victim:SetAttribute("Health", hp)
		end
		victim:SetAttribute("BlockedAt", DuelConfig.Now())
		victim:SetAttribute("LastDamage", chip)
		vs.Busy = now + C.Block.Stun
		addMeter(attacker, 2)
		addMeter(victim, 2)
		if hp > 0 then
			knock(victim, face * C.Block.Push, 0, C.Block.Stun)
			return
		end
	else
		-- combo: still reeling from our last hit?
		local reeling = victim:GetAttribute("Action") == "hurt" and now < vs.Busy + 0.05
		-- caught mid-attack: still winding up (COUNTER) or in the follow-through (PUNISH)
		local caught
		if victim:GetAttribute("Action") == "attack" then
			local vm = DuelConfig.Moves[victim:GetAttribute("Move") or ""]
			if vm then
				local age = DuelConfig.Now() - (victim:GetAttribute("ActionAt") or 0)
				caught = age < vm.Startup + vm.Active and "Counter" or "Punish"
			end
		end
		if caught == "Counter" then
			info = table.clone(info)
			info.HitStun += C.Counter.HitStun
		end
		if caught then
			attacker:SetAttribute(caught .. "At", DuelConfig.Now())
		end
		if not as.Touched and not vs.Touched then
			attacker:SetAttribute("FirstHitAt", DuelConfig.Now())
		end
		as.Touched, vs.Touched = true, true
		local stop = Combat.HitStopOf(info) + (caught == "Counter" and C.Counter.Stop or 0)
		attacker:SetAttribute("HitStop", stop)
		victim:SetAttribute("HitStop", stop)
		-- stance armour: the first light hit of a combo does not stagger them
		local f = DuelConfig.StanceOf(victim:GetAttribute("FighterId"))
		armored = not reeling and info.Light and not info.Air and victim:GetAttribute("Stance") == "B" and f ~= nil and f.Mods.Armor == true
		as.Combo = reeling and as.Combo + 1 or 1
		if as.Combo == 1 then
			as.ComboDamage, vs.AirHits = 0, 0
		end
		-- juggle limit: after AirJuggle hits in the air the victim drops out of the combo
		if airborne(victim) then
			vs.AirHits = (vs.AirHits or 0) + 1
			if vs.AirHits > C.AirJuggle then
				info = table.clone(info)
				info.KnockUp, info.HitStun = -12, math.min(info.HitStun, 0.25)
			end
		end
		local scale = math.max(C.MinScale, C.ComboScale ^ (as.Combo - 1))
		local stat = DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Power") / DuelConfig.StatMul(victim:GetAttribute("FighterId"), "Defence")
		stat *= mod(attacker, "Power") * mod(victim, "Guard") -- stances
		if info.Shot then
			stat *= mod(attacker, "Shot")
		elseif info.Air then
			stat *= mod(attacker, "Air")
		end
		if info.Final then
			stat *= mod(attacker, "Finisher")
		end
		local dmg = math.max(1, math.floor(info.Damage * scale * stat + 0.5))
		if ko then
			victim:SetAttribute("Percent", (victim:GetAttribute("Percent") or 0) + dmg)
		else
			hp = math.max(hp - dmg, 0)
			victim:SetAttribute("Health", hp)
		end
		victim:SetAttribute("LastDamage", dmg)
		as.ComboDamage = (as.ComboDamage or 0) + dmg
		attacker:SetAttribute("Combo", as.Combo)
		attacker:SetAttribute("ComboDamage", as.ComboDamage)
		attacker:SetAttribute("ComboAt", DuelConfig.Now())
		attacker:SetAttribute("HitConfirmAt", DuelConfig.Now())
		addMeter(attacker, (info.Meter or 6) * DuelConfig.StatMul(attacker:GetAttribute("FighterId"), "Technique") * mod(attacker, "Meter"))
		addMeter(victim, C.MeterOnHurt)
		if info.Launcher then
			as.Busy = math.min(as.Busy, now + 0.12) -- free to jump after them
		end
		if hooks.OnDamage then
			hooks.OnDamage(attacker, victim, info, as.Combo)
		end
	end
	if hp <= 0 then
		victim:SetAttribute("HitStop", C.HitStops.Ko)
		attacker:SetAttribute("HitStop", C.HitStops.Ko)
	end
	victim:SetAttribute("HitAt", DuelConfig.Now())
	if hp <= 0 then
		setAction(victim, "ko", -face)
		vs.Busy = math.huge
		knock(victim, face * math.max(info.Knock, 16), math.max(info.KnockUp or 0, 22), 0.5)
		local winner = attacker
		task.delay(C.VictoryDelay, function()
			if winner.Parent and alive(winner) then
				setAction(winner, "victory")
				st(winner).Busy = math.huge
			end
		end)
		hooks.Ko(victim, winner)
	elseif armored then
		victim:SetAttribute("ArmorAt", DuelConfig.Now()) -- took the damage, kept their footing
	else
		setAction(victim, "hurt", -face)
		vs.Busy = now + info.HitStun
		if ko then -- the higher the damage, the further they fly (the stun itself stays the move's own)
			local vx, vy, fly = Knockout.Launch(info, victim:GetAttribute("Percent") or 0)
			vs.Busy = now + math.max(info.HitStun, fly * 0.6)
			knock(victim, face * vx, vy, fly)
		else
			knock(victim, face * info.Knock, info.KnockUp or 0, info.HitStun)
		end
		if info.Final or info.Throw then -- knocked down: a moment untouchable once back up
			vs.GetupFrom = now + info.HitStun
			vs.GetupTo = vs.GetupFrom + C.GetupInvuln
		end
	end
end

local function inBox(attacker, victim, face, m)
	local ra, rv = rootOf(attacker), rootOf(victim)
	if not (ra and rv) then
		return false
	end
	local dx = (rv.Position.X - ra.Position.X) * face
	local dy = rv.Position.Y - ra.Position.Y
	if dx < -0.6 or dx > (m.Reach or 0) * mod(attacker, "Reach") then
		return false
	end
	if m.Air then
		return dy <= 1.5 and dy >= -m.Height
	end
	return math.abs(dy) <= m.Height
end

-- the move's hit test, at an active moment; true if it connected (or was blocked)
local function strike(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or s.Done or not alive(attacker) or attacker:GetAttribute("Action") ~= "attack" then
		return true -- interrupted, or already hit: stop testing
	end
	local victim = hooks.Opponent(attacker)
	if not victim or not alive(victim) or untouchable(victim) or not inBox(attacker, victim, face, m) then
		return false
	end
	s.Done = true
	land(attacker, victim, face, m)
	return true
end

local function fireShot(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or not alive(attacker) then
		return
	end
	local ra = rootOf(attacker)
	if not ra then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Shot"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.CFrame = CFrame.new(ra.Position.X + face * 1.4, ra.Position.Y + 0.4, 0)
	local r = DuelConfig.Roster[attacker:GetAttribute("FighterId") or 1]
	p:SetAttribute("Color", r and r.Accent or Color3.new(1, 1, 1))
	p:SetAttribute("Face", face)
	p:SetAttribute("Radius", m.Shot.Radius)
	p:SetAttribute("MatchId", attacker:GetAttribute("MatchId") or 0)
	p.Parent = shotFolder
	table.insert(shots, { Part = p, Owner = attacker, Face = face, M = m, Dist = 0 })
end

local function stepShots(dt)
	for i = #shots, 1, -1 do
		local sh = shots[i]
		local p = sh.Part
		local step = sh.M.Shot.Speed * dt
		sh.Dist += step
		local x = p.Position.X + sh.Face * step
		local stage = sh.Owner.Parent and hooks.Stage and hooks.Stage(sh.Owner)
		local edge = stage and stage.HalfWidth + DuelConfig.Knockout.Blast.Side or DuelConfig.Arena.HalfWidth + 2
		local done = sh.Dist >= sh.M.Shot.Range or math.abs(x - (sh.Owner:GetAttribute("OriginX") or 0)) > edge or not sh.Owner.Parent
		if not done then
			p.CFrame = CFrame.new(x, p.Position.Y, 0)
			local victim = hooks.Opponent(sh.Owner)
			local rv = victim and rootOf(victim)
			if rv and alive(victim) and math.abs(rv.Position.X - x) <= sh.M.Shot.Radius + 0.6 and math.abs(rv.Position.Y - p.Position.Y) <= 2.6 then
				if not untouchable(victim) then
					land(sh.Owner, victim, sh.Face, sh.M)
					done = true
				end
			end
		end
		if done then
			p:Destroy()
			table.remove(shots, i)
		end
	end
end

local function ultimate(attacker, face, token, m)
	local s = st(attacker)
	if s.Token ~= token or not alive(attacker) then
		return
	end
	local victim = hooks.Opponent(attacker)
	if not victim or not alive(victim) or untouchable(victim) or not inBox(attacker, victim, face, m) then
		return -- dodged or out of range: the meter is spent anyway
	end
	-- locked in: the flurry, then the launch
	st(victim).Busy = os.clock() + m.Active + 0.4
	attacker:SetAttribute("UltHitAt", DuelConfig.Now())
	local gap = m.Active / m.Hits
	for i = 1, m.Hits do
		task.delay((i - 1) * gap, function()
			if s.Token ~= token or not alive(attacker) or not alive(victim) then
				return
			end
			local final = i == m.Hits
			land(attacker, victim, face, {
				Damage = final and m.FinalDamage or m.Damage,
				Knock = final and m.FinalKnock or m.Knock,
				KnockUp = final and m.FinalKnockUp or 0,
				HitStun = final and 0.8 or gap + 0.25,
				Unblockable = true,
				Meter = 0,
				Ultimate = final or nil, -- counted once, on the last hit (missions)
			})
		end)
	end
end

local function use(model, name, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	local m = Moves.Get(name)
	if not m or not alive(model) or not hooks.CanAct(model) then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if now < (s.Frozen or 0) then
		return false -- held by the other fighter's ultimate flash
	end
	if now < s.Busy then
		local a = model:GetAttribute("Action")
		if a ~= "attack" or not Moves.CanCancel(s.Move, now - (s.MoveAt or 0), name) then
			return false
		end
	end
	-- stances may make a move a little quicker or slower to start / recover (never the ultimate)
	local su, rc = mod(model, "Startup"), mod(model, "Recovery")
	if (su ~= 1 or rc ~= 1) and not m.Ultimate then
		m = table.clone(m)
		m.Startup, m.Recovery = m.Startup * su, m.Recovery * rc
	end
	s.Token += 1
	if (s.Protect or 0) > now then -- attacking ends the respawn protection
		s.Protect = 0
		model:SetAttribute("ProtectUntil", 0)
	end
	s.Move, s.MoveAt, s.Done = name, now, false
	s.Busy = now + DuelConfig.MoveTime(m)
	s.Quiet = now
	model:SetAttribute("Move", name)
	setAction(model, "attack", face)
	local token = s.Token
	if m.Ultimate then
		model:SetAttribute("Meter", 0)
		-- the SUPER FLASH: the other fighter is held for most of the cut-in, so the ultimate cannot be walked
		-- away from while it plays; the last moment of the wind-up is left free to dodge on reaction
		local victim = hooks.Opponent(model)
		local hold = math.min(C.UltFreeze or 0, m.Startup)
		if victim and alive(victim) and hold > 0 then
			st(victim).Frozen = now + hold
			victim:SetAttribute("FrozenUntil", DuelConfig.Now() + hold)
		end
		task.delay(m.Startup, ultimate, model, face, token, m)
	elseif m.Shot then
		task.delay(m.Startup, fireShot, model, face, token, m)
	elseif m.Sweep then
		local checks = math.max(2, math.floor(m.Active / 0.04))
		for i = 0, checks do
			task.delay(m.Startup + m.Active * i / checks, strike, model, face, token, m)
		end
	else
		task.delay(m.Startup, strike, model, face, token, m)
		task.delay(m.Startup + m.Active * 0.6, strike, model, face, token, m)
	end
	return true
end

function Combat.Attack(model, face)
	local s = st(model)
	local name = Moves.NextLight(s.Move, os.clock() - (s.MoveAt or 0), airborne(model))
	return use(model, name, face)
end

function Combat.Heavy(model, face)
	return use(model, Moves.Heavy(airborne(model)), face)
end

function Combat.Special(model, slot, face)
	if slot ~= 1 and slot ~= 2 then
		return false
	end
	local s = st(model)
	if os.clock() < s.Cd[slot] then
		return false
	end
	local name = Moves.Special(model:GetAttribute("FighterId") or 1, slot)
	if not use(model, name, face) then
		return false
	end
	local cd = Moves.Get(name).Cooldown or 3
	s.Cd[slot] = os.clock() + cd
	model:SetAttribute("Cd" .. slot, DuelConfig.Now() + cd)
	return true
end

function Combat.Ultimate(model, face)
	if (model:GetAttribute("Meter") or 0) < C.MeterMax then
		return false
	end
	return use(model, "Ult", face)
end

function Combat.Block(model, on, parry)
	if type(on) ~= "boolean" then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if not on then
		local was = s.Blocking
		s.Blocking = false
		if model:GetAttribute("Action") == "block" then
			setAction(model, "")
		end
		if was then
			-- a quick tap that parried nothing: a brief opening
			if s.CanParry and not s.Parried and now - (s.BlockAt or -math.huge) < C.Parry.Tap then
				s.BlockLock = now + C.Parry.Whiff
			end
		end
		return true
	end
	-- (the server keeps its own flag: the Action attribute may already say "block" on the owner's machine)
	if Combat.Busy(model) or (s.Blocking and model:GetAttribute("Action") == "block") or not hooks.CanAct(model) or now < (s.BlockLock or 0) then
		return false
	end
	s.Blocking = true
	s.BlockAt, s.Parried = now, false
	s.CanParry = hooks.PlayerOf(model) ~= nil or parry == true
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
	if Combat.Busy(model) or now < s.NextDodge or not hooks.CanAct(model) then
		return false
	end
	if model:GetAttribute("Rules") == "Knockout" and airborne(model) then
		if s.AirDodged then
			return false -- one air dodge until they land
		end
		s.AirDodged = true
	end
	local D = C.Dodge
	s.NextDodge = now + D.Cooldown
	s.Invuln = now + D.Invuln
	s.Busy = now + D.Time
	s.Token += 1 -- a dodge cancels nothing in flight, but our own pending hit tests stop
	setAction(model, "dodge", nil, dir)
	return true
end

-- THROW: a grab at close range after Startup. Beats a block; an attack, a dodge or the air makes it miss.
-- The victim may escape (press Throw) within Tech, else it lands as an unblockable hit.
function Combat.Throw(model, face)
	if face ~= 1 and face ~= -1 then
		return false
	end
	local T = C.Throw
	local s = st(model)
	local now = os.clock()
	-- being thrown: this press is the escape
	local g = s.Grab
	if model:GetAttribute("Action") == "thrown" and g then
		if g.Done or now - g.At > T.Tech then
			return false
		end
		g.Done, s.Grab = true, nil
		local by = g.By
		local bs = st(by)
		bs.Token += 1
		local ra, rb = rootOf(model), rootOf(by)
		local dir = (ra and rb and rb.Position.X >= ra.Position.X) and 1 or -1
		s.Busy, bs.Busy = now + 0.25, now + 0.25
		setAction(model, "hurt")
		setAction(by, "hurt")
		knock(model, -dir * T.TechPush, 0, 0.25)
		knock(by, dir * T.TechPush, 0, 0.25)
		model:SetAttribute("TechAt", DuelConfig.Now())
		return true
	end
	if Combat.Busy(model) or not hooks.CanAct(model) or airborne(model) then
		return false
	end
	s.Token += 1
	local token = s.Token
	s.Busy = now + T.Startup + T.Recovery
	s.Quiet = now
	model:SetAttribute("Move", "")
	setAction(model, "throw", face)
	task.delay(T.Startup, function()
		if s.Token ~= token or not alive(model) or model:GetAttribute("Action") ~= "throw" then
			return
		end
		local victim = hooks.Opponent(model)
		if not victim or not alive(victim) or untouchable(victim) or airborne(victim) then
			return -- whiff: the recovery is the punishment
		end
		local ra, rv = rootOf(model), rootOf(victim)
		local dx = (ra and rv) and (rv.Position.X - ra.Position.X) * face or math.huge
		local va = victim:GetAttribute("Action")
		if dx < -0.5 or dx > T.Range or va == "attack" or va == "throw" or va == "thrown" or va == "dodge" then
			return
		end
		local vs = st(victim)
		local t0 = os.clock()
		local grab = { By = model, At = t0 }
		vs.Grab = grab
		vs.Token += 1
		vs.Busy = t0 + T.Tech + 0.05
		victim:SetAttribute("Move", "")
		setAction(victim, "thrown", -face)
		s.Busy = t0 + T.Tech + T.Recovery
		model:SetAttribute("ThrowAt", DuelConfig.Now())
		task.delay(T.Tech, function()
			if grab.Done or vs.Grab ~= grab or not alive(model) or not alive(victim) then
				return
			end
			grab.Done, vs.Grab = true, nil
			vs.Busy = 0
			land(model, victim, face, { Damage = T.Damage, Knock = T.Knock, KnockUp = T.KnockUp, HitStun = T.HitStun, Unblockable = true, Throw = true, Meter = T.Meter })
		end)
	end)
	return true
end

-- BURST: once per match (as often as you like in training), while reeling from a hit
function Combat.Burst(model)
	local B = C.Burst
	local s = st(model)
	local now = os.clock()
	local training = hooks.Training(model)
	if not alive(model) or not hooks.CanAct(model) or (model:GetAttribute("BurstUsed") and not training) then
		return false
	end
	if model:GetAttribute("Action") ~= "hurt" or now >= s.Busy or now < (s.Frozen or 0) or (model:GetAttribute("Meter") or 0) < B.Meter then
		return false
	end
	model:SetAttribute("Meter", (model:GetAttribute("Meter") or 0) - B.Meter)
	model:SetAttribute("BurstUsed", true)
	model:SetAttribute("BurstAt", DuelConfig.Now())
	s.Token += 1
	s.Busy = now + 0.2
	s.Invuln = now + B.Invuln
	setAction(model, "burst")
	local opp = hooks.Opponent(model)
	if opp and alive(opp) then
		local os_ = st(opp)
		os_.Token += 1
		os_.Busy = now + B.Stun
		os_.Combo = 0
		opp:SetAttribute("Combo", 0)
		opp:SetAttribute("Move", "")
		local ra, ro = rootOf(model), rootOf(opp)
		local dir = (ra and ro and ro.Position.X >= ra.Position.X) and 1 or -1
		setAction(opp, "hurt", -dir)
		knock(opp, dir * B.Push, B.PushUp, B.Stun)
	end
	return true
end

-- switch stance: A <-> B. On the ground and free, or cutting short a light J1 / J2 that has already hit.
function Combat.Stance(model)
	local S = DuelConfig.Stances
	if not DuelConfig.StanceOf(model:GetAttribute("FighterId")) or not alive(model) or not hooks.CanAct(model) or airborne(model) then
		return false
	end
	local s = st(model)
	local now = os.clock()
	if now < (s.NextStance or 0) or now < (s.Frozen or 0) then
		return false
	end
	if now < s.Busy then
		local cancel = model:GetAttribute("Action") == "attack" and (s.Move == "J1" or s.Move == "J2") and s.Done
		if not cancel then
			return false
		end
	end
	s.NextStance = now + S.Cooldown
	s.Token += 1 -- a cut-short swing tests no more hits
	s.Busy = now + S.SwitchTime
	s.Quiet = now
	model:SetAttribute("Move", "")
	model:SetAttribute("Stance", model:GetAttribute("Stance") == "B" and "A" or "B")
	model:SetAttribute("StanceAt", DuelConfig.Now())
	setAction(model, "stance")
	return true
end

-- every Heartbeat: projectiles, clearing finished actions, combo reset, training refills
-- KNOCKOUT: the recovery special (up in the air, after the jumps are spent): the fighter's Rise, or an equal
-- updraft for those without one. Once per airtime, whatever its cooldown
function Combat.Recover(model, face)
	if model:GetAttribute("Rules") ~= "Knockout" or not airborne(model) then
		return false
	end
	local s = st(model)
	if s.Recovered then
		return false
	end
	if use(model, "Rise", face) then
		s.Recovered = true
		model:SetAttribute("RecoverAt", DuelConfig.Now())
		return true
	end
	return false
end

function Combat.Protect(model, seconds)
	local s = st(model)
	s.Protect = os.clock() + seconds
	model:SetAttribute("ProtectUntil", DuelConfig.Now() + seconds)
end

local stepBody

function Combat.Step(dt)
	Report.Run("shots", stepShots, dt or 1 / 60)
	for model, s in pairs(state) do
		if not model.Parent then
			state[model] = nil
		else
			Report.Run("combat for " .. model.Name, stepBody, model, s, dt) -- one broken body never stops the rest
		end
	end
end

function stepBody(model, s, dt)
	local now = os.clock()
	local training = hooks.Training(model)
	local a = model:GetAttribute("Action")
	if (s.AirDodged or s.Recovered) and not airborne(model) then -- landed: the air dodge and recovery are back
		s.AirDodged, s.Recovered = nil, nil
	end
	if s.Protect and s.Protect > 0 and now >= s.Protect then
		s.Protect = 0
		model:SetAttribute("ProtectUntil", 0)
	end
	if (a == "attack" or a == "dodge" or a == "hurt" or a == "stance" or a == "throw" or a == "thrown" or a == "guardbreak" or a == "burst") and now >= s.Busy then
		setAction(model, "")
		if a == "attack" then
			model:SetAttribute("Move", "")
		elseif a == "guardbreak" then
			setGuard(model, s, C.Guard.Refill) -- back on their feet with part of a guard
		end
		s.Grab = nil
	end
	-- the guard: drains while held, comes back a moment after letting go
	local G = C.Guard
	if a == "block" then
		s.GuardAt = now
		setGuard(model, s, s.Guard - G.PerSecond * (dt or 1 / 60))
		if s.Guard <= 0 then
			breakGuard(model)
		end
	elseif s.Guard < G.Max and a ~= "guardbreak" and now - (s.GuardAt or 0) >= G.RegenDelay then
		setGuard(model, s, s.Guard + G.Regen * (dt or 1 / 60))
	end
	if s.Combo > 0 and now - s.Quiet > 1 then
		s.Combo = 0
		model:SetAttribute("Combo", 0)
		model:SetAttribute("ComboDamage", 0)
	end
	-- TRAINING option: the meter never runs out
	if training and model:GetAttribute("InfMeter") and (model:GetAttribute("Meter") or 0) < C.MeterMax then
		model:SetAttribute("Meter", C.MeterMax)
	end
	-- TRAINING: after a quiet moment, full health and a full meter, so you can keep practising
	if training and alive(model) and now - s.Quiet > C.TrainingRefill then
		if (model:GetAttribute("Health") or 0) < C.MaxHealth then
			model:SetAttribute("Health", C.MaxHealth)
		end
		if (model:GetAttribute("Meter") or 0) < C.MeterMax then
			model:SetAttribute("Meter", C.MeterMax)
		end
		if s.Guard < C.Guard.Max and a ~= "block" and a ~= "guardbreak" then
			setGuard(model, s, C.Guard.Max)
		end
	end
end

return Combat
]==],
["Leaderboard"] = [==[--[[
	LEADERBOARD  (ServerScriptService.Duels.Leaderboard)   global boards, kept in OrderedDataStores
	Boards (DuelConfig.Online.Boards): ONLINE WINS and BEST WIN STREAK (online matches against real players
	only, so a CPU can never be farmed onto a board). The key is the player's UserId (as a string) and the value
	their number; nothing else about them is stored.
	Writes are gentle: a new value waits in Pending and goes out at most every BoardWriteGap seconds per
	player, and always when they leave. Reads are cached for BoardRefresh seconds per board, with names looked
	up once and remembered. Every DataStore call is wrapped: a failure keeps the last good board and is
	tried again later; it never stops a match.
	  Leaderboard.Submit(player, boardId, value)    a new value (only ever goes up: best streak, total wins)
	  Leaderboard.Flush(player)                     write now (leaving)       Leaderboard.Step()   every Heartbeat
	  Leaderboard.Get(boardId) -> rows { { Rank, UserId, Name, Value } } (cached; fetches when stale)
	  Leaderboard.Send(player, boardId, own) -> Net "Board" { Id, Name, Rows, Mine = own (your saved value) }
	A friends board is not built yet (it needs the friends list from Players:GetFriendsAsync): master plan 8.
]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Leaderboard = { Pending = {}, Writes = 0 }
local O = DuelConfig.Online
local boards, stores, cache, names, lastWrite, mine = {}, {}, {}, {}, {}, {}
for _, b in ipairs(O.Boards) do
	boards[b.Id] = b
end
local net

local function store(id)
	local b = boards[id]
	if not b then
		return nil
	end
	if not stores[id] then
		local ok, s = pcall(function()
			return DataStoreService:GetOrderedDataStore(b.Store)
		end)
		stores[id] = ok and s or nil
	end
	return stores[id]
end

function Leaderboard.Submit(player, id, value)
	if not boards[id] or type(value) ~= "number" or value ~= value then
		return
	end
	value = math.max(0, math.floor(value))
	mine[player] = mine[player] or {}
	if (mine[player][id] or -1) >= value then
		return
	end
	mine[player][id] = value
	Leaderboard.Pending[player] = Leaderboard.Pending[player] or {}
	Leaderboard.Pending[player][id] = value
end

local function write(player)
	local p = Leaderboard.Pending[player]
	Leaderboard.Pending[player] = nil
	if not p then
		return
	end
	lastWrite[player] = os.clock()
	local key = tostring(player.UserId)
	for id, value in pairs(p) do
		local s = store(id)
		if s then
			Leaderboard.Writes += 1
			task.spawn(function()
				local ok, err = pcall(function()
					s:SetAsync(key, value)
				end)
				if not ok then
					warn("[Duels] leaderboard " .. id .. " write failed: " .. tostring(err))
				end
			end)
		end
	end
end

function Leaderboard.Flush(player)
	write(player)
	lastWrite[player], mine[player] = nil, nil
end

function Leaderboard.Step()
	local now = os.clock()
	for player in pairs(Leaderboard.Pending) do
		if not player.Parent then
			write(player)
		elseif now - (lastWrite[player] or -math.huge) >= O.BoardWriteGap then
			write(player)
		end
	end
end

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	local name = p and p.Name
	if not name then
		local ok, n = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = ok and n or nil
	end
	if name then
		names[userId] = name
	end
	return name or "?"
end

function Leaderboard.Get(id)
	local c = cache[id]
	if c and os.clock() - c.At < O.BoardRefresh then
		return c.Rows
	end
	local s = store(id)
	if not s then
		return c and c.Rows or {}
	end
	local ok, page = pcall(function()
		return s:GetSortedAsync(false, O.BoardSize):GetCurrentPage()
	end)
	if not ok or type(page) ~= "table" then
		return c and c.Rows or {} -- keep the last good board; try again next time
	end
	local rows = {}
	for i, e in ipairs(page) do
		local uid = tonumber(e.key)
		if uid then
			table.insert(rows, { Rank = i, UserId = uid, Name = nameOf(uid), Value = tonumber(e.value) or 0 })
		end
	end
	cache[id] = { At = os.clock(), Rows = rows }
	return rows
end

-- the client's request: one board, with your own value
function Leaderboard.Send(player, id, own)
	local b = boards[id]
	if not b or not net then
		return false
	end
	local rows = Leaderboard.Get(id)
	net:FireClient(player, "Board", { Id = id, Name = b.Name, Rows = rows, Mine = own })
	return true
end

function Leaderboard.Init(remote)
	net = remote
end

return Leaderboard
]==],
["Main.server"] = [==[--[[
	ANIME DUELS: server  (ServerScriptService.Duels.Main)
	Players arrive on the home screen with no body. Every match runs in its own MATCH INSTANCE (MatchManager):
	its own stage, slots and rounds, so many matches share one server. Messages (Net, first argument = name),
	each rate limited and argument-checked (Security) before it runs:
	  "Pick" n            ONLINE: join a match against another player (first come, first paired; re-pick
	                      while in swaps the fighter in place). Server -> client "Queued" (no room), "Entered".
	  "Train" n [opp] [level]   TRAINING: a private instance, practice against the fighter you chose (no rounds)
	  "VsCpu" n level [opp]     VS CPU: a private instance, full match rules
	  "Arcade" n, "ArcadeNext"  ARCADE: a ladder of CPU opponents, harder each stage
	  "Tutorial" n, "TutorialDone"   the tutorial (its reward needs real time and real hits, checked here)
	  "Leave"             back to the home menu (the instance closes when its last player leaves)
	  Combat: "Attack" face, "Heavy" face, "Special" slot face, "Ultimate" face, "Block" on, "Dodge" dir
	  Training owner only: "PartnerMode" mode, "PartnerLevel" level, "Reset", "TrainingOption" name, on
	  "Board" boardId   a leaderboard (Duels.Leaderboard), answered with Net "Board"
	  "Rematch" (results screen), shop "Buy" id / "Equip" id, "GetProfile", "SaveSettings" t
	Server -> client "Busy": every instance is in use (a private mode could not start).
	Results pay coins through Profile.Reward with the match length and the opponent (anti-farming).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Security = require(script.Parent:WaitForChild("Security"))
local MatchManager = require(script.Parent:WaitForChild("MatchManager"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))
local Purchases = require(script.Parent:WaitForChild("Purchases"))
local Report = require(script.Parent:WaitForChild("Report"))
local V = Security.Validate

Players.CharacterAutoLoads = false
workspace.Gravity = DuelConfig.Move.Gravity
-- a fresh Baseplate place ships with these; the duel has its own stages
for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
	local p = workspace:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		p:Destroy()
	end
end
Rig.Init()

-- one RemoteEvent for the whole duel, first argument = message name
local Net = Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = RS.Duels

Settings.Init(Net)
Profile.Init(Net)
Purchases.Init()
Progress.Init(Net)
Leaderboard.Init(Net)
-- LEADERBOARDS: your saved online numbers go up to the boards; a board is sent when asked for
local function boards(player)
	local d = Profile.Get(player)
	local st = d and d.Prog and d.Prog.Stats
	if st then
		if st.OnlineWins > 0 then
			Leaderboard.Submit(player, "Wins", st.OnlineWins)
		end
		if st.OnlineBest > 0 then
			Leaderboard.Submit(player, "Streak", st.OnlineBest)
		end
	end
end

-- load the profile, then ask Roblox which passes they own (a failed check keeps what the profile says)
local function join(player)
	if Profile.Load(player) and player.Parent then
		Progress.Join(player)
		boards(player)
		Purchases.CheckPasses(player)
	end
end

local lastPick = {}
local arcade = {} -- player -> { Fighter, Ladder = { fighter ids }, Stage }
local tutorial = {} -- player -> { Start = os.clock(), Hits = 0 } while they are in the tutorial

local function setArcade(player, stage, total, result)
	player:SetAttribute("ArcadeStage", stage)
	player:SetAttribute("ArcadeStages", total)
	player:SetAttribute("ArcadeResult", result)
end

local function leave(player)
	if arcade[player] then
		arcade[player] = nil
		setArcade(player, 0, 0, "")
	end
	tutorial[player] = nil
	MatchManager.Leave(player)
end

local function slotOf(player)
	return MatchManager.SlotOf(player)
end

-- the CPU fighter in the player's own private instance
local function myCpu(player)
	local inst = MatchManager.Of(player)
	if inst and inst.Owner == player then
		return MatchManager.Cpu(inst), inst
	end
	return nil, inst
end

local Handlers = {}

-- a mode switch inside the pick cooldown is ignored whole (never leaves you outside a match)
local function pickReady(player)
	return os.clock() - (lastPick[player] or -math.huge) >= DuelConfig.PickCooldown
end

local function picked(player)
	lastPick[player] = os.clock()
end

-- ONLINE
function Handlers.Pick(player, n)
	n = V.Fighter(n)
	if not n or not pickReady(player) then
		return
	end
	picked(player)
	if arcade[player] or tutorial[player] then
		leave(player)
	end
	MatchManager.Online(player, n)
end

function Handlers.Leave(player)
	leave(player)
end

local function private(player, n, kind, mapId, rules)
	n = V.Fighter(n)
	if not n or not pickReady(player) then
		return nil
	end
	picked(player)
	leave(player)
	return MatchManager.Private(player, n, kind, mapId, rules), n
end

-- TRAINING (practice): you against the opponent you chose, who fights back at the chosen level; no rounds
-- mapId (optional): a stage from Maps ("Random" too); none or a bad one = the practice hall
function Handlers.Train(player, n, opponent, level, mapId)
	local inst, mine = private(player, n, "training", V.Map(mapId, true))
	if inst then
		local m = MatchManager.AddCpu(inst, player, mine, nil, V.Fighter(opponent))
		level = V.OneOf(level, DuelConfig.Ai.Levels)
		if m and level then
			Sparring.SetLevel(m, level)
		end
	end
end

-- VS CPU: you against a CPU fighter (yours to choose) of the chosen level, with the full match rules
-- mapId (optional): a fight stage from Maps ("Random" too); none or a bad one = a random stage
-- rules (optional): "Knockout" for the KNOCKOUT ruleset; anything else is a Duel
function Handlers.VsCpu(player, n, level, opponent, mapId, rules)
	local inst, mine = private(player, n, "cpu", V.Map(mapId, false), rules == "Knockout" and "Knockout" or nil)
	if inst then
		MatchManager.AddCpu(inst, player, mine, V.OneOf(level, DuelConfig.Ai.Levels) or DuelConfig.Ai.Default, V.Fighter(opponent))
	end
end

-- ARCADE: the next opponent on the ladder steps in (a new pairing = a new match)
local function arcadeStage(player)
	local a = arcade[player]
	local inst = MatchManager.Of(player)
	if not (a and inst and inst.Owner == player) then
		return
	end
	MatchManager.RemoveCpu(inst)
	local levels = DuelConfig.Arcade.Levels
	local opp = a.Ladder[a.Stage]
	MatchManager.SetMap(inst, Maps.HomeOf(DuelConfig.Roster[opp].Name)) -- each rival fights on their home stage
	MatchManager.AddCpu(inst, player, a.Fighter, levels[math.min(a.Stage, #levels)], opp)
	setArcade(player, a.Stage, #a.Ladder, "")
end

function Handlers.Arcade(player, n)
	local inst, mine = private(player, n, "arcade")
	if not inst then
		return
	end
	local pool = {}
	for i = 1, #DuelConfig.Roster do
		if i ~= mine then
			table.insert(pool, i)
		end
	end
	local ladder = {}
	for _ = 1, math.min(DuelConfig.Arcade.Stages, #pool) do
		table.insert(ladder, table.remove(pool, math.random(1, #pool)))
	end
	arcade[player] = { Fighter = mine, Ladder = ladder, Stage = 1 }
	arcadeStage(player)
end

-- after an arcade match: NEXT FIGHT (won) or CONTINUE (lost: the same stage again)
function Handlers.ArcadeNext(player)
	local a = arcade[player]
	local inst = MatchManager.Of(player)
	local res = player:GetAttribute("ArcadeResult")
	if not (a and inst) or inst.Match:Phase() ~= "over" then
		return
	end
	if res == "won" then
		a.Stage += 1
		arcadeStage(player)
	elseif res == "lost" then
		arcadeStage(player)
	end
end

-- TUTORIAL: training with a dummy that starts out standing still (the tutorial changes its mode per lesson)
function Handlers.Tutorial(player, n)
	local inst, mine = private(player, n, "tutorial")
	if inst then
		local m = MatchManager.AddCpu(inst, player, mine, nil, nil)
		if m then
			Sparring.SetMode(m, "stand")
			Sparring.SetLevel(m, "Easy")
		end
		tutorial[player] = { Start = os.clock(), Hits = 0 }
	end
end

-- the tutorial's last lesson is done: pays once per profile, and only for a tutorial really played here
-- (long enough, with real hits on the dummy); skipping through it still finishes it, without the coins
function Handlers.TutorialDone(player)
	local t = tutorial[player]
	local S = DuelConfig.Security
	if t and os.clock() - t.Start >= S.TutorialMinSeconds and t.Hits >= S.TutorialMinHits then
		if Profile.Reward(player, "Tutorial") > 0 then
			Progress.Tutorial(player)
		end
	end
end

-- SHOP
function Handlers.Buy(player, id)
	id = V.Str(id)
	if id then
		Profile.Buy(player, id)
	end
end

function Handlers.Equip(player, id)
	id = V.Str(id)
	if id then
		Profile.Equip(player, id)
	end
end

-- swap one unfinished daily mission (free, Rerolls a day)
function Handlers.Reroll(player, i)
	if type(i) == "number" and i == i and i >= 1 and i <= DuelConfig.Progression.Missions.Daily then
		Progress.Reroll(player, math.floor(i))
	end
end

function Handlers.GetProfile(player)
	Profile.Send(player)
end

function Handlers.Rematch(player)
	local inst = MatchManager.Of(player)
	local slot = slotOf(player)
	if inst and slot then
		inst.Match:Rematch(slot)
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
	if m and V.Dir(face) then
		Combat.Attack(m, face)
	end
end

function Handlers.Heavy(player, face)
	local m = myBody(player)
	if m and V.Dir(face) then
		Combat.Heavy(m, face)
	end
end

function Handlers.Special(player, slot, face)
	local m = myBody(player)
	if m and V.Int(slot, 1, 2) and V.Dir(face) then
		Combat.Special(m, slot, face)
	end
end

function Handlers.Stance(player)
	local m = myBody(player)
	if m then
		Combat.Stance(m)
	end
end

function Handlers.Ultimate(player, face)
	local m = myBody(player)
	if m and V.Dir(face) then
		Combat.Ultimate(m, face)
	end
end

-- TRAINING only: what the CPU partner does ("fight" | "stand" | "block" | "jump" | "swing"), its level, a reset
function Handlers.PartnerMode(player, mode)
	local m, inst = myCpu(player)
	mode = V.Str(mode, 12)
	if m and mode and inst.Kind ~= "cpu" and inst.Kind ~= "arcade" then
		Sparring.SetMode(m, mode)
	end
end

function Handlers.PartnerLevel(player, level)
	local m, inst = myCpu(player)
	level = V.OneOf(level, DuelConfig.Ai.Levels)
	if m and level and inst.Kind ~= "cpu" and inst.Kind ~= "arcade" then
		Sparring.SetLevel(m, level)
	end
end

function Handlers.SaveSettings(player, t)
	if type(t) == "table" then
		Settings.Save(player, t)
	end
end

-- TRAINING options on your own body: "InfiniteMeter" true/false (the meter stays full)
local TRAINING_OPTIONS = { InfiniteMeter = "InfMeter" }
function Handlers.TrainingOption(player, name, on)
	local inst = MatchManager.Of(player)
	local attr = type(name) == "string" and TRAINING_OPTIONS[name]
	local m = myBody(player)
	if attr and type(on) == "boolean" and m and inst and inst.Kind == "training" then
		m:SetAttribute(attr, on or nil)
	end
end

function Handlers.Board(player, id)
	local d = Profile.Get(player)
	local st = d and d.Prog and d.Prog.Stats
	if type(id) == "string" and #id <= 12 then
		Leaderboard.Send(player, id, st and (id == "Wins" and st.OnlineWins or id == "Streak" and st.OnlineBest) or nil)
	end
end

function Handlers.Reset(player)
	local m, inst = myCpu(player)
	if m and slotOf(player) and (inst.Kind == "training" or inst.Kind == "tutorial") then
		MatchManager.ResetPair(inst)
	end
end

function Handlers.Block(player, on)
	local m = myBody(player)
	if m and type(on) == "boolean" then
		Combat.Block(m, on)
	end
end

function Handlers.Throw(player, face)
	local m = myBody(player)
	if m and V.Dir(face) then
		Combat.Throw(m, face)
	end
end

function Handlers.Burst(player)
	local m = myBody(player)
	if m then
		Combat.Burst(m)
	end
end

function Handlers.Dodge(player, dir)
	local m = myBody(player)
	if m and V.Dir(dir) then
		Combat.Dodge(m, dir)
	end
end

-- KNOCKOUT: the recovery special (once per airtime; the server checks the ruleset and the air)
function Handlers.Recover(player, face)
	local m = myBody(player)
	if m and V.Dir(face) then
		Combat.Recover(m, face)
	end
end

Net.OnServerEvent:Connect(function(player, msg, ...)
	local h = type(msg) == "string" and Handlers[msg]
	if h and Security.Allow(player, msg) then
		-- one failing request never stops the others; the reason goes to Output so it can be fixed
		Report.Run("request " .. msg .. " from " .. player.Name, h, player, ...)
	end
end)

MatchManager.Init(Net, {
	-- the player's cosmetics ride on the body, for the versus and results screens
	Spawned = function(player, _, _, m)
		m:SetAttribute("Banner", player:GetAttribute("Banner") or "")
		m:SetAttribute("Title", player:GetAttribute("Title") or "")
	end,
	MatchOver = function(inst, champ, seconds)
		for slot = 1, 2 do
			local o = inst.Slots[slot]
			if o and not MatchManager.IsCpu(o) then
				local other = inst.Slots[3 - slot]
				local cpu = MatchManager.IsCpu(other) and other.Cpu and other.Character:GetAttribute("CpuLevel") or nil
				local opp = other and not MatchManager.IsCpu(other) and other.UserId or nil -- the same real opponent pays less
				local _, rate = Profile.Reward(o, slot == champ and "Win" or "Loss", cpu, { Seconds = seconds, Opponent = opp })
				local f = DuelConfig.Roster[o:GetAttribute("Fighter") or 0] -- (the arcade clear below needs it too)
				if Progress.Real[inst.Kind] then
					Progress.Match(o, { Won = slot == champ, Cpu = cpu, Fighter = f and f.Name, Rate = rate, Online = inst.Kind == "online" and not cpu })
					boards(o)
				end
				local a = arcade[o]
				if a then
					local won = slot == champ
					if won and a.Stage >= #a.Ladder then
						setArcade(o, a.Stage, #a.Ladder, "clear")
						Profile.Reward(o, "Arcade")
						Progress.Arcade(o, f and f.Name)
					else
						setArcade(o, a.Stage, #a.Ladder, won and "won" or "lost")
					end
				end
			end
		end
	end,
})

local combatHooks = table.clone(MatchManager.Combat)
-- the tutorial counts real hits on its dummy (its reward needs them)
combatHooks.OnHit = function(attacker, victim)
	local p = MatchManager.Combat.PlayerOf(attacker)
	local t = p and tutorial[p]
	if t and victim:GetAttribute("Partner") then
		t.Hits += 1
	end
end
-- missions count damaging hits in real matches (not training, not the tutorial)
combatHooks.OnDamage = function(attacker, _, info, combo)
	local p = MatchManager.Combat.PlayerOf(attacker)
	local inst = p and MatchManager.Of(p)
	if inst and Progress.Real[inst.Kind] then
		Progress.Hit(p, info, combo, attacker)
	end
end
Combat.Init(Net, combatHooks)

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Slot", 0)
	player:SetAttribute("MatchId", 0)
	task.spawn(Settings.Load, player)
	task.spawn(join, player)
end)
Players.PlayerRemoving:Connect(function(player)
	leave(player)
	Settings.Leave(player)
	Leaderboard.Flush(player)
	Profile.Leave(player)
	Security.Forget(player)
	lastPick[player] = nil
end)
for _, p in ipairs(Players:GetPlayers()) do
	p:SetAttribute("Slot", 0)
	p:SetAttribute("MatchId", 0)
	task.spawn(Settings.Load, p)
	task.spawn(join, p)
end
-- cosmetics changed in the shop: the body in the arena shows them too
Profile.OnChanged = function(player)
	local m = slotOf(player) and player.Character
	if m then
		m:SetAttribute("Banner", player:GetAttribute("Banner") or "")
		m:SetAttribute("Title", player:GetAttribute("Title") or "")
	end
end

-- each part runs on its own: an error in one (reported, see Report) never freezes the matches
RunService.Heartbeat:Connect(function(dt)
	Report.Run("combat step", Combat.Step, dt)
	Report.Run("match step", MatchManager.Step, dt)
	Report.Run("leaderboard step", Leaderboard.Step)
end)
]==],
["Match"] = [==[--[[
	MATCH  (ServerScriptService.Duels.Match)   the MatchController: rounds, clock, results, rematch
	Runs whenever two fighters stand in the arena and it is not TRAINING (online duels and VS CPU).
	  intro  both are put on their marks, healed (the meter carries between rounds); the clients play the
	         versus screen (first round) and "ROUND n" / "FIGHT!"; nobody may act yet
	  fight  the clock runs (RoundTime). A K.O. or the clock running out ends the round: on time the fighter
	         with more health left wins it (equal = a draw: the round is played again)
	  ko     the loser is down, the winner celebrates; then the next round, or
	  over   someone has RoundsToWin: the results (winner, max combo, damage dealt) until a REMATCH (VS CPU:
	         yours is enough; online: both players) or someone leaves
	Every match instance (MatchManager) has its own Match. Everything its clients show comes from attributes
	on that instance's folder, workspace.DuelMatches.<id>:
	  DuelPhase ("none" | "training" | "intro" | "fight" | "ko" | "over"), DuelPhaseAt (server time),
	  DuelMatchId (new pairing), DuelRound, DuelWins1, DuelWins2, DuelRoundsToWin, DuelRoundEnd,
	  DuelRoundWinner (slot, 0 = draw), DuelResult ("KO" | "PERFECT" | "TIME" | "DRAW"), DuelWinner (match),
	  DuelMaxCombo1/2, DuelDamage1/2, DuelRematch1/2
	Combat asks Match.CanAct() before it takes any request.
	KNOCKOUT (hooks.Rules() == "Knockout"): one long round (DuelConfig.Knockout.Time) with Lives each. A body
	past a blast line loses a life (RingOut) and comes back on a lantern (hooks.Respawn); the last life lost
	ends the match. At time: more lives wins, then lower damage; level: SUDDEN DEATH (one life each from
	SuddenDeath.Percent damage), and still level after its time: the lower damage, level again: another.
	Attributes: DuelRules, DuelLives1/2, DuelSudden, DuelRingOutAt, DuelRingOutSlot; each body's Percent.

	Match.new(folder, hooks) -> match   hooks: Body(slot) -> model, Training() -> bool, Reset(model, slot),
	  IsCpu(slot) -> bool, MatchOver(champ, seconds)
	match:Step()   match:OnKo(loser, winner) -> true if the match handled it   match:CanAct() -> bool
	match:Rematch(slot)   match:Phase() -> name   match:RingOut(model, slot) -> true if the match took the life
	more hooks: Rules() -> "Duel" | "Knockout", Respawn(model, slot)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Match = {}
Match.__index = Match
local R = DuelConfig.Rounds
local K = DuelConfig.Knockout
local KnockoutLeader = require(RS.Duels:WaitForChild("Knockout")).Leader

local function now()
	return DuelConfig.Now()
end

local function set(self, k, v)
	self.Folder:SetAttribute(k, v)
end

local function phase(self, name)
	local st = self.st
	st.Phase, st.At = name, now()
	set(self, "DuelPhase", name)
	set(self, "DuelPhaseAt", st.At)
end

function Match:Phase()
	return self.st.Phase
end

function Match:CanAct()
	local st = self.st
	return st.Phase == "fight" or st.Phase == "training" or st.Phase == "none"
end

local function bodies(self)
	return self.hooks.Body(1), self.hooks.Body(2)
end

local function knockout(self)
	return self.hooks.Rules ~= nil and self.hooks.Rules() == "Knockout"
end

-- the damage a body took this life (sudden death starts everyone at SuddenDeath.Percent: not dealt by anyone)
local function taken(self, m)
	return math.max(0, (m:GetAttribute("Percent") or 0) - (self.st.Sudden and K.SuddenDeath.Percent or 0))
end

local function setLives(self, slot, n)
	self.st.Lives[slot] = n
	set(self, "DuelLives" .. slot, n)
end

local function startRound(self)
	local st, hooks = self.st, self.hooks
	set(self, "DuelRound", st.Round)
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelRoundWinner", -1)
	set(self, "DuelResult", "")
	local a, b = bodies(self)
	for slot, m in ipairs({ a, b }) do
		if m then
			hooks.Reset(m, slot, st.Round > 1)
		end
	end
	phase(self, "intro")
	st.IntroLen = st.Round == 1 and (R.VersusTime + R.IntroTime) or R.IntroTime
end

local function newMatch(self, pair)
	local st = self.st
	st.Pair = pair
	st.Id += 1
	st.Round, st.Wins = 1, { 0, 0 }
	st.MaxCombo, st.Damage = { 0, 0 }, { 0, 0 }
	st.Votes = { false, false }
	st.StartedAt = now()
	set(self, "DuelMatchId", st.Id)
	local ko = knockout(self)
	st.Knockout = ko
	set(self, "DuelRules", ko and "Knockout" or "Duel")
	set(self, "DuelRoundsToWin", ko and 1 or R.ToWin)
	st.Lives, st.Sudden = {}, false
	set(self, "DuelSudden", false)
	set(self, "DuelRingOutSlot", 0)
	for i = 1, 2 do
		setLives(self, i, ko and K.Lives or 0)
	end
	set(self, "DuelWins1", 0)
	set(self, "DuelWins2", 0)
	set(self, "DuelWinner", 0)
	set(self, "DuelRematch1", false)
	set(self, "DuelRematch2", false)
	for i = 1, 2 do
		set(self, "DuelMaxCombo" .. i, 0)
		set(self, "DuelDamage" .. i, 0)
	end
	startRound(self)
end

local function endRound(self, winnerSlot, result)
	local st = self.st
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelRoundWinner", winnerSlot)
	set(self, "DuelResult", result)
	if winnerSlot > 0 then
		st.Wins[winnerSlot] += 1
		set(self, "DuelWins" .. winnerSlot, st.Wins[winnerSlot])
	end
	phase(self, "ko")
end

-- a K.O. during a match round
function Match:OnKo(loser, winner)
	local st = self.st
	if st.Phase ~= "fight" then
		return st.Phase ~= "none" and st.Phase ~= "training"
	end
	local a, b = bodies(self)
	local ws = winner == a and 1 or (winner == b and 2 or 0)
	local hp = winner and (winner:GetAttribute("Health") or 0) or 0
	endRound(self, ws, hp >= (winner and winner:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth) and "PERFECT" or "KO")
	return true
end

function Match:Rematch(slot)
	local st, hooks = self.st, self.hooks
	if st.Phase ~= "over" or (slot ~= 1 and slot ~= 2) then
		return false
	end
	st.Votes[slot] = true
	set(self, "DuelRematch" .. slot, true)
	local other = 3 - slot
	if st.Votes[other] or hooks.IsCpu(other) then
		newMatch(self, st.Pair)
	end
	return true
end

local function track(self, a, b)
	local st = self.st
	for slot, m in ipairs({ a, b }) do
		local c = m:GetAttribute("Combo") or 0
		if c > st.MaxCombo[slot] then
			st.MaxCombo[slot] = c
			set(self, "DuelMaxCombo" .. slot, c)
		end
	end
end

function Match:Step()
	local st, hooks = self.st, self.hooks
	local a, b = bodies(self)
	if hooks.Training() then
		if st.Phase ~= "training" then
			st.Pair = nil
			set(self, "DuelRoundEnd", 0)
			phase(self, "training")
		end
		return
	end
	if not (a and b) then
		if st.Phase ~= "none" then
			st.Pair = nil
			set(self, "DuelRoundEnd", 0)
			phase(self, "none")
		end
		return
	end
	-- a new pairing starts a new match
	if not st.Pair or st.Pair[1] ~= a or st.Pair[2] ~= b then
		newMatch(self, { a, b })
		return
	end
	local t = now() - st.At
	if st.Phase == "intro" then
		if t >= st.IntroLen then
			phase(self, "fight")
			st.RoundEnd = now() + (st.Knockout and K.Time or R.RoundTime)
			st.StartHp = { a:GetAttribute("Health") or 0, b:GetAttribute("Health") or 0 }
			set(self, "DuelRoundEnd", st.RoundEnd)
		end
	elseif st.Phase == "fight" then
		track(self, a, b)
		if st.Knockout then
			if now() >= st.RoundEnd then
				self:KnockoutTime(a, b)
			end
		elseif now() >= st.RoundEnd then
			-- TIME: more health left wins (as a share of the maximum)
			local ka = (a:GetAttribute("Health") or 0) / (a:GetAttribute("MaxHealth") or 1)
			local kb = (b:GetAttribute("Health") or 0) / (b:GetAttribute("MaxHealth") or 1)
			local w = ka > kb + 1e-6 and 1 or (kb > ka + 1e-6 and 2 or 0)
			endRound(self, w, w == 0 and "DRAW" or "TIME")
			-- the loser on time drops; the winner celebrates
			if w > 0 then
				local loser, winner = w == 1 and b or a, w == 1 and a or b
				loser:SetAttribute("Action", "ko")
				loser:SetAttribute("ActionAt", now())
				winner:SetAttribute("Action", "victory")
				winner:SetAttribute("ActionAt", now())
			end
		end
	elseif st.Phase == "ko" then
		if t >= R.KoTime then
			-- damage dealt this round counts toward the results
			if st.Knockout then -- (damage dealt: every life's percent, counted as each life ends, plus what is left)
				st.Damage[1] += taken(self, b)
				st.Damage[2] += taken(self, a)
			else
				local maxA, maxB = a:GetAttribute("MaxHealth") or 100, b:GetAttribute("MaxHealth") or 100
				st.Damage[1] += math.max(0, (st.StartHp and st.StartHp[2] or maxB) - (b:GetAttribute("Health") or 0))
				st.Damage[2] += math.max(0, (st.StartHp and st.StartHp[1] or maxA) - (a:GetAttribute("Health") or 0))
			end
			set(self, "DuelDamage1", st.Damage[1])
			set(self, "DuelDamage2", st.Damage[2])
			local champ = st.Wins[1] >= (st.Knockout and 1 or R.ToWin) and 1 or (st.Wins[2] >= (st.Knockout and 1 or R.ToWin) and 2 or 0)
			if champ > 0 then
				set(self, "DuelWinner", champ)
				phase(self, "over")
				if hooks.MatchOver then
					hooks.MatchOver(champ, now() - (st.StartedAt or now()))
				end
			else
				st.Round += 1
				startRound(self)
			end
		end
	end
end

-- KNOCKOUT: a body crossed a blast line
function Match:RingOut(model, slot)
	local st = self.st
	if not st.Knockout or st.Phase ~= "fight" then
		return false -- not a match life (between rounds, training): the manager just puts it back
	end
	local other = 3 - slot
	st.Damage[other] += taken(self, model)
	setLives(self, slot, math.max(0, (st.Lives[slot] or 0) - 1))
	set(self, "DuelRingOutAt", now())
	set(self, "DuelRingOutSlot", slot)
	self.hooks.Respawn(model, slot) -- (the last life too: back on the stage for the results)
	if st.Lives[slot] <= 0 then
		endRound(self, other, "KO")
		local w = self.hooks.Body(other)
		if w then
			w:SetAttribute("Action", "victory")
			w:SetAttribute("ActionAt", now())
		end
		model:SetAttribute("Action", "ko")
		model:SetAttribute("ActionAt", now())
	end
	return true
end

-- KNOCKOUT at time: more lives, then lower damage; level: sudden death
function Match:KnockoutTime(a, b)
	local st = self.st
	local w = KnockoutLeader(st.Lives[1], st.Lives[2], a:GetAttribute("Percent") or 0, b:GetAttribute("Percent") or 0)
	if w > 0 then
		local loser, winner = w == 1 and b or a, w == 1 and a or b
		endRound(self, w, "TIME")
		loser:SetAttribute("Action", "ko")
		loser:SetAttribute("ActionAt", now())
		winner:SetAttribute("Action", "victory")
		winner:SetAttribute("ActionAt", now())
		return
	end
	-- SUDDEN DEATH: one life each, already badly hurt, a short clock
	st.Sudden = true
	set(self, "DuelSudden", true)
	for slot, m in ipairs({ a, b }) do
		st.Damage[3 - slot] += taken(self, m)
		setLives(self, slot, 1)
		self.hooks.Respawn(m, slot)
		m:SetAttribute("Percent", K.SuddenDeath.Percent)
	end
	st.RoundEnd = now() + K.SuddenDeath.Time
	set(self, "DuelRoundEnd", st.RoundEnd)
end

function Match.new(folder, hooks)
	local self = setmetatable({ Folder = folder, hooks = hooks, st = { Phase = "none", At = 0, Pair = nil, Id = 0 } }, Match)
	phase(self, "none")
	return self
end

return Match
]==],
["MatchManager"] = [==[--[[
	MATCH MANAGER  (ServerScriptService.Duels.MatchManager)   many matches on one server
	Every match is a MATCH INSTANCE: its own invisible stage (Arena), its two slots, its own Match controller
	(rounds, clock, results) and a folder workspace.DuelMatches.<id> whose attributes the clients read. An
	instance sits at OriginX = (Index - 1) * Matches.Spacing on the X axis, so instances never meet and every
	machine only draws its own. Up to DuelConfig.Matches.Max run at once.
	Kinds: "online" (two players, first come first paired), and private ones that belong to one player:
	  "cpu" (VS CPU), "arcade", "training", "tutorial" (the player and a CPU fighter).
	Player attributes: MatchId (0 = none), MatchX (origin X), Slot (0 = none, 1 left, 2 right), Fighter.
	Fighter bodies carry MatchId and OriginX. An instance closes (stage, folder, CPU body all removed) when
	its last player leaves. Two online players each waiting alone are put together. When every instance is in
	use an online player waits in a queue (Net "Queued", position) and a private mode is refused (Net "Busy").

	MatchManager.Init(net, hooks)   hooks: MatchOver(inst, champ, seconds), Spawned(player, inst, slot)
	MatchManager.Online(player, fighter)          join (or change fighter in) an online match
	MatchManager.Private(player, fighter, kind, mapId, rules)   -> inst | nil   a fresh private instance, the player in
	  slot 1. rules "Knockout" (VS CPU and arcade only) plays the KNOCKOUT ruleset: an open stage with platforms
	  (Knockout.Stage of the map), damage percent, lives and ring-outs; anything else is a Duel
	Instance fields: Rules ("Duel" | "Knockout"), Stage (the Knockout stage, nil in a Duel). Folder attribute Rules.
	MatchManager.SetMap(inst, mapId)   the stage the clients draw (folder attribute MapId). Every stage shares
	  DuelConfig.Arena's walls, floor and spawns, so a map change never moves anyone. Online matches get a
	  random fight stage; private ones the stage the player picked (training and tutorial: the practice hall)
	MatchManager.AddCpu(inst, owner, mine, level, opponent)   MatchManager.RemoveCpu(inst)
	MatchManager.Leave(player)   MatchManager.Of(player) -> inst   MatchManager.OfModel(model) -> inst
	MatchManager.SlotOf(player) -> slot   MatchManager.Cpu(inst) -> model   MatchManager.Count() -> n
	MatchManager.ResetPair(inst)   both bodies back on their marks (training reset)
	MatchManager.Step(dt)   MatchManager.Combat   the hooks Combat.Init takes (every one answers per body)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Rig = require(script.Parent:WaitForChild("Rig"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local Sparring = require(script.Parent:WaitForChild("Sparring"))
local Match = require(script.Parent:WaitForChild("Match"))
local Security = require(script.Parent:WaitForChild("Security"))
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Knockout = require(RS:WaitForChild("Duels"):WaitForChild("Knockout"))
local Report = require(script.Parent:WaitForChild("Report"))

local MM = {}
local M = DuelConfig.Matches
local A = DuelConfig.Arena
local net, hooks
local root -- workspace.DuelMatches
local instances = {} -- [id] = inst
local byIndex = {} -- [index] = inst
local playerInst = {} -- [player] = inst
local queue = {} -- online players waiting for room: { player, fighter }
local nextId = 0

local function now()
	return DuelConfig.Now()
end

-- ===== one instance =====
local function slotOf(inst, player)
	for i = 1, 2 do
		if inst.Slots[i] == player then
			return i
		end
	end
	return nil
end

local function freeSlot(inst)
	for i = 1, 2 do
		if not inst.Slots[i] then
			return i
		end
	end
	return nil
end

-- a slot holds a real Player or a CPU record ({ Partner = true, ... }). Never index .Partner on a Player:
-- a Player has no such member and Roblox throws ("Partner is not a valid member of Player")
local function isCpu(o)
	return typeof(o) == "table" and o.Partner == true
end
MM.IsCpu = isCpu

local function cpuSlot(inst)
	for i = 1, 2 do
		local o = inst.Slots[i]
		if isCpu(o) then
			return i
		end
	end
	return nil
end

local function bodyIn(inst, slot)
	local o = inst.Slots[slot]
	local m = o and o.Character
	return m and m.Parent and m or nil
end

local function humans(inst)
	local n = 0
	for i = 1, 2 do
		local o = inst.Slots[i]
		if o and not isCpu(o) then
			n += 1
		end
	end
	return n
end

local function isTraining(inst)
	local ci = cpuSlot(inst)
	return ci ~= nil and not inst.Slots[ci].Cpu
end

local function place(inst, slot, x, y)
	local o = inst.Slots[slot]
	if o and not isCpu(o) then
		net:FireClient(o, "Place", x or inst.OriginX + A.Spawns[slot], y) -- the player's machine owns its body
	end
end

local function resetBody(inst, m, slot, keepMeter)
	Combat.Setup(m, keepMeter)
	Rig.Reset(m, slot)
	Security.Mover.Trust(m)
	place(inst, slot)
	local l = inst.Lanterns and inst.Lanterns[slot]
	if l then
		l.Part:Destroy()
		inst.Lanterns[slot] = nil
	end
end

-- KNOCKOUT: a lost life. Back above the stage's centre on a lantern platform that sinks slowly, untouchable
-- for Respawn.Protect seconds (attacking ends that early); damage back to 0, the meter kept
local function respawn(inst, m, slot)
	local K = DuelConfig.Knockout
	local arena = inst.Folder:FindFirstChild("DuelArena")
	Combat.Setup(m, true)
	local y = A.FloorY + K.Respawn.Height
	Rig.Reset(m, slot, inst.OriginX, y)
	Security.Mover.Trust(m)
	place(inst, slot, inst.OriginX, y)
	Combat.Protect(m, K.Respawn.Protect)
	if arena then
		inst.Lanterns = inst.Lanterns or {}
		local old = inst.Lanterns[slot]
		if old then
			old.Part:Destroy()
		end
		inst.Lanterns[slot] = { Part = Arena.Lantern(arena, inst.OriginX, slot), Until = now() + K.Respawn.Protect }
	end
end

-- a fight stage at random (no practice hall)
local function randomMap()
	local list = Maps.List()
	return list[math.random(1, #list)].Id
end

function MM.SetMap(inst, mapId)
	inst.MapId = Maps.Valid(mapId) and mapId or Maps.Default
	inst.Folder:SetAttribute("MapId", inst.MapId)
	if inst.Rules == "Knockout" then -- every Knockout stage has its own floor and platforms
		inst.Stage = Knockout.Stage(inst.MapId)
		Arena.Build(inst.Folder, inst.OriginX, inst.Stage)
	end
end

local function create(kind, owner, mapId, rules)
	if MM.Count() >= M.Max then
		return nil
	end
	local index
	for i = 1, M.Max do
		if not byIndex[i] then
			index = i
			break
		end
	end
	if not index then
		return nil
	end
	nextId += 1
	local inst = {
		Id = nextId,
		Index = index,
		OriginX = (index - 1) * M.Spacing,
		Kind = kind,
		Owner = owner,
		Slots = {},
		CreatedAt = now(),
		Rules = (rules == "Knockout" and (kind == "cpu" or kind == "arcade")) and "Knockout" or "Duel",
	}
	local folder = Instance.new("Folder")
	folder.Name = tostring(nextId)
	folder:SetAttribute("MatchId", nextId)
	folder:SetAttribute("Kind", kind)
	folder:SetAttribute("OriginX", inst.OriginX)
	folder:SetAttribute("Rules", inst.Rules)
	inst.Folder = folder
	if not Maps.Valid(mapId) or (inst.Rules == "Knockout" and not (Maps.Get(mapId).Rulesets or {}).Knockout) then
		mapId = (kind == "training" or kind == "tutorial") and "PracticeHall" or randomMap()
	end
	if inst.Rules ~= "Knockout" then
		Arena.Build(folder, inst.OriginX)
	end
	MM.SetMap(inst, mapId)
	inst.Match = Match.new(folder, {
		Body = function(slot)
			return bodyIn(inst, slot)
		end,
		Training = function()
			return isTraining(inst)
		end,
		IsCpu = function(slot)
			local o = inst.Slots[slot]
			return isCpu(o) and o.Cpu == true
		end,
		Reset = function(m, slot, keepMeter)
			resetBody(inst, m, slot, keepMeter)
		end,
		Rules = function()
			return inst.Rules
		end,
		Respawn = function(m, slot)
			respawn(inst, m, slot)
		end,
		MatchOver = function(champ, seconds)
			if hooks.MatchOver then
				hooks.MatchOver(inst, champ, seconds)
			end
		end,
	})
	folder.Parent = root
	instances[inst.Id] = inst
	byIndex[index] = inst
	return inst
end

function MM.RemoveCpu(inst)
	local i = cpuSlot(inst)
	if i then
		local m = inst.Slots[i].Character
		Sparring.Free(m)
		Combat.Free(m)
		m:Destroy()
		inst.Slots[i] = nil
	end
end

local function close(inst)
	if inst.Closed then
		return
	end
	inst.Closed = true
	MM.RemoveCpu(inst)
	instances[inst.Id] = nil
	if byIndex[inst.Index] == inst then
		byIndex[inst.Index] = nil
	end
	inst.Folder:Destroy()
end

local function enter(inst, player, slot, fighter)
	inst.Slots[slot] = player
	playerInst[player] = inst
	player:SetAttribute("MatchId", inst.Id)
	player:SetAttribute("MatchX", inst.OriginX)
	player:SetAttribute("Slot", slot)
	player:SetAttribute("Fighter", fighter)
	local m = Rig.Spawn(player, slot, fighter, inst.OriginX, inst.Id)
	m:SetAttribute("Rules", inst.Rules)
	Combat.Setup(m)
	Security.Mover.Watch(m)
	if hooks.Spawned then
		hooks.Spawned(player, inst, slot, m)
	end
	net:FireClient(player, "Entered", slot)
end

-- take a player out of their instance (the instance closes when no player is left in it)
local function unseat(player)
	local inst = playerInst[player]
	playerInst[player] = nil
	if not inst then
		return
	end
	local slot = slotOf(inst, player)
	if inst.Owner == player then
		MM.RemoveCpu(inst) -- a private match is over when its player leaves
	end
	if slot then
		inst.Slots[slot] = nil
	end
	if player.Character then
		Security.Mover.Forget(player.Character)
		player.Character:Destroy()
	end
	player.Character = nil
	if humans(inst) == 0 then
		close(inst)
	end
end

local function unqueue(player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end

function MM.Leave(player)
	unqueue(player)
	unseat(player)
	player:SetAttribute("Slot", 0)
	player:SetAttribute("MatchId", 0)
	player:SetAttribute("MatchX", 0)
end

-- an online instance with room: one waiting player first (they get paired), then any with a free slot
local function openOnline(except)
	local best
	for _, inst in pairs(instances) do
		if inst.Kind == "online" and inst ~= except and freeSlot(inst) and humans(inst) > 0 then
			if not best or inst.Id < best.Id then
				best = inst
			end
		end
	end
	return best
end

function MM.Online(player, fighter)
	local cur = playerInst[player]
	if cur and cur.Kind == "online" then
		local slot = slotOf(cur, player)
		if slot then -- already in: swap fighter in place
			enter(cur, player, slot, fighter)
			return cur
		end
	end
	MM.Leave(player)
	local inst = openOnline() or create("online")
	if not inst then
		table.insert(queue, { player = player, fighter = fighter })
		player:SetAttribute("Fighter", fighter)
		net:FireClient(player, "Queued", #queue)
		return nil
	end
	enter(inst, player, freeSlot(inst), fighter)
	return inst
end

function MM.Private(player, fighter, kind, mapId, rules)
	MM.Leave(player)
	local inst = create(kind, player, mapId, rules)
	if not inst then
		net:FireClient(player, "Busy")
		return nil
	end
	enter(inst, player, 1, fighter)
	return inst
end

-- a CPU fighter in the instance's free slot: the opponent the player chose, or another fighter at random.
-- level = a difficulty (VS CPU / arcade: full match rules); nil = a TRAINING partner (no rounds)
function MM.AddCpu(inst, owner, mine, level, opponent)
	local slot = freeSlot(inst)
	if not slot then
		return nil
	end
	local n = opponent
	if not (type(n) == "number" and DuelConfig.Roster[n]) then
		n = math.random(1, #DuelConfig.Roster - 1)
		if n >= mine then
			n += 1
		end
	end
	local m = Rig.SpawnPartner(slot, n, inst.OriginX, inst.Id)
	m:SetAttribute("Rules", inst.Rules)
	Combat.Setup(m)
	inst.Slots[slot] = { Partner = true, Character = m, Owner = owner, Cpu = level ~= nil }
	Sparring.SetMode(m, "fight") -- a real opponent that moves, attacks and blocks
	if level then
		Sparring.SetLevel(m, level)
		m:SetAttribute("Cpu", true)
	end
	return m
end

function MM.Cpu(inst)
	local i = inst and cpuSlot(inst)
	return i and inst.Slots[i].Character or nil
end

function MM.Of(player)
	return playerInst[player]
end

function MM.OfModel(model)
	local id = model and model:GetAttribute("MatchId")
	return id and instances[id] or nil
end

function MM.SlotOf(player)
	local inst = playerInst[player]
	return inst and slotOf(inst, player) or nil
end

function MM.Count()
	local n = 0
	for _ in pairs(instances) do
		n += 1
	end
	return n
end

function MM.All()
	return instances
end

function MM.ResetPair(inst)
	for i = 1, 2 do
		local m = bodyIn(inst, i)
		if m then
			resetBody(inst, m, i)
		end
	end
end

-- ===== Combat asks about one body at a time =====
MM.Combat = {
	Opponent = function(model)
		local inst = MM.OfModel(model)
		if not inst then
			return nil
		end
		for i = 1, 2 do
			local m = bodyIn(inst, i)
			if m and m ~= model then
				return m
			end
		end
		return nil
	end,
	PlayerOf = function(model)
		local inst = MM.OfModel(model)
		if not inst then
			return nil
		end
		for i = 1, 2 do
			local o = inst.Slots[i]
			if o and not isCpu(o) and o.Character == model then
				return o
			end
		end
		return nil
	end,
	Training = function(model)
		local inst = MM.OfModel(model)
		return inst ~= nil and isTraining(inst)
	end,
	Stage = function(model) -- the Knockout stage this body fights on (nil: a Duel)
		local inst = MM.OfModel(model)
		return inst and inst.Stage or nil
	end,
	CanAct = function(model)
		local inst = MM.OfModel(model)
		return inst ~= nil and inst.Match:CanAct()
	end,
	Ko = function(loser, winner)
		local inst = MM.OfModel(loser)
		if not inst or inst.Match:OnKo(loser, winner) then
			return -- a match round: the match controller takes it from here
		end
		task.delay(DuelConfig.Combat.KoTime, function()
			if inst.Closed then
				return
			end
			for i = 1, 2 do
				local m = bodyIn(inst, i)
				if m and (m == loser or m == winner) then
					resetBody(inst, m, i)
				end
			end
		end)
	end,
}

-- ===== every Heartbeat =====
local function keepHonest(inst)
	for slot = 1, 2 do
		local m = bodyIn(inst, slot)
		local r = m and m:FindFirstChild("HumanoidRootPart")
		if r and inst.Stage then
			-- KNOCKOUT: no walls; past a blast line is a lost life (the match decides), then a respawn
			local pos = r.Position
			local lx = pos.X - inst.OriginX
			if math.abs(pos.Z) > 0.5 then
				r.CFrame = CFrame.new(pos.X, pos.Y, 0)
				Security.Mover.Trust(m)
			end
			if Knockout.Out(inst.Stage, lx, pos.Y - DuelConfig.RootHeight()) then
				if not inst.Match:RingOut(m, slot) then
					respawn(inst, m, slot)
				end
			end
		elseif r then
			local pos = r.Position
			local lx = pos.X - inst.OriginX
			if pos.Y < A.KillY then
				r.CFrame = CFrame.new(inst.OriginX + A.Spawns[slot], A.FloorY + DuelConfig.RootHeight(), 0)
				r.AssemblyLinearVelocity = Vector3.zero
				Security.Mover.Trust(m)
			elseif math.abs(pos.Z) > 0.5 or math.abs(lx) > A.HalfWidth + 0.5 then
				r.CFrame = CFrame.new(inst.OriginX + math.clamp(lx, -A.HalfWidth, A.HalfWidth), pos.Y, 0)
				Security.Mover.Trust(m)
			end
		end
	end
end

-- two online players each waiting alone: the newer one joins the older one's instance
local function pairLonely()
	local lonely = {}
	for _, inst in pairs(instances) do
		if inst.Kind == "online" and humans(inst) == 1 and not cpuSlot(inst) and inst.Match:Phase() == "none" then
			table.insert(lonely, inst)
		end
	end
	if #lonely < 2 then
		return
	end
	table.sort(lonely, function(a, b)
		return a.Id < b.Id
	end)
	for i = 2, #lonely, 2 do
		local host, guest = lonely[i - 1], lonely[i]
		local p = guest.Slots[1] or guest.Slots[2]
		local fighter = p:GetAttribute("Fighter") or 1
		unseat(p)
		enter(host, p, freeSlot(host), fighter)
	end
end

local function fillQueue()
	while #queue > 0 do
		local q = queue[1]
		if not q.player.Parent then
			table.remove(queue, 1)
		else
			local inst = openOnline() or create("online")
			if not inst then
				return
			end
			table.remove(queue, 1)
			enter(inst, q.player, freeSlot(inst), q.fighter)
		end
	end
end

-- KNOCKOUT each step: lanterns sink and go out; the CPU's own platform copies are solid only under its feet
local function stepKnockout(inst, dt)
	local K = DuelConfig.Knockout
	for slot, l in pairs(inst.Lanterns or {}) do
		if now() >= l.Until or not l.Part.Parent then
			l.Part:Destroy()
			inst.Lanterns[slot] = nil
		else
			l.Part.CFrame = l.Part.CFrame - Vector3.new(0, K.Respawn.Sink * (dt or 1 / 60), 0)
		end
	end
	local ci = cpuSlot(inst)
	local m = ci and inst.Slots[ci].Character
	local r = m and m:FindFirstChild("HumanoidRootPart")
	local arena = inst.Folder:FindFirstChild("DuelArena")
	if r and arena then
		local foot = r.Position.Y - DuelConfig.RootHeight()
		local dropping = (m:GetAttribute("DropUntil") or 0) > now()
		for _, p in ipairs(arena:GetChildren()) do
			if p.Name == "CpuPlatform" then
				local solid = not dropping and foot >= (p:GetAttribute("Top") or 0) - 0.15
				if p.CanCollide ~= solid then
					p.CanCollide = solid
				end
			end
		end
	end
end

-- the CPU fighter's turn (or standing still while nobody may act)
local function stepCpu(inst, dt)
	local ci = cpuSlot(inst)
	if not ci then
		return
	end
	local m = inst.Slots[ci].Character
	if inst.Match:CanAct() then
		Sparring.Step(m, bodyIn(inst, 3 - ci), dt)
	else
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:Move(Vector3.zero, false)
		end
	end
end

-- one instance's frame; the rounds first, and each part apart, so a failing CPU or stage never stops the rounds
local function stepInstance(inst, dt)
	local id = tostring(inst.Id)
	Report.Run("match " .. id .. " rounds", inst.Match.Step, inst.Match)
	if inst.Stage then
		Report.Run("match " .. id .. " knockout stage", stepKnockout, inst, dt)
	end
	Report.Run("match " .. id .. " cpu", stepCpu, inst, dt)
	Report.Run("match " .. id .. " bounds", keepHonest, inst)
end

function MM.Step(dt)
	-- every instance on its own: one broken match never stops the others (or the queue below)
	for _, inst in pairs(instances) do
		stepInstance(inst, dt)
	end
	Report.Run("movement check", Security.Mover.Step, dt)
	Report.Run("pairing", pairLonely)
	Report.Run("queue", fillQueue)
end

function MM.Init(remote, h)
	net, hooks = remote, h or {}
	root = workspace:FindFirstChild("DuelMatches") or Instance.new("Folder")
	root.Name = "DuelMatches"
	root.Parent = workspace
end

return MM
]==],
["Profile"] = [==[--[[
	PROFILE  (ServerScriptService.Duels.Profile)   coins, record and cosmetics, saved per player
	DataStore "DuelProfile_v1": { Coins, Wins, Losses, Owned = { itemId = true }, Equipped = { Banner, Title },
	TutorialDone }. The server is the only one that changes it:
	  Profile.Reward(player, kind, cpuLevel)   kind "Win" | "Loss" | "Tutorial" (once); VIP earns x VipBonus
	  Profile.Buy(player, itemId)               enough coins, not owned yet -> owned (and equipped)
	  Profile.Equip(player, itemId | kind)      an owned item, or a kind ("Banner" / "Title") to take it off
	  Profile.Grant(player, coins, reason)      THE one way coins change (rewards, buys, later Robux): logged
	Every change is mirrored to the player: attributes Coins, Banner (item id), Title (item id), Vip, and the
	whole profile in Net "Profile" t (the shop reads it).
	SAVING (SafeStore): session-locked UpdateAsync with retries; saves SaveGap seconds after a change, every
	AutoSave seconds, on leave (releasing the lock) and when the server shuts down (BindToClose).
	IF THE LOAD FAILS the player plays on a blank profile that is NEVER saved (so their real data is safe),
	purchases are off, and the client is told (attribute DataLoaded = false, Net "DataWarning").
	SchemaVersion 2 (v1 = the old record without it; every field carries over unchanged).
	REWARD FARMING: a match shorter than MinRewardSeconds pays nothing; the same real opponent again and again
	on one server pays less each time (FarmFree matches a day at full rate, then -FarmStep each, down to FarmMin).
	PASSES and RECEIPTS (Duels.Purchases asks; this module keeps them): Passes = { key = true } is the last
	known ownership (a failed check never takes a perk away); Receipts = { purchaseId = time } so a repeated
	receipt never grants twice. SchemaVersion 3 adds both (older records load with them empty).
	  Profile.SetPass(player, key, owns)   Profile.Receipt(player, purchaseId, apply) -> "granted" | "retry"
	PROGRESSION (Duels.Progress changes it, Duels.Progression says what is valid): Prog = levels, mastery,
	missions and login gifts. SchemaVersion 4 adds it (older records start from Progression.Blank(); nothing
	they had changes meaning).
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local SafeStore = require(script.Parent:WaitForChild("SafeStore"))
local Progression = require(RS.Duels:WaitForChild("Progression"))

local Profile = { SaveGap = 8, AutoSave = 60, Version = 4, MaxReceipts = 200, MinRewardSeconds = 20, FarmFree = 3, FarmStep = 0.25, FarmMin = 0.25 }
local SHOP = DuelConfig.Shop
local net
local data, dirty, lastWrite, loaded, farm = {}, {}, {}, {}, {}

-- v1 records had no SchemaVersion; every field is kept as it was. v3 adds Passes and Receipts (empty).
local function migrate(t)
	local v = tonumber(t.SchemaVersion) or 1
	if v < 3 then
		t.Passes = type(t.Passes) == "table" and t.Passes or {}
		t.Receipts = type(t.Receipts) == "table" and t.Receipts or {}
		t.SchemaVersion = 3
	end
	if (tonumber(t.SchemaVersion) or 1) < 4 then
		t.Prog = type(t.Prog) == "table" and t.Prog or Progression.Blank()
		t.SchemaVersion = 4
	end
	return t
end
local store = SafeStore.new("DuelProfile_v1", { Version = Profile.Version, Migrate = migrate })
Profile.Store = store

local function int(v, default)
	return (type(v) == "number" and v == v and v >= 0) and math.floor(v) or default
end

function Profile.Clean(t)
	t = type(t) == "table" and t or {}
	local out = {
		Coins = int(t.Coins, SHOP.StartCoins),
		Wins = int(t.Wins, 0),
		Losses = int(t.Losses, 0),
		Owned = {},
		Equipped = {},
		TutorialDone = t.TutorialDone == true,
		Log = {},
		Passes = {},
		Receipts = {},
		Prog = Progression.Clean(t.Prog),
	}
	if type(t.Passes) == "table" then
		for _, pass in ipairs(DuelConfig.Products.Passes) do
			if t.Passes[pass.Key] == true then
				out.Passes[pass.Key] = true
			end
		end
	end
	if type(t.Receipts) == "table" then
		local list = {}
		for id, at in pairs(t.Receipts) do
			if type(id) == "string" and #id <= 64 and type(at) == "number" then
				table.insert(list, { id, at })
			end
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		for i = 1, math.min(#list, Profile.MaxReceipts) do
			out.Receipts[list[i][1]] = list[i][2]
		end
	end
	if type(t.Log) == "table" then
		for i = math.max(1, #t.Log - 24), #t.Log do
			local e = t.Log[i]
			if type(e) == "table" and type(e.R) == "string" and type(e.N) == "number" then
				table.insert(out.Log, { R = e.R, N = e.N, T = tonumber(e.T) or 0 })
			end
		end
	end
	if type(t.Owned) == "table" then
		for id, v in pairs(t.Owned) do
			if v == true and DuelConfig.ShopById[id] then
				out.Owned[id] = true
			end
		end
	end
	if type(t.Equipped) == "table" then
		for _, kind in ipairs({ "Banner", "Title" }) do
			local id = t.Equipped[kind]
			local it = DuelConfig.ShopById[id]
			if it and it.Kind == kind and out.Owned[id] then
				out.Equipped[kind] = id
			end
		end
	end
	return out
end

local function publish(player)
	local d = data[player]
	if not d or not player.Parent then
		return
	end
	player:SetAttribute("Coins", d.Coins)
	player:SetAttribute("Banner", d.Equipped.Banner or "")
	player:SetAttribute("Title", d.Equipped.Title or "")
	d.Vip = d.Passes.Vip == true
	player:SetAttribute("Vip", d.Vip)
	player:SetAttribute("DataLoaded", loaded[player] == true)
	net:FireClient(player, "Profile", { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, Vip = d.Vip == true, Passes = d.Passes, Prog = d.Prog, TutorialDone = d.TutorialDone, DataLoaded = loaded[player] == true })
	if Profile.OnChanged then
		Profile.OnChanged(player)
	end
end

local function write(player, release)
	dirty[player] = nil
	local d = data[player]
	if not d or not loaded[player] then
		return false -- never write a profile that did not load: the real one stays safe
	end
	lastWrite[player] = os.clock()
	local saved = { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, TutorialDone = d.TutorialDone, Log = d.Log, Passes = d.Passes, Receipts = d.Receipts, Prog = d.Prog }
	if release then
		-- the last save of this session: nothing after it may write (a queued save would take the lock back)
		loaded[player] = nil
	end
	return store:Save(player.UserId, saved, release)
end
Profile.Write = write

local function changed(player, quiet)
	if not quiet then
		publish(player)
	end
	if not dirty[player] then
		dirty[player] = true
		local wait = math.max(0, Profile.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, function()
			if dirty[player] then
				write(player)
			end
		end)
	end
end
Profile.Changed = changed
-- saved soon, not sent now (for small counters that change many times a match)
function Profile.Dirty(player)
	if data[player] then
		changed(player, true)
	end
end

-- a pass check answered (Duels.Purchases): owning it turns its perks on and grants its items for good
function Profile.SetPass(player, key, owns)
	local d = data[player]
	if not d then
		return
	end
	local pass
	for _, p in ipairs(DuelConfig.Products.Passes) do
		if p.Key == key then
			pass = p
		end
	end
	if not pass then
		return
	end
	if owns then
		d.Passes[key] = true
		for _, id in ipairs(pass.Grants or {}) do
			if DuelConfig.ShopById[id] then
				d.Owned[id] = true -- kept even if the pass is ever lost: never take back what players have
			end
		end
	else
		d.Passes[key] = nil
	end
	changed(player)
end

-- a Robux receipt: apply(d) grants it; the grant and the receipt id are saved TOGETHER before "granted".
-- Already seen -> "granted" again without granting. Not loaded, or the save failed -> "retry" (rolled back:
-- Roblox sends the receipt again later, so it is never lost and never doubled).
function Profile.Receipt(player, purchaseId, apply)
	local d = data[player]
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return "retry"
	end
	if not d or not loaded[player] then
		return "retry"
	end
	if d.Receipts[purchaseId] then
		return "granted"
	end
	local before = { Coins = d.Coins, Owned = table.clone(d.Owned), Log = table.clone(d.Log) }
	local ok = pcall(apply, d)
	if ok then
		d.Receipts[purchaseId] = os.time()
		ok = write(player) == true
	end
	if not ok then
		d.Coins, d.Owned, d.Log = before.Coins, before.Owned, before.Log
		d.Receipts[purchaseId] = nil
		publish(player)
		return "retry"
	end
	publish(player)
	return "granted"
end

function Profile.Load(player)
	local ok, saved = store:Load(player.UserId)
	if not player.Parent then
		if ok then
			store:Save(player.UserId, Profile.Clean(saved), true) -- left while loading: give the lock back
		end
		return nil
	end
	loaded[player] = ok
	data[player] = Profile.Clean(ok and saved or nil)
	if not ok then
		warn("[Duels] profile for " .. player.UserId .. " did not load: playing on a blank profile that will NOT be saved")
		net:FireClient(player, "DataWarning", "DATA NOT LOADED: PROGRESS WILL NOT SAVE THIS SESSION")
	end
	publish(player)
	return data[player]
end

function Profile.Loaded(player)
	return loaded[player] == true
end

-- THE one way coins change: every grant and spend is logged with its reason (the last 25 are saved)
function Profile.Grant(player, coins, reason)
	local d = data[player]
	if not d or type(coins) ~= "number" or coins ~= coins or type(reason) ~= "string" then
		return false
	end
	coins = math.floor(coins)
	if d.Coins + coins < 0 then
		return false
	end
	d.Coins += coins
	table.insert(d.Log, { R = reason, N = coins, T = os.time() })
	while #d.Log > 25 do
		table.remove(d.Log, 1)
	end
	changed(player)
	return true
end

-- the farming rate against one real opponent: full for FarmFree matches a day, then less each time
function Profile.FarmRate(player, opponentId)
	if not opponentId then
		return 1
	end
	local day = math.floor(os.time() / 86400)
	farm[player] = farm[player] or {}
	local f = farm[player][opponentId]
	if not f or f.Day ~= day then
		f = { Day = day, N = 0 }
		farm[player][opponentId] = f
	end
	f.N += 1
	if f.N <= Profile.FarmFree then
		return 1
	end
	return math.max(Profile.FarmMin, 1 - Profile.FarmStep * (f.N - Profile.FarmFree))
end

-- the client asks once its screens are ready (the copy sent at join may arrive before anyone listens)
function Profile.Send(player)
	publish(player)
end

function Profile.Get(player)
	return data[player]
end

-- opts (match results): { Seconds = match length, Opponent = userId of a real opponent }
function Profile.Reward(player, kind, cpuLevel, opts)
	local d = data[player]
	if not d then
		return 0
	end
	opts = opts or {}
	local rate = 1
	if (kind == "Win" or kind == "Loss") then
		if opts.Seconds and opts.Seconds < Profile.MinRewardSeconds then
			rate = 0 -- an instant forfeit or a walkover pays nothing (the record still counts)
		elseif opts.Opponent then
			rate = Profile.FarmRate(player, opts.Opponent)
		end
	end
	local R = SHOP.Rewards
	local coins = 0
	if kind == "Win" then
		coins = cpuLevel and (R.Cpu[cpuLevel] or R.Cpu.Normal) or R.Win
		d.Wins += 1
	elseif kind == "Loss" then
		coins = cpuLevel and R.CpuLoss or R.Loss
		d.Losses += 1
	elseif kind == "Arcade" then
		coins = R.Arcade
	elseif kind == "Tutorial" then
		if d.TutorialDone then
			return 0
		end
		d.TutorialDone = true
		coins = R.Tutorial
	end
	if d.Vip and kind ~= "Tutorial" then
		coins = math.floor(coins * SHOP.VipBonus + 0.5)
	end
	coins = math.floor(coins * rate + 0.5)
	if coins > 0 then
		Profile.Grant(player, coins, "reward:" .. kind)
	else
		changed(player)
	end
	net:FireClient(player, "Coins", coins, kind)
	return coins, rate
end

function Profile.Buy(player, id)
	local d = data[player]
	local it = DuelConfig.ShopById[id]
	if not (d and it) or not it.Price or not loaded[player] or d.Owned[id] or d.Coins < it.Price then
		return false -- purchases are off while the profile is not loaded; Source items are not for coins
	end
	if not Profile.Grant(player, -it.Price, "buy:" .. id) then
		return false
	end
	d.Owned[id] = true
	d.Equipped[it.Kind] = id
	changed(player)
	return true
end

function Profile.Equip(player, id)
	local d = data[player]
	if not d then
		return false
	end
	if id == "Banner" or id == "Title" then
		d.Equipped[id] = nil
	else
		local it = DuelConfig.ShopById[id]
		if not (it and d.Owned[id]) then
			return false
		end
		d.Equipped[it.Kind] = id
	end
	changed(player)
	return true
end

function Profile.Init(remote)
	net = remote
	-- autosave, and save everyone (releasing their locks) when the server shuts down
	task.spawn(function()
		while true do
			task.wait(Profile.AutoSave)
			for player in pairs(data) do
				if loaded[player] and player.Parent then
					task.spawn(write, player, false)
				end
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in pairs(data) do
			left += 1
			task.spawn(function()
				write(player, true)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

function Profile.Leave(player)
	if data[player] then
		write(player, true) -- always on leave: also gives the session lock back
	end
	data[player], dirty[player], lastWrite[player], loaded[player], farm[player] = nil, nil, nil, nil, nil
end

return Profile
]==],
["Progress"] = [==[--[[
	PROGRESS  (ServerScriptService.Duels.Progress)   account level, fighter mastery, missions, login gifts
	Rules in Duels.Progression, numbers in DuelConfig.Progression; the data lives in the profile (Prog) so it
	saves, locks and migrates with everything else. Only real matches count (online, VS CPU, arcade), and a
	match that paid no coins (too short, see Profile.MinRewardSeconds) pays no XP either.
	Nothing here can be bought, and nothing counts losing: missions are about playing.

	  Progress.Join(player)                         new day / week: fresh missions, a login gift
	  Progress.Match(player, { Won, Cpu, Fighter, Rate, Online })   after each finished match (Online: vs a player)
	  Progress.Hit(player, info, combo, model)      a hit that did damage (not blocked)
	  Progress.Arcade(player, fighterName)          an ARCADE clear: XP, and that fighter's ending for the gallery
	  Progress.Tutorial(player)
	  Progress.Reroll(player, i)                    swap daily mission i (not finished) for another, free once a day
	  Progress.Achievements(player)                 award whatever has been earned (after every change above);
	                                                a Roblox badge too when DuelConfig.Achievements[i].Badge > 0
	The PROFILE card's numbers (Prog.Stats: fighters played, best combo, win streak) are kept here too.
	To the client: the profile's Prog (Net "Profile"), and Net "Progress" { Kind = "Match" | "Level" |
	"Mission" | "Gift" | "Mastery" | "Ending" | "Achievement", ... } for the toasts and the results screen.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local BadgeService = game:GetService("BadgeService")

local Progress = { Now = os.time, Awarded = {} } -- Awarded: badge awards asked for (tests read it)
local P = DuelConfig.Progression
local net

local function send(player, t)
	if net and player.Parent then
		net:FireClient(player, "Progress", t)
	end
end

local function prog(player)
	local d = Profile.Get(player)
	return d and d.Prog
end

-- account XP: pays level rewards for every level crossed
local function addXp(player, g, xp)
	if xp <= 0 then
		return
	end
	local before = Progression.LevelOf(g.Xp)
	g.Xp += math.floor(xp)
	local after = Progression.LevelOf(g.Xp)
	for level = before + 1, after do
		local coins = P.LevelCoins + (level % P.BigLevelEvery == 0 and P.BigLevelCoins or 0)
		Profile.Grant(player, coins, "level:" .. level)
		local title = P.LevelTitles[level]
		local d = Profile.Get(player)
		if title and d and DuelConfig.ShopById[title] then
			d.Owned[title] = true
		end
		send(player, { Kind = "Level", Level = level, Coins = coins, Title = title })
	end
end

local function mission(player, g, list, stat, amount, fighter)
	for _, e in ipairs(list) do
		local m = Progression.Mission(e.Id)
		if m and m.Stat == stat and e.N < m.Goal then
			if stat == "Fighters" then
				e.F = e.F or {}
				if fighter and not e.F[fighter] then
					e.F[fighter] = true
					e.N += 1
				end
			else
				e.N = math.min(m.Goal, e.N + amount)
			end
			if e.N >= m.Goal then
				Profile.Grant(player, m.Coins, "mission:" .. m.Id)
				send(player, { Kind = "Mission", Id = m.Id, Text = m.Text, Coins = m.Coins, Xp = m.Xp })
				addXp(player, g, m.Xp)
			end
		end
	end
end

local function count(player, g, stat, amount, fighter)
	mission(player, g, g.Daily, stat, amount, fighter)
	mission(player, g, g.Weekly, stat, amount, fighter)
end

-- a new UTC day or week: new missions; a new day: the next login gift (the cycle never resets)
local function refresh(player, g)
	local day = Progression.Day(Progress.Now())
	local week = Progression.Week(day)
	local fresh = false
	if g.Day ~= day then
		g.Day = day
		local ids = Progression.Pick("Daily", P.Missions.Daily)
		g.Daily = {}
		for _, id in ipairs(ids) do
			table.insert(g.Daily, { Id = id, N = 0 })
		end
		g.Rerolls = P.Missions.Rerolls
		fresh = true
	end
	if g.Week ~= week then
		g.Week = week
		g.Weekly = {}
		for _, id in ipairs(Progression.Pick("Weekly", P.Missions.Weekly)) do
			table.insert(g.Weekly, { Id = id, N = 0 })
		end
		fresh = true
	end
	if g.LoginDay ~= day then
		g.LoginDay = day
		g.LoginStep = g.LoginStep % #P.Login + 1
		local coins = P.Login[g.LoginStep]
		Profile.Grant(player, coins, "gift:" .. g.LoginStep)
		send(player, { Kind = "Gift", Step = g.LoginStep, Coins = coins })
		fresh = true
	end
	return fresh
end

-- ACHIEVEMENTS: everything earned so far (cheap: a dozen comparisons). Returns how many were new.
local function award(player, a)
	table.insert(Progress.Awarded, { player.UserId, a.Badge })
	task.spawn(function()
		local ok, err = pcall(function()
			BadgeService:AwardBadge(player.UserId, a.Badge)
		end)
		if not ok then
			warn("[Duels] badge " .. a.Id .. " was not awarded: " .. tostring(err))
		end
	end)
end

local function achievements(player, g)
	local d = Profile.Get(player)
	if not d then
		return 0
	end
	g.Ach = g.Ach or {}
	local new = 0
	for _, a in ipairs(DuelConfig.Achievements) do
		if not g.Ach[a.Id] and Progression.AchValue(a.Stat, g, d.Wins, d.TutorialDone == true) >= a.Goal then
			g.Ach[a.Id] = true
			new += 1
			send(player, { Kind = "Achievement", Id = a.Id, Name = a.Name, Text = a.Text })
			if (tonumber(a.Badge) or 0) > 0 then
				award(player, a)
			end
		end
	end
	return new
end

function Progress.Achievements(player)
	local g = prog(player)
	if g and achievements(player, g) > 0 then
		Profile.Changed(player)
	end
end

function Progress.Join(player)
	local g = prog(player)
	if not g then
		return
	end
	local fresh = refresh(player, g)
	if achievements(player, g) > 0 or fresh then -- (catches up on anything earned before achievements existed)
		Profile.Changed(player)
	end
end

local REAL = { online = true, cpu = true, arcade = true }
Progress.Real = REAL

function Progress.Match(player, r)
	local g = prog(player)
	if not g then
		return nil
	end
	refresh(player, g)
	local rate = math.clamp(tonumber(r.Rate) or 1, 0, 1)
	if rate <= 0 then
		Profile.Changed(player)
		return nil -- too short to count (the coins said the same)
	end
	local X = P.Xp
	local xp
	if r.Cpu then
		xp = r.Won and (X.Cpu[r.Cpu] or X.Cpu.Normal) or X.CpuLoss
	else
		xp = r.Won and X.Win or X.Loss
	end
	xp = math.floor(xp * rate + 0.5)
	local before = g.Xp
	addXp(player, g, xp)
	local out = { Kind = "Match", Xp = xp, Total = g.Xp, Before = before }
	-- fighter mastery
	local f = type(r.Fighter) == "string" and r.Fighter
	if f then
		for _, row in ipairs(DuelConfig.Roster) do
			if row.Name == f then
				local M = P.Mastery
				local mb = Progression.MasteryOf(g.Mastery[f] or 0)
				g.Mastery[f] = (g.Mastery[f] or 0) + math.floor((r.Won and M.Win or M.Loss) * rate + 0.5)
				local ma = Progression.MasteryOf(g.Mastery[f])
				out.Fighter, out.MasteryXp, out.MasteryBefore = f, g.Mastery[f], mb
				for level = mb + 1, ma do
					local coins = M.Coins[level]
					if coins then
						Profile.Grant(player, coins, "mastery:" .. f .. ":" .. level)
					end
					local title = level == M.Max and DuelConfig.ShopById["TitleMastery_" .. f] and "TitleMastery_" .. f or nil
					local d = Profile.Get(player)
					if title and d then
						d.Owned[title] = true
					end
					send(player, { Kind = "Mastery", Fighter = f, Level = level, Coins = coins, Title = title })
				end
				break
			end
		end
	end
	count(player, g, "Matches", 1)
	if r.Won then
		count(player, g, "Wins", 1)
	end
	if f then
		count(player, g, "Fighters", 1, f)
	end
	-- the PROFILE card: who you play most, the win streak
	local st = g.Stats
	if out.Fighter then -- (set above only for a real roster name)
		st.Played[f] = (st.Played[f] or 0) + 1
	end
	st.Streak = r.Won and st.Streak + 1 or 0
	st.BestStreak = math.max(st.BestStreak, st.Streak)
	if r.Online then -- against a real player: the leaderboards' numbers
		st.OnlineWins += r.Won and 1 or 0
		st.OnlineStreak = r.Won and st.OnlineStreak + 1 or 0
		st.OnlineBest = math.max(st.OnlineBest, st.OnlineStreak)
	end
	achievements(player, g)
	send(player, out)
	Profile.Changed(player)
	return out
end

-- a hit that did damage: counted quietly (saved with the next change; the profile is sent after the match)
function Progress.Hit(player, info, combo, model)
	local g = prog(player)
	if not g or type(info) ~= "table" then
		return
	end
	count(player, g, "Hits", 1)
	if type(combo) == "number" and combo > g.Stats.BestCombo then
		g.Stats.BestCombo = math.floor(combo)
		if achievements(player, g) > 0 then
			Profile.Changed(player)
		end
	end
	if combo == 5 then
		count(player, g, "Combo5", 1)
	end
	if info.Ultimate then
		count(player, g, "Ults", 1)
	end
	if info.Special or info.Shot then
		count(player, g, "Specials", 1)
	end
	if model and model:GetAttribute("Stance") == "B" then
		count(player, g, "StanceHits", 1)
	end
	Profile.Dirty(player) -- a finished mission already sent itself through Profile.Grant
end

function Progress.Arcade(player, fighter)
	local g = prog(player)
	if not g then
		return
	end
	addXp(player, g, P.Xp.ArcadeClear)
	count(player, g, "ArcadeClears", 1)
	local known = false
	for _, r in ipairs(DuelConfig.Roster) do
		known = known or r.Name == fighter
	end
	if known then
		local first = not g.Endings[fighter]
		g.Endings[fighter] = true
		send(player, { Kind = "Ending", Fighter = fighter, First = first })
	end
	achievements(player, g)
	Profile.Changed(player)
end

function Progress.Tutorial(player)
	local g = prog(player)
	if g then
		addXp(player, g, P.Xp.Tutorial)
		achievements(player, g)
		Profile.Changed(player)
	end
end

function Progress.Reroll(player, i)
	local g = prog(player)
	if not g or type(i) ~= "number" or i ~= math.floor(i) then
		return false
	end
	refresh(player, g)
	local e = g.Daily[i]
	local m = e and Progression.Mission(e.Id)
	if not m or e.N >= m.Goal or g.Rerolls <= 0 then
		return false
	end
	local avoid = {}
	for _, o in ipairs(g.Daily) do
		avoid[o.Id] = true
	end
	local pick = Progression.Pick("Daily", 1, avoid)[1]
	if not pick then
		return false
	end
	g.Daily[i] = { Id = pick, N = 0 }
	g.Rerolls -= 1
	Profile.Changed(player)
	return true
end

function Progress.Init(remote)
	net = remote
end

return Progress
]==],
["Purchases"] = [==[--[[
	PURCHASES  (ServerScriptService.Duels.Purchases)   every Robux grant, on the server only
	Products and passes are in DuelConfig.Products; an Id of 0 is not set up (never prompted, never shown).
	  ProcessReceipt   the game's ONE MarketplaceService.ProcessReceipt. A coin pack is granted through
	                   Profile.Receipt, which saves the coins together with the receipt's PurchaseId and only
	                   then answers PurchaseGranted. A receipt seen before is answered PurchaseGranted again
	                   without granting. Player gone, profile not loaded, unknown product or a failed save:
	                   NotProcessedYet (Roblox sends the receipt again later, nothing is lost or doubled).
	  Passes           checked on join with retries (Retries, Backoff); granted at once when Roblox reports a
	                   finished pass purchase.
	                   A check that keeps failing changes nothing: the last known ownership (saved in the
	                   profile) stays, so a Roblox outage never takes a perk away.
	Prices are never stored or shown from here: the shop asks MarketplaceService for each player's live price.
	There are no paid random items. If any are ever added they must use PolicyService and show exact odds.

	Purchases.Init()   Purchases.CheckPasses(player)   Purchases.ProcessReceipt(receipt) -> decision
	Purchases.ProductOf(productId) -> coin pack entry | nil
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Purchases = { Retries = 3, Backoff = 2 }
local PRODUCTS = DuelConfig.Products

function Purchases.ProductOf(productId)
	if type(productId) ~= "number" or productId <= 0 then
		return nil
	end
	for _, c in ipairs(PRODUCTS.Coins) do
		if c.Id == productId then
			return c
		end
	end
	return nil
end

function Purchases.ProcessReceipt(receipt)
	local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
	if type(receipt) ~= "table" then
		return NOT_YET
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return NOT_YET -- left mid-purchase: granted on their next visit
	end
	local pack = Purchases.ProductOf(receipt.ProductId)
	if not pack then
		warn("[Duels] receipt for unknown product " .. tostring(receipt.ProductId) .. ": kept for later")
		return NOT_YET
	end
	local res = Profile.Receipt(player, tostring(receipt.PurchaseId), function()
		assert(Profile.Grant(player, pack.Coins, "robux:" .. pack.Key))
	end)
	if res == "granted" then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return NOT_YET
end

local function owns(player, id)
	local wait = Purchases.Backoff
	for attempt = 1, Purchases.Retries do
		local ok, res = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok then
			return true, res == true
		end
		if attempt < Purchases.Retries then
			task.wait(wait)
			wait *= 2
		end
	end
	return false
end

-- every pass with an id: ask Roblox (with retries); a definite answer updates the profile, a failure does not
function Purchases.CheckPasses(player, onlyId)
	for _, pass in ipairs(PRODUCTS.Passes) do
		local id = tonumber(pass.Id) or 0
		if id > 0 and (not onlyId or onlyId == id) and player.Parent then
			local ok, has = owns(player, id)
			if ok and player.Parent then
				Profile.SetPass(player, pass.Key, has)
			elseif not ok then
				warn("[Duels] could not check pass " .. pass.Key .. " for " .. player.UserId .. ": keeping what the profile says")
			end
		end
	end
end

function Purchases.Init()
	MarketplaceService.ProcessReceipt = Purchases.ProcessReceipt
	-- bought: Roblox's own server-side event says so, so grant now (an ownership check right after a purchase
	-- can still answer from an old cache)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then
			return
		end
		for _, pass in ipairs(PRODUCTS.Passes) do
			if (tonumber(pass.Id) or 0) > 0 and pass.Id == passId then
				Profile.SetPass(player, pass.Key, true)
			end
		end
	end)
end

return Purchases
]==],
["Report"] = [==[--[[
	REPORT  (ServerScriptService.Duels.Report)   a server error, said once where you can see it
	Report.Run(where, fn, ...) -> ok   runs fn; on an error it warns "[Duels] <where> failed: ..." with the
	                                   line it came from (the same message at most every 10 s) and carries on
	In Studio the newest error is also put on ReplicatedStorage.Duels (attribute ServerError), and the client
	shows it in a red bar, so a broken step can't hide behind a frozen match.
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Report = {}
local last = {}

local function note(where, err, trace)
	local msg = where .. " failed: " .. tostring(err)
	local t = os.clock()
	if last[msg] and t - last[msg] < 10 then
		return
	end
	last[msg] = t
	warn("[Duels] " .. msg .. (trace and ("\n" .. trace) or ""))
	if RunService:IsStudio() then
		local folder = RS:FindFirstChild("Duels")
		if folder then
			folder:SetAttribute("ServerError", string.sub(msg, 1, 300))
		end
	end
end
Report.Note = note

function Report.Run(where, fn, ...)
	local trace
	local ok, err = xpcall(fn, function(e)
		trace = debug.traceback(nil, 2)
		return e
	end, ...)
	if not ok then
		note(where, err, trace)
	end
	return ok
end

return Report
]==],
["Rig"] = [==[--[[
	RIG  (ServerScriptService.Duels.Rig)
	Every fighter gets the same invisible body, whatever their Roblox avatar: one root part and a Humanoid,
	so jump height, speed and foot position are identical for everyone. The client draws the pixel sprite.

	Rig.Spawn(player, slot, fighter, ox) -> model   (slot 1 stands left facing right, slot 2 right facing left;
	fighter = DuelConfig.Roster index, which drawing the clients show; ox = the match instance's origin X,
	kept on the body as attribute OriginX; id = its MatchId attribute)
	Rig.SpawnPartner(slot, fighter, ox) -> model    the server-run CPU fighter
	Rig.Reset(model, slot, x, y)                    back on its mark (or on world x, feet at y)
]]
local RS = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Rig = {}
local GROUP = "Fighters"
local CPU = "DuelCpu" -- the server-run fighter (passes through fighters like they pass through each other)

function Rig.Init()
	-- fighters pass through each other (spacing is handled by combat, not by bodies shoving)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
	-- KNOCKOUT platforms: players stand on DuelPlat (switched on their own machines), the server-run CPU on
	-- its own copies (DuelCpuPlat, switched by the server), so neither one's switching moves the other
	pcall(function()
		for _, g in ipairs({ CPU, "DuelPlat", "DuelCpuPlat" }) do
			PhysicsService:RegisterCollisionGroup(g)
		end
		PhysicsService:CollisionGroupSetCollidable(CPU, CPU, false)
		PhysicsService:CollisionGroupSetCollidable(CPU, GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(CPU, "DuelPlat", false)
		PhysicsService:CollisionGroupSetCollidable(GROUP, "DuelCpuPlat", false)
		PhysicsService:CollisionGroupSetCollidable("DuelPlat", "DuelCpuPlat", false)
	end)
end

local function build(name, slot, fighter, ox, id)
	local M = DuelConfig.Move
	ox = ox or 0
	local x = ox + (DuelConfig.Arena.Spawns[slot] or 0)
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
	model:SetAttribute("OriginX", ox)
	model:SetAttribute("MatchId", id or 0)
	return model, root
end

function Rig.Spawn(player, slot, fighter, ox, id)
	if player.Character then
		player.Character:Destroy()
	end
	local model, root = build(player.Name, slot, fighter, ox, id)
	model:SetAttribute("UserId", player.UserId)
	model.Parent = workspace
	player.Character = model
	pcall(function()
		root:SetNetworkOwner(player) -- the owner simulates its own movement: no input lag
	end)
	return model
end

-- the TRAINING partner: the same body, run by the server
function Rig.SpawnPartner(slot, fighter, ox, id)
	local model, root = build("Sparring Partner", slot, fighter, ox, id)
	-- (its own group only if the server registered it; otherwise it stays with the fighters)
	local okGroup, registered = pcall(function()
		return PhysicsService:IsCollisionGroupRegistered(CPU)
	end)
	if okGroup and registered then
		root.CollisionGroup = CPU
	end
	model:SetAttribute("UserId", 0)
	model:SetAttribute("Partner", true)
	model.Parent = workspace
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model
end

-- back on the starting mark, standing still
function Rig.Reset(model, slot, x, y)
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		x = x or (model:GetAttribute("OriginX") or 0) + (DuelConfig.Arena.Spawns[slot] or 0)
		y = y or DuelConfig.Arena.FloorY
		root.CFrame = CFrame.new(x, y + DuelConfig.RootHeight(), 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	model:SetAttribute("Face", slot == 2 and -1 or 1)
end

return Rig
]==],
["SafeStore"] = [==[--[[
	SAFE STORE  (ServerScriptService.Duels.SafeStore)   - DataStore reads and writes that never lose a save
	Used by Profile and Settings. Every read and write goes through UpdateAsync (so two servers never
	overwrite each other blindly), retried with backoff on errors, and guarded by a SESSION LOCK: while a
	server holds a player's record (field _Lock = { Job, At }), no other server writes it. A lock older than
	StaleSeconds is treated as abandoned (that server crashed), so a player is never shut out for long.

	local st = SafeStore.new(name, { Migrate = fn(t) -> t, Version = n })
	st:Load(userId)              -> ok, record (nil = new player). ok = false: could not load (do NOT save later)
	st:Save(userId, record, release) -> ok   writes only while we still hold the lock; release frees it
	Records gain SchemaVersion (Migrate brings old ones up to Version) and _Lock; callers ignore both.
	SafeStore.Config: Retries, Backoff (seconds, doubled each try), LockRetries, LockWait, StaleSeconds
]]
local DataStoreService = game:GetService("DataStoreService")

local SafeStore = {}
SafeStore.__index = SafeStore
SafeStore.Config = { Retries = 4, Backoff = 1, LockRetries = 5, LockWait = 4, StaleSeconds = 300 }

local function jobId()
	local j = game.JobId
	return (type(j) == "string" and j ~= "") and j or "studio"
end

function SafeStore.new(name, opts)
	local self = setmetatable({ Name = name, Opts = opts or {} }, SafeStore)
	return self
end

function SafeStore:store()
	if self.Store == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetDataStore(self.Name)
		end)
		self.Store = ok and s or false -- no DataStore access (Studio without API access): nothing saves
	end
	return self.Store or nil
end

-- run fn with retries; returns ok, results...
local function retry(fn)
	local C = SafeStore.Config
	local wait = C.Backoff
	local last
	for attempt = 1, C.Retries do
		local res = table.pack(pcall(fn))
		if res[1] then
			return true, table.unpack(res, 2, res.n)
		end
		last = res[2]
		if attempt < C.Retries then
			task.wait(wait)
			wait *= 2
		end
	end
	warn("[Duels] DataStore failed after retries: " .. tostring(last))
	return false
end

local function key(userId)
	return "u" .. tostring(userId)
end

function SafeStore:Load(userId)
	local s = self:store()
	if not s then
		return true, nil, "nostore" -- this session only (Studio): treated as a new player, and nothing is written
	end
	local C = SafeStore.Config
	local me = jobId()
	for _ = 1, C.LockRetries do
		local lockedBy
		local ok, value = retry(function()
			lockedBy = nil
			return s:UpdateAsync(key(userId), function(old)
				if type(old) == "table" and type(old._Lock) == "table" then
					local L = old._Lock
					if L.Job ~= me and type(L.At) == "number" and os.time() - L.At < C.StaleSeconds then
						lockedBy = L.Job
						return nil -- another live server has this player: change nothing
					end
				end
				local t = type(old) == "table" and old or {}
				t._Lock = { Job = me, At = os.time() }
				return t
			end)
		end)
		if not ok then
			return false
		end
		if not lockedBy then
			if type(value) ~= "table" then
				return true, nil
			end
			local rec = value
			if next(rec) == nil or (next(rec) == "_Lock" and next(rec, "_Lock") == nil) then
				return true, nil -- only our lock: a new player
			end
			if self.Opts.Migrate then
				rec = self.Opts.Migrate(rec)
			end
			return true, rec
		end
		task.wait(C.LockWait) -- the other server is still saving them out: wait and try again
	end
	return false
end

function SafeStore:Save(userId, record, release)
	local s = self:store()
	if not s then
		return true
	end
	local me = jobId()
	local lost = false
	local ok = retry(function()
		lost = false
		return s:UpdateAsync(key(userId), function(old)
			if type(old) == "table" and type(old._Lock) == "table" and old._Lock.Job ~= me then
				lost = true -- another server took over (we were presumed dead): never overwrite its data
				return nil
			end
			local t = table.clone(record)
			t.SchemaVersion = self.Opts.Version or 1
			t._Lock = (not release) and { Job = me, At = os.time() } or nil
			return t
		end)
	end)
	if lost then
		warn("[Duels] save skipped for " .. key(userId) .. ": another server holds the record")
		return false
	end
	return ok
end

return SafeStore
]==],
["Security"] = [==[--[[
	SECURITY  (ServerScriptService.Duels.Security)   what the server checks before it believes a client
	SERVER AUTHORITY (who decides what):
	  The server decides: hits, damage, knockback strength, health, meter, cooldowns, rounds, results, coins,
	  purchases, what is equipped, which match a player is in and which fighter they are. Clients only ask.
	  The client decides: its own body's movement (it owns the physics of its root part so walking has no
	  lag). The server keeps that honest: on the plane, inside the walls, never below the stage, and never
	  faster than Security MaxSpeed (a faster move puts the body back where it was).
	  Clients never send amounts, positions, damage, health or prices.
	Every message passes Security.Allow (a per-player token bucket per message group) before its handler runs,
	and each handler checks its own arguments with the Validate helpers: right type, finite, whole where it
	must be, in range, one of a known set, strings short.

	Security.Allow(player, msg) -> bool     Security.Forget(player)     Security.Dropped(player) -> count
	Security.Group(msg) -> "Combat" | "Menu" | "Default"
	Validate.Int(v, lo, hi)  Validate.Num(v, lo, hi)  Validate.Str(v, max)  Validate.OneOf(v, set)  Validate.Dir(v)
	Security.Mover: Watch(model) Forget(model) Trust(model) Step(dt)   the speed check on player-moved bodies
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Security = {}
local S = DuelConfig.Security

local GROUPS = {
	Attack = "Combat", Heavy = "Combat", Special = "Combat", Ultimate = "Combat", Block = "Combat", Dodge = "Combat", Stance = "Combat", Throw = "Combat", Burst = "Combat", Recover = "Combat",
	Pick = "Menu", Train = "Menu", VsCpu = "Menu", Arcade = "Menu", ArcadeNext = "Menu", Tutorial = "Menu",
	Leave = "Menu", Buy = "Menu", Equip = "Menu", SaveSettings = "Menu", GetProfile = "Menu", Rematch = "Menu",
	TutorialDone = "Menu", PartnerMode = "Menu", PartnerLevel = "Menu", Reset = "Menu", TrainingOption = "Menu", Board = "Menu", Reroll = "Menu",
}

function Security.Group(msg)
	return GROUPS[msg] or "Default"
end

local buckets = {} -- [player] = { [group] = { Tokens, At } }
local dropped = {}

function Security.Allow(player, msg)
	if type(msg) ~= "string" or #msg > 32 then
		return false
	end
	local g = Security.Group(msg)
	local rate = S.Rates[g] or S.Rates.Default
	local pb = buckets[player]
	if not pb then
		pb = {}
		buckets[player] = pb
	end
	local now = os.clock()
	local b = pb[g]
	if not b then
		b = { Tokens = rate[2], At = now }
		pb[g] = b
	end
	b.Tokens = math.min(rate[2], b.Tokens + (now - b.At) * rate[1])
	b.At = now
	if b.Tokens < 1 then
		dropped[player] = (dropped[player] or 0) + 1
		return false
	end
	b.Tokens -= 1
	return true
end

function Security.Dropped(player)
	return dropped[player] or 0
end

function Security.Forget(player)
	buckets[player] = nil
	dropped[player] = nil
end

-- argument checks: each returns the value when it is good, otherwise nil
local Validate = {}
Security.Validate = Validate

local function finite(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Validate.Num(v, lo, hi)
	if not finite(v) or (lo and v < lo) or (hi and v > hi) then
		return nil
	end
	return v
end

function Validate.Int(v, lo, hi)
	if not Validate.Num(v, lo, hi) or v ~= math.floor(v) then
		return nil
	end
	return v
end

function Validate.Str(v, max)
	if type(v) ~= "string" or #v > (max or S.MaxStringLength) then
		return nil
	end
	return v
end

function Validate.OneOf(v, set)
	if type(v) == "string" and #v <= S.MaxStringLength and set[v] ~= nil then
		return v
	end
	return nil
end

function Validate.Dir(v)
	return (v == 1 or v == -1) and v or nil
end

function Validate.Fighter(v)
	return Validate.Int(v, 1, #DuelConfig.Roster)
end

-- a stage id from the Maps registry. training = true also allows the practice hall. "Random" -> a random
-- fight stage. Anything else -> nil (the caller then uses its default)
function Validate.Map(v, training)
	local Maps = require(game:GetService("ReplicatedStorage"):WaitForChild("Duels"):WaitForChild("Maps"))
	if v == "Random" then
		local list = Maps.List()
		return list[math.random(1, #list)].Id
	end
	if type(v) ~= "string" or #v > S.MaxStringLength or not Maps.Valid(v) then
		return nil
	end
	if Maps.Get(v).Training and not training then
		return nil
	end
	return v
end

-- MOVER: bodies a player's machine moves. Each step the server compares the root's X with where it was;
-- a jump faster than MaxSpeed (plus Slack) puts it back. Trust(model) after the server itself moves a body.
-- A body the server launched (attributes FastSpeed, FastUntil) may move that fast until FastUntil.
local Mover = {}
Security.Mover = Mover
local watched = {} -- [model] = { X, Y }
Mover.Flags = 0

function Mover.Watch(model)
	watched[model] = false
end

function Mover.Forget(model)
	watched[model] = nil
end

function Mover.Trust(model)
	if watched[model] ~= nil then
		watched[model] = false
	end
end

function Mover.Step(dt)
	local step = math.max(dt or 0, 1 / 60)
	local limit = S.MaxSpeed * step + S.Slack
	for model, last in pairs(watched) do
		local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
		if not root then
			watched[model] = nil
		else
			local pos = root.Position
			local lim = limit
			-- a Knockout launch the server itself gave (Combat sets FastSpeed / FastUntil): allowed for its flight
			if (model:GetAttribute("FastUntil") or 0) > DuelConfig.Now() then
				lim = math.max(limit, (model:GetAttribute("FastSpeed") or 0) * step + S.Slack)
			end
			if last and math.abs(pos.X - last.X) > lim then
				Mover.Flags += 1
				root.CFrame = CFrame.new(last.X, last.Y, 0)
				root.AssemblyLinearVelocity = Vector3.zero
			else
				watched[model] = { X = pos.X, Y = pos.Y }
			end
		end
	end
end

return Security
]==],
["Settings"] = [==[--[[
	SETTINGS  (ServerScriptService.Duels.Settings)   per-player settings that persist between sessions
	Keybinds (keyboard + gamepad) and volume levels, kept in a DataStore. On join the saved copy is sent to the
	player (Net "Settings", t); the client sends a changed copy back (Net "SaveSettings", t), which is checked
	(known actions, short key names, volumes 0..1) and written at most once every SaveGap seconds.

	Settings.Init(net)   Settings.Load(player)   Settings.Save(player, t)   Settings.Clean(t) -> t | nil
	Saved through SafeStore (session lock, retries). If the load fails, nothing is ever written this session,
	so a failed read can never replace the saved keybinds with defaults.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local SafeStore = require(script.Parent:WaitForChild("SafeStore"))

local Settings = { SaveGap = 6 }
local store = SafeStore.new("DuelSettings_v1", { Version = 1 })
local net
local pending, lastWrite, cache, loaded = {}, {}, {}, {}

-- only what we understand survives: { Keys = {action = keyName}, Pad = {...}, Sfx = n, Music = n, Ui = n, Voice = n,
-- ReduceMotion, ReduceFlash, BlockToggle, LargeText, SafeColors = bool }  (Ui and Voice are newer: a record without them keeps using its Sfx level for them)
function Settings.Clean(t)
	if type(t) ~= "table" then
		return nil
	end
	local out = { Keys = {}, Pad = {} }
	for _, kind in ipairs({ "Keys", "Pad" }) do
		if type(t[kind]) == "table" then
			for _, a in ipairs(DuelConfig.Controls.Order) do
				local k = t[kind][a]
				if type(k) == "string" and #k <= 24 and k:match("^%w+$") then
					out[kind][a] = k
				end
			end
		end
	end
	for _, v in ipairs({ "Sfx", "Music", "Ui", "Voice" }) do
		if type(t[v]) == "number" and t[v] == t[v] then
			out[v] = math.clamp(t[v], 0, 1)
		end
	end
	for _, k in ipairs({ "ReduceMotion", "ReduceFlash", "BlockToggle", "LargeText", "SafeColors" }) do
		if type(t[k]) == "boolean" then
			out[k] = t[k]
		end
	end
	return out
end

function Settings.Load(player)
	local ok, v = store:Load(player.UserId)
	local data = ok and v and Settings.Clean(v) or nil
	if not player.Parent then
		if ok then
			store:Save(player.UserId, data or {}, true)
		end
		return nil
	end
	loaded[player] = ok
	cache[player] = data
	if data and player.Parent then
		net:FireClient(player, "Settings", data)
	end
	return data
end

local function write(player, release)
	local data = pending[player] or cache[player]
	pending[player] = nil
	if not loaded[player] then
		return
	end
	lastWrite[player] = os.clock()
	store:Save(player.UserId, data or {}, release)
end

function Settings.Save(player, t)
	local data = Settings.Clean(t)
	if not data then
		return false
	end
	cache[player] = data
	local first = pending[player] == nil
	pending[player] = data
	if first then
		local wait = math.max(0, Settings.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, write, player)
	end
	return true
end

function Settings.Get(player)
	return cache[player]
end

function Settings.Init(remote)
	net = remote
	game:BindToClose(Settings.Shutdown)
end

function Settings.Leave(player)
	write(player, true) -- also gives the session lock back
	cache[player], lastWrite[player], loaded[player], pending[player] = nil, nil, nil, nil
end

function Settings.Shutdown()
	for player in pairs(loaded) do
		task.spawn(write, player, true)
	end
end

return Settings
]==],
["Sparring"] = [==[--[[
	SPARRING  (ServerScriptService.Duels.Sparring)   the CPU fighter (TRAINING partner, practice opponent)
	It plays through the same Combat requests as a person (same checks, same cooldowns, same meter), so
	whatever works on it works on a player. Each think it reads the distance and what you are doing, then:
	walks in or backs off, jumps, strings light attacks into a heavy or a special (a launcher is followed by
	a jump and an air string), throws its projectile from range, uses its ultimate when the meter is full,
	and blocks or dodges your swings. It throws you when you sit in your guard up close, sometimes parries,
	may escape your throws and may burst out of a long combo (all by level, never by reading your input:
	it only sees what your fighter is already doing). Difficulty (DuelConfig.Ai) sets how fast it reacts, how often it
	guards and how far its combos go. On Normal and Hard it also switches stance now and then, from a
	distance and never mid-combo (DuelConfig.Stances.CpuEvery).
	Modes (TRAINING, set by the player with Net "PartnerMode"):
	  fight  plays normally        stand  a dummy that just stands there
	  block  stands and blocks everything        jump  keeps jumping (practise anti-airs and air combos)
	  swing  stands its ground and throws a slow light attack every so often (practise blocking and dodging)
	  guardafter   stands; once a hit lands it blocks the rest of your string (practise resets and throws)
	  guardrandom  stands; blocks about half of your attacks, decided per attack (practise hit-confirms)

	Sparring.Step(model, opponent, dt)   every Heartbeat while it is in the arena
	Sparring.SetMode(model, mode)   Sparring.SetLevel(model, "Easy" | "Normal" | "Hard")   Sparring.Free(model)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Combat = require(script.Parent:WaitForChild("Combat"))

local Sparring = {}
local brain = {}
local rng = Random.new()
local MODES = { fight = true, stand = true, block = true, jump = true, swing = true, guardafter = true, guardrandom = true }
Sparring.RandomGuard = 0.5

local function getBrain(model)
	local b = brain[model]
	if not b then
		b = { Mode = "fight", Level = DuelConfig.Ai.Levels[DuelConfig.Ai.Default], LevelName = DuelConfig.Ai.Default, Next = os.clock() + 0.8, BlockUntil = 0, Plan = nil, Step = 0, JumpAt = 0 }
		brain[model] = b
	end
	return b
end

function Sparring.SetMode(model, mode)
	if type(mode) == "string" and MODES[mode] then
		local b = getBrain(model)
		b.Mode, b.Plan = mode, nil
		model:SetAttribute("CpuMode", mode)
		if model:GetAttribute("Action") == "block" then
			Combat.Block(model, false)
		end
	end
end

function Sparring.SetLevel(model, level)
	local L = DuelConfig.Ai.Levels[level]
	if L then
		local b = getBrain(model)
		b.Level, b.LevelName = L, level
		model:SetAttribute("CpuLevel", level)
	end
end

-- a combo plan: a list of steps, each one request ("L" light, "H" heavy, "S1" / "S2" special, "J" jump)
local PLANS = {
	{ "L", "L", "L" },
	{ "L", "L", "H", "J", "L", "L", "AH" },
	{ "L", "L", "S1" },
	{ "L", "H", "J", "L", "L" },
	{ "L", "L", "S2" },
	{ "H", "J", "L", "L", "AH" },
}

function Sparring.Step(model, opponent, dt)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	local b = getBrain(model)
	local L = b.Level
	local now = os.clock()
	local push = Combat.Push(model)
	local function drive(vx)
		local v = root.AssemblyLinearVelocity
		hum.WalkSpeed = math.max(math.abs(vx), 0.01)
		hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
		root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
	end
	local function jump()
		local v = root.AssemblyLinearVelocity
		if not Combat.Airborne(model) and now >= b.JumpAt then
			b.JumpAt = now + 0.35
			root.AssemblyLinearVelocity = Vector3.new(v.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
	local act = model:GetAttribute("Action")
	-- DEFENCE that works even while being pushed: escape a throw, burst out of a long combo (decided once each)
	if b.Mode == "fight" then
		local at = model:GetAttribute("ActionAt") or 0
		if act == "thrown" and b.TechFor ~= at then
			b.TechFor = at
			if rng:NextNumber() < (L.Tech or 0) then
				Combat.Throw(model, model:GetAttribute("Face") or 1)
			end
		elseif act == "hurt" and opponent and (opponent:GetAttribute("Combo") or 0) >= 4 and b.BurstFor ~= opponent:GetAttribute("ComboAt") then
			b.BurstFor = opponent:GetAttribute("ComboAt")
			if rng:NextNumber() < (L.Burst or 0) then
				Combat.Burst(model)
			end
		end
	end
	if act == "hurt" then
		b.HurtAt = now -- (seen even while knocked back: BLOCK AFTER HIT keys off it)
	end
	if push then
		drive(push)
		return
	end
	if act == "dodge" then
		drive((model:GetAttribute("ActionDir") or 1) * DuelConfig.Combat.Dodge.Speed * DuelConfig.StanceMod(model:GetAttribute("FighterId"), model:GetAttribute("Stance"), "Dodge"))
		return
	end
	-- an attack carries the body (dash strikes, rising uppercut)
	if act == "attack" then
		local name = model:GetAttribute("Move") or ""
		local age = DuelConfig.Now() - (model:GetAttribute("ActionAt") or 0)
		local speed, up = Moves.Drive(name, age)
		local m = Moves.Get(name)
		if m and up > 0 and age >= m.Startup and not b.Rose then
			b.Rose = true
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, up, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		local face = model:GetAttribute("Face") or 1
		if speed > 0 then
			drive(face * speed)
		elseif not Combat.Airborne(model) then
			drive(0)
		end
	else
		b.Rose = false
	end
	local fid = model:GetAttribute("FighterId")
	hum.WalkSpeed = DuelConfig.Move.WalkSpeed * DuelConfig.StatMul(fid, "Speed") * DuelConfig.StanceMod(fid, model:GetAttribute("Stance"), "Speed")
	if (model:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() then
		hum:Move(Vector3.zero, false) -- held by the player's ultimate flash
		return
	end
	local oroot = opponent and opponent:FindFirstChild("HumanoidRootPart")
	if not oroot or (opponent:GetAttribute("Health") or 0) <= 0 then
		hum:Move(Vector3.zero, false)
		if act == "block" then
			Combat.Block(model, false)
		end
		return
	end
	local dx = oroot.Position.X - root.Position.X
	local face = dx >= 0 and 1 or -1
	local dist = math.abs(dx)
	local oAct = opponent:GetAttribute("Action")
	-- KNOCKOUT: knocked off the stage, a fighting CPU heads home: drifts back, spends its extra jump as it
	-- falls, then its recovery (the same moves a player has)
	local stage = b.Mode == "fight" and Combat.StageOf(model)
	if stage and act ~= "hurt" and act ~= "ko" then
		local KC = DuelConfig.Knockout
		if not Combat.Airborne(model) then
			b.AirJumps, b.Recovered = KC.Air.Jumps, false
		else
			local lx = root.Position.X - (model:GetAttribute("OriginX") or 0)
			local foot = root.Position.Y - DuelConfig.RootHeight()
			if math.abs(lx) > stage.HalfWidth - 0.5 or foot < DuelConfig.Arena.FloorY - 0.5 then
				local home = lx > 0 and -1 or 1
				model:SetAttribute("Face", home)
				hum:Move(Vector3.new(home, 0, 0), false)
				local v = root.AssemblyLinearVelocity
				if v.Y < 0 and not Combat.Busy(model) then
					if (b.AirJumps or 0) > 0 then
						b.AirJumps -= 1
						root.AssemblyLinearVelocity = Vector3.new(home * hum.WalkSpeed, DuelConfig.JumpPower(), 0)
						hum:ChangeState(Enum.HumanoidStateType.Freefall)
					elseif not b.Recovered then
						b.Recovered = true
						if Combat.Recover(model, home) then
							root.AssemblyLinearVelocity = Vector3.new(home * KC.Recover.Drift, KC.Recover.Up, 0)
						end
					end
				end
				return
			end
		end
	end
	-- TRAINING modes
	if b.Mode == "stand" then
		hum:Move(Vector3.zero, false)
		return
	elseif b.Mode == "block" then
		hum:Move(Vector3.zero, false)
		if act ~= "block" and not Combat.Busy(model) then
			Combat.Block(model, true)
		end
		return
	elseif b.Mode == "guardafter" or b.Mode == "guardrandom" then
		hum:Move(Vector3.zero, false)
		local oAt = opponent:GetAttribute("ActionAt") or 0
		if b.Mode == "guardafter" then
			if b.HurtAt and now - b.HurtAt < 0.9 then
				b.GuardUntil = math.max(b.GuardUntil or 0, b.HurtAt + 0.9) -- block from the moment the hitstun ends
			end
			if act == "block" and oAct == "attack" then
				b.GuardUntil = math.max(b.GuardUntil or 0, now + 0.5) -- hold it through the string
			end
		elseif oAct == "attack" and b.GuardFor ~= oAt then
			b.GuardFor = oAt -- one roll per attack
			if rng:NextNumber() < Sparring.RandomGuard then
				local m = Moves.Get(opponent:GetAttribute("Move") or "")
				b.GuardUntil = now + (m and DuelConfig.MoveTime(m) or 0.4) + 0.2
			end
		end
		local want = now < (b.GuardUntil or 0)
		if want and act ~= "block" and not Combat.Busy(model) then
			model:SetAttribute("Face", face)
			Combat.Block(model, true)
		elseif not want and act == "block" then
			Combat.Block(model, false)
		end
		return
	elseif b.Mode == "swing" then
		hum:Move(Vector3.zero, false)
		model:SetAttribute("Face", face)
		if dist < 6 and now >= b.Next and not Combat.Busy(model) then
			b.Next = now + 1.4
			if dist > 3 then
				hum:Move(Vector3.new(face, 0, 0), false)
			end
			Combat.Attack(model, face)
		end
		return
	elseif b.Mode == "jump" then
		hum:Move(Vector3.zero, false)
		if not Combat.Busy(model) then
			jump()
		end
		return
	end
	if act == "block" then
		hum:Move(Vector3.zero, false)
		if now >= b.BlockUntil then
			Combat.Block(model, false)
		end
		return
	end
	-- stances (Normal and Hard): a switch now and then, from a safe distance, never mid-plan
	local every = DuelConfig.Stances.CpuEvery[b.LevelName or ""]
	if every and not b.Plan then
		b.StanceAt = b.StanceAt or (now + every * rng:NextNumber(0.5, 1.5))
		if now >= b.StanceAt and dist > 6 and not Combat.Busy(model) then
			b.StanceAt = now + every * rng:NextNumber(0.6, 1.4)
			if Combat.Stance(model) then
				hum:Move(Vector3.zero, false)
				return
			end
		end
	end
	-- mid-plan: keep pressing as each step allows (Combat refuses until the chain window opens)
	if b.Plan then
		local step = b.Plan[b.Step]
		if not step or now > b.PlanEnd then
			b.Plan = nil
		elseif step == "J" then
			if not Combat.Busy(model) then
				jump()
				b.Step += 1
			end
		else
			local ok
			if step == "L" then
				ok = Combat.Attack(model, face)
			elseif step == "H" or step == "AH" then
				ok = (step ~= "AH" or Combat.Airborne(model)) and Combat.Heavy(model, face)
			else
				ok = Combat.Special(model, step == "S1" and 1 or 2, face)
				if not ok and (model:GetAttribute("Cd" .. (step == "S1" and 1 or 2)) or 0) > DuelConfig.Now() then
					b.Plan = nil -- on cooldown: drop the rest
				end
			end
			if ok then
				b.Step += 1
				-- combo length depends on difficulty: an easier CPU drops its strings
				if rng:NextNumber() > L.Finish then
					b.Plan = nil
				end
			end
		end
		if b.Plan and dist > 2.2 then
			hum:Move(Vector3.new(face, 0, 0), false)
		else
			hum:Move(Vector3.zero, false)
		end
		model:SetAttribute("Face", face)
		return
	end
	if Combat.Busy(model) then
		hum:Move(Vector3.zero, false)
		return
	end
	-- defend: react to a swing (or a projectile on its way) in reach
	local threat = (oAct == "attack" and dist < 6) or (oAct == "attack" and (opponent:GetAttribute("Move") == "Ult"))
	if threat and now >= b.Next - 0.2 then
		b.Next = now + L.React
		local roll = rng:NextNumber()
		if opponent:GetAttribute("Move") == "Ult" then
			if roll < L.Guard then
				Combat.Dodge(model, -face)
				return
			end
		elseif roll < L.Guard then
			b.BlockUntil = now + 0.4
			Combat.Block(model, true, rng:NextNumber() < (L.Parry or 0))
			return
		elseif roll < L.Guard + L.Evade then
			Combat.Dodge(model, -face)
			return
		end
	end
	if now < b.Next then
		-- footsie between decisions: drift to a good range
		if dist > 3.6 then
			hum:Move(Vector3.new(face, 0, 0), false)
		else
			hum:Move(Vector3.zero, false)
		end
		model:SetAttribute("Face", face)
		return
	end
	b.Next = now + rng:NextNumber(L.Think[1], L.Think[2])
	model:SetAttribute("Face", face)
	-- you are sitting in your guard up close: grab you
	if oAct == "block" and dist <= DuelConfig.Combat.Throw.Range and rng:NextNumber() < (L.Throw or 0) then
		if Combat.Throw(model, face) then
			hum:Move(Vector3.zero, false)
			return
		end
	end
	-- ultimate when it's ready and they are close
	if (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.MeterMax and dist < 7 and rng:NextNumber() < L.Ult then
		Combat.Ultimate(model, face)
		return
	end
	-- out of reach: projectile, dash in, jump in, or walk
	if dist > 4 then
		local fid = model:GetAttribute("FighterId") or 1
		for slot = 1, 2 do
			local name = Moves.Special(fid, slot)
			if (name == "Wave" and dist > 6) or (name == "Dash" and dist < 10 and dist > 5) then
				if rng:NextNumber() < 0.35 and Combat.Special(model, slot, face) then
					return
				end
			end
		end
		if rng:NextNumber() < 0.15 then
			jump()
		end
		hum:Move(Vector3.new(face, 0, 0), false)
		return
	end
	-- in reach: start a combo plan, or back off a step
	if rng:NextNumber() < 0.15 then
		hum:Move(Vector3.new(-face, 0, 0), false)
		return
	end
	b.Plan = PLANS[rng:NextInteger(1, math.min(#PLANS, L.Plans))]
	b.Step, b.PlanEnd = 1, now + 3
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
	Draws a stage from its map module (ReplicatedStorage.Duels.Maps.<Id>): one atlas image on three flat
	layers behind the fighters - sky, middle, platform - each sized so one art pixel is exactly as big on
	screen as one fighter pixel. Then animates it, always in whole art pixels so nothing smears: drifting
	clouds and fog strips, plus the map's Effects (Stars, Glow, Petals, Embers, Rain, Snow, Fireflies,
	Sparks, Grid, Banners, Train, Blink, Pulse, Flow, Glint). Effects pinned to the picture wait for its atlas. Until a map's Atlas id is uploaded, its Scenery shapes (Duels.Scenery) stand in so it stays playable.

	ArenaView.Build(mapId)   (re)builds; with no id it keeps the current map. Destroys the old map and its
	                         connection first. Called again when the window changes shape or the match's map changes.
	ArenaView.MapId()        the map on screen
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))

local ArenaView = {}
-- every Effects kind a map may use (tests check the map data against this)
ArenaView.EffectKinds = { Stars = true, Glow = true, Petals = true, Embers = true, Sparks = true, Rain = true, Snow = true, Fireflies = true,
	Grid = true, Banners = true, Train = true, Blink = true, Pulse = true, Flow = true, Glint = true }
local A, P = DuelConfig.Arena, DuelConfig.Pixel
local folder, conn
local S = 1 -- screen pixels per art pixel (CameraRig's whole-number scale): the canvases draw at screen size
local layers = {}

-- a position or size in art pixels, drawn S screen pixels each
local function px(x, y)
	return UDim2.fromOffset(x * S, y * S)
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function frame(parent, x, y, w, h, color, transparency, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = px(x, y)
	f.Size = px(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.ZIndex = z or 2
	f.Parent = parent
	return f
end

local atlas = 0 -- the current map's atlas id
local function image(parent, rect, x, y, z, transparency)
	local id = atlas
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Image = "rbxassetid://" .. id
	img.ImageRectOffset = Vector2.new(rect[1], rect[2])
	img.ImageRectSize = Vector2.new(rect[3], rect[4])
	img.ScaleType = Enum.ScaleType.Stretch
	img.ResampleMode = Enum.ResamplerMode.Pixelated
	img.Position = px(x or 0, y or 0)
	img.Size = px(rect[3], rect[4])
	img.ImageTransparency = transparency or 0
	img.ZIndex = z or 1
	img.Parent = parent
	return img
end

-- where a layer's part goes for the camera's centre: pushed back to depth z and scaled up (k) so it covers
-- exactly the screen area a flat picture at z = 0 would: its pixels line up with the fighters' at any pan
local function place(L, view)
	local k = (view.Distance - L.Z) / view.Distance -- z < 0 is further away
	local cx = view.CenterX + ((view.OriginX or 0) + L.Left + L.W * P / 2 - view.CenterX) * k -- our stage's X
	local cy = view.CenterY + ((L.Top - L.H * P / 2) - view.CenterY) * k
	L.Part.Size = Vector3.new(L.W * P * k, L.H * P * k, 0.05)
	L.Part.CFrame = CFrame.new(cx, cy, L.Z)
end

-- One flat layer: a w x h art-pixel canvas whose top-left sits at (left, top) in stage studs. Its canvas has
-- S GUI pixels per art pixel, so it renders at screen resolution (no blurry upscale of a small canvas).
local function layer(name, w, h, left, top, z, view)
	local k = (view.Distance - z) / view.Distance
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder
	local L = { Part = part, W = w, H = h, Left = left, Top = top, Z = z }
	table.insert(layers, L)
	place(L, view)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Canvas"
	gui.Face = Enum.NormalId.Back -- the +Z face, toward the camera
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = S / (P * k) -- S GUI pixels = one art pixel = S screen pixels
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	return gui
end

local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Scenery = require(RS.Duels:WaitForChild("Scenery"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local currentId = Maps.Default
local currentRules = "Duel"
local warned = {}

local function col(c)
	return rgb(c[1], c[2], c[3])
end

function ArenaView.MapId()
	return currentId
end

function ArenaView.Rules()
	return currentRules
end

-- KNOCKOUT: the open stage drawn over the map: the floor ends at the stage's edges (a drop into the dark
-- either side, with a lip), the platforms as ledges in the map's colours, and the respawn lanterns
local KO_ROWS = 160 -- the platform layer reaches this many art pixels above the floor top
local function drawKnockout(map, view, W, left, floorTop)
	local pal = map.Palette
	local st = Knockout.Stage(map.Id)
	local L = layer("KoStage", W, KO_ROWS + 40, left, floorTop + KO_ROWS * P, -0.2, view)
	local function sx(x) -- stage studs -> layer art pixels
		return math.floor((x - left) / P + 0.5)
	end
	local function sy(y) -- height above the floor top -> layer row
		return KO_ROWS - math.floor((y - A.FloorY) / P + 0.5)
	end
	local fl = pal.Floor
	local edgeL, edgeR = sx(-st.HalfWidth), sx(st.HalfWidth)
	-- the pit: the floor art is covered past the edges, with a bright lip on each edge
	frame(L, 0, KO_ROWS, edgeL, 40, col(pal.Backdrop), 0, 1)
	frame(L, edgeR, KO_ROWS, W - edgeR, 40, col(pal.Backdrop), 0, 1)
	frame(L, edgeL - 2, KO_ROWS, 2, 40, col(fl[1]), 0, 2)
	frame(L, edgeR, KO_ROWS, 2, 40, col(fl[1]), 0, 2)
	frame(L, edgeL - 3, KO_ROWS - 1, 4, 2, col(pal.Accent), 0, 3)
	frame(L, edgeR - 1, KO_ROWS - 1, 4, 2, col(pal.Accent), 0, 3)
	-- ledges: lit top edge, body, dark underside, two hanging tassels
	for _, p in ipairs(st.Platforms or {}) do
		local x0, w, y0 = sx(p.X - p.W / 2), math.floor(p.W / P + 0.5), sy(p.Y)
		frame(L, x0, y0, w, 2, col(pal.Accent), 0, 3)
		frame(L, x0, y0 + 2, w, 4, col(fl[1]), 0, 2)
		frame(L, x0 + 2, y0 + 6, w - 4, 2, col(fl[3]), 0, 2)
		for _, tx in ipairs({ 4, w - 6 }) do
			frame(L, x0 + tx, y0 + 8, 2, 5, col(fl[2]), 0, 2)
			frame(L, x0 + tx, y0 + 13, 2, 2, col(pal.Accent), 0, 3)
		end
	end
	-- respawn lanterns follow their parts (made and removed by the server)
	local lanterns = {}
	return function()
		local f = MatchLink.Folder()
		local arena = f and f:FindFirstChild("DuelArena")
		local ox = MatchLink.OriginX()
		for slot = 1, 2 do
			local part = arena and arena:FindFirstChild("Lantern" .. slot)
			local g = lanterns[slot]
			if part and not g then
				g = { Body = frame(L, 0, 0, 30, 3, col(pal.Accent), 0, 4), Glow = frame(L, 0, 0, 10, 6, rgb(255, 214, 130), 0.2, 4) }
				lanterns[slot] = g
			end
			if g then
				g.Body.Visible, g.Glow.Visible = part ~= nil, part ~= nil
				if part then
					local x, top = sx(part.Position.X - ox) - 15, sy(part.Position.Y + part.Size.Y / 2)
					g.Body.Position = px(x, top)
					g.Glow.Position = px(x + 10, top + 3)
				end
			end
		end
	end
end

function ArenaView.Build(mapId, rules)
	if folder then
		folder:Destroy()
		folder = nil
	end
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if mapId then
		currentId = Maps.Valid(mapId) and mapId or Maps.Default
	end
	if rules then
		currentRules = rules == "Knockout" and "Knockout" or "Duel"
	end
	local map = Maps.Get(currentId)
	local art, pal = map.Art, map.Palette
	folder = Instance.new("Folder")
	folder.Name = "ArenaView"
	folder:SetAttribute("MapId", map.Id)
	local view = CameraRig.View()
	S = view.Scale
	layers = {}
	atlas = tonumber(art.Atlas) or 0
	local hasArt = atlas > 0
	local W = art.Sky[3]
	CameraRig.StageWidth = W
	local left = -W / 2 * P
	local floorTop = A.FloorY + art.FeetRow * P -- the floor image's top edge (feet stand FeetRow rows below it)

	-- past the art's edges: plain colours (a wide or zoomed-out screen can see beyond the sky)
	local BW, BH = W * 3, art.Sky[4] * 3
	local back = layer("Backdrop", BW, BH, left - W * P, floorTop + BH / 2 * P, -6.5, view)
	frame(back, 0, 0, BW, BH / 2, col(pal.Backdrop), 0, 1)
	frame(back, 0, BH / 2, BW, BH / 2, col(pal.Underfloor), 0, 1)
	local sky = layer("Sky", W, art.Sky[4], left, floorTop + art.SkyTop * P, -6, view)
	local mid = layer("Middle", W, art.Mid[4], left, floorTop + art.Mid[4] * P, -3, view)
	local floor = layer("Platform", W, art.Floor[4], left, floorTop, -0.3, view)
	local MH = art.Mid[4]

	local clouds, fogs, tickers = {}, {}, {}
	local rng = Random.new(7)
	if hasArt then
		image(sky, art.Sky, 0, 0, 1)
		image(mid, art.Mid, 0, 0, 2)
		image(floor, art.Floor, 0, 0, 1)
		for i = 0, 2 do -- three copies of each strip wrap seamlessly as they drift
			clouds[i + 1] = image(sky, art.Cloud, i * art.Cloud[3], 52, 3, 0.25)
			fogs[i + 1] = image(sky, art.Fog, i * art.Fog[3], art.SkyTop - 30, 4, 0.2)
		end
	else
		if not warned[map.Id] then
			warned[map.Id] = true
			warn(("[Duels] %s has no atlas yet (Maps/%s.lua Art.Atlas = 0): drawing its palette instead."):format(map.Name, map.Id))
		end
		-- the map's Scenery shapes (mountains, a skyline, trees...) stand in for the picture
		local target = { Sky = sky, Mid = mid, Floor = floor }
		for _, r in ipairs(Scenery.Rects(map, 1)) do
			frame(target[r.Layer], r.X, r.Y, r.W, r.H, col(r.Color), r.T, r.Z)
		end
	end

	-- effects: each kind makes its pixels and returns a step function
	local accent = col(pal.Accent)
	local K = {}
	function K.Stars(e)
		local list = {}
		for i = 1, e.Count or 14 do
			list[i] = { f = frame(sky, rng:NextInteger(0, W - 1), rng:NextInteger(2, 110), 1, 1, Color3.new(1, 1, 1), 0, 2), r = rng:NextNumber(1.5, 4), p = rng:NextNumber(0, 6) }
		end
		return function(t)
			for _, s in ipairs(list) do
				s.f.BackgroundTransparency = math.sin(t * s.r + s.p) > 0.6 and 0.7 or 0
			end
		end
	end
	function K.Glow(e) -- lanterns, windows: warm squares in two rings that breathe and flicker
		local list = {}
		local size, k = e.Size or 6, e.Strength or 1
		local c1, c2 = e.Color and col(e.Color) or rgb(255, 150, 60), e.Core and col(e.Core) or rgb(255, 214, 130)
		for _, at in ipairs(e.At or {}) do
			local outer = frame(mid, at[1] - size, at[2] - size, size * 2, size * 2, c1, 0.9, 3)
			local inner = frame(mid, at[1] - size // 2, at[2] - size // 2, size, size, c2, 0.82, 3)
			table.insert(list, { outer = outer, inner = inner, x = at[1], y = at[2], seed = rng:NextNumber(0, 100) })
		end
		return function(t)
			for _, g in ipairs(list) do
				local n = math.sin(t * 2.1 + g.seed) * 0.5 + math.sin(t * 11.3 + g.seed * 3) * 0.25 + (math.sin(t * 23 + g.seed) > 0.93 and 0.4 or 0)
				g.outer.BackgroundTransparency = math.clamp(0.9 - n * 0.04 * k, 0.82, 0.96)
				g.inner.BackgroundTransparency = math.clamp(0.8 - n * 0.08 * k, 0.66, 0.92)
				local grow = n > 0.45 and 1 or 0 -- the flame swells by one pixel now and then
				g.outer.Position = px(g.x - size - grow, g.y - size - grow)
				g.outer.Size = px((size + grow) * 2, (size + grow) * 2)
			end
		end
	end
	function K.Petals(e) -- falling from a tree crown, drifting left on the wind
		local tree = e.Tree or { W / 2, 10, W / 2 }
		local cs = e.Colours or { { 226, 122, 172 }, { 255, 196, 220 } }
		local list = {}
		local function reset(p, anywhere)
			p.x = tree[1] + rng:NextNumber(-tree[3], tree[3])
			p.y = anywhere and rng:NextNumber(tree[2], MH) or tree[2] + rng:NextNumber(-tree[3] / 2, tree[3] / 2)
			p.vx, p.vy = rng:NextNumber(-9, -4), rng:NextNumber(6, 11)
			p.ph = rng:NextNumber(0, 6.28)
		end
		for i = 1, e.Count or 12 do
			local p = { f = frame(mid, 0, 0, 1, 1, col(cs[(i % #cs) + 1]), 0, 4) }
			reset(p, true)
			list[i] = p
		end
		return function(t, dt)
			for _, p in ipairs(list) do
				p.x += (p.vx + math.sin(t * 2 + p.ph) * 6) * dt
				p.y += p.vy * dt
				if p.y > MH - 2 or p.x < -2 then
					reset(p, false)
				end
				p.f.Position = px(math.floor(p.x), math.floor(p.y))
			end
		end
	end
	-- rising motes: Embers from given points (or anywhere along the bottom); Sparks are faster and brighter
	local function risers(e, colour, speed)
		local from = e.From
		local list = {}
		local function reset(p)
			if from and #from > 0 then
				local l = from[rng:NextInteger(1, #from)]
				p.x, p.y = l[1] + rng:NextNumber(-3, 3), l[2] - 6
			else
				p.x, p.y = rng:NextNumber(0, W), MH - rng:NextNumber(0, 20)
			end
			p.vy, p.vx, p.life, p.age = -rng:NextNumber(speed[1], speed[2]), rng:NextNumber(-2, 2), rng:NextNumber(1.5, 3), 0
		end
		for i = 1, e.Count or 6 do
			local p = { f = frame(mid, 0, 0, 1, 1, colour, 0, 4) }
			reset(p)
			p.age = rng:NextNumber(0, p.life)
			list[i] = p
		end
		return function(_, dt)
			for _, p in ipairs(list) do
				p.age += dt
				p.y += p.vy * dt
				p.x += p.vx * dt
				if p.age > p.life then
					reset(p)
				end
				p.f.BackgroundTransparency = math.clamp(p.age / p.life, 0, 1)
				p.f.Position = px(math.floor(p.x + math.sin(p.age * 3) * 1.5), math.floor(p.y))
			end
		end
	end
	function K.Embers(e)
		return risers(e, rgb(255, 190, 90), { 3, 6 })
	end
	function K.Sparks(e)
		return risers(e, rgb(255, 236, 160), { 10, 22 })
	end
	-- falling weather over the whole sky: Rain streaks (1 x 3) and Snow (1 x 1, slow, swaying)
	local function fall(e, w, h, colour, transp, speed, sway)
		local list = {}
		local SH = art.Sky[4]
		for i = 1, e.Count or 40 do
			list[i] = { f = frame(sky, 0, 0, w, h, colour, transp, 5), x = rng:NextNumber(0, W), y = rng:NextNumber(0, SH), v = rng:NextNumber(speed[1], speed[2]), ph = rng:NextNumber(0, 6.28) }
		end
		return function(t, dt)
			for _, d in ipairs(list) do
				d.y += d.v * dt
				d.x += (sway > 0 and math.sin(t * 1.3 + d.ph) * sway or -d.v * 0.15) * dt
				if d.y > SH then
					d.y, d.x = -h, rng:NextNumber(0, W)
				end
				d.f.Position = px(math.floor(d.x) % W, math.floor(d.y))
			end
		end
	end
	function K.Rain(e)
		return fall(e, 1, 3, rgb(150, 190, 240), 0.45, { 140, 190 }, 0)
	end
	function K.Snow(e)
		return fall(e, 1, 1, rgb(245, 248, 255), 0.1, { 8, 16 }, 6)
	end
	function K.Fireflies(e)
		local list = {}
		for i = 1, e.Count or 16 do
			list[i] = { f = frame(mid, 0, 0, 1, 1, accent, 0, 4), x = rng:NextNumber(0, W), y = rng:NextNumber(MH * 0.3, MH - 8), ph = rng:NextNumber(0, 6.28), r = rng:NextNumber(0.6, 1.4) }
		end
		return function(t)
			for _, f in ipairs(list) do
				f.f.Position = px(math.floor(f.x + math.sin(t * 0.7 * f.r + f.ph) * 10), math.floor(f.y + math.sin(t * 1.1 * f.r + f.ph * 2) * 5))
				f.f.BackgroundTransparency = math.sin(t * 2 * f.r + f.ph) > 0.2 and 0 or 0.85
			end
		end
	end
	function K.Grid(e) -- practice hall: distance markers on the platform, every e.Every art pixels from the centre
		local every = e.Every or 20
		for x = W / 2 % every, W - 1, every do
			local centre = math.abs(x - W / 2) < 1
			frame(floor, x, 0, 1, centre and 12 or 6, centre and accent or col(pal.Floor[2]), centre and 0 or 0.4, 2)
		end
		return nil
	end
	function K.Banners(e) -- cloth hanging from a pole's crossbar (drawn in the art), rippling in the wind
		local list = {}
		local h, w = e.H or 30, e.W or 7
		local body, trim = col(e.Color or pal.Accent), col(e.Trim or { 246, 226, 200 })
		for _, at in ipairs(e.At or {}) do
			local rows = {}
			for r = 0, h - 1 do
				local edge = r < 2 or r >= h - 2
				local f = frame(mid, at[1], at[2] + r, w, 1, edge and trim or body, 0, 3)
				if not edge then
					frame(f, 0, 0, 1, 1, trim, 0, 3) -- the hem down the pole side
				end
				rows[r + 1] = f
			end
			table.insert(list, { rows = rows, x = at[1], y = at[2], seed = rng:NextNumber(0, 6) })
		end
		return function(t)
			for _, b in ipairs(list) do
				for r, f in ipairs(b.rows) do
					local k = (r - 1) / h -- the bottom moves most
					f.Position = px(b.x + math.floor(math.sin(t * 2.4 + b.seed - r * 0.22) * 2.2 * k + 0.5), b.y + r - 1)
				end
			end
		end
	end
	function K.Train(e) -- a lit train crossing the sky layer every few seconds
		local len, y, speed, gap = e.Length or 140, e.Y or 160, e.Speed or 60, e.Gap or 5
		local body = frame(sky, 0, y, len, 7, col(e.Color or { 40, 30, 70 }), 0, 2)
		frame(body, 0, 0, len, 1, col(e.Light or { 255, 226, 150 }), 0.6, 2)
		for x = 3, len - 6, 7 do
			frame(body, x, 2, 4, 3, col(e.Light or { 255, 226, 150 }), 0, 2)
		end
		local run = (W + len) / speed + gap
		return function(t)
			local p = (t % run) * speed
			body.Visible = p < W + len
			body.Position = px(math.floor(W - p), y)
		end
	end
	function K.Blink(e) -- aircraft-warning lights: on for a beat, off for two
		local list = {}
		local target = e.Layer == "Sky" and sky or mid
		for i, at in ipairs(e.At or {}) do
			list[i] = { f = frame(target, at[1] - 1, at[2] - 1, 2, 2, col(e.Color or { 255, 60, 80 }), 0, 4), p = i * 0.37 }
		end
		return function(t)
			for _, b in ipairs(list) do
				b.f.Visible = (t * 0.8 + b.p) % 1 < 0.35
			end
		end
	end
	function K.Pulse(e) -- a coloured light over a sign or a furnace mouth that breathes (and, with Flicker, cuts out now and then)
		local list = {}
		for i, r in ipairs(e.At or {}) do
			list[i] = { f = frame(mid, r[1], r[2], r[3], r[4], col(e.Color or pal.Accent), 0.8, 3), seed = rng:NextNumber(0, 6) }
		end
		return function(t)
			for _, p in ipairs(list) do
				local off = e.Flicker and (math.sin(t * 7.3 + p.seed) + math.sin(t * 13.1)) > 1.55
				p.f.BackgroundTransparency = off and 1 or 0.72 + math.sin(t * 2 + p.seed) * 0.12
			end
		end
	end
	function K.Flow(e) -- bright streaks running down a lava fall (sky layer)
		local list = {}
		for _, r in ipairs(e.At or {}) do
			for k = 0, math.max(1, r[4] // 24) do
				table.insert(list, { f = frame(sky, r[1], r[2], math.max(1, r[3] - 2), 4, col(e.Color or { 255, 240, 160 }), 0, 2), r = r, o = k * 24 + rng:NextInteger(0, 10) })
			end
		end
		local speed = e.Speed or 40
		return function(t)
			for _, d in ipairs(list) do
				d.f.Position = px(d.r[1] + 1, d.r[2] + math.floor(t * speed + d.o) % math.max(1, d.r[4] - 4))
			end
		end
	end
	function K.Glint(e) -- a small star of light that flashes on polished metal every few seconds
		local list = {}
		for i, at in ipairs(e.At or {}) do
			local c = col(e.Color or { 255, 250, 220 })
			local g = { frame(mid, at[1], at[2] - 2, 1, 5, c, 0, 4), frame(mid, at[1] - 2, at[2], 5, 1, c, 0, 4) }
			list[i] = { g = g, p = i * 1.3 }
		end
		return function(t)
			for _, s in ipairs(list) do
				local on = (t + s.p) % 4 < 0.25
				s.g[1].Visible, s.g[2].Visible = on, on
			end
		end
	end
	if currentRules == "Knockout" then
		table.insert(tickers, drawKnockout(map, view, W, left, floorTop))
	end
	for _, e in ipairs(map.Effects or {}) do
		local make = K[e.Kind]
		-- effects pinned to something in the picture (a lantern, a pole, a sign) wait for the atlas
		local pinned = e.At or e.Tree or e.From or e.Kind == "Train"
		if make and (hasArt or not pinned) then
			local step = make(e)
			if step then
				table.insert(tickers, step)
			end
		end
	end
	folder.Parent = workspace

	local t = 0
	local cw, fw = art.Cloud[3], art.Fog[3]
	conn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		t += dt
		local cOff = math.floor(t * 3) % cw -- clouds 3 px/s, fog 6 px/s: whole pixels only
		local fOff = math.floor(t * 6) % fw
		for i, c in ipairs(clouds) do
			c.Position = px((i - 1) * cw - cOff, 52)
		end
		for i, f in ipairs(fogs) do
			f.Position = px((i - 1) * fw - fOff, art.SkyTop - 30)
		end
		for _, step in ipairs(tickers) do
			step(t, dt)
		end
	end)
	return folder
end

-- keep the layers lined up with the camera as it pans (call every frame with CameraRig.Apply's result)
function ArenaView.Follow(view)
	if not view then
		return
	end
	if view.Scale and view.Scale ~= S then
		ArenaView.Build() -- the camera changed scale (screen size, or new-format fighters came in)
	end
	for _, L in ipairs(layers) do
		if L.Part.Parent then
			place(L, view)
		end
	end
end

ArenaView.Scale = function()
	return S
end

return ArenaView
]==],
["BoardScreen"] = [==[--[[
	BOARD SCREEN  (StarterPlayerScripts.Duels.BoardScreen)   the global LEADERBOARDS (opened from PROFILE)
	One tab per board in DuelConfig.Online.Boards (ONLINE WINS, BEST WIN STREAK). Opening a tab asks the
	server (Net "Board" id); the answer (Net "Board" { Id, Name, Rows, Mine }) fills the top rows and your
	own number. Boards count online matches against real players only. Boards refresh every couple of
	minutes on the server, so a new win can take a moment to show.
	BoardScreen.Build(router, stage, net) -> screen object    BoardScreen.Apply(t)    BoardScreen.Tab
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local BoardScreen = { Tab = DuelConfig.Online.Boards[1].Id, Data = {} }
local C = Kit.C
local ROWS = 12
local MEDALS = { C.Gold, Color3.fromRGB(196, 204, 220), Color3.fromRGB(205, 127, 70) } -- first, second, third
local ui = {}
local router, net

local function refresh()
	if not ui.Rows then
		return
	end
	local t = BoardScreen.Data[BoardScreen.Tab]
	for id, b in pairs(ui.Tabs) do
		b.BackgroundColor3 = id == BoardScreen.Tab and C.Red or C.Navy
	end
	local me = Players.LocalPlayer
	for i, row in ipairs(ui.Rows) do
		local e = t and t.Rows and t.Rows[i]
		row.Visible = e ~= nil
		if e then
			row.Rank.Text = "#" .. tostring(e.Rank)
			row.Who.Text = tostring(e.Name)
			row.Value.Text = tostring(e.Value)
			local you = me and e.UserId == me.UserId
			row.Who.TextColor3 = you and C.Gold or C.Paper
			row.You.Visible = you == true
			local medal = MEDALS[e.Rank]
			row.Chip.BackgroundColor3 = medal or C.Coal
			row.Rank.TextColor3 = medal and C.Ink or C.Dim
		end
	end
	for _, b in ipairs(DuelConfig.Online.Boards) do
		if b.Id == BoardScreen.Tab then
			ui.ValueHead.Text = b.Name
		end
	end
	ui.Empty.Visible = not (t and t.Rows and #t.Rows > 0)
	ui.Empty.Text = t and "NO ONE ON THIS BOARD YET. WIN AN ONLINE DUEL TO BE THE FIRST." or "LOADING..."
	ui.Mine.Text = t and ("YOU: " .. tostring(t.Mine or 0)) or ""
end

function BoardScreen.Apply(t)
	if type(t) == "table" and type(t.Id) == "string" then
		BoardScreen.Data[t.Id] = t
		refresh()
	end
end

local function ask(id)
	BoardScreen.Tab = id
	refresh()
	if net then
		net:FireServer("Board", id)
	end
end

function BoardScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.86) })
	Kit.header(box, { Title = "LEADERBOARDS", Icon = "Trophy", Sub = "ONLINE DUELS AGAINST PLAYERS ONLY", Aspect = (0.5 * 16) / (0.86 * 9) })
	ui.Tabs = {}
	for i, b in ipairs(DuelConfig.Online.Boards) do
		local t = Kit.make("TextButton", { Name = "Tab_" .. b.Id, Text = "", AutoButtonColor = true, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.05 + (i - 1) * 0.46, 0.175), Size = UDim2.fromScale(0.44, 0.055) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, t)
		Kit.text(t, { Name = "Label", Text = b.Name, Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.88, 0.6) })
		t.Activated:Connect(function()
			UISound.Play("Select")
			ask(b.Id)
		end)
		ui.Tabs[b.Id] = t
	end
	local cols = Kit.make("Frame", { Name = "Cols", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.25), Size = UDim2.fromScale(0.9, 0.03) }, box)
	Kit.text(cols, { Name = "Rank", Text = "RANK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0), Size = UDim2.fromScale(0.14, 1) })
	Kit.text(cols, { Name = "Who", Text = "PLAYER", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.19, 0), Size = UDim2.fromScale(0.4, 1) })
	ui.ValueHead = Kit.text(cols, { Name = "Value", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.6, 0), Size = UDim2.fromScale(0.38, 1) })
	local list = Kit.make("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.29), Size = UDim2.fromScale(0.9, 0.54) }, box)
	ui.Rows = {}
	for i = 1, ROWS do
		local row = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 0 and 0.75 or 0.45, Position = UDim2.fromScale(0, (i - 1) / ROWS), Size = UDim2.fromScale(1, 0.92 / ROWS), Visible = false }, list)
		Kit.make("Frame", { Name = "Chip", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.01, 0.1), Size = UDim2.fromScale(0.14, 0.8) }, row)
		Kit.text(row, { Name = "Rank", Text = "", Position = UDim2.fromScale(0.02, 0.2), Size = UDim2.fromScale(0.12, 0.6) })
		Kit.make("Frame", { Name = "You", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.008, 1) }, row)
		Kit.text(row, { Name = "Who", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.19, 0.2), Size = UDim2.fromScale(0.55, 0.6) })
		Kit.text(row, { Name = "Value", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.78, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
		ui.Rows[i] = row
	end
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.1) })
	local mine = Kit.make("Frame", { Name = "MineBar", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Position = UDim2.fromScale(0.05, 0.85), Size = UDim2.fromScale(0.62, 0.065) }, box)
	Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0.012, 1) }, mine)
	ui.Mine = Kit.text(box, { Name = "Mine", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.865), Size = UDim2.fromScale(0.55, 0.035) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.95, 0.915), Size = UDim2.fromScale(0.24, 0.065) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Profile")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		ask(BoardScreen.Tab)
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Profile")
		end
	end
	return self
end

return BoardScreen
]==],
["CameraRig"] = [==[--[[
	CAMERA RIG  (StarterPlayerScripts.Duels.CameraRig)
	A side-on camera that draws the pixel art SHARP: one art pixel (DuelConfig.Pixel studs) is always a
	whole number of screen pixels (the Scale), and the camera centre is snapped so art pixels start on whole
	screen pixels. The floor sits Camera.FloorAt up the screen.

	The scale is the biggest one that (a) still shows Camera.MinRows art pixels of height and (b) keeps the
	two fighters on screen even when they stand at opposite walls. When the stage is wider than the view,
	the camera pans to follow the middle of the two fighters, stopping at the stage's edges.

	CameraRig.Scale(viewport)  -> whole-number screen pixels per art pixel
	CameraRig.View()           -> { Height, Distance, CenterX, CenterY, Scale, Rows, Cols } (ArenaView, FighterView)
	CameraRig.Follow(x1, x2)   the fighters' x (either may be nil); call every frame before Apply
	CameraRig.Apply(offset)    call every frame (offset: menu drift + shake, snapped to whole screen pixels)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local CameraRig = {}
local Cam, A, P = DuelConfig.Camera, DuelConfig.Arena, DuelConfig.Pixel
local focus, aim = 0, 0
local lo, hi = -math.huge, math.huge -- where the centre may go and still show both fighters whole

local function viewport()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	if not vp or vp.X < 1 or vp.Y < 1 then
		return Vector2.new(1920, 1080)
	end
	return vp
end

-- art pixels the screen must fit across: fighters at both walls, each fully drawn
function CameraRig.SpanCols()
	return math.ceil(A.HalfWidth * 2 / P) + Sheet.FrameW
end

-- Grid: arena-pixel scales must be a multiple of this (2 while a fighter drawn in the new 128 px art is on
-- screen: its pixels are half an arena pixel, so an even scale keeps them whole screen pixels too)
CameraRig.Grid = 1

function CameraRig.Scale(vp)
	vp = vp or viewport()
	local byHeight = math.floor(vp.Y / Cam.MinRows)
	local byWidth = math.floor(vp.X / CameraRig.SpanCols())
	local s = math.max(1, math.min(byHeight, byWidth))
	local g = CameraRig.Grid or 1
	if g > 1 then
		s = math.max(g, math.floor(s / g) * g)
	end
	return s
end

local function snap(v, step, half)
	return math.floor(v / step + 0.5) * step + half
end

function CameraRig.View()
	local vp = viewport()
	local s = CameraRig.Scale(vp)
	local step = P / s -- studs per screen pixel
	local height = vp.Y * step
	local dist = height / 2 / math.tan(math.rad(Cam.FieldOfView) / 2)
	-- the floor on a whole screen row; an odd screen size puts the centre between two pixels
	local floorRow = math.floor(vp.Y * (1 - Cam.FloorAt) + 0.5)
	local centerY = A.FloorY + (floorRow - vp.Y / 2) * step
	-- pan: follow the fighters, never past the stage's edges
	local cols = vp.X / s
	local maxPan = math.max(0, ((CameraRig.StageWidth or 576) - cols) / 2 * P) -- ArenaView sets the map's width
	local x = math.clamp(focus, -maxPan, maxPan)
	local centerX = snap(x, P, 0) + ((vp.X % 2 == 1) and step / 2 or 0) -- art pixels land on whole screen pixels
	return { Height = height, Distance = dist, CenterX = centerX, CenterY = centerY, Scale = s, Rows = vp.Y / s, Cols = cols, Step = step }
end

-- aim at the middle of the fighters; the pan eases there (it moves in whole art pixels)
-- x1, x2 are world positions; the rig works relative to our match instance's stage (MatchLink.OriginX)
function CameraRig.Follow(x1, x2, dt)
	local ox = MatchLink.OriginX()
	x1, x2 = x1 and x1 - ox, x2 and x2 - ox
	if x1 and x2 then
		aim = (x1 + x2) / 2
	elseif x1 or x2 then
		aim = x1 or x2
	else
		aim = 0
	end
	focus += (aim - focus) * math.clamp((dt or 1 / 60) * 6, 0, 1)
	-- both fighters must stay fully on screen: pull the focus so neither is outside the view
	local v = CameraRig.View()
	local half = v.Cols / 2 * P - Sheet.FrameW / 2 * P
	lo, hi = -math.huge, math.huge
	for _, x in ipairs({ x1, x2 }) do
		if x then
			lo, hi = math.max(lo, x - half), math.min(hi, x + half)
		end
	end
	if lo > hi then
		lo, hi = (lo + hi) / 2, (lo + hi) / 2
	end
	focus = math.clamp(focus, lo, hi)
end

function CameraRig.Reset()
	focus, aim = 0, 0
	lo, hi = -math.huge, math.huge
end

function CameraRig.Apply(offset)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = CameraRig.View()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = Cam.FieldOfView
	local off = offset or Vector3.zero
	-- shake and menu drift move in whole screen pixels, so the art never smears between pixels
	local ox, oy = snap(off.X, v.Step, 0), snap(off.Y, v.Step, 0)
	local x, y = v.CenterX + ox, v.CenterY + oy
	if x < lo or x > hi then -- drift and shake never push a fighter off screen
		x = v.CenterX + snap(math.clamp(x, lo, hi) - v.CenterX, v.Step, 0)
		x = math.clamp(x, lo, hi) == x and x or v.CenterX
	end
	-- our stage sits at OriginX along X; the view is worked out around 0 and moved there
	local ox = MatchLink.OriginX()
	cam.CFrame = CFrame.new(Vector3.new(x + ox, y, v.Distance), Vector3.new(x + ox, y, 0))
	CameraRig.Last = { Height = v.Height, Distance = v.Distance, CenterX = x + ox, CenterY = y, Scale = v.Scale, Step = v.Step, OriginX = ox }
	return CameraRig.Last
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
local Input = require(script.Parent:WaitForChild("Input"))
local Progression = require(RS.Duels:WaitForChild("Progression"))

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
	local head = Kit.make("Frame", { Name = "Header", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 0.085) }, stage)
	self.HeadRule = Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.94), Size = UDim2.fromScale(1, 0.06) }, head)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, self.HeadRule)
	local badge = Kit.make("Frame", { Name = "P1Badge", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.03, 0.22), Size = UDim2.fromScale(0.042, 0.54) }, head)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, badge)
	Kit.text(badge, { Text = "P1", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	self.Title = Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.085, 0.3), Size = UDim2.fromScale(0.4, 0.4) })
	self.Mode = Kit.text(head, { Name = "Mode", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.55, 0.36), Size = UDim2.fromScale(0.42, 0.28) })

	-- CENTRE: showcase
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.37, 0.11), Size = UDim2.fromScale(0.31, 0.78) }, stage)
	-- the stage: a spotlight in the fighter's colour fading to ink, their name huge behind them, speed lines
	local back = Kit.make("Frame", { Name = "Backdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, show)
	-- a stepped pixel spotlight: wider and brighter towards the floor, soft at the sides
	self.Spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, back)
	self.Beam = {}
	for k = 0, 7 do
		local w = 0.34 + k * 0.08
		local strip = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.9 - k * 0.05, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1 + k * 0.1), Size = UDim2.fromScale(w, 0.1) }, self.Spot)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(0.75, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, strip)
		table.insert(self.Beam, strip)
	end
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
	self.Corners = {}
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

	-- LEFT: roster grid
	-- square tiles: the grid keeps COLS : ROWS, so every cell is square at any screen shape
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.12), Size = UDim2.fromScale(0.325, 0.6) }, stage)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = COLS / ROWS }, grid)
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
			t.Face = FighterArt.Sprite(tile, n, { Name = "Face", ZIndex = 2, Size = UDim2.fromScale(1, 0.84), ImageColor3 = Color3.fromRGB(150, 145, 170) }, "face", false)
			t.Face.Still = true -- portraits hold one frame: a bobbing crop looks choppy at tile size
			t.Accent = Kit.make("Frame", { Name = "Accent", BackgroundColor3 = Roster[n].Accent, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.82), Size = UDim2.fromScale(1, 0.18), ZIndex = 2 }, tile)
			t.NameTag = Kit.text(t.Accent, { Name = "NameTag", Text = Roster[n].Name, TextColor3 = C.Ink, ZIndex = 3, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.76) })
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
	Kit.text(stage, { Name = "Hint", Text = "ARROWS MOVE   ENTER PICK   R RANDOM   ESC BACK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.035, 0.925), Size = UDim2.fromScale(0.3, 0.022) })

	-- RANDOM: a wide tile under the grid; it lands on a random drawn fighter and picks it
	local rnd = Kit.make("TextButton", { Name = "Random", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.035, 0.45), Size = UDim2.fromScale(0.315, 0.058) }, stage)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, rnd)
	local q = Kit.make("Frame", { Name = "Icon", BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.035, 0.18), Size = UDim2.fromScale(0.075, 0.64) }, rnd)
	Kit.text(q, { Name = "Q", Text = "?", TextColor3 = C.Ink, Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	Kit.text(rnd, { Name = "Label", Text = "RANDOM FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.14, 0.3), Size = UDim2.fromScale(0.6, 0.4) })
	Kit.text(rnd, { Name = "Key", Text = "R", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.8, 0.3), Size = UDim2.fromScale(0.15, 0.4) })
	rnd.Activated:Connect(function()
		self:Random()
	end)

	-- MASTERY of the highlighted fighter (from your saved progress)
	local mast = Kit.panel(stage, { Name = "Mastery", Position = UDim2.fromScale(0.035, 0.53), Size = UDim2.fromScale(0.315, 0.19) })
	self.MasteryHead = Kit.text(mast, { Name = "Head", Text = "MASTERY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.13), Size = UDim2.fromScale(0.6, 0.15) })
	self.MasteryLevel = Kit.text(mast, { Name = "Level", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.66, 0.11), Size = UDim2.fromScale(0.28, 0.19) })
	self.MasteryXp = Kit.text(mast, { Name = "Xp", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.44, 0.12) })
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.06, 0.57), Size = UDim2.fromScale(0.88, 0.08) }, mast)
	self.MasteryFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)
	self.MasteryNext = Kit.text(mast, { Name = "Next", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.75), Size = UDim2.fromScale(0.88, 0.1) })

	-- RIGHT: information panel
	local info = Kit.panel(stage, { Name = "Info", Position = UDim2.fromScale(0.7, 0.12), Size = UDim2.fromScale(0.27, 0.76), ClipsDescendants = true })
	local nameClip = Kit.make("Frame", { Name = "NameClip", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.07, 0.05), Size = UDim2.fromScale(0.86, 0.09) }, info)
	self.NameClip = nameClip
	self.Name = Kit.text(nameClip, { Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1 / 0.88 * 0.88, 0, 1, 0) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, self.Name)
	self.TitleText = Kit.text(info, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.155), Size = UDim2.fromScale(0.86, 0.035) })
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.32), Size = UDim2.fromScale(0.86, 0.004) }, info)
	-- STYLE and DIFFICULTY
	Kit.text(info, { Name = "StyleKey", Text = "STYLE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.215), Size = UDim2.fromScale(0.4, 0.03) })
	self.Style = Kit.text(info, { Name = "FighterStyle", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.255), Size = UDim2.fromScale(0.5, 0.034) })
	Kit.text(info, { Name = "DifficultyKey", Text = "DIFFICULTY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.53, 0.215), Size = UDim2.fromScale(0.4, 0.03) })
	self.Difficulty = Kit.text(info, { Name = "FighterDifficulty", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.53, 0.255), Size = UDim2.fromScale(0.4, 0.034) })
	-- STATS: five pips each (they are real: see DuelConfig.StatMul)
	self.StatPips = {}
	for i, stat in ipairs(DuelConfig.StatNames) do
		local y = 0.345 + (i - 1) * 0.045
		Kit.text(info, { Name = "Stat" .. stat, Text = stat:upper(), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, y), Size = UDim2.fromScale(0.36, 0.027) })
		local pips = {}
		for k = 1, 5 do
			pips[k] = Kit.make("Frame", { Name = "Pip" .. stat .. k, BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.46 + (k - 1) * 0.097, y + 0.004), Size = UDim2.fromScale(0.085, 0.024) }, info)
		end
		self.StatPips[stat] = pips
	end
	-- CHARACTER LORE
	Kit.make("Frame", { Name = "Rule2", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.53), Size = UDim2.fromScale(0.86, 0.004) }, info)
	Kit.text(info, { Name = "LoreKey", Text = "CHARACTER LORE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.55), Size = UDim2.fromScale(0.6, 0.03) })
	self.Bio = Kit.text(info, { Name = "FighterBio", Text = "", TextColor3 = C.Paper, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.07, 0.595), Size = UDim2.fromScale(0.86, 0.18) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 14 }, self.Bio)
	self.InfoEdge = Kit.make("Frame", { Name = "AccentEdge", BackgroundColor3 = C.Red, BorderSizePixel = 0, Size = UDim2.fromScale(0.018, 1) }, info)
	-- ABILITIES: two abilities and the ultimate, with the player's keys; the showcase previews each in turn
	Kit.make("Frame", { Name = "Rule3", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.79), Size = UDim2.fromScale(0.86, 0.004) }, info)
	self.AbilityRows = {}
	for i, act in ipairs({ "Ability1", "Ability2", "Ultimate" }) do
		local y = 0.805 + (i - 1) * 0.062
		local row = Kit.make("TextButton", { Name = "Ability" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromScale(0.04, y), Size = UDim2.fromScale(0.92, 0.054) }, info)
		local key = Kit.make("Frame", { Name = "Key", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.1, 0.8) }, row)
		Kit.make("UIStroke", { Color = i == 3 and C.Gold or C.Paper, Thickness = 1 }, key)
		local kl = Kit.text(key, { Name = "Label", Text = "", Position = UDim2.fromScale(0.1, 0.15), Size = UDim2.fromScale(0.8, 0.7) })
		local icon = Kit.icon(row, "Star", i == 3 and C.Gold or C.Cyan, { Name = "Icon", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.07, 0.7) })
		local name = Kit.text(row, { Name = "AbilityName", Text = "", TextColor3 = i == 3 and C.Gold or C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.25, 0.2), Size = UDim2.fromScale(0.73, 0.6) })
		self.AbilityRows[i] = { Row = row, Key = kl, Icon = icon, Name = name, Action = act }
		row.MouseEnter:Connect(function()
			self:Preview(i)
		end)
		row.Activated:Connect(function()
			self:Preview(i)
		end)
	end
	self.Info = info
	self.RandomBtn, self.MasteryBox = rnd, mast

	-- BOTTOM: buttons
	local function btn(label, x, color, icon)
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.935), Size = UDim2.fromScale(0.145, 0.068) }, stage)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		Kit.icon(b, icon, C.Paper, { Position = UDim2.fromScale(0.07, 0.22), Size = UDim2.fromScale(0.2, 0.56) })
		Kit.text(b, { Text = label, Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.62, 0.5) })
		return b
	end
	btn("BACK", 0.448, C.Coal, "Back").Activated:Connect(function()
		self:Back()
	end)
	btn("CONFIRM", 0.602, C.Red, "Fight").Activated:Connect(function()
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
		for _, o in ipairs(self.Beam) do
			o.BackgroundColor3 = accent
		end
		for _, o in ipairs(self.Corners) do
			o.BackgroundColor3 = accent
		end
		self.BigName.Text = r and r.Name or "???"
		self:ShowMastery(r)
		-- info panel
		self.Name.Text = r and r.Name or "???"
		self.Name.TextColor3 = accent
		self.TitleText.Text = r and r.Title:upper() or "LOCKED"
		self.Style.Text = r and r.Style or "-"
		self.Bio.Text = r and r.Lore or "This fighter is still being drawn. They join in a roster update."
		self.Difficulty.Text = r and r.Difficulty:upper() or "-"
		self.Difficulty.TextColor3 = r and (r.Difficulty == "Hard" and C.Red or (r.Difficulty == "Easy" and C.Cyan or C.Gold)) or C.Dim
		for stat, pips in pairs(self.StatPips) do
			local v = r and r.Stats[stat] or 0
			for k, pip in ipairs(pips) do
				pip.BackgroundColor3 = k <= v and accent or C.Ink
			end
		end
		local ICONS = { Dash = "Dash", Wave = "Wave", Rise = "Rise" }
		for i, row in ipairs(self.AbilityRows) do
			row.Key.Text = Input.Label(row.Action)
			row.Kind = r and (i == 1 and r.Kit.S1 or (i == 2 and r.Kit.S2 or "Ult")) or nil
			row.Name.Text = r and (i == 1 and r.Kit.S1Name or (i == 2 and r.Kit.S2Name or r.Kit.Ult)) or "-"
			local pos, size = row.Icon.Position, row.Icon.Size
			row.Icon:Destroy()
			row.Icon = Kit.icon(row.Row, ICONS[row.Kind] or "Star", i == 3 and C.Gold or C.Cyan, { Name = "Icon", Position = pos, Size = size })
		end
		self.PreviewAt, self.PreviewSlot = os.clock(), 0
		-- the old fighter slides out as a ghost, the new one slides in
		local had = self.Fighter.Label.Visible
		if had and not instant then
			FighterArt.Set(self.Ghost, self.Fighter.Fighter)
			self.Ghost.Label.Visible = true
			Kit.anim(0.14, function(t)
				FighterArt.MoveTo(self.Ghost, UDim2.fromScale(0.5 - 0.25 * t, 0.92))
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
					FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5 + 0.25 * (1 - t), 0.92))
					self.Fighter.Label.ImageTransparency = 1 - t
				end)
			else
				FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, 0.92))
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
				self.NameClip.Size = UDim2.fromScale(0.86 * t, 0.09)
				self.TitleText.Position = UDim2.fromScale(0.07 + 0.04 * (1 - t), 0.155)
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
			-- the hovered tile is lifted above its neighbours; its face and stripe are lifted with it (they were
			-- left under the tile, which hid the face of the fighter you were pointing at)
			t.Tile.ZIndex = on and 3 or 1
			if t.Accent then
				t.Accent.ZIndex = on and 5 or 2
			end
			if t.Face then
				t.Face.Label.ZIndex = on and 4 or 2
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

	-- the showcase fighter shows an ability: the row lights up and the fighter plays the move's animation
	local PREVIEW = { Dash = { "dodge", "attack" }, Wave = { "attack" }, Rise = { "jump", "attack", "land" }, Ult = { "victory", "attack" } }
	function self:Preview(i)
		local row = self.AbilityRows[i]
		if not row or not row.Kind or self.Locked then
			return
		end
		self.PreviewSlot, self.PreviewAt = i, os.clock()
		for k, rw in ipairs(self.AbilityRows) do
			rw.Row.BackgroundTransparency = k == i and 0.35 or 1
		end
		FighterArt.Play(self.Fighter, table.unpack(PREVIEW[row.Kind]))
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
			t.Flash.BackgroundTransparency = Kit.flash(0.1) + (1 - Kit.flash(0.1)) * k
		end)
		FighterArt.Play(self.Fighter, "victory") -- the winning pose
		Kit.anim(0.45, function(k) -- the intro hop
			FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, 0.92 - 0.08 * math.sin(k * math.pi)))
		end)
		self.Ready.Text = self.Opponent and "CHALLENGER SET!" or "READY!"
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

	function self:ShowMastery(r)
		local data = require(script.Parent:WaitForChild("ProgressScreen")).Data -- the saved progress, once it arrives
		local xp = r and data and data.Mastery and data.Mastery[r.Name] or 0
		local lv, into, need = Progression.MasteryOf(xp)
		self.MasteryHead.Text = r and (r.Name .. " MASTERY") or "MASTERY"
		self.MasteryLevel.Text = "LV " .. lv
		self.MasteryXp.Text = need > 0 and (into .. " / " .. need .. " XP") or "MAX"
		self.MasteryFill.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
		self.MasteryFill.BackgroundColor3 = r and r.Accent or C.Dim
		local M = DuelConfig.Progression.Mastery
		local nextReward
		for l = lv + 1, M.Max do
			if M.Coins[l] then
				nextReward = "LV " .. l .. ": +" .. M.Coins[l] .. " COINS"
				break
			end
		end
		if not nextReward and lv < M.Max then
			nextReward = "LV " .. M.Max .. ": MASTER TITLE"
		end
		self.MasteryNext.Text = not r and "" or (nextReward and ("NEXT  " .. nextReward) or "FULLY MASTERED")
	end

	-- RANDOM: a random drawn fighter (never the locked slots), then the normal confirm
	function self:Random()
		if router.Current ~= "Select" or self.Locked then
			return
		end
		self:SetCursor(math.random(1, #Roster))
		self:Confirm()
	end

	function self:Back()
		if self.Locked then
			return
		end
		UISound.Play("Back")
		if self.Intent == "trainvs" or self.Intent == "cpuvs" then
			router.Go("Select", self.Intent:sub(1, -3)) -- back to picking your own fighter
		else
			router.Go("Main")
		end
	end

	function self:OnShow(intent)
		self.Intent = intent or "choose"
		self.Title.Text = self.Intent == "choose" and "CHARACTERS" or "SELECT YOUR FIGHTER"
		local lvl = string.upper(router.CpuLevel or "Normal")
		self.Mode.Text = ({ fight = "MODE: ONLINE DUEL", train = "TRAINING: PICK YOUR FIGHTER", choose = "CHOOSE YOUR MAIN",
			cpu = (router.Rules == "Knockout" and "KNOCKOUT " or "VS CPU ") .. lvl .. ": PICK YOUR FIGHTER", arcade = "ARCADE: PICK YOUR FIGHTER",
			trainvs = "TRAINING: PICK YOUR OPPONENT (CPU " .. lvl .. ")", cpuvs = (router.Rules == "Knockout" and "KNOCKOUT" or "VS CPU") .. ": PICK YOUR OPPONENT (" .. lvl .. ")" })[self.Intent] or ""
		self.Opponent = self.Intent == "trainvs" or self.Intent == "cpuvs"
		self.Locked = false
		self.Ready.Visible = false
		self.Shown = false
		-- picking the opponent: start on the fighter after yours (the last one you fought, if any)
		local start = router.Chosen
		if self.Opponent then
			start = router.Opponent or (router.Chosen % #Roster + 1)
		end
		self:SetCursor(start, true)
		self.Enter = true -- the entrance plays from the next frame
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
		elseif k == K.R or k == K.ButtonY then
			self:Random()
		end
	end

	-- ENTRANCE: the info panel slides in from the right, the random button and mastery from the left,
	-- and the roster tiles pop up in a diagonal wave
	local function ease(t)
		t = math.clamp(t, 0, 1)
		return 1 - (1 - t) ^ 3
	end
	function self:Step(now)
		if self.Enter then
			self.Enter = false
			self.T0 = Kit.ReduceMotion and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		if e < 1 then
			local ti = ease(e / 0.4)
			self.Info.Position = UDim2.fromScale(0.7 + 0.32 * (1 - ti), 0.12)
			local tl = ease((e - 0.08) / 0.4)
			self.RandomBtn.Position = UDim2.fromScale(0.035 - 0.36 * (1 - tl), 0.45)
			self.MasteryBox.Position = UDim2.fromScale(0.035 - 0.36 * (1 - ease((e - 0.14) / 0.4)), 0.53)
			for i, t in ipairs(self.Tiles) do
				local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
				local k = ease((e - (c + r) * 0.03) / 0.22)
				t.Scale.Scale = (i == self.Cursor and 1.1 or 1) * (0.4 + 0.6 * k)
			end
		end
		self.Aura:Step(now)
		-- every few seconds the next ability is previewed
		if not self.Locked and os.clock() - (self.PreviewAt or 0) > 2.6 then
			self:Preview((self.PreviewSlot or 0) % 3 + 1)
			self.PreviewAt = os.clock()
		end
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
	COMBAT HUD  (StarterPlayerScripts.Duels.CombatHud)   the match HUD
	Across the top, mirrored for the two players: a large portrait at the far edge, facing the centre (it
	reacts to damage: steady > strained > hurt > critical, a flash and shudder on heavy hits), the fighter's
	name, a long health bar running to the centre (the bar drops first; a pale chunk behind it catches up a
	moment later; it heats up and pulses when the fighter is close to defeat), the ULTIMATE meter beneath it
	(fills smoothly, glows "READY" when full), and the two ability slots with their keys and cooldowns.
	In the centre: the round timer, round pips for both players and a pause button.
	Combo counters pop up on the attacker's side (hits + total damage, milestone callouts) and fade after.
	Every key shown comes from the player's own bindings (Input.Label).
	Match data (timer, rounds) comes from our match instance's attributes (MatchLink) the server's match controller sets:
	  DuelRoundEnd (server time the round ends, 0 = no clock), DuelRound, DuelWins1, DuelWins2, DuelRoundsToWin.
	Portrait art: DuelConfig.Art.Portraits (tools/duel_portraits.py: four faces per fighter, from the fighter's
	own idle and hurt drawings, with sweat, scratches, bruises and a bleeding cut painted on as it gets worse)
	when uploaded; until then the detailed showcase bust, with the damage shown by tint, marks and motion.

	CombatHud.Build(hud)   once, into the in-game ScreenGui
	CombatHud.Step(now, dt)   every frame
	CombatHud.OnPause(fn)   the pause button
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local Input = require(script.Parent:WaitForChild("Input"))

local CombatHud = {}
local C = DuelConfig.Ui
local CB = DuelConfig.Combat
local sides = {}
local ko, tag, timer, pips, pauseFn
local STATES = { "STEADY", "STRAINED", "HURT", "CRITICAL" }
local MILESTONES = { [5] = "NICE!", [10] = "GREAT!", [15] = "AMAZING!", [20] = "UNSTOPPABLE!" }

local keysFighter, refreshKeys -- the controls line names our own fighter's moves

-- the controls line; with a fighter, its abilities and ultimate by name ("U GALE RUSH")
function CombatHud.KeysText(fighterId)
	local L = Input.Label
	local f = fighterId and DuelConfig.Roster[fighterId]
	local kit = f and f.Kit
	local abilities = kit and string.format("%s %s   %s %s   %s ULT: %s", L("Ability1"), kit.S1Name, L("Ability2"), kit.S2Name, L("Ultimate"), kit.Ult)
		or string.format("%s %s ABILITIES   %s ULT", L("Ability1"), L("Ability2"), L("Ultimate"))
	return string.format("%s %s MOVE   %s JUMP   %s LIGHT   %s HEAVY   %s BLOCK   %s DASH   %s   %s STANCE",
		L("Left"), L("Right"), L("Jump"), L("Light"), L("Heavy"), L("Block"), L("Dodge"), abilities, L("Stance"))
end

local function bodyIn(slot)
	return MatchLink.Fighter(slot) -- only bodies in our own match instance
end
CombatHud.BodyIn = bodyIn

local function stateOf(k)
	if k > 0.6 then
		return 1
	elseif k > 0.35 then
		return 2
	elseif k > 0.15 then
		return 3
	end
	return 4
end
CombatHud.StateOf = stateOf

-- a hard pixel frame: dark outer edge, coloured inner line
local function pixelBox(parent, props, inner)
	local f = Kit.make("Frame", props, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, f)
	local line = Kit.make("UIStroke", { Name = "Inner", Color = inner or C.Paper, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Kit.make("Frame", { Name = "InnerBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4) }, f))
	return f, line
end

-- shrine fittings: lacquer red and old gold, like the gates and lanterns on the stages
local LACQUER, LACQUER_DARK, BRASS, WOOD = Color3.fromRGB(176, 40, 46), Color3.fromRGB(70, 14, 24), Color3.fromRGB(222, 182, 92), Color3.fromRGB(34, 20, 18)
CombatHud.Lacquer, CombatHud.Brass = LACQUER, BRASS

-- gold studs on the four corners of a framed box (outside its clip, so they sit on the frame)
local function studs(f, size)
	local holder = Kit.make("Frame", { Name = "Studs", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8 }, f.Parent)
	holder.AnchorPoint, holder.Position, holder.Size = f.AnchorPoint, f.Position, f.Size
	for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local st = Kit.make("Frame", { Name = "Stud" .. i, BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(size, size), ZIndex = 8 }, holder)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 1 }, st)
		Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.fromRGB(255, 244, 200), Size = UDim2.fromOffset(math.max(1, size // 3), math.max(1, size // 3)), ZIndex = 8 }, st)
	end
	return holder
end

local function buildSide(top, slot)
	local right = slot == 2
	local ax = right and 1 or 0
	local s = { Slot = slot, Right = right, Shown = 1, Trail = 1, Meter = 0, State = 1, Fighter = nil, HitSeen = 0, ComboShown = 0, Ready = false }
	-- portrait (square, far edge)
	local port, portLine = pixelBox(top, {
		Name = "Portrait" .. slot,
		BackgroundColor3 = C.Navy,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 or 0, 0),
		Size = UDim2.fromScale(0.1, 1),
		ClipsDescendants = true,
	})
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, port)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(64, 40, 70), Color3.fromRGB(18, 12, 26)) }, port)
	-- a lacquered mat behind the portrait, peeking out as a red border
	local mat = Kit.make("Frame", { Name = "PortMat", BackgroundColor3 = LACQUER, AnchorPoint = port.AnchorPoint, Position = UDim2.new(port.Position.X.Scale, right and 4 or -4, 0, -4), Size = UDim2.new(0.1, 8, 1, 8), ZIndex = 0 }, top)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, mat)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, mat)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(LACQUER, LACQUER_DARK) }, mat)
	s.PortMat = mat
	s.Port, s.PortLine = port, portLine
	s.PortScale = Kit.make("UIScale", { Scale = 1 }, port)
	-- damage overlays: marks (strained+), red wash (hurt+), pulse (critical)
	s.Wash = Kit.make("Frame", { Name = "Wash", BackgroundColor3 = C.Red, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, port)
	s.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, port)
	s.Marks = {}
	local marks = { { 0.22, 0.3 }, { 0.7, 0.42 }, { 0.35, 0.68 }, { 0.62, 0.2 } }
	for i, pos in ipairs(marks) do
		local mk = Kit.make("Frame", { Name = "Mark" .. i, BackgroundTransparency = 1, Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(0.14, 0.14), ZIndex = 4, Visible = false }, port)
		-- a short diagonal scratch, three pixels
		for j = 0, 2 do
			Kit.make("Frame", { BackgroundColor3 = Color3.fromRGB(150, 20, 30), Position = UDim2.fromScale(j / 3, j / 3), Size = UDim2.fromScale(0.34, 0.34), ZIndex = 4 }, mk)
		end
		s.Marks[i] = mk
	end
	-- a CPU opponent is always labelled CPU (a badge on its portrait)
	s.CpuTag = Kit.text(port, { Name = "CpuTag", Text = "CPU", Visible = false, TextColor3 = C.Paper, BackgroundColor3 = C.Plum, BackgroundTransparency = 0, ZIndex = 7, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 0.04 or 0.96, 0.04), Size = UDim2.fromScale(0.42, 0.16) })
	s.StateTag = Kit.text(port, { Name = "State", Text = "", TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.9, 0.13), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- name plate under the bar area
	local barX = 0.105
	s.Name = Kit.text(top, {
		Name = "FighterName" .. slot,
		Text = "",
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.64),
		Size = UDim2.fromScale(0.09, 0.17),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	-- stance badge beside the name: [A] / [B] and the stance's name; flashes the fighter's accent on a switch
	s.Stance = Kit.text(top, {
		Name = "Stance" .. slot,
		Text = "",
		TextColor3 = C.Paper,
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX - 0.095 or barX + 0.095, 0.66),
		Size = UDim2.fromScale(0.125, 0.13), -- (ends before the ability icons at barX + 0.228)
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	s.StanceSeen = 0
	-- defence callouts (PARRY! / GUARD BREAK! / THROW! / ESCAPED! / BURST!), under the stance badge
	s.Call = Kit.text(top, {
		Name = "Call" .. slot,
		Text = "",
		TextColor3 = C.Gold,
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX - 0.21 or barX + 0.21, 0.82),
		Size = UDim2.fromScale(0.2, 0.16),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
		TextTransparency = 1,
	})
	s.CallSeen, s.CallAt = {}, -math.huge
	-- health bar: runs from the portrait to the centre
	local bar, barLine = pixelBox(top, {
		Name = "Bar" .. slot,
		BackgroundColor3 = C.Ink,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.08),
		Size = UDim2.fromScale(0.335, 0.3),
		ClipsDescendants = true,
	})
	s.Bar, s.BarLine = bar, barLine
	bar.BackgroundColor3 = WOOD
	-- a lacquered rail the bar is set into, with brass end caps (the inner end is a little tab)
	local rail = Kit.make("Frame", { Name = "Rail", BackgroundColor3 = LACQUER, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(right and 1 - barX or barX, right and 7 or -7, 0.23, 0), Size = UDim2.new(0.335, 14, 0.3, 12), ZIndex = 0 }, top)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, rail)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(232, 92, 70)), ColorSequenceKeypoint.new(0.35, LACQUER), ColorSequenceKeypoint.new(1, LACQUER_DARK) }) }, rail)
	for e = 0, 1 do
		local cap = Kit.make("Frame", { Name = "Cap" .. (e + 1), BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(e, 0.5), Size = UDim2.new(0, 9, 1, 8), ZIndex = 2 }, rail)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, cap)
		Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.fromRGB(255, 244, 200), Size = UDim2.new(0, 2, 1, 0), ZIndex = 2 }, cap)
	end
	s.Rail = rail
	local anchor = Vector2.new(ax, 0) -- bars empty from the centre back towards the portrait
	local pos = UDim2.fromScale(right and 1 or 0, 0)
	s.Drain = Kit.make("Frame", { Name = "Drain", BackgroundColor3 = Color3.fromRGB(255, 236, 200), AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	s.Fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	s.FillGrad = Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 180, 170)) }, s.Fill)
	Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, 0.12), Size = UDim2.fromScale(1, 0.14) }, s.Fill)
	-- a dark ink seam across the fill, like the beam lines on the gates
	Kit.make("Frame", { Name = "Seam", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }, bar)
	-- notches every 10 %
	for i = 1, 9 do
		Kit.make("Frame", { Name = "Notch", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.5, Position = UDim2.fromScale(i / 10, 0.7), Size = UDim2.new(0, 2, 0.3, 0), ZIndex = 3 }, bar)
	end
	-- KNOCKOUT: the bar's place shows damage percent (white > gold > red) and the lives left as lanterns
	local ko = Kit.make("Frame", { Name = "Ko" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0), Size = UDim2.fromScale(0.335, 0.42) }, top)
	s.Ko = ko
	s.KoPct = Kit.text(ko, { Name = "Percent", Text = "0%", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(right and 0 or 1, 0.5), Position = UDim2.fromScale(right and 0 or 1, 0.5), Size = UDim2.fromScale(0.45, 0.9), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.KoScale = Kit.make("UIScale", { Scale = 1 }, s.KoPct)
	s.Lanterns = {}
	for i = 1, DuelConfig.Knockout.Lives do
		local l = Kit.make("Frame", { Name = "Life" .. i, BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromScale(right and 1 - (i - 1) * 0.1 or (i - 1) * 0.1, 0.5), Size = UDim2.fromScale(0.07, 0.5) }, ko)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, l)
		Kit.make("Frame", { Name = "Glow", BackgroundColor3 = Color3.new(1, 1, 0.85), Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.4, 0.4) }, l)
		s.Lanterns[i] = l
	end
	s.KoShown = 0
	-- ultimate meter
	local meter, meterLine = pixelBox(top, {
		Name = "Meter" .. slot,
		BackgroundColor3 = C.Ink,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.43),
		Size = UDim2.fromScale(0.22, 0.15),
		ClipsDescendants = true,
	}, Color3.fromRGB(120, 84, 52))
	s.MeterBox, s.MeterLine = meter, meterLine
	meter.BackgroundColor3 = WOOD
	s.MeterStuds = studs(meter, 5)
	s.MeterFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(0, 1) }, meter)
	for i = 1, 3 do
		Kit.make("Frame", { Name = "Seg", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(i / 4, 0), Size = UDim2.new(0, 2, 1, 0), ZIndex = 3 }, meter)
	end
	s.MeterText = Kit.text(meter, { Name = "Label", Text = "", ZIndex = 4, Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.8), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- guard: a thin bar under the meter, shown only while it is not full
	local guard = Kit.make("Frame", { Name = "Guard" .. slot, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0.6), Size = UDim2.fromScale(0.22, 0.04), Visible = false }, top)
	s.Guard = guard
	s.GuardFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, guard)
	-- ability slots + ultimate key, beside the meter
	s.Slots = {}
	for i = 1, 3 do
		local x = barX + 0.228 + (i - 1) * 0.036
		local box = pixelBox(top, {
			Name = "Ability" .. i .. "_" .. slot,
			BackgroundColor3 = WOOD,
			AnchorPoint = Vector2.new(ax, 0),
			Position = UDim2.fromScale(right and 1 - x or x, 0.43),
			Size = UDim2.fromScale(0.03, 0.4),
		}, Color3.fromRGB(120, 84, 52))
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
		local cd = Kit.make("Frame", { Name = "Cooldown", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 4 }, box)
		local key = Kit.text(box, { Name = "Key", Text = "", ZIndex = 5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1.05, 1.08), Size = UDim2.fromScale(0.55, 0.35), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		s.Slots[i] = { Box = box, Cd = cd, Key = key, Icon = nil, Kind = nil }
	end
	-- combo counter (beside the attacker's side, under the HUD)
	s.Combo = Kit.make("Frame", { Name = "Combo" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 0.97 or 0.03, 1.35), Size = UDim2.fromScale(0.2, 1.1) }, top)
	s.ComboScale = Kit.make("UIScale", { Scale = 1 }, s.Combo)
	s.ComboHits = Kit.text(s.Combo, { Name = "Hits", Text = "", TextColor3 = C.Gold, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 0.5), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboDmg = Kit.text(s.Combo, { Name = "Damage", Text = "", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.52), Size = UDim2.fromScale(0.8, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboCall = Kit.text(s.Combo, { Name = "Callout", Text = "", TextColor3 = C.Cyan, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.76), Size = UDim2.fromScale(0.9, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	return s
end

function CombatHud.Build(hud)
	sides = {}
	-- the top strip keeps its shape on any screen: full width, height from the width
	local top = Kit.make("Frame", { Name = "Top", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromScale(0.97, 0.2) }, hud)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 9.5 }, top)
	-- a dark plate behind the strip that fades downward, so the HUD reads over bright scenery
	local plate = Kit.make("Frame", { Name = "Plate", ZIndex = 0, BackgroundColor3 = Color3.fromRGB(16, 8, 18), Position = UDim2.fromScale(-0.03, -0.15), Size = UDim2.fromScale(1.06, 1.45) }, top)
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }) }, plate)
	for slot = 1, 2 do
		sides[slot] = buildSide(top, slot)
	end
	-- centre: timer, round pips, pause
	-- the clock is a paper lantern: lacquer body, brass cap and base, ink ribs
	local clock = pixelBox(top, { Name = "Clock", BackgroundColor3 = LACQUER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.04), Size = UDim2.fromScale(0.07, 0.58) }, Color3.fromRGB(255, 150, 90))
	Kit.make("UIGradient", { Rotation = 0, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, LACQUER_DARK), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 70, 56)), ColorSequenceKeypoint.new(1, LACQUER_DARK) }) }, clock)
	for k, y in ipairs({ 0.33, 0.66 }) do
		Kit.make("Frame", { Name = "Rib" .. k, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 1), ZIndex = 1 }, clock)
	end
	for k, y in ipairs({ 0.04, 0.62 }) do
		local cap = Kit.make("Frame", { Name = k == 1 and "LanternCap" or "LanternBase", BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, k == 1 and 1 or 0), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(0.082, 0, 0, 6), ZIndex = 3 }, top)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, cap)
	end
	timer = Kit.text(clock, { Name = "Timer", Text = "--", TextColor3 = Color3.fromRGB(255, 240, 210), TextStrokeTransparency = 0, TextStrokeColor3 = LACQUER_DARK, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.6) })
	CombatHud.RoundText = Kit.text(clock, { Name = "Round", Text = "", TextColor3 = BRASS, TextStrokeTransparency = 0, TextStrokeColor3 = LACQUER_DARK, Position = UDim2.fromScale(0.08, 0.72), Size = UDim2.fromScale(0.84, 0.18) })
	pips = {}
	for slot = 1, 2 do
		pips[slot] = {}
		for i = 1, 2 do
			local x = slot == 1 and (0.5 - 0.045 - (i - 1) * 0.016) or (0.5 + 0.045 + (i - 1) * 0.016)
			local p = Kit.make("Frame", { Name = "Pip" .. slot .. "_" .. i, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.12), Size = UDim2.fromScale(0.012, 0.12) }, top)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, p)
			Kit.make("UIStroke", { Name = "Ring", Color = C.Dim, Thickness = 2 }, p)
			p.Rotation = 45 -- small lacquer diamonds, lit gold when a round is won
			pips[slot][i] = p
		end
	end
	local pause = Kit.make("TextButton", { Name = "Btn_PAUSE", Text = "", AutoButtonColor = true, BackgroundColor3 = WOOD, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.03, 0.3) }, top)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, pause)
	Kit.make("UIStroke", { Color = BRASS, Thickness = 2 }, pause)
	Kit.icon(pause, "Pause", Color3.fromRGB(255, 240, 210), { Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	pause.Activated:Connect(function()
		if pauseFn then
			pauseFn()
		end
	end)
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
		Text = "",
		Visible = false,
		TextColor3 = C.Cyan,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -30),
		Size = UDim2.new(0.7, 0, 0, 12),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	CombatHud.Keys = Kit.text(hud, {
		Name = "Keys",
		Text = "",
		TextColor3 = C.Paper,
		TextTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0.7, 0, 0, 12),
	})
	local function keys()
		local L = Input.Label
		CombatHud.Keys.Text = CombatHud.KeysText(keysFighter)
		for _, s in ipairs(sides) do
			s.Slots[1].Key.Text = L("Ability1")
			s.Slots[2].Key.Text = L("Ability2")
			s.Slots[3].Key.Text = L("Ultimate")
		end
	end
	refreshKeys = keys
	keys()
	Input.OnChanged(keys)
	tag.Text = "TRAINING   PAUSE FOR RESET, CPU MODE AND CPU LEVEL"
end

function CombatHud.OnPause(fn)
	pauseFn = fn
end

-- the damage-state faces (DuelConfig.Art.Portraits), once uploaded
local function portraitArt()
	local P = DuelConfig.Art.Portraits
	return P and (tonumber(P.Id) or 0) > 0 and P or nil
end
CombatHud.PortraitArt = portraitArt

local function showFace(s, state)
	local P = portraitArt()
	if not (P and s.Face) then
		return
	end
	local i = (s.Fighter or 1) - 1
	local col = (i % P.PerRow) * 4 + state - 1
	local off = Vector2.new(col * P.Cell, math.floor(i / P.PerRow) * P.Cell)
	if s.Right then -- facing the centre: drawn mirrored (a negative rect width)
		s.Face.ImageRectOffset = off + Vector2.new(P.Cell, 0)
		s.Face.ImageRectSize = Vector2.new(-P.Cell, P.Cell)
	else
		s.Face.ImageRectOffset = off
		s.Face.ImageRectSize = Vector2.new(P.Cell, P.Cell)
	end
	-- whole-number scale in the portrait box (art pixels all the same width)
	Kit.pixelPlace(s.Face, P.Cell, P.Cell, { Box = UDim2.fromScale(1, 1), Pos = UDim2.fromScale(0.5, 0.5), Anchor = Vector2.new(0.5, 0.5) })
	s.FaceState = state
end

local function setFighter(s, n)
	s.Fighter = n
	local P = portraitArt()
	if P then
		if not s.Face then
			s.Face = Kit.make("ImageLabel", { Name = "DrawnFace", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, Image = "rbxassetid://" .. tostring(P.Id), Size = UDim2.fromScale(1, 1), ZIndex = 2 }, s.Port)
		end
		s.Face.Visible = true
		s.Face.Image = "rbxassetid://" .. tostring(P.Id)
		showFace(s, s.State or 1)
		if s.Art then
			s.Art.Label.Visible = false
		end
	elseif s.Face then
		s.Face.Visible = false
	end
	if P then
		-- the drawn faces replace the bust
	elseif s.Art then
		FighterArt.Set(s.Art, n)
	else
		s.Art = FighterArt.Sprite(s.Port, n, { Name = "Face", ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, "bust", false)
	end
	if s.Art and not P then
		s.Art.Label.Visible = true
		s.Art.Flip = s.Right -- facing the centre
		s.Art.Still = false
	end
	local r = DuelConfig.Roster[n]
	local accent = r and r.Accent or C.Paper
	s.PortLine.Color = accent
	s.MeterFill.BackgroundColor3 = accent:Lerp(C.Cyan, 0.35)
	-- ability icons for this kit
	for i = 1, 3 do
		local kind = i == 3 and "Star" or Moves.Special(n, i)
		local sl = s.Slots[i]
		if sl.Kind ~= kind then
			if sl.Icon then
				sl.Icon:Destroy()
			end
			sl.Icon = Kit.icon(sl.Box, kind, i == 3 and C.Gold or accent, { Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7), ZIndex = 3 })
			for _, px in ipairs(sl.Icon:GetChildren()) do
				if px:IsA("GuiObject") then
					px.ZIndex = 3
				end
			end
			sl.Kind = kind
		end
	end
end

-- callouts by the attribute that marks the moment; when two land together the earlier one in the list wins
CombatHud.Calls = {
	{ "BurstAt", "BURST!" }, { "GuardBreakAt", "GUARD BREAK!" }, { "ParryAt", "PARRY!" }, { "CounterAt", "COUNTER!" },
	{ "PunishAt", "PUNISH!" }, { "ThrowAt", "THROW!" }, { "TechAt", "ESCAPED!" }, { "FirstHitAt", "FIRST HIT!" },
}
local CALLS = CombatHud.Calls

local function stepSide(s, m, now, dt, tnow)
	local n = m:GetAttribute("FighterId") or 1
	if s.Fighter ~= n then
		setFighter(s, n)
	end
	local r = DuelConfig.Roster[n]
	s.Name.Text = r and r.Name or "?"
	s.CpuTag.Visible = m:GetAttribute("Partner") == true
	s.Name.TextColor3 = r and r.Accent or C.Paper
	local max = m:GetAttribute("MaxHealth") or CB.MaxHealth
	local k = math.clamp((m:GetAttribute("Health") or max) / max, 0, 1)
	local isKo = MatchLink.Get("DuelRules") == "Knockout"
	s.Ko.Visible, s.Bar.Visible = isKo, not isKo
	if isKo then
		local pct = math.floor(m:GetAttribute("Percent") or 0)
		if pct ~= s.KoShown then
			if pct > s.KoShown then -- the number jumps when it grows
				Kit.anim(0.18, function(t)
					s.KoScale.Scale = 1 + 0.35 * (1 - t)
				end)
			end
			s.KoShown = pct
		end
		s.KoPct.Text = pct .. "%"
		s.KoPct.TextColor3 = Knockout.Heat(pct)
		local lives = MatchLink.Get("DuelLives" .. s.Slot, DuelConfig.Knockout.Lives)
		for i, l in ipairs(s.Lanterns) do
			l.BackgroundColor3 = i <= lives and C.Gold or C.Coal
			l.Glow.Visible = i <= lives
		end
		-- the portrait wears the damage the same way: hot = hurt
		k = math.clamp(1 - pct / 160, 0.05, 1)
	end
	-- the bar slides down quickly; the pale chunk waits, then catches up slowly
	if k < s.Shown then
		s.Shown = math.max(k, s.Shown - dt * 1.6)
		s.HurtAt = now
	else
		s.Shown = k
	end
	if s.Shown >= s.Trail then
		s.Trail = s.Shown
	elseif now - (s.HurtAt or 0) > 0.45 then
		s.Trail = math.max(s.Shown, s.Trail - dt * 0.5)
	end
	s.Fill.Size = UDim2.fromScale(s.Shown, 1)
	s.Drain.Size = UDim2.fromScale(s.Trail, 1)
	local hot = k > 0.5 and C.Gold or (k > 0.25 and Color3.fromRGB(240, 140, 50) or C.Red)
	if k <= 0.15 and k > 0 then -- close to defeat: a slow pulse
		hot = C.Red:Lerp(Color3.new(1, 0.85, 0.85), (math.sin(now * 7) + 1) * 0.25)
		s.BarLine.Color = C.Red:Lerp(C.Paper, (math.sin(now * 7) + 1) * 0.5)
	else
		s.BarLine.Color = BRASS
	end
	s.Fill.BackgroundColor3 = hot
	-- portrait condition
	local state = stateOf(k)
	if state ~= s.State then
		s.State = state
		s.StateTag.Text = state > 1 and STATES[state] or ""
		s.StateTag.TextColor3 = state >= 3 and C.Red or C.Gold
		-- (no size pop: a scaled portrait would draw its art pixels at uneven widths)
	end
	local drawn = portraitArt() ~= nil -- the faces have their damage drawn in: no overlay marks
	if drawn then
		showFace(s, state) -- every frame: also re-placed on whole pixels when the screen changes
	end
	for i, mk in ipairs(s.Marks) do
		mk.Visible = not drawn and state >= 2 and i <= (state == 2 and 1 or state == 3 and 3 or 4)
	end
	local tint = ({ Color3.new(1, 1, 1), Color3.fromRGB(245, 232, 226), Color3.fromRGB(235, 200, 196), Color3.fromRGB(225, 170, 170) })[state]
	if s.Art then
		s.Art.Label.ImageColor3 = tint
	end
	if drawn then -- the face shows it; only a light red pulse at the very end
		s.Wash.BackgroundTransparency = state == 4 and (0.82 + 0.12 * math.sin(now * 6)) or 1
	else
		s.Wash.BackgroundTransparency = state == 4 and (0.65 + 0.2 * math.sin(now * 6)) or (state == 3 and 0.85 or 1)
	end
	-- heavy hits: the portrait flashes and shudders
	local hitAt = m:GetAttribute("HitAt") or 0
	if hitAt > s.HitSeen then
		s.HitSeen = hitAt
		local heavy = (m:GetAttribute("LastDamage") or 0) >= 9
		s.Flash.BackgroundTransparency = Kit.flash(heavy and 0.2 or 0.6)
		s.ShakeUntil = now + (heavy and 0.3 or 0.12)
	end
	s.Flash.BackgroundTransparency = math.min(1, s.Flash.BackgroundTransparency + dt * 5)
	local shake = (s.ShakeUntil or 0) > now and (math.floor(now * 50) % 2 == 0 and 3 or -3) or 0
	s.Port.Position = UDim2.new(s.Right and 1 or 0, shake, 0, 0)
	-- meter
	local meter = math.clamp((m:GetAttribute("Meter") or 0) / CB.MeterMax, 0, 1)
	s.Meter += (meter - s.Meter) * math.min(1, dt * 8)
	s.MeterFill.Size = UDim2.fromScale(s.Meter, 1)
	local ready = meter >= 1
	if ready and not s.Ready then
		Kit.anim(0.4, function(t)
			s.MeterBox.Size = UDim2.fromScale(0.22 * (1 + 0.12 * (1 - t)), 0.15 * (1 + 0.5 * (1 - t)))
		end)
	end
	s.Ready = ready
	s.MeterText.Text = ready and "ULTIMATE READY" or ""
	s.MeterText.TextColor3 = C.Gold:Lerp(C.Paper, (math.sin(now * 8) + 1) / 2)
	s.MeterLine.Color = ready and C.Gold or Color3.fromRGB(120, 84, 52)
	-- stance
	local sd = DuelConfig.StanceOf(n)
	local stance = m:GetAttribute("Stance") or "A"
	s.Stance.Text = sd and string.format("[%s] %s", stance, sd[stance]) or ""
	local sAt = m:GetAttribute("StanceAt") or 0
	if sAt > s.StanceSeen then
		s.StanceSeen = sAt
		local r = DuelConfig.Roster[n]
		s.Stance.BackgroundColor3 = r and r.Accent or C.Cyan
		s.Stance.BackgroundTransparency = 0.1
	end
	s.Stance.BackgroundTransparency = math.min(1, s.Stance.BackgroundTransparency + dt * 4)
	s.Stance.TextColor3 = stance == "B" and C.Gold or C.Paper
	-- guard
	local gmax = CB.Guard.Max
	local gk = math.clamp((m:GetAttribute("Guard") or gmax) / gmax, 0, 1)
	s.Guard.Visible = gk < 1
	s.GuardFill.Size = UDim2.fromScale(gk, 1)
	s.GuardFill.BackgroundColor3 = gk < 0.3 and C.Red or C.Cyan
	-- defence callouts: the newest event wins
	local best, bestAt
	for _, c in ipairs(CALLS) do
		local attr = c[1]
		local at = m:GetAttribute(attr) or 0
		if at > (s.CallSeen[attr] or 0) then
			s.CallSeen[attr] = at
			if tnow - at < 1 and (not bestAt or at > bestAt + 0.001) then
				best, bestAt = c[2], at
			end
		end
	end
	if best then
		s.Call.Text = best
		s.CallAt = now
	end
	s.Call.TextTransparency = math.clamp((now - s.CallAt - 0.7) / 0.3, 0, 1)
	s.Call.TextStrokeTransparency = s.Call.TextTransparency
	-- abilities: the dark cover shrinks as the cooldown runs out
	for i = 1, 2 do
		local name = Moves.Special(n, i)
		local cdTotal = (Moves.Get(name) or {}).Cooldown or 1
		local left = math.max(0, (m:GetAttribute("Cd" .. i) or 0) - tnow)
		s.Slots[i].Cd.Size = UDim2.fromScale(1, math.clamp(left / cdTotal, 0, 1))
	end
	s.Slots[3].Cd.Size = UDim2.fromScale(1, 1 - meter)
	-- combo counter
	local combo = m:GetAttribute("Combo") or 0
	local comboAge = tnow - (m:GetAttribute("ComboAt") or -math.huge)
	if combo >= 2 and comboAge < 1.4 then
		s.Combo.Visible = true
		if combo ~= s.ComboShown then
			s.ComboShown = combo
			s.ComboHits.Text = combo .. " HITS"
			Kit.anim(0.18, function(t)
				s.ComboScale.Scale = 1.25 - 0.25 * t
			end)
			local call
			for at, txt in pairs(MILESTONES) do
				if combo >= at and (not call or at > call[1]) then
					call = { at, txt }
				end
			end
			s.ComboCall.Text = call and call[2] or ""
		end
		s.ComboDmg.Text = (m:GetAttribute("ComboDamage") or 0) .. " DMG"
		local fade = math.clamp((comboAge - 0.9) / 0.5, 0, 1)
		s.ComboHits.TextTransparency, s.ComboDmg.TextTransparency, s.ComboCall.TextTransparency = fade, fade, fade
		s.ComboHits.TextStrokeTransparency, s.ComboDmg.TextStrokeTransparency, s.ComboCall.TextStrokeTransparency = fade, fade, fade
		s.ComboCall.TextColor3 = C.Cyan:Lerp(C.Gold, (math.sin(now * 10) + 1) / 2)
	else
		s.Combo.Visible = false
		s.ComboShown = 0
	end
end

function CombatHud.Step(now, dt)
	dt = dt or 1 / 60
	local tnow = DuelConfig.Now()
	local lp = game:GetService("Players").LocalPlayer
	local mine = lp and bodyIn(lp:GetAttribute("Slot") or 0)
	local mineId = mine and mine:GetAttribute("FighterId") or nil
	if mineId ~= keysFighter then
		keysFighter = mineId
		if refreshKeys then
			refreshKeys()
		end
	end
	local anyKo, partner = false, false
	for slot, s in ipairs(sides) do
		local m = bodyIn(slot)
		for _, o in ipairs({ s.Port, s.Bar, s.MeterBox, s.Name, s.Stance, s.Slots[1].Box, s.Slots[2].Box, s.Slots[3].Box }) do
			o.Visible = m ~= nil
		end
		if m then
			stepSide(s, m, now, dt, tnow)
			if m:GetAttribute("Action") == "ko" then
				anyKo = true
			end
			if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
				partner = true
			end
		else
			s.Combo.Visible = false
		end
	end
	-- match clock and rounds (set by the server's match controller)
	if timer then
		local roundEnd = MatchLink.Get("DuelRoundEnd") or 0
		if roundEnd > 0 then
			local left = math.max(0, math.ceil(roundEnd - tnow))
			timer.Text = tostring(left)
			timer.TextColor3 = left <= 10 and C.Red:Lerp(C.Paper, (math.sin(now * 8) + 1) / 2) or C.Paper
		else
			timer.Text = partner and "--" or "--"
			timer.TextColor3 = C.Paper
		end
		local need = MatchLink.Get("DuelRoundsToWin") or 2
		for slot = 1, 2 do
			local wins = MatchLink.Get("DuelWins" .. slot) or 0
			for i, p in ipairs(pips[slot]) do
				p.Visible = i <= need
				p.BackgroundColor3 = i <= wins and C.Gold or C.Ink
				p.Ring.Color = i <= wins and C.Paper or C.Dim
			end
		end
		local round = MatchLink.Get("DuelRound") or 0
		CombatHud.RoundText.Text = (roundEnd > 0 and round > 0) and ("ROUND " .. round) or ""
	end
	if ko then
		ko.Visible = anyKo
		ko.Rotation = anyKo and math.sin(now * 20) * 2 or 0
		tag.Visible = partner
	end
end

return CombatHud
]==],
["DuelMusic"] = [==[--[[
	DUEL MUSIC  (StarterPlayerScripts.Duels.DuelMusic)   - MusicController
	Picks the track for what is on screen and crossfades to it:
	  Menu     every menu (main, select, settings, play, credits, waiting)
	  Battle   in the arena (training, the tutorial, a match's rounds), unless the stage has its own track
	           (Maps/<Id>.lua Music): then that one ("Map:<Id>")
	  Victory  the results screen of a match (plays once, then silence until the rematch)
	Under the battle track: the DANGER layer (a heartbeat, DuelConfig.Music.Danger) fades in while your own
	fighter is under DangerAt health. While anyone's ultimate plays, the music dips to Duck of its volume.
	The tracks are DuelConfig.Music ids (assets/duels/audio/music/*.ogg from tools/duel_audio.py). An id of 0
	is not uploaded yet: that track stays silent, and DuelMusic.Missing() lists it for the settings screen.
	DuelMusic.Step(screen, dt)   DuelMusic.Track (the wanted track's name)   DuelMusic.Volume (0..1)
	DuelMusic.Ducked, DuelMusic.Danger (bools, what the last Step decided)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local DuelMusic = { Track = nil, Volume = 0.5, Duck = 0.35, DangerAt = 0.25, Ducked = false, Danger = false }
local sounds = {}
local FADE = 1.2

local function idOf(name)
	local map = name:match("^Map:(.+)$")
	if map then
		return tonumber(Maps.Get(map).Music) or 0
	end
	return tonumber(DuelConfig.Music[name]) or 0
end

local function sound(name)
	local id = idOf(name)
	if id <= 0 then
		return nil
	end
	local s = sounds[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Music" .. name:gsub(":", "_")
		s.SoundId = "rbxassetid://" .. id
		s.Looped = name ~= "Victory"
		s.Volume = 0
		s.Parent = SoundService
		sounds[name] = s
	end
	return s
end

function DuelMusic.Missing()
	local out = {}
	for _, k in ipairs({ "Menu", "Battle", "Victory", "Danger" }) do
		if (tonumber(DuelConfig.Music[k]) or 0) <= 0 then
			table.insert(out, k)
		end
	end
	return out
end

-- which track belongs on screen now
function DuelMusic.Want(screen)
	if screen ~= "Game" then
		return "Menu"
	end
	if MatchLink.Get("DuelPhase") == "over" then
		return "Victory"
	end
	local map = MatchLink.Get("MapId")
	if map and (tonumber(Maps.Get(map).Music) or 0) > 0 then
		return "Map:" .. Maps.Get(map).Id
	end
	return "Battle"
end

-- an ultimate on screen? my own fighter in danger?
local function scene(screen)
	local duck, danger = false, false
	if screen ~= "Game" then
		return duck, danger
	end
	local me = Players.LocalPlayer and Players.LocalPlayer.Character
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Action") == "attack" and m:GetAttribute("Move") == "Ult" then
			duck = true
		end
		if m == me then
			local hp, max = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
			danger = hp > 0 and hp / max < DuelMusic.DangerAt
		end
	end
	return duck, danger and MatchLink.Get("DuelPhase") ~= "over"
end

function DuelMusic.Step(screen, dt)
	local want = DuelMusic.Want(screen)
	if want ~= DuelMusic.Track then
		DuelMusic.Track = want
		local s = sound(want)
		if s then
			s.TimePosition = 0
			s:Play()
		end
	end
	local duck, danger = scene(screen)
	DuelMusic.Ducked, DuelMusic.Danger = duck, danger
	local d = danger and sound("Danger")
	if d and not d.IsPlaying then
		d:Play()
	end
	local k = math.clamp((dt or 0) / FADE, 0, 1)
	for name, s in pairs(sounds) do
		local target = 0
		if name == DuelMusic.Track then
			target = DuelMusic.Volume * 0.6 * (duck and DuelMusic.Duck or 1)
		elseif name == "Danger" and danger then
			target = DuelMusic.Volume * 0.5
		end
		s.Volume += (target - s.Volume) * math.min(1, k * 4)
		if target == 0 and s.Volume < 0.01 and s.IsPlaying then
			s:Stop()
		end
	end
end

return DuelMusic
]==],
["EndingScreen"] = [==[--[[
	ENDING SCREEN  (StarterPlayerScripts.Duels.EndingScreen)   an ARCADE ending, over everything
	After an arcade clear the server sends Net "Progress" { Kind = "Ending", Fighter }: the fighter's ending
	(shared Endings) plays here, a line at a time (click / any key shows the next one at once), then CONTINUE.
	The PROFILE gallery opens the same screen for any ending already seen.
	Art: the fighter's select art behind the text until an ending still is drawn (ART_SPEC 3).
	EndingScreen.Build(playerGui)   EndingScreen.Show(name)   EndingScreen.Next()   EndingScreen.Close()
	EndingScreen.Open -> name | nil   EndingScreen.Shown -> how many lines are showing
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Endings = require(RS.Duels:WaitForChild("Endings"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local EndingScreen = { Open = nil, Shown = 0, LineTime = 2.2 }
local C = Kit.C
local gui, title, lines, cont, token = nil, nil, {}, nil, 0
local MAX = 4

function EndingScreen.Build(playerGui)
	gui = Kit.make("ScreenGui", { Name = "DuelEnding", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false }, playerGui)
	local veil = Kit.make("TextButton", { Name = "Veil", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.05, Size = UDim2.fromScale(1, 1) }, gui)
	veil.Activated:Connect(function()
		EndingScreen.Next()
	end)
	local stage = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	Kit.text(stage, { Name = "Head", Text = "ENDING", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.04) })
	title = Kit.text(stage, { Name = "Title", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.16), Size = UDim2.fromScale(0.8, 0.08) })
	for i = 1, MAX do
		lines[i] = Kit.text(stage, {
			Name = "Line" .. i,
			Text = "",
			TextWrapped = true,
			Position = UDim2.fromScale(0.14, 0.3 + (i - 1) * 0.13),
			Size = UDim2.fromScale(0.72, 0.1),
		})
	end
	cont = Kit.make("TextButton", { Name = "Btn_CONTINUE", Text = "", AutoButtonColor = true, Visible = false, BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromScale(0.22, 0.07) }, stage)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, cont)
	Kit.text(cont, { Name = "Label", Text = "CONTINUE", Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	cont.Activated:Connect(function()
		EndingScreen.Close()
	end)
end

local function showLines(n)
	local e = Endings[EndingScreen.Open]
	EndingScreen.Shown = math.min(n, #e.Lines)
	for i, l in ipairs(lines) do
		l.Text = i <= EndingScreen.Shown and e.Lines[i] or ""
	end
	cont.Visible = EndingScreen.Shown >= #e.Lines
end

function EndingScreen.Show(name)
	local e = Endings[name]
	if not (gui and e) then
		return false
	end
	EndingScreen.Open = name
	token += 1
	local my = token
	local r
	for _, row in ipairs(DuelConfig.Roster) do
		if row.Name == name then
			r = row
		end
	end
	title.Text = name .. ": " .. e.Title
	title.TextColor3 = r and r.Accent or C.Gold
	gui.Enabled = true
	showLines(1)
	UISound.Play("Confirm")
	-- the rest arrive on their own, a line every LineTime seconds (a click shows the next at once)
	task.spawn(function()
		while EndingScreen.Open == name and token == my and EndingScreen.Shown < #e.Lines do
			task.wait(EndingScreen.LineTime)
			if EndingScreen.Open == name and token == my then
				showLines(EndingScreen.Shown + 1)
			end
		end
	end)
	return true
end

function EndingScreen.Next()
	local e = EndingScreen.Open and Endings[EndingScreen.Open]
	if not e then
		return
	end
	if EndingScreen.Shown < #e.Lines then
		showLines(EndingScreen.Shown + 1)
	else
		EndingScreen.Close()
	end
end

function EndingScreen.Close()
	if EndingScreen.Open then
		UISound.Play("Back")
	end
	EndingScreen.Open = nil
	token += 1
	if gui then
		gui.Enabled = false
	end
end

return EndingScreen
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
	FighterArt.MoveTo(rec, udim2)     moves a picture (it is re-placed on whole pixels every frame)
	Every picture is drawn at a whole-number scale (the biggest that fits the Size it was given) with its
	corner on a whole screen pixel, so each art pixel is the same width: see Kit.pixelPlace.
]]
local RS = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("UIKit"))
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
	elseif kind == "face" then
		-- a little wider than the head and starting just above the hair, so the face sits in the middle of
		-- the tile instead of low in it
		w = math.floor(h.Size * 1.15)
		x = math.floor(h.X + h.Size / 2 - w / 2)
		y = h.Y + math.floor(h.Size * 0.02)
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
		local i = ch.Show.Start + (rec.Still and 0 or math.floor(math.max(now - rec.T0, 0) * S.Fps) % S.Frames)
		local base = Vector2.new((i % S.Cols) * S.W, math.floor(i / S.Cols) * S.H)
		if rec.Kind then
			local off, size = FighterArt.Crop(ch, rec.Kind, false, S.W, S.H, ch.Show.Head)
			if rec.Flip then -- a negative rect width draws the crop mirrored (P2's portrait faces the centre)
				rec.Label.ImageRectOffset = base + off + Vector2.new(size.X, 0)
				rec.Label.ImageRectSize = Vector2.new(-size.X, size.Y)
			else
				rec.Label.ImageRectOffset = base + off
				rec.Label.ImageRectSize = size
			end
			Kit.pixelPlace(rec.Label, size.X, size.Y, rec.Spec)
		else
			rec.Label.ImageRectOffset = base
			rec.Label.ImageRectSize = Vector2.new(S.W, S.H)
			Kit.pixelPlace(rec.Label, S.W, S.H, rec.Spec)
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
		Kit.pixelPlace(rec.Label, size.X, size.Y, rec.Spec)
	else
		rec.Label.ImageRectOffset = base
		rec.Label.ImageRectSize = Vector2.new(Sheet.FrameW, Sheet.FrameH)
		Kit.pixelPlace(rec.Label, Sheet.FrameW, Sheet.FrameH, rec.Spec)
	end
end

function FighterArt.Sprite(parent, n, props, kind, mirrored)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.ResampleMode = Enum.ResamplerMode.Pixelated -- nearest neighbour: crisp pixels at any size
	img.ScaleType = Enum.ScaleType.Stretch -- sized exactly (whole-number scale), never stretched
	img.Image = FighterArt.ImageOf(n)
	for k, v in pairs(props) do
		img[k] = v
	end
	-- where it goes: the Size given is the space it may fill; full-body art stands on its bottom centre,
	-- crops (faces, busts) sit in the middle of their space unless placed
	local spec = { Box = props.Size or UDim2.fromScale(1, 1), Pos = props.Position, Anchor = props.AnchorPoint }
	if not kind then
		spec.Anchor = Vector2.new(0.5, 1)
		spec.Pos = spec.Pos or UDim2.fromScale(0.5, 1)
	elseif not props.Position then
		spec.Pos, spec.Anchor = UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
		spec.Box = UDim2.fromScale(props.Size and props.Size.X.Scale or 1, props.Size and props.Size.Y.Scale or 1)
	end
	img.Parent = parent
	local rec = { Label = img, Fighter = n, Anim = "idle", Kind = kind, Mirrored = mirrored, T0 = os.clock() + n * 0.13, Spec = spec }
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

function FighterArt.MoveTo(rec, pos)
	rec.Spec.Pos = pos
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

	Old (v1) and new (v2, 128 px, ART_SPEC.md) art side by side: SpriteSet picks per fighter. A v2 fighter plays
	its own animation per move and per state (jump_start -> rise, dodge_forward / dodge_back, hurt_air ...),
	flips with a negative ImageRectSize.X, is drawn at Ratio pixels per arena pixel, and its per-frame events
	(hit step swing trail_on trail_off) go to FighterView.OnEvent(model, name) if set.

	local v = FighterView.new(model)
	v:Update(now, opponentX)   every frame; returns the current state name
	v:Destroy()
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Motion = require(RS.Duels:WaitForChild("Motion"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local SpriteSet = require(RS.Duels:WaitForChild("SpriteSet"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local DEPTH = 0.6 -- studs in front of the stage (so the sprite draws over the floor)

local FighterView = {}
FighterView.__index = FighterView
local P = DuelConfig.Pixel

local function animDef(ch, name)
	return ch.Anims[name] or ch.Anims.idle
end

local CB = DuelConfig.Combat
-- how long each timed action shows (held ones: block, ko, victory, last until the attribute changes)
local TIMED = {
	attack = 2, -- moves end by their own timing (Moves); this is only a safety net
	dodge = CB.Dodge.Time,
	hurt = 1.5, -- hit stun differs per move: the server clears it
	stance = DuelConfig.Stances.SwitchTime,
	throw = CB.Throw.Startup + CB.Throw.Tech + CB.Throw.Recovery,
	thrown = CB.Throw.Tech + 0.6,
	guardbreak = CB.Guard.BreakTime,
	burst = 0.4,
}
-- old (v1) art has none of the defence animations: the closest it has
local V1_ACT = { throw = "attack", thrown = "hurt", guardbreak = "hurt", burst = "dodge" }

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
	if a == "attack" then
		local mv = Moves.Get(m:GetAttribute("Move") or "")
		if mv and age > DuelConfig.MoveTime(mv) then
			return nil
		end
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
	self.Set = SpriteSet.For(model:GetAttribute("FighterId") or 1)
	local id = tonumber(DuelConfig.Art.Sheets[self.Char.Sheet]) or 0
	if id <= 0 and self.Set.V == 1 then
		warn("[Duels] DuelConfig.Art.Sheets[" .. self.Char.Sheet .. "] is 0: upload assets/duels/fighters_" .. self.Char.Sheet .. ".png and paste its id")
	end
	self.Face = model:GetAttribute("Face") or 1
	self.State = nil
	local bb = Instance.new("BillboardGui")
	bb.Name = "Sprite"
	local set = self.Set
	bb.Size = UDim2.new(set.FrameW * set.Pixel, 0, set.FrameH * set.Pixel, 0) -- studs: 1 sprite pixel = 1 art pixel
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
	img.ImageRectSize = Vector2.new(set.FrameW, set.FrameH)
	img.Image = set.Sheets[1]
	img.Parent = bb
	bb.Parent = self.Root
	self.Gui, self.Image = bb, img
	return self
end

-- v2 art: which of the fighter's own animations, and which frame, for what the body is doing now.
-- Fires the frame events it passes (FighterView.OnEvent).
function FighterView:FrameV2(act, age, st, grounded, now, pos, opponentX)
	local set, m = self.Set, self.Model
	local def, i, key, t
	if act then
		if act ~= "dodge" then
			self.Face = m:GetAttribute("Face") or self.Face
		end
	end
	local tnow = DuelConfig.Now()
	local stanceB = m:GetAttribute("Stance") == "B"
	if act == "attack" and Moves.Get(m:GetAttribute("Move") or "") then
		local move = m:GetAttribute("Move")
		def, i = SpriteSet.MoveFrame(set, move, age, m:GetAttribute("Stance"))
		key, t = "move:" .. move, age
	else
		local name
		if act == "block" then
			local since = tnow - (m:GetAttribute("BlockedAt") or -math.huge)
			local parried = tnow - (m:GetAttribute("ParryAt") or -math.huge)
			if parried >= 0 and parried < 0.25 then
				name, t = "parry", parried
			elseif since >= 0 and since < 0.25 and set.Anims.block_hit then
				name, t = "block_hit", since
			else
				name, t = "block_hold", age
			end
		elseif act == "dodge" then
			local dir = m:GetAttribute("ActionDir") or self.Face
			name, t = (dir == self.Face) and "dodge_forward" or "dodge_back", age
		elseif act == "hurt" then
			name, t = grounded and "hurt_light" or "hurt_air", age
		elseif act == "knockback" then
			name, t = "hurt_heavy", age
		elseif act == "defeat" then
			name, t = "knockdown", age -- ends lying down and holds
		elseif act == "stance" then
			name, t = "switch", age -- (ART_SPEC: one animation, A -> B; B -> A could play it reversed later)
		elseif act == "guardbreak" then
			name, t = "guard_break", age
		elseif act == "throw" then
			-- the grab whiffs unless it caught someone (ThrowAt is set when it does)
			local caught = (m:GetAttribute("ThrowAt") or -math.huge) >= (m:GetAttribute("ActionAt") or 0) - 0.05
			name, t = (caught or age < CB.Throw.Startup) and "throw" or "throw_whiff", age
		elseif act then
			name, t = act, age
		elseif grounded and m:GetAttribute("Crouch") then
			name, t = "crouch_idle", now - st.Since
		else
			self.Face = Motion.Facing(pos.X, self.Root.AssemblyLinearVelocity.X, opponentX, self.Face)
			local s = st.Name
			t = now - st.Since
			if s == "idle" then
				local hp, mx = m:GetAttribute("Health") or 1, m:GetAttribute("MaxHealth") or 1
				if hp / mx < 0.25 and set.Anims.idle_lowhp then
					name = "idle_lowhp"
				elseif (m:GetAttribute("Meter") or 0) >= CB.MeterMax and set.Anims.idle_charged then
					name = "idle_charged"
				else
					name = stanceB and "idleB" or "idleA"
				end
			elseif s == "walk" then
				name = stanceB and "walkB" or "walkA"
			elseif s == "walkback" then
				name = stanceB and "walkbackB" or "walkbackA"
			elseif s == "jump" then
				local js = SpriteSet.Def(set, "jump_start")
				local len = SpriteSet.Length(js)
				if t < len then
					name = "jump_start"
				else
					name, t = "rise", t - len
				end
			else
				name = s -- fall, land, run ...
			end
		end
		def = SpriteSet.Def(set, name)
		key = "anim:" .. name
		i = SpriteSet.Index(def, t)
	end
	-- frame events: those on frames started since last frame, in the same animation
	if FighterView.OnEvent and t then
		if self.EvKey == key and self.EvT and t > self.EvT then
			for _, e in ipairs(SpriteSet.Events(def, self.EvT, t)) do
				FighterView.OnEvent(m, e)
			end
		end
		self.EvKey, self.EvT = key, t
	end
	return def, i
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
	local def, f, v2def, v2i
	if self.Set.V == 2 then
		v2def, v2i = self:FrameV2(act, age, st, grounded, now, pos, opponentX)
	else
		if act then
			-- in an action: it points where the server says (a dodge keeps the way you faced)
			if act ~= "dodge" then
				self.Face = self.Model:GetAttribute("Face") or self.Face
			end
			local move = act == "attack" and Moves.Get(self.Model:GetAttribute("Move") or "")
			if move then
				def = animDef(self.Char, "attack")
				f = Moves.Frame(self.Char.Anims, self.Model:GetAttribute("Move"), age)
			elseif act == "stance" then
				def = animDef(self.Char, "land") -- old art has no stance switch: a quick dip and rise
				f = FighterView.FrameAt(def, age, false)
			else
				local a1 = V1_ACT[act] or act
				def = animDef(self.Char, a1)
				f = a1 == "attack" and FighterView.AttackFrame(def, age) or FighterView.FrameAt(def, age, false)
			end
		elseif grounded and self.Model:GetAttribute("Crouch") then
			def = animDef(self.Char, "land")
			f = def.Frames[1] -- the landing squat doubles as the crouch
		else
			self.Face = Motion.Facing(pos.X, vel.X, opponentX, self.Face)
			def = animDef(self.Char, st.Name)
			f = FighterView.FrameAt(def, now - st.Since, false)
		end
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
	-- HIT-STOP: on a clean hit both fighters hold their frame for a beat (heavier hits hold longer) and the
	-- one who was hit shudders; it sells the impact without slowing the game
	local stopAge = math.min(hitAge, tnow - (self.Model:GetAttribute("HitConfirmAt") or -math.huge))
	local stopLen = self.Model:GetAttribute("HitStop") or CB.HitStop
	local stopping = stopAge >= 0 and stopAge < stopLen and self.LastI ~= nil
	if self.Set.V == 2 then
		local key = v2i * 1000 + (self.Face < 0 and 1 or 0)
		if stopping and self.LastV2 then
			v2def, v2i = self.LastV2[1], self.LastV2[2]
		end
		self.LastV2 = { v2def, v2i }
		self.LastI = key
		local image, off, size = SpriteSet.Rect(self.Set, v2def, v2i, self.Face < 0)
		self.Image.Image = image
		self.Image.ImageRectOffset = off
		self.Image.ImageRectSize = size
	else
		local i = self.Char.Start + f - 1 + (self.Face < 0 and self.Char.Count or 0) -- mirrored copies follow the originals
		if stopping then
			i = self.LastI
		end
		self.LastI = i
		self.Image.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
	end
	-- place the frame so its foot row is on the feet, snapped to the art-pixel grid
	local set = self.Set
	local SP = set.Pixel -- the fighter's own pixel (v2: half an arena pixel)
	local feetOnFloor = grounded and DuelConfig.Arena.FloorY or feetY
	local cx = math.floor(pos.X / SP + 0.5) * SP
	local cy = math.floor(feetOnFloor / SP + 0.5) * SP + (set.FrameH / 2 - (set.FrameH - set.FootY)) * SP
	-- a one-pixel step bob while walking or running (every fighter, so a stiff walk cycle still reads as steps)
	if not act and st.Name == "walk" and grounded then
		local phase = math.floor((now - st.Since) * 12 * math.clamp(math.abs(vel.X) / DuelConfig.Move.WalkSpeed, 0.6, 1.8))
		cy += (phase % 4 == 1 or phase % 4 == 3) and P or 0 -- one ARENA pixel (two v2 pixels)
	end
	local shudder = (hitAge >= 0 and hitAge < stopLen * 1.5) and ((math.floor(hitAge * 60) % 2 == 0) and P or -P) or 0
	-- the billboard sits DEPTH in front of the stage, which would draw it a little bigger than the stage's
	-- pixels: shrink it and pull it toward the camera's axis by the same factor (k) so its art pixels are
	-- exactly the camera's whole-number size and land on the same screen grid as the arena
	local v = CameraRig.Last
	local k = 1
	if v then
		k = (v.Distance - (pos.Z + DEPTH)) / v.Distance
		cx = v.CenterX + (cx + shudder - v.CenterX) * k
		cy = v.CenterY + (cy - v.CenterY) * k
		shudder = 0
	end
	if self.K ~= k then
		self.K = k
		self.Gui.Size = UDim2.new(set.FrameW * SP * k, 0, set.FrameH * SP * k, 0)
	end
	self.Gui.StudsOffsetWorldSpace = Vector3.new(cx - pos.X + shudder, cy - pos.Y, DEPTH)
	self:Tag()
	return act or st.Name
end

-- who is who: "P1" / "P2" (or "CPU") under the feet in the player's colour. The words say it, so colour is
-- never the only cue; Settings > ACCESS > PLAYER COLOURS swaps to a colour-safe pair
function FighterView:Tag()
	local m = self.Model
	local slot = m:GetAttribute("Slot")
	if not slot then
		return
	end
	local tag = self.TagLabel
	if not tag then
		local set = self.Set
		tag = Kit.text(self.Gui, {
			Name = "Tag",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, math.min(set.FootY / set.FrameH + 0.01, 0.97)),
			Size = UDim2.fromScale(0.4, 0.07),
			TextStrokeTransparency = 0,
			TextStrokeColor3 = Color3.fromRGB(14, 13, 20),
		})
		self.TagLabel = tag
	end
	tag.Text = (m:GetAttribute("Partner") and "CPU") or ("P" .. slot)
	tag.TextColor3 = Kit.playerColor(slot)
end

function FighterView:Destroy()
	if self.Gui then
		self.Gui:Destroy()
	end
end

return FighterView
]==],
["Fx"] = [==[--[[
	FX  (StarterPlayerScripts.Duels.Fx)   the EffectsController + the ultimate CutsceneController
	Everything here only draws; it reads what the server already decided (attributes on the fighters):
	  HitAt changes      a burst of pixel sparks at the victim in the attacker's colour, a floating damage
	                     number (LastDamage) and a camera shake that grows with the damage
	  BlockedAt changes  a small blue spark and a clink of shake
	  Move = "Ult"       the ULTIMATE cinematic: letterbox bars close in, the screen dims, the fighter's face fills
	                     their side of the screen in a slanted panel of their colour (the HUD portrait art, huge),
	                     a strip across the top shows their eyes, the ultimate's name slams in on the other side,
	                     and their own pattern fills the screen
	                     (DuelConfig Kit.UltFx: Gust, Bolt, Palm, Leaf, Cleave, Scroll, Lantern, Glitch, Pierce,
	                     Bell, Gear, Dawn, Ink, Quake, Iai, Shadow, Cards); UltHitAt (the flurry connected)
	                     brings the white impact flash and the big shake, then it all fades back to the fight
	  landing / dashing  little dust puffs at the feet
	  workspace.DuelShots   each projectile gets a glowing pixel orb and a trail in its owner's colour
	Pixel squares are pooled and capped so effects stay cheap on low-end devices.

	Fx.Init(gui)   the ScreenGui the screen-space layers go in (the HUD)
	Fx.Step(now, dt, views) -> camera shake offset (Vector3); call every frame
	Fx.Spark(pos, color, count, speed)   Fx.Number(pos, text, color)   Fx.Shake(amount, time)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Fx = {}
local C = DuelConfig.Ui
local P = DuelConfig.Pixel
local MAX_BITS = 90
local anchor, layer, cut
local bits = {} -- world pixels: { Gui, Vel, Born, Life, Pos, Grav }
local seen = {} -- [model] = { Hit, Block, Ult }
local shake = { Amount = 0, Until = 0, Len = 0.2 }
local shotGuis = {}
local rng = Random.new()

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

-- a world-space billboard at a point (studs)
local function billboard(pos, w, h)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(w, 0, h, 0)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true
	bb.Adornee = getAnchor()
	bb.StudsOffsetWorldSpace = Vector3.new(pos.X, pos.Y, 1)
	bb.Parent = getAnchor()
	return bb
end

function Fx.Shake(amount, time)
	if amount > shake.Amount * math.clamp((shake.Until - os.clock()) / shake.Len, 0, 1) then
		shake.Amount, shake.Until, shake.Len = amount, os.clock() + time, time
	end
end

-- a burst of square pixels
function Fx.Spark(pos, color, count, speed)
	for _ = 1, count do
		if #bits >= MAX_BITS then
			local old = table.remove(bits, 1)
			old.Gui:Destroy()
		end
		local size = P * rng:NextInteger(2, 4)
		local bb = billboard(pos, size, size)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = rng:NextNumber() < 0.3 and Color3.new(1, 1, 1) or color
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = bb
		local a = rng:NextNumber(0, math.pi * 2)
		local sp = rng:NextNumber(0.4, 1) * (speed or 14)
		table.insert(bits, { Gui = bb, Frame = f, Pos = pos, Vel = Vector2.new(math.cos(a) * sp, math.sin(a) * sp + 4), Born = os.clock(), Life = rng:NextNumber(0.2, 0.42), Grav = 40 })
	end
end

function Fx.Dust(pos, dir)
	for _ = 1, 5 do
		local size = P * 3
		local bb = billboard(pos, size, size)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(200, 190, 175)
		f.BackgroundTransparency = 0.3
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = bb
		table.insert(bits, { Gui = bb, Frame = f, Pos = pos, Vel = Vector2.new((dir or rng:NextNumber(-1, 1)) * rng:NextNumber(2, 6), rng:NextNumber(0.5, 3)), Born = os.clock(), Life = 0.35, Grav = 0 })
	end
end

function Fx.Number(pos, text, color)
	local bb = billboard(pos, 3, 1.2)
	local t = Kit.text(bb, { Text = text, TextColor3 = color, Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	table.insert(bits, { Gui = bb, Frame = t, Text = true, Pos = pos, Vel = Vector2.new(rng:NextNumber(-1, 1), 5), Born = os.clock(), Life = 0.7, Grav = 6 })
end

-- ULTIMATE CUT-IN ---------------------------------------------------------------------------------------
-- patterns: each piece is a Frame; fn(piece, i, k, t) places it (k = piece index 0..1, t = seconds in)
local function piece(parent)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Parent = parent
	return f
end

local PATTERNS = {
	Gust = { 26, function(f, i, k, t, c1, c2, dir)
		local x = ((k * 7.3 + t * (1.6 + k)) % 1.4) - 0.2
		f.Position = UDim2.fromScale(dir > 0 and x or 1 - x, (k * 13.7) % 1)
		f.Size = UDim2.fromScale(0.12 + k * 0.2, 0.006 + (i % 3) * 0.003)
		f.BackgroundColor3 = i % 4 == 0 and c2 or c1
		f.BackgroundTransparency = 0.2 + (i % 3) * 0.2
	end },
	Bolt = { 30, function(f, i, k, t, c1, c2)
		local bolt = math.floor((i - 1) / 6)
		local seg = (i - 1) % 6
		local seed = math.floor(t * 12) + bolt * 31
		local x = 0.15 + bolt * 0.18 + math.sin(seed * 2.3 + seg) * 0.03
		f.Position = UDim2.fromScale(x, seg / 6 + 0.08)
		f.Size = UDim2.fromScale(0.008, 1 / 6 + 0.01)
		f.Rotation = math.sin(seed + seg * 1.7) * 30
		f.BackgroundColor3 = (seg + bolt) % 2 == 0 and c1 or c2
		f.BackgroundTransparency = (math.floor(t * 20 + bolt) % 3 == 0) and 0.8 or 0
	end },
	Palm = { 16, function(f, i, k, t, c1, c2)
		local g = (t * 1.5 + k) % 1
		f.Position = UDim2.fromScale(0.5 + math.sin(i * 2.1) * 0.25, 0.5 + math.cos(i * 1.3) * 0.2)
		f.Size = UDim2.fromScale(0.05 + g * 0.18, 0.09 + g * 0.3)
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.3 + g * 0.7
	end },
	Leaf = { 28, function(f, i, k, t, c1, c2)
		local a = k * math.pi * 2 + t * (2 + k)
		local r = 0.1 + ((k * 3.1 + t * 0.4) % 1) * 0.4
		f.Position = UDim2.fromScale(0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r * 0.9)
		f.Size = UDim2.fromScale(0.014, 0.024)
		f.Rotation = a * 57
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1
	end },
	Cleave = { 6, function(f, i, k, t, c1, c2)
		local g = math.clamp((t * 2.5 - k * 1.2) % 1.6, 0, 1)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(1.4 * g, 0.02 + (1 - g) * 0.03)
		f.Rotation = -35 + i * 14
		f.BackgroundColor3 = i % 2 == 0 and c2 or c1
		f.BackgroundTransparency = g
	end },
	Scroll = { 30, function(f, i, k, t, c1, c2)
		local col = (i - 1) % 10
		f.Position = UDim2.fromScale(0.05 + col * 0.1, ((k * 5.7 + t * (0.4 + (i % 4) * 0.12)) % 1.2) - 0.1)
		f.Size = UDim2.fromScale(0.02, 0.04)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.15
	end },
	Lantern = { 14, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.5, 0.55)
		f.Size = UDim2.fromScale(1.2, 0.014)
		f.Rotation = k * 180 + t * 25
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.45 + 0.3 * math.sin(t * 6 + i)
	end },
	Glitch = { 22, function(f, i, k, t, c1, c2)
		local s = math.floor(t * 15) + i * 7
		f.Position = UDim2.fromScale((math.sin(s * 3.7) + 1) / 2, (math.cos(s * 1.9) + 1) / 2)
		f.Size = UDim2.fromScale(0.05 + (s % 5) * 0.06, 0.01 + (s % 3) * 0.012)
		f.BackgroundColor3 = s % 2 == 0 and c1 or c2
		f.BackgroundTransparency = (s % 4 == 0) and 1 or 0.2
	end },
	Pierce = { 12, function(f, i, k, t, c1, c2, dir)
		local g = (t * 2.2 + k) % 1
		local x = dir > 0 and (-0.3 + g * 1.6) or (1.3 - g * 1.6)
		f.Position = UDim2.fromScale(x, 0.2 + k * 0.6)
		f.Size = UDim2.fromScale(0.5, 0.012)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1 + g * 0.6
	end },
	Bell = { 10, function(f, i, k, t, c1, c2)
		local g = (t * 1.2 + k) % 1
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(0.02 + g * 0.9, 0.04 + g * 1.6)
		f.BackgroundTransparency = 1
		local s = f:FindFirstChild("Ring") or Instance.new("UIStroke")
		s.Name = "Ring"
		s.Thickness = 4
		s.Color = i % 2 == 0 and c1 or c2
		s.Transparency = g
		s.Parent = f
	end },
	Gear = { 8, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.12 + ((i - 1) % 4) * 0.25, i <= 4 and 0.3 or 0.72)
		f.Size = UDim2.fromScale(0.07, 0.12)
		f.Rotation = t * (i % 2 == 0 and 180 or -180)
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.25
	end },
	Dawn = { 16, function(f, i, k, t, c1, c2)
		f.Position = UDim2.fromScale(0.5, 1)
		f.Size = UDim2.fromScale(0.02, 1.6 * math.clamp(t * 1.5, 0, 1))
		f.Rotation = -80 + k * 160
		f.BackgroundColor3 = i % 2 == 0 and c1 or c2
		f.BackgroundTransparency = 0.25
	end },
	Ink = { 14, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.4 - k * 0.5, 0, 1)
		f.Position = UDim2.fromScale((math.sin(i * 4.1) + 1) / 2, (math.cos(i * 2.7) + 1) / 2)
		f.Size = UDim2.fromScale(0.03 + g * 0.12, 0.05 + g * 0.2)
		f.BackgroundColor3 = i % 4 == 0 and c2 or c1
		f.BackgroundTransparency = 0.1
	end },
	Quake = { 12, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.8 - k * 0.6, 0, 1)
		f.AnchorPoint = Vector2.new(0.5, 1)
		f.Position = UDim2.fromScale(0.06 + k * 0.88, 1)
		f.Size = UDim2.fromScale(0.008, g * (0.3 + (i % 3) * 0.15))
		f.Rotation = math.sin(i * 3) * 18
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0
	end },
	Iai = { 3, function(f, i, k, t, c1, c2, dir)
		local g = math.clamp(t * 3 - (i - 1) * 0.3, 0, 1)
		f.Position = UDim2.fromScale(0.5, 0.5 + (i - 2) * 0.06)
		f.Size = UDim2.fromScale(g * 1.6, i == 2 and 0.014 or 0.005)
		f.Rotation = dir * -12
		f.BackgroundColor3 = i == 2 and c2 or c1
		f.BackgroundTransparency = 0
	end },
	Shadow = { 20, function(f, i, k, t, c1, c2)
		local g = math.clamp(t * 1.2, 0, 1)
		local side = (i - 1) % 4
		local off = (k * 2.7) % 1
		if side < 2 then
			f.Position = UDim2.fromScale(side == 0 and g * 0.25 or 1 - g * 0.25, off)
			f.Size = UDim2.fromScale(0.5, 0.08)
		else
			f.Position = UDim2.fromScale(off, side == 2 and g * 0.25 or 1 - g * 0.25)
			f.Size = UDim2.fromScale(0.08, 0.5)
		end
		f.BackgroundColor3 = i % 6 == 0 and c2 or c1
		f.BackgroundTransparency = 0.15
	end },
	Cards = { 24, function(f, i, k, t, c1, c2, dir)
		local x = ((k * 4.3 + t * 1.3) % 1.3) - 0.15
		f.Position = UDim2.fromScale(dir > 0 and x or 1 - x, 0.1 + ((k * 9.1) % 0.8))
		f.Size = UDim2.fromScale(0.04, 0.008)
		f.Rotation = t * 400 * (i % 2 == 0 and 1 or -1)
		f.BackgroundColor3 = i % 3 == 0 and c2 or c1
		f.BackgroundTransparency = 0
	end },
}
Fx.Patterns = PATTERNS

function Fx.Init(gui)
	layer = Kit.make("Frame", { Name = "Fx", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, gui)
	cut = {}
	cut.Dim = Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, layer)
	cut.Pattern = Kit.make("Frame", { Name = "Pattern", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 16, ClipsDescendants = true }, layer)
	cut.Top = Kit.make("Frame", { Name = "BarTop", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	cut.Bot = Kit.make("Frame", { Name = "BarBottom", BackgroundColor3 = Color3.new(0, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 18 }, layer)
	-- the ULTIMATE CUT-IN: the fighter's face, huge, fills their side of the screen in a slanted panel of their
	-- colour; a strip across the top shows a close-up of their eyes; the ultimate's name slams in on the other side
	cut.Band = Kit.make("Frame", { Name = "Band", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 17 }, layer)
	cut.Panel = Kit.make("Frame", { Name = "Panel", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Size = UDim2.fromScale(0.56, 1), ZIndex = 17, ClipsDescendants = true }, cut.Band)
	cut.Lines = {}
	for i = 1, 7 do -- speed lines behind the face
		cut.Lines[i] = Kit.make("Frame", { Name = "Line" .. i, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 17 }, cut.Panel)
	end
	cut.Face = Kit.make("ImageLabel", { Name = "Face", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, AnchorPoint = Vector2.new(0.5, 1), ZIndex = 18 }, cut.Panel)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, cut.Face)
	cut.FaceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), ZIndex = 18 }, cut.Panel) -- (no portrait art: the drawn face goes here)
	cut.Edge = Kit.make("Frame", { Name = "Edge", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.035, 1.5), ZIndex = 19 }, cut.Band)
	cut.Edge2 = Kit.make("Frame", { Name = "Edge2", BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.01, 1.5), ZIndex = 19 }, cut.Band)
	cut.Eyes = Kit.make("Frame", { Name = "Eyes", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1, 0.15), ZIndex = 20, ClipsDescendants = true }, cut.Band)
	Kit.make("UIStroke", { Name = "EyesEdge", Color = C.Paper, Thickness = 3 }, cut.Eyes)
	cut.EyesImg = Kit.make("ImageLabel", { Name = "EyesImg", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 20 }, cut.Eyes)
	cut.EyesAspect = Kit.make("UIAspectRatioConstraint", { AspectRatio = 4, DominantAxis = Enum.DominantAxis.Height }, cut.EyesImg)
	-- a slanted plate behind the words so the name reads over any stage
	cut.Plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -5, ZIndex = 20 }, cut.Band)
	cut.PlateBar = Kit.make("Frame", { Name = "Bar", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.06), ZIndex = 20 }, cut.Plate)
	cut.PlateTop = Kit.make("Frame", { Name = "Top", BorderSizePixel = 0, BackgroundColor3 = C.Paper, Size = UDim2.fromScale(1, 0.02), ZIndex = 20 }, cut.Plate)
	cut.Text = Kit.make("Frame", { Name = "Words", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.34), Rotation = -5, ZIndex = 21 }, cut.Band)
	cut.Who = Kit.text(cut.Text, { Name = "Who", Text = "", TextColor3 = C.Gold, ZIndex = 21, Size = UDim2.fromScale(1, 0.26), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Name = Kit.text(cut.Text, { Name = "UltName", Text = "", TextColor3 = C.Paper, ZIndex = 21, Position = UDim2.fromScale(0, 0.3), Size = UDim2.fromScale(1, 0.55), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	cut.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 19 }, layer)
	cut.Pieces = {}
	cut.Active = nil
end

-- the cut-in face from the portrait sheet (DuelConfig.Art.Portraits, the HUD's faces): the steady face,
-- turned towards the middle of the screen, and a strip of it around the eyes; nil until that art is uploaded
function Fx.CutInFace(n, side)
	local A = DuelConfig.Art.Portraits
	if not (A and (tonumber(A.Id) or 0) > 0) then
		return nil
	end
	local i = (n or 1) - 1
	local off = Vector2.new(((i % A.PerRow) * 4) * A.Cell, math.floor(i / A.PerRow) * A.Cell)
	local cell = A.Cell
	local top, rows = math.floor(cell * 0.46), math.floor(cell * 0.2) -- the eyes' rows (measured on the portrait sheet)
	local flip = side > 0 -- on the right: mirrored, so it looks into the screen
	return {
		Image = "rbxassetid://" .. tostring(A.Id),
		Offset = flip and off + Vector2.new(cell, 0) or off,
		Size = Vector2.new(flip and -cell or cell, cell),
		EyesOffset = (flip and off + Vector2.new(cell, 0) or off) + Vector2.new(0, top),
		EyesSize = Vector2.new(flip and -cell or cell, rows),
	}
end

-- start the cinematic for a fighter's ultimate
function Fx.Ultimate(model)
	if not cut then
		return
	end
	local n = model:GetAttribute("FighterId") or 1
	local r = DuelConfig.Roster[n] or DuelConfig.Roster[1]
	for _, p in ipairs(cut.Pieces) do
		p:Destroy()
	end
	cut.Pieces = {}
	local pat = PATTERNS[r.Kit.UltFx] or PATTERNS.Gust
	for i = 1, pat[1] do
		table.insert(cut.Pieces, piece(cut.Pattern))
	end
	for _, p in ipairs(cut.Pieces) do
		p.ZIndex = 16
	end
	-- which side of the screen is theirs: the side they stand on against the other fighter
	local side = (model:GetAttribute("Face") or 1) > 0 and -1 or 1
	local me = model:FindFirstChild("HumanoidRootPart")
	for _, other in ipairs(MatchLink.Fighters()) do
		local r2 = other ~= model and other:FindFirstChild("HumanoidRootPart")
		if me and r2 and math.abs(r2.Position.X - me.Position.X) > 0.05 then
			side = me.Position.X < r2.Position.X and -1 or 1
		end
	end
	local face = Fx.CutInFace(n, side)
	cut.Face.Visible = face ~= nil
	cut.Eyes.Visible = face ~= nil
	if face then
		cut.Face.Image, cut.Face.ImageRectOffset, cut.Face.ImageRectSize = face.Image, face.Offset, face.Size
		cut.EyesImg.Image, cut.EyesImg.ImageRectOffset, cut.EyesImg.ImageRectSize = face.Image, face.EyesOffset, face.EyesSize
		cut.EyesAspect.AspectRatio = math.abs(face.EyesSize.X) / face.EyesSize.Y
		if cut.Art then
			cut.Art.Label.Visible = false
		end
	else -- no portrait art uploaded: the drawn face, as big as it goes
		if cut.Art then
			cut.Art.Mirrored = side > 0
			FighterArt.Set(cut.Art, n)
			cut.Art.Label.Visible = true
		else
			cut.Art = FighterArt.Sprite(cut.FaceBox, n, { Name = "Bust", ZIndex = 18, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 1) }, "face", side > 0)
		end
	end
	local dark = r.Kit.UltColor:Lerp(C.Ink, 0.4)
	cut.Panel.BackgroundColor3 = dark
	for i, l in ipairs(cut.Lines) do
		l.BackgroundColor3 = i % 2 == 0 and r.Kit.UltColor or r.Kit.UltColor2
		l.BackgroundTransparency = 0.35 + (i % 3) * 0.15
	end
	cut.Edge.BackgroundColor3 = r.Kit.UltColor2
	cut.Edge2.BackgroundColor3 = C.Paper
	cut.PlateBar.BackgroundColor3 = r.Kit.UltColor2
	cut.Name.Text = r.Kit.Ult
	cut.Name.TextColor3 = r.Kit.UltColor2
	cut.Who.Text = r.Name
	cut.Active = { Model = model, T0 = os.clock(), Pat = pat, C1 = r.Kit.UltColor, C2 = r.Kit.UltColor2, Dir = model:GetAttribute("Face") or 1, Side = side, Impact = nil }
	Fx.Shake(0.15, 0.6)
end

local CUT_IN = 0.6 -- = the ultimate's startup: the cut-in plays while it winds up

-- the cut-in at t seconds on side (-1 left, 1 right): the panel slides in from its edge and back out, the face
-- pushes in slowly, the eye strip slides across, the name slams in on the other side
function Fx.LayoutCut(t, side)
	local inK = 1 - (1 - math.clamp(t / 0.14, 0, 1)) ^ 3
	local outK = math.clamp((t - CUT_IN) / 0.15, 0, 1)
	local k = inK * (1 - outK)
	local w = 0.56
	local x = side < 0 and (-w + w * k) or (1 - w * k) -- the panel's left edge
	cut.Panel.Position = UDim2.fromScale(x, 0)
	local edgeX = side < 0 and x + w or x
	cut.Edge.Position = UDim2.fromScale(edgeX, 0.5)
	cut.Edge2.Position = UDim2.fromScale(edgeX + side * 0.03, 0.5)
	cut.Edge.Rotation, cut.Edge2.Rotation = 12 * side, 12 * side
	local push = 1 + math.clamp(t / CUT_IN, 0, 1) * 0.06
	cut.Face.Size = UDim2.fromScale(1, 1.25 * push)
	cut.Face.Position = UDim2.fromScale(side < 0 and 0.46 or 0.54, 0.96) -- (its eyes land about 40 % down the screen)
	cut.FaceBox.Size = UDim2.fromScale(0.9 * push, 1.05 * push)
	cut.FaceBox.Position = UDim2.fromScale(0.5, 1.02)
	for i, l in ipairs(cut.Lines) do
		local g = ((t * (2.2 + i * 0.3) + i * 0.37) % 1)
		l.Position = UDim2.fromScale(side < 0 and (1.2 - g * 1.6) or (-0.2 + g * 1.6), 0.08 + (i - 1) * 0.14)
		l.Size = UDim2.fromScale(0.5 + (i % 3) * 0.2, 0.012 + (i % 2) * 0.01)
	end
	local e = math.clamp((t - 0.05) / 0.5, 0, 1)
	cut.Eyes.Size = UDim2.fromScale(1, 0.15 * math.clamp(t / 0.1, 0, 1) * (1 - outK))
	cut.EyesImg.Position = UDim2.fromScale(0.5 + side * (0.12 - e * 0.24), 0.5)
	local slam = math.clamp((t - 0.08) / 0.1, 0, 1)
	cut.Text.Position = UDim2.fromScale(side < 0 and 0.75 or 0.25, 0.62)
	cut.Text.Size = UDim2.fromScale(0.44 * (1.6 - 0.6 * slam), 0.34 * (1.6 - 0.6 * slam))
	local wipe = math.clamp((t - 0.06) / 0.08, 0, 1) * (1 - outK) -- the plate wipes across just before the words land
	cut.Plate.Position = UDim2.fromScale(side < 0 and 0.75 or 0.25, 0.62)
	cut.Plate.Size = UDim2.fromScale(0.54 * wipe, 0.3)
	cut.Plate.Visible = wipe > 0
	cut.Name.TextTransparency, cut.Who.TextTransparency = 1 - slam * (1 - outK), 1 - slam * (1 - outK)
	cut.Name.TextStrokeTransparency, cut.Who.TextStrokeTransparency = 1 - slam * (1 - outK), 1 - slam * (1 - outK)
end
local function stepCut(now)
	local a = cut and cut.Active
	if not a then
		return
	end
	local t = now - a.T0
	local hitAt = a.Model.Parent and a.Model:GetAttribute("UltHitAt")
	if hitAt and not a.Impact and hitAt >= (a.Model:GetAttribute("ActionAt") or 0) - 0.05 then
		a.Impact = now
		cut.Flash.BackgroundTransparency = Kit.flash(0) -- (REDUCE FLASHES: a soft one)
		Fx.Shake(0.5, 0.5)
	end
	local total = a.Impact and (a.Impact - a.T0 + 1.4) or (CUT_IN + 1.1)
	if t > total or not a.Model.Parent then
		cut.Active = nil
		cut.Band.Visible = false
		cut.Top.Size, cut.Bot.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
		cut.Dim.BackgroundTransparency = 1
		cut.Flash.BackgroundTransparency = 1
		for _, p in ipairs(cut.Pieces) do
			p.Visible = false
		end
		return
	end
	local into = math.clamp(t / 0.15, 0, 1)
	local out = math.clamp((total - t) / 0.3, 0, 1)
	local k = math.min(into, out)
	cut.Top.Size = UDim2.fromScale(1, 0.11 * k)
	cut.Bot.Size = UDim2.fromScale(1, 0.11 * k)
	cut.Dim.BackgroundTransparency = 1 - 0.55 * k
	-- the cut-in band: in during the wind-up, gone when the flurry starts
	local band = t < CUT_IN + 0.15
	cut.Band.Visible = band
	if band then
		Fx.LayoutCut(t, a.Side)
	end
	for i, p in ipairs(cut.Pieces) do
		p.Visible = true
		a.Pat[2](p, i, (i - 1) / #cut.Pieces, t, a.C1, a.C2, a.Dir)
		if out < 1 then
			p.BackgroundTransparency = 1 - (1 - p.BackgroundTransparency) * out
		end
	end
	cut.Flash.BackgroundTransparency = math.min(1, cut.Flash.BackgroundTransparency + 0.06)
end

local function rootPos(model)
	local r = model:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

-- defence moments (attribute on the fighter it happened to / by): sound, spark colour, spark size
Fx.Events = {
	{ "ParryAt", "Parry", Color3.fromRGB(255, 255, 255), 10 },
	{ "GuardBreakAt", "GuardBreak", Color3.fromRGB(214, 52, 64), 14 },
	{ "ThrowAt", "Throw", Color3.fromRGB(246, 196, 72), 8 },
	{ "TechAt", "Tech", Color3.fromRGB(92, 232, 246), 8 },
	{ "BurstAt", "Burst", Color3.fromRGB(246, 196, 72), 18 },
}
-- repeated hits never sound the same twice: a small random pitch, a touch higher as a combo grows
local pitchRng = Random.new()
function Fx.HitPitch(combo)
	return pitchRng:NextNumber(0.94, 1.06) * (1 + math.min(combo or 0, 10) * 0.012)
end

function Fx.Step(now, dt, views)
	dt = math.min(dt or 1 / 60, 0.1)
	-- watch the fighters
	for model in pairs(views or {}) do
		local s = seen[model]
		if not s then
			s = { Hit = model:GetAttribute("HitAt") or 0, Block = model:GetAttribute("BlockedAt") or 0, Ult = 0, Ground = true, Ev = {} }
			for _, e in ipairs(Fx.Events) do
				s.Ev[e[1]] = model:GetAttribute(e[1]) or 0
			end
			seen[model] = s
		end
		local pos = rootPos(model)
		if pos then
			local hit = model:GetAttribute("HitAt") or 0
			local blocked = model:GetAttribute("BlockedAt") or 0
			local dmg = model:GetAttribute("LastDamage") or 0
			if blocked > s.Block then
				s.Block = blocked
				Fx.Spark(pos + Vector3.new(0, 0.4, 0), C.Cyan, 6, 9)
				Fx.Shake(0.04, 0.08)
				UISound.Play("Block")
			end
			if hit > s.Hit then
				s.Hit = hit
				if blocked < hit - 0.01 then
					-- the attacker's colour: whoever else is in the arena
					local color = C.Gold
					for m in pairs(views) do
						if m ~= model then
							local r = DuelConfig.Roster[m:GetAttribute("FighterId") or 1]
							color = r and r.Accent or color
						end
					end
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), color, math.clamp(math.floor(dmg * 1.2), 5, 16), 10 + dmg)
					Fx.Number(pos + Vector3.new(0, 2.6, 0), tostring(dmg), dmg >= 10 and C.Red or C.Paper)
					Fx.Shake(math.clamp(dmg / 40, 0.05, 0.35), 0.12 + dmg / 80)
					local combo = 0
					for m in pairs(views) do
						if m ~= model then
							combo = m:GetAttribute("Combo") or 0
						end
					end
					UISound.Play(dmg >= 9 and "HitHeavy" or "HitLight", Fx.HitPitch(combo))
				end
			end
			for _, e in ipairs(Fx.Events) do
				local at = model:GetAttribute(e[1]) or 0
				if at > s.Ev[e[1]] then
					s.Ev[e[1]] = at
					Fx.Spark(pos + Vector3.new(0, 0.6, 0), e[3], e[4], 12)
					if e[1] == "GuardBreakAt" or e[1] == "BurstAt" then
						Fx.Shake(0.15, 0.2)
					end
					UISound.Play(e[2])
				end
			end
			-- the ultimate starts
			if model:GetAttribute("Action") == "attack" and model:GetAttribute("Move") == "Ult" then
				local at = model:GetAttribute("ActionAt") or 0
				if at > s.Ult + 0.5 then
					s.Ult = at
					Fx.Ultimate(model)
					UISound.Play("Ult")
				end
			end
			-- dust on landing
			local v = model:FindFirstChild("HumanoidRootPart").AssemblyLinearVelocity
			local feet = pos.Y - DuelConfig.RootHeight()
			local grounded = feet <= DuelConfig.Arena.FloorY + 0.15
			if grounded and not s.Ground and v.Y < -8 then
				Fx.Dust(Vector3.new(pos.X, DuelConfig.Arena.FloorY + 0.15, 0))
				UISound.Play("Land")
			end
			s.Ground = grounded
		end
	end
	for m in pairs(seen) do
		if not m.Parent then
			seen[m] = nil
		end
	end
	-- world pixels
	for i = #bits, 1, -1 do
		local b = bits[i]
		local age = now - b.Born
		if age >= b.Life or not b.Gui.Parent then
			b.Gui:Destroy()
			table.remove(bits, i)
		else
			b.Vel = b.Vel - Vector2.new(0, b.Grav * dt)
			b.Pos = b.Pos + Vector3.new(b.Vel.X * dt, b.Vel.Y * dt, 0)
			-- snap to the art-pixel grid so they move in pixel steps
			b.Gui.StudsOffsetWorldSpace = Vector3.new(math.floor(b.Pos.X / P + 0.5) * P, math.floor(b.Pos.Y / P + 0.5) * P, 1)
			local fade = math.clamp((age / b.Life - 0.6) / 0.4, 0, 1)
			if b.Text then
				b.Frame.TextTransparency, b.Frame.TextStrokeTransparency = fade, fade
			else
				b.Frame.BackgroundTransparency = fade
			end
		end
	end
	-- projectiles: a glowing orb and a short trail
	local folder = workspace:FindFirstChild("DuelShots")
	if folder then
		for _, shot in ipairs(folder:GetChildren()) do
			if not shotGuis[shot] and MatchLink.Mine(shot) then
				UISound.Play("Shot")
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.new(1.6, 0, 1.6, 0)
				bb.LightInfluence = 0
				bb.AlwaysOnTop = true
				bb.Adornee = shot
				local col = shot:GetAttribute("Color") or C.Gold
				for j = 1, 3 do
					local f = Instance.new("Frame")
					f.BorderSizePixel = 0
					f.AnchorPoint = Vector2.new(0.5, 0.5)
					f.Position = UDim2.fromScale(0.5, 0.5)
					local sz = ({ 1, 0.66, 0.33 })[j]
					f.Size = UDim2.fromScale(sz, sz)
					f.BackgroundColor3 = j == 3 and Color3.new(1, 1, 1) or col
					f.BackgroundTransparency = j == 1 and 0.6 or 0
					f.Parent = bb
				end
				bb.Parent = shot
				shotGuis[shot] = { Gui = bb, Color = col }
			end
			local g = shotGuis[shot] -- shots of other matches on the server are not ours to draw
			if g then
				if math.random() < 0.6 then
					Fx.Spark(shot.Position, g.Color, 1, 3)
				end
				g.Gui.Frame.Rotation = now * 360
			end
		end
	end
	for shot in pairs(shotGuis) do
		if not shot.Parent then
			shotGuis[shot] = nil
		end
	end
	stepCut(now)
	-- camera shake
	local left = shake.Until - now
	if left <= 0 then
		return Vector3.zero
	end
	local amt = shake.Amount * (left / shake.Len) * (Kit.ReduceMotion and 0 or 1) -- Settings: SCREEN SHAKE OFF
	return Vector3.new(rng:NextNumber(-1, 1) * amt, rng:NextNumber(-1, 1) * amt, 0)
end

return Fx
]==],
["Input"] = [==[--[[
	INPUT  (StarterPlayerScripts.Duels.Input)   the keybind controller
	Turns keys, buttons and the stick into actions the game reads each frame. Every binding comes from the
	player's own controls (DuelConfig.Controls defaults, changed in SETTINGS > CONTROLS and saved), so the
	game, the HUD and the tutorial all read keys from here, never hard-coded.

	Actions: Left Right Jump Down Light Heavy Block Dodge Ability1 Ability2 Ultimate Interact Pause
	Input.Move() -> -1 / 0 / 1        Input.Held(action) -> bool        Input.Running() -> bool (double-tap)
	Input.Take(action, window) -> true once if it was pressed within `window` seconds (input buffer)
	Input.TakeJump / TakeAttack / TakeDodge (window), Input.JumpHeld(), Input.BlockHeld()   short forms
	Input.Press(action) / Input.Release(action)   push presses in (touch buttons, tests)
	Input.SetEnabled(on)   off while a menu covers the fight: every key lets go, presses are ignored
	Input.SetBlockToggle(on) (Settings > ACCESS > BLOCK: TOGGLE): one press raises the guard, the next lowers it
	Input.History() -> { { Action, At }, ... } the last presses, oldest first (TRAINING's input display)
	Binding: Input.Key(action) / Input.Pad(action) -> key name   Input.Label(action) -> "J", "SPACE", "LSHIFT"
	  Input.SetKey(action, keyName, force) -> ok, conflictAction   (refuses a key another action uses, unless force:
	  then the two swap)   Input.ResetBinds()   Input.Binds() -> { Keys, Pad }   Input.LoadBinds(t)
	  Input.Capture(fn)   the next key pressed goes to fn(keyName) instead of the game (rebinding)
	  Input.OnChanged(fn)   called after any binding changes (HUD hints, tutorial, saving)
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Input = {}
local CTRL = DuelConfig.Controls
local held, pressedAt = {}, {}
for _, a in ipairs(CTRL.Order) do
	held[a], pressedAt[a] = false, -math.huge
end
local binds = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
local byKey = {}
local enabled = true
local capture = nil
local changed = {}
local lastTap = { Left = -math.huge, Right = -math.huge }
local running = false
local ALIAS = { Attack = "Light" } -- older names
local history = {}
local blockLatch = false
Input.BlockToggle = false
local HISTORY = 12

local function rebuild()
	byKey = {}
	for a, k in pairs(binds.Keys) do
		byKey[k] = a
	end
	for a, k in pairs(binds.Pad) do
		byKey[k] = a
	end
	byKey.Up = byKey.Up or "Jump" -- arrows always work too, unless rebound
	byKey.Left = byKey.Left or "Left"
	byKey.Right = byKey.Right or "Right"
	byKey.Down = byKey.Down or "Down"
end
rebuild()

local function fire()
	for _, fn in ipairs(changed) do
		task.spawn(fn)
	end
end

function Input.Press(action)
	action = ALIAS[action] or action
	if held[action] == nil or not enabled then
		return
	end
	if not held[action] then
		local now = os.clock()
		pressedAt[action] = now
		if action == "Block" then
			blockLatch = not blockLatch
		end
		table.insert(history, { Action = action, At = now })
		if #history > HISTORY then
			table.remove(history, 1)
		end
		if action == "Left" or action == "Right" then
			running = now - lastTap[action] <= DuelConfig.Combat.RunTap
			lastTap[action] = now
		end
	end
	held[action] = true
end

function Input.Release(action)
	action = ALIAS[action] or action
	if held[action] ~= nil then
		held[action] = false
	end
	if not held.Left and not held.Right then
		running = false
	end
end

function Input.SetEnabled(on)
	enabled = on and true or false
	blockLatch = false
	if not enabled then
		for a in pairs(held) do
			held[a] = false
			pressedAt[a] = -math.huge
		end
		running = false
	end
end

function Input.History()
	return history
end

function Input.Enabled()
	return enabled
end

function Input.Move()
	return (held.Right and 1 or 0) - (held.Left and 1 or 0)
end

function Input.Held(action)
	return held[ALIAS[action] or action] == true
end

function Input.Running()
	return running and Input.Move() ~= 0
end

function Input.Take(action, window)
	action = ALIAS[action] or action
	if os.clock() - (pressedAt[action] or -math.huge) <= window then
		pressedAt[action] = -math.huge
		return true
	end
	return false
end

function Input.TakeJump(window)
	return Input.Take("Jump", window)
end
function Input.TakeAttack(window)
	return Input.Take("Light", window)
end
function Input.TakeDodge(window)
	return Input.Take("Dodge", window)
end
function Input.JumpHeld()
	return held.Jump
end
function Input.SetBlockToggle(on)
	Input.BlockToggle = on and true or false
	blockLatch = false
end
function Input.BlockHeld()
	if Input.BlockToggle then
		return blockLatch
	end
	return held.Block
end

-- bindings ------------------------------------------------------------------------------------------
local LABELS = { Space = "SPACE", LeftShift = "LSHIFT", RightShift = "RSHIFT", LeftControl = "LCTRL", RightControl = "RCTRL",
	LeftAlt = "LALT", RightAlt = "RALT", Return = "ENTER", BackSpace = "BKSP", Semicolon = ";", Quote = "'", Comma = ",",
	Period = ".", LeftBracket = "[", RightBracket = "]", BackSlash = "\\", Minus = "-", Equals = "=", Up = "UP", Down = "DOWN",
	Left = "LEFT", Right = "RIGHT", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7",
	Eight = "8", Nine = "9", Zero = "0", ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB",
	ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT", ButtonStart = "START", ButtonSelect = "BACK", DPadLeft = "D-LEFT",
	DPadRight = "D-RIGHT", DPadDown = "D-DOWN", DPadUp = "D-UP", MouseButton1 = "CLICK" }

function Input.LabelOf(keyName)
	return LABELS[keyName] or string.upper(tostring(keyName or "?"))
end

function Input.Key(action)
	return binds.Keys[action]
end

function Input.Pad(action)
	return binds.Pad[action]
end

function Input.Label(action)
	return Input.LabelOf(binds.Keys[action])
end

function Input.Binds()
	return { Keys = table.clone(binds.Keys), Pad = table.clone(binds.Pad) }
end

local function validKey(name)
	if type(name) ~= "string" or not name:match("^%w+$") or CTRL.Reserved[name] then
		return false
	end
	local ok, v = pcall(function()
		return Enum.KeyCode[name]
	end)
	return ok and v ~= nil
end

-- set an action's key. Another action already on that key: refused (returns false, that action) unless
-- force, which swaps their keys so nothing is left unbound
function Input.SetKey(action, keyName, force)
	if not CTRL.Keys[action] or not validKey(keyName) then
		return false, nil
	end
	for a, k in pairs(binds.Keys) do
		if k == keyName and a ~= action then
			if not force then
				return false, a
			end
			binds.Keys[a] = binds.Keys[action]
		end
	end
	binds.Keys[action] = keyName
	rebuild()
	fire()
	return true, nil
end

function Input.SetPad(action, buttonName)
	if not CTRL.Pad[action] or not validKey(buttonName) then
		return false
	end
	for a, k in pairs(binds.Pad) do
		if k == buttonName and a ~= action then
			binds.Pad[a] = binds.Pad[action]
		end
	end
	binds.Pad[action] = buttonName
	rebuild()
	fire()
	return true
end

function Input.ResetBinds()
	binds = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
	rebuild()
	fire()
end

-- saved bindings from the server; anything invalid or doubled keeps its default
function Input.LoadBinds(t)
	if type(t) ~= "table" then
		return
	end
	local fresh = { Keys = table.clone(CTRL.Keys), Pad = table.clone(CTRL.Pad) }
	for _, kind in ipairs({ "Keys", "Pad" }) do
		local used = {}
		if type(t[kind]) == "table" then
			for _, a in ipairs(CTRL.Order) do
				local k = t[kind][a]
				if validKey(k) and not used[k] then
					fresh[kind][a] = k
					used[k] = true
				end
			end
		end
		-- a saved key may land on another action's default: then that kind goes back to its defaults
		local seen = {}
		for _, a in ipairs(CTRL.Order) do
			local k = fresh[kind][a]
			if seen[k] then
				fresh[kind] = table.clone(kind == "Keys" and CTRL.Keys or CTRL.Pad)
				break
			end
			seen[k] = true
		end
	end
	binds = fresh
	rebuild()
	fire()
end

function Input.Capture(fn)
	capture = fn
end

function Input.OnChanged(fn)
	table.insert(changed, fn)
end

local function actionOf(io)
	if io.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Light"
	end
	return byKey[io.KeyCode.Name]
end

function Input.Init()
	UIS.InputBegan:Connect(function(io, processed)
		if capture and io.UserInputType == Enum.UserInputType.Keyboard then
			local fn = capture
			capture = nil
			fn(io.KeyCode.Name)
			return
		end
		local action = actionOf(io)
		if action and (not processed or action == "Pause") then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = actionOf(io)
		if action then
			Input.Release(action) -- always release, even if the key went down while chat had focus
		end
	end)
	-- the left stick moves too
	UIS.InputChanged:Connect(function(io)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then
			local x = io.Position.X
			if x < -0.5 then
				Input.Press("Left")
			else
				Input.Release("Left")
			end
			if x > 0.5 then
				Input.Press("Right")
			else
				Input.Release("Right")
			end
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
["IntroScene"] = [==[--[[
	INTRO SCENE  (StarterPlayerScripts.Duels.IntroScene)   the short cinematic when you join (DuelConfig.Intro)
	A lantern flickers on in the dark while two lines type out; three fighters flash past in slanted panels
	(their face, name and title, Persona-style); a white flash; the ANIME DUELS logo slams in; then it fades
	to the main menu. Any key, click or tap skips it at once. It plays once per session.

	IntroScene.Play(playerGui) -> true if it started    IntroScene.Skip()    IntroScene.Replay(playerGui)    IntroScene.Playing -> bool
	IntroScene.Step(now)  (its own RenderStepped drives it; tests may call it)    IntroScene.Phase -> name
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))

local IntroScene = { Playing = false, Phase = nil }
local C = Kit.C
local I = DuelConfig.Intro
local gui, ui, t0, conn, played, closing = nil, {}, 0, nil, false, nil

-- the timeline (seconds from the start)
local LINES_END = 2.2
local HERO_LEN = 0.75
local function heroesEnd()
	return LINES_END + (I.Heroes or 3) * HERO_LEN
end

local function finish()
	IntroScene.Playing = false
	IntroScene.Phase = "done"
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
end

-- any key / click / tap: fade out now
function IntroScene.Skip()
	if IntroScene.Playing and not closing then
		closing = os.clock()
		UISound.Play("Back")
	end
end

local function face(parent, n, right)
	local A = DuelConfig.Art.Portraits
	if A and (tonumber(A.Id) or 0) > 0 then
		local i = n - 1
		local off = Vector2.new(((i % A.PerRow) * 4) * A.Cell, math.floor(i / A.PerRow) * A.Cell)
		local img = Kit.make("ImageLabel", {
			Name = "Face",
			BackgroundTransparency = 1,
			Image = "rbxassetid://" .. tostring(A.Id),
			ImageRectOffset = right and off + Vector2.new(A.Cell, 0) or off,
			ImageRectSize = Vector2.new(right and -A.Cell or A.Cell, A.Cell),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(right and 0.7 or 0.3, 1.08),
			Size = UDim2.fromScale(0.5, 1.2),
			ZIndex = 4,
		}, parent)
		pcall(function()
			img.ResampleMode = Enum.ResamplerMode.Pixelated
		end)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, img)
		return img
	end
	local box = Kit.make("Frame", { Name = "FaceBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(right and 0.7 or 0.3, 1.05), Size = UDim2.fromScale(0.5, 1.1), ZIndex = 4 }, parent)
	FighterArt.Sprite(box, n, { Name = "Bust", ZIndex = 4, Size = UDim2.fromScale(1, 1) }, "face", right)
	return box
end

function IntroScene.Play(playerGui)
	if played or not (I and I.Enabled) then
		return false
	end
	played = true
	IntroScene.Playing, IntroScene.Phase, closing = true, "lines", nil
	gui = Kit.make("ScreenGui", { Name = "DuelIntro", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 45 }, playerGui)
	local veil = Kit.make("TextButton", { Name = "Veil", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 1) }, gui)
	veil.Activated:Connect(IntroScene.Skip)
	ui.Veil = veil
	local stage = Kit.make("Frame", { Name = "Stage", BackgroundTransparency = 1, ClipsDescendants = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 16 / 9 }, stage)
	ui.Stage = stage
	-- 1: a lantern in the dark, and the lines
	local lantern = Kit.make("Frame", { Name = "Lantern", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.06, 0.16) }, stage)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 0.7 }, lantern)
	ui.Glow = {} -- a stepped pixel glow: three squares, fainter as they grow
	for g = 1, 3 do
		ui.Glow[g] = Kit.make("Frame", { Name = "Glow" .. g, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(255, 150, 60), BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(1 + g * 0.8, 0.75 + g * 0.45) }, lantern)
	end
	Kit.make("Frame", { Name = "Cap", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.1, 0.12), Size = UDim2.fromScale(0.8, 0.1) }, lantern)
	ui.Body = Kit.make("Frame", { Name = "Body", BackgroundColor3 = C.Red, BackgroundTransparency = 1, Position = UDim2.fromScale(0.15, 0.22), Size = UDim2.fromScale(0.7, 0.62) }, lantern)
	ui.Flame = Kit.make("Frame", { Name = "Flame", BackgroundColor3 = C.Gold, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.36, 0.4) }, ui.Body)
	Kit.make("Frame", { Name = "Foot", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.1, 0.84), Size = UDim2.fromScale(0.8, 0.08) }, lantern)
	Kit.make("Frame", { Name = "String", BackgroundColor3 = C.Plum, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.new(0, 2, 3, 0) }, lantern)
	ui.Lines = {}
	for i, line in ipairs(I.Lines or {}) do
		ui.Lines[i] = Kit.text(stage, { Name = "Line" .. i, Text = "", Full = nil, TextColor3 = i == #I.Lines and C.Gold or C.Paper, Position = UDim2.fromScale(0.15, 0.56 + (i - 1) * 0.07), Size = UDim2.fromScale(0.7, 0.045) })
		ui.Lines[i]:SetAttribute("Full", line)
		Kit.cap(ui.Lines[i], 30)
	end
	-- 2: fighters flash past (random, never the same one twice)
	ui.Heroes = {}
	local pool = {}
	for n = 1, #DuelConfig.Roster do
		pool[n] = n
	end
	local rng = Random.new(os.time())
	for i = 1, math.min(I.Heroes or 3, #pool) do
		local n = table.remove(pool, rng:NextInteger(1, #pool))
		local r = DuelConfig.Roster[n]
		local right = i % 2 == 0
		local panel = Kit.make("Frame", { Name = "Hero" .. i, BackgroundColor3 = r.Accent:Lerp(C.Ink, 0.55), Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 0.62), Rotation = right and 6 or -6, ClipsDescendants = true, ZIndex = 3 }, stage)
		Kit.make("Frame", { Name = "EdgeTop", BackgroundColor3 = r.Accent, Size = UDim2.fromScale(1, 0.025), ZIndex = 5 }, panel)
		Kit.make("Frame", { Name = "EdgeBot", BackgroundColor3 = C.Paper, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.012), ZIndex = 5 }, panel)
		for k = 1, 5 do -- speed lines
			Kit.make("Frame", { Name = "Speed" .. k, BackgroundColor3 = r.Accent, BackgroundTransparency = 0.6, Position = UDim2.fromScale(((k * 0.37) % 1) * 0.8, 0.12 + k * 0.15), Size = UDim2.fromScale(0.3, 0.01), ZIndex = 3 }, panel)
		end
		face(panel, n, right)
		local name = Kit.text(panel, { Name = "Name", Text = r.Name, TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, Position = UDim2.fromScale(right and 0.16 or 0.42, 0.3), Size = UDim2.fromScale(0.42, 0.24), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, name)
		Kit.text(panel, { Name = "Line", Text = string.upper(r.Title or ""), TextColor3 = r.Accent, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, Position = UDim2.fromScale(right and 0.16 or 0.42, 0.56), Size = UDim2.fromScale(0.42, 0.08), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		ui.Heroes[i] = { Frame = panel, Right = right, N = n }
	end
	-- 3: the logo
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.6, 0.34), ZIndex = 8 }, stage)
	ui.LogoScale = Kit.make("UIScale", { Scale = 1 }, logo)
	for i = 0, 2 do
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.04 + i * 0.05, 0.58 - i * 0.07), Size = UDim2.fromScale(0.9, 0.07), ZIndex = 8 }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.2), ZIndex = 9 })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = C.Gold, Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(1, 0.5), ZIndex = 9 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 5 }, title)
	ui.Press = Kit.text(stage, { Name = "Press", Text = "PRESS ANY KEY", Visible = false, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.4, 0.045), ZIndex = 9 })
	ui.Logo = logo
	ui.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, gui)
	ui.Fade = Kit.make("Frame", { Name = "Fade", BackgroundColor3 = C.Ink, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 21 }, gui)
	ui.SkipHint = Kit.text(gui, { Name = "SkipHint", Text = "ANY KEY: SKIP", TextColor3 = C.Dim, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.96), Size = UDim2.fromScale(0.16, 0.03), ZIndex = 22 })
	t0 = os.clock()
	IntroScene.T0 = t0
	conn = RunService.RenderStepped:Connect(function()
		IntroScene.Step(os.clock())
	end)
	IntroScene.Step(t0)
	return true
end

-- watch it again (Settings > CREDITS)
function IntroScene.Replay(playerGui)
	if IntroScene.Playing then
		return false
	end
	played = false
	return IntroScene.Play(playerGui)
end

function IntroScene.Step(now)
	if not (IntroScene.Playing and gui) then
		return
	end
	local t = now - t0
	if closing then
		local k = math.clamp((now - closing) / 0.25, 0, 1)
		ui.Fade.BackgroundTransparency = 1 - k
		if k >= 1 then
			finish()
		end
		return
	end
	if t >= (I.Length or 7.2) then
		closing = now
		return
	end
	-- 1: lantern and lines
	local lit = math.clamp((t - 0.2) / 0.5, 0, 1)
	local flick = 0.5 + 0.5 * math.sin(t * 13) * math.sin(t * 5.3)
	ui.Body.BackgroundTransparency = 1 - lit
	ui.Flame.BackgroundTransparency = 1 - lit * (0.75 + 0.25 * flick)
	for g, f in ipairs(ui.Glow) do
		f.BackgroundTransparency = 1 - lit * (0.22 - g * 0.06 + 0.04 * flick)
	end
	local per = (LINES_END - 0.5) / math.max(#ui.Lines, 1)
	for i, l in ipairs(ui.Lines) do
		local full = l:GetAttribute("Full") or ""
		local k = math.clamp((t - 0.5 - (i - 1) * per) / (per * 0.8), 0, 1)
		l.Text = string.sub(full, 1, math.floor(#full * k + 0.5))
	end
	local inLines = t < LINES_END
	for _, l in ipairs(ui.Lines) do
		l.Visible = inLines
	end
	ui.Stage.Lantern.Visible = inLines
	-- 2: heroes, one after another, sliding across
	local hEnd = heroesEnd()
	for i, h in ipairs(ui.Heroes) do
		local a = LINES_END + (i - 1) * HERO_LEN
		local k = (t - a) / HERO_LEN
		h.Frame.Visible = k >= 0 and k < 1
		if h.Frame.Visible then
			-- fast in, slow drift, fast out
			local x = k < 0.2 and (1 - k / 0.2) or (k > 0.85 and -(k - 0.85) / 0.15 or 0)
			local drift = (k - 0.5) * 0.04
			local dir = h.Right and 1 or -1
			h.Frame.Position = UDim2.fromScale(0.5 + dir * (x * 1.2 + drift), 0.5)
		end
	end
	if t >= LINES_END and t < hEnd then
		IntroScene.Phase = "heroes"
	end
	-- 3: flash, logo slam, press any key
	if t >= hEnd then
		IntroScene.Phase = "logo"
		local f = t - hEnd
		ui.Logo.Visible = true
		ui.Flash.BackgroundTransparency = Kit.flash(math.clamp(f / 0.35, 0, 1)) -- (REDUCE FLASHES: a soft one)
		ui.LogoScale.Scale = 2.2 - 1.2 * (1 - (1 - math.clamp(f / 0.18, 0, 1)) ^ 3)
		ui.Press.Visible = f > 0.8 and (math.floor(t * 2.5) % 2 == 0)
	else
		ui.Logo.Visible = false
	end
end

return IntroScene
]==],
["KnockoutPlay"] = [==[--[[
	KNOCKOUT PLAY  (StarterPlayerScripts.Duels.KnockoutPlay)   our own body's moves on a KNOCKOUT stage
	The server builds the stage (Arena: floor + "Platform" parts) and keeps score (lives, percent, ring-outs).
	This machine moves its own body, so the platform rules live here:
	  platforms   solid only while our feet are above them: jump up through, land on top
	  DOWN        on a platform: drop through it (DuelConfig.Knockout.Air.DropTime); in the air: FAST FALL
	  JUMP        in the air: the extra jump (Air.Jumps); with none left: the RECOVERY (Net "Recover"), the
	              fighter's Rise or an equal updraft, once per airtime (the server checks it)
	Everything here is off in a Duel (KnockoutPlay.Active() is false).

	KnockoutPlay.Active() -> bool
	KnockoutPlay.Pre(char, root, hum, grounded)   every frame before the fight logic (platforms, drop-through)
	KnockoutPlay.Air(char, root, hum, grounded, face) -> "jump" | "recover" | "fall" | nil   after the ground jump
	KnockoutPlay.State() -> { JumpsLeft, Recovered, DropUntil }   (HUD, tests)
]]
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Knockout = require(Duels:WaitForChild("Knockout"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local KnockoutPlay = {}
local K = DuelConfig.Knockout
local state = { JumpsLeft = K.Air.Jumps, Recovered = false, DropUntil = 0 }
local net

function KnockoutPlay.SetNet(n)
	net = n
end

function KnockoutPlay.Active()
	return MatchLink.Get("DuelRules") == "Knockout"
end

function KnockoutPlay.State()
	return state
end

local function stage()
	return Knockout.Stage(MatchLink.Get("MapId"))
end

local function footOf(root)
	return root.Position.Y - DuelConfig.RootHeight()
end

function KnockoutPlay.Pre(char, root, hum, grounded)
	if not KnockoutPlay.Active() then
		return
	end
	local now = DuelConfig.Now()
	local foot = footOf(root)
	if grounded and now >= state.DropUntil then
		state.JumpsLeft, state.Recovered = K.Air.Jumps, false
	end
	-- DOWN standing on a platform: fall through it
	local lx = root.Position.X - MatchLink.OriginX()
	if grounded and Knockout.PlatformAt(stage(), lx, foot) and Input.Take("Down", 0.12) then
		state.DropUntil = now + K.Air.DropTime
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -8, 0)
	end
	local folder = MatchLink.Folder()
	local arena = folder and folder:FindFirstChild("DuelArena")
	if arena then
		local dropping = now < state.DropUntil
		for _, p in ipairs(arena:GetChildren()) do
			if p.Name == "Platform" then
				local solid = not dropping and foot >= (p:GetAttribute("Top") or 0) - 0.15
				if p.CanCollide ~= solid then
					p.CanCollide = solid
				end
			end
		end
	end
end

function KnockoutPlay.Air(char, root, hum, grounded, face)
	if grounded or not KnockoutPlay.Active() then
		return nil
	end
	local v = root.AssemblyLinearVelocity
	if Input.TakeJump(0.1) then
		if state.JumpsLeft > 0 then
			state.JumpsLeft -= 1
			root.AssemblyLinearVelocity = Vector3.new(v.X, DuelConfig.JumpPower() * 0.95, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			UISound.Play("Jump")
			return "jump"
		elseif not state.Recovered then
			state.Recovered = true
			local f = Input.Move() ~= 0 and Input.Move() or face or 1
			root.AssemblyLinearVelocity = Vector3.new(f * K.Recover.Drift, K.Recover.Up, 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			UISound.Play("Dash")
			if net then
				net:FireServer("Recover", f)
			end
			return "recover"
		end
	end
	-- DOWN while falling (or at the top of a jump): fall fast
	if v.Y <= 4 and Input.Take("Down", 0.12) then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -K.Air.FastFall, 0)
		return "fall"
	end
	return nil
end

return KnockoutPlay
]==],
["Main.client"] = [==[--[[
	ANIME DUELS: client  (StarterPlayerScripts.Duels.Main)
	The fixed duel camera, the animated arena, the menus (home, controls, character select), pixel sprites
	for every fighter and responsive movement for your own fighter once you have picked one:
	  (default keys; players rebind them in SETTINGS > CONTROLS, and everything reads Input's bindings)
	  A / D move (double-tap: run)   Space jump (hold for full height)   S crouch   J light   K heavy
	  L (hold) block   Shift dodge   U / I abilities   O ultimate (full meter)   P pause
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
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchScreens = require(script.Parent:WaitForChild("MatchScreens"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local player = Players.LocalPlayer
local M = DuelConfig.Move
local CB = DuelConfig.Combat
local Net = RS.Duels:WaitForChild("Net")
local KnockoutPlay = require(script.Parent:WaitForChild("KnockoutPlay"))
KnockoutPlay.SetNet(Net)
local Moves = require(RS.Duels:WaitForChild("Moves"))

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

-- STUDIO ONLY: a server error (Report) shows in a red bar, so it can be screenshotted and fixed
if RunService:IsStudio() then
	local bar
	local function showError()
		local msg = RS.Duels:GetAttribute("ServerError")
		if not msg or msg == "" then
			if bar then
				bar.Visible = false -- cleared
			end
			return
		end
		if not bar then
			local gui = Instance.new("ScreenGui")
			gui.Name = "DuelsServerError"
			gui.DisplayOrder = 1000
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true
			bar = Instance.new("TextLabel")
			bar.Size = UDim2.new(1, 0, 0, 44)
			bar.Position = UDim2.fromScale(0, 1)
			bar.AnchorPoint = Vector2.new(0, 1)
			bar.BackgroundColor3 = Color3.fromRGB(150, 20, 30)
			bar.TextColor3 = Color3.new(1, 1, 1)
			bar.TextWrapped = true
			bar.TextScaled = true
			bar.Font = Enum.Font.Code
			bar.Parent = gui
			gui.Parent = player:WaitForChild("PlayerGui")
		end
		bar.Visible = true
		bar.Text = "[STUDIO] SERVER ERROR: " .. msg
	end
	RS.Duels:GetAttributeChangedSignal("ServerError"):Connect(showError)
	showError()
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

-- sprites for the fighters in OUR match instance (ours and the opponent's); other matches on the server
-- are far away along X and never drawn here
local views = {}
local function track(model)
	if model:IsA("Model") and model:GetAttribute("Fighter") and not views[model] and MatchLink.Mine(model) then
		views[model] = FighterView.new(model)
	end
end
local function untrack(model)
	if views[model] then
		views[model]:Destroy()
		views[model] = nil
	end
end
workspace.ChildAdded:Connect(function(c)
	task.defer(track, c)
end)
workspace.ChildRemoved:Connect(untrack)
for _, c in ipairs(workspace:GetChildren()) do
	track(c)
end
-- frame events of new-format fighters (ART_SPEC per-frame events)
FighterView.OnEvent = function(_, name)
	if name == "step" then
		UISound.Play("Step")
	end
end
-- load the art of the fighters in our match before it is needed (only theirs, plus portraits)
local preloaded = {}
local function preload(list)
	local todo = {}
	for _, id in ipairs(list) do
		if not preloaded[id] and not id:find("://0$") then
			preloaded[id] = true
			table.insert(todo, id)
		end
	end
	if #todo > 0 then
		task.spawn(function()
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync(todo)
			end)
		end)
	end
end
-- our match changed (or a body arrived before we knew our match): look again
local seenMatch, nextScan = nil, 0
local function syncViews(now)
	local id = MatchLink.Id()
	if id == seenMatch and now < nextScan then
		return
	end
	seenMatch, nextScan = id, now + 0.5
	for model in pairs(views) do
		if not (model.Parent and MatchLink.Mine(model)) then
			untrack(model)
		end
	end
	for _, c in ipairs(workspace:GetChildren()) do
		track(c)
	end
	local list = { "rbxassetid://" .. tostring(DuelConfig.Art.Portraits.Id or 0) }
	for _, v in pairs(views) do
		for _, img in ipairs(v.Set.Sheets) do
			table.insert(list, img)
		end
	end
	preload(list)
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
	if msg == "Place" and type(vx) == "number" then -- set back on our mark (new round, reset; vy: feet height)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = CFrame.new(vx, (type(vy) == "number" and vy or DuelConfig.Arena.FloorY) + DuelConfig.RootHeight(), 0)
			root.AssemblyLinearVelocity = Vector3.zero
			knock.Until = 0
		end
		return
	end
	if msg ~= "Knock" or type(vx) ~= "number" or type(vy) ~= "number" or type(stun) ~= "number" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	knock.Vx, knock.Stun, knock.Until = vx, math.max(stun, 0.05), os.clock() + math.max(stun, 0.05)
	if vy ~= 0 then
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
-- our own idea of the move we are in (mirrors the server's, so chains and cancels feel instant)
local mine = { Move = nil, At = -math.huge, Rose = false }
-- push the body sideways at vx: the Humanoid is told to walk that way at that speed (so it doesn't brake
-- against us) and the velocity is set too, for this frame
local function drive(hum, root, vx)
	local v = root.AssemblyLinearVelocity
	hum.WalkSpeed = math.max(math.abs(vx), 0.01)
	hum:Move(Vector3.new(vx > 0 and 1 or (vx < 0 and -1 or 0), 0, 0), false)
	root.AssemblyLinearVelocity = Vector3.new(vx, v.Y, 0)
end

-- start a move: predicted here, asked of the server
local function startMove(char, name, face, msg, ...)
	mine.Move, mine.At, mine.Rose = name, os.clock(), false
	char:SetAttribute("Move", name)
	UISound.Play(name == "Dash" and "Dash" or "Swing")
	predict(char, "attack", face)
	Net:FireServer(msg, ...)
end

-- may a new move start now? (free, or cancelling the current one the way the server allows)
local function canStart(char, name, now)
	local act = char:GetAttribute("Action") or ""
	if act ~= "attack" then
		return true
	end
	return mine.Move ~= nil and Moves.CanCancel(mine.Move, now - mine.At, name)
end

-- the launcher landed: we may jump after them straight away
local function launchFree(char, now)
	if mine.Move ~= "Launch" then
		return false
	end
	local m = Moves.Get("Launch")
	local hit = (char:GetAttribute("HitConfirmAt") or -math.huge) >= (char:GetAttribute("ActionAt") or 0) - 0.05
	return hit and now - mine.At >= m.Startup + m.Active
end

-- combat: returns true when an action owns the body this frame (no walking or jumping)
local function fight(char, root, hum, now, grounded)
	local act = char:GetAttribute("Action") or ""
	local age = DuelConfig.Now() - (char:GetAttribute("ActionAt") or 0)
	-- BURST (while reeling) and the THROW ESCAPE (while grabbed) work even while being pushed
	if Input.Take("Burst", 0.12) and act == "hurt" then
		Net:FireServer("Burst")
	end
	if act == "thrown" and (Input.TakeAttack(0.12) or Input.Take("Block", 0.12)) then
		Net:FireServer("Throw", char:GetAttribute("Face") or 1)
	end
	-- the other fighter's ULTIMATE FLASH holds us still (the server refuses every action until it ends)
	if (char:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() then
		hum:Move(Vector3.zero, false)
		return true
	end
	if now < knock.Until then -- pushed back: the push fades out over the stun
		drive(hum, root, knock.Vx * (knock.Until - now) / knock.Stun)
		return true
	end
	local fid, stance = char:GetAttribute("FighterId"), char:GetAttribute("Stance")
	hum.WalkSpeed = M.WalkSpeed * DuelConfig.StatMul(fid, "Speed") * DuelConfig.StanceMod(fid, stance, "Speed")
	-- the match holds everyone still for the versus screen, "ROUND n" and the results
	if act == "ko" or act == "victory" or MatchScreens.Locked() then
		hum:Move(Vector3.zero, false)
		return true
	end
	if act == "dodge" and age < CB.Dodge.Time then
		drive(hum, root, (char:GetAttribute("ActionDir") or 1) * CB.Dodge.Speed * DuelConfig.StanceMod(fid, stance, "Dodge"))
		return true
	end
	-- STANCE: ask the server (it checks the ground, the cooldown and the cancel rule); the switch holds us still
	if Input.Take("Stance", 0.12) and grounded then
		Net:FireServer("Stance")
	end
	if act == "stance" and age < DuelConfig.Stances.SwitchTime then
		hum:Move(Vector3.zero, false)
		return true
	end
	if (act == "hurt" or act == "throw" or act == "thrown" or act == "guardbreak" or act == "burst") and age < 1.5 then
		hum:Move(Vector3.zero, false)
		return true
	end
	local view = views[char]
	local face = view and view.Face or char:GetAttribute("Face") or 1
	local mv = Input.Move()
	local airborne = not grounded
	-- the next attack press, whichever kind (buffered a little so presses during a swing chain cleanly)
	local function tryAttacks()
		if Input.Take("Ultimate", 0.15) then
			if (char:GetAttribute("Meter") or 0) >= CB.MeterMax and canStart(char, "Ult", now) then
				startMove(char, "Ult", mv ~= 0 and mv or face, "Ultimate", mv ~= 0 and mv or face)
				return true
			end
		end
		for slot = 1, 2 do
			if Input.Take("Ability" .. slot, 0.15) then
				local name = Moves.Special(char:GetAttribute("FighterId") or 1, slot)
				local ready = (char:GetAttribute("Cd" .. slot) or 0) <= DuelConfig.Now()
				if ready and canStart(char, name, now) then
					local f = mv ~= 0 and mv or face
					startMove(char, name, f, "Special", slot, f)
					return true
				end
			end
		end
		if Input.Take("Heavy", 0.15) then
			local name = Moves.Heavy(airborne)
			if canStart(char, name, now) then
				local f = mv ~= 0 and mv or face
				startMove(char, name, f, "Heavy", f)
				return true
			end
		end
		local name = Moves.NextLight(mine.Move, now - mine.At, airborne)
		if canStart(char, name, now) and Input.TakeAttack(0.15) then
			local f = mv ~= 0 and mv or face -- swing the way you are pushing
			startMove(char, name, f, "Attack", f)
			return true
		end
		return false
	end
	if act == "attack" then
		local name = char:GetAttribute("Move") or mine.Move
		local m = Moves.Get(name or "")
		local mage = now - mine.At
		if m and mage < DuelConfig.MoveTime(m) and not launchFree(char, now) then
			tryAttacks() -- cancels: the chain, or into a heavy / special / ultimate
			local speed, up = Moves.Drive(name, mage)
			if up > 0 and mage >= m.Startup and not mine.Rose then
				mine.Rose = true
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, up, 0)
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			local f = char:GetAttribute("Face") or face
			if speed > 0 then
				drive(hum, root, f * speed)
			elseif grounded then
				hum:Move(Vector3.zero, false) -- planted swing; in the air you keep your momentum
			end
			return true
		end
		if launchFree(char, now) then
			predict(char, "")
			char:SetAttribute("Move", "")
		end
	end
	-- block: hold to keep the guard up
	local blocking = act == "block"
	if Input.BlockHeld() and grounded then
		-- LIGHT while guarding: a THROW (beats a block, loses to an attack)
		if Input.TakeAttack(0.12) then
			predict(char, "throw", face)
			Net:FireServer("Throw", face)
			return true
		end
		if not blocking then
			predict(char, "block", face)
			Net:FireServer("Block", true)
		end
		hum:Move(Vector3.zero, false)
		return true
	elseif blocking then
		predict(char, "")
		Net:FireServer("Block", false)
	end
	if Input.TakeDodge(0.12) and now >= nextDodge then
		local dir = mv ~= 0 and mv or -face -- no direction held: slip back
		nextDodge = now + CB.Dodge.Cooldown
		predict(char, "dodge", nil, dir)
		Net:FireServer("Dodge", dir)
		return true
	end
	if tryAttacks() then
		return true
	end
	-- crouch: hold down on the ground (a low guard stance; you stop walking)
	local crouch = grounded and Input.Held("Down")
	if char:GetAttribute("Crouch") ~= crouch then
		char:SetAttribute("Crouch", crouch)
	end
	if crouch then
		hum:Move(Vector3.zero, false)
		return true
	end
	if Input.Running() then
		hum.WalkSpeed = CB.RunSpeed * DuelConfig.StatMul(fid, "Speed") * DuelConfig.StanceMod(fid, stance, "Speed")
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
	-- a menu covers the fight: the body stands still and no key reaches it
	local playing = Menu.Current == "Game" and not Menu.Paused
	if Input.Enabled() ~= playing then
		Input.SetEnabled(playing)
		if not playing then
			TouchControls.ReleaseAll() -- a menu came up: no touch button stays held
		end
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
	KnockoutPlay.Pre(char, root, hum, grounded) -- (Knockout only) platforms and dropping through them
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
			UISound.Play("Jump")
		else
			root.AssemblyLinearVelocity = Vector3.new(vel.X, DuelConfig.JumpPower(), 0)
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			lastGrounded = -math.huge
		end
		rising = true
	elseif KnockoutPlay.Air(char, root, hum, grounded, char:GetAttribute("Face")) == "jump" then
		rising = true -- (Knockout only) the extra jump, the recovery, fast fall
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
	local dt = now - lastView
	CombatHud.Step(now, dt)
	TrainingPanel.Step(now)
	TouchControls.Step(player.Character, now)
	lastView = now
	syncViews(now)
	-- menus pan the camera slowly (the arena layers slide in parallax); in a fight, hits shake it
	-- follow the fighters (the camera pans only when the stage is wider than the screen)
	local xs = {}
	local grid = 1
	for model, v in pairs(views) do
		local r = model:FindFirstChild("HumanoidRootPart")
		if r and r.Parent then
			table.insert(xs, r.Position.X)
		end
		grid = math.max(grid, v.Set and v.Set.Ratio or 1)
	end
	CameraRig.Grid = grid -- new-format fighters need an even scale (their pixels are half an arena pixel)
	CameraRig.Follow(xs[1], xs[2], dt)
	local mapId = MatchLink.Get("MapId") -- our match's stage (none: keep the last one, e.g. on the menu)
	local rules = MatchLink.Get("DuelRules") or "Duel" -- a Knockout stage draws its platforms and open edges
	if mapId and (mapId ~= ArenaView.MapId() or rules ~= ArenaView.Rules()) then
		ArenaView.Build(mapId, rules)
	elseif not mapId and ArenaView.Rules() ~= "Duel" then
		ArenaView.Build(nil, "Duel") -- back on the menu: the plain stage
	end
	local view = CameraRig.Apply(Menu.CameraOffset(now) + Fx.Step(now, dt, views))
	ArenaView.Follow(view)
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
	  left         PLAY / CHARACTERS / TRAINING / SETTINGS / CREDITS with pixel icons; the highlighted
	               option slides right, its arrow slides in and its icon hops; a blip plays
	  right        a live exhibition bout (MenuFight): two fighters really fight (chains, launchers, air
	               combos, abilities, ultimates, guards, dodges) with random odds that decide who usually
	               wins; K.O., victory pose, then a new pair. Your pick stars in the next bout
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
	{ Id = "Play", Label = "PLAY", Icon = "Fight" },
	{ Id = "Select", Label = "CHARACTERS", Icon = "Select" },
	{ Id = "Train", Label = "TRAINING", Icon = "Train" },
	{ Id = "Tutorial", Label = "TUTORIAL", Icon = "Tutorial" },
	{ Id = "Progress", Label = "PROGRESS", Icon = "Medal" },
	{ Id = "Profile", Label = "PROFILE", Icon = "Profile" },
	{ Id = "Shop", Label = "SHOP", Icon = "Shop" },
	{ Id = "Settings", Label = "SETTINGS", Icon = "Gear" },
	{ Id = "Credits", Label = "CREDITS", Icon = "Credits" },
}

local GROUPS = { 4, 3, 2 } -- PLAY..TUTORIAL / PROGRESS..SHOP / SETTINGS..CREDITS
local ROW_H, GAP = 0.088, 0.05

local function rowY(i)
	local y, k = 0, 0
	for g, n in ipairs(GROUPS) do
		for _ = 1, n do
			k += 1
			if k == i then
				return y
			end
			y += ROW_H
		end
		y += GAP
	end
	return y
end

local function ease(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end

function MainMenu.Build(router, stage)
	local self = { Cursor = 1, Items = {}, Enter = true }
	-- darken the left so the type reads over the scenery, and fade the top and bottom edges
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(0.58, 1), BackgroundTransparency = 0 }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) }) }, shade)
	for _, edge in ipairs({ { "TopFade", 0, 90 }, { "BottomFade", 0.86, -90 } }) do
		local f = Kit.make("Frame", { Name = edge[1], BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0, edge[2]), Size = UDim2.fromScale(1, 0.14) }, stage)
		Kit.make("UIGradient", { Rotation = edge[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, f)
	end
	-- embers drifting up behind the menu
	local embers = Kit.make("Frame", { Name = "Embers", BackgroundTransparency = 1, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.42, 0.85) }, stage)
	self.Embers = Kit.aura(embers, C.Gold, 16)

	-- LOGO
	local logo = Kit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.07), Size = UDim2.fromScale(0.34, 0.2) }, stage)
	for i = 0, 2 do -- stepped red slash behind the word, built from hard blocks
		Kit.make("Frame", { Name = "Slash" .. i, BackgroundColor3 = i == 0 and C.Red or Color3.fromRGB(150, 36, 48), Position = UDim2.fromScale(0.05 + i * 0.06, 0.6 - i * 0.06), Size = UDim2.fromScale(0.82 - i * 0.1, 0.06) }, logo)
	end
	Kit.text(logo, { Name = "Kicker", Text = "ANIME", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.5, 0.2) })
	Kit.text(logo, { Name = "Shadow", Text = "DUELS", TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.27), Size = UDim2.fromScale(1, 0.48) })
	local title = Kit.text(logo, { Name = "Title", Text = "DUELS", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.23), Size = UDim2.fromScale(1, 0.48) })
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
	Kit.text(logo, { Name = "Tag", Text = "PIXEL FIGHTING  1 VS 1", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.84), Size = UDim2.fromScale(0.6, 0.09) })
	self.Logo = logo

	-- NAVIGATION: three groups split by thin rules; the highlighted row gets a lit plate with a gold edge
	local nav = Kit.make("Frame", { Name = "Nav", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.35), Size = UDim2.fromScale(0.3, 0.54) }, stage)
	self.Nav = nav
	local k = 0
	for g = 1, #GROUPS - 1 do
		k += GROUPS[g]
		Kit.make("Frame", { Name = "Sep" .. g, BackgroundColor3 = C.Dim, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0.07, rowY(k + 1) - GAP / 2 - 0.002), Size = UDim2.fromScale(0.55, 0.004) }, nav)
	end
	for i, o in ipairs(MainMenu.Options) do
		local row = Kit.make("TextButton", { Name = "Opt_" .. o.Id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromScale(0, rowY(i)), Size = UDim2.fromScale(1, ROW_H * 0.92) }, nav)
		local bar = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Cyan, BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, row)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.7, 0.92), NumberSequenceKeypoint.new(1, 1) }) }, bar)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.014, 1) }, row)
		local sweep = Kit.make("Frame", { Name = "Sweep", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, Position = UDim2.fromScale(-0.2, 0), Size = UDim2.fromScale(0.05, 1) }, bar)
		local arrow = Kit.icon(row, "Arrow", C.Gold, { Name = "Arrow", Position = UDim2.fromScale(0.03, 0.25), Size = UDim2.fromScale(0.05, 0.5), Visible = false })
		local body = Kit.make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.08, 0), Size = UDim2.fromScale(0.92, 1) }, row)
		local col = o.Locked and C.Dim or C.Paper
		local icon = Kit.icon(body, o.Icon, col, { Position = UDim2.fromScale(0, 0.22), Size = UDim2.fromScale(0.075, 0.56) })
		local big = i == 1
		local label = Kit.text(body, { Name = "Label", Text = o.Label, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.12, big and 0.12 or 0.24), Size = UDim2.fromScale(0.85, big and 0.76 or 0.52) })
		if o.Locked then
			Kit.icon(body, "Lock", C.Dim, { Name = "LockMark", Position = UDim2.fromScale(0.12 + 0.055 * #o.Label * (0.52 / 0.6) * 0.9, 0.3), Size = UDim2.fromScale(0.05, 0.4) })
		end
		local item = { Row = row, Bar = bar, Edge = edge, Sweep = sweep, Arrow = arrow, Body = body, Icon = icon, Label = label, Opt = o, Y = rowY(i) }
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

	-- YOUR MAIN: a small card at the top right (face, your name, the fighter you play); click it to change
	local card = Kit.make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.15, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.95, 0.07), Size = UDim2.fromScale(0.22, 0.1) }, stage)
	Kit.make("UIStroke", { Name = "Ring", Color = C.Ink, Thickness = 3 }, card)
	self.CardEdge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Cyan, Size = UDim2.fromScale(0.02, 1) }, card)
	local faceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.23, 0.8) }, card)
	self.Face = FighterArt.Sprite(faceBox, router.Chosen or 1, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
	local lp = game:GetService("Players").LocalPlayer
	self.CardName = Kit.text(card, { Name = "Player", Text = string.upper(lp and lp.DisplayName or "PLAYER"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.33, 0.16), Size = UDim2.fromScale(0.62, 0.3) })
	self.CardMain = Kit.text(card, { Name = "Main", Text = "", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.33, 0.56), Size = UDim2.fromScale(0.62, 0.24) })
	card.Activated:Connect(function()
		if router.Current == "Main" then
			UISound.Play("Select")
			router.Go("Select", "choose")
		end
	end)
	self.Card = card

	-- footer: key chips
	local hint = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.925), Size = UDim2.fromScale(0.5, 0.032) }, stage)
	local x = 0
	for _, pair in ipairs({ { "W S", "CHOOSE" }, { "ENTER", "OK" } }) do
		local w = 0.03 + #pair[1] * 0.018
		local chip = Kit.make("Frame", { Name = "Key_" .. pair[1]:gsub("%W", ""), BackgroundColor3 = C.Coal, Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(w, 1) }, hint)
		Kit.make("UIStroke", { Color = C.Dim, Thickness = 2 }, chip)
		Kit.text(chip, { Name = "Label", Text = pair[1], TextColor3 = C.Paper, Position = UDim2.fromScale(0.1, 0.2), Size = UDim2.fromScale(0.8, 0.6) })
		Kit.text(hint, { Name = "Do_" .. pair[2], Text = pair[2], TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + w + 0.015, 0.2), Size = UDim2.fromScale(0.15, 0.6) })
		x += w + 0.2
	end

	-- SHOWCASE: two random fighters really fighting on the arena floor behind the menu, with their own
	-- animations (MenuFight). No card, no health bars, no odds: just the fight. A new random pair every bout.
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.95, 0.795), Size = UDim2.fromScale(0.46, 0.32) }, stage)
	self.Bout = MenuFight.new(show, { Plain = true })

	function self:SetFighter(n)
		self.Shown = n -- (the bout stays random)
		local f = DuelConfig.Roster[n or 1]
		if f then
			FighterArt.Set(self.Face, n)
			self.CardMain.Text = "MAIN  " .. f.Name
			self.CardMain.TextColor3 = f.Accent or C.Cyan
			self.CardEdge.BackgroundColor3 = f.Accent or C.Cyan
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
			it.Edge.Visible = on
			if on then
				it.SweepT = nil
				Kit.anim(0.16, function(t)
					it.Body.Position = UDim2.fromScale(0.08 + 0.04 * t, 0)
					it.Arrow.Position = UDim2.fromScale(0.0 + 0.03 * t, 0.25)
					it.Icon.Position = UDim2.fromScale(0, 0.22 - 0.1 * math.sin(t * math.pi))
					it.Bar.BackgroundTransparency = 1 - t
					it.Bar.Size = UDim2.fromScale(0.4 + 0.6 * t, 1)
					it.Edge.Size = UDim2.fromScale(0.014, t)
					it.Edge.Position = UDim2.fromScale(0, 0.5 - 0.5 * t)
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
		if o.Id == "Play" then
			router.Go("Play")
		elseif o.Id == "Tutorial" then
			router.StartTutorial()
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
		self.Enter = true -- the entrance plays from the next frame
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

	-- ENTRANCE: the logo slides in, then the rows follow one after another, then the card drops in.
	-- AMBIENT: the logo shine sweeps and rests, embers drift up, a light glint crosses the lit row.
	function self:Step(now)
		if self.Enter then
			self.Enter = false
			self.T0 = Kit.ReduceMotion and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		local lt = ease(e / 0.45)
		local bob = (math.floor(now * 1.2) % 2) * 0.005 -- the logo breathes by one step
		self.Logo.Position = UDim2.fromScale(0.05 - 0.08 * (1 - lt), 0.07 + bob)
		self.Logo.Visible = e >= 0
		for i, it in ipairs(self.Items) do
			local rt = ease((e - 0.12 - i * 0.04) / 0.3)
			it.Row.Position = UDim2.fromScale(-0.35 * (1 - rt), it.Y)
		end
		local ct = ease((e - 0.35) / 0.35)
		self.Card.Position = UDim2.fromScale(0.95, 0.07 - 0.15 * (1 - ct))
		self.Shine.Offset = Vector2.new(((now * 0.35) % 1.6) - 0.8, 0) -- the shine sweeps, then rests off the word
		self.Embers:Step(now)
		local it = self.Items[self.Cursor]
		if it then
			it.SweepT = it.SweepT or now
			local p = ((now - it.SweepT) % 2.2) / 0.7 -- a glint every couple of seconds
			it.Sweep.Position = UDim2.fromScale(-0.1 + 1.2 * math.min(p, 1), 0)
			it.Sweep.Visible = p < 1
		end
		self.Bout:Step(now)
	end

	return self
end

return MainMenu
]==],
["MapSelect"] = [==[--[[
	MAP SELECT  (StarterPlayerScripts.Duels.MapSelect)   choose the stage for VS CPU or TRAINING
	Comes after both fighter picks. A grid of every fight stage plus RANDOM (TRAINING also offers the
	PRACTICE HALL, first). The big preview on the right shows the highlighted stage: its thumbnail once one is
	uploaded (Maps/<Id>.lua Preview.Thumb), until then its palette drawn as bands, with a note that its art is
	not finished. CONFIRM sends the choice to the server, which checks it against the Maps registry.
	Keys: arrows / WASD / D-pad move, Enter / Z / A confirm, Esc / Backspace / B back to the fighter pick.

	MapSelect.Build(router, stage, net) -> screen object (OnShow(intent), OnKey(key), Step(now))
	  intent "cpuvs" fires Net "VsCpu" (fighter, level, opponent, mapId, rules: router.Rules "Knockout" or nil)
	  intent "trainvs" fires Net "Train" (fighter, opponent, level, mapId)
	router.LastMap remembers the last stage picked (the cursor starts there).
]]
local RS = game:GetService("ReplicatedStorage")
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Scenery = require(RS.Duels:WaitForChild("Scenery"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MapSelect = {}
local C = Kit.C
local COLS = 3

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- the stage drawn small: its thumbnail if uploaded, otherwise its Scenery shapes (as in the arena)
local function preview(parent, map, name, detail)
	local box = Kit.make("Frame", { Name = name, BackgroundColor3 = rgb(map.Palette.Backdrop), ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, parent)
	local thumb = tonumber(map.Preview and map.Preview.Thumb) or 0
	if thumb > 0 then
		local img = Kit.make("ImageLabel", { Name = "Thumb", BackgroundTransparency = 1, Image = "rbxassetid://" .. thumb, ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1) }, box)
		pcall(function()
			img.ResampleMode = Enum.ResamplerMode.Pixelated
		end)
		return box
	end
	-- no thumbnail: the part around the horizon, from the stage's atlas when it has one, else its Scenery shapes
	local art = map.Art
	local W, horizon, MH = art.Sky[3], art.SkyTop, art.Mid[4]
	local top, bottom = math.max(0, horizon - 150), horizon + 30
	local x0, x1 = W * 0.18, W * 0.82
	local offset = { Sky = 0, Mid = horizon - MH, Floor = horizon }
	local atlas = tonumber(art.Atlas) or 0
	if atlas > 0 then
		for i, part in ipairs({ { "Sky", art.Sky }, { "Mid", art.Mid }, { "Floor", art.Floor } }) do
			local r, y = part[2], offset[part[1]]
			local img = Kit.make("ImageLabel", { Name = "Atlas" .. part[1], BackgroundTransparency = 1, Image = "rbxassetid://" .. atlas, ImageRectOffset = Vector2.new(r[1], r[2]), ImageRectSize = Vector2.new(r[3], r[4]), ZIndex = (parent.ZIndex or 1) + i,
				Position = UDim2.fromScale(-x0 / (x1 - x0), (y - top) / (bottom - top)), Size = UDim2.fromScale(r[3] / (x1 - x0), r[4] / (bottom - top)) }, box)
			pcall(function()
				img.ResampleMode = Enum.ResamplerMode.Pixelated
			end)
		end
		return box
	end
	for _, r in ipairs(Scenery.Rects(map, detail or 3)) do
		local y = r.Y + offset[r.Layer]
		local yA, yB = math.max(y, top), math.min(y + r.H, bottom)
		local xA, xB = math.max(r.X, x0), math.min(r.X + r.W, x1)
		if yB > yA and xB > xA then
			Kit.make("Frame", { Name = "Px", BorderSizePixel = 0, BackgroundColor3 = rgb(r.Color), BackgroundTransparency = r.T, ZIndex = (parent.ZIndex or 1) + r.Z + (r.Layer == "Mid" and 3 or (r.Layer == "Floor" and 6 or 0)),
				Position = UDim2.fromScale((xA - x0) / (x1 - x0), (yA - top) / (bottom - top)), Size = UDim2.fromScale((xB - xA) / (x1 - x0) + 0.002, (yB - yA) / (bottom - top) + 0.002) }, box)
		end
	end
	return box
end

function MapSelect.Build(router, stage, net)
	local self = { Cursor = 1, Intent = "cpuvs", Tiles = {}, Entries = {}, Locked = false }
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.86) })
	Kit.header(box, { Title = "CHOOSE A STAGE", Icon = "Map", X = 0.03, Y = 0.03, Height = 0.06, Width = 0.5, NoRule = true, Aspect = (0.9 * 16) / (0.86 * 9) })
	Kit.make("Frame", { Name = "Rule", BorderSizePixel = 0, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.03, 0.11), Size = UDim2.fromScale(0.94, 0.006) }, box)
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.14), Size = UDim2.fromScale(0.5, 0.72) }, box)
	local side = Kit.make("Frame", { Name = "Preview", BackgroundTransparency = 1, Position = UDim2.fromScale(0.56, 0.14), Size = UDim2.fromScale(0.41, 0.72) }, box)
	local bigHolder = Kit.make("Frame", { Name = "Big", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 0.56) }, side)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, bigHolder)
	local nameL = Kit.text(side, { Name = "MapName", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.6), Size = UDim2.fromScale(1, 0.09) })
	local tagL = Kit.text(side, { Name = "Tagline", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.71), Size = UDim2.fromScale(1, 0.06) })
	local noteL = Kit.text(side, { Name = "ArtNote", Text = "", TextColor3 = C.Gold, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.12) })
	local hint = Kit.text(box, { Name = "Hint", Text = "ENTER  CONFIRM     ESC  BACK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.9), Size = UDim2.fromScale(0.4, 0.045) })
	Kit.cap(tagL, 20)
	Kit.cap(noteL, 18)
	Kit.cap(hint, 20)
	local confirm = Kit.make("TextButton", { Name = "Btn_CONFIRM", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.74, 0.885), Size = UDim2.fromScale(0.23, 0.08) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, confirm)
	Kit.text(confirm, { Name = "Label", Text = "FIGHT!", Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.52, 0.885), Size = UDim2.fromScale(0.2, 0.08) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	self.Hint = hint
	local big

	local function entries(intent)
		local list = {}
		for _, m in ipairs(Maps.List({ Training = intent == "trainvs" })) do
			if m.Training then
				table.insert(list, 1, { Id = m.Id, Map = m })
			else
				table.insert(list, { Id = m.Id, Map = m })
			end
		end
		table.insert(list, { Id = "Random" })
		return list
	end

	local function rebuild()
		for _, t in ipairs(self.Tiles) do
			t.Button:Destroy()
		end
		self.Tiles = {}
		local rows = math.ceil(#self.Entries / COLS)
		local cw, ch = 1 / COLS, 1 / math.max(rows, 3)
		for i, e in ipairs(self.Entries) do
			local col, row = (i - 1) % COLS, (i - 1) // COLS
			local b = Kit.make("TextButton", { Name = "Map_" .. e.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(col * cw + 0.01, row * ch + 0.01), Size = UDim2.fromScale(cw - 0.02, ch - 0.02) }, grid)
			local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, b)
			local pic = Kit.make("Frame", { Name = "Pic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.72) }, b)
			if e.Map then
				preview(pic, e.Map, "Mini")
			else
				Kit.make("Frame", { Name = "Mini", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 1) }, pic)
				Kit.text(pic, { Name = "Mark", Text = "?", TextColor3 = C.Gold, Position = UDim2.fromScale(0.35, 0.15), Size = UDim2.fromScale(0.3, 0.7) })
			end
			Kit.cap(Kit.text(b, { Name = "Label", Text = e.Map and e.Map.Name or "RANDOM", Position = UDim2.fromScale(0.04, 0.76), Size = UDim2.fromScale(0.92, 0.2) }), 15)
			b.MouseEnter:Connect(function()
				if not self.Locked and self.Cursor ~= i then
					self:SetCursor(i)
				end
			end)
			b.Activated:Connect(function()
				if self.Locked then
					return
				end
				if self.Cursor ~= i then
					self:SetCursor(i)
				end
				self:Confirm()
			end)
			self.Tiles[i] = { Button = b, Edge = edge }
		end
	end

	function self:SetCursor(i, quiet)
		self.Cursor = math.clamp(i, 1, #self.Entries)
		for j, t in ipairs(self.Tiles) do
			t.Edge.Color = j == self.Cursor and C.Gold or C.Ink
			t.Edge.Thickness = 3
		end
		if big then
			big:Destroy()
		end
		local e = self.Entries[self.Cursor]
		if e.Map then
			big = preview(bigHolder, e.Map, "Stage", 2)
			nameL.Text = e.Map.Name
			tagL.Text = string.upper(e.Map.Tagline or "")
			local art = (tonumber(e.Map.Art.Atlas) or 0) > 0
			noteL.Text = art and "" or "ART IN PROGRESS: STAND-IN SCENERY UNTIL THIS STAGE'S PAINTED ART IS UPLOADED."
		else
			big = Kit.make("Frame", { Name = "Stage", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 1) }, bigHolder)
			Kit.text(big, { Name = "Mark", Text = "?", TextColor3 = C.Gold, Position = UDim2.fromScale(0.4, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
			nameL.Text = "RANDOM"
			tagL.Text = "ANY OF THE FIGHT STAGES"
			noteL.Text = ""
		end
		if not quiet then
			UISound.Play("Hover")
		end
	end

	function self:Move(dx, dy)
		local n = #self.Entries
		local i = self.Cursor + dx + dy * COLS
		if i < 1 or i > n then
			i = dy ~= 0 and self.Cursor or ((i - 1) % n + 1)
		end
		self:SetCursor(i)
	end

	function self:Confirm()
		local e = self.Entries[self.Cursor]
		if not e or self.Locked then
			return
		end
		self.Locked = true
		UISound.Play("Select")
		router.LastMap = e.Id
		if self.Intent == "trainvs" then
			net:FireServer("Train", router.Chosen, router.Opponent, router.CpuLevel, e.Id)
		else
			net:FireServer("VsCpu", router.Chosen, router.CpuLevel, router.Opponent, e.Id, router.Rules == "Knockout" and "Knockout" or nil)
		end
	end

	function self:Back()
		UISound.Play("Back")
		router.Go("Select", self.Intent)
	end

	function self:OnShow(intent)
		self.Intent = intent == "trainvs" and "trainvs" or "cpuvs"
		self.Locked = false
		self.Entries = entries(self.Intent)
		rebuild()
		local start = 1
		for i, e in ipairs(self.Entries) do
			if e.Id == router.LastMap then
				start = i
			end
		end
		self:SetCursor(start, true)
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
		local t = self.Tiles[self.Cursor]
		if t and not self.Locked then
			t.Edge.Thickness = (math.floor(now * 4) % 2 == 0) and 4 or 6 -- the cursor pulses in two hard steps
		end
	end

	confirm.Activated:Connect(function()
		self:Confirm()
	end)
	back.Activated:Connect(function()
		if not self.Locked then
			self:Back()
		end
	end)
	return self
end

return MapSelect
]==],
["MatchLink"] = [==[--[[
	MATCH LINK  (StarterPlayerScripts.Duels.MatchLink)   which match instance this machine is in
	The server runs many matches side by side (MatchManager); ours is player attribute MatchId (0 = none) and
	its state is the attributes of workspace.DuelMatches.<id> (DuelPhase, DuelRound, DuelWins1, ...). Its stage
	sits at MatchX on the X axis: the camera, the arena art and the fighters are drawn relative to it.

	MatchLink.Id() -> id   MatchLink.OriginX() -> studs   MatchLink.Folder() -> folder | nil
	MatchLink.Get(name, default) -> our match's attribute   MatchLink.Mine(instance) -> bool (body or shot)
	MatchLink.Fighters() -> { models in our match }   MatchLink.Fighter(slot) -> model | nil
]]
local Players = game:GetService("Players")

local MatchLink = {}

local function me()
	return Players.LocalPlayer
end

function MatchLink.Id()
	local p = me()
	return p and p:GetAttribute("MatchId") or 0
end

function MatchLink.OriginX()
	local p = me()
	return p and p:GetAttribute("MatchX") or 0
end

function MatchLink.Folder()
	local id = MatchLink.Id()
	if id == 0 then
		return nil
	end
	local root = workspace:FindFirstChild("DuelMatches")
	return root and root:FindFirstChild(tostring(id)) or nil
end

function MatchLink.Get(name, default)
	local f = MatchLink.Folder()
	local v = f and f:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

function MatchLink.Mine(inst)
	local id = MatchLink.Id()
	return id ~= 0 and inst:GetAttribute("MatchId") == id
end

function MatchLink.Fighters()
	local out = {}
	if MatchLink.Id() == 0 then
		return out
	end
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Fighter") and MatchLink.Mine(m) then
			table.insert(out, m)
		end
	end
	return out
end

function MatchLink.Fighter(slot)
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Slot") == slot then
			return m
		end
	end
	return nil
end

return MatchLink
]==],
["MatchScreens"] = [==[--[[
	MATCH SCREENS  (StarterPlayerScripts.Duels.MatchScreens)   the match's cinematic moments, over the fight
	All driven by the server's match attributes (see server Match), so both players see the same beats:
	  VERSUS   before round 1 of a new match: the screen splits on a diagonal, both fighters' full showcase art
	           slides in from their sides with name and title, "VS" slams down in the middle (any key skips it)
	  ROUND    "ROUND 2" / "FINAL ROUND" drops in, then "FIGHT!" flashes as control is handed over
	  ROUND END "K.O." / "PERFECT" / "TIME" / "DRAW", and who took the round
	  RESULTS  the winner's art in their victory pose, "<NAME> WINS", both players' max combo and damage,
	           and REMATCH / CHARACTERS / MAIN MENU (online, the rematch waits for both players)

	MatchScreens.Build(hud, router, net)   MatchScreens.Step(now)
	MatchScreens.Locked() -> true while the fighters may not move (intro, round end, results)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local MatchScreens = {}
local C = DuelConfig.Ui
local R = DuelConfig.Rounds
local ui = {}
local router, net
local shownMatch, skipVs = -1, false

-- our match instance's attributes (DuelPhase, DuelRound, ...) and bodies
local wsa = MatchLink.Get
local bodyIn = MatchLink.Fighter

function MatchScreens.Locked()
	local p = wsa("DuelPhase", "none")
	return p == "intro" or p == "over"
end

local function bigText(parent, props)
	local t = Kit.text(parent, props)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 5 }, t)
	return t
end

function MatchScreens.Build(hud, r, remote)
	router, net = r, remote
	ui.Hud = hud
	local root = Kit.make("Frame", { Name = "Match", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 25 }, hud)
	ui.Root = root
	-- VERSUS
	local vs = Kit.make("Frame", { Name = "Versus", BackgroundColor3 = C.Ink, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 25, ClipsDescendants = true }, root)
	ui.Vs = vs
	ui.VsHalf = {}
	for slot = 1, 2 do
		local right = slot == 2
		local half = Kit.make("Frame", { Name = "Half" .. slot, BackgroundColor3 = right and C.Navy or C.Plum, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(right and 0.75 or 0.25, 0.5), Size = UDim2.fromScale(0.62, 1.6), Rotation = 12, ZIndex = 25, ClipsDescendants = true }, vs)
		Kit.make("UIGradient", { Rotation = right and 180 or 0, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 110, 140)) }, half)
		local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = right and C.Cyan or C.Red, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 0 or 1, 0), Size = UDim2.fromScale(0.025, 1), ZIndex = 26 }, half)
		local art = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(right and 0.78 or 0.22, 0.95), Size = UDim2.fromScale(0.42, 0.85), ZIndex = 26 }, vs)
		local name = bigText(vs, { Name = "Name" .. slot, Text = "", TextColor3 = C.Paper, ZIndex = 28, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 0.96 or 0.04, 0.08), Size = UDim2.fromScale(0.4, 0.1), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left })
		local title = Kit.text(vs, { Name = "Title" .. slot, Text = "", TextColor3 = C.Gold, ZIndex = 28, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 0.96 or 0.04, 0.19), Size = UDim2.fromScale(0.36, 0.04), TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		ui.VsHalf[slot] = { Half = half, Edge = edge, ArtBox = art, Name = name, Title = title }
	end
	ui.VsMark = bigText(vs, { Name = "VS", Text = "VS", TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.2, 0.2) })
	ui.VsStage = Kit.text(vs, { Name = "Stage", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.4, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.VsSkip = Kit.text(vs, { Name = "Skip", Text = "ANY KEY: SKIP", TextColor3 = C.Dim, ZIndex = 29, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.2, 0.025) })
	-- banners
	ui.Banner = bigText(root, { Name = "Banner", Text = "", Visible = false, TextColor3 = C.Paper, ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.13) })
	ui.BannerScale = Kit.make("UIScale", { Scale = 1 }, ui.Banner)
	ui.Sub = Kit.text(root, { Name = "Sub", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.4, 0.04), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- RESULTS: who won (and whether that is you), the winner in a spotlight, the match stats, what next
	local res = Kit.make("Frame", { Name = "Results", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.18, Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 31 }, root)
	ui.Res = res
	ui.ResOutcome = Kit.text(res, { Name = "Outcome", Text = "", TextColor3 = C.Gold, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.075), Size = UDim2.fromScale(0.4, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1.2, 0.16), Rotation = -4, ZIndex = 31 }, res)
	ui.ResBand = band
	ui.ResBandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), Size = UDim2.fromScale(1.2, 0.012), Rotation = -4, ZIndex = 31 }, res)
	ui.ResWinner = bigText(res, { Name = "Winner", Text = "", TextColor3 = C.Paper, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.7, 0.1), Rotation = -4 })
	-- a stepped pixel spotlight behind the winner, in their colour
	local spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Position = UDim2.fromScale(0.07, 0.32), Size = UDim2.fromScale(0.4, 0.66), ZIndex = 31 }, res)
	ui.ResBeam = {}
	for k = 0, 6 do
		local strip = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.88 - k * 0.05, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, k / 7), Size = UDim2.fromScale(0.4 + k * 0.09, 1 / 7), ZIndex = 31 }, spot)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.15), NumberSequenceKeypoint.new(0.75, 0.15), NumberSequenceKeypoint.new(1, 1) }) }, strip)
		ui.ResBeam[k + 1] = strip
	end
	ui.ResArt = Kit.make("Frame", { Name = "ArtBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.27, 0.95), Size = UDim2.fromScale(0.36, 0.62), ZIndex = 32 }, res)
	-- MATCH STATS: a small table, the winner's row marked in gold
	local stats = Kit.panel(res, { Name = "Stats", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromScale(0.52, 0.35), Size = UDim2.fromScale(0.4, 0.27), ZIndex = 32 })
	ui.ResStats = stats
	ui.StatsMat = Kit.shrine(stats, 6)
	Kit.text(stats, { Name = "Head", Text = "MATCH STATS", TextColor3 = Kit.Brass, ZIndex = 33, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.07), Size = UDim2.fromScale(0.6, 0.11) })
	ui.ResRows = {}
	for row = 2, 3 do
		local band2 = Kit.make("Frame", { Name = "Row" .. row, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Position = UDim2.fromScale(0.03, 0.43 + (row - 2) * 0.27), Size = UDim2.fromScale(0.94, 0.23), ZIndex = 32 }, stats)
		ui.ResRows[row - 1] = Kit.make("Frame", { Name = "Win", BackgroundColor3 = C.Gold, Visible = false, Size = UDim2.fromScale(0.012, 1), ZIndex = 33 }, band2)
	end
	ui.Stats = {}
	for row = 1, 3 do
		for col = 1, 3 do
			local y = row == 1 and 0.25 or (0.46 + (row - 2) * 0.27)
			local t = Kit.text(stats, { Name = "S" .. row .. col, Text = "", ZIndex = 33, TextColor3 = row == 1 and C.Dim or C.Paper, Position = UDim2.fromScale(0.06 + (col - 1) * 0.31, y), Size = UDim2.fromScale(0.28, row == 1 and 0.1 or 0.17), TextXAlignment = col == 1 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center })
			Kit.cap(t, row == 1 and 18 or 30)
			ui.Stats[row * 10 + col] = t
		end
	end
	ui.Stats[11].Text = "FIGHTER"
	ui.Stats[12].Text = "MAX COMBO"
	ui.Stats[13].Text = "DAMAGE"
	ui.ResButtons = {}
	local function button(label, y, fn, primary)
		local base = primary and C.Red or Kit.Wood
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = base, Position = UDim2.fromScale(0.52, y), Size = UDim2.fromScale(0.4, 0.07), ZIndex = 32 }, res)
		Kit.make("UIStroke", { Color = primary and C.Gold or Color3.fromRGB(120, 84, 52), Thickness = 3 }, b)
		local l = Kit.text(b, { Name = "Label", Text = label, ZIndex = 33, Position = UDim2.fromScale(0.06, 0.25), Size = UDim2.fromScale(0.88, 0.5) })
		b.MouseEnter:Connect(function()
			b.BackgroundColor3 = primary and C.Red:Lerp(C.Gold, 0.25) or Kit.LacquerDark
			UISound.Play("Hover")
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundColor3 = base
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b, l)
		end)
		table.insert(ui.ResButtons, { B = b, Y = y })
		return b
	end
	ui.Rematch = button("REMATCH", 0.68, function(_, l)
		local res = Players.LocalPlayer:GetAttribute("ArcadeResult") or ""
		if res == "won" or res == "lost" then
			net:FireServer("ArcadeNext") -- ARCADE: the next stage, or this one again
			l.Text = "GET READY..."
		elseif res ~= "clear" then
			net:FireServer("Rematch")
			l.Text = "WAITING..."
		end
	end, true)
	ui.ArcadeLine = Kit.text(res, { Name = "ArcadeLine", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 33, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.6, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	button("CHARACTERS", 0.76, function()
		net:FireServer("Leave")
		router.Go("Select", router.LastIntent or "fight")
	end)
	button("MAIN MENU", 0.84, function()
		router.ToHome()
	end)
	return root
end

local function setArt(box, key, n, mirrored)
	if ui[key] then
		FighterArt.Set(ui[key], n)
	else
		ui[key] = FighterArt.Sprite(box, n, { Name = "Art", ZIndex = 27, Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 1) }, nil, mirrored)
	end
end

function MatchScreens.Skip()
	skipVs = true
end

local lastPhase, lastAt = nil, nil
local function banner(text, color, sub)
	ui.Banner.Text = text
	ui.Banner.TextColor3 = color
	ui.Banner.Visible = true
	ui.Sub.Text = sub or ""
	ui.Sub.Visible = sub ~= nil
	Kit.anim(0.22, function(t)
		ui.BannerScale.Scale = 2.2 - 1.2 * t
		ui.Banner.TextTransparency = 1 - t
	end)
end

function MatchScreens.Step(now)
	if not ui.Root then
		return
	end
	local phase = wsa("DuelPhase", "none")
	local at = wsa("DuelPhaseAt", 0)
	local t = DuelConfig.Now() - at
	local matchId = wsa("DuelMatchId", 0)
	local active = phase == "intro" or phase == "fight" or phase == "ko" or phase == "over"
	-- VERSUS (round 1 of a new match)
	local round = wsa("DuelRound", 1)
	local showVs = active and phase == "intro" and round == 1 and t < R.VersusTime and not skipVs
	if phase == "intro" and round == 1 and matchId ~= shownMatch then
		shownMatch = matchId
		skipVs = false
		showVs = t < R.VersusTime
		for slot = 1, 2 do
			local m = bodyIn(slot)
			local n = m and m:GetAttribute("FighterId") or slot
			local rr = DuelConfig.Roster[n]
			local h = ui.VsHalf[slot]
			h.Name.Text = rr.Name
			h.Name.TextColor3 = rr.Accent
			-- shop cosmetics: a BANNER colours their half, a TITLE replaces the fighter's line
			local banner = m and DuelConfig.ShopById[m:GetAttribute("Banner") or ""]
			local title = m and DuelConfig.ShopById[m:GetAttribute("Title") or ""]
			h.Half.BackgroundColor3 = banner and banner.Color or (slot == 2 and C.Navy or C.Plum)
			h.Title.Text = title and title.Name or rr.Title:upper()
			h.Edge.BackgroundColor3 = rr.Accent
			setArt(h.ArtBox, "VsArt" .. slot, n, slot == 2)
		end
		UISound.Play("Confirm")
	end
	ui.Vs.Visible = showVs
	local me = Players.LocalPlayer
	local stage, stages = me:GetAttribute("ArcadeStage") or 0, me:GetAttribute("ArcadeStages") or 0
	ui.VsStage.Visible = stage > 0
	ui.VsStage.Text = stage > 0 and (stage == stages and "ARCADE  FINAL STAGE" or ("ARCADE  STAGE " .. stage .. " / " .. stages)) or ""
	if showVs then
		local k = math.clamp(t / 0.35, 0, 1)
		local e = 1 - (1 - k) ^ 3
		for slot = 1, 2 do
			local h = ui.VsHalf[slot]
			local dir = slot == 1 and -1 or 1
			h.Half.Position = UDim2.fromScale((slot == 1 and 0.25 or 0.75) + dir * (1 - e) * 0.8, 0.5)
			h.ArtBox.Position = UDim2.fromScale((slot == 1 and 0.22 or 0.78) + dir * (1 - e) * 0.6 + dir * t * 0.01, 0.95)
		end
		local slam = math.clamp((t - 0.35) / 0.15, 0, 1)
		ui.VsMark.Visible = t > 0.35
		ui.VsMark.Size = UDim2.fromScale(0.2 * (2.5 - 1.5 * slam), 0.2 * (2.5 - 1.5 * slam))
		ui.VsMark.Rotation = math.sin(now * 30) * 3 * (1 - slam)
	end
	-- banners
	if phase ~= lastPhase or at ~= lastAt then
		lastPhase, lastAt = phase, at
		ui.Banner.Visible, ui.Sub.Visible = false, false
		if phase == "ko" then
			local res = wsa("DuelResult", "KO")
			local w = wsa("DuelRoundWinner", 0)
			local wm = w > 0 and bodyIn(w)
			local who = wm and DuelConfig.Roster[wm:GetAttribute("FighterId") or 1].Name or nil
			local label = ({ KO = "K.O.", PERFECT = "PERFECT", TIME = "TIME", DRAW = "DRAW" })[res] or res
			banner(label, res == "PERFECT" and C.Gold or C.Red, who and (who .. " TAKES THE ROUND") or "NO ONE TAKES IT")
			UISound.Play((res == "KO" or res == "PERFECT") and "Ko" or "Confirm")
		end
	end
	if phase == "intro" then
		local roundStart = round == 1 and R.VersusTime or 0
		local into = t - roundStart
		if into >= 0 then
			local need = wsa("DuelRoundsToWin", 2)
			local final = wsa("DuelWins1", 0) == need - 1 and wsa("DuelWins2", 0) == need - 1
			local text = final and "FINAL ROUND" or ("ROUND " .. round)
			if into < R.IntroTime - 0.5 then
				if ui.Banner.Text ~= text or not ui.Banner.Visible then
					banner(text, C.Paper)
					UISound.Play("Round")
				end
			elseif ui.Banner.Text ~= "FIGHT!" then
				banner("FIGHT!", C.Gold)
				UISound.Play("Fight")
			end
		end
	elseif phase == "fight" then
		if ui.Banner.Text == "FIGHT!" and t > 0.6 then
			ui.Banner.Visible = false
		end
	end
	-- RESULTS
	local over = phase == "over"
	if over and not ui.Res.Visible then
		local w = wsa("DuelWinner", 1)
		local wm = bodyIn(w)
		local n = wm and wm:GetAttribute("FighterId") or 1
		local rr = DuelConfig.Roster[n]
		local me = Players.LocalPlayer:GetAttribute("Slot")
		ui.ResWinner.Text = rr.Name .. " WINS" .. ((me == w) and "!" or "")
		local mine = me == 1 or me == 2
		ui.ResOutcome.Text = not mine and "MATCH OVER" or (me == w and "VICTORY" or "DEFEAT")
		ui.ResOutcome.TextColor3 = not mine and C.Paper or (me == w and C.Gold or C.Red)
		local banner = wm and DuelConfig.ShopById[wm:GetAttribute("Banner") or ""]
		ui.ResBand.BackgroundColor3 = banner and banner.Color or rr.Accent
		for _, b in ipairs(ui.ResBeam) do
			b.BackgroundColor3 = rr.Accent
		end
		for i, mark in ipairs(ui.ResRows) do
			mark.Visible = i == w
		end
		setArt(ui.ResArt, "ResArtRec", n, false)
		FighterArt.Play(ui.ResArtRec, "victory")
		for slot = 1, 2 do
			local m = bodyIn(slot)
			local nm = m and DuelConfig.Roster[m:GetAttribute("FighterId") or 1].Name or "-"
			ui.Stats[(slot + 1) * 10 + 1].Text = nm
			ui.Stats[(slot + 1) * 10 + 2].Text = tostring(wsa("DuelMaxCombo" .. slot, 0))
			ui.Stats[(slot + 1) * 10 + 3].Text = tostring(math.floor(wsa("DuelDamage" .. slot, 0)))
		end
		ui.Rematch.Label.Text = "REMATCH"
		-- entrance: the band sweeps across, the outcome drops in, the stats and buttons slide in from the right
		local quick = Kit.ReduceMotion
		Kit.anim(quick and 0.01 or 0.4, function(k)
			ui.ResBand.Size = UDim2.fromScale(1.2 * k, 0.16)
			ui.ResBandEdge.Size = UDim2.fromScale(1.2 * k, 0.012)
			ui.ResOutcome.Position = UDim2.fromScale(0.5, 0.075 - 0.06 * (1 - k))
			ui.ResStats.Position = UDim2.fromScale(0.52 + 0.5 * (1 - k), 0.35)
		end)
		for i, rb in ipairs(ui.ResButtons) do
			Kit.anim(quick and 0.01 or (0.35 + i * 0.08), function(k)
				local kk = math.clamp(k * (1 + i * 0.25) - i * 0.25, 0, 1)
				rb.B.Position = UDim2.fromScale(0.52 + 0.5 * (1 - kk), rb.Y)
			end)
		end
		-- the fight HUD and the touch buttons step aside for the results
		local top = ui.Hud and ui.Hud:FindFirstChild("Top")
		if top then
			top.Visible = false
		end
		local touch = ui.Hud and ui.Hud:FindFirstChild("Touch")
		if touch and touch.Visible then
			touch.Visible = false
			ui.TouchHidden = touch
		end
		UISound.Play("Confirm")
	end
	if ui.Res.Visible and not over then -- results closed: the HUD comes back
		local top = ui.Hud and ui.Hud:FindFirstChild("Top")
		if top then
			top.Visible = true
		end
		if ui.TouchHidden then
			ui.TouchHidden.Visible = true
			ui.TouchHidden = nil
		end
	end
	ui.Res.Visible = over
	if over then
		-- ARCADE: the first button moves the run on
		local res = me:GetAttribute("ArcadeResult") or ""
		local busy = ui.Rematch.Label.Text == "WAITING..." or ui.Rematch.Label.Text == "GET READY..."
		ui.ArcadeLine.Visible = res ~= ""
		if res == "won" then
			ui.ArcadeLine.Text = "STAGE " .. stage .. " / " .. stages .. " CLEARED"
			if not busy then
				ui.Rematch.Label.Text = "NEXT FIGHT"
			end
		elseif res == "lost" then
			ui.ArcadeLine.Text = "STAGE " .. stage .. " / " .. stages .. ": TRY AGAIN?"
			if not busy then
				ui.Rematch.Label.Text = "CONTINUE"
			end
		elseif res == "clear" then
			ui.ArcadeLine.Text = "ARCADE CLEAR!  +" .. DuelConfig.Shop.Rewards.Arcade .. " COINS"
			ui.Rematch.Label.Text = "ARCADE CLEAR!"
		end
	end
	if over then
		local me = Players.LocalPlayer:GetAttribute("Slot") or 0
		local other = 3 - me
		if wsa("DuelRematch" .. me, false) then
			ui.Rematch.Label.Text = wsa("DuelRematch" .. other, false) and "STARTING..." or "WAITING..."
		end
	end
end

return MatchScreens
]==],
["Menu"] = [==[--[[
	MENU  (StarterPlayerScripts.Duels.Menu)   - the router between every screen around the duel
	  Main       MainMenu (logo, PLAY / CHARACTERS / TRAINING / SETTINGS / CREDITS, big fighter)
	  Select     CharacterSelect (4 x 3 roster, big animated fighter, info panel)
	  Settings   SettingsScreen: AUDIO volumes and CONTROLS (rebind every key; saved per player)
	  Credits    who made it
	  Progress   ProgressScreen: level, daily / weekly missions (REROLL), login gifts, mastery
	  Waiting    both places taken: you are in line (CANCEL leaves it)
	  Game       in the arena: the fight HUD; the pause button (or the Pause key) opens the PAUSE menu over it
	             (RESUME, RESET POSITIONS / CPU MODE / CPU LEVEL / INFINITE METER / TRAINING DATA / HITBOXES in training,
	             CONTROLS, QUIT TO MENU)
	Screens change behind a pixel wipe (bars sweep across, the screen swaps under them, they sweep off).
	While a menu is up the camera pans slowly so the arena layers slide past each other (parallax).
	The server decides who fights: the client only sends Net "Pick" n / "Leave" and follows "Queued" / "Entered"
	("Busy": no free match instance; "DataWarning": the profile did not load, nothing will be saved).

	Menu.Init(net)   Menu.Go(name, arg)   Menu.CameraOffset(now) -> Vector3 (Main.client feeds it to CameraRig)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CombatHud = require(script.Parent:WaitForChild("CombatHud"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MainMenu = require(script.Parent:WaitForChild("MainMenu"))
local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Fx = require(script.Parent:WaitForChild("Fx"))
local MatchScreens = require(script.Parent:WaitForChild("MatchScreens"))
local IntroScene = require(script.Parent:WaitForChild("IntroScene"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local TrainingPanel = require(script.Parent:WaitForChild("TrainingPanel"))
local DuelMusic = require(script.Parent:WaitForChild("DuelMusic"))
local ShopScreen = require(script.Parent:WaitForChild("ShopScreen"))
local MapSelect = require(script.Parent:WaitForChild("MapSelect"))
local ProgressScreen = require(script.Parent:WaitForChild("ProgressScreen"))
local ProfileScreen = require(script.Parent:WaitForChild("ProfileScreen"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))
local OnlineWait = require(script.Parent:WaitForChild("OnlineWait"))
local BoardScreen = require(script.Parent:WaitForChild("BoardScreen"))

local Input = require(script.Parent:WaitForChild("Input"))

local Menu = { Current = nil, Chosen = 1, Screens = {}, Busy = false, Paused = false, CpuLevel = DuelConfig.Ai.Default, LastIntent = "fight" }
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
local function buildShop()
	local f, st = screen("Shop", 0.4)
	return f, ShopScreen.Build(Menu, st, net)
end

local function buildProgress()
	local f, st = screen("Progress", 0.4)
	return f, ProgressScreen.Build(Menu, st, net)
end

local function buildProfile()
	local f, st = screen("Profile", 0.4)
	return f, ProfileScreen.Build(Menu, st)
end

local function buildBoards()
	local f, st = screen("Boards", 0.4)
	return f, BoardScreen.Build(Menu, st, net)
end

local function buildMaps()
	local f, st = screen("MapSelect", 0.35)
	return f, MapSelect.Build(Menu, st, net)
end

local function buildSettings()
	local f, st = screen("Settings", 0.4)
	return f, SettingsScreen.Build(Menu, st, net)
end

-- PLAY: large mode panels (two rows of three). Each says what it is in one line; the CPU level toggle under
-- them is used by VS CPU and KNOCKOUT. The last mode you chose is framed in gold when you come back.
Menu.Rules = "Duel" -- the ruleset VS CPU plays: "Duel" or "Knockout" (MapSelect sends it)
Menu.PlayModes = {
	{ Id = "Arcade", Label = "ARCADE", Icon = "Trophy", Color = "Gold", Ink = true, Text = DuelConfig.Arcade.Stages .. " RIVALS IN A ROW" },
	{ Id = "Cpu", Label = "VS CPU", Icon = "Fight", Color = "Red", Text = "BEST OF 3 VS A CPU" },
	{ Id = "Knockout", Label = "KNOCKOUT", Icon = "Rise", Color = "Plum", Text = DuelConfig.Knockout.Lives .. " LIVES: KNOCK THEM OFF" },
	{ Id = "Online", Label = "ONLINE DUEL", Icon = "Select", Color = "Navy", Text = "FIGHT A REAL PLAYER" },
	{ Id = "Train", Label = "TRAINING", Icon = "Train", Color = "Coal", Text = "PRACTISE YOUR COMBOS" },
	{ Id = "Tutorial", Label = "TUTORIAL", Icon = "Tutorial", Color = "Coal", Text = "LEARN EVERY MOVE" },
}
local function buildPlay()
	local f, st = screen("Play", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.8) })
	Kit.header(box, { Title = "PLAY", Icon = "Fight", X = 0.04, Y = 0.04, Height = 0.07, Width = 0.4, Aspect = (0.78 * 16) / (0.8 * 9) })
	local panels = {}
	local function frameLast()
		for id, p in pairs(panels) do
			local on = id == Menu.LastMode
			p.Stroke.Color = on and C.Gold or C.Ink
			p.Stroke.Thickness = on and 4 or 3
		end
	end
	for i, mode in ipairs(Menu.PlayModes) do
		local c, r = (i - 1) % 3, math.floor((i - 1) / 3)
		local col = C[mode.Color] or C.Coal
		local b = Kit.make("TextButton", { Name = "Btn_" .. mode.Label:gsub("%W", ""), Text = "", AutoButtonColor = false, BackgroundColor3 = col:Lerp(C.Ink, 0.55), Position = UDim2.fromScale(0.04 + c * 0.31, 0.16 + r * 0.33), Size = UDim2.fromScale(0.29, 0.3) }, box)
		local stroke = Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		local scale = Kit.make("UIScale", { Scale = 1 }, b)
		local band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = col, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.fromScale(1, 0.56) }, b)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 160, 180)) }, band)
		-- slanted light stripes across the band, and the mode's big icon
		for k = 0, 2 do
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55 + k * 0.14, 0.5), Size = UDim2.fromScale(0.05, 1.6), Rotation = 20 }, band)
		end
		Kit.icon(band, mode.Icon, mode.Ink and C.Ink or C.Paper, { Name = "Art", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.4, 0.7) })
		local label = Kit.text(b, { Name = "Label", Text = mode.Label, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.6), Size = UDim2.fromScale(0.88, 0.15) })
		Kit.text(b, { Name = "Desc", Text = mode.Text, TextColor3 = C.Paper, TextTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.8), Size = UDim2.fromScale(0.88, 0.1) })
		panels[mode.Id] = { B = b, Stroke = stroke }
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
			label.TextColor3 = C.Gold
			Kit.anim(0.1, function(t)
				scale.Scale = 1 + 0.04 * t
			end)
		end)
		b.MouseLeave:Connect(function()
			label.TextColor3 = C.Paper
			scale.Scale = 1
		end)
		b.Activated:Connect(function()
			UISound.Play("Confirm")
			Menu.LastMode = mode.Id
			frameLast()
			if mode.Id == "Arcade" then
				Menu.Go("Select", "arcade")
			elseif mode.Id == "Cpu" or mode.Id == "Knockout" then
				Menu.Rules = mode.Id == "Knockout" and "Knockout" or "Duel"
				Menu.Go("Select", "cpu")
			elseif mode.Id == "Online" then
				Menu.Go("Select", "fight")
			elseif mode.Id == "Train" then
				Menu.Go("Select", "train")
			else
				Menu.StartTutorial()
			end
		end)
	end
	local lvl = plainButton(box, "CPU LEVEL: NORMAL", UDim2.fromScale(0.35, 0.9), UDim2.fromScale(0.34, 0.075), C.Navy)
	lvl.Name = "Btn_LEVEL"
	local back = plainButton(box, "BACK", UDim2.fromScale(0.75, 0.9), UDim2.fromScale(0.2, 0.075))
	local function show()
		lvl.Label.Text = "CPU LEVEL: " .. string.upper(Menu.CpuLevel)
	end
	show()
	lvl.Activated:Connect(function()
		local order = DuelConfig.Ai.Order
		Menu.CpuLevel = order[(table.find(order, Menu.CpuLevel) or 1) % #order + 1]
		UISound.Play("Select")
		show()
	end)
	back.Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	return f, {
		OnShow = function()
			show()
			frameLast()
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Menu.Go("Main")
			end
		end,
	}
end

local function buildCredits()
	local f, st = screen("Credits", 0.4)
	local box = Kit.panel(st, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.46, 0.8) })
	local aspect = (0.46 * 16) / (0.8 * 9)
	Kit.header(box, { Title = "CREDITS", Icon = "Credits", Aspect = aspect })
	local lines = {
		{ "GAME AND FIGHTER ART", C.Cyan },
		{ "fretflamingkai", C.Paper },
		{ "PROGRAMMING", C.Cyan },
		{ "fretflamingkai with Claude", C.Paper },
		{ "MADE IN ROBLOX STUDIO", C.Dim },
	}
	local shown = {}
	local y = 0.16
	for i, l in ipairs(lines) do
		local head = l[2] ~= C.Paper
		local t = Kit.text(box, { Name = "Line" .. i, Text = l[1], TextColor3 = l[2], Position = UDim2.fromScale(0.08, y), Size = UDim2.fromScale(0.84, head and 0.035 or 0.05) })
		table.insert(shown, { T = t, X = 0.08 })
		y += head and 0.05 or 0.085
	end
	-- THE ROSTER: every fighter's face drifting past, on a loop
	Kit.text(box, { Name = "RosterKey", Text = "THE ROSTER", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.565), Size = UDim2.fromScale(0.84, 0.03) })
	local clip = Kit.make("Frame", { Name = "Roster", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, ClipsDescendants = true, Position = UDim2.fromScale(0.05, 0.61), Size = UDim2.fromScale(0.9, 0.14) }, box)
	local n = #DuelConfig.Roster
	local fw = 0.14 / (0.9 * aspect) -- a square face, as a share of the strip's width
	local step = fw * 1.18
	local strip = Kit.make("Frame", { Name = "Strip", BackgroundTransparency = 1, Size = UDim2.fromScale(step * n * 2, 1) }, clip)
	for k = 1, n * 2 do
		local id = (k - 1) % n + 1
		local cell = Kit.make("Frame", { Name = "Cell" .. k, BackgroundColor3 = DuelConfig.Roster[id].Accent, BackgroundTransparency = 0.7, Position = UDim2.fromScale((k - 1) / (n * 2), 0.08), Size = UDim2.fromScale(fw / (step * n * 2), 0.84) }, strip)
		local face = FighterArt.Sprite(cell, id, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
		face.Still = true
	end
	local thanks = Kit.text(box, { Name = "Thanks", Text = "THANK YOU FOR PLAYING!", TextColor3 = C.Gold, Position = UDim2.fromScale(0.08, 0.78), Size = UDim2.fromScale(0.84, 0.04) })
	table.insert(shown, { T = thanks, X = 0.08 })
	plainButton(box, "BACK", UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.34, 0.075)).Activated:Connect(function()
		UISound.Play("Back")
		Menu.Go("Main")
	end)
	local loop = step * n -- one full roster, in strip-widths of the clip
	return f, {
		OnShow = function(self)
			self.Enter = true
		end,
		Step = function(self, now)
			if self.Enter then
				self.Enter = false
				self.T0 = Kit.ReduceMotion and now - 10 or now
			end
			local e = now - (self.T0 or now - 10)
			for i, l in ipairs(shown) do -- the lines arrive one after another
				local k = math.clamp((e - 0.1 - i * 0.07) / 0.25, 0, 1)
				k = 1 - (1 - k) ^ 3
				l.T.TextTransparency = 1 - k
				l.T.Position = UDim2.fromScale(l.X + 0.04 * (1 - k), l.T.Position.Y.Scale)
			end
			local x = -((now * 0.04) % loop)
			strip.Position = UDim2.fromScale(math.floor(x * 400) / 400, 0) -- in pixel-ish steps
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				Menu.Go("Main")
			end
		end,
	}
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
	CombatHud.Build(hud)
	TrainingPanel.Build(hud)
	TouchControls.Build(hud)
	-- the keyboard line means nothing on a phone, and it would sit under the thumb buttons
	CombatHud.Keys.Visible = not TouchControls.Root.Visible
	Fx.Init(hud)
	MatchScreens.Build(hud, Menu, net)
	OnlineWait.Build(hud, Menu, net)
	Tutorial.Build(hud, Menu, net)
	CombatHud.OnPause(function()
		Menu.Pause(not Menu.Paused)
	end)
	-- PAUSE: a dark veil and a column of buttons. The fight itself keeps running for the other player (it is
	-- online), but your fighter stands still and no key reaches it until you resume.
	local veil = Kit.make("Frame", { Name = "PauseMenu", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 20 }, hud)
	local box = Kit.panel(veil, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.3, 0.62), ZIndex = 21 })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 0.8 }, box)
	box.BackgroundColor3 = Color3.fromRGB(24, 14, 20)
	Kit.shrine(box, 7)
	Kit.text(box, { Name = "Title", Text = "PAUSED", TextColor3 = Kit.Brass, ZIndex = 22, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.09) })
	local rows = {}
	local function row(label, fn, only)
		local b = plainButton(box, label, UDim2.fromScale(0.5, 0), UDim2.fromScale(0.84, 0.095), Kit.Wood)
		b.ZIndex = 22
		for _, d in ipairs(b:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
		b.MouseEnter:Connect(function()
			UISound.Play("Hover")
			b.BackgroundColor3 = Kit.LacquerDark
		end)
		b.MouseLeave:Connect(function()
			b.BackgroundColor3 = Kit.Wood
		end)
		b.Activated:Connect(function()
			UISound.Play("Select")
			fn(b)
		end)
		table.insert(rows, { B = b, Only = only })
		return b
	end
	local modes, modeI = DuelConfig.Ai.Modes, 1
	local function modeName(m)
		return "CPU: " .. (DuelConfig.Ai.ModeNames[m] or string.upper(m))
	end
	local levels, levelI = DuelConfig.Ai.Order, table.find(DuelConfig.Ai.Order, DuelConfig.Ai.Default) or 2
	row("RESUME", function()
		Menu.Pause(false)
	end)
	row("RESTART LESSON", function()
		Tutorial.Restart()
		Menu.Pause(false)
	end, "tutorial")
	row("SKIP LESSON", function()
		Tutorial.Skip()
		Menu.Pause(false)
	end, "tutorial")
	row("RESET POSITIONS", function()
		net:FireServer("Reset")
		Menu.Pause(false)
	end, "training")
	row(modeName(modes[1]), function(b)
		modeI = modeI % #modes + 1
		b.Label.Text = modeName(modes[modeI])
		net:FireServer("PartnerMode", modes[modeI])
	end, "partner").Name = "Btn_CPUMODE"
	row("CPU LEVEL: " .. string.upper(levels[levelI]), function(b)
		levelI = levelI % #levels + 1
		b.Label.Text = "CPU LEVEL: " .. string.upper(levels[levelI])
		net:FireServer("PartnerLevel", levels[levelI])
	end, "partner")
	-- training tools: the meter (the server's), the read-outs and the hitboxes (this machine's view)
	local infinite = false
	row("INFINITE METER: OFF", function(b)
		infinite = not infinite
		b.Label.Text = "INFINITE METER: " .. (infinite and "ON" or "OFF")
		net:FireServer("TrainingOption", "InfiniteMeter", infinite)
	end, "partner").Name = "Btn_INFINITEMETER"
	row("TRAINING DATA: ON", function(b)
		TrainingPanel.Data = not TrainingPanel.Data
		b.Label.Text = "TRAINING DATA: " .. (TrainingPanel.Data and "ON" or "OFF")
	end, "partner").Name = "Btn_TRAININGDATA"
	row("HITBOXES: OFF", function(b)
		TrainingPanel.Hitboxes = not TrainingPanel.Hitboxes
		b.Label.Text = "HITBOXES: " .. (TrainingPanel.Hitboxes and "ON" or "OFF")
	end, "partner").Name = "Btn_HITBOXES"
	row("CONTROLS", function()
		Menu.ReturnTo = "Game"
		Menu.Pause(false, true)
		Menu.Go("Settings", "controls")
	end)
	row("LEAVE TUTORIAL", function()
		Menu.Pause(false)
		Menu.ToHome()
	end, "tutorial")
	row("QUIT TO MENU", function()
		Menu.Pause(false)
		Menu.ToHome()
	end)
	Menu.PauseVeil = veil
	function Menu.LayoutPause(training)
		local tut = Tutorial.Active
		local shown = {}
		for _, r in ipairs(rows) do
			local show = r.Only == nil or (r.Only == "tutorial" and tut) or (r.Only == "training" and training)
				or (r.Only == "partner" and training and not tut)
			if r.B.Name == "Btn_QUITTOMENU" and tut then
				show = false
			end
			r.B.Visible = show
			if show then
				table.insert(shown, r.B)
			end
		end
		-- the column fits the box however many rows show (TRAINING has the most)
		local step = math.min(0.105, 0.78 / math.max(#shown, 1))
		for i, b in ipairs(shown) do
			b.Position = UDim2.fromScale(0.5, 0.19 + (i - 1) * step)
			b.Size = UDim2.fromScale(0.84, math.min(0.095, step * 0.9))
		end
	end
	return hud
end

-- transitions -------------------------------------------------------------------------------------------
local function swap(name, arg)
	Menu.Current = name
	if name ~= "Game" and Menu.Paused then
		Menu.Paused = false
		Menu.PauseVeil.Visible = false
	end
	for n, s in pairs(Menu.Screens) do
		s.Frame.Visible = n == name
	end
	hud.Enabled = name == "Game"
	gui.Enabled = name ~= "Game"
	local s = Menu.Screens[name]
	if s and s.OnShow then
		s:OnShow(arg)
	end
	local st = s and s.Frame and s.Frame:FindFirstChild("Stage")
	local box = st and st:FindFirstChild("Box")
	if box then
		Kit.enter(box)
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

function Menu.Toast(msg, seconds)
	toast.Text = msg
	toast.Visible = true
	if toastHide then
		task.cancel(toastHide)
	end
	toastHide = task.delay(seconds or 2, function()
		toast.Visible = false
		toastHide = nil
	end)
end

-- a fighter was confirmed on the select screen
function Menu.Picked(n, intent)
	-- the second pick (TRAINING / VS CPU): who the CPU plays; then the stage (MapSelect starts the match)
	if intent == "cpuvs" or intent == "trainvs" then
		Menu.Opponent = n
		Menu.Go("MapSelect", intent)
		return
	end
	Menu.Chosen = n
	if intent ~= "choose" then
		Menu.LastIntent = intent
	end
	if intent == "cpu" or intent == "train" then
		Menu.Go("Select", intent .. "vs") -- now choose the opponent
	elseif intent == "arcade" then
		net:FireServer("Arcade", n)
	elseif intent == "fight" then
		net:FireServer("Pick", n)
	else
		Menu.Go("Main")
	end
end

-- open / close the pause menu (quiet = no sound, used when another screen takes over)
function Menu.Pause(on, quiet)
	if Menu.Current ~= "Game" and on then
		return
	end
	Menu.Paused = on and true or false
	if Menu.PauseVeil then
		local training = false
		for _, m in ipairs(MatchLink.Fighters()) do
			if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
				training = true
			end
		end
		Menu.LayoutPause(training)
		Menu.PauseVeil.Visible = Menu.Paused
	end
	if not quiet then
		UISound.Play(on and "Confirm" or "Back")
	end
end

-- TUTORIAL: into the arena with your fighter and a dummy, lesson 1
function Menu.StartTutorial()
	Tutorial.Start(Menu.Chosen)
end

function Menu.ToHome()
	Tutorial.Stop()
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
	EndingScreen.Build(pg)
	FighterArt.Preload()

	local f, st = screen("Main", 1)
	local m = MainMenu.Build(Menu, st)
	m.Frame = f
	Menu.Screens.Main = m
	f, st = screen("Select", 0.35)
	local s = CharacterSelect.Build(Menu, st)
	s.Frame = f
	Menu.Screens.Select = s
	for name, build in pairs({ Settings = buildSettings, Credits = buildCredits, Waiting = buildWaiting, Play = buildPlay, Shop = buildShop, MapSelect = buildMaps, Progress = buildProgress, Profile = buildProfile, Boards = buildBoards }) do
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
		elseif msg == "Settings" then
			SettingsScreen.Apply(a)
		elseif msg == "Profile" then
			ShopScreen.Apply(a)
			if type(a) == "table" then
				ProgressScreen.Apply(a.Prog)
				ProfileScreen.Apply(a)
			end
		elseif msg == "Board" then
			BoardScreen.Apply(a)
		elseif msg == "Progress" then
			ProgressScreen.Event(a)
			if type(a) == "table" and a.Kind == "Ending" then
				EndingScreen.Show(a.Fighter) -- the arcade ending plays over the results
			end
		elseif msg == "Coins" and type(a) == "number" and a > 0 then
			Menu.Toast("+" .. a .. " COINS")
		elseif msg == "Busy" then -- every match instance on this server is in use
			Menu.Toast("ALL ARENAS ARE IN USE - TRY AGAIN IN A MOMENT")
			if Menu.Current == "Game" or Menu.Current == "Waiting" then
				Menu.Go("Main")
			end
		elseif msg == "DataWarning" and type(a) == "string" then
			Menu.Toast(a, 10)
		end
	end)
	-- the warning may have come before we listened: the attribute stays
	local me = game:GetService("Players").LocalPlayer
	local function dataCheck()
		if me:GetAttribute("DataLoaded") == false then
			Menu.Toast("DATA NOT LOADED: PROGRESS WILL NOT SAVE THIS SESSION", 10)
		end
	end
	me:GetAttributeChangedSignal("DataLoaded"):Connect(dataCheck)
	dataCheck()
	net:FireServer("GetProfile")
	UIS.InputBegan:Connect(function(io, processed)
		if IntroScene.Playing then -- any key, click or tap skips the intro
			IntroScene.Skip()
			return
		end
		if processed then
			return
		end
		if Menu.Current == "Game" then
			local k = io.KeyCode
			MatchScreens.Skip() -- any key skips the versus screen
			if k.Name == Input.Key("Pause") or k == Enum.KeyCode.ButtonStart or k == Enum.KeyCode.M then
				Menu.Pause(not Menu.Paused)
			elseif Menu.Paused and (k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB) then
				Menu.Pause(false)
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
		if Menu.Current == "Game" then
			MatchScreens.Step(now)
			OnlineWait.Step(now)
			Tutorial.Step(now, now - (Menu.LastStep or now))
		end
		DuelMusic.Volume = SettingsScreen.Music
		DuelMusic.Step(Menu.Current, now - (Menu.LastStep or now))
		Menu.LastStep = now
		local sc = Menu.Screens[Menu.Current]
		if sc and sc.Step then
			sc:Step(now)
		end
	end)
	Menu.Go("Main")
	IntroScene.Play(pg)
end

return Menu
]==],
["MenuFight"] = [==[--[[
	MENU FIGHT  (StarterPlayerScripts.Duels.MenuFight)
	The home screen's live exhibition bout. Two random fighters really fight behind the menu with the game's
	own moves (DuelConfig.Moves through Moves): J1 > J2 > J3 chains, the heavy LAUNCHER and a jump after it
	into the Air > Air2 string and the SPIKE, each fighter's two abilities (Dash / Wave / Rise) with cooldowns,
	the ULTIMATE when the meter is full, walking, jumping, guarding, dodging, knockback and recovery, with hit
	sparks, flashes, combo counts, health bars and meters.
	Every bout draws ODDS (whole percentages that add up to 100). The odds are real: they set how often each
	fighter reads and guards the other's attacks, keeps a combo going and how hard it hits, so the favourite
	usually wins but upsets happen. A K.O. (or the clock: most health left) ends it: K.O., the winner's
	victory pose and the loser's defeat, "X WINS", then a new pair with new odds.
	It only runs while the main menu is on screen (MainMenu calls Step), so it stops behind other menus.

	local f = MenuFight.new(parent)   builds the scene ("Fighter" left, "Rival" right, "Hp1"/"Hp2", "Odds")
	f:Start(a, b)                      new bout (nil = random)     f:Step(now)   every frame
	f.A, f.B, f.Odds (= { a%, b% })    the current bout
	MenuFight.Sim.new(a, b, oddsA, seed)  the bout itself, no drawing: sim:Update(dt), sim.Winner (1 | 2),
	                                      sim.F[1..2] (fighter state), sim.Used (move / action -> count)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local MenuFight = {}
MenuFight.__index = MenuFight

-- the bout happens in studs on a floor 17 studs wide; the scene shows it scaled to fit
local WIDE, TALL = 17.2, 8.4
local WALL = WIDE / 2 - 1
local G, JUMP, WALK = 70, 25, 7
local MAXHP, TIMEOUT = 100, 40
local H = 7.2 / TALL -- fighter height as a share of the scene
local CB = DuelConfig.Combat

----------------------------------------------------------------------------------------------------------
-- SIM: the bout
----------------------------------------------------------------------------------------------------------
local Sim = {}
Sim.__index = Sim
MenuFight.Sim = Sim

function Sim.new(a, b, oddsA, seed)
	local self = setmetatable({}, Sim)
	self.Rng = Random.new(seed or math.floor(os.clock() * 1000))
	self.T = 0
	self.F = {}
	self.Shots = {}
	self.Events = {}
	self.Used = {}
	for i, n in ipairs({ a, b }) do
		self.F[i] = {
			Side = i, N = n, X = i == 1 and -5 or 5, Y = 0, Vx = 0, Vy = 0, Hp = MAXHP, Meter = 0,
			Face = i == 1 and 1 or -1, Act = "idle", At = 0, Move = nil, Hits = 0, Stun = 0, Cd = { 0, 0 },
			-- the odds tilt a bout, they do not decide it: skill is squeezed toward even, and each fighter
			-- brings a hidden form on the day
			Skill = 0.5 + ((i == 1 and oddsA or (1 - oddsA)) - 0.5) * 0.6, Form = self.Rng:NextNumber(0.85, 1.2), Rage = false, Combo = 0, Juggle = 0, Think = 0.6 + i * 0.1, Read = -1,
			FlashAt = -1, Guarded = false, LastHit = -1,
		}
	end
	return self
end

function Sim:use(tag)
	self.Used[tag] = (self.Used[tag] or 0) + 1
end

function Sim:event(e)
	e.T = self.T
	table.insert(self.Events, e)
end

local function grounded(f)
	return f.Y <= 0.01 and f.Vy <= 0
end

function Sim:act(f, act, move)
	f.Act, f.At, f.Move, f.Hits = act, self.T, move, 0
	self:use(move or act)
end

function Sim:attack(f, move)
	local m = Moves.Get(move)
	if not m then
		return false
	end
	if m.Special then
		local slot = Moves.Special(f.N, 1) == move and 1 or 2
		if f.Cd[slot] > self.T then
			return false
		end
		f.Cd[slot] = self.T + m.Cooldown
	end
	if m.Ultimate then
		if f.Meter < CB.MeterMax then
			return false
		end
		f.Meter = 0
		self:event({ Kind = "ult", Side = f.Side })
	end
	self:act(f, "attack", move)
	f.Jumped, f.Final, f.Chain = false, nil, nil
	return true
end

local function chance(self, p)
	return self.Rng:NextNumber() < p
end

-- a blow lands (or is guarded / dodged)
function Sim:land(att, def, m, dmg, final)
	if def.Act == "ko" or def.Act == "dodge" then
		return
	end
	if def.Act == "hurt" and not grounded(def) and def.Juggle >= CB.AirJuggle and not m.Ultimate then
		return -- the anti-infinite rule: too many air hits and they drop out of it
	end
	local dir = att.X <= def.X and 1 or -1
	if def.Act == "block" and not m.Ultimate and dir == -def.Face then
		def.Hp = math.max(1, def.Hp - dmg * 0.12)
		def.Vx = dir * 6
		def.FlashAt, def.Guarded = self.T, true
		att.Meter = math.min(CB.MeterMax, att.Meter + 2)
		self:use("guarded")
		self:event({ Kind = "block", Side = def.Side, X = (att.X + def.X) / 2, Y = def.Y + 3.4 })
		return
	end
	-- odds: the favourite hits a little harder; form on the day, FIRED UP and counters swing it; combos scale down
	local k = DuelConfig.StatMul(att.N, "Power") / DuelConfig.StatMul(def.N, "Defence") * (0.8 + 0.4 * att.Skill) * att.Form * math.max(CB.MinScale or 0.4, (CB.ComboScale or 0.9) ^ att.Combo)
	if att.Rage then
		k *= 1.3
	end
	-- caught in the start of their own move: a COUNTER
	local counter = def.Act == "attack" and def.Move and self.T - def.At < (Moves.Get(def.Move).Startup or 0)
	if counter then
		k *= 1.45
		self:event({ Kind = "counter", Side = att.Side, X = def.X, Y = def.Y + 4.6 })
	end
	def.Hp = math.max(0, def.Hp - dmg * k * 0.95)
	att.Combo += 1
	att.LastHit = self.T
	att.Meter = math.min(CB.MeterMax, att.Meter + (m.Meter or 4) * 2.2)
	def.Meter = math.min(CB.MeterMax, def.Meter + 4.5)
	-- on the ropes: a chance to get FIRED UP (more likely for the underdog): a full meter and heavier blows
	if not def.Rage and not def.RageTried and def.Hp > 0 and def.Hp < 32 then
		def.RageTried = true
		if chance(self, 0.3 + 0.45 * (1 - def.Skill)) then
			def.Rage, def.Meter = true, CB.MeterMax
			self:event({ Kind = "rage", Side = def.Side })
		end
	end
	def.FlashAt, def.Guarded = self.T, false
	local knock, up = m.Knock or 3, m.KnockUp or 0
	if final then
		knock, up = m.FinalKnock or knock, m.FinalKnockUp or up
	end
	local airborne = not grounded(def)
	def.Vx = dir * knock * 0.9
	if up ~= 0 or airborne then
		def.Vy = up ~= 0 and up or math.max(def.Vy, 6)
		def.Juggle += airborne and 1 or 0
	end
	def.Act, def.At, def.Stun, def.Move = "hurt", self.T, self.T + (m.HitStun or 0.4), nil
	def.Combo = 0
	self:event({ Kind = "hit", Side = def.Side, X = (att.X + def.X) / 2, Y = def.Y + 3.4, Combo = att.Combo, Heavy = (m.Heavy or m.Special or final) and true or false })
	if def.Hp <= 0 and not self.Winner then -- (only the first K.O. counts: a late hit never restarts the ending)
		def.Act, def.At = "ko", self.T
		def.Vx, def.Vy = dir * 16, math.max(def.Vy, 18)
		self.Winner = att.Side
		self.EndAt = self.T
		self:event({ Kind = "ko", Side = def.Side })
	end
end

function Sim:inReach(att, def, m)
	local dx = (def.X - att.X) * att.Face
	return dx > -0.5 and dx <= (m.Reach or 3) + 0.9 and math.abs(def.Y - att.Y) <= (m.Height or 4)
end

-- the attacker's move runs: lunges, jumps, the hit tests, shots
function Sim:runMove(f, o)
	local m = Moves.Get(f.Move)
	local age = self.T - f.At
	local speed, kick = Moves.Drive(f.Move, age)
	if speed ~= 0 then
		f.Vx = speed * f.Face
	elseif grounded(f) then
		f.Vx *= 0.8
	end
	if kick > 0 and not f.Jumped and age >= m.Startup then
		f.Jumped = true
		f.Vy = kick
	end
	if age >= m.Startup and age <= m.Startup + m.Active then
		if m.Shot then
			if f.Hits == 0 then
				f.Hits = 1
				table.insert(self.Shots, { X = f.X + f.Face * 1.2, Y = f.Y + 3.4, Vx = f.Face * m.Shot.Speed, From = f.X, Owner = f.Side, Move = f.Move })
			end
		elseif m.Ultimate then
			local due = math.min(math.floor((age - m.Startup) / (m.Active / m.Hits)) + 1, m.Hits)
			if f.Hits < due then
				f.Hits += 1
				if self:inReach(f, o, m) then
					self:land(f, o, m, m.Damage)
				end
			end
			if age >= m.Startup + m.Active - 0.03 and not f.Final then
				f.Final = true
				if self:inReach(f, o, m) then
					self:land(f, o, m, m.FinalDamage, true)
				end
			end
		elseif f.Hits == 0 and self:inReach(f, o, m) then
			f.Hits = 1
			self:land(f, o, m, m.Damage)
		end
	end
	if age > m.Startup + m.Active + m.Recovery then
		f.Act, f.At, f.Move = grounded(f) and "idle" or "fall", self.T, nil
	end
end

-- what a fighter decides to do next
function Sim:think(f, o)
	local s = f.Skill
	local dx = o.X - f.X
	local dist = math.abs(dx)
	local toward = dx >= 0 and 1 or -1
	local free = f.Act == "idle" or f.Act == "walk" or f.Act == "fall" or f.Act == "land"
	-- see it coming: guard or dodge the other's attack (the favourite reads more of them)
	if free and grounded(f) and o.Act == "attack" and f.Read ~= o.At then
		local m = Moves.Get(o.Move)
		local age = self.T - o.At
		if m and age < m.Startup and (dist < (m.Reach or 3) + 2.5 or m.Shot or (m.Lunge and m.Lunge > 5) or m.Ultimate) then
			f.Read = o.At
			if not m.Ultimate and chance(self, 0.15 + 0.6 * s) then
				f.Face = toward
				self:act(f, "block")
				f.BlockUntil = self.T + m.Startup + m.Active + 0.12
				return
			elseif chance(self, 0.25 + 0.35 * s) then
				self:act(f, "dodge")
				f.Vx = -toward * 15
				return
			end
		end
	end
	-- keep a combo going (the favourite drops fewer)
	if f.Act == "attack" and f.Move and f.Hits > 0 and self.T - f.LastHit < 0.3 and o.Act == "hurt" then
		local m = Moves.Get(f.Move)
		if self.T - f.At >= m.Startup + m.Active and f.Chain ~= f.At then
			f.Chain = f.At
			if chance(self, 0.45 + 0.5 * s) then
				local nxt
				if f.Move == "J1" then
					nxt = "J2"
				elseif f.Move == "J2" then
					nxt = chance(self, 0.5) and "J3" or (chance(self, 0.5) and "Launch" or Moves.Special(f.N, 1))
				elseif f.Move == "Air" then
					nxt = "Air2"
				elseif f.Move == "Air2" then
					nxt = "Spike"
				elseif f.Move == "Launch" then
					-- jump after them for an air combo
					f.Act, f.At, f.Move = "jump", self.T, nil
					f.Vy, f.Vx, f.Face = JUMP * 1.05, toward * 6, toward
					self:use("jump")
					return
				end
				if nxt then
					f.Face = toward
					self:attack(f, nxt)
				end
			end
		end
		return
	end
	if not free or self.T < f.Think then
		return
	end
	f.Think = self.T + self.Rng:NextNumber(0.12, 0.4) * (1.35 - 0.6 * s) * (f.Rage and 0.6 or 1)
	f.Face = toward
	-- in the air: hit them if they are close
	if not grounded(f) then
		if dist < 3.6 and math.abs(o.Y - f.Y) < 3.5 then
			self:attack(f, chance(self, 0.8) and "Air" or "Spike")
		end
		return
	end
	if f.Meter >= CB.MeterMax and dist < 8 and chance(self, 0.75) then
		self:attack(f, "Ult")
		return
	end
	local s1, s2 = Moves.Special(f.N, 1), Moves.Special(f.N, 2)
	if dist > 4.2 then
		local r = self.Rng:NextNumber()
		for _, sp in ipairs({ s1, s2 }) do
			if (sp == "Wave" or (sp == "Dash" and dist < 9)) and r < 0.35 and self:attack(f, sp) then
				return
			end
		end
		if r < 0.12 and o.Act ~= "attack" then
			self:act(f, "jump")
			f.Vy, f.Vx = JUMP, toward * WALK
			return
		end
		if f.Act ~= "walk" then
			self:act(f, "walk")
		end
		f.Vx = toward * WALK
		return
	end
	-- close: pick an opening
	local r = self.Rng:NextNumber()
	if o.Act == "hurt" or r < 0.5 then
		self:attack(f, "J1")
	elseif r < 0.62 then
		self:attack(f, "Launch")
	elseif r < 0.74 then
		if not self:attack(f, s1) then
			self:attack(f, "J1")
		end
	elseif r < 0.82 then
		if not self:attack(f, s2) then
			self:attack(f, "J1")
		end
	elseif r < 0.9 then
		self:act(f, "jump")
		f.Vy, f.Vx = JUMP, toward * 4
	else
		-- step back to reset
		self:act(f, "walk")
		f.Vx = -toward * WALK
		f.Think = self.T + 0.3
	end
end

function Sim:Update(dt)
	self.T += dt
	local T = self.T
	for i, f in ipairs(self.F) do
		local o = self.F[3 - i]
		if not self.Winner then
			self:think(f, o)
		end
		-- the action in progress
		if f.Act == "attack" then
			self:runMove(f, o)
		elseif f.Act == "block" then
			f.Vx *= 0.8
			if T > (f.BlockUntil or 0) then
				f.Act, f.At = "idle", T
			end
		elseif f.Act == "dodge" then
			if T - f.At > 0.3 then
				f.Act, f.At, f.Vx = "idle", T, 0
			end
		elseif f.Act == "hurt" then
			if T >= f.Stun and grounded(f) then
				f.Act, f.At, f.Juggle = "idle", T, 0
				o.Combo = 0
			end
		elseif f.Act == "walk" then
			if T > f.Think + 0.2 then
				f.Act, f.At, f.Vx = "idle", T, 0
			end
		elseif f.Act == "jump" and f.Vy < 0 then
			f.Act, f.At = "fall", T
		end
		-- motion
		if not grounded(f) or f.Vy > 0 then
			f.Vy -= G * dt
			f.Y += f.Vy * dt
			if f.Y <= 0 then
				f.Y, f.Vy = 0, 0
				local m = f.Act == "attack" and Moves.Get(f.Move)
				if f.Act == "fall" or f.Act == "jump" or (m and m.Air) then
					f.Act, f.At, f.Move = "land", T, nil
					self:use("land")
				end
			end
		elseif f.Act ~= "walk" and f.Act ~= "attack" and f.Act ~= "dodge" then
			f.Vx *= math.max(0, 1 - 10 * dt)
		end
		if f.Act == "land" and T - f.At > 0.12 then
			f.Act, f.At = "idle", T
		end
		f.X = math.clamp(f.X + f.Vx * dt, -WALL, WALL)
	end
	-- they never stand inside each other
	local a, b = self.F[1], self.F[2]
	local gap = b.X - a.X
	if math.abs(gap) < 1.4 and math.abs(a.Y - b.Y) < 3 then
		local push = (1.4 - math.abs(gap)) / 2 * (gap >= 0 and 1 or -1)
		a.X = math.clamp(a.X - push, -WALL, WALL)
		b.X = math.clamp(b.X + push, -WALL, WALL)
	end
	-- shots fly
	for i = #self.Shots, 1, -1 do
		local s = self.Shots[i]
		s.X += s.Vx * dt
		local tgt = self.F[3 - s.Owner]
		local m = Moves.Get(s.Move)
		if not self.Winner and math.abs(tgt.X - s.X) < m.Shot.Radius + 0.6 and math.abs(tgt.Y + 3.4 - s.Y) < 3 then
			self:land(self.F[s.Owner], tgt, m, m.Damage)
			table.remove(self.Shots, i)
		elseif math.abs(s.X - s.From) > m.Shot.Range or math.abs(s.X) > WIDE / 2 + 1 then
			table.remove(self.Shots, i)
		end
	end
	-- the clock: the most health left wins
	if not self.Winner and T > TIMEOUT then
		self.Winner = a.Hp >= b.Hp and 1 or 2
		self.EndAt = T
		local loser = self.F[3 - self.Winner]
		loser.Act, loser.At, loser.Move = "ko", T, nil
		self:event({ Kind = "ko", Side = loser.Side, Time = true })
	end
	if self.Winner then
		local w = self.F[self.Winner]
		if w.Act ~= "victory" and T - self.EndAt > 0.9 and grounded(w) then
			w.Act, w.At, w.Vx, w.Move = "victory", T, 0, nil
		end
	end
end

----------------------------------------------------------------------------------------------------------
-- SCENE: drawing the bout
----------------------------------------------------------------------------------------------------------
local rng = Random.new()

local function frameOf(ch, anim, t)
	local def = ch.Anims[anim] or ch.Anims.idle
	local n = #def.Frames
	local i = math.floor(math.max(t, 0) * def.Fps)
	i = def.Loop and (i % n + 1) or math.min(i + 1, n)
	return def.Frames[i]
end

local function sx(x)
	return (x + WIDE / 2) / WIDE
end

local function sy(y)
	return 1 - y / TALL
end

function MenuFight.new(parent, opts)
	local self = setmetatable({}, MenuFight)
	self.Plain = opts and opts.Plain or false -- just the fight: no health bars, odds, combo counts or call-outs
	local C = Kit.C
	self.Frame = Kit.make("Frame", { Name = "Bout", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	self.Labels = {}
	for i, name in ipairs({ "Fighter", "Rival" }) do
		local left = i == 1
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
		-- health bar over the scene (filling toward the centre), the meter under it
		local ax = Vector2.new(left and 0 or 1, 0)
		local px = left and 0 or 1
		local bar = Kit.make("Frame", { Name = "Hp" .. i, BackgroundColor3 = C.Ink, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(left and 0.04 or 0.96, -0.1), Size = UDim2.fromScale(0.38, 0.035), ZIndex = 6 }, self.Frame)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, bar)
		local drain = Kit.make("Frame", { Name = "Drain", BackgroundColor3 = Color3.fromRGB(255, 240, 200), BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 0), Size = UDim2.fromScale(1, 1), ZIndex = 6 }, bar)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 0), Size = UDim2.fromScale(1, 1), ZIndex = 7 }, bar)
		local meter = Kit.make("Frame", { Name = "Meter", BackgroundColor3 = C.Cyan, BorderSizePixel = 0, AnchorPoint = ax, Position = UDim2.fromScale(px, 1.35), Size = UDim2.fromScale(0, 0.35), Visible = false, ZIndex = 7 }, bar) -- hidden: the menu bout shows health only
		local combo = Kit.text(self.Frame, { Name = "Combo" .. i, Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 9, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.2, 0.06), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		bar.Visible = not self.Plain
		self.Labels[i] = { Img = img, Shadow = sh, Bar = bar, Fill = fill, Drain = drain, Meter = meter, Combo = combo, Shown = 1, ComboAt = -9 }
	end
	self.Odds = { 50, 50 }
	self.OddsText = Kit.text(self.Frame, { Name = "Odds", Text = "", TextColor3 = C.Paper, ZIndex = 7, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.05), Size = UDim2.fromScale(0.42, 0.05), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	self.OddsText.Visible = not self.Plain
	self.Sparks = {}
	for i = 1, 4 do
		local sp = Kit.make("Frame", { Name = "Spark" .. i, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, Visible = false, ZIndex = 8 }, self.Frame)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, sp)
		self.Sparks[i] = { F = sp, At = -9 }
	end
	self.ShotImgs = {}
	self.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1.2), Position = UDim2.fromScale(0, -0.2), ZIndex = 9 }, self.Frame)
	self.Call = Kit.text(self.Frame, { Name = "Call", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 10, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.8, 0.1), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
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
	local pa = rng:NextInteger(15, 85)
	self.Odds = { pa, 100 - pa }
	self.Sim = Sim.new(a, b, pa / 100, rng:NextInteger(1, 2 ^ 30))
	self.Seen, self.Last = 0, nil
	self.FlashAt, self.CallAt, self.Named = -9, -9, false
	-- the bout clock starts again at 0: old sparks must not come back (a negative age grew them to fill the screen)
	for _, sp in ipairs(self.Sparks) do
		sp.At = -9
		sp.F.Visible = false
	end
	for i, n2 in ipairs({ a, b }) do
		local ch = Sheet.Fighters[n2]
		local L = self.Labels[i]
		L.Ch, L.Shown, L.ComboAt = ch, 1, -9
		L.Img.Image = "rbxassetid://" .. tostring(DuelConfig.Art.Sheets[ch.Sheet] or 0)
		L.Img.ImageTransparency = 0
	end
	self.OddsText.Text = pa .. "%  ODDS  " .. (100 - pa) .. "%"
	self.Call.Visible = false
	if self.OnStart then
		self.OnStart(a, b, self.Odds)
	end
end

function MenuFight:spark(x, y, size, color)
	local best = self.Sparks[1]
	for _, s in ipairs(self.Sparks) do
		if s.At < best.At then
			best = s
		end
	end
	best.At, best.X, best.Y, best.S, best.C = self.Sim.T, x, y, size, color
end

-- whatever happened in the bout since the last frame: sparks, flashes, combo counts, call-outs
function MenuFight:react()
	local sim = self.Sim
	for i = self.Seen + 1, #sim.Events do
		local e = sim.Events[i]
		if e.Kind == "hit" then
			self:spark(e.X, e.Y, e.Heavy and 0.12 or 0.08, Color3.fromRGB(255, 236, 150))
			if e.Combo >= 2 then
				local L = self.Labels[3 - e.Side]
				L.Combo.Text = e.Combo .. " HITS"
				L.ComboAt = sim.T
			end
		elseif e.Kind == "block" then
			self:spark(e.X, e.Y, 0.07, Color3.fromRGB(150, 210, 255))
		elseif e.Kind == "ult" then
			local rr = DuelConfig.Roster[sim.F[e.Side].N]
			self.Call.Text = rr.Kit and rr.Kit.Ult or "ULTIMATE"
			self.Call.TextColor3 = rr.Kit and rr.Kit.UltColor or Kit.C.Gold
			self.CallAt, self.FlashAt = sim.T, sim.T
		elseif e.Kind == "counter" then
			self:spark(e.X, e.Y, 0.1, Color3.fromRGB(255, 120, 90))
			local L = self.Labels[e.Side]
			L.Combo.Text = "COUNTER!"
			L.ComboAt = sim.T
		elseif e.Kind == "rage" then
			local rr = DuelConfig.Roster[sim.F[e.Side].N]
			self.Call.Text = rr.Name .. " FIRED UP!"
			self.Call.TextColor3 = Kit.C.Red
			self.CallAt, self.FlashAt = sim.T, sim.T
		elseif e.Kind == "ko" then
			self.Call.Text = e.Time and "TIME" or "K.O."
			self.Call.TextColor3 = Kit.C.Red
			self.CallAt, self.FlashAt = sim.T, sim.T
		end
	end
	self.Seen = #sim.Events
end

function MenuFight:Step(now)
	local dt = math.clamp(now - (self.Last or now), 0, 1 / 20) -- back from another menu: it carries on, no jump
	self.Last = now
	local sim = self.Sim
	sim:Update(dt)
	self:react()
	local T = sim.T
	-- after the K.O.: the winner is named, then a new pair
	if sim.Winner and T - sim.EndAt > 1.6 and not self.Named then
		self.Named = true
		local rr = DuelConfig.Roster[sim.F[sim.Winner].N]
		self.Call.Text = rr.Name .. " WINS"
		self.Call.TextColor3 = rr.Accent
	end
	local fade = sim.Winner and math.clamp((T - sim.EndAt - 3.6) / 0.4, 0, 1) or 0
	if fade >= 1 then
		self:Start()
		return
	end
	self.Call.Visible = not self.Plain and (T - self.CallAt < 1.2 or self.Named)
	self.Flash.BackgroundTransparency = 1 - 0.6 * math.max(0, 1 - (T - self.FlashAt) / 0.25)
	-- the biggest whole-number scale that keeps a fighter within its share of the scene's height
	local pxScale = math.max(1, math.floor(self.Frame.AbsoluteSize.Y * H / Sheet.FrameH + 1e-6))
	self.PxScale = pxScale
	for side = 1, 2 do
		local L, f = self.Labels[side], sim.F[side]
		local ch = L.Ch
		local age = T - f.At
		local fr
		if f.Act == "attack" and f.Move then
			fr = Moves.Frame(ch.Anims, f.Move, age)
		else
			local anim = f.Act
			if anim == "walk" and f.Vx * f.Face < 0 then
				anim = "walkback"
			elseif anim == "hurt" and f.Y > 0.3 then
				anim = "knockback"
			elseif anim == "ko" then
				if f.Y > 0.3 or age < 0.5 then
					anim = "knockback"
				else
					anim, age = "defeat", age - 0.5
				end
			elseif anim == "fall" and f.Vy > 0 then
				anim = "jump"
			end
			fr = frameOf(ch, anim, age)
		end
		local i = ch.Start + fr - 1 + (f.Face < 0 and ch.Count or 0)
		L.Img.ImageRectOffset = Vector2.new((i % Sheet.Cols) * Sheet.FrameW, math.floor(i / Sheet.Cols) * Sheet.FrameH)
		-- whole-number scale, whole-pixel position: every art pixel the same width
		Kit.pixelPlace(L.Img, Sheet.FrameW, Sheet.FrameH, { Scale = pxScale, Pos = UDim2.fromScale(sx(f.X), sy(f.Y)), Anchor = Vector2.new(0.5, 1) })
		L.Img.ImageTransparency = fade
		L.Shadow.Position = UDim2.fromScale(sx(f.X), 0.995)
		L.Shadow.BackgroundTransparency = 0.45 + 0.55 * math.max(fade, math.clamp(f.Y / 6, 0, 1))
		if T - f.FlashAt < 0.1 then
			L.Img.ImageColor3 = f.Guarded and Color3.fromRGB(170, 210, 255) or Color3.fromRGB(255, 110, 110)
		else
			L.Img.ImageColor3 = Color3.new(1, 1, 1)
		end
		-- health with a trailing chunk; the meter under it
		local hp = f.Hp / MAXHP
		L.Fill.Size = UDim2.fromScale(hp, 1)
		L.Shown = math.max(hp, L.Shown - dt * 0.5)
		L.Drain.Size = UDim2.fromScale(L.Shown, 1)
		L.Fill.BackgroundColor3 = hp < 0.25 and Kit.C.Red or Kit.C.Gold
		L.Meter.Size = UDim2.fromScale(f.Meter / CB.MeterMax, 0.35)
		L.Combo.Visible = not self.Plain and T - L.ComboAt < 0.9
		L.Combo.Position = UDim2.fromScale(sx(f.X), sy(f.Y) - H - 0.05)
	end
	for _, s in ipairs(self.Sparks) do
		local k = (T - s.At) / 0.14
		s.F.Visible = k >= 0 and k < 1
		if k >= 0 and k < 1 then
			s.F.Position = UDim2.fromScale(sx(s.X), sy(s.Y))
			s.F.Size = UDim2.fromScale(s.S * (1 - k) + 0.02, s.S * (1 - k) + 0.02)
			s.F.BackgroundColor3 = s.C
			s.F.Rotation = 45 + k * 90
		end
	end
	-- projectiles
	for i, s in ipairs(sim.Shots) do
		local img = self.ShotImgs[i]
		if not img then
			img = Kit.make("Frame", { Name = "Shot" .. i, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.05, 0.05), Rotation = 45, ZIndex = 8 }, self.Frame)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, img)
			self.ShotImgs[i] = img
		end
		img.Visible = true
		img.BackgroundColor3 = DuelConfig.Roster[sim.F[s.Owner].N].Accent
		img.Position = UDim2.fromScale(sx(s.X), sy(s.Y))
		img.Rotation = 45 + now * 600 % 90
	end
	for i = #sim.Shots + 1, #self.ShotImgs do
		self.ShotImgs[i].Visible = false
	end
end

return MenuFight
]==],
["OnlineWait"] = [==[--[[
	ONLINE WAIT  (StarterPlayerScripts.Duels.OnlineWait)   alone in an online match, waiting for someone
	You are already on the stage and can move, jump and swing while you wait. A box says how long you have
	waited, with CANCEL (back home). After DuelConfig.Online.CpuOfferAfter seconds it also offers
	FIGHT THE CPU: a VS CPU match at your chosen CPU level, clearly a CPU (never passed off as a player, and
	never in a ranked match). The box goes the moment an opponent steps in.
	OnlineWait.Build(hud, router, net)   OnlineWait.Step(now)   OnlineWait.Waiting -> seconds | nil
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local OnlineWait = { Waiting = nil }
local C = Kit.C
local box, line, cpuB, router, net
local since, matchId

local function button(parent, name, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size }, parent)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	return b
end

function OnlineWait.Build(hud, r, remote)
	router, net = r, remote
	box = Kit.panel(hud, { Name = "OnlineWait", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.36, 0.17) })
	line = Kit.text(box, { Name = "Line", Text = "", TextColor3 = C.Gold, Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.9, 0.22) })
	Kit.text(box, { Name = "Hint", Text = "MOVE AND PRACTISE WHILE YOU WAIT", TextColor3 = C.Dim, Position = UDim2.fromScale(0.05, 0.34), Size = UDim2.fromScale(0.9, 0.14) })
	local cancel = button(box, "Btn_CANCEL", "CANCEL", UDim2.fromScale(0.25, 0.74), UDim2.fromScale(0.36, 0.3), C.Coal)
	cancel.Activated:Connect(function()
		router.ToHome()
	end)
	cpuB = button(box, "Btn_FIGHTCPU", "FIGHT THE CPU", UDim2.fromScale(0.7, 0.74), UDim2.fromScale(0.48, 0.3), C.Red)
	cpuB.Visible = false
	cpuB.Activated:Connect(function()
		local me = Players.LocalPlayer
		UISound.Play("Confirm")
		net:FireServer("VsCpu", me:GetAttribute("Fighter") or 1, router.CpuLevel or DuelConfig.Ai.Default)
	end)
end

function OnlineWait.Step(now)
	if not box then
		return
	end
	local alone = MatchLink.Get("Kind") == "online" and #MatchLink.Fighters() <= 1 and MatchLink.Id() ~= 0
	local folder = MatchLink.Folder()
	if alone and matchId ~= folder then
		matchId, since = folder, now -- (a new match folder, a new wait: the clock starts again)
	elseif not alone then
		matchId, since = nil, nil
	end
	box.Visible = alone
	OnlineWait.Waiting = alone and (now - since) or nil
	if alone then
		local s = math.floor(now - since)
		line.Text = string.format("LOOKING FOR AN OPPONENT  %d:%02d", s // 60, s % 60)
		cpuB.Visible = now - since >= DuelConfig.Online.CpuOfferAfter
	end
end

return OnlineWait
]==],
["ProfileScreen"] = [==[--[[
	PROFILE SCREEN  (StarterPlayerScripts.Duels.ProfileScreen)
	  CARD          level, equipped title and banner, favourite fighter, wins / losses / win rate, best combo,
	                best win streak, endings seen, achievements earned
	  ACHIEVEMENTS  every one in DuelConfig.Achievements: done, or how far along (x / goal)
	  ENDINGS       the gallery: one tile per fighter; an ending you have seen plays again (EndingScreen)
	Everything comes from the server (Net "Profile": Wins, Losses, Equipped, TutorialDone, Prog); this screen
	asks for nothing. LEADERBOARDS opens the global boards (BoardScreen). There is no rank yet: RANKED arrives with online matchmaking (master plan 8).
	ProfileScreen.Build(router, stage) -> screen object    ProfileScreen.Apply(profile)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Endings = require(RS.Duels:WaitForChild("Endings"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local EndingScreen = require(script.Parent:WaitForChild("EndingScreen"))

local ProfileScreen = { Data = nil }
local C = Kit.C
local ui = {}
local router

local LABEL = { WinRate = "WIN RATE", BestCombo = "BEST COMBO", Streak = "WIN STREAK" }
local function line(parent, name, y)
	local row = Kit.make("Frame", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.09) }, parent)
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, BackgroundTransparency = 0.4, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1) }, row)
	local key = Kit.text(row, { Name = "Key", Text = LABEL[name] or string.upper(name), TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.2), Size = UDim2.fromScale(0.42, 0.6) })
	local value = Kit.text(row, { Name = "Value", Text = "-", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.44, 0.2), Size = UDim2.fromScale(0.56, 0.6) })
	Kit.cap(key, 19)
	Kit.cap(value, 19)
	return value
end

local function myName()
	local lp = game:GetService("Players").LocalPlayer
	return string.upper(lp and lp.DisplayName or "PLAYER")
end

local function itemName(id)
	local it = id and DuelConfig.ShopById[id]
	return it and it.Name or "NONE"
end

local function refresh()
	local d = ProfileScreen.Data
	if not (d and ui.Card) then
		return
	end
	local g = type(d.Prog) == "table" and d.Prog or Progression.Blank()
	local st = g.Stats or { Played = {}, BestCombo = 0, BestStreak = 0, Streak = 0 }
	local wins, losses = tonumber(d.Wins) or 0, tonumber(d.Losses) or 0
	local level = Progression.LevelOf(g.Xp or 0)
	local fav, n = Progression.Favourite(g)
	local eq = type(d.Equipped) == "table" and d.Equipped or {}
	ui.Card.Level.Text = "LEVEL " .. level
	local banner = DuelConfig.ShopById[eq.Banner or ""]
	local title = DuelConfig.ShopById[eq.Title or ""]
	ui.Plate.BackgroundColor3 = banner and banner.Color or C.Plum
	ui.PlateName.Text = myName()
	ui.PlateTitle.Text = title and title.Name or "NO TITLE YET"
	ui.PlateTitle.TextColor3 = title and C.Gold or C.Paper
	ui.PlateTitle.TextTransparency = title and 0 or 0.35
	ui.PlateLevel.Text = tostring(level)
	ui.Card.Title.Text = itemName(eq.Title)
	ui.Card.Banner.Text = itemName(eq.Banner)
	ui.Card.Favourite.Text = fav and (fav .. "  (" .. n .. ")") or "-"
	ui.Card.Record.Text = wins .. " W  /  " .. losses .. " L"
	ui.Card.WinRate.Text = (wins + losses) > 0 and (math.floor(wins / (wins + losses) * 100 + 0.5) .. "%") or "-"
	ui.Card.BestCombo.Text = (st.BestCombo or 0) > 0 and (st.BestCombo .. " HITS") or "-"
	ui.Card.Streak.Text = (st.Streak or 0) .. "  (BEST " .. (st.BestStreak or 0) .. ")"
	local seen = 0
	for _ in pairs(g.Endings or {}) do
		seen += 1
	end
	ui.Card.Endings.Text = seen .. " / " .. #DuelConfig.Roster
	local got = 0
	for i, a in ipairs(DuelConfig.Achievements) do
		local row = ui.Ach[i]
		local done = g.Ach and g.Ach[a.Id] == true
		got += done and 1 or 0
		local v = math.min(Progression.AchValue(a.Stat, g, wins, d.TutorialDone == true), a.Goal)
		row.State.Text = done and "DONE" or (v .. " / " .. a.Goal)
		row.State.TextColor3 = done and C.Gold or C.Dim
		row.Name_.TextColor3 = done and C.Paper or C.Dim
		Kit.tint(row.Medal, done and C.Gold or C.Plum)
	end
	ui.Card.Achievements.Text = got .. " / " .. #DuelConfig.Achievements
	for i, r in ipairs(DuelConfig.Roster) do
		local tile = ui.Endings[i]
		local has = g.Endings and g.Endings[r.Name] == true
		tile.Label.Text = has and r.Name or "???"
		tile.Label.TextColor3 = has and r.Accent or C.Dim
		tile.Strip.BackgroundColor3 = has and r.Accent or C.Plum
		tile.BackgroundColor3 = has and C.Navy or C.Ink
		tile.AutoButtonColor = has
		tile:SetAttribute("Seen", has)
	end
end

function ProfileScreen.Apply(d)
	if type(d) == "table" then
		ProfileScreen.Data = d
		refresh()
	end
end

function ProfileScreen.Build(r, stage)
	router = r
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.86) })
	Kit.header(box, { Title = "PROFILE", Name = "Head", Icon = "Profile", X = 0.04, Y = 0.03, Height = 0.06, Width = 0.35, NoRule = true, Aspect = (0.84 * 16) / (0.86 * 9) })
	-- the card
	local card = Kit.make("Frame", { Name = "Card", BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.4, 0.74) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, card)
	-- your nameplate: banner colour, name, title and a level badge (what others see on the versus screen)
	local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = C.Plum, ClipsDescendants = true, Position = UDim2.fromScale(0.04, 0.03), Size = UDim2.fromScale(0.92, 0.19) }, card)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, plate)
	Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 105, 130)) }, plate)
	for k = 0, 3 do
		Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.86, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + k * 0.08, 0.5), Size = UDim2.fromScale(0.03, 1.8), Rotation = 20 }, plate)
	end
	Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.3, Size = UDim2.fromScale(0.015, 1) }, plate)
	ui.Plate = plate
	ui.PlateName = Kit.text(plate, { Name = "PlateName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.7, 0.4), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.PlateTitle = Kit.text(plate, { Name = "PlateTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.6), Size = UDim2.fromScale(0.7, 0.25), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local badge = Kit.make("Frame", { Name = "LevelBadge", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.96, 0.5), Size = UDim2.fromScale(0.2, 0.74) }, plate)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, badge)
	Kit.text(badge, { Name = "Lv", Text = "LV", TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.28) })
	ui.PlateLevel = Kit.text(badge, { Name = "Level", Text = "1", TextColor3 = C.Gold, Position = UDim2.fromScale(0.1, 0.4), Size = UDim2.fromScale(0.8, 0.52) })
	local inner = Kit.make("Frame", { Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromScale(0.06, 0.25), Size = UDim2.fromScale(0.88, 0.73) }, card)
	ui.Card = {}
	for i, k in ipairs({ "Level", "Title", "Banner", "Favourite", "Record", "WinRate", "BestCombo", "Streak", "Endings", "Achievements" }) do
		ui.Card[k] = line(inner, k, (i - 1) * 0.1)
	end
	ui.Card.Level.TextColor3 = C.Gold
	-- achievements
	Kit.text(box, { Name = "AchHead", Text = "ACHIEVEMENTS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.48, 0.11), Size = UDim2.fromScale(0.3, 0.04) })
	local list = Kit.make("Frame", { Name = "Achievements", BackgroundTransparency = 1, Position = UDim2.fromScale(0.48, 0.16), Size = UDim2.fromScale(0.48, 0.42) }, box)
	ui.Ach = {}
	local n = #DuelConfig.Achievements
	for i, a in ipairs(DuelConfig.Achievements) do
		local row = Kit.make("Frame", { Name = a.Id, BackgroundColor3 = C.Coal, BackgroundTransparency = i % 2 == 0 and 0.6 or 0.3, Position = UDim2.fromScale(0, (i - 1) / n), Size = UDim2.fromScale(1, 1 / n) }, list)
		local medal = Kit.icon(row, "Medal", C.Plum, { Name = "Medal", Position = UDim2.fromScale(0.01, 0.1), Size = UDim2.fromScale(0.04, 0.8) })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, medal)
		local nm = Kit.text(row, { Name = "Name_", Text = a.Name, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.15), Size = UDim2.fromScale(0.31, 0.7) })
		Kit.text(row, { Name = "Desc", Text = string.upper(a.Text), TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.39, 0.15), Size = UDim2.fromScale(0.44, 0.7) })
		Kit.text(row, { Name = "State", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.83, 0.15), Size = UDim2.fromScale(0.15, 0.7) })
		Kit.cap(nm, 15)
		Kit.cap(row.Desc, 11)
		Kit.cap(row.State, 15)
		ui.Ach[i] = { Name_ = nm, State = row.State, Medal = medal }
	end
	-- endings gallery
	Kit.text(box, { Name = "EndHead", Text = "ARCADE ENDINGS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.48, 0.61), Size = UDim2.fromScale(0.3, 0.04) })
	local gallery = Kit.make("Frame", { Name = "Endings", BackgroundTransparency = 1, Position = UDim2.fromScale(0.48, 0.66), Size = UDim2.fromScale(0.48, 0.2) }, box)
	ui.Endings = {}
	local cols = 6
	local rows = math.ceil(#DuelConfig.Roster / cols)
	for i, row in ipairs(DuelConfig.Roster) do
		local c, rr = (i - 1) % cols, math.floor((i - 1) / cols)
		local tile = Kit.make("TextButton", { Name = "End_" .. row.Name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(c / cols + 0.005, rr / rows + 0.02), Size = UDim2.fromScale(1 / cols - 0.01, 1 / rows - 0.04) }, gallery)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, tile)
		Kit.make("Frame", { Name = "Strip", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 0.1) }, tile)
		Kit.cap(Kit.text(tile, { Name = "Label", Text = "???", Position = UDim2.fromScale(0.06, 0.24), Size = UDim2.fromScale(0.88, 0.6) }), 18)
		tile.Activated:Connect(function()
			if tile:GetAttribute("Seen") and Endings[row.Name] then
				EndingScreen.Show(row.Name)
			else
				UISound.Play("Back")
			end
		end)
		ui.Endings[i] = tile
	end
	local lb = Kit.make("TextButton", { Name = "Btn_BOARDS", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.04, 0.97), Size = UDim2.fromScale(0.2, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, lb)
	Kit.icon(lb, "Medal", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.04, 0.18), Size = UDim2.fromScale(0.1, 0.64) })
	Kit.text(lb, { Name = "Label", Text = "LEADERBOARDS", Position = UDim2.fromScale(0.17, 0.24), Size = UDim2.fromScale(0.78, 0.52) })
	lb.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Boards")
	end)
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Coal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.97), Size = UDim2.fromScale(0.14, 0.06) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.icon(back, "Back", C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.14, 0.64) })
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.24, 0.24), Size = UDim2.fromScale(0.68, 0.52) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Main")
		end
	end
	return self
end

return ProfileScreen
]==],
["ProgressScreen"] = [==[--[[
	PROGRESS SCREEN  (StarterPlayerScripts.Duels.ProgressScreen)
	Your account level and XP bar, today's three DAILY missions (with REROLL, free once a day), this week's
	WEEKLY missions, the login gift track, and mastery for the fighter you have picked. Everything here comes
	from the server (the profile's Prog, Net "Profile"); the only request is Net "Reroll" i.
	Net "Progress" events (level up, mission done, login gift, mastery) are queued as toasts so none is lost.
	ProgressScreen.Build(router, stage, net) -> screen object    ProgressScreen.Apply(prog)
	ProgressScreen.Event(t)    ProgressScreen.Data
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local ProgressScreen = { Data = nil }
local C = Kit.C
local P = DuelConfig.Progression
local ui = {}
local router, net
local queue, showing = {}, false

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.cap(Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) }), 24)
	return b
end

local function bar(parent, name, props)
	local back = Kit.make("Frame", { Name = name, BackgroundColor3 = C.Ink }, parent)
	for k, v in pairs(props) do
		back[k] = v
	end
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, back)
	return back
end

local function setBar(b, into, need)
	b.Fill.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
end

local function missionRow(parent, name, y, accent)
	local row = Kit.make("Frame", { Name = name, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.25) }, parent)
	Kit.make("Frame", { Name = "Accent", BackgroundColor3 = accent or C.Cyan, Size = UDim2.fromScale(0.006, 1) }, row)
	local star = Kit.icon(row, "Star", C.Plum, { Name = "Star", Position = UDim2.fromScale(0.015, 0.18), Size = UDim2.fromScale(0.04, 0.64) })
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, star)
	Kit.cap(Kit.text(row, { Name = "Desc", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.065, 0.12), Size = UDim2.fromScale(0.55, 0.4) }), 20)
	Kit.cap(Kit.text(row, { Name = "Reward", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.065, 0.58), Size = UDim2.fromScale(0.55, 0.3) }), 14)
	Kit.cap(Kit.text(row, { Name = "Count", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.62, 0.15), Size = UDim2.fromScale(0.15, 0.4) }), 16)
	bar(row, "Bar", { Position = UDim2.fromScale(0.62, 0.64), Size = UDim2.fromScale(0.15, 0.16) })
	return row
end

local function fillMissions(rows, list, reroll)
	local g = ProgressScreen.Data
	for i, row in ipairs(rows) do
		local e = list and list[i]
		local m = e and Progression.Mission(e.Id)
		row.Visible = m ~= nil
		if m then
			local done = e.N >= m.Goal
			row.Desc.Text = m.Text
			row.Desc.TextColor3 = done and C.Dim or C.Paper
			row.Reward.Text = "+" .. m.Coins .. " COINS   +" .. m.Xp .. " XP"
			row.Count.Text = done and "DONE" or (e.N .. " / " .. m.Goal)
			row.Count.TextColor3 = done and C.Gold or C.Paper
			Kit.tint(row.Star, done and C.Gold or C.Plum)
			setBar(row.Bar, e.N, m.Goal)
			if reroll then
				reroll[i].Visible = not done and g.Rerolls > 0
			end
		elseif reroll then
			reroll[i].Visible = false
		end
	end
end

local function refresh()
	local g = ProgressScreen.Data
	if not (g and ui.Level) then
		return
	end
	local level, into, need = Progression.LevelOf(g.Xp)
	ui.Level.Text = "LEVEL " .. level
	ui.Xp.Text = need > 0 and (into .. " / " .. need .. " XP") or "MAX LEVEL"
	setBar(ui.XpBar, into, need)
	-- the next reward on the level track
	local nextTitle
	for l = level + 1, P.MaxLevel do
		if P.LevelTitles[l] then
			nextTitle = l
			break
		end
	end
	local it = nextTitle and DuelConfig.ShopById[P.LevelTitles[nextTitle]]
	ui.Next.Text = it and ("LEVEL " .. nextTitle .. ": TITLE " .. it.Name) or ""
	ui.DailyHead.Text = "DAILY MISSIONS     FREE REROLLS: " .. g.Rerolls
	fillMissions(ui.Daily, g.Daily, ui.Reroll)
	fillMissions(ui.Weekly, g.Weekly)
	-- login gifts: the steps, the one you got today lit
	for i, cell in ipairs(ui.Gifts) do
		local got = i <= g.LoginStep
		cell.BackgroundColor3 = i == g.LoginStep and C.Gold or (got and C.Navy or C.Coal)
		cell.Amount.TextColor3 = i == g.LoginStep and C.Ink or C.Paper
	end
	local nextStep = g.LoginStep % #P.Login + 1
	ui.GiftNext.Text = "TOMORROW: +" .. P.Login[nextStep] .. " COINS (MISSED DAYS NEVER RESET IT)"
	-- mastery of the fighter you picked
	local r = DuelConfig.Roster[router and router.Chosen or 1] or DuelConfig.Roster[1]
	local ml, mi, mn = Progression.MasteryOf(g.Mastery[r.Name] or 0)
	ui.Mastery.Text = r.Name .. " MASTERY  LV " .. ml .. (mn > 0 and ("   " .. mi .. " / " .. mn) or "   MAX")
	setBar(ui.MasteryBar, mi, mn)
end

function ProgressScreen.Apply(g)
	if type(g) == "table" then
		ProgressScreen.Data = g
		refresh()
	end
end

-- toasts one after another (several can arrive at once after a match)
local function pump()
	if showing or #queue == 0 or not router then
		return
	end
	showing = true
	local msg = table.remove(queue, 1)
	router.Toast(msg, 2.2)
	task.delay(2.3, function()
		showing = false
		pump()
	end)
end

function ProgressScreen.Event(t)
	if type(t) ~= "table" then
		return
	end
	local msg
	if t.Kind == "Match" and type(t.Xp) == "number" and t.Xp > 0 then
		msg = "+" .. t.Xp .. " XP"
	elseif t.Kind == "Level" then
		local it = t.Title and DuelConfig.ShopById[t.Title]
		msg = "LEVEL " .. tostring(t.Level) .. "!  +" .. tostring(t.Coins) .. " COINS" .. (it and ("  TITLE: " .. it.Name) or "")
	elseif t.Kind == "Mission" then
		msg = "MISSION DONE: " .. tostring(t.Text) .. "  +" .. tostring(t.Coins) .. " COINS"
	elseif t.Kind == "Gift" then
		msg = "LOGIN GIFT (DAY " .. tostring(t.Step) .. "): +" .. tostring(t.Coins) .. " COINS"
	elseif t.Kind == "Achievement" then
		msg = "ACHIEVEMENT: " .. tostring(t.Name)
	elseif t.Kind == "Ending" and t.First then
		msg = "NEW ENDING IN YOUR PROFILE: " .. tostring(t.Fighter)
	elseif t.Kind == "Mastery" then
		msg = tostring(t.Fighter) .. " MASTERY " .. tostring(t.Level) .. (t.Coins and ("  +" .. t.Coins .. " COINS") or "")
	end
	if msg then
		table.insert(queue, msg)
		ProgressScreen.Queue = queue
		pump()
	end
end

function ProgressScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.86) })
	Kit.header(box, { Title = "PROGRESS", Icon = "Medal", X = 0.04, Y = 0.03, Height = 0.06, Width = 0.35, NoRule = true, Aspect = (0.78 * 16) / (0.86 * 9) })
	-- level
	ui.Level = Kit.text(box, { Name = "Level", Text = "LEVEL 1", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.11), Size = UDim2.fromScale(0.2, 0.05) })
	ui.XpBar = bar(box, "XpBar", { Position = UDim2.fromScale(0.24, 0.12), Size = UDim2.fromScale(0.4, 0.03) })
	ui.Xp = Kit.text(box, { Name = "Xp", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.66, 0.115), Size = UDim2.fromScale(0.3, 0.04) })
	ui.Next = Kit.text(box, { Name = "Next", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.24, 0.16), Size = UDim2.fromScale(0.6, 0.03) })
	-- daily missions
	ui.DailyHead = Kit.text(box, { Name = "DailyHead", Text = "DAILY MISSIONS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.21), Size = UDim2.fromScale(0.6, 0.04) })
	local daily = Kit.make("Frame", { Name = "Daily", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.26), Size = UDim2.fromScale(0.92, 0.25) }, box)
	ui.Daily, ui.Reroll = {}, {}
	for i = 1, P.Missions.Daily do
		local row = missionRow(daily, "Mission" .. i, (i - 1) * 0.34)
		ui.Daily[i] = row
		local rb = button(row, "Btn_REROLL", "REROLL", { Position = UDim2.fromScale(0.8, 0.15), Size = UDim2.fromScale(0.18, 0.7), Visible = false }, C.Navy)
		rb.Activated:Connect(function()
			UISound.Play("Select")
			net:FireServer("Reroll", i)
		end)
		ui.Reroll[i] = rb
	end
	-- weekly missions
	Kit.text(box, { Name = "WeeklyHead", Text = "WEEKLY MISSIONS     NEW EVERY MONDAY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.53), Size = UDim2.fromScale(0.6, 0.04) })
	local weekly = Kit.make("Frame", { Name = "Weekly", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.58), Size = UDim2.fromScale(0.92, 0.2) }, box)
	ui.Weekly = {}
	for i = 1, P.Missions.Weekly do
		ui.Weekly[i] = missionRow(weekly, "Mission" .. i, (i - 1) * 0.34, C.Plum)
	end
	-- login gifts
	Kit.text(box, { Name = "GiftHead", Text = "LOGIN GIFTS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.8), Size = UDim2.fromScale(0.2, 0.035) })
	ui.Gifts = {}
	for i, coins in ipairs(P.Login) do
		local cell = Kit.make("Frame", { Name = "Gift" .. i, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.04 + (i - 1) * 0.062, 0.845), Size = UDim2.fromScale(0.056, 0.05) }, box)
		Kit.text(cell, { Name = "Amount", Text = tostring(coins), Position = UDim2.fromScale(0.08, 0.2), Size = UDim2.fromScale(0.84, 0.6) })
		ui.Gifts[i] = cell
	end
	ui.GiftNext = Kit.text(box, { Name = "GiftNext", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.905), Size = UDim2.fromScale(0.44, 0.03) })
	-- mastery
	ui.Mastery = Kit.text(box, { Name = "Mastery", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.5, 0.81), Size = UDim2.fromScale(0.46, 0.035) })
	ui.MasteryBar = bar(box, "MasteryBar", { Position = UDim2.fromScale(0.5, 0.855), Size = UDim2.fromScale(0.3, 0.02) })
	for _, n in ipairs({ "DailyHead", "WeeklyHead", "GiftHead" }) do
		Kit.cap(box[n], 24)
	end
	Kit.cap(ui.Next, 16)
	Kit.cap(ui.Xp, 26)
	Kit.cap(ui.GiftNext, 14)
	Kit.cap(ui.Mastery, 20)
	for _, cell in ipairs(ui.Gifts) do
		Kit.cap(cell.Amount, 20)
	end
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.96, 0.97), Size = UDim2.fromScale(0.14, 0.06) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		refresh()
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Main")
		end
	end
	return self
end

return ProgressScreen
]==],
["SettingsScreen"] = [==[--[[
	SETTINGS SCREEN  (StarterPlayerScripts.Duels.SettingsScreen)   SettingsController + KeybindController UI
	Three tabs:
	  AUDIO     menu-sound and music volume (OFF / LOW / MID / HIGH)
	  ACCESS    reduce flashes, block hold / toggle, large text, colour-safe player colours (P1 / P2 tags),
	            and ONE-HANDED KEYS (every action under the left hand; RESET DEFAULTS in CONTROLS undoes it)
	  CONTROLS  every action with its keyboard key and gamepad button. Click a key: the row says PRESS A KEY;
	            the next key becomes that action's key. A key another action already uses is NOT taken
	            silently: the row names the clash and offers SWAP (the two actions trade keys) or CANCEL.
	            RESET DEFAULTS puts every key back. Esc while waiting cancels the change.
	Every change is sent to the server (Net "SaveSettings") so it is there next time you play; saved settings
	arriving on join (Net "Settings") are applied by SettingsScreen.Apply.

	SettingsScreen.Build(router, stage, net) -> screen object (OnShow(tab), OnKey(key))
	SettingsScreen.Apply(t)   SettingsScreen.Snapshot() -> the table that is saved
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local IntroScene = require(script.Parent:WaitForChild("IntroScene"))

local SettingsScreen = { Music = 0.5 }
local C = Kit.C
local CTRL = DuelConfig.Controls
local LEVELS = { { "OFF", 0 }, { "LOW", 0.3 }, { "MID", 0.55 }, { "HIGH", 0.8 } }
local net, refresh

local function nearest(v)
	local best, bi = math.huge, 1
	for i, l in ipairs(LEVELS) do
		if math.abs(l[2] - v) < best then
			best, bi = math.abs(l[2] - v), i
		end
	end
	return bi
end

-- the audio sliders: saved key, label
local VOLUMES = { { "Music", "MUSIC" }, { "Sfx", "FIGHT SOUNDS" }, { "Voice", "ANNOUNCER" }, { "Ui", "MENU SOUNDS" } }
local function volumeOf(key)
	if key == "Music" then
		return SettingsScreen.Music
	elseif key == "Sfx" then
		return UISound.Volume
	end
	return UISound.Volumes[key]
end
local function setVolume(key, v)
	if key == "Music" then
		SettingsScreen.Music = v
	elseif key == "Sfx" then
		UISound.Volume = v
	else
		UISound.Volumes[key] = v
	end
end

function SettingsScreen.Snapshot()
	local b = Input.Binds()
	return { Keys = b.Keys, Pad = b.Pad, Sfx = UISound.Volume, Music = SettingsScreen.Music, Ui = UISound.Volumes.Ui, Voice = UISound.Volumes.Voice, ReduceMotion = Kit.ReduceMotion,
		ReduceFlash = Kit.ReduceFlash, BlockToggle = Input.BlockToggle, LargeText = Kit.LargeText, SafeColors = Kit.SafeColors }
end

-- the ACCESS switches: saved key, label, off text, on text, read, write
local function setLargeText(on)
	Kit.LargeText = on
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	if pg then
		Kit.applyText(pg)
	end
end
local ACCESS = {
	{ "ReduceFlash", "REDUCE FLASHES", "OFF", "ON", function() return Kit.ReduceFlash end, function(v) Kit.ReduceFlash = v end },
	{ "BlockToggle", "BLOCK", "HOLD", "TOGGLE", function() return Input.BlockToggle end, function(v) Input.SetBlockToggle(v) end },
	{ "LargeText", "LARGE TEXT", "OFF", "ON", function() return Kit.LargeText end, setLargeText },
	{ "SafeColors", "PLAYER COLOURS", "STANDARD", "COLOUR-SAFE", function() return Kit.SafeColors end, function(v) Kit.SafeColors = v end },
}
SettingsScreen.Access = ACCESS

local function save()
	if net then
		net:FireServer("SaveSettings", SettingsScreen.Snapshot())
	end
end

function SettingsScreen.Apply(t)
	if type(t) ~= "table" then
		return
	end
	Input.LoadBinds(t)
	if type(t.Sfx) == "number" then
		UISound.Volume = math.clamp(t.Sfx, 0, 1)
	end
	-- interface and announcer volumes are newer: a saved record without them keeps its old single level
	for _, g in ipairs({ "Ui", "Voice" }) do
		local v = type(t[g]) == "number" and t[g] or (type(t.Sfx) == "number" and t.Sfx or nil)
		if v then
			UISound.Volumes[g] = math.clamp(v, 0, 1)
		end
	end
	if type(t.Music) == "number" then
		SettingsScreen.Music = math.clamp(t.Music, 0, 1)
	end
	if type(t.ReduceMotion) == "boolean" then
		Kit.ReduceMotion = t.ReduceMotion
	end
	for _, a in ipairs(ACCESS) do
		if type(t[a[1]]) == "boolean" and t[a[1]] ~= a[5]() then
			a[6](t[a[1]])
		end
	end
	if refresh then
		refresh()
	end
end

local function button(parent, name, text, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = color or C.Navy }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 2 }, b)
	Kit.text(b, { Name = "Label", Text = text, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	local base = b.BackgroundColor3
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = C.Plum
		UISound.Play("Hover")
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = b:GetAttribute("Base") or base
	end)
	return b
end

function SettingsScreen.Build(router, stage, remote)
	net = remote
	local self = { Tab = "audio", Waiting = nil, Clash = nil }
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.84) })
	Kit.header(box, { Title = "SETTINGS", Icon = "Gear", Aspect = (0.6 * 16) / (0.84 * 9) })
	local tabs = {}
	for i, t in ipairs({ { "audio", "AUDIO" }, { "access", "ACCESS" }, { "controls", "CONTROLS" } }) do
		local b = button(box, "Tab_" .. t[2], t[2], { Position = UDim2.fromScale(0.05 + (i - 1) * 0.305, 0.14), Size = UDim2.fromScale(0.29, 0.06) })
		b.Activated:Connect(function()
			UISound.Play("Select")
			self:SetTab(t[1])
		end)
		tabs[t[1]] = b
	end
	-- AUDIO
	local audio = Kit.make("Frame", { Name = "Audio", BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, 0.235), Size = UDim2.fromScale(0.9, 0.64) }, box)
	local volButtons = {}
	local function stripe(parent, i, y)
		Kit.make("Frame", { Name = "Stripe" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 1 and 0.55 or 0.8, Position = UDim2.fromScale(-0.01, y - 0.01), Size = UDim2.fromScale(1.02, 0.115) }, parent)
	end
	local meters = {}
	for i, v in ipairs(VOLUMES) do
		stripe(audio, i, 0.02 + (i - 1) * 0.125)
		local m = {}
		for k = 1, #LEVELS - 1 do
			m[k] = Kit.make("Frame", { Name = "Level" .. k, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.43 + (k - 1) * 0.055, 0.06 + (i - 1) * 0.125 - k * 0.008), Size = UDim2.fromScale(0.04, 0.035 + k * 0.016) }, audio)
		end
		meters[v[1]] = m
		Kit.text(audio, { Name = v[1] .. "Key", Text = v[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (i - 1) * 0.125), Size = UDim2.fromScale(0.4, 0.05) })
		local b = button(audio, "Btn_" .. v[1], "", { Position = UDim2.fromScale(0.66, 0.02 + (i - 1) * 0.125), Size = UDim2.fromScale(0.32, 0.085) })
		b.Activated:Connect(function()
			local nxt = LEVELS[nearest(volumeOf(v[1])) % #LEVELS + 1][2]
			setVolume(v[1], nxt)
			UISound.Play("Select")
			refresh()
			save()
		end)
		volButtons[v[1]] = b
	end
	-- SCREEN SHAKE: on, or off for players who find it uncomfortable
	stripe(audio, #VOLUMES + 1, 0.02 + #VOLUMES * 0.125)
	Kit.text(audio, { Name = "ShakeKey", Text = "SCREEN SHAKE", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + #VOLUMES * 0.125), Size = UDim2.fromScale(0.4, 0.05) })
	local shakeB = button(audio, "Btn_Shake", "", { Position = UDim2.fromScale(0.66, 0.02 + #VOLUMES * 0.125), Size = UDim2.fromScale(0.32, 0.085) })
	shakeB.Activated:Connect(function()
		Kit.ReduceMotion = not Kit.ReduceMotion
		UISound.Play("Select")
		refresh()
		save()
	end)
	volButtons.Shake = shakeB
	-- the opening cinematic, again
	local ry = 0.02 + (#VOLUMES + 1) * 0.125
	stripe(audio, #VOLUMES + 2, ry)
	Kit.text(audio, { Name = "IntroKey", Text = "OPENING", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, ry + 0.015), Size = UDim2.fromScale(0.4, 0.05) })
	button(audio, "Btn_Intro", "WATCH", { Position = UDim2.fromScale(0.66, ry), Size = UDim2.fromScale(0.32, 0.085) }, C.Plum).Activated:Connect(function()
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
		if pg and IntroScene.Replay(pg) then
			UISound.Play("Confirm")
		end
	end)
	-- sound files that are not uploaded yet stay silent: say so instead of pretending
	local missing = {}
	for k, v in pairs(DuelConfig.Music) do
		if (tonumber(v) or 0) <= 0 then
			table.insert(missing, k)
		end
	end
	local sfxMissing = 0
	for _, v in pairs(DuelConfig.Sfx) do
		if (tonumber(v) or 0) <= 0 then
			sfxMissing += 1
		end
	end
	if #missing > 0 or sfxMissing > 0 then
		Kit.text(audio, { Name = "AudioNote", Text = "NOT UPLOADED YET: " .. (#missing > 0 and (#missing .. " MUSIC TRACKS") or "") .. (#missing > 0 and sfxMissing > 0 and ", " or "") .. (sfxMissing > 0 and (sfxMissing .. " SOUNDS") or "") .. ". THEY STAY SILENT UNTIL THEIR IDS ARE IN DUELCONFIG.", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.79), Size = UDim2.fromScale(0.97, 0.1) })
	end
	-- ACCESS
	local access = Kit.make("Frame", { Name = "Access", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.05, 0.235), Size = UDim2.fromScale(0.9, 0.64) }, box)
	local accessButtons = {}
	for i, a in ipairs(ACCESS) do
		stripe(access, i, 0.02 + (i - 1) * 0.125)
		Kit.text(access, { Name = a[1] .. "Key", Text = a[2], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + (i - 1) * 0.125), Size = UDim2.fromScale(0.5, 0.05) })
		local b = button(access, "Btn_" .. a[1], "", { Position = UDim2.fromScale(0.66, 0.02 + (i - 1) * 0.125), Size = UDim2.fromScale(0.32, 0.085) })
		b.Activated:Connect(function()
			a[6](not a[5]())
			UISound.Play("Select")
			refresh()
			save()
		end)
		accessButtons[a[1]] = b
	end
	stripe(access, #ACCESS + 1, 0.02 + #ACCESS * 0.125)
	Kit.text(access, { Name = "OneHandedKey", Text = "ONE-HANDED KEYS", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.035 + #ACCESS * 0.125), Size = UDim2.fromScale(0.5, 0.05) })
	button(access, "Btn_OneHanded", "USE", { Position = UDim2.fromScale(0.66, 0.02 + #ACCESS * 0.125), Size = UDim2.fromScale(0.32, 0.085) }, C.Plum).Activated:Connect(function()
		Input.LoadBinds({ Keys = CTRL.OneHanded, Pad = Input.Binds().Pad })
		UISound.Play("Confirm")
		refresh()
		save()
	end)
	Kit.text(access, { Name = "OneHandedNote", Text = "MOVE A D   JUMP W   LIGHT F   HEAVY R   BLOCK LSHIFT   DASH SPACE   SKILLS 1 2   ULT 3. RESET DEFAULTS IN CONTROLS PUTS THE OLD KEYS BACK.", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, 0.14 + #ACCESS * 0.125), Size = UDim2.fromScale(0.97, 0.12) })
	-- CONTROLS
	local controls = Kit.make("Frame", { Name = "Controls", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.05, 0.225), Size = UDim2.fromScale(0.9, 0.62) }, box)
	Kit.text(controls, { Name = "HeadAction", Text = "ACTION", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.3, 0.035) })
	Kit.text(controls, { Name = "HeadKey", Text = "KEYBOARD", TextColor3 = C.Dim, Position = UDim2.fromScale(0.46, 0), Size = UDim2.fromScale(0.24, 0.035) })
	Kit.text(controls, { Name = "HeadPad", Text = "GAMEPAD", TextColor3 = C.Dim, Position = UDim2.fromScale(0.74, 0), Size = UDim2.fromScale(0.24, 0.035) })
	local rows = {}
	local n = #CTRL.Order
	local rowH = 0.93 / n
	for i, a in ipairs(CTRL.Order) do
		local y = 0.05 + (i - 1) * rowH
		if i % 2 == 0 then
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, rowH) }, controls)
		end
		Kit.text(controls, { Name = "Name_" .. a, Text = CTRL.Names[a], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.01, y + rowH * 0.25), Size = UDim2.fromScale(0.42, rowH * 0.5) })
		local key = button(controls, "Key_" .. a, "", { Position = UDim2.fromScale(0.46, y + rowH * 0.08), Size = UDim2.fromScale(0.24, rowH * 0.84) }, C.Coal)
		local pad = Kit.text(controls, { Name = "Pad_" .. a, Text = "", TextColor3 = C.Cyan, Position = UDim2.fromScale(0.74, y + rowH * 0.25), Size = UDim2.fromScale(0.24, rowH * 0.5) })
		key.Activated:Connect(function()
			self:Listen(a)
		end)
		rows[a] = { Key = key, Pad = pad }
	end
	-- the clash prompt (a key already in use)
	local clash = Kit.make("Frame", { Name = "Clash", BackgroundColor3 = C.Ink, Visible = false, Position = UDim2.fromScale(0.05, 0.855), Size = UDim2.fromScale(0.9, 0.07), ZIndex = 5 }, box)
	Kit.make("UIStroke", { Color = C.Red, Thickness = 2 }, clash)
	local clashText = Kit.text(clash, { Name = "Text", Text = "", TextColor3 = C.Gold, ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.02, 0.25), Size = UDim2.fromScale(0.6, 0.5) })
	local swapB = button(clash, "Btn_SWAP", "SWAP", { ZIndex = 6, Position = UDim2.fromScale(0.64, 0.12), Size = UDim2.fromScale(0.16, 0.76) }, C.Red)
	local cancelB = button(clash, "Btn_CANCEL", "CANCEL", { ZIndex = 6, Position = UDim2.fromScale(0.82, 0.12), Size = UDim2.fromScale(0.16, 0.76) })
	for _, d in ipairs(clash:GetDescendants()) do
		if d:IsA("GuiObject") then
			d.ZIndex = 6
		end
	end
	local reset = button(box, "Btn_RESET", "RESET DEFAULTS", { Visible = false, Position = UDim2.fromScale(0.05, 0.9), Size = UDim2.fromScale(0.34, 0.07) }, C.Coal)
	local back = button(box, "Btn_BACK", "BACK", { Position = UDim2.fromScale(0.71, 0.9), Size = UDim2.fromScale(0.24, 0.07) })
	self.Hint = Kit.text(box, { Name = "Hint", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.4, 0.92), Size = UDim2.fromScale(0.3, 0.035) })

	refresh = function()
		for _, v in ipairs(VOLUMES) do
			local lv = nearest(volumeOf(v[1]))
			volButtons[v[1]].Label.Text = LEVELS[lv][1]
			for k, seg in ipairs(meters[v[1]]) do
				seg.BackgroundColor3 = k < lv and C.Cyan or C.Ink
			end
		end
		volButtons.Shake.Label.Text = Kit.ReduceMotion and "OFF" or "ON"
		for _, a in ipairs(ACCESS) do
			accessButtons[a[1]].Label.Text = a[5]() and a[4] or a[3]
			accessButtons[a[1]].Label.TextColor3 = a[5]() and C.Gold or C.Paper
		end
		for a, r in pairs(rows) do
			r.Key.Label.Text = self.Waiting == a and "PRESS A KEY" or Input.Label(a)
			r.Key.Label.TextColor3 = self.Waiting == a and C.Gold or C.Paper
			r.Pad.Text = Input.LabelOf(Input.Pad(a))
		end
		clash.Visible = self.Clash ~= nil
		if self.Clash then
			clashText.Text = string.format("%s IS USED BY %s", Input.LabelOf(self.Clash.Key), CTRL.Names[self.Clash.Other])
		end
	end
	Input.OnChanged(function()
		refresh()
	end)

	function self:SetTab(t)
		self.Tab = t
		self.Waiting, self.Clash = nil, nil
		Input.Capture(nil)
		audio.Visible = t == "audio"
		access.Visible = t == "access"
		controls.Visible = t == "controls"
		reset.Visible = t == "controls"
		self.Hint.Text = t == "controls" and "CLICK A KEY TO CHANGE IT" or ""
		for name, b in pairs(tabs) do
			b.BackgroundColor3 = name == t and C.Red or C.Navy
			b:SetAttribute("Base", b.BackgroundColor3)
		end
		refresh()
	end

	function self:Listen(a)
		UISound.Play("Select")
		self.Waiting, self.Clash = a, nil
		refresh()
		Input.Capture(function(keyName)
			self:Assign(a, keyName)
		end)
	end

	-- the next key arrived (Esc cancels; Roblox's own keys are refused)
	function self:Assign(a, keyName)
		self.Waiting = nil
		self.AssignedAt = os.clock() -- the same key press must not also reach OnKey (Esc would leave the screen)
		if keyName == "Escape" then
			refresh()
			return
		end
		if CTRL.Reserved[keyName] then
			UISound.Play("Locked")
			router.Toast(Input.LabelOf(keyName) .. " IS RESERVED BY ROBLOX")
			refresh()
			return
		end
		local ok, other = Input.SetKey(a, keyName, false)
		if ok then
			UISound.Play("Confirm")
			save()
		elseif other then
			UISound.Play("Locked")
			self.Clash = { Action = a, Key = keyName, Other = other }
		end
		refresh()
	end

	swapB.Activated:Connect(function()
		local c = self.Clash
		if c then
			Input.SetKey(c.Action, c.Key, true)
			self.Clash = nil
			UISound.Play("Confirm")
			save()
			refresh()
		end
	end)
	cancelB.Activated:Connect(function()
		self.Clash = nil
		UISound.Play("Back")
		refresh()
	end)
	reset.Activated:Connect(function()
		Input.ResetBinds()
		self.Clash, self.Waiting = nil, nil
		UISound.Play("Confirm")
		save()
		refresh()
	end)
	local function leave()
		Input.Capture(nil)
		self.Waiting, self.Clash = nil, nil
		UISound.Play("Back")
		if router.ReturnTo == "Game" then
			router.ReturnTo = nil
			router.Go("Game")
			router.Pause(true, true)
		else
			router.Go("Main")
		end
	end
	back.Activated:Connect(leave)

	function self:OnShow(tab)
		self:SetTab(tab == "controls" and "controls" or "audio")
	end
	function self:OnKey(k)
		if self.Waiting or os.clock() - (self.AssignedAt or -1) < 0.1 then
			return -- the capture takes this key
		end
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			leave()
		end
	end
	self:SetTab("audio")
	return self
end

return SettingsScreen
]==],
["ShopScreen"] = [==[--[[
	SHOP SCREEN  (StarterPlayerScripts.Duels.ShopScreen)   - ShopController
	Coins (earned in matches, saved on the server) buy BANNERS (your colour on the versus and results screens)
	and TITLES (a line under your name there). Each card: BUY <price> (press again to CONFIRM) / EQUIP /
	EQUIPPED (press again to take it off). Items that are not for coins show where they come from, once owned.
	ROBUX (DuelConfig.Products): a COINS tab and a PASSES tab appear only when at least one product in them has
	an id; a product with Id 0 is never shown. Robux prices are read live from Roblox for this player (never
	written in the game) and buying uses Roblox's own prompt; the server grants (Duels.Purchases).
	The server decides everything (Net "Buy" / "Equip"); the screen redraws from Net "Profile".
	ShopScreen.Build(router, stage, net) -> screen object    ShopScreen.Apply(profile)    ShopScreen.Data
	ShopScreen.Tabs() -> the tab keys shown now
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local ShopScreen = { Data = nil, Tab = "Banner" }
local C = Kit.C
local SHOP = DuelConfig.Shop
local ui = {}
local router, net

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	return b
end

local PRODUCTS = DuelConfig.Products
local prices = {} -- [id] = robux, read live from Roblox (nil while asking or when it failed)
local asked = {}

-- the live price of a product or pass, for this player (asks once; the screen redraws when it arrives)
local function price(id, kind)
	if prices[id] == nil and not asked[id] then
		asked[id] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, kind == "pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[id] = info.PriceInRobux
			else
				asked[id] = nil -- ask again next time the screen opens
			end
			if ui.Coins then
				ShopScreen.Refresh()
			end
		end)
	end
	return prices[id]
end

local function coinPacks()
	local out = {}
	for _, c in ipairs(PRODUCTS.Coins) do
		if (tonumber(c.Id) or 0) > 0 then
			table.insert(out, { Product = "coins", Pack = c })
		end
	end
	return out
end

local function passes()
	local d = ShopScreen.Data
	local out = {}
	for _, p in ipairs(PRODUCTS.Passes) do
		local owned = d and d.Passes and d.Passes[p.Key]
		if (tonumber(p.Id) or 0) > 0 and (owned or DuelConfig.PassOnSale(p)) then
			table.insert(out, { Product = "pass", Pass = p })
		end
	end
	return out
end

-- the tabs: cosmetics always; COINS and PASSES only when something in them is set up
function ShopScreen.Tabs()
	local t = { "Banner", "Title" }
	if #coinPacks() > 0 then
		table.insert(t, "Coins")
	end
	if #passes() > 0 then
		table.insert(t, "Passes")
	end
	return t
end

local TAB_LABEL = { Banner = "BANNERS", Title = "TITLES", Coins = "COINS", Passes = "PASSES" }
local TAB_ICON = { Banner = "Star", Title = "Medal", Coins = "Coin", Passes = "Shop" }

-- the tier label of an item (DuelConfig.Shop.Tiers: by price; no price = Special)
function ShopScreen.TierOf(it)
	if not it.Price then
		return SHOP.Special
	end
	for _, t in ipairs(SHOP.Tiers) do
		if it.Price >= t.Min then
			return t
		end
	end
	return SHOP.Tiers[#SHOP.Tiers]
end

local function myName()
	local lp = Players.LocalPlayer
	return string.upper(lp and lp.DisplayName or "PLAYER")
end

-- the preview nameplate: what your name looks like with this banner or title on the versus screen
local function drawPlate(card, it, d)
	local equippedBanner = d and DuelConfig.ShopById[d.Equipped.Banner or ""]
	local equippedTitle = d and DuelConfig.ShopById[d.Equipped.Title or ""]
	local banner = it.Kind == "Banner" and it or equippedBanner
	local title = it.Kind == "Title" and it or equippedTitle
	card.Swatch.BackgroundColor3 = banner and banner.Color or C.Plum
	card.PlateName.Text = myName()
	card.TitleText.Text = title and title.Name or "FIGHTER"
	card.TitleText.TextColor3 = it.Kind == "Title" and C.Gold or C.Paper
	card.TitleText.TextTransparency = (it.Kind == "Title" or title) and 0 or 0.4
end

local function setButton(card, label, color, ink)
	card.Btn.Label.Text = label
	card.Btn.BackgroundColor3 = color
	card.Btn.Label.TextColor3 = ink and C.Ink or C.Paper
end

local function refresh()
	local d = ShopScreen.Data
	ui.Coins.Text = d and tostring(d.Coins) or "..."
	ui.Record.Text = d and ("WINS " .. d.Wins .. "   LOSSES " .. d.Losses) or ""
	local tabs = ShopScreen.Tabs()
	local shown = {}
	for i, key in ipairs(tabs) do
		shown[key] = true
		local b = ui.Tabs[key]
		local on = key == ShopScreen.Tab
		b.Visible = true
		b.Position = UDim2.fromScale(0.035 + (i - 1) * 0.165, 0.155)
		b.BackgroundColor3 = on and C.Red or C.Ink
		b.Label.TextColor3 = on and C.Paper or C.Dim
		Kit.tint(b.Icon, on and C.Gold or C.Dim)
		b.Under.Visible = on
	end
	for key, b in pairs(ui.Tabs) do
		if not shown[key] then
			b.Visible = false
		end
	end
	if not shown[ShopScreen.Tab] then
		ShopScreen.Tab = "Banner"
	end
	local entries = {}
	if ShopScreen.Tab == "Coins" then
		entries = coinPacks()
	elseif ShopScreen.Tab == "Passes" then
		entries = passes()
	else
		for _, it in ipairs(SHOP.Items) do
			-- coin items always; items that come from elsewhere only once you have them
			if it.Kind == ShopScreen.Tab and (it.Price or (d and d.Owned[it.Id])) then
				table.insert(entries, { Item = it })
			end
		end
	end
	ui.Empty.Visible = #entries == 0
	for i, card in ipairs(ui.Cards) do
		local e = entries[i]
		card.Frame.Visible = e ~= nil
		card.Entry = e
		if card.Item ~= (e and (e.Item or e.Pack or e.Pass)) then
			card.Confirm = nil
		end
		card.Item = e and (e.Item or e.Pack or e.Pass)
		card.Ribbon.Visible = false
		card.Edge.Color = C.Ink
		if e and e.Item then
			local it = e.Item
			local tier = ShopScreen.TierOf(it)
			card.Name.Text = it.Name
			card.Swatch.Visible = true
			card.TitleText.Visible = true
			card.Big.Visible = false
			drawPlate(card, it, d)
			card.Tier.Text = tier.Name
			card.Tier.TextColor3 = tier.Color
			card.TierBar.BackgroundColor3 = tier.Color
			card.Source.Text = it.Price and "" or ("FROM: " .. string.upper(it.Source or ""))
			local owned = d and d.Owned[it.Id]
			local equipped = d and d.Equipped[it.Kind] == it.Id
			card.Ribbon.Visible = equipped == true
			card.Edge.Color = equipped and C.Gold or (owned and C.Plum or C.Ink)
			if equipped then
				setButton(card, "EQUIPPED", C.Gold, true)
			elseif owned then
				setButton(card, "EQUIP", C.Blue)
			elseif card.Confirm and os.clock() < card.Confirm then
				setButton(card, "CONFIRM " .. it.Price .. "?", C.Gold, true)
			else
				setButton(card, "BUY " .. it.Price, (d and d.Coins >= it.Price) and C.Red or C.Coal)
			end
			card.BtnCoin.Visible = not owned and it.Price ~= nil
			card.Btn.Label.Position = UDim2.fromScale(card.BtnCoin.Visible and 0.2 or 0.08, 0.24)
			card.Btn.Label.Size = UDim2.fromScale(card.BtnCoin.Visible and 0.76 or 0.84, 0.52)
		elseif e then
			local pack, pass = e.Pack, e.Pass
			local owned = pass and d and d.Passes and d.Passes[pass.Key]
			card.Swatch.Visible = false
			card.Big.Visible = true
			card.Big.Text = pack and ("+" .. pack.Coins) or pass.Name
			card.TitleText.Visible = false
			card.Name.Text = pass and table.concat(pass.Lines or {}, " ") or "ADDED TO YOUR COINS"
			card.Tier.Text = pack and "COINS" or "PASS"
			card.Tier.TextColor3 = C.Gold
			card.TierBar.BackgroundColor3 = C.Gold
			card.Source.Text = ""
			card.BtnCoin.Visible = false
			card.Btn.Label.Position = UDim2.fromScale(0.08, 0.24)
			card.Btn.Label.Size = UDim2.fromScale(0.84, 0.52)
			local r = price(pack and pack.Id or pass.Id, pass and "pass" or "product")
			if owned then
				card.Ribbon.Visible = true
				card.Edge.Color = C.Gold
				setButton(card, "OWNED", C.Gold, true)
			else
				setButton(card, r and ("R$ " .. r) or "...", C.Red)
			end
		end
	end
end
ShopScreen.Refresh = function()
	refresh()
end

function ShopScreen.Apply(t)
	if type(t) == "table" then
		ShopScreen.Data = t
		if ui.Coins then
			refresh()
		end
	end
end

-- a small hover lift for any button or card
local function lift(target, scaleObj)
	target.MouseEnter:Connect(function()
		UISound.Play("Hover")
		Kit.anim(0.1, function(t)
			scaleObj.Scale = 1 + 0.035 * t
		end)
	end)
	target.MouseLeave:Connect(function()
		local from = scaleObj.Scale
		Kit.anim(0.1, function(t)
			scaleObj.Scale = from + (1 - from) * t
		end)
	end)
end

local COLS, ROWS = 4, 2
function ShopScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86) })
	-- header: a red rule, the shop icon and title, your coins and record
	Kit.make("Frame", { Name = "TopRule", BackgroundColor3 = C.Red, Size = UDim2.new(1, 0, 0.012, 0) }, box)
	Kit.icon(box, "Shop", C.Gold, { Name = "Icon", Position = UDim2.fromScale(0.035, 0.035), Size = UDim2.fromScale(0.045, 0.08) })
	Kit.text(box, { Name = "Title", Text = "SHOP", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.09, 0.04), Size = UDim2.fromScale(0.25, 0.07) })
	Kit.text(box, { Name = "Tag", Text = "COSMETICS ONLY: NOTHING HERE CHANGES A FIGHT", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.09, 0.112), Size = UDim2.fromScale(0.4, 0.025) })
	local purse = Kit.make("Frame", { Name = "Purse", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.965, 0.04), Size = UDim2.fromScale(0.2, 0.075) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, purse)
	Kit.icon(purse, "Coin", C.Gold, { Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.2, 0.72) })
	ui.Coins = Kit.text(purse, { Name = "Coins", Text = "...", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.64, 0.6) })
	ui.Record = Kit.text(box, { Name = "Record", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.965, 0.122), Size = UDim2.fromScale(0.25, 0.025) })
	-- tabs (COINS / PASSES only show when something in them is set up)
	ui.Tabs = {}
	for i, kind in ipairs({ "Banner", "Title", "Coins", "Passes" }) do
		local b = Kit.make("TextButton", { Name = "Tab_" .. kind:upper(), Text = "", AutoButtonColor = true, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.035 + (i - 1) * 0.165, 0.155), Size = UDim2.fromScale(0.15, 0.065) }, box)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, b)
		b:SetAttribute("Icon", true)
		local ic = Kit.icon(b, TAB_ICON[kind], C.Dim, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.2, 0.64) })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ic)
		Kit.text(b, { Name = "Label", Text = TAB_LABEL[kind], Position = UDim2.fromScale(0.3, 0.26), Size = UDim2.fromScale(0.64, 0.48), TextXAlignment = Enum.TextXAlignment.Left })
		Kit.make("Frame", { Name = "Under", BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.08), Visible = false }, b)
		b.Activated:Connect(function()
			ShopScreen.Tab = kind
			UISound.Play("Move")
			refresh()
		end)
		ui.Tabs[kind] = b
	end
	Kit.make("Frame", { Name = "TabRule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.035, 0.226), Size = UDim2.fromScale(0.93, 0.004) }, box)
	ui.Empty = Kit.text(box, { Name = "Empty", Text = "NOTHING HERE YET", Visible = false, TextColor3 = C.Dim, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.4, 0.04) })
	-- cards: 4 x 2, each a nameplate preview, a tier, a name and one button
	ui.Cards = {}
	local cw, ch, gx, gy, x0, y0 = 0.215, 0.29, 0.02, 0.025, 0.035, 0.25
	for i = 1, COLS * ROWS do
		local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
		local f = Kit.make("Frame", { Name = "Card" .. i, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(x0 + col * (cw + gx), y0 + row * (ch + gy)), Size = UDim2.fromScale(cw, ch) }, box)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, f)
		local scale = Kit.make("UIScale", { Scale = 1 }, f)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 175)) }, f)
		-- tier strip along the top
		local tierBar = Kit.make("Frame", { Name = "TierBar", BackgroundColor3 = C.Dim, Size = UDim2.fromScale(1, 0.025) }, f)
		local tier = Kit.text(f, { Name = "Tier", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.05), Size = UDim2.fromScale(0.5, 0.06) })
		-- the preview: a nameplate in the banner's colour with your name and a title line
		local sw = Kit.make("Frame", { Name = "Swatch", BackgroundColor3 = C.Plum, ClipsDescendants = true, Position = UDim2.fromScale(0.07, 0.14), Size = UDim2.fromScale(0.86, 0.36) }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, sw)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 105, 130)) }, sw)
		for k = 0, 3 do
			Kit.make("Frame", { Name = "Stripe", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.86, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.55 + k * 0.13, 0.5), Size = UDim2.fromScale(0.05, 1.8), Rotation = 20 }, sw)
		end
		Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Paper, BackgroundTransparency = 0.3, Size = UDim2.fromScale(0.03, 1) }, sw)
		local plateName = Kit.text(sw, { Name = "PlateName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.16), Size = UDim2.fromScale(0.86, 0.34), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local tt = Kit.text(sw, { Name = "TitleText", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.58), Size = UDim2.fromScale(0.86, 0.24), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		-- the coin and pass cards: one big line instead of the plate
		local big = Kit.text(f, { Name = "Big", Text = "", Visible = false, TextColor3 = C.Gold, TextWrapped = true, Position = UDim2.fromScale(0.07, 0.16), Size = UDim2.fromScale(0.86, 0.3), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local name = Kit.text(f, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.07, 0.54), Size = UDim2.fromScale(0.86, 0.1) })
		local src = Kit.text(f, { Name = "Source", Text = "", TextColor3 = C.Dim, Position = UDim2.fromScale(0.07, 0.655), Size = UDim2.fromScale(0.86, 0.05) })
		-- the EQUIPPED ribbon across the top-right corner
		local ribbon = Kit.make("Frame", { Name = "Ribbon", BackgroundColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.045), Size = UDim2.fromScale(0.34, 0.075) }, f)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, ribbon)
		Kit.text(ribbon, { Name = "Label", Text = "ON", TextColor3 = C.Ink, Position = UDim2.fromScale(0.1, 0.15), Size = UDim2.fromScale(0.8, 0.7) })
		local card = { Home = f.Position, Frame = f, Edge = edge, Swatch = sw, PlateName = plateName, TitleText = tt, Big = big, Name = name, Source = src, Tier = tier, TierBar = tierBar, Ribbon = ribbon }
		card.Btn = button(f, "Btn_ITEM", "", { Position = UDim2.fromScale(0.07, 0.74), Size = UDim2.fromScale(0.86, 0.19) })
		card.Btn.Label.Position = UDim2.fromScale(0.08, 0.24)
		card.Btn.Label.Size = UDim2.fromScale(0.84, 0.52)
		card.BtnCoin = Kit.icon(card.Btn, "Coin", C.Gold, { Name = "Coin", Position = UDim2.fromScale(0.04, 0.2), Size = UDim2.fromScale(0.14, 0.6), Visible = false })
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, card.BtnCoin)
		lift(card.Btn, scale)
		card.Btn.Activated:Connect(function()
			local e, d = card.Entry, ShopScreen.Data
			if not (e and d) then
				return
			end
			if e.Pack then
				UISound.Play("Select")
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, e.Pack.Id) -- Roblox's own confirm
				return
			elseif e.Pass then
				if not (d.Passes and d.Passes[e.Pass.Key]) then
					UISound.Play("Select")
					MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, e.Pass.Id)
				end
				return
			end
			local it = e.Item
			if d.Equipped[it.Kind] == it.Id then
				net:FireServer("Equip", it.Kind) -- take it off
				UISound.Play("Back")
			elseif d.Owned[it.Id] then
				net:FireServer("Equip", it.Id)
				UISound.Play("Select")
			elseif not it.Price then
				UISound.Play("Locked")
			elseif d.Coins < it.Price then
				UISound.Play("Locked")
				router.Toast("NOT ENOUGH COINS: WIN MATCHES TO EARN MORE")
			elseif card.Confirm and os.clock() < card.Confirm then
				card.Confirm = nil
				net:FireServer("Buy", it.Id)
				UISound.Play("Confirm")
			else
				card.Confirm = os.clock() + 3 -- a coin purchase needs a second press
				UISound.Play("Select")
				refresh()
				task.delay(3.05, refresh)
			end
		end)
		ui.Cards[i] = card
	end
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.93), Size = UDim2.fromScale(0.18, 0.065) })
	Kit.icon(back, "Back", C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.06, 0.2), Size = UDim2.fromScale(0.14, 0.6) })
	back.Label.Position = UDim2.fromScale(0.22, 0.22)
	back.Label.Size = UDim2.fromScale(0.7, 0.56)
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Main")
	end)
	refresh()
	return {
		OnShow = function()
			refresh()
			-- the cards rise in one after another
			for i, card in ipairs(ui.Cards) do
				local home = card.Home
				Kit.anim(0.18 + i * 0.03, function(t)
					card.Frame.Position = home + UDim2.fromScale(0, 0.04 * (1 - t))
				end, function()
					card.Frame.Position = home
				end)
			end
		end,
		OnKey = function(_, k)
			if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
				router.Go("Main")
			end
		end,
	}
end

return ShopScreen
]==],
["TouchControls"] = [==[--[[
	TOUCH CONTROLS  (StarterPlayerScripts.Duels.TouchControls)   phones and tablets
	On a touch screen the fight HUD gets round buttons that press the same actions the keys do (Input.Press /
	Input.Release), so every move, combo, cancel, special and the ultimate works the same on mobile.
	  left thumb   LEFT / RIGHT (double-tap to run), DOWN (crouch), and JUMP above them. A thumb can slide
	               from one arrow to another without lifting (like a d-pad)
	  right thumb  a big LIGHT button with HEAVY, GUARD (hold), DASH, SKILL 1 / 2, ULT and STANCE around it
	Every button: a see-through disc with a ring in its colour, a pixel icon and a small name; pressed, it
	shrinks a little and fills with its colour. SKILL buttons show your fighter's own skill icons, darken
	while cooling down and count the seconds; the ULT ring fills with your meter and pulses when it is full.
	Several fingers at once are fine (each button tracks its own touches); a finger lifted anywhere, even off
	the button, always lets go.

	TouchControls.Build(hud, force)   shown when the device has touch (force: always, for tests)
	TouchControls.Step(model, now)   every frame: cooldowns, meter, the BURST button, skill icons
	TouchControls.Buttons[action] -> { B, Ring, Icon, Shade, Count, Color, Held }
]]
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))

local TouchControls = { Buttons = {} }
local C = Kit.C

-- Layout: every button is a circle placed by its centre, d = its width as a share of the cluster;
-- aspect = the cluster's width / height. The boxes never overlap (checked by the tests).
-- { action, label, x, y, d, colour, hidden at start }
TouchControls.MoveAspect = 1.25
TouchControls.ActAspect = 1.15
TouchControls.MoveLayout = {
	{ "Left", "", 0.17, 0.70, 0.28 },
	{ "Right", "", 0.63, 0.70, 0.28 },
	{ "Down", "", 0.40, 0.90, 0.16 },
	{ "Jump", "JUMP", 0.40, 0.26, 0.28, "Cyan" },
}
TouchControls.ActLayout = {
	{ "Light", "LIGHT", 0.76, 0.68, 0.30, "Red" },
	{ "Heavy", "HEAVY", 0.47, 0.80, 0.20, "Gold" },
	{ "Block", "GUARD", 0.24, 0.84, 0.18, "Cyan" },
	{ "Dodge", "DASH", 0.50, 0.50, 0.18, "Paper" },
	{ "Ability1", "SKILL 1", 0.62, 0.24, 0.18, "Cyan" },
	{ "Ability2", "SKILL 2", 0.88, 0.24, 0.18, "Cyan" },
	{ "Ultimate", "ULT", 0.36, 0.24, 0.20, "Gold" },
	{ "Stance", "STANCE", 0.22, 0.53, 0.16, "Dim" },
	-- shown only while a burst is possible (being hit, enough meter, not used this match)
	{ "Burst", "BURST", 0.12, 0.24, 0.16, "Red", true },
}
TouchControls.Icons = {
	Left = "Left", Right = "Arrow", Down = "Down", Jump = "Up",
	Light = "Fist", Heavy = "Heavy", Block = "Shield", Dodge = "Dash",
	Ability1 = "Dash", Ability2 = "Wave", Ultimate = "Star", Stance = "Stance", Burst = "Burst",
}
local MOVE = { Left = true, Right = true, Down = true }

local function setIcon(btn, kind)
	if btn.Kind == kind then
		return
	end
	if btn.Icon then
		btn.Icon:Destroy()
	end
	local big = btn.Label.Text == ""
	btn.Icon = Kit.icon(btn.B, kind, btn.Color, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, big and 0.5 or 0.4),
		Size = UDim2.fromScale(big and 0.46 or 0.36, big and 0.46 or 0.36),
		ZIndex = 4,
	})
	for _, px in ipairs(btn.Icon:GetChildren()) do
		if px:IsA("GuiObject") then
			px.ZIndex = 4
		end
	end
	btn.Kind = kind
end

-- pressed or let go: the look follows
local function look(btn)
	local on = next(btn.Held) ~= nil
	btn.Scale.Scale = on and 0.88 or 1
	btn.B.BackgroundColor3 = on and btn.Color or C.Ink
	btn.B.BackgroundTransparency = on and 0.15 or 0.45
	btn.Ring.Transparency = on and 0 or 0.15
	if btn.Icon then
		Kit.tint(btn.Icon, on and C.Ink or btn.Color)
	end
	btn.Label.TextColor3 = on and C.Ink or C.Paper
end

local function hold(btn, io)
	local was = next(btn.Held) ~= nil
	btn.Held[io] = true
	if not was then
		Input.Press(btn.Action)
	end
	look(btn)
end

local function letGo(btn, io)
	if not btn.Held[io] then
		return
	end
	btn.Held[io] = nil
	if next(btn.Held) == nil then
		Input.Release(btn.Action)
	end
	look(btn)
end

local function pad(parent, e, aspect)
	local action, label, x, y, d = e[1], e[2], e[3], e[4], e[5]
	local color = C[e[6] or "Paper"] or C.Paper
	local b = Kit.make("TextButton", {
		Name = "Touch_" .. action,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.45,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(d, d * aspect),
		Visible = not e[7],
		ZIndex = 2,
	}, parent)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, b)
	local scale = Kit.make("UIScale", { Scale = 1 }, b)
	local ring = Kit.make("UIStroke", { Name = "Ring", Color = color, Thickness = 3, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	-- the dark sweep that covers a cooling-down skill (or the empty part of the ULT meter), from the top
	local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0), ZIndex = 5 }, b)
	Kit.make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shade)
	local lbl = Kit.text(b, { Name = "Label", Text = label, TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromScale(0.74, 0.17), ZIndex = 6, TextStrokeTransparency = 0.3, TextStrokeColor3 = C.Ink })
	Kit.cap(lbl, 18)
	local count = Kit.text(b, { Name = "Count", Text = "", TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.3), ZIndex = 7, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	local btn = { Action = action, B = b, Ring = ring, Shade = shade, Label = lbl, Count = count, Scale = scale, Color = color, Held = {}, Move = MOVE[action] }
	setIcon(btn, TouchControls.Icons[action] or "Star")
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			hold(btn, io)
		end
	end)
	b.InputEnded:Connect(function(io)
		letGo(btn, io)
	end)
	TouchControls.Buttons[action] = btn
	look(btn)
	return b
end

-- is a screen point inside a button's circle?
local function over(btn, pos)
	local b = btn.B
	if not b.Visible then
		return false
	end
	local c = b.AbsolutePosition + b.AbsoluteSize / 2
	local r = math.min(b.AbsoluteSize.X, b.AbsoluteSize.Y) / 2
	local dx, dy = pos.X - c.X, pos.Y - c.Y
	return dx * dx + dy * dy <= (r * 1.1) ^ 2
end

-- a finger lifted anywhere lets go of every button it held; a thumb sliding over the arrows changes direction
local hooked = false
local function hookGlobal()
	if hooked then
		return
	end
	hooked = true
	UIS.InputEnded:Connect(function(io)
		for _, btn in pairs(TouchControls.Buttons) do
			letGo(btn, io)
		end
	end)
	UIS.InputChanged:Connect(function(io)
		if io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local from, to
		for _, btn in pairs(TouchControls.Buttons) do
			if btn.Move then
				if btn.Held[io] then
					from = btn
				elseif over(btn, io.Position) then
					to = btn
				end
			end
		end
		if from and to then
			letGo(from, io)
			hold(to, io)
		end
	end)
end

function TouchControls.Build(hud, force)
	local root = Kit.make("Frame", { Name = "Touch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = force or UIS.TouchEnabled }, hud)
	TouchControls.Root = root
	local left = Kit.make("Frame", { Name = "Move", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromScale(0.3, 0.42) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.MoveAspect }, left)
	for _, e in TouchControls.MoveLayout do
		pad(left, e, TouchControls.MoveAspect)
	end
	local right = Kit.make("Frame", { Name = "Act", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromScale(0.34, 0.5) }, root)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = TouchControls.ActAspect }, right)
	for _, e in TouchControls.ActLayout do
		pad(right, e, TouchControls.ActAspect)
	end
	hookGlobal()
	return root
end

-- the fight is over or a menu is up: nothing stays held
function TouchControls.ReleaseAll()
	for _, btn in pairs(TouchControls.Buttons) do
		for io in pairs(btn.Held) do
			letGo(btn, io)
		end
	end
end

function TouchControls.Step(model, now)
	if not (TouchControls.Root and TouchControls.Root.Visible and model) then
		return
	end
	now = now or os.clock()
	local t = DuelConfig.Now()
	local fid = model:GetAttribute("FighterId") or 1
	-- SKILLS: this fighter's own icons; a dark sweep and the seconds left while cooling down
	for i = 1, 2 do
		local btn = TouchControls.Buttons["Ability" .. i]
		local name = Moves.Special(fid, i)
		local m = Moves.Get(name or "")
		setIcon(btn, name or "Star")
		local left = math.max(0, (model:GetAttribute("Cd" .. i) or 0) - t)
		local total = (m and m.Cooldown) or 3.5
		btn.Shade.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
		btn.Count.Text = left > 0.05 and tostring(math.ceil(left)) or ""
		btn.Label.Visible = left <= 0.05
	end
	-- BURST: only while it can be used
	local bu = TouchControls.Buttons.Burst
	if bu then
		local can = model:GetAttribute("Action") == "hurt" and not model:GetAttribute("BurstUsed") and (model:GetAttribute("Meter") or 0) >= DuelConfig.Combat.Burst.Meter
		bu.B.Visible = can
		if not can then
			for io in pairs(bu.Held) do
				letGo(bu, io)
			end
		end
	end
	-- ULT: the empty part of the meter darkens it; full, the ring pulses gold to red and the disc lights up
	local u = TouchControls.Buttons.Ultimate
	local meter = math.clamp((model:GetAttribute("Meter") or 0) / DuelConfig.Combat.MeterMax, 0, 1)
	u.Shade.Size = UDim2.fromScale(1, 1 - meter)
	if meter >= 1 then
		local k = (math.sin(now * 6) + 1) / 2
		u.Ring.Color = C.Gold:Lerp(C.Red, k)
		u.Ring.Thickness = 3 + 2 * k
		u.Label.Text = "READY"
	else
		u.Ring.Color = u.Color
		u.Ring.Thickness = 3
		u.Label.Text = "ULT"
	end
end

return TouchControls
]==],
["TrainingPanel"] = [==[--[[
	TRAINING PANEL  (StarterPlayerScripts.Duels.TrainingPanel)   the practice read-outs, TRAINING only
	  INPUTS   your last presses, newest on top, with the frames since the press before it (60 per second)
	  FRAMES   the frame data of the move you last used (shared FrameData: startup, active, recovery,
	           advantage on hit and on block, damage), and how your last attack ended: HIT, BLOCKED, PARRIED
	  HITBOXES (off by default) a box over each fighter's attack reach while they swing: yellow during
	           the wind-up, red while it can land. Same box the server tests (Combat inBox).
	Toggles live in the pause menu (TRAINING DATA, HITBOXES). They are this machine's view only; the
	infinite meter is the server's (Net "TrainingOption").
	TrainingPanel.Build(hud)   TrainingPanel.Step(now)   TrainingPanel.Data / TrainingPanel.Hitboxes (bools)
	TrainingPanel.Active() -> bool (in a TRAINING match, outside a lesson)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local FrameData = require(RS.Duels:WaitForChild("FrameData"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))

local TrainingPanel = { Data = true, Hitboxes = false }
local C = DuelConfig.Ui
local LINES = 10
local SHORT = {
	Left = "<", Right = ">", Jump = "^", Down = "v", Light = "LIGHT", Heavy = "HEAVY", Block = "BLOCK", Dodge = "DASH",
	Ability1 = "SKILL 1", Ability2 = "SKILL 2", Ultimate = "ULT", Stance = "STANCE", Burst = "BURST", Pause = "PAUSE",
}
local root, inputs, frames, result
local lastMove, lastResult = nil, ""
local boxes = {}

function TrainingPanel.Build(hud)
	root = Kit.make("Frame", { Name = "TrainingPanel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, hud)
	local left = Kit.panel(root, { Name = "Inputs", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.01, 0.55), Size = UDim2.fromScale(0.12, 0.42) })
	Kit.text(left, { Name = "Title", Text = "INPUTS", TextColor3 = C.Gold, Position = UDim2.fromScale(0.06, 0.02), Size = UDim2.fromScale(0.88, 0.07) })
	inputs = {}
	for i = 1, LINES do
		inputs[i] = Kit.text(left, {
			Name = "Line" .. i,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = (i - 1) * 0.06,
			Position = UDim2.fromScale(0.08, 0.11 + (i - 1) * 0.088),
			Size = UDim2.fromScale(0.86, 0.075),
		})
	end
	local right = Kit.panel(root, { Name = "Frames", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.99, 0.24), Size = UDim2.fromScale(0.26, 0.15) })
	Kit.text(right, { Name = "Title", Text = "FRAME DATA", TextColor3 = C.Gold, Position = UDim2.fromScale(0.04, 0.04), Size = UDim2.fromScale(0.6, 0.2) })
	result = Kit.text(right, { Name = "Result", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0.04), Size = UDim2.fromScale(0.46, 0.2) })
	frames = Kit.text(right, { Name = "Body", Text = "ATTACK TO SEE ITS FRAMES", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.3), Size = UDim2.fromScale(0.92, 0.62) })
end

function TrainingPanel.Active()
	if Tutorial.Active then
		return false
	end
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
			return true
		end
	end
	return false
end

local function frameCount(dt)
	return math.floor(dt * 60 + 0.5)
end

local function stepInputs(now)
	local h = Input.History()
	for i = 1, LINES do
		local e = h[#h - i + 1]
		local line = inputs[i]
		if e then
			local prev = h[#h - i]
			local gap = prev and frameCount(e.At - prev.At) or nil
			line.Text = string.format("%-8s%s", SHORT[e.Action] or string.upper(e.Action), gap and gap < 600 and (gap .. "F") or "")
		else
			line.Text = ""
		end
	end
end

-- how the attack ended: read off the opponent's attributes (the server's verdict)
local function stepResult(me, opp)
	local move = me:GetAttribute("Move")
	if type(move) == "string" and move ~= "" and me:GetAttribute("Action") == "attack" and move ~= lastMove then
		lastMove = move
		lastResult = ""
		local d = FrameData.Of(move)
		frames.Text = (d and string.upper(move) .. "\n" or "") .. FrameData.Text(move)
		TrainingPanel.Since = DuelConfig.Now()
	elseif me:GetAttribute("Action") ~= "attack" then
		lastMove = nil
	end
	if opp and TrainingPanel.Since then
		local since = TrainingPanel.Since
		if (opp:GetAttribute("ParryAt") or 0) >= since then
			lastResult = "PARRIED"
		elseif (opp:GetAttribute("BlockedAt") or 0) >= since then
			lastResult = "BLOCKED"
		elseif (opp:GetAttribute("HitAt") or 0) >= since then
			lastResult = "HIT"
		end
	end
	result.Text = lastResult
	result.TextColor3 = lastResult == "HIT" and C.Gold or (lastResult == "" and C.Paper or C.Cyan)
end

local function box(m)
	local b = boxes[m]
	if not b or not b.Parent then
		b = Kit.make("Part", {
			Name = "Hitbox",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.6,
			Size = Vector3.new(1, 1, 0.2),
		}, workspace)
		boxes[m] = b
	end
	return b
end

local function hideBoxes()
	for m, b in pairs(boxes) do
		b.Transparency = 1
		if not m.Parent then
			b:Destroy()
			boxes[m] = nil
		end
	end
end

-- the reach box of a swing in progress (the server's inBox: -0.6 behind to Reach in front; a ground move
-- reaches Height above and below, an air move from 1.5 above down to Height below)
local function stepBoxes(fighters)
	hideBoxes()
	for _, m in ipairs(fighters) do
		local r = m:FindFirstChild("HumanoidRootPart")
		local mv = Moves.Get(m:GetAttribute("Move") or "")
		if r and mv and mv.Reach and m:GetAttribute("Action") == "attack" then
			local age = DuelConfig.Now() - (m:GetAttribute("ActionAt") or 0)
			if age < mv.Startup + mv.Active then
				local face = m:GetAttribute("Face") or 1
				local reach = mv.Reach * DuelConfig.StanceMod(m:GetAttribute("FighterId"), m:GetAttribute("Stance"), "Reach")
				local top, bottom = mv.Height, -mv.Height
				if mv.Air then
					top, bottom = 1.5, -mv.Height
				end
				local w = reach + 0.6
				local cx = r.Position.X + face * (reach - 0.6) / 2
				local b = box(m)
				b.Size = Vector3.new(w, top - bottom, 0.2)
				b.CFrame = CFrame.new(cx, r.Position.Y + (top + bottom) / 2, 1)
				b.Color = age >= mv.Startup and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(255, 210, 60)
				b.Transparency = 0.55
			end
		end
	end
end

function TrainingPanel.Step(now)
	if not root then
		return
	end
	local on = TrainingPanel.Active()
	root.Visible = on and TrainingPanel.Data
	if not on then
		hideBoxes()
		return
	end
	local me = Players.LocalPlayer.Character
	local fighters = MatchLink.Fighters()
	if TrainingPanel.Data and me then
		local opp
		for _, m in ipairs(fighters) do
			if m ~= me then
				opp = m
			end
		end
		stepInputs(now)
		stepResult(me, opp)
	end
	if TrainingPanel.Hitboxes then
		stepBoxes(fighters)
	else
		hideBoxes()
	end
end

return TrainingPanel
]==],
["Tutorial"] = [==[--[[
	TUTORIAL  (StarterPlayerScripts.Duels.Tutorial)   the TutorialController
	Thirteen lessons played in the arena against a training dummy, each one: a short objective, the keys to press
	(always the player's own bindings, read from Input), a checklist that ticks as the game sees you do it,
	"GOOD!" feedback on each tick, and "LESSON COMPLETE" before the next one. What it watches is what the
	server decided (hits, combos, blocks, the ultimate landing), so a lesson is passed by really doing it.
	  1 MOVEMENT   2 JUMPING   3 LIGHT AND HEAVY   4 GROUND COMBOS   5 BLOCK AND DODGE   6 LAUNCHERS AND AIR
	  7 ABILITY 1   8 ABILITY 2   9 ULTIMATE   10 STANCES   11 THROWS   12 PARRY   13 PRACTICE FIGHT
	The dummy changes per lesson (stands still, swings at you, fights back) through Net "PartnerMode".
	PAUSE offers RESTART LESSON, SKIP LESSON and LEAVE TUTORIAL.

	Tutorial.Build(hud, router, net)   Tutorial.Start(fighter)   Tutorial.Stop()   Tutorial.Step(now)
	Tutorial.Restart()   Tutorial.Skip()   Tutorial.Active -> bool   Tutorial.Lesson -> number
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Tutorial = { Active = false, Lesson = 1 }
local C = DuelConfig.Ui
local net, router, ui
local ev -- what the player has done this lesson
local watch -- last seen attribute values
local doneAt -- when the lesson's goals were all met

local function key(a)
	return "[" .. Input.Label(a) .. "]"
end

local function myBody()
	return Players.LocalPlayer.Character
end

local function dummy()
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Partner") then
			return m
		end
	end
	return nil
end

local function specialName(slot)
	local me = myBody()
	local fid = me and me:GetAttribute("FighterId") or 1
	local _, name = Moves.Special(fid, slot)
	return name, Moves.Special(fid, slot)
end

-- each goal: label, how many, and which counter in ev
Tutorial.Lessons = {
	{ Title = "MOVEMENT", Mode = "stand", Text = function()
		return "Walk with " .. key("Left") .. " and " .. key("Right") .. ". Tap a direction twice to RUN. Hold " .. key("Down") .. " to crouch."
	end, Goals = { { "WALK LEFT", 1, "WalkL" }, { "WALK RIGHT", 1, "WalkR" }, { "RUN", 1, "Run" }, { "CROUCH", 1, "Crouch" } } },
	{ Title = "JUMPING", Mode = "stand", Text = function()
		return "Press " .. key("Jump") .. " to jump: hold it for a full jump, tap it for a short hop. Steer in the air with " .. key("Left") .. " " .. key("Right") .. "."
	end, Goals = { { "JUMP", 3, "Jumps" }, { "MOVE IN THE AIR", 1, "AirMove" } } },
	{ Title = "LIGHT AND HEAVY", Mode = "stand", Text = function()
		return key("Light") .. " is a fast light attack. " .. key("Heavy") .. " is a slower heavy hit that launches. Hit the dummy with both."
	end, Goals = { { "LAND A LIGHT ATTACK", 2, "LightHits" }, { "LAND A HEAVY ATTACK", 1, "HeavyHits" } } },
	{ Title = "GROUND COMBOS", Mode = "stand", Text = function()
		return "Press " .. key("Light") .. " again as each hit lands: three lights chain into a finisher. Then end a string with " .. key("Heavy") .. "."
	end, Goals = { { "3-HIT COMBO", 1, "Combo3" }, { "LIGHTS INTO HEAVY", 1, "LightHeavy" } } },
	{ Title = "BLOCK AND DODGE", Mode = "swing", Text = function()
		return "The dummy swings now. Hold " .. key("Block") .. " to guard (you only take a scratch). Press " .. key("Dodge") .. " to dash through an attack."
	end, Goals = { { "BLOCK A HIT", 2, "Blocks" }, { "DODGE", 2, "Dodges" } } },
	{ Title = "LAUNCHERS AND AIR COMBOS", Mode = "stand", Text = function()
		return "Hit with " .. key("Heavy") .. " to launch, jump straight after them with " .. key("Jump") .. ", then hit in the air with " .. key("Light") .. ". " .. key("Heavy") .. " in the air slams them down."
	end, Goals = { { "LAUNCH THEM", 1, "Launches" }, { "HIT THEM IN THE AIR", 2, "AirHits" } } },
	{ Title = "ABILITY 1", Mode = "stand", Text = function()
		local name = specialName(1)
		return "Press " .. key("Ability1") .. " for " .. name .. ". Abilities hit hard but have a cooldown (the dark cover on its HUD slot)."
	end, Goals = { { "LAND ABILITY 1", 2, "S1Hits" } } },
	{ Title = "ABILITY 2", Mode = "stand", Text = function()
		local name = specialName(2)
		return "Press " .. key("Ability2") .. " for " .. name .. ". Cancel a light string into an ability for a combo."
	end, Goals = { { "LAND ABILITY 2", 2, "S2Hits" } } },
	{ Title = "ULTIMATE", Mode = "stand", Text = function()
		return "Hits fill the meter under your health. When it reads ULTIMATE READY, get close and press " .. key("Ultimate") .. ". (Training fills it for you after a moment.)"
	end, Goals = { { "LAND YOUR ULTIMATE", 1, "Ults" } } },
	{ Title = "STANCES", Mode = "stand", Text = function()
		local me = myBody()
		local sd = me and DuelConfig.StanceOf(me:GetAttribute("FighterId"))
		local names = sd and (sd.A .. " and " .. sd.B) or "two stances"
		return "Every fighter has two stances: " .. names .. ". Press " .. key("Stance") .. " on the ground to switch. Stance B trades a little of one thing for another: watch the badge by your name."
	end, Goals = { { "SWITCH STANCE", 2, "Stances" }, { "HIT IN STANCE B", 2, "BHits" } } },
	{ Title = "THROWS", Mode = "block", Text = function()
		return "The dummy hides behind its guard. Walk up close and press " .. key("Light") .. " while holding " .. key("Block") .. " to THROW: it goes through any guard. (Thrown yourself? Press " .. key("Light") .. " at once to escape.)"
	end, Goals = { { "THROW THE DUMMY", 2, "Throws" } } },
	{ Title = "PARRY", Mode = "swing", Text = function()
		return "Press " .. key("Block") .. " just before a hit lands to PARRY it: no damage, a little meter, and the attacker reels. Tap it too early and you are open for a moment. Last: " .. key("Burst") .. " while being comboed BURSTS free, once a match, for half your meter."
	end, Goals = { { "PARRY A HIT", 1, "Parries" } } },
	{ Title = "PRACTICE FIGHT", Mode = "fight", Text = function()
		return "Put it all together: the dummy fights back now. Knock it out!"
	end, Goals = { { "WIN THE FIGHT", 1, "Kos" } } },
}

function Tutorial.Build(hud, r, remote)
	router, net = r, remote
	ui = {}
	local box = Kit.panel(hud, { Name = "Tutorial", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.5, 0.2), ZIndex = 12 })
	ui.Box = box
	ui.Head = Kit.text(box, { Name = "Head", Text = "", TextColor3 = C.Gold, ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.94, 0.14) })
	ui.Text = Kit.text(box, { Name = "Objective", Text = "", TextScaled = true, TextWrapped = true, ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.03, 0.28), Size = UDim2.fromScale(0.94, 0.32) })
	ui.Goals = {}
	for i = 1, 4 do
		local g = Kit.text(box, { Name = "Goal" .. i, Text = "", ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03 + ((i - 1) % 2) * 0.48, 0.64 + math.floor((i - 1) / 2) * 0.16), Size = UDim2.fromScale(0.46, 0.12) })
		ui.Goals[i] = g
	end
	ui.Pop = Kit.text(hud, { Name = "TutorialPop", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 14, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.09), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.PopScale = Kit.make("UIScale", { Scale = 1 }, ui.Pop)
	Input.OnChanged(function()
		if Tutorial.Active then
			ui.Text.Text = Tutorial.Lessons[Tutorial.Lesson].Text()
		end
	end)
end

local function pop(text, color)
	ui.Pop.Text = text
	ui.Pop.TextColor3 = color or C.Gold
	ui.Pop.Visible = true
	Kit.anim(0.25, function(t)
		ui.PopScale.Scale = 1.6 - 0.6 * t
	end)
	task.delay(0.9, function()
		if ui.Pop.Text == text then
			ui.Pop.Visible = false
		end
	end)
end

local function begin(n)
	Tutorial.Lesson = n
	ev = {}
	watch = nil
	doneAt = nil
	local L = Tutorial.Lessons[n]
	ui.Head.Text = string.format("LESSON %d/%d  %s", n, #Tutorial.Lessons, L.Title)
	ui.Text.Text = L.Text()
	net:FireServer("PartnerMode", L.Mode)
	net:FireServer("Reset")
	pop("LESSON " .. n .. ": " .. L.Title, C.Paper)
end

function Tutorial.Start(fighter)
	Tutorial.Active = true
	ui.Box.Visible = true
	net:FireServer("Tutorial", fighter or 1)
	task.delay(0.5, function()
		if Tutorial.Active then
			begin(1)
		end
	end)
	ev = {}
end

function Tutorial.Stop()
	Tutorial.Active = false
	if ui then
		ui.Box.Visible = false
		ui.Pop.Visible = false
	end
end

function Tutorial.Restart()
	if Tutorial.Active then
		begin(Tutorial.Lesson)
	end
end

function Tutorial.Skip()
	if Tutorial.Active then
		if Tutorial.Lesson < #Tutorial.Lessons then
			begin(Tutorial.Lesson + 1)
		else
			Tutorial.Finish()
		end
	end
end

function Tutorial.Finish()
	net:FireServer("TutorialDone") -- the server pays the tutorial reward once
	pop("TUTORIAL COMPLETE!", C.Gold)
	UISound.Play("Confirm")
	ui.Head.Text = "TUTORIAL COMPLETE"
	ui.Text.Text = "You know everything. Try VS CPU from PLAY, or keep practising here. PAUSE > LEAVE TUTORIAL to go back."
	for _, g in ipairs(ui.Goals) do
		g.Text = ""
	end
	Tutorial.Lesson = #Tutorial.Lessons + 1
end

local function add(k, n)
	ev[k] = (ev[k] or 0) + (n or 1)
end

-- read what happened since the last frame
local function observe(dt)
	local me, dm = myBody(), dummy()
	if not (me and dm) then
		return
	end
	local root = me:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local w = watch or {}
	local v = root.AssemblyLinearVelocity
	local grounded = root.Position.Y - DuelConfig.RootHeight() <= DuelConfig.Arena.FloorY + 0.2
	local mv = Input.Move()
	if grounded and mv < 0 and math.abs(v.X) > 2 then
		add("WalkLT", dt)
	end
	if grounded and mv > 0 and math.abs(v.X) > 2 then
		add("WalkRT", dt)
	end
	if (ev.WalkLT or 0) > 0.4 then
		ev.WalkL = 1
	end
	if (ev.WalkRT or 0) > 0.4 then
		ev.WalkR = 1
	end
	if math.abs(v.X) > DuelConfig.Move.WalkSpeed + 2 and grounded and (me:GetAttribute("Action") or "") == "" then
		add("RunT", dt)
		if ev.RunT > 0.3 then
			ev.Run = 1
		end
	end
	if me:GetAttribute("Crouch") then
		add("CrouchT", dt)
		if ev.CrouchT > 0.3 then
			ev.Crouch = 1
		end
	end
	if v.Y > 10 and not w.Rising then
		add("Jumps")
	end
	w.Rising = v.Y > 10
	if not grounded and math.abs(v.X) > 3 then
		add("AirT", dt)
		if ev.AirT > 0.25 then
			ev.AirMove = 1
		end
	end
	-- hits on the dummy, by the move we were doing
	local hit = dm:GetAttribute("HitAt") or 0
	if watch and hit > (w.Hit or 0) and (dm:GetAttribute("BlockedAt") or 0) < hit - 0.01 then
		local move = me:GetAttribute("Move") or ""
		local m = Moves.Get(move)
		if m and m.Light then
			add("LightHits")
			if m.Air then
				add("AirHits")
			end
		end
		if m and m.Heavy then
			add("HeavyHits")
			if move == "Launch" then
				add("Launches")
			else
				add("AirHits")
			end
			if (me:GetAttribute("Combo") or 0) >= 2 then
				ev.LightHeavy = 1
			end
		end
		local fid = me:GetAttribute("FighterId") or 1
		if move == Moves.Special(fid, 1) then
			add("S1Hits")
		end
		if move == Moves.Special(fid, 2) then
			add("S2Hits")
		end
		if me:GetAttribute("Stance") == "B" then
			add("BHits")
		end
		pop("GOOD!", C.Cyan)
	end
	w.Hit = hit
	local sAt = me:GetAttribute("StanceAt") or 0
	if watch and sAt > (w.StanceAt or 0) then
		add("Stances")
	end
	w.StanceAt = sAt
	if (me:GetAttribute("Combo") or 0) >= 3 then
		ev.Combo3 = 1
	end
	local blocked = me:GetAttribute("BlockedAt") or 0
	if watch and blocked > (w.Blocked or 0) then
		add("Blocks")
		pop("BLOCKED!", C.Cyan)
	end
	w.Blocked = blocked
	local thrown = me:GetAttribute("ThrowAt") or 0
	if watch and thrown > (w.Thrown or 0) then
		add("Throws")
		pop("THROW!", C.Gold)
	end
	w.Thrown = thrown
	local parried = me:GetAttribute("ParryAt") or 0
	if watch and parried > (w.Parried or 0) then
		add("Parries")
		pop("PARRY!", C.Gold)
	end
	w.Parried = parried
	local act = me:GetAttribute("Action")
	if act == "dodge" and w.Act ~= "dodge" then
		add("Dodges")
	end
	w.Act = act
	local ult = me:GetAttribute("UltHitAt") or 0
	if watch and ult > (w.Ult or 0) then
		add("Ults")
	end
	w.Ult = ult
	local dact = dm:GetAttribute("Action")
	if dact == "ko" and w.DAct ~= "ko" and watch then
		add("Kos")
	end
	w.DAct = dact
	watch = w
end

function Tutorial.Step(now, dt)
	if not Tutorial.Active or not ui or Tutorial.Lesson > #Tutorial.Lessons or not ev then
		return
	end
	observe(math.min(dt or 1 / 60, 0.1))
	local L = Tutorial.Lessons[Tutorial.Lesson]
	local all = true
	for i, g in ipairs(ui.Goals) do
		local goal = L.Goals[i]
		if goal then
			local have = math.min(math.floor(ev[goal[3]] or 0), goal[2])
			local done = have >= goal[2]
			g.Text = (done and "[X] " or "[ ] ") .. goal[1] .. (goal[2] > 1 and (" " .. have .. "/" .. goal[2]) or "")
			g.TextColor3 = done and C.Gold or C.Paper
			all = all and done
		else
			g.Text = ""
		end
	end
	if all and not doneAt then
		doneAt = now
		pop("LESSON COMPLETE!", C.Gold)
		UISound.Play("Confirm")
	elseif doneAt and now - doneAt > 1.6 then
		Tutorial.Skip()
	end
end

return Tutorial
]==],
["UIKit"] = [==[--[[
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
	if Kit.LargeText then
		Kit.sizeText(t)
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
	parts.Icon = Kit.icon(box, o.Icon or "Star", col, { Name = "HeadIcon", Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h) })
	parts.Title = Kit.text(box, { Name = o.Name or "Title", Text = o.Title, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + w + 0.015, y + h * 0.08), Size = UDim2.fromScale(o.Width or 0.6, h * 0.84) })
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
	Stance = {
		"..#........",
		".##........",
		"###########",
		".##*.......",
		"..#........",
		"...........",
		"........#..",
		".......*##.",
		"###########",
		"........##.",
		"........#..",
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
local function sizeText(t)
	local c = t:FindFirstChild("A11yText")
	local cap = t:GetAttribute("MaxText")
	local large = Kit.LargeText and t.TextScaled
	if large or cap then
		if not c then
			c = Instance.new("UITextSizeConstraint")
			c.Name = "A11yText"
			c.Parent = t
		end
		local low = large and Kit.MinText or 1
		c.MinTextSize = low
		c.MaxTextSize = cap and math.max(math.floor(cap * Kit.ViewScale + 0.5), low) or 100
	elseif c then
		c:Destroy()
	end
end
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
	if h >= 100 and h ~= Kit.ViewHeight then
		Kit.setViewHeight(h)
	end
end
pcall(watchView)
Kit.sizeText = sizeText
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
		s = math.floor(math.min(bw / w, bh / h) + 1e-6)
		s = math.max(s, spec.Min or 1)
		if spec.Max then
			s = math.min(s, spec.Max)
		end
	end
	local W, H = w * s, h * s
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
	UI SOUND  (StarterPlayerScripts.Duels.UISound)   - every sound effect (interface, fight, announcer)
	Plays DuelConfig.Sfx by name. Ids of 0 stay silent, so nothing breaks before the files are uploaded.
	Three volume groups, each its own slider in SETTINGS > AUDIO:
	  Ui      Hover, Move, Select, Confirm, Locked, Wipe, Back
	  Voice   Round, Fight (the announcer)
	  Sfx     everything else (hits, blocks, parries, throws, steps, the ultimate, the K.O.)
	UISound.Play(name, pitch)   pitch (optional) plays it faster / higher, e.g. 1.05 (repeated hits vary)
	UISound.Volume = the Sfx group (0..1); UISound.Volumes = { Ui, Voice, Sfx }; UISound.Group(name)
]]
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local UISound = { Volume = 0.6, Volumes = { Ui = 0.6, Voice = 0.6 }, Last = nil, LastPitch = 1 }
local cache = {}
local GROUP = { Hover = "Ui", Move = "Ui", Select = "Ui", Confirm = "Ui", Locked = "Ui", Wipe = "Ui", Back = "Ui", Round = "Voice", Fight = "Voice" }

function UISound.Group(name)
	return GROUP[name] or "Sfx"
end

local function volumeOf(name)
	local g = UISound.Group(name)
	if g == "Sfx" then
		return UISound.Volume
	end
	return UISound.Volumes[g] or UISound.Volume
end

function UISound.Play(name, pitch)
	UISound.Last, UISound.LastPitch = name, pitch or 1
	local id = tonumber(DuelConfig.Sfx[name]) or 0
	local vol = volumeOf(name)
	if id <= 0 or vol <= 0 then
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
	s.Volume = vol
	s.PlaybackSpeed = pitch or 1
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
		elseif type(src) == "table" then
			local m = E.__inst("ModuleScript")
			m.Name = n
			modules[m] = { src = src.__init }
			for cn, csrc in pairs(src) do
				if cn ~= "__init" then
					local c = E.__inst("ModuleScript")
					c.Name = cn
					c.Parent = m
					modules[c] = { src = csrc }
				end
			end
			m.Parent = f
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
-- the older checks were written against the original fighter art: real uploaded new-art sheets are put aside
-- here and checked on their own in the NEW SPRITE FORMAT block
local REAL_V2 = DuelConfig.Art.V2
DuelConfig.Art.V2 = {}
local Maps = env.require(RS.Duels.Maps)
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
local matchesRoot = E.workspace:FindFirstChild("DuelMatches")
check(matchesRoot and #matchesRoot:GetChildren() == 0, "no match instances until someone plays")
-- a player's match instance folder and its attributes (DuelPhase, DuelRound, ...)
local function mfolder(p)
	return matchesRoot:FindFirstChild(tostring(p:GetAttribute("MatchId") or 0))
end
local mattrPlayer -- whose match mattr reads (p1 once players exist)
local function mattr(k)
	local f = mattrPlayer and mfolder(mattrPlayer)
	return f and f:GetAttribute(k)
end
-- tests move bodies by hand: the server's speed check (Security.Mover) is relaxed, and tested on its own
local realMaxSpeed = DuelConfig.Security.MaxSpeed
DuelConfig.Security.MaxSpeed = 1e9
-- the CPU's stance switches come at random moments: off, so older tests can count exact damage (the
-- STANCES block turns them back on)
local realCpuEvery = DuelConfig.Stances.CpuEvery
DuelConfig.Stances.CpuEvery = {}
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
do -- the mock is as strict as Roblox about members that do not exist (so a bad read fails here first)
	local okP = pcall(function() return p1.Partner end)
	local okM = pcall(function() return E.Instance.new("Model").Bogus end)
	local okH = pcall(function() return E.Instance.new("Humanoid").Bogus end)
	check(not okP and not okM and not okH, "test world: reading a missing member of a Player, Model or Humanoid throws, as in Roblox")
end
mattrPlayer = p1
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
check(p1:GetAttribute("Slot") == 1 and p2:GetAttribute("Slot") == 2, "two online players are paired: slots 1 and 2")
check(p1:GetAttribute("MatchId") == p2:GetAttribute("MatchId") and p1:GetAttribute("MatchId") > 0, "the pair share one match instance")
check(p3:GetAttribute("Slot") == 1 and p3:GetAttribute("MatchId") ~= p1:GetAttribute("MatchId"), "the third gets a match instance of their own and waits there")
local arena = mfolder(p1) and mfolder(p1):FindFirstChild("DuelArena")
check(arena and arena:FindFirstChild("Floor") and arena:FindFirstChild("WallL") and arena:FindFirstChild("WallR"), "stage colliders built")
check(arena and math.abs(arena.Floor.Position.Y + arena.Floor.Size.Y / 2 - DuelConfig.Arena.FloorY) < 1e-6, "floor top is at FloorY")
local wallFace = arena.WallR.Position.X - arena.WallR.Size.X / 2
check(math.abs(wallFace - (DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "right wall stops a fighter centre at HalfWidth")
local ox3 = p3:GetAttribute("MatchX")
check(ox3 == DuelConfig.Matches.Spacing and math.abs(p3.Character.HumanoidRootPart.Position.X - (ox3 + DuelConfig.Arena.Spawns[1])) < 1e-6, "the second instance's stage sits Spacing studs along")
local a3 = mfolder(p3).DuelArena
check(math.abs(a3.WallR.Position.X - a3.WallR.Size.X / 2 - (ox3 + DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "and has its own walls")
local c1, c2 = p1.Character, p2.Character
check(c1 and c1:GetAttribute("FighterId") == 1 and c2:GetAttribute("FighterId") == 4, "bodies carry the picked fighter")
check(c1:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and c1:GetAttribute("OriginX") == 0, "bodies carry their match instance")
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
-- a fighter leaves: the two players now waiting alone are put together
local oldId3 = p3:GetAttribute("MatchId")
Players.PlayerRemoving:Fire(p2)
E.__STEP(0.2)
check(p3:GetAttribute("Slot") == 2 and p3.Character ~= nil and p3.Character:GetAttribute("FighterId") == 3, "the waiting player is paired into the free slot")
check(p3:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and matchesRoot:FindFirstChild(tostring(oldId3)) == nil, "their empty instance closes")
check(math.abs(p3.Character.HumanoidRootPart.Position.X - DuelConfig.Arena.Spawns[2]) < 1e-6, "they stand on slot 2's mark of the shared stage")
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
check(view and view:FindFirstChild("Sky") and view:FindFirstChild("Middle") and view:FindFirstChild("Platform"), "arena drawn as three layers")
for _, n in ipairs({ "Sky", "Middle", "Platform" }) do
	local part = view[n]
	local gui = part:FindFirstChild("Canvas")
	local wpx = part.Size.X * gui.PixelsPerStud
	local ArenaViewM = env.require(cfolder.ArenaView)
	check(math.abs(wpx - 576 * ArenaViewM.Scale()) < 1e-3, n .. ": the canvas draws each art pixel at the screen scale (" .. wpx .. ")")
	check(part.Position.Z < 0, n .. " sits behind the fighters")
end
check(view.Sky.Position.Z < view.Middle.Position.Z and view.Middle.Position.Z < view.Platform.Position.Z, "layers ordered sky, middle, platform")

-- SCENERY: every stage without an atlas is drawn from its shapes (Duels.Scenery), the same every time
do
	local Scenery = env.require(RS.Duels.Scenery)
	for _, m in ipairs(Maps.List({ Training = true })) do
		if (tonumber(m.Art.Atlas) or 0) == 0 then
			check(type(m.Scenery) == "table" and #m.Scenery > 0, m.Id .. ": has Scenery shapes for while its atlas is missing")
			local a, b = Scenery.Rects(m, 1), Scenery.Rects(m, 1)
			local same = #a == #b
			for i = 1, math.min(#a, #b) do
				same = same and a[i].X == b[i].X and a[i].Y == b[i].Y and a[i].W == b[i].W
			end
			check(same, m.Id .. ": the same picture every time (" .. #a .. " pieces)")
			local size = { Sky = { m.Art.Sky[3], m.Art.Sky[4] }, Mid = { m.Art.Mid[3], m.Art.Mid[4] }, Floor = { m.Art.Floor[3], m.Art.Floor[4] } }
			local inside, kinds = true, {}
			for _, r in ipairs(a) do
				local sz = size[r.Layer]
				inside = inside and sz ~= nil and r.W >= 1 and r.H >= 1 and r.X < sz[1] and r.Y < sz[2] and r.X + r.W > 0 and r.Y + r.H > 0
				kinds[r.Layer] = true
			end
			check(inside and kinds.Sky and kinds.Floor, m.Id .. ": every piece lands on a layer")
			check(#a < 1600 and #Scenery.Rects(m, 3) < #a / 2, m.Id .. ": a bounded number of pieces, far fewer in previews (" .. #a .. ")")
		end
	end
end
-- the platform's feet row lands on y = 0 on screen: project it through the camera
local CameraRig = env.require(cfolder.CameraRig)
local v = CameraRig.View()
local plat = view.Platform
local k = (v.Distance - plat.Position.Z) / v.Distance
local rowY = plat.Position.Y + plat.Size.Y / 2 - 9 * DuelConfig.Pixel * k
local onScreen = v.CenterY + (rowY - v.CenterY) / k
check(math.abs(onScreen - DuelConfig.Arena.FloorY) < 1e-6, "platform's feet row appears exactly at the floor height")
check(cam.CameraType == E.Enum.CameraType.Scriptable and cam.FieldOfView == DuelConfig.Camera.FieldOfView, "fixed side camera")
check(v.Scale == 4 and math.abs(DuelConfig.Pixel * 1080 / v.Height - 4) < 1e-9, "1920x1080: one art pixel = 4 screen pixels")
for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 }, { 1024, 768 } }) do
	local sc = CameraRig.Scale(E.Vector2.new(vp[1], vp[2]))
	check(sc >= 1 and sc == math.floor(sc) and vp[1] / sc >= CameraRig.SpanCols(), vp[1] .. "x" .. vp[2] .. ": whole-number scale " .. sc .. " with both walls' fighters on screen")
end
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
-- SHARP PIXELS: project the sprites and the arena through the camera at several screen sizes; every art
-- pixel must be the same whole number of screen pixels and start on a whole screen pixel
local P = DuelConfig.Pixel
local function project(x, y, z)
	local c = cam.CFrame.Position
	local vpS = cam.ViewportSize
	local D = c.Z - z
	local pxPerStud = vpS.Y / (2 * D * math.tan(math.rad(cam.FieldOfView) / 2))
	return vpS.X / 2 + (x - c.X) * pxPerStud, vpS.Y / 2 - (y - c.Y) * pxPerStud, pxPerStud
end
local function whole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-4
end
local function spriteRect(root)
	local bb = root:FindFirstChild("Sprite")
	local o = bb.StudsOffsetWorldSpace
	local x, y, k = project(root.Position.X + o.X, root.Position.Y + o.Y, root.Position.Z + o.Z)
	local w, h = bb.Size.X.Scale * k, bb.Size.Y.Scale * k
	return x - w / 2, y - h / 2, w, h
end
local function sharpAt(w, h, tag)
	E.__VIEWPORT(w, h)
	E.__STEP(0.1)
	local sc = CameraRig.Scale()
	local x, y, sw, sh = spriteRect(r1)
	check(math.abs(sw - Sheet.FrameW * sc) < 1e-3 and math.abs(sh - Sheet.FrameH * sc) < 1e-3, tag .. ": fighter art pixels are exactly " .. sc .. " screen pixels (" .. sw .. " x " .. sh .. ")")
	check(whole(x) and whole(y), tag .. ": fighter on whole screen pixels (" .. x .. ", " .. y .. ")")
	local feetRow = y + Sheet.FootY * sc
	local _, floorRow = project(0, DuelConfig.Arena.FloorY, 0)
	check(math.abs(feetRow - floorRow) < 1e-3 + sc, tag .. ": feet on the floor row")
	local av = E.workspace:FindFirstChild("ArenaView")
	local plat = av.Platform
	local lx, ly, k = project(plat.Position.X - plat.Size.X / 2, plat.Position.Y + plat.Size.Y / 2, plat.Position.Z)
	local lw = plat.Size.X * k
	check(math.abs(lw - Maps.Get("LanternShrine").Art.Floor[3] * sc) < 1e-3 and whole(lx) and whole(ly), tag .. ": arena art pixels match the fighters' (" .. lw .. ")")
	check(whole((x - lx) / sc), tag .. ": fighter and arena share one pixel grid")
end
sharpAt(1920, 1080, "1920x1080")
sharpAt(1366, 768, "1366x768")
sharpAt(1600, 764, "1600x764")
sharpAt(844, 390, "phone 844x390")
-- both at the walls: the camera keeps both fully on screen (it pans when the stage is wider than the view)
local function bothVisible(tag)
	local ok = true
	for _, rr in ipairs({ r1, p3.Character.HumanoidRootPart }) do
		local x, _, w = spriteRect(rr)
		ok = ok and x >= -1e-3 and x + w <= cam.ViewportSize.X + 1e-3
	end
	check(ok, tag .. ": both fighters on screen at opposite walls")
end
E.__VIEWPORT(1366, 768)
local r3w = p3.Character.HumanoidRootPart
for _ = 1, 40 do
	r1.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth, r1.Position.Y, 0)
	r3w.CFrame = E.CFrame.new(DuelConfig.Arena.HalfWidth, r3w.Position.Y, 0)
	E.__STEP(0.05)
end
bothVisible("1366x768")
for _ = 1, 40 do
	r1.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth, r1.Position.Y, 0)
	r3w.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth + 6, r3w.Position.Y, 0)
	E.__STEP(0.05)
end
check(cam.CFrame.Position.X < -1, "the camera pans toward the fighters when the stage is wider than the screen")
check(cam.CFrame.Position.X >= -(576 - 1366 / CameraRig.Scale()) / 2 * P - 1e-6, "the pan stops at the stage's edge")
E.__VIEWPORT(1920, 1080)
E.__STEP(0.1)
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
Input.SetEnabled(true) -- (the client turns it on only in the arena; the menus are up now)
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
-- keybinds: the player's own keys, clashes refused unless swapped, reset
check(Input.Key("Light") == "J" and Input.Label("Dodge") == "LSHIFT", "default keys from DuelConfig.Controls")
local okK, clashA = Input.SetKey("Light", "K", false)
check(not okK and clashA == "Heavy" and Input.Key("Light") == "J", "a key in use is refused and the clash named")
okK = Input.SetKey("Light", "K", true)
check(okK and Input.Key("Light") == "K" and Input.Key("Heavy") == "J", "SWAP: the two actions trade keys")
check(not Input.SetKey("Light", "Escape", true), "Roblox's own keys cannot be bound")
Input.ResetBinds()
check(Input.Key("Light") == "J" and Input.Key("Heavy") == "K", "reset puts every key back")
Input.LoadBinds({ Keys = { Light = "F", Heavy = "F", Jump = "Nope!" } })
check(Input.Key("Light") == "F" and Input.Key("Heavy") == "K" and Input.Key("Jump") == "Space", "saved binds: doubles and junk keep their defaults")
Input.ResetBinds()
Input.SetEnabled(false)
Input.Press("Right")
check(Input.Move() == 0, "with a menu up no key moves the fighter")
Input.SetEnabled(true)
local runT = os.clock()
Input.Press("Right")
Input.Release("Right")
Input.Press("Right")
check(Input.Running(), "double-tap runs")
Input.Release("Right")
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
do -- the intro: plays once on boot, a key skips it, and the menu is left alone underneath
	local Intro = env.require(cfolder.IntroScene)
	local ig = p1.PlayerGui:FindFirstChild("DuelIntro")
	check(ig ~= nil and ig.DisplayOrder > gui.DisplayOrder, "intro plays over the menu on boot")
	check(ig and ig.Stage:FindFirstChild("Hero1") and ig.Stage:FindFirstChild("Hero3") and ig.Stage:FindFirstChild("Logo"), "intro: three fighter panels and the logo")
	Intro.Skip() -- (the input checks above already pressed a key: that skipped it)
	Intro.Step(E.os.clock() + 1)
	check(not Intro.Playing and p1.PlayerGui:FindFirstChild("DuelIntro") == nil, "intro: a key skips it, it fades and is gone")
	check(Intro.Play(p1.PlayerGui) == false, "intro: plays once per session")
	check(Intro.Replay(p1.PlayerGui) == true, "intro: can be watched again")
	ig = p1.PlayerGui:FindFirstChild("DuelIntro")
	local t0 = Intro.T0
	Intro.Step(t0 + 1.2)
	check(ig.Stage.Line1.Text ~= "" and ig.Stage.Lantern.Visible, "intro: the lantern lights and the first line types")
	Intro.Step(t0 + 2.6)
	check(Intro.Phase == "heroes" and ig.Stage.Hero1.Visible and not ig.Stage.Logo.Visible, "intro: a fighter flashes past")
	Intro.Step(t0 + 6)
	check(Intro.Phase == "logo" and ig.Stage.Logo.Visible and not ig.Stage.Hero3.Visible, "intro: the logo slams in")
	Intro.Step(t0 + DuelConfig.Intro.Length + 0.1)
	Intro.Step(t0 + DuelConfig.Intro.Length + 0.5)
	check(not Intro.Playing and p1.PlayerGui:FindFirstChild("DuelIntro") == nil, "intro: ends by itself")
end
local topBar = hud:FindFirstChild("Top")
check(topBar and topBar:FindFirstChild("Btn_PAUSE") and topBar:FindFirstChild("Portrait1") and topBar:FindFirstChild("Portrait2") and topBar:FindFirstChild("Clock"), "fight HUD: two portraits, the clock and a pause button")
check(topBar.Portrait1.AnchorPoint.X == 0 and topBar.Portrait2.AnchorPoint.X == 1, "portraits on the far left and far right")
check(hud:FindFirstChild("Touch") ~= nil and hud.Touch:FindFirstChild("Act") and hud.Touch.Act:FindFirstChild("Touch_Light"), "touch controls built (shown on touch screens)")
do
	local TC = env.require(cfolder.TouchControls)
	local function boxes(layout, aspect)
		local out = {}
		for _, e in layout do
			local h = e[5] / 2
			local cy = e[4] / aspect -- centre in width units
			table.insert(out, { e[1], e[3] - h, e[3] + h, cy - h, cy + h })
			check(e[3] - h >= 0 and e[3] + h <= 1 and cy - h >= 0 and cy + h <= 1 / aspect + 1e-6, "touch button " .. e[1] .. " stays inside its cluster")
		end
		for i = 1, #out do
			for j = i + 1, #out do
				local a, b = out[i], out[j]
				local hit = a[2] < b[3] and b[2] < a[3] and a[4] < b[5] and b[4] < a[5]
				check(not hit, "touch buttons " .. a[1] .. " and " .. b[1] .. " do not overlap")
			end
		end
	end
	boxes(TC.MoveLayout, TC.MoveAspect)
	boxes(TC.ActLayout, TC.ActAspect)
	-- the buttons: round, a ring, an icon; pressed they shrink and fill; lifted anywhere they let go
	local UISt = E.game:GetService("UserInputService")
	local inputWas = Input.Enabled()
	Input.SetEnabled(true)
	local L = TC.Buttons.Light
	check(L.B:FindFirstChildOfClass("UICorner").CornerRadius.Scale == 0.5 and L.Ring and L.Icon and L.Label.Text == "LIGHT", "touch: round LIGHT button with a ring, an icon and its name")
	check(TC.Buttons.Left.Icon and TC.Buttons.Left.Label.Text == "" and TC.Buttons.Down.Icon, "touch: the arrows are icons only")
	local io = { UserInputType = E.Enum.UserInputType.Touch, KeyCode = E.Enum.KeyCode.Unknown, Position = E.Vector3.new(0, 0, 0) }
	L.B.InputBegan:Fire(io)
	check(Input.Held("Light") and L.Scale.Scale < 1 and L.B.BackgroundColor3 == L.Color, "touch: pressing LIGHT holds it, and the button shrinks and fills")
	UISt.InputEnded:Fire(io, false) -- lifted off the button: the global catch lets go
	check(not Input.Held("Light") and L.Scale.Scale == 1, "touch: a finger lifted off the button still lets go")
	-- two fingers on one button: it stays held until both lift
	local io2 = { UserInputType = E.Enum.UserInputType.Touch, KeyCode = E.Enum.KeyCode.Unknown, Position = E.Vector3.new(0, 0, 0) }
	L.B.InputBegan:Fire(io)
	L.B.InputBegan:Fire(io2)
	L.B.InputEnded:Fire(io)
	check(Input.Held("Light"), "touch: held while any finger is on it")
	L.B.InputEnded:Fire(io2)
	check(not Input.Held("Light"), "touch: released when the last finger lifts")
	-- sliding a thumb from LEFT onto RIGHT switches direction without lifting
	local was = hud.Touch.Visible
	hud.Touch.Visible = true
	local Lb, Rb = TC.Buttons.Left, TC.Buttons.Right
	Lb.B.InputBegan:Fire(io)
	check(Input.Held("Left"), "touch: LEFT held")
	local c = Rb.B.AbsolutePosition + Rb.B.AbsoluteSize / 2
	io.Position = E.Vector3.new(c.X, c.Y, 0)
	UISt.InputChanged:Fire(io, false)
	check(not Input.Held("Left") and Input.Held("Right"), "touch: the thumb slides from LEFT to RIGHT")
	UISt.InputEnded:Fire(io, false)
	check(not Input.Held("Right"), "touch: and lets go when lifted")
	-- skills show the fighter's own icons and count down; ULT fills and says READY
	local dummy = E.Instance.new("Model")
	dummy:SetAttribute("FighterId", 2)
	dummy:SetAttribute("Cd1", E.workspace:GetServerTimeNow() + 1.5)
	dummy:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	TC.Step(dummy, 1)
	local s1 = TC.Buttons.Ability1
	check(s1.Kind == env.require(RS.Duels.Moves).Special(2, 1) and s1.Count.Text == "2" and s1.Shade.Size.Y.Scale > 0 and not s1.Label.Visible, "touch: SKILL 1 shows the fighter's skill icon and the seconds left")
	check(TC.Buttons.Ability2.Count.Text == "" and TC.Buttons.Ability2.Shade.Size.Y.Scale == 0, "touch: a ready skill is clear")
	check(TC.Buttons.Ultimate.Label.Text == "READY" and TC.Buttons.Ultimate.Shade.Size.Y.Scale == 0, "touch: a full meter: ULT READY")
	dummy:SetAttribute("Meter", DuelConfig.Combat.MeterMax / 2)
	TC.Step(dummy, 1)
	check(TC.Buttons.Ultimate.Label.Text == "ULT" and math.abs(TC.Buttons.Ultimate.Shade.Size.Y.Scale - 0.5) < 1e-6, "touch: half a meter: the ULT disc half dark")
	TC.Buttons.Block.B.InputBegan:Fire(io)
	TC.ReleaseAll()
	check(not Input.Held("Block"), "touch: a menu coming up lets go of everything")
	hud.Touch.Visible = was
	Input.SetEnabled(inputWas)
end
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
for _, id in ipairs({ "Play", "Select", "Train", "Tutorial", "Shop", "Settings", "Credits" }) do
	check(ms.Nav:FindFirstChild("Opt_" .. id) ~= nil, "main menu option " .. id)
end
check(#ms.Nav.Opt_Play.Body.Icon:GetChildren() > 10, "options have pixel icons")
local mm = Menu.Screens.Main
check(mm.Cursor == 1 and ms.Nav.Opt_Play.Arrow.Visible, "PLAY highlighted first")
mm:OnKey(E.Enum.KeyCode.S)
E.__STEP(0.2)
check(mm.Cursor == 2 and ms.Nav.Opt_Select.Arrow.Visible and not ms.Nav.Opt_Play.Arrow.Visible, "down moves the highlight")
check(UISound.Last == "Hover", "hover blip")
check(ms.Nav.Opt_Select.Body.Position.X.Scale > 0.1, "highlighted option slides right")
check(ms.Nav.Opt_Select.Edge.Visible and not ms.Nav.Opt_Play.Edge.Visible and ms.Nav.Opt_Select.Bar.BackgroundTransparency < 0.5, "the highlighted row gets a lit plate with a gold edge")
check(ms.Nav:FindFirstChild("Sep1") ~= nil and ms.Nav:FindFirstChild("Sep2") ~= nil and ms.Nav.Opt_Progress.Position.Y.Scale - ms.Nav.Opt_Tutorial.Position.Y.Scale > ms.Nav.Opt_Select.Position.Y.Scale - ms.Nav.Opt_Play.Position.Y.Scale, "menu rows come in three groups split by rules")
check(ms.Card.Main.Text:find(DuelConfig.Roster[Menu.Chosen].Name, 1, true) ~= nil, "the YOUR MAIN card names your fighter")
check(ms:FindFirstChild("Embers") ~= nil and ms.Hint:FindFirstChild("Key_ENTER") ~= nil, "embers drift behind the menu; the footer shows key chips")
mm:OnShow()
E.__STEP(0.03)
local rowIn = ms.Nav.Opt_Credits.Position.X.Scale
E.__STEP(1.2)
check(rowIn < -0.05 and math.abs(ms.Nav.Opt_Credits.Position.X.Scale) < 1e-3 and math.abs(ms.Logo.Position.X.Scale - 0.05) < 1e-3, "entrance: the rows slide in one after another and settle")
local cam0 = E.workspace.CurrentCamera.CFrame.Position.X
E.__STEP(1)
check(E.workspace.CurrentCamera.CFrame.Position.X ~= cam0, "menu camera pans for parallax")
local fo = ms.Showcase.Bout.Fighter.ImageRectOffset
E.__STEP(0.3)
check(ms.Showcase.Bout.Fighter.ImageRectOffset ~= fo, "menu fighter animates")
check(ms.Showcase.Bout.Fighter.ResampleMode == E.Enum.ResamplerMode.Pixelated, "nearest-neighbour scaling")
local bout = Menu.Screens.Main.Bout
check(ms.Showcase.Bout:FindFirstChild("Rival") ~= nil and bout.A ~= bout.B, "home screen bout: two different fighters")
check(not ms.Showcase:FindFirstChild("Plate") and not ms.Showcase:FindFirstChild("Live") and not ms.Showcase:FindFirstChild("BoutTag") and ms.Showcase.BackgroundTransparency == 1, "menu bout: no card, no LIVE tag, no name plate")
check(not ms.Showcase.Bout.Odds.Visible and not ms.Showcase.Bout.Hp1.Visible and not ms.Showcase.Bout.Hp2.Visible, "menu bout: no odds and no health bars, just the fight")
-- the bout is a real fight: run many bouts with no drawing
local MenuFight = env.require(cfolder.MenuFight)
local function runBout(a, b, odds, seed)
	local sim = MenuFight.Sim.new(a, b, odds, seed)
	for _ = 1, 50 * 60 do
		sim:Update(1 / 60)
		if sim.Winner and sim.T - sim.EndAt > 1.5 then
			break
		end
	end
	return sim
end
local used, favWins, longest, kos, counters, rages = {}, 0, 0, 0, 0, 0
local N = 60
for seed = 1, N do
	local a = (seed - 1) % #DuelConfig.Roster + 1
	local b = a % #DuelConfig.Roster + 1
	local fav = seed % 2 == 0 and 1 or 2 -- the favourite (80%) is on either side
	local sim = runBout(a, b, fav == 1 and 0.8 or 0.2, seed)
	for k, v in pairs(sim.Used) do
		used[k] = (used[k] or 0) + v
	end
	if sim.Winner == fav then
		favWins += 1
	end
	for _, e in ipairs(sim.Events) do
		counters += e.Kind == "counter" and 1 or 0
		rages += e.Kind == "rage" and 1 or 0
	end
	if sim.F[3 - (sim.Winner or 1)].Hp <= 0 then
		kos += 1
	end
	longest = math.max(longest, sim.EndAt or 99)
	if seed == 1 then
		check(sim.F[sim.Winner].Act == "victory" and sim.F[3 - sim.Winner].Act == "ko", "the bout ends: victory pose and a fallen loser")
	end
end
print("menu bouts: favourite won " .. favWins .. "/" .. N .. ", K.O.s " .. kos .. ", longest " .. math.floor(longest) .. " s, counters " .. counters .. ", fired up " .. rages)
check(favWins >= N * 0.45 and favWins <= N * 0.85, "the odds tilt bouts but do not decide them (favourite " .. favWins .. "/" .. N .. ")")
check(counters > 0 and rages > 0, "wild swings: COUNTER hits and FIRED UP comebacks happen")
check(kos >= N * 0.8 and longest <= 41, "bouts end in a K.O. (or on the clock)")
local missing = {}
for _, k in ipairs({ "J1", "J2", "J3", "Launch", "Air", "jump", "land", "walk", "block", "guarded", "dodge", "Dash", "Wave", "Rise", "Ult" }) do
	if not used[k] then
		table.insert(missing, k)
	end
end
check(#missing == 0, "the bouts use every kind of move: " .. table.concat(missing, ", "))
-- after the K.O.: the winner is named, then a new pair with new odds
local a0, b0 = bout.A, bout.B
bout.Sim.Winner, bout.Sim.EndAt = 1, bout.Sim.T - 2
E.__STEP(0.1)
check(not ms.Showcase.Bout.Call.Visible, "menu bout: no call-outs over the menu")
bout.Sim.EndAt = bout.Sim.T - 5
E.__STEP(0.1)
check(bout.Sim.T < 1 and not bout.Sim.Winner, "a new pair steps in after the bout")
local sp1 = ms.Showcase.Bout.Spark1
check(not sp1.Visible, "no old hit spark carries over into the new bout")
bout.Sparks[1].At = 30 -- a spark from late in an old bout (the bug: it grew and spun over the whole screen)
E.__STEP(0.1)
check(not sp1.Visible, "a spark from the future never shows")
for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 } }) do
	E.__VIEWPORT(vp[1], vp[2])
	E.__STEP(0.05)
	local im = ms.Showcase.Bout.Fighter
	local sz, ap = im.AbsoluteSize, im.AbsolutePosition
	local sc = sz.Y / Sheet.FrameH
	check(sc >= 1 and sc == math.floor(sc) and sz.X == Sheet.FrameW * sc and ap.X == math.floor(ap.X) and ap.Y == math.floor(ap.Y), vp[1] .. "x" .. vp[2] .. ": exhibition fighters at a whole-number scale (" .. sc .. ")")
end
E.__VIEWPORT(1920, 1080)
E.__STEP(0.05)
check(not ms.Showcase.Bout.Hp1.Meter.Visible and not ms.Showcase.Bout.Hp2.Meter.Visible, "the menu bout hides the meter bar")
-- training: pick a fighter first
click(ms.Nav.Opt_Train)
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "train", "TRAINING opens character select to pick a fighter")
local keepChosen = Menu.Chosen
Menu.Picked(2, "train")
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "trainvs" and Menu.Chosen == 2, "TRAINING: after your fighter, pick the CPU you practise against")
check(Menu.Screens.Select.Cursor ~= 2, "the opponent cursor starts off your own fighter")
Menu.Chosen = keepChosen
Menu.Go("Main")
settle()
-- settings and credits, through the wipe
click(ms.Nav.Opt_Settings)
settle()
check(gui.Settings.Visible and not main.Visible, "SETTINGS opens")
local sbox = gui.Settings.Stage.Box
do -- the AUDIO tab says which sounds are still missing, and says nothing once every id is in
	local missing = 0
	for _, id in pairs(DuelConfig.Music) do
		missing += id == 0 and 1 or 0
	end
	for _, id in pairs(DuelConfig.Sfx) do
		missing += id == 0 and 1 or 0
	end
	local note = sbox.Audio:FindFirstChild("AudioNote")
	check(missing > 0 and note and note.Text:find("NOT UPLOADED YET", 1, true) or missing == 0 and note == nil, "audio not uploaded yet: said so, not faked (" .. missing .. " missing)")
end
click(sbox.Audio.Btn_Sfx)
click(sbox.Audio.Btn_Sfx)
check(UISound.Volume == 0, "sound level cycles (MID -> HIGH -> OFF)")
click(sbox.Audio.Btn_Sfx)
-- SHOP: coins from the server, buy (with a confirm press) / equip; Robux products with id 0 are not shown
local Profile = env.require(sfolder.Profile)
local ShopScreen = env.require(cfolder.ShopScreen)
-- a new profile starts with StartCoins, plus the first login gift (and any mission finished in the fights above)
local START = Profile.Get(p1) and Profile.Get(p1).Coins or -1
check(START >= DuelConfig.Shop.StartCoins + DuelConfig.Progression.Login[1] and p1:GetAttribute("Coins") == START and Profile.Get(p1).Prog.LoginStep == 1, "a new profile starts with coins (and the first login gift)")
Menu.Go("Main")
settle()
click(ms.Nav.Opt_Shop)
settle()
local shop = gui.Shop.Stage.Box
check(gui.Shop.Visible and shop.Purse.Coins.Text == tostring(START), "SHOP opens with your coins")
check(shop:FindFirstChild("VipCard") == nil and not shop.Tab_COINS.Visible and not shop.Tab_PASSES.Visible and #ShopScreen.Tabs() == 2, "no Robux product set up: none shown (no COMING SOON)")
local first = DuelConfig.Shop.Items[1]
check(shop.Card1.ItemName.Text == first.Name and shop.Card1.Btn_ITEM.Label.Text == "BUY " .. first.Price, "cards show name and price")
click(shop.Card1.Btn_ITEM)
E.__STEP(0.1)
check(not Profile.Get(p1).Owned[first.Id] and Profile.Get(p1).Coins == START, "not enough coins: nothing bought")
send(p1, "Buy", "NoSuchItem")
send(p1, "Equip", first.Id)
check(Profile.Get(p1).Equipped.Banner == nil, "bad requests change nothing")
Profile.Reward(p1, "Win", "Hard")
Profile.Reward(p1, "Loss")
E.__STEP(0.1)
check(Profile.Get(p1).Coins == START + DuelConfig.Shop.Rewards.Cpu.Hard + DuelConfig.Shop.Rewards.Loss and Profile.Get(p1).Wins == 1 and Profile.Get(p1).Losses == 1, "wins and losses pay coins")
check(shop.Record.Text == "WINS 1   LOSSES 1", "the record")
Profile.Reward(p1, "Win")
click(shop.Card1.Btn_ITEM)
E.__STEP(0.1)
check(not Profile.Get(p1).Owned[first.Id] and shop.Card1.Btn_ITEM.Label.Text == "CONFIRM " .. first.Price .. "?", "a coin purchase asks to confirm first")
click(shop.Card1.Btn_ITEM)
E.__STEP(0.1)
check(Profile.Get(p1).Owned[first.Id] and Profile.Get(p1).Equipped.Banner == first.Id and p1:GetAttribute("Banner") == first.Id, "bought and equipped")
check(shop.Card1.Btn_ITEM.Label.Text == "EQUIPPED" and shop.Purse.Coins.Text == tostring(Profile.Get(p1).Coins), "the shop redraws from the server")
click(shop.Card1.Btn_ITEM)
E.__STEP(0.1)
check(Profile.Get(p1).Equipped.Banner == nil and shop.Card1.Btn_ITEM.Label.Text == "EQUIP", "press again to take it off")
send(p1, "Equip", first.Id)
click(shop.Tab_TITLE)
check(shop.Card1.ItemName.Text == DuelConfig.Shop.Items[7].Name and shop.Card1.Swatch.TitleText.Visible and shop.Card1.Swatch.TitleText.Text == DuelConfig.Shop.Items[7].Name, "TITLES tab: the preview plate shows the title")
check(shop.Card1.Swatch.BackgroundColor3 == first.Color, "a title preview uses your equipped banner")
check(shop.Card1.Tier.Text == "COMMON" and shop.Card3.Tier.Text == "RARE" and shop.Card5.Tier.Text == "EPIC", "tier labels by price")
click(shop.Tab_BANNER)
check(shop.Card1.Ribbon.Visible and not shop.Card2.Ribbon.Visible and shop.Card2.Swatch.BackgroundColor3 == DuelConfig.Shop.Items[2].Color, "banner previews: the equipped one is marked")
check(shop.Card2.Btn_ITEM.Coin.Visible and not shop.Card1.Btn_ITEM.Coin.Visible, "a coin on the BUY button only")
do -- nothing overlaps the BACK button
	local back = shop.Btn_BACK
	local bt = back.Position.Y.Scale - back.Size.Y.Scale / 2
	local low = 0
	for i = 1, 8 do
		local c = shop["Card" .. i]
		low = math.max(low, c.Position.Y.Scale + c.Size.Y.Scale)
	end
	check(low < bt, "the cards end above BACK (" .. low .. " < " .. bt .. ")")
end
click(shop.Tab_TITLE)
Profile.Reward(p1, "Tutorial")
local c0 = Profile.Get(p1).Coins
send(p1, "TutorialDone")
check(Profile.Get(p1).Coins == c0 and Profile.Get(p1).TutorialDone, "the tutorial pays once")
check(Profile.Clean({ Coins = -5, Owned = { Fake = true, [first.Id] = true }, Equipped = { Banner = "TitleRookie" } }).Coins == DuelConfig.Shop.StartCoins, "saved profiles are checked before they are kept")
shop.Btn_BACK.Activated:Fire()
settle()
check(Menu.Current == "Main", "BACK leaves the shop")
Menu.Go("Settings")
settle()
-- CONTROLS: click a key, press the new one; a clash asks first
click(sbox.Tab_CONTROLS)
check(sbox.Controls.Visible and sbox.Btn_RESET.Visible, "CONTROLS tab lists the bindings")
check(sbox.Controls.Key_Light.Label.Text == "J" and sbox.Controls.Pad_Light.Text == "X", "each action shows its key and gamepad button")
click(sbox.Controls.Key_Light)
check(sbox.Controls.Key_Light.Label.Text == "PRESS A KEY", "waiting for the next key")
local UIS = E.game:GetService("UserInputService")
local function keyPress(code)
	UIS.InputBegan:Fire({ KeyCode = code, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
	UIS.InputEnded:Fire({ KeyCode = code, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
	E.__STEP(0.05)
end
keyPress(E.Enum.KeyCode.H)
check(Input.Key("Light") == "H" and sbox.Controls.Key_Light.Label.Text == "H", "the pressed key is now LIGHT ATTACK")
click(sbox.Controls.Key_Light)
keyPress(E.Enum.KeyCode.K)
check(Input.Key("Light") == "H" and sbox.Clash.Visible, "a key in use: nothing changes, the clash is shown")
click(sbox.Clash.Btn_SWAP)
check(Input.Key("Light") == "K" and Input.Key("Heavy") == "H" and not sbox.Clash.Visible, "SWAP resolves it")
click(sbox.Btn_RESET)
check(Input.Key("Light") == "J" and Input.Key("Heavy") == "K", "RESET DEFAULTS")
settle()
check(sbox.Title.Text == "SETTINGS" and sbox:FindFirstChild("HeadIcon") ~= nil, "SETTINGS uses the shared header")
do
	sbox.Tab_AUDIO.Activated:Fire()
	E.__STEP(0.05)
	local lit = 0
	for _, seg in ipairs(sbox.Audio:GetChildren()) do
		if seg.Name:match("^Level") and seg.BackgroundColor3 == DuelConfig.Ui.Cyan then
			lit += 1
		end
	end
	check(lit > 0, "volume rows show a level meter")
	sbox.Tab_AUDIO.MouseLeave:Fire()
	check(sbox.Tab_AUDIO.BackgroundColor3 == DuelConfig.Ui.Red, "leaving the active tab with the mouse keeps it lit")
	sbox.Tab_CONTROLS.Activated:Fire()
	E.__STEP(0.05)
end
click(sbox.Btn_BACK)
settle()
click(ms.Nav.Opt_Credits)
settle()
check(gui.Credits.Visible, "CREDITS opens")
do
	local cb = gui.Credits.Stage.Box
	check(cb.Title.Text == "CREDITS" and cb:FindFirstChild("HeadIcon") ~= nil and cb:FindFirstChild("Rule") ~= nil, "CREDITS uses the shared header (icon, title, rule)")
	check(#cb.Roster.Strip:GetChildren() == #DuelConfig.Roster * 2 and cb.Thanks.Text:find("THANK YOU", 1, true) ~= nil, "credits: every fighter's face on a looping strip, and a thank-you")
	local x0 = cb.Roster.Strip.Position.X.Scale
	E.__STEP(0.5)
	check(cb.Roster.Strip.Position.X.Scale ~= x0 and cb.Line1.TextTransparency == 0, "the roster strip drifts; the lines have arrived")
	check(cb:FindFirstChild("EnterScale") ~= nil and math.abs(cb.Position.Y.Scale - 0.5) < 1e-3, "panels rise into place and settle")
end
Menu.Screens.Credits:OnKey(E.Enum.KeyCode.Escape)
settle()
check(main.Visible, "Esc returns to the main menu")
-- character select
click(ms.Nav.Opt_Select)
settle()
local sel = Menu.Screens.Select
local ss = gui.Select.Stage
check(gui.Select.Visible and Menu.Current == "Select", "CHARACTER SELECT opens")
-- SHARP PIXELS in the menus: the showcase art, roster faces and the exhibition bout draw at a whole-number
-- scale with their corners on whole screen pixels, at every screen size
do
	local FighterArtM = env.require(cfolder.FighterArt)
	local function sharpLabel(img, w, h)
		local sz, ap = img.AbsoluteSize, img.AbsolutePosition
		local sc = sz.Y / h
		return sc >= 1 and math.abs(sc - math.floor(sc + 0.5)) < 1e-6 and math.abs(sz.X / w - sc) < 1e-6
			and math.abs(ap.X - math.floor(ap.X + 0.5)) < 1e-6 and math.abs(ap.Y - math.floor(ap.Y + 0.5)) < 1e-6, sc
	end
	for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 } }) do
		E.__VIEWPORT(vp[1], vp[2])
		E.__STEP(0.05)
		local fl = sel.Fighter.Label
		local rs = fl.ImageRectSize
		local okF, scF = sharpLabel(fl, math.abs(rs.X), rs.Y)
		check(okF, vp[1] .. "x" .. vp[2] .. ": select showcase art at a whole-number scale (" .. tostring(scF) .. ")")
		local face = ss.Grid.Tile1.Face
		local okT = sharpLabel(face, math.abs(face.ImageRectSize.X), face.ImageRectSize.Y)
		check(okT, vp[1] .. "x" .. vp[2] .. ": roster face at a whole-number scale")
	end
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.05)
end
check(#ss.Grid:GetChildren() - 1 == DuelConfig.RosterSlots and DuelConfig.RosterSlots == 18 and DuelConfig.RosterCols == 6, "6 x 3 roster grid")
check(#DuelConfig.Roster == 17, "17 drawn fighters")
check(ss.Grid:FindFirstChildOfClass("UIAspectRatioConstraint") and ss.Grid:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio == DuelConfig.RosterCols / math.ceil(DuelConfig.RosterSlots / DuelConfig.RosterCols), "roster tiles are square (the grid keeps cols : rows)")
check(ss.Grid.Tile1.Accent.NameTag.Text == DuelConfig.Roster[1].Name, "each tile names its fighter")
check(ss.Random and ss.Mastery and ss.Mastery.Level.Text:find("LV", 1, true), "RANDOM tile and the highlighted fighter's mastery under the grid")
check(ss.Info.FighterTitle.Position.Y.Scale + ss.Info.FighterTitle.Size.Y.Scale <= ss.Info.StyleKey.Position.Y.Scale + 1e-6, "fighter title sits above STYLE / DIFFICULTY")
check(ss.Grid.Tile18:FindFirstChild("Lock") ~= nil and ss.Grid.Tile17:FindFirstChild("Face") ~= nil, "drawn fighters have faces, the empty slot a lock")
check(ss.Grid.Tile1.Face.ImageRectSize.X == math.floor((DuelConfig.Art.Showcase > 0 and Sheet.Fighters[1].Show.Head.Size or Sheet.Fighters[1].Head.Size) * 1.15), "roster portraits crop the head (a little wider)")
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
local r2 = DuelConfig.Roster[2]
check(ss.Info.FighterDifficulty.Text == r2.Difficulty:upper() and ss.Info.LoreKey.Text == "CHARACTER LORE" and ss.Info.FighterBio.Text == r2.Lore, "difficulty and CHARACTER LORE")
check(ss.Info["PipPower" .. r2.Stats.Power].BackgroundColor3 == r2.Accent and (r2.Stats.Power == 5 or ss.Info["PipPower" .. (r2.Stats.Power + 1)].BackgroundColor3 ~= r2.Accent), "stat pips")
check(ss.Info.Ability1.AbilityName.Text == r2.Kit.S1Name and ss.Info.Ability3.AbilityName.Text == r2.Kit.Ult and ss.Info.Ability1.Key.Label.Text == "U", "ability and ultimate previews with the player's keys")
ss.Info.Ability2.Activated:Fire()
E.__STEP(0.05)
check(ss.Info.Ability2.BackgroundTransparency < 1 and sel.PreviewSlot == 2, "choosing an ability previews it")
local tot = 0
for _, st in ipairs(DuelConfig.StatNames) do
	tot += DuelConfig.Roster[5].Stats[st]
end
check(tot == 12 and DuelConfig.StatMul(5, "Power") > 1 and DuelConfig.StatMul(2, "Power") == 1, "stats are balanced (12 points) and real")
check(ss.Grid.Tile2.UIScale.Scale > 1.05 and ss.Grid.Tile1.UIScale.Scale < 1.01, "the highlighted tile pops forward")
check(ss.Header.Mode.Text == "CHOOSE YOUR MAIN", "header says what you are picking for")
check(ss.Showcase.Backdrop.BackgroundTransparency == 1 and not ss.Showcase:FindFirstChild("CornerH1") and ss.Showcase.Backdrop.Spot:FindFirstChild("Beam7") ~= nil, "the showcase is an open stage with a stepped spotlight (no box, no brackets)")
check(ss.Showcase.Backdrop.Spot.Beam7.BackgroundColor3 == DuelConfig.Roster[sel.Cursor].Accent, "the spotlight takes the fighter's colour")
do
	sel.Enter = true
	E.__STEP(0.03)
	local infoX = ss.Info.Position.X.Scale
	E.__STEP(1.2)
	check(infoX > 0.75 and math.abs(ss.Info.Position.X.Scale - 0.7) < 1e-3 and math.abs(ss.Random.Position.X.Scale - 0.035) < 1e-3, "entrance: the info panel and the left column slide in and settle")
end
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
check(Menu.Screens.Main.Bout.A ~= nil, "the menu bout stays random after picking")
-- FIGHT: leave the arena first, then pick through FIGHT
Menu.ToHome()
settle()
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "leaving the arena despawns")
do -- back to the menu from a VS CPU match: both bodies go (the CPU too), nothing left standing behind the menu
	local function bodies()
		local n = 0
		for _, m in ipairs(E.workspace:GetChildren()) do
			if m:IsA("Model") and m:GetAttribute("FighterId") and (m:GetAttribute("MatchId") == nil or m:GetAttribute("MatchId") == p1:GetAttribute("MatchId") or true) then
				n += 1
			end
		end
		return n
	end
	local before = bodies()
	E.__STEP(DuelConfig.PickCooldown or 1)
	send(p1, "VsCpu", 2, "Easy", 5, "LanternShrine")
	E.__STEP(1)
	local during = bodies()
	Menu.ToHome()
	E.__STEP(0.5)
	check(during >= before + 2 and bodies() == before and p1.Character == nil, "home from a CPU match: your body and the CPU's are both gone (" .. before .. " / " .. during .. " / " .. bodies() .. ")")
	settle()
end
click(ms.Nav.Opt_Play)
settle()
check(gui:FindFirstChild("Play").Stage.Box:FindFirstChild("Btn_ARCADE") ~= nil, "PLAY offers ARCADE")
check(Menu.Current == "Play" and gui:FindFirstChild("Play").Stage.Box:FindFirstChild("Btn_VSCPU") and gui:FindFirstChild("Play").Stage.Box:FindFirstChild("Btn_ONLINEDUEL"), "PLAY offers VS CPU and ONLINE DUEL")
click(gui:FindFirstChild("Play").Stage.Box.Btn_LEVEL)
check(Menu.CpuLevel == "Hard" and gui:FindFirstChild("Play").Stage.Box.Btn_LEVEL.Label.Text == "CPU LEVEL: HARD", "CPU level cycles")
click(gui:FindFirstChild("Play").Stage.Box.Btn_LEVEL)
do
	local pb = gui:FindFirstChild("Play").Stage.Box
	local n = 0
	for _, m in ipairs(Menu.PlayModes) do
		local b = pb:FindFirstChild("Btn_" .. m.Label:gsub("%W", ""))
		if b and b.Desc.Text ~= "" and b.Band.Art then
			n += 1
		end
	end
	check(n == 6 and #Menu.PlayModes == 6, "PLAY: six large mode panels, each with art and one line")
	click(pb.Btn_KNOCKOUT)
	settle()
	check(Menu.Current == "Select" and sel.Intent == "cpu" and Menu.Rules == "Knockout" and sel.Mode.Text:find("KNOCKOUT", 1, true), "KNOCKOUT picks fighters for a Knockout VS CPU")
	Menu.Go("Play")
	settle()
	check(pb.Btn_KNOCKOUT.UIStroke.Color == DuelConfig.Ui.Gold, "the last mode you chose is framed")
	click(pb.Btn_VSCPU)
	settle()
	check(Menu.Rules == "Duel", "VS CPU is a Duel")
	Menu.Go("Play")
	settle()
end
click(gui:FindFirstChild("Play").Stage.Box.Btn_ONLINEDUEL)
settle()
check(Menu.Current == "Select" and sel.Intent == "fight", "ONLINE DUEL goes through character select")
sel:OnKey(E.Enum.KeyCode.Return)
E.__STEP(1.6)
check(p1:GetAttribute("Slot") == 1 and p1.Character and p1.Character:GetAttribute("FighterId") == 4, "FIGHT puts you in as the chosen fighter")
check(Menu.Current == "Game" and hud.Enabled and not gui.Enabled, "in the arena: only the HUD shows")
check(Menu.CameraOffset(10) == E.Vector3.zero, "no camera pan in a fight")
click(hud.Top.Btn_PAUSE)
click(hud.PauseMenu.Box.Btn_QUITTOMENU)
settle()
check(Menu.Current == "Main" and p1:GetAttribute("Slot") == 0, "PAUSE > QUIT TO MENU leaves the arena")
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
check(partnerModel:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and mfolder(p1):GetAttribute("Kind") == "training", "training is a private match instance")
local p4 = addPlayer("Mika", 4)
send(p4, "Pick", 6)
check(p4:GetAttribute("MatchId") ~= p1:GetAttribute("MatchId") and partnerModel.Parent ~= nil, "someone going online meanwhile never walks into your practice")
local trainingFolder = mfolder(p1)
send(p4, "Leave")
E.__STEP(0.5)
send(p1, "Pick", 2)
send(p4, "Pick", 6)
check(partnerModel.Parent == nil and trainingFolder.Parent == nil, "going online ends your practice: its instance closes")
check(p1:GetAttribute("Slot") == 1 and p4:GetAttribute("Slot") == 2 and p4:GetAttribute("MatchId") == p1:GetAttribute("MatchId"), "two players online are paired")
local c4 = p4.Character
r1, c1 = p1.Character.HumanoidRootPart, p1.Character
local r4 = c4.HumanoidRootPart
local function placeAt(r, x)
	r.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
	r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
end
local CB = DuelConfig.Combat
local MV = DuelConfig.Moves
local RD = DuelConfig.Rounds
-- two real players: a MATCH starts (versus screen, ROUND 1, FIGHT!) and nobody acts until it says so
check(mattr("DuelPhase") == "intro" and mattr("DuelRound") == 1, "a new pairing starts a match: intro, round 1")
send(p1, "Attack", 1)
check((c1:GetAttribute("Action") or "") == "", "no attacks during the intro")
E.__STEP(RD.VersusTime + RD.IntroTime)
check(mattr("DuelPhase") == "fight" and (mattr("DuelRoundEnd") or 0) > DuelConfig.Now(), "FIGHT: the round clock runs")
local function settleCombat()
	E.__STEP(0.9)
end
placeAt(r1, 0)
placeAt(r4, 2)
check(c1:GetAttribute("Health") == CB.MaxHealth and c4:GetAttribute("Health") == CB.MaxHealth, "both start at full health")
-- bad requests do nothing
send(p1, "Attack", "1")
send(p1, "Attack", 2)
send(p1, "Dodge", 0)
send(p1, "Block", "yes")
send(p1, "Special", 3, 1)
send(p1, "Special", 1, 0)
send(p1, "Ultimate", 1)
check((c1:GetAttribute("Action") or "") == "", "bad combat requests are refused (and no ultimate without meter)")
send(p3, "Attack", 1)
check(c4:GetAttribute("Health") == CB.MaxHealth, "a player without a body cannot attack")
-- a hit
Net.OnServerEvent:Fire(p1, "Attack", 1)
local at1 = c1:GetAttribute("ActionAt")
check(c1:GetAttribute("Action") == "attack" and c1:GetAttribute("Move") == "J1" and c1:GetAttribute("Face") == 1, "attack starts as J1, pointing right")
Net.OnServerEvent:Fire(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") == at1 and c1:GetAttribute("Move") == "J1", "no second attack before the first one's impact")
E.__STEP(0.1)
check(c4:GetAttribute("Health") == CB.MaxHealth - MV.J1.Damage, "the hit lands at the impact frame: " .. tostring(c4:GetAttribute("Health")))
check(c4:GetAttribute("Action") == "hurt" and c4:GetAttribute("Face") == -1 and c4:GetAttribute("HitAt") ~= nil, "victim is hurt, turned toward the hit")
check((c1:GetAttribute("Meter") or 0) > 0, "landing hits builds the ultimate meter")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "hurt", "a hurt fighter cannot attack (hit stun)")
-- the chain: J2 and J3 follow while they are still reeling; each hit counts and scales
placeAt(r4, 2)
send(p1, "Attack", 1)
check(c1:GetAttribute("Move") == "J2", "the next press chains into J2")
E.__STEP(0.12)
placeAt(r4, 2)
local hpBefore = c4:GetAttribute("Health")
send(p1, "Attack", 1)
check(c1:GetAttribute("Move") == "J3", "then the J3 finisher")
E.__STEP(0.2)
check(c1:GetAttribute("Combo") == 3, "combo counter: 3 hits (" .. tostring(c1:GetAttribute("Combo")) .. ")")
local j3 = math.floor(MV.J3.Damage * CB.ComboScale ^ 2 + 0.5)
check(hpBefore - c4:GetAttribute("Health") == j3, "combo damage scales down (" .. tostring(hpBefore - c4:GetAttribute("Health")) .. " vs " .. j3 .. ")")
check(c1:GetAttribute("ComboDamage") == MV.J1.Damage + math.floor(MV.J2.Damage * CB.ComboScale + 0.5) + j3, "total combo damage tracked")
settleCombat()
check((c1:GetAttribute("Action") or "") == "" and (c4:GetAttribute("Action") or "") == "", "actions clear when they end")
E.__STEP(1.1)
check(c1:GetAttribute("Combo") == 0, "the combo ends after a quiet moment")
-- heavy on the ground = launcher; the attacker is free to follow up
placeAt(r1, 0)
placeAt(r4, 2)
local launchedHp = c4:GetAttribute("Health")
send(p1, "Heavy", 1)
check(c1:GetAttribute("Move") == "Launch", "heavy on the ground is the launcher")
E.__STEP(MV.Launch.Startup + 0.04)
check(launchedHp - c4:GetAttribute("Health") == MV.Launch.Damage and c4:GetAttribute("Action") == "hurt", "the launcher lands (the knock-up goes to the victim's own machine)")
E.__STEP(0.14)
send(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") > 0 and c1:GetAttribute("Move") ~= "Launch", "free to attack again after a landed launcher")
settleCombat()
-- specials: per-fighter kit, cooldowns
placeAt(r1, 0)
placeAt(r4, 3)
local s1 = DuelConfig.Roster[c1:GetAttribute("FighterId")].Kit.S1
send(p1, "Special", 1, 1)
check(c1:GetAttribute("Move") == s1 and (c1:GetAttribute("Cd1") or 0) > DuelConfig.Now(), "ability 1 is this fighter's " .. s1 .. " and starts its cooldown")
settleCombat()
local cdAt = c1:GetAttribute("ActionAt")
send(p1, "Special", 1, 1)
check(c1:GetAttribute("ActionAt") == cdAt, "not again until the cooldown ends")
E.__STEP(MV[s1].Cooldown)
-- a projectile special flies on the server (VOLT's ability 2 is a Wave)
check(DuelConfig.Roster[c1:GetAttribute("FighterId")].Kit.S2 == "Wave", "test fighter has a projectile")
settleCombat()
placeAt(r1, 0)
placeAt(r4, 8)
local hpS = c4:GetAttribute("Health")
send(p1, "Special", 2, 1)
E.__STEP(MV.Wave.Startup + 0.02)
local shots = E.workspace:FindFirstChild("DuelShots")
check(shots and (#shots:GetChildren() == 1 or c4:GetAttribute("Health") < hpS), "the projectile is out")
E.__STEP(0.4)
check(c4:GetAttribute("Health") < hpS and #shots:GetChildren() == 0, "it flies, hits from range and is gone")
-- ultimate: needs a full meter, locks on, unblockable flurry, empties the meter
settleCombat()
placeAt(r1, 0)
placeAt(r4, 3)
c1:SetAttribute("Meter", CB.MeterMax)
local hpU = c4:GetAttribute("Health")
send(p4, "Block", true)
send(p1, "Ultimate", 1)
check(c1:GetAttribute("Move") == "Ult" and c1:GetAttribute("Meter") == 0, "ULTIMATE: fires on a full meter and spends it")
check((c4:GetAttribute("FrozenUntil") or 0) > E.workspace:GetServerTimeNow(), "SUPER FLASH: the other fighter is held while the cut-in plays")
send(p4, "Dodge", 1)
check(c4:GetAttribute("Action") ~= "dodge", "held: no dodging out of the flash")
E.__STEP(MV.Ult.Startup + MV.Ult.Active + 0.1)
check(hpU - c4:GetAttribute("Health") >= MV.Ult.FinalDamage, "the ultimate goes through a guard (" .. tostring(hpU - c4:GetAttribute("Health")) .. " damage)")
check(c1:GetAttribute("UltHitAt") ~= nil, "the cinematic's impact moment is announced")
do -- the last part of the wind-up is free: a dodge on reaction slips it
	E.__STEP(CB.KoTime) -- (up from the launch)
	send(p4, "Block", false)
	c4:SetAttribute("Health", CB.MaxHealth)
	placeAt(r1, 0)
	placeAt(r4, 3)
	c1:SetAttribute("Meter", CB.MeterMax)
	send(p1, "Ultimate", 1)
	for _ = 1, 60 do -- frame by frame until the flash lets go
		if (c4:GetAttribute("FrozenUntil") or 0) <= E.workspace:GetServerTimeNow() then
			break
		end
		E.__STEP(1 / 60)
	end
	send(p4, "Dodge", 1)
	check(c4:GetAttribute("Action") == "dodge", "after the flash a dodge comes out")
	E.__STEP(MV.Ult.Startup + MV.Ult.Active)
	check(c4:GetAttribute("Health") == CB.MaxHealth, "a dodge on reaction slips the ultimate")
	send(p4, "Block", true)
end
settleCombat()
send(p4, "Block", false)
c4:SetAttribute("Health", CB.MaxHealth)
-- out of reach / wrong way
placeAt(r1, 0)
placeAt(r4, 2 + MV.J1.Reach + 1)
local hpW = c4:GetAttribute("Health")
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == hpW, "out of reach: a whiff")
placeAt(r4, -2)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == hpW, "swinging the other way misses")
-- block
placeAt(r4, 2)
send(p4, "Block", true)
check(c4:GetAttribute("Action") == "block" and c4:GetAttribute("Face") == -1, "block raises the guard toward the opponent")
local hp = c4:GetAttribute("Health")
send(p1, "Attack", 1)
local chip = math.max(1, math.floor(MV.J1.Damage * CB.Block.Chip + 0.5))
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
E.__STEP(MV.J1.Startup + 0.05)
check(c4:GetAttribute("Health") == hp, "attacks pass through a dodge")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
check(c4:GetAttribute("ActionAt") == dodgeAt, "dodge has a cooldown")
settleCombat()
E.__STEP(CB.Dodge.Cooldown)
-- KO and reset
placeAt(r4, 2)
c4:SetAttribute("Health", 3)
send(p1, "Attack", 1)
check(c4:GetAttribute("Health") == 0 and c4:GetAttribute("Action") == "ko", "the last hit is a K.O.")
E.__STEP(1 / 30) -- (the hit can land after this frame's HUD update)
check(hud.KO.Visible, "K.O. banner")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "ko", "a KO'd fighter cannot act")
E.__STEP(CB.VictoryDelay + 0.1)
check(c1:GetAttribute("Action") == "victory", "the winner celebrates")
E.__STEP(CB.KoTime)
check(c4:GetAttribute("Health") == CB.MaxHealth and c1:GetAttribute("Health") == CB.MaxHealth and (c4:GetAttribute("Action") or "") == "", "both are set back up after the KO")
check(math.abs(r4.Position.X - DuelConfig.Arena.Spawns[2]) < 1e-6 and math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6, "back on their marks")
check(mattr("DuelWins1") == 1 and mattr("DuelRound") == 2 and mattr("DuelPhase") == "intro", "the K.O. wins round 1 for P1; round 2 starts")
E.__STEP(RD.IntroTime + 0.1)
check(mattr("DuelPhase") == "fight", "round 2: FIGHT")
-- settings are saved (only what is valid)
local Settings = env.require(sfolder.Settings)
local clean = Settings.Clean({ Keys = { Light = "H", Jump = "bad key!", Nope = "X" }, Sfx = 7, Music = 0.2 })
check(clean.Keys.Light == "H" and clean.Keys.Jump == nil and clean.Keys.Nope == nil and clean.Sfx == 1 and clean.Music == 0.2, "saved settings are checked before they are kept")
send(p1, "SaveSettings", { Keys = { Light = "H" } })
check(Settings.Get(p1).Keys.Light == "H", "SaveSettings keeps the player's binds")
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
check(c4:GetAttribute("Health") == CB.MaxHealth - MV.J1.Damage, "the client's attack reaches the server and hits")
E.__STEP(0.3)
check(hud.Top.Bar2.Fill.Size.X.Scale < 1, "opponent's health bar slides down")
check(hud.Top.Bar2.Drain.Size.X.Scale > hud.Top.Bar2.Fill.Size.X.Scale - 1e-6, "the pale damage chunk trails behind")
check(hud.Top.FighterName1.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Name, "HUD carries the fighters' names")
check(hud.Top.Ability1_1.Key.Text == "U" and hud.Top.Ability3_1.Key.Text == "O", "ability slots show the player's keys")
c4:SetAttribute("Health", 12)
E.__STEP(0.1)
check(hud.Top.Portrait2.State.Text == "CRITICAL", "portrait shows the fighter's condition")
-- the drawn damage-state faces (once the portrait sheet is uploaded)
local PA = DuelConfig.Art.Portraits
local realId = PA.Id
PA.Id = 4242
local fid4 = c4:GetAttribute("FighterId")
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
local i4 = fid4 - 1
local cellX = ((i4 % PA.PerRow) * 4 + 3) * PA.Cell
local face = hud.Top.Portrait2:FindFirstChild("DrawnFace")


check(face and face.Image == "rbxassetid://4242" and face.ImageRectOffset.X == cellX + PA.Cell and face.ImageRectOffset.Y == math.floor(i4 / PA.PerRow) * PA.Cell and face.ImageRectSize.X == -PA.Cell, "critical: the CRITICAL face, mirrored to face the centre")
check(not hud.Top.Portrait2.Mark1.Visible, "drawn faces carry their own damage (no overlay marks)")
c4:SetAttribute("Health", CB.MaxHealth * 0.5)
E.__STEP(0.05)
check(face.ImageRectOffset.X == ((i4 % PA.PerRow) * 4 + 1) * PA.Cell + PA.Cell, "half health: the STRAINED face")
PA.Id = 0
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
check(not face.Visible and hud.Top.Portrait2.Face.Visible, "not uploaded: the bust with marks again")
PA.Id = realId
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
check(face.Visible and face.Image == "rbxassetid://" .. realId, "the uploaded portrait sheet is in use")
c4:SetAttribute("Health", CB.MaxHealth)
-- combos on the client: presses during the swing chain
settleCombat()
placeAt(r1, 0)
placeAt(r4, 2)
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic
Input.Press("Light")
E.__STEP(1 / 60)
Input.Release("Light")
E.__STEP(0.14)
Input.Press("Light")
E.__STEP(1 / 60)
Input.Release("Light")
E.__STEP(1 / 30)
check(c1:GetAttribute("Move") == "J2", "pressing again mid-swing chains (J2)")
E.__STEP(0.12)
Input.Press("Heavy")
E.__STEP(1 / 60)
Input.Release("Heavy")
E.__STEP(1 / 60)
check(c1:GetAttribute("Move") == "Launch", "a light string cancels into the heavy launcher")
settleCombat()
c1:SetAttribute("Meter", CB.MeterMax)
E.__STEP(0.05)
check(hud.Top.Meter1.Label.Text == "ULTIMATE READY", "full meter: ULTIMATE READY")
placeAt(r1, 0)
placeAt(r4, 2)
Input.Press("Ultimate")
E.__STEP(1 / 60)
Input.Release("Ultimate")
E.__STEP(0.1)
check(c1:GetAttribute("Move") == "Ult" and hud.Fx.Band.Visible and hud.Fx.Band.Words.UltName.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Kit.Ult, "the ultimate cut-in plays with its name")
do -- the face, huge, on the attacker's side (P1 stands left of the other fighter here) from the portrait art
	local band = hud.Fx.Band
	local onLeft = band.Panel.Position.X.Scale < 0 and band.Panel.Position.X.Scale + band.Panel.Size.X.Scale <= 0.6
	check(onLeft and band.Panel.Face.Visible and band.Panel.Face.Image:find(tostring(DuelConfig.Art.Portraits.Id), 1, true) ~= nil and band.Panel.Face.Size.Y.Scale >= 1, "the cut-in: the fighter's face fills their own side (left) of the screen")
	check(band.Eyes.Visible and band.Eyes.EyesImg.ImageRectSize.Y < band.Panel.Face.ImageRectSize.Y and band.Words.Position.X.Scale > 0.5, "an eye close-up strip, and the ultimate's name on the other side")
end
E.__STEP(MV.Ult.Startup + MV.Ult.Active + 1.6)
check(not hud.Fx.Band.Visible and hud.Fx.BarTop.Size.Y.Scale == 0, "and returns to the fight")
c4:SetAttribute("Health", CB.MaxHealth)
settleCombat()
-- pause: the menu covers the fight and the fighter stops taking keys
hud.Top.Btn_PAUSE.Activated:Fire()
E.__STEP(0.05)
check(Menu.Paused and hud.PauseMenu.Visible and not Input.Enabled(), "pause menu opens; keys no longer reach the fighter")
check(hud.PauseMenu.Box.Btn_RESUME.Visible and hud.PauseMenu.Box.Btn_QUITTOMENU.Visible, "RESUME / QUIT TO MENU")
hud.PauseMenu.Box.Btn_RESUME.Activated:Fire()
E.__STEP(0.05)
check(not Menu.Paused and Input.Enabled(), "resume")
settleCombat()
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic -- standing on the floor (the guard is a ground move)
Input.Press("Block")
E.__STEP(1 / 60)
check(c1:GetAttribute("Action") == "block", "the block key holds the guard")
Input.Release("Block")
E.__STEP(1 / 60)
check((c1:GetAttribute("Action") or "") == "", "releasing it drops the guard")
E.__STEP(0.2)
Input.Press("Dodge")
E.__STEP(1 / 60)
Input.Release("Dodge")
check(c1:GetAttribute("Action") == "dodge" and c1:GetAttribute("ActionDir") == -1, "dodge slips back (away from the way you face)")
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X < -1, "the dodge dashes the body")
settleCombat()
Net:FireClient(p1, "Knock", 9, 0, 0.3)
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X > 1, "server knockback moves our own body")
-- MATCH: the second K.O. takes the match; the results; a rematch needs both players
local MatchScreens = env.require(cfolder.MatchScreens)
local ms = hud.Match
local function wsa(k)
	return mattr(k)
end
local function toFight()
	for _ = 1, 300 do
		if wsa("DuelPhase") == "fight" then
			return true
		end
		E.__STEP(0.1)
	end
	return false
end
settleCombat()
check(toFight(), "round 2 is being fought")
placeAt(r1, 0)
placeAt(r4, 2)
c4:SetAttribute("Health", 3)
send(p1, "Attack", 1)
E.__STEP(0.3)
check(wsa("DuelPhase") == "ko" and wsa("DuelRoundWinner") == 1, "round 2 K.O.")
E.__STEP(0.05)
check(ms.Banner.Visible and (ms.Banner.Text == "K.O." or ms.Banner.Text == "PERFECT"), "K.O. banner on the client")
E.__STEP(RD.KoTime + 0.1)
check(wsa("DuelPhase") == "over" and wsa("DuelWinner") == 1 and wsa("DuelWins1") == 2, "two rounds: P1 takes the match")
local Profile2 = env.require(sfolder.Profile)
check(Profile2.Get(p1).Wins == 3 and Profile2.Get(p4).Losses == 1, "the match result pays both players and counts in their record")
E.__STEP(0.1)
local winName = DuelConfig.Roster[c1:GetAttribute("FighterId")].Name
check(ms.Results.Visible and ms.Results.Winner.Text:find(winName, 1, true) ~= nil, "results: the winner's name")
local DuelMusic = env.require(cfolder.DuelMusic)
check(DuelMusic.Track == "Victory", "results: the victory jingle")
check(ms.Results.Stats.S21.Text == winName and tonumber(ms.Results.Stats.S23.Text) > 0, "results: damage dealt per fighter")
check(ms.Results.Outcome.Text == "VICTORY" or ms.Results.Outcome.Text == "DEFEAT", "results: VICTORY or DEFEAT for you")
check(ms.Results.Stats.Row2.Win.Visible and not ms.Results.Stats.Row3.Win.Visible and ms.Results.Spot.Beam6.BackgroundColor3 == DuelConfig.Roster[c1:GetAttribute("FighterId")].Accent, "results: the winner's row is marked; the spotlight takes their colour")
check(not hud.Top.Visible, "results: the fight HUD steps aside")
check(ms.Results.Btn_REMATCH.BackgroundColor3 == DuelConfig.Ui.Red and ms.Results.Btn_MAINMENU.BackgroundColor3 ~= DuelConfig.Ui.Red, "results: the next fight is the main button")
check(hud.Top:FindFirstChild("Plate") ~= nil and hud.Top.Clock:FindFirstChild("Round") ~= nil, "HUD: a backing plate and the round under the clock")
do -- the shrine look: lacquer rails with brass caps under the bars, lacquer mats behind portraits, a lantern clock
	local rails, mats = 0, 0
	for _, c in ipairs(hud.Top:GetChildren()) do
		rails += (c.Name == "Rail" and c:FindFirstChild("Cap1") and c:FindFirstChild("Cap2")) and 1 or 0
		mats += c.Name == "PortMat" and 1 or 0
	end
	check(rails == 2 and mats == 2 and hud.Top:FindFirstChild("LanternCap") and hud.Top:FindFirstChild("LanternBase") and hud.Top.Clock.BackgroundColor3 == env.require(cfolder.UIKit).Lacquer, "HUD: lacquer rails, portrait mats and a lantern clock")
	local res = ms.Results
	check(res:FindFirstChild("StatsMat") and res.StatsMat:FindFirstChild("Stud4") and res.StatsMat.Position.X.Scale == res.Stats.Position.X.Scale, "results: the stats sit on a lacquer plaque that follows them in")
	local pm = hud:FindFirstChild("PauseMenu")
	check(pm and pm:FindFirstChild("BoxMat") ~= nil, "pause: the box is a lacquer plaque too")
end
check(not Input.Enabled() or MatchScreens.Locked(), "no fighting on the results screen")
ms.Results.Btn_REMATCH.Activated:Fire()
E.__STEP(0.1)
check(wsa("DuelPhase") == "over" and wsa("DuelRematch1") == true and ms.Results.Btn_REMATCH.Label.Text == "WAITING...", "REMATCH waits for the other player")
send(p4, "Rematch")
check(wsa("DuelPhase") == "intro" and wsa("DuelRound") == 1 and wsa("DuelWins1") == 0, "both agreed: a new match")
check(c4:GetAttribute("Health") == CB.MaxHealth, "healed for the rematch")
E.__STEP(0.05)
check(ms.Versus.Visible and ms.Versus.Name1.Text == winName and not ms.Results.Visible, "the versus screen plays")
check(hud.Top.Visible, "the fight HUD comes back after the results")
check(ms.Versus.Half1.BackgroundColor3 == DuelConfig.Shop.Items[1].Color, "an equipped banner colours your half of the versus screen")
MatchScreens.Skip()
E.__STEP(0.05)
check(not ms.Versus.Visible, "any key skips the versus screen")
E.__STEP(RD.VersusTime)
check(ms.Banner.Visible and (ms.Banner.Text == "ROUND 1" or ms.Banner.Text == "FIGHT!"), "ROUND 1 / FIGHT! banner")
check(DuelMusic.Track == "Battle", "rounds: the battle theme")
-- VS CPU: rounds against the AI; your rematch is enough
send(p4, "Leave")
E.__STEP(0.3)
send(p1, "VsCpu", 3, "Hard")
local cpu
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		cpu = m
	end
end
check(cpu and cpu:GetAttribute("Cpu") == true and cpu:GetAttribute("CpuLevel") == "Hard", "VS CPU: a Hard CPU opponent")
check(p1:GetAttribute("Slot") == 1 and p1.Character:GetAttribute("FighterId") == 3, "you fight as your pick")
E.__STEP(0.2)
check(wsa("DuelPhase") == "intro", "VS CPU is a real match (not training)")
local Sparring = env.require(sfolder.Sparring)
c1, r1 = p1.Character, p1.Character.HumanoidRootPart
local rc = cpu.HumanoidRootPart
check(toFight(), "VS CPU: FIGHT")
local cpuActed = false
placeAt(r1, 0)
placeAt(rc, 2.5)
for _ = 1, 30 do
	E.__STEP(0.1)
	cpuActed = cpuActed or (cpu:GetAttribute("Action") or "") ~= ""
end
check(cpuActed or c1:GetAttribute("Health") < CB.MaxHealth or math.abs(rc.Position.X - DuelConfig.Arena.Spawns[2]) > 0.5, "the CPU fights")
Sparring.SetMode(cpu, "stand")
for round = 1, 2 do
	toFight()
	settleCombat()
	placeAt(r1, 0)
	placeAt(rc, 2)
	cpu:SetAttribute("Health", 3)
	cpu:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	E.__STEP(RD.KoTime + 0.4)
end
check(wsa("DuelPhase") == "over" and wsa("DuelWinner") == 1, "you beat the CPU")
send(p1, "Rematch")
check(wsa("DuelPhase") == "intro" and wsa("DuelRound") == 1, "VS CPU rematch starts at once")
-- PRACTICE: you choose who the CPU is and how hard it fights
E.__STEP(DuelConfig.PickCooldown)
send(p1, "Train", 2, 5, "Hard")
local prac
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		prac = m
	end
end
check(prac and prac:GetAttribute("FighterId") == 5 and prac:GetAttribute("CpuLevel") == "Hard" and prac:GetAttribute("CpuMode") == "fight", "TRAINING: the CPU is the fighter you chose, and it fights back")
check(wsa("DuelPhase") == "training", "practice has no rounds")
E.__STEP(DuelConfig.PickCooldown)
send(p1, "VsCpu", 3, "Easy", 6)
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		prac = m
	end
end
check(prac and prac:GetAttribute("FighterId") == 6 and prac:GetAttribute("CpuLevel") == "Easy", "VS CPU: the opponent you chose")
-- ARCADE: a ladder of CPU fights; a loss retries the stage, the last win clears it
local oldStages = DuelConfig.Arcade.Stages
DuelConfig.Arcade.Stages = 2
local coinsBefore = Profile2.Get(p1).Coins
E.__STEP(DuelConfig.PickCooldown)
send(p1, "Arcade", 4)
local function arcadeCpu()
	for _, m in ipairs(E.workspace:GetChildren()) do
		if m:GetAttribute("Partner") then
			return m
		end
	end
end
local a1 = arcadeCpu()
check(a1 and a1:GetAttribute("Cpu") and a1:GetAttribute("FighterId") ~= 4 and a1:GetAttribute("CpuLevel") == DuelConfig.Arcade.Levels[1], "ARCADE: stage 1 is a CPU fighter")
check(p1:GetAttribute("ArcadeStage") == 1 and p1:GetAttribute("ArcadeStages") == 2 and p1.Character:GetAttribute("FighterId") == 4, "ARCADE: stage 1 of 2, as your pick")
E.__STEP(0.05)
check(ms.Versus.Stage.Visible and ms.Versus.Stage.Text:find("STAGE 1", 1, true) ~= nil, "the versus screen names the arcade stage")
local function winArcade(cpuM)
	Sparring.SetMode(cpuM, "stand")
	c1, r1 = p1.Character, p1.Character.HumanoidRootPart
	for _ = 1, 2 do
		toFight()
		settleCombat()
		placeAt(r1, 0)
		placeAt(cpuM.HumanoidRootPart, 2)
		cpuM:SetAttribute("Health", 3)
		cpuM:SetAttribute("Action", "")
		send(p1, "Attack", 1)
		E.__STEP(RD.KoTime + 0.4)
	end
end
winArcade(a1)
check(wsa("DuelPhase") == "over" and p1:GetAttribute("ArcadeResult") == "won", "ARCADE: stage 1 won")
E.__STEP(0.1)
check(ms.Results.Btn_REMATCH.Label.Text == "NEXT FIGHT" and ms.Results.ArcadeLine.Visible, "results: NEXT FIGHT")
ms.Results.Btn_REMATCH.Activated:Fire()
E.__STEP(0.2)
local a2 = arcadeCpu()
check(p1:GetAttribute("ArcadeStage") == 2 and a2 and a2 ~= a1 and a2:GetAttribute("FighterId") ~= a1:GetAttribute("FighterId") and a2:GetAttribute("CpuLevel") == DuelConfig.Arcade.Levels[2], "NEXT FIGHT: stage 2, a new opponent")
check(wsa("DuelPhase") == "intro" and wsa("DuelWins1") == 0, "stage 2 is a fresh match")
winArcade(a2)
check(wsa("DuelPhase") == "over" and p1:GetAttribute("ArcadeResult") == "clear", "ARCADE CLEAR")
check(Profile.Get(p1).Prog.Endings[DuelConfig.Roster[4].Name] == true, "ARCADE CLEAR: your fighter's ending is kept (" .. DuelConfig.Roster[4].Name .. ")")
check(Profile2.Get(p1).Coins >= coinsBefore + DuelConfig.Shop.Rewards.Arcade, "clearing the arcade pays the bonus")
E.__STEP(0.1)
check(ms.Results.Btn_REMATCH.Label.Text == "ARCADE CLEAR!", "results: ARCADE CLEAR!")
send(p1, "ArcadeNext")
check(wsa("DuelPhase") == "over", "nothing after the last stage")
DuelConfig.Arcade.Stages = oldStages
send(p1, "Leave")
E.__STEP(0.3)
check((p1:GetAttribute("ArcadeStage") or 0) == 0, "leaving ends the arcade run")
-- TUTORIAL: training with a still dummy; lessons detect what you do
Menu.Go("Main")
E.__STEP(0.6)
local Tutorial = env.require(cfolder.Tutorial)
Menu.Chosen = 2
Menu.StartTutorial()
E.__STEP(0.8)
check(Tutorial.Active and hud.Tutorial.Visible and Tutorial.Lesson == 1, "TUTORIAL starts at lesson 1")
check(wsa("DuelPhase") == "training", "the tutorial is training (no rounds)")
local dummyM
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		dummyM = m
	end
end
check(dummyM and dummyM:GetAttribute("CpuMode") == "stand", "the dummy stands still for the first lessons")
check(hud.Tutorial.Head.Text:find("MOVEMENT", 1, true) ~= nil and hud.Tutorial.Objective.Text:find("A", 1, true) ~= nil, "lesson text names your keys")
check(hud.Tutorial.Goal1.Text:sub(1, 3) == "[ ]", "goals start open")
Menu.Go("Game")
E.__STEP(0.1)
c1, r1 = p1.Character, p1.Character.HumanoidRootPart
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic
placeAt(r1, 0)
Input.Press("Down")
E.__STEP(0.5)
Input.Release("Down")
E.__STEP(0.05)
check(hud.Tutorial.Goal4.Text:sub(1, 3) == "[X]", "crouching ticks CROUCH")
for _ = 1, 3 do
	Tutorial.Skip()
end
E.__STEP(0.1)
check(Tutorial.Lesson == 4 and hud.Tutorial.Head.Text:find("GROUND COMBOS", 1, true) ~= nil, "SKIP LESSON moves on")
Tutorial.Skip()
E.__STEP(0.3)
check(dummyM:GetAttribute("CpuMode") == "swing", "BLOCK AND DODGE: the dummy swings")
for _ = 1, 5 do
	Tutorial.Skip()
end
check(hud.Tutorial.Head.Text:find("STANCES", 1, true) ~= nil and hud.Tutorial.Objective.Text:find("switch", 1, true) ~= nil, "STANCES: a lesson of its own (" .. hud.Tutorial.Head.Text .. ")")
Tutorial.Skip()
check(hud.Tutorial.Head.Text:find("THROWS", 1, true) ~= nil and hud.Tutorial.Objective.Text:find("THROW", 1, true) ~= nil, "THROWS: a lesson")
Tutorial.Skip()
check(hud.Tutorial.Head.Text:find("PARRY", 1, true) ~= nil and hud.Tutorial.Objective.Text:find("BURST", 1, true) ~= nil, "PARRY (and burst): a lesson")
for _ = 1, 2 do
	Tutorial.Skip()
end
check(Tutorial.Lesson > #Tutorial.Lessons and hud.Tutorial.Head.Text == "TUTORIAL COMPLETE", "the end of the tutorial")
Menu.ToHome()
E.__STEP(0.6)
check(not Tutorial.Active and not hud.Tutorial.Visible, "leaving stops the tutorial")
check(DuelMusic.Track == "Menu", "menus: the menu theme")
errors("combat client")

-- MATCH INSTANCES (master plan phase 1.1): many matches on one server, each with its own stage and rounds
local MM = env.require(sfolder.MatchManager)
local Sec = env.require(sfolder.Security)
local MatchLinkC = env.require(cfolder.MatchLink)
local many = {}
do
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	check(MM.Count() == 0, "every instance closed when its players left")
	for i = 1, 8 do
		many[i] = addPlayer("Many" .. i, 800 + i)
	end
	E.__STEP(0.5)
	send(many[1], "Pick", 1)
	send(many[2], "Pick", 2)
	send(many[3], "VsCpu", 3, "Hard", 4)
	send(many[4], "Arcade", 5)
	send(many[5], "Train", 6, 7)
	send(many[6], "Tutorial", 8)
	check(MM.Count() == 5, "five match instances run side by side (online, VS CPU, arcade, training, tutorial)")
	local seenX, distinct = {}, true
	for i = 2, 6 do
		local x = many[i]:GetAttribute("MatchX")
		if seenX[x] then
			distinct = false
		end
		seenX[x] = true
	end
	check(distinct and many[1]:GetAttribute("MatchId") == many[2]:GetAttribute("MatchId"), "each has its own stage; the online pair share one")
	local kinds = {}
	for i, k in ipairs({ "online", "online", "cpu", "arcade", "training", "tutorial" }) do
		kinds[i] = mfolder(many[i]):GetAttribute("Kind") == k
	end
	check(kinds[1] and kinds[3] and kinds[4] and kinds[5] and kinds[6], "instance kinds")
	local st3 = mfolder(many[3]).DuelArena
	check(st3 and math.abs(st3.Floor.Position.X - many[3]:GetAttribute("MatchX")) < 1e-6, "a private instance builds its own stage at its origin")
	E.__STEP(RD.VersusTime + RD.IntroTime + 0.5)
	check(mfolder(many[1]):GetAttribute("DuelPhase") == "fight" and mfolder(many[3]):GetAttribute("DuelPhase") == "fight" and mfolder(many[5]):GetAttribute("DuelPhase") == "training", "each instance runs its own rounds")
	-- a hit in one match never lands in another, even from the same spot on its own stage
	local a, b = many[1].Character, many[2].Character
	local o1, o3 = many[1]:GetAttribute("MatchX"), many[3]:GetAttribute("MatchX")
	local cpu3 = MM.Cpu(MM.Of(many[3]))
	local function put(m, x)
		m.HumanoidRootPart.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
		m.HumanoidRootPart.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	cpu3:SetAttribute("CpuMode", "stand")
	env.require(sfolder.Sparring).SetMode(cpu3, "stand")
	put(a, o1)
	put(b, o1 + 2)
	put(many[3].Character, o3 + 20) -- far from its CPU
	put(cpu3, o1 + 2 - o1 + o3) -- the same local spot as b, in another instance
	local hb, h3 = b:GetAttribute("Health"), cpu3:GetAttribute("Health")
	send(many[1], "Attack", 1)
	E.__STEP(0.4)
	check(b:GetAttribute("Health") < hb and cpu3:GetAttribute("Health") == h3, "a hit lands only in its own match")
	-- what a machine draws: only the bodies of its own match
	check(#MatchLinkC.Fighters() == 0 and p1:GetAttribute("MatchId") == 0, "outside a match: no bodies are ours (11 are in play elsewhere)")
	send(p1, "VsCpu", 2, "Easy")
	local mine = MatchLinkC.Fighters()
	check(#mine == 2 and mine[1]:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and mine[2]:GetAttribute("MatchId") == p1:GetAttribute("MatchId"), "in a match: exactly its two bodies")
	E.__STEP(0.1)
	check(math.abs(cam.CFrame.Position.X - p1:GetAttribute("MatchX")) < DuelConfig.Arena.HalfWidth, "the camera looks at our own stage")
	-- leaving a private instance closes it (stage and CPU gone)
	local f3 = mfolder(many[3])
	send(many[3], "Leave")
	check(f3.Parent == nil and cpu3.Parent == nil, "leaving a private match closes its instance")
	-- an online player whose opponent leaves stays, waiting for the next
	send(many[2], "Leave")
	check(many[1]:GetAttribute("Slot") == 1 and mfolder(many[1]) ~= nil and mfolder(many[1]):GetAttribute("DuelPhase") == "none", "the one left behind waits in their instance")
	-- the cap: no room left -> a private mode is refused, an online player queues and gets in when room frees
	local oldMax = DuelConfig.Matches.Max
	DuelConfig.Matches.Max = MM.Count()
	E.__STEP(0.5)
	send(many[7], "VsCpu", 1)
	check(many[7]:GetAttribute("MatchId") == 0 and many[7].Character == nil, "every instance in use: a private match is refused (Busy)")
	send(many[2], "Pick", 4) -- the free online slot is still there
	check(many[2]:GetAttribute("MatchId") == many[1]:GetAttribute("MatchId"), "an online slot with room is still joined")
	E.__STEP(0.5)
	send(many[7], "Pick", 1)
	check(many[7]:GetAttribute("Slot") == 0 and many[7]:GetAttribute("Fighter") == 1, "no room online: the player queues with their pick")
	send(many[4], "Leave")
	E.__STEP(0.1)
	check(many[7]:GetAttribute("Slot") == 1 and many[7]:GetAttribute("MatchId") > 0, "room frees: the queue gets in")
	DuelConfig.Matches.Max = oldMax
	errors("match instances")
end

-- SECURITY (master plan phase 1.3)
do
	-- rate limits: a flood is cut down to the burst allowance
	local d0 = Sec.Dropped(many[1])
	for _ = 1, 200 do
		Net.OnServerEvent:Fire(many[1], "Block", false)
	end
	local dropped = Sec.Dropped(many[1]) - d0
	check(dropped >= 200 - DuelConfig.Security.Rates.Combat[2] - 2, "a message flood is dropped past the burst (" .. dropped .. " of 200)")
	E.__STEP(3)
	local okAfter = Sec.Allow(many[1], "Attack")
	check(okAfter, "the allowance refills")
	-- bad arguments are refused, never crash a handler
	local hp = many[1].Character:GetAttribute("Health")
	for _, args in ipairs({
		{ "Attack", 0 / 0 }, { "Attack", math.huge }, { "Special", 1.5, 1 }, { "Special", 0 / 0, 1 }, { "Dodge", -math.huge },
		{ "Pick", 0 / 0 }, { "Pick", math.huge }, { "Buy", string.rep("x", 500) }, { "Equip", {} }, { "SaveSettings", "nope" },
		{ "VsCpu", 1, string.rep("H", 999) }, { "PartnerMode", 5 }, { "Block", "yes" }, { (string.rep("A", 99)) }, { 42 },
	}) do
		Net.OnServerEvent:Fire(many[1], table.unpack(args))
	end
	E.__STEP(0.5)
	check(many[1].Character and many[1].Character:GetAttribute("Health") == hp, "NaN, infinity, wrong types and huge strings are refused")
	errors("bad arguments")
	check(Sec.Validate.Int(3, 1, 5) == 3 and Sec.Validate.Int(3.5, 1, 5) == nil and Sec.Validate.Num(0 / 0) == nil and Sec.Validate.Str(string.rep("x", 41)) == nil and Sec.Validate.Dir(-1) == -1, "Validate helpers")
	-- the speed check: a body its owner teleports is put back; walking is fine
	DuelConfig.Security.MaxSpeed = realMaxSpeed
	local r = many[1].Character.HumanoidRootPart
	E.__STEP(0.2)
	local x0, flags = r.Position.X, Sec.Mover.Flags
	r.CFrame = E.CFrame.new(x0 + 15, r.Position.Y, 0)
	E.__STEP(1 / 30)
	check(math.abs(r.Position.X - x0) < 0.5 and Sec.Mover.Flags == flags + 1, "a teleporting body is put back")
	for _ = 1, 20 do
		r.CFrame = E.CFrame.new(r.Position.X + 0.4, r.Position.Y, 0) -- 12 studs/s, walking
		E.__STEP(1 / 30)
	end
	check(Sec.Mover.Flags == flags + 1 and r.Position.X > x0 + 7, "walking speed is never flagged")
	DuelConfig.Security.MaxSpeed = 1e9
	-- the tutorial reward: only for a tutorial really played (time in it and hits on the dummy)
	local pt = many[8]
	local ProfileM = env.require(sfolder.Profile)
	local t0 = ProfileM.Get(pt).Coins
	send(pt, "TutorialDone")
	check(ProfileM.Get(pt).Coins == t0, "TutorialDone outside the tutorial pays nothing")
	send(pt, "Tutorial", 2)
	E.__STEP(0.3)
	send(pt, "TutorialDone")
	check(ProfileM.Get(pt).Coins == t0, "skipping straight to the end pays nothing")
	local dummyT = MM.Cpu(MM.Of(pt))
	local hits = 0
	for _ = 1, 30 do
		put = put or nil
		local ox = pt:GetAttribute("MatchX")
		pt.Character.HumanoidRootPart.CFrame = E.CFrame.new(ox, DuelConfig.RootHeight(), 0)
		dummyT.HumanoidRootPart.CFrame = E.CFrame.new(ox + 2, DuelConfig.RootHeight(), 0)
		local before = dummyT:GetAttribute("Health")
		send(pt, "Attack", 1)
		E.__STEP(0.6)
		if (dummyT:GetAttribute("Health") or 0) < (before or 0) then
			hits += 1
		end
	end
	E.__STEP(DuelConfig.Security.TutorialMinSeconds)
	send(pt, "TutorialDone")
	check(hits >= DuelConfig.Security.TutorialMinHits and ProfileM.Get(pt).Coins == t0 + DuelConfig.Shop.Rewards.Tutorial, "a tutorial really played pays its reward (" .. hits .. " hits)")
	errors("security")
end

-- NEW SPRITE FORMAT (master plan phase 2.3): 128 px frames, several sheets, flipped by a negative rect, per-frame
-- timing and events, side by side with the old art. A made-up v2 entry (test only) stands in for real art.
do
	local SpriteSet = env.require(RS.Duels.SpriteSet)
	local fake = { Sheets = 2, Head = { X = 50, Y = 8, Size = 28 }, Anims = {} }
	local cell = 0
	for _, name in ipairs(SpriteSet.MustHave) do
		local frames, durs = {}, {}
		for i = 1, 4 do
			table.insert(frames, { cell // 64 + 1, cell % 64 })
			table.insert(durs, 0.1)
			cell += 1
		end
		fake.Anims[name] = { Loop = name == "idleA" or name == "walkA", Frames = frames, Durations = durs, Impact = (name:match("^J") or name == "Launch") and 3 or nil,
			Events = name == "walkA" and { [1] = { "step" }, [3] = { "step" } } or nil }
	end
	SpriteSet.Sheet2.Fighters[3] = fake
	SpriteSet.Reset()
	check(SpriteSet.For(3).V == 1, "new art without uploaded sheets keeps the old art")
	DuelConfig.Art.V2[3] = { Sheets = { 111, 0 } }
	SpriteSet.Reset()
	check(SpriteSet.For(3).V == 1, "...even with only some sheets uploaded")
	DuelConfig.Art.V2[3] = { Sheets = { 111, 222 } }
	SpriteSet.Reset()
	local v2, v1 = SpriteSet.For(3), SpriteSet.For(2)
	check(v2.V == 2 and v1.V == 1 and v2.FrameW == 128 and math.abs(v2.Pixel - DuelConfig.Pixel / 2) < 1e-9, "uploaded: that fighter is on the new art, the others stay on the old (side by side)")
	check(math.abs(v2.FrameH * 0.875 * v2.Pixel - 62 * DuelConfig.Pixel) < 0.6, "a 112 px v2 body is about as tall in studs as the old one")
	local d, n = SpriteSet.Def(v1, "hurt_air")
	check(n == "knockback" and d == v1.Anims.knockback, "fallbacks: an old fighter asked for hurt_air shows knockback")
	d, n = SpriteSet.Def(v2, "idle_lowhp")
	check(n == "idleA", "fallbacks: a missing second-wave animation shows the must-have one")
	local walk = v2.Anims.walkA
	check(SpriteSet.Index(walk, 0.05) == 1 and SpriteSet.Index(walk, 0.25) == 3 and SpriteSet.Index(walk, 0.45) == 1, "per-frame durations; loops wrap")
	check(SpriteSet.Index(v2.Anims.land, 9) == 4, "one-shots hold their last frame")
	local ev = SpriteSet.Events(walk, 0.15, 0.65)
	check(#ev == 3 and ev[1] == "step", "frame events fire once per frame passed (" .. #ev .. ")")
	local mv = DuelConfig.Moves.J1
	local _, a = SpriteSet.MoveFrame(v2, "J1", mv.Startup * 0.5)
	local _, b = SpriteSet.MoveFrame(v2, "J1", mv.Startup + mv.Active * 0.5)
	local _, c = SpriteSet.MoveFrame(v2, "J1", mv.Startup + mv.Active + mv.Recovery * 0.99)
	check(a < 3 and b == 3 and c == 4, "a move's own animation puts its impact frame on the move's Active time (" .. a .. b .. c .. ")")
	local sp = env.require(RS.Duels.Moves).Special(3, 2)
	local d2 = SpriteSet.MoveFrame(v2, sp, 0.01)
	check(d2 == v2.Anims.special2, "a special plays special1 / special2 by its slot")
	local img, off, size = SpriteSet.Rect(v2, v2.Anims.J1, 1, false)
	local _, offL, sizeL = SpriteSet.Rect(v2, v2.Anims.J1, 1, true)
	check(size.X == 128 and sizeL.X == -128 and offL.X == off.X + 128 and img == "rbxassetid://111", "facing left flips with a negative ImageRectSize.X (no mirrored copies)")
	local lastFrame = v2.Anims[SpriteSet.MustHave[#SpriteSet.MustHave]].Frames[4]
	local img2 = SpriteSet.Rect(v2, { Frames = { lastFrame } }, 1, false)
	check(img2 == "rbxassetid://222", "frames past 64 come from the second sheet")
	check(#SpriteSet.Missing(3) == 0 and #SpriteSet.Missing(5) == #SpriteSet.MustHave, "the must-have checklist")
	-- in a match: drawn at half-arena-pixel size on an even camera scale, whole screen pixels
	send(p1, "Train", 3)
	E.__STEP(0.6)
	local r = p1.Character.HumanoidRootPart
	for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1599, 764 }, { 844, 390 } }) do
		E.__VIEWPORT(vp[1], vp[2])
		E.__STEP(0.15)
		local sc = CameraRig.Scale()
		local x, y, sw = spriteRect(r)
		check(sc % 2 == 0 and math.abs(sw - 128 * sc / 2) < 1e-3 and whole(x) and whole(y), vp[1] .. "x" .. vp[2] .. ": new-art pixels are exactly " .. (sc / 2) .. " screen pixel(s), on whole pixels")
	end
	local label = r.Sprite.Frame
	check(label.Image == "rbxassetid://111" and math.abs(label.ImageRectSize.X) == 128, "the sprite shows the new sheet")
	send(p1, "Leave")
	E.__STEP(0.3)
	DuelConfig.Art.V2[3] = nil
	SpriteSet.Sheet2.Fighters[3] = nil
	SpriteSet.Reset()
	-- the REAL new art in this build: every fighter with sheets in DuelSheet2 and uploaded ids switches over
	DuelConfig.Art.V2 = REAL_V2
	SpriteSet.Reset()
	for n, f in pairs(SpriteSet.Sheet2.Fighters) do
		local ids = REAL_V2[n] and REAL_V2[n].Sheets or {}
		check(#ids == f.Sheets, DuelConfig.Roster[n].Name .. ": " .. f.Sheets .. " new-art sheet(s) packed, " .. #ids .. " id(s) in DuelConfig.Art.V2")
		local waiting = table.find(ids, 0) ~= nil
		if waiting then
			-- a re-packed sheet waiting for its upload: the fighter keeps the old art until the new id is in
			check(SpriteSet.For(n).V ~= 2, DuelConfig.Roster[n].Name .. " waits for a sheet upload (id 0) and keeps the old art meanwhile")
		else
			check(SpriteSet.For(n).V == 2 and #SpriteSet.Missing(n) == 0, DuelConfig.Roster[n].Name .. " is on the new art, nothing missing")
			local e = SpriteSet.Sheet2.Fighters[n]
			local want = DuelConfig.Pixel / (SpriteSet.Sheet2.Ratio or 2) * (e.Scale or 1)
			check(e.Scale ~= nil and math.abs(SpriteSet.For(n).Pixel - want) < 1e-9, DuelConfig.Roster[n].Name .. " is drawn at its packed size (x" .. tostring(e.Scale) .. ", as tall as the old art)")
		end
	end
	DuelConfig.Art.V2 = {}
	SpriteSet.Reset()
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.2)
	errors("sprite format v2")
end

-- SCREEN SHAKE setting (master plan 2.2: shake respects reduced motion)
do
	local KitC = env.require(cfolder.UIKit)
	local SettingsM = env.require(sfolder.Settings)
	check(SettingsM.Clean({ ReduceMotion = true }).ReduceMotion == true and SettingsM.Clean({ ReduceMotion = "yes" }).ReduceMotion == nil, "the setting is saved only as a true / false")
	local SS = env.require(cfolder.SettingsScreen)
	SS.Apply({ ReduceMotion = true })
	check(KitC.ReduceMotion == true and SS.Snapshot().ReduceMotion == true, "SCREEN SHAKE OFF applies and is saved")
	local FxC = env.require(cfolder.Fx)
	FxC.Shake(2, 0.5)
	local off = FxC.Step(os.clock(), 1 / 60, {})
	check(off.Magnitude == 0, "no shake when it is off")
	SS.Apply({ ReduceMotion = false })
	errors("shake setting")
end

-- DATA SAFETY (master plan phase 1.2): session-locked saves, a failed load never overwrites, old profiles migrate
do
	local ProfileM = env.require(sfolder.Profile)
	local SafeStoreM = env.require(sfolder.SafeStore)
	SafeStoreM.Config.Backoff = 0.2
	SafeStoreM.Config.LockWait = 0.5
	local store = E.__shared.STORES["DuelProfile_v1"]
	local item = DuelConfig.Shop.Items[1]
	local G = DuelConfig.Progression.Login[1] -- every join on a new day gives the next login gift
	local function v1(coins)
		return { Coins = coins, Wins = 4, Losses = 2, Owned = { [item.Id] = true }, Equipped = { [item.Kind] = item.Id }, TutorialDone = true }
	end
	-- an old (v1) profile loads with nothing lost, saves as v2 and gives its lock back on leave
	store.data["u701"] = v1(321)
	local pa = addPlayer("Old", 701)
	E.__STEP(0.5)
	local d = ProfileM.Get(pa)
	check(ProfileM.Loaded(pa) and d.Coins == 321 + G and d.Wins == 4 and d.Losses == 2 and d.Owned[item.Id] and d.Equipped[item.Kind] == item.Id and d.TutorialDone, "an old profile loads with every field")
	check(type(store.data["u701"]._Lock) == "table", "a loaded profile is session-locked")
	Players.PlayerRemoving:Fire(pa)
	E.__STEP(0.3)
	check(store.data["u701"].SchemaVersion == ProfileM.Version and store.data["u701"].Coins == 321 + G and type(store.data["u701"].Receipts) == "table" and type(store.data["u701"].Prog) == "table" and store.data["u701"].Prog.Xp == 0 and store.data["u701"]._Lock == nil, "on leave: saved as the current schema (" .. ProfileM.Version .. "), lock released")
	-- a failed load: the player plays on a blank profile that is never saved; purchases are off
	store.data["u702"] = v1(999)
	store.Fail = 1000
	local pb = addPlayer("Unlucky", 702)
	E.__STEP(5)
	store.Fail = 0
	check(not ProfileM.Loaded(pb) and pb:GetAttribute("DataLoaded") == false, "a failed load is flagged (DATA NOT LOADED)")
	ProfileM.Grant(pb, 5000, "test")
	check(not ProfileM.Buy(pb, DuelConfig.Shop.Items[2].Id), "purchases are off while the data is not loaded")
	Players.PlayerRemoving:Fire(pb)
	E.__STEP(0.3)
	check(store.data["u702"].Coins == 999 and store.data["u702"].SchemaVersion == nil, "the real save is untouched after a failed load")
	-- another live server holds the record: we wait, then give up without writing; a stale lock is taken over
	store.data["u703"] = v1(50)
	store.data["u703"]._Lock = { Job = "other-server", At = 1700000000 + 999999 }
	local pc = addPlayer("Busy", 703)
	E.__STEP(6)
	check(not ProfileM.Loaded(pc) and store.data["u703"]._Lock.Job == "other-server", "a record locked by a live server is left alone")
	Players.PlayerRemoving:Fire(pc)
	E.__STEP(0.3)
	store.data["u704"] = v1(60)
	store.data["u704"]._Lock = { Job = "dead-server", At = 1700000000 - 10000 }
	local pd = addPlayer("Rescued", 704)
	E.__STEP(0.5)
	check(ProfileM.Loaded(pd) and ProfileM.Get(pd).Coins == 60 + G, "a stale lock (crashed server) is taken over")
	-- grants are logged; shutdown saves everyone
	ProfileM.Grant(pd, 40, "test:grant")
	local log = ProfileM.Get(pd).Log
	check(log[#log].R == "test:grant" and log[#log].N == 40, "every grant is logged with its reason")
	for _, fn in ipairs(E.__shared.CLOSE) do
		E.task.spawn(fn)
	end
	E.__STEP(1)
	check(store.data["u704"].Coins == 100 + G and store.data["u704"]._Lock == nil, "server shutdown saves and releases every profile")
	-- reward farming: an instant match pays nothing; the same real opponent pays less after a few matches
	local before = ProfileM.Get(pd).Coins
	ProfileM.Reward(pd, "Win", nil, { Seconds = 3 })
	check(ProfileM.Get(pd).Coins == before and ProfileM.Get(pd).Wins == 5, "an instant win pays no coins (still counted)")
	local paid = {}
	for i = 1, 6 do
		paid[i] = ProfileM.Reward(pd, "Win", nil, { Seconds = 90, Opponent = 9999 })
	end
	check(paid[1] == paid[3] and paid[4] < paid[3] and paid[6] < paid[4] and paid[6] > 0, "the same opponent again and again pays less (" .. table.concat(paid, ",") .. ")")
	Players.PlayerRemoving:Fire(pd)
	E.__STEP(0.3)
	errors("data safety")
end

-- STAGES (master plan phases 4 and 5): maps are data, each match carries its map, the client draws it,
-- and VS CPU / TRAINING go through a stage pick
do
	local MapsS = env.require(RS.Duels.Maps)
	local AVk = env.require(cfolder.ArenaView)
	local list = MapsS.List()
	check(#list == 8 and list[1].Id == "LanternShrine", "eight fight stages, Lantern Shrine first (" .. #list .. ")")
	check(#MapsS.List({ Training = true }) == 9 and MapsS.Get("PracticeHall").Training, "the practice hall is listed only for training")
	local ids, everyHome = {}, true
	for _, m in ipairs(MapsS.List({ Training = true })) do
		local ok = type(m.Name) == "string" and m.Art and #m.Art.Sky == 4 and #m.Palette.Sky >= 2 and #m.Palette.Floor == 3
			and m.Duel.HalfWidth == DuelConfig.Arena.HalfWidth and m.Duel.FloorY == DuelConfig.Arena.FloorY
			and m.Duel.Spawns[1] == DuelConfig.Arena.Spawns[1] and m.Duel.Spawns[2] == DuelConfig.Arena.Spawns[2]
		check(ok, m.Id .. ": complete data, and the fight geometry every stage shares")
		check(type(m.Art.Atlas) == "number" and m.Art.Atlas >= 0 and m.Art.Atlas % 1 == 0, m.Id .. ": its atlas is an uploaded image id, or 0 until uploaded")
		check(not ids[m.Name], m.Id .. ": its own name")
		ids[m.Name] = true
		for _, e in ipairs(m.Effects) do
			check(AVk.EffectKinds[e.Kind] == true, m.Id .. ": effect " .. tostring(e.Kind) .. " is one the view knows")
		end
	end
	for _, f in ipairs(DuelConfig.Roster) do
		everyHome = everyHome and MapsS.Valid(MapsS.HomeOf(f.Name))
	end
	check(everyHome and MapsS.HomeOf("BRAKKA") == "GreatForge", "every fighter has a home stage")
	check(MapsS.Get("Nope").Id == MapsS.Default and not MapsS.Valid(5), "an unknown id falls back to the default")

	-- the server: VS CPU on the stage you picked; a bad id or the practice hall gets a fight stage instead
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "NeonRooftops")
	check(mfolder(p1):GetAttribute("MapId") == "NeonRooftops", "VS CPU starts on the picked stage")
	E.__STEP(0.6)
	E.__STEP(0.3)
	local cview = E.workspace:FindFirstChild("ArenaView")
	check(cview and cview:GetAttribute("MapId") == "NeonRooftops", "the client redraws the arena for its match's stage")
	do -- a stage with no atlas yet is drawn from its stand-in shapes
		local AV0 = env.require(cfolder.ArenaView)
		local art = MapsS.Get("NeonRooftops").Art
		local saved = art.Atlas
		art.Atlas = 0
		AV0.Build("NeonRooftops")
		local v0 = E.workspace:FindFirstChild("ArenaView")
		check(v0 and v0.Middle.Canvas:FindFirstChild("Frame") ~= nil, "a stage with no atlas yet is drawn from its palette")
		art.Atlas = saved
		AV0.Build("NeonRooftops")
	end
	do -- every stage with its atlas in place: the pinned effects (banners, train, signs, lava...) build and move
		local AV = env.require(cfolder.ArenaView)
		local allOk = true
		for _, m in ipairs(MapsS.List({ Training = true })) do
			local saved = m.Art.Atlas
			if saved == 0 then
				m.Art.Atlas = 1
			end
			local ok, err = pcall(AV.Build, m.Id)
			E.__STEP(0.3)
			local v = E.workspace:FindFirstChild("ArenaView")
			local n = 0
			for _, d in ipairs(v and v.Middle.Canvas:GetDescendants() or {}) do
				n += d:IsA("Frame") and 1 or 0
			end
			if not ok or (m.Id ~= "LanternShrine" and n < 3) then
				allOk = false
				print("stage effects:", m.Id, err, n)
			end
			m.Art.Atlas = saved
		end
		AV.Build("NeonRooftops")
		check(allOk, "every stage builds with its art and its animated effects")
		errors("stage effects")
	end
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "PracticeHall")
	local got = mfolder(p1):GetAttribute("MapId")
	check(MapsS.Valid(got) and not MapsS.Get(got).Training, "VS CPU cannot be sent to the practice hall (got " .. tostring(got) .. ")")
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, { "bad" })
	check(MapsS.Valid(mfolder(p1):GetAttribute("MapId")), "a bad map argument: a valid stage anyway")
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "Random")
	check(MapsS.Valid(mfolder(p1):GetAttribute("MapId")) and not MapsS.Get(mfolder(p1):GetAttribute("MapId")).Training, "RANDOM: a fight stage")
	E.__STEP(0.6)
	send(p1, "Train", 2, 5, "Hard")
	check(mfolder(p1):GetAttribute("MapId") == "PracticeHall", "training with no stage: the practice hall")
	E.__STEP(0.6)
	send(p1, "Train", 2, 5, "Hard", "OldWood")
	check(mfolder(p1):GetAttribute("MapId") == "OldWood", "training on a picked stage")
	E.__STEP(0.6)
	send(p1, "Arcade", 1)
	local inst = MM.Of(p1)
	local opp = MM.Cpu(inst):GetAttribute("FighterId")
	check(mfolder(p1):GetAttribute("MapId") == MapsS.HomeOf(DuelConfig.Roster[opp].Name), "arcade: each rival on their home stage")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)

	-- the client: after the opponent pick, the stage pick; confirming starts the match there
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Main")
	E.__STEP(1)
	MenuC.Chosen = 2
	MenuC.Picked(6, "cpuvs")
	E.__STEP(1)
	local ms = MenuC.Screens.MapSelect
	check(MenuC.Current == "MapSelect" and ms.Intent == "cpuvs" and #ms.Entries == 9, "after the opponent: CHOOSE A STAGE (8 stages + RANDOM)")
	check(ms.Entries[#ms.Entries].Id == "Random", "RANDOM is offered")
	local mgui = p1.PlayerGui.DuelMenu.MapSelect.Stage.Box
	check(mgui.Preview.ArtNote.Text:find("ART IN PROGRESS", 1, true) ~= nil or ms.Entries[ms.Cursor].Id == "LanternShrine", "a stage without art says so")
check(mgui.Grid:FindFirstChild("AtlasSky", true) ~= nil, "a stage with an atlas but no thumbnail previews its atlas")
	ms:OnKey(E.Enum.KeyCode.Right)
	local pickId = ms.Entries[ms.Cursor].Id
	check(mgui.Preview.MapName.Text == MapsS.Get(pickId).Name, "the preview follows the cursor")
	ms:OnKey(E.Enum.KeyCode.Return)
	E.__STEP(1)
	check(mfolder(p1):GetAttribute("MapId") == pickId and MM.Cpu(MM.Of(p1)):GetAttribute("FighterId") == 6 and MenuC.LastMap == pickId, "confirming starts VS CPU on that stage against the picked opponent")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	MenuC.Go("Main")
	E.__STEP(1)
	MenuC.Picked(6, "trainvs")
	E.__STEP(1)
	check(MenuC.Current == "MapSelect" and ms.Entries[1].Id == "PracticeHall" and #ms.Entries == 10, "TRAINING offers the practice hall first")
	ms:OnKey(E.Enum.KeyCode.Escape)
	E.__STEP(1)
	check(MenuC.Current == "Select" and MenuC.Screens.Select.Intent == "trainvs", "BACK returns to the opponent pick")
	MenuC.Go("Main")
	E.__STEP(1)
	errors("stages")
end

-- STANCES (master plan 3.3): two stances per fighter, switched on the server, small equal trades
do
	local S = DuelConfig.Stances
	local CombatS = env.require(sfolder.Combat)
	-- data: every fighter has both stances; every B change is within 8 % and its upsides equal its costs
	for i, r in ipairs(DuelConfig.Roster) do
		local f = S.Fighters[r.Name]
		local ok, up, down = f ~= nil and type(f.A) == "string" and type(f.B) == "string" and (f.Special == 1 or f.Special == 2), 0, 0
		for k, v in pairs(f and f.Mods or {}) do
			if k == "Armor" then
				up += S.Armor
			else
				local dir = DuelConfig.StanceGood[k]
				ok = ok and dir ~= nil and math.abs(v - 1) <= S.MaxShift + 1e-9
				local d = (v - 1) * (dir or 0)
				if d > 0 then
					up += d
				else
					down -= d
				end
			end
		end
		check(ok and up > 0 and math.abs(up - down) < 1e-6, r.Name .. ": stances " .. tostring(f and f.A) .. " / " .. tostring(f and f.B) .. ", trade +" .. up .. " / -" .. down)
		check(DuelConfig.StanceMod(i, "A", "Power") == 1 and DuelConfig.StanceMod(i, "A", "Speed") == 1, r.Name .. ": stance A changes nothing")
	end
	check(DuelConfig.Controls.Keys.Stance == "Q" and DuelConfig.Controls.Pad.Stance == "ButtonL3", "Stance is a rebindable action (Q / L3)")

	-- the server owns the switch
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = 1e9
	local KAGE, VOLT = 16, 2
	send(p1, "Train", KAGE, VOLT, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local function at(r, x)
		r.CFrame = E.CFrame.new(ox + x, DuelConfig.RootHeight(), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	at(rme, -2)
	at(rdu, 0.5)
	E.__STEP(0.2)
	check(me:GetAttribute("Stance") == "A" and dummy:GetAttribute("Stance") == "A", "everyone starts in stance A")
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "B" and me:GetAttribute("Action") == "stance" and me:GetAttribute("StanceAt") ~= nil, "Stance switches to B (the switch is an action of its own)")
	check(CombatS.Mod(me, "Power") == 0.92 and CombatS.Mod(me, "Speed") == 1.08, "KAGE's SHADOW: faster, hits a little softer")
	E.__STEP(0.3)
	check((me:GetAttribute("Action") or "") == "", "the switch takes " .. S.SwitchTime .. " s")
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "B", "a second switch inside the cooldown is refused")
	E.__STEP(S.Cooldown)
	rme.CFrame = E.CFrame.new(ox - 2, DuelConfig.RootHeight() + 5, 0)
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "B", "no switching in the air")
	at(rme, -2)
	E.__STEP(0.1)
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "A", "back to A")
	-- a J1 that hit can be cut short by a switch; one that missed cannot
	E.__STEP(S.Cooldown + 0.1)
	at(rme, -2)
	at(rdu, 0.5)
	send(p1, "Attack", 1)
	E.__STEP(0.1)
	check(dummy:GetAttribute("HitAt") ~= nil and me:GetAttribute("Move") == "J1", "J1 lands")
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "B" and me:GetAttribute("Action") == "stance", "a J1 that hit is cut short by the switch")
	E.__STEP(S.Cooldown + 1)
	at(rdu, 12)
	at(rme, -2)
	send(p1, "Attack", 1)
	send(p1, "Stance")
	check(me:GetAttribute("Stance") == "B" and me:GetAttribute("Move") == "J1", "a J1 that missed cannot be cancelled into a switch")
	E.__STEP(1)
	-- damage: VOLT's OVERLOAD takes 8 % more (a 9-damage launcher does 10)
	send(p1, "Stance") -- back to A for an even attacker
	E.__STEP(S.Cooldown + 2.5)
	local function launchDamage()
		at(rme, -2)
		at(rdu, 0.5)
		E.__STEP(0.05)
		send(p1, "Heavy", 1)
		E.__STEP(0.3)
		local d = dummy:GetAttribute("LastDamage")
		E.__STEP(2.5)
		return d
	end
	check(me:GetAttribute("Stance") == "A", "attacker in stance A")
	local plain = launchDamage()
	dummy:SetAttribute("Stance", "B")
	local over = launchDamage()
	check(plain == DuelConfig.Moves.Launch.Damage and over == plain + 1, "a stance that takes more damage takes it (" .. tostring(plain) .. " -> " .. tostring(over) .. ")")
	dummy:SetAttribute("Stance", "A")
	-- the HUD shows the stance by the name, and the switch key works from the client
	local hud = p1.PlayerGui:FindFirstChild("DuelHud")
	local badge = hud and hud:FindFirstChild("Stance1", true)
	E.__STEP(0.1)
	check(badge and badge.Text == "[A] TWIN GUARD", "the HUD names the stance (" .. tostring(badge and badge.Text) .. ")")
	local InputC = env.require(cfolder.Input)
	local hum = me:FindFirstChildOfClass("Humanoid")
	local floorWas = hum.FloorMaterial
	hum.FloorMaterial = E.Enum.Material.Plastic -- the mock never lands bodies on their own
	InputC.Press("Stance")
	E.__STEP(0.1)
	InputC.Release("Stance")
	E.__STEP(0.1)
	hum.FloorMaterial = floorWas
	check(me:GetAttribute("Stance") == "B" and badge.Text == "[B] SHADOW", "pressing Stance switches, and the HUD follows")
	-- the CPU switches now and then on Hard, from a distance
	DuelConfig.Stances.CpuEvery = realCpuEvery
	send(p1, "PartnerMode", "fight")
	send(p1, "PartnerLevel", "Hard")
	local switched = false
	for _ = 1, 600 do
		at(rme, -15)
		at(rdu, 15)
		E.__STEP(1 / 30)
		if dummy:GetAttribute("StanceAt") then
			switched = true
			break
		end
	end
	check(switched, "the CPU uses stances on Hard")
	DuelConfig.Stances.CpuEvery = {}
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("stances")
end

-- DEFENCE (master plan 3.4): guard meter, parry, throw (and its escape), burst, getting up
do
	local CB = DuelConfig.Combat
	local CombatS = env.require(sfolder.Combat)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = 1e9
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function place()
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
	end
	local function calm()
		E.__STEP(1.5)
		place()
		E.__STEP(0.05)
	end
	local InputC = env.require(cfolder.Input)
	local hum = me:FindFirstChildOfClass("Humanoid")
	local floorWas = hum.FloorMaterial
	hum.FloorMaterial = E.Enum.Material.Plastic -- the mock never lands bodies: the client's guard needs the ground
	calm()
	check(me:GetAttribute("Guard") == CB.Guard.Max and dummy:GetAttribute("BurstUsed") == false, "everyone starts with a full guard and a burst")
	-- GUARD: a blocked hit wears it down
	CombatS.Block(dummy, true)
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	local hitCost = DuelConfig.Moves.J1.Damage * CB.Guard.PerDamage
	local g1 = dummy:GetAttribute("Guard") or 0
	check(dummy:GetAttribute("BlockedAt") ~= nil and g1 <= CB.Guard.Max - hitCost + 0.5 and g1 >= CB.Guard.Max - hitCost - CB.Guard.PerSecond * 0.3 - 1, "a blocked hit costs guard (" .. tostring(dummy:GetAttribute("Guard")) .. ")")
	check(dummy:GetAttribute("ParryAt") == nil, "the CPU parries only when it means to")
	-- holding the guard drains it; empty, it breaks
	for _ = 1, 20 do
		E.__STEP(1)
		if dummy:GetAttribute("Action") == "guardbreak" then
			break
		end
	end
	check(dummy:GetAttribute("Action") == "guardbreak" and dummy:GetAttribute("GuardBreakAt") ~= nil and dummy:GetAttribute("Guard") == 0, "a guard held too long breaks")
	check(not CombatS.Block(dummy, true), "no blocking while the guard is broken")
	E.__STEP(CB.Guard.BreakTime + 0.1)
	check((dummy:GetAttribute("Action") or "") == "" and dummy:GetAttribute("Guard") >= CB.Guard.Refill, "back up after " .. CB.Guard.BreakTime .. " s with part of a guard")
	E.__STEP(4)
	check(dummy:GetAttribute("Guard") == CB.Guard.Max, "the guard comes back when not blocking")
	-- PARRY: block just before the hit lands
	calm()
	local hp = me:GetAttribute("Health")
	CombatS.Attack(dummy, -1)
	E.__STEP(0.04)
	InputC.Press("Block")
	E.__STEP(0.15)
	check(me:GetAttribute("ParryAt") ~= nil and me:GetAttribute("Health") == hp and dummy:GetAttribute("Action") == "hurt", "PARRY: no damage and the attacker reels")
	local hud = p1.PlayerGui:FindFirstChild("DuelHud")
	E.__STEP(0.05)
	local call = hud and hud:FindFirstChild("Call1", true)
	check(call and call.Text == "PARRY!", "the HUD calls the parry (" .. tostring(call and call.Text) .. ")")
	InputC.Release("Block")
	-- an early block is a plain block (chip), not a parry
	calm()
	local parries = me:GetAttribute("ParryAt")
	InputC.Press("Block")
	E.__STEP(0.3)
	CombatS.Attack(dummy, -1)
	E.__STEP(0.2)
	check(me:GetAttribute("ParryAt") == parries and me:GetAttribute("BlockedAt") ~= nil, "a block held early just blocks")
	InputC.Release("Block")
	-- a quick tap that parries nothing: a brief opening
	E.__STEP(0.5)
	InputC.Press("Block")
	E.__STEP(0.05)
	InputC.Release("Block")
	E.__STEP(1 / 30)
	local blocked0, hp0 = me:GetAttribute("BlockedAt"), me:GetAttribute("Health")
	InputC.Press("Block")
	E.__STEP(1 / 30)
	CombatS.Attack(dummy, -1)
	E.__STEP(0.12)
	check(me:GetAttribute("BlockedAt") == blocked0 and me:GetAttribute("Health") < hp0, "a whiffed parry tap: no guard for a moment (the next hit gets through)")
	InputC.Release("Block")
	E.__STEP(0.8)
	InputC.Press("Block")
	E.__STEP(0.3)
	local b1 = me:GetAttribute("BlockedAt")
	CombatS.Attack(dummy, -1)
	E.__STEP(0.15)
	check(me:GetAttribute("BlockedAt") ~= b1, "then the guard works again")
	InputC.Release("Block")
	-- THROW: beats a block
	calm()
	CombatS.Block(dummy, true)
	local dhp = dummy:GetAttribute("Health")
	send(p1, "Throw", 1)
	check(me:GetAttribute("Action") == "throw", "THROW starts")
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") == "thrown" and me:GetAttribute("ThrowAt") ~= nil, "a blocking opponent is grabbed")
	E.__STEP(CB.Throw.Tech + 0.05)
	local thrownFor = dhp - dummy:GetAttribute("Health")
	check(thrownFor >= CB.Throw.Damage - 2 and thrownFor <= CB.Throw.Damage + 2 and dummy:GetAttribute("Action") == "hurt", "the throw lands (" .. thrownFor .. " damage)")
	-- getting up: a moment untouchable once the knockdown ends
	E.__STEP(CB.Throw.HitStun + 0.05)
	check(CombatS.Untouchable(dummy), "untouchable right after getting up")
	E.__STEP(CB.GetupInvuln)
	check(not CombatS.Untouchable(dummy), "then hittable again")
	-- a throw loses to an attack
	calm()
	CombatS.Attack(dummy, -1)
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") ~= "thrown", "an attacking opponent is not grabbed")
	-- the escape: press Throw within Tech
	calm()
	dhp = dummy:GetAttribute("Health")
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") == "thrown", "grabbed")
	check(CombatS.Throw(dummy, -1) and dummy:GetAttribute("TechAt") ~= nil, "ESCAPED within " .. CB.Throw.Tech .. " s")
	E.__STEP(CB.Throw.Tech + 0.1)
	check(dummy:GetAttribute("Health") == dhp, "an escaped throw does no damage")
	-- a late escape does nothing
	calm()
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + CB.Throw.Tech * 0.6 + 0.03)
	E.__STEP(CB.Throw.Tech * 0.6)
	check(not CombatS.Throw(dummy, -1), "too late to escape")
	-- BURST: while being hit, for meter, throws the attacker off
	calm()
	dummy:SetAttribute("Meter", 10)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	check(dummy:GetAttribute("Action") == "hurt" and not CombatS.Burst(dummy), "no burst without " .. CB.Burst.Meter .. " meter")
	calm()
	check(not CombatS.Burst(dummy), "no burst when not being hit")
	dummy:SetAttribute("Meter", 60)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	local m0 = dummy:GetAttribute("Meter")
	check(CombatS.Burst(dummy) and dummy:GetAttribute("BurstAt") ~= nil and dummy:GetAttribute("Meter") == m0 - CB.Burst.Meter and me:GetAttribute("Action") == "hurt", "BURST: meter spent, the attacker thrown off")
	check(dummy:GetAttribute("BurstUsed") == true and CombatS.Untouchable(dummy), "used (once per match), briefly untouchable")
	-- the client: Light while holding Block is a throw
	calm()
	InputC.Press("Block")
	E.__STEP(0.1)
	InputC.Press("Light")
	E.__STEP(0.05)
	InputC.Release("Light")
	check(me:GetAttribute("Action") == "throw", "LIGHT while holding BLOCK throws")
	InputC.Release("Block")
	E.__STEP(1)
	hum.FloorMaterial = floorWas
	check(DuelConfig.Controls.Keys.Burst and DuelConfig.Controls.Pad.Burst, "Burst is a rebindable action")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("defence")
end

-- AUDIO (master plan 11): volume groups, old settings keep their level, stage tracks, ducking, danger layer,
-- defence sounds
do
	local UISoundC = env.require(cfolder.UISound)
	local SettingsC = env.require(cfolder.SettingsScreen)
	local SettingsS = env.require(sfolder.Settings)
	local DuelMusicC = env.require(cfolder.DuelMusic)
	local FxC = env.require(cfolder.Fx)
	check(UISoundC.Group("Hover") == "Ui" and UISoundC.Group("Fight") == "Voice" and UISoundC.Group("Parry") == "Sfx", "sounds sort into MENU, ANNOUNCER and FIGHT volumes")
	local keepS, keepU, keepV = UISoundC.Volume, UISoundC.Volumes.Ui, UISoundC.Volumes.Voice
	SettingsC.Apply({ Sfx = 0.3 })
	check(UISoundC.Volume == 0.3 and UISoundC.Volumes.Ui == 0.3 and UISoundC.Volumes.Voice == 0.3, "an old settings record (one sound level) keeps that level for every group")
	SettingsC.Apply({ Sfx = 0.3, Ui = 0, Voice = 1 })
	check(UISoundC.Volumes.Ui == 0 and UISoundC.Volumes.Voice == 1, "each group has its own level")
	local clean = SettingsS.Clean({ Sfx = 0.5, Ui = 2, Voice = "x" })
	check(clean.Ui == 1 and clean.Voice == nil, "the server checks the new levels")
	SettingsC.Apply({ Sfx = keepS, Ui = keepU, Voice = keepV })
	local box = p1.PlayerGui.DuelMenu.Settings.Stage.Box.Audio
	check(box:FindFirstChild("Btn_Voice") and box:FindFirstChild("Btn_Ui") and box:FindFirstChild("Btn_Music") and box:FindFirstChild("Btn_Sfx"), "SETTINGS > AUDIO: music, fight, announcer and menu sliders")
	-- pitch varies on hits
	local a, b = FxC.HitPitch(0), FxC.HitPitch(8)
	check(a >= 0.94 and a <= 1.06 and b > 1, "hit sounds vary in pitch and rise with the combo")
	local idsOk = true
	for _, t in ipairs({ DuelConfig.Sfx, DuelConfig.Music }) do
		for _, id in pairs(t) do
			idsOk = idsOk and type(id) == "number" and id >= 0 and id % 1 == 0
		end
	end
	check(idsOk and DuelConfig.Sfx.Parry ~= nil and DuelConfig.Music.Danger ~= nil, "every sound key holds an uploaded id, or 0 (silent) until uploaded")
	-- music: a stage with its own track plays it; ultimates duck; low health brings the heartbeat
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "MountainPass")
	send(p1, "PartnerMode", "stand")
	E.__STEP(1)
	local MapsM = env.require(RS.Duels.Maps)
	check(DuelMusicC.Want("Game") == "Battle", "a stage without its own track plays BATTLE")
	MapsM.Get("MountainPass").Music = 12345
	check(DuelMusicC.Want("Game") == "Map:MountainPass", "a stage with its own track plays it")
	MapsM.Get("MountainPass").Music = 0
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	dummy:SetAttribute("Action", "attack")
	dummy:SetAttribute("Move", "Ult")
	DuelMusicC.Step("Game", 0.1)
	check(DuelMusicC.Ducked, "the music dips while an ultimate plays")
	dummy:SetAttribute("Action", "")
	dummy:SetAttribute("Move", "")
	me:SetAttribute("Health", 10)
	DuelMusicC.Step("Game", 0.1)
	check(DuelMusicC.Danger and not DuelMusicC.Ducked, "low health: the heartbeat layer")
	me:SetAttribute("Health", 100)
	DuelMusicC.Step("Game", 0.1)
	check(not DuelMusicC.Danger, "healthy again: no heartbeat")
	-- defence moments play their sound
	dummy:SetAttribute("ParryAt", DuelConfig.Now())
	E.__STEP(0.1)
	check(UISoundC.Last == "Parry", "a parry plays its sound (" .. tostring(UISoundC.Last) .. ")")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("audio")
end

-- TRAINING TOOLS (master plan 3.6): partner guard settings, infinite meter, input history, frame data, hitboxes
do
	local FD = env.require(RS.Duels.FrameData)
	local TP = env.require(cfolder.TrainingPanel)
	local InputC = env.require(cfolder.Input)
	local Spar = env.require(sfolder.Sparring)
	local j1 = FD.Of("J1")
	check(j1 and j1.Startup == 5 and j1.Active == 4 and j1.Recovery == 10 and j1.Total == 19, "J1 frame data comes from the move numbers (5 / 4 / 10)")
	check(j1.OnHit == 11 and j1.OnBlock == -3, "J1 advantage: +11 on hit, -3 on block (" .. tostring(j1.OnHit) .. " / " .. tostring(j1.OnBlock) .. ")")
	check(FD.Of("Ult").Damage == 4 * 6 + 12 and FD.Of("Wave").Projectile, "multi-hit damage adds up; projectiles are marked")
	check(FD.Of("Nope") == nil and FD.Text("Nope") == "" and FD.Sign(3) == "+3" and FD.Sign(-2) == "-2", "unknown moves show nothing; signs read +3 / -2")
	for name in pairs(DuelConfig.Moves) do
		local d = FD.Of(name)
		check(d.Startup >= 1 and d.Active >= 1 and d.Recovery >= 1 and string.find(FD.Text(name), "STARTUP"), name .. ": readable frame data")
	end
	-- the partner's guard settings
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	for _, mode in ipairs(DuelConfig.Ai.Modes) do
		send(p1, "PartnerMode", mode)
		check(dummy:GetAttribute("CpuMode") == mode and DuelConfig.Ai.ModeNames[mode] ~= nil, "CPU mode " .. mode .. " is accepted and named")
	end
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function calm()
		E.__STEP(1.5)
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
		E.__STEP(0.05)
	end
	-- BLOCK AFTER HIT: the first hit lands, then the guard goes up for the rest of the string
	send(p1, "PartnerMode", "guardafter")
	calm()
	local hitWas = dummy:GetAttribute("HitAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("HitAt") or 0) > hitWas, "BLOCK AFTER HIT: the first hit gets through")
	E.__STEP(0.5)
	check(dummy:GetAttribute("Action") == "block", "BLOCK AFTER HIT: then it guards (" .. tostring(dummy:GetAttribute("Action")) .. ")")
	E.__STEP(1.5)
	check((dummy:GetAttribute("Action") or "") == "", "BLOCK AFTER HIT: it lets go once you stop")
	-- BLOCK RANDOM: decided per attack (forced here to always, then never)
	send(p1, "PartnerMode", "guardrandom")
	local keep = Spar.RandomGuard
	Spar.RandomGuard = 1
	calm()
	local blockedWas = dummy:GetAttribute("BlockedAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("BlockedAt") or 0) > blockedWas, "BLOCK RANDOM: a roll to block blocks the attack")
	Spar.RandomGuard = 0
	calm()
	E.__STEP(1)
	hitWas = dummy:GetAttribute("HitAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("HitAt") or 0) > hitWas, "BLOCK RANDOM: a roll not to block lets it land")
	Spar.RandomGuard = keep
	send(p1, "PartnerMode", "stand")
	-- INFINITE METER (the server's), only in TRAINING, only with real arguments
	send(p1, "TrainingOption", "InfiniteMeter", "yes")
	send(p1, "TrainingOption", "Health", true)
	check(me:GetAttribute("InfMeter") == nil and me:GetAttribute("Health") ~= true, "bad training options are ignored")
	send(p1, "TrainingOption", "InfiniteMeter", true)
	me:SetAttribute("Meter", 0)
	E.__STEP(0.1)
	check(me:GetAttribute("InfMeter") == true and me:GetAttribute("Meter") == CB.MeterMax, "INFINITE METER keeps the meter full")
	send(p1, "TrainingOption", "InfiniteMeter", false)
	check(me:GetAttribute("InfMeter") == nil, "and turns off")
	-- the read-outs (this machine)
	local hud = p1.PlayerGui:FindFirstChild("DuelHud")
	check(TP.Active(), "TRAINING shows the training read-outs")
	InputC.Press("Light")
	InputC.Release("Light")
	InputC.Press("Dodge")
	InputC.Release("Dodge")
	local h = InputC.History()
	check(h[#h].Action == "Dodge" and h[#h - 1].Action == "Light" and #h <= 12, "presses go into the input history (newest last, at most 12)")
	me:SetAttribute("Move", "J1")
	me:SetAttribute("Action", "attack")
	me:SetAttribute("ActionAt", DuelConfig.Now())
	TP.Step(os.clock())
	local panel = hud.TrainingPanel
	check(panel.Visible and string.find(panel.Inputs.Line1.Text, "DASH") and string.find(panel.Inputs.Line2.Text, "LIGHT"), "INPUTS: newest press on top (" .. panel.Inputs.Line1.Text .. ")")
	check(string.find(panel.Frames.Body.Text, "STARTUP 5") and string.find(panel.Frames.Body.Text, "ON BLOCK %-3"), "FRAME DATA shows the move you used (" .. panel.Frames.Body.Text .. ")")
	dummy:SetAttribute("BlockedAt", DuelConfig.Now() + 0.01)
	TP.Step(os.clock())
	check(panel.Frames.Result.Text == "BLOCKED", "and how it ended: BLOCKED (" .. panel.Frames.Result.Text .. ")")
	-- hitboxes: off by default; on, a box the size of the move's reach while it can still land
	check(TP.Hitboxes == false, "hitboxes start off")
	TP.Hitboxes = true
	TP.Step(os.clock())
	local boxPart
	for _, c in ipairs(E.workspace:GetChildren()) do
		if c.Name == "Hitbox" and c.Transparency < 1 then
			boxPart = c
		end
	end
	local reach = DuelConfig.Moves.J1.Reach * DuelConfig.StanceMod(me:GetAttribute("FighterId"), me:GetAttribute("Stance"), "Reach")
	check(boxPart and math.abs(boxPart.Size.X - (reach + 0.6)) < 1e-6 and math.abs(boxPart.Size.Y - DuelConfig.Moves.J1.Height * 2) < 1e-6, "HITBOXES: the server's reach box over the swing")
	me:SetAttribute("Action", "")
	me:SetAttribute("Move", "")
	TP.Step(os.clock())
	check(boxPart and boxPart.Transparency == 1, "the box goes when the swing ends")
	TP.Hitboxes = false
	-- the pause menu fits the training rows
	Menu.LayoutPause(true)
	local box = hud.PauseMenu.Box
	local last = 0
	for _, n in ipairs({ "Btn_CPUMODE", "Btn_INFINITEMETER", "Btn_TRAININGDATA", "Btn_HITBOXES", "Btn_QUITTOMENU" }) do
		local b = box:FindFirstChild(n)
		check(b and b.Visible, "TRAINING pause menu: " .. n)
		last = math.max(last, b and b.Position.Y.Scale or 0)
	end
	check(last < 0.98, "every row fits in the box (" .. last .. ")")
	click(box.Btn_INFINITEMETER)
	check(me:GetAttribute("InfMeter") == true and string.find(box.Btn_INFINITEMETER.Label.Text, "ON"), "INFINITE METER from the pause menu")
	click(box.Btn_INFINITEMETER)
	click(box.Btn_TRAININGDATA)
	TP.Step(os.clock())
	check(not panel.Visible, "TRAINING DATA: OFF hides the read-outs")
	click(box.Btn_TRAININGDATA)
	Menu.LayoutPause(false)
	check(not box.Btn_INFINITEMETER.Visible, "outside TRAINING those rows hide")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("training tools")
end

-- FEEL (master plan 3.5): hit-stop by kind of hit; COUNTER, PUNISH and FIRST HIT callouts
do
	local CombatS = env.require(sfolder.Combat)
	local HS = CB.HitStops
	local MV = DuelConfig.Moves
	check(CombatS.HitStopOf(MV.J1) == HS.Light and CombatS.HitStopOf(MV.Launch) == HS.Heavy and CombatS.HitStopOf(MV.Dash) == HS.Special, "hit-stop: light < special < heavy")
	check(CombatS.HitStopOf(MV.Wave) == HS.Shot and CombatS.HitStopOf(MV.J3) == HS.Final and CombatS.HitStopOf({ Throw = true }) == HS.Throw and CombatS.HitStopOf({ Ultimate = true }) == HS.UltFinal, "shots, finishers, throws and the ultimate's last blow each have their own")
	check(HS.Light < HS.Heavy and HS.Heavy < HS.UltFinal and HS.UltFinal < HS.Ko, "the bigger the blow, the longer the stop")
	-- FRAME DATA AUDIT: every chain and cancel is a TRUE combo (the next blow lands before the stun from the
	-- last one ends), even pressed 0.15 s late and in the slowest stance; light hits are only a little unsafe
	-- on block, never so much that a blocked jab loses to everything
	local slow = 1 + DuelConfig.Stances.MaxShift
	local function stunEnd(m)
		return m.Startup + m.HitStun + CombatS.HitStopOf(m)
	end
	for _, pair in ipairs({ { "J1", "J2" }, { "J2", "J3" }, { "J1", "Launch" }, { "J2", "Launch" }, { "J2", "Dash" }, { "J2", "Wave" }, { "J2", "Rise" }, { "Air", "Air2" }, { "Air", "Spike" }, { "Air2", "Spike" } }) do
		local a, b = MV[pair[1]], MV[pair[2]]
		local earliest = (a.Startup + a.Active - 0.02) * slow
		local lands = earliest + 0.15 + b.Startup * slow + (b.Shot and 3 / b.Shot.Speed or 0)
		check(lands < stunEnd(a), "true combo: " .. pair[1] .. " into " .. pair[2] .. string.format(" (%.2f s spare)", stunEnd(a) - lands))
	end
	for _, n in ipairs({ "J1", "J2" }) do
		local m = MV[n]
		local adv = (m.Startup + CB.Block.Stun) - DuelConfig.MoveTime(m) * slow
		check(adv > -0.12, n .. " on block: at most a little unsafe" .. string.format(" (%.2f s)", adv))
	end
	-- the super flash plus what is left of the wind-up still beats the stun of a J2 it cancels from
	check(CB.UltFreeze < MV.Ult.Startup and MV.Ult.Startup - CB.UltFreeze <= CB.Dodge.Invuln, "the flash leaves a dodge-sized window before the ultimate lands")
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function fresh()
		E.__STEP(1.5)
		CombatS.Setup(me, true)
		CombatS.Setup(dummy, true)
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
		E.__STEP(0.05)
	end
	local hudF = p1.PlayerGui:FindFirstChild("DuelHud")
	local CombatHudC = env.require(cfolder.CombatHud)
	local function call()
		CombatHudC.Step(os.clock(), 1 / 60)
		return hudF.Top["Call" .. (me:GetAttribute("Slot") or 1)].Text
	end
	-- FIRST HIT, then never again that round
	fresh()
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	local first = me:GetAttribute("FirstHitAt")
	check(first ~= nil and me:GetAttribute("HitStop") == HS.Light and dummy:GetAttribute("HitStop") == HS.Light, "the round's first clean hit is marked; a light hit stops " .. HS.Light .. " s")
	check(call() == "FIRST HIT!", "FIRST HIT! on the HUD (" .. call() .. ")")
	E.__STEP(0.6)
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check(me:GetAttribute("FirstHitAt") == first, "only the first hit of the round")
	-- COUNTER: hit them while they wind up a heavy (and that beats FIRST HIT when both happen at once)
	fresh()
	local stunWas
	local heavyOk = CombatS.Heavy(dummy, -1)
	local dAct, dMove = dummy:GetAttribute("Action"), dummy:GetAttribute("Move")
	E.__STEP(0.02)
	send(p1, "Attack", 1)
	E.__STEP(0.11)
	check(me:GetAttribute("CounterAt") ~= nil and me:GetAttribute("PunishAt") == nil, "a hit during their wind-up is a COUNTER (" .. tostring(heavyOk) .. " " .. tostring(dAct) .. " " .. tostring(dMove) .. " hit " .. tostring(dummy:GetAttribute("HitAt")) .. ")")
	check(math.abs((me:GetAttribute("HitStop") or 0) - (HS.Light + CB.Counter.Stop)) < 1e-6, "a counter stops a little longer")
	check(call() == "COUNTER!", "COUNTER! wins over FIRST HIT! (" .. call() .. ")")
	-- the counter's stagger is longer: still reeling after a normal J1 hitstun would have ended
	-- step until a plain J1's stagger would be over: a counter's is still going
	while DuelConfig.Now() - (dummy:GetAttribute("HitAt") or 0) < MV.J1.HitStun + 0.04 do
		E.__STEP(1 / 60)
	end
	check(dummy:GetAttribute("Action") == "hurt", "and staggers them longer (" .. tostring(dummy:GetAttribute("Action")) .. ")")
	-- PUNISH: hit them in their follow-through (here, a swing the wrong way)
	fresh()
	CombatS.Attack(dummy, 1)
	E.__STEP(MV.J1.Startup + MV.J1.Active + 0.01)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	check(me:GetAttribute("PunishAt") ~= nil, "a hit in their follow-through is a PUNISH")
	-- a blocked hit is none of these
	fresh()
	CombatS.Block(dummy, true)
	E.__STEP(0.05)
	first = me:GetAttribute("FirstHitAt")
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check(dummy:GetAttribute("BlockedAt") ~= nil and me:GetAttribute("FirstHitAt") == first, "a blocked hit is not the first hit")
	CombatS.Block(dummy, false)
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("feel")
end

-- ACCESSIBILITY (master plan 11): reduce flashes, block toggle, large text, colour-safe P1 / P2 tags,
-- one-handed keys; all saved with the settings
do
	local SettingsC = env.require(cfolder.SettingsScreen)
	local SettingsS = env.require(sfolder.Settings)
	local KitC = env.require(cfolder.UIKit)
	local InputC = env.require(cfolder.Input)
	local clean = SettingsS.Clean({ ReduceFlash = true, BlockToggle = "yes", LargeText = false, SafeColors = 1 })
	check(clean.ReduceFlash == true and clean.LargeText == false and clean.BlockToggle == nil and clean.SafeColors == nil, "the server keeps the access switches only as true / false")
	SettingsC.Apply({ Sfx = 0.5 })
	check(not KitC.ReduceFlash and not InputC.BlockToggle and not KitC.LargeText and not KitC.SafeColors, "an older settings record leaves every access switch off")
	SettingsC.Apply({ ReduceFlash = true, BlockToggle = true, LargeText = true, SafeColors = true })
	local snap = SettingsC.Snapshot()
	check(snap.ReduceFlash and snap.BlockToggle and snap.LargeText and snap.SafeColors, "the switches load and are saved again")
	-- flashes
	check(KitC.flash(0) == 0.75 and KitC.flash(0.9) == 0.9, "REDUCE FLASHES: a full-screen flash is never more than a quarter strong")
	-- large text
	local probe = KitC.text(p1.PlayerGui, { Name = "A11yProbe", Text = "x" })
	check(probe:FindFirstChild("A11yText") and probe.A11yText.MinTextSize == KitC.MinText, "LARGE TEXT: labels never shrink below " .. KitC.MinText .. " px")
	SettingsC.Apply({ LargeText = false })
	check(probe:FindFirstChild("A11yText") == nil, "and back off again for labels already on screen")
	probe:Destroy()
	-- block toggle
	InputC.Press("Block")
	InputC.Release("Block")
	check(InputC.BlockHeld(), "BLOCK: TOGGLE keeps the guard up after the key is let go")
	InputC.Press("Block")
	InputC.Release("Block")
	check(not InputC.BlockHeld(), "a second press lowers it")
	InputC.Press("Block")
	InputC.Release("Block")
	InputC.SetEnabled(false)
	InputC.SetEnabled(true)
	check(not InputC.BlockHeld(), "a menu over the fight drops a toggled guard")
	SettingsC.Apply({ BlockToggle = false })
	InputC.Press("Block")
	InputC.Release("Block")
	check(not InputC.BlockHeld(), "BLOCK: HOLD again")
	-- the ACCESS tab
	local box = p1.PlayerGui.DuelMenu.Settings.Stage.Box
	check(box:FindFirstChild("Tab_ACCESS") and box.Access:FindFirstChild("Btn_ReduceFlash") and box.Access:FindFirstChild("Btn_BlockToggle") and box.Access:FindFirstChild("Btn_LargeText") and box.Access:FindFirstChild("Btn_SafeColors"), "SETTINGS > ACCESS lists the switches")
	click(box.Tab_ACCESS)
	check(box.Access.Visible and not box.Audio.Visible, "the ACCESS tab opens")
	local was = KitC.ReduceFlash
	click(box.Access.Btn_ReduceFlash)
	check(KitC.ReduceFlash ~= was and box.Access.Btn_ReduceFlash.Label.Text == (KitC.ReduceFlash and "ON" or "OFF"), "a switch flips and says so")
	click(box.Access.Btn_OneHanded)
	check(InputC.Key("Jump") == "W" and InputC.Key("Light") == "F" and InputC.Key("Block") == "LeftShift" and InputC.Key("Ultimate") == "Three", "ONE-HANDED KEYS: everything under the left hand")
	local seen, dup = {}, false
	for _, a in ipairs(DuelConfig.Controls.Order) do
		dup = dup or seen[InputC.Key(a)] ~= nil
		seen[InputC.Key(a)] = true
	end
	check(not dup, "the one-handed keys never share a key")
	InputC.ResetBinds()
	click(box.Tab_AUDIO)
	-- P1 / P2 tags under the fighters
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local sprite = me.HumanoidRootPart:FindFirstChild("Sprite")
	local tag = sprite and sprite:FindFirstChild("Tag")
	local slot = me:GetAttribute("Slot")
	check(tag and tag.Text == "P" .. slot, "your fighter wears a P" .. tostring(slot) .. " tag (" .. tostring(tag and tag.Text) .. ")")
	local dtag = dummy.HumanoidRootPart:FindFirstChild("Sprite") and dummy.HumanoidRootPart.Sprite:FindFirstChild("Tag")
	check(dtag and dtag.Text == "CPU", "the partner's says CPU")
	check(tag and tag.TextColor3 == DuelConfig.PlayerColors.Safe[slot], "COLOUR-SAFE: the tag takes the colour-safe pair")
	SettingsC.Apply({ SafeColors = false, ReduceFlash = false })
	E.__STEP(0.1)
	check(tag and tag.TextColor3 == DuelConfig.PlayerColors.Standard[slot], "STANDARD colours otherwise")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("accessibility")
end

-- PURCHASES (master plan 10.7): one ProcessReceipt, never twice, never lost; passes with retries
do
	local Purch = env.require(sfolder.Purchases)
	local ProfileM = env.require(sfolder.Profile)
	local MPS = E.game:GetService("MarketplaceService")
	local Dec = E.Enum.ProductPurchaseDecision
	local store = E.__shared.STORES["DuelProfile_v1"]
	local PR = DuelConfig.Products
	check(MPS.ProcessReceipt == Purch.ProcessReceipt, "the game has ONE ProcessReceipt: Duels.Purchases")
	for _, c in ipairs(PR.Coins) do
		check(c.Id == 0, c.Key .. ": no made-up product id (0 until you create it)")
	end
	for _, pass in ipairs(PR.Passes) do
		check(pass.Id == 0 and pass.Price == nil, pass.Key .. ": no made-up pass id and no written price")
	end
	-- (test only) pretend a coin pack and VIP exist
	PR.Coins[1].Id, PR.Passes[1].Id = 1111, 2222
	Purch.Backoff = 0.1
	local buyer = addPlayer("Buyer", 901)
	E.__STEP(0.6)
	check(ProfileM.Loaded(buyer), "buyer's profile loaded")
	local c0 = ProfileM.Get(buyer).Coins
	local function receipt(id, product, uid)
		local out
		E.task.spawn(function()
			out = Purch.ProcessReceipt({ PlayerId = uid or 901, ProductId = product or 1111, PurchaseId = id, CurrencySpent = 1 })
		end)
		E.__STEP(3)
		return out
	end
	check(receipt("r-1") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == c0 + PR.Coins[1].Coins, "a coin pack: granted")
	check(store.data["u901"].Coins == c0 + PR.Coins[1].Coins and store.data["u901"].Receipts["r-1"] ~= nil, "the coins and the receipt id were saved together before saying granted")
	check(receipt("r-1") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == c0 + PR.Coins[1].Coins, "the same receipt again: granted, nothing added twice")
	check(receipt("r-2", 999) == Dec.NotProcessedYet, "an unknown product is kept for later, not granted")
	check(receipt("r-3", 1111, 424242) == Dec.NotProcessedYet, "a buyer who left mid-purchase: not processed yet (granted next visit)")
	store.Fail = 99
	local before = ProfileM.Get(buyer).Coins
	check(receipt("r-4") == Dec.NotProcessedYet and ProfileM.Get(buyer).Coins == before and not ProfileM.Get(buyer).Receipts["r-4"], "a failed save: not processed yet, and the grant is rolled back")
	store.Fail = 0
	check(receipt("r-4") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == before + PR.Coins[1].Coins, "Roblox retries it later: granted once")
	-- a profile that did not load never takes a receipt
	store.Fail = 99
	local broke = addPlayer("NoLoad", 902)
	E.__STEP(15)
	store.Fail = 0
	check(not ProfileM.Loaded(broke) and receipt("r-5", 1111, 902) == Dec.NotProcessedYet, "profile not loaded: the receipt waits")
	Players.PlayerRemoving:Fire(broke)
	-- passes: owned -> perks and items; a failing check keeps what the profile says; a purchase grants at once
	E.__shared.OWNS = { ["901:2222"] = true }
	Purch.CheckPasses(buyer)
	E.__STEP(0.2)
	check(ProfileM.Get(buyer).Vip and buyer:GetAttribute("Vip") and ProfileM.Get(buyer).Owned.TitleVip and ProfileM.Get(buyer).Owned.BannerVip, "VIP owned: perks on, its title and banner granted")
	E.__shared.OWNS = {}
	E.__shared.PASS_FAIL = 99
	E.task.spawn(Purch.CheckPasses, buyer)
	E.__STEP(2)
	E.__shared.PASS_FAIL = 0
	check(ProfileM.Get(buyer).Vip, "the pass check failed every retry: VIP is NOT taken away")
	local w = ProfileM.Reward(buyer, "Win", nil, { Seconds = 90 })
	check(w == math.floor(DuelConfig.Shop.Rewards.Win * DuelConfig.Shop.VipBonus + 0.5), "VIP earns the bonus (" .. w .. ")")
	local fresh = addPlayer("Fresh", 903)
	E.__STEP(0.6)
	check(not ProfileM.Get(fresh).Vip, "no pass: no VIP")
	MPS.PromptGamePassPurchaseFinished:Fire(fresh, 2222, false)
	check(not ProfileM.Get(fresh).Vip, "a cancelled pass purchase changes nothing")
	MPS.PromptGamePassPurchaseFinished:Fire(fresh, 2222, true)
	check(ProfileM.Get(fresh).Vip and fresh:GetAttribute("Vip"), "a finished pass purchase is granted at once")
	-- the shop: tabs appear once a product is set up, with the live price from Roblox
	local ShopC = env.require(cfolder.ShopScreen)
	local tabs = table.concat(ShopC.Tabs(), ",")
	check(tabs:find("Coins", 1, true) and tabs:find("Passes", 1, true), "COINS and PASSES tabs appear when products exist (" .. tabs .. ")")
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Shop")
	E.__STEP(1)
	local shop = p1.PlayerGui.DuelMenu.Shop.Stage.Box
	click(shop.Tab_COINS)
	E.__STEP(0.2)
	check(shop.Card1.Visible and shop.Card1.Big.Text == "+500" and shop.Card1.Btn_ITEM.Label.Text == "R$ 10" and not shop.Card2.Visible, "a coin pack card with the price Roblox gives (mock: 10)")
	click(shop.Card1.Btn_ITEM)
	E.__STEP(0.1)
	click(shop.Tab_BANNER)
	MenuC.Go("Main")
	E.__STEP(1)
	PR.Coins[1].Id, PR.Passes[1].Id = 0, 0
	check(#ShopC.Tabs() == 2, "ids back to 0: hidden again")
	Players.PlayerRemoving:Fire(buyer)
	Players.PlayerRemoving:Fire(fresh)
	E.__STEP(0.5)
	errors("purchases")
end

-- PROGRESSION (master plan phase 9): levels, mastery, missions, login gifts; all in the profile, schema 4
do
	local ProfileM = env.require(sfolder.Profile)
	local Prog = env.require(sfolder.Progress)
	local PG = env.require(RS.Duels.Progression)
	local PC = DuelConfig.Progression
	-- a fixed midday clock: the whole block happens on one UTC day (the mock clock runs for hours)
	local realNow = Prog.Now
	local noon = (PG.Day(realNow()) + 2) * 86400 + 43200
	Prog.Now = function()
		return noon
	end
	-- the curve
	local l1, into1, need1 = PG.LevelOf(0)
	local l2, into2 = PG.LevelOf(PC.LevelBase + 5)
	check(l1 == 1 and into1 == 0 and need1 == PC.LevelBase and l2 == 2 and into2 == 5, "levels: LevelBase XP to level 2")
	check(PG.LevelOf(10 ^ 9) == PC.MaxLevel and PG.MasteryOf(10 ^ 9) == PC.Mastery.Max, "levels and mastery stop at their max")
	check(PG.Week(PG.Day(1700438400)) == PG.Week(PG.Day(1700438400 + 6 * 86400)) and PG.Week(PG.Day(1700438400)) ~= PG.Week(PG.Day(1700438400 + 7 * 86400)), "a week is Monday to Sunday (UTC)")
	-- saved data is checked
	local junk = PG.Clean({ Xp = -4, Mastery = { KAZE = 50, NOBODY = 9 }, Daily = { { Id = "D_Play3", N = 99 }, { Id = "W_Win8", N = 1 }, { Id = "nope" } }, Rerolls = 50, LoginStep = 99 })
	check(junk.Xp == 0 and junk.Mastery.KAZE == 50 and junk.Mastery.NOBODY == nil and #junk.Daily == 1 and junk.Daily[1].N == 3 and junk.Rerolls == PC.Missions.Rerolls and junk.LoginStep == #PC.Login, "saved progression is checked before it is kept")
	-- a new player: three dailies, three weeklies, the first login gift
	local pp = addPlayer("Climber", 1801)
	E.__STEP(0.5)
	local d = ProfileM.Get(pp)
	local g = d.Prog
	check(#g.Daily == PC.Missions.Daily and #g.Weekly == PC.Missions.Weekly and g.Rerolls == PC.Missions.Rerolls, "missions are dealt on join")
	check(g.LoginStep == 1 and d.Coins == DuelConfig.Shop.StartCoins + PC.Login[1], "the first login gift")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	pp = addPlayer("Climber", 1801)
	E.__STEP(0.5)
	check(ProfileM.Get(pp).Prog.LoginStep == 1, "joining again the same day: no second gift")
	d, g = ProfileM.Get(pp), ProfileM.Get(pp).Prog
	-- a match: XP, mastery, missions that count matches
	for i = 1, #g.Daily do
		g.Daily[i] = { Id = ({ "D_Play3", "D_Combo5", "D_Fighters2" })[i], N = 0 }
	end
	local c0 = d.Coins
	local out = Prog.Match(pp, { Won = true, Cpu = "Hard", Fighter = "KAZE", Rate = 1 })
	check(out and out.Xp == PC.Xp.Cpu.Hard and g.Xp >= PC.Xp.Cpu.Hard and g.Mastery.KAZE == PC.Mastery.Win, "a CPU win pays XP and fighter mastery")
	check(g.Daily[1].N == 1 and g.Daily[3].N == 1, "missions count the match and the fighter")
	Prog.Match(pp, { Won = false, Fighter = "KAZE", Rate = 1 })
	check(g.Daily[3].N == 1, "the same fighter twice is still one fighter")
	check(Prog.Match(pp, { Won = true, Fighter = "VOLT", Rate = 0 }) == nil and g.Daily[1].N == 2, "a match too short to pay coins pays no XP and counts for nothing")
	Prog.Match(pp, { Won = false, Fighter = "VOLT", Rate = 1 })
	check(g.Daily[1].N == 3 and g.Daily[3].N == 2, "missions finish")
	check(d.Coins >= c0 + PG.Mission("D_Play3").Coins + PG.Mission("D_Fighters2").Coins, "finished missions pay their coins")
	-- hits: counted in the profile, a 5-hit combo finishes its mission
	Prog.Hit(pp, { Damage = 5 }, 4)
	check(g.Daily[2].N == 0, "a 4-hit combo is not a 5-hit combo")
	Prog.Hit(pp, { Damage = 5 }, 5)
	check(g.Daily[2].N == 1, "a 5-hit combo")
	-- levels pay coins and the milestone titles
	local lv = PG.LevelOf(g.Xp)
	local c1 = d.Coins
	Prog.Tutorial(pp)
	check(g.Xp > 0 and (PG.LevelOf(g.Xp) == lv or d.Coins > c1), "a level up pays coins")
	g.Xp = 0
	local need = 0
	for l = 1, 9 do
		need += PC.LevelBase + (l - 1) * PC.LevelStep
	end
	Prog.Arcade(pp)
	g.Xp = need - 1
	Prog.Tutorial(pp)
	check(PG.LevelOf(g.Xp) >= 10 and d.Owned.TitleLevel10 == true, "level 10 gives its title (not sold for coins)")
	check(not ProfileM.Buy(pp, "TitleLevel10") and DuelConfig.ShopById.TitleLevel10.Price == nil, "progression titles have no price")
	-- reroll: once a day, only an unfinished daily
	local done = g.Daily[1].Id
	send(pp, "Reroll", 1)
	check(g.Daily[1].Id == done and g.Rerolls == 1, "a finished mission cannot be rerolled")
	local old = g.Daily[2].Id
	g.Daily[2].N = 0
	send(pp, "Reroll", 2)
	check(g.Daily[2].Id ~= old and g.Rerolls == 0 and g.Daily[2].N == 0, "REROLL swaps an unfinished daily")
	local now2 = g.Daily[2].Id
	send(pp, "Reroll", 2)
	send(pp, "Reroll", "x")
	send(pp, "Reroll", 99)
	check(g.Daily[2].Id == now2, "no free reroll left: nothing changes")
	-- the next day: new dailies, the next gift; the weekly list stays until Monday
	local weekly = g.Weekly[1].Id
	local today = PG.Day(Prog.Now())
	local tomorrow = (today + 1) * 86400 + 60
	Prog.Now = function()
		return tomorrow
	end
	local c2 = d.Coins
	Prog.Join(pp)
	check(g.LoginStep == 2 and d.Coins == c2 + PC.Login[2] and g.Rerolls == PC.Missions.Rerolls and g.Day == PG.Day(tomorrow), "a new day: the next login gift and fresh dailies")
	check(PG.Week(today + 1) ~= PG.Week(today) or g.Weekly[1].Id == weekly, "weekly missions last the week")
	-- the gift cycle never resets: after the last step it starts again, without a penalty for missed days
	g.LoginStep = #PC.Login
	Prog.Now = function()
		return tomorrow + 9 * 86400
	end
	Prog.Join(pp)
	check(g.LoginStep == 1, "after the last gift the cycle starts again")
	Prog.Now = function()
		return noon
	end
	-- saved with the profile
	local store = E.__shared.STORES["DuelProfile_v1"]
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	check(store.data["u1801"].Prog and store.data["u1801"].Prog.Xp == g.Xp and store.data["u1801"].SchemaVersion == 4, "progression is saved in the profile (schema 4)")
	-- the PROGRESS screen (the local player's own profile, on the real clock)
	Prog.Now = realNow
	local MenuC = env.require(cfolder.Menu)
	local g1 = ProfileM.Get(p1).Prog
	g1.Daily[1] = { Id = "D_Play3", N = 1 }
	g1.Rerolls = 1
	ProfileM.Changed(p1)
	E.__STEP(0.2)
	MenuC.Go("Main")
	E.__STEP(1)
	local mmNav = p1.PlayerGui.DuelMenu.Main.Stage.Nav
	click(mmNav.Opt_Progress)
	E.__STEP(1)
	local pbox = p1.PlayerGui.DuelMenu.Progress.Stage.Box
	local lvl = PG.LevelOf(g1.Xp)
	check(p1.PlayerGui.DuelMenu.Progress.Visible and pbox.Level.Text == "LEVEL " .. lvl, "PROGRESS shows your level")
	local row = pbox.Daily.Mission1
	check(row.Desc.Text == "PLAY 3 MATCHES" and row.Count.Text == "1 / 3" and row.Btn_REROLL.Visible, "a daily mission row: text, count, REROLL")
	check(pbox.Gift1.BackgroundColor3 == DuelConfig.Ui.Gold, "today's login gift is lit")
	click(row.Btn_REROLL)
	E.__STEP(0.3)
	check(g1.Daily[1].Id ~= "D_Play3" and g1.Rerolls == 0 and not row.Btn_REROLL.Visible, "REROLL from the screen")
	local PS = env.require(cfolder.ProgressScreen)
	PS.Event({ Kind = "Level", Level = 3, Coins = 25 })
	PS.Event({ Kind = "Mission", Text = "WIN 2 MATCHES", Coins = 40 })
	E.__STEP(0.1)
	local toastL = p1.PlayerGui.DuelMenu.Toast
	check(toastL.Visible and toastL.Text:find("LEVEL 3", 1, true), "level up toast")
	E.__STEP(2.5)
	check(toastL.Text:find("MISSION DONE", 1, true), "toasts queue: the next one follows")
	pbox.Btn_BACK.Activated:Fire()
	E.__STEP(1)
	check(MenuC.Current == "Main", "BACK leaves PROGRESS")
	errors("progression")
end

-- PROFILE (master plan 9): profile card numbers, achievements (badges only once created), arcade endings
do
	local PG = env.require(RS.Duels.Progression)
	local EndingsM = env.require(RS.Duels.Endings)
	local Prog = env.require(sfolder.Progress)
	local ProfileM = env.require(sfolder.Profile)
	-- data: every fighter has an ending; achievements are sane and wait for their badges
	for _, r in ipairs(DuelConfig.Roster) do
		local e = EndingsM[r.Name]
		check(e and type(e.Title) == "string" and #e.Lines >= 3, r.Name .. ": an arcade ending")
	end
	local nEnd = 0
	for _ in pairs(EndingsM) do
		nEnd += 1
	end
	check(nEnd == #DuelConfig.Roster, "one ending per fighter, no extras")
	local ids, blank = {}, PG.Blank()
	for _, a in ipairs(DuelConfig.Achievements) do
		check(not ids[a.Id] and a.Goal > 0 and a.Badge == 0 and type(PG.AchValue(a.Stat, blank, 0, false)) == "number", a.Id .. ": a known stat, a goal, no made-up badge id")
		ids[a.Id] = true
	end
	-- old records: the new fields start empty, junk is dropped
	local old = PG.Clean({ Xp = 50, Mastery = { KAZE = 10 } })
	check(old.Xp == 50 and old.Stats.BestCombo == 0 and next(old.Stats.Played) == nil and next(old.Endings) == nil and next(old.Ach) == nil, "a record from before the profile card keeps its XP and starts the new fields empty")
	local junk = PG.Clean({ Stats = { Played = { KAZE = 3, NOPE = 9 }, BestCombo = -4, Streak = 2, BestStreak = 1 }, Endings = { KAZE = true, VOLT = "yes", NOPE = true }, Ach = { FirstWin = true, Fake = true } })
	check(junk.Stats.Played.KAZE == 3 and junk.Stats.Played.NOPE == nil and junk.Stats.BestCombo == 0 and junk.Stats.BestStreak == 2, "saved stats are checked (names, ranges, best streak never below the current one)")
	check(junk.Endings.KAZE and not junk.Endings.VOLT and not junk.Endings.NOPE and junk.Ach.FirstWin and not junk.Ach.Fake, "saved endings and achievements are checked")
	-- the server: a fresh player
	local pp = addPlayer("Carder", 1901)
	E.__STEP(0.5)
	local d = ProfileM.Get(pp)
	local g = d.Prog
	check(g.Stats and g.Endings and g.Ach and next(g.Ach) == nil, "a new player starts with an empty card")
	for _ = 1, 5 do
		Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "KAZE", Rate = 1 })
	end
	Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "VOLT", Rate = 1 })
	check(g.Stats.Played.KAZE == 5 and g.Stats.Played.VOLT == 1 and PG.Favourite(g) == "KAZE", "fighters played are counted; the favourite is the most played")
	check(g.Stats.Streak == 6 and g.Stats.BestStreak == 6 and g.Ach.Streak5, "the win streak, and ON A ROLL at 5")
	Prog.Match(pp, { Won = false, Cpu = "Easy", Fighter = "VOLT", Rate = 1 })
	check(g.Stats.Streak == 0 and g.Stats.BestStreak == 6, "a loss ends the streak; the best stays")
	Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "KAZE", Rate = 0 })
	check(g.Stats.Played.KAZE == 5, "a match too short to pay does not count on the card either")
	check(not g.Ach.FirstWin, "FIRST LIGHT waits for a real win on the record")
	d.Wins = 1
	Prog.Achievements(pp)
	check(g.Ach.FirstWin, "and comes with it")
	Prog.Hit(pp, { Damage = 5 }, 10, nil)
	check(g.Stats.BestCombo == 10 and g.Ach.Combo10, "the best combo, and TEN-HIT STRING at 10")
	Prog.Hit(pp, { Damage = 5 }, 4, nil)
	check(g.Stats.BestCombo == 10, "a shorter combo leaves the best alone")
	Prog.Arcade(pp, "KAZE")
	check(g.Endings.KAZE and g.Ach.Arcade1 and not g.Ach.ArcadeAll, "an arcade clear keeps that fighter's ending (FIRST ENDING)")
	Prog.Arcade(pp, "NOPE")
	check(g.Endings.NOPE == nil, "only real fighters' endings")
	check(#Prog.Awarded == 0, "no Roblox badge is asked for while the badge ids are 0")
	DuelConfig.Achievements[1].Badge = 4242 -- (test only) pretend FIRST LIGHT has a badge
	g.Ach.FirstWin = nil
	Prog.Achievements(pp)
	check(#Prog.Awarded == 1 and Prog.Awarded[1][2] == 4242 and Prog.Awarded[1][1] == 1901, "a created badge is awarded with the achievement")
	DuelConfig.Achievements[1].Badge = 0
	-- it saves and loads back
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	pp = addPlayer("Carder", 1901)
	E.__STEP(0.5)
	local g2 = ProfileM.Get(pp).Prog
	check(g2.Stats.BestCombo == 10 and g2.Stats.BestStreak == 6 and g2.Endings.KAZE and g2.Ach.Combo10, "the card, endings and achievements are saved")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	-- the screen (p1)
	local d1 = ProfileM.Get(p1)
	local g1 = d1.Prog
	Prog.Arcade(p1, "VOLT")
	E.__STEP(0.2)
	local ES = env.require(cfolder.EndingScreen)
	local endGui = p1.PlayerGui:FindFirstChild("DuelEnding")
	check(ES.Open == "VOLT" and endGui and endGui.Enabled and endGui.Stage.Title.Text:find("PAID IN FULL", 1, true) and ES.Shown == 1, "the arcade ending plays after the clear, a line at a time")
	ES.Next()
	check(ES.Shown == 2 and endGui.Stage.Line2.Text == EndingsM.VOLT.Lines[2], "a click shows the next line")
	E.__STEP(ES.LineTime + 0.1)
	check(ES.Shown == 3 and endGui.Stage.Btn_CONTINUE.Visible, "the last line brings CONTINUE")
	click(endGui.Stage.Btn_CONTINUE)
	check(ES.Open == nil and not endGui.Enabled, "CONTINUE closes it")
	Menu.Go("Main")
	E.__STEP(1)
	click(p1.PlayerGui.DuelMenu.Main.Stage.Nav.Opt_Profile)
	E.__STEP(1)
	local pbox = p1.PlayerGui.DuelMenu.Profile.Stage.Box
	check(p1.PlayerGui.DuelMenu.Profile.Visible and pbox.Card.Rows.Level.Value.Text == "LEVEL " .. PG.LevelOf(g1.Xp), "PROFILE shows your level")
	check(pbox.Card.Rows.Record.Value.Text == (d1.Wins .. " W  /  " .. d1.Losses .. " L"), "your record (" .. pbox.Card.Rows.Record.Value.Text .. ")")
	check(pbox.Endings.End_VOLT.Label.Text == "VOLT" and pbox.Endings.End_KAZE.Label.Text == (g1.Endings.KAZE and "KAZE" or "???"), "the gallery shows endings you have seen, ??? for the rest")
	check(pbox.Achievements.Arcade1.State.Text == "DONE" and pbox.Achievements.Wins50.State.Text:find("/ 50", 1, true), "achievements: DONE, or how far along")
	click(pbox.Endings.End_VOLT)
	check(ES.Open == "VOLT", "a seen ending plays again from the gallery")
	ES.Close()
	click(pbox.Endings.End_TINK)
	check(ES.Open == nil or g1.Endings.TINK, "an ending not seen yet stays locked")
	pbox.Btn_BACK.Activated:Fire()
	E.__STEP(1)
	check(Menu.Current == "Main", "BACK leaves PROFILE")
	errors("profile")
end

-- ONLINE (master plan 8, part): waiting alone shows the time and offers a CPU after 20 s (labelled CPU);
-- leaderboards of online wins and best online streak (OrderedDataStore, gentle writes, cached reads)
do
	local OW = env.require(cfolder.OnlineWait)
	local LB = env.require(sfolder.Leaderboard)
	local Prog = env.require(sfolder.Progress)
	local ProfileM = env.require(sfolder.Profile)
	local BS = env.require(cfolder.BoardScreen)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	-- waiting alone in an online match
	send(p1, "Pick", 3)
	E.__STEP(0.6)
	local hudW = p1.PlayerGui.DuelHud
	local t0 = E.os.clock() -- (the mock's clock: the one the client's own loop uses)
	OW.Step(t0)
	local wbox = hudW:FindFirstChild("OnlineWait")
	do -- waiting alone you can still move about the stage
		local InputX = env.require(cfolder.Input)
		local hw = p1.Character and p1.Character:FindFirstChildOfClass("Humanoid")
		InputX.Press("Right")
		E.__STEP(0.1)
		local dir = hw and hw.MoveDirection
		InputX.Release("Right")
		E.__STEP(0.05)
		check(dir and dir.X > 0, "alone online: you can walk while you wait")
	end
	local MLc = env.require(cfolder.MatchLink)
	check(wbox and wbox.Visible and wbox.Line.Text:find("LOOKING FOR AN OPPONENT  0:00", 1, true) and not wbox.Btn_FIGHTCPU.Visible, "alone online: LOOKING FOR AN OPPONENT, with CANCEL (" .. tostring(MLc.Get("Kind")) .. " " .. #MLc.Fighters() .. " " .. tostring(MLc.Id()) .. " " .. tostring(wbox and wbox.Line.Text) .. ")")
	OW.Step(t0 + 12)
	check(wbox.Line.Text:find("0:12", 1, true) and not wbox.Btn_FIGHTCPU.Visible, "the time waited counts up")
	OW.Step(t0 + DuelConfig.Online.CpuOfferAfter)
	check(wbox.Btn_FIGHTCPU.Visible, "after " .. DuelConfig.Online.CpuOfferAfter .. " s: FIGHT THE CPU")
	click(wbox.Btn_FIGHTCPU)
	E.__STEP(0.6)
	local inst = MM.Of(p1)
	local cpuBody = MM.Cpu(inst)
	check(inst and inst.Kind == "cpu" and cpuBody and cpuBody:GetAttribute("Cpu") == true and p1:GetAttribute("Fighter") == 3, "it starts a VS CPU match with your fighter")
	OW.Step(E.os.clock())
	check(not wbox.Visible, "and the box goes")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	-- online stats: only matches against a real player count
	local pp = addPlayer("Boarder", 2001)
	E.__STEP(0.5)
	local st = ProfileM.Get(pp).Prog.Stats
	Prog.Match(pp, { Won = true, Cpu = "Hard", Fighter = "KAZE", Rate = 1 })
	check(st.OnlineWins == 0, "a CPU win never reaches the online numbers")
	Prog.Match(pp, { Won = true, Fighter = "KAZE", Rate = 1, Online = true })
	Prog.Match(pp, { Won = true, Fighter = "KAZE", Rate = 1, Online = true })
	Prog.Match(pp, { Won = false, Fighter = "KAZE", Rate = 1, Online = true })
	check(st.OnlineWins == 2 and st.OnlineStreak == 0 and st.OnlineBest == 2, "online wins and the best online streak")
	-- writes: the first goes out at once, later ones wait out the gap, lower values are ignored
	local wins = E.__shared.STORES[DuelConfig.Online.Boards[1].Store]
	LB.Submit(pp, "Wins", 2)
	LB.Step()
	E.__STEP(0.05)
	check(wins and wins.data["2001"] == 2, "a board value is written under the UserId")
	LB.Submit(pp, "Wins", 1)
	check(LB.Pending[pp] == nil, "a lower value is never sent")
	LB.Submit(pp, "Wins", 3)
	LB.Step()
	E.__STEP(0.05)
	check(wins.data["2001"] == 2 and LB.Pending[pp] and LB.Pending[pp].Wins == 3, "the next write waits for the gap")
	E.__STEP(DuelConfig.Online.BoardWriteGap)
	LB.Step()
	E.__STEP(0.05)
	check(wins.data["2001"] == 3, "and then goes out")
	LB.Submit(pp, "Wins", 4)
	LB.Flush(pp)
	E.__STEP(0.05)
	check(wins.data["2001"] == 4, "leaving sends the last value straight away")
	LB.Submit(pp, "Nope", 9)
	LB.Submit(pp, "Wins", 0 / 0)
	check(LB.Pending[pp] == nil, "unknown boards and bad numbers are ignored")
	-- reads: sorted, ranked, named, cached
	wins.data["9001"], wins.data["9002"] = 10, 1
	local rows = LB.Get("Wins")
	check(#rows >= 3 and rows[1].UserId == 9001 and rows[1].Rank == 1 and rows[1].Name == "User9001" and rows[2].UserId == 2001, "a board is sorted, ranked and named")
	wins.data["9003"] = 99
	check(LB.Get("Wins")[1].UserId == 9001, "boards are cached between refreshes")
	E.__STEP(DuelConfig.Online.BoardRefresh + 1)
	check(LB.Get("Wins")[1].UserId == 9003, "and fetched again when stale")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	-- the screen
	send(p1, "Board", "Nope")
	send(p1, "Board", 42)
	Menu.Go("Profile")
	E.__STEP(1)
	click(p1.PlayerGui.DuelMenu.Profile.Stage.Box.Btn_BOARDS)
	E.__STEP(1)
	local bbox = p1.PlayerGui.DuelMenu.Boards.Stage.Box
	check(Menu.Current == "Boards" and BS.Data.Wins and bbox.List.Row1.Visible and bbox.List.Row1.Who.Text == "User9003" and bbox.List.Row1.Rank.Text == "#1", "LEADERBOARDS shows the top of the board")
	check(bbox.Mine.Text:find("YOU: ", 1, true), "and your own number")
	check(bbox.List.Row1.Chip.BackgroundColor3 == DuelConfig.Ui.Gold and bbox.Cols.Value.Text ~= "", "the top three get medal chips; the value column says what it counts")
	click(bbox.Tab_Streak)
	E.__STEP(0.5)
	check(BS.Tab == "Streak" and BS.Data.Streak ~= nil and bbox.Empty.Visible == (#BS.Data.Streak.Rows == 0), "the streak board (an empty board says so)")
	click(bbox.Btn_BACK)
	E.__STEP(1)
	check(Menu.Current == "Profile", "BACK goes back to PROFILE")
	Menu.Go("Main")
	E.__STEP(1)
	errors("online")
end

-- KNOCKOUT (master plan 7): VS CPU on the Knockout ruleset: open stage with platforms, damage percent,
-- knockback that grows with it, lives and ring-outs, respawn protection, air dodge and recovery once per airtime,
-- time (lives, then damage), sudden death
do
	local CombatS = env.require(sfolder.Combat)
	local KO = env.require(RS.Duels.Knockout)
	local K = DuelConfig.Knockout
	local Sparring = env.require(sfolder.Sparring)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	-- the shared sums
	local st0 = KO.Stage("LanternShrine")
	check(st0.HalfWidth > 0 and #st0.Platforms == 3 and KO.Stage("Nope") == K.Stage, "every stage has a Knockout layout (or the default)")
	check(KO.Ground(st0, 0, 0) == 0 and KO.Ground(st0, -8, 4.5) == 4.5 and KO.Ground(st0, 0, 3) == nil and KO.Ground(st0, st0.HalfWidth + 3, 0) == nil, "standing: the floor, a platform, the air, past the edge")
	check(KO.Out(st0, st0.HalfWidth + K.Blast.Side + 1, 0) and KO.Out(st0, 0, K.Blast.Bottom - 1) and KO.Out(st0, 0, K.Blast.Top + 1) and not KO.Out(st0, st0.HalfWidth + 2, 5), "blast lines on both sides, below and above")
	local info = { Knock = 10, KnockUp = 10, HitStun = 0.5 }
	local vx0, vy0 = KO.Launch(info, 0)
	local vx1, vy1, fly1 = KO.Launch(info, 160)
	check(vx0 == 10 and vy0 == 10 and math.abs(vx1 - 30) < 1e-6 and vy1 > 30 and fly1 > 0.5, "knockback = knock x (1 + damage / " .. K.Growth .. "), with lift")
	check(KO.Scale(1e6) == K.MaxScale and KO.Launch({ Knock = 1, KnockUp = -10, HitStun = 0.3 }, 80) < 0 == false, "knockback has a ceiling")
	check(select(2, KO.Launch({ Knock = 1, KnockUp = -10, HitStun = 0.3 }, 80)) < -10, "spikes drive down harder")
	local function rgb(c)
		return math.floor(c.R * 255 + 0.5) .. "," .. math.floor(c.G * 255 + 0.5) .. "," .. math.floor(c.B * 255 + 0.5)
	end
	check(rgb(KO.Heat(0)) == "255,255,255" and rgb(KO.Heat(60)) == "255,200,60" and rgb(KO.Heat(500)) == "230,50,40" and KO.Heat(30).B < KO.Heat(0).B, "damage warms from white to gold to red (" .. rgb(KO.Heat(60)) .. ")")
	check(KO.Leader(3, 2, 99, 0) == 1 and KO.Leader(1, 1, 10, 50) == 1 and KO.Leader(1, 1, 50, 10) == 2 and KO.Leader(2, 2, 30, 30) == 0, "at time: lives, then damage, else level")
	local withRise, without
	for i, f in ipairs(DuelConfig.Roster) do
		if (f.Kit.S1 == "Rise" or f.Kit.S2 == "Rise") and not withRise then
			withRise = i
		elseif f.Kit.S1 ~= "Rise" and f.Kit.S2 ~= "Rise" and not without then
			without = i
		end
	end
	check(withRise and KO.Recovery(withRise) ~= K.RecoverName and without and KO.Recovery(without) == K.RecoverName, "fighters without Rise get an equal recovery (" .. K.RecoverName .. ")")
	check(KO.Zoom(10, 5, 1280, 720, DuelConfig.Pixel) >= KO.Zoom(80, 5, 1280, 720, DuelConfig.Pixel) and math.floor(KO.Zoom(40, 20, 1280, 720, DuelConfig.Pixel)) == KO.Zoom(40, 20, 1280, 720, DuelConfig.Pixel), "the camera zooms in whole steps, out as they spread")
	-- a Duel VS CPU is untouched
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Easy", 2, "LanternShrine", "Nope")
	local dinst = MM.Of(p1)
	check(dinst and dinst.Rules == "Duel" and dinst.Stage == nil and dinst.Folder.DuelArena:FindFirstChild("WallL"), "VS CPU is a Duel unless Knockout is asked for")
	-- KNOCKOUT
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Easy", 2, "LanternShrine", "Knockout")
	local inst = MM.Of(p1)
	local cpu = MM.Cpu(inst)
	local arena = inst.Folder.DuelArena
	local nPlat, nCpuPlat = 0, 0
	for _, part in ipairs(arena:GetChildren()) do
		if part.Name == "Platform" and part.CollisionGroup == "DuelPlat" then
			nPlat += 1
		elseif part.Name == "CpuPlatform" and part.CollisionGroup == "DuelCpuPlat" then
			nCpuPlat += 1
		end
	end
	check(inst.Rules == "Knockout" and inst.Folder:GetAttribute("Rules") == "Knockout" and inst.Stage == st0, "VS CPU KNOCKOUT")
	check(not arena:FindFirstChild("WallL") and not arena:FindFirstChild("WallR") and nPlat == 3 and nCpuPlat == 3, "an open stage: no walls, platforms for players and their own copies for the CPU")
	check(cpu.HumanoidRootPart.CollisionGroup == "DuelCpu" and p1.Character:GetAttribute("Rules") == "Knockout" and cpu:GetAttribute("Percent") == 0, "both fighters know the ruleset and start at 0%")
	check(toFight(), "KNOCKOUT: FIGHT")
	check(mattr("DuelRules") == "Knockout" and mattr("DuelLives1") == K.Lives and mattr("DuelLives2") == K.Lives and mattr("DuelRoundsToWin") == 1, "three lives each, one long round")
	check(math.abs(mattr("DuelRoundEnd") - DuelConfig.Now() - K.Time) < 1, "a " .. K.Time .. " s clock")
	Sparring.SetMode(cpu, "stand")
	local c1, r1, rc = p1.Character, p1.Character.HumanoidRootPart, cpu.HumanoidRootPart
	local ox = inst.OriginX
	local function at(r, x, y)
		r.CFrame = E.CFrame.new(ox + x, (y or 0) + DuelConfig.RootHeight(), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	-- THE CLIENT: our own body's platform rules, the extra jump, recovery, fast fall, the HUD and the stage art
	do
		local KP = env.require(cfolder.KnockoutPlay)
		local In = env.require(cfolder.Input)
		local hum1 = c1:FindFirstChildOfClass("Humanoid")
		local wasOn = In.Enabled()
		In.SetEnabled(true)
		at(rc, 11) -- (the CPU stands well away while we try the moves)
		check(KP.Active(), "client: this match plays KNOCKOUT")
		local plat
		for _, part in ipairs(arena:GetChildren()) do
			if part.Name == "Platform" and part:GetAttribute("Index") == 1 then
				plat = part
			end
		end
		at(r1, -8, 7)
		KP.Pre(c1, r1, hum1, false)
		check(plat.CanCollide == true, "client: above a platform it is solid (we can land)")
		at(r1, -8, 1)
		KP.Pre(c1, r1, hum1, false)
		check(plat.CanCollide == false, "client: under it we jump up through")
		at(r1, -8, 4.5)
		KP.Pre(c1, r1, hum1, true)
		In.Press("Down")
		In.Release("Down")
		KP.Pre(c1, r1, hum1, true)
		check(KP.State().DropUntil > DuelConfig.Now() and plat.CanCollide == false, "client: DOWN on a platform drops through it")
		KP.State().DropUntil = 0
		at(r1, -12, 6)
		KP.Pre(c1, r1, hum1, true) -- (landed: jumps and recovery back)
		In.Press("Jump")
		In.Release("Jump")
		check(KP.Air(c1, r1, hum1, false, 1) == "jump" and r1.AssemblyLinearVelocity.Y > 0, "client: a second jump in the air")
		c1:SetAttribute("Action", "")
		In.Press("Jump")
		In.Release("Jump")
		local how = KP.Air(c1, r1, hum1, false, 1)
		E.__STEP(0.05)
		check(how == "recover" and r1.AssemblyLinearVelocity.Y >= K.Recover.Up * 0.5 and c1:GetAttribute("Move") == "Rise", "client: jump again with none left = the RECOVERY (the server runs it)")
		In.Press("Jump")
		In.Release("Jump")
		check(KP.Air(c1, r1, hum1, false, 1) == nil, "client: one recovery until you land")
		at(r1, -12, 8)
		In.Press("Down")
		In.Release("Down")
		check(KP.Air(c1, r1, hum1, false, 1) == "fall" and r1.AssemblyLinearVelocity.Y <= -K.Air.FastFall + 0.01, "client: DOWN in the air: fast fall")
		In.SetEnabled(wasOn)
		at(r1, 0)
		c1:SetAttribute("Action", "")
		E.__STEP(0.6)
		-- (a shot the CPU threw as the round began may have caught us mid-test: let it pass, start clean)
		E.__STEP(0.9)
		c1:SetAttribute("Percent", 0)
		c1:SetAttribute("Action", "")
		local av = E.workspace:FindFirstChild("ArenaView")
		check(av and av:FindFirstChild("KoStage") and av:GetAttribute("MapId") == "LanternShrine", "client: the stage draws its platforms and open edges")
		check(hud.Top.Ko1.Visible and hud.Top.Ko2.Visible and not hud.Top.Bar1.Visible, "client HUD: damage % and lives in place of health bars")
		check(hud.Top.Ko2.Percent.Text == "0%" and #hud.Top.Ko2:GetChildren() >= K.Lives, "client HUD: 0% and " .. K.Lives .. " lanterns")
	end
	-- hits add damage percent, never take health; the same hit pushes harder at high damage
	at(r1, 0)
	at(rc, 2)
	send(p1, "Attack", 1)
	E.__STEP(0.25)
	local pct = cpu:GetAttribute("Percent") or 0
	local v0 = math.abs(rc.AssemblyLinearVelocity.X)
	check(pct > 0 and cpu:GetAttribute("Health") == CB.MaxHealth, "a hit adds damage percent (" .. pct .. "%) instead of taking health")
	E.__STEP(0.9)
	at(r1, 0)
	at(rc, 2)
	cpu:SetAttribute("Percent", 200)
	cpu:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	E.__STEP(0.25)
	local v1 = math.abs(rc.AssemblyLinearVelocity.X)
	check(v1 > v0 * 2.5, "at 200% the same hit sends them much further (" .. v0 .. " -> " .. v1 .. ")")
	check(cpu:GetAttribute("Action") ~= "ko" and (cpu:GetAttribute("Health") or 0) > 0, "damage never knocks out by itself")
	E.__STEP(1.2)
	-- standing on a platform is not the air; the CPU's own platforms are solid only under its feet
	at(rc, -8, 4.5)
	check(not CombatS.Airborne(cpu), "a fighter on a platform stands")
	at(rc, 12, 7)
	check(CombatS.Airborne(cpu), "and off it they are in the air")
	at(rc, -8, 7)
	E.__STEP(0.1)
	local cpuPlat
	for _, part in ipairs(arena:GetChildren()) do
		if part.Name == "CpuPlatform" and part:GetAttribute("Index") == 1 then
			cpuPlat = part
		end
	end
	check(cpuPlat.CanCollide == true, "a CPU above a platform can land on it")
	at(rc, -8, 1)
	E.__STEP(0.1)
	check(cpuPlat.CanCollide == false, "below it, it can jump up through")
	cpu:SetAttribute("DropUntil", DuelConfig.Now() + 0.5)
	at(rc, -8, 7)
	E.__STEP(0.1)
	check(cpuPlat.CanCollide == false, "dropping through: not solid")
	cpu:SetAttribute("DropUntil", 0)
	-- a fighting CPU knocked off the stage comes back: drifts home, extra jump, then its recovery
	Sparring.SetMode(cpu, "fight")
	cpu:SetAttribute("Action", "")
	at(rc, st0.HalfWidth + 3, -1)
	rc.AssemblyLinearVelocity = E.Vector3.new(0, -5, 0)
	E.__STEP(0.05)
	check(rc.AssemblyLinearVelocity.Y > 0 and cpu:GetAttribute("Face") == -1, "KNOCKOUT CPU: off the edge it jumps back toward the stage")
	at(rc, st0.HalfWidth + 3, -1)
	rc.AssemblyLinearVelocity = E.Vector3.new(0, -5, 0)
	E.__STEP(0.05)
	check(cpu:GetAttribute("Move") == "Rise" and (cpu:GetAttribute("RecoverAt") or 0) > 0, "KNOCKOUT CPU: then it uses its recovery")
	Sparring.SetMode(cpu, "stand")
	E.__STEP(1)
	at(rc, 2)
	cpu:SetAttribute("Percent", 0)
	-- RING-OUT: past a blast line, a life is lost and they come back on a sinking lantern, protected
	at(rc, st0.HalfWidth + K.Blast.Side + 2, 3)
	E.__STEP(0.1)
	check(mattr("DuelLives2") == K.Lives - 1 and mattr("DuelRingOutSlot") == 2, "a ring-out costs a life")
	local lan = arena:FindFirstChild("Lantern2")
	check(math.abs(rc.Position.X - ox) < 0.01 and math.abs(rc.Position.Y - (K.Respawn.Height + DuelConfig.RootHeight())) < 0.01 and cpu:GetAttribute("Percent") == 0, "back above the centre at 0%")
	check(lan ~= nil and (cpu:GetAttribute("ProtectUntil") or 0) > DuelConfig.Now(), "on a lantern platform, protected")
	local y0 = lan.Position.Y
	E.__STEP(0.5)
	check(lan.Position.Y < y0, "the lantern sinks")
	at(r1, 0)
	at(rc, 2)
	send(p1, "Attack", 1)
	E.__STEP(0.3)
	check((cpu:GetAttribute("Percent") or 0) == 0, "protected: hits pass through")
	E.__STEP(K.Respawn.Protect)
	check(arena:FindFirstChild("Lantern2") == nil and cpu:GetAttribute("ProtectUntil") == 0, "the lantern goes out and the protection ends")
	CombatS.Protect(c1, 2)
	E.__STEP(0.6)
	c1:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	check(c1:GetAttribute("ProtectUntil") == 0, "attacking ends your own protection early")
	E.__STEP(1)
	-- in the air: one dodge and one recovery until you land
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") == "dodge", "an air dodge")
	E.__STEP(CB.Dodge.Cooldown + 0.1)
	at(r1, -12, 7)
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") ~= "dodge", "only one until you land")
	at(r1, -12, 0)
	E.__STEP(0.1)
	E.__STEP(CB.Dodge.Cooldown)
	at(r1, -12, 7)
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") == "dodge", "landing gives it back")
	E.__STEP(0.5)
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Move") == "Rise" and (c1:GetAttribute("RecoverAt") or 0) > 0, "RECOVER: the rising special in the air")
	E.__STEP(1)
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Action") ~= "attack", "one recovery per airtime")
	at(r1, 0)
	E.__STEP(0.2)
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Action") ~= "attack", "no recovery on the ground")
	-- the last life ends the match
	for _ = 1, K.Lives - 1 do
		at(rc, 0, K.Blast.Bottom - 2)
		E.__STEP(0.1)
	end
	check(mattr("DuelLives2") == 0 and mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1, "the last life lost: K.O.")
	E.__STEP(RD.KoTime + 0.2)
	check(mattr("DuelPhase") == "over" and mattr("DuelWinner") == 1 and (mattr("DuelDamage1") or 0) > 0, "you win the match")
	-- TIME: more lives wins, then lower damage; level: SUDDEN DEATH
	local realTime = K.Time
	K.Time = 3
	send(p1, "Rematch")
	check(toFight(), "a rematch")
	check(mattr("DuelLives1") == K.Lives and mattr("DuelLives2") == K.Lives, "lives refilled")
	c1:SetAttribute("Percent", 10)
	cpu:SetAttribute("Percent", 50)
	E.__STEP(K.Time + 0.2)
	check(mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1 and mattr("DuelResult") == "TIME", "at time, level on lives: lower damage wins")
	E.__STEP(RD.KoTime + 0.2)
	send(p1, "Rematch")
	check(toFight(), "another")
	c1:SetAttribute("Percent", 30)
	cpu:SetAttribute("Percent", 30)
	E.__STEP(K.Time + 0.2)
	check(mattr("DuelPhase") == "fight" and mattr("DuelSudden") == true and mattr("DuelLives1") == 1 and mattr("DuelLives2") == 1, "level at time: SUDDEN DEATH, one life each")
	check(c1:GetAttribute("Percent") == K.SuddenDeath.Percent and cpu:GetAttribute("Percent") == K.SuddenDeath.Percent, "starting from " .. K.SuddenDeath.Percent .. "%")
	at(rc, 0, K.Blast.Top + 3)
	E.__STEP(0.1)
	check(mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1, "the first ring-out in sudden death wins")
	K.Time = realTime
	-- leaving closes it
	send(p1, "Leave")
	E.__STEP(0.3)
	check(inst.Closed, "leaving closes the Knockout match")
	E.__STEP(0.2)
	check(not (E.workspace:FindFirstChild("ArenaView") and E.workspace.ArenaView:FindFirstChild("KoStage")), "client: back on the menu the stage is plain again")
	errors("knockout")
end

-- ONE ERROR NEVER FREEZES THE MATCHES: a combat step or a CPU step that throws every frame is reported (once,
-- with where it failed) and the rounds still run: before, it froze the round in its intro (no hits, no timer, a
-- still CPU, no arcade opponent)
do
	local CombatS = env.require(sfolder.Combat)
	local Sparring = env.require(sfolder.Sparring)
	local Report = env.require(sfolder.Report)
	local MM = env.require(sfolder.MatchManager)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 0.6)
	local realStep, realSpar = CombatS.Step, Sparring.Step
	CombatS.Step = function()
		error("broken combat step")
	end
	Sparring.Step = function()
		error("broken cpu step")
	end
	local before = #E.__shared.LOG
	mattrPlayer = p1
	send(p1, "VsCpu", 1, "Easy", 2)
	local reached = false
	for _ = 1, 120 do
		E.__STEP(0.1)
		if mattr("DuelPhase") == "fight" then
			reached = true
			break
		end
	end
	E.__STEP(0.5)
	CombatS.Step, Sparring.Step = realStep, realSpar
	local said, sayCount = false, 0
	for k = before + 1, #E.__shared.LOG do
		local line = E.__shared.LOG[k]
		if line:find("[Duels] combat step failed", 1, true) and line:find("broken combat step", 1, true) then
			said = true
			sayCount += 1
		end
	end
	check(reached, "a combat step that throws every frame no longer freezes the round in its intro")
	check(said and sayCount <= 2, "the error is said in Output with where it failed, not every frame (" .. sayCount .. "x)")
	check((RS.Duels:GetAttribute("ServerError") or ""):find("failed", 1, true) ~= nil, "in Studio the newest server error is on ReplicatedStorage.Duels for the red bar")
	check(Report.Run("test", function() end) == true and Report.Run("test", error, "x") == false, "Report.Run says whether it ran cleanly")
	RS.Duels:SetAttribute("ServerError", nil)
	local inst = MM.Of(p1)
	check(inst ~= nil and inst.Match:CanAct(), "and the fight is on")
	-- HUD: the controls line names our fighter's moves, and the stance badge clears the ability icons
	E.__STEP(0.2)
	local Hud = env.require(cfolder.CombatHud)
	local kit = DuelConfig.Roster[1].Kit
	local line = Hud.Keys and Hud.Keys.Text or ""
	check(line:find(kit.S1Name, 1, true) and line:find(kit.S2Name, 1, true) and line:find(kit.Ult, 1, true), "the controls line names your moves: " .. line)
	check(Hud.KeysText(nil):find("ABILITIES", 1, true) ~= nil, "with no fighter it says ABILITIES")
	local hudGui = p1.PlayerGui:FindFirstChild("DuelHud")
	local badge = hudGui and hudGui:FindFirstChild("Stance1", true)
	local box = hudGui and hudGui:FindFirstChild("Ability1_1", true)
	local nameL = hudGui and hudGui:FindFirstChild("FighterName1", true)
	check(badge and box and nameL and badge.Position.X.Scale + badge.Size.X.Scale <= box.Position.X.Scale
		and nameL.Position.X.Scale + nameL.Size.X.Scale <= badge.Position.X.Scale + 1e-6, "name, stance badge, ability icons side by side without overlapping")
	table.clear(E.__shared.ERRORS)
	E.__STEP(0.2)
	errors("one error never freezes the matches")
end

do -- the whole run: no server request, match loop or CPU failed (they only warn, so look for the warnings)
	local bad = {}
	for _, l in ipairs(E.__shared.LOG) do
		l = tostring(l)
		if l:find("[Duels]", 1, true) and l:find("failed", 1, true) and not (l:find("simulated", 1, true) or l:find("broken ", 1, true) or l:find("test failed: x", 1, true)) then -- (the ones tests cause on purpose)
			table.insert(bad, l)
		end
	end
	for i = 1, math.min(#bad, 8) do
		print("  " .. bad[i])
	end
	check(#bad == 0, "no server request, match loop or CPU failed during the whole run (" .. #bad .. ")")
end
print(FAILS == 0 and "DUELS: ALL CHECKS PASSED" or ("DUELS: " .. FAILS .. " CHECK(S) FAILED"))
