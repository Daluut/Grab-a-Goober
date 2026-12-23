--[[
	CAMERA RIG  (StarterPlayerScripts.Duels.CameraRig)
	A side-on camera that draws the pixel art SHARP: one art pixel (DuelConfig.Pixel studs) is always a
	whole number of screen pixels (the Scale), and the camera centre is snapped so art pixels start on whole
	screen pixels. The floor sits Camera.FloorAt up the screen.

	The scale is the biggest one that (a) still shows Camera.MinRows art pixels of height and (b) keeps the
	two fighters on screen even when they stand at opposite walls. When the stage is wider than the view,
	the camera pans to follow the middle of the two fighters, stopping at the stage's edges.

	CameraRig.Scale(viewport)  -> whole-number screen pixels per art pixel
	CameraRig.View()           -> { Height, Distance, CenterX, CenterY, Scale, Rows, Cols } (ArenaView, FighterView)
	CameraRig.Follow(x1, x2)   the fighters' x (either may be nil); call every frame before Apply
	CameraRig.Apply(offset)    call every frame (offset: menu drift + shake, snapped to whole screen pixels)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Sheet = require(RS.Duels:WaitForChild("DuelSheet"))
local PixelScale = require(RS.Duels:WaitForChild("PixelScale"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))

local CameraRig = {}
local Cam, A, P = DuelConfig.Camera, DuelConfig.Arena, DuelConfig.Pixel
local focus, aim = 0, 0
local lo, hi = -math.huge, math.huge -- where the centre may go and still show both fighters whole

local function viewport()
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	if not vp or vp.X < 1 or vp.Y < 1 then
		return Vector2.new(1920, 1080)
	end
	return vp
end

-- art pixels the screen must fit across: fighters at both walls, each fully drawn
function CameraRig.SpanCols()
	return math.ceil(A.HalfWidth * 2 / P) + Sheet.FrameW
end

-- Grid: arena-pixel scales must be a multiple of this (2 while a fighter drawn in the new 128 px art is on
-- screen: its pixels are half an arena pixel, so an even scale keeps them whole screen pixels too)
CameraRig.Grid = 1

function CameraRig.Scale(vp)
	vp = vp or viewport()
	local s = PixelScale.Stage(vp, Cam.MinRows, CameraRig.SpanCols(), CameraRig.Grid)
	-- never so small that the stage's painting ends before the screen does (a long phone behind the menus)
	local cover = math.ceil(vp.X / (CameraRig.StageWidth or 576) / CameraRig.Grid) * CameraRig.Grid
	return vp.Y < 560 and math.max(s, cover) or s
end

local function snap(v, step, half)
	return math.floor(v / step + 0.5) * step + half
end

function CameraRig.View()
	local vp = viewport()
	local s = CameraRig.Scale(vp)
	local step = P / s -- studs per screen pixel
	local height = vp.Y * step
	local dist = height / 2 / math.tan(math.rad(Cam.FieldOfView) / 2)
	-- the floor on a whole screen row; an odd screen size puts the centre between two pixels
	-- (a phone: the floor a little higher, so the fighters stand over the thumb buttons, as far as its painting goes down)
	local at = vp.Y < 560 and math.max(Cam.FloorAt, math.min(Cam.PhoneFloorAt, Cam.PhoneFloorRows * s / vp.Y)) or Cam.FloorAt
	local floorRow = math.floor(vp.Y * (1 - at) + 0.5)
	local centerY = A.FloorY + (floorRow - vp.Y / 2) * step
	-- pan: follow the fighters, never past the stage's edges
	local cols = vp.X / s
	local maxPan = math.max(0, ((CameraRig.StageWidth or 576) - cols) / 2 * P) -- ArenaView sets the map's width
	local x = math.clamp(focus, -maxPan, maxPan)
	local centerX = snap(x, P, 0) + ((vp.X % 2 == 1) and step / 2 or 0) -- art pixels land on whole screen pixels
	return { Height = height, Distance = dist, CenterX = centerX, CenterY = centerY, Scale = s, Rows = vp.Y / s, Cols = cols, Step = step }
end

-- aim at the middle of the fighters; the pan eases there (it moves in whole art pixels)
-- x1, x2 are world positions; the rig works relative to our match instance's stage (MatchLink.OriginX)
function CameraRig.Follow(x1, x2, dt)
	local ox = MatchLink.OriginX()
	x1, x2 = x1 and x1 - ox, x2 and x2 - ox
	if x1 and x2 then
		aim = (x1 + x2) / 2
	elseif x1 or x2 then
		aim = x1 or x2
	else
		aim = 0
	end
	focus += (aim - focus) * math.clamp((dt or 1 / 60) * 6, 0, 1)
	-- both fighters must stay fully on screen: pull the focus so neither is outside the view
	local v = CameraRig.View()
	local half = v.Cols / 2 * P - Sheet.FrameW / 2 * P
	lo, hi = -math.huge, math.huge
	for _, x in ipairs({ x1, x2 }) do
		if x then
			lo, hi = math.max(lo, x - half), math.min(hi, x + half)
		end
	end
	if lo > hi then
		lo, hi = (lo + hi) / 2, (lo + hi) / 2
	end
	focus = math.clamp(focus, lo, hi)
end

function CameraRig.Reset()
	focus, aim = 0, 0
	lo, hi = -math.huge, math.huge
end

function CameraRig.Apply(offset)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local v = CameraRig.View()
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = Cam.FieldOfView
	local off = offset or Vector3.zero
	-- shake and menu drift move in whole screen pixels, so the art never smears between pixels
	local ox, oy = snap(off.X, v.Step, 0), snap(off.Y, v.Step, 0)
	local x, y = v.CenterX + ox, v.CenterY + oy
	if x < lo or x > hi then -- drift and shake never push a fighter off screen
		x = v.CenterX + snap(math.clamp(x, lo, hi) - v.CenterX, v.Step, 0)
		x = math.clamp(x, lo, hi) == x and x or v.CenterX
	end
	-- our stage sits at OriginX along X; the view is worked out around 0 and moved there
	local ox = MatchLink.OriginX()
	cam.CFrame = CFrame.new(Vector3.new(x + ox, y, v.Distance), Vector3.new(x + ox, y, 0))
	CameraRig.Last = { Height = v.Height, Distance = v.Distance, CenterX = x + ox, CenterY = y, Scale = v.Scale, Step = v.Step, OriginX = ox }
	return CameraRig.Last
end

return CameraRig
