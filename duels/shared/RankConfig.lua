--[[
	RANK CONFIG  (ReplicatedStorage.Duels.RankConfig)   every ranked number, and the maths (pure functions)
	Two ladders that never mix: "One" (RANKED 1V1) and "Two" (RANKED 2V2). On each a player has
	  Mmr    their skill (Elo, starts at 1000). HIDDEN: it only finds fair matches and sizes the RP change
	  Rp     rank points, what everyone sees. 100 per division: PAPER III, II, I, WOOD III ... LANTERN I
	Past LANTERN I (2100 RP) the points keep counting: the top 500 are LANTERN MASTER, the top 10 LAST LANTERN.
	Everything a rank gives is cosmetic, or coins.

	Rank.Clean(t) -> record      Rank.Blank() -> { Mmr, Rp, Placed, Games, Wins, Losses, Best, Shield, Season... }
	Rank.Place(rp) -> tier, division (3 = III, 1 = I), points inside the division
	Rank.Tier(ladder, position) -> tier, division, points (0 = still in the placement matches)
	Rank.Name(tier, division) -> "GOLD II"
	Rank.Apply(ladder, r) -> new ladder, change     r = { Won, Opp, Team, Left, Saved }
	Rank.SeasonAt(now) -> number, ends at (nil = no end date set)     Rank.Reset(ladder) -> the next season's
]]
local Rank = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Rank.Tiers = {
	{ Id = "Paper", Name = "PAPER", Color = rgb(226, 216, 190), Dark = rgb(120, 108, 88) },
	{ Id = "Wood", Name = "WOOD", Color = rgb(170, 112, 64), Dark = rgb(82, 48, 28) },
	{ Id = "Bronze", Name = "BRONZE", Color = rgb(206, 132, 76), Dark = rgb(104, 56, 34), First = 200 },
	{ Id = "Silver", Name = "SILVER", Color = rgb(206, 214, 230), Dark = rgb(98, 106, 132), First = 400 },
	{ Id = "Gold", Name = "GOLD", Color = rgb(246, 196, 72), Dark = rgb(140, 88, 24), First = 700 },
	{ Id = "Jade", Name = "JADE", Color = rgb(84, 210, 140), Dark = rgb(20, 92, 72), First = 1000 },
	{ Id = "Lantern", Name = "LANTERN", Color = rgb(255, 120, 70), Dark = rgb(140, 32, 36), First = 1500 },
	{ Id = "Master", Name = "LANTERN MASTER", Color = rgb(255, 86, 120), Dark = rgb(110, 20, 80), First = 2500 },
	{ Id = "Last", Name = "LAST LANTERN", Color = rgb(255, 236, 150), Dark = rgb(150, 60, 200) },
}
Rank.Ladders = { One = "RANKED 1V1", Two = "RANKED 2V2" }

Rank.EmblemSheet = 0 -- assets/ui/rank_emblems.png once uploaded (0 = drawn from RankArt, the same pixels)
Rank.PerDivision = 100
Rank.TopRp = 2100 -- past LANTERN I
Rank.MasterPlace, Rank.LastPlace = 500, 10
Rank.Placements = 5 -- matches each season before a rank is shown
Rank.PlaceMax = 1200 -- the best start out of placements: GOLD III
Rank.StartMmr = 1000
Rank.K, Rank.KNew, Rank.NewGames = 28, 48, 10 -- how fast the hidden number moves (faster for the first matches)
Rank.Win, Rank.Loss = 20, 15 -- the usual RP change
Rank.Least, Rank.Most = 10, 35 -- never less, never more
Rank.PerMmr = 25 -- one RP more or less for each this much difference in skill
Rank.Pull = 100 -- and one for each this many RP between your rank and your skill
Rank.LeaveExtra = 10 -- on top of the loss, for leaving
Rank.ShieldGames = 3 -- after a promotion: this many matches cannot drop you back
Rank.SoftReset = 0.5 -- a new season keeps this share of the distance from StartMmr

-- SEASONS: set SeasonStart to the first season's start (os.time, UTC seconds) and seasons follow each other
-- every SeasonDays from then on. 0 = SEASON 1 is open with no end date (nothing resets, nothing is paid out).
Rank.SeasonStart = 0
Rank.SeasonDays = 56

-- END OF SEASON: given for the best tier reached on either ladder. Cosmetic only (items are in Cosmetics.lua,
-- made for this season; a season without its own set gives the last one, and Again coins for what is owned)
Rank.Again = 150
Rank.SeasonSets = {
	{ Bronze = { "BannerR1Bronze", "TitleR1Bronze" }, Silver = { "BannerR1Silver", "TitleR1Silver" }, Gold = { "BannerR1Gold", "TitleR1Gold", "KoR1Gold" },
		Jade = { "BannerR1Jade", "TitleR1Jade", "KoR1Jade" }, Lantern = { "BannerR1Lantern", "TitleR1Lantern", "KoR1Lantern" },
		Master = { "BannerR1Master", "TitleR1Master", "KoR1Master", "UltR1Master" }, Last = { "BannerR1Last", "TitleR1Last", "KoR1Last", "UltR1Last" } },
}

local index = {}
for i, t in ipairs(Rank.Tiers) do
	index[t.Id] = i
end
Rank.Index = index
local DIV = { "I", "II", "III" }

local function num(v, lo, hi, default)
	if type(v) ~= "number" or v ~= v then
		return default
	end
	return math.clamp(v, lo, hi)
end

function Rank.Blank()
	return { Mmr = Rank.StartMmr, Rp = 0, Placed = Rank.Placements, Games = 0, Wins = 0, Losses = 0, Best = 0, Shield = 0 }
end

function Rank.CleanLadder(t)
	t = type(t) == "table" and t or {}
	return {
		Mmr = num(t.Mmr, 0, 5000, Rank.StartMmr),
		Rp = math.floor(num(t.Rp, 0, 90000, 0)),
		Placed = math.floor(num(t.Placed, 0, Rank.Placements, Rank.Placements)), -- placement matches still to play
		Games = math.floor(num(t.Games, 0, 1e6, 0)),
		Wins = math.floor(num(t.Wins, 0, 1e6, 0)),
		Losses = math.floor(num(t.Losses, 0, 1e6, 0)),
		Best = math.floor(num(t.Best, 0, #Rank.Tiers, 0)), -- the best tier this season
		Shield = math.floor(num(t.Shield, 0, Rank.ShieldGames, 0)),
	}
end

function Rank.Clean(t)
	t = type(t) == "table" and t or {}
	local out = { Season = math.floor(num(t.Season, 0, 1e5, 0)), One = Rank.CleanLadder(t.One), Two = Rank.CleanLadder(t.Two), First = {}, Hide = t.Hide == true, Peak = math.floor(num(t.Peak, 0, #Rank.Tiers, 0)) }
	if type(t.First) == "table" then
		for _, tier in ipairs(Rank.Tiers) do
			out.First[tier.Id] = t.First[tier.Id] == true or nil -- first-time rewards already given
		end
	end
	return out
end

function Rank.Place(rp)
	if rp >= Rank.TopRp then
		return index.Lantern, 1, rp - Rank.TopRp + Rank.PerDivision
	end
	local d = rp // Rank.PerDivision
	return d // 3 + 1, 3 - d % 3, rp % Rank.PerDivision
end

function Rank.Tier(l, position)
	if l.Placed > 0 then
		return 0, 0, 0
	end
	if l.Rp >= Rank.TopRp and position then
		if position <= Rank.LastPlace then
			return index.Last, 0, l.Rp - Rank.TopRp
		elseif position <= Rank.MasterPlace then
			return index.Master, 0, l.Rp - Rank.TopRp
		end
	end
	return Rank.Place(l.Rp)
end

function Rank.Name(tier, division)
	local t = Rank.Tiers[tier or 0]
	if not t then
		return "UNRANKED"
	end
	return t.Name .. ((division or 0) > 0 and " " .. DIV[division] or "")
end

local function round(x)
	return math.floor(x + 0.5)
end

-- the rank a skill belongs to (where placements start you, and what RP drifts towards)
function Rank.RpFor(mmr)
	return math.max(0, round((mmr - 700) * 1.6))
end

function Rank.Expected(mine, theirs)
	return 1 / (1 + 10 ^ ((theirs - mine) / 400))
end

-- one finished (or left) match. Opp / Team = the average skill of each side before it. Saved = a teammate left:
-- a loss then costs nothing at all
function Rank.Apply(l, r)
	local n = table.clone(l)
	local change = { Won = r.Won == true, From = l.Rp, To = l.Rp, Delta = 0, Placed = l.Placed }
	if r.Saved and not r.Won then
		change.Saved = true
		return n, change
	end
	local team, opp = r.Team or l.Mmr, r.Opp or l.Mmr
	local k = l.Games < Rank.NewGames and Rank.KNew or Rank.K
	n.Mmr = math.clamp(l.Mmr + k * ((r.Won and 1 or 0) - Rank.Expected(team, opp)), 0, 5000)
	n.Games += 1
	if r.Won then
		n.Wins += 1
	else
		n.Losses += 1
	end
	if l.Placed > 0 then
		n.Placed -= 1
		change.Placed = n.Placed
		if n.Placed == 0 then
			n.Rp = math.min(Rank.PlaceMax, Rank.RpFor(n.Mmr))
			change.Revealed = true
			change.From, change.To = 0, n.Rp
		end
		return n, change
	end
	local tilt = (opp - team) / Rank.PerMmr + (Rank.RpFor(l.Mmr) - l.Rp) / Rank.Pull
	local before = l.Rp // Rank.PerDivision
	if r.Won then
		n.Rp = l.Rp + math.clamp(round(Rank.Win + tilt), Rank.Least, Rank.Most)
	else
		local cost = math.clamp(round(Rank.Loss - tilt), Rank.Least, Rank.Most) + (r.Left and Rank.LeaveExtra or 0)
		n.Rp = math.max(0, l.Rp - cost)
		if l.Shield > 0 and not r.Left and n.Rp < before * Rank.PerDivision then
			n.Rp = before * Rank.PerDivision
			change.Kept = true -- (just promoted: this loss could not drop them)
		end
	end
	n.Shield = math.max(0, l.Shield - 1)
	local top = Rank.TopRp // Rank.PerDivision
	local a, b = math.min(before, top), math.min(n.Rp // Rank.PerDivision, top)
	change.Up, change.Down = b > a, b < a
	if change.Up then
		n.Shield = Rank.ShieldGames
	end
	change.To, change.Delta = n.Rp, n.Rp - l.Rp
	return n, change
end

function Rank.SeasonAt(now)
	if Rank.SeasonStart <= 0 then
		return 1, nil
	end
	local len = Rank.SeasonDays * 86400
	local n = math.max(0, (now - Rank.SeasonStart) // len)
	return n + 1, Rank.SeasonStart + (n + 1) * len
end

function Rank.Reset(l)
	local n = Rank.Blank()
	n.Mmr = Rank.StartMmr + (l.Mmr - Rank.StartMmr) * Rank.SoftReset
	return n
end

function Rank.SeasonItems(season, tier)
	local set = Rank.SeasonSets[math.min(season, #Rank.SeasonSets)]
	local t = Rank.Tiers[tier or 0]
	return t and set and set[t.Id] or {}
end

return Rank
