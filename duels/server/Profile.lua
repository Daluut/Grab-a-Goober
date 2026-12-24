--[[
	PROFILE  (ServerScriptService.Duels.Profile)   coins, record and cosmetics, saved per player
	DataStore "DuelProfile_v1": { Coins, Wins, Losses, Owned = { itemId = true }, Equipped = { Banner, Title },
	TutorialDone }. The server is the only one that changes it:
	  Profile.Buy(player, itemId)               enough coins, not owned yet -> owned (and equipped)
	  Profile.Equip(player, itemId | kind)      an owned item, or a kind ("Banner" / "Title") to take it off
	  Profile.Grant(player, coins, reason)      THE one way coins change (rewards, buys, later Robux): logged
	  Profile.OnGrant = fn(player, coins, reason, after)   told of every change (Duels.Track: only counting)
	Every change is mirrored to the player: attributes Coins, Banner (item id), Title (item id), Vip, and the
	whole profile in Net "Profile" t (the shop reads it).
	SAVING (SafeStore): session-locked UpdateAsync with retries; saves SaveGap seconds after a change, every
	AutoSave seconds, on leave (releasing the lock) and when the server shuts down (BindToClose).
	IF THE LOAD FAILS the player plays on a blank profile that is NEVER saved (so their real data is safe),
	purchases are off, and the client is told (attribute DataLoaded = false, Net "DataWarning").
	SchemaVersion 2 (v1 = the old record without it; every field carries over unchanged).
	WHAT MATCHES PAY is worked out by Duels.Rewards (numbers in RewardConfig). SchemaVersion 8 adds what it and
	Duels.Fair remember: Day, Same, Clears and Fair (see FairConfig). Older records start with them empty.
	PASSES and RECEIPTS (Duels.Purchases asks; this module keeps them): Passes = { key = true } is the last
	known ownership (a failed check never takes a perk away); Receipts = { purchaseId = time } so a repeated
	receipt never grants twice. SchemaVersion 3 adds both (older records load with them empty).
	  Profile.SetPass(player, key, owns)   Profile.Receipt(player, purchaseId, apply) -> "granted" | "retry"
	PROGRESSION (Duels.Progress changes it, Duels.Progression says what is valid): Prog = levels, mastery,
	missions and login gifts. SchemaVersion 4 adds it (older records start from Progression.Blank(); nothing
	they had changes meaning).
	TutorialSkipped (a new field, false when missing): SKIP on the first-visit tutorial prompt; Profile.SkipTutorial.
	COSMETICS (Duels.Cosmetics says what exists). SchemaVersion 5 adds, without changing any old field:
	  Equipped[slot] for every Cosmetics.Slots kind (Banner, Title and Spark keep their meaning) and
	  Equipped.Skins = { [fighterName] = skinId }; Loadouts = { { Name, Equipped } } (presets); Season =
	  { Id, Xp, Premium, Free = { [level] = true }, Prem = { [level] = true }, Stats = {}, Done = { [missionId] = true } };
	  Club = { Active, Month (last month paid), Gifts = { [month] = true } }.
	  Profile.Equip(player, itemId)   Profile.Unequip(player, kind, fighterName)   Profile.Buy(player, itemId)
	  Profile.SaveLoadout(player, slot, name)   Profile.UseLoadout(player, slot)   Profile.SetClub(player, active)
	  Profile.Own(player, itemId)   (grants an item for good: passes, bundles, seasons, the club's monthly gift)
	SchemaVersion 6 retires the INTRO cosmetics: each one owned becomes its coins (Cosmetics.Retired), logged.
	SchemaVersion 7: the free emotes (Cosmetics.FreeEmotes) are owned by everyone; their old price is paid back
	once to anyone who bought one (Cosmetics.MadeFree). Equipped.Wheel = the emote wheel (a list, nil = default).
	SchemaVersion 9: Rank (RankConfig: two ladders, season, first-time rewards) and Week (casual wins this week).
	  Profile.Unequip(player, "Wheel", emoteId)   takes one emote off the wheel; Equip(emoteId) puts it on
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local SafeStore = require(script.Parent:WaitForChild("SafeStore"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local FairConfig = require(RS.Duels:WaitForChild("FairConfig"))
local RankConfig = require(RS.Duels:WaitForChild("RankConfig"))
local AnalyticsConfig = require(RS.Duels:WaitForChild("AnalyticsConfig"))

local Profile = { SaveGap = 8, AutoSave = 60, Version = 9, MaxReceipts = 200 }
local SHOP = DuelConfig.Shop
local Cosmetics = DuelConfig.Cosmetics
local SLOTS = Cosmetics.Slots
local SLOT = {}
for _, k in ipairs(SLOTS) do
	SLOT[k] = true
end
local net
local data, dirty, lastWrite, loaded = {}, {}, {}, {}
local receipts = {} -- [player] = true while a Robux receipt is being saved
local held -- the coins a receipt gives while it is applied (told to Profile.OnGrant once it is saved)
local leaving = {} -- [userId] = last saves still going out

-- v1 records had no SchemaVersion; every field is kept as it was. v3 adds Passes and Receipts (empty).
local function migrate(t)
	local v = tonumber(t.SchemaVersion) or 1
	if v < 3 then
		t.Passes = type(t.Passes) == "table" and t.Passes or {}
		t.Receipts = type(t.Receipts) == "table" and t.Receipts or {}
		t.SchemaVersion = 3
	end
	if (tonumber(t.SchemaVersion) or 1) < 4 then
		t.Prog = type(t.Prog) == "table" and t.Prog or Progression.Blank()
		t.SchemaVersion = 4
	end
	if (tonumber(t.SchemaVersion) or 1) < 5 then
		-- v5: cosmetics. New fields only; Owned / Equipped Banner, Title, Spark mean what they meant.
		t.Loadouts = type(t.Loadouts) == "table" and t.Loadouts or {}
		t.Club = type(t.Club) == "table" and t.Club or {}
		t.SchemaVersion = 5
	end
	if (tonumber(t.SchemaVersion) or 1) < 6 then
		-- v6: the INTRO cosmetics are retired (every fighter has their own entrance now). Each one owned is paid
		-- back in coins (Cosmetics.Retired) and logged, once; nothing else changes.
		local paid = 0
		if type(t.Owned) == "table" then
			for id, coins in pairs(Cosmetics.Retired) do
				if t.Owned[id] == true then
					t.Owned[id] = nil
					paid += coins
				end
			end
		end
		if paid > 0 then
			t.Coins = (tonumber(t.Coins) or SHOP.StartCoins) + paid
			t.Log = type(t.Log) == "table" and t.Log or {}
			table.insert(t.Log, { R = "Intro refund", N = paid, T = os.time() })
			t.IntroRefund = paid -- (told to the player once: Net "Coins")
		end
		t.SchemaVersion = 6
	end
	if (tonumber(t.SchemaVersion) or 1) < 7 then
		-- v7: GG, WOW! and HMM? are free for everyone now (the emote wheel). Whoever bought one gets its coins
		-- back, once, logged; they keep the emote (everyone owns it now). Nothing else changes.
		local paid = 0
		if type(t.Owned) == "table" then
			for id, coins in pairs(Cosmetics.MadeFree) do
				if t.Owned[id] == true then
					paid += coins
				end
			end
		end
		if paid > 0 then
			t.Coins = (tonumber(t.Coins) or SHOP.StartCoins) + paid
			t.Log = type(t.Log) == "table" and t.Log or {}
			table.insert(t.Log, { R = "Free emotes refund", N = paid, T = os.time() })
			t.EmoteRefund = paid
		end
		t.SchemaVersion = 7
	end
	if (tonumber(t.SchemaVersion) or 1) < 8 then
		-- v8: new fields only (Day, Same, Clears, Fair). An ending already seen = that fighter's first clear is behind them
		t.Clears = {}
		if type(t.Prog) == "table" and type(t.Prog.Endings) == "table" then
			for name, on in pairs(t.Prog.Endings) do
				t.Clears[name] = on == true or nil
			end
		end
		t.SchemaVersion = 8
	end
	if (tonumber(t.SchemaVersion) or 1) < 9 then
		t.SchemaVersion = 9 -- v9: Rank and Week, new fields only (Clean starts them)
	end
	return t
end
Profile.Migrate = migrate -- (tests)
local store = SafeStore.new("DuelProfile_v1", { Version = Profile.Version, Migrate = migrate })
Profile.Store = store

local function int(v, default)
	return (type(v) == "number" and v == v and v >= 0) and math.floor(v) or default
end

function Profile.Clean(t)
	t = type(t) == "table" and t or {}
	local out = {
		Coins = int(t.Coins, SHOP.StartCoins),
		Wins = int(t.Wins, 0),
		Losses = int(t.Losses, 0),
		Owned = {},
		Equipped = {},
		TutorialDone = t.TutorialDone == true,
		TutorialSkipped = t.TutorialSkipped == true, -- said SKIP to the first-visit tutorial prompt (never asked again)
		Log = {},
		Passes = {},
		Receipts = {},
		Prog = Progression.Clean(t.Prog),
		Loadouts = {},
		Season = Profile.CleanSeason(t.Season),
		Club = Profile.CleanClub(t.Club),
		Fair = FairConfig.Clean(t.Fair),
		Day = { D = 0, Coins = 0, Won = false },
		Same = { Key = "", N = 0 },
		Clears = {},
		Rank = RankConfig.Clean(t.Rank),
		Week = { W = 0, N = 0 },
	}
	-- once-ever steps already counted (AnalyticsConfig.Record; whoever played before it existed is not new)
	out.Track = AnalyticsConfig.Record(t.Track, out.TutorialDone or out.Wins + out.Losses > 0)
	if type(t.Week) == "table" then
		out.Week = { W = int(t.Week.W, 0), N = int(t.Week.N, 0) }
	end
	if type(t.Day) == "table" then
		out.Day = { D = int(t.Day.D, 0), Coins = int(t.Day.Coins, 0), Won = t.Day.Won == true }
	end
	if type(t.Same) == "table" and type(t.Same.Key) == "string" and #t.Same.Key <= 64 then
		out.Same = { Key = t.Same.Key, N = int(t.Same.N, 0) }
	end
	if type(t.Clears) == "table" then
		for _, r in ipairs(DuelConfig.Roster) do
			out.Clears[r.Name] = t.Clears[r.Name] == true or nil
		end
	end
	if type(t.Passes) == "table" then
		for _, pass in ipairs(DuelConfig.Products.Passes) do
			if t.Passes[pass.Key] == true then
				out.Passes[pass.Key] = true
			end
		end
	end
	if type(t.Receipts) == "table" then
		local list = {}
		for id, at in pairs(t.Receipts) do
			if type(id) == "string" and #id <= 64 and type(at) == "number" then
				table.insert(list, { id, at })
			end
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		for i = 1, math.min(#list, Profile.MaxReceipts) do
			out.Receipts[list[i][1]] = list[i][2]
		end
	end
	if type(t.Log) == "table" then
		for i = math.max(1, #t.Log - 24), #t.Log do
			local e = t.Log[i]
			if type(e) == "table" and type(e.R) == "string" and type(e.N) == "number" then
				table.insert(out.Log, { R = e.R, N = e.N, T = tonumber(e.T) or 0 })
			end
		end
	end
	if type(t.Owned) == "table" then
		for id, v in pairs(t.Owned) do
			if v == true and DuelConfig.ShopById[id] then
				out.Owned[id] = true
			end
		end
	end
	for _, id in ipairs(Cosmetics.FreeEmotes) do -- everyone has the free emotes
		if DuelConfig.ShopById[id] then
			out.Owned[id] = true
		end
	end
	out.Equipped = Profile.CleanEquipped(t.Equipped, out.Owned, out.Club.Active)
	if type(t.Loadouts) == "table" then
		for i = 1, Cosmetics.Loadouts.Base + Cosmetics.Loadouts.Extra do
			local l = t.Loadouts[i]
			if type(l) == "table" then
				out.Loadouts[i] = { Name = Profile.LoadoutName(l.Name, i), Equipped = Profile.CleanEquipped(l.Equipped, out.Owned, true) }
			end
		end
	end
	return out
end

-- what may be equipped: owned, the right kind, uploaded, and (club items) only while the club is active.
-- Skins: one per fighter, for that fighter only; one held back for now (Cosmetics.SkinsOut) stays saved and is
-- worn again once it is released (SkinOf decides what is really worn).
function Profile.CleanEquipped(e, owned, clubActive)
	local out = { Skins = {} }
	if type(e) ~= "table" then
		return out
	end
	for _, kind in ipairs(SLOTS) do
		local id = e[kind]
		local it = DuelConfig.ShopById[id]
		if it and it.Kind == kind and owned[id] and Cosmetics.Usable(it, clubActive) then
			out[kind] = id
		end
	end
	if type(e.Wheel) == "table" then
		out.Wheel = Cosmetics.Wheel(e, owned, clubActive)
	end
	if type(e.Skins) == "table" then
		for _, r in ipairs(DuelConfig.Roster) do
			local id = e.Skins[r.Name]
			local it = DuelConfig.ShopById[id]
			if it and it.Kind == "Skin" and DuelConfig.Roster[it.Fighter] == r and owned[id] and (Cosmetics.Usable(it, clubActive) or not Cosmetics.SkinOut(it)) then
				out.Skins[r.Name] = id
			end
		end
	end
	return out
end

function Profile.LoadoutName(name, i)
	if type(name) == "string" then
		name = name:upper():gsub("[^%w ]", ""):sub(1, Cosmetics.Loadouts.NameMax)
		if name:match("%w") then
			return name
		end
	end
	return "LOADOUT " .. i
end

local function flags(t, max)
	local out = {}
	if type(t) == "table" then
		for k, v in pairs(t) do -- string keys ("3"): a DataStore cannot save a table with gaps in its number keys
			local n = tonumber(k)
			if v == true and n and n >= 1 and n <= max and n % 1 == 0 then
				out[tostring(n)] = true
			end
		end
	end
	return out
end

function Profile.CleanSeason(t)
	t = type(t) == "table" and t or {}
	local def = Cosmetics.SeasonDef(t.Id)
	local levels = def and def.Levels or 0
	local out = { Id = def and t.Id or nil, Xp = int(t.Xp, 0), Premium = def ~= nil and t.Premium == true, Free = flags(t.Free, levels), Prem = flags(t.Prem, levels), Stats = {}, Done = {} }
	if type(t.Stats) == "table" then
		for k, v in pairs(t.Stats) do
			if type(k) == "string" and #k <= 24 then
				if type(v) == "number" then
					out.Stats[k] = int(v, 0)
				elseif type(v) == "table" then -- a set (different fighters played)
					local set = {}
					for name, on in pairs(v) do
						if type(name) == "string" and #name <= 24 and on == true then
							set[name] = true
						end
					end
					out.Stats[k] = set
				end
			end
		end
	end
	if type(t.Done) == "table" and def then
		for _, m in ipairs(def.Missions or {}) do
			if t.Done[m.Id] == true then
				out.Done[m.Id] = true
			end
		end
	end
	return out
end

function Profile.CleanClub(t)
	t = type(t) == "table" and t or {}
	local out = { Active = t.Active == true, Month = type(t.Month) == "string" and #t.Month <= 8 and t.Month or nil, Gifts = {} }
	if type(t.Gifts) == "table" then
		for k, v in pairs(t.Gifts) do
			if type(k) == "string" and #k <= 8 and v == true then
				out.Gifts[k] = true
			end
		end
	end
	return out
end

local function publish(player)
	local d = data[player]
	if not d or not player.Parent then
		return
	end
	player:SetAttribute("Coins", d.Coins)
	-- the emote wheel, for the in-match wheel (ids, comma separated)
	player:SetAttribute("EmoteWheel", table.concat(Cosmetics.Wheel(d.Equipped, d.Owned, d.Club.Active), ","))
	for _, kind in ipairs(SLOTS) do -- every equipped cosmetic rides on the player (and onto the body at spawn)
		player:SetAttribute(kind, d.Equipped[kind] or "")
	end
	d.Vip = d.Passes.Vip == true
	player:SetAttribute("Vip", d.Vip)
	player:SetAttribute("Club", d.Club.Active == true)
	player:SetAttribute("DataLoaded", loaded[player] == true)
	net:FireClient(player, "Profile", { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, Vip = d.Vip == true, Passes = d.Passes, Prog = d.Prog, TutorialDone = d.TutorialDone, TutorialSkipped = d.TutorialSkipped, DataLoaded = loaded[player] == true,
		Loadouts = d.Loadouts, LoadoutSlots = Cosmetics.LoadoutSlots(d.Passes), Season = d.Season, Club = { Active = d.Club.Active == true, Month = d.Club.Month },
		Rank = Profile.RankOf and Profile.RankOf(player) or nil, Fair = { Score = d.Fair.Score, Leaves = d.Fair.Leaves, Until = d.Fair.Until } })
	if Profile.OnChanged then
		Profile.OnChanged(player)
	end
end

local function write(player, release)
	dirty[player] = nil
	local d = data[player]
	if not d or not loaded[player] then
		return false -- never write a profile that did not load: the real one stays safe
	end
	lastWrite[player] = os.clock()
	local saved = { Coins = d.Coins, Wins = d.Wins, Losses = d.Losses, Owned = d.Owned, Equipped = d.Equipped, TutorialDone = d.TutorialDone, TutorialSkipped = d.TutorialSkipped, Log = d.Log, Passes = d.Passes, Receipts = d.Receipts, Prog = d.Prog,
		Loadouts = d.Loadouts, Season = d.Season, Club = d.Club, Fair = d.Fair, Day = d.Day, Same = d.Same, Clears = d.Clears, Rank = d.Rank, Week = d.Week, Track = d.Track }
	if release then
		-- the last save of this session: nothing after it may write (a queued save would take the lock back)
		loaded[player] = nil
	end
	return store:Save(player.UserId, saved, release)
end
Profile.Write = write

local function changed(player, quiet)
	if not quiet then
		publish(player)
	end
	if not dirty[player] then
		dirty[player] = true
		local wait = math.max(0, Profile.SaveGap - (os.clock() - (lastWrite[player] or -math.huge)))
		task.delay(wait, function()
			if dirty[player] then
				write(player)
			end
		end)
	end
end
Profile.Changed = changed
-- saved soon, not sent now (for small counters that change many times a match)
function Profile.Dirty(player)
	if data[player] then
		changed(player, true)
	end
end

-- a pass check answered (Duels.Purchases): owning it turns its perks on and grants its items for good
function Profile.SetPass(player, key, owns)
	local d = data[player]
	if not d then
		return
	end
	local pass
	for _, p in ipairs(DuelConfig.Products.Passes) do
		if p.Key == key then
			pass = p
		end
	end
	if not pass then
		return
	end
	if owns then
		d.Passes[key] = true
		for _, id in ipairs(pass.Grants or {}) do
			if DuelConfig.ShopById[id] then
				d.Owned[id] = true -- kept even if the pass is ever lost: never take back what players have
				Profile.ToWheel(d, id, false) -- (an emote: on the wheel if there is room)
			end
		end
	else
		d.Passes[key] = nil
	end
	changed(player)
end

-- a Robux receipt: apply(d) grants it; the grant and the receipt id are saved TOGETHER before "granted".
-- Already seen -> "granted" again without granting. Not loaded, or the save failed -> "retry" (rolled back:
-- Roblox sends the receipt again later, so it is never lost and never doubled).
function Profile.Receipt(player, purchaseId, apply)
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return "retry"
	end
	while receipts[player] do -- one at a time: the one before may still be saving, and may yet be rolled back
		task.wait(0.1)
	end
	local d = data[player]
	if not d or not loaded[player] then
		return "retry"
	end
	if d.Receipts[purchaseId] then
		return "granted"
	end
	receipts[player] = true
	held = {} -- (coins inside a receipt are told once it is saved, not before)
	local before = { Coins = d.Coins, Owned = table.clone(d.Owned), Log = table.clone(d.Log), Season = Profile.CleanSeason(d.Season) }
	local ok = pcall(apply, d)
	local tell = held
	held = nil
	-- exactly what it gave: only that is taken back (they may earn coins or items while it saves)
	local coins, new = d.Coins - before.Coins, {}
	for id in pairs(d.Owned) do
		if not before.Owned[id] then
			new[id] = true
		end
	end
	if ok then
		d.Receipts[purchaseId] = os.time()
		ok = write(player) == true
	end
	receipts[player] = nil
	if not ok then
		d.Coins = math.max(0, d.Coins - coins)
		for id in pairs(new) do
			d.Owned[id] = nil
		end
		for i = #d.Log, 1, -1 do
			if not table.find(before.Log, d.Log[i]) and (d.Log[i].R:sub(1, 6) == "robux:" or d.Log[i].R:sub(1, 7) == "refund:") then
				table.remove(d.Log, i)
			end
		end
		d.Season = before.Season
		d.Receipts[purchaseId] = nil
		publish(player)
		return "retry"
	end
	publish(player)
	if Profile.OnGrant and purchaseId:sub(1, 5) ~= "test:" then
		for _, h in ipairs(tell) do
			Profile.OnGrant(player, h[1], h[2], h[3])
		end
	end
	return "granted"
end

function Profile.Load(player)
	-- back on the same server while their last save is still going out: wait for it, or we would read the old record
	local t0 = os.clock()
	while leaving[player.UserId] and os.clock() - t0 < 30 do
		task.wait(0.2)
	end
	local ok, saved = store:Load(player.UserId)
	if not player.Parent then
		if ok then
			store:Save(player.UserId, Profile.Clean(saved), true) -- left while loading: give the lock back
		end
		return nil
	end
	loaded[player] = ok
	data[player] = Profile.Clean(ok and saved or nil)
	if not ok then
		warn("[Duels] profile for " .. player.UserId .. " did not load: playing on a blank profile that will NOT be saved")
		net:FireClient(player, "DataWarning", "DATA NOT LOADED: PROGRESS WILL NOT SAVE THIS SESSION")
	end
	publish(player)
	if ok and type(saved) == "table" and (tonumber(saved.EmoteRefund) or 0) > 0 then
		net:FireClient(player, "Coins", saved.EmoteRefund, "EmoteRefund")
		changed(player)
	end
	if ok and type(saved) == "table" and (tonumber(saved.IntroRefund) or 0) > 0 then
		-- (SchemaVersion 6) the retired intros were paid back: say so, and save the change soon
		net:FireClient(player, "Coins", saved.IntroRefund, "IntroRefund")
		changed(player)
	end
	return data[player]
end

function Profile.Loaded(player)
	return loaded[player] == true
end

-- THE one way coins change: every grant and spend is logged with its reason (the last 25 are saved)
function Profile.Grant(player, coins, reason)
	local d = data[player]
	if not d or type(coins) ~= "number" or coins ~= coins or type(reason) ~= "string" then
		return false
	end
	coins = math.floor(coins)
	if d.Coins + coins < 0 then
		return false
	end
	d.Coins += coins
	table.insert(d.Log, { R = reason, N = coins, T = os.time() })
	while #d.Log > 25 do
		table.remove(d.Log, 1)
	end
	changed(player)
	if held then
		table.insert(held, { coins, reason, d.Coins })
	elseif Profile.OnGrant then
		Profile.OnGrant(player, coins, reason, d.Coins)
	end
	return true
end

-- the client asks once its screens are ready (the copy sent at join may arrive before anyone listens)
function Profile.Send(player)
	publish(player)
end

function Profile.Get(player)
	return data[player]
end

-- the first-visit prompt: SKIP is remembered, so it is never asked again (the tutorial stays on the menu)
function Profile.SkipTutorial(player)
	local d = data[player]
	if not d or d.TutorialDone or d.TutorialSkipped then
		return false
	end
	d.TutorialSkipped = true
	changed(player)
	return true
end

function Profile.Buy(player, id)
	local d = data[player]
	local it = DuelConfig.ShopById[id]
	-- purchases are off while the profile is not loaded; Source items (passes, bundles, season, club) are never
	-- sold for coins; a skin whose art is not uploaded is not on sale
	if not (d and it) or not Cosmetics.ForSale(it) or not loaded[player] or d.Owned[id] or d.Coins < it.Price then
		return false
	end
	if not Profile.Grant(player, -it.Price, "buy:" .. id) then
		return false
	end
	d.Owned[id] = true
	Profile.ToWheel(d, id, false) -- (an emote: on the wheel if there is room)
	Profile.Equip(player, id) -- bought: worn at once
	changed(player)
	return true
end

-- give an item for good (passes, bundles, the season track, the club's monthly gift): true if it was new
function Profile.Own(player, id)
	local d = data[player]
	if not d or not DuelConfig.ShopById[id] or d.Owned[id] then
		return false
	end
	d.Owned[id] = true
	Profile.ToWheel(d, id, false)
	changed(player)
	return true
end

-- a new emote goes on the wheel: always when asked (replacing the last one if it is full), else only if there
-- is room. A wheel never saved stays the default (which has every owned emote, up to its size, already).
function Profile.ToWheel(d, id, force)
	local it = DuelConfig.ShopById[id]
	if not (it and it.Kind == "Emote") then
		return false
	end
	if d.Equipped.Wheel == nil and not force then
		return true
	end
	local wheel = Cosmetics.Wheel(d.Equipped, d.Owned, d.Club.Active)
	if table.find(wheel, id) then
		d.Equipped.Wheel = wheel
		return true
	end
	if #wheel >= Cosmetics.WheelSize then
		if not force then
			return false
		end
		wheel[#wheel] = id
	else
		table.insert(wheel, id)
	end
	d.Equipped.Wheel = wheel
	return true
end

function Profile.Equip(player, id)
	local d = data[player]
	if not d then
		return false
	end
	if SLOT[id] then -- a kind: take it off (the old protocol)
		return Profile.Unequip(player, id)
	end
	local it = DuelConfig.ShopById[id]
	if not (it and d.Owned[id] and Cosmetics.Usable(it, d.Club.Active)) then
		return false
	end
	if it.Kind == "Skin" then
		local r = DuelConfig.Roster[it.Fighter]
		if not r then
			return false
		end
		d.Equipped.Skins[r.Name] = id
	elseif it.Kind == "Emote" then
		d.Equipped.Emote = id
		Profile.ToWheel(d, id, true) -- (on the wheel)
	elseif SLOT[it.Kind] then
		d.Equipped[it.Kind] = id
	else
		return false
	end
	changed(player)
	return true
end

-- take off what is in a slot (Skin: that fighter's skin -> their own colours)
function Profile.Unequip(player, kind, fighter)
	local d = data[player]
	if not d then
		return false
	end
	if kind == "Skin" then
		if type(fighter) ~= "string" or d.Equipped.Skins[fighter] == nil then
			return false
		end
		d.Equipped.Skins[fighter] = nil
	elseif kind == "Wheel" then -- one emote off the wheel
		local wheel = Cosmetics.Wheel(d.Equipped, d.Owned, d.Club.Active)
		local i = table.find(wheel, fighter)
		if not i then
			return false
		end
		table.remove(wheel, i)
		d.Equipped.Wheel = wheel
		if d.Equipped.Emote == fighter then
			d.Equipped.Emote = nil
		end
	elseif SLOT[kind] then
		d.Equipped[kind] = nil
	else
		return false
	end
	changed(player)
	return true
end

-- the skin a fighter wears for this player ("" = their own colours)
function Profile.SkinOf(player, fighterName)
	local d = data[player]
	local id = d and d.Equipped.Skins[fighterName]
	local it = DuelConfig.ShopById[id or ""]
	if it and d.Owned[id] and Cosmetics.Usable(it, d.Club.Active) then
		return id
	end
	return ""
end

-- LOADOUTS: save everything equipped into a slot, or put a slot back on
function Profile.SaveLoadout(player, slot, name)
	local d = data[player]
	if not d or type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Cosmetics.LoadoutSlots(d.Passes) then
		return false
	end
	d.Loadouts[slot] = { Name = Profile.LoadoutName(name or (d.Loadouts[slot] and d.Loadouts[slot].Name), slot), Equipped = Profile.CleanEquipped(d.Equipped, d.Owned, true) }
	changed(player)
	return true
end

function Profile.UseLoadout(player, slot)
	local d = data[player]
	if not d or type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Cosmetics.LoadoutSlots(d.Passes) then
		return false
	end
	local l = d.Loadouts[slot]
	if not l then
		return false
	end
	-- re-checked now: something no longer usable (a club item after the club ended) is simply left off
	d.Equipped = Profile.CleanEquipped(l.Equipped, d.Owned, d.Club.Active)
	changed(player)
	return true
end

-- THE CLUB (Duels.Purchases asks Roblox): while active, Club items work, MonthlyCoins are paid once a month and
-- that month's gift is kept for good. When it ends, club items come off (they stay owned for a return).
function Profile.SetClub(player, active, now)
	local d = data[player]
	if not d then
		return
	end
	d.Club.Active = active == true
	if d.Club.Active and loaded[player] then
		local month = Cosmetics.Month(now)
		if d.Club.Month ~= month then
			d.Club.Month = month
			local coins = math.max(0, math.floor(tonumber(Cosmetics.Club.MonthlyCoins) or 0))
			if coins > 0 then
				Profile.Grant(player, coins, "club:" .. month)
			end
			local gift = Cosmetics.Club.Monthly[month]
			if gift and DuelConfig.ShopById[gift] and not d.Club.Gifts[month] then
				d.Club.Gifts[month] = true
				d.Owned[gift] = true
				Profile.ToWheel(d, gift, false) -- (an emote: on the wheel if there is room)
			end
		end
		for _, it in ipairs(DuelConfig.Shop.Items) do -- the club's own items
			if it.Club then
				d.Owned[it.Id] = true
				Profile.ToWheel(d, it.Id, false) -- (an emote: on the wheel if there is room)
			end
		end
	end
	d.Equipped = Profile.CleanEquipped(d.Equipped, d.Owned, d.Club.Active)
	changed(player)
end

function Profile.ClubActive(player)
	local d = data[player]
	return d ~= nil and d.Club.Active == true
end

function Profile.Init(remote)
	net = remote
	-- autosave, and save everyone (releasing their locks) when the server shuts down
	task.spawn(function()
		while true do
			task.wait(Profile.AutoSave)
			for player in pairs(data) do
				if loaded[player] and player.Parent then
					task.spawn(write, player, false)
				end
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in pairs(data) do
			left += 1
			task.spawn(function()
				write(player, true)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

function Profile.Leave(player)
	if data[player] then
		local id = player.UserId
		leaving[id] = (leaving[id] or 0) + 1
		write(player, true) -- always on leave: also gives the session lock back
		leaving[id] = leaving[id] > 1 and leaving[id] - 1 or nil
	end
	receipts[player] = nil
	data[player], dirty[player], lastWrite[player], loaded[player] = nil, nil, nil, nil
end

return Profile
