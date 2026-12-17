--[[
	ARENA  (ServerScriptService.Duels.Arena)
	The physical stage only: an invisible floor and two walls. Everything you see is drawn by the client
	(Duels.ArenaView) from the arena art, so the server never streams decoration.
	KNOCKOUT (stage = Knockout.Stage(map)): a floor HalfWidth each side with open edges and no walls, and thin
	platforms. Each platform is built twice: "Platform" (group DuelPlat) for players, whose own machines switch
	it solid only while their feet are above it (jump up through, drop down through), and "CpuPlatform"
	(group DuelCpuPlat) that only the server-run CPU touches, switched the same way by the server.
	Arena.Lantern(folder, ox, slot) -> the respawn platform (it sinks; the match removes it)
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

local PLATFORM = 0.6 -- platform thickness (its top is the platform's Y)

-- Arena.Build(parent, ox, stage): the stage of one match instance, centred on x = ox (default: workspace, 0).
-- stage (a Knockout stage) builds the open Knockout layout instead of the walled duel floor.
function Arena.Build(parent, ox, stage)
	local A = DuelConfig.Arena
	parent = parent or workspace
	ox = ox or 0
	local old = parent:FindFirstChild("DuelArena")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "DuelArena"
	if stage then
		local hw = stage.HalfWidth
		block(folder, "Floor", Vector3.new(hw * 2, 6, 12), Vector3.new(ox, A.FloorY - 3, 0))
		for i, p in ipairs(stage.Platforms or {}) do
			for _, kind in ipairs({ "Platform", "CpuPlatform" }) do
				local part = block(folder, kind, Vector3.new(p.W, PLATFORM, 12), Vector3.new(ox + p.X, p.Y - PLATFORM / 2, 0))
				part.CollisionGroup = kind == "Platform" and "DuelPlat" or "DuelCpuPlat"
				part:SetAttribute("Top", p.Y)
				part:SetAttribute("Index", i)
			end
		end
		folder:SetAttribute("Knockout", true)
		folder.Parent = parent
		return folder
	end
	local w = A.HalfWidth
	block(folder, "Floor", Vector3.new(w * 2 + 20, 4, 12), Vector3.new(ox, A.FloorY - 2, 0))
	-- walls: a fighter's root is 2 wide, so its centre stops 1 stud inside the wall face at +-HalfWidth
	block(folder, "WallL", Vector3.new(4, 60, 12), Vector3.new(ox - (w + 1) - 2, 30, 0))
	block(folder, "WallR", Vector3.new(4, 60, 12), Vector3.new(ox + w + 1 + 2, 30, 0))
	folder.Parent = parent
	return folder
end

function Arena.Lantern(folder, ox, slot)
	local K = DuelConfig.Knockout
	local old = folder:FindFirstChild("Lantern" .. slot)
	if old then
		old:Destroy()
	end
	return block(folder, "Lantern" .. slot, Vector3.new(3, PLATFORM, 12), Vector3.new(ox, DuelConfig.Arena.FloorY + K.Respawn.Height - PLATFORM / 2, 0))
end

return Arena
