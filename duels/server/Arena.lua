--[[
	ARENA  (ServerScriptService.Duels.Arena)
	The physical stage only: an invisible floor and two walls. Everything you see is drawn by the client
	(Duels.ArenaView) from the arena art, so the server never streams decoration.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Arena = {}

local function block(parent, name, size, pos)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.Transparency = 1
	p.CastShadow = false
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Parent = parent
	return p
end

-- Arena.Build(parent, ox): the stage of one match instance, centred on x = ox (default: workspace, 0)
function Arena.Build(parent, ox)
	local A = DuelConfig.Arena
	parent = parent or workspace
	ox = ox or 0
	local old = parent:FindFirstChild("DuelArena")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DuelArena"
	local w = A.HalfWidth
	block(folder, "Floor", Vector3.new(w * 2 + 20, 4, 12), Vector3.new(ox, A.FloorY - 2, 0))
	-- walls: a fighter's root is 2 wide, so its centre stops 1 stud inside the wall face at +-HalfWidth
	block(folder, "WallL", Vector3.new(4, 60, 12), Vector3.new(ox - (w + 1) - 2, 30, 0))
	block(folder, "WallR", Vector3.new(4, 60, 12), Vector3.new(ox + w + 1 + 2, 30, 0))
	folder.Parent = parent
	return folder
end

return Arena
