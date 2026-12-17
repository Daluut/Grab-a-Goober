--!nocheck
-- Anime Duels smoke test: boots the duel server and a client in one mock world and checks Phase A:
-- the stage, fighter bodies and slots, the arena view, sprites, animation states, facing and input.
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
local modules = {}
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
local function mount(parent, name, tbl)
	local f = E.__inst("Folder")
	f.Name = name
	f.Parent = parent
	local scripts = {}
	for n, src in pairs(tbl) do
		if n:find("%.") then
			scripts[n] = src
		else
			local m = E.__inst("ModuleScript")
			m.Name = n
			m.Parent = f
			modules[m] = { src = src }
		end
	end
	return f, scripts
end
local function run(folder, name, src, class)
	local s = E.__inst(class)
	s.Name = name
	s.Parent = folder
	local fn = assert(loadstring(src, name))
	setfenv(fn, setmetatable({ script = s }, { __index = env, __newindex = env }))
	local co = coroutine.create(fn)
	local ok, err = coroutine.resume(co)
	return ok, err
end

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
	if #errs > 0 then
		FAILS += 1
	end
	table.clear(errs)
end

local RS = E.__service("ReplicatedStorage")
mount(RS, "Duels", DUEL_SHARED)
local DuelConfig = env.require(RS.Duels.DuelConfig)
local Motion = env.require(RS.Duels.Motion)
local Sheet = env.require(RS.Duels.DuelSheet)

-- template parts a fresh Baseplate place has
local bp = E.__inst("Part")
bp.Name = "Baseplate"
bp.Parent = E.workspace

-- SERVER
local sss = E.__service("ServerScriptService")
local sfolder, sscripts = mount(sss, "Duels", DUEL_SERVER)
local ok, err = run(sfolder, "Main", sscripts["Main.server"], "Script")
check(ok, "server script loads" .. (ok and "" or ": " .. tostring(err)))
E.__STEP(0.5)
errors("server boot")
local arena = E.workspace:FindFirstChild("DuelArena")
check(arena and arena:FindFirstChild("Floor") and arena:FindFirstChild("WallL") and arena:FindFirstChild("WallR"), "stage colliders built")
check(arena and math.abs(arena.Floor.Position.Y + arena.Floor.Size.Y / 2 - DuelConfig.Arena.FloorY) < 1e-6, "floor top is at FloorY")
local wallFace = arena.WallR.Position.X - arena.WallR.Size.X / 2
check(math.abs(wallFace - (DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "right wall stops a fighter centre at HalfWidth")
check(E.workspace:FindFirstChild("Baseplate") == nil, "template baseplate removed")
check(E.workspace.Gravity == DuelConfig.Move.Gravity, "duel gravity set")
check(E.__service("Players").CharacterAutoLoads == false, "Roblox avatars are not spawned")

local Players = E.__service("Players")
local function addPlayer(name, id)
	local p = E.__inst("Player")
	p.Name = name
	p.DisplayName = name
	p.UserId = id
	local pg = E.__inst("PlayerGui")
	pg.Name = "PlayerGui"
	pg.Parent = p
	local ps = E.__inst("PlayerScripts")
	ps.Name = "PlayerScripts"
	ps.Parent = p
	p.Parent = Players
	table.insert(E.__players, p)
	Players.PlayerAdded:Fire(p)
	E.__STEP(0.2)
	return p
end
local p1 = addPlayer("Kai", 1)
local p2 = addPlayer("Ren", 2)
local p3 = addPlayer("Watcher", 3)
check(p1:GetAttribute("Slot") == 0 and p2:GetAttribute("Slot") == 0 and p1.Character == nil, "players arrive on the home screen with no body")
local Net = RS.Duels:FindFirstChild("Net")
check(Net and Net:IsA("RemoteEvent"), "duel remote made by the server")
local function send(p, ...)
	Net.OnServerEvent:Fire(p, ...)
	E.__STEP(0.1)
end
send(p1, "Pick", 99)
send(p1, "Pick", "1")
send(p1, "Pick", 1.5)
send(p1, "Pick", 0)
send(p1, "Nonsense", 1)
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "bad picks are refused")
send(p1, "Pick", 1)
send(p2, "Pick", 4)
send(p3, "Pick", 3)
check(p1:GetAttribute("Slot") == 1 and p2:GetAttribute("Slot") == 2 and p3:GetAttribute("Slot") == 0, "two fighters take slots 1 and 2, the third queues")
local c1, c2 = p1.Character, p2.Character
check(c1 and c1:GetAttribute("FighterId") == 1 and c2:GetAttribute("FighterId") == 4, "bodies carry the picked fighter")
check(p3.Character == nil and p3:GetAttribute("Fighter") == 3, "the queued player has no body yet but keeps their pick")
check(c1 and c1:GetAttribute("Fighter") and c1.PrimaryPart and c1:FindFirstChildOfClass("Humanoid"), "fighter body has a root and a Humanoid")
local r1 = c1.HumanoidRootPart
check(math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6 and r1.Position.Z == 0, "slot 1 spawns on its mark on the 2D plane")
check(math.abs(r1.Position.Y - DuelConfig.RootHeight()) < 1e-6, "feet start on the floor")
local hum = c1.Humanoid
check(hum.AutoRotate == false and hum.WalkSpeed == DuelConfig.Move.WalkSpeed and math.abs(hum.JumpPower - DuelConfig.JumpPower()) < 1e-6, "humanoid tuned for the duel")
check(math.abs(DuelConfig.JumpPower() ^ 2 / (2 * DuelConfig.Move.Gravity) - DuelConfig.Move.JumpHeight) < 1e-6, "jump power reaches JumpHeight")
check(r1.CollisionGroup == "Fighters", "fighters pass through each other")
check(c1:GetAttribute("Face") == 1 and c2:GetAttribute("Face") == -1, "starting facing")
-- the server pulls a body that drifted off the plane, out of the walls or below the stage back
r1.CFrame = E.CFrame.new(40, 3, 2)
E.__STEP(0.1)
check(r1.Position.Z == 0 and r1.Position.X <= DuelConfig.Arena.HalfWidth, "server keeps the body on the plane and inside the walls")
r1.CFrame = E.CFrame.new(0, -50, 0)
E.__STEP(0.1)
check(math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6 and r1.Position.Y > 0, "fell out: back on the spawn")
-- picking again while in swaps the fighter in place; picks are rate limited
E.__STEP(0.5)
send(p1, "Pick", 2)
check(p1:GetAttribute("Slot") == 1 and p1.Character:GetAttribute("FighterId") == 2, "re-pick swaps fighter, same slot")
send(p1, "Pick", 5)
check(p1.Character:GetAttribute("FighterId") == 2, "picks too fast are ignored")
E.__STEP(0.5)
send(p1, "Pick", 1)
c1 = p1.Character
r1 = c1.HumanoidRootPart
-- a fighter leaves: the queued player steps in as the fighter they picked
Players.PlayerRemoving:Fire(p2)
E.__STEP(0.2)
check(p3:GetAttribute("Slot") == 2 and p3.Character ~= nil and p3.Character:GetAttribute("FighterId") == 3, "queued player takes the free slot")
errors("server")

-- MOTION RULES
local s = Motion.State(nil, true, 0, 0, 0)
check(s.Name == "idle", "standing still = idle")
s = Motion.State(s, true, 5, 0, 0.1)
check(s.Name == "walk", "moving = walk")
s = Motion.State(s, false, 5, 20, 0.2)
check(s.Name == "jump", "rising = jump")
s = Motion.State(s, false, 5, -1, 0.3)
check(s.Name == "jump", "jump pose held through the apex")
s = Motion.State(s, false, 5, -10, 0.4)
check(s.Name == "fall", "dropping = fall")
s = Motion.State(s, true, 0, 0, 0.5)
check(s.Name == "land", "touching down = land")
check(Motion.State(s, true, 0, 0, 0.55).Name == "land", "land holds for LandTime")
check(Motion.State(s, true, 0, 0, 0.5 + DuelConfig.LandTime + 0.01).Name == "idle", "then idle")
check(Motion.Facing(0, -5, 4, 1) == -1, "moving away from the opponent: faces the way it moves")
check(Motion.Facing(0, 0, 4, -1) == 1, "standing still: turns to the opponent")
check(Motion.Facing(0, -5, nil, 1) == -1, "alone: faces the way it moves")
check(Motion.Facing(0, 0, nil, -1) == -1, "alone and still: keeps facing")
check(Motion.Grounded(0.05, 0) and not Motion.Grounded(1, 0) and not Motion.Grounded(0, 10), "grounded test")

-- CLIENT (as player 1)
E.__shared.CLIENT_PLAYER = p1
Players.LocalPlayer = p1
local cam = E.workspace.CurrentCamera
cam.ViewportSize = E.Vector2.new(1920, 1080)
local cfolder, cscripts = mount(p1.PlayerScripts, "Duels", DUEL_CLIENT)
ok, err = run(cfolder, "Main", cscripts["Main.client"], "LocalScript")
check(ok, "client script loads" .. (ok and "" or ": " .. tostring(err)))
E.__STEP(0.5)
errors("client boot")
local view = E.workspace:FindFirstChild("ArenaView")
check(view and view:FindFirstChild("Sky") and view:FindFirstChild("Shrine") and view:FindFirstChild("Platform"), "arena drawn as three layers")
for _, n in ipairs({ "Sky", "Shrine", "Platform" }) do
	local part = view[n]
	local gui = part:FindFirstChild("Canvas")
	local wpx = part.Size.X * gui.PixelsPerStud
	check(math.abs(wpx - DuelConfig.Arena.Sky[3]) < 1e-3, n .. ": one GUI pixel per art pixel (" .. wpx .. ")")
	check(part.Position.Z < 0, n .. " sits behind the fighters")
end
check(view.Sky.Position.Z < view.Shrine.Position.Z and view.Shrine.Position.Z < view.Platform.Position.Z, "layers ordered sky, shrine, platform")
-- the platform's feet row lands on y = 0 on screen: project it through the camera
local CameraRig = env.require(cfolder.CameraRig)
local v = CameraRig.View()
local plat = view.Platform
local k = (v.Distance - plat.Position.Z) / v.Distance
local rowY = plat.Position.Y + plat.Size.Y / 2 - DuelConfig.Arena.FeetRow * DuelConfig.Pixel * k
local onScreen = v.CenterY + (rowY - v.CenterY) / k
check(math.abs(onScreen - DuelConfig.Arena.FloorY) < 1e-6, "platform's feet row appears exactly at the floor height")
check(cam.CameraType == E.Enum.CameraType.Scriptable and cam.FieldOfView == DuelConfig.Camera.FieldOfView, "fixed side camera")
local halfW = v.Height / 2 * (1920 / 1080)
check(halfW >= DuelConfig.Arena.HalfWidth + 1, "whole stage visible at 16:9")
cam.ViewportSize = E.Vector2.new(1024, 768)
local v43 = CameraRig.View()
check(v43.Height / 2 * (1024 / 768) >= DuelConfig.Arena.HalfWidth + 1, "whole stage visible at 4:3")
cam.ViewportSize = E.Vector2.new(1920, 1080)
E.__STEP(0.1)
errors("arena view")

-- sprites
local spr = r1:FindFirstChild("Sprite")
check(spr and spr:IsA("BillboardGui") and spr.LightInfluence == 0, "fighter 1 drawn as a sprite billboard")
local img = spr and spr:FindFirstChild("Frame")
check(img and img.ResampleMode == E.Enum.ResamplerMode.Pixelated, "pixelated sprite")
local ch = Sheet.Fighters[c1:GetAttribute("FighterId")]
check(img.Image == "rbxassetid://" .. DuelConfig.Art.Sheets[ch.Sheet], "fighter 1 uses its fighter's sheet")
local ch2 = Sheet.Fighters[p3.Character:GetAttribute("FighterId")]
check(ch ~= ch2, "the two sides play their own picks")
check(#DuelConfig.Roster == #Sheet.Fighters, "a roster entry for every drawn fighter")
for n, f in ipairs(Sheet.Fighters) do
	check(f.Show and f.Show.Head.X >= 0 and f.Show.Head.X + f.Show.Head.Size <= Sheet.Showcase.W and f.Show.Start + Sheet.Showcase.Frames <= Sheet.Showcase.Cols * math.floor(1024 / Sheet.Showcase.H), "fighter " .. n .. " has detailed showcase art")
	check(f.Head and f.Head.X >= 0 and f.Head.Y >= 0 and f.Head.X + f.Head.Size <= Sheet.FrameW, "fighter " .. n .. " has a portrait square")
	for _, a in ipairs({ "idle", "walk", "walkback", "jump", "fall", "land", "attack", "block", "dodge", "hurt", "knockback", "victory", "defeat" }) do
		check(f.Anims[a] ~= nil and #f.Anims[a].Frames > 0, "fighter " .. n .. " has " .. a)
	end
	check(f.Start + 2 * f.Count <= Sheet.Cols * math.floor(1024 / Sheet.FrameH), "fighter " .. n .. " fits its sheet")
	check(f.Sheet <= #DuelConfig.Art.Sheets, "fighter " .. n .. " has an asset id slot for its sheet")
	check(f.Anims.attack.Impact ~= nil and f.Anims.attack.Impact <= #f.Anims.attack.Frames, "fighter " .. n .. " marks the attack's impact frame")
end
local r3 = p3.Character.HumanoidRootPart
check(r3:FindFirstChild("Sprite") ~= nil, "opponent drawn too")
-- feet: sprite centre minus the foot offset = floor
local P = DuelConfig.Pixel
local feet = r1.Position.Y + spr.StudsOffsetWorldSpace.Y - (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P
check(math.abs(feet - DuelConfig.Arena.FloorY) < 1e-6, "sprite feet on the floor (" .. feet .. ")")
local sx = r1.Position.X + spr.StudsOffsetWorldSpace.X
check(math.abs(sx / P - math.floor(sx / P + 0.5)) < 1e-6, "sprite snapped to the art-pixel grid")
-- facing: slot 1 is left of the opponent -> faces right -> unmirrored frames
local function frameIndex(im)
	local o = im.ImageRectOffset
	return o.Y / Sheet.FrameH * Sheet.Cols + o.X / Sheet.FrameW
end
local i1 = frameIndex(img)
check(i1 >= ch.Start and i1 < ch.Start + ch.Count, "left fighter faces right (frame " .. i1 .. ")")
local i3 = frameIndex(r3.Sprite.Frame)
check(i3 >= ch2.Start + ch2.Count and i3 < ch2.Start + 2 * ch2.Count, "right fighter faces left, mirrored (frame " .. i3 .. ")")
-- walking: velocity drives the walk cycle; stepping back plays it in reverse
r1.AssemblyLinearVelocity = E.Vector3.new(12, 0, 0)
E.__STEP(0.2)
local FighterView = env.require(cfolder.FighterView)
local walkDef = ch.Anims.walk
check(table.find(walkDef.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "moving plays the walk cycle")
check(FighterView.FrameAt(walkDef, 0, true) == walkDef.Frames[#walkDef.Frames] and FighterView.FrameAt(walkDef, 0, false) == walkDef.Frames[1], "FrameAt can play a cycle in reverse")
r1.AssemblyLinearVelocity = E.Vector3.new(-12, 0, 0)
E.__STEP(0.2)
local ib = frameIndex(img)
check(ib >= ch.Start + ch.Count and table.find(ch.Anims.walk.Frames, ib - ch.Start - ch.Count + 1) ~= nil, "walking left: walks facing left (mirrored walk)")
r1.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
r1.CFrame = E.CFrame.new(r1.Position.X, DuelConfig.RootHeight() + 3, 0)
r1.AssemblyLinearVelocity = E.Vector3.new(0, 20, 0)
E.__STEP(0.1)
local jf = frameIndex(img) - ch.Start + 1
check(table.find(ch.Anims.jump.Frames, jf) ~= nil, "in the air rising: jump frames (" .. jf .. ")")
check(math.abs(r1.Position.Y + spr.StudsOffsetWorldSpace.Y - (Sheet.FrameH / 2 - (Sheet.FrameH - Sheet.FootY)) * P - (r1.Position.Y - DuelConfig.RootHeight())) < 0.051, "airborne sprite follows the body")
r1.AssemblyLinearVelocity = E.Vector3.new(0, -20, 0)
E.__STEP(0.1)
check(table.find(ch.Anims.fall.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "dropping: fall frames")
r1.CFrame = E.CFrame.new(r1.Position.X, DuelConfig.RootHeight(), 0)
r1.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
E.__STEP(1 / 30)
check(table.find(ch.Anims.land.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "touch down: landing squat")
E.__STEP(0.3)
check(table.find(ch.Anims.idle.Frames, frameIndex(img) - ch.Start + 1) ~= nil, "then back to idle")
errors("sprites")

-- input
local Input = env.require(cfolder.Input)
Input.Press("Right")
check(Input.Move() == 1, "D / Right moves right")
Input.Press("Left")
check(Input.Move() == 0, "both held cancels")
Input.Release("Right")
check(Input.Move() == -1, "A / Left moves left")
Input.Release("Left")
Input.Press("Jump")
check(Input.TakeJump(0.12) == true and Input.TakeJump(0.12) == false, "a jump press is used once")
Input.Release("Jump")
-- the client pulls its own body back onto the plane every frame
r1.CFrame = E.CFrame.new(1, DuelConfig.RootHeight(), 0.7)
E.__STEP(1 / 30)
check(r1.Position.Z == 0, "client keeps its body on the 2D plane")
errors("input")

-- MENUS
local Menu = env.require(cfolder.Menu)
local UISound = env.require(cfolder.UISound)
local gui = p1.PlayerGui:FindFirstChild("DuelMenu")
local hud = p1.PlayerGui:FindFirstChild("DuelHud")
check(gui ~= nil and hud ~= nil, "menu and hud guis built")
check(hud.IgnoreGuiInset == false, "in-game HUD stays below Roblox's top bar")
local mb = hud:FindFirstChild("Btn_MENU")
check(mb and mb.AnchorPoint.X == 1 and mb.Position.X.Scale == 1, "MENU button sits at the top right")
local main = gui.Main
local function click(b)
	b.Activated:Fire()
	E.__STEP(0.05)
end
local function settle()
	E.__STEP(0.6)
end
check(main.Visible and Menu.Current == "Main", "starts on the main menu")
local ms = main.Stage
check(ms.Logo.Title.Text == "DUELS" and ms.Logo:FindFirstChild("Slash0") ~= nil, "pixel logo with slash accent")
local shine0 = ms.Logo.Title.Shine.Offset
E.__STEP(0.3)
check(ms.Logo.Title.Shine.Offset ~= shine0, "logo shine sweeps")
for _, id in ipairs({ "Fight", "Select", "Train", "Settings", "Credits" }) do
	check(ms.Nav:FindFirstChild("Opt_" .. id) ~= nil, "main menu option " .. id)
end
check(#ms.Nav.Opt_Fight.Body.Icon:GetChildren() > 10, "options have pixel icons")
local mm = Menu.Screens.Main
check(mm.Cursor == 1 and ms.Nav.Opt_Fight.Arrow.Visible, "FIGHT highlighted first")
mm:OnKey(E.Enum.KeyCode.S)
E.__STEP(0.2)
check(mm.Cursor == 2 and ms.Nav.Opt_Select.Arrow.Visible and not ms.Nav.Opt_Fight.Arrow.Visible, "down moves the highlight")
check(UISound.Last == "Hover", "hover blip")
check(ms.Nav.Opt_Select.Body.Position.X.Scale > 0.1, "highlighted option slides right")
local cam0 = E.workspace.CurrentCamera.CFrame.Position.X
E.__STEP(1)
check(E.workspace.CurrentCamera.CFrame.Position.X ~= cam0, "menu camera pans for parallax")
local fo = ms.Showcase.Bout.Fighter.ImageRectOffset
E.__STEP(0.3)
check(ms.Showcase.Bout.Fighter.ImageRectOffset ~= fo, "menu fighter animates")
check(ms.Showcase.Bout.Fighter.ResampleMode == E.Enum.ResamplerMode.Pixelated, "nearest-neighbour scaling")
local bout = Menu.Screens.Main.Bout
check(ms.Showcase.Bout:FindFirstChild("Rival") ~= nil and bout.A ~= bout.B, "home screen bout: two different fighters")
check(ms.Showcase.Plate.PlateName.Text == DuelConfig.Roster[bout.A].Name .. "   VS   " .. DuelConfig.Roster[bout.B].Name, "plate names the bout")
local sawAttack, sawHurt, sawKo = false, false, false
for k = 0, 80 do
	local pose = bout:Pose(k * 0.1)
	for side = 1, 2 do
		local p = pose[side]
		if p then
			sawAttack = sawAttack or p.Anim == "attack"
			sawHurt = sawHurt or p.Anim == "hurt"
			sawKo = sawKo or p.Anim == "defeat"
		end
	end
end
check(sawAttack and sawHurt and sawKo, "the bout has attacks, hits and a knockout")
local p0 = bout:Pose(0)
local pMid = bout:Pose(1.5)
check(p0[1].X < pMid[1].X and p0[2].X > pMid[2].X, "they walk in toward each other")
local a0, b0 = bout.A, bout.B
local tries = 0
repeat
	E.__STEP(bout.Total + 0.5)
	tries += 1
until bout.A ~= a0 or bout.B ~= b0 or tries > 5
check(bout.A ~= a0 or bout.B ~= b0, "a new pair steps in after the bout")
-- training: pick a fighter first
click(ms.Nav.Opt_Train)
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "train", "TRAINING opens character select to pick a fighter")
Menu.Go("Main")
settle()
-- settings and credits, through the wipe
click(ms.Nav.Opt_Settings)
settle()
check(gui.Settings.Visible and not main.Visible, "SETTINGS opens")
click(gui.Settings.Stage.Box.Btn_Sfx)
check(UISound.Volume == 0, "sound level cycles (HIGH -> OFF)")
click(gui.Settings.Stage.Box.Btn_Sfx)
settle()
click(gui.Settings.Stage.Box.Btn_BACK)
settle()
click(ms.Nav.Opt_Credits)
settle()
check(gui.Credits.Visible, "CREDITS opens")
Menu.Screens.Credits:OnKey(E.Enum.KeyCode.Escape)
settle()
check(main.Visible, "Esc returns to the main menu")
-- character select
click(ms.Nav.Opt_Select)
settle()
local sel = Menu.Screens.Select
local ss = gui.Select.Stage
check(gui.Select.Visible and Menu.Current == "Select", "CHARACTER SELECT opens")
check(#ss.Grid:GetChildren() == DuelConfig.RosterSlots and DuelConfig.RosterSlots == 18 and DuelConfig.RosterCols == 6, "6 x 3 roster grid")
check(#DuelConfig.Roster == 17, "17 drawn fighters")
check(ss.Grid.Tile18:FindFirstChild("Lock") ~= nil and ss.Grid.Tile17:FindFirstChild("Face") ~= nil, "drawn fighters have faces, the empty slot a lock")
check(ss.Grid.Tile1.Face.ImageRectSize.X == (DuelConfig.Art.Showcase > 0 and Sheet.Fighters[1].Show.Head.Size or Sheet.Fighters[1].Head.Size), "roster portraits crop the head")
check(sel.Cursor == Menu.Chosen and ss.Info.NameClip.FighterName.Text == DuelConfig.Roster[Menu.Chosen].Name, "cursor starts on the chosen fighter")
sel:OnKey(E.Enum.KeyCode.Right)
E.__STEP(0.05)
check(sel.Cursor == 2 and ss.Grid.Tile2.P1.Visible and not ss.Grid.Tile1.P1.Visible, "right moves the P1 marker")
check(ss.Showcase.Ghost.Visible, "old fighter slides out as the new one enters")
E.__STEP(0.4)
check(not ss.Showcase.Ghost.Visible and ss.Showcase.Fighter.ImageTransparency == 0, "transition finishes quickly")
check(ss.Info.NameClip.FighterName.Text == DuelConfig.Roster[2].Name and ss.Info.FighterStyle.Text == DuelConfig.Roster[2].Style, "info panel follows the cursor")
check(ss.Info.NameClip.Size.X.Scale > 0.8, "name wipes into view")
check(ss.Showcase.BigName.Text == DuelConfig.Roster[2].Name and ss.Band.BackgroundColor3 == DuelConfig.Roster[2].Accent, "stage takes the fighter's name and colour")
check(ss.Info.ValueATTACK.Text == DuelConfig.Combat.Attack.Damage .. " DMG" and ss.Info:FindFirstChild("StatsNote") == nil, "info panel shows the real move numbers")
check(ss.Grid.Tile2.UIScale.Scale > 1.05 and ss.Grid.Tile1.UIScale.Scale < 1.01, "the highlighted tile pops forward")
check(ss.Header.Mode.Text == "CHOOSE YOUR MAIN", "header says what you are picking for")
sel:OnKey(E.Enum.KeyCode.Down)
E.__STEP(0.05)
check(sel.Cursor == 8, "down moves a row (6 columns)")
sel:OnKey(E.Enum.KeyCode.Down)
for _ = 1, 4 do
	sel:OnKey(E.Enum.KeyCode.Right)
end
E.__STEP(0.3)
check(sel.Cursor == 18 and ss.Showcase.LockBig.Visible and not ss.Showcase.Fighter.Visible, "locked slot shows a lock, not a fake fighter")
sel:Confirm()
check(UISound.Last == "Locked" and not sel.Locked, "locked slot cannot be picked")
sel:OnKey(E.Enum.KeyCode.Down) -- wraps to the top row
sel:OnKey(E.Enum.KeyCode.Right) -- wraps to the first column
sel:OnKey(E.Enum.KeyCode.Right)
E.__STEP(0.3)
check(sel.Cursor == 2, "rows and columns wrap; back on a fighter")
local bo = ss.Showcase.Fighter.ImageRectOffset
E.__STEP(0.3)
check(ss.Showcase.Fighter.ImageRectOffset ~= bo, "big fighter idles")
-- touch: first tap previews, second confirms
click(ss.Grid.Tile4)
check(sel.Cursor == 4 and not sel.Locked, "tap previews a fighter")
click(ss.Grid.Tile4)
check(sel.Locked and ss.Showcase.Ready.Visible and UISound.Last == "Confirm", "second tap confirms: READY!")
E.__STEP(1.6)
check(Menu.Current == "Main" and Menu.Chosen == 4, "CHARACTER SELECT returns to the menu with the fighter chosen")
check(ms.Showcase.Plate.PlateName.Text:find(DuelConfig.Roster[4].Name) ~= nil, "menu shows the chosen fighter")
-- FIGHT: leave the arena first, then pick through FIGHT
Menu.ToHome()
settle()
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "leaving the arena despawns")
click(ms.Nav.Opt_Fight)
settle()
check(Menu.Current == "Select" and sel.Intent == "fight", "FIGHT goes through character select")
sel:OnKey(E.Enum.KeyCode.Return)
E.__STEP(1.6)
check(p1:GetAttribute("Slot") == 1 and p1.Character and p1.Character:GetAttribute("FighterId") == 4, "FIGHT puts you in as the chosen fighter")
check(Menu.Current == "Game" and hud.Enabled and not gui.Enabled, "in the arena: only the HUD shows")
check(Menu.CameraOffset(10) == E.Vector3.zero, "no camera pan in a fight")
click(mb)
settle()
check(Menu.Current == "Main" and p1:GetAttribute("Slot") == 0, "MENU button leaves the arena")
-- queue
Net:FireClient(p1, "Queued", 2)
settle()
check(gui.Waiting.Visible and gui.Waiting.Stage.Box.Line.Text:find("#2") ~= nil, "arena full: waiting panel")
click(gui.Waiting.Stage.Box.Btn_CANCEL)
settle()
check(gui.Select.Visible, "CANCEL goes back to select")
errors("menus")

-- COMBAT (phase B)
Players.PlayerRemoving:Fire(p3) -- free slot 2
E.__STEP(0.6)
send(p1, "Train", 2)
c1 = p1.Character
local partnerModel
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		partnerModel = m
	end
end
check(p1:GetAttribute("Slot") == 1 and partnerModel ~= nil and partnerModel:GetAttribute("Slot") == 2, "TRAINING: you in slot 1, a CPU partner in slot 2")
check(partnerModel and partnerModel:GetAttribute("FighterId") ~= 2 and partnerModel:GetAttribute("Health") == DuelConfig.Combat.MaxHealth, "partner is another fighter at full health")
E.__STEP(1.5)
check(math.abs(partnerModel.HumanoidRootPart.Position.X - DuelConfig.Arena.Spawns[2]) > 0 or partnerModel:GetAttribute("Action") ~= nil, "partner is alive (moves / acts)")
local p4 = addPlayer("Mika", 4)
send(p4, "Pick", 6)
check(p4:GetAttribute("Slot") == 2 and partnerModel.Parent == nil, "a real player takes the partner's place")
local c4 = p4.Character
r1, c1 = p1.Character.HumanoidRootPart, p1.Character
local r4 = c4.HumanoidRootPart
local function placeAt(r, x)
	r.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
	r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
end
local CB = DuelConfig.Combat
local function settleCombat()
	E.__STEP(DuelConfig.AttackTime() + 0.1)
end
placeAt(r1, 0)
placeAt(r4, 2)
check(c1:GetAttribute("Health") == CB.MaxHealth and c4:GetAttribute("Health") == CB.MaxHealth, "both start at full health")
-- bad requests do nothing
send(p1, "Attack", "1")
send(p1, "Attack", 2)
send(p1, "Dodge", 0)
send(p1, "Block", "yes")
check((c1:GetAttribute("Action") or "") == "", "bad combat requests are refused")
send(p3, "Attack", 1)
check(c4:GetAttribute("Health") == CB.MaxHealth, "a player without a body cannot attack")
-- a hit
send(p1, "Attack", 1)
local at1 = c1:GetAttribute("ActionAt")
check(c1:GetAttribute("Action") == "attack" and c1:GetAttribute("Face") == 1, "attack starts, pointing right")
send(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") == at1, "no second attack mid-swing")
E.__STEP(0.1)
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "the hit lands at the impact frame: " .. tostring(c4:GetAttribute("Health")))
check(c4:GetAttribute("Action") == "hurt" and c4:GetAttribute("Face") == -1 and c4:GetAttribute("HitAt") ~= nil, "victim is hurt, turned toward the hit")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "hurt", "a hurt fighter cannot attack (hit stun)")
settleCombat()
check((c1:GetAttribute("Action") or "") == "" and (c4:GetAttribute("Action") or "") == "", "actions clear when they end")
-- out of reach / wrong way
placeAt(r4, 2 + CB.Attack.Reach + 1)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "out of reach: a whiff")
placeAt(r4, -2)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "swinging the other way misses")
-- block
placeAt(r4, 2)
send(p4, "Block", true)
check(c4:GetAttribute("Action") == "block" and c4:GetAttribute("Face") == -1, "block raises the guard toward the opponent")
local hp = c4:GetAttribute("Health")
send(p1, "Attack", 1)
E.__STEP(0.1)
local chip = math.max(1, math.floor(CB.Attack.Damage * CB.Block.Chip + 0.5))
check(c4:GetAttribute("Health") == hp - chip and c4:GetAttribute("Action") == "block" and c4:GetAttribute("BlockedAt") ~= nil, "blocked: only chip damage, guard holds")
settleCombat()
send(p4, "Block", false)
check((c4:GetAttribute("Action") or "") == "", "letting go drops the guard")
-- dodge through an attack
hp = c4:GetAttribute("Health")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
Net.OnServerEvent:Fire(p1, "Attack", 1)
local dodgeAt = c4:GetAttribute("ActionAt")
check(c4:GetAttribute("Action") == "dodge" and c4:GetAttribute("ActionDir") == 1, "dodge starts")
E.__STEP(CB.Attack.Startup + 0.05)
check(c4:GetAttribute("Health") == hp, "attacks pass through a dodge")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
check(c4:GetAttribute("ActionAt") == dodgeAt, "dodge has a cooldown")
settleCombat()
E.__STEP(CB.Dodge.Cooldown)
-- KO and reset
placeAt(r4, 2)
c4:SetAttribute("Health", 5)
send(p1, "Attack", 1)
E.__STEP(0.1)
check(c4:GetAttribute("Health") == 0 and c4:GetAttribute("Action") == "ko", "the last hit is a K.O.")
check(hud.KO.Visible, "K.O. banner")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "ko", "a KO'd fighter cannot act")
E.__STEP(CB.VictoryDelay + 0.1)
check(c1:GetAttribute("Action") == "victory", "the winner celebrates")
E.__STEP(CB.KoTime)
check(c4:GetAttribute("Health") == CB.MaxHealth and c1:GetAttribute("Health") == CB.MaxHealth and (c4:GetAttribute("Action") or "") == "", "both are set back up after the KO")
check(math.abs(r4.Position.X - DuelConfig.Arena.Spawns[2]) < 1e-6 and math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6, "back on their marks")
errors("combat server")

-- combat on the client: our keys, our sprite, the HUD
Menu.Go("Game")
E.__STEP(0.1)
placeAt(r1, 0)
placeAt(r4, 2)
E.__STEP(0.2)
Input.Press("Attack")
E.__STEP(1 / 60)
Input.Release("Attack")
check(c1:GetAttribute("Action") == "attack", "J attacks (shown at once)")
E.__STEP(1 / 60)
local FighterView = env.require(cfolder.FighterView)
img = r1.Sprite.Frame
local function myFrame()
	local i = frameIndex(img)
	local ch1 = Sheet.Fighters[c1:GetAttribute("FighterId")]
	if i >= ch1.Start + ch1.Count then
		i -= ch1.Count
	end
	return i - ch1.Start + 1, ch1
end
local fr, ch1 = myFrame()
check(table.find(ch1.Anims.attack.Frames, fr) ~= nil, "attack animation plays (frame " .. fr .. ")")
check(FighterView.AttackFrame(ch1.Anims.attack, CB.Attack.Startup + 0.01) == ch1.Anims.attack.Frames[ch1.Anims.attack.Impact], "the impact frame shows exactly when the hit is tested")
E.__STEP(0.15)
check(c4:GetAttribute("Health") == CB.MaxHealth - CB.Attack.Damage, "the client's attack reaches the server and hits")
E.__STEP(1 / 60)
check(hud.Health2.Bar.Fill.Size.X.Scale < 1, "opponent's health bar drops")
check(hud.Health1.FighterName.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Name, "health bars carry the fighters' names")
settleCombat()
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic -- standing on the floor (the guard is a ground move)
Input.Press("Block")
E.__STEP(1 / 60)
check(c1:GetAttribute("Action") == "block", "K holds the guard")
Input.Release("Block")
E.__STEP(1 / 60)
check((c1:GetAttribute("Action") or "") == "", "releasing K drops it")
E.__STEP(0.2)
Input.Press("Dodge")
E.__STEP(1 / 60)
Input.Release("Dodge")
check(c1:GetAttribute("Action") == "dodge" and c1:GetAttribute("ActionDir") == -1, "L dodges back (away from the way you face)")
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X < -1, "the dodge dashes the body")
settleCombat()
Net:FireClient(p1, "Knock", 9, 0, 0.3)
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X > 1, "server knockback moves our own body")
errors("combat client")

print(FAILS == 0 and "DUELS: ALL CHECKS PASSED" or ("DUELS: " .. FAILS .. " CHECK(S) FAILED"))
