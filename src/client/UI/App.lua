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
local Navigation = require(script.Parent:WaitForChild("Navigation"))
local MenuScene = require(script.Parent:WaitForChild("MenuScene"))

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

-- the top bar's sections, left to right: label, screen module, icon. The Shop opens from the wallet.
App.Sections = {
	{ "HOME", "Home", "Home" },
	{ "CHARACTER", "Character", "Person" },
	{ "INVENTORY", "Inventory", "Bag" },
	{ "ABILITIES", "Abilities", "Bolt" },
	{ "RACES", "Races", "Crest" },
	{ "MULTIPLAYER", "Multiplayer", "Group" },
	{ "RAIDS", "Raids", "Skull" },
	{ "PVP", "PvP", "Swords" },
	{ "STORY", "Story", "Book" },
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

local bar -- Navigation object
local scene

local function navHeight()
	return bar and bar:Height() or Theme.TopInset
end

-- where a screen frame sits: full-screen ones cover everything, the rest start under the bar
local function screenRect(name)
	if FULL[name] then
		return UDim2.new(), UDim2.fromScale(1, 1)
	end
	local h = navHeight() + 8
	return UDim2.fromOffset(0, h), UDim2.new(1, 0, 1, -h)
end
App.ContentTop = function()
	return navHeight() + 8
end

local function buildNav()
	bar = Navigation.Build(ctx, gui, {
		Sections = App.Sections,
		Register = App.Register,
		OnSelect = function(screen)
			App.Go(screen)
		end,
		OnPlay = function()
			App.EnterWorld()
		end,
		OnShop = function()
			App.Go("Shop")
		end,
	})
	nav = bar.Frame
	bar.OnResize = function()
		for name, s in pairs(screens) do
			local pos, size = screenRect(name)
			s.Frame.Position, s.Frame.Size = pos, size
		end
	end
end

local function buildBackdrop()
	backdrop = MenuScene.Build(gui)
	backdrop.Name = "Backdrop"
	backdrop.ZIndex = 1
	scene = backdrop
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
	local pos, size = screenRect(name)
	local frame = new("CanvasGroup", { Name = "Screen_" .. name, BackgroundTransparency = 1, Visible = false, Position = pos, Size = size, ZIndex = 5, Parent = content })
	s = { Module = require(mod), Frame = frame, Built = false }
	screens[name] = s
	return s
end

local function refreshNav(d)
	d = d or ctx.Store.Data
	if not d then
		return
	end
	bar:SetWallet(d.Gold, d.Gems)
	bar:SetBadge("Home", d.Daily and d.Daily.CanClaim and 1 or nil)
	bar:SetBadge("Character", (d.StatPoints or 0) > 0 and d.StatPoints or nil)
	bar:SetBadge("Races", (d.RaceSpins or 0) > 0 and d.RaceSpins or nil)
	bar:SetPlayLocked(not d.Created)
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
	bar:Select(NAV_SCREENS[name] and name or nil)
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
	local pos, size = screenRect(name)
	s.Frame.Size = size
	s.Frame.Position = pos + UDim2.fromOffset(0, 24)
	Kit.Tween(s.Frame, 0.22, { GroupTransparency = 0, Position = pos })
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
