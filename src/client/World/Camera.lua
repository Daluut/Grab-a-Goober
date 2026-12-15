--[[
	WORLD: CAMERA  (ModuleScript: StarterPlayerScripts.World.Camera)
	Side-view camera on +Z looking at -Z: follows the fighter with a little look-ahead, stays inside
	the current world's walls, eases in for ultimates and shakes on big hits (Settings > Screen shake).
	Init(W) receives the shared world table built by WorldClient.
]]
local Camera = {}

function Camera.Init(W)
	local Config, Store = W.Config, W.Store
	local camera, myRoot = W.camera, W.myRoot

	local function currentWorld()
		if Store.Data and Store.Data.World and Config.WorldById(Store.Data.World) then
			return Store.Data.World
		end
		local r = myRoot()
		return r and Config.WorldAt(r.Position.X) or "Nexus"
	end


	function Camera.Step(dt)
		-- camera
		camera.CameraType = Enum.CameraType.Scriptable
		local fov = Config.Camera.FieldOfView
		if W.clock() < W.zoomUntil then
			fov *= W.zoomAmount
		end
		camera.FieldOfView = camera.FieldOfView + (fov - camera.FieldOfView) * math.clamp(dt * 10, 0, 1)
		local r = W.myRoot()
		if r then
			local target = r.Position + Vector3.new(W.facing * Config.Camera.LookAhead, Config.Camera.Height, 0)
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
			if not W.camPos or (W.camPos - target).Magnitude > 80 then
				W.camPos = target
			end
			W.camPos = W.camPos:Lerp(target, math.clamp(dt * Config.Camera.Smooth, 0, 1))
			local shake = Vector3.zero
			if W.shake > 0.01 and W.setting("Shake") then
				shake = Vector3.new(math.random(-10, 10), math.random(-10, 10), 0) / 10 * W.shake
			end
			W.shake *= math.exp(-dt * 9)
			camera.CFrame = CFrame.lookAt(W.camPos + Vector3.new(0, 0, Config.Camera.Distance) + shake, W.camPos + shake)
			W.camX = W.camPos.X
		end
	end
	Camera.CurrentWorld = currentWorld
end

return Camera
