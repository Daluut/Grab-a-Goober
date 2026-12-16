--[[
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
