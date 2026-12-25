-- SCREENSHOT SCENES (tests/shots.py runs these after the duel tests, in the same chunk: E, p1, Net, Menu,
-- send, cfolder, sfolder, DuelConfig ... are the tests' own). Each SHOT(tag, E, p1) becomes shots/<tag>.png.
local function scene(tag, fn)
	local okS, errS = pcall(fn)
	if not okS then
		print("SCENE-FAIL " .. tag .. ": " .. tostring(errS))
	end
end
local function shot(tag)
	SHOT(tag, E, p1)
end
-- the real uploaded art (the tests run with the old art)
DuelConfig.Art.V2 = REAL_V2
env.require(RS.Duels.SpriteSet).Reset()
local cam0 = E.workspace.CurrentCamera
cam0.ViewportSize = E.Vector2.new(1600, 900)
for _, p in ipairs(Players:GetPlayers()) do
	Net.OnServerEvent:Fire(p, "Leave")
end
E.__STEP(1)
local MenuS = env.require(cfolder.Menu)
local InputS = env.require(cfolder.Input)
local MMs = env.require(sfolder.MatchManager)
local function go(name, arg)
	MenuS.Busy = false
	MenuS.Go(name, arg)
	E.__STEP(0.8)
end
env.require(cfolder.TutorialPrompt).Asked = true
E.__STEP(1.5)
if p1.PlayerGui.DuelMenu:FindFirstChild("TutorialPrompt") then
	p1.PlayerGui.DuelMenu.TutorialPrompt.Visible = false
end
env.require(cfolder.TutorialPrompt).Visible = false
MenuS.Busy = false
env.require(cfolder.TitleScreen).Close() -- (every part of the scenes begins with a fresh client on its title)
-- the battle pass: a season running, some tiers reached, premium owned or not
local function seasonOn(xp, premium)
	local S = DuelConfig.Cosmetics.Season
	S.StartsAt, S.EndsAt = E.os.time() - 20 * 86400, 0
	local SeasonS = env.require(sfolder.Season)
	SeasonS.Now = E.os.time
	SeasonS.Ensure(p1)
	local s = env.require(sfolder.Profile).Get(p1).Season
	s.Xp, s.Premium = xp, premium
	env.require(sfolder.Profile).Changed(p1)
	E.__STEP(0.3)
end
-- every screen on one touch device: dev = { name, width, height, shot prefix }
local function touchDevice(dev)
	seasonOn(6400, false)
	env.require(cfolder.RankView).Close()
	local KitP = env.require(cfolder.UIKit)
	KitP.SafeInsets = true
	KitP.TouchOnly = function() return true end
	E.__VIEWPORT(dev[2], dev[3])
	E.__INSETS(table.unpack(dev[5] or {}))
	local GS = E.game:GetService("GuiService")
	GS.TopbarInset = dev[5] and E.Rect.new(E.Vector2.new(dev[5][1] + 206, 0), E.Vector2.new(dev[2], 58)) or nil
	E.game:GetService("UserInputService").TouchEnabled = true
	InputS.SetDevice("Touch")
	for _, g in ipairs({ "DuelMenu", "DuelHud", "DuelOver" }) do
		KitP.Whole(p1.PlayerGui[g])
	end
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(dev[2], dev[3])
	env.require(sfolder.Profile).Get(p1).TutorialDone = true
	env.require(sfolder.Profile).Changed(p1)
	E.__STEP(0.3)
	for _, name in ipairs({ "Main", "Play", "Select", "MapSelect", "Shop", "Season", "Progress", "Profile", "Settings", "Boards", "Rank", "Credits", "Party", "Mastery" }) do
		go(name)
		E.__STEP(name == "Credits" and 6 or 0.8)
		shot(dev[4] .. name:lower())
		if name == "Select" then -- (a move tapped: what it does; TESSHIN's ultimate has the longest line)
			local pageS = MenuS.Screens.Select
			pageS:SetCursor(15)
			E.__STEP(0.3)
			for _, b in ipairs(p1.PlayerGui.DuelMenu:GetDescendants()) do
				if b.Name == "Btn_MOVE3" then
					b.Activated:Fire()
				end
			end
			E.__STEP(0.3)
			shot(dev[4] .. "select_ult")
			pageS:SetCursor(1)
		end
	end
	env.require(cfolder.Toast).Show("+150 COINS: MISSION DONE")
	E.__STEP(0.3)
	shot(dev[4] .. "toast")
	E.__STEP(4)
	go("Party")
	send(p1, "PartyCreate")
	E.__STEP(0.4)
	shot(dev[4] .. "partyin")
	env.require(cfolder.PartyScreen).Invite(p1.PlayerGui.DuelOver, { Code = "ABCD", From = "Saiyanbossman", Plan = "Ranked2" })
	E.__STEP(0.1)
	shot(dev[4] .. "partyinvite")
	env.require(cfolder.PartyScreen).Asking.Box:Destroy()
	env.require(cfolder.PartyScreen).Asking = nil
	send(p1, "PartyLeave")
	-- the fight on a phone: the pad and the buttons, then their editor
	local TCs = env.require(cfolder.TouchControls)
	E.__STEP(DuelConfig.PickCooldown)
	TCs.Root.Visible = true
	send(p1, "Train", 1)
	E.__STEP(6)
	shot(dev[4] .. "fight")
	TCs.SetArrows(true)
	shot(dev[4] .. "arrows")
	TCs.SetArrows(false)
	Menu.Pause(true)
	E.__STEP(0.3)
	shot(dev[4] .. "pause")
	Menu.Pause(false)
	TCs.Edit(p1.PlayerGui.DuelOver)
	E.__STEP(0.1)
	shot(dev[4] .. "touchedit")
	TCs.Editing.Close(false)
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	E.__STEP(20) -- (a wait for leaving a match, from the tests before, runs out)
	send(p1, "Queue", "Casual1", 1)
	E.__STEP(5)
	shot(dev[4] .. "queue")
	E.__STEP(env.require(E.game.ReplicatedStorage.Duels.Modes).CpuAfter)
	shot(dev[4] .. "queuecpu")
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", 1, "Easy", 2)
	E.__STEP(9)
	shot(dev[4] .. "vscpu")
	env.require(sfolder.MatchManager).Of(p1).Match:Forfeit(2)
	E.__STEP(6)
	shot(dev[4] .. "results")
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	Menu.StartTutorial()
	E.__STEP(2.5)
	shot(dev[4] .. "tutorial")
	TCs.Root.Visible = false
	send(p1, "Leave")
	E.__INSETS()
	GS.TopbarInset = nil
	E.game:GetService("UserInputService").TouchEnabled = false
	InputS.SetDevice("Keys")
	E.__VIEWPORT(1600, 900)
	KitP.SafeInsets = nil
end
-- the fight HUD with everything on it: 1V1 against a CPU, 2V2 with two friends' places (CPU partners)
local function busyHud()
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.8)
	env.require(cfolder.TouchControls).Root.Visible = false
	local inst = MMs.Of(p1)
	local now = DuelConfig.Now()
	inst.Folder:SetAttribute("DuelWins1", 1)
	inst.Folder:SetAttribute("DuelRound", 2)
	inst.Folder:SetAttribute("DuelRoundEnd", now + 8.4)
	local max = DuelConfig.Combat.MaxHealth
	for s = 1, 4 do
		local m = env.require(cfolder.MatchLink).Fighter(s)
		if m then
			m:SetAttribute("Health", max * ({ 0.62, 0.2, 0.9, 0 })[s])
			m:SetAttribute("Meter", DuelConfig.Combat.MeterMax * ({ 0.7, 1, 1, 0.2 })[s])
		end
	end
	local me = p1.Character
	me:SetAttribute("Cd2", now + 3)
	E.__STEP(1)
	now = DuelConfig.Now()
	me:SetAttribute("Combo", 7)
	me:SetAttribute("ComboDamage", 86)
	me:SetAttribute("ComboAt", now)
	me:SetAttribute("CounterAt", now)
	E.__STEP(0.25)
end
scene("menus", function()
	go("Main")
	E.__STEP(1.5)
	shot("01_main")
	for i, name in ipairs({ "Play", "Select", "MapSelect", "Shop", "Progress", "Profile", "Settings", "Boards", "Credits", "Mastery" }) do
		go(name)
		E.__STEP(0.6)
		shot(name == "Mastery" and "00_mastery" or "0" .. (i + 1) % 10 .. "_" .. name:lower())
		if name == "Credits" then -- further down the reel
			E.__STEP(8)
			shot("10_credits_roll")
			E.__STEP(14)
			shot("10_credits_cast")
		end
	end
end)
scene("map select", function()
	local M = env.require(cfolder.Menu)
	M.Chosen, M.Opponent = 9, 5
	for _, v in ipairs({ { 1920, 1080, "" }, { 2560, 1080, "_wide" }, { 1024, 768, "_43" } }) do
		E.__VIEWPORT(v[1], v[2])
		go("MapSelect")
		E.__STEP(0.8)
		local s = M.Screens.MapSelect
		for i, at in ipairs(v[3] == "" and { 1, 4, 5, #s.Entries } or { 2 }) do
			s:SetCursor(at)
			E.__STEP(0.5)
			shot("87_map" .. v[3] .. "_" .. i)
		end
		go("Main")
		E.__STEP(0.6)
	end
	E.__VIEWPORT(1920, 1080)
end)
scene("home season", function() -- the home page while a season runs
	seasonOn(22640, false)
	go("Main")
	E.__STEP(2)
	shot("99_home_season")
end)
scene("hud one", function()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 9, "Easy", 16, "LanternShrine")
	E.__STEP(1.2)
	busyHud()
	shot("21h_hud_1v1")
	Menu.Pause(true)
	E.__STEP(6)
	shot("21p_pause")
	Menu.Pause(false)
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "Train", 9)
	E.__STEP(6)
	Menu.Pause(true)
	E.__STEP(1)
	shot("21p_pause_training")
	Menu.Pause(false)
end)
scene("hud two", function()
	go("Party")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "PartyCreate")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= p1 then
			send(p, "PartyJoin", env.require(sfolder.Party).Of(p1).Code)
			send(p, "PartyFighter", 7)
			break
		end
	end
	send(p1, "PartyMode", "2v2")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "PartyStart")
	E.__STEP(1.2)
	busyHud()
	shot("21h_hud_2v2")
end)
scene("fight", function()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Normal", 16, "LanternShrine")
	E.__STEP(1.2)
	shot("20_versus")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.6)
	shot("21_fight")
	local me = p1.Character
	do -- a swing and a hit, mid-effect: the pixel smear and the impact star
		local inst0 = MMs.Of(p1)
		local cpu0 = inst0 and MMs.Cpu(inst0)
		local r0, rc = me:FindFirstChild("HumanoidRootPart"), cpu0 and cpu0:FindFirstChild("HumanoidRootPart")
		if r0 and rc then
			rc.CFrame = r0.CFrame + E.Vector3.new(6, 0, 0)
		end
		InputS.Press("Light")
		E.__STEP(1 / 60)
		InputS.Release("Light")
		E.__STEP(DuelConfig.Moves.J1.Startup + 0.07)
		shot("21b_swing")
		E.__STEP(0.6)
	end
	me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	do -- the CPU stands still a few steps away so the ultimate plays out
		local inst0 = MMs.Of(p1)
		local cpu0 = inst0 and MMs.Cpu(inst0)
		local r0, rc = me:FindFirstChild("HumanoidRootPart"), cpu0 and cpu0:FindFirstChild("HumanoidRootPart")
		if r0 and rc then
			rc.CFrame = r0.CFrame + E.Vector3.new(3, 0, 0)
		end
		if cpu0 then
			cpu0:SetAttribute("FrozenUntil", DuelConfig.Now() + 4)
		end
	end
	E.__STEP(1)
	InputS.Press("Ultimate")
	E.__STEP(1 / 60)
	InputS.Release("Ultimate")
	E.__STEP(0.12)
	shot("22_ult_cutin_a")
	E.__STEP(0.25)
	shot("23_ult_cutin_b")
	E.__STEP(1.6)
	shot("24_after_ult")
	local inst = MMs.Of(p1)
	local cpu = inst and MMs.Cpu(inst)
	if cpu then
		cpu:SetAttribute("Health", 1)
	end
	for _ = 1, 30 do
		InputS.Press("Light")
		E.__STEP(1 / 30)
		InputS.Release("Light")
		E.__STEP(0.15)
		if mattr("DuelPhase") == "ko" then
			break
		end
	end
	E.__STEP(0.3)
	shot("25_ko")
	-- win the remaining rounds, then the results screen
	for _ = 1, 400 do
		if mattr("DuelPhase") == "over" then
			break
		end
		local inst2 = MMs.Of(p1)
		local c = inst2 and MMs.Cpu(inst2)
		if c and p1.Character and mattr("DuelPhase") == "fight" then
			c:SetAttribute("Health", 0)
			inst2.Match:OnKo(c, p1.Character)
		end
		E.__STEP(0.25)
	end
	E.__STEP(1)
	shot("26_results")
	local RB = env.require(cfolder.RewardBox)
	RB.Rank({ Ladder = "One", Won = true, From = 1046, To = 1068, Delta = 22, Tier = 4, Div = 2 })
	RB.Set({ Mode = "Ranked1", Coins = 230, Xp = 150, Lines = { { Text = "MATCH WON", Coins = 80, Xp = 150 }, { Text = "FIRST WIN TODAY", Coins = 150, Xp = 0 } } })
	E.__STEP(3)
	shot("26_results_ranked")
end)
scene("knockout", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", 1, "Normal", 2, "LanternShrine", "Knockout")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.6)
	local inst = MM.Of(p1)
	local cpu = inst and MM.Cpu(inst)
	if cpu then
		Sparring.SetMode(cpu, "stand")
		cpu:SetAttribute("Percent", 87)
		local r = cpu.HumanoidRootPart
		r.CFrame = E.CFrame.new(inst.OriginX + 8, 4.5 + DuelConfig.RootHeight(), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	E.__STEP(0.3)
	shot("30_knockout")
end)
-- every fight stage (Scenery stand-ins until the atlases are uploaded), with both fighters on it
for i, id in ipairs({ "LanternShrine", "NeonRooftops", "OldWood", "GreatForge", "SunwingKeep", "BloodmoonThrone", "SunkenTemple", "ShatteredRealm" }) do
	scene("map_" .. id, function()
		for _, p in ipairs(Players:GetPlayers()) do
			Net.OnServerEvent:Fire(p, "Leave")
		end
		E.__STEP(DuelConfig.PickCooldown + 1)
		-- preview the generated atlas (assets/duels/maps/<id>.png) under a stand-in id that shots.py maps to the file
		local art = env.require(RS.Duels.Maps).Get(id).Art
		if art.Atlas == 0 then
			art.Atlas = 990000000 + i
		end
		send(p1, "VsCpu", i, "Easy", (i % 16) + 1, id)
		for _ = 1, 80 do
			if mattr("DuelPhase") == "fight" then
				break
			end
			E.__STEP(0.1)
		end
		local inst = MM.Of(p1)
		local cpu = inst and MM.Cpu(inst)
		if cpu then
			Sparring.SetMode(cpu, "stand")
		end
		E.__STEP(0.5)
		env.require(cfolder.ArenaView).Build(id) -- (the menu's stage may already be this map: draw it with the preview id)
		E.__STEP(1.7) -- let the effects move
		shot(string.format("4%02d_map_%s", i, id))
	end)
end
scene("stagecard", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", 3, "Easy", 7, "SunkenTemple")
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + 0.45)
	shot("49_stage_card")
end)
scene("tablet", function()
	E.__VIEWPORT(1024, 768)
	E.__STEP(0.1)
	for _, name in ipairs({ "Main", "Select", "Shop" }) do
		go(name)
		E.__STEP(0.6)
		shot("72_tablet_" .. name:lower())
	end
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
end)
scene("phone", function()
	local KitP = env.require(cfolder.UIKit)
	KitP.SafeInsets = true -- (a real phone: the menu sits inside the safe area, below Roblox's buttons)
	E.__VIEWPORT(844, 390)
	E.__STEP(0.1)
	for _, name in ipairs({ "Main", "Play", "Select", "Shop" }) do
		go(name)
		E.__STEP(0.6)
		shot("70_phone_" .. name:lower())
	end
	go("Main")
	E.__STEP(DuelConfig.PickCooldown + 0.2)
	send(p1, "VsCpu", 1, "Normal", 5, "SunwingKeep")
	E.__STEP(6)
	local touch = p1.PlayerGui.DuelHud:FindFirstChild("Touch", true)
	if touch then
		touch.Visible = true
	end
	E.__STEP(0.2)
	shot("71_phone_fight")
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(1)
	KitP.SafeInsets = nil
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
end)
scene("wide window", function() -- a wide, short Studio window (the 16:9 menu stage sits in the middle)
	E.__VIEWPORT(1602, 652)
	E.__STEP(0.1)
	go("Select")
	E.__STEP(3)
	shot("73_wide_select")
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
end)
-- MAIN MENU: at rest, on hover, and frames of the load-in (tests videos are made from the frames)
scene("main menu", function()
	E.__VIEWPORT(1600, 900)
	go("Main")
	local mmS = MenuS.Screens.Main
	mmS:SetCursor(1, true)
	E.__STEP(3)
	shot("82_main_rest")
	mmS:SetCursor(2)
	E.__STEP(0.12)
	shot("82_main_hover_mid")
	E.__STEP(0.4)
	shot("82_main_hover")
	mmS:SetCursor(1)
	E.__STEP(0.6)
	shot("82_main_hover_play")
	mmS:OnShow()
	local f = 0
	for _ = 1, 45 do
		E.__STEP(1 / 15)
		f += 1
		shot(string.format("91_mainvid_%03d", f))
	end
end)
-- CHARACTERS: three fighters, and frames of switching between them (tests/make_video.py joins frames)
scene("select fighters", function()
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
	go("Select")
	local selS = MenuS.Screens.Select
	for _, n in ipairs({ 1, 3, 5, 9, 10, 14 }) do -- (5 BRAKKA: the widest weapon and cape; 1 KODI, 9 RIME)
		selS:SetCursor(n)
		E.__STEP(4)
		shot("81_select_" .. DuelConfig.Roster[n].Name:lower())
		selS:Preview(3) -- (what the ultimate does)
		E.__STEP(0.6)
		shot("81_select_ult_" .. DuelConfig.Roster[n].Name:lower())
	end
	selS:SetCursor(18)
	E.__STEP(1)
	shot("81_select_random")
end)
scene("select video", function()
	go("Select")
	local selS = MenuS.Screens.Select
	selS:SetCursor(1)
	E.__STEP(3)
	local f = 0
	local function film(sec)
		for _ = 1, math.floor(sec * 15 + 0.5) do
			E.__STEP(1 / 15)
			f += 1
			shot(string.format("90_selvid_%03d", f))
		end
	end
	film(0.6)
	selS:SetCursor(3)
	film(1.6)
	selS:SetCursor(10)
	film(1.6)
	selS:SetCursor(14)
	film(1.4)
	selS:Preview(3)
	film(1.6)
	selS:SetCursor(18)
	film(0.8)
end)
scene("small window", function()
	E.__VIEWPORT(1150, 666)
	E.__STEP(0.1)
	for _, name in ipairs({ "Main", "Profile", "Progress", "Shop", "Settings" }) do
		go(name)
		E.__STEP(0.6)
		shot("60_small_" .. name:lower())
	end
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
end)
scene("party", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
		Net.OnServerEvent:Fire(p, "PartyLeave")
	end
	E.__STEP(1)
	go("Party")
	E.__STEP(0.6)
	shot("80_party_start")
	send(p1, "PartyCreate")
	local code = env.require(sfolder.Party).Of(p1).Code
	local friend
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= p1 and not friend then
			friend = p
		end
	end
	send(friend, "PartyJoin", code)
	send(friend, "PartyFighter", 7)
	send(p1, "PartyMode", "2v2")
	E.__STEP(0.6)
	shot("81_party_lobby")
	send(p1, "PartyPlan", "Private")
	E.__STEP(3.4)
	shot("81_party_private")
	env.require(cfolder.PartyScreen).Invite(p1.PlayerGui.DuelOver, { Code = "ZZZZ", From = "Mira", Plan = "Ranked2", Mode = "2v2" })
	Menu.Toast("+40 COINS")
	E.__STEP(0.3)
	shot("81_party_invite")
	env.require(cfolder.PartyScreen).Asking.Box:Destroy()
	env.require(cfolder.PartyScreen).Asking = nil
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "PartyStart")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.8)
	shot("82_party_2v2")
	send(friend, "Leave")
	E.__STEP(0.6)
	Net.OnServerEvent:Fire(friend, "PartyLeave")
	Net.OnServerEvent:Fire(p1, "PartyLeave")
	E.__STEP(0.3)
end)

scene("wide phone", function() -- a 19.5:9 phone: the main menu reaches both edges
	E.__VIEWPORT(1950, 900)
	E.__STEP(0.1)
	go("Main")
	E.__STEP(3)
	shot("74_widephone_main")
	go("Play")
	E.__STEP(1.2)
	shot("74_widephone_play")
	go("Main")
	E.__VIEWPORT(1602, 652)
	E.__STEP(3)
	shot("74_widewindow_main")
	E.__VIEWPORT(1600, 900)
	E.__STEP(0.1)
end)
scene("play screen", function()
	go("Main")
	E.__STEP(1)
	go("Play")
	E.__STEP(1.2)
	shot("83_play_arcade")
	local ps = MenuS.Screens.Play
	ps:SetCursor(3)
	E.__STEP(0.6)
	shot("83_play_ranked")
	ps:SetCursor(1)
	E.__STEP(0.6)
	shot("83_play_online")
	for i, name in ipairs({ "1v1", "2v2", "r1", "r2", "arcade", "cpu", "party", "train", "tutorial" }) do
		ps:SetCursor(i)
		E.__STEP(3.2)
		shot("83_play_s_" .. name)
	end
	ps:SetCursor(2)
	for i = 1, 6 do
		E.__STEP(1.3)
		shot("83_play_team" .. i)
	end
	ps:SetCursor(1)
	E.__STEP(0.6)
	Net.OnServerEvent:Fire(p1, "Queue", "Casual1", 9)
	E.__STEP(32)
	shot("83_queue_offer")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.5)
	-- load-in frames
	go("Main")
	E.__STEP(1)
	go("Play")
	for i = 1, 24 do
		E.__STEP(1 / 15)
		shot(string.format("90_playvid_%03d", i))
	end
end)

scene("boot wipe", function()
	go("Main")
	E.__STEP(2)
	local Boot = env.require(cfolder.BootTransition)
	Boot.Reset()
	Boot.Play(p1.PlayerGui, function()
		MenuS.Screens.Main:OnShow()
	end)
	local t0 = Boot.T0
	for i = 1, 36 do
		local now = t0 + i / 15
		E.__STEP(1 / 15)
		Boot.Step(now)
		shot(string.format("93_bootvid_%03d", i))
	end
	Boot.Skip()
end)

-- EVERY ULTIMATE: each fighter against a CPU that stands still, shot as its first blow lands and as its
-- last one does (filter: python tests/shots.py 95_ult)
scene("ultimates", function()
	for id, r in ipairs(DuelConfig.Roster) do
		for _, p in ipairs(Players:GetPlayers()) do
			Net.OnServerEvent:Fire(p, "Leave")
		end
		go("Main")
		E.__STEP(DuelConfig.PickCooldown)
		send(p1, "VsCpu", id, "Normal", id == 1 and 2 or 1, "LanternShrine")
		for _ = 1, 120 do
			if mattr("DuelPhase") == "fight" then
				break
			end
			E.__STEP(0.1)
		end
		E.__STEP(0.3)
		local me = p1.Character
		local inst = MMs.Of(p1)
		local cpu = inst and MMs.Cpu(inst)
		local r0, rc = me and me:FindFirstChild("HumanoidRootPart"), cpu and cpu:FindFirstChild("HumanoidRootPart")
		if r0 and rc then
			rc.CFrame = r0.CFrame + E.Vector3.new(3, 0, 0)
			cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 1.5)
		end
		me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		local m = DuelConfig.Moves["Ult_" .. r.Name]
		InputS.Press("Ultimate")
		E.__STEP(1 / 60)
		InputS.Release("Ultimate")
		local t0 = DuelConfig.Now()
		local marks = { { m.Steps[1].At + 0.06, "a" }, { m.Steps[#m.Steps].At + 0.1, "b" } }
		if #m.Steps == 1 then
			marks = { { m.Startup * 0.6, "a" }, { m.Steps[1].At + 0.1, "b" } }
		end
		for _, mk in ipairs(marks) do
			for _ = 1, 200 do
				if DuelConfig.Now() - t0 >= mk[1] then
					break
				end
				E.__STEP(1 / 60)
			end
			shot(string.format("95_ult_%02d_%s_%s", id, r.Name:lower(), mk[2]))
		end
		E.__STEP(2)
	end
end)

scene("stats", function() -- (made-up totals, for the picture only)
	local AdminP = env.require(cfolder.AdminPanel)
	go("Main")
	local T = { ["G/Casual1"] = 412, ["G/Cpu"] = 233, ["G/Ranked1"] = 120, ["G/Casual2"] = 88, ["G/Arcade"] = 61, ["Q/Casual1"] = 9000, ["q/Casual1"] = 800, ["M/OldWood"] = 90, ["M/GreatForge"] = 70, ["L/Casual1"] = 31, ["R/Leaving"] = 6, ["X/Leave"] = 12 }
	for i, f in ipairs(DuelConfig.Roster) do
		T["P/Casual1/" .. f.Name], T["N/Casual1/" .. f.Name], T["W/Casual1/" .. f.Name] = 20 + i * 7 % 60, 40, 12 + i * 5 % 17
	end
	for _, f in ipairs({ "Onboarding", "Tutorial", "Match", "Shop", "Robux", "Group" }) do
		for i = 1, 15 do
			T["F/" .. f .. "/" .. i] = math.floor(300 * 0.86 ^ (i - 1))
		end
	end
	AdminP.Open(true)
	AdminP.Page("Stats")
	AdminP.StatsData({ Shared = true, Server = { Players = 9, Matches = 3, Queue = 2 }, Today = T })
	E.__STEP(0.3)
	shot("97_stats_1")
	local list = p1.PlayerGui.DuelAdmin.Box.List
	list.CanvasPosition = E.Vector2.new(0, 900)
	E.__STEP(0.3)
	shot("97_stats_2")
	AdminP.Open(false)
end)

scene("admin", function()
	local ShopS = env.require(cfolder.ShopScreen)
	local AdminP = env.require(cfolder.AdminPanel)
	local ag = p1.PlayerGui.DuelAdmin
	go("Main")
	ShopS.SetTest(true)
	go("Shop")
	local box = p1.PlayerGui.DuelMenu.Shop.Stage.Box
	box.Tab_ROBUX.Activated:Fire()
	E.__STEP(0.6)
	shot("96_robux_all")
	for i, k in ipairs({ "COINS", "BUNDLES", "PASSES" }) do
		box["Chip_" .. k].Activated:Fire()
		E.__STEP(0.4)
		box.Card3.Activated:Fire()
		E.__STEP(0.6)
		shot("96_robux_" .. k:lower() .. "3")
	end
	box.Chip_EXCLUSIVE.Activated:Fire()
	E.__STEP(0.6)
	box.Card2.Activated:Fire()
	E.__STEP(0.8)
	shot("96_robux_exclusive")
	box.Chip_PASSES.Activated:Fire()
	E.__STEP(0.6)
	shot("96_robux_passes")
	ShopS.SetTest(false)
	go("Main")
	AdminP.Open(true)
	for _, page in ipairs({ "Coins", "Items", "Robux", "Passes", "Season", "Feedback" }) do
		if page == "Feedback" then
			AdminP.Messages = { More = true, Before = 1, List = {
				{ Id = "3_1", By = 1, Name = "PixelKid99", Kind = "Bug", Text = "On the harbour map my fighter sometimes stands a little inside the floor after a throw.", T = E.os.time() - 300, Level = 12 },
				{ Id = "2_1", By = 2, Name = "LongNamedPlayer_20", Kind = "Idea", Text = string.rep("Please add a tournament with eight players, a bracket and a big final. ", 4), T = E.os.time() - 9000, Level = 3 },
				{ Id = "1_1", By = 3, Name = "Someone", Kind = "Other", Text = "Love it!", T = E.os.time() - 400000, Level = 40 },
			} }
		end
		AdminP.Page(page)
		E.__STEP(0.3)
		shot("97_admin_" .. page:lower())
	end
	AdminP.Open(false)
end)
-- KAGE's art drawn later (its own sheet, put in here as if it were uploaded): run, heavy, grab
scene("KAGE in the menus", function()
	E.__VIEWPORT(1600, 900)
	go("Main")
	E.__STEP(1)
	local bout = MenuS.Screens.Main.Bout
	bout:Start(16, 1)
	for k = 1, 9 do
		E.__STEP(0.9)
		shot("99d_kage_home_" .. k)
	end
	go("Select")
	local sel = MenuS.Screens.Select
	sel:SetCursor(16)
	for k = 1, 9 do
		E.__STEP(k < 5 and 1.4 or 0.3)
		shot("99d_kage_select_" .. k)
	end
end)

-- one K.O. each: thrown, landing, lying there
scene("downed", function()
	E.__VIEWPORT(1280, 720)
	for _, n in ipairs({ 16, 1, 5, 9, 15, 3 }) do
		go("Main")
		E.__STEP(DuelConfig.PickCooldown)
		send(p1, "VsCpu", n == 2 and 1 or 2, "Easy", n, "LanternShrine")
		for _ = 1, 150 do
			if mattr("DuelPhase") == "fight" then
				break
			end
			E.__STEP(0.1)
		end
		E.__STEP(0.3)
		local inst = MMs.Of(p1)
		local me, cpu = p1.Character, MMs.Cpu(inst)
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 9)
		cpu.HumanoidRootPart.CFrame = me.HumanoidRootPart.CFrame + E.Vector3.new(2, 0, 0)
		cpu:SetAttribute("Health", 1)
		env.require(sfolder.Combat).Attack(me, 1)
		for _ = 1, 60 do
			if cpu:GetAttribute("Action") == "ko" then
				break
			end
			E.__STEP(1 / 60)
		end
		local at = 0
		for i, t in ipairs({ 0.12, 0.3, 0.42, 2.2 }) do
			E.__STEP(t - at)
			if i == 1 then -- (bodies do not fall in the test world: landed)
				cpu.HumanoidRootPart.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
				cpu:SetAttribute("FrozenUntil", 0)
			end
			at = t
			shot("99e_" .. string.format("%02d", n) .. "_" .. i)
		end
		send(p1, "Leave")
		E.__STEP(1)
	end
end)

scene("big pictures", function()
	local V2, Pics = DuelConfig.Art.V2[16], DuelConfig.Art.Pictures[16]
	local was, wasId = V2.New, Pics.Id
	-- (the uploaded art)
	env.require(RS.Duels.SpriteSet).Reset()
	for _, side in ipairs({ "me", "cpu" }) do
		go("Main")
		E.__STEP(DuelConfig.PickCooldown)
		send(p1, "VsCpu", side == "me" and 16 or 1, "Easy", side == "me" and 1 or 16, "LanternShrine")
		local at = 0
		for i, t in ipairs({ 1.3, 1.6, 1.7, 2.6 }) do
			E.__STEP(t - at)
			at = t
			shot("99c_" .. side .. "_versus_" .. i)
		end
		for _ = 1, 100 do
			if mattr("DuelPhase") == "fight" then
				break
			end
			E.__STEP(0.1)
		end
		E.__STEP(0.3)
		local inst = MMs.Of(p1)
		local me, cpu = p1.Character, MMs.Cpu(inst)
		local a, b, dir = me, cpu, 1
		if side == "cpu" then
			a, b, dir = cpu, me, -1
		end
		cpu:SetAttribute("FrozenUntil", side == "me" and DuelConfig.Now() + 6 or 0)
		cpu.HumanoidRootPart.CFrame = me.HumanoidRootPart.CFrame + E.Vector3.new(2.2, 0, 0)
		a:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		env.require(sfolder.Combat).Ultimate(a, dir)
		for _ = 1, 90 do
			if (a:GetAttribute("CineAt") or 0) > 0 then
				break
			end
			E.__STEP(1 / 60)
		end
		at = 0
		for i, t in ipairs({ 0.3, 0.5, 0.95, 1.3 }) do
			E.__STEP(t - at)
			at = t
			shot("99c_" .. side .. "_ult_" .. i)
		end
		E.__STEP(4)
		b:SetAttribute("Health", 0)
		inst.Match:OnKo(b, a)
		at = 0
		for i, t in ipairs({ 1.1, 1.6, 2.2 }) do
			E.__STEP(t - at)
			at = t
			shot("99c_" .. side .. "_ko_" .. i)
		end
		E.__STEP(DuelConfig.Rounds.KoTime) -- the next round goes the other way
		for _ = 1, 100 do
			if mattr("DuelPhase") == "fight" then
				break
			end
			E.__STEP(0.1)
		end
		a:SetAttribute("Health", 0)
		inst.Match:OnKo(a, b)
		E.__STEP(1.6)
		shot("99c_" .. side .. "_ko_lost")
		send(p1, "Leave")
		E.__STEP(1)
	end
	V2.New, Pics.Id = was, wasId
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("new art 2", function()
	local V2 = DuelConfig.Art.V2[16]
	local was = V2.New
	-- (the uploaded art)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Normal", 16, "LanternShrine")
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Entrances.Stagger)
	for k = 1, 9 do
		shot("99b_kage_intro_" .. k)
		E.__STEP(0.23)
	end
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.3)
	local me = p1.Character
	local inst = MMs.Of(p1)
	local cpu = MMs.Cpu(inst)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local Cb = env.require(sfolder.Combat)
	local function put(gap)
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 9)
		rc.CFrame = r0.CFrame + E.Vector3.new(gap, 0, 0)
		rc.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	put(5)
	E.__STEP(0.5)
	cpu:SetAttribute("EmoteId", "EmoteGG")
	cpu:SetAttribute("EmoteN", (cpu:GetAttribute("EmoteN") or 0) + 1)
	for k = 1, 6 do
		E.__STEP(k == 1 and 0.05 or 0.23)
		shot("99b_kage_taunt_" .. k)
	end
	E.__STEP(0.6)
	for _, air in ipairs({ false, true }) do
		put(2.6)
		E.__STEP(0.2)
		put(2.6)
		if air then
			rc.CFrame = rc.CFrame + E.Vector3.new(0, 3, 0)
			cpu.Humanoid.FloorMaterial = E.Enum.Material.Air
		end
		Cb.Heavy(me, 1)
		E.__STEP(DuelConfig.Moves.Heavy.Startup)
		for k = 1, 6 do
			E.__STEP(0.07)
			shot("99b_kage_" .. (air and "air" or "knock") .. "_" .. k)
		end
		cpu.Humanoid.FloorMaterial = E.Enum.Material.Wood
		E.__STEP(1.2)
	end
	put(5)
	inst.Match.st.RoundEnd = DuelConfig.Now() + 0.05
	for k = 1, 5 do
		E.__STEP(0.3)
		shot("99b_kage_time_" .. k)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("new art", function()
	local V2 = DuelConfig.Art.V2[16]
	local was = V2.New
	-- (the uploaded art)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 16, "Normal", 1, "LanternShrine")
	for _ = 1, 120 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.3)
	local me = p1.Character
	local inst = MMs.Of(p1)
	local cpu = inst and MMs.Cpu(inst)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local function put(gap, vx)
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
		rc.CFrame = r0.CFrame + E.Vector3.new(gap, 0, 0)
		r0.AssemblyLinearVelocity = E.Vector3.new(vx or 0, 0, 0)
	end
	put(9)
	E.__STEP(0.3)
	InputS.Press("Right")
	InputS.Release("Right")
	InputS.Press("Right")
	for k = 1, 4 do
		for _ = 1, 5 do
			r0.AssemblyLinearVelocity = E.Vector3.new(DuelConfig.Combat.RunSpeed or 20, 0, 0)
			E.__STEP(1 / 60)
		end
		shot("99_kage_run_" .. k)
	end
	InputS.Release("Right")
	put(3)
	E.__STEP(0.5)
	InputS.Press("Heavy")
	E.__STEP(1 / 60)
	InputS.Release("Heavy")
	E.__STEP(DuelConfig.Moves.Heavy.Startup * 0.6)
	shot("99_kage_heavy_1")
	E.__STEP(DuelConfig.Moves.Heavy.Startup * 0.4 + 0.03)
	shot("99_kage_heavy_2")
	E.__STEP(1.5)
	put(1.6)
	E.__STEP(0.3)
	put(1.6)
	env.require(sfolder.Combat).Throw(me, 1)
	for k = 1, 8 do
		E.__STEP(k == 1 and 0.05 or 0.08)
		shot("99_kage_grab_" .. k)
	end
	E.__STEP(2) -- the other way round: KAGE is thrown
	put(1.6)
	E.__STEP(0.3)
	put(1.6)
	cpu:SetAttribute("FrozenUntil", 0)
	env.require(sfolder.Combat).Throw(cpu, -1)
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
	for k = 1, 14 do
		E.__STEP(k == 1 and 0.16 or 0.08)
		shot(string.format("99_kage_thrown_%02d", k))
	end
	E.__STEP(1.5)
	-- (each attack on a stand-in opponent's side of the screen: the CPU is KAGE here, so no key prediction gets in the way)
	send(p1, "Leave")
	E.__STEP(1)
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Normal", 16, "LanternShrine")
	for _ = 1, 120 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.3)
	me, cpu = p1.Character, MMs.Cpu(MMs.Of(p1))
	r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	for k = 1, 7 do -- SHADOW STEP: down into the shadow here, up behind them
		if k == 1 then
			put(6)
			E.__STEP(0.3)
			put(6)
			cpu:SetAttribute("FrozenUntil", 0)
			env.require(sfolder.Combat).Special(cpu, 1, -1)
			cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
		end
		E.__STEP(k == 1 and 0.03 or 0.07)
		shot("99_kage_shadow_" .. k)
	end
	E.__STEP(1.5)
	put(2.4)
	E.__STEP(0.3)
	put(2.4)
	cpu:SetAttribute("FrozenUntil", 0)
	env.require(sfolder.Combat).Special(cpu, 2, -1)
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
	for k = 1, 6 do
		E.__STEP(k == 1 and 0.03 or 0.09)
		shot("99_kage_rise_" .. k)
	end
	E.__STEP(1.5)
	put(2.6)
	me:SetAttribute("Health", me:GetAttribute("MaxHealth"))
	cpu:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	E.__STEP(0.3)
	put(2.6)
	cpu:SetAttribute("FrozenUntil", 0)
	env.require(sfolder.Combat).Ultimate(cpu, -1)
	for k = 1, 24 do
		E.__STEP(k == 1 and 0.2 or (k < 8 and 0.25 or 0.1))
		if k ~= 5 and k ~= 6 then
			shot(string.format("99_kage_ult_%02d", k))
		end
	end
	E.__STEP(2.5)
	for _, move in ipairs({ "Low", "Sweep", "Launch", "DashHit", "Air", "Spike" }) do
		put(3.4)
		E.__STEP(0.3)
		local Cb = env.require(sfolder.Combat)
		local air = move == "Air" or move == "Spike"
		put(2.6)
		if air then
			rc.CFrame = rc.CFrame + E.Vector3.new(0, 4, 0)
			cpu.Humanoid.FloorMaterial = E.Enum.Material.Air
		end
		cpu:SetAttribute("FrozenUntil", 0)
		if move == "Sweep" or move == "Launch" or move == "Spike" then
			Cb.Heavy(cpu, -1, move == "Sweep" and "Down" or move == "Launch" and "Up" or nil)
		else
			if move == "DashHit" then
				Cb.Dodge(cpu, -1)
				E.__STEP(DuelConfig.Combat.DashCancel + 0.02)
			end
			Cb.Attack(cpu, -1, move == "Low", move == "DashHit")
		end
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
		print("DEBUG", move, cpu:GetAttribute("Move"), cpu:GetAttribute("Action"))
		E.__STEP(DuelConfig.Moves[move].Startup + 0.02)
		shot("99_kage_move_" .. move)
		cpu.Humanoid.FloorMaterial = E.Enum.Material.Wood
		me:SetAttribute("Health", me:GetAttribute("MaxHealth"))
		E.__STEP(1.2)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
	E.__STEP(2)
end)
scene("skins", function()
	local ProfileS = env.require(sfolder.Profile)
	local pd = ProfileS.Get(p1)
	go("Main")
	go("Select")
	local selS = MenuS.Screens.Select
	local strip = p1.PlayerGui.DuelMenu.Select.Stage.Skins
	for _, n in ipairs({ 1, 12 }) do
		local CSs = env.require(cfolder.CharacterSelect)
		local skin = CSs.SkinFor(n)
		if not skin then
			print("DEBUG no uploaded skin for fighter " .. n)
		end
		if skin then
			pd.Owned[skin.Id] = true
			send(p1, "GetProfile")
			selS:SetCursor(n)
			E.__STEP(4)
			shot("82_skins_" .. DuelConfig.Roster[n].Name:lower() .. "_default")
			strip.Swatch2.Activated:Fire()
			E.__STEP(1.5)
			shot("82_skins_" .. DuelConfig.Roster[n].Name:lower() .. "_worn")
		end
	end
	-- the match: the worn skin on the versus screen, the HUD's portrait and the results
	go("Main")
	E.__STEP(DuelConfig.PickCooldown + 0.2)
	send(p1, "VsCpu", 1, "Easy", 12, "LanternShrine")
	E.__STEP(1.2)
	shot("82_skins_versus")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.5)
	shot("82_skins_hud")
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
end)
scene("emote wheel", function()
	local ProfileS = env.require(sfolder.Profile)
	local pd = ProfileS.Get(p1)
	pd.Owned.EmoteHeart, pd.Owned.EmoteFire, pd.Owned.EmoteStar = true, true, true
	pd.Equipped.Wheel = nil
	send(p1, "GetProfile")
	go("Main")
	E.__STEP(DuelConfig.PickCooldown + 0.2)
	send(p1, "VsCpu", 1, "Easy", 3, "LanternShrine")
	for _ = 1, 120 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	local EW = env.require(cfolder.EmoteWheel)
	EW.Press()
	EW.Scroll(1)
	EW.Scroll(1)
	E.__STEP(0.2)
	shot("83_emote_wheel")
	EW.Close()
	E.__VIEWPORT(852, 393)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(852, 393)
	E.__STEP(0.3)
	EW.Press()
	E.__STEP(0.2)
	shot("83_emote_wheel_phone")
	EW.Close()
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	E.__STEP(0.3)
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
end)
scene("entrances", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	go("Main")
	local R = DuelConfig.Rounds
	for _, pair in ipairs({ { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 }, { 13, 14 }, { 15, 16 }, { 17, 1 } }) do
		E.__STEP(DuelConfig.PickCooldown + 0.2)
		send(p1, "VsCpu", pair[1], "Easy", pair[2], "LanternShrine")
		local elapsed = 0.1 -- (send steps 0.1 s)
		local tag = string.format("83_entrance_%s_%s", DuelConfig.Roster[pair[1]].Name:lower(), DuelConfig.Roster[pair[2]].Name:lower())
		for k, at in ipairs({ 0.25, 0.6, 1.0, 1.5, 2.3 }) do
			E.__STEP(R.VersusTime + at - elapsed)
			elapsed = R.VersusTime + at
			shot(tag .. "_" .. k)
		end
		send(p1, "Leave")
		E.__STEP(DuelConfig.PickCooldown + 1)
	end
end)

scene("cutscenes", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	local TS, Cs, Scn = env.require(cfolder.TitleScreen), env.require(cfolder.Cutscene), env.require(cfolder.Scenes)
	TS.Close()
	TS.WasSeen = false
	local g = p1.PlayerGui
	g.DuelMenu.Enabled = false
	local boot = assert(loadstring(DUEL_FIRST["DuelLoading.client"], "DuelLoading"))
	setfenv(boot, setmetatable({ script = g }, { __index = env, __newindex = env }))
	for _, v in ipairs({ { 1920, 1080, "" }, { 844, 390, "_phone" } }) do
		E.__VIEWPORT(v[1], v[2])
		boot()
		g.DuelLoading:SetAttribute("Progress", 0.6)
		E.__STEP(1.5)
		shot("93_loading" .. v[3])
		g.DuelLoading:SetAttribute("Done", true)
		E.__STEP(0.6)
	end
	E.__VIEWPORT(1920, 1080)
	TS.Play(g)
	local at = 0
	for i, t in ipairs({ 0.25, 0.5, 0.82, 1.45, 2.6 }) do
		E.__STEP(t - at)
		at = t
		shot("93_title_" .. i)
	end
	E.__VIEWPORT(844, 390)
	E.__STEP(0.5)
	shot("93_title_phone")
	E.__VIEWPORT(1920, 1080)
	TS.Close()
	g.DuelMenu.Enabled = true
	go("Main")
	E.__STEP(DuelConfig.PickCooldown + 0.2)
	send(p1, "VsCpu", 1, "Easy", 9, "LanternShrine")
	at = 0.1
	for i, t in ipairs({ 0.2, 0.42, 1.0, 1.3, 1.6, 2.6, 3.1, 3.3 }) do
		E.__STEP(t - at)
		at = t
		shot("93_versus_" .. i)
	end
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + 0.5 - at)
	shot("93_round")
	for _ = 1, 200 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(1 / 60)
	end
	E.__STEP(0.15)
	shot("93_fight")
	E.__STEP(0.6)
	local MMs = env.require(sfolder.MatchManager)
	local inst = MMs.Of(p1)
	local cpu, me = MMs.Cpu(inst), p1.Character
	me.HumanoidRootPart.CFrame = E.CFrame.new(0, me.HumanoidRootPart.Position.Y, 0) + E.Vector3.new(p1:GetAttribute("MatchX") or 0, 0, 0)
	cpu.HumanoidRootPart.CFrame = me.HumanoidRootPart.CFrame + E.Vector3.new(2.2, 0, 0)
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 3)
	me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	send(p1, "Ultimate", 1)
	for _ = 1, 90 do
		if (me:GetAttribute("CineAt") or 0) > 0 then
			break
		end
		E.__STEP(1 / 60)
	end
	at = 0
	for i, t in ipairs({ 0.35, 0.8, 1.2, 1.9, 2.5, 3.3 }) do
		E.__STEP(t - at)
		at = t
		shot("93_ult_" .. i)
	end
	E.__STEP(3)
	cpu.HumanoidRootPart.CFrame = me.HumanoidRootPart.CFrame + E.Vector3.new(1.6, 0, 0)
	cpu:SetAttribute("Health", 1)
	for _ = 1, 40 do
		send(p1, "Attack", 1)
		cpu.HumanoidRootPart.CFrame = me.HumanoidRootPart.CFrame + E.Vector3.new(1.6, 0, 0)
		if mattr("DuelPhase") == "ko" then
			break
		end
		E.__STEP(0.05)
	end
	at = 0
	for i, t in ipairs({ 0.05, 0.42, 0.7, 1.5 }) do
		E.__STEP(t - at)
		at = t
		shot("93_ko_" .. i)
	end
	for _ = 1, 400 do
		if mattr("DuelPhase") == "over" then
			break
		end
		if mattr("DuelPhase") == "fight" then
			cpu:SetAttribute("Health", 0)
			inst.Match:OnKo(cpu, p1.Character)
		end
		E.__STEP(0.25)
	end
	E.__STEP(3)
	shot("93_results")
	local RV = env.require(cfolder.RankView)
	RV.Show({ Tier = 4, Div = 3, From = 299, Up = true })
	at = 0
	for i, t in ipairs({ 0.3, 0.6, 0.85, 1.4 }) do
		E.__STEP(t - at)
		at = t
		shot("93_rank_" .. i)
	end
end)

scene("effects", function()
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", 14, "Easy", 9, "LanternShrine")
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + DuelConfig.Rounds.IntroTime + 0.8)
	local H, FP, PF, FC = env.require(cfolder.HitFx), env.require(cfolder.FxPool), env.require(cfolder.PixelFx), env.require(RS.Duels.FxConfig)
	local inst = env.require(sfolder.MatchManager).Of(p1)
	local me, cpu = p1.Character, env.require(sfolder.MatchManager).Cpu(inst)
	Sparring.SetMode(cpu, "stand")
	local y = DuelConfig.RootHeight()
	me.HumanoidRootPart.CFrame = E.CFrame.new(inst.OriginX - 1.2, y, 0)
	cpu.HumanoidRootPart.CFrame = E.CFrame.new(inst.OriginX + 1.2, y, 0)
	E.__STEP(0.2)
	for i, k in ipairs({ "Light", "Heavy", "Counter", "Block", "Perfect", "Grab" }) do
		H.Draw(k, cpu.HumanoidRootPart.Position + E.Vector3.new(-0.9, 0.6, 0), -1, E.Color3.fromRGB(255, 168, 62), ({ 4, 13, 18, 1, 0, 0 })[i])
		E.__STEP(0.09)
		shot("94_hit_" .. k)
		E.__STEP(0.9)
	end
	-- every trail at once, over the stage
	for i, r in ipairs(DuelConfig.Roster) do
		local x = inst.OriginX - 9 + ((i - 1) % 6) * 3.6
		FP.Play(E.Vector3.new(x, y + 5.5 - math.floor((i - 1) / 6) * 3.2, 0), PF.Trail("Slash", FC.Fighters[r.Name].Trail), r.Accent, { Fps = 24 })
		if i % 6 == 0 or i == 17 then
			E.__STEP(0.1)
			shot("94_trails_" .. math.floor((i - 1) / 6))
			E.__STEP(0.4)
		end
	end
	send(p1, "Dodge", -1)
	E.__STEP(0.17)
	shot("94_dash")
	E.__STEP(0.8)
	local MF = env.require(cfolder.MoveFx)
	MF.Floor(inst.OriginX - 5, 0, FC.Move.HardLand)
	MF.Crack(inst.OriginX - 5, 0)
	MF.Floor(inst.OriginX, 0, FC.Move.Jump)
	MF.Floor(inst.OriginX + 5, 0, FC.Move.Dash)
	env.require(cfolder.ArenaView).React("Ult", 0, E.Color3.fromRGB(255, 168, 62))
	E.__STEP(0.13)
	shot("94_floor")
end)

scene("fair play windows", function()
	local RB = env.require(cfolder.RewardBox)
	local RP = env.require(cfolder.ReportScreen)
	local CF = env.require(cfolder.Confirm)
	RP.Net("People", { List = { { Id = 1, Name = "Saiyanbossman" }, { Id = 2, Name = "PixelKid99" }, { Id = 3, Name = "LongNamedPlayer_20" } } })
	RP.Show()
	RP.Target, RP.Category = 1, "Leaving"
	E.__STEP(0.1)
	shot("84_report")
	RP.Close()
	go("Main")
	E.__STEP(2)
	MenuS.Screens.Main:SetCursor(11)
	E.__STEP(0.3)
	shot("84_home")
	local FB, over = env.require(cfolder.FeedbackScreen), p1.PlayerGui.DuelOver
	FB.Show()
	FB.Kind = "Idea"
	over.Feedback.Box.Note.Text = "A tournament with eight players, a bracket and a big final would be great. Also let me pick the music."
	E.__STEP(0.1)
	shot("84_feedback")
	FB.Close()
	E.__VIEWPORT(844, 390)
	E.__STEP(0.6)
	go("Main")
	shot("84_phone_home")
	FB.Show()
	E.__STEP(0.3)
	shot("84_phone_feedback")
	FB.Close()
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.6)
	CF.Ask({ Title = "LEAVE THE MATCH?", Text = "LEAVING NOW COUNTS AS A LOSS AND GIVES A 5-MINUTE COOLDOWN. LEAVE?", Yes = "LEAVE", No = "KEEP FIGHTING" }, function() end)
	E.__STEP(0.1)
	shot("84_confirm")
	for _, t in ipairs({ { "Reward", "+150 COINS: MISSION DONE" }, { "Good", "SAIYANBOSSMAN JOINED YOUR PARTY" }, { "Warn", "YOU ARE IN A FIGHT. FINISH IT FIRST" }, { "Bad", "NOT ENOUGH COINS" } }) do
		env.require(cfolder.Toast).Show(t[2], 3, t[1])
		E.__STEP(0.3)
		shot("84_toast_" .. t[1]:lower())
	end
	CF.Close()
end)

scene("ranked", function()
	env.require(sfolder.Profile).Get(p1).TutorialDone = true
	env.require(sfolder.Profile).Changed(p1)
	E.__STEP(0.2)
	local RS2 = env.require(cfolder.RankScreen)
	local RV = env.require(cfolder.RankView)
	local BS = env.require(cfolder.BoardScreen)
	local Fd = { Season = 1, First = { Bronze = true, Silver = true }, One = { Tier = 4, Div = 2, In = 46, Rp = 1046, Placed = 0, Wins = 31, Losses = 22, Best = 5, Shield = 2 }, Two = { Tier = 0, Div = 0, In = 0, Rp = 0, Placed = 3, Wins = 1, Losses = 1, Best = 0, Shield = 0 } }
	Menu.Go("Rank", "Play")
	RS2.Apply({ Rank = Fd, Owned = { BorderRankBronze = true, BorderRankSilver = true } })
	RS2.Cursor = 5
	E.__STEP(1.4)
	RS2.Apply(RS2.Data)
	E.__STEP(0.1)
	shot("85_rank")
	Menu.Go("Boards")
	E.__STEP(0.6)
	local rows = {}
	for i = 1, 24 do
		rows[i] = { Rank = i, UserId = 5000 + i, Name = ({ "Saiyanbossman", "PixelKid99", "LongNamedPlayer_20", "Mira" })[i % 4 + 1], Value = 2600 - i * 97, Rate = 71 - i, Fighter = DuelConfig.Roster[i % 17 + 1].Name }
	end
	BS.Apply({ Id = "Ranked1", Rows = rows, Mine = 1046, MyRank = 212, Depth = 500 })
	E.__STEP(0.1)
	shot("85_boards")
	Menu.Go("Main")
	RV.Show({ Ladder = "One", Up = true, Won = true, From = 1190, To = 1212, Delta = 22, Tier = 5, Div = 3, First = { Coins = 700, Items = { "BorderRankGold" } } })
	E.__STEP(1.6)
	shot("85_rankup")
	RV.Close()
end)

scene("tutorial", function()
	local TT = env.require(cfolder.Tutorial)
	go("Main")
	Menu.StartTutorial()
	E.__STEP(1.6)
	shot("86_tut_move")
	local LS = env.require(sfolder.Lessons)
	local st = LS.Of(p1)
	st.Step, st.Next = 4, 0
	E.__STEP(1.4)
	shot("86_tut_ult")
	st.Step, st.Next = 6, 0
	E.__STEP(1.4)
	shot("86_tut_done")
	TT.Stop()
end)

-- PHONES (brief v3 Part 19): every screen on the smallest phone we support, 640 x 360
scene("season", function()
	env.require(cfolder.RankView).Close()
	for _, it in ipairs(DuelConfig.Cosmetics.Items) do -- (the skins as they look once uploaded: ids of tests/shots.py)
		if it.Kind == "Skin" and it.Season then
			it.Sheets = { 990000 + it.Fighter }
		end
	end
	seasonOn(6400, false)
	go("Season")
	E.__STEP(0.8)
	shot("98_season")
	local SeasonC = env.require(cfolder.SeasonScreen)
	for name, at in pairs({ ko = { 9, "Premium" }, plate = { 17, "Premium" }, skin25 = { 25, "Premium" }, emote = { 28, "Free" }, skin50 = { 50, "Premium" }, pose = { 13, "Premium" } }) do
		SeasonC.Select(at[1], at[2], true)
		SeasonC.ScrollTo(at[1], true)
		E.__STEP(0.7)
		shot("98_season_" .. name)
	end
	seasonOn(26400, true)
	SeasonC.ScrollTo(24, true)
	SeasonC.Refresh()
	shot("98_season_premium")
	go("Main")
end)
scene("small phone", function() -- shot("92_...")
	touchDevice({ "small phone", 640, 360, "92_" })
end)
scene("phone", function() -- shot("93_...")
	touchDevice({ "phone", 852, 393, "93_", { 59, 0, 59, 21, 58 } })
end)
scene("long phone", function() -- shot("94_...")
	touchDevice({ "long phone", 932, 430, "94_" })
end)
scene("tablet", function() -- shot("95_...")
	touchDevice({ "tablet", 1180, 820, "95_" })
end)

scene("wide versus", function() -- a wide window: the cards and both fighters
	for _, size in ipairs({ { 2079, 945, "wide" }, { 852, 393, "phone" }, { 1024, 768, "tall" }, { 1600, 900, "std" } }) do
		for _, p in ipairs(Players:GetPlayers()) do
			Net.OnServerEvent:Fire(p, "Leave")
		end
		E.__VIEWPORT(size[1], size[2])
		E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(size[1], size[2])
		E.__STEP(DuelConfig.PickCooldown + 1)
		go("Main")
		if size[3] == "std" then
			go("Select", "cpuvs")
			local sc = MenuS.Screens.Select
			sc:SetCursor(15)
			E.__STEP(0.8)
			sc:Tap(14)
			E.__STEP(1 / 60)
			sc:Tap(14)
			E.__STEP(0.4)
			shot("96_quickpick")
			E.__STEP(1.5)
			go("Main")
		end
		send(p1, "VsCpu", 16, "Normal", 9, "LanternShrine")
		E.__STEP(2.6)
		shot("96_versus_" .. size[3])
	end
end)

scene("kodi new art", function() -- the sheet not uploaded yet, put in here as if it were
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[1]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980001, 980101, 980201, 980301 } or V2.New
	env.require(RS.Duels.SpriteSet).Reset()
	local Pics = DuelConfig.Art.Pictures[1]
	local picWas = Pics.Id
	Pics.Id = picWas > 0 and picWas or 985001
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Normal", 9, "LanternShrine")
	E.__STEP(1.7)
	shot("97_kodi_versus")
	for k = 1, 60 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
		if k > 5 and k < 20 then
			shot(string.format("97_kodi_intro_%02d", k))
		end
	end
	E.__STEP(0.3)
	local me = p1.Character
	local inst = MMs.Of(p1)
	local cpu = MMs.Cpu(inst)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local function put(gap)
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
		rc.CFrame = r0.CFrame + E.Vector3.new(gap, 0, 0)
		r0.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	put(9)
	E.__STEP(1.2)
	put(9)
	InputS.Press("Right")
	InputS.Release("Right")
	InputS.Press("Right")
	for k = 1, 4 do
		for _ = 1, 5 do
			r0.AssemblyLinearVelocity = E.Vector3.new(DuelConfig.Combat.RunSpeed or 20, 0, 0)
			E.__STEP(1 / 60)
		end
		shot("97_kodi_run_" .. k)
	end
	InputS.Release("Right")
	put(2.2)
	E.__STEP(0.5)
	InputS.Press("Down")
	E.__STEP(0.3)
	InputS.Press("Block")
	E.__STEP(0.3)
	shot("97_kodi_lowblock")
	InputS.Release("Block")
	InputS.Release("Down")
	E.__STEP(0.5)
	put(1.6)
	cpu:SetAttribute("FrozenUntil", 0)
	env.require(sfolder.Combat).Throw(cpu, -1)
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 5)
	for k = 1, 9 do
		E.__STEP(k == 1 and 0.16 or 0.12)
		shot("97_kodi_thrown_" .. k)
	end
	put(6)
	E.__STEP(2.5)
	-- her attacks: { picture name, key held, key pressed }
	local floor = r0.CFrame
	for _, m in ipairs({ { "heavy", nil, "Heavy" }, { "launch", "Up", "Heavy" }, { "low", "Down", "Light" }, { "sweep", "Down", "Heavy" }, { "grab", nil, "Grab" }, { "rush", nil, "Ability1" }, { "roar", nil, "Ability2" }, { "ult", nil, "Ultimate" } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0) -- (no ultimate over the pictures)
		end
		r0.CFrame = floor -- (this world has no floor to fall back on after the launcher's hop)
		me.Humanoid.FloorMaterial = E.Enum.Material.Wood
		put(m[1] == "grab" and 1.6 or 2.8)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.4)
		if m[2] then
			InputS.Press(m[2])
			E.__STEP(0.15)
		end
		InputS.Press(m[3])
		InputS.Release(m[3])
		for k = 1, m[1] == "ult" and 24 or (m[1] == "grab" or m[1] == "rush") and 9 or 6 do
			E.__STEP(m[1] == "ult" and (k < 8 and 0.25 or 0.1) or 0.08)
			shot("97_kodi_" .. m[1] .. "_" .. k)
		end
		if m[2] then
			InputS.Release(m[2])
		end
		E.__STEP(1.5)
	end
	cpu:SetAttribute("Health", 0)
	inst.Match:OnKo(cpu, me)
	E.__STEP(1.6)
	shot("97_kodi_ko_won")
	E.__STEP(DuelConfig.Rounds.KoTime)
	for _ = 1, 100 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	me:SetAttribute("Health", 0)
	inst.Match:OnKo(me, cpu)
	E.__STEP(1.6)
	shot("97_kodi_ko_lost")
	V2.New, Pics.Id = was, picWas
	env.require(RS.Duels.SpriteSet).Reset()
	E.__STEP(2)
end)

scene("marlo new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[7]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980007, 980107, 980207 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 7, "Normal", 9, "LanternShrine")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
	end
	E.__STEP(0.3)
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 9, 0.12 }, { "e", "Ability2", 8, 0.08 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(2.8, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98m_marlo_%s_%02d", m[1], k))
		end
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("odo new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[4]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980004, 980104, 980204 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 4, "Normal", 9, "OldWood")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
	end
	E.__STEP(0.3)
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 12, 0.06 }, { "e", "Ability2", 8, 0.08 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(m[1] == "q" and 8 or 2.8, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98o_odo_%s_%02d", m[1], k))
		end
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("brakka new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[5]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980005, 980105, 980205 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 5, "Normal", 9, "OldWood")
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
	end
	E.__STEP(0.3)
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 12, 0.06 }, { "e", "Ability2", 8, 0.08 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(2.8, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98p_brakka_%s_%02d", m[1], k))
		end
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("aurel new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[12]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980012, 980112, 980212 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 12, "Normal", 9, "SunwingKeep")
	local intro = 0
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
		if mattr("DuelPhase") == "intro" and DuelConfig.Now() - mattr("DuelPhaseAt") > DuelConfig.Rounds.VersusTime then
			intro = (intro or 0) + 1
			shot(string.format("98q_aurel_intro_%02d", intro))
		end
	end
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
	E.__STEP(1)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 14, 0.05 }, { "e", "Ability2", 8, 0.08 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(m[1] == "q" and 7 or 2.8, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98q_aurel_%s_%02d", m[1], k))
		end
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

-- MATCHMAKING and the match's big moments: shot("84_...")
scene("queue box", function()
	E.__VIEWPORT(1920, 1080)
	go("Main")
	E.__STEP(DuelConfig.PickCooldown + 1)
	forgive()
	Net.OnServerEvent:Fire(p1, "Queue", "Casual1", 9)
	E.__STEP(2.5)
	shot("84_queue_panel")
	E.__STEP(6)
	shot("84_queue_pill")
	E.__STEP(24)
	shot("84_queue_offer")
	send(p1, "QueueCpu")
	E.__STEP(0.9)
	shot("84_queue_found")
	E.__VIEWPORT(844, 390)
	E.__STEP(0.3)
	shot("84_queue_found_phone")
	E.__VIEWPORT(1920, 1080)
	E.__STEP(3)
	p1:SetAttribute("AfkAt", DuelConfig.Now() + 9)
	E.__STEP(0.1)
	shot("84_queue_away")
	p1:SetAttribute("AfkAt", 0)
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(1)
end)
scene("moments", function()
	local Scn, Cut = env.require(cfolder.Scenes), env.require(cfolder.Cutscene)
	E.__VIEWPORT(1920, 1080)
	local gui = E.Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder = "Moments", true, 90
	gui.Parent = p1.PlayerGui
	local function who(id, name)
		local r = DuelConfig.Roster[id]
		return { Id = id, Name = r.Name, Title = r.Title:upper(), Accent = r.Accent, Dark = r.Accent:Lerp(DuelConfig.Ui.Ink, 0.62), Who = name, Motif = r.Kit.UltFx, C1 = r.Kit.UltColor, C2 = r.Kit.UltColor2, Tier = 4, RankText = "GOLD II  1240 RP" }
	end
	local P = { who(9, "Kai"), who(12, "Longest_Name_Player1"), who(5, "CPU"), who(14, "Mina") }
	local function at(name, ctx, times, pre)
		local s = Cut.Build(gui, Scn[name], 40)
		Cut.Bind(s, ctx)
		for i, t in ipairs(times) do
			for k = 6, 0, -1 do
				Cut.At(s, math.max(0, t - k / 30))
				E.__STEP(1 / 30)
			end
			Cut.At(s, t)
			shot("84_m_" .. (pre or "") .. name:lower() .. "_" .. i)
		end
		Cut.Hide(s)
	end
	at("Versus", { P = P, Rival = "One glacier. Two claims.", Map = "THE SHATTERED REALM" }, { 0.3, 1.1, 1.4, 2.6 })
	at("Versus4", { P = P, Map = "MOONLIT SHRINE" }, { 1.1, 2.6 })
	E.__VIEWPORT(844, 390)
	at("Versus", { P = P, Rival = "One glacier. Two claims.", Map = "THE SHATTERED REALM" }, { 2.6 }, "phone_")
	at("Versus4", { P = P, Map = "THE SHATTERED REALM" }, { 2.6 }, "phone_")
	at("Round", { Text = "ROUND 2" }, { 0.8 }, "phone_")
	at("Ko", { Text = "K.O.", Sub = "KODI TAKES THE ROUND", Winner = { Id = 9, Side = -1 }, Loser = { Id = 5, Side = 1 } }, { 1.2 }, "phone_")
	E.__VIEWPORT(1920, 1080)
	at("Round", { Text = "ROUND 1" }, { 0.3, 0.8 })
	at("Final", { Text = "FINAL ROUND" }, { 0.5 })
	at("Fight", {}, { 0.12, 0.3 })
	at("Ko", { Text = "K.O.", Sub = "KODI TAKES THE ROUND", Winner = { Id = 9, Side = -1 }, Loser = { Id = 5, Side = 1 } }, { 0.7, 1.5 })
	at("Perfect", { Text = "PERFECT", Sub = "KODI TAKES THE ROUND" }, { 0.7 })
	at("Time", { Text = "TIME", Sub = "KODI TAKES THE ROUND" }, { 0.5 })
	at("Draw", { Text = "DRAW", Sub = "NO ONE TAKES IT" }, { 1.5 })
	gui:Destroy()
end)

scene("tesshin new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[15]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980015, 980115, 980215 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 15, "Normal", 9, "LanternShrine")
	local intro = 0
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
		if mattr("DuelPhase") == "intro" and DuelConfig.Now() - mattr("DuelPhaseAt") > DuelConfig.Rounds.VersusTime then
			intro = (intro or 0) + 1
			shot(string.format("98r_tesshin_intro_%02d", intro))
		end
	end
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
	E.__STEP(1)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 14, 0.05 }, { "e", "Ability2", 14, 0.05 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(m[1] == "e" and 6 or 2.8, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 2) -- (the cast frees the dummy: it would dodge)
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98r_tesshin_%s_%02d", m[1], k))
		end
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("grimhold new moves", function() -- his new art as if it were uploaded, and what his moves leave behind
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[14]
	local was = V2.New
	V2.New = V2.New[1] == 0 and { 980014, 980114, 980214 } or V2.New -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 14, "Normal", 9, "LanternShrine")
	local intro = 0
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
		if mattr("DuelPhase") == "intro" and DuelConfig.Now() - mattr("DuelPhaseAt") > DuelConfig.Rounds.VersusTime then
			intro = (intro or 0) + 1
			shot(string.format("98s_grimhold_intro_%02d", intro))
		end
	end
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
	E.__STEP(1)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 16, 0.05 }, { "e", "Ability2", 14, 0.05 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(m[1] == "e" and 3.4 or 2.6, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 2) -- (the cast frees the dummy: it would dodge)
		for k = 1, m[3] do
			if m[1] == "q" and k == 5 then -- (someone has to hit the anvil)
				cpu:SetAttribute("FrozenUntil", 0)
				env.require(sfolder.Combat).Attack(cpu, -1)
				cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 2)
			end
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98s_grimhold_%s_%02d", m[1], k))
		end
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6) -- (or it hits him while his cooldown runs)
		E.__STEP(3)
	end
	V2.New = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("sumi new moves", function() -- her art as if it were uploaded: the hand, the blast and the second body
	E.__VIEWPORT(1600, 900)
	E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1600, 900)
	local V2 = DuelConfig.Art.V2[10]
	local was = V2.Sheets
	V2.Sheets = V2.Sheets[1] == 0 and { 980010, 980110, 980210, 980310 } or V2.Sheets -- (made-up ids only until the real ones are set)
	env.require(RS.Duels.SpriteSet).Reset()
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 10, "Normal", 9, "LanternShrine")
	local intro = 0
	for _ = 1, 80 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.2)
		if mattr("DuelPhase") == "intro" and DuelConfig.Now() - mattr("DuelPhaseAt") > DuelConfig.Rounds.VersusTime then
			intro = (intro or 0) + 1
			shot(string.format("98t_sumi_intro_%02d", intro))
		end
	end
	local me = p1.Character
	local cpu = MMs.Cpu(MMs.Of(p1))
	cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
	E.__STEP(1)
	local r0, rc = me.HumanoidRootPart, cpu.HumanoidRootPart
	local floor = r0.CFrame
	for _, m in ipairs({ { "q", "Ability1", 16, 0.05 }, { "e", "Ability2", 14, 0.05 }, { "ult", "Ultimate", 26, 0.12 } }) do
		for _, c in ipairs({ me, cpu }) do
			c:SetAttribute("Health", c:GetAttribute("MaxHealth"))
			c:SetAttribute("Meter", 0)
		end
		r0.CFrame = floor
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6)
		rc.CFrame = floor + E.Vector3.new(m[1] == "ult" and 2.6 or 6, 0, 0)
		if m[1] == "ult" then
			me:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
		E.__STEP(0.3)
		InputS.Press(m[2])
		E.__STEP(1 / 60) -- (a press is only remembered for 0.15 s)
		InputS.Release(m[2])
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 2) -- (the cast frees the dummy: it would dodge)
		for k = 1, m[3] do
			E.__STEP(m[1] == "ult" and k < 8 and 0.28 or m[4])
			shot(string.format("98t_sumi_%s_%02d", m[1], k))
		end
		cpu:SetAttribute("FrozenUntil", DuelConfig.Now() + 6) -- (or it hits her while her cooldown runs)
		E.__STEP(3)
	end
	V2.Sheets = was
	env.require(RS.Duels.SpriteSet).Reset()
end)

scene("first players", function() -- the [OG] tag wherever a name stands
	local BS, NT = env.require(cfolder.BoardScreen), env.require(cfolder.NameTag)
	p1.DisplayName = "PixelKid99"
	p1:SetAttribute("OG", 12)
	local function board()
		go("Boards")
		local rows = {}
		for i, n in ipairs({ "PixelKid99", "Longest_Name_Player1", "Mina", "Kai<3", "Saiyanbossman", "Ren" }) do
			rows[i] = { Rank = i, UserId = i, Value = 40 - i * 3, Name = n, Rate = 70 - i, Fighter = DuelConfig.Roster[i * 2].Name, OG = i ~= 3 and i ~= 5 }
		end
		BS.Tab = "Streak"
		BS.Apply({ Id = "Streak", Name = "STREAK", Rows = rows, Mine = 37, MyRank = 1, Depth = 100 })
		E.__STEP(0.3)
	end
	for _, v in ipairs({ { "", 1920, 1080 }, { "phone_", 844, 390 } }) do
		E.__VIEWPORT(v[2], v[3])
		E.__STEP(0.6)
		go("Main")
		p1:SetAttribute("OGNew", nil)
		p1:SetAttribute("OGNew", true)
		E.__STEP(0.6)
		shot("84_og_" .. v[1] .. "home")
		go("Profile")
		shot("84_og_" .. v[1] .. "profile")
		board()
		shot("84_og_" .. v[1] .. "board")
		go("Main")
	end
	E.__VIEWPORT(1920, 1080)
	send(p1, "PartyCreate")
	go("Party")
	shot("84_og_party")
	send(p1, "PartyLeave")
	go("Main")
	E.__STEP(1)
	send(p1, "VsCpu", 6, "Normal", 3)
	E.__STEP(1)
	for _ = 1, 30 do
		if p1.PlayerGui:FindFirstChild("DuelScenes") and mattr("DuelPhase") == "intro" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(1)
	shot("84_og_versus")
	for _ = 1, 40 do
		E.__STEP(0.25)
		if mattr("DuelPhase") == "fight" then
			break
		end
	end
	shot("84_og_fight")
end)
