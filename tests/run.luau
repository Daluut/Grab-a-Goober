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
		setfenv(f, env)
		rec.value = f()
	end
	return rec.value
end
addModule("Config", SRC_CONFIG)
addModule("Sprites", SRC_SPRITES)
local Config = env.require(RS.Config)
local Sprites = env.require(RS.Sprites)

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
			local g = Sprites.Build(cols, h, b, pose)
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
send(plr, "Create", { Name = "Kai<script>", Hair = 2, HairColor = 4, Skin = 3, Eye = 2, Outfit = 3, Outfit2 = 4, Accent = 8, Aura = 2, Build = 99 })
E.__STEP(0.5)
check(plr.Character:GetAttribute("L_Hair") == 2 and plr.Character:GetAttribute("L_Build") == 1, "creation validated (bad build index clamped)")
check(plr.Character:GetAttribute("Name") ~= nil, "name set: " .. tostring(plr.Character:GetAttribute("Name")))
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
local kills = 0
local mark2 = #E.__shared.LOG
for round = 1, 400 do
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
	if #logsSince(mark2, "Reward") >= 7 then
		break
	end
end
local rewards = logsSince(mark2, "FireClient Net Hero Reward")
check(#rewards >= 5, "killed thugs and got rewards (" .. #rewards .. ")")
check(#logsSince(mark2, "Combo") > 0, "combo counter messages sent")
check(#logsSince(mark2, "Cooldown") > 0, "ability cooldowns sent")
check(#logsSince(mark2, "FX Proj") > 0, "ki blast projectile fired")
check(#logsSince(mark2, "Quest ready") > 0, "First Steps quest completed")
send(plr, "Quest", "claim", "Q_FirstSteps")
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
		local bx = boss.HumanoidRootPart.Position.X
		plr.Character:PivotTo(E.CFrame.new(bx - 4, 3, 0))
		send(plr, "Light", 1)
		if i % 20 == 0 then
			send(plr, "Ultimate", 1)
		end
		E.__STEP(0.25)
	end
	check(#logsSince(m6, "FX Warn") + #logsSince(m6, "FX Proj") + #logsSince(m6, "FX Rush") + #logsSince(m6, "FX Nova") > 0, "boss used special moves")
	check((boss:GetAttribute("HP") or 0) < (boss:GetAttribute("MaxHP") or 0), "boss took damage")
end
errors("boss")

-- second player + arena PvP
local p2 = join("Rival", 202)
send(p2, "Create", { Name = "Ryn" })
E.__STEP(0.5)
send(plr, "Travel", "Nexus")
E.__STEP(0.3)
send(plr, "Travel", "Colosseum")
send(p2, "Travel", "Nexus")
E.__STEP(0.3)
send(p2, "Travel", "Colosseum") -- level 1: refused (needs 5)
E.__STEP(0.3)
check(#logsSince(0, "needs level") > 0, "level-gated world refused")
errors("pvp/travel")

-- save on leave
E.__service("Players").PlayerRemoving:Fire(plr)
E.__STEP(1)
local store = E.__shared.STORES[Config.DataStoreName]
local saved = store and store.data["u_101"]
check(saved ~= nil and saved.Created == true, "profile saved on leave")

errors("final")
print(FAILS == 0 and "ALL CHECKS PASSED" or (FAILS .. " CHECK(S) FAILED"))
