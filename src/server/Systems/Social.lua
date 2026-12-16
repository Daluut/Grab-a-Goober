--[[
	SYSTEM: SOCIAL  (ModuleScript in ServerScriptService.Systems)
	Joining Roblox friends who are playing on another server of this game.
	The client lists online friends (Player:GetFriendsOnline) and invites friends with the Roblox
	invite prompt (SocialService). Following a friend to their server happens here, on the server:
	  FollowFriend(userId)  check the friendship, find the friend's server, teleport there.
	Teleports do not work in Studio; the player is told so instead of nothing happening.
	Server -> client: "FollowResult" (status, text)   status = "Teleporting" | "Here" | "Failed"
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Social = {}
local COOLDOWN = 8 -- seconds between follow attempts (each one is a web call)
local lastTry = {} -- [player] = time

function Social.Init(ctx)
	local Handlers, Profiles, Net = ctx.Handlers, ctx.Profiles, ctx.Net
	local RED, CYAN = Color3.fromRGB(255, 120, 120), Color3.fromRGB(120, 230, 255)

	local function result(player, status, text)
		Net:FireClient(player, "FollowResult", status, text)
		ctx.notify(player, text, status == "Failed" and RED or CYAN)
	end

	-- tests replace these (no web calls there)
	Social.IsFriends = function(player, userId)
		local ok, yes = pcall(function()
			return player:IsFriendsWith(userId)
		end)
		return ok and yes == true
	end
	Social.FindServer = function(userId)
		local ok, isHere, err, placeId, jobId = pcall(function()
			return TeleportService:GetPlayerPlaceInstanceAsync(userId)
		end)
		if not ok then
			return nil
		end
		return { Here = isHere, Error = err, PlaceId = placeId, JobId = jobId }
	end
	Social.IsStudio = function()
		return RunService:IsStudio()
	end
	Social.Teleport = function(player, placeId, jobId, data)
		return pcall(function()
			TeleportService:TeleportToPlaceInstance(placeId, jobId, player, nil, data)
		end)
	end

	function Handlers.FollowFriend(player, F, userId)
		local prof = Profiles[player]
		if type(userId) ~= "number" or userId ~= userId or userId < 1 or userId % 1 ~= 0 or userId == player.UserId or not prof or not prof.Created then
			return
		end
		local t = os.clock()
		if lastTry[player] and t - lastTry[player] < COOLDOWN then
			result(player, "Failed", "Wait a few seconds before trying again.")
			return
		end
		lastTry[player] = t
		if not Social.IsFriends(player, userId) then
			result(player, "Failed", "You can only follow your Roblox friends.")
			return
		end
		local friend = Players:GetPlayerByUserId(userId)
		if friend then
			result(player, "Here", friend.DisplayName .. " is already on this server - invite them from MULTIPLAYER.")
			return
		end
		local where = Social.FindServer(userId)
		if not where or where.Here or where.PlaceId ~= game.PlaceId or type(where.JobId) ~= "string" or where.JobId == "" then
			result(player, "Failed", "Your friend isn't in a Rift Ascension server right now.")
			return
		end
		if Social.IsStudio() then
			result(player, "Failed", "Teleports don't work in Studio. Test following friends in a published game.")
			return
		end
		result(player, "Teleporting", "Travelling to your friend's server...")
		ctx.savePlayer(player) -- save before leaving (PlayerRemoving saves again)
		local ok = Social.Teleport(player, where.PlaceId, where.JobId, { Follow = userId })
		if not ok then
			result(player, "Failed", "The teleport failed. Try again in a moment.")
		end
	end

	pcall(function()
		TeleportService.TeleportInitFailed:Connect(function(player, _, msg)
			if player and player.Parent then
				result(player, "Failed", "The teleport failed: " .. tostring(msg))
			end
		end)
	end)

	-- arriving from a follow: tell both players so they can party up
	function Social.Arrived(player)
		local ok, join = pcall(function()
			return player:GetJoinData()
		end)
		local data = ok and type(join) == "table" and join.TeleportData
		local uid = type(data) == "table" and data.Follow
		local friend = type(uid) == "number" and Players:GetPlayerByUserId(uid)
		if friend then
			ctx.notify(player, "You joined " .. friend.DisplayName .. "'s server! Invite each other in MULTIPLAYER.", CYAN)
			ctx.notify(friend, player.DisplayName .. " followed you here!", CYAN)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastTry[player] = nil
	end)
end

return Social
