--!nocheck
-- Server smoke test: boots Config + Sprites + GameServer inside mock.luau and plays the game headlessly.
local E = loadstring(SRC_MOCK, "mock")()
local env = setmetatable({}, { __index = function(_, k)
	local v = E[k]
	if v ~= nil then
		return v
	end
	return _G[k]
end })
for k, v in pairs(E) do
	env[k] = v
end
local RS = E.__service("ReplicatedStorage")
local modules = {}
local function addModule(name, src)
	local m = E.__inst("ModuleScript")
	m.Name = name
	m.Parent = RS
	modules[m] = { src = src }
end
env.require = function(m)
	local rec = modules[m]
	if not rec.value then
		local f = assert(loadstring(rec.src, m.Name))
		setfenv(f, setmetatable({ script = m }, { __index = env, __newindex = env }))
		rec.value = f()
	end
	return rec.value
end
addModule("Config", SRC_CONFIG)
addModule("Sprites", SRC_SPRITES)
addModule("Content", SRC_CONTENT)
addModule("CharArtMap", SRC_CHARARTMAP)
addModule("CharArt", SRC_CHARART)
addModule("FighterSheet", SRC_FIGHTERSHEET)
addModule("FighterArt", SRC_FIGHTERART)
MOUNT_TREE(E, modules, E.__service("ServerScriptService"), TREE_SERVER)
local Config = env.require(RS.Config)
local Sprites = env.require(RS.Sprites)
local Content = env.require(RS.Content)

local FAILS = 0
local function check(cond, msg)
	print((cond and "PASS  " or "FAIL  ") .. msg)
	if not cond then
		FAILS += 1
	end
end
local function errors(tag)
	local errs = E.__shared.ERRORS
	print(string.format("---- %s: %d errors", tag, #errs))
	for _, e in ipairs(errs) do
		print("ERR", e:sub(1, 700))
	end
	for _, l in ipairs(E.__shared.LOG) do
		if l:find("^WARN") then
			print("  ", l:sub(1, 300))
		end
	end
end

-- sprites build for every hairstyle x pose without error
local cols = Sprites.Colors(Config, Config.DefaultAppearance)
local n = 0
for _, h in ipairs(Config.HairStyles) do
	for pose in pairs(Sprites.Poses) do
		for b = 1, 3 do
			local g = Sprites.Build(cols, { Hair = h, Build = b, Body = (n % 3) + 1, EyeShape = (n % 4) + 1, Accessory = Config.Accessories[(n % #Config.Accessories) + 1], Race = Config.RaceOrder[(n % #Config.RaceOrder) + 1] }, pose)
			assert(#g == Sprites.H and #g[1] == Sprites.W, "grid size")
			Sprites.WithAura(g, E.Color3.new(1, 1, 0), 3)
			n += 1
		end
	end
end
check(n > 100, "built " .. n .. " sprite variants")

env.script = E.__inst("Script")
env.script.Parent = E.__service("ServerScriptService")
local server = assert(loadstring(SRC_SERVER, "GameServer"))
setfenv(server, env)
local co = coroutine.create(server)
local ok, err = coroutine.resume(co)
if not ok then
	print("SERVER LOAD ERROR:", err)
end
E.__STEP(2)
errors("boot")

local Players = E.__service("Players")
local function join(name, uid)
	local plr = E.__inst("Player")
	plr.Name = name
	plr.DisplayName = name
	plr.UserId = uid
	plr.Parent = Players
	table.insert(E.__players, plr)
	E.__shared.spawnCharacter = function(p)
		local old = p.Character
		if old then
			old:Destroy()
		end
		local char = E.__inst("Model")
		char.Name = p.Name
		local hrp = E.__inst("Part")
		hrp.Name = "HumanoidRootPart"
		hrp.Parent = char
		local hum = E.__inst("Humanoid")
		hum.Parent = char
		hum.RootPart = hrp
		hum.FloorMaterial = E.Enum.Material.Grass
		char.PrimaryPart = hrp
		char.Parent = E.workspace
		p.Character = char
		p.CharacterAdded:Fire(char)
	end
	Players.PlayerAdded:Fire(plr)
	E.__STEP(1)
	return plr
end

local Net = RS.Remotes.Net
local function send(plr, ...)
	Net.OnServerEvent:Fire(plr, ...)
end
local function logsSince(i, pat)
	local out = {}
	for k = i + 1, #E.__shared.LOG do
		local l = E.__shared.LOG[k]
		if l:find(pat) then
			table.insert(out, l)
		end
	end
	return out
end

local plr = join("Hero", 101)
check(plr.Character ~= nil and plr.Character:GetAttribute("HP") ~= nil, "character spawned with HP attribute")
errors("join")

-- race spins + creation
local mark = #E.__shared.LOG
for _ = 1, 3 do
	send(plr, "SpinRace")
end
send(plr, "SpinRace") -- 4th: none left
E.__STEP(0.5)
local results = logsSince(mark, "RaceResult")
check(#results == 3, "3 race spins resolved (" .. #results .. ")")
print("   " .. (results[#results] or ""):sub(1, 80))
local mk = #E.__shared.LOG
send(plr, "Create", { Name = "Kai<script>", Hair = 2 })
send(plr, "Create", { Name = "ab", Hair = 2 })
send(plr, "Create", { Name = "1234", Hair = 2 })
E.__STEP(0.5)
check(#logsSince(mk, "CreateFailed") == 3, "bad names rejected with a reason (" .. #logsSince(mk, "CreateFailed") .. "/3)")
check(plr.Character:GetAttribute("L_Hair") ~= 2, "rejected creation changed nothing")
send(plr, "Create", { Name = "  Kai   Storm ", Hair = 2, HairColor = 4, Skin = 3, Eye = 2, EyeShape = 2, Outfit = 3, Outfit2 = 4, Accent = 8, Accessory = 3, AccColor = 5, Aura = 2, Build = 99, Body = 2 })
E.__STEP(0.5)
check(plr.Character:GetAttribute("Name") == "Kai Storm", "name trimmed and accepted: " .. tostring(plr.Character:GetAttribute("Name")))
check(plr.Character:GetAttribute("L_Accessory") == 3 and plr.Character:GetAttribute("L_Body") == 2, "new appearance fields saved")
check(plr.Character:GetAttribute("L_Hair") == 2 and plr.Character:GetAttribute("L_Build") == 1, "creation validated (bad build index clamped)")
errors("create")

local function nearestEnemy(name)
	local best, bd = nil, math.huge
	local p = plr.Character.HumanoidRootPart.Position
	for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
		if m:GetAttribute("Enemy") and (m:GetAttribute("HP") or 0) > 0 and (not name or m:GetAttribute("Name") == name) then
			local d = math.abs(m.HumanoidRootPart.Position.X - p.X)
			if d < bd then
				best, bd = m, d
			end
		end
	end
	return best
end

-- accept first quest
send(plr, "Quest", "accept", "Q_FirstSteps")
E.__STEP(0.2)

-- fight: stand next to thugs and chain light attacks; use abilities between
local claimedFirst = false
local mark2 = #E.__shared.LOG
for round = 1, 1200 do
	local enemy = nearestEnemy("Valley Thug")
	if enemy then
		local ex = enemy.HumanoidRootPart.Position.X
		local dir = 1
		plr.Character:PivotTo(E.CFrame.new(ex - 3 * dir, 3, 0))
		if round % 9 == 0 then
			send(plr, "Ability", 1, dir)
		elseif round % 13 == 0 then
			send(plr, "Ability", 2, dir)
		elseif round % 5 == 0 then
			send(plr, "Heavy", dir)
		else
			send(plr, "Light", dir)
		end
	end
	E.__STEP(0.3)
	if #logsSince(mark2, "Quest ready") > 0 and not claimedFirst then
		claimedFirst = true
		send(plr, "Quest", "claim", "Q_FirstSteps")
	end
	if claimedFirst and plr.leaderstats.Level.Value >= 2 then
		break
	end
end
local rewards = logsSince(mark2, "FireClient Net Hero Reward")
check(#rewards >= 5, "killed thugs and got rewards (" .. #rewards .. ")")
check(#logsSince(mark2, "Combo") > 0, "combo counter messages sent")
check(#logsSince(mark2, "Cooldown") > 0, "ability cooldowns sent")
check(#logsSince(mark2, "FX Proj") > 0, "ki blast projectile fired")
check(#logsSince(mark2, "Quest ready") > 0, "First Steps quest completed")
E.__STEP(0.2)
check(plr.leaderstats.Level.Value >= 2, "levelled up (level " .. plr.leaderstats.Level.Value .. ")")
errors("combat")

-- stats + equip + reroll
local m3 = #E.__shared.LOG
send(plr, "Alloc", "STR", 2)
send(plr, "Alloc", "POT", 1)
send(plr, "Alloc", "NOPE", 3)
send(plr, "Equip", 3, "GalaxyBreaker") -- ultimate in normal slot: refused
send(plr, "Equip", "U", "GalaxyBreaker")
E.__STEP(0.2)
check(#logsSince(m3, "Data") >= 2, "stat/equip updates sent")
errors("stats")

-- ===== Section 2 + 3 systems =====
local Debug = E.__service("ServerStorage"):FindFirstChild("AMRPG_Debug")
check(Debug ~= nil, "studio debug hook exists")
local function prof()
	return Debug:Invoke("Profile", plr)
end
-- invested points are tracked and refunded by respec (free under level 10)
Debug:Invoke("GivePoints", plr, 5) -- earlier checks may have spent them all
local p0 = prof()
local ptsBefore = p0.StatPoints
send(plr, "Alloc", "SPD", 1)
E.__STEP(0.1)
check(prof().Invested.SPD >= 1 and prof().StatPoints == ptsBefore - 1, "alloc goes into Invested (" .. ptsBefore .. " -> " .. prof().StatPoints .. ", SPD " .. prof().Invested.SPD .. ", lvl " .. prof().Level .. ")")
local investedTotal = 0
for k, v in pairs(prof().Invested) do
	investedTotal += v * ((k == "POT") and 2 or 1)
end
local before = prof().StatPoints
send(plr, "Respec")
E.__STEP(0.1)
check(prof().StatPoints == before + investedTotal and prof().Invested.STR == 0, "respec refunds every invested point (" .. investedTotal .. ")")
-- reroll keeps invested + trained
send(plr, "Alloc", "STR", 1)
E.__STEP(0.1)
local inv = prof().Invested.STR
send(plr, "RerollStats")
E.__STEP(0.1)
local P = prof()
check(P.Invested.STR == inv and P.Stats.STR == P.Base.STR + P.Invested.STR + P.Trained.STR, "reroll keeps invested points, stats = base + invested + trained")
-- respec costs gold from level 10
Debug:Invoke("GiveXP", plr, 150000)
E.__STEP(0.1)
check(prof().Level >= 10, "debug XP levelled to " .. prof().Level)
send(plr, "Alloc", "DEF", 1)
local gold0 = prof().Gold
send(plr, "Respec")
E.__STEP(0.1)
local cost = Config.RespecCost(prof().Level)
check(prof().Gold == gold0 - cost or (gold0 < cost and prof().Invested.DEF == 1), "respec charges " .. cost .. " gold after level 10")
-- level up popup carries news + next unlock
check(#logsSince(0, "LevelUp") > 0, "level-up messages sent")
-- awakening: push POT past 25
Debug:Invoke("GivePoints", plr, 80)
local m7 = #E.__shared.LOG
send(plr, "Alloc", "POT", 30)
E.__STEP(0.2)
check(prof().Awakened["25"] == true and #logsSince(m7, "Awaken") > 0, "Hidden Potential awakening at POT 25")
-- travel is refused straight out of a fight (3 s after the last hit), then allowed
local mt = #E.__shared.LOG
local worldBefore = prof().World
send(plr, "Light", 1)
E.__STEP(0.1)
send(plr, "Travel", worldBefore == "Nexus" and "Dragonfist" or "Nexus")
E.__STEP(0.3)
check(prof().World == worldBefore and #logsSince(mt, "middle of a fight") > 0, "no travelling in the middle of a fight")
E.__STEP(3)
-- (enemies in the field keep hitting the test fighter, so step out of the fight by hand)
Debug:Invoke("LeaveFight", plr)
-- stylist + restyle
send(plr, "Travel", "Nexus")
E.__STEP(0.3)
check(prof().World == "Nexus", "travel works once the fight is over")
local stylistPrompt
for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
	if m:GetAttribute("Name") == "Stylist Mirai" then
		stylistPrompt = m.HumanoidRootPart:FindFirstChildOfClass("ProximityPrompt")
	end
end
check(stylistPrompt ~= nil, "stylist NPC exists in the hub")
local m8 = #E.__shared.LOG
stylistPrompt.Triggered:Fire(plr)
E.__STEP(0.1)
check(#logsSince(m8, "Stylist") > 0, "stylist opens the restyle screen")
send(plr, "Restyle", { Hair = 4, Accessory = 99, AccColor = 2 })
E.__STEP(0.1)
check(plr.Character:GetAttribute("L_Hair") == 4 and plr.Character:GetAttribute("L_Accessory") ~= 99, "restyle applied and validated")
-- intro flag
send(plr, "IntroDone")
E.__STEP(0.1)
check(prof().SeenIntro == true, "intro marked as seen")
-- training: prompt -> session token -> too-fast end rejected -> real session gives points
local hub = E.workspace.Worlds.Nexus
-- painted backdrops: every world names a theme that exists; the block scenery stays until its image id is set
local badBackdrop = 0
for _, w in ipairs(Config.Worlds) do
	if w.Kind ~= "soon" and (w.Backdrop == nil or Config.Backdrops[w.Backdrop] == nil) then
		badBackdrop += 1
	end
end
check(badBackdrop == 0, "every world has a painted backdrop theme")
check(hub:FindFirstChild("Backdrop") == nil and hub:FindFirstChild("GroundArt") ~= nil, "block scenery stays while the backdrop id is 0")
local station = hub:FindFirstChild("Station_STR")
check(station ~= nil, "STR training station built")
local function startTraining(stat)
	local m = #E.__shared.LOG
	hub:FindFirstChild("Station_" .. stat):FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(plr)
	E.__STEP(0.05)
	local l = logsSince(m, "Net Hero Train ")
	return l[#l] and l[#l]:match("Train %u+ (%d+)")
end
local tok = startTraining("STR")
check(tok ~= nil, "training session token issued")
local m9 = #E.__shared.LOG
send(plr, "TrainEnd", tok, 100)
E.__STEP(0.1)
check(#logsSince(m9, "timed out") > 0, "instant finish rejected (anti-farm)")
send(plr, "TrainEnd", tok, 100)
E.__STEP(0.1)
check(prof().TrainTotal == 0, "a used token can't be replayed")
local gainedAny = 0
for i = 1, 5 do
	local t2 = startTraining("STR")
	E.__STEP(Config.Training.MinSeconds + 0.5)
	send(plr, "TrainEnd", t2, 100)
	E.__STEP(0.1)
end
P = prof()
check(P.TrainTotal > 0 and P.TrainTotal < 5 * Config.Training.MaxPointsPerSession, "5 perfect sessions with daily falloff -> " .. P.TrainTotal .. " points")
check(P.Trained.STR >= 1, "training raised STR permanently (+" .. P.Trained.STR .. ")")
check(#logsSince(m9, "Tired") > 0, "falloff message after the full sessions")
send(plr, "TrainEnd", "fake", 100)
check(prof().TrainTotal == P.TrainTotal, "forged token ignored")
-- leaderboard
E.__STEP(61)
local board = hub:FindFirstChild("PowerBoard")
local row1 = board and board:FindFirstChildOfClass("SurfaceGui"):GetChildren()[2]
check(row1 ~= nil and tostring(row1.Text):find("Kai") ~= nil, "power board shows the player: " .. tostring(row1 and row1.Text))
send(plr, "Travel", "Dragonfist")
E.__STEP(0.3)
errors("sections 2-3")

-- let enemies beat the player down: KO + respawn
local hpBefore = plr.Character:GetAttribute("HP")
local m4 = #E.__shared.LOG
for _ = 1, 400 do
	local enemy = nearestEnemy()
	if enemy then
		plr.Character:PivotTo(E.CFrame.new(enemy.HumanoidRootPart.Position.X - 2, 3, 0))
	end
	E.__STEP(0.25)
	if #logsSince(m4, "Hero KO") > 0 then
		break
	end
end
check((plr.Character:GetAttribute("HP") or 0) < hpBefore or #logsSince(m4, "Hero KO") > 0, "enemies deal damage to the player")
local kod = #logsSince(m4, "Hero KO") > 0
check(kod, "player was KO'd")
E.__STEP(Config.KOTime + 1)
check(kod and (plr.Character:GetAttribute("HP") or 0) > 0, "respawned after KO")
errors("ko")

-- block + parry: block right before an enemy hit
local m5 = #E.__shared.LOG
for _ = 1, 120 do
	local enemy = nearestEnemy()
	if enemy then
		local ex = enemy.HumanoidRootPart.Position.X
		plr.Character:PivotTo(E.CFrame.new(ex - 3, 3, 0))
		if enemy:GetAttribute("Act") == "windup" then
			send(plr, "Block", true, 1)
			E.__STEP(0.6)
			send(plr, "Block", false, 1)
		end
	end
	E.__STEP(0.1)
	if #logsSince(m5, "FX Parry") > 0 or #logsSince(m5, "FX Block") > 0 then
		break
	end
end
check(#logsSince(m5, "FX Parry") + #logsSince(m5, "FX Block") > 0, "blocking works (parry or block)")
errors("block")

-- boss: walk to the Bandit King and fight for a while (specials + poise + phase 2 logic)
local boss
for _ = 1, 20 do
	boss = nearestEnemy("Bandit King Rokuro")
	if boss then
		break
	end
	E.__STEP(0.5)
end
check(boss ~= nil, "boss spawned while a player is in the world")
if boss then
	local m6 = #E.__shared.LOG
	for i = 1, 200 do
		if not boss.Parent or not boss:FindFirstChild("HumanoidRootPart") then
			break -- boss defeated
		end
		local bx = boss.HumanoidRootPart.Position.X
		plr.Character:PivotTo(E.CFrame.new(bx - 4, 3, 0))
		send(plr, "Light", 1)
		if i % 20 == 0 then
			send(plr, "Ultimate", 1)
		end
		E.__STEP(0.25)
	end
	check(#logsSince(m6, "FX Warn") + #logsSince(m6, "FX Proj") + #logsSince(m6, "FX Rush") + #logsSince(m6, "FX Nova") > 0, "boss used special moves")
	check(not boss.Parent or (boss:GetAttribute("HP") or 0) < (boss:GetAttribute("MaxHP") or 0), "boss took damage (or was defeated)")
end
errors("boss")

-- second player + arena PvP
local p2 = join("Rival", 202)
send(p2, "Create", { Name = "Ryn" })
E.__STEP(0.5)
Debug:Invoke("LeaveFight", plr)
send(plr, "Travel", "Nexus")
E.__STEP(0.3)
send(plr, "Travel", "Colosseum")
send(p2, "Travel", "Nexus")
E.__STEP(0.3)
send(p2, "Travel", "Colosseum") -- level 1: refused (needs 5)
E.__STEP(0.3)
check(#logsSince(0, "needs level") > 0, "level-gated world refused")
errors("pvp/travel")

-- ===== Phase 1 systems: inventory, gear, daily reward, settings, tutorial reward, parties =====
do
	local P = Debug:Invoke("Profile", plr)
	local count = 0
	for _ in pairs(P.Inventory) do
		count += 1
	end
	check(count >= #Content.StarterItems, "starter items given (" .. count .. " entries)")
	local function keyOf(id)
		for k, e in pairs(P.Inventory) do
			if e.Id == id then
				return k
			end
		end
	end
	local boKey = keyOf("WoodenBo")
	local str0 = P.Stats.STR
	send(plr, "EquipItem", boKey)
	E.__STEP(0.2)
	check(P.Gear.Weapon == boKey, "weapon equipped")
	check(P.Stats.STR == str0 + Content.Items.WoodenBo.Stats.STR, "gear adds its stats")
	send(plr, "EquipItem", "nope")
	send(plr, "EquipItem", 12)
	send(plr, "EquipItem", keyOf("RiftShard")) -- materials can't be equipped
	E.__STEP(0.2)
	check(P.Gear.Weapon == boKey and P.Gear.Materials == nil, "bad equips ignored")
	send(plr, "UnequipItem", "Weapon")
	E.__STEP(0.2)
	check(P.Gear.Weapon == nil and P.Stats.STR == str0, "unequip removes the stats")
	send(plr, "UnequipItem", "Banana")
	-- consumable (HP may already be full, then the item is kept)
	local elixir = keyOf("SmallElixir")
	local n0 = P.Inventory[elixir].N
	send(plr, "UseItem", elixir)
	E.__STEP(0.2)
	check(P.Inventory[elixir] == nil or P.Inventory[elixir].N <= n0, "using an item never adds to the stack")
	Debug:Invoke("GiveItem", plr, "SmallElixir", 500)
	check(P.Inventory[elixir].N == Content.Items.SmallElixir.Stack, "stacks are capped")
	-- daily reward
	local gold0 = P.Gold
	Debug:Invoke("SetDailyDay", plr, 0)
	send(plr, "ClaimDaily")
	E.__STEP(0.2)
	check(P.Gold == gold0 + Config.DailyRewards[1].Gold and P.Daily.Streak == 1, "daily reward claimed")
	send(plr, "ClaimDaily")
	E.__STEP(0.2)
	check(P.Gold == gold0 + Config.DailyRewards[1].Gold, "daily reward only once per day")
	-- settings
	send(plr, "SetSetting", "Music", 0.25)
	send(plr, "SetSetting", "Music", "loud")
	send(plr, "SetSetting", "SFX", 7)
	send(plr, "SetSetting", "Hacks", true)
	send(plr, "SetSetting", "UIScale", 2)
	E.__STEP(0.2)
	check(P.Settings.Music == 0.25 and P.Settings.SFX == 1 and P.Settings.Hacks == nil and P.Settings.UIScale == 2, "settings validated")
	-- tutorial reward once
	local gems0, spins0 = P.Gems, P.RaceSpins
	send(plr, "TutorialDone")
	send(plr, "TutorialDone")
	E.__STEP(0.2)
	check(P.Gems == gems0 + Config.TutorialReward.Gems and P.RaceSpins == spins0 + Config.TutorialReward.RaceSpins, "tutorial reward paid exactly once")
	check(Config.LegacyRaces.Oni == "Demonborn" and Config.Races.Demonborn ~= nil, "legacy race map")
end
errors("systems")

-- phase 4: abilities, mastery milestones, scrolls
do
	local P = prof()
	local count, perCat = 0, {}
	local need = {
		Projectile = { "Speed", "Range" }, Volley = { "Count", "Speed", "Range" }, Beam = { "Ticks", "Length", "Width" },
		Nova = { "Radius" }, Rush = { "Distance" }, Teleport = { "Range" }, Barrier = { "Duration" }, Counter = { "Duration" }, Buff = { "Duration", "Buff" },
	}
	local bad = {}
	for id, ab in pairs(Config.Abilities) do
		count += 1
		perCat[ab.Category] = (perCat[ab.Category] or 0) + 1
		for _, f in ipairs(need[ab.Kind] or { "Missing kind" }) do
			if ab[f] == nil then
				table.insert(bad, id .. "." .. f)
			end
		end
		if not ab.Source or not ab.Desc or not ab.Color or not ab.Cost or not ab.Cooldown then
			table.insert(bad, id .. " basics")
		end
	end
	check(count >= 30, "30+ abilities (" .. count .. ")")
	local cats = 0
	for _, c in ipairs(Config.AbilityCategories) do
		if (perCat[c] or 0) >= 3 then
			cats += 1
		end
	end
	check(cats == #Config.AbilityCategories, "every category has 3+ abilities")
	check(#bad == 0, "every ability has the fields its kind needs " .. table.concat(bad, " "))
	local raceTech = 0
	for raceId in pairs(Config.Races) do
		for _, ab in pairs(Config.Abilities) do
			if ab.Race and ab.Race[raceId] then
				raceTech += 1
				break
			end
		end
	end
	check(raceTech == 6, "every race has its own technique (" .. raceTech .. "/6)")
	local levelOk = true
	for _, id in pairs(Config.LevelAbilities) do
		levelOk = levelOk and Config.Abilities[id] ~= nil
	end
	check(levelOk, "level unlocks point at real abilities")
	local dropsOk = true
	for enemy, list in pairs(Content.EnemyDrops) do
		dropsOk = dropsOk and Config.Enemies[enemy] ~= nil
		for _, dr in ipairs(list) do
			dropsOk = dropsOk and Content.Items[dr.Item] ~= nil and dr.Chance > 0 and dr.Chance < 1
		end
	end
	check(dropsOk, "enemy drop tables point at real items and enemies")
	-- milestone perks
	local base = Config.Abilities.SpiritVolley
	check(Config.AbilityAt("SpiritVolley", 4) == base, "below mastery 5 the ability is unchanged")
	check(math.abs(Config.AbilityAt("SpiritVolley", 5).Cooldown - base.Cooldown * 0.85) < 1e-6, "mastery 5 refines the cooldown")
	check(Config.AbilityAt("SpiritVolley", 10).Count == base.Count + 3 and base.Count == 6, "mastery 10 adds the kind perk without touching the base data")
	check(Config.MasteryLevel(0) == 0 and Config.MasteryLevel(1e9) == Config.Mastery.MaxLevel, "mastery level from xp")
	-- the server uses the refined cooldown
	local slot
	for i = 1, 4 do
		if P.Equipped[i] == "KiBlast" then
			slot = i
		end
	end
	P.Abilities.KiBlast = 1e6
	E.__STEP(1)
	local mc = #E.__shared.LOG
	send(plr, "Ability", slot, 1)
	E.__STEP(0.2)
	local cdLine = logsSince(mc, "Cooldown KiBlast")[1]
	local cdVal = cdLine and tonumber(cdLine:match("Cooldown KiBlast ([%d%.]+)"))
	check(slot ~= nil and cdVal ~= nil and math.abs(cdVal - Config.Abilities.KiBlast.Cooldown * 0.85) < 0.01, "server applies the mastered cooldown (" .. tostring(cdVal) .. ")")
	-- milestone message when an ability crosses mastery 5
	local need5 = 0
	for l = 1, 5 do
		need5 += Config.Mastery.XPPerLevel(l)
	end
	P.Abilities.RushStrike = need5 - 1
	local mm = #E.__shared.LOG
	Debug:Invoke("MasteryHit", plr, "RushStrike") -- one more hit with the ability
	E.__STEP(0.1)
	check(P.Abilities.RushStrike == need5 and #logsSince(mm, "REFINED") > 0, "refined message the moment mastery 5 is reached")
	P.Abilities.RushStrike = 1e6
	local mm2 = #E.__shared.LOG
	Debug:Invoke("MasteryHit", plr, "RushStrike")
	E.__STEP(0.1)
	check(#logsSince(mm2, "REFINED") == 0 and #logsSince(mm2, "MASTERED") == 0, "no milestone spam once maxed")
	-- scrolls: learn once, the scroll is used up, a second copy is refused
	Debug:Invoke("GiveItem", plr, "Scroll_InfernoWave", 2)
	local function keyOfItem(id)
		for k, e in pairs(P.Inventory) do
			if e.Id == id then
				return k
			end
		end
	end
	local sk = keyOfItem("Scroll_InfernoWave")
	check(P.Abilities.InfernoWave == nil and sk ~= nil and P.Inventory[sk].N == 2, "scrolls arrive in the inventory")
	local ms = #E.__shared.LOG
	send(plr, "UseItem", sk)
	E.__STEP(0.2)
	check(P.Abilities.InfernoWave == 0 and P.Inventory[sk].N == 1 and #logsSince(ms, "Unlock InfernoWave") > 0, "reading a scroll teaches the ability")
	send(plr, "UseItem", sk)
	E.__STEP(0.2)
	check(P.Inventory[sk].N == 1 and #logsSince(ms, "already know") > 0, "a known scroll is kept, not wasted")
end
errors("abilities")

-- parties (needs two created players)
do
	local P2 = Debug:Invoke("Profile", p2)
	send(p2, "PartyCreate", true)
	E.__STEP(0.2)
	local fnList = RS.Remotes.Fn.OnServerInvoke(plr, "PartyList")
	check(type(fnList) == "table" and #fnList == 1 and fnList[1].Count == 1, "public party listed")
	send(plr, "PartyQuickJoin")
	E.__STEP(0.2)
	local snap = RS.Remotes.Fn.OnServerInvoke(plr, "Data")
	check(snap.Party and #snap.Party.Members == 2 and snap.Party.Leader == 202, "quick join puts you in the open party")
	send(plr, "PartyKick", 202) -- not leader: ignored
	E.__STEP(0.2)
	check(#RS.Remotes.Fn.OnServerInvoke(plr, "Data").Party.Members == 2, "only the leader can kick")
	send(p2, "PartyPromote", 101)
	E.__STEP(0.2)
	check(RS.Remotes.Fn.OnServerInvoke(plr, "Data").Party.Leader == 101, "leader promoted")
	send(p2, "PartyLeave")
	E.__STEP(0.2)
	local s1 = RS.Remotes.Fn.OnServerInvoke(plr, "Data").Party
	check(s1 and #s1.Members == 1 and RS.Remotes.Fn.OnServerInvoke(p2, "Data").Party == nil, "leaving the party")
	send(plr, "PartyInvite", 202)
	E.__STEP(0.2)
	local inv = logsSince(0, "PartyInvite")
	check(#inv > 0, "invite delivered")
	send(p2, "PartyAccept", s1.Id)
	E.__STEP(0.2)
	check(#RS.Remotes.Fn.OnServerInvoke(plr, "Data").Party.Members == 2, "invite accepted")
	send(p2, "PartyAccept", 999)
	send(plr, "PartyInvite", "x")
	local lb = RS.Remotes.Fn.OnServerInvoke(plr, "Leaderboard")
	check(type(lb) == "table" and #lb >= 2, "leaderboard request")
	-- a member travelling updates everyone's party frames
	local mtr = #E.__shared.LOG
	Debug:Invoke("LeaveFight", p2)
	send(p2, "Travel", "Nexus")
	E.__STEP(0.3)
	check(#logsSince(mtr, "FireClient Net Hero Party") > 0, "party state re-sent when a member changes world")
	E.__service("Players").PlayerRemoving:Fire(p2)
	E.__STEP(0.2)
	check(#RS.Remotes.Fn.OnServerInvoke(plr, "Data").Party.Members == 1, "leaving the game leaves the party")
end
errors("party")

-- phase 5: following Roblox friends to their server (web calls stubbed)
do
	local Social = env.require(E.__service("ServerScriptService").Systems.Social)
	local friends, where, teleported = {}, nil, nil
	Social.IsFriends = function(_, uid)
		return friends[uid] == true
	end
	Social.FindServer = function()
		return where
	end
	Social.Teleport = function(player, placeId, jobId, data)
		teleported = { player, placeId, jobId, data }
		return true
	end
	local m = #E.__shared.LOG
	send(plr, "FollowFriend", "abc")
	send(plr, "FollowFriend", 0 / 0)
	send(plr, "FollowFriend", 1.5)
	send(plr, "FollowFriend", plr.UserId)
	E.__STEP(0.2)
	check(#logsSince(m, "FollowResult") == 0, "bad follow requests ignored")
	send(plr, "FollowFriend", 5555)
	E.__STEP(0.2)
	check(#logsSince(m, "only follow your Roblox friends") > 0, "only friends can be followed")
	send(plr, "FollowFriend", 5555)
	E.__STEP(0.2)
	check(#logsSince(m, "Wait a few seconds") > 0, "follow requests are rate limited")
	friends[5555] = true
	where = { Here = false, PlaceId = 999, JobId = "other-game" }
	E.__STEP(9)
	send(plr, "FollowFriend", 5555)
	E.__STEP(0.2)
	check(#logsSince(m, "isn't in a Rift Ascension server") > 0, "friend playing another game is refused")
	where = { Here = false, PlaceId = E.game.PlaceId, JobId = "job-42" }
	E.__STEP(9)
	send(plr, "FollowFriend", 5555)
	E.__STEP(0.2)
	check(#logsSince(m, "don't work in Studio") > 0 and teleported == nil, "Studio explains that teleports need a published game")
	Social.IsStudio = function()
		return false
	end
	E.__STEP(9)
	send(plr, "FollowFriend", 5555)
	E.__STEP(0.2)
	check(teleported and teleported[1] == plr and teleported[3] == "job-42" and teleported[4].Follow == 5555, "follow teleports to the friend's server with follow data")
end
errors("social")

-- phase 6: ranked arena queue and raid difficulties
do
	local a1, a2 = join("Duelist", 301), join("Brawler", 302)
	for _, p in ipairs({ a1, a2 }) do
		send(p, "Create", { Name = p.Name })
	end
	E.__STEP(0.5)
	local m = #E.__shared.LOG
	send(a1, "ArenaQueue", "Ranked1v1")
	E.__STEP(0.2)
	check(#logsSince(m, "needs level") > 0, "arena queue is level gated")
	for _, p in ipairs({ a1, a2 }) do
		Debug:Invoke("GiveXP", p, 400000)
	end
	E.__STEP(0.3)
	send(a1, "ArenaQueue", "Nope")
	send(a1, "ArenaQueue", 5)
	send(a1, "ArenaQueue", "Casual1v1") -- not a queued mode
	E.__STEP(0.2)
	check(#logsSince(m, "FireClient Net Duelist ArenaQueue") == 0, "bad queue requests ignored")
	send(a1, "ArenaQueue", "Ranked1v1")
	E.__STEP(0.2)
	check(#logsSince(m, "FireClient Net Duelist ArenaQueue Ranked1v1") > 0, "queued for ranked 1v1")
	send(a2, "ArenaQueue", "Ranked1v1")
	E.__STEP(0.3)
	check(#logsSince(m, "MatchStart") >= 2, "match starts when the queue fills")
	local A = env.require(E.__service("ServerScriptService").Systems.Arena)
	check(A.Hostile(a1, a2) == false, "no damage during the countdown")
	E.__STEP(3.5)
	check(A.Hostile(a1, a2) == true and A.Hostile(a1, plr) == false, "match opponents can fight, outsiders cannot")
	local r1, r2 = Debug:Invoke("Profile", a1).Rating, Debug:Invoke("Profile", a2).Rating
	check(A.OnKO(a2) == true, "a KO inside a match is handled by the arena")
	E.__STEP(0.3)
	check(#logsSince(m, "MatchEnd") >= 2, "match ends when a team is out")
	check(Debug:Invoke("Profile", a1).Rating > r1 and Debug:Invoke("Profile", a2).Rating < r2, "ranked win moves rating")
	check(not A.InMatch(a1) and A.Hostile(a1, a2) == nil, "players are released after the match")

	-- raids: Hard is locked until Normal is cleared; clears pay the difficulty rewards
	local R = env.require(E.__service("ServerScriptService").Systems.Raids)
	for _, p in ipairs({ a1, a2 }) do
		while Debug:Invoke("Profile", p).Level < 22 do
			Debug:Invoke("GiveXP", p, 500000)
		end
	end
	E.__STEP(0.3)
	local m2 = #E.__shared.LOG
	Debug:Invoke("LeaveFight", a1)
	send(a1, "RaidEnter", "Hard")
	send(a1, "RaidEnter", "Impossible")
	send(a1, "RaidEnter", {})
	E.__STEP(0.3)
	check(#logsSince(m2, "Clear Normal first") > 0 and #logsSince(m2, "RaidStart") == 0, "Hard needs a Normal clear; bad difficulties ignored")
	Debug:Invoke("Profile", a1).RaidClears.Normal = 1
	Debug:Invoke("LeaveFight", a1)
	send(a1, "RaidEnter", "Hard")
	E.__STEP(0.5)
	check(#logsSince(m2, "FireClient Net Duelist RaidStart Fracture Hard") > 0 and Debug:Invoke("Profile", a1).World == "Rift", "Hard raid entered after clearing Normal")
	local hpMult, atkMult, diff = R.Mult("Rift")
	check(diff == "Hard" and hpMult > 1 and atkMult > 1, "raid boss scales with difficulty")
	Debug:Invoke("LeaveFight", a2)
	send(a2, "RaidEnter", "Normal")
	E.__STEP(0.3)
	check(#logsSince(m2, "A Hard raid is in progress") > 0, "can't start a different difficulty while a raid runs")
	local gems = Debug:Invoke("Profile", a1).Gems
	R.OnClear(a1, "Rift")
	check(Debug:Invoke("Profile", a1).RaidClears.Hard == 1 and Debug:Invoke("Profile", a1).Gems > gems, "raid clear counted and paid")
	-- matchmaking: two players on Normal pop after the gather time
	Debug:Invoke("LeaveFight", a1)
	send(a1, "Travel", "Nexus")
	E.__STEP(3)
	local m3 = #E.__shared.LOG
	send(a2, "RaidQueue", "Normal")
	send(a1, "RaidQueue", "Normal")
	E.__STEP(0.3)
	check(#logsSince(m3, "FireClient Net Brawler RaidQueue Normal 2 4") > 0, "raid queue reports 2/4")
	send(a1, "RaidQueueLeave")
	E.__STEP(0.3)
	send(a1, "RaidQueue", "Normal")
	E.__STEP(34)
	check(#logsSince(m3, "RaidStart Fracture Normal") >= 2, "raid group starts after waiting with 2+ players")
end
errors("arena/raids")

-- shop: validated buys, wallet checks, daily deal once a day
do
	local Shop = env.require(E.__service("ServerScriptService").Systems.Shop)
	local buyer = join("Buyer", 401)
	send(buyer, "Create", { Name = "Buyer" })
	E.__STEP(0.5)
	local prof = Debug:Invoke("Profile", buyer)
	prof.Gold, prof.Gems = 100, 0
	local m = #E.__shared.LOG
	send(buyer, "ShopBuy", "Nope")
	send(buyer, "ShopBuy", 7)
	E.__STEP(0.2)
	check(#logsSince(m, "ShopResult") == 0, "bad shop requests ignored")
	send(buyer, "ShopBuy", "RaceSpin")
	E.__STEP(0.2)
	check(#logsSince(m, "Not enough Rift Gems") > 0, "can't buy without the currency")
	local spins = prof.RaceSpins
	prof.Gems = 100
	send(buyer, "ShopBuy", "RaceSpin")
	E.__STEP(0.2)
	check(prof.RaceSpins == spins + 1 and prof.Gems == 60, "gem offer grants a race spin and takes 40 gems")
	send(buyer, "ShopBuy", "Elixir")
	E.__STEP(0.2)
	check(prof.Gold == 40 and #logsSince(m, "ShopResult true Elixir") > 0, "gold offer gives the item")
	local info = RS.Remotes.Fn.OnServerInvoke(buyer, "Shop")
	check(type(info) == "table" and info.Deal ~= nil and info.DealBought == false, "shop info names today's deal")
	local dealOffer
	for _, o in ipairs(Content.Shop.Offers) do
		if o.Id == info.Deal then
			dealOffer = o
		end
	end
	check(info.DealPrice < dealOffer.Price, "deal is discounted")
	prof.Gold, prof.Gems = 100000, 1000
	send(buyer, "ShopBuy", info.Deal)
	E.__STEP(0.2)
	local left = dealOffer.Currency == "Gems" and prof.Gems or prof.Gold
	check(left == (dealOffer.Currency == "Gems" and 1000 or 100000) - info.DealPrice, "deal charged at the discount")
	send(buyer, "ShopBuy", info.Deal)
	E.__STEP(0.2)
	check(#logsSince(m, "already took today's deal") > 0, "deal only once a day")
	check(Shop.DealId(1) ~= Shop.DealId(2), "deal rotates daily")
end
errors("shop")

-- save on leave
E.__service("Players").PlayerRemoving:Fire(plr)
E.__STEP(1)
local store = E.__shared.STORES[Config.DataStoreName]
local saved = store and store.data["u_101"]
check(saved ~= nil and saved.Created == true, "profile saved on leave")

errors("final")
SERVER_FAILS = FAILS
print(FAILS == 0 and "SERVER CHECKS PASSED" or (FAILS .. " SERVER CHECK(S) FAILED"))
