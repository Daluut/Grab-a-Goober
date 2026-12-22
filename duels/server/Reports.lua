--[[
	REPORTS  (ServerScriptService.Duels.Reports)   the REPORT button, and the review list for the owner
	A report NEVER punishes anyone by itself. It saves who, whom, why, the match and its short log (inputs, times
	away, damage); reports from FairConfig.ReviewFrom different players put someone on the review list, where
	the owner decides. Many different reporters AND a low behaviour score move them a little later in the queue.
	Limits: ReportsPerHour, one per player per match, only people from your last match. The optional note goes
	through Roblox's text filter before it is stored or shown to anyone.
	The reporter always gets the same answer and never learns what came of it.
	DataStores: "DuelReports_v1" key "r<userId>" = { List = { { By, Cat, Note, Match, Mode, T, Log } }, Name }
	            "DuelReview_v1" (ordered) key "<userId>" = how many different players reported them
	Only user ids, the name they were seen with and match numbers are kept: nothing personal.

	Reports.Send(player, { Target, Category, Note }) -> ok, text     Reports.Slow(player) -> bool   Reports.Join(player)
	Admin actions (Duels.Admin, the owner only): ReviewList, ReviewOpen id, ReviewClear id, ReviewBan id days,
	ReviewUnban id; answered with Net "Review" { List = ... } or { Case = ... }
]]
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local RS = game:GetService("ReplicatedStorage")
local F = require(RS:WaitForChild("Duels"):WaitForChild("FairConfig"))
local Fair = require(script.Parent:WaitForChild("Fair"))
local Admin = require(script.Parent:WaitForChild("Admin"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))
local Profile = require(script.Parent:WaitForChild("Profile"))

local Reports = {}
local net
local sent = {} -- ["reporter/match/target"] = true
local slow = {}
local THANKS = "THANKS, WE'VE RECEIVED YOUR REPORT"

local function try(what, fn)
	local ok, a = pcall(fn)
	if not ok then
		warn("[Duels] reports, " .. what .. ": " .. tostring(a))
	end
	return ok, a
end

local cases, review
local function stores()
	if not cases then
		try("open", function()
			cases = DataStoreService:GetDataStore("DuelReports_v1")
			review = DataStoreService:GetOrderedDataStore("DuelReview_v1")
		end)
	end
	return cases, review
end

local function reporters(case, now)
	local seen, n = {}, 0
	for _, r in ipairs(case.List or {}) do
		if now - (r.T or 0) < F.ReviewDays * 86400 and not seen[r.By] then
			seen[r.By] = true
			n += 1
		end
	end
	return n
end

local function filtered(player, note)
	if type(note) ~= "string" then
		return ""
	end
	note = note:sub(1, F.NoteMax):gsub("%c", " ")
	if not note:match("%S") then
		return ""
	end
	local ok, text = pcall(function()
		return TextService:FilterStringAsync(note, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return ok and type(text) == "string" and text or "" -- (the filter did not answer: the note is dropped)
end

function Reports.Send(player, t)
	if type(t) ~= "table" or type(t.Target) ~= "number" or t.Target == player.UserId then
		return false, "PICK A PLAYER"
	end
	local cat
	for _, c in ipairs(F.Categories) do
		cat = cat or (c.Id == t.Category and c.Id) or nil
	end
	if not cat then
		return false, "PICK A REASON"
	end
	local log = Fair.Log(player.UserId)
	local row
	for _, p in ipairs(log and log.Players or {}) do
		row = p.Id == t.Target and p or row
	end
	if not row then
		return false, "ONLY PLAYERS FROM YOUR LAST MATCH"
	end
	local key = player.UserId .. "/" .. log.Id .. "/" .. t.Target
	if sent[key] then
		return false, "YOU ALREADY REPORTED THEM FOR THIS MATCH"
	end
	local rec, now = Fair.Of(player), Fair.Now()
	if not rec then
		return false, "STILL LOADING YOUR DATA"
	end
	local recent = {}
	for _, at in ipairs(rec.Reports) do
		if now - at < 3600 then
			table.insert(recent, at)
		end
	end
	if #recent >= F.ReportsPerHour then
		return false, "THAT IS ENOUGH REPORTS FOR THIS HOUR"
	end
	sent[key] = true
	table.insert(recent, now)
	rec.Reports = recent
	Profile.Dirty(player)
	local note = filtered(player, t.Note)
	local seconds = math.max(1, row.Seconds)
	local entry = { By = player.UserId, Cat = cat, Note = note, Match = log.Id, Mode = log.Mode, T = now,
		Log = { PerSecond = math.floor(row.Inputs / seconds * 10) / 10, Seconds = math.floor(row.Seconds), Afk = row.Afk, Still = row.Still, Damage = row.Damage, Left = row.Left == true } }
	local c, r = stores()
	if c then
		local ok, case = try("save", function()
			return c:UpdateAsync("r" .. t.Target, function(old)
				local v = type(old) == "table" and old or { List = {} }
				v.List = type(v.List) == "table" and v.List or {}
				v.Name = row.Name
				table.insert(v.List, entry)
				while #v.List > 40 do
					table.remove(v.List, 1)
				end
				return v
			end)
		end)
		if ok and type(case) == "table" and r then
			local n = reporters(case, now)
			if n >= F.ReviewFrom then
				try("flag", function()
					r:SetAsync(tostring(t.Target), n)
				end)
			end
		end
	end
	return true, THANKS
end

-- many different reporters and a low score of their own making: a little later in the queue
function Reports.Slow(player)
	local rec = Fair.Of(player)
	return slow[player] == true and rec ~= nil and rec.Score < F.SlowScore
end

function Reports.Join(player)
	local rec = Fair.Of(player)
	local c = rec and rec.Score < F.SlowScore and stores()
	if c then
		local ok, case = try("look", function()
			return c:GetAsync("r" .. player.UserId)
		end)
		slow[player] = ok and type(case) == "table" and reporters(case, Fair.Now()) >= F.SlowFrom or nil
	end
end

function Reports.Forget(player)
	slow[player] = nil
end

-- ===== the owner's review =====
local function id(v)
	return type(v) == "number" and v % 1 == 0 and v > 0 and v < 2 ^ 53 and v or nil
end

local function answer(player, t)
	if net and player.Parent then
		net:FireClient(player, "Review", t)
	end
end

local function openCase(player, who)
	local c = stores()
	local ok, case = try("open case", function()
		return c:GetAsync("r" .. who)
	end)
	if not ok then
		return false, "COULD NOT READ THE REPORTS: TRY AGAIN"
	end
	case = type(case) == "table" and case or { List = {} }
	answer(player, { Case = { Id = who, Name = case.Name or tostring(who), List = case.List, Reporters = reporters(case, Fair.Now()) } })
	return true, "REPORTS OF " .. tostring(case.Name or who)
end

-- players on the review list (kept a few minutes): they are left off the leaderboards until looked at
local flagged, flaggedAt = {}, -math.huge
function Reports.Flagged()
	if os.clock() - flaggedAt > 300 then
		flaggedAt = os.clock()
		local _, r = stores()
		if r then
			try("flagged", function()
				local set = {}
				for _, e in ipairs(r:GetSortedAsync(false, 100):GetCurrentPage()) do
					set[tonumber(e.key) or 0] = true
				end
				flagged = set
			end)
		end
	end
	return flagged
end

local A = {}
function A.ReviewList(player)
	local _, r = stores()
	local c = cases
	if not r then
		return false, "NO DATASTORE HERE (STUDIO: TURN ON API ACCESS)"
	end
	local list = {}
	local ok = try("list", function()
		for _, e in ipairs(r:GetSortedAsync(false, 50):GetCurrentPage()) do
			table.insert(list, { Id = tonumber(e.key), Count = e.value })
		end
	end)
	for i = 1, math.min(#list, 20) do
		local okN, case = pcall(function()
			return c:GetAsync("r" .. list[i].Id)
		end)
		list[i].Name = okN and type(case) == "table" and case.Name or tostring(list[i].Id)
	end
	answer(player, { List = list })
	return ok, ok and (#list == 0 and "NOBODY TO REVIEW" or #list .. " TO REVIEW") or "COULD NOT READ THE LIST: TRY AGAIN"
end

function A.ReviewOpen(player, _, who)
	who = id(who)
	if not who then
		return false, "NO SUCH PLAYER"
	end
	return openCase(player, who)
end

function A.ReviewClear(player, _, who)
	who = id(who)
	local _, r = stores()
	if not (who and r) then
		return false, "NO SUCH PLAYER"
	end
	local ok = try("clear", function()
		r:RemoveAsync(tostring(who))
		cases:UpdateAsync("r" .. who, function(old)
			local v = type(old) == "table" and old or {}
			v.List = {} -- (looked at: only new reports count from here)
			return v
		end)
	end)
	if ok then
		A.ReviewList(player)
	end
	return ok, ok and "REVIEWED: TAKEN OFF THE LIST" or "NOT SAVED: TRY AGAIN"
end

function A.ReviewBan(player, _, who, days)
	who = id(who)
	if not who or not table.find(F.BanDays, days) then
		return false, "NO SUCH PLAYER"
	end
	if who == player.UserId then
		return false, "THAT IS YOU"
	end
	local ok = try("ban", function()
		Players:BanAsync({ UserIds = { who }, Duration = days == -1 and -1 or days * 86400, DisplayReason = "Unfair play in online matches.", PrivateReason = "Reviewed by the owner in the admin panel", ApplyToUniverse = true })
	end)
	if ok then
		Leaderboard.Remove(who)
	end
	return ok, ok and ("BANNED " .. (days == -1 and "FOR GOOD" or "FOR " .. days .. (days == 1 and " DAY" or " DAYS"))) or "THE BAN DID NOT GO THROUGH: TRY AGAIN"
end

function A.ReviewUnban(_, _, who)
	who = id(who)
	if not who then
		return false, "NO SUCH PLAYER"
	end
	local ok = try("unban", function()
		Players:UnbanAsync({ UserIds = { who }, ApplyToUniverse = true })
	end)
	return ok, ok and "BAN LIFTED" or "THE BAN WAS NOT LIFTED: TRY AGAIN"
end

function Reports.Init(remote)
	net = remote
	for name, fn in pairs(A) do
		Admin.Add(name, fn)
	end
end

return Reports
