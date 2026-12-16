--[[
	WORLD: RENDER  (ModuleScript: StarterPlayerScripts.World.Render)
	Pixel-sprite renderer for every model tagged "Sprite" (players, enemies, NPCs).
	Other fighters are drawn on a local proxy point that glides after the real position,
	so server-moved enemies look smooth even when replication is choppy.
	Init(W) receives the shared world table built by WorldClient.
]]
local CharArt = require(game:GetService("ReplicatedStorage"):WaitForChild("CharArt"))
local FighterArt = require(game:GetService("ReplicatedStorage"):WaitForChild("FighterArt"))
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local Render = {}

function Render.Init(W)
	local Config, Sprites, Store, Audio, Kit = W.Config, W.Sprites, W.Store, W.Audio, W.Kit
	local new, text, button, panel, scroll, clearChildren = W.new, W.text, W.button, W.panel, W.scroll, W.clearChildren
	local stroke, corner, lift, T, FONT = W.stroke, W.corner, W.lift, W.T, W.FONT
	local player, camera, clock, serverTime, isTouch = W.player, W.camera, W.clock, W.serverTime, W.isTouch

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

	local proxyFolder = new("Folder", { Name = "AMRPG_Proxies", Parent = Workspace })
	local SPRITE_W, SPRITE_H = 5, 6.5 -- studs (20 x 26 pixels at 0.25)

	local function setLocalAct(name, dur)
		W.localAct, W.localActUntil = name, clock() + dur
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
		-- where the floor is, measured down from the root: players' roots sit 3 studs up,
		-- enemy/NPC roots are 5*scale tall parts standing on the floor (centre at 2.5*scale)
		local feet = (isEnemy or isNPC) and 2.5 * scale or 3
		local adornee = root
		local proxy = nil
		if not isMe then
			proxy = new("Part", { Name = model.Name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), Position = root.Position, Parent = proxyFolder })
			adornee = proxy
		end
		local bb = new("BillboardGui", {
			Name = "Sprite", Adornee = adornee, Size = UDim2.new(SPRITE_W * scale, 0, SPRITE_H * scale, 0),
			StudsOffset = Vector3.new(0, SPRITE_H * scale / 2 - feet, 0.5),
			LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 400, Parent = W.worldGui,
		})
		local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = bb })
		-- nameplate
		local tag = new("BillboardGui", {
			Name = "Tag", Adornee = adornee, Size = UDim2.new(7, 0, 1.6, 0), StudsOffset = Vector3.new(0, SPRITE_H * scale - feet + 0.9, 0.5),
			LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 140, Enabled = not isMe, Parent = W.worldGui,
		})
		local nameColor = isEnemy and Color3.fromRGB(255, 120, 120) or (isNPC and T.Accent or Color3.fromRGB(150, 230, 255))
		local nameLbl = text({ Size = UDim2.fromScale(1, 0.55), Text = "", TextColor3 = nameColor, Parent = tag })
		local belt = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(0.3, 0.08), BorderSizePixel = 0, Visible = false, Parent = tag })
		local barBack = new("Frame", { Size = UDim2.fromScale(0.8, 0.2), Position = UDim2.fromScale(0.1, 0.7), BackgroundColor3 = Color3.fromRGB(30, 20, 30), BorderSizePixel = 0, Visible = not isNPC, Parent = tag }, { stroke(Color3.new(0, 0, 0), 1) })
		local bar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = isEnemy and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(80, 230, 110), BorderSizePixel = 0, Parent = barBack })
		local st = {
			model = model, root = root, proxy = proxy, bb = bb, holder = holder, tag = tag, nameLbl = nameLbl, bar = bar, belt = belt,
			anim = "idle", animStart = W.animClock, key = "", lastPos = root.Position, vel = Vector3.zero,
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
				st.inputs = nil
				st.look = nil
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
			if W.localAct and clock() < W.localActUntil then
				return W.localAct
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
			return W.facing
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
				local visible = st.isMe or not W.camX or math.abs(px - W.camX) < CULL_X
				st.bb.Enabled = visible
				if visible then
					local anim = chooseAnim(st, dt)
					if anim ~= st.anim then
						st.anim = anim
						st.animStart = W.animClock
					end
					local def = Sprites.Anims[anim] or Sprites.Anims.idle
					local idx = math.floor((W.animClock - st.animStart) * def.Fps)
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
					local char
					if st.isEnemy then
						char = model:GetAttribute("EnemyId")
					elseif st.isNPC then
						char = model:GetAttribute("NpcId")
					else
						char = FighterArt.LayersReady() and FighterArt.Layered or FighterArt.Player
					end
					local layered = char == FighterArt.Layered
					if char and (layered or FighterArt.Ready(char)) then
						-- animated fighter sheet: every action has its own smooth frame sequence
						local fa = anim
						local vx = st.isMe and st.root.AssemblyLinearVelocity.X or st.vel.X
						if fa == "run" and math.abs(vx) < 9 then
							fa = "walk"
						end
						if fa ~= st.fAnim then
							st.fAnim, st.fStart = fa, W.animClock
						end
						local frame = FighterArt.Frame(char, fa, W.animClock - st.fStart)
						local pulse = auraOn and (auraTick % 4 < 2) or nil
						local fkey = "F" .. frame .. facing .. (flash and "f" or "") .. tostring(pulse) .. (anim == "windup" and "w" or "")
						if fkey ~= st.key then
							st.key = fkey
							local fx
							if flash then
								fx = { Tint = Color3.fromRGB(255, 110, 110), TintAmount = 0.6 }
							elseif anim == "windup" then
								fx = { Tint = Color3.fromRGB(255, 60, 60), TintAmount = 0.35 } -- telegraph: enemy glows red before it strikes
							elseif auraOn then
								local c = model:GetAttribute("AuraColor")
								if typeof(c) ~= "Color3" then
									c = model:GetAttribute("Enraged") and Color3.fromRGB(255, 50, 50) or Config.Palettes.Aura[model:GetAttribute("L_Aura") or 1] or Config.Palettes.Aura[1]
								end
								fx = { Tint = c, TintAmount = pulse and 0.35 or 0.2 }
							end
							if layered then
								st.look = st.look or lookOf(model)
								FighterArt.DrawLayered(st.holder, st.look, frame, facing < 0, fx)
							else
								FighterArt.Draw(st.holder, char, frame, facing < 0, fx)
							end
						end
					elseif key ~= st.key and CharArt.Ready() then
						st.key = key
						if not st.inputs then
							st.inputs = { spriteInputs(model) }
						end
						local fx = {}
						if auraOn then
							local c = model:GetAttribute("AuraColor")
							if typeof(c) ~= "Color3" then
								c = model:GetAttribute("Enraged") and Color3.fromRGB(255, 50, 50) or Config.Palettes.Aura[model:GetAttribute("L_Aura") or 1] or Config.Palettes.Aura[1]
							end
							fx.Aura, fx.AuraTick = c, auraTick
						end
						if flash then
							fx.Tint, fx.TintAmount = Color3.new(1, 1, 1), 0.75
						elseif anim == "windup" then
							fx.Tint, fx.TintAmount = Color3.fromRGB(255, 60, 60), 0.35
						end
						CharArt.Draw(st.holder, st.inputs[1], st.inputs[2], pose, facing < 0, fx)
					elseif key ~= st.key then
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
	Render.State = SpriteState
	Render.Update = renderSprites
	Render.LookOf = lookOf
	W.setLocalAct = setLocalAct
end

return Render
