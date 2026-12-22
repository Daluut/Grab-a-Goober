--[[
	PIXEL SCALE  (ReplicatedStorage.Duels.PixelScale)   the one place that decides how big a pixel is
	Pixel art is only sharp when every art pixel covers the same whole number of screen pixels and starts on a
	whole screen pixel. Everything that draws art asks here: the camera and stage (CameraRig, ArenaView), the
	fighters (FighterView), menu pictures (UIKit.pixelPlace). Sizes are worked out again whenever the window changes.

	PixelScale.Fit(artW, artH, boxW, boxH, most) -> the biggest whole-number scale that fits (at least 1)
	PixelScale.Snap(v) -> v on a whole pixel       PixelScale.SnapTo(v, step) -> v on a multiple of step
	PixelScale.Stage(viewport, rows, cols, grid) -> whole screen pixels per arena pixel: at least rows and
	    cols of art stay on screen; a multiple of grid (2 while 128 px fighters show: their pixel is half as big)
	PixelScale.Ui(viewport) -> the menu scale step for this screen (quarter steps, so text and frames stay even)
	PixelScale.Whole(v) -> is v a whole number (tests and the sprite viewer use it)
]]
local PixelScale = {}

function PixelScale.Fit(artW, artH, boxW, boxH, most)
	local s = math.floor(math.min(boxW / math.max(artW, 1), boxH / math.max(artH, 1)))
	return math.clamp(s, 1, most or 64)
end

function PixelScale.Snap(v)
	return math.floor(v + 0.5)
end

function PixelScale.SnapTo(v, step)
	return math.floor(v / step + 0.5) * step
end

function PixelScale.Stage(vp, rows, cols, grid)
	local s = math.max(1, math.min(math.floor(vp.Y / rows), math.floor(vp.X / cols)))
	grid = grid or 1
	if grid > 1 then
		s = math.max(grid, math.floor(s / grid) * grid)
	end
	return s
end

function PixelScale.Ui(vp)
	local s = math.min(vp.X / 1280, vp.Y / 720)
	return math.clamp(math.floor(s * 4 + 0.001) / 4, 0.5, 3)
end

function PixelScale.Whole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-4
end

return PixelScale
