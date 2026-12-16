--[[
	APP  (ModuleScript: StarterPlayerScripts.UI.App)
	The menu layer: animated backdrop, the permanent top navigation bar and a router that fades screens
	in and out. Screens live in UI.Screens (one ModuleScript each) and are built the first time they open.

	App.Go(name, arg)    open the menu on a screen ("Home", "Character", ... "Creator", "MainMenu")
	App.Close()          back to the world
	App.Toggle()         M key / HUD button
	App.IsOpen()
	App.Element(id)      UI elements the tutorial can point at ("NavBar", "Nav:RACES", "Home:EnterWorld" ...)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Icons = require(script.Parent:WaitForChild("Icons"))

local C, T = Theme.C, Theme.T
local new = Kit.new
local App = {}
local ctx
local gui, content, nav, backdrop
local screens = {} -- [name] = { Module, Frame (CanvasGroup), Built }
local current
local open = false
local elements = {}
local openListeners = {}

-- the sidebar sections, top to bottom: label, screen module, icon.
-- Races (the reveal / rerolls) opens from the Character screen and Story waits for Phase 9.
App.Sections = {
	{ "HOME", "Home", "Home" },
	{ "CHARACTER", "Character", "Person" },
	{ "INVENTORY", "Inventory", "Bag" },
	{ "ABILITIES", "Abilities", "Bolt" },
	{ "MULTIPLAYER", "Multiplayer", "Group" },
	{ "RAIDS", "Raids", "Skull" },
	{ "PVP", "PvP", "Swords" },
	{ "SHOP", "Shop", "Gold" },
	{ "SETTINGS", "Settings", "Gear" },
}
local NAV_SCREENS = {}
for _, s in ipairs(App.Sections) do
	NAV_SCREENS[s[2]] = s[1]
end
-- full-screen screens without the nav bar
local FULL = { MainMenu = true, Creator = true }

function App.Element(id)
	return elements[id]
end
function App.Register(id, inst)
	elements[id] = inst
end
function App.IsOpen()
	return open
end
function App.Current()
	return current
end
function App.OnOpenChanged(fn)
	table.insert(openListeners, fn)
end

local navTiles = {}
local goldLabel, gemLabel, playBtn

local SIDE = Theme.SideWidth
local function buildNav()
	nav = new("Frame", { Name = "NavBar", Size = UDim2.new(0, SIDE, 1, 0), BackgroundColor3 = C.Bg2, ZIndex = 20, Parent = gui })
	Kit.Stroke(nav, C.Line, 3)
	new("Frame", { Name = "GoldEdge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = C.Frame, ZIndex = 21, Parent = nav })
	App.Register("NavBar", nav)
	-- game title plate (below Roblox's own top-left buttons)
	local logo = Kit.Label({ Name = "Logo", Text = "RIFT\nASCENSION", Position = UDim2.fromOffset(10, 58), Size = UDim2.new(1, -25, 0, 50), TextSize = T.Body, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 22, Parent = nav })
	logo.LineHeight = 0.9
	-- back-to-world button
	playBtn = Kit.Button({ Parent = nav, Name = "Btn_Play", Text = "Play", Icon = "Play", IconSize = 24, Style = "Green", Position = UDim2.fromOffset(12, 114), Size = UDim2.new(1, -29, 0, 58), TextSize = T.Body, ZIndex = 22, OnClick = function()
		App.EnterWorld()
	end })
	App.Register("Nav:PLAY", playBtn.Instance)
	local col = new("Frame", { Name = "Tabs", Position = UDim2.fromOffset(12, 184), Size = UDim2.new(1, -29, 1, -184 - 132), BackgroundTransparency = 1, ZIndex = 21, Parent = nav })
	Kit.List(col, 6)
	for i, s in ipairs(App.Sections) do
		local tile = Kit.Tile({
			Parent = col, Name = "Nav_" .. s[1], Text = s[1], Icon = s[3], LayoutOrder = i, Size = UDim2.new(1, 0, 0, 76),
			IconSize = 34, IconTop = 6, TextSize = T.Tiny, Color = C.Bg2, ZIndex = 22,
			OnClick = function()
				App.Go(s[2])
			end,
		})
		navTiles[s[2]] = tile
		App.Register("Nav:" .. s[1], tile.Instance)
	end
	-- wallet at the bottom (click it for the Shop)
	local money = Kit.Well({ Name = "Currency", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -14), Size = UDim2.new(1, -29, 0, 110), ZIndex = 22, Parent = nav })
	App.Register("Currency", money)
	Icons.Draw(money, "Gold", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(34, 34), ZIndex = 23 })
	goldLabel = Kit.Label({ Name = "Gold", Text = "0", Position = UDim2.fromOffset(54, 6), Size = UDim2.new(1, -60, 0, 46), TextSize = T.Body, TextColor3 = C.Gold, TextWrapped = false, ZIndex = 23, Parent = money })
	Icons.Draw(money, "Gem", { Position = UDim2.fromOffset(12, 62), Size = UDim2.fromOffset(34, 34), ZIndex = 23 })
	gemLabel = Kit.Label({ Name = "Gems", Text = "0", Position = UDim2.fromOffset(54, 56), Size = UDim2.new(1, -60, 0, 46), TextSize = T.Body, TextColor3 = C.Cyan, TextWrapped = false, ZIndex = 23, Parent = money })
	local shopHit = new("TextButton", { Name = "Btn_Shop", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = money })
	shopHit.MouseButton1Click:Connect(function()
		ctx.Audio.Play("Click", 0.5)
		App.Go("Shop")
	end)
	local plus = Kit.Label({ Text = "+", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -6), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 0, BackgroundColor3 = C.Green, TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 25, Parent = money })
	Kit.Stroke(plus, C.Line, 2)
	Kit.Tooltip(money, function()
		return "<b>SHOP</b> - click to open.\n<b>GOLD</b> - earned from fights, quests and daily rewards.\n<b>RIFT GEMS</b> - earned from daily streaks, the tutorial and raids. Never needed to win."
	end)
end

local function buildBackdrop()
	backdrop = new("Frame", { Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Bg, ZIndex = 1, Parent = gui })
	local grad = new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 18, 60)), ColorSequenceKeypoint.new(0.6, C.Bg), ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 22, 40)) }), Parent = backdrop })
	-- slow drifting gradient + pixel grid lines + particles
	task.spawn(function()
		local t = 0
		while backdrop.Parent do
			t += task.wait(0.05)
			if backdrop.Visible then
				grad.Rotation = 90 + math.sin(t * 0.25) * 18
				grad.Offset = Vector2.new(0, math.sin(t * 0.4) * 0.06)
			end
		end
	end)
	for i = 1, 12 do
		new("Frame", { Name = "GridLine", Position = UDim2.new(0, 0, i / 12, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.Purple, BackgroundTransparency = 0.93, ZIndex = 1, Parent = backdrop })
	end
	Kit.Particles(backdrop, { Count = 36, Color = { C.Cyan, C.Purple, C.Blue }, ZIndex = 1, Speed = 0.8, Size = 6 })
end

local function screenFrame(name)
	local s = screens[name]
	if s then
		return s
	end
	local folder = script.Parent:WaitForChild("Screens")
	local mod = folder:FindFirstChild(name)
	if not mod then
		warn("[AMRPG] no screen " .. tostring(name))
		return nil
	end
	local frame = new("CanvasGroup", {
		Name = "Screen_" .. name, BackgroundTransparency = 1, Visible = false,
		Position = FULL[name] and UDim2.new() or UDim2.fromOffset(SIDE, 0),
		Size = FULL[name] and UDim2.fromScale(1, 1) or UDim2.new(1, -SIDE, 1, 0), ZIndex = 5, Parent = content,
	})
	s = { Module = require(mod), Frame = frame, Built = false }
	screens[name] = s
	return s
end

local function refreshNav(d)
	d = d or ctx.Store.Data
	if not d then
		return
	end
	goldLabel.Text = Kit.Fmt(d.Gold)
	gemLabel.Text = Kit.Fmt(d.Gems or 0)
	navTiles.Home:SetBadge(d.Daily and d.Daily.CanClaim and 1 or nil)
	navTiles.Character:SetBadge((d.StatPoints or 0) > 0 and d.StatPoints or nil)
	playBtn:SetDisabled(not d.Created, "Locked")
end

local function setOpen(on)
	if open == on then
		return
	end
	open = on
	gui.Enabled = on
	for _, fn in ipairs(openListeners) do
		task.spawn(fn, on)
	end
end

function App.Go(name, arg)
	local s = screenFrame(name)
	if not s then
		return
	end
	local d = ctx.Store.Data
	-- the game proper needs a created fighter; everything else waits on the main menu / creator
	if not FULL[name] and not (d and d.Created) then
		return
	end
	setOpen(true)
	Kit.HideTooltip()
	if not s.Built then
		s.Built = true
		s.Module.Build(ctx, s.Frame)
	end
	nav.Visible = not FULL[name]
	backdrop.Visible = true
	for n, tile in pairs(navTiles) do
		tile:SetSelected(n == name)
	end
	local prev = current and screens[current]
	current = name
	if prev and prev ~= s then
		local pf = prev.Frame
		Kit.Tween(pf, 0.12, { GroupTransparency = 1 })
		task.delay(0.12, function()
			if current ~= nil and screens[current] ~= prev then
				pf.Visible = false
			end
		end)
		if prev.Module.OnHide then
			prev.Module.OnHide()
		end
	end
	s.Frame.Visible = true
	s.Frame.GroupTransparency = 1
	s.Frame.Position = (FULL[name] and UDim2.new() or UDim2.fromOffset(SIDE, 0)) + UDim2.fromOffset(0, 24)
	Kit.Tween(s.Frame, 0.22, { GroupTransparency = 0, Position = FULL[name] and UDim2.new() or UDim2.fromOffset(SIDE, 0) })
	if s.Module.Refresh and d then
		s.Module.Refresh(d)
	end
	if s.Module.OnShow then
		s.Module.OnShow(arg)
	end
	refreshNav()
end

function App.Close()
	local d = ctx.Store.Data
	if not (d and d.Created) then
		return
	end
	if current and screens[current] then
		screens[current].Frame.Visible = false
		if screens[current].Module.OnHide then
			screens[current].Module.OnHide()
		end
	end
	current = nil
	Kit.HideTooltip()
	setOpen(false)
end

function App.Toggle()
	if open then
		if current ~= "Creator" and current ~= "MainMenu" then
			App.Close()
		end
	else
		App.Go("Home")
	end
end

-- leave the menu into the current world (the Worlds picker is opened from Home)
function App.EnterWorld()
	App.Close()
end

function App.Start(context)
	ctx = context
	local player = Players.LocalPlayer
	gui = new("ScreenGui", { Name = "AMRPG_App", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = true, Parent = player:WaitForChild("PlayerGui") })
	open = true
	App.Gui = gui
	App.Rescale = Kit.AutoScale(gui, function()
		local d = ctx.Store.Data
		return d and d.Settings and d.Settings.UIScale or 0
	end)
	buildBackdrop()
	content = new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = gui })
	buildNav()
	ctx.Store.OnData(function(d)
		refreshNav(d)
		for name, s in pairs(screens) do
			if s.Built and s.Module.Refresh and (name == current) then
				local ok, err = pcall(s.Module.Refresh, d)
				if not ok then
					warn("[AMRPG] screen " .. name .. " refresh: " .. tostring(err))
				end
			end
		end
	end)
	App.Go("MainMenu")
end

function App.Screen(name)
	return screens[name] and screens[name].Module
end

return App
