--[[
	GRAPHICS QUALITY  (StarterPlayerScripts.Duels.Quality)   SETTINGS > ACCESS > GRAPHICS: AUTO / LOW / HIGH
	LOW (Kit.LiteFx): half the stage particles and no mist, fewer effects alive at once, no screen-wide effects.
	AUTO starts HIGH and drops to LOW for this session when a fight stays under DuelConfig.Quality.Auto.Fps frames a
	second for Seconds in a row (a single hitch does not count).

	Quality.Set(choice)   Quality.Choice   Quality.Step(dt, fighting)   every frame   Quality.Order
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local Quality = { Choice = "Auto", Order = { "Auto", "Low", "High" }, Dropped = false }
local slow = 0

local function apply()
	local lite = Quality.Choice == "Low" or (Quality.Choice == "Auto" and Quality.Dropped)
	if lite == Kit.LiteFx then
		return
	end
	Kit.LiteFx = lite
	require(script.Parent:WaitForChild("PixelFx")).Lite = lite
	if workspace:FindFirstChild("ArenaView") then -- redraw the stage with the new amount of particles
		require(script.Parent:WaitForChild("ArenaView")).Build()
	end
end

function Quality.Set(choice)
	if not DuelConfig.Quality[choice] then
		return
	end
	Quality.Choice = choice
	Quality.Dropped = false
	slow = 0
	apply()
end

function Quality.Step(dt, fighting)
	if Quality.Choice ~= "Auto" or Quality.Dropped or not fighting or dt <= 0 or dt > 0.5 then
		return
	end
	local A = DuelConfig.Quality.Auto
	slow = 1 / dt < A.Fps and slow + dt or math.max(0, slow - dt * 2)
	if slow >= A.Seconds then
		Quality.Dropped = true
		apply()
	end
end

return Quality
