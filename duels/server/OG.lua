--[[
	OG  (ServerScriptService.Duels.OG)   the first players of the game keep an [OG] tag next to their name, for good
	Numbers: DuelConfig.OG (Limit = how many, Opens = from when joining counts). Limit 0 = off.
	THE LIST is one DataStore record, "DuelOG_v1" key "First" = { N = spots given, Ids = { [userId] = their number } }.
	It is only changed inside UpdateAsync, which looks for the player's own id first: two servers can never give the same
	spot, a retry never takes a second one, and nobody gets in after the last. Once it is full it never changes again.
	If the DataStore does not answer they are asked for again every OG.Every seconds while they are here (and next visit).
	The makers (Duels.Admin) and everyone in Studio wear the tag WITHOUT taking a spot, and nothing is saved for them.

	OG.Join(player)     once their profile is loaded -> attribute OG = their number (0 = a maker). First time: attribute
	                    OGNew (the client says so once) and the title "OG" (TitleOG), worn if they wear none
	OG.Has(userId)      is this player on the list, as far as this server knows (the leaderboards ask)
	OG.Step()           every frame: whoever is still waiting for an answer, or for the opening
]]
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Admin = require(script.Parent:WaitForChild("Admin"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local OG = { Every = 30, Refresh = 300, Title = "TitleOG" }
local store
local list = { N = 0, Ids = {} } -- the last list seen
local seen = -math.huge -- when it was seen (os.clock)
local waiting = {} -- [player] = true: no answer yet
local busy, nextTry = false, 0

local function clean(t)
	t = type(t) == "table" and t or {}
	return { N = tonumber(t.N) or 0, Ids = type(t.Ids) == "table" and t.Ids or {} }
end

local function full()
	return list.N >= DuelConfig.OG.Limit
end

local function open()
	return os.time() >= DuelConfig.OG.Opens
end

local function ask(fn)
	local ok, err = pcall(function()
		store = store or DataStoreService:GetDataStore("DuelOG_v1")
		fn(store)
	end)
	if not ok then
		warn("[Duels] OG list: " .. tostring(err))
	end
	return ok
end

-- their number, or nil = too late. ok = false: no answer, ask again
local function claim(userId)
	local key = tostring(userId)
	if list.Ids[key] or full() then
		return true, list.Ids[key], false
	end
	local new, before = false, list
	local ok = ask(function(s)
		s:UpdateAsync("First", function(old)
			new = false -- (Roblox may run this more than once)
			local t = clean(old)
			t.Ids = table.clone(t.Ids)
			list = t
			if t.Ids[key] or t.N >= DuelConfig.OG.Limit then
				return nil -- nothing to write
			end
			t.N += 1
			t.Ids[key] = t.N
			new = true
			return t
		end)
	end)
	if not ok then
		list = before -- (a spot that was not saved is not a spot)
		return false
	end
	seen = os.clock()
	return true, list.Ids[key], new
end

local function wear(player, number, new)
	player:SetAttribute("OG", number)
	if Profile.Own(player, OG.Title) and not Profile.Get(player).Equipped.Title then
		Profile.Equip(player, OG.Title)
	end
	if new then
		player:SetAttribute("OGNew", true)
	end
end

local function try(player)
	if not open() then
		return
	end
	local ok, number, new = claim(player.UserId)
	if not ok then
		local d = Profile.Get(player) -- the list does not answer, but their own profile remembers
		if d and d.Owned[OG.Title] then
			player:SetAttribute("OG", player:GetAttribute("OG") or 0)
		end
		return
	end
	waiting[player] = nil
	if number and player.Parent then
		wear(player, number, new)
	end
end

function OG.Join(player)
	if DuelConfig.OG.Limit <= 0 then
		return
	end
	if Admin.Is(player) then
		player:SetAttribute("OG", 0)
		return
	end
	waiting[player] = true
	try(player)
end

function OG.Has(userId)
	return DuelConfig.OG.Limit > 0 and list.Ids[tostring(userId)] ~= nil
end

function OG.Count()
	return list.N
end

function OG.Step()
	if busy or os.clock() < nextTry then
		return
	end
	nextTry = os.clock() + OG.Every
	busy = true
	task.spawn(function()
		pcall(function()
			for player in pairs(table.clone(waiting)) do
				if player.Parent then
					try(player)
				else
					waiting[player] = nil
				end
			end
			-- the leaderboards show the tag of players who are not here: keep the list fresh until it is full
			if DuelConfig.OG.Limit > 0 and open() and not full() and os.clock() - seen > OG.Refresh then
				seen = os.clock()
				ask(function(s)
					list = clean((s:GetAsync("First")))
				end)
			end
		end)
		busy = false
	end)
end

function OG.Forget() -- (tests)
	list, seen, nextTry, busy = { N = 0, Ids = {} }, -math.huge, 0, false
	table.clear(waiting)
end

return OG
