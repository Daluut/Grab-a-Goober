--[[
	WORLD: CLOUDS  (ModuleScript: StarterPlayerScripts.World.Clouds)
	The server builds the clouds; each client drifts them locally (no network cost).
	Init(W) receives the shared world table built by WorldClient.
]]
local Workspace = game:GetService("Workspace")
local Clouds = {}

function Clouds.Init(W)
	local Config, Sprites, Store, Audio, Kit = W.Config, W.Sprites, W.Store, W.Audio, W.Kit
	local new, text, button, panel, scroll, clearChildren = W.new, W.text, W.button, W.panel, W.scroll, W.clearChildren
	local stroke, corner, lift, T, FONT = W.stroke, W.corner, W.lift, W.T, W.FONT
	local player, camera, clock, serverTime, isTouch = W.player, W.camera, W.clock, W.serverTime, W.isTouch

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
				if not W.camX or math.abs(piv.Position.X - W.camX) < 260 then
					local x = piv.Position.X + c.Speed * dt
					if x > c.X1 then
						x = c.X0
					end
					m:PivotTo(piv + Vector3.new(x - piv.Position.X, 0, 0))
				end
			end
		end
	end
	Clouds.Collect = collectClouds
	Clouds.Step = driftClouds
end

return Clouds
