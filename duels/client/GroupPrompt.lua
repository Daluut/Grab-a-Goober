--[[
	JOIN GROUP PROMPT  (StarterPlayerScripts.Duels.GroupPrompt)
	Roblox's own join-group window for DuelConfig.GroupId, at two moments only, and never to someone already in
	the group:
	  * after DuelConfig.GroupPromptAfter seconds of play (asked between fights, never in the middle of one)
	  * just after the tutorial reward (GroupPrompt.Want("Tutorial"))
	Each moment at most once a visit, and never two within DuelConfig.GroupPromptGap seconds of each other.

	GroupPrompt.Step(now, fighting)   every frame (Main)
	GroupPrompt.Want(reason)          a moment happened ("Tutorial")
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local GroupPrompt = { Done = {}, Last = -math.huge, Start = os.clock(), Pending = nil, PendingAt = 0 }

function GroupPrompt.Clock()
	return os.clock()
end

local function show()
	local id = DuelConfig.GroupId or 0
	local lp = Players.LocalPlayer
	if id <= 0 or not lp then
		return
	end
	GroupPrompt.Last = os.clock()
	task.spawn(function()
		pcall(function()
			if not lp:IsInGroup(id) then
				game:GetService("GroupService"):PromptJoinAsync(id)
			end
		end)
	end)
end

function GroupPrompt.Want(reason)
	if not GroupPrompt.Done[reason] then
		GroupPrompt.Done[reason] = true
		GroupPrompt.Pending, GroupPrompt.PendingAt = reason, os.clock() + 3 -- (after the reward has shown)
	end
end

function GroupPrompt.Step(_, fighting)
	local t = os.clock()
	if not GroupPrompt.Done.Playtime and t - GroupPrompt.Start >= (DuelConfig.GroupPromptAfter or 420) and not fighting then
		GroupPrompt.Done.Playtime = true
		GroupPrompt.Pending, GroupPrompt.PendingAt = "Playtime", t
	end
	if GroupPrompt.Pending and t >= GroupPrompt.PendingAt then
		local reason = GroupPrompt.Pending
		GroupPrompt.Pending = nil
		if t - GroupPrompt.Last >= (DuelConfig.GroupPromptGap or 180) then
			show()
		elseif reason == "Playtime" then
			GroupPrompt.Done.Playtime = false -- too soon after the last one: ask later instead
			GroupPrompt.Start = GroupPrompt.Last
		end
	end
end

return GroupPrompt
