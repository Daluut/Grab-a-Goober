--[[
	ADMIN  (ServerScriptService.Duels.Admin)   the test panel for every monetised thing
	Who: Admin.Is(player) - anyone in Studio, the place's owner (its user, or rank 255 of its group) and the
	UserIds in DuelConfig.Admins. Checked by the SERVER on every request (the client's ADMIN button is only a
	convenience: a request from anyone else is refused and changes nothing). The player attribute "Admin" says
	who may see the button.
	What: every action changes the admin's OWN profile only, through the same code a real purchase runs:
	  Coins n            add (or take, n < 0) Clash Coins          Give id / Take id   one cosmetic
	  GiveAll / TakeAll  every cosmetic (TakeAll also takes off what is worn; the club's items come back with it)
	  Product key        a TEST PURCHASE of any Robux product (coin pack, bundle, Robux exclusive, season premium,
	                     pass, the club) by its Key: Purchases.Simulate, no Robux, no Roblox window, ids may be 0
	  Pass key on        a game pass (or "Club") on or off
	  SeasonTest on      STUDIO ONLY: runs the season now (for this server, in memory: DuelConfig is not changed)
	  SeasonXp n / SeasonPremium on / SeasonReset              the admin's own season record
	  ReviewList / ReviewOpen / ReviewClear / ReviewBan / ReviewUnban   reported players (added by Duels.Reports)
	  FeedbackList before / FeedbackDelete id                  what players wrote to you (added by Duels.Feedback)
	Every answer goes back as Net "AdminResult" { Ok, Text }.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Purchases = require(script.Parent:WaitForChild("Purchases"))
local Season = require(script.Parent:WaitForChild("Season"))
local Security = require(script.Parent:WaitForChild("Security"))

local Cosmetics = DuelConfig.Cosmetics
local Admin = {}
local net
local known = {} -- [player] = true / false (asked once, when they join)

function Admin.IsStudio()
	return RunService:IsStudio()
end

-- the place's owner? (a group's rank costs a web call: asked once per player)
local function owner(player)
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	elseif game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			if player.GetRankInGroupAsync then
				return player:GetRankInGroupAsync(game.CreatorId)
			end
			return player:GetRankInGroup(game.CreatorId)
		end)
		return ok and rank == 255
	end
	return false
end

function Admin.Check(player)
	local yes = Admin.IsStudio() or table.find(DuelConfig.Admins or {}, player.UserId) ~= nil or owner(player)
	known[player] = yes == true
	player:SetAttribute("Admin", known[player] or nil)
	return known[player]
end

function Admin.Is(player)
	if known[player] == nil then
		return Admin.Check(player)
	end
	return known[player]
end

local function reply(player, ok, text)
	if net and player.Parent then
		net:FireClient(player, "AdminResult", { Ok = ok == true, Text = text })
	end
end

-- the season, run now for this server (Studio only): replicated to the clients through workspace attributes
function Admin.SeasonTest(on)
	local S = Cosmetics.Season
	if on then
		local now = os.time()
		S.StartsAt, S.EndsAt = now - 60, now + 7 * 86400
	else
		S.StartsAt, S.EndsAt = 0, 0
	end
	workspace:SetAttribute("SeasonTestStart", S.StartsAt)
	workspace:SetAttribute("SeasonTestEnd", S.EndsAt)
end

local V = Security.Validate
local ACTIONS = {}

function ACTIONS.Coins(player, d, n)
	n = V.Int(n, -DuelConfig.AdminCoinsMax, DuelConfig.AdminCoinsMax)
	if not n or n == 0 then
		return false, "COINS: A WHOLE NUMBER"
	end
	n = math.max(n, -d.Coins)
	Profile.Grant(player, n, "admin")
	return true, (n >= 0 and "+" or "") .. n .. " COINS: YOU HAVE " .. d.Coins
end

function ACTIONS.Give(player, d, id)
	id = V.Str(id)
	local it = id and DuelConfig.ShopById[id]
	if not it then
		return false, "NO SUCH ITEM"
	end
	d.Owned[id] = true
	Profile.ToWheel(d, id, false) -- (an emote: on the wheel if there is room)
	Profile.Changed(player)
	return true, "GIVEN: " .. it.Name
end

function ACTIONS.Take(player, d, id)
	id = V.Str(id)
	local it = id and DuelConfig.ShopById[id]
	if not it then
		return false, "NO SUCH ITEM"
	end
	d.Owned[id] = nil
	d.Equipped = Profile.CleanEquipped(d.Equipped, d.Owned, d.Club.Active)
	Profile.Changed(player)
	return true, "TAKEN: " .. it.Name
end

function ACTIONS.GiveAll(player, d)
	for _, it in ipairs(DuelConfig.Shop.Items) do
		d.Owned[it.Id] = true
	end
	Profile.Changed(player)
	return true, "EVERY COSMETIC GIVEN (" .. #DuelConfig.Shop.Items .. ")"
end

function ACTIONS.TakeAll(player, d)
	table.clear(d.Owned)
	d.Equipped = Profile.CleanEquipped(d.Equipped, d.Owned, d.Club.Active)
	Profile.Changed(player)
	return true, "EVERY COSMETIC TAKEN"
end

function ACTIONS.Product(player, _, key)
	key = V.Str(key)
	local entry, kind = Purchases.ByKey(key)
	if not entry then
		return false, "NO SUCH PRODUCT"
	end
	local res = Purchases.Simulate(player, key)
	if res ~= "granted" then
		return false, "TEST PURCHASE NOT SAVED (" .. string.upper(tostring(res)) .. "): IS YOUR PROFILE LOADED? TRY AGAIN"
	end
	return true, "TEST PURCHASE GRANTED: " .. string.upper(entry.Name or entry.Key or key) .. " (" .. string.upper(kind) .. ")"
end

function ACTIONS.Pass(player, d, key, on)
	key = V.Str(key)
	on = on == true
	if key == "Club" then
		Profile.SetClub(player, on)
		return true, "CLUB " .. (on and "ON" or "OFF")
	end
	local _, kind = Purchases.ByKey(key)
	if kind ~= "pass" then
		return false, "NO SUCH PASS"
	end
	Profile.SetPass(player, key, on)
	return true, "PASS " .. key .. (on and " ON" or " OFF")
end

function ACTIONS.SeasonTest(_, _, on)
	if not Admin.IsStudio() then
		return false, "SEASON TEST: STUDIO ONLY (IT WOULD CHANGE THE SEASON FOR EVERYONE IN THIS SERVER)"
	end
	Admin.SeasonTest(on == true)
	for _, p in ipairs(Players:GetPlayers()) do
		Season.Ensure(p)
		Profile.Send(p)
	end
	return true, on and "SEASON RUNNING FOR 7 DAYS (THIS STUDIO SESSION ONLY)" or "SEASON TEST OFF"
end

function ACTIONS.SeasonXp(player, d, n)
	n = V.Int(n, 1, 1000000)
	if not n then
		return false, "SEASON XP: A WHOLE NUMBER ABOVE 0"
	end
	if not Cosmetics.SeasonActive(Season.Now()) then
		return false, "NO SEASON RUNNING: PRESS SEASON TEST FIRST"
	end
	Season.AddXp(player, n)
	Profile.Changed(player)
	return true, "+" .. n .. " SEASON XP: " .. d.Season.Xp
end

function ACTIONS.SeasonPremium(player, d, on)
	if not Cosmetics.SeasonActive(Season.Now()) then
		return false, "NO SEASON RUNNING: PRESS SEASON TEST FIRST"
	end
	Season.Ensure(player)
	d.Season.Premium = on == true
	Profile.Changed(player)
	return true, "SEASON PREMIUM " .. (on and "ON" or "OFF")
end

function ACTIONS.SeasonReset(player, d)
	d.Season = Profile.CleanSeason({})
	Season.Ensure(player)
	Profile.Changed(player)
	return true, "SEASON PROGRESS RESET"
end

-- another module's actions (Duels.Reports): fn(player, profile, a, b) -> ok, text
function Admin.Add(name, fn)
	ACTIONS[name] = fn
end

-- one request from the panel: refused (and nothing changes) unless the sender is an admin
function Admin.Handle(player, action, a, b)
	if not Admin.Is(player) then
		return false
	end
	local f = type(action) == "string" and ACTIONS[action]
	local d = Profile.Get(player)
	if not f then
		reply(player, false, "UNKNOWN ACTION")
		return false
	end
	if not d then
		reply(player, false, "YOUR PROFILE IS STILL LOADING")
		return false
	end
	local ok, text = f(player, d, a, b)
	reply(player, ok, text)
	return ok
end

function Admin.Init(remote)
	net = remote
	Players.PlayerAdded:Connect(function(player)
		task.spawn(Admin.Check, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(Admin.Check, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
end

return Admin
