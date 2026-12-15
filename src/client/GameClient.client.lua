--[[
	ANIME MULTIVERSE RPG  -  CLIENT
	Script type : LocalScript
	Name        : GameClient
	Location    : StarterPlayer > StarterPlayerScripts

	Side-view camera, 2D controls (keyboard, touch, gamepad), pixel-sprite rendering for every
	fighter, HUD, character creator, menus, NPC dialog and all visual effects.
	The client never decides damage - it sends requests and draws what the server reports.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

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

local FONT = Enum.Font.Arcade
local Data = nil -- latest profile snapshot from the server
local isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled

----------------------------------------------------------------
-- UI HELPERS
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
	return new("UICorner", { CornerRadius = UDim.new(0, r or 4) })
end
local function stroke(c, t)
	return new("UIStroke", { Color = c or Color3.fromRGB(10, 8, 20), Thickness = t or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = props.TextScaled ~= false
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0.2
	return new("TextLabel", props)
end

local function button(props, onClick)
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromRGB(60, 50, 110)
	props.AutoButtonColor = true
	local b = new("TextButton", props, { corner(4), stroke() })
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

local gui = new("ScreenGui", { Name = "AMRPG", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
-- BillboardGuis only render outside a ScreenGui, so world sprites live in their own folder
local worldGui = new("Folder", { Name = "AMRPG_World", Parent = player:WaitForChild("PlayerGui") })

local function lookColors(model)
	local look = {
		Skin = model:GetAttribute("L_Skin"), HairColor = model:GetAttribute("L_HairColor"), Eye = model:GetAttribute("L_Eye"),
		Outfit = model:GetAttribute("L_Outfit"), Outfit2 = model:GetAttribute("L_Outfit2"), Accent = model:GetAttribute("L_Accent"),
	}
	local over = nil
	local hairOverride = model:GetAttribute("HairOverride")
	if model:GetAttribute("Transform") and model:GetAttribute("Transform") ~= "" and typeof(hairOverride) == "Color3" then
		over = { Hair = hairOverride }
	end
	return Sprites.Colors(Config, look, over)
end

local function hairName(v)
	if type(v) == "number" then
		return Config.HairStyles[v] or "Spiky"
	end
	return v or "Spiky"
end

----------------------------------------------------------------
-- SPRITE RENDERER  (every model tagged "Sprite")
----------------------------------------------------------------
local SpriteState = {} -- [model] = state
local myFacing = 1
local localAct, localActUntil = nil, 0

local function setLocalAct(name, dur)
	localAct, localActUntil = name, clock() + dur
end

local function makeSprite(model)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not root or SpriteState[model] then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local isEnemy = model:GetAttribute("Enemy") == true
	local isNPC = model:GetAttribute("NPC") == true
	local feetOffset = isEnemy and (0.5 * scale) or (isNPC and 0.5 or 0)
	local bb = new("BillboardGui", {
		Name = "Sprite", Adornee = root, Size = UDim2.new(5 * scale, 0, 6 * scale, 0), StudsOffset = Vector3.new(0, 3 * scale - 3 + feetOffset, 0.5),
		LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 400, Parent = worldGui,
	})
	local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bb })
	-- nameplate
	local tag = new("BillboardGui", {
		Name = "Tag", Adornee = root, Size = UDim2.new(7, 0, 1.4, 0), StudsOffset = Vector3.new(0, 3 * scale + 0.2 + feetOffset, 0.5),
		LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 140, Parent = worldGui,
	})
	local nameColor = isEnemy and Color3.fromRGB(255, 120, 120) or (isNPC and Color3.fromRGB(255, 230, 120) or Color3.fromRGB(150, 230, 255))
	local nameLbl = text({ Size = UDim2.fromScale(1, 0.6), Text = "", TextColor3 = nameColor, Parent = tag })
	local barBack = new("Frame", { Size = UDim2.fromScale(0.8, 0.22), Position = UDim2.fromScale(0.1, 0.7), BackgroundColor3 = Color3.fromRGB(30, 20, 30), BorderSizePixel = 0, Parent = tag }, { stroke(Color3.new(0, 0, 0), 1) })
	local bar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = isEnemy and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(80, 230, 110), BorderSizePixel = 0, Parent = barBack })
	barBack.Visible = not isNPC
	if model == player.Character then
		tag.Enabled = false
	end
	local st = {
		model = model, root = root, bb = bb, holder = holder, tag = tag, nameLbl = nameLbl, bar = bar,
		anim = "idle", animStart = clock(), key = "", lastPos = root.Position, vel = Vector3.zero,
		lastHP = model:GetAttribute("HP") or 1, flashUntil = 0, cache = {}, isEnemy = isEnemy, isNPC = isNPC,
	}
	SpriteState[model] = st
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			bb:Destroy()
			tag:Destroy()
			SpriteState[model] = nil
		end
	end)
	model:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = model:GetAttribute("HP") or 0
		if hp < st.lastHP then
			st.flashUntil = clock() + 0.09
		end
		st.lastHP = hp
	end)
	-- look changes (creator, race change) clear the grid cache
	for _, k in ipairs({ "L_Hair", "L_HairColor", "L_Skin", "L_Eye", "L_Outfit", "L_Outfit2", "L_Accent", "L_Build", "Transform" }) do
		model:GetAttributeChangedSignal(k):Connect(function()
			st.cache = {}
			st.key = ""
		end)
	end
end

CollectionService:GetInstanceAddedSignal("Sprite"):Connect(function(m)
	task.spawn(makeSprite, m)
end)
for _, m in ipairs(CollectionService:GetTagged("Sprite")) do
	task.spawn(makeSprite, m)
end

local function chooseAnim(st, t, dt)
	local m = st.model
	local root = st.root
	local p = root.Position
	if dt > 0 then
		local v = (p - st.lastPos) / dt
		st.vel = st.vel:Lerp(v, math.clamp(dt * 12, 0, 1))
	end
	st.lastPos = p
	local vel = st.vel
	if m == player.Character then
		vel = root.AssemblyLinearVelocity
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
	if m == player.Character then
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

local function renderSprites(dt)
	local t = clock()
	local auraTick = math.floor(t * 10)
	for model, st in pairs(SpriteState) do
		if st.root.Parent then
			local anim = chooseAnim(st, t, dt)
			if anim ~= st.anim then
				st.anim = anim
				st.animStart = t
			end
			local def = Sprites.Anims[anim] or Sprites.Anims.idle
			local idx = math.floor((t - st.animStart) * def.Fps)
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
					grid = Sprites.Build(lookColors(model), hairName(model:GetAttribute("L_Hair")), model:GetAttribute("L_Build") or 1, pose)
					st.cache[pose] = grid
				end
				if auraOn then
					local c = model:GetAttribute("AuraColor")
					if typeof(c) ~= "Color3" then
						c = model:GetAttribute("Enraged") and Color3.fromRGB(255, 50, 50) or Config.Palettes.Aura[model:GetAttribute("L_Aura") or 1]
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
			-- nameplate
			local name = model:GetAttribute("Name") or model.Name
			local lvl = model:GetAttribute("Level")
			st.nameLbl.Text = lvl and (name .. "  Lv" .. lvl) or name
			local hp, mhp = model:GetAttribute("HP") or 1, model:GetAttribute("MaxHP") or 1
			st.bar.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
			st.tag.Enabled = model ~= player.Character
		end
	end
end

----------------------------------------------------------------
-- HUD
----------------------------------------------------------------
local hud = new("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })

local function bar(parent, pos, size, color, label)
	local back = new("Frame", { Position = pos, Size = size, BackgroundColor3 = Color3.fromRGB(25, 20, 40), BorderSizePixel = 0, Parent = parent }, { stroke(Color3.fromRGB(10, 8, 20), 3) })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0, Parent = back })
	local lbl = text({ Size = UDim2.fromScale(1, 1), Text = label or "", ZIndex = 3, Parent = back })
	return fill, lbl
end

local topLeft = new("Frame", { Position = UDim2.new(0, 16, 0, 16), Size = UDim2.new(0, 330, 0, 108), BackgroundColor3 = Color3.fromRGB(20, 16, 36), BackgroundTransparency = 0.25, Parent = hud }, { corner(6), stroke(Color3.fromRGB(120, 255, 230), 2) })
local nameLbl = text({ Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(1, -20, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, Parent = topLeft })
local hpFill, hpLbl = bar(topLeft, UDim2.new(0, 10, 0, 30), UDim2.new(1, -20, 0, 22), Color3.fromRGB(80, 220, 100))
local enFill, enLbl = bar(topLeft, UDim2.new(0, 10, 0, 56), UDim2.new(1, -20, 0, 16), Color3.fromRGB(90, 180, 255))
local xpFill, xpLbl = bar(topLeft, UDim2.new(0, 10, 0, 78), UDim2.new(1, -20, 0, 12), Color3.fromRGB(255, 200, 60))
local formLbl = text({ Position = UDim2.new(0, 16, 0, 128), Size = UDim2.new(0, 330, 0, 22), Text = "", TextColor3 = Color3.fromRGB(255, 230, 120), TextXAlignment = Enum.TextXAlignment.Left, Parent = hud })
local goldLbl = text({ Position = UDim2.new(0, 16, 0, 150), Size = UDim2.new(0, 330, 0, 20), Text = "", TextColor3 = Color3.fromRGB(255, 220, 90), TextXAlignment = Enum.TextXAlignment.Left, Parent = hud })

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
	local f = new("Frame", { Size = UDim2.new(0, 76, 0, 76), BackgroundColor3 = i == 5 and Color3.fromRGB(90, 30, 60) or Color3.fromRGB(35, 30, 70), Parent = abilityBar }, { corner(6), stroke(Color3.fromRGB(10, 8, 20), 3) })
	local nm = text({ Position = UDim2.new(0, 4, 0, 18), Size = UDim2.new(1, -8, 0, 34), Text = "", TextWrapped = true, Parent = f })
	text({ Position = UDim2.new(0, 4, 0, 2), Size = UDim2.new(0, 20, 0, 16), Text = keyNames[i], TextColor3 = Color3.fromRGB(255, 230, 120), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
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
		return Data.Ultimate
	end
	local id = Data.Equipped[i]
	return id ~= "" and id or nil
end

-- notifications
local notifyList = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.new(0.6, 0, 0, 200), BackgroundTransparency = 1, Parent = gui })
new("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = notifyList })
local function notify(msg, color)
	local l = text({ Size = UDim2.new(1, 0, 0, 26), Text = msg, TextColor3 = color or Color3.new(1, 1, 1), Parent = notifyList })
	task.delay(3.5, function()
		TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.5)
		l:Destroy()
	end)
end

local banner = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.new(0.7, 0, 0, 60), Text = "", Visible = false, ZIndex = 20, Parent = gui })
local function showBanner(msg, color, dur)
	banner.Text = msg
	banner.TextColor3 = color or Color3.new(1, 1, 1)
	banner.Visible = true
	banner.Size = UDim2.new(0.9, 0, 0, 80)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.7, 0, 0, 60) }):Play()
	local token = {}
	banner:SetAttribute("Token", tostring(token))
	task.delay(dur or 2.2, function()
		if banner:GetAttribute("Token") == tostring(token) then
			banner.Visible = false
		end
	end)
end

local koLabel = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.5, 0, 0, 90), Text = "K.O.", TextColor3 = Color3.fromRGB(255, 70, 70), Visible = false, ZIndex = 30, Parent = gui })

----------------------------------------------------------------
-- FX  (pixel-styled: blocks, not smooth spheres)
----------------------------------------------------------------
local fxFolder = new("Folder", { Name = "ClientFX", Parent = Workspace })
local shakeAmount = 0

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
	local l = text({ Size = UDim2.fromScale(1, 1), Text = msg, TextColor3 = color or Color3.new(1, 1, 1), Parent = bb })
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
		local dir = Vector3.new(math.random(-10, 10), math.random(-4, 10), 0).Unit * math.random(3, 7)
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
	return r and (r.Position - pos).Magnitude < (dist or 120)
end

local Projs = {}
local FX = {}

function FX.Hit(d)
	if not near(d.Pos, 160) then
		return
	end
	local c = d.Color or (d.Crit and Color3.fromRGB(255, 220, 60) or Color3.fromRGB(255, 255, 255))
	sparks(d.Pos, c, d.Small and 2 or (d.Big and 8 or 4), d.Big and 0.7 or 0.45)
	local col = d.Crit and Color3.fromRGB(255, 220, 60) or (d.From == player.UserId and Color3.new(1, 1, 1) or Color3.fromRGB(255, 110, 110))
	floatText(d.Pos, (d.Crit and "CRIT " or "") .. tostring(d.Dmg), col, d.Crit or d.Big)
	if d.Big and near(d.Pos, 60) then
		shakeAmount = math.max(shakeAmount, 0.35)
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
	if near(d.Pos, 40) then
		shakeAmount = math.max(shakeAmount, 0.5)
	end
end

function FX.Block(d)
	sparks(d.Pos, Color3.fromRGB(120, 200, 255), 3, 0.4)
end

function FX.Proj(d)
	local s = d.Size or 1.2
	local p = fxPart({ Size = Vector3.new(s, s, s), Position = Vector3.new(d.X, d.Y, 0.5), Color = d.Color })
	local core = fxPart({ Size = Vector3.new(s * 0.55, s * 0.55, s * 0.6), Position = p.Position + Vector3.new(0, 0, 0.3), Color = Color3.new(1, 1, 1) })
	Projs[d.Id] = { Part = p, Core = core, X = d.X, Y = d.Y, Dir = d.Dir, Speed = d.Speed, Range = d.Range, T = 0, Color = d.Color }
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
	if d.Ultimate and near(d.From, 120) then
		shakeAmount = math.max(shakeAmount, 0.8)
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
		end
	end
end

----------------------------------------------------------------
-- CONTROLS
----------------------------------------------------------------
local held = {}
local stunUntil, koUntil, dashUntil, knockUntil = 0, 0, 0, 0
local knockVel = Vector3.zero
local dashDir = 1
local lastDashLocal = 0
local doubleJumped = false
local blocking, charging = false, false
local menuOpen = false
local touchMove = 0
local padMove = 0

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function canControl()
	return Data and Data.Created and clock() > stunUntil and clock() > koUntil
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
	elseif not doubleJumped then
		doubleJumped = true -- anime double jump
		local v = r.AssemblyLinearVelocity
		r.AssemblyLinearVelocity = Vector3.new(v.X, 58, 0)
		sparks(r.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(220, 240, 255), 4, 0.4)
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
	dashDir = dir
	local spd = 75 + (Data and Data.Eff.SPD or 0) * 0.6
	dashUntil = t + 0.17 * ((Data and Data.Race == "Wraith") and 1.4 or 1)
	knockVel = Vector3.new(dir * spd, 0, 0)
	Net:FireServer("Dash", dir)
	setLocalAct("dash", 0.18)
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
	if Data and Data.Created and Menu then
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

UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local k = input.KeyCode
	if k == Config.Keys.Left or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
		held.Left = true
	elseif k == Config.Keys.Right or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
		held.Right = true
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
		padMove = math.abs(x) > 0.3 and (x > 0 and 1 or -1) or 0
	end
end)

-- touch controls
if UIS.TouchEnabled then
	local pad = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = hud })
	local function touchBtn(label, pos, size, onDown, onUp, color)
		local b = new("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, Text = label, Font = FONT, TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = color or Color3.fromRGB(40, 35, 80), BackgroundTransparency = 0.25, Parent = pad,
		}, { corner(40), stroke(Color3.fromRGB(10, 8, 20), 3) })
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
	touchBtn("MENU", UDim2.new(1, -40, 0.3, 0), s, toggleMenu)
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
-- PER-FRAME: movement, z-lock, camera, sprites, HUD
----------------------------------------------------------------
local camPos = nil
RunService:BindToRenderStep("AMRPG", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local h, r = humanoid(), myRoot()
	local t = clock()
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
		if canControl() and not blocking and not charging and not menuOpen then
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
	camera.FieldOfView = Config.Camera.FieldOfView
	if r then
		local target = r.Position + Vector3.new(myFacing * Config.Camera.LookAhead, Config.Camera.Height, 0)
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
	renderSprites(dt)
end)

-- HUD refresh (10 Hz is plenty)
task.spawn(function()
	while true do
		task.wait(0.1)
		local c = player.Character
		if Data and c then
			local hp, mhp = c:GetAttribute("HP") or 0, c:GetAttribute("MaxHP") or 1
			local en, men = c:GetAttribute("EN") or 0, c:GetAttribute("MaxEN") or 1
			hpFill.Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1)
			hpLbl.Text = "HP " .. math.floor(hp) .. " / " .. math.floor(mhp)
			enFill.Size = UDim2.fromScale(math.clamp(en / men, 0, 1), 1)
			enLbl.Text = "KI " .. math.floor(en)
			xpFill.Size = UDim2.fromScale(math.clamp(Data.XP / Data.XPNext, 0, 1), 1)
			local race = Config.Races[Data.Race]
			nameLbl.Text = Data.Name .. "  Lv " .. Data.Level .. "  " .. Data.Race
			nameLbl.TextColor3 = Config.Rarities[race.Rarity].Color
			local tf = c:GetAttribute("Transform")
			formLbl.Text = (tf and tf ~= "") and ("FORM: " .. tf) or ("POWER " .. Data.Power .. (Data.StatPoints > 0 and ("   +" .. Data.StatPoints .. " PTS [M]") or ""))
			goldLbl.Text = "GOLD " .. Data.Gold .. "   RACE SPINS " .. Data.RaceSpins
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
					if m:GetAttribute("Boss") and (st.root.Position - r.Position).Magnitude < bd and (m:GetAttribute("HP") or 0) > 0 then
						best, bd = m, (st.root.Position - r.Position).Magnitude
					end
				end
			end
			bossFrame.Visible = best ~= nil
			if best then
				bossName.Text = (best:GetAttribute("Name") or "?") .. "  Lv" .. (best:GetAttribute("Level") or "?") .. (best:GetAttribute("Enraged") and "  [ENRAGED]" or "")
				bossFill.Size = UDim2.fromScale(math.clamp((best:GetAttribute("HP") or 0) / (best:GetAttribute("MaxHP") or 1), 0, 1), 1)
			end
		end
	end
end)

----------------------------------------------------------------
-- PANELS (shared look)
----------------------------------------------------------------
local function panel(title, size)
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = Color3.fromRGB(22, 18, 42), Visible = false, ZIndex = 10, Parent = gui }, { corner(8), stroke(Color3.fromRGB(120, 255, 230), 3) })
	text({ Position = UDim2.new(0, 0, 0, 6), Size = UDim2.new(1, 0, 0, 34), Text = title, TextColor3 = Color3.fromRGB(120, 255, 230), ZIndex = 11, Parent = f })
	return f
end

local function scroll(parent, pos, size)
	local s = new("ScrollingFrame", { Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 11, Parent = parent })
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	return s
end

local function clearList(s)
	for _, c in ipairs(s:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

----------------------------------------------------------------
-- CHARACTER CREATOR
----------------------------------------------------------------
local Creator = {}
do
	local f = panel("CREATE YOUR FIGHTER", UDim2.new(0, 760, 0, 520))
	f.ZIndex = 40
	local look = table.clone(Config.DefaultAppearance)
	local previewBox = new("Frame", { Position = UDim2.new(0, 20, 0, 50), Size = UDim2.new(0, 240, 0, 288), BackgroundColor3 = Color3.fromRGB(60, 90, 160), ZIndex = 11, Parent = f }, { corner(6), stroke() })
	local preview = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 12, Parent = previewBox })
	local raceLbl = text({ Position = UDim2.new(0, 20, 0, 346), Size = UDim2.new(0, 240, 0, 26), Text = "", ZIndex = 11, Parent = f })
	local raceDesc = text({ Position = UDim2.new(0, 20, 0, 372), Size = UDim2.new(0, 240, 0, 40), Text = "", TextWrapped = true, TextColor3 = Color3.fromRGB(200, 200, 220), ZIndex = 11, Parent = f })
	local spinBtn = button({ Position = UDim2.new(0, 20, 0, 418), Size = UDim2.new(0, 240, 0, 36), Text = "SPIN RACE", BackgroundColor3 = Color3.fromRGB(150, 60, 200), ZIndex = 11, Parent = f }, function()
		Net:FireServer("SpinRace")
	end)
	local nameBox = new("TextBox", { Position = UDim2.new(0, 290, 0, 50), Size = UDim2.new(0, 450, 0, 34), PlaceholderText = "Fighter name", Text = "", Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(40, 35, 70), ClearTextOnFocus = false, ZIndex = 11, Parent = f }, { corner(4), stroke() })
	local rows = {
		{ "Hair Style", "Hair", #Config.HairStyles }, { "Hair Colour", "HairColor", #Config.Palettes.Hair },
		{ "Skin", "Skin", #Config.Palettes.Skin }, { "Eyes", "Eye", #Config.Palettes.Eye },
		{ "Top", "Outfit", #Config.Palettes.Outfit }, { "Pants", "Outfit2", #Config.Palettes.Outfit },
		{ "Belt + Boots", "Accent", #Config.Palettes.Outfit }, { "Aura", "Aura", #Config.Palettes.Aura },
		{ "Build", "Build", #Config.Builds },
	}
	local valueLbls = {}
	local redraw
	for i, row in ipairs(rows) do
		local y = 92 + (i - 1) * 34
		text({ Position = UDim2.new(0, 290, 0, y), Size = UDim2.new(0, 170, 0, 28), Text = row[1], TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11, Parent = f })
		button({ Position = UDim2.new(0, 470, 0, y), Size = UDim2.new(0, 40, 0, 28), Text = "<", ZIndex = 11, Parent = f }, function()
			look[row[2]] = (look[row[2]] - 2) % row[3] + 1
			redraw()
		end)
		valueLbls[row[2]] = text({ Position = UDim2.new(0, 515, 0, y), Size = UDim2.new(0, 170, 0, 28), Text = "", ZIndex = 11, Parent = f })
		button({ Position = UDim2.new(0, 690, 0, y), Size = UDim2.new(0, 40, 0, 28), Text = ">", ZIndex = 11, Parent = f }, function()
			look[row[2]] = look[row[2]] % row[3] + 1
			redraw()
		end)
	end
	local statsLbl = text({ Position = UDim2.new(0, 290, 0, 402), Size = UDim2.new(0, 300, 0, 50), Text = "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11, Parent = f })
	local rerollBtn = button({ Position = UDim2.new(0, 600, 0, 410), Size = UDim2.new(0, 140, 0, 34), Text = "REROLL STATS", ZIndex = 11, Parent = f }, function()
		Net:FireServer("RerollStats")
	end)
	button({ Position = UDim2.new(0, 290, 0, 462), Size = UDim2.new(0, 450, 0, 44), Text = "BEGIN YOUR JOURNEY", BackgroundColor3 = Color3.fromRGB(60, 170, 90), ZIndex = 11, Parent = f }, function()
		local d = table.clone(look)
		d.Name = nameBox.Text
		Net:FireServer("Create", d)
	end)

	local poses = { "idle1", "idle2", "punch1", "kick", "heavy", "cast", "charge" }
	local poseI = 1
	redraw = function()
		local P = Config.Palettes
		valueLbls.Hair.Text = Config.HairStyles[look.Hair]
		valueLbls.Build.Text = Config.Builds[look.Build]
		for _, k in ipairs({ "HairColor", "Skin", "Eye", "Outfit", "Outfit2", "Accent", "Aura" }) do
			valueLbls[k].Text = "#" .. look[k]
			local pal = (k == "HairColor" and P.Hair) or (k == "Outfit2" or k == "Accent") and P.Outfit or P[k]
			valueLbls[k].TextColor3 = pal[look[k]]
		end
		local colors = Sprites.Colors(Config, look)
		local grid = Sprites.Build(colors, Config.HairStyles[look.Hair], look.Build, poses[poseI])
		if poses[poseI] == "charge" then
			grid = Sprites.WithAura(grid, P.Aura[look.Aura], math.random(1, 999))
		end
		Sprites.Draw(preview, grid, false)
		for _, c in ipairs(preview:GetChildren()) do
			c.ZIndex = 12
		end
	end
	function Creator.Refresh()
		if not Data then
			return
		end
		local race = Config.Races[Data.Race]
		raceLbl.Text = Data.Race .. " (" .. race.Rarity .. ")"
		raceLbl.TextColor3 = Config.Rarities[race.Rarity].Color
		raceDesc.Text = race.Desc .. " " .. race.PassiveDesc
		spinBtn.Text = "SPIN RACE (" .. Data.RaceSpins .. " left)"
		local s = Data.Stats
		statsLbl.Text = string.format("STR %d  SPD %d  DEF %d  ENG %d  POT %d", s.STR, s.SPD, s.DEF, s.ENG, s.POT)
		rerollBtn.Text = "REROLL (" .. Data.StatRerolls .. ")"
		look = table.clone(Data.Look)
		for k, v in pairs(Config.DefaultAppearance) do
			look[k] = look[k] or v
		end
		redraw()
	end
	function Creator.Show(on)
		f.Visible = on
		hud.Visible = not on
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
	-- race spin roulette
	Creator.Spin = function(result)
		task.spawn(function()
			for i = 1, 18 do
				local id = Config.RaceOrder[math.random(1, #Config.RaceOrder)]
				raceLbl.Text = id
				raceLbl.TextColor3 = Config.Rarities[Config.Races[id].Rarity].Color
				task.wait(0.04 + i * 0.008)
			end
			local race = Config.Races[result]
			showBanner(result .. "  [" .. race.Rarity .. "]", Config.Rarities[race.Rarity].Color, 2.5)
			Creator.Refresh()
		end)
	end
	Creator.Frame = f
end

----------------------------------------------------------------
-- MENU (M): Stats / Techniques / Race / Quests
----------------------------------------------------------------
Menu = {}
do
	local f = panel("MENU", UDim2.new(0, 720, 0, 480))
	local tabs = {}
	local content = new("Frame", { Position = UDim2.new(0, 16, 0, 90), Size = UDim2.new(1, -32, 1, -104), BackgroundTransparency = 1, ZIndex = 11, Parent = f })
	local current = "Stats"
	local render
	for i, name in ipairs({ "Stats", "Techniques", "Race", "Quests" }) do
		tabs[name] = button({ Position = UDim2.new(0, 16 + (i - 1) * 172, 0, 46), Size = UDim2.new(0, 164, 0, 34), Text = string.upper(name), ZIndex = 11, Parent = f }, function()
			current = name
			render()
		end)
	end
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.new(0, 34, 0, 30), Text = "X", BackgroundColor3 = Color3.fromRGB(170, 50, 60), ZIndex = 12, Parent = f }, function()
		Menu.Toggle()
	end)

	local function row(parent, h)
		return new("Frame", { Size = UDim2.new(1, -10, 0, h), BackgroundColor3 = Color3.fromRGB(35, 30, 64), ZIndex = 11, Parent = parent }, { corner(4) })
	end

	render = function()
		for n, b in pairs(tabs) do
			b.BackgroundColor3 = n == current and Color3.fromRGB(110, 80, 200) or Color3.fromRGB(60, 50, 110)
		end
		for _, c in ipairs(content:GetChildren()) do
			c:Destroy()
		end
		if not Data then
			return
		end
		if current == "Stats" then
			text({ Size = UDim2.new(1, 0, 0, 26), Text = "Stat points: " .. Data.StatPoints .. "     Power Level: " .. Data.Power .. "     Best combo: " .. Data.BestCombo, TextColor3 = Color3.fromRGB(255, 230, 120), ZIndex = 11, Parent = content })
			for i, k in ipairs(Config.StatOrder) do
				local y = 34 + (i - 1) * 52
				local info = Config.StatInfo[k]
				local r = new("Frame", { Position = UDim2.new(0, 0, 0, y), Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = Color3.fromRGB(35, 30, 64), ZIndex = 11, Parent = content }, { corner(4) })
				text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(0, 260, 0, 22), Text = info.Name .. "  " .. Data.Stats[k] .. "  (" .. Data.Eff[k] .. ")", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				text({ Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(0, 440, 0, 18), Text = info.Desc, TextColor3 = Color3.fromRGB(190, 190, 210), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				for j, n in ipairs({ 1, 5, 10 }) do
					button({ Position = UDim2.new(1, -190 + (j - 1) * 62, 0, 8), Size = UDim2.new(0, 56, 0, 30), Text = "+" .. n, ZIndex = 12, Parent = r }, function()
						Net:FireServer("Alloc", k, n)
					end)
				end
			end
			if Data.Level < 5 and Data.StatRerolls > 0 then
				button({ Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(0, 260, 0, 32), Text = "REROLL START STATS (" .. Data.StatRerolls .. ")", ZIndex = 11, Parent = content }, function()
					Net:FireServer("RerollStats")
				end)
			end
		elseif current == "Techniques" then
			local list = scroll(content, UDim2.new(), UDim2.fromScale(1, 1))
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
				text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(0, 420, 0, 22), Text = title, TextColor3 = owned and Color3.new(1, 1, 1) or Color3.fromRGB(150, 150, 160), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				text({ Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(0, 440, 0, 26), Text = (owned and ab.Desc or ("Locked - " .. ab.Source)) .. "  (" .. ab.Cost .. " KI, " .. ab.Cooldown .. "s)", TextWrapped = true, TextColor3 = Color3.fromRGB(190, 190, 210), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				if owned then
					if ab.Ultimate then
						button({ Position = UDim2.new(1, -110, 0, 12), Size = UDim2.new(0, 100, 0, 32), Text = Data.Ultimate == id and "EQUIPPED" or "SET [R]", ZIndex = 12, Parent = r }, function()
							Net:FireServer("Equip", "U", id)
						end)
					else
						for s = 1, 4 do
							local on = Data.Equipped[s] == id
							button({ Position = UDim2.new(1, -200 + (s - 1) * 48, 0, 12), Size = UDim2.new(0, 42, 0, 32), Text = tostring(s), BackgroundColor3 = on and Color3.fromRGB(60, 170, 90) or nil, ZIndex = 12, Parent = r }, function()
								Net:FireServer("Equip", s, id)
							end)
						end
					end
				end
			end
		elseif current == "Race" then
			local race = Config.Races[Data.Race]
			text({ Size = UDim2.new(1, 0, 0, 34), Text = Data.Race .. "  [" .. race.Rarity .. "]", TextColor3 = Config.Rarities[race.Rarity].Color, ZIndex = 11, Parent = content })
			text({ Position = UDim2.new(0, 0, 0, 38), Size = UDim2.new(1, 0, 0, 24), Text = race.Desc, ZIndex = 11, Parent = content })
			text({ Position = UDim2.new(0, 0, 0, 64), Size = UDim2.new(1, 0, 0, 24), Text = race.Passive .. ": " .. race.PassiveDesc, TextColor3 = Color3.fromRGB(255, 230, 120), ZIndex = 11, Parent = content })
			local forms = {}
			for _, t in ipairs(Config.Transformations[Data.Race]) do
				table.insert(forms, t.Name .. " (Lv " .. t.Level .. ", x" .. t.Mult .. ")")
			end
			text({ Position = UDim2.new(0, 0, 0, 92), Size = UDim2.new(1, 0, 0, 24), Text = "Forms [T]: " .. table.concat(forms, "  >  "), ZIndex = 11, Parent = content })
			-- odds table: transparency builds trust
			local total = 0
			for _, id in ipairs(Config.RaceOrder) do
				total += Config.Races[id].Weight
			end
			for i, id in ipairs(Config.RaceOrder) do
				local r = Config.Races[id]
				text({ Position = UDim2.new(((i - 1) % 2) * 0.5, 0, 0, 128 + math.floor((i - 1) / 2) * 26), Size = UDim2.new(0.5, 0, 0, 24), Text = string.format("%s  %s  %.1f%%", id, r.Rarity, r.Weight / total * 100), TextColor3 = Config.Rarities[r.Rarity].Color, ZIndex = 11, Parent = content })
			end
			text({ Position = UDim2.new(0, 0, 0, 238), Size = UDim2.new(1, 0, 0, 22), Text = "Pity: Epic+ guaranteed in " .. (Config.RacePity - Data.SpinPity) .. " spins. Level, stats and techniques are kept.", TextColor3 = Color3.fromRGB(190, 190, 210), ZIndex = 11, Parent = content })
			button({ Position = UDim2.new(0.5, -150, 0, 276), Size = UDim2.new(0, 300, 0, 44), Text = "SPIN RACE (" .. Data.RaceSpins .. ")", BackgroundColor3 = Color3.fromRGB(150, 60, 200), ZIndex = 11, Parent = content }, function()
				Net:FireServer("SpinRace")
			end)
		elseif current == "Quests" then
			local list = scroll(content, UDim2.new(), UDim2.fromScale(1, 1))
			local n = 0
			for qid, prog in pairs(Data.Quests) do
				local q = Config.Quests[qid]
				if q then
					n += 1
					local r = row(list, 50)
					text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(1, -16, 0, 22), Text = q.Name .. "   " .. prog .. " / " .. q.Count .. (prog >= q.Count and "   READY" or ""), TextColor3 = prog >= q.Count and Color3.fromRGB(120, 255, 160) or Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
					text({ Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(1, -16, 0, 20), Text = q.Desc, TextColor3 = Color3.fromRGB(190, 190, 210), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				end
			end
			if n == 0 then
				text({ Size = UDim2.new(1, 0, 0, 30), Text = "No active quests. Talk to NPCs with [E].", ZIndex = 11, Parent = list })
			end
		end
	end
	function Menu.Toggle()
		f.Visible = not f.Visible
		menuOpen = f.Visible
		if f.Visible then
			render()
		end
	end
	function Menu.Refresh()
		if f.Visible then
			render()
		end
	end
	local hint = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.new(0, 120, 0, 36), Text = "MENU [M]", Parent = hud }, function()
		Menu.Toggle()
	end)
	hint.Visible = not UIS.TouchEnabled
	text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 58), Size = UDim2.new(0, 360, 0, 16), Text = "A/D move  SPACE jump x2  Z light  X heavy  C block", TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Right, Visible = not UIS.TouchEnabled, Parent = hud })
	text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 76), Size = UDim2.new(0, 360, 0, 16), Text = "SHIFT dash  1-4 skills  R ultimate  Q charge  T transform", TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Right, Visible = not UIS.TouchEnabled, Parent = hud })
end

----------------------------------------------------------------
-- NPC DIALOG
----------------------------------------------------------------
local Dialog = {}
do
	local f = panel("", UDim2.new(0, 640, 0, 400))
	local title = f:FindFirstChildOfClass("TextLabel")
	local list = scroll(f, UDim2.new(0, 16, 0, 50), UDim2.new(1, -32, 1, -100))
	button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(0, 160, 0, 34), Text = "CLOSE", ZIndex = 11, Parent = f }, function()
		f.Visible = false
		menuOpen = false
	end)
	function Dialog.Open(npcId, npcName, quests)
		title.Text = npcName
		clearList(list)
		table.sort(quests, function(a, b)
			local order = { claim = 1, available = 2, active = 3, done = 4, locked = 5 }
			return order[a.State] < order[b.State]
		end)
		for i, e in ipairs(quests) do
			local q = Config.Quests[e.Id]
			if e.State ~= "locked" then
				local r = new("Frame", { Size = UDim2.new(1, -10, 0, 70), LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(35, 30, 64), ZIndex = 11, Parent = list }, { corner(4) })
				text({ Position = UDim2.new(0, 8, 0, 2), Size = UDim2.new(1, -150, 0, 22), Text = q.Name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				local reward = "+" .. q.XP .. " XP  +" .. q.Gold .. " Gold" .. (q.RaceSpins and ("  +" .. q.RaceSpins .. " Race Spin") or "") .. (q.Ability and ("  + " .. Config.Abilities[q.Ability].Name) or "")
				text({ Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(1, -150, 0, 26), Text = q.Desc, TextWrapped = true, TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				text({ Position = UDim2.new(0, 8, 0, 50), Size = UDim2.new(1, -150, 0, 16), Text = reward, TextColor3 = Color3.fromRGB(255, 220, 90), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = r })
				local label, color, action = "", Color3.fromRGB(60, 50, 110), nil
				if e.State == "available" then
					label, color, action = "ACCEPT", Color3.fromRGB(60, 120, 200), "accept"
				elseif e.State == "claim" then
					label, color, action = "CLAIM!", Color3.fromRGB(60, 170, 90), "claim"
				elseif e.State == "active" then
					label = e.Progress .. "/" .. q.Count
				else
					label = "DONE"
				end
				button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0, 120, 0, 36), Text = label, BackgroundColor3 = color, ZIndex = 12, Parent = r }, function()
					if action then
						Net:FireServer("Quest", action, e.Id)
						f.Visible = false
						menuOpen = false
					end
				end)
			end
		end
		f.Visible = true
		menuOpen = true
	end
end

----------------------------------------------------------------
-- SERVER MESSAGES
----------------------------------------------------------------
local function applyData(d)
	Data = d
	if not d then
		return
	end
	if d.Created then
		if Creator.Frame.Visible then
			Creator.Show(false)
			showBanner("WELCOME TO THE MULTIVERSE, " .. string.upper(d.Name), Color3.fromRGB(120, 255, 230), 3)
		end
		hud.Visible = true
	else
		Creator.Show(true)
		Creator.Refresh()
	end
	Menu.Refresh()
end

local Handlers = {}
Handlers.Data = applyData
Handlers.FX = function(kind, d)
	local f = FX[kind]
	if f then
		local ok, err = pcall(f, d)
		if not ok then
			warn("[AMRPG] FX " .. kind .. ": " .. tostring(err))
		end
	end
end
Handlers.Notify = notify
Handlers.Knock = function(vel, stun)
	local r = myRoot()
	if not r then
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
	task.delay(t, function()
		koLabel.Visible = false
	end)
end
Handlers.LevelUp = function(level, pts)
	showBanner("LEVEL " .. level .. "!  +" .. pts .. " STAT POINTS", Color3.fromRGB(255, 230, 120), 2.5)
end
Handlers.Unlock = function(id, why)
	local ab = Config.Abilities[id]
	showBanner("NEW TECHNIQUE: " .. string.upper(ab.Name), ab.Color, 3)
	notify(why .. " - equip it in MENU > Techniques", Color3.fromRGB(255, 220, 120))
end
Handlers.Reward = function(r)
	local msg = "+" .. math.floor(r.XP or 0) .. " XP  +" .. (r.Gold or 0) .. " Gold"
	if r.Bonus and r.Bonus > 0 then
		msg ..= "  (style +" .. math.floor(r.Bonus * 100) .. "%)"
	end
	if r.Spins then
		msg ..= "  +" .. r.Spins .. " Race Spin"
	end
	notify(msg, Color3.fromRGB(255, 220, 90))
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
	if Creator.Frame.Visible then
		Creator.Spin(result)
	else
		local race = Config.Races[result]
		showBanner("RACE: " .. result .. "  [" .. race.Rarity .. "]", Config.Rarities[race.Rarity].Color, 3)
	end
end
Handlers.World = function(id)
	camPos = nil
	for _, w in ipairs(Config.Worlds) do
		if w.Id == id then
			showBanner(string.upper(w.Name), w.Accent, 2.5)
		end
	end
end

Net.OnClientEvent:Connect(function(msg, ...)
	local h = Handlers[msg]
	if h then
		h(...)
	end
end)

player.CharacterAdded:Connect(function()
	stunUntil, knockUntil, dashUntil = 0, 0, 0
	blocking, charging = false, false
	camPos = nil
end)

task.spawn(function()
	local d = Fn:InvokeServer("Data")
	if d and not Data then
		applyData(d)
	end
end)
