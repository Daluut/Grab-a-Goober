--!nocheck
-- Client smoke test: boots the server AND the client in one mock world (remotes are wired
-- straight through), then plays the first session like a new player would:
-- title -> creator -> race spin -> create -> intro -> HUD -> combat -> menu -> training -> stylist.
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
	if not rec then
		error("require of a non-module: " .. tostring(m))
	end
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

local FAILS = 0
local function check(cond, msg)
	print((cond and "PASS  " or "FAIL  ") .. "[client] " .. msg)
	if not cond then
		FAILS += 1
	end
end
local seenErr = 0
local function errors(tag)
	local errs = E.__shared.ERRORS
	local n = 0
	for i = seenErr + 1, #errs do
		n += 1
		print("ERR", errs[i]:sub(1, 900))
	end
	seenErr = #errs
	local warns = 0
	for _, l in ipairs(E.__shared.LOG) do
		if l:find("^WARN") then
			warns += 1
		end
	end
	print(string.format("---- client %s: %d errors, %d warnings", tag, n, warns))
	if n > 0 then
		FAILS += 1
	end
end

-- server
env.script = E.__inst("Script")
local server = assert(loadstring(SRC_SERVER, "GameServer"))
setfenv(server, env)
coroutine.resume(coroutine.create(server))
E.__STEP(2)

-- a local player with the folders Roblox gives every client
local Players = E.__service("Players")
local UIS = E.__service("UserInputService")
UIS.KeyboardEnabled = true
UIS.TouchEnabled = true -- builds the touch buttons too (isTouch stays false because a keyboard exists)
local cam = E.workspace.CurrentCamera
cam.ViewportSize = E.Vector2.new(1280, 720)
cam.FieldOfView = 70
cam.CFrame = E.CFrame.new()

local plr = E.__inst("Player")
plr.Name = "Hero"
plr.DisplayName = "Hero"
plr.UserId = 777
local pg = E.__inst("PlayerGui")
pg.Name = "PlayerGui"
pg.Parent = plr
local ps = E.__inst("PlayerScripts")
ps.Name = "PlayerScripts"
ps.Parent = plr
Players.LocalPlayer = plr
E.__shared.CLIENT_PLAYER = plr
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
plr.Parent = Players
table.insert(E.__players, plr)
Players.PlayerAdded:Fire(plr)
E.__STEP(1)

-- client
env.script = E.__inst("LocalScript")
local client = assert(loadstring(SRC_CLIENT, "GameClient"))
setfenv(client, env)
local co = coroutine.create(client)
local ok, err = coroutine.resume(co)
check(ok, "client script loads" .. (ok and "" or (": " .. tostring(err))))
E.__STEP(1)
errors("boot")

local gui = pg:FindFirstChild("AMRPG")
check(gui ~= nil, "ScreenGui created")
local Debug = E.__service("ServerStorage"):FindFirstChild("AMRPG_Debug")
local function prof()
	return Debug:Invoke("Profile", plr)
end

-- helpers to find and press UI
local function visible(o)
	while o and o ~= gui do
		if o:IsA("GuiObject") and not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o == gui
end
local function findButton(pattern, root)
	for _, d in ipairs((root or gui):GetDescendants()) do
		if d.ClassName == "TextButton" and type(d.Text) == "string" and d.Text:find(pattern) and visible(d) then
			return d
		end
	end
	return nil
end
local function click(pattern, root)
	local b = findButton(pattern, root)
	if b then
		b.Activated:Fire()
	end
	return b ~= nil
end
local function findLabel(pattern, plain)
	for _, d in ipairs(gui:GetDescendants()) do
		if (d.ClassName == "TextLabel") and type(d.Text) == "string" and d.Text:find(pattern, 1, plain) and visible(d) then
			return d
		end
	end
	return nil
end
local function key(k, down)
	local input = { KeyCode = E.Enum.KeyCode[k], UserInputType = E.Enum.UserInputType.Keyboard }
	if down == false then
		UIS.InputEnded:Fire(input, false)
	else
		UIS.InputBegan:Fire(input, false)
	end
end
local function tap(k)
	key(k)
	E.__STEP(0.05)
	key(k, false)
end
local function sent(mark, what)
	for i = mark + 1, #E.__shared.LOG do
		if E.__shared.LOG[i]:find("FireServer Net " .. what, 1, true) then
			return true
		end
	end
	return false
end

-- 1. title screen
local title = gui:FindFirstChild("Title")
check(title ~= nil and title.Visible, "title screen shows first")
check(findLabel(string.upper(Config.GameName)) ~= nil, "title shows the game name")
local fightersDrawn = 0
for _, d in ipairs(title:GetChildren()) do
	if d.ClassName == "Frame" and #d:GetChildren() > 10 then
		fightersDrawn += 1
	end
end
check(fightersDrawn == 2, "two sparring fighters drawn on the title (" .. fightersDrawn .. ")")
tap("Space")
E.__STEP(0.3)
check(not title.Visible, "any key leaves the title")

-- 2. creator
check(findLabel("CREATE YOUR FIGHTER") ~= nil, "creator opens for a new player")
local nameBox
for _, d in ipairs(gui:GetDescendants()) do
	if d.ClassName == "TextBox" then
		nameBox = d
	end
end
check(nameBox ~= nil and visible(nameBox), "name box visible")
nameBox.Text = "a"
E.__STEP(0.1)
check(findLabel("at least") ~= nil, "short name flagged instantly")
nameBox.Text = "Kai<3"
E.__STEP(0.1)
check(findLabel("Only letters") ~= nil, "bad characters flagged instantly")
nameBox.Text = "Kai Storm"
E.__STEP(1)
check(findLabel("Name OK") ~= nil, "server name check says OK")
local beforeRows = 0
for _, f in ipairs(Config.AppearanceFields) do
	if findLabel(f[2], true) then
		beforeRows += 1
	end
end
check(beforeRows == #Config.AppearanceFields, "every appearance field has a row (" .. beforeRows .. "/" .. #Config.AppearanceFields .. ")")
local creatorPanel = findLabel("CREATE YOUR FIGHTER").Parent
local previewDrawn = false
for _, d in ipairs(creatorPanel:GetDescendants()) do
	if d.ClassName == "Frame" and #d:GetChildren() > 20 then
		previewDrawn = true
	end
end
check(previewDrawn, "creator preview sprite drawn")
for _ = 1, 3 do
	check(click("^>$", creatorPanel) and click("^<$", creatorPanel), "creator arrows")
end
check(click("RANDOMISE"), "randomise button works")
E.__STEP(1)
local m0 = #E.__shared.LOG
check(click("SPIN RACE"), "spin race from the creator")
E.__STEP(7) -- an Epic+ reveal takes about 5 seconds
check(sent(m0, "SpinRace"), "spin request sent")
errors("creator")
local m1 = #E.__shared.LOG
check(click("BEGIN YOUR JOURNEY"), "begin button")
E.__STEP(1)
check(sent(m1, "Create"), "create request sent")
check(prof().Created == true and prof().Name == "Kai Storm", "fighter created with the typed name")
check(findLabel("CREATE YOUR FIGHTER") == nil, "creator closes after creation")

-- 3. intro story
check(findLabel("The Rift") ~= nil, "intro story starts")
click("NEXT")
E.__STEP(0.1)
click("NEXT")
E.__STEP(0.1)
check(findButton("LET'S GO") ~= nil, "last intro page")
check(findLabel(Config.WorldById(Config.StartWorld).Name, true) ~= nil, "intro names the starting world")
click("LET'S GO")
E.__STEP(0.3)
check(prof().SeenIntro == true, "intro marked as seen on the server")
local hud = gui:FindFirstChild("HUD")
check(hud and hud.Visible, "HUD visible after intro")
check(findLabel("WELCOME TO THE MULTIVERSE") ~= nil, "welcome banner after the intro")
errors("intro")

-- 4. sprites render
local worldGui = pg:FindFirstChild("AMRPG_World")
local drawn = 0
for _, bb in ipairs(worldGui:GetChildren()) do
	if bb.Name == "Sprite" then
		local holder = bb:FindFirstChildOfClass("Frame")
		if holder and #holder:GetChildren() > 10 then
			drawn += 1
		end
	end
end
check(drawn >= 3, "sprites drawn for player, NPCs and dummies (" .. drawn .. ")")
local proxies = E.workspace:FindFirstChild("AMRPG_Proxies")
check(proxies and #proxies:GetChildren() >= 2, "smoothing proxies made for other fighters")
local myBB
for _, bb in ipairs(worldGui:GetChildren()) do
	if bb.Name == "Sprite" and bb.Adornee == plr.Character.HumanoidRootPart then
		myBB = bb
	end
end
check(myBB ~= nil and math.abs(myBB.Size.Y.Scale - 6.5) < 0.01, "player sprite is 5 x 6.5 studs")

-- 5. controls reach the server
local m2 = #E.__shared.LOG
tap("Z")
E.__STEP(0.4)
tap("X")
E.__STEP(0.6)
tap("One")
E.__STEP(0.6)
key("D")
E.__STEP(0.5)
key("D", false)
check(sent(m2, "Light") and sent(m2, "Heavy"), "attacks sent to the server")
local camX = cam.CFrame.Position.X
local x0, x1 = Config.WorldBounds(Config.StartWorld)
check(camX >= x0 and camX <= x1, "camera stays inside the world (" .. camX .. " in " .. x0 .. ".." .. x1 .. ")")
errors("controls")

-- 6. level up popup + menu with stat preview
Debug:Invoke("GiveXP", plr, 3000)
E.__STEP(0.3)
check(findLabel("^LEVEL %d+!$") ~= nil, "level-up popup shows")
tap("M")
E.__STEP(0.2)
check(findButton("^STATS$") ~= nil, "menu opens with M")
local plus = findButton("^%+1$")
check(plus ~= nil, "stat + buttons")
plus.MouseEnter:Fire()
E.__STEP(0.05)
check(findLabel(" > ") ~= nil, "hovering + shows a before > after preview")
local strBefore = prof().Invested.STR
plus.Activated:Fire()
E.__STEP(0.3)
check(prof().Invested.STR == strBefore + 1, "+1 spends a point on STR")
check(findLabel("POWER LEVEL =") ~= nil, "power level is explained")
local m3 = #E.__shared.LOG
click("RESET SPENT POINTS")
E.__STEP(0.1)
check(findButton("CONFIRM") ~= nil, "respec asks for confirmation")
click("CONFIRM")
E.__STEP(0.3)
check(sent(m3, "Respec") and prof().Invested.STR == 0, "respec refunds spent points")
for _, tab in ipairs({ "TECHNIQUES", "RACE", "QUESTS", "STATS" }) do
	check(click("^" .. tab .. "$"), "menu tab " .. tab)
	E.__STEP(0.1)
end
click("^RACE$")
E.__STEP(0.1)
check(findLabel("HIDDEN POTENTIAL") ~= nil, "race tab lists awakenings")
tap("Escape")
E.__STEP(0.1)
check(findButton("^STATS$") == nil, "Escape closes the menu")
errors("menu")

-- 6b. the big race reveal for the rarest race
local rarest, order = nil, 0
for id, r in pairs(Config.Races) do
	if Config.Rarities[r.Rarity].Order > order then
		rarest, order = id, Config.Rarities[r.Rarity].Order
	end
end
RS.Remotes.Net:FireClient(plr, "RaceResult", rarest)
E.__STEP(3)
check(findLabel("!! " .. string.upper(Config.Races[rarest].Rarity) .. " !!", true) ~= nil, "Epic+ race gets the big reveal (" .. rarest .. ")")
E.__STEP(3)
tap("M")
E.__STEP(0.1)
check(findButton("^STATS$") ~= nil, "controls come back after the reveal")
tap("M")
E.__STEP(0.1)

-- 7. training: every station, plus cancel (stations are in the hub)
RS.Remotes.Net.OnServerEvent:Fire(plr, "Travel", "Nexus")
E.__STEP(1)
local hx0, hx1 = Config.WorldBounds("Nexus")
local hcx = cam.CFrame.Position.X
check(hcx >= hx0 and hcx <= hx1, "camera follows into the hub (" .. math.floor(hcx) .. ")")
local hub = E.workspace.Worlds.Nexus
local function station(stat)
	hub:FindFirstChild("Station_" .. stat):FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(plr)
	E.__STEP(0.1)
end
local presses = {
	STR = { "Z" }, SPD = { "Left", "Right", "Up", "Down" }, ENG = { "Q" }, DEF = { "C" },
}
for _, stat in ipairs({ "STR", "SPD", "ENG", "DEF" }) do
	local m = #E.__shared.LOG
	station(stat)
	check(findLabel(string.upper(Config.Training.Stations[stat].Name)) ~= nil, stat .. " minigame opens")
	-- mash plausible keys until results show
	local t = 0
	while t < 70 and not findButton("^DONE$") do
		local ks = presses[stat]
		tap(ks[math.random(1, #ks)])
		E.__STEP(0.15 + math.random() * 0.25)
		t += 0.4
	end
	E.__STEP(0.5)
	check(sent(m, "TrainEnd"), stat .. " minigame finished and sent a score")
	check(findLabel("training points") ~= nil, stat .. " result shown")
	click("^DONE$")
	E.__STEP(0.1)
end
local sess = prof().TrainSessions
check(sess.STR >= 1 and sess.SPD >= 1 and sess.ENG >= 1 and sess.DEF >= 1, "the server counted a session at every station")
-- promotion + permanent stat message (sent by hand: earning one by mashing is random)
station("STR")
local tt = 0
while tt < 60 and not findButton("^DONE$") do
	tap("Z")
	E.__STEP(0.3)
	tt += 0.35
end
RS.Remotes.Net:FireClient(plr, "TrainResult", "STR", 10, 1, "Yellow Belt", "Tired: x0.5 gains today")
E.__STEP(0.1)
check(findLabel("PROMOTED: Yellow Belt", true) ~= nil and findLabel("(permanent)", true) ~= nil, "promotion and stat gain shown")
click("^DONE$")
E.__STEP(0.1)
local mq = #E.__shared.LOG
station("SPD")
E.__STEP(0.5)
check(click("^QUIT$"), "training has a QUIT button")
E.__STEP(0.1)
check(sent(mq, "TrainCancel") and findLabel("SPRINT TRACK") == nil, "QUIT cancels training")
local mc = #E.__shared.LOG
station("STR")
tap("Escape")
E.__STEP(0.2)
check(sent(mc, "TrainCancel") and findLabel("IRON PUNCHING BAG") == nil, "Escape cancels training")
errors("training")

-- 8. stylist restyle
local stylist
for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
	if m:GetAttribute("Name") == "Stylist Mirai" then
		stylist = m.HumanoidRootPart:FindFirstChildOfClass("ProximityPrompt")
	end
end
local hairBefore = prof().Look.Hair
stylist.Triggered:Fire(plr)
E.__STEP(0.2)
check(findLabel("STYLIST MIRAI") ~= nil, "stylist screen opens")
check(findButton("SPIN RACE") == nil, "no race spin in the stylist")
local stylePanel = findLabel("STYLIST MIRAI").Parent
check(click("^>$", stylePanel), "next hair style") -- first row is Hair Style
click("SAVE LOOK", stylePanel)
E.__STEP(0.3)
check(prof().Look.Hair ~= hairBefore, "new hair saved")
errors("stylist")

-- 9. NPC dialog
local guide
for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
	if m:GetAttribute("Name") == "Professor Lumen" then
		guide = m.HumanoidRootPart:FindFirstChildOfClass("ProximityPrompt")
	end
end
guide.Triggered:Fire(plr)
E.__STEP(0.2)
check(findLabel("Professor Lumen") ~= nil, "guide dialog opens")
click("CLOSE")
E.__STEP(0.1)

-- 10. every FX + event the server can send, with realistic data
local Net = RS.Remotes.Net
local char = plr.Character
local pos = char.HumanoidRootPart.Position
local fxs = {
	{ "Hit", { Pos = pos, Dmg = 12, Crit = true, Big = true, From = plr.UserId } },
	{ "Text", { Pos = pos, Text = "MISS", Color = E.Color3.new(1, 1, 1) } },
	{ "Parry", { Pos = pos } }, { "Block", { Pos = pos } },
	{ "Proj", { Id = 99, X = pos.X, Y = pos.Y, Dir = 1, Speed = 60, Range = 40, Size = 1, Color = E.Color3.new(1, 0, 0) } },
	{ "ProjReflect", { Id = 99, X = pos.X + 5, Dir = -1 } }, { "ProjEnd", { Id = 99 } },
	{ "Beam", { From = pos, Dir = 1, Length = 30, Width = 2, Time = 0.3, Color = E.Color3.new(0, 1, 1), Ultimate = true } },
	{ "Nova", { Pos = pos, Radius = 8, Color = E.Color3.new(1, 1, 0) } },
	{ "Rush", { From = pos, To = pos + E.Vector3.new(10, 0, 0), Color = E.Color3.new(1, 1, 1), Vanish = true } },
	{ "Barrier", { Model = char, Time = 0.5, Color = E.Color3.new(0, 0, 1) } },
	{ "Transform", { Model = char, Name = "Test Form", Color = E.Color3.new(1, 1, 0) } },
	{ "LevelUp", { Model = char } },
	{ "Warn", { Owner = char, Kind = "Beam", Length = 20, Dir = 1, Time = 0.5 } },
	{ "Warn", { Owner = char, Kind = "Ground", Length = 20, Time = 0.5 } },
	{ "Warn", { Owner = char, Kind = "Nova", Radius = 6, Time = 0.5 } },
	{ "Shake", { Pos = pos, Power = 1 } },
	{ "Ultimate", { Model = char, Name = "Big Move", Color = E.Color3.new(1, 0, 1) } },
	{ "KO", { Pos = pos, Boss = true } },
}
for _, f in ipairs(fxs) do
	Net:FireClient(plr, "FX", f[1], f[2])
end
Net:FireClient(plr, "Awaken", "Test Awakening", "+5% damage", 25)
Net:FireClient(plr, "Notify", "hello", E.Color3.new(1, 1, 1))
Net:FireClient(plr, "Combo", 12)
Net:FireClient(plr, "Cooldown", "KiBlast", 2)
Net:FireClient(plr, "Unlock", "KiBlast", "Test")
Net:FireClient(plr, "Reward", { XP = 10, Gold = 2, Bonus = 0.1, Quest = true })
Net:FireClient(plr, "NoEnergy")
Net:FireClient(plr, "Knock", E.Vector3.new(20, 10, 0), 0.3)
Net:FireClient(plr, "TrainResult", "STR", 3, 0, false, nil) -- arrives with no session open
Net:FireClient(plr, "Bogus", 1, 2, 3) -- unknown message ignored
E.__STEP(2)
check(findLabel("POT 25") ~= nil, "awakening message shown")
errors("fx")

-- 11. travel to a field: enemies get proxies, camera clamps, clouds drift
local m4 = #E.__shared.LOG
Net.OnServerEvent:Fire(plr, "Travel", "Dragonfist")
E.__STEP(3)
local fx0, fx1 = Config.WorldBounds("Dragonfist")
local cx = cam.CFrame.Position.X
check(cx >= fx0 and cx <= fx1, "camera inside Dragonfist after travel")
local enemyProxies = 0
for _, p in ipairs(proxies:GetChildren()) do
	if p.Position.X > fx0 and p.Position.X < fx1 then
		enemyProxies += 1
	end
end
check(enemyProxies > 0, "enemies in the field are drawn on smoothed proxies (" .. enemyProxies .. ")")
-- fight a little with abilities and the ultimate key
for _ = 1, 20 do
	tap("Z")
	E.__STEP(0.2)
end
tap("R")
tap("T")
key("Q")
E.__STEP(1)
key("Q", false)
key("C")
E.__STEP(0.5)
key("C", false)
E.__STEP(1)
check(#E.__shared.LOG > m4, "fighting in the field")
errors("field")

-- 12. KO handling + respawn keeps the client alive
Net:FireClient(plr, "KO", 1)
E.__STEP(0.2)
check(findLabel("K.O.") ~= nil, "K.O. label shows")
E.__STEP(1.5)
E.__shared.spawnCharacter(plr)
E.__STEP(2)
local stillDrawing = false
for _, bb in ipairs(worldGui:GetChildren()) do
	if bb.Name == "Sprite" and bb.Adornee == plr.Character.HumanoidRootPart then
		stillDrawing = true
	end
end
check(stillDrawing, "new character gets a sprite after respawn")
errors("respawn")

CLIENT_FAILS = FAILS
print(FAILS == 0 and "CLIENT CHECKS PASSED" or (FAILS .. " CLIENT CHECK(S) FAILED"))
