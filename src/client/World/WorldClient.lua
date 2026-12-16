--[[
	WORLD CLIENT  (ModuleScript: StarterPlayerScripts.World.WorldClient)
	Everything that happens in the 2D world: it builds the shared table W and starts the parts.
	  Render    pixel sprites for every fighter          Fx        combat effects
	  Hud       fighter card, ability bar, boss bar      Controls  keyboard / gamepad / touch + movement
	  Camera    side-view camera                         Clouds    drifting clouds
	  Training  training minigames                       Dialog    NPC quest dialog
	The client never decides damage or rewards: it sends requests and draws what the server reports.
]]
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local PromptService = game:GetService("ProximityPromptService")

local WorldClient = {}

local PARTS = { "Render", "Fx", "Hud", "Controls", "Camera", "Clouds", "Training", "Dialog" }

function WorldClient.Start(ctx)
	local Config, Store, Kit, Theme = ctx.Config, ctx.Store, ctx.Kit, ctx.Theme
	local C = Theme.C
	local player = Players.LocalPlayer

	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	-- turn off the default 3D controls; we drive the Humanoid ourselves on the X axis
	task.spawn(function()
		local ok, pm = pcall(function()
			return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		end)
		if ok and pm then
			pm:GetControls():Disable()
		end
	end)

	local W = {
		ctx = ctx, Config = Config, Sprites = ctx.Sprites, Store = Store, Audio = ctx.Audio, Kit = Kit,
		player = player, camera = Workspace.CurrentCamera, clock = os.clock, FONT = Enum.Font.Arcade,
		isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled,
		-- shared per-frame state
		facing = 1, shake = 0, hitStopUntil = 0, zoomUntil = 0, zoomAmount = 1, animClock = 0,
		localAct = nil, localActUntil = 0, camPos = nil, camX = nil,
		inputHooks = {}, Modals = {},
	}
	function W.serverTime()
		return Workspace:GetServerTimeNow()
	end
	-- the old world panels used these names; they now map onto the pixel theme
	local T = {
		Panel = C.Panel, PanelLight = C.Inset, Border = C.Frame, Shadow = C.Line, Button = C.Raised, ButtonHot = C.Purple,
		Good = C.Green, Bad = C.Red, Info = C.Blue, Gold = C.Gold, Text = C.Text, SubText = C.Sub, Accent = C.Cyan,
	}
	W.T = T

	----------------------------------------------------------------
	-- small UI helpers for the world panels (training, dialog)
	----------------------------------------------------------------
	local new = Kit.new
	W.new = new
	function W.corner(r)
		return new("UICorner", { CornerRadius = UDim.new(0, r or 2) })
	end
	function W.stroke(c, t)
		return new("UIStroke", { Color = c or C.Line, Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter })
	end
	function W.text(props)
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.Font = props.Font or W.FONT
		props.TextColor3 = props.TextColor3 or C.Text
		props.TextScaled = props.TextScaled ~= false
		props.TextStrokeColor3 = C.Line
		props.TextStrokeTransparency = props.TextStrokeTransparency or 0.2
		return new("TextLabel", props)
	end
	local styleOf = { [T.Bad] = "Red", [T.Good] = "Green", [T.Info] = "Blue", [T.Gold] = "Gold" }
	-- pixel block button (Kit.Button) from the old (props, onClick) shape
	function W.button(props, onClick)
		local h = props.Size and props.Size.Y.Offset or 34
		local b = Kit.Button({
			Name = props.Name, Text = props.Text, Style = styleOf[props.BackgroundColor3] or "Purple",
			Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, ZIndex = props.ZIndex,
			LayoutOrder = props.LayoutOrder, TextSize = math.clamp(math.floor(h * 0.5), 12, 26), Parent = props.Parent,
			OnClick = function()
				if onClick then
					onClick()
				end
			end,
		})
		return b.Instance, b
	end
	function W.scroll(parent, pos, size, z)
		local s = new("ScrollingFrame", { Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.Frame, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = z or 11, Parent = parent })
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
		return s
	end
	function W.clearChildren(s)
		for _, c in ipairs(s:GetChildren()) do
			if not c:IsA("UIListLayout") then
				c:Destroy()
			end
		end
	end
	function W.lift(root, z)
		Kit.Lift(root, z)
	end

	function W.setting(key)
		local s = Store.Data and Store.Data.Settings
		local v = s and s[key]
		if v == nil then
			return Config.DefaultSettings[key]
		end
		return v
	end
	-- HUD layer (1920 x 1080 design, scaled) and the panel layer for training / dialog (1280 x 720 design)
	local pg = player:WaitForChild("PlayerGui")
	W.gui = new("ScreenGui", { Name = "AMRPG", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
	Kit.AutoScale(W.gui, function()
		return W.setting("UIScale") or 0
	end)
	W.panelGui = new("ScreenGui", { Name = "AMRPG_Panels", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
	local panelScale = new("UIScale", { Parent = W.panelGui })
	local function rescalePanels()
		local v = W.camera.ViewportSize
		panelScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.4)
	end
	rescalePanels()
	W.camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescalePanels)
	-- BillboardGuis only render outside a ScreenGui, so world sprites live in their own folder
	W.worldGui = new("Folder", { Name = "AMRPG_World", Parent = pg })

	function W.panel(title, size, z)
		z = z or 10
		local f = Kit.Panel({ Name = "WorldPanel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, Visible = false, ZIndex = z, Parent = W.panelGui })
		local t = W.text({ Name = "Title", Position = UDim2.new(0, 0, 0, 10), Size = UDim2.new(1, 0, 0, 30), Text = title, TextColor3 = C.Gold, ZIndex = z + 1, Parent = f })
		return f, t
	end

	----------------------------------------------------------------
	-- shared helpers
	----------------------------------------------------------------
	function W.myRoot()
		local c = player.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	function W.humanoid()
		local c = player.Character
		return c and c:FindFirstChildOfClass("Humanoid")
	end
	function W.notify(msg, color)
		if type(msg) == "string" then
			Kit.Toast(msg, typeof(color) == "Color3" and color or C.Text)
		end
	end
	function W.report(action)
		ctx.Tutorial.Report(action)
	end

	-- MODALS: anything that takes over the screen (menus, dialog, training, the roll reveal, the tour).
	-- While one is open, fighting and movement are off and world prompts are hidden.
	function W.anyModal()
		return next(W.Modals) ~= nil or ctx.App.IsOpen() or ctx.Tutorial.TourOpen() or ctx.Overlays.Revealing == true
	end
	local function modalChanged()
		PromptService.Enabled = not W.anyModal()
		if W.onModalChanged then
			W.onModalChanged()
		end
	end
	function W.setModal(name, on)
		W.Modals[name] = on or nil
		modalChanged()
	end
	ctx.App.OnOpenChanged(modalChanged)

	-- M / the MENU button: open the menu (on a given screen) unless a world panel is busy
	function W.openMenu(screen)
		local d = Store.Data
		if not (d and d.Created) or next(W.Modals) ~= nil or ctx.Tutorial.TourOpen() then
			return
		end
		if screen then
			ctx.App.Go(screen)
		else
			ctx.App.Toggle()
		end
	end

	----------------------------------------------------------------
	-- start the parts (order matters: later parts use earlier ones)
	----------------------------------------------------------------
	local folder = script.Parent
	for _, name in ipairs(PARTS) do
		local part = require(folder:WaitForChild(name))
		W[name] = part
		part.Init(W)
	end
	WorldClient.W = W

	RunService:BindToRenderStep("AMRPG", Enum.RenderPriority.Camera.Value + 1, function(dt)
		W.Controls.Step(dt)
		W.Camera.Step(dt)
		W.Fx.Step(dt)
		W.Clouds.Step(dt, W.camX)
		W.Render.Update(dt, W.camX)
	end)

	----------------------------------------------------------------
	-- server messages for the world (menus listen to the Store themselves)
	----------------------------------------------------------------
	local On = Store.On
	On("FX", function(kind, d)
		local f = W.Fx.Handlers[kind]
		if f and type(d) == "table" then
			local ok, err = pcall(f, d)
			if not ok then
				warn("[AMRPG] FX " .. tostring(kind) .. ": " .. tostring(err))
			end
		end
	end)
	On("Knock", function(vel, stun)
		W.Controls.Knock(vel, stun)
	end)
	On("Combo", function(hits)
		if type(hits) == "number" then
			W.Hud.Combo(hits)
		end
	end)
	On("Cooldown", function(id, dur)
		W.Hud.Cooldowns[id] = { Start = W.clock(), Duration = dur }
	end)
	On("NoEnergy", function()
		W.notify("Not enough KI - hold V to charge", C.Cyan)
	end)
	On("KO", function(t)
		W.Controls.KO(t)
		W.Hud.KO(t)
		if W.Training.Frame.Visible then
			W.Training.Cancel()
		end
	end)
	On("Unlock", function(id, why)
		local ab = Config.Abilities[id]
		if not ab then
			return
		end
		W.Hud.Banner("NEW ABILITY: " .. string.upper(ab.Name), ab.Color, 3)
		W.notify(tostring(why) .. " - equip it in ABILITIES", C.Cyan)
	end)
	On("Reward", function(r)
		if type(r) ~= "table" then
			return
		end
		local msg = "+" .. math.floor(r.XP or 0) .. " XP  +" .. (r.Gold or 0) .. " Gold"
		if r.Bonus and r.Bonus > 0 then
			msg ..= "  (style +" .. math.floor(r.Bonus * 100) .. "%)"
		end
		if r.Spins then
			msg ..= "  +" .. r.Spins .. " Race Spin"
		end
		W.notify(msg, C.Gold)
		if r.Quest then
			W.Audio.Play("Quest")
		end
	end)
	On("ItemDrop", function(itemId)
		local item = ctx.Content.Items[itemId]
		if item then
			local rar = Config.Rarities[item.Rarity]
			W.notify("Found " .. item.Name .. (item.Use and item.Use.Ability and " - read it in INVENTORY" or ""), rar and rar.Color or C.Text)
		end
	end)
	On("Quests", function(active, done)
		Store.Patch({ Quests = active, Done = done })
	end)
	On("Dialog", function(_, name, list)
		W.Dialog.Open(nil, name, list)
	end)
	On("World", function(id)
		W.camPos = nil
		task.delay(1, W.Clouds.Collect)
		if Store.Data then
			Store.Data.World = id
		end
		local w = Config.WorldById(id)
		if w then
			if ctx.CutsceneBusy and ctx.CutsceneBusy() then
				W.Hud.Banner(string.upper(w.Name), w.Accent, 2.5)
			else
				ctx.Cutscene.Travel(w.Name, "Lv " .. (w.Level or 1) .. "  -  " .. (w.Kind == "arena" and "PvP arena" or w.Kind == "hub" and "Safe zone" or "Danger zone"), w.Accent)
			end
			W.Audio.PlayMusic("Music_" .. id)
		end
	end)
	On("Train", function(stat, token)
		local d = Store.Data
		if d and d.Created and not W.anyModal() then
			W.Training.Start(stat, token)
		else
			Store.Send("TrainCancel")
		end
	end)
	On("TrainResult", function(stat, pts, gained, newBelt, tired)
		W.Training.Result(stat, pts, gained, newBelt, tired)
	end)
	On("Awaken", function(name, desc, need)
		W.Audio.Play("Transform")
		W.Hud.Flash(Color3.fromRGB(255, 230, 120), 0.7, 1)
		W.Hud.Banner("HIDDEN POTENTIAL AWAKENED: " .. string.upper(tostring(name)), Color3.fromRGB(255, 230, 120), 4)
		W.notify(tostring(desc) .. "  (POT " .. tostring(need) .. ")", Color3.fromRGB(255, 230, 120))
		W.shake = math.max(W.shake, 0.8)
	end)
	Store.OnData(function(d, old)
		if old and old.World ~= d.World then
			W.camPos = nil
		end
	end)

	player.CharacterAdded:Connect(function()
		W.Controls.Reset()
		W.camPos = nil
		if W.Training.Frame.Visible then
			W.Training.Cancel()
		end
	end)
	return W
end

return WorldClient
