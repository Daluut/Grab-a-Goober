--[[
	SEASON  (ServerScriptService.Duels.Season)   the season track: levels, season missions, rewards
	Everything about a season is data in Duels.Cosmetics.Season (levels, XP per level, missions, both tracks).
	The season is OFF until Cosmetics.Season.StartsAt and EndsAt are both set: nothing is shown and nothing is
	sold before then (no fake or empty pass). The data lives in the profile (Profile.Season) so it saves, locks
	and migrates with everything else.

	  XP       every point of account XP a player earns while the season runs also counts for the season, plus
	           the season missions' own XP (Season.AddXp is called by Progress).
	  Tracks   FREE: everyone. PREMIUM: bought with the SeasonPremium developer product (Purchases), for THIS
	           season only. Neither gives anything that changes a fight: titles, plates, frames, emotes, effects
	           and Clash Coins.
	  Claim    rewards are claimed one by one (Season.Claim). Nothing reached is ever lost: when a season ends,
	           everything reached and not claimed is paid at the player's next visit (Season.Ensure).

	  Season.Ensure(player) -> record | nil    keeps the profile on the current season (pays a finished one)
	  Season.AddXp(player, xp)                  season XP (only while a season runs)
	  Season.Count(player, stat, amount, fighter)   season missions (Progress passes on what it counts)
	  Season.Claim(player, level, track) -> ok, reason      track "Free" | "Premium"
	  Season.ClaimAll(player) -> count          every reward reached
	  Season.Unlock(player, d) / Season.Skip(player, d) -> bool   what the two season products grant (Purchases)
	  Season.Reached(record) -> level
	To the client: the profile's Season (Net "Profile") and Net "Progress" { Kind = "Season" | "SeasonMission" }.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local Cosmetics = DuelConfig.Cosmetics
local Season = { Now = os.time }
local net

local function send(player, t)
	if net and player.Parent then
		net:FireClient(player, "Progress", t)
	end
end

local function key(track)
	return track == "Premium" and "Prem" or "Free"
end

function Season.Reached(s)
	local def = s and Cosmetics.SeasonDef(s.Id)
	return def and Cosmetics.SeasonLevel(s.Xp, def) or 0
end

-- pay one reward of a season (marks it claimed); false if there is nothing to pay
local function pay(player, d, def, level, track)
	local s = d.Season
	local reward = def[track] and def[track][level]
	local flag = tostring(level)
	if not reward or s[key(track)][flag] then
		return false
	end
	if track == "Premium" and not s.Premium then
		return false
	end
	s[key(track)][flag] = true
	if reward.Coins then
		Profile.Grant(player, reward.Coins, "season:" .. def.Id .. ":" .. track .. ":" .. level)
	elseif reward.Item and DuelConfig.ShopById[reward.Item] then
		d.Owned[reward.Item] = true
		Profile.ToWheel(d, reward.Item, false) -- (an emote: on the wheel if there is room)
	end
	return true
end

-- everything reached and not claimed (used when a season is over)
local function payAll(player, d, def)
	local reached = Cosmetics.SeasonLevel(d.Season.Xp, def)
	local paid = 0
	for level = 1, reached do
		for _, track in ipairs({ "Free", "Premium" }) do
			if pay(player, d, def, level, track) then
				paid += 1
			end
		end
	end
	return paid
end

function Season.Ensure(player)
	local d = Profile.Get(player)
	if not d then
		return nil
	end
	local now = Season.Now()
	local S = Cosmetics.Season
	local s = d.Season
	local old = s.Id and Cosmetics.SeasonDef(s.Id)
	-- a finished season (an older one, or this one after its end): pay what was reached, once
	if old and (s.Id ~= S.Id or Cosmetics.SeasonEnded(now, old)) then
		local paid = payAll(player, d, old)
		if paid > 0 then
			send(player, { Kind = "SeasonPaid", Id = s.Id, Count = paid })
			Profile.Changed(player)
		end
	end
	if Cosmetics.SeasonActive(now, S) and s.Id ~= S.Id then
		d.Season = Profile.CleanSeason({ Id = S.Id })
		Profile.Changed(player)
	end
	return d.Season
end

local function current(player)
	if not Cosmetics.SeasonActive(Season.Now()) then
		return nil
	end
	local s = Season.Ensure(player)
	return s and s.Id == Cosmetics.Season.Id and s or nil
end

function Season.AddXp(player, xp)
	xp = math.floor(tonumber(xp) or 0)
	local s = xp > 0 and current(player)
	if not s then
		return
	end
	local S = Cosmetics.Season
	local before = Cosmetics.SeasonLevel(s.Xp, S)
	s.Xp = math.min(s.Xp + xp, S.Levels * S.XpPerLevel)
	local after = Cosmetics.SeasonLevel(s.Xp, S)
	if after > before then
		send(player, { Kind = "Season", Level = after, Before = before })
		Analytics.Event(player, "SeasonTier", after, s.Premium and "Premium" or "Free")
	end
end

function Season.Count(player, stat, amount, fighter)
	local s = current(player)
	if not s then
		return
	end
	for _, m in ipairs(Cosmetics.Season.Missions) do
		if m.Stat == stat and not s.Done[m.Id] then
			local n
			if stat == "Fighters" then
				local set = type(s.Stats[stat]) == "table" and s.Stats[stat] or {}
				s.Stats[stat] = set
				if type(fighter) == "string" then
					set[fighter] = true
				end
				n = 0
				for _ in pairs(set) do
					n += 1
				end
			else
				s.Stats[stat] = (tonumber(s.Stats[stat]) or 0) + (amount or 1)
				n = s.Stats[stat]
			end
			if n >= m.Goal then
				s.Done[m.Id] = true
				send(player, { Kind = "SeasonMission", Id = m.Id, Text = m.Text, Xp = m.Xp })
				Season.AddXp(player, m.Xp)
			end
		end
	end
end

function Season.Claim(player, level, track)
	if type(level) ~= "number" or level % 1 ~= 0 or (track ~= "Free" and track ~= "Premium") then
		return false, "bad"
	end
	local d = Profile.Get(player)
	if not d or not Profile.Loaded(player) then
		return false, "data"
	end
	local s = Season.Ensure(player)
	local def = s and s.Id and Cosmetics.SeasonDef(s.Id)
	if not def or level < 1 or level > def.Levels then
		return false, "season"
	end
	if not (def[track] and def[track][level]) then
		return false, "none"
	end
	if level > Cosmetics.SeasonLevel(s.Xp, def) then
		return false, "level"
	end
	if track == "Premium" and not s.Premium then
		return false, "premium"
	end
	if s[key(track)][tostring(level)] then
		return false, "claimed"
	end
	pay(player, d, def, level, track)
	Profile.Changed(player)
	return true
end

-- CLAIM ALL: everything reached on the tracks this player has -> how many
function Season.ClaimAll(player)
	local d = Profile.Get(player)
	if not d or not Profile.Loaded(player) then
		return 0
	end
	local s = Season.Ensure(player)
	local def = s and s.Id and Cosmetics.SeasonDef(s.Id)
	local paid = def and payAll(player, d, def) or 0
	if paid > 0 then
		Profile.Changed(player)
	end
	return paid
end

-- THE PREMIUM TRACK BOUGHT (inside Profile.Receipt, so it is saved with the receipt or not at all): premium on, and
-- every premium tier already reached is paid at once. false: no season running, or bought already
function Season.Unlock(player, d)
	local S = Cosmetics.Season
	local s = d.Season
	if not Cosmetics.SeasonActive(Season.Now()) or s.Id ~= S.Id or s.Premium then
		return false
	end
	s.Premium = true
	for level = 1, Cosmetics.SeasonLevel(s.Xp, S) do
		pay(player, d, S, level, "Premium")
	end
	return true
end

-- A TIER SKIP BOUGHT (inside Profile.Receipt): one whole tier. false: no season running, or already at the top
function Season.Skip(_, d)
	local S = Cosmetics.Season
	local s = d.Season
	if not Cosmetics.SeasonActive(Season.Now()) or s.Id ~= S.Id or Cosmetics.SeasonLevel(s.Xp, S) >= S.Levels then
		return false
	end
	s.Xp = math.min(s.Xp + S.XpPerLevel, S.Levels * S.XpPerLevel)
	return true
end

function Season.Init(remote)
	net = remote
end

return Season
