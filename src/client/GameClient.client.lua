--[[
	RIFT ASCENSION (Anime Multiverse RPG)  -  CLIENT
	Script type : LocalScript
	Name        : GameClient
	Location    : StarterPlayer > StarterPlayerScripts

	Side-view camera, 2D controls (keyboard, touch, gamepad), pixel-sprite rendering for every
	fighter, HUD, title screen, character creator, intro, menus, training minigames, NPC dialog
	and all visual effects. The client never decides damage or rewards: it sends requests and
	draws what the server reports.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local PromptService = game:GetService("ProximityPromptService")

local Config = require(RS:WaitForChild("Config"))
local Sprites = require(RS:WaitForChild("Sprites"))
local Remotes = RS:WaitForChild("Remotes")
local Net = Remotes:WaitForChild("Net")
local Fn = Remotes:WaitForChild("Fn")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local clock = os.clock
local function serverTime()
	return Workspace:GetServerTimeNow()
end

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

local T = Config.Theme
local FONT = Enum.Font.Arcade
local Data = nil -- latest profile snapshot from the server
local isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled

----------------------------------------------------------------
-- MODALS: anything that takes over the screen (creator, menu, dialog, training...)
-- While one is open, fighting and movement are off and world prompts are hidden.
----------------------------------------------------------------
local Modals = {} -- [name] = true
local function anyModal()
	return next(Modals) ~= nil
end
local onModalChanged -- set by controls: releases held keys
local function setModal(name, on)
	Modals[name] = on or nil
	PromptService.Enabled = not anyModal()
	if onModalChanged then
		onModalChanged()
	end
end

----------------------------------------------------------------
-- SOUND  (Config.Sounds ids are 0 until real audio is chosen; 0 = silent)
----------------------------------------------------------------
local soundFolder = Instance.new("Folder")
soundFolder.Name = "AMRPG_Sounds"
soundFolder.Parent = SoundService
local soundCache = {}
local lastPlayed = {}

local function playSound(name, volume, pitch)
	local id = Config.Sounds[name]
	if not id or id == 0 then
		return
	end
	local t = clock()
	if lastPlayed[name] and t - lastPlayed[name] < 0.05 then
		return -- don't stack the same sound in one frame
	end
	lastPlayed[name] = t
	local s = soundCache[name]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. tostring(id)
		s.Parent = soundFolder
		soundCache[name] = s
	end
	s.Volume = (volume or 1) * Config.SoundVolume.SFX
	s.PlaybackSpeed = pitch or 1
	s:Play()
end

local music = Instance.new("Sound")
music.Name = "Music"
music.Looped = true
music.Parent = soundFolder
local musicName = nil
local function playMusic(name)
	if name == musicName then
		return
	end
	musicName = name
	music:Stop()
	local id = name and Config.Sounds[name]
	if id and id ~= 0 then
		music.SoundId = "rbxassetid://" .. tostring(id)
		music.Volume = Config.SoundVolume.Music
		music:Play()
	end
end

----------------------------------------------------------------
-- UI HELPERS  (one pixel-panel look for every screen, colours from Config.Theme)
----------------------------------------------------------------
local function new(class, props, children)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = o
	end
	if props and props.Parent then
		o.Parent = props.Parent
	end
	return o
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 2) })
end
local function stroke(c, t)
	return new("UIStroke", { Color = c or T.Shadow, Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or T.Text
	props.TextScaled = props.TextScaled ~= false
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.2
	return new("TextLabel", props)
end

-- Pixel button: hard drop shadow that "presses in" on click, click sound.
local function button(props, onClick)
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or T.Text
	props.TextScaled = true
	props.TextStrokeTransparency = 0.4
	props.BackgroundColor3 = props.BackgroundColor3 or T.Button
	props.AutoButtonColor = true
	local b = new("TextButton", props, { corner(2), stroke(T.Shadow, 2) })
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = b })
	local basePos
	b.MouseButton1Down:Connect(function()
		basePos = b.Position
		b.Position = basePos + UDim2.new(0, 1, 0, 2)
	end)
	local function release()
		if basePos then
			b.Position = basePos
			basePos = nil
		end
	end
	b.MouseButton1Up:Connect(release)
	b.MouseLeave:Connect(release)
	b.Activated:Connect(function()
		release()
		playSound("Click", 0.6)
		if onClick then
			onClick()
		end
	end)
	return b
end

local gui = new("ScreenGui", { Name = "AMRPG", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
-- BillboardGuis only render outside a ScreenGui, so world sprites live in their own folder
local worldGui = new("Folder", { Name = "AMRPG_World", Parent = player:WaitForChild("PlayerGui") })
-- the whole UI scales down on small screens (designed for 1280 x 720)
local uiScale = new("UIScale", { Parent = gui })
local function rescale()
	local v = camera.ViewportSize
	uiScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.25)
end
rescale()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local function panel(title, size, z)
	z = z or 10
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = T.Panel, Visible = false, ZIndex = z, Parent = gui }, { corner(2), stroke(T.Border, 3) })
	-- inner bevel line for the pixel-panel look
	new("Frame", { Position = UDim2.new(0, 4, 0, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, ZIndex = z, Parent = f }, { stroke(T.PanelLight, 2) })
	local t = text({ Name = "Title", Position = UDim2.new(0, 0, 0, 8), Size = UDim2.new(1, 0, 0, 32), Text = title, TextColor3 = T.Border, ZIndex = z + 1, Parent = f })
	return f, t
end

local function scroll(parent, pos, size, z)
	local s = new("ScrollingFrame", { Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = T.Border, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = z or 11, Parent = parent })
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	return s
end

local function clearChildren(s)
	for _, c in ipairs(s:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

-- give every descendant at least `z` (frames created by Sprites.Draw start at ZIndex 1)
local function lift(root, z)
	for _, c in ipairs(root:GetDescendants()) do
		if c:IsA("GuiObject") and c.ZIndex < z then
			c.ZIndex = z
		end
	end
end

-- Look table from a model's L_* attributes (players use indexes, enemies/NPCs use names)
local function lookOf(model)
	local look = {}
	for k, v in pairs(model:GetAttributes()) do
		if string.sub(k, 1, 2) == "L_" then
			look[string.sub(k, 3)] = v
		end
	end
	return look
end

local function spriteInputs(model)
	local look = lookOf(model)
	local over = nil
	local hairOverride = model:GetAttribute("HairOverride")
	local tf = model:GetAttribute("Transform")
	if tf and tf ~= "" and typeof(hairOverride) == "Color3" then
		over = { Hair = hairOverride }
	end
	return Sprites.Colors(Config, look, over), Sprites.Options(Config, look, model:GetAttribute("Race"))
end

----------------------------------------------------------------
-- SPRITE RENDERER  (every model tagged "Sprite")
-- Other fighters are drawn on a local "proxy" point that glides after the real position,
-- so server-moved enemies look smooth even when replication is choppy.
----------------------------------------------------------------
local SpriteState = {} -- [model] = state
local myFacing = 1
local localAct, localActUntil = nil, 0
local animClock = 0 -- advances every frame except during hit-stop
local hitStopUntil = 0

local proxyFolder = new("Folder", { Name = "AMRPG_Proxies", Parent = Workspace })
local SPRITE_W, SPRITE_H = 5, 6.5 -- studs (20 x 26 pixels at 0.25)

local function setLocalAct(name, dur)
	localAct, localActUntil = name, clock() + dur
end

local function makeSprite(model)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not root or SpriteState[model] or not model:IsDescendantOf(Workspace) then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local isEnemy = model:GetAttribute("Enemy") == true
	local isNPC = model:GetAttribute("NPC") == true
	local isMe = model == player.Character
	-- players' roots sit 3 studs above the floor; enemy/NPC roots sit at body centre
	local feetOffset = (isEnemy or isNPC) and 0.5 * scale or 0
	local adornee = root
	local proxy = nil
	if not isMe then
		proxy = new("Part", { Name = model.Name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), Position = root.Position, Parent = proxyFolder })
		adornee = proxy
	end
	local bb = new("BillboardGui", {
		Name = "Sprite", Adornee = adornee, Size = UDim2.new(SPRITE_W * scale, 0, SPRITE_H * scale, 0),
		StudsOffset = Vector3.new(0, SPRITE_H * scale / 2 - 3 + feetOffset, 0.5),
		LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 400, Parent = worldGui,
	})
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bb })
	-- nameplate
	local tag = new("BillboardGui", {
		Name = "Tag", Adornee = adornee, Size = UDim2.new(7, 0, 1.6, 0), StudsOffset = Vector3.new(0, SPRITE_H * scale - 3 + feetOffset + 0.9, 0.5),
		LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 140, Enabled = not isMe, Parent = worldGui,
	})
	local nameColor = isEnemy and Color3.fromRGB(255, 120, 120) or (isNPC and T.Accent or Color3.fromRGB(150, 230, 255))
	local nameLbl = text({ Size = UDim2.fromScale(1, 0.55), Text = "", TextColor3 = nameColor, Parent = tag })
	local belt = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.3, 0.08), BorderSizePixel = 0, Visible = false, Parent = tag })
	local barBack = new("Frame", { Size = UDim2.fromScale(0.8, 0.2), Position = UDim2.fromScale(0.1, 0.7), BackgroundColor3 = Color3.fromRGB(30, 20, 30), BorderSizePixel = 0, Visible = not isNPC, Parent = tag }, { stroke(Color3.new(0, 0, 0), 1) })
	local bar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = isEnemy and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(80, 230, 110), BorderSizePixel = 0, Parent = barBack })
	local st = {
		model = model, root = root, proxy = proxy, bb = bb, holder = holder, tag = tag, nameLbl = nameLbl, bar = bar, belt = belt,
		anim = "idle", animStart = animClock, key = "", lastPos = root.Position, vel = Vector3.zero,
		lastHP = model:GetAttribute("HP") or 1, flashUntil = 0, cache = {}, isEnemy = isEnemy, isNPC = isNPC, isMe = isMe,
		nameKey = "",
	}
	SpriteState[model] = st
	local conns = {}
	local function cleanup()
		if SpriteState[model] ~= st then
			return
		end
		SpriteState[model] = nil
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		bb:Destroy()
		tag:Destroy()
		if proxy then
			proxy:Destroy()
		end
	end
	table.insert(conns, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			cleanup()
		end
	end))
	table.insert(conns, root.AncestryChanged:Connect(function()
		if not root:IsDescendantOf(Workspace) then
			cleanup()
		end
	end))
	table.insert(conns, model:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = model:GetAttribute("HP") or 0
		if hp < st.lastHP then
			st.flashUntil = clock() + 0.09
		end
		st.lastHP = hp
	end))
	-- any look / race / form change throws away the cached pose grids
	table.insert(conns, model.AttributeChanged:Connect(function(k)
		if string.sub(k, 1, 2) == "L_" or k == "Race" or k == "Transform" or k == "HairOverride" then
			st.cache = {}
			st.key = ""
		elseif k == "Name" or k == "Level" or k == "Belt" or k == "BeltColor" then
			st.nameKey = ""
		end
	end))
end

CollectionService:GetInstanceAddedSignal("Sprite"):Connect(function(m)
	task.spawn(makeSprite, m)
end)
for _, m in ipairs(CollectionService:GetTagged("Sprite")) do
	task.spawn(makeSprite, m)
end

local function chooseAnim(st, dt)
	local m = st.model
	local p = st.proxy and st.proxy.Position or st.root.Position
	if dt > 0 then
		local v = (p - st.lastPos) / dt
		st.vel = st.vel:Lerp(v, math.clamp(dt * 12, 0, 1))
	end
	st.lastPos = p
	local vel = st.vel
	if st.isMe then
		vel = st.root.AssemblyLinearVelocity
		if localAct and clock() < localActUntil then
			return localAct
		end
	end
	if (m:GetAttribute("HP") or 1) <= 0 and not st.isNPC then
		return "ko"
	end
	local act = m:GetAttribute("Act")
	if act and act ~= "idle" and serverTime() < (m:GetAttribute("ActUntil") or 0) then
		return act
	end
	if m:GetAttribute("Blocking") then
		return "block"
	end
	if m:GetAttribute("Charging") then
		return "charge"
	end
	if st.isEnemy or st.isNPC then
		-- the server tells us when enemies move or leave the ground (cheaper and steadier than guessing)
		if m:GetAttribute("Air") then
			return vel.Y >= 0 and "jump" or "fall"
		end
		return m:GetAttribute("Moving") and "run" or "idle"
	end
	if vel.Y > 4 then
		return "jump"
	elseif vel.Y < -6 then
		return "fall"
	elseif math.abs(vel.X) > 2 then
		return "run"
	end
	return "idle"
end

local function facingOf(st)
	local m = st.model
	if st.isMe then
		return myFacing
	end
	if st.isEnemy or st.isNPC then
		return m:GetAttribute("Facing") or 1
	end
	local lx = st.root.CFrame.LookVector.X
	if math.abs(lx) < 0.2 then
		return m:GetAttribute("Facing") or 1
	end
	return lx >= 0 and 1 or -1
end

local CULL_X = 75 -- sprites further than this from the camera centre are not redrawn
local function renderSprites(dt, camX)
	local t = clock()
	local auraTick = math.floor(t * 10)
	for model, st in pairs(SpriteState) do
		if st.root.Parent then
			-- glide the proxy after the real root
			if st.proxy then
				local target = st.root.Position
				local cur = st.proxy.Position
				if (target - cur).Magnitude > 20 then
					cur = target
				else
					cur = cur:Lerp(target, math.clamp(dt * 18, 0, 1))
				end
				st.proxy.Position = cur
			end
			local px = st.proxy and st.proxy.Position.X or st.root.Position.X
			local visible = st.isMe or not camX or math.abs(px - camX) < CULL_X
			st.bb.Enabled = visible
			if visible then
				local anim = chooseAnim(st, dt)
				if anim ~= st.anim then
					st.anim = anim
					st.animStart = animClock
				end
				local def = Sprites.Anims[anim] or Sprites.Anims.idle
				local idx = math.floor((animClock - st.animStart) * def.Fps)
				if def.Loop then
					idx = idx % #def.Frames + 1
				else
					idx = math.min(idx + 1, #def.Frames)
				end
				local pose = def.Frames[idx]
				local facing = facingOf(st)
				local transform = model:GetAttribute("Transform")
				local auraOn = model:GetAttribute("Charging") or (transform and transform ~= "") or model:GetAttribute("Enraged")
				local flash = t < st.flashUntil
				local key = pose .. facing .. tostring(auraOn and auraTick or "") .. (flash and "f" or "") .. (anim == "windup" and "w" or "")
				if key ~= st.key then
					st.key = key
					local grid = st.cache[pose]
					if not grid then
						local colors, opts = spriteInputs(model)
						grid = Sprites.Build(colors, opts, pose)
						st.cache[pose] = grid
					end
					if auraOn then
						local c = model:GetAttribute("AuraColor")
						if typeof(c) ~= "Color3" then
							c = model:GetAttribute("Enraged") and Color3.fromRGB(255, 50, 50) or Config.Palettes.Aura[model:GetAttribute("L_Aura") or 1] or Config.Palettes.Aura[1]
						end
						grid = Sprites.WithAura(grid, c, auraTick)
					end
					if anim == "windup" then
						grid = Sprites.Tint(grid, Color3.fromRGB(255, 60, 60), 0.35) -- telegraph: enemy glows red before it strikes
					end
					if flash then
						grid = Sprites.Tint(grid, Color3.new(1, 1, 1), 0.75)
					end
					Sprites.Draw(st.holder, grid, facing < 0)
				end
			end
			-- nameplate
			if not st.isMe then
				st.tag.Enabled = visible
				if visible then
					local name = model:GetAttribute("Name") or model.Name
					local lvl = model:GetAttribute("Level")
					local nk = name .. tostring(lvl) .. tostring(model:GetAttribute("Belt"))
					if nk ~= st.nameKey then
						st.nameKey = nk
						st.nameLbl.Text = lvl and (name .. "  Lv" .. lvl) or name
						local bc = model:GetAttribute("BeltColor")
						st.belt.Visible = typeof(bc) == "Color3" and not st.isEnemy and not st.isNPC
						if st.belt.Visible then
							st.belt.BackgroundColor3 = bc
						end
					end
					local hp, mhp = model:GetAttribute("HP") or 1, model:GetAttribute("MaxHP") or 1
					st.bar.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
				end
			end
		end
	end
end

----------------------------------------------------------------
-- HUD
----------------------------------------------------------------
local hud = new("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })

local function bar(parent, pos, size, color, label)
	local back = new("Frame", { Position = pos, Size = size, BackgroundColor3 = Color3.fromRGB(25, 20, 40), BorderSizePixel = 0, Parent = parent }, { stroke(T.Shadow, 3) })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0, Parent = back })
	-- pixel shine strip along the top of the fill
	new("Frame", { Size = UDim2.new(1, 0, 0.25, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, BorderSizePixel = 0, Parent = fill })
	local lbl = text({ Size = UDim2.fromScale(1, 1), Text = label or "", ZIndex = 3, Parent = back })
	return fill, lbl
end

local topLeft = new("Frame", { Position = UDim2.new(0, 16, 0, 16), Size = UDim2.new(0, 330, 0, 108), BackgroundColor3 = T.Panel, BackgroundTransparency = 0.2, Parent = hud }, { corner(2), stroke(T.Border, 2) })
local nameLbl = text({ Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(1, -20, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, Parent = topLeft })
local hpFill, hpLbl = bar(topLeft, UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 22), Color3.fromRGB(80, 220, 100))
local enFill, enLbl = bar(topLeft, UDim2.new(0, 10, 0, 56), UDim2.new(1, -20, 0, 16), Color3.fromRGB(90, 180, 255))
local xpFill, xpLbl = bar(topLeft, UDim2.new(0, 10, 0, 78), UDim2.new(1, -20, 0, 12), Color3.fromRGB(255, 200, 60))
xpLbl.TextSize = 10
local formLbl = text({ Position = UDim2.new(0, 16, 0, 128), Size = UDim2.new(0, 330, 0, 22), Text = "", TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = hud })
local goldLbl = text({ Position = UDim2.new(0, 16, 0, 150), Size = UDim2.new(0, 330, 0, 20), Text = "", TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Left, Parent = hud })

-- combo counter
local comboFrame = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0.25, 0), Size = UDim2.new(0, 220, 0, 120), BackgroundTransparency = 1, Visible = false, Parent = hud })
local comboNum = text({ Size = UDim2.new(1, 0, 0.55, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = comboFrame })
local comboRank = text({ Position = UDim2.fromScale(0, 0.55), Size = UDim2.new(1, 0, 0.45, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = comboFrame })
local comboUntil = 0

-- boss bar
local bossFrame = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.new(0.5, 0, 0, 44), BackgroundTransparency = 1, Visible = false, Parent = hud })
local bossName = text({ Size = UDim2.new(1, 0, 0, 18), Text = "", TextColor3 = Color3.fromRGB(255, 120, 120), Parent = bossFrame })
local bossFill = bar(bossFrame, UDim2.new(0, 0, 0, 22), UDim2.new(1, 0, 0, 18), Color3.fromRGB(230, 50, 60))

-- ability bar
local abilityBar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(0, 5 * 84, 0, 78), BackgroundTransparency = 1, Parent = hud })
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = abilityBar })
local Slots = {}
local Cooldowns = {} -- [abilityId] = { Start, Duration }
local keyNames = { "1", "2", "3", "4", "R" }
for i = 1, 5 do
	local f = new("Frame", { Size = UDim2.new(0, 76, 0, 76), BackgroundColor3 = i == 5 and Color3.fromRGB(90, 30, 60) or T.PanelLight, Parent = abilityBar }, { corner(2), stroke(T.Shadow, 3) })
	local nm = text({ Position = UDim2.new(0, 4, 0, 18), Size = UDim2.new(1, -8, 0, 34), Text = "", TextWrapped = true, Parent = f })
	text({ Position = UDim2.new(0, 4, 0, 2), Size = UDim2.new(0, 20, 0, 16), Text = keyNames[i], TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Visible = not isTouch, Parent = f })
	local cost = text({ Position = UDim2.new(0, 4, 1, -20), Size = UDim2.new(1, -8, 0, 16), Text = "", TextColor3 = Color3.fromRGB(120, 200, 255), Parent = f })
	local cd = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 4, Parent = f })
	local cdTxt = text({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 5, Parent = f })
	Slots[i] = { Frame = f, Name = nm, Cost = cost, Cd = cd, CdTxt = cdTxt }
end

local function slotAbility(i)
	if not Data then
		return nil
	end
	if i == 5 then
		return Data.Ultimate ~= "" and Data.Ultimate or nil
	end
	local id = Data.Equipped[i]
	return id and id ~= "" and id or nil
end

-- notifications
local notifyList = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.new(0.6, 0, 0, 200), BackgroundTransparency = 1, ZIndex = 60, Parent = gui })
new("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = notifyList })
local function notify(msg, color)
	if type(msg) ~= "string" then
		return
	end
	local kids = notifyList:GetChildren()
	if #kids > 6 then -- keep the stack short
		for _, c in ipairs(kids) do
			if c:IsA("TextLabel") then
				c:Destroy()
				break
			end
		end
	end
	local l = text({ Size = UDim2.new(1, 0, 0, 26), Text = msg, TextColor3 = typeof(color) == "Color3" and color or T.Text, ZIndex = 60, Parent = notifyList })
	task.delay(3.5, function()
		if l.Parent then
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.5)
			l:Destroy()
		end
	end)
end

local banner = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.new(0.7, 0, 0, 60), Text = "", Visible = false, ZIndex = 70, Parent = gui })
local bannerToken = 0
local function showBanner(msg, color, dur)
	bannerToken += 1
	local my = bannerToken
	banner.Text = msg
	banner.TextColor3 = color or T.Text
	banner.Visible = true
	banner.Size = UDim2.new(0.9, 0, 0, 80)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.7, 0, 0, 60) }):Play()
	task.delay(dur or 2.2, function()
		if bannerToken == my then
			banner.Visible = false
		end
	end)
end

local koLabel = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.5, 0, 0, 90), Text = "K.O.", TextColor3 = Color3.fromRGB(255, 70, 70), Visible = false, ZIndex = 30, Parent = gui })

-- full-screen colour flash (race reveal, awakening, transformation)
local flashFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 90, Parent = gui })
local function screenFlash(color, strength, time)
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 1 - (strength or 0.7)
	TweenService:Create(flashFrame, TweenInfo.new(time or 0.5), { BackgroundTransparency = 1 }):Play()
end

----------------------------------------------------------------
-- FX  (pixel-styled: blocks, not smooth spheres)
----------------------------------------------------------------
local fxFolder = new("Folder", { Name = "ClientFX", Parent = Workspace })
local shakeAmount = 0
local zoomUntil, zoomAmount = 0, 0

local function fxPart(props)
	props.Anchored = true
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	props.CastShadow = false
	props.Material = props.Material or Enum.Material.Neon
	props.Parent = fxFolder
	return new("Part", props)
end

local function fade(p, t, grow)
	local goal = { Transparency = 1 }
	if grow then
		goal.Size = p.Size * grow
	end
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	task.delay(t, function()
		p:Destroy()
	end)
end

local function floatText(pos, msg, color, big)
	local anchor = fxPart({ Size = Vector3.new(0.2, 0.2, 0.2), Position = pos + Vector3.new(math.random(-10, 10) / 10, 3, 1), Transparency = 1 })
	local bb = new("BillboardGui", { Adornee = anchor, Size = UDim2.new(big and 14 or 6, 0, big and 2.6 or 1.6, 0), LightInfluence = 0, AlwaysOnTop = true, Parent = anchor })
	local l = text({ Size = UDim2.fromScale(1, 1), Text = msg, TextColor3 = color or T.Text, Parent = bb })
	TweenService:Create(anchor, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = anchor.Position + Vector3.new(0, 3, 0) }):Play()
	task.delay(0.6, function()
		TweenService:Create(l, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(1, function()
		anchor:Destroy()
	end)
end

local function sparks(pos, color, n, size)
	for _ = 1, n do
		local s = size or 0.5
		local p = fxPart({ Size = Vector3.new(s, s, s), Position = pos + Vector3.new(0, 0.5, 1), Color = color })
		local dir = Vector3.new(math.random(-10, 10), math.random(-4, 10), 0)
		if dir.Magnitude < 0.1 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit * math.random(3, 7)
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = p.Position + dir, Transparency = 1, Size = Vector3.new(0.1, 0.1, 0.1) }):Play()
		task.delay(0.32, function()
			p:Destroy()
		end)
	end
end

local function myRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function near(pos, dist)
	local r = myRoot()
	return r and typeof(pos) == "Vector3" and (r.Position - pos).Magnitude < (dist or 120)
end

local function hitStop(t)
	hitStopUntil = math.max(hitStopUntil, clock() + t)
end

local Projs = {}
local FX = {}

function FX.Hit(d)
	if not near(d.Pos, 160) then
		return
	end
	local c = d.Color or (d.Crit and Color3.fromRGB(255, 220, 60) or Color3.fromRGB(255, 255, 255))
	sparks(d.Pos, c, d.Small and 2 or (d.Big and 8 or 4), d.Big and 0.7 or 0.45)
	local mine = d.From == player.UserId
	local col = d.Crit and Color3.fromRGB(255, 220, 60) or (mine and Color3.new(1, 1, 1) or Color3.fromRGB(255, 110, 110))
	floatText(d.Pos, (d.Crit and "CRIT " or "") .. tostring(d.Dmg), col, d.Crit or d.Big)
	playSound((d.Big or d.Crit) and "HeavyHit" or "Hit", d.Small and 0.5 or 1, 0.95 + math.random() * 0.1)
	if d.Big and near(d.Pos, 60) then
		shakeAmount = math.max(shakeAmount, 0.35)
	end
	-- hit-stop: a few frames of freeze sell the impact of your own big hits
	if mine and (d.Big or d.Crit) then
		hitStop(d.Big and 0.07 or 0.04)
	end
end

function FX.Text(d)
	if near(d.Pos, 200) then
		floatText(d.Pos, d.Text, d.Color, d.Big)
	end
end

function FX.Parry(d)
	floatText(d.Pos, "PARRY!", Color3.fromRGB(120, 230, 255), true)
	local ring = fxPart({ Size = Vector3.new(2, 2, 0.4), Position = d.Pos + Vector3.new(0, 0, 1), Color = Color3.new(1, 1, 1) })
	fade(ring, 0.3, 4)
	playSound("Parry")
	if near(d.Pos, 40) then
		shakeAmount = math.max(shakeAmount, 0.5)
		hitStop(0.1)
	end
end

function FX.Block(d)
	sparks(d.Pos, Color3.fromRGB(120, 200, 255), 3, 0.4)
	if near(d.Pos, 80) then
		playSound("Block", 0.7)
	end
end

function FX.Proj(d)
	local s = d.Size or 1.2
	local p = fxPart({ Size = Vector3.new(s, s, s), Position = Vector3.new(d.X, d.Y, 0.5), Color = d.Color })
	local core = fxPart({ Size = Vector3.new(s * 0.55, s * 0.55, s * 0.6), Position = p.Position + Vector3.new(0, 0, 0.3), Color = Color3.new(1, 1, 1) })
	Projs[d.Id] = { Part = p, Core = core, X = d.X, Y = d.Y, Dir = d.Dir, Speed = d.Speed, Range = d.Range, T = 0, Color = d.Color }
	if near(p.Position, 100) then
		playSound("KiBlast", 0.7)
	end
end

function FX.ProjReflect(d)
	local pr = Projs[d.Id]
	if pr then
		pr.X, pr.Dir, pr.T = d.X, d.Dir, 0
	end
end

function FX.ProjEnd(d)
	local pr = Projs[d.Id]
	if pr then
		Projs[d.Id] = nil
		sparks(pr.Part.Position, pr.Color, 5, 0.5)
		pr.Part:Destroy()
		pr.Core:Destroy()
	end
end

function FX.Beam(d)
	local mid = d.From + Vector3.new(d.Dir * d.Length / 2, 0, 0.4)
	local outer = fxPart({ Size = Vector3.new(d.Length, d.Width, 1), Position = mid, Color = d.Color, Transparency = 0.15 })
	local inner = fxPart({ Size = Vector3.new(d.Length, d.Width * 0.45, 1.2), Position = mid + Vector3.new(0, 0, 0.2), Color = Color3.new(1, 1, 1) })
	local head = fxPart({ Size = Vector3.new(d.Width * 1.4, d.Width * 1.4, 1.3), Position = d.From + Vector3.new(0, 0, 0.5), Color = d.Color })
	if near(d.From, 120) then
		playSound("Beam")
		if d.Ultimate then
			shakeAmount = math.max(shakeAmount, 0.8)
		end
	end
	task.delay(d.Time, function()
		fade(outer, 0.2)
		fade(inner, 0.2)
		fade(head, 0.2)
	end)
end

function FX.Nova(d)
	local r = d.Radius
	local box = fxPart({ Size = Vector3.new(1, 1, 1), Position = d.Pos + Vector3.new(0, 0, 0.5), Color = d.Color, Transparency = 0.2 })
	TweenService:Create(box, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(r * 2, r * 2, 1) }):Play()
	task.delay(0.25, function()
		fade(box, 0.25)
	end)
	sparks(d.Pos, d.Color, 10, 0.8)
	if near(d.Pos, 60) then
		shakeAmount = math.max(shakeAmount, 0.6)
	end
end

function FX.Rush(d)
	local from, to = d.From, d.To
	local len = math.max(0.5, (to - from).Magnitude)
	local trail = fxPart({ Size = Vector3.new(len, 1.2, 0.3), CFrame = CFrame.new((from + to) / 2 + Vector3.new(0, 0, 0.3)), Color = d.Color, Transparency = 0.3 })
	fade(trail, 0.25)
	if d.Vanish then
		sparks(from, d.Color, 6, 0.6)
		sparks(to, d.Color, 6, 0.6)
	end
	if near(from, 80) then
		playSound("Dash", 0.6)
	end
end

function FX.Barrier(d)
	local m = d.Model
	local root = m and m:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local b = fxPart({ Size = Vector3.new(6, 7, 0.5), Position = root.Position, Color = d.Color, Transparency = 0.55 })
	local t0 = clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if clock() - t0 > d.Time or not root.Parent then
			conn:Disconnect()
			fade(b, 0.2)
			return
		end
		b.Position = root.Position + Vector3.new(0, 0, 0.8)
	end)
end

function FX.Transform(d)
	local m = d.Model
	local root = m and m:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local pillar = fxPart({ Size = Vector3.new(6, 40, 1), Position = root.Position + Vector3.new(0, 17, 0.6), Color = d.Color, Transparency = 0.2 })
	fade(pillar, 0.8)
	sparks(root.Position, d.Color, 16, 0.8)
	floatText(root.Position + Vector3.new(0, 3, 0), d.Name .. "!", d.Color, true)
	if near(root.Position, 80) then
		shakeAmount = math.max(shakeAmount, 1)
		playSound("Transform")
	end
	if m == player.Character then
		screenFlash(d.Color, 0.5, 0.6)
	end
end

function FX.LevelUp(d)
	local root = d.Model and d.Model:FindFirstChild("HumanoidRootPart")
	if root then
		local pillar = fxPart({ Size = Vector3.new(4, 30, 1), Position = root.Position + Vector3.new(0, 12, 0.6), Color = Color3.fromRGB(255, 230, 120), Transparency = 0.3 })
		fade(pillar, 0.9)
		floatText(root.Position + Vector3.new(0, 3, 0), "LEVEL UP!", Color3.fromRGB(255, 230, 120), true)
	end
end

function FX.Warn(d)
	local m = d.Owner
	local root = m and m:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local p = root.Position
	local box
	if d.Kind == "Beam" then
		box = fxPart({ Size = Vector3.new(d.Length, 4, 0.2), Position = Vector3.new(p.X + d.Dir * d.Length / 2, p.Y, 0.2), Color = d.Color or Color3.fromRGB(255, 40, 40), Transparency = 0.6 })
	elseif d.Kind == "Ground" then
		box = fxPart({ Size = Vector3.new(d.Length, 1, 6), Position = Vector3.new(p.X, 0.5, 0), Color = d.Color or Color3.fromRGB(255, 40, 40), Transparency = 0.5 })
	else
		local r = (d.Radius or 8) * 2
		box = fxPart({ Size = Vector3.new(r, r, 0.2), Position = Vector3.new(p.X, p.Y, 0.2), Color = d.Color or Color3.fromRGB(255, 40, 40), Transparency = 0.65 })
	end
	-- blink to tell players to dodge/parry
	task.spawn(function()
		local t0 = clock()
		while clock() - t0 < d.Time and box.Parent do
			box.Transparency = (box.Transparency > 0.6) and 0.45 or 0.75
			task.wait(0.1)
		end
		box:Destroy()
	end)
end

function FX.Shake(d)
	if near(d.Pos, 120) then
		shakeAmount = math.max(shakeAmount, d.Power or 0.6)
	end
end

function FX.Ultimate(d)
	local root = d.Model and d.Model:FindFirstChild("HumanoidRootPart")
	if root and near(root.Position, 120) then
		playSound("Ultimate")
		-- quick cinematic push-in on whoever is casting
		zoomUntil = clock() + 0.9
		zoomAmount = d.Model == player.Character and 0.72 or 0.85
		local strip = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.5, 0.3), Size = UDim2.new(1.2, 0, 0, 70), BackgroundColor3 = Color3.fromRGB(15, 10, 25), BorderSizePixel = 0, ZIndex = 25, Parent = gui })
		text({ Size = UDim2.fromScale(1, 1), Text = string.upper(d.Name), TextColor3 = d.Color, ZIndex = 26, Parent = strip })
		TweenService:Create(strip, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.3) }):Play()
		task.delay(0.9, function()
			TweenService:Create(strip, TweenInfo.new(0.2), { Position = UDim2.fromScale(1.6, 0.3) }):Play()
			task.wait(0.25)
			strip:Destroy()
		end)
	end
end

function FX.KO(d)
	sparks(d.Pos, Color3.fromRGB(255, 255, 255), d.Boss and 30 or 10, d.Boss and 1 or 0.6)
	if d.Boss then
		floatText(d.Pos, "K.O.!", Color3.fromRGB(255, 230, 80), true)
		if near(d.Pos, 100) then
			shakeAmount = 1.2
			hitStop(0.15)
		end
	end
end

----------------------------------------------------------------
-- CONTROLS
----------------------------------------------------------------
local held = {}
local stunUntil, koUntil, dashUntil, knockUntil = 0, 0, 0, 0
local knockVel = Vector3.zero
local lastDashLocal = 0
local doubleJumped = false
local blocking, charging = false, false
local touchMove = 0
local padMove = 0

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function canControl()
	return Data and Data.Created and not anyModal() and clock() > stunUntil and clock() > koUntil
end

local function faceNow(dir)
	myFacing = dir
	local r = myRoot()
	if r then
		local p = r.Position
		r.CFrame = CFrame.lookAt(p, p + Vector3.new(dir, 0, 0))
	end
end

local function doJump()
	local h = humanoid()
	local r = myRoot()
	if not h or not r or not canControl() or blocking or charging then
		return
	end
	if h.FloorMaterial ~= Enum.Material.Air then
		h.Jump = true
		doubleJumped = false
		playSound("Jump", 0.5)
	elseif not doubleJumped then
		doubleJumped = true -- anime double jump
		local v = r.AssemblyLinearVelocity
		r.AssemblyLinearVelocity = Vector3.new(v.X, 58, 0)
		sparks(r.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(220, 240, 255), 4, 0.4)
		playSound("Jump", 0.5, 1.2)
	end
end

local lightChainLocal, lastLightLocal = 0, 0
local function doLight()
	if not canControl() or blocking or charging then
		return
	end
	faceNow(myFacing)
	Net:FireServer("Light", myFacing)
	local t = clock()
	local h = humanoid()
	if h and h.FloorMaterial == Enum.Material.Air then
		setLocalAct("air", 0.2)
	else
		lightChainLocal = (t - lastLightLocal < Config.Melee.Light.ChainWindow) and (lightChainLocal % 4 + 1) or 1
		setLocalAct("light" .. lightChainLocal, 0.2)
	end
	lastLightLocal = t
end

local function doHeavy()
	if not canControl() or blocking or charging then
		return
	end
	Net:FireServer("Heavy", myFacing)
	setLocalAct(lightChainLocal >= 2 and "launcher" or "heavy", 0.32)
	lightChainLocal = 0
end

local function doDash()
	if not canControl() or charging then
		return
	end
	local t = clock()
	if t - lastDashLocal < Config.DashCooldown then
		return
	end
	local en = player.Character and player.Character:GetAttribute("EN") or 0
	if en < Config.DashCost then
		return
	end
	lastDashLocal = t
	local dir = myFacing
	local moveDir = (held.Right and 1 or 0) - (held.Left and 1 or 0) + touchMove + padMove
	if moveDir ~= 0 then
		dir = moveDir > 0 and 1 or -1
	end
	faceNow(dir)
	local spd = 75 + (Data and Data.Eff.SPD or 0) * 0.6
	dashUntil = t + 0.17 * ((Data and Data.Race == "Wraith") and 1.4 or 1)
	knockVel = Vector3.new(dir * spd, 0, 0)
	Net:FireServer("Dash", dir)
	setLocalAct("dash", 0.18)
	playSound("Dash", 0.6)
	local r = myRoot()
	if r then
		sparks(r.Position, Color3.fromRGB(220, 240, 255), 5, 0.5)
	end
end

local function setBlock(on)
	if on and not canControl() then
		return
	end
	if blocking ~= on then
		blocking = on
		Net:FireServer("Block", on, myFacing)
	end
end

local function setCharge(on)
	if on and not canControl() then
		return
	end
	if charging ~= on then
		charging = on
		Net:FireServer("Charge", on)
	end
end

-- opening any screen lets go of everything (no stuck "walking right" after closing the menu)
onModalChanged = function()
	if anyModal() then
		held.Left, held.Right = false, false
		touchMove, padMove = 0, 0
		setBlock(false)
		setCharge(false)
	end
end

local function useSlot(i)
	if not canControl() or blocking or charging then
		return
	end
	local id = slotAbility(i)
	if not id then
		return
	end
	local cd = Cooldowns[id]
	if cd and clock() < cd.Start + cd.Duration then
		return
	end
	if i == 5 then
		Net:FireServer("Ultimate", myFacing)
	else
		Net:FireServer("Ability", i, myFacing)
	end
	local ab = Config.Abilities[id]
	setLocalAct((ab.Kind == "Rush" or ab.Kind == "Teleport") and "rush" or "cast", (ab.Windup or 0.1) + 0.25)
end

local function doTransform()
	if canControl() then
		Net:FireServer("Transform")
	end
end

local Menu -- forward (built later)
local function toggleMenu()
	if Data and Data.Created and Menu and (not anyModal() or Modals.Menu) then
		Menu.Toggle()
	end
end

local keyActions = {
	[Config.Keys.Jump] = doJump, [Enum.KeyCode.W] = doJump, [Enum.KeyCode.Up] = doJump,
	[Config.Keys.Light] = doLight, [Enum.KeyCode.J] = doLight,
	[Config.Keys.Heavy] = doHeavy, [Enum.KeyCode.K] = doHeavy,
	[Config.Keys.Dash] = doDash, [Enum.KeyCode.L] = doDash,
	[Config.Keys.Transform] = doTransform, [Config.Keys.Menu] = toggleMenu,
	[Config.Keys.Ability1] = function() useSlot(1) end,
	[Config.Keys.Ability2] = function() useSlot(2) end,
	[Config.Keys.Ability3] = function() useSlot(3) end,
	[Config.Keys.Ability4] = function() useSlot(4) end,
	[Config.Keys.Ultimate] = function() useSlot(5) end,
	-- gamepad
	[Enum.KeyCode.ButtonA] = doJump, [Enum.KeyCode.ButtonX] = doLight, [Enum.KeyCode.ButtonY] = doHeavy,
	[Enum.KeyCode.ButtonB] = doDash, [Enum.KeyCode.ButtonR1] = function() useSlot(1) end,
	[Enum.KeyCode.ButtonL1] = function() useSlot(2) end, [Enum.KeyCode.DPadUp] = function() useSlot(3) end,
	[Enum.KeyCode.DPadDown] = function() useSlot(4) end, [Enum.KeyCode.ButtonL3] = function() useSlot(5) end,
	[Enum.KeyCode.ButtonR3] = doTransform, [Enum.KeyCode.ButtonSelect] = toggleMenu,
}

-- other systems (title screen, training minigames) can claim keys first; return true to swallow
local inputHooks = {}

UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, hook in ipairs(inputHooks) do
		if hook(input) then
			return
		end
	end
	local k = input.KeyCode
	if k == Config.Keys.Left or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
		held.Left = not anyModal()
	elseif k == Config.Keys.Right or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
		held.Right = not anyModal()
	elseif k == Config.Keys.Block or k == Enum.KeyCode.ButtonL2 then
		setBlock(true)
	elseif k == Config.Keys.Charge or k == Enum.KeyCode.ButtonR2 then
		setCharge(true)
	elseif keyActions[k] then
		keyActions[k]()
	end
end)

UIS.InputEnded:Connect(function(input)
	local k = input.KeyCode
	if k == Config.Keys.Left or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
		held.Left = false
	elseif k == Config.Keys.Right or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
		held.Right = false
	elseif k == Config.Keys.Block or k == Enum.KeyCode.ButtonL2 then
		setBlock(false)
	elseif k == Config.Keys.Charge or k == Enum.KeyCode.ButtonR2 then
		setCharge(false)
	end
end)

UIS.InputChanged:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local x = input.Position.X
		padMove = (math.abs(x) > 0.3 and not anyModal()) and (x > 0 and 1 or -1) or 0
	end
end)

-- losing window focus releases keys (alt-tab while holding D)
UIS.WindowFocusReleased:Connect(function()
	held.Left, held.Right = false, false
	setBlock(false)
	setCharge(false)
end)

-- touch controls
local touchPad
if UIS.TouchEnabled then
	touchPad = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = hud })
	local function touchBtn(label, pos, size, onDown, onUp, color)
		local b = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, Text = label, Font = FONT, TextScaled = true,
			TextColor3 = T.Text, BackgroundColor3 = color or T.Button, BackgroundTransparency = 0.25, Parent = touchPad,
		}, { corner(40), stroke(T.Shadow, 3) })
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				onDown()
			end
		end)
		b.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch and onUp then
				onUp()
			end
		end)
		return b
	end
	local S = UDim2.new(0, 74, 0, 74)
	local s = UDim2.new(0, 56, 0, 56)
	touchBtn("<", UDim2.new(0, 70, 1, -90), S, function() touchMove = -1 end, function() if touchMove == -1 then touchMove = 0 end end)
	touchBtn(">", UDim2.new(0, 160, 1, -90), S, function() touchMove = 1 end, function() if touchMove == 1 then touchMove = 0 end end)
	touchBtn("HIT", UDim2.new(1, -90, 1, -90), UDim2.new(0, 86, 0, 86), doLight, nil, Color3.fromRGB(200, 70, 60))
	touchBtn("HVY", UDim2.new(1, -185, 1, -70), S, doHeavy, nil, Color3.fromRGB(200, 120, 40))
	touchBtn("JMP", UDim2.new(1, -90, 1, -185), S, doJump, nil, Color3.fromRGB(60, 140, 220))
	touchBtn("DSH", UDim2.new(1, -170, 1, -160), s, doDash)
	touchBtn("BLK", UDim2.new(1, -255, 1, -60), s, function() setBlock(true) end, function() setBlock(false) end, Color3.fromRGB(70, 90, 160))
	touchBtn("KI", UDim2.new(0, 115, 1, -175), s, function() setCharge(true) end, function() setCharge(false) end, Color3.fromRGB(200, 180, 60))
	touchBtn("T", UDim2.new(1, -40, 0.42, 0), s, doTransform, nil, Color3.fromRGB(220, 180, 40))
	-- tap the ability bar slots
	for i, slot in ipairs(Slots) do
		local b = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 6, Parent = slot.Frame })
		b.Activated:Connect(function()
			useSlot(i)
		end)
	end
	abilityBar.Size = UDim2.new(0, 5 * 64, 0, 60)
	for _, slot in ipairs(Slots) do
		slot.Frame.Size = UDim2.new(0, 58, 0, 58)
	end
	abilityBar.Position = UDim2.new(0.5, 0, 1, -8)
end

----------------------------------------------------------------
-- CLOUDS: the server builds them, each client drifts them locally (no network cost)
----------------------------------------------------------------
local cloudSets = {} -- { { model, x0, x1 } }
local function collectClouds()
	cloudSets = {}
	local worlds = Workspace:FindFirstChild("Worlds")
	if not worlds then
		return
	end
	for _, w in ipairs(Config.Worlds) do
		local folder = worlds:FindFirstChild(w.Id)
		local clouds = folder and folder:FindFirstChild("Clouds")
		if clouds and w.Kind ~= "soon" then
			local x0, x1 = Config.WorldBounds(w.Id)
			for i, m in ipairs(clouds:GetChildren()) do
				if m:IsA("Model") then
					table.insert(cloudSets, { Model = m, X0 = x0 - 60, X1 = x1 + 60, Speed = 1 + (i % 3) * 0.6 })
				end
			end
		end
	end
end
-- worlds can stream in late, so look again now and then (cheap: a few dozen models)
task.spawn(function()
	task.wait(2)
	while true do
		collectClouds()
		task.wait(15)
	end
end)

local function driftClouds(dt, camX)
	for _, c in ipairs(cloudSets) do
		local m = c.Model
		if m.Parent then
			local piv = m:GetPivot()
			if not camX or math.abs(piv.Position.X - camX) < 260 then
				local x = piv.Position.X + c.Speed * dt
				if x > c.X1 then
					x = c.X0
				end
				m:PivotTo(piv + Vector3.new(x - piv.Position.X, 0, 0))
			end
		end
	end
end

----------------------------------------------------------------
-- PER-FRAME: movement, z-lock, camera, sprites
----------------------------------------------------------------
local camPos = nil
local camX = nil
local cameraOverride = nil -- function(dt) -> CFrame, used by the title screen

local function currentWorld()
	if Data and Data.World and Config.WorldById(Data.World) then
		return Data.World
	end
	local r = myRoot()
	return r and Config.WorldAt(r.Position.X) or "Nexus"
end

RunService:BindToRenderStep("AMRPG", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local h, r = humanoid(), myRoot()
	local t = clock()
	if t >= hitStopUntil then
		animClock += dt
	end
	if h and r then
		-- keep everyone on the 2D plane
		local p = r.Position
		if math.abs(p.Z) > 0.02 then
			r.CFrame = r.CFrame - Vector3.new(0, 0, p.Z)
		end
		local v = r.AssemblyLinearVelocity
		if math.abs(v.Z) > 0.01 then
			r.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
		end
		if h.FloorMaterial ~= Enum.Material.Air then
			doubleJumped = false
		end
		local dir = 0
		if canControl() and not blocking and not charging then
			dir = (held.Right and 1 or 0) - (held.Left and 1 or 0) + touchMove + padMove
			dir = math.clamp(dir, -1, 1)
		end
		if dir ~= 0 then
			myFacing = dir
		end
		if t < dashUntil then
			r.AssemblyLinearVelocity = Vector3.new(knockVel.X, math.max(v.Y, 0), 0)
			h:Move(Vector3.zero, false)
		elseif t < knockUntil then
			r.AssemblyLinearVelocity = Vector3.new(knockVel.X, r.AssemblyLinearVelocity.Y, 0)
			knockVel = knockVel * math.exp(-6 * dt)
			h:Move(Vector3.zero, false)
		else
			h:Move(Vector3.new(dir, 0, 0), false)
		end
		h.AutoRotate = false
		local lx = r.CFrame.LookVector.X
		if math.abs(lx) < 0.95 or (lx > 0) ~= (myFacing > 0) then
			r.CFrame = CFrame.lookAt(r.Position, r.Position + Vector3.new(myFacing, 0, 0))
		end
	end
	-- camera
	camera.CameraType = Enum.CameraType.Scriptable
	local fov = Config.Camera.FieldOfView
	if t < zoomUntil then
		fov *= zoomAmount
	end
	camera.FieldOfView = camera.FieldOfView + (fov - camera.FieldOfView) * math.clamp(dt * 10, 0, 1)
	if cameraOverride then
		camera.CFrame = cameraOverride(dt)
		camX = camera.CFrame.Position.X
	elseif r then
		local target = r.Position + Vector3.new(myFacing * Config.Camera.LookAhead, Config.Camera.Height, 0)
		-- keep the view inside the current world so nobody sees the void past the walls
		local ok, x0, x1 = pcall(Config.WorldBounds, currentWorld())
		if ok and x0 then
			local halfH = Config.Camera.Distance * math.tan(math.rad(camera.FieldOfView / 2))
			local vp = camera.ViewportSize
			local halfW = halfH * (vp.Y > 0 and vp.X / vp.Y or 16 / 9)
			if x1 - x0 > halfW * 2 then
				target = Vector3.new(math.clamp(target.X, x0 + halfW, x1 - halfW), target.Y, target.Z)
			else
				target = Vector3.new((x0 + x1) / 2, target.Y, target.Z)
			end
		end
		if not camPos or (camPos - target).Magnitude > 80 then
			camPos = target
		end
		camPos = camPos:Lerp(target, math.clamp(dt * Config.Camera.Smooth, 0, 1))
		local shake = Vector3.zero
		if shakeAmount > 0.01 then
			shake = Vector3.new(math.random(-10, 10), math.random(-10, 10), 0) / 10 * shakeAmount
			shakeAmount *= math.exp(-dt * 9)
		end
		camera.CFrame = CFrame.lookAt(camPos + Vector3.new(0, 0, Config.Camera.Distance) + shake, camPos + shake)
		camX = camPos.X
	end
	-- client-side projectile visuals
	for id, pr in pairs(Projs) do
		local step = pr.Speed * dt
		pr.X += pr.Dir * step
		pr.T += step
		if pr.T > pr.Range + 10 then
			Projs[id] = nil
			pr.Part:Destroy()
			pr.Core:Destroy()
		else
			pr.Part.Position = Vector3.new(pr.X, pr.Y, 0.5)
			pr.Core.Position = Vector3.new(pr.X, pr.Y, 0.8)
		end
	end
	driftClouds(dt, camX)
	renderSprites(dt, camX)
end)

-- menu button + stat point badge (built here so the HUD loop can update the badge)
local menuBtn = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.new(0, 120, 0, 36), Text = isTouch and "MENU" or "MENU [M]", Parent = hud }, function()
	toggleMenu()
end)
local badge = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 26, 0, 26), BackgroundColor3 = Color3.fromRGB(230, 50, 70), Visible = false, ZIndex = 3, Parent = menuBtn }, { corner(13), stroke(T.Shadow, 2) })
local badgeLbl = text({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 4, Parent = badge })
if not isTouch then
	text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 58), Size = UDim2.new(0, 380, 0, 16), Text = "A/D move  SPACE jump x2  Z light  X heavy  C block", TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, Parent = hud })
	text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 76), Size = UDim2.new(0, 380, 0, 16), Text = "SHIFT dash  1-4 skills  R ultimate  Q charge  T transform", TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, Parent = hud })
end

-- HUD refresh (10 Hz is plenty)
local function refreshHud()
	local c = player.Character
	if not (Data and c) then
		return
	end
	local hp, mhp = c:GetAttribute("HP") or 0, c:GetAttribute("MaxHP") or 1
	local en, men = c:GetAttribute("EN") or 0, c:GetAttribute("MaxEN") or 1
	hpFill.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
	hpLbl.Text = "HP " .. math.floor(hp) .. " / " .. math.floor(mhp)
	enFill.Size = UDim2.fromScale(math.clamp(en / men, 0, 1), 1)
	enLbl.Text = "KI " .. math.floor(en)
	xpFill.Size = UDim2.fromScale(math.clamp(Data.XP / math.max(1, Data.XPNext), 0, 1), 1)
	xpLbl.Text = Data.XP .. " / " .. Data.XPNext .. " XP"
	local race = Config.Races[Data.Race]
	nameLbl.Text = (Data.Name or "?") .. "  Lv " .. Data.Level .. "  " .. Data.Race
	nameLbl.TextColor3 = race and Config.Rarities[race.Rarity].Color or T.Text
	local tf = c:GetAttribute("Transform")
	formLbl.Text = (tf and tf ~= "") and ("FORM: " .. tf) or ("POWER " .. Data.Power .. "   " .. (Data.Belt or ""))
	goldLbl.Text = "GOLD " .. Data.Gold .. "   RACE SPINS " .. Data.RaceSpins
	badge.Visible = Data.StatPoints > 0
	badgeLbl.Text = Data.StatPoints > 99 and "99+" or tostring(Data.StatPoints)
	for i, slot in ipairs(Slots) do
		local id = slotAbility(i)
		local ab = id and Config.Abilities[id]
		slot.Name.Text = ab and ab.Name or "-"
		slot.Cost.Text = ab and (math.floor(ab.Cost) .. " KI") or ""
		slot.Frame.BackgroundTransparency = (ab and en < ab.Cost) and 0.55 or 0
		local cd = id and Cooldowns[id]
		if cd and clock() < cd.Start + cd.Duration then
			local left = cd.Start + cd.Duration - clock()
			slot.Cd.Size = UDim2.fromScale(1, left / cd.Duration)
			slot.CdTxt.Text = string.format("%.1f", left)
		else
			slot.Cd.Size = UDim2.fromScale(1, 0)
			slot.CdTxt.Text = ""
		end
	end
	comboFrame.Visible = clock() < comboUntil
	-- boss bar: nearest boss in view
	local r = myRoot()
	local best, bd = nil, 90
	if r then
		for m, st in pairs(SpriteState) do
			if m:GetAttribute("Boss") and (m:GetAttribute("HP") or 0) > 0 then
				local d = (st.root.Position - r.Position).Magnitude
				if d < bd then
					best, bd = m, d
				end
			end
		end
	end
	bossFrame.Visible = best ~= nil
	if best then
		bossName.Text = (best:GetAttribute("Name") or "?") .. "  Lv" .. (best:GetAttribute("Level") or "?") .. (best:GetAttribute("Enraged") and "  [ENRAGED]" or "")
		bossFill.Size = UDim2.fromScale(math.clamp((best:GetAttribute("HP") or 0) / (best:GetAttribute("MaxHP") or 1), 0, 1), 1)
	end
end
task.spawn(function()
	while true do
		task.wait(0.1)
		local ok, err = pcall(refreshHud)
		if not ok then
			warn("[AMRPG] HUD: " .. tostring(err))
		end
	end
end)

----------------------------------------------------------------
-- SCREEN FLOW:  title -> creator (new players) -> intro story (once) -> game
----------------------------------------------------------------
local titleDone = false
local welcomePending = false
local route -- forward

-- local copy of the server's name rules, so most mistakes are caught instantly
local function localNameCheck(raw)
	local name = raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	local R = Config.NameRules
	if #name == 0 then
		return false, "Type a name"
	elseif #name < R.Min then
		return false, "Name needs at least " .. R.Min .. " characters"
	elseif #name > R.Max then
		return false, "Name can be at most " .. R.Max .. " characters"
	elseif not name:match(R.Pattern) then
		return false, "Only letters, numbers, spaces, _ and -"
	elseif not name:match("%a") then
		return false, "Name needs at least one letter"
	end
	return true, name
end

-- draws a look into a frame (used by the title screen, creator and intro)
local function drawLook(frame, look, race, pose, auraSeed, mirror)
	local grid = Sprites.Build(Sprites.Colors(Config, look), Sprites.Options(Config, look, race), pose)
	if auraSeed then
		grid = Sprites.WithAura(grid, Config.Palettes.Aura[look.Aura or 1] or Config.Palettes.Aura[1], auraSeed)
	end
	Sprites.Draw(frame, grid, mirror)
end

local function randomLook()
	local look = {}
	for _, f in ipairs(Config.AppearanceFields) do
		look[f[1]] = math.random(1, #Config.FieldList(f[3]))
	end
	-- keep "None" accessory and the default body reasonably common
	if math.random() < 0.35 then
		look.Accessory = 1
	end
	return look
end

----------------------------------------------------------------
-- TITLE SCREEN
----------------------------------------------------------------
local Title = {}
do
	local f = new("Frame", { Name = "Title", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 80, Parent = gui })
	-- letterbox bars over the slowly panning world
	new("Frame", { Size = UDim2.new(1, 0, 0.22, 0), BackgroundColor3 = T.Shadow, BorderSizePixel = 0, ZIndex = 80, Parent = f })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0.22, 0), BackgroundColor3 = T.Shadow, BorderSizePixel = 0, ZIndex = 80, Parent = f })
	new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Panel, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 80, Parent = f })
	-- title with a hard pixel drop shadow
	local name = string.upper(Config.GameName)
	text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 5, 0.33, 5), Size = UDim2.new(0.8, 0, 0, 96), Text = name, TextColor3 = T.Shadow, TextStrokeTransparency = 1, ZIndex = 81, Parent = f })
	local titleLbl = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.new(0.8, 0, 0, 96), Text = name, TextColor3 = T.Accent, ZIndex = 82, Parent = f })
	text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0.7, 0, 0, 26), Text = Config.Tagline or "", TextColor3 = T.Border, ZIndex = 82, Parent = f })
	local prompt = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.new(0.5, 0, 0, 30), Text = isTouch and "TAP TO START" or "PRESS ANY KEY", ZIndex = 82, Parent = f })
	text({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -8), Size = UDim2.new(0, 200, 0, 16), Text = "v" .. tostring(Config.Version), TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 82, Parent = f })
	-- two sparring fighters
	local fighters = {}
	for i = 1, 2 do
		local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (i == 1 and -1 or 1) * 70, 0.76, 0), Size = UDim2.new(0, 100, 0, 130), BackgroundTransparency = 1, ZIndex = 83, Parent = f })
		local races = Config.RaceOrder
		fighters[i] = { Frame = box, Look = randomLook(), Race = races[math.random(1, #races)] }
	end
	local poses = { { "idle1", "idle2" }, { "punch1", "idle1" }, { "kick", "idle2" }, { "heavy", "idle1" }, { "cast", "charge" } }
	local step = 0
	local hitArea = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 90, Parent = f })
	local function dismiss()
		if titleDone or not f.Visible then
			return
		end
		if not Data then
			prompt.Text = "LOADING..."
			return
		end
		playSound("Click")
		titleDone = true
		f.Visible = false
		cameraOverride = nil
		route()
	end
	hitArea.Activated:Connect(dismiss)
	table.insert(inputHooks, function(input)
		if f.Visible and not titleDone then
			if input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType == Enum.UserInputType.Gamepad1 then
				dismiss()
			end
			return true
		end
		return false
	end)
	-- slow camera drift across the hub behind the title
	local t0 = clock()
	cameraOverride = function()
		local x0 = Config.WorldX0("Nexus")
		local tt = clock() - t0
		local x = x0 + math.sin(tt * 0.08) * 90
		local c = Vector3.new(x, 14, 0)
		return CFrame.lookAt(c + Vector3.new(0, 0, Config.Camera.Distance * 1.3), c)
	end
	task.spawn(function()
		while f.Parent and not titleDone do
			step += 1
			local p = poses[math.floor(step / 4) % #poses + 1]
			for i, fi in ipairs(fighters) do
				local pose = (i == 1) == (step % 2 == 0) and p[1] or p[2]
				local ok = pcall(drawLook, fi.Frame, fi.Look, fi.Race, pose, pose == "charge" and step or nil, i == 2)
				if ok then
					lift(fi.Frame, 83)
				end
			end
			prompt.TextTransparency = (step % 4 < 2) and 0 or 0.6
			titleLbl.Rotation = math.sin(step * 0.3) * 1.2
			task.wait(0.22)
		end
	end)
	Title.Frame = f
	playMusic("Music_Title")
end

----------------------------------------------------------------
-- RACE REVEAL (roulette, then a big moment for Epic or better)
----------------------------------------------------------------
local revealing = false
local function raceReveal(result, onDone)
	local race = Config.Races[result]
	if not race then
		if onDone then
			onDone()
		end
		return
	end
	revealing = true
	setModal("Reveal", true)
	local back = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 85, Parent = gui })
	local lbl = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0.6, 0, 0, 80), Text = "", ZIndex = 86, Parent = back })
	local sub = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.new(0.6, 0, 0, 30), Text = "", ZIndex = 86, Parent = back })
	task.spawn(function()
		local order = Config.RaceOrder
		for i = 1, 20 do
			local id = order[math.random(1, #order)]
			lbl.Text = string.upper(id)
			lbl.TextColor3 = Config.Rarities[Config.Races[id].Rarity].Color
			playSound("RaceRoll", 0.5, 1 + i * 0.02)
			task.wait(0.035 + i * 0.009)
		end
		local rar = Config.Rarities[race.Rarity]
		lbl.Text = string.upper(result)
		lbl.TextColor3 = rar.Color
		sub.Text = race.Rarity .. "  -  " .. race.Passive
		sub.TextColor3 = rar.Color
		playSound("RaceReveal")
		local hold = 1.3
		if rar.Order >= 4 then
			-- Epic and above: flash, a burst of pixels and a loud callout
			hold = 2.6
			screenFlash(rar.Color, 0.9, 1.2)
			shakeAmount = math.max(shakeAmount, 1)
			text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.new(0.6, 0, 0, 44), Text = "!! " .. string.upper(race.Rarity) .. " !!", TextColor3 = rar.Color, ZIndex = 86, Parent = back })
			for _ = 1, 36 do
				local px = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0, 10, 0, 10), BackgroundColor3 = math.random() < 0.5 and rar.Color or Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 87, Parent = back })
				local a = math.random() * math.pi * 2
				local d = 0.15 + math.random() * 0.3
				TweenService:Create(px, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5 + math.cos(a) * d, 0.45 + math.sin(a) * d * 1.6), BackgroundTransparency = 1 }):Play()
			end
			lbl.Size = UDim2.new(0.9, 0, 0, 120)
			TweenService:Create(lbl, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.new(0.6, 0, 0, 80) }):Play()
		end
		task.wait(hold)
		back:Destroy()
		revealing = false
		setModal("Reveal", false)
		if onDone then
			onDone()
		end
	end)
end

----------------------------------------------------------------
-- CHARACTER CREATOR  (also the Stylist's restyle screen)
----------------------------------------------------------------
local Creator = {}
do
	local Z = 40
	local f, titleLbl = panel("CREATE YOUR FIGHTER", UDim2.new(0, 820, 0, 570), Z)
	local mode = "create" -- or "restyle"
	local look = table.clone(Config.DefaultAppearance)
	-- preview
	local previewBox = new("Frame", { Position = UDim2.new(0, 20, 0, 50), Size = UDim2.new(0, 260, 0, 300), BackgroundColor3 = Config.Worlds[1].Sky, ZIndex = Z + 1, Parent = f }, { corner(2), stroke(T.Shadow, 2) })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Config.Worlds[1].Top, BorderSizePixel = 0, ZIndex = Z + 1, Parent = previewBox })
	local preview = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.new(0, 200, 0, 260), BackgroundTransparency = 1, ZIndex = Z + 2, Parent = previewBox })
	local raceLbl = text({ Position = UDim2.new(0, 20, 0, 356), Size = UDim2.new(0, 260, 0, 26), Text = "", ZIndex = Z + 1, Parent = f })
	local raceDesc = text({ Position = UDim2.new(0, 20, 0, 384), Size = UDim2.new(0, 260, 0, 54), Text = "", TextWrapped = true, TextColor3 = T.SubText, ZIndex = Z + 1, Parent = f })
	local spinBtn = button({ Position = UDim2.new(0, 20, 0, 446), Size = UDim2.new(0, 260, 0, 36), Text = "SPIN RACE", BackgroundColor3 = Color3.fromRGB(150, 60, 200), ZIndex = Z + 1, Parent = f }, function()
		if not revealing and Data and Data.RaceSpins > 0 then
			Net:FireServer("SpinRace")
		elseif Data and Data.RaceSpins <= 0 then
			notify("No race spins left - quests give more", Color3.fromRGB(255, 120, 120))
		end
	end)
	-- name
	local nameBox = new("TextBox", { Position = UDim2.new(0, 300, 0, 50), Size = UDim2.new(0, 500, 0, 34), PlaceholderText = "Fighter name", Text = "", Font = FONT, TextScaled = true, TextColor3 = T.Text, PlaceholderColor3 = T.SubText, BackgroundColor3 = T.PanelLight, ClearTextOnFocus = false, ZIndex = Z + 1, Parent = f }, { corner(2), stroke(T.Shadow, 2) })
	local nameStatus = text({ Position = UDim2.new(0, 300, 0, 86), Size = UDim2.new(0, 500, 0, 18), Text = "", TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 1, Parent = f })
	-- appearance rows (every field in Config.AppearanceFields)
	local list = scroll(f, UDim2.new(0, 300, 0, 110), UDim2.new(0, 500, 0, 330), Z + 1)
	list.UIListLayout.Padding = UDim.new(0, 4)
	local valueWidgets = {}
	local redraw
	for i, field in ipairs(Config.AppearanceFields) do
		local key, label, path = field[1], field[2], field[3]
		local items = Config.FieldList(path)
		local isPalette = string.sub(path, 1, 9) == "Palettes."
		local row = new("Frame", { Size = UDim2.new(1, -10, 0, 30), BackgroundColor3 = T.PanelLight, LayoutOrder = i, ZIndex = Z + 1, Parent = list }, { corner(2) })
		text({ Position = UDim2.new(0, 8, 0, 3), Size = UDim2.new(0, 170, 0, 24), Text = label, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = row })
		local function step(d)
			look[key] = ((look[key] or 1) - 1 + d) % #items + 1
			redraw()
		end
		button({ Position = UDim2.new(0, 190, 0, 2), Size = UDim2.new(0, 36, 0, 26), Text = "<", ZIndex = Z + 2, Parent = row }, function()
			step(-1)
		end)
		button({ Position = UDim2.new(1, -44, 0, 2), Size = UDim2.new(0, 36, 0, 26), Text = ">", ZIndex = Z + 2, Parent = row }, function()
			step(1)
		end)
		local w = { Key = key, Items = items, Palette = isPalette }
		if isPalette then
			w.Swatch = new("Frame", { Position = UDim2.new(0, 236, 0, 4), Size = UDim2.new(0, 160, 0, 22), BorderSizePixel = 0, ZIndex = Z + 2, Parent = row }, { stroke(T.Shadow, 2) })
			w.Label = text({ Position = UDim2.new(0, 400, 0, 5), Size = UDim2.new(0, 40, 0, 20), Text = "", TextColor3 = T.SubText, ZIndex = Z + 2, Parent = row })
		else
			w.Label = text({ Position = UDim2.new(0, 232, 0, 3), Size = UDim2.new(0, 210, 0, 24), Text = "", ZIndex = Z + 2, Parent = row })
		end
		valueWidgets[i] = w
	end
	-- bottom row
	local statsLbl = text({ Position = UDim2.new(0, 300, 0, 446), Size = UDim2.new(0, 330, 0, 36), Text = "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 1, Parent = f })
	local rerollBtn = button({ Position = UDim2.new(0, 640, 0, 446), Size = UDim2.new(0, 160, 0, 36), Text = "REROLL STATS", ZIndex = Z + 1, Parent = f }, function()
		Net:FireServer("RerollStats")
	end)
	local randomBtn = button({ Position = UDim2.new(0, 20, 0, 500), Size = UDim2.new(0, 260, 0, 50), Text = "RANDOMISE LOOK", BackgroundColor3 = T.Info, ZIndex = Z + 1, Parent = f }, function()
		look = randomLook()
		redraw()
	end)
	local goBtn
	local cancelBtn
	local creating = false
	local createSentAt = 0
	local function setCreating(on)
		creating = on
		goBtn.Text = on and "CHECKING NAME..." or (mode == "create" and "BEGIN YOUR JOURNEY" or "SAVE LOOK")
		goBtn.AutoButtonColor = not on
		goBtn.BackgroundColor3 = on and T.Button or T.Good
	end
	goBtn = button({ Position = UDim2.new(0, 300, 0, 500), Size = UDim2.new(0, 500, 0, 50), Text = "BEGIN YOUR JOURNEY", BackgroundColor3 = T.Good, ZIndex = Z + 1, Parent = f }, function()
		if mode == "restyle" then
			Net:FireServer("Restyle", table.clone(look))
			Creator.Close()
			return
		end
		if creating or revealing then
			return
		end
		local ok, res = localNameCheck(nameBox.Text)
		if not ok then
			nameStatus.Text = res
			nameStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
			return
		end
		local d = table.clone(look)
		d.Name = res
		setCreating(true)
		createSentAt = clock()
		Net:FireServer("Create", d)
		-- if nothing comes back (lost message), let them try again
		task.delay(15, function()
			if creating and clock() - createSentAt >= 14.9 then
				setCreating(false)
				nameStatus.Text = "No answer from the server - try again"
				nameStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
			end
		end)
	end)
	cancelBtn = button({ Position = UDim2.new(0, 640, 0, 446), Size = UDim2.new(0, 160, 0, 36), Text = "CANCEL", BackgroundColor3 = T.Bad, Visible = false, ZIndex = Z + 1, Parent = f }, function()
		Creator.Close()
	end)

	-- live name check: instant local rules, then the server's filter after typing stops
	local checkSeq = 0
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #nameBox.Text > Config.NameRules.Max + 4 then
			nameBox.Text = string.sub(nameBox.Text, 1, Config.NameRules.Max + 4)
			return
		end
		checkSeq += 1
		local my = checkSeq
		local ok, res = localNameCheck(nameBox.Text)
		if not ok then
			nameStatus.Text = #nameBox.Text == 0 and "" or res
			nameStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
			return
		end
		nameStatus.Text = "Checking..."
		nameStatus.TextColor3 = T.SubText
		task.delay(0.7, function()
			if my ~= checkSeq then
				return
			end
			local good, r = pcall(function()
				return Fn:InvokeServer("CheckName", res)
			end)
			if my ~= checkSeq then
				return
			end
			if good and type(r) == "table" then
				if r.Ok then
					nameStatus.Text = "Name OK: " .. tostring(r.Name)
					nameStatus.TextColor3 = Color3.fromRGB(120, 255, 160)
				else
					nameStatus.Text = tostring(r.Reason)
					nameStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
				end
			else
				nameStatus.Text = ""
			end
		end)
	end)

	local poses = { "idle1", "idle2", "punch1", "kick", "heavy", "cast", "charge" }
	local poseI = 1
	local function raceForPreview()
		return Data and Data.Race or "Human"
	end
	redraw = function()
		for _, w in ipairs(valueWidgets) do
			local v = look[w.Key] or 1
			if w.Palette then
				w.Swatch.BackgroundColor3 = w.Items[v] or Color3.new(1, 0, 1)
				w.Label.Text = v .. "/" .. #w.Items
			else
				w.Label.Text = tostring(w.Items[v])
			end
		end
		local pose = poses[poseI]
		local ok, err = pcall(drawLook, preview, look, raceForPreview(), pose, pose == "charge" and math.random(1, 999) or nil, false)
		if not ok then
			warn("[AMRPG] preview: " .. tostring(err))
		end
		lift(preview, Z + 2)
	end
	local function setMode(m)
		mode = m
		local create = m == "create"
		titleLbl.Text = create and "CREATE YOUR FIGHTER" or "STYLIST MIRAI - NEW LOOK"
		nameBox.Visible = create
		nameStatus.Visible = create
		spinBtn.Visible = create
		statsLbl.Visible = create
		rerollBtn.Visible = create
		cancelBtn.Visible = not create
		randomBtn.Visible = true
		setCreating(false)
	end
	function Creator.Refresh(keepLook)
		if not Data then
			return
		end
		local race = Config.Races[Data.Race]
		if not revealing then -- don't spoil the roulette
			raceLbl.Text = Data.Race .. "  [" .. race.Rarity .. "]"
			raceLbl.TextColor3 = Config.Rarities[race.Rarity].Color
			raceDesc.Text = race.Desc .. " " .. race.PassiveDesc
		end
		spinBtn.Text = "SPIN RACE (" .. Data.RaceSpins .. " left)"
		local s = Data.Stats
		statsLbl.Text = string.format("STR %d  SPD %d  DEF %d  ENG %d  POT %d", s.STR, s.SPD, s.DEF, s.ENG, s.POT)
		rerollBtn.Text = "REROLL STATS (" .. Data.StatRerolls .. ")"
		rerollBtn.Visible = mode == "create" and Data.StatRerolls > 0
		if not keepLook then
			look = table.clone(Data.Look or {})
			for k, v in pairs(Config.DefaultAppearance) do
				look[k] = look[k] or v
			end
		end
		redraw()
	end
	function Creator.Show(on)
		if on then
			setMode("create")
			Creator.Refresh(f.Visible)
		end
		f.Visible = on
		setModal("Creator", on)
		hud.Visible = not on and Data ~= nil and Data.Created == true
	end
	function Creator.OpenStylist()
		if not Data or not Data.Created or anyModal() then
			return
		end
		setMode("restyle")
		Creator.Refresh(false)
		f.Visible = true
		setModal("Creator", true)
	end
	function Creator.Close()
		f.Visible = false
		setModal("Creator", false)
		setCreating(false)
	end
	function Creator.Failed(reason)
		setCreating(false)
		nameStatus.Text = tostring(reason or "Try another name")
		nameStatus.TextColor3 = Color3.fromRGB(255, 120, 120)
	end
	function Creator.IsCreating()
		return f.Visible and mode == "create"
	end
	function Creator.Spin(result)
		raceReveal(result, function()
			Creator.Refresh(true)
		end)
	end
	task.spawn(function()
		while true do
			task.wait(0.45)
			if f.Visible then
				poseI = poseI % #poses + 1
				redraw()
			end
		end
	end)
	Creator.Frame = f
end

----------------------------------------------------------------
-- INTRO STORY  (three panels, shown once after creating a fighter)
----------------------------------------------------------------
local Intro = {}
do
	local Z = 50
	local f = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Shadow, Visible = false, ZIndex = Z, Parent = gui })
	local scene = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 0), Size = UDim2.new(0, 560, 0, 300), BackgroundColor3 = Color3.fromRGB(30, 22, 60), ClipsDescendants = true, ZIndex = Z + 1, Parent = f }, { stroke(T.Border, 3) })
	local body = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 316), Size = UDim2.new(0, 640, 0, 90), Text = "", TextWrapped = true, ZIndex = Z + 1, Parent = f })
	local pageLbl = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 410), Size = UDim2.new(0, 200, 0, 18), Text = "", TextColor3 = T.SubText, ZIndex = Z + 1, Parent = f })
	local page = 1
	local finish
	local nextBtn = button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 90, 0.08, 438), Size = UDim2.new(0, 160, 0, 40), Text = "NEXT", BackgroundColor3 = T.Good, ZIndex = Z + 1, Parent = f }, function()
		Intro.Next()
	end)
	button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, -90, 0.08, 438), Size = UDim2.new(0, 160, 0, 40), Text = "SKIP", ZIndex = Z + 1, Parent = f }, function()
		finish()
	end)
	-- who to talk to first comes from Config (StartWorld / StartNPC)
	local startWorld = Config.WorldById(Config.StartWorld)
	local mentor = "your first teacher"
	for _, n in ipairs(startWorld and startWorld.NPCs or {}) do
		if n.Id == Config.StartNPC then
			mentor = n.Name
		end
	end
	local pages = {
		"The Rift tore the sky open. Worlds that were never meant to touch began to bleed into one another.",
		"Fighters from every realm gather in the Nexus Plaza - the last safe ground between the worlds - to train, trade and grow strong.",
		"You are one of them. Master your Ki and rise from nobody to legend. Your journey starts in " .. (startWorld and startWorld.Name or "the valley") .. ": find " .. mentor .. " to begin.",
	}
	local function drawScene()
		clearChildren(scene)
		local rng = Random.new(page * 7)
		for _ = 1, 40 do -- pixel stars
			new("Frame", { Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber() * 0.7), Size = UDim2.new(0, 4, 0, 4), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = rng:NextNumber(0, 0.6), BorderSizePixel = 0, ZIndex = Z + 2, Parent = scene })
		end
		if page == 1 then -- a jagged purple rift
			local x = 0.5
			for y = 0, 15 do
				x += rng:NextNumber(-0.03, 0.03)
				local w = 0.02 + math.sin(y / 15 * math.pi) * 0.05
				new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, y / 16), Size = UDim2.new(w, 0, 1 / 16, 1), BackgroundColor3 = Color3.fromRGB(190, 90, 255), BorderSizePixel = 0, ZIndex = Z + 3, Parent = scene })
				new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, y / 16), Size = UDim2.new(w * 0.4, 0, 1 / 16, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = Z + 4, Parent = scene })
			end
		elseif page == 2 then -- the plaza skyline
			for i = 0, 9 do
				local h = rng:NextNumber(0.2, 0.5)
				new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(i / 10, 0.8), Size = UDim2.new(0.1, 1, h, 0), BackgroundColor3 = Color3.fromRGB(60, 50, 110), BorderSizePixel = 0, ZIndex = Z + 2, Parent = scene })
			end
			new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = Config.Worlds[1].Top, BorderSizePixel = 0, ZIndex = Z + 3, Parent = scene })
		else -- you
			new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = Config.Worlds[1].Top, BorderSizePixel = 0, ZIndex = Z + 2, Parent = scene })
			local me = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.new(0, 160, 0, 208), BackgroundTransparency = 1, ZIndex = Z + 3, Parent = scene })
			if Data then
				pcall(drawLook, me, Data.Look or Config.DefaultAppearance, Data.Race, "charge", 7, false)
				lift(me, Z + 3)
			end
		end
		body.Text = pages[page]
		pageLbl.Text = page .. " / " .. #pages
		nextBtn.Text = page == #pages and "LET'S GO" or "NEXT"
	end
	finish = function()
		if not f.Visible then
			return
		end
		f.Visible = false
		setModal("Intro", false)
		if Data then
			Data.SeenIntro = true
		end
		Net:FireServer("IntroDone")
		route()
	end
	function Intro.Next()
		if page >= #pages then
			finish()
		else
			page += 1
			drawScene()
		end
	end
	function Intro.Show()
		page = 1
		f.Visible = true
		setModal("Intro", true)
		drawScene()
	end
	function Intro.IsOpen()
		return f.Visible
	end
	table.insert(inputHooks, function(input)
		if f.Visible and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA) then
			Intro.Next()
			return true
		end
		return false
	end)
end

route = function()
	if not titleDone then
		Title.Frame.Visible = true
		hud.Visible = false
		return
	end
	if not Data then
		return
	end
	if not Data.Created then
		if not Creator.IsCreating() then
			Creator.Show(true)
		end
		hud.Visible = false
		return
	end
	if Creator.IsCreating() then
		Creator.Show(false)
		welcomePending = true
	end
	if not Data.SeenIntro and not Intro.IsOpen() then
		Intro.Show()
	end
	if welcomePending and not Intro.IsOpen() then
		welcomePending = false
		showBanner("WELCOME TO THE MULTIVERSE, " .. string.upper(Data.Name or ""), T.Border, 3)
	end
	hud.Visible = not Intro.IsOpen()
	playMusic("Music_" .. tostring(Data.World or "Nexus"))
end

----------------------------------------------------------------
-- TRAINING MINIGAMES  (Section 3)
-- The server hands out a one-time token; we play the station's game and send back a 0-100 score.
-- The server checks the token, the real time taken and a daily falloff, so the score is all we send.
----------------------------------------------------------------
local Training = {}
do
	local Z = 45
	local TC = Config.Training
	local f, titleLbl = panel("TRAINING", UDim2.new(0, 560, 0, 400), Z)
	local descLbl = text({ Position = UDim2.new(0, 20, 0, 42), Size = UDim2.new(1, -40, 0, 20), Text = "", TextColor3 = T.SubText, ZIndex = Z + 1, Parent = f })
	local roundLbl = text({ Position = UDim2.new(0, 20, 0, 66), Size = UDim2.new(0.5, -20, 0, 20), Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 1, Parent = f })
	local scoreLbl = text({ Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.new(0.5, -20, 0, 20), Text = "", TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = Z + 1, Parent = f })
	local area = new("Frame", { Position = UDim2.new(0, 20, 0, 92), Size = UDim2.new(1, -40, 0, 200), BackgroundColor3 = Color3.fromRGB(14, 10, 28), ClipsDescendants = true, ZIndex = Z + 1, Parent = f }, { stroke(T.PanelLight, 2) })
	local feedback = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 298), Size = UDim2.new(1, -40, 0, 30), Text = "", ZIndex = Z + 3, Parent = f })
	local controls = new("Frame", { Position = UDim2.new(0, 20, 0, 336), Size = UDim2.new(1, -40, 0, 48), BackgroundTransparency = 1, ZIndex = Z + 1, Parent = f })
	-- Escape belongs to Roblox's own menu on some devices, so there is always a button too
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.new(0, 70, 0, 28), Text = "QUIT", BackgroundColor3 = T.Bad, ZIndex = Z + 2, Parent = f }, function()
		Training.Cancel()
	end)

	local session = nil -- { Stat, Token, Started, Queue, Alive }
	local function push(action)
		if session and session.Alive then
			table.insert(session.Queue, { Action = action, Time = clock() })
		end
	end
	local function pop()
		if not session then
			return nil
		end
		return table.remove(session.Queue, 1)
	end
	local function clearQueue()
		if session then
			session.Queue = {}
		end
	end

	local KEYS = {
		[Enum.KeyCode.Z] = "hit", [Enum.KeyCode.X] = "hit", [Enum.KeyCode.Q] = "hit", [Enum.KeyCode.C] = "hit",
		[Enum.KeyCode.Space] = "hit", [Enum.KeyCode.Return] = "hit", [Enum.KeyCode.ButtonA] = "hit", [Enum.KeyCode.ButtonX] = "hit",
		[Enum.KeyCode.Left] = "L", [Enum.KeyCode.A] = "L", [Enum.KeyCode.DPadLeft] = "L",
		[Enum.KeyCode.Right] = "R", [Enum.KeyCode.D] = "R", [Enum.KeyCode.DPadRight] = "R",
		[Enum.KeyCode.Up] = "U", [Enum.KeyCode.W] = "U", [Enum.KeyCode.DPadUp] = "U",
		[Enum.KeyCode.Down] = "D", [Enum.KeyCode.S] = "D", [Enum.KeyCode.DPadDown] = "D",
	}
	table.insert(inputHooks, function(input)
		if not f.Visible then
			return false
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.Escape or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			Training.Cancel()
		elseif KEYS[k] then
			push(KEYS[k])
		end
		return true
	end)

	local function el(props)
		props.BorderSizePixel = 0
		props.ZIndex = props.ZIndex or Z + 2
		props.Parent = props.Parent or area
		return new("Frame", props)
	end
	local function say(msg, color)
		feedback.Text = msg
		feedback.TextColor3 = color or T.Text
		feedback.TextTransparency = 0
		feedback.Size = UDim2.new(1, -20, 0, 36)
		TweenService:Create(feedback, TweenInfo.new(0.15), { Size = UDim2.new(1, -40, 0, 30) }):Play()
	end
	local function judge(score)
		if score >= 90 then
			say("PERFECT!", T.Gold)
			playSound("TrainHit", 1, 1.15)
		elseif score >= 60 then
			say("GREAT", Color3.fromRGB(120, 255, 160))
			playSound("TrainHit")
		elseif score > 0 then
			say("OK", T.Text)
			playSound("TrainHit", 0.7, 0.9)
		end
	end
	local function frame()
		RunService.RenderStepped:Wait()
		return session and session.Alive
	end
	local function pause(t)
		local t0 = clock()
		while clock() - t0 < t do
			if not frame() then
				return false
			end
		end
		clearQueue()
		return true
	end
	-- control buttons for touch / mouse players
	local function setControls(kind)
		clearChildren(controls)
		local function btn(label, action, x, w)
			button({ Position = UDim2.new(x, 2, 0, 0), Size = UDim2.new(w, -4, 1, 0), Text = label, ZIndex = Z + 2, Parent = controls }, function()
				push(action)
			end)
		end
		if kind == "arrows" then
			btn("<", "L", 0, 0.25)
			btn("^", "U", 0.25, 0.25)
			btn("v", "D", 0.5, 0.25)
			btn(">", "R", 0.75, 0.25)
		else
			btn(kind, "hit", 0.2, 0.6)
		end
	end

	local Games = {}

	-- STR: stop the sliding marker inside the gold zone
	function Games.Timing(rounds, onRound)
		setControls("HIT! (Z)")
		local track = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.9, 0, 0, 34), BackgroundColor3 = Color3.fromRGB(50, 40, 80) })
		local zone = el({ AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0.15, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(200, 160, 40), Parent = track, ZIndex = Z + 3 })
		el({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.3, 0, 1, 0), BackgroundColor3 = T.Gold, Parent = zone, ZIndex = Z + 4 }) -- perfect core
		local marker = el({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 8, 1.6, 0), BackgroundColor3 = Color3.new(1, 1, 1), Parent = track, ZIndex = Z + 5 })
		local bag = el({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.32, 0), Size = UDim2.new(0, 40, 0, 50), BackgroundColor3 = Color3.fromRGB(170, 60, 50) })
		for r = 1, rounds do
			local w = math.max(0.07, 0.17 - r * 0.012)
			local c = 0.2 + math.random() * 0.6
			zone.Size = UDim2.new(w, 0, 1, 0)
			zone.Position = UDim2.fromScale(c, 0)
			local speed = 0.6 + r * 0.1 -- sweeps per second
			local t0 = clock()
			local phase = math.random()
			local score = 0
			clearQueue()
			while true do
				if not frame() then
					return
				end
				local tt = clock() - t0
				local p = math.abs(((tt * speed + phase) % 2) - 1)
				marker.Position = UDim2.fromScale(p, 0.5)
				local a = pop()
				if a and a.Action == "hit" then
					local d = math.abs(p - c)
					if d <= w * 0.15 then
						score = 100
					elseif d <= w / 2 then
						score = math.floor(90 - (d / (w / 2)) * 25)
					elseif d <= w then
						score = 40
					end
					break
				end
				if tt > 4.5 then
					break
				end
			end
			if score == 0 then
				say("MISS", Color3.fromRGB(255, 120, 120))
				playSound("TrainMiss")
			else
				judge(score)
				bag.Rotation = 12
				TweenService:Create(bag, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
			end
			onRound(r, score)
			if not pause(0.55) then
				return
			end
		end
	end

	-- SPD: press the arrow shown, as fast as you can (pressing early is a false start)
	function Games.Reaction(rounds, onRound)
		setControls("arrows")
		local big = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 160, 0, 140), Text = "", ZIndex = Z + 3, Parent = area })
		local dirs = { { "L", "<" }, { "R", ">" }, { "U", "^" }, { "D", "v" } }
		for r = 1, rounds do
			big.Text = "..."
			big.TextColor3 = T.SubText
			clearQueue()
			local waitFor = 0.6 + math.random() * 1.0
			local t0 = clock()
			local early = false
			while clock() - t0 < waitFor do
				if not frame() then
					return
				end
				if pop() then
					early = true
					break
				end
			end
			local score = 0
			if early then
				say("FALSE START", Color3.fromRGB(255, 120, 120))
				playSound("TrainMiss")
			else
				local d = dirs[math.random(1, #dirs)]
				big.Text = d[2]
				big.TextColor3 = T.Gold
				local shown = clock()
				local got = nil
				while clock() - shown < 1.5 do
					if not frame() then
						return
					end
					local a = pop()
					if a then
						got = a
						break
					end
				end
				if got and got.Action == d[1] then
					local rt = got.Time - shown
					score = math.floor(math.clamp((0.9 - rt) / 0.6, 0, 1) * 100)
					score = math.max(score, 10) -- a correct press always counts for something
					judge(score)
					say(string.format("%s  %.2fs", feedback.Text, rt), feedback.TextColor3)
				elseif got then
					say("WRONG WAY", Color3.fromRGB(255, 120, 120))
					playSound("TrainMiss")
				else
					say("TOO SLOW", Color3.fromRGB(255, 120, 120))
					playSound("TrainMiss")
				end
			end
			big.Text = ""
			onRound(r, score)
			if not pause(0.45) then
				return
			end
		end
	end

	-- ENG: press when the shrinking ring meets the circle
	function Games.Pulse(rounds, onRound)
		setControls("FOCUS! (Q)")
		local target = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.45, 0.45), BackgroundColor3 = Color3.fromRGB(60, 120, 200), BackgroundTransparency = 0.4 })
		new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = target })
		new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = target })
		local ring = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = Z + 3 })
		new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = ring })
		new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ring })
		new("UIStroke", { Color = Color3.fromRGB(120, 220, 255), Thickness = 4, Parent = ring })
		local TARGET = 0.45
		for r = 1, rounds do
			local dur = math.max(0.8, 1.5 - r * 0.1)
			local t0 = clock()
			local score = 0
			local pressed = false
			clearQueue()
			while true do
				if not frame() then
					return
				end
				local k = (clock() - t0) / dur
				local s = 1.3 * (1 - k)
				if s <= 0.02 then
					break
				end
				ring.Size = UDim2.fromScale(s, s)
				local a = pop()
				if a and a.Action == "hit" then
					pressed = true
					local diff = math.abs(s - TARGET)
					score = math.floor(math.clamp(1 - diff / 0.22, 0, 1) * 100)
					break
				end
			end
			if score > 0 then
				judge(score)
				target.BackgroundTransparency = 0
				TweenService:Create(target, TweenInfo.new(0.4), { BackgroundTransparency = 0.4 }):Play()
			else
				say(pressed and "OFF BEAT" or "MISSED", Color3.fromRGB(255, 120, 120))
				playSound("TrainMiss")
			end
			ring.Size = UDim2.fromScale(0, 0)
			onRound(r, score)
			if not pause(0.5) then
				return
			end
		end
	end

	-- DEF: guard the moment a red strike flashes; stay still for yellow feints
	function Games.Guard(rounds, onRound)
		setControls("GUARD! (C)")
		local post = el({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.9, 0), Size = UDim2.new(0, 30, 0, 120), BackgroundColor3 = Color3.fromRGB(140, 95, 55) })
		local signal = el({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.new(0, 220, 0, 90), BackgroundColor3 = Color3.fromRGB(230, 50, 50), Visible = false, ZIndex = Z + 3 })
		local sigTxt = text({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = Z + 4, Parent = signal })
		for r = 1, rounds do
			clearQueue()
			local waitFor = 0.5 + math.random() * 0.9
			local t0 = clock()
			local flinched = false
			while clock() - t0 < waitFor do
				if not frame() then
					return
				end
				if pop() then
					flinched = true
					break
				end
			end
			local score = 0
			if flinched then
				say("FLINCHED", Color3.fromRGB(255, 120, 120))
				playSound("TrainMiss")
			else
				local feint = r > 1 and math.random() < 0.3
				signal.Visible = true
				signal.BackgroundColor3 = feint and Color3.fromRGB(230, 200, 60) or Color3.fromRGB(230, 50, 50)
				sigTxt.Text = feint and "FEINT" or "STRIKE!"
				local window = feint and 0.4 or math.max(0.38, 0.6 - r * 0.02)
				local shown = clock()
				local got = nil
				while clock() - shown < window do
					if not frame() then
						return
					end
					local a = pop()
					if a and a.Action == "hit" then
						got = a
						break
					end
				end
				signal.Visible = false
				if feint then
					if got then
						say("FEINTED!", Color3.fromRGB(255, 120, 120))
						playSound("TrainMiss")
					else
						score = 100
						say("STEADY", T.Gold)
						playSound("TrainHit")
					end
				elseif got then
					score = math.floor(100 - math.clamp((got.Time - shown) / window, 0, 1) * 40)
					judge(score)
					post.Rotation = -6
					TweenService:Create(post, TweenInfo.new(0.25), { Rotation = 0 }):Play()
				else
					say("TOO LATE", Color3.fromRGB(255, 120, 120))
					playSound("TrainMiss")
				end
			end
			onRound(r, score)
			if not pause(0.5) then
				return
			end
		end
	end

	local function close()
		if session then
			session.Alive = false
		end
		session = nil
		f.Visible = false
		setModal("Training", false)
	end

	function Training.Cancel()
		if session and session.Alive then
			Net:FireServer("TrainCancel")
		end
		close()
	end

	local resultBox
	local pointsBefore = 0
	local function showResults(stat)
		clearChildren(area)
		clearChildren(controls)
		pointsBefore = Data and Data.TrainPoints and Data.TrainPoints[stat] or 0
		resultBox = text({ Position = UDim2.new(0, 10, 0, 10), Size = UDim2.new(1, -20, 1, -20), Text = "Scoring...", TextWrapped = true, TextScaled = false, TextSize = 22, ZIndex = Z + 3, Parent = area })
		button({ Position = UDim2.new(0.25, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), Text = "DONE", BackgroundColor3 = T.Good, ZIndex = Z + 2, Parent = controls }, close)
	end

	function Training.Start(stat, token)
		local st = TC.Stations[stat]
		if not st or type(token) ~= "string" then
			return
		end
		if session and session.Alive then
			-- a fresh token replaced the old one on the server: keep playing under the new one
			session.Token = token
			session.Started = clock()
			return
		end
		local my = { Stat = stat, Token = token, Started = clock(), Queue = {}, Alive = true }
		session = my
		clearChildren(area)
		clearChildren(controls) -- no stale DONE button from the last session
		resultBox = nil
		titleLbl.Text = string.upper(st.Name) .. "  -  " .. Config.StatInfo[stat].Name
		descLbl.Text = st.Desc
		feedback.Text = ""
		local total, played = 0, 0
		roundLbl.Text = "ROUND 1 / " .. st.Rounds
		scoreLbl.Text = "SCORE 0"
		f.Visible = true
		setModal("Training", true)
		local today = Data and Data.TrainSessions and Data.TrainSessions[stat] or 0
		if today >= TC.FullSessions then
			notify("Your " .. Config.StatInfo[stat].Name .. " is tired today - gains are reduced", T.SubText)
		end
		task.spawn(function()
			-- countdown
			for i = 3, 1, -1 do
				say(tostring(i), T.Accent)
				if not pause(0.6) then
					return
				end
			end
			say("GO!", T.Good)
			local play = Games[st.Game]
			local ok, err = pcall(play, st.Rounds, function(r, score)
				total += score
				played = r
				roundLbl.Text = "ROUND " .. math.min(r + 1, st.Rounds) .. " / " .. st.Rounds
				scoreLbl.Text = "SCORE " .. math.floor(total / r)
			end)
			if not ok then
				warn("[AMRPG] training game: " .. tostring(err))
			end
			if session ~= my or not my.Alive then
				return
			end
			local final = played > 0 and math.floor(total / st.Rounds + 0.5) or 0
			-- the server rejects sessions shorter than MinSeconds; wait out the rest
			while clock() - my.Started < TC.MinSeconds + 0.5 do
				if not frame() then
					return
				end
			end
			my.Alive = false
			showResults(stat) -- before sending: the reply can arrive straight away
			say("FINAL SCORE  " .. final, T.Gold)
			Net:FireServer("TrainEnd", my.Token, final)
			task.delay(6, function()
				if session == my and resultBox and resultBox.Text == "Scoring..." then
					resultBox.Text = "No answer from the server. Your session may not have counted."
				end
			end)
		end)
	end

	function Training.Result(stat, pts, gained, newBelt, tired)
		if not f.Visible or not resultBox then
			if (gained or 0) > 0 then
				notify(Config.StatInfo[stat].Name .. " +" .. gained .. "!", T.Good)
			end
			return
		end
		local lines = {}
		table.insert(lines, "+" .. tostring(pts) .. " training points")
		if (gained or 0) > 0 then
			table.insert(lines, Config.StatInfo[stat].Name .. " +" .. gained .. " (permanent)")
			screenFlash(T.Good, 0.35, 0.4)
		end
		-- the new snapshot arrives just after this message, so work the bar out here
		local now = pointsBefore + (pts or 0) - (gained or 0) * TC.PointsPerStat
		table.insert(lines, "Next +1 " .. stat .. ": " .. math.max(0, now) .. " / " .. TC.PointsPerStat)
		if newBelt then
			table.insert(lines, "PROMOTED: " .. tostring(newBelt) .. "!")
			showBanner(string.upper(tostring(newBelt)) .. "!", T.Accent, 3)
		end
		if tired then
			table.insert(lines, tostring(tired))
		end
		resultBox.Text = table.concat(lines, "\n")
		resultBox.TextColor3 = (gained or 0) > 0 and Color3.fromRGB(120, 255, 160) or T.Text
	end

	Training.Close = close
	Training.Frame = f
end

----------------------------------------------------------------
-- MENU (M): Stats / Techniques / Race / Quests
----------------------------------------------------------------
Menu = {}
do
	local Z = 10
	local f = panel("MENU", UDim2.new(0, 760, 0, 520), Z)
	local tabs = {}
	local content = new("Frame", { Position = UDim2.new(0, 16, 0, 90), Size = UDim2.new(1, -32, 1, -104), BackgroundTransparency = 1, ZIndex = Z + 1, Parent = f })
	local current = "Stats"
	local render
	for i, name in ipairs({ "Stats", "Techniques", "Race", "Quests" }) do
		tabs[name] = button({ Position = UDim2.new(0, 16 + (i - 1) * 180, 0, 46), Size = UDim2.new(0, 172, 0, 34), Text = string.upper(name), ZIndex = Z + 1, Parent = f }, function()
			current = name
			render()
		end)
	end
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.new(0, 34, 0, 30), Text = "X", BackgroundColor3 = T.Bad, ZIndex = Z + 2, Parent = f }, function()
		Menu.Toggle()
	end)

	local function row(parent, h)
		return new("Frame", { Size = UDim2.new(1, -10, 0, h), BackgroundColor3 = T.PanelLight, ZIndex = Z + 1, Parent = parent }, { corner(2) })
	end

	-- derived numbers for a stat table, so the preview can show "before -> after"
	local function derived(stats)
		local eff = Config.EffectiveStats(stats, Data.Race, Data.Level)
		local b = Data.Bonus or {}
		return {
			HP = math.floor(Config.MaxHP(eff, Data.Level) * (1 + (b.HP or 0))),
			KI = Config.MaxEnergy(eff),
			SPD = math.floor(math.min(42, Config.WalkSpeed(eff) * (1 + (b.Speed or 0))) * 10) / 10,
			ATK = math.floor((8 + eff.STR * 2 + Data.Level) * (1 + (b.Damage or 0))),
			PWR = Config.PowerLevel(eff, Data.Level),
		}
	end

	local respecArmedUntil = 0
	local function renderStats()
		local belt = Config.BeltFor(Data.TrainTotal or 0)
		text({ Size = UDim2.new(1, 0, 0, 24), Text = "Stat points: " .. Data.StatPoints .. "     Power Level: " .. Data.Power .. "     " .. belt.Name, TextColor3 = T.Accent, ZIndex = Z + 1, Parent = content })
		-- preview line: current numbers, or before -> after while hovering a + button
		local previewLbl = text({ Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 0, 20), Text = "", TextColor3 = T.SubText, ZIndex = Z + 1, Parent = content })
		local base = derived(Data.Stats)
		local function showPreview(k, n)
			if not k then
				previewLbl.Text = string.format("HP %d   KI %d   SPEED %.1f   ATTACK %d   POWER %d", base.HP, base.KI, base.SPD, base.ATK, base.PWR)
				previewLbl.TextColor3 = T.SubText
				return
			end
			local cost = (k == "POT") and 2 or 1
			n = math.min(n, math.floor(Data.StatPoints / cost))
			if n < 1 then
				previewLbl.Text = k == "POT" and "POT costs 2 points each - not enough points" or "No stat points to spend - level up or train"
				previewLbl.TextColor3 = Color3.fromRGB(255, 140, 140)
				return
			end
			local s = table.clone(Data.Stats)
			s[k] += n
			local a = derived(s)
			local parts = {}
			for _, key in ipairs({ "HP", "KI", "SPD", "ATK", "PWR" }) do
				if a[key] ~= base[key] then
					table.insert(parts, key .. " " .. base[key] .. " > " .. a[key])
				end
			end
			if k == "POT" then
				table.insert(parts, "XP gain +" .. (2 * n) .. "%")
			end
			previewLbl.Text = "+" .. n .. " " .. k .. ":   " .. table.concat(parts, "   ")
			previewLbl.TextColor3 = Color3.fromRGB(120, 255, 160)
		end
		showPreview(nil)
		for i, k in ipairs(Config.StatOrder) do
			local y = 50 + (i - 1) * 54
			local info = Config.StatInfo[k]
			local r = new("Frame", { Position = UDim2.new(0, 0, 0, y), Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = T.PanelLight, ZIndex = Z + 1, Parent = content }, { corner(2) })
			text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(0, 300, 0, 22), Text = info.Name .. "  " .. Data.Stats[k] .. "   (effective " .. Data.Eff[k] .. ")", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			local b, inv, tr = Data.Base and Data.Base[k] or 0, Data.Invested and Data.Invested[k] or 0, Data.Trained and Data.Trained[k] or 0
			local tp = Data.TrainPoints and Data.TrainPoints[k]
			local trainTxt = tp and ("  trained +" .. tr .. " (" .. tp .. "/" .. Config.Training.PointsPerStat .. ")") or ("  trained +" .. tr)
			text({ Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(0, 470, 0, 12), Text = "base " .. b .. "  spent +" .. inv .. trainTxt, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			text({ Position = UDim2.new(0, 8, 0, 37), Size = UDim2.new(0, 470, 0, 11), Text = info.Desc, TextColor3 = Color3.fromRGB(150, 150, 175), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			for j, n in ipairs({ 1, 5, 10 }) do
				local btn = button({ Position = UDim2.new(1, -190 + (j - 1) * 62, 0, 9), Size = UDim2.new(0, 56, 0, 32), Text = "+" .. n, ZIndex = Z + 2, Parent = r }, function()
					Net:FireServer("Alloc", k, n)
				end)
				btn.MouseEnter:Connect(function()
					showPreview(k, n)
				end)
				btn.MouseLeave:Connect(function()
					showPreview(nil)
				end)
				btn.SelectionGained:Connect(function()
					showPreview(k, n)
				end)
			end
		end
		-- bottom row: respec + reroll + power level explanation
		local cost = Data.RespecCost or Config.RespecCost(Data.Level)
		local respecBtn
		respecBtn = button({ Position = UDim2.new(0, 0, 1, -66), Size = UDim2.new(0, 280, 0, 30), Text = "RESET SPENT POINTS (" .. (cost == 0 and "FREE" or (cost .. " GOLD")) .. ")", BackgroundColor3 = T.Bad, ZIndex = Z + 1, Parent = content }, function()
			if clock() < respecArmedUntil then
				respecArmedUntil = 0
				Net:FireServer("Respec")
			else
				respecArmedUntil = clock() + 3
				respecBtn.Text = "CLICK AGAIN TO CONFIRM"
				task.delay(3, function()
					if respecBtn.Parent and clock() >= respecArmedUntil then
						respecBtn.Text = "RESET SPENT POINTS (" .. (cost == 0 and "FREE" or (cost .. " GOLD")) .. ")"
					end
				end)
			end
		end)
		if Data.Level < 5 and Data.StatRerolls > 0 then
			button({ Position = UDim2.new(0, 290, 1, -66), Size = UDim2.new(0, 240, 0, 30), Text = "REROLL BASE STATS (" .. Data.StatRerolls .. ")", ZIndex = Z + 1, Parent = content }, function()
				Net:FireServer("RerollStats")
			end)
		end
		text({ Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 28), TextWrapped = true, Text = "POWER LEVEL = (all stats x 10 + level x 25) x (1 + POT%). Train at the stations in the plaza to raise stats without points. Respec is free until level " .. Config.RespecFreeUntil .. ".", TextColor3 = Color3.fromRGB(150, 150, 175), ZIndex = Z + 1, Parent = content })
	end

	local function renderTechniques()
		local list = scroll(content, UDim2.new(), UDim2.fromScale(1, 1), Z + 1)
		local ids = {}
		for id in pairs(Config.Abilities) do
			table.insert(ids, id)
		end
		table.sort(ids, function(a, b)
			local oa, ob = Data.Abilities[a] ~= nil, Data.Abilities[b] ~= nil
			if oa ~= ob then
				return oa
			end
			return Config.Abilities[a].Name < Config.Abilities[b].Name
		end)
		for i, id in ipairs(ids) do
			local ab = Config.Abilities[id]
			local owned = Data.Abilities[id] ~= nil
			local r = row(list, 56)
			r.LayoutOrder = i
			r.BackgroundTransparency = owned and 0 or 0.5
			local title = ab.Name .. (ab.Ultimate and "  [ULT]" or "") .. "  - " .. ab.Kind .. (ab.Element and (" / " .. ab.Element) or "")
			if owned then
				title ..= "   M" .. (Data.Mastery[id] or 0)
			end
			text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(0, 440, 0, 22), Text = title, TextColor3 = owned and T.Text or Color3.fromRGB(150, 150, 160), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			text({ Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(0, 460, 0, 26), Text = (owned and ab.Desc or ("Locked - " .. tostring(ab.Source))) .. "  (" .. ab.Cost .. " KI, " .. ab.Cooldown .. "s)", TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			if owned then
				if ab.Ultimate then
					button({ Position = UDim2.new(1, -110, 0, 12), Size = UDim2.new(0, 100, 0, 32), Text = Data.Ultimate == id and "EQUIPPED" or "SET [R]", BackgroundColor3 = Data.Ultimate == id and T.Good or nil, ZIndex = Z + 2, Parent = r }, function()
						Net:FireServer("Equip", "U", id)
					end)
				else
					for s = 1, 4 do
						local on = Data.Equipped[s] == id
						button({ Position = UDim2.new(1, -200 + (s - 1) * 48, 0, 12), Size = UDim2.new(0, 42, 0, 32), Text = tostring(s), BackgroundColor3 = on and T.Good or nil, ZIndex = Z + 2, Parent = r }, function()
							Net:FireServer("Equip", s, id)
						end)
					end
				end
			end
		end
	end

	local function renderRace()
		local race = Config.Races[Data.Race]
		local list = scroll(content, UDim2.new(), UDim2.fromScale(1, 1), Z + 1)
		local order = 0
		local function line(txt, color, h)
			order += 1
			return text({ Size = UDim2.new(1, -10, 0, h or 22), Text = txt, TextColor3 = color or T.Text, TextWrapped = true, LayoutOrder = order, ZIndex = Z + 2, Parent = list })
		end
		line(Data.Race .. "  [" .. race.Rarity .. "]", Config.Rarities[race.Rarity].Color, 32)
		line(race.Desc, T.Text)
		line(race.Passive .. ": " .. race.PassiveDesc, T.Accent)
		local forms = {}
		for _, t in ipairs(Config.Transformations[Data.Race]) do
			table.insert(forms, t.Name .. " (Lv " .. t.Level .. ", x" .. t.Mult .. ")")
		end
		line("Forms [T]: " .. table.concat(forms, "  >  "))
		-- hidden potential awakenings
		line("HIDDEN POTENTIAL (effective POT " .. Data.Eff.POT .. ")", T.Border, 24)
		for i, a in ipairs(Config.Awakenings[Data.Race] or {}) do
			local need = Config.AwakeningLevels[i]
			local got = Data.Awakened and Data.Awakened[tostring(need)]
			line((got and "[AWAKENED] " or ("[POT " .. need .. "] ")) .. a.Name .. " - " .. a.Desc, got and Color3.fromRGB(120, 255, 160) or Color3.fromRGB(150, 150, 170), 20)
		end
		-- odds table: transparency builds trust
		line("RACE ODDS", T.Border, 24)
		local total = 0
		for _, id in ipairs(Config.RaceOrder) do
			total += Config.Races[id].Weight
		end
		for _, id in ipairs(Config.RaceOrder) do
			local r = Config.Races[id]
			line(string.format("%s  %s  %.1f%%", id, r.Rarity, r.Weight / total * 100), Config.Rarities[r.Rarity].Color, 18)
		end
		line("Pity: Epic+ guaranteed within " .. math.max(1, Config.RacePity - (Data.SpinPity or 0)) .. " spins. Level, stats and techniques are kept.", T.SubText, 34)
		order += 1
		local holder = new("Frame", { Size = UDim2.new(1, -10, 0, 48), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = Z + 2, Parent = list })
		button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.new(0, 300, 0, 44), Text = "SPIN RACE (" .. Data.RaceSpins .. ")", BackgroundColor3 = Color3.fromRGB(150, 60, 200), ZIndex = Z + 2, Parent = holder }, function()
			if Data.RaceSpins > 0 then
				Menu.Toggle()
				Net:FireServer("SpinRace")
			else
				notify("No race spins left - quests give more", Color3.fromRGB(255, 120, 120))
			end
		end)
	end

	local function renderQuests()
		local list = scroll(content, UDim2.new(), UDim2.fromScale(1, 1), Z + 1)
		local n = 0
		for qid, prog in pairs(Data.Quests) do
			local q = Config.Quests[qid]
			if q then
				n += 1
				local r = row(list, 50)
				text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(1, -16, 0, 22), Text = q.Name .. "   " .. prog .. " / " .. q.Count .. (prog >= q.Count and "   READY - return to the quest giver" or ""), TextColor3 = prog >= q.Count and Color3.fromRGB(120, 255, 160) or T.Text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
				text({ Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(1, -16, 0, 20), Text = q.Desc, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
			end
		end
		if n == 0 then
			text({ Size = UDim2.new(1, 0, 0, 30), Text = "No active quests. Talk to NPCs with [E].", ZIndex = Z + 2, Parent = list })
		end
	end

	render = function()
		for n, b in pairs(tabs) do
			b.BackgroundColor3 = n == current and T.ButtonHot or T.Button
		end
		for _, c in ipairs(content:GetChildren()) do
			c:Destroy()
		end
		if not Data then
			return
		end
		local fns = { Stats = renderStats, Techniques = renderTechniques, Race = renderRace, Quests = renderQuests }
		local ok, err = pcall(fns[current])
		if not ok then
			warn("[AMRPG] menu " .. current .. ": " .. tostring(err))
		end
	end
	function Menu.Toggle()
		if not f.Visible and anyModal() then
			return
		end
		f.Visible = not f.Visible
		setModal("Menu", f.Visible)
		if f.Visible then
			render()
		end
	end
	function Menu.Refresh()
		if f.Visible then
			render()
		end
	end
	function Menu.IsOpen()
		return f.Visible
	end
	table.insert(inputHooks, function(input)
		if f.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			Menu.Toggle()
			return true
		end
		return false
	end)
end

----------------------------------------------------------------
-- NPC DIALOG
----------------------------------------------------------------
local Dialog = {}
do
	local Z = 10
	local f, title = panel("", UDim2.new(0, 640, 0, 400), Z)
	local list = scroll(f, UDim2.new(0, 16, 0, 50), UDim2.new(1, -32, 1, -100), Z + 1)
	local function close()
		f.Visible = false
		setModal("Dialog", false)
	end
	button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(0, 160, 0, 34), Text = "CLOSE", ZIndex = Z + 1, Parent = f }, close)
	local stateOrder = { claim = 1, available = 2, active = 3, done = 4, locked = 5 }
	function Dialog.Open(npcId, npcName, quests)
		if type(quests) ~= "table" or (anyModal() and not f.Visible) then
			return
		end
		title.Text = tostring(npcName)
		clearChildren(list)
		table.sort(quests, function(a, b)
			return (stateOrder[a.State] or 9) < (stateOrder[b.State] or 9)
		end)
		local shown = 0
		for i, e in ipairs(quests) do
			local q = Config.Quests[e.Id]
			if q and e.State ~= "locked" then
				shown += 1
				local r = new("Frame", { Size = UDim2.new(1, -10, 0, 70), LayoutOrder = i, BackgroundColor3 = T.PanelLight, ZIndex = Z + 1, Parent = list }, { corner(2) })
				text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(1, -150, 0, 22), Text = q.Name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
				local reward = "+" .. q.XP .. " XP  +" .. q.Gold .. " Gold" .. (q.RaceSpins and ("  +" .. q.RaceSpins .. " Race Spin") or "") .. (q.Ability and Config.Abilities[q.Ability] and ("  + " .. Config.Abilities[q.Ability].Name) or "")
				text({ Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(1, -150, 0, 26), Text = q.Desc, TextWrapped = true, TextColor3 = T.SubText, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
				text({ Position = UDim2.new(0, 8, 0, 50), Size = UDim2.new(1, -150, 0, 16), Text = reward, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 2, Parent = r })
				local label, color, action = "", T.Button, nil
				if e.State == "available" then
					label, color, action = "ACCEPT", T.Info, "accept"
				elseif e.State == "claim" then
					label, color, action = "CLAIM!", T.Good, "claim"
				elseif e.State == "active" then
					label = tostring(e.Progress) .. "/" .. q.Count
				else
					label = "DONE"
				end
				button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0, 120, 0, 36), Text = label, BackgroundColor3 = color, ZIndex = Z + 2, Parent = r }, function()
					if action then
						Net:FireServer("Quest", action, e.Id)
						close()
					end
				end)
			end
		end
		if shown == 0 then
			text({ Size = UDim2.new(1, -10, 0, 40), Text = "Nothing for you right now - come back when you're stronger.", TextWrapped = true, ZIndex = Z + 2, Parent = list })
		end
		f.Visible = true
		setModal("Dialog", true)
	end
	table.insert(inputHooks, function(input)
		if f.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			close()
			return true
		end
		return false
	end)
end

----------------------------------------------------------------
-- LEVEL-UP POPUP  (what you got + what's next)
----------------------------------------------------------------
local LevelPopup = {}
do
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.new(0, 440, 0, 150), BackgroundColor3 = T.Panel, Visible = false, ZIndex = 65, Parent = gui }, { corner(2), stroke(T.Gold, 3) })
	local title = text({ Position = UDim2.new(0, 0, 0, 6), Size = UDim2.new(1, 0, 0, 40), Text = "", TextColor3 = T.Gold, ZIndex = 66, Parent = f })
	local body = text({ Position = UDim2.new(0, 12, 0, 50), Size = UDim2.new(1, -24, 1, -56), Text = "", TextScaled = false, TextSize = 18, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 66, Parent = f })
	local seq = 0
	function LevelPopup.Show(level, pts, news, nextText)
		seq += 1
		local my = seq
		title.Text = "LEVEL " .. tostring(level) .. "!"
		local lines = { "+" .. tostring(pts) .. " stat points - spend them in MENU > Stats" }
		for _, n in ipairs(type(news) == "table" and news or {}) do
			table.insert(lines, tostring(n))
		end
		if type(nextText) == "string" and nextText ~= "" then
			table.insert(lines, nextText)
		end
		body.Text = table.concat(lines, "\n")
		f.Size = UDim2.new(0, 440, 0, 64 + #lines * 22)
		f.Visible = true
		f.Position = UDim2.new(0.5, 0, 0, 60)
		TweenService:Create(f, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 96) }):Play()
		task.delay(4.5, function()
			if seq == my then
				f.Visible = false
			end
		end)
	end
end

----------------------------------------------------------------
-- SERVER MESSAGES
----------------------------------------------------------------
local function applyData(d)
	if type(d) ~= "table" then
		return
	end
	local oldWorld = Data and Data.World
	Data = d
	route()
	if Creator.Frame.Visible and not Creator.IsCreating() then
		-- stylist screen open: keep their in-progress look
		Creator.Refresh(true)
	elseif Creator.IsCreating() then
		Creator.Refresh(true)
	end
	Menu.Refresh()
	if oldWorld and oldWorld ~= d.World then
		camPos = nil
	end
end

local Handlers = {}
Handlers.Data = applyData
Handlers.FX = function(kind, d)
	local f = FX[kind]
	if f and type(d) == "table" then
		local ok, err = pcall(f, d)
		if not ok then
			warn("[AMRPG] FX " .. tostring(kind) .. ": " .. tostring(err))
		end
	end
end
Handlers.Notify = notify
Handlers.Knock = function(vel, stun)
	local r = myRoot()
	if not r or typeof(vel) ~= "Vector3" then
		return
	end
	if stun and stun > 0 then
		stunUntil = math.max(stunUntil, clock() + stun)
		if blocking then
			setBlock(false)
		end
		if charging then
			setCharge(false)
		end
	end
	knockVel = Vector3.new(vel.X, 0, 0)
	knockUntil = clock() + 0.18
	local v = r.AssemblyLinearVelocity
	r.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(v.Y, 0) + vel.Y, 0)
end
Handlers.Dash = function() end
Handlers.Combo = function(hits)
	comboUntil = clock() + Config.ComboTimeout
	comboNum.Text = hits .. " HITS"
	local best = Config.StyleRanks[1]
	for _, r in ipairs(Config.StyleRanks) do
		if hits >= r.Hits then
			best = r
		end
	end
	comboRank.Text = "STYLE " .. best.Rank
	comboRank.TextColor3 = best.Color
	comboNum.TextColor3 = best.Color
	comboNum.Size = UDim2.new(1, 0, 0.7, 0)
	TweenService:Create(comboNum, TweenInfo.new(0.12), { Size = UDim2.new(1, 0, 0.55, 0) }):Play()
end
Handlers.Cooldown = function(id, dur)
	Cooldowns[id] = { Start = clock(), Duration = dur }
end
Handlers.NoEnergy = function()
	notify("Not enough KI - hold Q to charge", Color3.fromRGB(120, 200, 255))
end
Handlers.KO = function(t)
	koUntil = clock() + t
	koLabel.Visible = true
	setBlock(false)
	setCharge(false)
	if Training.Frame.Visible then
		Training.Cancel()
	end
	task.delay(t, function()
		koLabel.Visible = false
	end)
end
Handlers.LevelUp = function(level, pts, news, nextText)
	playSound("LevelUp")
	LevelPopup.Show(level, pts, news, nextText)
end
Handlers.Unlock = function(id, why)
	local ab = Config.Abilities[id]
	if not ab then
		return
	end
	showBanner("NEW TECHNIQUE: " .. string.upper(ab.Name), ab.Color, 3)
	notify(tostring(why) .. " - equip it in MENU > Techniques", T.Accent)
end
Handlers.Reward = function(r)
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
	notify(msg, T.Gold)
	if r.Quest then
		playSound("Quest")
	end
end
Handlers.Quests = function(active, done)
	if Data then
		Data.Quests, Data.Done = active, done
		Menu.Refresh()
	end
end
Handlers.Dialog = function(id, name, list)
	Dialog.Open(id, name, list)
end
Handlers.RaceResult = function(result)
	if Creator.IsCreating() then
		Creator.Spin(result)
	else
		raceReveal(result)
	end
end
Handlers.World = function(id)
	camPos = nil
	task.delay(1, collectClouds)
	if Data then
		Data.World = id
	end
	local w = Config.WorldById(id)
	if w then
		showBanner(string.upper(w.Name), w.Accent, 2.5)
		playMusic("Music_" .. id)
	end
end
Handlers.CreateFailed = function(reason)
	Creator.Failed(reason)
end
Handlers.Stylist = function()
	Creator.OpenStylist()
end
Handlers.Train = function(stat, token)
	if Data and Data.Created and not Modals.Creator and not Modals.Menu and not Modals.Dialog and not Modals.Intro then
		Training.Start(stat, token)
	else
		Net:FireServer("TrainCancel")
	end
end
Handlers.TrainResult = function(stat, pts, gained, newBelt, tired)
	Training.Result(stat, pts, gained, newBelt, tired)
end
Handlers.Awaken = function(name, desc, need)
	playSound("Transform")
	screenFlash(Color3.fromRGB(255, 230, 120), 0.7, 1)
	showBanner("HIDDEN POTENTIAL AWAKENED: " .. string.upper(tostring(name)), Color3.fromRGB(255, 230, 120), 4)
	notify(tostring(desc) .. "  (POT " .. tostring(need) .. ")", Color3.fromRGB(255, 230, 120))
	shakeAmount = math.max(shakeAmount, 0.8)
end

Net.OnClientEvent:Connect(function(msg, ...)
	local h = Handlers[msg]
	if h then
		local ok, err = pcall(h, ...)
		if not ok then
			warn("[AMRPG] client handler " .. tostring(msg) .. ": " .. tostring(err))
		end
	end
end)

player.CharacterAdded:Connect(function()
	stunUntil, knockUntil, dashUntil = 0, 0, 0
	blocking, charging = false, false
	camPos = nil
	if Training.Frame.Visible then
		Training.Cancel()
	end
end)

task.spawn(function()
	local ok, d = pcall(function()
		return Fn:InvokeServer("Data")
	end)
	if ok and d and not Data then
		applyData(d)
	end
end)
route()
