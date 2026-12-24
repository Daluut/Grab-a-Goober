--[[
	FEEDBACK  (ServerScriptService.Duels.Feedback)   what players write to you, and the list the admin panel reads
	A message goes through Roblox's text filter BEFORE it is saved; one the filter does not answer for is not saved
	(the player is told to try again). Limits: DuelConfig.Feedback (letters, seconds between two, how many an hour).
	DataStores: "DuelFeedback_v1" key "<ms>_<userId>" = { By, Name, Kind, Text, T, Level }
	            "DuelFeedbackIndex_v1" (ordered) the same key = when it was sent (ms), so the newest are read first
	Only the user id, the name they were seen with and their level are kept with it: nothing personal.

	Feedback.Send(player, { Kind, Text }) -> ok, text for the player
	Admin actions (Duels.Admin, the owner only): FeedbackList before (nil: the newest), FeedbackDelete id;
	answered with Net "FeedbackList" { List = { { Id, By, Name, Kind, Text, T, Level } }, Before, More } or { Gone = id }
]]
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Admin = require(script.Parent:WaitForChild("Admin"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local F = DuelConfig.Feedback
local Feedback = {}
local net
local sent = {} -- [userId] = { when, ... } the last hour (kept through a rejoin, so leaving does not reset it)

local function try(what, fn)
	local ok, a = pcall(fn)
	if not ok then
		warn("[Duels] feedback, " .. what .. ": " .. tostring(a))
	end
	return ok, a
end

local messages, index
local function stores()
	if not (messages and index) then
		try("open", function()
			messages = DataStoreService:GetDataStore("DuelFeedback_v1")
			index = DataStoreService:GetOrderedDataStore("DuelFeedbackIndex_v1")
		end)
	end
	return messages, index
end

-- how long they still have to wait: nil = they may send
local function wait(id, now)
	local recent = {}
	for _, at in ipairs(sent[id] or {}) do
		if now - at < 3600 then
			table.insert(recent, at)
		end
	end
	sent[id] = #recent > 0 and recent or nil
	if #recent >= F.PerHour then
		return "THANKS! THAT IS ENOUGH FOR THIS HOUR"
	elseif #recent > 0 and now - recent[#recent] < F.Gap then
		return "WAIT " .. math.ceil(F.Gap - (now - recent[#recent])) .. " SECONDS BEFORE THE NEXT ONE"
	end
end

function Feedback.Send(player, t)
	if type(t) ~= "table" or type(t.Text) ~= "string" then
		return false, "WRITE SOMETHING FIRST"
	end
	local kind
	for _, k in ipairs(F.Kinds) do
		kind = kind or (k.Id == t.Kind and k.Id) or nil
	end
	if not kind then
		return false, "PICK WHAT IT IS ABOUT"
	end
	if #t.Text > F.Max * 4 then -- (a letter is 4 bytes at most)
		return false, "THAT IS TOO LONG"
	end
	local text = t.Text:gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local letters = utf8.len(text)
	if not letters or letters > F.Max then
		return false, "THAT IS TOO LONG"
	elseif letters < F.Min then
		return false, "WRITE A LITTLE MORE"
	end
	local now = os.time()
	local no = wait(player.UserId, now)
	if no then
		return false, no
	end
	-- (counted now: the calls below take a moment, and a second press must not slip through)
	sent[player.UserId] = sent[player.UserId] or {}
	table.insert(sent[player.UserId], now)
	local function undo(why)
		local list = sent[player.UserId]
		local at = list and table.find(list, now)
		if at then
			table.remove(list, at)
		end
		return false, why
	end
	local okF, clean = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not okF or type(clean) ~= "string" then
		return undo("NOT SENT: TRY AGAIN IN A MOMENT")
	end
	local m, ix = stores()
	if not (m and ix) then
		return undo("NOT SENT: TRY AGAIN IN A MOMENT")
	end
	local d = Profile.Get(player)
	local ms = DateTime.now().UnixTimestampMillis
	local key = string.format("%d_%d", ms, player.UserId)
	local ok = try("save", function()
		m:SetAsync(key, { By = player.UserId, Name = player.Name, Kind = kind, Text = clean, T = now, Level = d and d.Prog and (Progression.LevelOf(d.Prog.Xp or 0)) or nil })
		ix:SetAsync(key, ms)
	end)
	if not ok then
		return undo("NOT SENT: TRY AGAIN IN A MOMENT")
	end
	return true, "SENT. THANK YOU! WE READ EVERY ONE"
end

-- ===== the owner's list =====
local function answer(player, t)
	if net and player.Parent then
		net:FireClient(player, "FeedbackList", t)
	end
end

local A = {}
function A.FeedbackList(player, _, before)
	local m, ix = stores()
	if not (m and ix) then
		return false, "NO DATASTORE HERE (STUDIO: TURN ON API ACCESS)"
	end
	before = type(before) == "number" and before == before and before > 0 and before < 2 ^ 53 and math.floor(before) or nil
	local list, last, more = {}, nil, false
	local ok = try("list", function()
		local page = ix:GetSortedAsync(false, F.Page, nil, before):GetCurrentPage()
		more = #page == F.Page
		for _, e in ipairs(page) do
			last = e.value
			local v = m:GetAsync(e.key)
			if type(v) == "table" then
				v.Id = e.key
				table.insert(list, v)
			end
		end
	end)
	if not ok then
		return false, "COULD NOT READ THE MESSAGES: TRY AGAIN"
	end
	answer(player, { List = list, From = before, Before = last and last - 1, More = more })
	return true, #list == 0 and (before and "NOTHING OLDER" or "NO FEEDBACK YET") or #list .. (#list == 1 and " MESSAGE" or " MESSAGES")
end

function A.FeedbackDelete(player, _, key)
	local m, ix = stores()
	if not (m and ix) or type(key) ~= "string" or #key > 50 or not key:match("^%d+_%-?%d+$") then
		return false, "NO SUCH MESSAGE"
	end
	local ok = try("delete", function()
		m:RemoveAsync(key)
		ix:RemoveAsync(key)
	end)
	if ok then
		answer(player, { Gone = key })
	end
	return ok, ok and "MESSAGE DELETED" or "NOT DELETED: TRY AGAIN"
end

function Feedback.Init(remote)
	net = remote
	for name, fn in pairs(A) do
		Admin.Add(name, fn)
	end
end

return Feedback
