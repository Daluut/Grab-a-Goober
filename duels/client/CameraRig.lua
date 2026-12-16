--[[
	CAMERA RIG  (StarterPlayerScripts.Duels.CameraRig)
	A fixed side-on camera that always shows the whole stage, with the floor 22 % up the screen.
	On narrow screens (4:3 tablets) it pulls back just enough to keep both walls in view.

	CameraRig.View()   -> { Height, Distance, CenterY }   (ArenaView uses this to keep pixels square)
	CameraRig.Apply()  call every frame
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local CameraRig = {}
local Cam = DuelConfig.Camera

function CameraRig.View()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	local aspect = (vp and vp.Y > 0) and vp.X / vp.Y or 16 / 9
	local needW = DuelConfig.Arena.HalfWidth * 2 + 4 -- both walls plus a little air
	local height = math.max(Cam.ViewHeight, needW / aspect)
	local dist = height / 2 / math.tan(math.rad(Cam.FieldOfView) / 2)
	local centerY = DuelConfig.Arena.FloorY + (0.5 - Cam.FloorAt) * height
	return { Height = height, Distance = dist, CenterY = centerY }
end

function CameraRig.Apply(shake)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = CameraRig.View()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = Cam.FieldOfView
	local off = shake or Vector3.zero
	cam.CFrame = CFrame.new(Vector3.new(off.X, v.CenterY + off.Y, v.Distance), Vector3.new(off.X, v.CenterY + off.Y, 0))
end

return CameraRig
