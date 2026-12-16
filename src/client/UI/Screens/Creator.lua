--[[
	SCREEN: CHARACTER CREATOR  (full screen; also the Stylist's restyle screen)
	Categories on the left, live preview in the centre, options on the right.
	Starts as Fighter 01 (silver hair); every option recolours or swaps a layer of the animated fighter (FighterArt).
	Randomise / Reset / Confirm.
	OnShow({ Stylist = true }) opens it as the stylist: no name, Confirm saves a new look.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Sprites = require(RS:WaitForChild("Sprites"))
local CharArt = require(RS:WaitForChild("CharArt"))
local FighterArt = require(RS:WaitForChild("FighterArt"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local look, name = nil, ""
local stylist = false
local view, catButtons, optionsArea, optionsTitle, nameStatus, confirmBtn, titleLabel
local currentCat = 1
local nameOk, nameChecked = false, ""
local checkToken = 0
local busy = false

local SYL = { "ka", "ren", "shi", "ro", "mi", "zen", "to", "ra", "ki", "ya", "sora", "ai", "ryu", "nae", "jin", "ko", "hiro", "lu", "ten", "sai", "vex", "kai", "mira", "dax" }
local function randomName()
	local n = ""
	for _ = 1, math.random(2, 3) do
		n ..= SYL[math.random(1, #SYL)]
	end
	return (n:sub(1, 1):upper() .. n:sub(2)):sub(1, Config.NameRules.Max)
end

-- the same rules as the server, so most mistakes show instantly
local function localNameCheck(raw)
	local n = raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	local R = Config.NameRules
	if #n == 0 then
		return false, "Type a name"
	elseif #n < R.Min then
		return false, "At least " .. R.Min .. " characters"
	elseif #n > R.Max then
		return false, "At most " .. R.Max .. " characters"
	elseif not n:match(R.Pattern) then
		return false, "Only letters, numbers, spaces, _ and -"
	elseif not n:match("%a") then
		return false, "Needs at least one letter"
	end
	return true, n
end

local function fieldDef(key)
	for _, f in ipairs(Config.AppearanceFields) do
		if f[1] == key then
			return f
		end
	end
end

local function race()
	local d = ctx.Store.Data
	return d and d.Race or "Human"
end

local function redraw()
	view:Set(look, race(), 0)
end

local function setNameStatus(text, good)
	nameStatus.Text = string.upper(text)
	nameStatus.TextColor3 = good and C.Green or C.Red
end

local function checkName()
	local ok, res = localNameCheck(name)
	nameOk = false
	if not ok then
		setNameStatus(res, false)
		return
	end
	setNameStatus("Checking...", true)
	nameStatus.TextColor3 = C.Sub
	checkToken += 1
	local token = checkToken
	task.delay(0.4, function()
		if token ~= checkToken then
			return
		end
		local r = ctx.Store.Ask("CheckName", res)
		if token ~= checkToken then
			return
		end
		if r and r.Ok then
			nameOk, nameChecked = true, r.Name
			setNameStatus("Name available!", true)
		else
			setNameStatus(r and r.Reason or "Couldn't check the name - try again", false)
		end
	end)
end

-- a static little preview of the current look with one field changed
local function miniPreview(parent, key, value)
	local l = table.clone(look)
	l[key] = value
	local holder = Kit.new("Frame", { Name = "Mini", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(0.62, 0, 0.8, 0), ZIndex = 4, Parent = parent })
	Kit.new("UIAspectRatioConstraint", { AspectRatio = Sprites.W / Sprites.H, Parent = holder })
	if FighterArt.LayersReady() then
		FighterArt.DrawLayered(holder, l, FighterArt.Frame(FighterArt.Layered, "idle", 0), false)
		return
	end
	CharArt.Paint(holder, Sprites.Colors(Config, l), Sprites.Options(Config, l, race()), "idle1", false)
end

local VISUAL_FIELDS = { Hair = true, Face = true, Body = true, Build = true, Clothing = true, Accessory = true, Weapon = true, EyeShape = true }

local function showCategory(i)
	currentCat = i
	local cat = Config.CreatorCategories[i]
	for j, b in ipairs(catButtons) do
		b:SetSelected(j == i)
		b:SetStyle(j == i and "Purple" or "Dark")
	end
	optionsTitle.Text = string.upper(cat.Name)
	nameStatus.Parent = nil -- reused across categories, keep it out of the clear
	Kit.Clear(optionsArea)
	if cat.Name == "Name" then
		local box = Kit.Well({ Name = "NameBox", Size = UDim2.new(1, -10, 0, 72), LayoutOrder = 1, ZIndex = 3, Parent = optionsArea })
		local tb = Kit.new("TextBox", {
			Name = "NameInput", Text = name, PlaceholderText = "TYPE A NAME", ClearTextOnFocus = false, Font = Theme.F.Pixel, TextSize = T.H3,
			TextColor3 = C.Text, PlaceholderColor3 = C.Dim, BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0),
			TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = box,
		})
		tb:GetPropertyChangedSignal("Text"):Connect(function()
			if #tb.Text > Config.NameRules.Max then
				tb.Text = tb.Text:sub(1, Config.NameRules.Max)
			end
			name = tb.Text
			checkName()
		end)
		nameStatus.Parent = optionsArea
		nameStatus.LayoutOrder = 2
		Kit.Button({ Parent = optionsArea, Name = "Btn_RandomName", Text = "Random name", Icon = "Dice", Style = "Blue", Size = UDim2.new(1, -10, 0, 64), LayoutOrder = 3, ZIndex = 3, OnClick = function()
			tb.Text = randomName()
		end })
		Kit.Label({ Text = "3-16 CHARACTERS. NAMES ARE FILTERED AND MUST BE UNIQUE. YOU CAN'T CHANGE IT LATER.", Size = UDim2.new(1, -10, 0, 80), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 4, ZIndex = 3, Parent = optionsArea })
		return
	end
	for fi, key in ipairs(cat.Fields or {}) do
		local f = fieldDef(key)
		local list = Config.FieldList(f[3])
		Kit.Label({ Text = string.upper(f[2]), Size = UDim2.new(1, -10, 0, 30), TextSize = T.Small, TextColor3 = C.Gold, LayoutOrder = fi * 100, ZIndex = 3, Parent = optionsArea })
		local isColor = typeof(list[1]) == "Color3"
		local cell = isColor and 62 or (VISUAL_FIELDS[key] and 104 or 62)
		local wrap = Kit.new("Frame", { Name = "Options_" .. key, BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = fi * 100 + 1, ZIndex = 3, Parent = optionsArea })
		Kit.new("UIGridLayout", { CellSize = isColor and UDim2.fromOffset(cell, cell) or UDim2.fromOffset(VISUAL_FIELDS[key] and 104 or 170, cell + (VISUAL_FIELDS[key] and 26 or 0)), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = wrap })
		for vi, v in ipairs(list) do
			local selected = look[key] == vi
			local b = Kit.new("TextButton", { Name = "Opt_" .. key .. "_" .. vi, Text = "", AutoButtonColor = false, BackgroundColor3 = isColor and v or C.Inset, LayoutOrder = vi, ZIndex = 3, Parent = wrap })
			local stroke = Kit.Stroke(b, selected and C.Frame or C.Line, selected and 4 or 3)
			if not isColor then
				if VISUAL_FIELDS[key] then
					miniPreview(b, key, vi)
					Kit.Label({ Text = string.upper(tostring(v)), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -2), Size = UDim2.new(1, -4, 0, 24), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, ZIndex = 4, Parent = b })
				else
					Kit.Label({ Text = string.upper(tostring(v)), Size = UDim2.fromScale(1, 1), TextSize = T.Small, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = b })
				end
			end
			b.MouseEnter:Connect(function()
				if look[key] ~= vi then
					stroke.Color = C.Cyan
				end
			end)
			b.MouseLeave:Connect(function()
				stroke.Color = look[key] == vi and C.Frame or C.Line
			end)
			b.Activated:Connect(function()
				ctx.Audio.Play("Click", 0.5)
				look[key] = vi
				redraw()
				view:Play("cast", 0.4)
				showCategory(currentCat) -- re-render selection + previews
			end)
		end
	end
end

local function randomise()
	for _, f in ipairs(Config.AppearanceFields) do
		look[f[1]] = math.random(1, #Config.FieldList(f[3]))
	end
	if math.random() < 0.4 then
		look.Accessory = 1
	end
	if math.random() < 0.5 then
		look.Weapon = 1
	end
	redraw()
	view:Play("charge", 0.6)
	showCategory(currentCat)
end

local function reset()
	look = table.clone(Config.DefaultAppearance)
	redraw()
	showCategory(currentCat)
end

local function confirm()
	if busy then
		return
	end
	if stylist then
		ctx.Store.Send("Restyle", look)
		ctx.App.Close()
		return
	end
	local ok, res = localNameCheck(name)
	if not ok then
		showCategory(1)
		setNameStatus(res, false)
		ctx.Kit.Toast("Pick a name first: " .. res, C.Red)
		return
	end
	busy = true
	confirmBtn:SetDisabled(true, "Creating...")
	local data = table.clone(look)
	data.Name = res
	ctx.Store.Send("Create", data)
	task.delay(8, function() -- never leave the button stuck if the server is slow
		if busy then
			busy = false
			confirmBtn:SetDisabled(false)
		end
	end)
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	look = table.clone(Config.DefaultAppearance)
	local new = Kit.new
	local _, header = Kit.Panel({ Parent = frame, Name = "Header", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(760, 76), Rivets = true, ZIndex = 3 })
	titleLabel = Kit.Label({ Text = "CREATE YOUR FIGHTER", Size = UDim2.fromScale(1, 1), TextSize = T.H1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Gold, TextStrokeTransparency = 0, ZIndex = 4, Parent = header })
	-- left: categories
	local _, left = Kit.Panel({ Parent = frame, Name = "Categories", Position = UDim2.fromOffset(30, 110), Size = UDim2.new(0, 330, 1, -240), ZIndex = 3 })
	local catScroll = Kit.Scroll({ Parent = left, Padding = 8, ZIndex = 3 })
	catButtons = {}
	for i, cat in ipairs(Config.CreatorCategories) do
		catButtons[i] = Kit.Button({ Parent = catScroll, Name = "Cat_" .. cat.Name, Text = cat.Name, Icon = cat.Icon, IconSize = 26, Style = "Dark", Size = UDim2.new(1, -16, 0, 58), TextSize = T.Body, LayoutOrder = i, ZIndex = 3, OnClick = function()
			showCategory(i)
		end })
		catButtons[i].Instance:FindFirstChild("Lip").Face.Content:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Left
		Kit.Padding(catButtons[i].Instance:FindFirstChild("Lip").Face.Content, 12)
	end
	-- centre: live preview
	view = ctx.CharacterView.new(frame, { Name = "Preview", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.44, 0, 1, -150), Size = UDim2.fromOffset(500, 650), ZIndex = 3, ParticleCount = 18 })
	local spin = Kit.Label({ Name = "RaceNote", Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.44, 0, 1, -118), Size = UDim2.fromOffset(600, 30), TextSize = T.Small, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = frame })
	Screen.RaceNote = spin
	-- right: options
	local _, right = Kit.Panel({ Parent = frame, Name = "Options", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 110), Size = UDim2.new(0, 640, 1, -240), ZIndex = 3 })
	optionsTitle = Kit.Label({ Text = "", Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 40), TextSize = T.H2, TextColor3 = C.Cyan, ZIndex = 4, Parent = right })
	optionsArea = Kit.Scroll({ Parent = right, Name = "OptionsScroll", Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -20, 1, -68), Padding = 10, ZIndex = 3 })
	nameStatus = Kit.Label({ Name = "NameStatus", Text = "", Size = UDim2.new(1, -10, 0, 34), TextSize = T.Small, ZIndex = 3 })
	-- bottom: actions
	local bar = new("Frame", { Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(1100, 84), ZIndex = 3, Parent = frame })
	local l = Kit.List(bar, 20, true, Enum.HorizontalAlignment.Center)
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	Kit.Button({ Parent = bar, Name = "Btn_Randomise", Text = "Randomise", Icon = "Dice", Style = "Blue", Size = UDim2.fromOffset(300, 74), LayoutOrder = 1, ZIndex = 3, OnClick = randomise })
	Kit.Button({ Parent = bar, Name = "Btn_Reset", Text = "Reset", Style = "Red", Size = UDim2.fromOffset(220, 74), LayoutOrder = 2, ZIndex = 3, OnClick = reset })
	confirmBtn = Kit.Button({ Parent = bar, Name = "Btn_Confirm", Text = "Confirm", Icon = "Check", Style = "Green", Size = UDim2.fromOffset(340, 74), LayoutOrder = 3, ZIndex = 3, OnClick = confirm })
	Screen.Cancel = Kit.Button({ Parent = frame, Name = "Btn_Cancel", Text = "Cancel", Style = "Dark", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -30), Size = UDim2.fromOffset(200, 64), ZIndex = 3, OnClick = function()
		ctx.App.Close()
	end })
	ctx.Store.On("CreateFailed", function(reason)
		busy = false
		confirmBtn:SetDisabled(false)
		showCategory(1)
		setNameStatus(tostring(reason), false)
		Kit.Toast(tostring(reason), C.Red)
	end)
	redraw()
	showCategory(1)
end

function Screen.OnShow(arg)
	stylist = type(arg) == "table" and arg.Stylist == true
	busy = false
	confirmBtn:SetDisabled(false)
	local d = ctx.Store.Data
	if stylist and d then
		look = table.clone(d.Look)
	end
	catButtons[1].Instance.Visible = not stylist
	Screen.Cancel.Instance.Visible = stylist
	titleLabel.Text = stylist and "STYLIST: NEW LOOK" or "CREATE YOUR FIGHTER"
	confirmBtn:SetText(stylist and "Save look" or "Confirm")
	Screen.RaceNote.Text = stylist and "" or "YOUR BLOODLINE IS ROLLED AFTER YOU CONFIRM"
	redraw()
	showCategory(stylist and 2 or 1)
end

function Screen.Refresh(d)
	if view then
		redraw()
	end
end

function Screen.Look()
	return look
end

return Screen
