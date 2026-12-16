--!nocheck
-- Client smoke test: boots the server AND the client in one mock world (remotes are wired
-- straight through), then plays the first session like a new player would:
-- main menu -> creator -> first bloodline roll -> menu tour -> every nav screen and its buttons ->
-- world (HUD, battle basics checklist, combat, training, dialog, stylist, FX) -> respawn.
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
local Content = env.require(RS.Content)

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
env.script.Parent = E.__service("ServerScriptService")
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


-- client: the whole StarterPlayerScripts tree (Main + Core / UI / World modules) in PlayerScripts
MOUNT_TREE(E, modules, ps, TREE_CLIENT)
env.script = E.__inst("LocalScript")
env.script.Name = "Main"
env.script.Parent = ps
local client = assert(loadstring(SRC_CLIENT, "Main"))
setfenv(client, setmetatable({ script = env.script }, { __index = env, __newindex = env }))
local co = coroutine.create(client)
local ok, err = coroutine.resume(co)
check(ok, "client script loads" .. (ok and "" or (": " .. tostring(err))))
E.__STEP(1)
errors("boot")

local appGui = pg:FindFirstChild("AMRPG_App")
local overlay = pg:FindFirstChild("AMRPG_Overlay")
local hudGui = pg:FindFirstChild("AMRPG")
check(appGui ~= nil and overlay ~= nil and hudGui ~= nil, "menu, overlay and HUD layers created")
local Debug = E.__service("ServerStorage"):FindFirstChild("AMRPG_Debug")
local function prof()
	return Debug:Invoke("Profile", plr)
end

-- helpers: find visible things by Name (buttons are named Btn_<id>) or by label text
local function visible(o)
	while o and o ~= pg do
		if o:IsA("ScreenGui") then
			return o.Enabled ~= false
		end
		if o:IsA("GuiObject") and not o.Visible then
			return false
		end
		o = o.Parent
	end
	return false
end
local function find(name, root)
	for _, d in ipairs((root or pg):GetDescendants()) do
		if d.Name == name and visible(d) then
			return d
		end
	end
	return nil
end
local function click(name, root)
	local b = find(name, root)
	if b then
		b.Activated:Fire()
		E.__STEP(0.05)
	end
	return b ~= nil
end
local function findLabel(pattern, plain, root)
	for _, d in ipairs((root or pg):GetDescendants()) do
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") and type(d.Text) == "string" and d.Text:find(pattern, 1, plain) and visible(d) then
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
-- press a button (Btn_<text>) inside the open popup
local function clickModal(name)
	for _, d in ipairs(pg:GetDescendants()) do
		if d.Name:sub(1, 6) == "Modal_" and visible(d) and click(name, d) then
			return true
		end
	end
	return false
end
local function screenShown(name)
	local s = appGui:FindFirstChild("Screen_" .. name, true)
	return s ~= nil and visible(s)
end

-- 1. main menu
check(screenShown("MainMenu"), "main menu shows first")
check(find("NavBar") == nil, "no nav bar on the main menu")
check(findLabel("CREATE FIGHTER", true) ~= nil, "play button says Create fighter for a new player")
check(click("Btn_Controls"), "controls button")
check(findLabel("HOLD", true) ~= nil, "controls list shows the hold keys")
click("Btn_Close")
E.__STEP(0.3)
check(click("Btn_Play"), "play button")
E.__STEP(0.6)
errors("main menu")

-- 2. character creator
check(screenShown("Creator"), "creator opens for a new player")
local cats = 0
for _, c in ipairs(Config.CreatorCategories) do
	if find("Cat_" .. c.Name) then
		cats += 1
	end
end
check(cats == #Config.CreatorCategories, "every creator category has a button (" .. cats .. "/" .. #Config.CreatorCategories .. ")")
check(click("Cat_Name"), "name category")
local nameBox = find("NameInput")
check(nameBox ~= nil, "name box visible")
nameBox.Text = "a"
E.__STEP(0.2)
check(findLabel("AT LEAST", true) ~= nil, "short name flagged instantly")
nameBox.Text = "Kai<3"
E.__STEP(0.2)
check(findLabel("ONLY LETTERS", true) ~= nil, "bad characters flagged instantly")
nameBox.Text = "Kai Storm"
E.__STEP(1.5)
check(findLabel("NAME AVAILABLE", true) ~= nil, "server name check says available")
-- every visual category shows options with previews; pick one in each
local picked = 0
for _, c in ipairs(Config.CreatorCategories) do
	if c.Fields then
		click("Cat_" .. c.Name)
		E.__STEP(0.05)
		if click("Opt_" .. c.Fields[1] .. "_2") then
			picked += 1
		end
	end
end
check(picked >= #Config.CreatorCategories - 2, "options picked in every look category (" .. picked .. ")")
check(click("Btn_Randomise") and click("Btn_Reset"), "randomise and reset")
click("Cat_Name")
E.__STEP(0.05)
check(find("NameInput") and find("NameInput").Text == "Kai Storm", "reset keeps the typed name")
E.__STEP(1)
local m1 = #E.__shared.LOG
check(click("Btn_Confirm"), "confirm button")
E.__STEP(1)
check(sent(m1, "Create"), "create request sent")
check(prof().Created == true and prof().Name == "Kai Storm", "fighter created with the typed name")
errors("creator")

-- 3. first bloodline roll
check(screenShown("Races"), "races screen opens for the first roll")
local spins = prof().RaceSpins
check(spins > 0, "starting rolls granted (" .. spins .. ")")
local m2 = #E.__shared.LOG
check(click("Btn_Roll"), "roll button")
E.__STEP(0.3)
if clickModal("Btn_Roll") then -- rolling away an Epic+ race asks first
	E.__STEP(0.3)
end
check(sent(m2, "SpinRace"), "roll request sent")
E.__STEP(8) -- the roll reveal runs about 5 seconds
check(find("Btn_Continue") ~= nil, "reveal card with continue")
click("Btn_Continue")
E.__STEP(0.5)
check(prof().RaceSpins == spins - 1, "one roll spent")
check(click("Btn_Odds"), "odds button")
check(findLabel("MYTHICAL", true) ~= nil, "odds list every rarity")
click("Btn_Close")
E.__STEP(0.3)
check(click("Btn_KeepContinue"), "keep race and continue")
E.__STEP(0.8)
errors("first roll")

-- 4. menu tour (TIP i / N with an arrow on the highlighted element)
check(screenShown("Home"), "home after the first roll")
check(find("TipBox") ~= nil, "tour tip box shows")
check(findLabel("TIP 1 / " .. #Content.MenuTour, true) ~= nil, "tip counter")
click("Btn_TipNext")
E.__STEP(0.3)
check(findLabel("TIP 2 /", true) ~= nil and find("Arrow") ~= nil, "second tip points at something")
click("Btn_SkipTips")
E.__STEP(0.5)
check(find("TipBox") == nil, "skip tips closes the tour")
check(prof().SeenIntro == true, "tour marked as seen on the server")
errors("tour")

-- 5. every nav section opens a real screen
local sections = { "HOME", "CHARACTER", "INVENTORY", "ABILITIES", "RACES", "MULTIPLAYER", "RAIDS", "PVP", "STORY", "SETTINGS" }
local screensOf = { HOME = "Home", CHARACTER = "Character", INVENTORY = "Inventory", ABILITIES = "Abilities", RACES = "Races", MULTIPLAYER = "Multiplayer", RAIDS = "Raids", PVP = "PvP", STORY = "Story", SETTINGS = "Settings" }
do -- the top bar holds exactly these ten tabs, in this order
	local got = {}
	local tabs = find("NavBar") and find("Tabs", find("NavBar"))
	for _, b in ipairs(tabs and tabs:GetChildren() or {}) do
		if b.Name:sub(1, 4) == "Nav_" then
			got[b.LayoutOrder] = b.Name:sub(5)
		end
	end
	check(table.concat(got, "|") == table.concat(sections, "|"), "nav bar sections: " .. table.concat(got, "|"))
end
for _, s in ipairs(sections) do
	check(click("Nav_" .. s), "nav " .. s)
	E.__STEP(0.5)
	check(screenShown(screensOf[s]), s .. " screen shows")
	local sel = find("Selector")
	check(sel ~= nil and sel.Visible, s .. ": nav selector shows")
end
click("Nav_STORY")
E.__STEP(0.5)
check(find("StoryStatus") ~= nil and find("StoryStatus").Text:find("NOT AVAILABLE", 1, true) ~= nil, "story says plainly it is not out yet")
check(click("Btn_Shop"), "wallet opens the shop")
E.__STEP(0.5)
check(screenShown("Shop"), "shop screen shows")
check(find("Selector") == nil, "no tab selected on the shop")
errors("nav")

-- 6. home: daily reward + activity buttons
click("Nav_HOME")
E.__STEP(0.4)
local goldBefore = prof().Gold
check(click("Btn_ClaimDaily"), "claim daily reward")
E.__STEP(0.5)
check(prof().Gold > goldBefore, "daily reward paid")
check(findLabel("DAY 1", true) ~= nil or find("Btn_Reward_OK") ~= nil or findLabel("REWARD", true) ~= nil, "reward popup shows")
for _ = 1, 3 do -- close whatever popups are open
	for _, d in ipairs(pg:GetDescendants()) do
		if d.Name:sub(1, 6) == "Modal_" and visible(d) then
			local b = find("Buttons", d)
			local first = b and b:FindFirstChildWhichIsA("TextButton")
			if first then
				first.Activated:Fire()
			end
		end
	end
	E.__STEP(0.3)
end
E.__STEP(0.3)
for _, a in ipairs({ "Btn_Multiplayer", "Btn_Raids", "Btn_PvP" }) do
	click("Nav_HOME")
	E.__STEP(0.3)
	check(click(a), "home activity " .. a)
	E.__STEP(0.4)
end
check(screenShown("PvP"), "PvP activity opens the PvP screen")
errors("home")

-- tools/ui_preview.py renders the real Home tree: run with UI_DUMP = true at the top of all.luau
if UI_DUMP then
	click("Nav_HOME")
	E.__STEP(1)
	local function q(v)
		return '"' .. tostring(v):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
	end
	local function enc(v)
		local t = type(v)
		if t == "number" or t == "boolean" then
			return tostring(v)
		elseif t == "table" and v.X and type(v.X) == "table" and v.X.Scale ~= nil then
			return string.format("[%s,%s,%s,%s]", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
		elseif t == "table" and v.R ~= nil then
			return string.format("[%d,%d,%d]", math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5))
		elseif t == "table" and v.Scale ~= nil and v.Offset ~= nil then
			return string.format("[%s,%s]", v.Scale, v.Offset)
		elseif t == "table" and type(v.X) == "number" then
			return string.format("[%s,%s]", v.X, v.Y)
		elseif t == "table" and v.Family then
			return q(v.Family)
		end
		return q(v)
	end
	local KEYS = { "Position", "Size", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "ZIndex", "LayoutOrder", "Text", "TextColor3", "TextSize", "TextXAlignment", "TextYAlignment", "TextScaled", "TextWrapped", "TextTransparency", "FontFace", "Image", "ImageRectOffset", "ImageRectSize", "ImageColor3", "ImageTransparency", "ScaleType", "GroupTransparency", "Color", "Thickness", "Transparency", "FillDirection", "Padding", "HorizontalAlignment", "VerticalAlignment", "SortOrder", "Scale", "AspectRatio", "MaxTextSize", "ClipsDescendants", "PaddingLeft", "PaddingTop", "PaddingRight", "PaddingBottom" }
	local out = {}
	local function walk(o)
		local p = rawget(o, "__props") or {}
		if p.Visible == false or (o.ClassName == "ScreenGui" and p.Enabled == false) then
			return
		end
		local parts = { '"c":' .. q(o.ClassName), '"n":' .. q(o.Name) }
		for _, k in ipairs(KEYS) do
			local v = p[k]
			if v ~= nil then
				table.insert(parts, q(k) .. ":" .. enc(v))
			end
		end
		local kids = {}
		for _, ch in ipairs(o:GetChildren()) do
			local r = walk(ch)
			if r then
				table.insert(kids, r)
			end
		end
		table.insert(parts, '"k":[' .. table.concat(kids, ",") .. "]")
		return "{" .. table.concat(parts, ",") .. "}"
	end
	print("UIDUMP_BEGIN")
	print(walk(pg:FindFirstChild("AMRPG_App")))
	print("UIDUMP_END")
end

-- 7. character: spend a point, respec
Debug:Invoke("GivePoints", plr, 5)
E.__STEP(0.2)
click("Nav_CHARACTER")
E.__STEP(0.4)
local strBefore = prof().Invested.STR
check(click("Btn_Add1_STR"), "+1 STR button")
E.__STEP(0.3)
check(prof().Invested.STR == strBefore + 1, "+1 spends a point on STR")
check(click("Btn_Respec"), "respec button")
E.__STEP(0.2)
check(clickModal("Btn_Reset"), "respec asks for confirmation")
E.__STEP(0.3)
check(prof().Invested.STR == 0, "respec refunds spent points")
errors("character")

-- 8. inventory: equip the starter weapon, use an elixir
click("Nav_INVENTORY")
E.__STEP(0.4)
local weaponKey
for k, it in pairs(prof().Inventory) do
	if Content.Items[it.Id].Category == "Weapons" then
		weaponKey = it.Id
	end
end
check(weaponKey ~= nil and click("Tab_Weapons") and click("Item_" .. weaponKey), "select a weapon")
check(click("Btn_Equip"), "equip button")
E.__STEP(0.3)
check(prof().Gear.Weapon ~= nil, "weapon equipped")
check(click("Btn_Unequip"), "unequip button")
E.__STEP(0.3)
check(prof().Gear.Weapon == nil, "weapon unequipped")
Debug:Invoke("GiveItem", plr, "Scroll_GlacierBloom", 1)
E.__STEP(0.1)
click("Tab_All")
click("Tab_Consumables")
E.__STEP(0.2)
check(click("Item_Scroll_GlacierBloom"), "scroll shows in the bag")
check(findLabel("LEARN ABILITY", true) ~= nil and click("Btn_Use"), "scroll offers learn ability")
E.__STEP(0.4)
check(prof().Abilities.GlacierBloom ~= nil, "scroll teaches the ability from the menu")
errors("inventory")

-- 9. abilities: equip into a slot
click("Nav_ABILITIES")
E.__STEP(0.4)
local abId
for id in pairs(prof().Abilities or {}) do
	abId = abId or id
end
check(abId ~= nil and click("Ability_" .. abId), "select an ability")
check(find("Btn_EquipAbility") ~= nil or find("Btn_Remove") ~= nil, "selected ability offers equip or remove")
if find("Btn_Remove") then
	local mr = #E.__shared.LOG
	click("Btn_Remove")
	E.__STEP(0.3)
	check(sent(mr, "Unequip") or sent(mr, "Equip"), "remove reaches the server")
	click("Ability_" .. abId)
end
if click("Btn_EquipAbility") then
	E.__STEP(0.3)
	local found = false
	for _, id in pairs(prof().Equipped) do
		found = found or id == abId
	end
	check(found or prof().Ultimate == abId, "ability equipped into a slot")
end
errors("abilities")

-- 10. multiplayer: create + leave a party
click("Nav_MULTIPLAYER")
E.__STEP(0.4)
check(click("Btn_CreateParty"), "create party")
E.__STEP(0.4)
check(find("Btn_LeaveParty") ~= nil, "party shows leave button")
check(click("Btn_LeaveParty"), "leave party")
E.__STEP(0.4)
check(find("Btn_CreateParty") ~= nil, "back to no party")
check(click("Btn_JoinFriend") and findLabel("NONE OF YOUR ROBLOX FRIENDS", true) ~= nil, "friends online popup (empty in tests)")
clickModal("Btn_Close")
E.__STEP(0.3)
errors("multiplayer")

-- 11. settings: toggles reach the server, replay tutorial
click("Nav_SETTINGS")
E.__STEP(0.4)
check(click("Btn_Toggle_Shake"), "shake toggle")
E.__STEP(0.3)
check(prof().Settings.Shake == false, "setting saved on the server")
click("Btn_Toggle_Shake")
check(click("Btn_Scale_Large"), "ui scale buttons")
E.__STEP(0.3)
check(prof().Settings.UIScale == 3, "ui scale saved")
click("Btn_Scale_Auto")
check(click("Btn_Music_Down"), "music slider")
E.__STEP(0.3)
check(click("Btn_ReplayTutorial"), "replay tutorial")
E.__STEP(0.5)
check(find("TipBox") ~= nil, "tour replays")
click("Btn_SkipTips")
E.__STEP(0.3)
errors("settings")

-- 12. back to the world: HUD + battle basics checklist
check(click("Btn_Play"), "nav play button enters the world")
E.__STEP(0.5)
check(not screenShown("Home") and find("HUD") ~= nil, "HUD visible in the world")
check(find("BattleBasics") ~= nil, "battle basics checklist shows")
local m5 = #E.__shared.LOG
key("D")
E.__STEP(0.3)
key("D", false)
tap("Space")
E.__STEP(0.3)
tap("Z")
E.__STEP(0.4)
tap("X")
E.__STEP(0.5)
tap("LeftShift")
E.__STEP(0.5)
key("C")
E.__STEP(0.3)
key("C", false)
key("V")
E.__STEP(0.4)
key("V", false)
tap("One")
E.__STEP(0.6)
check(sent(m5, "Light") and sent(m5, "Heavy") and sent(m5, "Dash") and sent(m5, "Block") and sent(m5, "Charge") and sent(m5, "Ability"), "every basic action reaches the server")
E.__STEP(0.5)
check(sent(m5, "TutorialDone") and prof().Tutorial.Rewarded == true, "checklist done pays the tutorial reward")
check(findLabel("READY", true) ~= nil, "you're ready popup")
for _ = 1, 3 do -- close whatever popups are open
	for _, d in ipairs(pg:GetDescendants()) do
		if d.Name:sub(1, 6) == "Modal_" and visible(d) then
			local b = find("Buttons", d)
			local first = b and b:FindFirstChildWhichIsA("TextButton")
			if first then
				first.Activated:Fire()
			end
		end
	end
	E.__STEP(0.3)
end
E.__STEP(0.3)
local camX = cam.CFrame.Position.X
local x0, x1 = Config.WorldBounds(prof().World)
check(camX >= x0 and camX <= x1, "camera stays inside the world (" .. math.floor(camX) .. ")")
errors("world")

-- 13. M opens / closes the menu; the HUD hides while it is open
tap("M")
E.__STEP(0.5)
check(screenShown("Home") and find("HUD") == nil, "M opens the menu over the world")
tap("M")
E.__STEP(0.5)
check(find("HUD") ~= nil, "M closes it again")
check(click("Rail_Character"), "HUD quick rail opens a screen")
E.__STEP(0.5)
check(screenShown("Character"), "quick rail goes to Character")
click("Btn_Play")
E.__STEP(0.5)
errors("menu toggle")

-- 14. sprites render
local worldGui = pg:FindFirstChild("AMRPG_World")
local drawn = 0
for _, bb in ipairs(worldGui:GetChildren()) do
	if bb.Name == "Sprite" then
		local holder = bb:FindFirstChildOfClass("Frame")
		local sheetArt = holder and holder:FindFirstChild("FighterRoot")
		if holder and (#holder:GetChildren() > 10 or (sheetArt and sheetArt.Visible)) then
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

-- 14b. layered hi-res art: every look resolves to real layers and draws image layers once atlas ids exist
local okArt, errArt = pcall(function()
local Color3 = env.Color3
do
	local CharArt = env.require(RS.CharArt)
	local Sprites = env.require(RS.Sprites)
	check(CharArt.Ready() == false, "character art waits for uploaded atlas ids")
	local missing = 0
	for _, h in ipairs(Config.HairStyles) do
		for ci, c in ipairs(Config.Clothing) do
			local acc = Config.Accessories[(ci % #Config.Accessories) + 1]
			local wpn = Config.Weapons[(ci % #Config.Weapons) + 1]
			for race in pairs(Config.Races) do
				local keys = CharArt.Layers({ Hair = h, Clothing = c, Accessory = acc, Weapon = wpn, Race = race, EyeShape = ci % 4 + 1, Face = Config.Faces[ci] }, Color3.new(1, 1, 1))
				local need = { Skin = false, Legs = false, ["Top." .. c] = false, ArmFront = false }
				for _, k in ipairs(keys) do
					if need[k] ~= nil then
						need[k] = true
					end
					if not CharArt.Map.Layers[k] then
						missing += 1
					end
				end
				for _, v in pairs(need) do
					if not v then
						missing += 1
					end
				end
			end
		end
	end
	check(missing == 0, "every look maps to art layers (" .. missing .. " missing)")
	local saved = Config.CharacterArt.Atlases
	Config.CharacterArt.Atlases = { 11, 12 }
	local holder = E.__inst("Frame")
	local look = Config.DefaultAppearance
	local opts = Sprites.Options(Config, look, "Demonborn")
	CharArt.Paint(holder, Sprites.Colors(Config, look), opts, "punch1", true, { Aura = Color3.new(1, 0, 0), Tint = Color3.new(1, 1, 1), TintAmount = 0.75 })
	local layers, flipped = 0, 0
	local root = holder:FindFirstChild("ArtRoot")
	check(root ~= nil, "art layers live in an aspect-locked ArtRoot")
	for _, c in ipairs(root:GetChildren()) do
		if c.ClassName == "ImageLabel" and c.Visible then
			layers += 1
			if c.ImageRectSize.X < 0 then
				flipped += 1
			end
		end
	end
	check(layers >= 10 and flipped == layers, "layered art draws mirrored image layers (" .. layers .. ")")
	CharArt.Paint(holder, Sprites.Colors(Config, look), Sprites.Options(Config, look, "Human"), "idle1", false)
	local visible, total = 0, 0
	for _, c in ipairs(root:GetChildren()) do
		if c.ClassName == "ImageLabel" then
			total += 1
			if c.Visible then
				visible += 1
			end
		end
	end
	check(visible < layers and total == layers, "art layers are pooled and reused")
	Config.CharacterArt.Atlases = saved
end
end)
check(okArt, "art block ran: " .. tostring(errArt))

-- 14c. animated fighter sheets: the player and every enemy have frames for every game action, frames stay on their sheet
local okFt, errFt = pcall(function()
	local FighterArt = env.require(RS.FighterArt)
	local Sheet = FighterArt.Sheet
	local Sprites = env.require(RS.Sprites)
	local savedIds = Config.FighterArt.Sheets
	check(#savedIds == Sheet.Sheets and FighterArt.Ready("Fighter01") and FighterArt.Ready("RiftTyrant"), "every fighter sheet has an uploaded id")
	Config.FighterArt.Sheets = { 0, 0, 0, 0 }
	check(FighterArt.Ready() == false, "fighter sheets wait for uploaded sheet ids")
	local missing = {}
	for id in pairs(Config.Enemies) do
		if not Sheet.Characters[id] then
			table.insert(missing, id)
		end
	end
	check(#missing == 0, "every enemy has an animated design (missing: " .. table.concat(missing, ", ") .. ")")
	local noAnim = {}
	for char, chd in pairs(Sheet.Characters) do
		for name in pairs(chd.Npc and {} or Sprites.Anims) do
			if not FighterArt.Has(char, name) then
				table.insert(noAnim, char .. "." .. name)
			end
		end
	end
	check(#noAnim == 0, "every character covers every game animation (missing: " .. table.concat(noAnim, ", ") .. ")")
	check(#Sheet.Characters.Fighter01.Anims.walk.Frames >= 6, "player walk cycle has smooth in-betweens")
	local cap = Sheet.Cols * math.floor(1024 / Sheet.FrameH)
	local bad = 0
	for _, ch in pairs(Sheet.Characters) do
		if ch.Start + 2 * ch.Count > cap or ch.Sheet < 1 or ch.Sheet > Sheet.Sheets then
			bad += 1
		end
		for _, a in pairs(ch.Anims) do
			for _, f in ipairs(a.Frames) do
				if f < 1 or f > ch.Count then
					bad += 1
				end
			end
		end
	end
	check(bad == 0 and #savedIds == Sheet.Sheets, "every frame sits inside its sheet, one id slot per sheet")
	local hv = Sheet.Characters.Fighter01.Anims.heavy.Frames
	check(FighterArt.Frame("Fighter01", "heavy", 99) == hv[#hv], "one-shot animations hold their last frame")
	check(FighterArt.Frame("Thug", "light3", 0) == Sheet.Characters.Thug.Anims.light1.Frames[1], "enemies map extra actions onto their compact set")
	Config.FighterArt.Sheets[2] = 222
	check(FighterArt.Ready("Thug") and not FighterArt.Ready("Fighter01"), "each sheet turns on by itself")
	local holder = E.__inst("Frame")
	local ch = Sheet.Characters.Thug
	FighterArt.Draw(holder, "Thug", 3, true, { Tint = env.Color3.new(1, 0, 0), TintAmount = 0.5 })
	local img = holder:FindFirstChild("FighterRoot") and holder.FighterRoot:FindFirstChild("Frame")
	local i = ch.Start + 2 + ch.Count
	check(img ~= nil and img.Image == "rbxassetid://222", "enemy frame draws from its sheet")
	check(img and img.ImageRectOffset.X == (i % Sheet.Cols) * Sheet.FrameW and img.ImageRectOffset.Y == math.floor(i / Sheet.Cols) * Sheet.FrameH,
		"facing left uses the mirrored frames")
	Config.FighterArt.Sheets = savedIds
	-- town NPCs have their own idle sprites
	local npcMissing = {}
	for _, w in ipairs(Config.Worlds) do
		for _, n in ipairs(w.NPCs or {}) do
			if not (Sheet.Characters[n.Id] and Sheet.Characters[n.Id].Anims.idle) then
				table.insert(npcMissing, n.Id)
			end
		end
	end
	check(#npcMissing == 0, "every NPC has an animated design (missing: " .. table.concat(npcMissing, ", ") .. ")")
end)
check(okFt, "fighter block ran: " .. tostring(errFt))

-- 14d. the player's recolourable layers: default = Fighter 01, every body / hairstyle has frames, tints follow the look
local okLy, errLy = pcall(function()
	local FighterArt = env.require(RS.FighterArt)
	local L = FighterArt.Sheet.Layers
	local savedL = Config.FighterArt.Layers
	check(L ~= nil and #savedL == L.Sheets, "one layer id slot per layers sheet")
	Config.FighterArt.Layers = table.create(L.Sheets, 0)
	check(FighterArt.LayersReady() == false, "layers wait for every uploaded id")
	for i = 1, L.Sheets do
		Config.FighterArt.Layers[i] = 1000 + i
	end
	check(FighterArt.LayersReady(), "layers turn on once every id is set")
	local body, hair, cols = FighterArt.Parts(Config.DefaultAppearance)
	check(body == "Male" and hair == "Spiky" and cols.Hair == Config.Palettes.Hair[Config.DefaultAppearance.HairColor], "default look is Fighter 01 (spiky silver hair)")
	local missing = 0
	for _, b in ipairs(Config.Bodies) do
		if not L.Body[b] then
			missing += 1
		end
	end
	for _, h in ipairs(Config.HairStyles) do
		if h ~= "Bald" and not L.Hair[h] then
			missing += 1
		end
	end
	check(missing == 0, "every body and hairstyle in the creator has a drawn layer")
	local b2, h2 = FighterArt.Parts({ Body = 2, Hair = #Config.HairStyles, HairColor = 1 })
	check(b2 == "Female" and h2 == nil, "body 2 is female, Bald draws no hair layer")
	local cap = FighterArt.Sheet.Cols * math.floor(1024 / FighterArt.Sheet.FrameH)
	local over = 0
	for _, parts in pairs(L.Body) do
		for _, p in pairs(parts) do
			over += (p.Start + L.Count > cap) and 1 or 0
		end
	end
	check(over == 0, "every layer fits on its sheet")
	local holder = E.__inst("Frame")
	local look = table.clone(Config.DefaultAppearance)
	look.Skin = 5
	FighterArt.DrawLayered(holder, look, 2, true)
	local r = holder:FindFirstChild("LayeredRoot")
	local skin = r and r:FindFirstChild("Skin")
	local p = L.Body.Male.Skin
	check(skin ~= nil and skin.Image == "rbxassetid://" .. (1000 + p.Sheet) and skin.ImageColor3 == Config.Palettes.Skin[5], "skin layer is tinted with the chosen skin tone")
	check(skin and skin.ImageRectSize.X == -FighterArt.Sheet.FrameW, "facing left flips the frame with a negative rect")
	check(r and r.Hair.Visible and r.HairTop.Visible, "hair and its shine are drawn")
	Config.FighterArt.Layers = savedL
end)
check(okLy, "layer block ran: " .. tostring(errLy))

-- 15. level up popup
Debug:Invoke("GiveXP", plr, 3000)
E.__STEP(0.5)
check(findLabel("^LEVEL %d+") ~= nil, "level-up popup shows")
check(clickModal("Btn_Spend points"), "level-up popup links to the stat points")
E.__STEP(0.5)
check(screenShown("Character"), "spend points opens Character")
click("Btn_Play")
E.__STEP(0.5)
errors("level up")

-- 16. a rare race reveal from the server
local rarest, order = nil, 0
for id, r in pairs(Config.Races) do
	if Config.Rarities[r.Rarity].Order > order then
		rarest, order = id, Config.Rarities[r.Rarity].Order
	end
end
RS.Remotes.Net:FireClient(plr, "RaceResult", rarest)
E.__STEP(8)
check(findLabel(string.upper(Config.Races[rarest].Name), true) ~= nil, "reveal card names the race (" .. rarest .. ")")
click("Btn_Continue")
E.__STEP(0.5)
tap("M")
E.__STEP(0.4)
check(screenShown("Home"), "controls come back after the reveal")
tap("M")
E.__STEP(0.4)
errors("reveal")

-- 17. training: every station, plus quit and escape (stations are in the hub)
Debug:Invoke("LeaveFight", plr)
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
	check(findLabel(string.upper(Config.Training.Stations[stat].Name), true) ~= nil, stat .. " minigame opens")
	local t = 0
	while t < 70 and not find("Btn_DONE") do
		local ks = presses[stat]
		tap(ks[math.random(1, #ks)])
		E.__STEP(0.15 + math.random() * 0.25)
		t += 0.4
	end
	E.__STEP(0.5)
	check(sent(m, "TrainEnd"), stat .. " minigame finished and sent a score")
	check(findLabel("training points", true) ~= nil, stat .. " result shown")
	click("Btn_DONE")
	E.__STEP(0.1)
end
local sess = prof().TrainSessions
check(sess.STR >= 1 and sess.SPD >= 1 and sess.ENG >= 1 and sess.DEF >= 1, "the server counted a session at every station")
local mq = #E.__shared.LOG
station("SPD")
E.__STEP(0.5)
check(click("Btn_QUIT"), "training has a QUIT button")
E.__STEP(0.1)
check(sent(mq, "TrainCancel") and findLabel("SPRINT TRACK", true) == nil, "QUIT cancels training")
local mc = #E.__shared.LOG
station("STR")
tap("Escape")
E.__STEP(0.2)
check(sent(mc, "TrainCancel") and findLabel("IRON PUNCHING BAG", true) == nil, "Escape cancels training")
errors("training")

-- 18. stylist: the creator opens in restyle mode
local stylist
for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
	if m:GetAttribute("Name") == "Stylist Mirai" then
		stylist = m.HumanoidRootPart:FindFirstChildOfClass("ProximityPrompt")
	end
end
local hairBefore = prof().Look.Hair
stylist.Triggered:Fire(plr)
E.__STEP(0.6)
check(screenShown("Creator") and find("Btn_Cancel") ~= nil, "stylist opens the creator in restyle mode")
click("Cat_Hairstyle")
E.__STEP(0.05)
local target = hairBefore == 3 and 4 or 3
check(click("Opt_Hair_" .. target), "pick a new hairstyle")
click("Btn_Confirm")
E.__STEP(0.6)
check(prof().Look.Hair == target, "new hair saved")
check(not screenShown("Creator"), "restyle closes back to the world")
errors("stylist")

-- 19. NPC dialog
local guide
for _, m in ipairs(E.workspace.Fighters:GetChildren()) do
	if m:GetAttribute("Name") == "Professor Lumen" then
		guide = m.HumanoidRootPart:FindFirstChildOfClass("ProximityPrompt")
	end
end
guide.Triggered:Fire(plr)
E.__STEP(0.2)
check(findLabel("Professor Lumen", true) ~= nil, "guide dialog opens")
click("Btn_CLOSE")
E.__STEP(0.1)
check(findLabel("Professor Lumen", true) == nil, "dialog closes")

-- 20. every FX + event the server can send, with realistic data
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
E.__STEP(0.1)
check(find("CastBanner") ~= nil, "ultimate shows the cast banner")
Net:FireClient(plr, "Awaken", "Test Awakening", "+5% damage", 25)
E.__STEP(0.1)
check(findLabel("POT 25", true) ~= nil, "awakening message shown")
Net:FireClient(plr, "Notify", "hello", E.Color3.new(1, 1, 1))
Net:FireClient(plr, "Combo", 12)
Net:FireClient(plr, "Cooldown", "KiBlast", 2)
Net:FireClient(plr, "Unlock", "KiBlast", "Test")
Net:FireClient(plr, "Reward", { XP = 10, Gold = 2, Bonus = 0.1, Quest = true })
Net:FireClient(plr, "NoEnergy")
Net:FireClient(plr, "Knock", E.Vector3.new(20, 10, 0), 0.3)
Net:FireClient(plr, "TrainResult", "STR", 3, 0, false, nil) -- arrives with no session open
Net:FireClient(plr, "PartyInvite", "p999", "Ryn")
Net:FireClient(plr, "Bogus", 1, 2, 3) -- unknown message ignored
E.__STEP(0.3)
check(findLabel("INVITED YOU", true) ~= nil, "party invite popup")
clickModal("Btn_Decline")
E.__STEP(2)
errors("fx")

-- 21. travel to a field: enemies get proxies, camera clamps
local m4 = #E.__shared.LOG
Debug:Invoke("LeaveFight", plr)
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
for _ = 1, 20 do
	tap("Z")
	E.__STEP(0.2)
end
tap("R")
tap("F")
key("V")
E.__STEP(1)
key("V", false)
key("C")
E.__STEP(0.5)
key("C", false)
E.__STEP(1)
check(#E.__shared.LOG > m4, "fighting in the field")
errors("field")

-- 22. KO handling + respawn keeps the client alive
Net:FireClient(plr, "KO", 1)
E.__STEP(0.2)
check(findLabel("K.O.", true) ~= nil, "K.O. label shows")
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

print(FAILS == 0 and "CLIENT CHECKS PASSED" or (FAILS .. " CLIENT CHECK(S) FAILED"))

-- 23. 8-bit cutscenes: match VS card, result card and raid boss intro play and clean up
local ov = overlay
local function waitLabel(text)
	for _ = 1, 40 do
		if findLabel(text, true) then
			return true
		end
		E.__STEP(0.1)
	end
	return false
end
Net:FireClient(plr, "MatchStart", "Ranked1v1", 3, { { "Hero" }, { "Ryn" } })
check(waitLabel("VS") and ov:FindFirstChild("Cutscene", true) ~= nil, "match start plays the VS cutscene")
E.__STEP(6)
Net:FireClient(plr, "MatchEnd", { Win = true, Draw = false, Delta = 16, Mode = "Ranked1v1" })
check(waitLabel("VICTORY!"), "match end shows VICTORY")
E.__STEP(4)
Net:FireClient(plr, "RaidStart", "Fracture", "Hard")
check(waitLabel("! WARNING !"), "raid start plays the boss intro")
E.__STEP(6)
check(ov:FindFirstChild("Cutscene", true) == nil, "cutscenes clean themselves up")
errors("cutscenes")

-- 24. shop opens from the wallet, shows the ribbon, cards and daily deal, and buying goes to the server
local shopBtn
for _, d in ipairs(pg:GetDescendants()) do
	if d.Name == "Btn_Shop" then
		shopBtn = d
	end
end
check(shopBtn ~= nil, "wallet has a shop button")
if shopBtn then
	shopBtn.MouseButton1Click:Fire()
	E.__STEP(1)
	check(findLabel("SHOP", true) ~= nil, "shop ribbon shows")
	local deal, offers = nil, 0
	for _, d in ipairs(pg:GetDescendants()) do
		if d.Name == "Btn_BuyDeal" then
			deal = d
		elseif d.Name:sub(1, 6) == "Offer_" then
			offers += 1
		end
	end
	check(deal ~= nil and offers >= 4, "featured cards and the daily deal are drawn (" .. offers .. ")")
end
errors("shop")
CLIENT_FAILS = FAILS
