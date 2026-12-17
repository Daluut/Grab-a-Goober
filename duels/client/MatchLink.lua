--[[
	MATCH LINK  (StarterPlayerScripts.Duels.MatchLink)   which match instance this machine is in
	The server runs many matches side by side (MatchManager); ours is player attribute MatchId (0 = none) and
	its state is the attributes of workspace.DuelMatches.<id> (DuelPhase, DuelRound, DuelWins1, ...). Its stage
	sits at MatchX on the X axis: the camera, the arena art and the fighters are drawn relative to it.

	MatchLink.Id() -> id   MatchLink.OriginX() -> studs   MatchLink.Folder() -> folder | nil
	MatchLink.Get(name, default) -> our match's attribute   MatchLink.Mine(instance) -> bool (body or shot)
	MatchLink.Fighters() -> { models in our match }   MatchLink.Fighter(slot) -> model | nil
]]
local Players = game:GetService("Players")

local MatchLink = {}

local function me()
	return Players.LocalPlayer
end

function MatchLink.Id()
	local p = me()
	return p and p:GetAttribute("MatchId") or 0
end

function MatchLink.OriginX()
	local p = me()
	return p and p:GetAttribute("MatchX") or 0
end

function MatchLink.Folder()
	local id = MatchLink.Id()
	if id == 0 then
		return nil
	end
	local root = workspace:FindFirstChild("DuelMatches")
	return root and root:FindFirstChild(tostring(id)) or nil
end

function MatchLink.Get(name, default)
	local f = MatchLink.Folder()
	local v = f and f:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

function MatchLink.Mine(inst)
	local id = MatchLink.Id()
	return id ~= 0 and inst:GetAttribute("MatchId") == id
end

function MatchLink.Fighters()
	local out = {}
	if MatchLink.Id() == 0 then
		return out
	end
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Fighter") and MatchLink.Mine(m) then
			table.insert(out, m)
		end
	end
	return out
end

function MatchLink.Fighter(slot)
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Slot") == slot then
			return m
		end
	end
	return nil
end

return MatchLink
