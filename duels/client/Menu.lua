--[[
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
