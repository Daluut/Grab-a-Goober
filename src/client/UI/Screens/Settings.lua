--[[
	SCREEN: SETTINGS
	Audio volumes, camera shake, damage numbers, control hints, UI size, replay tutorial,
	and the full controls reference. Changes apply instantly and are saved on the server.
]]
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Config = require(RS:WaitForChild("Config"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local widgets = {}

local function settings()
	local d = ctx.Store.Data
	return (d and d.Settings) or Config.DefaultSettings
end

local function set(key, value)
	local d = ctx.Store.Data
	if d then
		d.Settings = d.Settings or table.clone(Config.DefaultSettings)
		d.Settings[key] = value
	end
	ctx.Audio.Apply(settings())
	ctx.Store.Send("SetSetting", key, value)
	if key == "UIScale" and ctx.App.Rescale then
		ctx.App.Rescale()
	end
	Screen.Refresh(d)
end

local function slider(parent, key, label, order)
	local row = Kit.Well({ Name = "Setting_" .. key, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = order, ZIndex = 3, Parent = parent })
	Kit.Label({ Text = string.upper(label), Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(220, 74), TextSize = T.Body, ZIndex = 4, Parent = row })
	local track = Kit.new("TextButton", { Name = "Track", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(300, 25), Size = UDim2.new(1, -520, 0, 24), BackgroundColor3 = C.Bg2, ZIndex = 4, Parent = row })
	Kit.Stroke(track, C.Line, 2)
	local fill = Kit.new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = C.Cyan, ZIndex = 4, Parent = track })
	local knob = Kit.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 40), BackgroundColor3 = C.Gold, ZIndex = 5, Parent = track })
	Kit.Stroke(knob, C.Line, 2)
	local value = Kit.Label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -150, 0, 0), Size = UDim2.fromOffset(60, 74), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = row })
	Kit.Button({ Parent = row, Name = "Btn_" .. key .. "_Down", Text = "-", Style = "Dark", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -78, 0.5, 0), Size = UDim2.fromOffset(60, 54), ZIndex = 4, OnClick = function()
		set(key, math.clamp(math.floor((settings()[key] - 0.1) * 10 + 0.5) / 10, 0, 1))
	end })
	Kit.Button({ Parent = row, Name = "Btn_" .. key .. "_Up", Text = "+", Style = "Dark", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(60, 54), ZIndex = 4, OnClick = function()
		set(key, math.clamp(math.floor((settings()[key] + 0.1) * 10 + 0.5) / 10, 0, 1))
	end })
	-- drag
	local dragging = false
	local function fromMouse(x)
		local a = (x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		return math.clamp(math.floor(a * 20 + 0.5) / 20, 0, 1)
	end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			local d = ctx.Store.Data
			if d and d.Settings then
				d.Settings[key] = fromMouse(i.Position.X)
				Screen.Refresh(d)
			end
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = ctx.Store.Data
			if d and d.Settings then
				d.Settings[key] = fromMouse(i.Position.X)
				ctx.Audio.Apply(d.Settings)
				Screen.Refresh(d)
			end
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			set(key, settings()[key])
		end
	end)
	widgets[key] = function(v)
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		value.Text = math.floor(v * 100 + 0.5) .. "%"
	end
end

local function toggle(parent, key, label, desc, order)
	local row = Kit.Well({ Name = "Setting_" .. key, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = order, ZIndex = 3, Parent = parent })
	Kit.Label({ Text = string.upper(label), Position = UDim2.fromOffset(16, 4), Size = UDim2.new(1, -220, 0, 36), TextSize = T.Body, ZIndex = 4, Parent = row })
	Kit.Label({ Text = string.upper(desc), Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -220, 0, 30), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = row })
	local b = Kit.Button({ Parent = row, Name = "Btn_Toggle_" .. key, Text = "On", Style = "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 56), ZIndex = 4, OnClick = function()
		set(key, not settings()[key])
	end })
	widgets[key] = function(v)
		b:SetText(v and "On" or "Off")
		b:SetStyle(v and "Green" or "Dark")
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local _, left = Kit.Section({ Parent = frame, Name = "Options", Title = "Settings", Icon = "Gear", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(0.55, -40, 1, -44), ZIndex = 3 })
	local list = Kit.Scroll({ Parent = left, Name = "SettingsList", Padding = 10, ZIndex = 3 })
	slider(list, "Music", "Music", 1)
	slider(list, "SFX", "Sound effects", 2)
	toggle(list, "Shake", "Screen shake", "Camera shake on big hits and ultimates", 3)
	toggle(list, "DamageNumbers", "Damage numbers", "Show damage over enemies", 4)
	toggle(list, "ControlHints", "Control hints", "Show key hints and the tutorial checklist in battle", 5)
	local scaleRow = Kit.Well({ Name = "Setting_UIScale", Size = UDim2.new(1, 0, 0, 74), LayoutOrder = 6, ZIndex = 3, Parent = list })
	Kit.Label({ Text = "UI SIZE", Position = UDim2.fromOffset(16, 0), Size = UDim2.fromOffset(200, 74), TextSize = T.Body, ZIndex = 4, Parent = scaleRow })
	local holder = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(220, 9), Size = UDim2.new(1, -230, 0, 56), ZIndex = 4, Parent = scaleRow })
	Kit.List(holder, 8, true)
	local scaleBtns = {}
	for i = 0, 3 do
		scaleBtns[i] = Kit.Button({ Parent = holder, Name = "Btn_Scale_" .. Config.UIScales[i], Text = Config.UIScales[i], Style = "Dark", Size = UDim2.new(0.25, -6, 1, 0), TextSize = T.Small, LayoutOrder = i, ZIndex = 4, OnClick = function()
			set("UIScale", i)
		end })
	end
	widgets.UIScale = function(v)
		for i, b in pairs(scaleBtns) do
			b:SetStyle(i == v and "Purple" or "Dark")
			b:SetSelected(i == v)
		end
	end
	Kit.Button({ Parent = list, Name = "Btn_ReplayTutorial", Text = "Replay tutorial", Icon = "Book", Style = "Blue", Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 7, ZIndex = 3, OnClick = function()
		ctx.Tutorial.Replay()
	end })
	-- controls reference
	local _, right = Kit.Section({ Parent = frame, Name = "Controls", Title = "Controls", Icon = "Fist", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.new(0.45, -24, 1, -44), ZIndex = 3 })
	local cl = Kit.Scroll({ Parent = right, Name = "ControlsList", Padding = 6, ZIndex = 3 })
	for i, row in ipairs(ctx.Flow.ControlsList()) do
		local w = Kit.Well({ Size = UDim2.new(1, -16, 0, 46), LayoutOrder = i, ZIndex = 3, Parent = cl })
		local key = Kit.new("Frame", { Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(130, 34), BackgroundColor3 = C.Blue, ZIndex = 4, Parent = w })
		Kit.Stroke(key, C.Line, 2)
		Kit.Label({ Text = row[1], Size = UDim2.fromScale(1, 1), TextSize = T.Small, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = key })
		Kit.Label({ Text = string.upper(row[2]), Position = UDim2.fromOffset(152, 0), Size = UDim2.new(1, -160, 1, 0), TextSize = T.Small, ZIndex = 4, Parent = w })
	end
	Kit.Label({ Text = "V" .. Config.Version, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -6), Size = UDim2.fromOffset(200, 24), TextSize = T.Tiny, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = right })
end

function Screen.Refresh(d)
	if not d then
		return
	end
	local s = d.Settings or Config.DefaultSettings
	for k, fn in pairs(widgets) do
		if s[k] ~= nil then
			fn(s[k])
		end
	end
end

return Screen
