--[[
	JOIN GROUP PROMPT  (StarterPlayerScripts.Duels.GroupPrompt)
	Roblox's own join-group window for DuelConfig.GroupId, at two moments only, and never to someone already in
	the group:
	  * after DuelConfig.GroupPromptAfter seconds of play (asked between fights, never in the middle of one)
	  * just after the tutorial reward (GroupPrompt.Want("Tutorial"))
	Each moment at most once a visit, and never two within DuelConfig.GroupPromptGap seconds of each other.
	RATE THE GAME: Roblox's own "rate and comment" window after DuelConfig.RatePromptAfter seconds of play, on a menu,
	once a visit and with the same gap. (Games have no window for the thumbs up itself; the answers are in Roblox's
	Creator Dashboard under Audience, Feedback. Roblox shows it to a player at most once a day.) Nothing is given for it.

	GroupPrompt.Step(now, fighting)   every frame (Main)
	GroupPrompt.Want(reason)          a moment happened ("Tutorial")
	GroupPrompt.Join() / GroupPrompt.Rate(done)   the player pressed a button for it: open the window now
	                                  (done(ok): false when Roblox would not show it)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local UiTrack = require(script.Parent:WaitForChild("UiTrack"))

local GroupPrompt = { Done = {}, Last = -math.huge, Start = os.clock(), Pending = nil, PendingAt = 0, RateStart = os.clock() }

function GroupPrompt.Clock()
	return os.clock()
end

local function show(from)
	local id = DuelConfig.GroupId or 0
	local lp = Players.LocalPlayer
	if id <= 0 or not lp then
		return
	end
	GroupPrompt.Last = os.clock()
	task.spawn(function()
		pcall(function()
			if not lp:IsInGroup(id) then
				UiTrack.Step("Group", "PromptShown", from)
				game:GetService("GroupService"):PromptJoinAsync(id)
				UiTrack.Step("Group", "Answered") -- (Roblox's window has closed: the server asks Roblox if they joined)
			end
		end)
	end)
end

function GroupPrompt.Join()
	GroupPrompt.Done.Playtime = true -- (asked for: no need to ask again later)
	show("Feedback")
end

function GroupPrompt.Rate(done)
	GroupPrompt.Done.Rate = true
	GroupPrompt.Last = os.clock()
	task.spawn(function()
		local ok = pcall(function()
			game:GetService("SocialService"):PromptFeedbackSubmissionAsync()
		end)
		if done then
			done(ok)
		end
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
			show(reason)
		elseif reason == "Playtime" then
			GroupPrompt.Done.Playtime = false -- too soon after the last one: ask later instead
			GroupPrompt.Start = GroupPrompt.Last
		end
	elseif not GroupPrompt.Done.Rate and not fighting and not GroupPrompt.Pending and t - GroupPrompt.RateStart >= DuelConfig.RatePromptAfter
		and t - GroupPrompt.Last >= (DuelConfig.GroupPromptGap or 180) then
		GroupPrompt.Rate()
	end
end

return GroupPrompt
