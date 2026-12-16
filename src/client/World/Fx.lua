--[[
	WORLD: FX  (ModuleScript: StarterPlayerScripts.World.Fx)
	Combat effects the server reports (hits, projectiles, beams, novas, transformations...).
	Pixel-styled: blocks, not smooth spheres.
	Init(W) receives the shared world table built by WorldClient.
]]
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Fx = {}

function Fx.Init(W)
	local Config, Sprites, Store, Audio, Kit = W.Config, W.Sprites, W.Store, W.Audio, W.Kit
	local new, text, button, panel, scroll, clearChildren = W.new, W.text, W.button, W.panel, W.scroll, W.clearChildren
	local stroke, corner, lift, T, FONT = W.stroke, W.corner, W.lift, W.T, W.FONT
	local player, camera, clock, serverTime, isTouch = W.player, W.camera, W.clock, W.serverTime, W.isTouch

	----------------------------------------------------------------
	-- FX  (pixel-styled: blocks, not smooth spheres)
	----------------------------------------------------------------
	local fxFolder = new("Folder", { Name = "ClientFX", Parent = Workspace })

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
		W.hitStopUntil = math.max(W.hitStopUntil, clock() + t)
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
		if W.setting("DamageNumbers") then
			floatText(d.Pos, (d.Crit and "CRIT " or "") .. tostring(d.Dmg), col, d.Crit or d.Big)
		end
		Audio.Play((d.Big or d.Crit) and "HeavyHit" or "Hit", d.Small and 0.5 or 1, 0.95 + math.random() * 0.1)
		if d.Big and near(d.Pos, 60) then
			W.shake = math.max(W.shake, 0.35)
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
		Audio.Play("Parry")
		if near(d.Pos, 40) then
			W.shake = math.max(W.shake, 0.5)
			hitStop(0.1)
		end
	end

	function FX.Block(d)
		sparks(d.Pos, Color3.fromRGB(120, 200, 255), 3, 0.4)
		if near(d.Pos, 80) then
			Audio.Play("Block", 0.7)
		end
	end

	-- every ability's cast sound (Config.AbilitySound: fire crackle, ice chimes, thunder crack, ...)
	function FX.Cast(d)
		if d.Pos and near(d.Pos, 110) then
			Audio.Play(tostring(d.Sound), d.Big and 1 or 0.75, 0.96 + math.random() * 0.08)
		end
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
		if near(d.From, 120) then
			if d.Ultimate then
				W.shake = math.max(W.shake, 0.8)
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
			W.shake = math.max(W.shake, 0.6)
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
			Audio.Play("Dash", 0.6)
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
			W.shake = math.max(W.shake, 1)
			Audio.Play("Transform")
		end
		if m == player.Character then
			W.Hud.Flash(d.Color, 0.5, 0.6)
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
			W.shake = math.max(W.shake, d.Power or 0.6)
		end
	end

	function FX.Ultimate(d)
		local root = d.Model and d.Model:FindFirstChild("HumanoidRootPart")
		if root and near(root.Position, 120) then
			Audio.Play("Ultimate")
			-- quick cinematic push-in on whoever is casting
			W.zoomUntil = clock() + 0.9
			W.zoomAmount = d.Model == player.Character and 0.72 or 0.85
			-- the cast banner: a stripe with the caster's portrait sweeps across the screen
			local m = d.Model
			local look = W.Render.LookOf(m)
			W.ctx.Overlays.CastBanner(tostring(d.Name), m == player.Character and "ULTIMATE" or ((m:GetAttribute("Name") or m.Name) .. "  ULTIMATE"), d.Color, next(look) and look or nil, m:GetAttribute("Race"))
		end
	end

	function FX.KO(d)
		sparks(d.Pos, Color3.fromRGB(255, 255, 255), d.Boss and 30 or 10, d.Boss and 1 or 0.6)
		if d.Boss then
			floatText(d.Pos, "K.O.!", Color3.fromRGB(255, 230, 80), true)
			if near(d.Pos, 100) then
				W.shake = 1.2
				hitStop(0.15)
			end
		end
	end
	Fx.Handlers = FX
	Fx.sparks, Fx.floatText, Fx.hitStop, Fx.near = sparks, floatText, hitStop, near
	-- client-side projectile visuals
	function Fx.Step(dt)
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
	end
end

return Fx
