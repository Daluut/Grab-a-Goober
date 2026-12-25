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
E.__FIT = function() -- every label sized for the box it has now, as Roblox does by itself (for the screenshots)
	for m, rec in pairs(modules) do
		if m.Name == "UIKit" and rec.value then
			for t in pairs(rec.value.Labels) do
				rec.value.sizeText(t)
			end
		end
	end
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
local function mount(parent, name, tbl)
	local f = E.__inst("Folder")
	f.Name = name
	f.Parent = parent
	local scripts = {}
	for n, src in pairs(tbl) do
		if n:find("%.") then
			scripts[n] = src
		elseif type(src) == "table" then
			local m = E.__inst("ModuleScript")
			m.Name = n
			modules[m] = { src = src.__init }
			for cn, csrc in pairs(src) do
				if cn ~= "__init" then
					local c = E.__inst("ModuleScript")
					c.Name = cn
					c.Parent = m
					modules[c] = { src = csrc }
				end
			end
			m.Parent = f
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
local function trimOf(body) -- the balance trim of this body's fighter (DuelConfig.Trim)
	return DuelConfig.Trim[DuelConfig.Roster[body:GetAttribute("FighterId")].Name] or 1
end
-- the older checks were written against the original fighter art: real uploaded new-art sheets are put aside
-- here and checked on their own in the NEW SPRITE FORMAT block
local REAL_V2 = table.clone(DuelConfig.Art.V2)
check(#DuelConfig.Art.V2[10].Sheets == 4, "SUMI: an id slot for each of her four sheets")
check(DuelConfig.PortraitSheet(10) == nil or not (DuelConfig.Art.Portraits.Id == 126868111938464), "SUMI: the old face sheet (LIN's face) is never shown as hers")
if DuelConfig.Art.V2[10].Sheets[1] == 0 then -- (made-up ids only until the real ones are set: her art is checked all the same)
	REAL_V2[10] = { Sheets = { 980010, 980110, 980210, 980310 } }
end
DuelConfig.Art.V2 = {}
-- ROBUX IDS: the real ones the owner created are whole numbers, and nothing has a price written in code (Roblox
-- gives it). The rest of the run is about what the game does before and after an id is set up, so (test only)
-- every id is put back to 0 here, as on a place with nothing created yet, and the store checks below set the
-- ones they need.
do
	local Cm = DuelConfig.Cosmetics
	local all, bad = {}, {}
	local function look(t, key)
		if type(t) == "table" and t.Id ~= nil then
			table.insert(all, { t, key })
			local id = t.Id
			if not (type(id) == "number" and id >= 0 and id % 1 == 0) or t.Price ~= nil then
				table.insert(bad, tostring(key))
			end
		end
	end
	for _, c in ipairs(DuelConfig.Products.Coins) do look(c, c.Key) end
	for _, pass in ipairs(DuelConfig.Products.Passes) do look(pass, pass.Key) end
	for _, b in ipairs(Cm.Bundles) do look(b, b.Key) end
	for _, it in ipairs(Cm.Items) do
		if it.Robux then look(it.Robux, it.Id) end
	end
	look(Cm.Season.PremiumProduct, "SeasonPremium")
	look(Cm.Season.TierSkip, "SeasonSkip")
	local real = 0
	for _, e in ipairs(all) do
		real += e[1].Id > 0 and 1 or 0
	end
	check(#bad == 0, "every Robux id is a whole number and no pass or product has a written price (" .. table.concat(bad, ",") .. ")")
	print("  (" .. real .. " Robux ids set up; this run zeroes them to test both ways)")
	for _, e in ipairs(all) do
		e[1].Id = 0
	end
end
local Maps = env.require(RS.Duels.Maps)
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
local matchesRoot = E.workspace:FindFirstChild("DuelMatches")
check(matchesRoot and #matchesRoot:GetChildren() == 0, "no match instances until someone plays")
-- a player's match instance folder and its attributes (DuelPhase, DuelRound, ...)
local function mfolder(p)
	return matchesRoot:FindFirstChild(tostring(p:GetAttribute("MatchId") or 0))
end
local mattrPlayer -- whose match mattr reads (p1 once players exist)
local function mattr(k)
	local f = mattrPlayer and mfolder(mattrPlayer)
	return f and f:GetAttribute(k)
end
DuelConfig.OG.Limit = 0 -- (the first-players tag is off here: every tester is a maker in Studio; its own section turns it on)
-- tests move bodies by hand: the server's speed check (Security.Mover) is relaxed, and tested on its own
local realMaxSpeed = DuelConfig.Security.MaxSpeed
DuelConfig.Security.MaxSpeed = 1e9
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
do -- the mock is as strict as Roblox about members that do not exist (so a bad read fails here first)
	local okP = pcall(function() return p1.Partner end)
	local okM = pcall(function() return E.Instance.new("Model").Bogus end)
	local okH = pcall(function() return E.Instance.new("Humanoid").Bogus end)
	check(not okP and not okM and not okH, "test world: reading a missing member of a Player, Model or Humanoid throws, as in Roblox")
end
mattrPlayer = p1
local p2 = addPlayer("Ren", 2)
local p3 = addPlayer("Watcher", 3)
check(p1:GetAttribute("Slot") == 0 and p2:GetAttribute("Slot") == 0 and p1.Character == nil, "players arrive on the home screen with no body")
local Net = RS.Duels:FindFirstChild("Net")
check(Net and Net:IsA("RemoteEvent"), "duel remote made by the server")
local function send(p, ...)
	Net.OnServerEvent:Fire(p, ...)
	E.__STEP(0.1)
end
-- two players queue for CASUAL 1V1 and the match starts (MATCH FOUND included)
local ModesM = env.require(RS.Duels.Modes)
-- (the tests stand still for minutes: being away is off, except where it is tested)
local FairC = env.require(RS.Duels.FairConfig)
local AWAY = { FairC.AfkWarn, FairC.AfkKick, FairC.StillRound }
FairC.AfkWarn, FairC.AfkKick, FairC.StillRound = 1e9, 1e9, 1e9
-- (tests leave matches all the time: wipe what it cost them)
local function forgive()
	for _, p in ipairs(E.game:GetService("Players"):GetPlayers()) do
		local d = env.require(sfolder.Profile).Get(p)
		if d then
			d.Fair = env.require(RS.Duels.FairConfig).Blank()
		end
	end
end
local function pair(a, na, b, nb, mode)
	forgive()
	send(a, "Queue", mode or "Casual1", na)
	send(b, "Queue", mode or "Casual1", nb)
	E.__STEP(ModesM.Tick + ModesM.FoundTime + 0.2)
end
send(p1, "Queue", "Casual1", 99)
send(p1, "Queue", "Casual1", "1")
send(p1, "Queue", "Casual1", 1.5)
send(p1, "Queue", "Casual1", 0)
send(p1, "Queue", "Nonsense", 1)
send(p1, "Queue", { "Casual1" }, 1)
send(p1, "Nonsense", 1)
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "bad picks are refused")
send(p1, "Queue", "Casual1", 1)
check(p1:GetAttribute("Queue") == "Casual1" and p1:GetAttribute("Slot") == 1 and p1.Character ~= nil and mfolder(p1):GetAttribute("Kind") == "training", "in line: you wait in the practice hall, with a body to move")
send(p1, "Leave")
check(p1:GetAttribute("Queue") == "" and p1:GetAttribute("Slot") == 0, "CANCEL leaves the line")
E.__STEP(0.5)
pair(p1, 1, p2, 4)
send(p3, "Queue", "Casual1", 3)
check(p1:GetAttribute("Slot") == 1 and p2:GetAttribute("Slot") == 2 and p1:GetAttribute("Queue") == "", "two online players are paired: slots 1 and 2")
check(p1:GetAttribute("MatchId") == p2:GetAttribute("MatchId") and p1:GetAttribute("MatchId") > 0, "the pair share one match instance")
check(p3:GetAttribute("Slot") == 1 and p3:GetAttribute("MatchId") ~= p1:GetAttribute("MatchId"), "the third waits in an instance of their own")
local arena = mfolder(p1) and mfolder(p1):FindFirstChild("DuelArena")
check(arena and arena:FindFirstChild("Floor") and arena:FindFirstChild("WallL") and arena:FindFirstChild("WallR"), "stage colliders built")
check(arena and math.abs(arena.Floor.Position.Y + arena.Floor.Size.Y / 2 - DuelConfig.Arena.FloorY) < 1e-6, "floor top is at FloorY")
local wallFace = arena.WallR.Position.X - arena.WallR.Size.X / 2
check(math.abs(wallFace - (DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "right wall stops a fighter centre at HalfWidth")
local ox3 = p3:GetAttribute("MatchX")
check(ox3 == DuelConfig.Matches.Spacing and math.abs(p3.Character.HumanoidRootPart.Position.X - (ox3 + DuelConfig.Arena.Spawns[1])) < 1e-6, "the second instance's stage sits Spacing studs along")
local a3 = mfolder(p3).DuelArena
check(math.abs(a3.WallR.Position.X - a3.WallR.Size.X / 2 - (ox3 + DuelConfig.Arena.HalfWidth + 1)) < 1e-6, "and has its own walls")
local c1, c2 = p1.Character, p2.Character
check(c1 and c1:GetAttribute("FighterId") == 1 and c2:GetAttribute("FighterId") == 4, "bodies carry the picked fighter")
check(c1:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and c1:GetAttribute("OriginX") == 0, "bodies carry their match instance")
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
-- an online match someone walks out of: the other wins it, and nobody is dropped into it instead
local id1 = p1:GetAttribute("MatchId")
Players.PlayerRemoving:Fire(p2)
E.__STEP(0.2)
check(p1:GetAttribute("MatchId") == id1 and mfolder(p1):GetAttribute("DuelPhase") == "over" and mfolder(p1):GetAttribute("DuelWinner") == 1 and mfolder(p1):GetAttribute("DuelForfeit") == true, "the opponent leaves: the match is yours, results up")
check(env.require(sfolder.MatchManager).Of(p1).Slots[2].Character:GetAttribute("Partner") == true and mfolder(p1):GetAttribute("NoRematch") == true, "a CPU stands in for the results, and there is nobody to rematch")
send(p1, "Rematch")
check(mfolder(p1):GetAttribute("DuelPhase") == "over", "so REMATCH does nothing")
E.__STEP(0.5)
send(p1, "Queue", "Casual1", 1)
E.__STEP(ModesM.Tick + ModesM.FoundTime + 0.2)
check(p3:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and p3:GetAttribute("MatchId") > 0, "NEXT MATCH: paired with the player who was waiting")
c1 = p1.Character
r1 = c1.HumanoidRootPart
errors("server")

-- MOTION RULES
local Loco = env.require(RS.Duels.Locomotion)
do
	local LC = DuelConfig.Locomotion
	local t, st = 0, nil
	local function go(dt, g, vx, vy, crouch, face)
		t += dt
		st = Loco.Step(st, t, { Grounded = g, Vx = vx, Vy = vy, Crouch = crouch, Face = face or 1, Fighter = 1 })
		return st.Name
	end
	check(go(0, true, 0, 0) == "idle", "standing still: idle")
	check(go(0.02, true, 12, 0) == "lean" and go(LC.LeanTime + 0.01, true, 12, 0) == "walk", "setting off: a one-frame lean, then the walk")
	check(go(0.02, true, 19, 0) == "run" and go(0.02, true, 0, 0) == "run_stop" and go(LC.StopTime + 0.01, true, 0, 0) == "idle", "a run stops with a skid")
	check(go(0.02, true, 0, 0, false, -1) == "turn" and go(LC.TurnTime + 0.01, true, 0, 0, false, -1) == "idle", "changing sides: a turn")
	check(go(0.02, false, 0, 47, false, -1) == "jump_start" and go(LC.JumpStart + 0.01, false, 0, 30, false, -1) == "rise", "a jump gathers, then rises")
	check(go(0.02, false, 0, 3, false, -1) == "apex" and go(0.02, false, 0, -20, false, -1) == "fall", "the top is held, then the fall")
	go(0.02, false, 0, -45, false, -1)
	check(go(0.02, true, 0, 0, false, -1) == "land" and st.Weight == "medium" and go(0.02, true, 0, 0, false, -1) == "land", "a full jump lands with a medium squash")
	go(0.3, true, 0, 0, false, -1)
	check(go(0.02, true, 0, 0, true, -1) == "crouch_down" and go(LC.CrouchTime + 0.01, true, 0, 0, true, -1) == "crouch_idle" and go(0.02, true, 0, 0, false, -1) == "crouch_up", "crouching goes down, holds, and comes up")
	-- feet: one cycle per stride of ground covered, at any speed
	st, t = nil, 0
	go(0, true, 0, 0)
	go(0.02, true, 6, 0)
	go(0.1, true, 6, 0)
	local p0, d = st.Phase, 0
	for i = 1, 60 do
		go(1 / 60, true, 4 + i / 10, 0)
		d += (4 + i / 10) / 60
	end
	check(math.abs((st.Phase - p0) * Loco.Stride(1, "walk") - d) < 0.01, "walk frames follow the ground covered: feet do not slide")
end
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
check(view and view:FindFirstChild("Sky") and view:FindFirstChild("Middle") and view:FindFirstChild("Platform"), "arena drawn as three layers")
for _, n in ipairs({ "Sky", "Middle", "Platform" }) do
	local part = view[n]
	local gui = part:FindFirstChild("Canvas")
	local wpx = part.Size.X * gui.PixelsPerStud
	local ArenaViewM = env.require(cfolder.ArenaView)
	local W0 = Maps.Layout(Maps.Get(view:GetAttribute("MapId"))).Sky[3] -- the stage's width in art pixels
	check(math.abs(wpx - W0 * ArenaViewM.Scale()) < 1e-3, n .. ": the canvas draws each art pixel at the screen scale (" .. wpx .. ")")
	check(part.Position.Z < 0, n .. " sits behind the fighters")
end
check(view.Sky.Position.Z < view.Middle.Position.Z and view.Middle.Position.Z < view.Platform.Position.Z, "layers ordered sky, middle, platform")

-- SCENERY: every stage without an atlas is drawn from its shapes (Duels.Scenery), the same every time
do
	local Scenery = env.require(RS.Duels.Scenery)
	for _, m in ipairs(Maps.List({ Training = true })) do
		if (tonumber(Maps.Layout(m).Atlas) or 0) == 0 then
			check(type(m.Scenery) == "table" and #m.Scenery > 0, m.Id .. ": has Scenery shapes for while its atlas is missing")
			local a, b = Scenery.Rects(m, 1), Scenery.Rects(m, 1)
			local same = #a == #b
			for i = 1, math.min(#a, #b) do
				same = same and a[i].X == b[i].X and a[i].Y == b[i].Y and a[i].W == b[i].W
			end
			check(same, m.Id .. ": the same picture every time (" .. #a .. " pieces)")
			local L = Maps.Layout(m)
			local size = { Sky = { L.Sky[3], L.Sky[4] }, Mid = { L.Mid[3], L.Mid[4] }, Floor = { L.Floor[3], L.Floor[4] } }
			local inside, kinds = true, {}
			for _, r in ipairs(a) do
				local sz = size[r.Layer]
				inside = inside and sz ~= nil and r.W >= 1 and r.H >= 1 and r.X < sz[1] and r.Y < sz[2] and r.X + r.W > 0 and r.Y + r.H > 0
				kinds[r.Layer] = true
			end
			check(inside and kinds.Sky and kinds.Floor, m.Id .. ": every piece lands on a layer")
			check(#a < 1600 and #Scenery.Rects(m, 3) < #a / 2, m.Id .. ": a bounded number of pieces, far fewer in previews (" .. #a .. ")")
		end
	end
end
-- the platform's feet row lands on y = 0 on screen: project it through the camera (once the menu's entrance,
-- with its moment of logo-slam shake, is over)
E.__STEP(1)
local CameraRig = env.require(cfolder.CameraRig)
local v = CameraRig.View()
local plat = view.Platform
local k = (v.Distance - plat.Position.Z) / v.Distance
local rowY = plat.Position.Y + plat.Size.Y / 2 - 9 * DuelConfig.Pixel * k
local onScreen = v.CenterY + (rowY - v.CenterY) / k
check(math.abs(onScreen - DuelConfig.Arena.FloorY) < 1e-6, "platform's feet row appears exactly at the floor height")
check(cam.CameraType == E.Enum.CameraType.Scriptable and cam.FieldOfView == DuelConfig.Camera.FieldOfView, "fixed side camera")
check(v.Scale == 4 and math.abs(DuelConfig.Pixel * 1080 / v.Height - 4) < 1e-9, "1920x1080: one art pixel = 4 screen pixels")
for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 }, { 1024, 768 } }) do
	local sc = CameraRig.Scale(E.Vector2.new(vp[1], vp[2]))
	check(sc >= 1 and sc == math.floor(sc) and (vp[1] / sc >= CameraRig.SpanCols() or (vp[2] < 560 and vp[1] / (sc - 1) > CameraRig.StageWidth)), vp[1] .. "x" .. vp[2] .. ": whole-number scale " .. sc .. " with both walls' fighters on screen")
end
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
-- SHARP PIXELS: project the sprites and the arena through the camera at several screen sizes; every art
-- pixel must be the same whole number of screen pixels and start on a whole screen pixel
local P = DuelConfig.Pixel
local function project(x, y, z)
	local c = cam.CFrame.Position
	local vpS = cam.ViewportSize
	local D = c.Z - z
	local pxPerStud = vpS.Y / (2 * D * math.tan(math.rad(cam.FieldOfView) / 2))
	return vpS.X / 2 + (x - c.X) * pxPerStud, vpS.Y / 2 - (y - c.Y) * pxPerStud, pxPerStud
end
local function whole(v)
	return math.abs(v - math.floor(v + 0.5)) < 1e-4
end
local function spriteRect(root)
	local bb = root:FindFirstChild("Sprite")
	local o = bb.StudsOffsetWorldSpace
	local x, y, k = project(root.Position.X + o.X, root.Position.Y + o.Y, root.Position.Z + o.Z)
	local w, h = bb.Size.X.Scale * k, bb.Size.Y.Scale * k
	return x - w / 2, y - h / 2, w, h
end
local function sharpAt(w, h, tag)
	E.__VIEWPORT(w, h)
	E.__STEP(0.1)
	local sc = CameraRig.Scale()
	local x, y, sw, sh = spriteRect(r1)
	check(math.abs(sw - Sheet.FrameW * sc) < 1e-3 and math.abs(sh - Sheet.FrameH * sc) < 1e-3, tag .. ": fighter art pixels are exactly " .. sc .. " screen pixels (" .. sw .. " x " .. sh .. ")")
	check(whole(x) and whole(y), tag .. ": fighter on whole screen pixels (" .. x .. ", " .. y .. ")")
	local feetRow = y + Sheet.FootY * sc
	local _, floorRow = project(0, DuelConfig.Arena.FloorY, 0)
	check(math.abs(feetRow - floorRow) < 1e-3 + sc, tag .. ": feet on the floor row")
	local av = E.workspace:FindFirstChild("ArenaView")
	local plat = av.Platform
	local lx, ly, k = project(plat.Position.X - plat.Size.X / 2, plat.Position.Y + plat.Size.Y / 2, plat.Position.Z)
	local lw = plat.Size.X * k
	local shown = Maps.Get(av:GetAttribute("MapId"))
	check(math.abs(lw - Maps.Layout(shown).Floor[3] * sc) < 1e-3 and whole(lx) and whole(ly), tag .. ": arena art pixels match the fighters' (" .. lw .. ")")
	check(whole((x - lx) / sc), tag .. ": fighter and arena share one pixel grid")
end
sharpAt(1920, 1080, "1920x1080")
sharpAt(1366, 768, "1366x768")
sharpAt(1600, 764, "1600x764")
sharpAt(844, 390, "phone 844x390")
-- both at the walls: the camera keeps both fully on screen (it pans when the stage is wider than the view)
local function bothVisible(tag)
	local ok = true
	for _, rr in ipairs({ r1, p3.Character.HumanoidRootPart }) do
		local x, _, w = spriteRect(rr)
		ok = ok and x >= -1e-3 and x + w <= cam.ViewportSize.X + 1e-3
	end
	check(ok, tag .. ": both fighters on screen at opposite walls")
end
E.__VIEWPORT(1366, 768)
local r3w = p3.Character.HumanoidRootPart
for _ = 1, 40 do
	r1.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth, r1.Position.Y, 0)
	r3w.CFrame = E.CFrame.new(DuelConfig.Arena.HalfWidth, r3w.Position.Y, 0)
	E.__STEP(0.05)
end
bothVisible("1366x768")
for _ = 1, 40 do
	r1.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth, r1.Position.Y, 0)
	r3w.CFrame = E.CFrame.new(-DuelConfig.Arena.HalfWidth + 6, r3w.Position.Y, 0)
	E.__STEP(0.05)
end
check(cam.CFrame.Position.X < -1, "the camera pans toward the fighters when the stage is wider than the screen")
check(cam.CFrame.Position.X >= -((CameraRig.StageWidth or 576) - 1366 / CameraRig.Scale()) / 2 * P - 1e-6, "the pan stops at the stage's edge")
E.__VIEWPORT(1920, 1080)
E.__STEP(0.1)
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
Input.SetEnabled(true) -- (the client turns it on only in the arena; the menus are up now)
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
-- keybinds: the player's own keys, clashes refused unless swapped, reset
do
	local want = { Left = "A", Right = "D", Up = "W", Down = "S", Jump = "Space", Light = "J", Heavy = "K", Ability1 = "Q", Ability2 = "E", Ultimate = "R", Block = "F", Grab = "G", Dodge = "LeftShift", Pause = "P" }
	for a, k in pairs(want) do
		check(Input.Key(a) == k, "default key for " .. a .. " is " .. k)
	end
	check(Input.Key("Interact") ~= "E" and Input.Label("Dodge") == "LSHIFT", "E is an ability now, not INTERACT")
end
local okK, clashA = Input.SetKey("Light", "K", false)
check(not okK and clashA == "Heavy" and Input.Key("Light") == "J", "a key in use is refused and the clash named")
okK = Input.SetKey("Light", "K", true)
check(okK and Input.Key("Light") == "K" and Input.Key("Heavy") == "J", "SWAP: the two actions trade keys")
check(not Input.SetKey("Light", "Escape", true), "Roblox's own keys cannot be bound")
check(not Input.SetKey("Light", "Backspace", true), "Backspace (BACK on every menu) cannot be bound")
Input.ResetBinds()
check(Input.Key("Light") == "J" and Input.Key("Heavy") == "K", "reset puts every key back")
local function oneEach()
	local seen = {}
	for _, a in ipairs(DuelConfig.Controls.Order) do
		local k = Input.Key(a)
		if not k or seen[k] then
			return false
		end
		seen[k] = true
	end
	return true
end
Input.LoadBinds({ KeysVersion = 3, Keys = { Light = "H", Heavy = "H", Jump = "Nope!" } })
check(Input.Key("Light") == "H" and Input.Key("Heavy") == "K" and Input.Key("Jump") == "Space", "saved binds: doubles and junk keep their defaults")
for v = 1, 2 do
	Input.LoadBinds({ KeysVersion = v > 1 and v or nil, Keys = table.clone(DuelConfig.Controls.OldKeys[v]) })
	check(Input.Key("Light") == "J" and Input.Key("Ability2") == "E" and Input.Key("Grab") == "G" and Input.Key("Dodge") == "LeftShift", "a save still on the version " .. v .. " defaults moves to the new layout")
	local custom = table.clone(DuelConfig.Controls.OldKeys[v])
	custom.Light, custom.Heavy, custom.Stance = "H", "Q", "Z"
	Input.LoadBinds({ KeysVersion = v > 1 and v or nil, Keys = custom })
	check(Input.Key("Light") == "H" and Input.Key("Heavy") == "Q" and Input.Key("Block") == "F" and oneEach(), "version " .. v .. ": keys the player chose stay, the rest are new, nothing doubled or unbound")
end
Input.ResetBinds()
Input.SetDevice("Pad")
check(Input.Label("Ability1") == "RB" and Input.Label("Ultimate") == "RT", "on a gamepad the prompts show its buttons")
Input.SetDevice("Touch")
check(Input.Label("Grab") == "GRAB", "on a touch screen the prompts name the touch buttons")
Input.SetDevice("Keys")
check(Input.Label("Ability1") == "Q", "back on the keyboard they show keys")
Input.SetEnabled(false)
Input.Press("Right")
check(Input.Move() == 0, "with a menu up no key moves the fighter")
Input.SetEnabled(true)
local runT = os.clock()
Input.Press("Right")
Input.Release("Right")
Input.Press("Right")
check(Input.Running(), "double-tap runs")
Input.Release("Right")
-- the client pulls its own body back onto the plane every frame
r1.CFrame = E.CFrame.new(1, DuelConfig.RootHeight(), 0.7)
E.__STEP(1 / 30)
check(r1.Position.Z == 0, "client keeps its body on the 2D plane")
errors("input")
-- every skin released (or none, as the game ships): the skin code keeps being tested while they are held back
local function releaseSkins(on)
	local C = DuelConfig.Cosmetics
	table.clear(C.SkinsOut)
	for _, it in ipairs(C.Items) do
		if on and it.Kind == "Skin" then
			table.insert(C.SkinsOut, it.Id)
		end
	end
	env.require(RS.Duels.SpriteSet).Reset()
end

-- MENUS
local Menu = env.require(cfolder.Menu)
local UISound = env.require(cfolder.UISound)
local gui = p1.PlayerGui:FindFirstChild("DuelMenu")
local hud = p1.PlayerGui:FindFirstChild("DuelHud")
check(gui ~= nil and hud ~= nil, "menu and hud guis built")
check(hud.IgnoreGuiInset == false, "in-game HUD stays below Roblox's top bar")
check(p1.PlayerGui.ScreenOrientation == E.Enum.ScreenOrientation.LandscapeSensor, "phones and tablets: the game asks for landscape (either way round)")
do -- LOADING: the lantern fills with what has really loaded, then hands over to the title
	local pg1 = p1.PlayerGui
	local gate = env.require(cfolder.LoadGate)
	local CP = E.game:GetService("ContentProvider")
	local old = CP.PreloadAsync
	local okL, errL = run(E.game:GetService("ReplicatedFirst"), "DuelLoading", next(DUEL_FIRST) and DUEL_FIRST["DuelLoading.client"], "LocalScript")
	local lg = pg1:FindFirstChild("DuelLoading")
	check(okL and lg ~= nil and lg.Back.Tip.Text ~= "", "loading screen up, with a tip" .. (okL and "" or ": " .. tostring(errL)))
	local GOLD_ = lg.Back.Lantern.Row18.BackgroundColor3
	local n, asked = 0, nil
	CP.PreloadAsync = function(_, list, fn)
		asked = list
		for i = 1, #list do
			if i == 3 then
				E.task.wait(1)
			end
			fn(list[i], E.Enum.AssetFetchStatus.Success)
		end
		E.task.wait(1)
	end
	gate.Run(pg1, { "rbxassetid://1", "rbxassetid://1", "rbxassetid://0", "rbxassetid://2", "rbxassetid://3", "rbxassetid://4" }, function()
		n += 1
	end)
	check(#asked == 4 and gate.Busy and lg:GetAttribute("Progress") == 0.5, "loading: each picture once, empty ids left out, the bar at half")
	E.__STEP(0.8)
	local w = lg.Back.Bar.Fill.Size.X.Scale
	check(n == 0 and w > 0.4 and w <= 0.6 and lg.Back.Lantern.Row18.BackgroundColor3 ~= GOLD_, "loading: the lantern fills from below")
	E.__STEP(1.5)
	check(n == 1 and not gate.Busy and lg:GetAttribute("Done") == true, "loading: all here, the title starts")
	E.__STEP(0.6)
	check(pg1:FindFirstChild("DuelLoading") == nil and n == 1, "loading: the screen is gone")
	-- a picture that never comes holds nobody; a match starting goes straight in
	CP.PreloadAsync = function()
		E.task.wait(60)
	end
	run(E.game:GetService("ReplicatedFirst"), "DuelLoading", DUEL_FIRST["DuelLoading.client"], "LocalScript")
	gate.Run(pg1, { "rbxassetid://9" }, function()
		n += 1
	end)
	gate.Close()
	check(not gate.Busy and n == 1 and pg1.DuelLoading:GetAttribute("Done") == true, "loading: a match starting closes it, no title")
	local was = gate.Limit
	gate.Limit = 0.5
	gate.Run(pg1, { "rbxassetid://9" }, function()
		n += 1
	end)
	E.__STEP(0.6)
	check(n == 2 and not gate.Busy, "loading: never longer than its limit")
	gate.Limit = was
	E.__STEP(1)
	gate.Run(pg1, {}, function()
		n += 1
	end)
	check(n == 3, "no loading screen: straight on")
	CP.PreloadAsync = old
	check(#env.require(cfolder.FighterArt).First() >= 5, "the first pictures: logo, faces, the stage, the bout")
end
do -- the title screen on join: the long one the first time, PRESS ANY KEY, then the wipe into the menu
	local TS = env.require(cfolder.TitleScreen)
	local pg1 = p1.PlayerGui
	if not TS.Playing then -- (the input checks above pressed keys)
		check(TS.WasSeen, "title: closing it remembers it")
		TS.WasSeen = false
		TS.Play(pg1)
	end
	local tg = pg1.DuelTitle
	local t0 = TS.T0()
	TS.Step(t0 + 0.6)
	check(tg.Title.Visible and tg.Title.Night.Visible and not tg.Logo.Visible and not tg.Press.Visible, "title: the stage comes up first, no logo yet")
	TS.Step(t0 + 1.4)
	check(tg.Logo.Visible and tg.Title.Cast1.Visible and tg.Title.Cast1.Sprite.ImageColor3 == E.Color3.new(0, 0, 0), "title: the logo is down, the fighters flash past in black")
	TS.Step(t0 + 2.55)
	check(tg.Press.Visible and tg.Press.Text == "PRESS ANY KEY", "title: PRESS ANY KEY after 2.5 s")
	TS.Seen(true)
	check(tg:FindFirstChild("Title") ~= nil and TS.Press() == true, "title: a key is taken by the title")
	E.__STEP(0.6)
	TS.Press()
	check(not TS.Playing and pg1:FindFirstChild("DuelTitle") == nil, "title: any key closes it")
	TS.Play(pg1)
	TS.Step(TS.T0() + 1.05)
	check(pg1.DuelTitle.Press.Visible and pg1.DuelTitle.Logo.Visible, "title: seen before, it takes one second")
	TS.Close()
	check(not TS.Playing, "title: a match starting closes it")
	local SetS = env.require(sfolder.Settings)
	send(p1, "SeenTitle")
	check(SetS.Get(p1) ~= nil and SetS.Get(p1).SeenTitle == true, "title: seen is saved with the settings")
	send(p1, "SaveSettings", { Sfx = 0.5 })
	check(SetS.Get(p1).SeenTitle == true, "title: a later settings save keeps it")
end
do -- the 8-bit wipe into the menu on boot (it replaced the opening cutscene): blocks break away, then it is gone
	local Boot = env.require(cfolder.BootTransition)
	check(cfolder:FindFirstChild("IntroScene") == nil and DuelConfig.Intro == nil, "boot: no opening cutscene any more")
	Boot.Skip() -- (the input checks above may already have pressed a key: that skips it)
	check(not Boot.Playing and p1.PlayerGui:FindFirstChild("DuelBoot") == nil, "boot: a key skips the wipe, and it is gone")
	check(Boot.T0 ~= nil and Boot.Play(p1.PlayerGui) == false, "boot: the wipe ran on join, once per session")
	Boot.Reset()
	local revealed = 0
	check(Boot.Play(p1.PlayerGui, function()
		revealed += 1
	end) == true, "boot: the wipe can start")
	local bg = p1.PlayerGui:FindFirstChild("DuelBoot")
	local t0 = Boot.T0
	local n = 0
	for _, c in ipairs(bg:GetChildren()) do
		n += c:IsA("Frame") and 1 or 0
	end
	check(bg.DisplayOrder > gui.DisplayOrder and n == Boot.Cols * Boot.Rows and revealed == 0, "boot: a grid of dark pixel blocks over the menu")
	Boot.Step(t0 + 0.5)
	local gone, edge = 0, 0
	for _, c in ipairs(bg:GetChildren()) do
		gone += c.Visible and 0 or 1
		edge += (c.Visible and c.BackgroundColor3 == DuelConfig.Ui.Gold) and 1 or 0
	end
	check(revealed == 1 and gone > 0 and gone < n and edge > 0 and bg.B1_1.Visible == false and bg["B" .. Boot.Cols .. "_" .. Boot.Rows].Visible, "boot: the blocks break away from the top left with a gold edge, and the menu's entrance starts")
	Boot.Step(t0 + 3)
	check(not Boot.Playing and p1.PlayerGui:FindFirstChild("DuelBoot") == nil and revealed == 1, "boot: the wipe ends by itself")
end
local topBar = hud:FindFirstChild("Top")
check(topBar and topBar:FindFirstChild("Btn_PAUSE") and topBar:FindFirstChild("Portrait1") and topBar:FindFirstChild("Portrait2") and topBar:FindFirstChild("Clock"), "fight HUD: two portraits, the clock and a pause button")
check(topBar.Portrait1.AbsolutePosition.X < topBar.AbsoluteSize.X * 0.05 and topBar.Portrait2.AbsolutePosition.X + topBar.Portrait2.AbsoluteSize.X > topBar.AbsoluteSize.X * 0.95, "portraits on the far left and far right")
check(hud:FindFirstChild("Touch") ~= nil and hud.Touch:FindFirstChild("Touch_Light"), "touch controls built (shown on touch screens)")
do
	local TC = env.require(cfolder.TouchControls)
	local TouchConfig = env.require(RS.Duels.TouchConfig)
	-- on every screen a phone or tablet has: all of a button on the screen, 48 pixels or more, none over another
	for _, v in ipairs({ { 640, 360 }, { 667, 375 }, { 932, 430 }, { 1024, 768 }, { 1180, 820 }, { 1600, 720 } }) do
		E.__VIEWPORT(v[1], v[2])
		TC.Layout(true)
		local list, small, out, hits = {}, 0, 0, 0
		for id, b in pairs(TC.Buttons) do
			local p, s = b.B.AbsolutePosition, b.B.AbsoluteSize
			small += s.X < 48 and 1 or 0
			out += (p.X < 0 or p.Y < 0 or p.X + s.X > v[1] + 0.5 or p.Y + s.Y > v[2] + 0.5) and 1 or 0
			for _, o in ipairs(list) do
				local dx, dy = p.X + s.X / 2 - o[1], p.Y + s.Y / 2 - o[2]
				hits += math.sqrt(dx * dx + dy * dy) < s.X / 2 + o[3] - 1 and 1 or 0
			end
			table.insert(list, { p.X + s.X / 2, p.Y + s.Y / 2, s.X / 2 })
		end
		check(#list == 12 and small == 0 and out == 0 and hits == 0, "touch at " .. v[1] .. "x" .. v[2] .. ": 12 buttons, none small (" .. small .. "), off screen (" .. out .. ") or touching another (" .. hits .. ")")
	end
	E.__VIEWPORT(1920, 1080)
	TC.Layout(true)
	E.__STEP(0.05)
	-- the buttons: round, a ring, an icon; pressed they shrink and fill; lifted anywhere they let go
	local UISt = E.game:GetService("UserInputService")
	local inputWas, currentWas = Input.Enabled(), Menu.Current
	Menu.Current = "Game" -- (a menu would let go of every button)
	Input.SetEnabled(true)
	local L = TC.Buttons.Light
	check(L.Ring and L.Icon and L.Label.Text == "LIGHT", "touch: a LIGHT button with a ring, an icon and its name")
	local io = { UserInputType = E.Enum.UserInputType.Touch, KeyCode = E.Enum.KeyCode.Unknown, Position = E.Vector3.new(0, 0, 0) }
	L.B.InputBegan:Fire(io)
	E.__STEP(TouchConfig.SwipeWait + 0.05) -- (a press waits a moment for a swipe)
	check(Input.Held("Light") and L.Scale.Scale < 1 and L.B.BackgroundColor3 == L.Color, "touch: pressing LIGHT holds it, and the button shrinks and fills")
	UISt.InputEnded:Fire(io, false) -- lifted off the button: the global catch lets go
	check(not Input.Held("Light") and L.Scale.Scale == 1, "touch: a finger lifted off the button still lets go")
	-- two fingers on one button: it stays held until both lift
	local io2 = { UserInputType = E.Enum.UserInputType.Touch, KeyCode = E.Enum.KeyCode.Unknown, Position = E.Vector3.new(0, 0, 0) }
	L.B.InputBegan:Fire(io)
	L.B.InputBegan:Fire(io2)
	E.__STEP(TouchConfig.SwipeWait + 0.05)
	L.B.InputEnded:Fire(io)
	check(Input.Held("Light"), "touch: held while any finger is on it")
	L.B.InputEnded:Fire(io2)
	check(not Input.Held("Light"), "touch: released when the last finger lifts")
	-- the pad: drag to walk, to the edge to run, down to crouch, back to the middle to stand
	local was = hud.Touch.Visible
	hud.Touch.Visible = true
	local P = TC.Buttons.Pad
	local c = P.B.AbsolutePosition + P.B.AbsoluteSize / 2
	local r = P.B.AbsoluteSize.X / 2
	local function drag(x, y)
		io.Position = E.Vector3.new(c.X + x * r, c.Y + y * r, 0)
		UISt.InputChanged:Fire(io, false)
	end
	io.Position = E.Vector3.new(c.X, c.Y, 0)
	P.B.InputBegan:Fire(io)
	check(Input.Move() == 0, "touch pad: a thumb in the middle does nothing")
	drag(-0.5, 0)
	check(Input.Move() == -1 and not Input.Running(), "touch pad: dragged left, you walk left")
	drag(0.5, 0.1)
	check(Input.Move() == 1 and not Input.Held("Left"), "touch pad: over to the right without lifting")
	drag(1.3, 0)
	check(Input.Move() == 1 and Input.Running(), "touch pad: pushed past its edge, you run")
	drag(0.1, 0.8)
	check(Input.Move() == 0 and Input.Held("Down"), "touch pad: pulled down, you crouch")
	UISt.InputEnded:Fire(io, false)
	check(not Input.Held("Down") and P.Knob.Position.X.Scale == 0.5, "touch pad: lifted, all lets go and the knob springs back")
	io.Position = E.Vector3.new(c.X + r * 1.3, c.Y, 0)
	UISt.InputBegan:Fire(io, false)
	check(Input.Move() == 1, "touch pad: a thumb just outside it still takes it")
	UISt.InputEnded:Fire(io, false)
	-- the pad's other shape: three arrow BUTTONS (SETTINGS > TOUCH > MOVE WITH)
	check(P.Stick.Visible and not P.KeyBox.Visible, "touch: the joystick is the default")
	TC.SetArrows(true)
	check(not P.Stick.Visible and P.KeyBox.Visible and P.Keys.Left.F.AbsoluteSize.X >= 48 and P.Keys.Down.F.AbsoluteSize.Y >= 48, "touch: arrow buttons in its place, each big enough for a thumb (" .. P.Keys.Left.F.AbsoluteSize.X .. ")")
	local function thumb(k)
		local f = P.Keys[k].F
		io.Position = E.Vector3.new(f.AbsolutePosition.X + f.AbsoluteSize.X / 2, f.AbsolutePosition.Y + f.AbsoluteSize.Y / 2, 0)
	end
	E.__STEP(DuelConfig.Combat.RunTap + 0.1)
	thumb("Left")
	P.B.InputBegan:Fire(io)
	check(Input.Move() == -1 and not Input.Running(), "arrow buttons: LEFT walks left, and does not run")
	thumb("Right")
	UISt.InputChanged:Fire(io, false)
	check(Input.Move() == 1, "arrow buttons: the thumb slides over to RIGHT")
	thumb("Down")
	UISt.InputChanged:Fire(io, false)
	check(Input.Move() == 0 and Input.Held("Down"), "arrow buttons: DOWN crouches")
	UISt.InputEnded:Fire(io, false)
	E.__STEP(DuelConfig.Combat.RunTap + 0.1)
	thumb("Right")
	P.B.InputBegan:Fire(io)
	UISt.InputEnded:Fire(io, false)
	P.B.InputBegan:Fire(io)
	check(Input.Move() == 1 and Input.Running(), "arrow buttons: tapped twice, you run")
	UISt.InputEnded:Fire(io, false)
	check(Input.Move() == 0 and not Input.Held("Down") and TC.Snapshot().Arrows == true and env.require(sfolder.Settings).Clean({ Touch = { Arrows = true } }).Touch.Arrows == true, "arrow buttons: lifted, all lets go; the choice is saved")
	TC.SetArrows(false)
	-- swipes: up and down on LIGHT and HEAVY, answered at once
	Input.SetDevice("Touch")
	for _, w in ipairs({ { "Heavy", -40, "Up" }, { "Heavy", 40, "Down" }, { "Light", 40, "Down" } }) do
		local b = TC.Buttons[w[1]]
		io.Position = E.Vector3.new(500, 500, 0)
		b.B.InputBegan:Fire(io)
		check(not Input.Held(w[1]), "touch: " .. w[1] .. " waits a moment for a swipe")
		io.Position = E.Vector3.new(504, 500 + w[2], 0)
		UISt.InputChanged:Fire(io, false)
		check(Input.Held(w[1]) and Input.Held(w[3]), "touch: swiped " .. w[3] .. " on " .. w[1] .. ": pressed with that direction")
		UISt.InputEnded:Fire(io, false)
		E.__STEP(TouchConfig.SwipeHold + 0.05)
		check(not Input.Held(w[3]), "touch: and the direction lets go by itself")
	end
	io.Position = E.Vector3.new(500, 500, 0)
	TC.Buttons.Heavy.B.InputBegan:Fire(io)
	UISt.InputEnded:Fire(io, false)
	check(TouchConfig.Buffer == 0.18 and Input.Take("Heavy", 0.15), "touch: a quick tap counts, and is remembered a little longer than a key")
	-- SIMPLE MODE: holding LIGHT presses it again and again
	Input.Simple = true
	local dm = E.Instance.new("Model")
	TC.Buttons.Light.B.InputBegan:Fire(io)
	E.__STEP(TouchConfig.SwipeWait + 0.05)
	TC.Step(dm)
	Input.Take("Light", 1)
	E.__STEP(TouchConfig.Repeat + 0.05)
	TC.Step(dm)
	check(Input.Take("Light", 0.1), "SIMPLE MODE: a held LIGHT keeps the combo going")
	UISt.InputEnded:Fire(io, false)
	Input.Simple = false
	-- the buzz: hitting and being hit, unless VIBRATION is off
	dm:SetAttribute("Health", 100)
	TC.Step(dm)
	TC.Buzzed = nil
	dm:SetAttribute("HitConfirmAt", 5)
	TC.Step(dm)
	check(TC.Buzzed == "GameplayCollision", "vibration: a short buzz when you hit")
	dm:SetAttribute("Health", 90)
	TC.Step(dm)
	check(TC.Buzzed == "GameplayExplosion", "vibration: a stronger one when you are hit")
	TC.Buzzed, TC.Haptics = nil, false
	dm:SetAttribute("Health", 80)
	TC.Step(dm)
	check(TC.Buzzed == nil, "VIBRATION: OFF")
	TC.Haptics = true
	-- EDIT BUTTONS: move, size, fade, cancel, save; the saved layout is checked by the server
	local overG = p1.PlayerGui:FindFirstChild("DuelOver")
	local saved
	local ed = TC.Edit(overG, function(ok)
		saved = ok
	end)
	check(TC.Buttons.Light.Label.ZIndex > overG.TouchEditor.ZIndex and TC.Buttons.Pad.Stick.ZIndex > overG.TouchEditor.ZIndex, "editor: the buttons are drawn over its dark sheet")
	local B = TC.Buttons.Block
	local before = B.B.AbsolutePosition
	io.Position = E.Vector3.new(before.X + 5, before.Y + 5, 0)
	B.B.InputBegan:Fire(io)
	check(not Input.Held("Block"), "editor: touching a button moves it, it does not press it")
	io.Position = E.Vector3.new(before.X + 5, before.Y - 95, 0)
	UISt.InputChanged:Fire(io, false)
	UISt.InputEnded:Fire(io, false)
	check(math.abs(B.B.AbsolutePosition.Y - (before.Y - 100)) <= 2, "editor: the button follows the finger")
	local px = B.Px
	ed.Size(0.5)
	check(B.Px > px * 1.4, "editor: SIZE +")
	ed.Fade(-0.3)
	check(math.abs(TC.Opacity - 0.4) < 1e-6, "editor: FADE -")
	ed.Close(false)
	check(saved == false and math.abs(B.B.AbsolutePosition.Y - before.Y) <= 1 and TC.Opacity == TouchConfig.Opacity.Default and hud:FindFirstChild("Touch") ~= nil and not overG:FindFirstChild("TouchEditor"), "editor: CANCEL puts everything back")
	ed = TC.Edit(overG)
	ed.Sel = "Block"
	ed.Size(0.3)
	overG.TouchEditor.Btn_SAVE.Activated:Fire()
	local snapT = TC.Snapshot()
	check(snapT.Buttons.Block and snapT.Buttons.Block.S == 1.3, "editor: SAVE keeps it for the settings")
	local clean = env.require(sfolder.Settings).Clean({ Touch = { Buttons = { Block = { X = 99, Y = 0 / 0, S = 9 }, Pad = { X = 0.4, Y = 99, S = 9 }, Nope = { X = 1, Y = 1 } }, Opacity = 7, Simple = "yes", Haptics = false }, Shake = 5, Quality = "Ultra" })
	check(clean.Touch.Buttons.Block == nil and clean.Touch.Buttons.Nope == nil and clean.Touch.Buttons.Pad.Y == 1.2 and clean.Touch.Buttons.Pad.S == TouchConfig.Scale.Max and clean.Touch.Opacity == 1 and clean.Touch.Simple == nil and clean.Touch.Haptics == false and clean.Shake == 1 and clean.Quality == nil,
		"a saved touch layout: nonsense dropped, numbers kept in range")
	TC.Load({ Buttons = {}, Opacity = TouchConfig.Opacity.Default })
	Input.SetDevice("Keys")
	-- skills show the fighter's own icons and count down; ULT fills and says READY
	local dummy = E.Instance.new("Model")
	dummy:SetAttribute("FighterId", 2)
	dummy:SetAttribute("Cd1", E.workspace:GetServerTimeNow() + 1.5)
	dummy:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	TC.Step(dummy, 1)
	local s1 = TC.Buttons.Ability1
	check(s1.Kind == (env.require(RS.Duels.Moves).Icon("Q_VOLT")) and s1.Count.Text == "2" and s1.Shade.Size.Y.Scale > 0 and not s1.Label.Visible, "touch: SKILL 1 shows the fighter's skill icon and the seconds left")
	check(TC.Buttons.Ability2.Count.Text == "" and TC.Buttons.Ability2.Shade.Size.Y.Scale == 0, "touch: a ready skill is clear")
	check(TC.Buttons.Ultimate.Label.Text == "READY" and TC.Buttons.Ultimate.Shade.Size.Y.Scale == 0, "touch: a full meter: READY")
	dummy:SetAttribute("Meter", DuelConfig.Combat.MeterMax / 2)
	TC.Step(dummy, 1)
	check(TC.Buttons.Ultimate.Label.Text == "R" and math.abs(TC.Buttons.Ultimate.Shade.Size.Y.Scale - 0.5) < 1e-6, "touch: half a meter: the ULT disc half dark")
	TC.Buttons.Block.B.InputBegan:Fire(io)
	TC.ReleaseAll()
	check(not Input.Held("Block"), "touch: a menu coming up lets go of everything")
	hud.Touch.Visible = was
	Menu.Current = currentWas
	Input.SetEnabled(inputWas)
end
local main = gui.Main
local function click(b)
	b.Activated:Fire()
	E.__STEP(0.05)
end
local function settle()
	E.__STEP(0.6)
end
check(main.Visible and Menu.Current == "Main", "starts on the main menu")
local ms = main.Stage.Left
local msr = main.Stage.Right
local mid = main.Stage
if DuelConfig.Art.Logo > 0 then
	check(ms.Logo:FindFirstChild("Art") and ms.Logo.Art.Image == "rbxassetid://" .. DuelConfig.Art.Logo and ms.Logo.Art.ResampleMode == E.Enum.ResamplerMode.Pixelated, "PIXEL CLASH logo: the uploaded pixel image, crisp")
else
	check(ms.Logo:FindFirstChild("Title") and ms.Logo:FindFirstChild("Brush") and ms.Logo:FindFirstChild("Brush").ZIndex < ms.Logo.Title.ZIndex, "PIXEL CLASH logo in type (no image ID yet), the brush stroke behind the letters")
end
check(ms.Tagline.TextColor3 == DuelConfig.Ui.Gold, "the tagline is gold")
do -- with no image (ID 0) the same logo is drawn in type, with a sword cut and a sweeping shine
	local LogoM = env.require(cfolder.Logo)
	local keep = DuelConfig.Art.Logo
	DuelConfig.Art.Logo = 0
	local tl = LogoM.Build(p1.PlayerGui, { Size = E.UDim2.fromOffset(400, 200) })
	check(tl.Title.Text == "CLASH" and tl.Kicker.Text == "PIXEL" and tl:FindFirstChild("Brush") ~= nil and tl:FindFirstChild("Slash0") == nil, "logo in type until the image is uploaded, on a brush stroke (no cut across the word)")
	local shine0 = tl.Title.Shine.Offset
	LogoM.Step(tl, LogoM.ShineTime * 0.5)
	check(tl.Title.Shine.Offset ~= shine0, "logo shine sweeps")
	tl:Destroy()
	DuelConfig.Art.Logo = keep
end
E.__STEP(0.3)
for _, id in ipairs({ "Play", "Select", "Season", "Shop", "Boards", "Profile", "Progress", "Settings", "Tutorial", "Credits", "Feedback" }) do
	check(ms.Nav:FindFirstChild("Opt_" .. id) ~= nil, "main menu option " .. id)
end
check(#ms.Nav.Opt_Play.Body.Icon.Art:GetChildren() > 10, "options have pixel icons")
local mm = Menu.Screens.Main
local UiT = env.require(cfolder.Theme)
local playSlant = UiT.Slants[ms.Nav.Opt_Play.Body.Banner]
check(mm.Cursor == 1 and playSlant.Edge == DuelConfig.Ui.Paper, "PLAY highlighted first: a slanted banner with a pale edge")
check(ms.Nav.Opt_Play.AbsoluteSize.Y >= 2 * ms.Nav.Opt_Select.AbsoluteSize.Y and ms.Nav.Opt_Select.AbsoluteSize.X > 4 * ms.Nav.Opt_Tutorial.AbsoluteSize.X, "PLAY twice as high as the rows, the rest small icon buttons")
mm:OnKey(E.Enum.KeyCode.S)
E.__STEP(0.2)
check(mm.Cursor == 2 and ms.Nav.Opt_Select:GetAttribute("Focus") == true and playSlant.Edge == DuelConfig.Ui.Ink, "down moves the highlight")
check(UISound.Last == "Hover", "hover blip")
check(ms.Nav.Opt_Select.Rise.PaddingTop.Offset == -2 * UiT.Px() and ms.Nav.Opt_Play.Body.Position.Y.Scale == 0, "the highlighted row rises 2 UI pixels, the one before settles")
mm:SetCursor(5)
check(ms.Nav.Tip_Boards.Visible and ms.Nav.Tip_Boards.Label.Text == "LEADERBOARDS" and msr.Hint.Do.Text == "LEADERBOARDS", "an icon button says its name when it is chosen")
mm:SetCursor(2)
do -- every option stands on whole UI pixels, and nothing lies over another
	local u, seen = UiT.U, {}
	for _, it in ipairs(mm.Items) do
		local p, s = it.Row.AbsolutePosition - main.Stage.AbsolutePosition, it.Row.AbsoluteSize
		check(math.abs(p.X / u - math.floor(p.X / u + 0.5)) < 0.01 and math.abs(p.Y / u - math.floor(p.Y / u + 0.5)) < 0.01, "home: " .. it.Opt.Id .. " sits on the pixel grid")
		for _, q in ipairs(seen) do
			check(p.X >= q[1].X + q[2].X or q[1].X >= p.X + s.X or p.Y >= q[1].Y + q[2].Y or q[1].Y >= p.Y + s.Y, "home: no option over another")
		end
		table.insert(seen, { p, s })
	end
end
check(msr.Hint:FindFirstChild("Key_ENTER") ~= nil, "the key hint is a keycap")
Input.SetDevice("Pad")
E.__STEP(0.05)
check(msr.Hint.Key_ENTER.Label.Text == "A", "with a pad in hand the keycap shows its button")
Input.SetDevice("Keys")
E.__STEP(0.05)
mm:OnShow()
E.__STEP(0.03)
local rowIn = ms.Nav.Opt_Credits.Visible
E.__STEP(1.4)
check(not rowIn and ms.Nav.Opt_Credits.Visible and math.abs(ms.Logo.Position.X.Scale - 16 / 640) < 1e-3 and math.abs(ms.Logo.Size.X.Scale - 220 / 640) < 1e-3, "entrance: the logo slams in, the options come one after another and settle")
local cam0 = E.workspace.CurrentCamera.CFrame.Position.X
E.__STEP(1)
check(E.workspace.CurrentCamera.CFrame.Position.X ~= cam0, "menu camera pans for parallax")
local show = mid.Mid.Showcase
local bout = mm.Bout
do -- THE CPU BOUT: on from the first moment, in a match's size, its feet on the floor of the stage behind the menu
	local RigM = env.require(cfolder.CameraRig)
	check(show.Visible and ms.Visible and msr.Visible and mm.Hero == nil, "home: the CPU bout is on beside the menu, no waiting")
	check(show.Bout.Fighter.ResampleMode == E.Enum.ResamplerMode.Pixelated, "nearest-neighbour scaling")
	check(show.Bout:FindFirstChild("Rival") ~= nil and bout.A ~= bout.B, "home bout: two different fighters")
	check(not show.Bout.Odds.Visible and not show.Bout.Hp1.Visible and show.Bout:FindFirstChild("HpPlate1") == nil, "home bout: just the fight")
	check(mid.Mid.NamePlate.Title.Text == "CPU BOUT" and mid.Mid.NamePlate.Who.Text == DuelConfig.Roster[bout.A].Name .. " VS " .. DuelConfig.Roster[bout.B].Name, "home bout: labelled CPU, and who is fighting")
	local t0 = bout.Sim.T
	E.__STEP(0.5)
	check(bout.Sim.T > t0, "home bout: it runs")
	local v, view = RigM.Last, E.workspace.CurrentCamera.ViewportSize
	local floor = view.Y / 2 + (v.CenterY - DuelConfig.Arena.FloorY) / v.Step
	local m = bout.Map()
	check(math.abs(m.Floor + show.AbsolutePosition.Y - floor) < 1, "home bout: they stand on the stage's floor")
	check(m.Stud == 1 / v.Step and m.Scale == v.Scale / 2, "home bout: as big as in a match")
	local function camAt(x)
		RigM.Last = { Height = v.Height, CenterX = (v.OriginX or 0) + x, CenterY = v.CenterY, Scale = v.Scale, Step = v.Step, OriginX = v.OriginX }
		return bout.Map().X
	end
	local x0, x1 = camAt(0), camAt(1)
	check(math.abs(x1 - (x0 - 1 / v.Step)) < 1e-6, "home bout: it moves with the stage when the camera drifts")
	RigM.Last = v
	local navR, partyB = ms.Nav.Opt_Play.AbsolutePosition.X + ms.Nav.Opt_Play.AbsoluteSize.X, msr.Party.AbsolutePosition.Y + msr.Party.AbsoluteSize.Y
	m.X = x0
	check(m.X - m.Wall * m.Stud > navR and m.X + m.Wall * m.Stud < view.X and partyB < floor - 100, "home bout: its ground is clear of the menu and the party card")
end
do -- sizes in UI pixels must not hang on a weak table: Roblox empties those while the object still shows (the news shrank to a sliver)
	local UiKitM = env.require(cfolder.UIKit)
	for _, list in ipairs({ UiKitM.Labels, UiKitM.Theme.Slants, UiKitM.Theme.Frames, UiKitM.Theme.Notes() }) do
		local mt = getmetatable(list)
		check(mt ~= nil and rawget(mt, "__mode") == nil, "a note about an object lasts as long as the object")
	end
	local o = UiKitM.make("Frame", {}, p1.PlayerGui)
	local notes = UiKitM.Theme.Notes()
	notes[o] = 1
	o:Destroy()
	check(next(notes) == nil, "and goes when it is destroyed")
	-- the pixel font's letters are Theme.Em of a TextSize: a word fills its box as designed
	local l = ms.Nav.Opt_Select.Body.Label
	UiKitM.sizeText(l) -- (the test world does not always say when a size changed)
	check(math.abs(l.TextSize * UiKitM.Theme.Em - 8 * UiKitM.Theme.U) < 0.6, "menu words are 8 UI pixels tall on the screen, whatever Roblox calls that size")
	local row = ms.News.Slot.Row
	check(math.abs(row.AbsoluteSize.X - 224 * UiKitM.Theme.U) < 1 and math.abs(row.AbsoluteSize.Y - 20 * UiKitM.Theme.U) < 1, "the news line keeps its size")
end
do -- the news banner, the profile card, MENU MOTION STILL
	local before = ms.News.Slot.Row.Line.Text
	mm.NewsAt = (mm.NewsAt or 0) - 9
	E.__STEP(0.1)
	check(ms.News.Visible and ms.News.Slot.Row.Line.Text ~= "" and ms.News.Slot.Row.Line.Text ~= before, "the news / daily missions banner moves on to the next line")
	check(msr.Card.FaceBox and msr.Card.Level.Text:find("LV", 1, true) and msr.Card:FindFirstChild("Coins") and msr.Card:FindFirstChild("RankIcon"), "the profile card: portrait, level badge, coins, wins")
	local KitM = env.require(cfolder.UIKit)
	KitM.StillMenus = true
	mm:OnShow()
	E.__STEP(0.05)
	check(math.abs(ms.Logo.Size.X.Scale - 220 / 640) < 1e-3 and ms.Nav.Opt_Credits.Visible and KitM.MenuShake == nil, "MENU MOTION STILL: the menu is shown settled at once, no shake")
	KitM.StillMenus = false
	E.__STEP(0.05)
end
-- the bout is a real fight: run many bouts with no drawing
local MenuFight = env.require(cfolder.MenuFight)
local function runBout(a, b, odds, seed)
	local sim = MenuFight.Sim.new(a, b, odds, seed)
	for _ = 1, 50 * 60 do
		sim:Update(1 / 60)
		if sim.Winner and sim.T - sim.EndAt > 1.5 then
			break
		end
	end
	return sim
end
local used, favWins, longest, kos, counters, rages = {}, 0, 0, 0, 0, 0
local N = 60
for seed = 1, N do
	local a = (seed - 1) % #DuelConfig.Roster + 1
	local b = a % #DuelConfig.Roster + 1
	local fav = seed % 2 == 0 and 1 or 2 -- the favourite (80%) is on either side
	local sim = runBout(a, b, fav == 1 and 0.8 or 0.2, seed)
	for k, v in pairs(sim.Used) do
		used[k] = (used[k] or 0) + v
	end
	if sim.Winner == fav then
		favWins += 1
	end
	for _, e in ipairs(sim.Events) do
		counters += e.Kind == "counter" and 1 or 0
		rages += e.Kind == "rage" and 1 or 0
	end
	if sim.F[3 - (sim.Winner or 1)].Hp <= 0 then
		kos += 1
	end
	longest = math.max(longest, sim.EndAt or 99)
	if seed == 1 then
		check(sim.F[sim.Winner].Act == "victory" and sim.F[3 - sim.Winner].Act == "ko", "the bout ends: victory pose and a fallen loser")
	end
end
print("menu bouts: favourite won " .. favWins .. "/" .. N .. ", K.O.s " .. kos .. ", longest " .. math.floor(longest) .. " s, counters " .. counters .. ", fired up " .. rages)
check(favWins >= N * 0.45 and favWins <= N * 0.85, "the odds tilt bouts but do not decide them (favourite " .. favWins .. "/" .. N .. ")")
check(counters > 0 and rages > 0, "wild swings: COUNTER hits and FIRED UP comebacks happen")
check(kos >= N * 0.8 and longest <= 41, "bouts end in a K.O. (or on the clock)")
do -- the PLAY screen's snippets: short bouts, 2V2 with four fighters, the dummy
	local ends, slow, moved, downs = 0, 0, true, true
	for seed = 1, 24 do
		local sim = MenuFight.Sim.new(1, 2, 0.5, seed, { Partners = { 3, 4 }, Hp = 55, Timeout = 14, Inset = 1.6, Room = 3 })
		local start = { sim.F[1].X, sim.F[2].X, sim.F[3].X, sim.F[4].X }
		for _ = 1, 20 * 60 do
			sim:Update(1 / 60)
			for i, f in ipairs(sim.F) do
				moved = moved and f.X == f.X and math.abs(f.X) <= sim.Span / 2
			end
			if sim.Winner and sim.T - sim.EndAt > 1.5 then
				break
			end
		end
		ends += sim.Winner and 1 or 0
		slow = math.max(slow, sim.EndAt or 99)
		for _, f in ipairs(sim.F) do
			downs = downs and (f.Team == sim.Winner or f.Act == "ko")
		end
		check(#start == 4 and sim.F[1].Team == 1 and sim.F[3].Team == 1 and sim.F[2].Team == 2 and sim.F[4].Team == 2, "2V2 snippet: two against two")
	end
	check(ends == 24 and slow <= 14.1, "2V2 snippets all end, the longest after " .. math.floor(slow) .. " s")
	check(moved, "2V2 snippet: nobody leaves the floor")
	check(downs, "2V2 snippet: the whole losing side is down")
	local dummy = MenuFight.Sim.new(1, 2, 0.5, 5, { Dummy = true, Hp = 55, Timeout = 14 })
	local swung = false
	for _ = 1, 10 * 60 do
		dummy:Update(1 / 60)
		swung = swung or dummy.F[2].Act == "attack"
	end
	check(not swung and dummy.F[2].Hp > 0 and dummy.F[2].Act ~= "ko", "training snippet: the dummy never hits back and never falls")
end
local missing = {}
for _, k in ipairs({ "J1", "J2", "J3", "Launch", "Air", "jump", "land", "walk", "block", "guarded", "dodge", "Ability1", "Ability2", "Ult" }) do
	if not used[k] then
		table.insert(missing, k)
	end
end
check(#missing == 0, "the bouts use every kind of move: " .. table.concat(missing, ", "))
-- after the K.O.: the winner is named, then a new pair with new odds
local a0, b0 = bout.A, bout.B
bout.Sim.Winner, bout.Sim.EndAt = 1, bout.Sim.T - 2
E.__STEP(0.1)
check(not show.Bout.Call.Visible, "menu bout: no call-outs over the menu")
bout.Sim.EndAt = bout.Sim.T - 5
E.__STEP(0.1)
check(bout.Sim.T < 1 and not bout.Sim.Winner, "a new pair steps in after the bout")
local sp1 = show.Bout.Spark1
check(not sp1.Visible, "no old hit spark carries over into the new bout")
bout.Sparks[1].At = 30 -- a spark from late in an old bout (the bug: it grew and spun over the whole screen)
E.__STEP(0.1)
check(not sp1.Visible, "a spark from the future never shows")
for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 } }) do
	E.__VIEWPORT(vp[1], vp[2])
	E.__STEP(0.05)
	local im = vp[2] < 560 and Menu.Screens.Main.Frame.Mobile.Showcase.Bout.Fighter or show.Bout.Fighter
	local sz, ap = im.AbsoluteSize, im.AbsolutePosition
	local sc = sz.Y / Sheet.FrameH
	check(sc >= 1 and sc == math.floor(sc) and sz.X == Sheet.FrameW * sc and ap.X == math.floor(ap.X) and ap.Y == math.floor(ap.Y), vp[1] .. "x" .. vp[2] .. ": exhibition fighters at a whole-number scale (" .. sc .. ")")
end
do -- a wide window: the two columns move out toward its edges
	E.__VIEWPORT(2000, 900)
	E.__STEP(0.05)
	local l = ms.Nav.Opt_Select.AbsolutePosition.X
	local r = msr.Card.AbsolutePosition.X + msr.Card.AbsoluteSize.X
	check(l >= 0 and l <= 24 * UiT.U and main.AbsoluteSize.X - r <= 24 * UiT.U and main.AbsoluteSize.X - r >= 0, "wide screen: the menu stretches from edge to edge (" .. l .. " to " .. r .. ")")
end
E.__VIEWPORT(1920, 1080)
E.__STEP(0.05)
check(ms.AbsolutePosition.X == msr.AbsolutePosition.X, "16:9: both halves of the menu share one frame")
-- training: pick a fighter first
Menu.Go("Select", "train") -- (PLAY > TRAINING)
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "train", "TRAINING opens character select to pick a fighter")
local keepChosen = Menu.Chosen
do -- picked at once after moving on: the fighter picked is the one that stands there, on a computer and on a phone
	local sc = Menu.Screens.Select
	local Rs = env.require(cfolder.Mobile)
	for _, size in ipairs({ { 852, 393 }, { 1920, 1080 } }) do
		E.__VIEWPORT(size[1], size[2])
		E.__STEP(0.3)
		for _, pair in ipairs({ { 15, 14 }, { 3, 9 } }) do
			sc:SetCursor(pair[1])
			E.__STEP(0.6)
			local _, hero = Rs.Pages and Rs.Pages.Select, sc.Fighter
			sc:Tap(pair[2])
			E.__STEP(1 / 60)
			sc:Tap(pair[2])
			check(sc.Locked and hero.Fighter == pair[2], size[1] .. ": picked quickly: " .. pair[2] .. " stands there, not " .. pair[1] .. " (" .. hero.Fighter .. ")")
			E.__STEP(0.4)
			check(hero.Fighter == pair[2] and hero.Label.ImageTransparency == 0, "...and stays")
			sc.Locked, sc.Ready.Visible = false, false -- (not going on to the opponent: only the look is tested)
			Menu.Current = "None"
			E.__STEP(0.7)
			Menu.Current = "Select"
		end
	end
end
Menu.Picked(2, "train")
settle()
check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "trainvs" and Menu.Chosen == 2, "TRAINING: after your fighter, pick the CPU you practise against")
check(Menu.Screens.Select.Cursor ~= 2, "the opponent cursor starts off your own fighter")
Menu.Chosen = keepChosen
Menu.Go("Main")
settle()
-- settings and credits, through the wipe
click(ms.Nav.Opt_Settings)
settle()
check(gui.Settings.Visible and not main.Visible, "SETTINGS opens")
local sbox = gui.Settings.Stage.Box
do -- the AUDIO tab says which sounds are still missing, and says nothing once every id is in
	local missing = 0
	for _, id in pairs(DuelConfig.Music) do
		missing += id == 0 and 1 or 0
	end
	for _, id in pairs(DuelConfig.Sfx) do
		missing += id == 0 and 1 or 0
	end
	local note = sbox.Audio:FindFirstChild("AudioNote")
	check(missing > 0 and note and note.Text:find("NOT UPLOADED YET", 1, true) or missing == 0 and note == nil, "audio not uploaded yet: said so, not faked (" .. missing .. " missing)")
	if note then
		local was = p1:GetAttribute("Admin")
		p1:SetAttribute("Admin", nil)
		check(note.Visible == false, "only the owner reads that")
		p1:SetAttribute("Admin", true)
		check(note.Visible == true, "the owner does")
		p1:SetAttribute("Admin", was)
	end
end
click(sbox.Audio.Btn_Sfx)
click(sbox.Audio.Btn_Sfx)
check(UISound.Volume == 0, "sound level cycles (MID -> HIGH -> OFF)")
click(sbox.Audio.Btn_Sfx)
do -- JOIN GROUP: Roblox's window only after the playtime (between fights) or the tutorial reward; never twice close together
	local GP = env.require(cfolder.GroupPrompt)
	local asked = 0
	local GS = E.game:GetService("GroupService")
	GS.PromptJoinAsync = function() asked += 1 end
	GP.Start, GP.Last, GP.Done, GP.Pending = GP.Clock(), -math.huge, {}, nil
	GP.Step(0, false)
	check(asked == 0, "join group: not asked straight away")
	GP.Start = GP.Clock() - DuelConfig.GroupPromptAfter
	GP.Step(0, true)
	check(asked == 0, "join group: not in the middle of a fight")
	GP.Step(0, false)
	check(asked == 1, "join group: after " .. DuelConfig.GroupPromptAfter .. "s of play, on a menu")
	GP.Want("Tutorial")
	GP.PendingAt = 0
	GP.Step(0, false)
	check(asked == 1, "join group: never two within " .. DuelConfig.GroupPromptGap .. "s")
	GP.Done, GP.Last = {}, -math.huge
	GP.Done.Playtime = true
	GP.Want("Tutorial")
	GP.Want("Tutorial")
	GP.PendingAt = 0
	GP.Step(0, true)
	check(asked == 2, "join group: right after the tutorial reward, once")
	-- RATE THE GAME: Roblox's own window, once a visit, on a menu, never on the heels of the group's
	local rated, SS = 0, E.game:GetService("SocialService")
	SS.PromptFeedbackSubmissionAsync = function() rated += 1 end
	GP.RateStart, GP.Last = GP.Clock() - DuelConfig.RatePromptAfter, GP.Clock()
	GP.Step(0, false)
	check(rated == 0, "rate the game: not right after the group window")
	GP.Last = -math.huge
	GP.Step(0, true)
	check(rated == 0, "rate the game: not in a fight")
	GP.Step(0, false)
	GP.Last = -math.huge
	GP.Step(0, false)
	check(rated == 1 and asked == 2, "rate the game: after " .. DuelConfig.RatePromptAfter .. "s of play, once")
	-- FEEDBACK: the screen, what the server takes, and the owner's page
	local FB, FS, AP = env.require(cfolder.FeedbackScreen), env.require(sfolder.Feedback), env.require(cfolder.AdminPanel)
	local AdS, F = env.require(sfolder.Admin), DuelConfig.Feedback
	local veil = p1.PlayerGui.DuelOver.Feedback
	click(ms.Nav.Opt_Feedback)
	Menu.Screens.Main:SetCursor(#env.require(cfolder.MainMenu).Options)
	Menu.Screens.Main:Activate()
	check(veil.Visible and FB.Open, "FEEDBACK on the home menu opens the window")
	click(veil.Box.Btn_SEND)
	check(veil.Box.Answer.Text == "PICK WHAT IT IS ABOUT", "feedback: says what is missing")
	click(veil.Box.Btn_Kind2)
	veil.Box.Note.Text = string.rep("é", F.Max + 20)
	check(utf8.len(veil.Box.Note.Text) == F.Max and veil.Box.Count.Text == F.Max .. "/" .. F.Max, "feedback: " .. F.Max .. " letters at most, whole ones")
	veil.Box.Note.Text = "more   badword\nmaps please"
	local DS = E.game:GetService("DataStoreService")
	local store, index = DS:GetDataStore("DuelFeedback_v1"), DS:GetOrderedDataStore("DuelFeedbackIndex_v1")
	send(p1, "Feedback", { Kind = FB.Kind, Text = veil.Box.Note.Text })
	E.__STEP(0.1)
	local key, saved = next(store.data)
	check(saved and saved.Kind == "Idea" and saved.Text == "more ####### maps please" and saved.By == p1.UserId and index.data[key] ~= nil, "feedback: saved filtered, on one line, with who and what about")
	check(not FS.Send(p1, { Kind = "Idea", Text = "and another" }), "feedback: a pause between two messages")
	check(not FS.Send(p1, 5) and not FS.Send(p1, { Kind = "Nope", Text = "hello there" }) and not FS.Send(p1, { Kind = "Bug", Text = "  \n " }) and not FS.Send(p1, { Kind = "Bug", Text = string.rep("a", F.Max + 1) }), "feedback: only real kinds and sensible lengths")
	FB.Net("FeedbackResult", { Ok = true, Text = "SENT" })
	check(veil.Box.Note.Text == "" and veil.Box.Answer.Text == "SENT", "feedback: sent, the box is empty for the next one")
	rated = 0
	click(veil.Box.Btn_RATE)
	click(veil.Box.Btn_JOIN)
	check(rated == 1 and asked == 3, "RATE THE GAME and JOIN THE GROUP open Roblox's windows at once")
	check(FB.OnKey(E.Enum.KeyCode.Backspace) and not veil.Visible, "feedback: Backspace closes it")
	-- a filter that does not answer: nothing is saved, and they may try again at once
	local someone = { UserId = 777, Name = "Someone", Parent = p1.Parent }
	E.__shared.FILTER_DOWN = true
	check(not FS.Send(someone, { Kind = "Bug", Text = "it broke" }), "feedback: unfiltered words are never saved")
	E.__shared.FILTER_DOWN = nil
	check((FS.Send(someone, { Kind = "Bug", Text = "it broke" })), "feedback: and the retry goes through")
	for i = 1, F.Page do
		local k = (1600000000000 + i) .. "_5"
		store.data[k], index.data[k] = { By = 5, Name = "Old" .. i, Kind = "Other", Text = string.rep("long words ", 20), T = 1600000000 }, 1600000000000 + i
	end
	-- the owner's page
	local wasAdmin = p1:GetAttribute("Admin")
	p1:SetAttribute("Admin", true)
	AP.Messages = nil
	AP.Open(true)
	AP.Page("Feedback")
	check(#AP.Rows() == 1 and AP.Rows()[1].Btn_LOAD ~= nil, "admin FEEDBACK: LOAD")
	check(AdS.Handle(p1, "FeedbackList"), "the list is read")
	E.__STEP(0.1)
	check(#AP.Messages.List == F.Page and AP.Messages.List[1].Text == "it broke" or AP.Messages.List[1].Text:find("maps", 1, true) ~= nil, "newest first, " .. F.Page .. " at a time")
	check(AP.Messages.More and AP.Rows()[#AP.Rows()].Btn_OLDER ~= nil, "OLDER is there when there are more")
	local tall, short = AP.Rows()[6], AP.Rows()[1]
	check(tall.Size.Y.Offset > short.Size.Y.Offset + 30 and AP.Rows()[7].Position.Y.Offset >= tall.Position.Y.Offset + tall.Size.Y.Offset, "a long message has the room it needs")
	AdS.Handle(p1, "FeedbackList", AP.Messages.Before)
	E.__STEP(0.1)
	check(#AP.Messages.List == F.Page + 2 and not AP.Messages.More, "OLDER adds the rest under them, each once")
	check(AdS.Handle(p1, "FeedbackDelete", key) and store.data[key] == nil and index.data[key] == nil and not AdS.Handle(p1, "FeedbackDelete", "Coins"), "DELETE takes one message away")
	E.__STEP(0.1)
	check(#AP.Messages.List == F.Page + 1, "and it leaves the page")
	local realAdmin = AdS.Is
	AdS.Is = function() return false end
	check(not AdS.Handle(p1, "FeedbackList") and not AdS.Handle(p1, "FeedbackDelete", next(store.data)), "nobody but an admin reads or deletes feedback")
	AdS.Is = realAdmin
	AP.Open(false)
	AP.Page("Coins")
	p1:SetAttribute("Admin", wasAdmin)
	table.clear(store.data)
	table.clear(index.data)
	SS.PromptFeedbackSubmissionAsync = function() end
	GP.Last, GP.Done = -math.huge, { Playtime = true, Rate = true, Tutorial = true }
end
do -- THE FIRST PLAYERS (Duels.OG): 250 spots, one each, never two for the same player, the tag next to the name
	local OGs, AdO, PrO, NT, LbO = env.require(sfolder.OG), env.require(sfolder.Admin), env.require(sfolder.Profile), env.require(cfolder.NameTag), env.require(sfolder.Leaderboard)
	local C0, realAdmin = DuelConfig.OG, AdO.Is
	check(C0.Opens == 1798761600, "OG: opens on 1 January 2027, 00:00 UTC")
	local store = E.game:GetService("DataStoreService"):GetDataStore("DuelOG_v1")
	local function reset(p)
		p:SetAttribute("OG", nil)
		p:SetAttribute("OGNew", nil)
	end
	OGs.Forget()
	-- a maker wears it without taking a spot
	C0.Limit = 3
	OGs.Join(p1)
	check(p1:GetAttribute("OG") == 0 and store.data.First == nil and not p1:GetAttribute("OGNew"), "OG: a maker (and Studio) wears the tag, no spot taken, nothing saved")
	reset(p1)
	AdO.Is = function() return false end
	local opens = C0.Opens
	C0.Opens = os.time() + 1e6
	OGs.Join(p1)
	check(p1:GetAttribute("OG") == nil and store.data.First == nil, "OG: before the opening nobody takes a spot")
	C0.Opens = 0
	local d1 = PrO.Get(p1)
	local had, wore = d1.Owned.TitleOG, d1.Equipped.Title
	d1.Owned.TitleOG, d1.Equipped.Title = nil, nil
	OGs.Step()
	E.__STEP(0.1)
	check(p1:GetAttribute("OG") == 1 and p1:GetAttribute("OGNew") == true and d1.Owned.TitleOG and d1.Equipped.Title == "TitleOG", "OG: whoever was here when it opened gets a spot, the title, and wears it")
	reset(p1)
	OGs.Forget()
	OGs.Join(p1)
	check(p1:GetAttribute("OG") == 1 and not p1:GetAttribute("OGNew") and store.data.First.N == 1, "OG: the next visit (another server): the same number, no second spot")
	-- the DataStore does not answer: asked again, one spot
	store.Fail = 1
	OGs.Forget()
	OGs.Join(p2)
	check(p2:GetAttribute("OG") == nil and store.data.First.N == 1, "OG: no answer, no tag yet")
	OGs.Step()
	E.__STEP(0.1)
	check(p2:GetAttribute("OG") == 2 and store.data.First.N == 2, "OG: asked again by itself, one spot")
	-- another server gave the last spot meanwhile
	store.data.First = { N = 3, Ids = { ["1"] = 1, ["2"] = 2, ["900"] = 3 } }
	OGs.Join(p3)
	check(p3:GetAttribute("OG") == nil and store.data.First.N == 3 and store.data.First.Ids["3"] == nil, "OG: after the last spot nobody gets in")
	check(OGs.Has(900) and OGs.Has(1) and not OGs.Has(3) and LbO.OG(900), "OG: the leaderboards know who is on the list")
	C0.Limit = 250
	local full = { N = 0, Ids = {} }
	store.data.First = full
	OGs.Forget()
	for i = 1, 260 do
		local someone = E.__inst("Player")
		someone.UserId = 5000 + i
		someone.Parent = p1.Parent
		OGs.Join(someone)
		someone.Parent = nil
	end
	local n = 0
	for _ in pairs(store.data.First.Ids) do n += 1 end
	check(store.data.First.N == 250 and n == 250 and store.data.First.Ids["5250"] == 250 and store.data.First.Ids["5251"] == nil, "OG: exactly 250 players, not one more")
	-- the tag on the screens
	local KitO = env.require(cfolder.UIKit)
	local l = E.__inst("TextLabel")
	NT.Set(l, "A<B&C", true)
	check(l.RichText and l.Text:find("[OG]</font> A&lt;B&amp;C", 1, true) ~= nil and KitO.words(l) == "[OG] A<B&C", "name tag: in front of the name, whatever is in the name")
	NT.Set(l, "A<B", false)
	check(not l.RichText and l.Text == "A<B", "name tag: without it the name is as it was")
	Menu.Go("Main")
	E.__STEP(1)
	check(KitO.words(ms.CardName or Menu.Screens.Main.CardName):find("^%[OG%] ") ~= nil, "name tag: on your card on the home menu")
	check(not DuelConfig.ShopById.TitleOG.Price and not DuelConfig.Cosmetics.ForSale(DuelConfig.ShopById.TitleOG), "OG: never sold")
	reset(p1)
	reset(p2)
	d1.Owned.TitleOG, d1.Equipped.Title = had, wore
	PrO.Changed(p1)
	AdO.Is, C0.Limit, C0.Opens = realAdmin, 0, opens
	OGs.Forget()
	store.data.First = nil
end
-- SHOP: coins from the server, buy (with a confirm press) / equip; Robux products with id 0 are not shown
local Profile = env.require(sfolder.Profile)
local ShopScreen = env.require(cfolder.ShopScreen)
-- a new profile starts with StartCoins, plus the first login gift (and any mission finished in the fights above)
local START = Profile.Get(p1) and Profile.Get(p1).Coins or -1
do -- INTROS RETIRED (SchemaVersion 6): each one owned is paid back in coins once, and logged; nothing else moves
	local Cm = DuelConfig.Cosmetics
	local old = { SchemaVersion = 5, Coins = 100, Owned = { IntroSmoke = true, IntroStorm = true, TrailEmber = true }, Log = {} }
	local t = Profile.Migrate(old)
	check(t.SchemaVersion >= 6 and t.Coins == 100 + Cm.Retired.IntroSmoke + Cm.Retired.IntroStorm and t.IntroRefund == Cm.Retired.IntroSmoke + Cm.Retired.IntroStorm, "v6: owned intros become their coins")
	check(t.Owned.IntroSmoke == nil and t.Owned.TrailEmber == true and t.Log[#t.Log].R == "Intro refund", "v6: only the intros go, and the refund is logged")
	local again = Profile.Migrate(t)
	check(again.Coins == t.Coins, "the refund is paid once")
	local e = Profile.Migrate({ SchemaVersion = 6, Coins = 10, Owned = { EmoteGG = true, EmoteHaha = true }, Log = {} })
	check(e.SchemaVersion == Profile.Version and e.Coins == 10 + Cm.MadeFree.EmoteGG and e.EmoteRefund == Cm.MadeFree.EmoteGG and e.Log[#e.Log].R == "Free emotes refund", "v7: a bought GG is paid back (it is free now)")
	check(Profile.Migrate(e).Coins == e.Coins, "v7: paid once")
	local none = Profile.Migrate({ SchemaVersion = 5, Coins = 40, Owned = { TrailEmber = true } })
	check(none.Coins == 40 and none.IntroRefund == nil, "no intros owned: nothing changes")
	local intro = false
	for _, it in ipairs(DuelConfig.Shop.Items) do
		intro = intro or it.Kind == "Intro" or Cm.Retired[it.Id] ~= nil
	end
	for _, b in ipairs(DuelConfig.Products.Bundles) do
		for _, g in ipairs(b.Grants or {}) do
			intro = intro or Cm.Retired[g] ~= nil
		end
	end
	for _, ps in ipairs(DuelConfig.Products.Passes) do
		intro = intro or ps.Key == "IntroPack"
	end
	check(not intro and not table.find(Cm.Slots, "Intro"), "no intro is sold, granted or worn any more")
end
do -- ENTRANCES: every fighter has their own, built from their own animations, short enough for the intro
	local EntranceM = env.require(cfolder.Entrance)
	local SpriteSetM = env.require(RS.Duels.SpriteSet)
	local R = DuelConfig.Rounds
	local seen, ok, okAnims, okLen, bad = {}, true, true, true, ""
	for n, r in ipairs(DuelConfig.Roster) do
		local e = DuelConfig.Entrances[r.Name]
		if not (e and e.Steps and #e.Steps >= 2 and e.Say) then
			ok, bad = false, bad .. r.Name .. " "
		else
			local sig = {}
			for _, st in ipairs(e.Steps) do
				table.insert(sig, st.Anim)
				local set = SpriteSetM.For(n)
				local _, got = SpriteSetM.Def(set, st.Anim)
				if set.V == 2 and got ~= st.Anim then
					okAnims, bad = false, bad .. r.Name .. ":" .. st.Anim .. " "
				end
			end
			local key = table.concat(sig, ",")
			ok = ok and not seen[key] and not seen[e.Say]
			seen[key], seen[e.Say] = true, true
			okLen = okLen and EntranceM.Length(r.Name) <= R.EntranceTime - DuelConfig.Entrances.Stagger + 1e-6
		end
	end
	check(ok, "17 different entrances, one per fighter " .. bad)
	check(okAnims, "every entrance uses animations the fighter has " .. bad)
	check(okLen, "every entrance ends before ROUND 1 (the second fighter starts a beat later)")
	local p0 = EntranceM.Pose("VOLT", -1)
	check(p0 and p0.Y > 10 and p0.Anim == "fall", "before it starts, VOLT waits up in the sky (not standing on the mark)")
	local pd = EntranceM.Pose("VOLT", 0.5)
	check(pd and math.abs(pd.Y) < 1e-6, "VOLT lands on the mark")
	check(EntranceM.Pose("VOLT", EntranceM.Length("VOLT") + 0.01) == nil, "after the entrance: the fighter as normal")
	local door = EntranceM.Pose("SEIRYU", 0.1)
	check(door and door.W > 0 and door.W < 0.5, "SEIRYU steps out of an unseen door (the frame opens from the middle)")
	local seen1 = 0
	for i = 0, 20 do
		local q = EntranceM.Pose("NYX", i * 0.04)
		seen1 += q.Shown and 1 or 0
	end
	check(seen1 > 3 and seen1 < 21, "NYX flickers in")
end
check(START >= DuelConfig.Shop.StartCoins + DuelConfig.Progression.Login[1] and p1:GetAttribute("Coins") == START and Profile.Get(p1).Prog.LoginStep == 1, "a new profile starts with coins (and the first login gift)")
Menu.Go("Main")
settle()
click(ms.Nav.Opt_Shop)
settle()
local shop = gui.Shop.Stage.Box
local function shopIds()
	local t = {}
	for _, e in ipairs(ShopScreen.Entries()) do
		table.insert(t, e.Item and e.Item.Id or e.Key)
	end
	return t
end
check(gui.Shop.Visible and shop.TopBar.Purse.Coins.Text == tostring(START) and shop.TopBar.Purse:FindFirstChild("Coins") ~= nil, "SHOP opens with your CLASH COINS")
check(not shop.Tab_ROBUX.Visible and not shop:FindFirstChild("Tab_VIP") and not shop:FindFirstChild("Tab_COINS"), "no Robux product set up: no ROBUX STORE (nothing fake)")
check(#DuelConfig.Cosmetics.SkinsOut == 0 and not shop.Tab_SKINS.Visible, "no skins released before the public release: no CHARACTER SKINS in the shop")
check(shop.Tab_FEATURED.Visible and shop.Tab_WEAPON.Visible and shop.Tab_VICTORY.Visible and shop.Tab_EMOTES.Visible and shop.Tab_PROFILE.Visible and shop.Tab_LOCKER.Visible, "the cosmetic categories and the LOCKER")
check(ShopScreen.Tab == "Featured" and #ShopScreen.Entries() > 0 and shop.Card1.Visible, "FEATURED opens first, with cards")
for _, e in ipairs(ShopScreen.Entries()) do
	check(e.Item and DuelConfig.Cosmetics.ForSale(e.Item), "featured: only what is really on sale (" .. tostring(e.Key) .. ")")
end
-- PROFILE COSMETICS: kind chips, pages
click(shop.Tab_PROFILE)
check(shop.Chip_ALL.Visible and shop.Chip_BANNER.Visible and shop.Chip_BORDER.Visible and shop.Chip_TITLE.Visible and not shop.Chip_TRAIL.Visible, "PROFILE: chips for its kinds (NAMEPLATES / BORDERS / TITLES)")
check(shop.Chip_BANNER.Label.Text == "NAMEPLATES", "banners are called NAMEPLATES")
click(shop.Chip_BANNER)
local allBanner = true
for _, e in ipairs(ShopScreen.Entries()) do
	allBanner = allBanner and e.Item.Kind == "Banner"
end
check(allBanner and shop.Btn_NEXT.Visible and shop.Page.Text:match("^1 / %d") ~= nil, "a chip filters the kind; more than fit: pages")
click(shop.Btn_NEXT)
check(shop.Page.Text:match("^2 / ") ~= nil and shop.Card1.Visible, "the next page shows the rest")
click(shop.Btn_PREV)
local first = DuelConfig.Shop.Items[1]
check(ShopScreen.Entries()[1].Item == first and shop.Card1.ItemName.Text == first.Name and shop.Card1.PriceBox.Price.Text == tostring(first.Price) and shop.Card1.PriceBox.Coin.Visible, "cards show name and coin price")
click(shop.Card1)
check(shop.Panel.ItemName.Text == first.Name and shop.Panel.Btn_ACTION.Label.Text == "BUY " .. first.Price and shop.Panel.Kind.Text:find("NAMEPLATE", 1, true), "pressing a card shows it in the PREVIEW with BUY")
check(shop.Panel.Well:FindFirstChild("Plate") and shop.Panel.Well.Plate.BackgroundColor3 == first.Color, "a nameplate preview in its colour")
click(shop.Panel.Btn_ACTION)
E.__STEP(0.1)
check(not shop.Modal.Visible and not Profile.Get(p1).Owned[first.Id] and Profile.Get(p1).Coins == START, "not enough coins: nothing bought, no window")
send(p1, "Buy", "NoSuchItem")
send(p1, "Equip", first.Id)
check(Profile.Get(p1).Equipped.Banner == nil, "bad requests change nothing")
local W0, L0 = Profile.Get(p1).Wins, Profile.Get(p1).Losses
local RewardsM, RC = env.require(sfolder.Rewards), env.require(RS.Duels.RewardConfig)
Profile.Get(p1).Prog.Stats.Streak = 0
Profile.Get(p1).Day = { D = math.floor(RewardsM.Now() / 86400), Coins = 0, Won = true }
local won = RewardsM.Match(p1, { Mode = "Cpu", Won = true, Cpu = "Hard", Seconds = 90 })
local lost = RewardsM.Match(p1, { Mode = "Cpu", Won = false, Cpu = "Hard", Seconds = 90 })
E.__STEP(0.1)
check(won.Coins == RC.Cpu.Hard[1] and lost.Coins == RC.Cpu.Loss[1] and Profile.Get(p1).Coins >= START + won.Coins + lost.Coins and Profile.Get(p1).Wins == W0 + 1 and Profile.Get(p1).Losses == L0 + 1, "wins and losses pay coins")
Profile.Grant(p1, 60, "test")
E.__STEP(0.1)
click(shop.Panel.Btn_ACTION)
check(shop.Modal.Visible and shop.Modal.Window.Question.Text == "BUY " .. first.Name .. "?" and shop.Modal.Window.PriceLine.Price.Text == first.Price .. " CLASH COINS", "a coin purchase opens a confirmation window with the price")
check(shop.Modal.Window.After.Text:find("AFTER: " .. (Profile.Get(p1).Coins - first.Price), 1, true), "it says what you will have left")
click(shop.Modal.Window.Btn_NO)
E.__STEP(0.1)
check(not shop.Modal.Visible and not Profile.Get(p1).Owned[first.Id], "CANCEL: nothing bought")
click(shop.Panel.Btn_ACTION)
click(shop.Modal.Window.Btn_YES)
E.__STEP(0.1)
check(Profile.Get(p1).Owned[first.Id] and Profile.Get(p1).Equipped.Banner == first.Id and p1:GetAttribute("Banner") == first.Id, "BUY: bought and equipped")
check(shop.Panel.Btn_ACTION.Label.Text == "UNEQUIP" and shop.Card1.PriceBox.Price.Text == "EQUIPPED" and shop.Card1.Ribbon.Visible and shop.TopBar.Purse.Coins.Text == tostring(Profile.Get(p1).Coins), "the shop redraws from the server (EQUIPPED, coins)")
click(shop.Panel.Btn_ACTION)
E.__STEP(0.1)
check(Profile.Get(p1).Equipped.Banner == nil and shop.Panel.Btn_ACTION.Label.Text == "EQUIP", "UNEQUIP takes it off; EQUIP puts it back")
send(p1, "Equip", first.Id)
click(shop.Chip_TITLE)
check(shop.Card1.Well.Plate.TitleText.Text == ShopScreen.Entries()[1].Name and shop.Card1.Well.Plate.BackgroundColor3 == first.Color, "TITLES: the preview plate shows the title on your equipped nameplate")
do -- everything sold for Robux has a picture of its own
	local Art = env.require(cfolder.ShopArt)
	local none, seen = {}, {}
	local function has(key)
		if not Art[key] or not table.find(Art.Order, key) then
			table.insert(none, key)
		end
	end
	for _, list in ipairs({ DuelConfig.Products.Coins, DuelConfig.Products.Passes, DuelConfig.Products.Bundles }) do
		for _, d in ipairs(list) do
			has(d.Key)
		end
	end
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Robux then
			has(it.Robux.Key)
		end
	end
	has("Club")
	has("Season")
	check(#none == 0, "every Robux product has its picture: " .. table.concat(none, ", "))
	-- each one drawn on a card, and in the preview with what is inside
	local tab, chip = ShopScreen.Tab, ShopScreen.Chip
	ShopScreen.SetTest(true)
	shop.Tab_ROBUX.Activated:Fire()
	settle()
	for _, k in ipairs({ "COINS", "EXCLUSIVE", "BUNDLES", "PASSES" }) do
		shop["Chip_" .. k].Activated:Fire()
		settle()
		for i = 1, 6 do
			local card = shop["Card" .. i]
			if card.Visible then
				seen[k] = (seen[k] or 0) + 1
				check(card.Well:FindFirstChild("Art") ~= nil, "a picture on the card of " .. card.ItemName.Text)
			end
		end
	end
	check((seen.COINS or 0) == 4 and (seen.BUNDLES or 0) == 0 or (seen.BUNDLES or 0) == 3, "coins, bundles and passes are listed")
	shop.Chip_BUNDLES.Activated:Fire()
	settle()
	shop.Card3.Activated:Fire()
	settle()
	local inside, well = 0, nil
	for _, d in ipairs(shop:GetDescendants()) do
		if d.Name:match("^Inside%d") then
			inside += 1
			well = d.Parent
		end
	end
	check(inside == 5 and well:FindFirstChild("Art") ~= nil, "the STARTER BUNDLE's preview shows its four items and the coins (" .. inside .. ")")
	ShopScreen.SetTest(false)
	shop["Tab_" .. ({ Profile = "PROFILE", Featured = "FEATURED" })[tab]].Activated:Fire()
	settle()
	ShopScreen.Chip = chip
	ShopScreen.Refresh()
end
check(ShopScreen.TierOf({ Price = 60 }).Name == "COMMON" and ShopScreen.TierOf({}).Name == DuelConfig.Shop.Special.Name, "tier labels by price")
-- search and the owned filter
click(shop.Chip_ALL)
shop.TopBar.Search.Text = "ember"
E.__STEP(0.1)
local found = ShopScreen.Entries()
check(#found >= 1 and found[1].Name:lower():find("ember", 1, true), "SEARCH filters by name")
shop.TopBar.Search.Text = "zzzznothing"
E.__STEP(0.1)
check(shop.Empty.Visible and shop.Empty.Text == "NOTHING MATCHES YOUR SEARCH", "a search with no results says so")
shop.TopBar.Search.Text = ""
click(shop.Chip_ALL)
click(shop.TopBar.Btn_OWNED)
check(shop.TopBar.Btn_OWNED.Label.Text == "OWNED" and #ShopScreen.Entries() >= 1 and ShopScreen.Entries()[1].Item.Id == first.Id, "SHOW: OWNED lists what you have")
click(shop.TopBar.Btn_OWNED)
local notOwned = true
for _, e in ipairs(ShopScreen.Entries()) do
	notOwned = notOwned and not Profile.Get(p1).Owned[e.Item.Id]
end
check(notOwned and shop.TopBar.Btn_OWNED.Label.Text == "NOT OWNED", "SHOW: NOT OWNED")
click(shop.TopBar.Btn_OWNED)
-- effects and emotes preview as they play in the fight
click(shop.Tab_WEAPON)
check(shop.Chip_TRAIL.Visible and shop.Chip_SPARK.Visible and shop.Chip_ULTFX.Visible, "WEAPON EFFECTS: TRAILS / HIT EFFECTS / ULTIMATE FX")
click(shop.Card1)
check(shop.Panel.Well:FindFirstChild("CosFx") ~= nil and #shop.Panel.Well.CosFx:GetChildren() > 4, "an effect is previewed in pixels in the panel")
click(shop.Tab_EMOTES)
check(shop.Card1.Well:FindFirstChild("Bubble") ~= nil, "emote cards show the sticker bubble")
click(shop.Tab_VICTORY)
click(shop.Card1)
E.__STEP(0.3)
check(shop.Panel.Well:FindFirstChild("CosFx") ~= nil, "a victory animation plays in the preview")
-- the LOCKER: everything owned, loadout presets
click(shop.Tab_LOCKER)
check(ShopScreen.Tab == "Locker" and shop.Card1.ItemName.Text == first.Name and shop.Load1.Visible and shop.Load2.Visible and not shop.Load3.Visible, "LOCKER: what you own, " .. DuelConfig.Cosmetics.Loadouts.Base .. " loadout slots")
click(shop.Btn_SAVE)
E.__STEP(0.1)
check(Profile.Get(p1).Loadouts[1] and Profile.Get(p1).Loadouts[1].Equipped.Banner == first.Id and shop.Load1.Label.Text ~= "", "SAVE: loadout 1 holds what you have on")
send(p1, "Equip", "Banner")
click(shop.Btn_WEAR)
E.__STEP(0.1)
check(Profile.Get(p1).Equipped.Banner == first.Id, "WEAR: the loadout goes back on")
click(shop.Btn_KIND)
check(ShopScreen.Chip == "Trail" and shop.Btn_KIND.Text:find("TRAIL", 1, true), "the LOCKER's kind button cycles through the kinds, past the skins that are not out")
for _ = 1, 9 do -- (ALL + the 9 kinds left while no skins are out)
	click(shop.Btn_KIND)
end
check(ShopScreen.Chip == "All", "and back to ALL")
do -- the framed window: BACK has the same place as on every page
	local back = shop.Btn_BACK
	check(back.AbsolutePosition.X > 1500 and back.AbsolutePosition.Y > 950 and back.Label.Text == "BACK" and back.Label.ZIndex > back.ZIndex, "BACK sits bottom right, as on every page")
	check(shop.TitleBanner.Title.Text == "SHOP" and shop.TopBar and shop.Card1.ItemName:FindFirstChildOfClass("UIStroke") ~= nil, "SHOP: a title banner, a top bar, white text with a black outline")
	local low, side = 0, shop.Panel
	for k = 1, 6 do
		local c = shop["Card" .. k]
		low = math.max(low, c.AbsolutePosition.Y + c.AbsoluteSize.Y)
	end
	check(low < back.AbsolutePosition.Y and side.AbsolutePosition.Y + side.AbsoluteSize.Y <= back.AbsolutePosition.Y and side.AbsolutePosition.X + side.AbsoluteSize.X <= 1920, "the cards and the preview end above BACK, on the screen (" .. low .. ")")
	for _, d in ipairs(shop.Modal:GetDescendants()) do
		if d:IsA("GuiObject") and d.ZIndex < shop.Modal.ZIndex then
			check(false, "the confirmation window sits above the shop (" .. d.Name .. ")")
			break
		end
	end
end
click(shop.Tab_PROFILE)
env.require(sfolder.Rewards).Tutorial(p1)
local c0 = Profile.Get(p1).Coins
env.require(sfolder.Rewards).Tutorial(p1)
check(Profile.Get(p1).Coins == c0 and Profile.Get(p1).TutorialDone, "the tutorial pays once")
check(Profile.Clean({ Coins = -5, Owned = { Fake = true, [first.Id] = true }, Equipped = { Banner = "TitleRookie" } }).Coins == DuelConfig.Shop.StartCoins, "saved profiles are checked before they are kept")
check(Profile.Clean({ Owned = { SparkJade = true }, Equipped = { Spark = "SparkJade" } }).Equipped.Spark == "SparkJade" and Profile.Clean({ Owned = {}, Equipped = { Spark = "SparkJade" } }).Equipped.Spark == nil, "HIT SPARKS: kept only when owned")
shop.Btn_BACK.Activated:Fire()
settle()
check(Menu.Current == "Main", "BACK leaves the shop")
Menu.Go("Settings")
settle()
-- CONTROLS: click a key, press the new one; a clash asks first
click(sbox.Tab_CONTROLS)
check(sbox.Controls.Visible and sbox.Btn_RESET.Visible, "CONTROLS tab lists the bindings")
check(sbox.Controls.Key_Light.Label.Text == "J" and sbox.Controls.Pad_Light.Text == "X", "each action shows its key and gamepad button")
click(sbox.Controls.Key_Light)
check(sbox.Controls.Key_Light.Label.Text == "PRESS A KEY", "waiting for the next key")
local UIS = E.game:GetService("UserInputService")
local function keyPress(code)
	UIS.InputBegan:Fire({ KeyCode = code, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
	UIS.InputEnded:Fire({ KeyCode = code, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
	E.__STEP(0.05)
end
keyPress(E.Enum.KeyCode.H)
check(Input.Key("Light") == "H" and sbox.Controls.Key_Light.Label.Text == "H", "the pressed key is now LIGHT ATTACK")
click(sbox.Controls.Key_Light)
keyPress(E.Enum.KeyCode.K)
check(Input.Key("Light") == "H" and sbox.Clash.Visible, "a key in use: nothing changes, the clash is shown")
click(sbox.Clash.Btn_SWAP)
check(Input.Key("Light") == "K" and Input.Key("Heavy") == "H" and not sbox.Clash.Visible, "SWAP resolves it")
click(sbox.Btn_RESET)
check(Input.Key("Light") == "J" and Input.Key("Heavy") == "K", "RESET DEFAULTS")
settle()
check(sbox.Title.Text == "SETTINGS" and sbox:FindFirstChild("TitleShadow") ~= nil, "SETTINGS uses the shared header")
do
	sbox.Tab_AUDIO.Activated:Fire()
	E.__STEP(0.05)
	local lit = 0
	for _, seg in ipairs(sbox.Audio:GetChildren()) do
		if seg.Name:match("^Level") and seg.BackgroundColor3 == DuelConfig.Ui.Cyan then
			lit += 1
		end
	end
	check(lit > 0, "volume rows show a level meter")
	sbox.Tab_AUDIO.MouseLeave:Fire()
	check(sbox.Tab_AUDIO.BackgroundColor3 == DuelConfig.Ui.Red, "leaving the active tab with the mouse keeps it lit")
	sbox.Tab_CONTROLS.Activated:Fire()
	E.__STEP(0.05)
end
click(sbox.Btn_BACK)
settle()
click(ms.Nav.Opt_Credits)
settle()
check(gui.Credits.Visible, "CREDITS opens")
do
	local cb = gui.Credits.Stage.Box
	check(cb.Title.Text == "CREDITS" and cb:FindFirstChild("TitleShadow") ~= nil and cb.PageBack.Visible, "CREDITS uses the shared page (title, panels)")
	check(#cb.Roster.Strip:GetChildren() == #DuelConfig.Roster * 2 and cb.Thanks.Text:find("THANK YOU", 1, true) ~= nil, "credits: every fighter's face on a looping strip, and a thank-you")
	local x0 = cb.Roster.Strip.Position.X.Scale
	local reel = cb.Roll.Reel
	local y0 = reel.Position.Y.Scale
	E.__STEP(0.5)
	check(cb.Roster.Strip.Position.X.Scale ~= x0 and cb.Thanks.TextTransparency == 0, "the roster strip drifts; the thank-you has arrived")
	-- the reel: a title card, the creator's roles, every fighter with their title, every stage; it rolls up and loops
	check(reel.TitleCard.Text == "PIXEL CLASH" and cb.Roll.ClipsDescendants and cb.Roll:FindFirstChild("FadeTop") and cb.Roll:FindFirstChild("FadeBottom"), "credits: a title card in a faded reel window")
	local castOk = true
	for k, ftr in ipairs(DuelConfig.Roster) do
		local nm, tt = reel:FindFirstChild("Cast" .. k), reel:FindFirstChild("CastTitle" .. k)
		castOk = castOk and nm and nm.Text == ftr.Name and tt and tt.Text == string.upper(ftr.Title or "")
	end
	check(castOk, "STARRING: every fighter and their title")
	local MapsC = env.require(RS.Duels.Maps)
	check(#MapsC.List() > 0 and reel:FindFirstChild("Stage" .. #MapsC.List()) and reel["Stage1"].Text == MapsC.List()[1].Name, "THE STAGES: every fight stage")
	local named = {}
	for _, d in ipairs(reel:GetChildren()) do
		if d:IsA("TextLabel") then
			named[d.Text] = true
		end
	end
	check(named["fretflamingkai"] and named["CREATED AND DIRECTED BY"] and named["MADE WITH ROBLOX STUDIO"], "the roles name the game's creator")
	check(reel.Position.Y.Scale < y0, "the reel rolls up")
	local cs = Menu.Screens.Credits
	local o = cs.Offset
	cs:OnKey(E.Enum.KeyCode.Space)
	E.__STEP(0.5)
	check(cs.Fast and cs.Offset - o > 0.5 * 0.07 * 3, "SPACE fast-forwards the roll")
	cs:OnKey(E.Enum.KeyCode.Space)
	cs.Offset = cs.ReelHeight + 2
	E.__STEP(0.1)
	check(cs.Offset < 0.1, "at the end it rolls again from the top")
	local before = cs.Offset
	cs:OnKey(E.Enum.KeyCode.Down)
	check(cs.Offset > before, "DOWN scrolls by hand")
	check(math.abs(cb.Position.Y.Scale - 0.5) < 1e-3 and math.abs(cb.Position.Y.Offset) <= 1, "panels rise into place and settle")
end
Menu.Screens.Credits:OnKey(E.Enum.KeyCode.Escape)
check(Menu.Current == "Credits", "Esc is Roblox's own menu: it does not leave a screen (Backspace does)")
Menu.Screens.Credits:OnKey(E.Enum.KeyCode.Backspace)
settle()
check(main.Visible, "Backspace returns to the main menu")
do -- FIRST VISIT: on the home page a window offers the tutorial; SKIP is saved and never asked again
	local TP = env.require(cfolder.TutorialPrompt)
	local pd = Profile.Get(p1)
	local savedDone, savedSkip = pd.TutorialDone, pd.TutorialSkipped
	pd.TutorialDone, pd.TutorialSkipped = false, false
	TP.Asked = false
	TP.Apply({ DataLoaded = false, TutorialDone = false })
	E.__STEP(1.5)
	check(not TP.Visible, "no tutorial window while the profile did not load")
	TP.Apply({ DataLoaded = true, TutorialDone = true })
	E.__STEP(1.5)
	check(not TP.Visible, "no tutorial window once the tutorial is done")
	TP.Apply({ DataLoaded = true, TutorialDone = false, TutorialSkipped = false })
	E.__STEP(0.3)
	check(not TP.Visible, "the home page shows first: the window waits a moment")
	E.__STEP(1.2)
	local veil = gui:FindFirstChild("TutorialPrompt")
	check(TP.Visible and veil and veil.Visible and veil.Box.Btn_PLAYTUTORIAL and veil.Box.Btn_SKIP, "a new player on the home page: PLAY TUTORIAL or SKIP")
	check(veil.Box.Btn_SKIP.Label.ZIndex > veil.ZIndex and veil.Box.ZIndex > veil.ZIndex, "the window draws above its dimmed backdrop")
	local cur = Menu.Current
	check(TP.OnKey(E.Enum.KeyCode.Down) and Menu.Current == cur, "while it is open the home page gets no keys")
	TP.OnKey(E.Enum.KeyCode.Backspace)
	check(not TP.Visible and pd.TutorialSkipped == true, "SKIP (Backspace) closes it and the server saves it")
	TP.Apply({ DataLoaded = true, TutorialDone = false, TutorialSkipped = true })
	TP.Asked = false
	E.__STEP(1.5)
	check(not TP.Visible, "skipped once: never asked again")
	Net.OnServerEvent:Fire(p1, "TutorialSkip", { "junk" })
	check(Profile.SkipTutorial(p1) == false, "a second skip changes nothing")
	pd.TutorialDone, pd.TutorialSkipped = savedDone, savedSkip
	TP.Asked = true
end
-- character select
click(ms.Nav.Opt_Select)
settle()
local sel = Menu.Screens.Select
local ss = gui.Select.Stage
check(gui.Select.Visible and Menu.Current == "Select", "CHARACTER SELECT opens")
do -- SKINS on CHARACTERS: the palette strip shows the fighter's skin, previews it on the fighter in the middle
	-- and wears it when it is yours (Net "Equip"); the roster tile wears it too
	local CSm = env.require(cfolder.CharacterSelect)
	check(not ss.Skins.Visible, "no skins released: no SKINS strip on CHARACTERS")
	do -- an owner from before: nothing old is shown or worn, nothing is lost
		local d = Profile.Get(p1)
		local own, worn = d.Owned.SkinVolt, d.Equipped.Skins.VOLT
		d.Owned.SkinVolt, d.Equipped.Skins.VOLT = true, "SkinVolt"
		send(p1, "GetProfile")
		E.__STEP(0.1)
		sel:SetCursor(2)
		E.__STEP(0.6)
		check(Profile.SkinOf(p1, "VOLT") == "" and CSm.WornSkin("VOLT") == nil and sel.Fighter.Skin == nil and sel.Tiles[2].Face.Skin == nil, "a held-back skin somebody wore: the fighter in their own colours")
		check(Profile.CleanEquipped(d.Equipped, d.Owned, false).Skins.VOLT == "SkinVolt" and d.Owned.SkinVolt, "it stays theirs in the save")
		ShopScreen.Tab, ShopScreen.Chip = "Locker", "All"
		local shown = 0
		for _, e in ipairs(ShopScreen.Entries()) do
			shown += e.Item and e.Item.Kind == "Skin" and 1 or 0
		end
		check(shown == 0, "and it is not in the LOCKER")
		check(env.require(RS.Duels.SpriteSet).For(2, "SkinVolt") == env.require(RS.Duels.SpriteSet).For(2), "its old sheets are never drawn")
		local coins = d.Coins
		d.Coins = 5000
		send(p1, "Buy", "SkinKodi")
		check(not d.Owned.SkinKodi and d.Coins == 5000, "the server sells no held-back skin")
		send(p1, "Equip", "SkinVolt")
		d.Coins = coins
		d.Owned.SkinVolt, d.Equipped.Skins.VOLT = own, worn
	end
	releaseSkins(true) -- (from here on the skins themselves are tested)
	send(p1, "GetProfile")
	E.__STEP(0.1)
	check(ss.Skins.Visible, "a batch released: the strip is back")
	local skin
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Kind == "Skin" and DuelConfig.Cosmetics.Uploaded(it) then
			skin = it
			break
		end
	end
	check(skin ~= nil, "a skin with its art uploaded to test with")
	local n, fname = skin.Fighter, DuelConfig.Roster[skin.Fighter].Name
	local pd = Profile.Get(p1)
	local hadOwn, hadWorn = pd.Owned[skin.Id], pd.Equipped.Skins[fname]
	pd.Owned[skin.Id], pd.Equipped.Skins[fname] = nil, nil
	send(p1, "GetProfile")
	E.__STEP(0.1)
	sel:SetCursor(n)
	E.__STEP(0.6)
	local strip = ss.Skins
	check(strip.Swatch1.C1.ZIndex >= strip.Swatch1.ZIndex and strip.Swatch1:FindFirstChild("SkinSlab") == nil, "SKINS: the colours are drawn over their box, not behind it")
	check(CSm.SkinFor(n) == skin and strip.Swatch1.Visible and strip.Swatch2.Visible and strip.Swatch2.Lock.Visible, "SKINS: DEFAULT and the fighter's skin, locked while not owned")
	check(strip.Note.Text == "DEFAULT" and strip.Hint.Text == "WEARING" and strip.Swatch1.On.Visible, "SKINS: the default palette is worn")
	click(strip.Swatch2)
	check(sel.Fighter.Skin == skin.Id and strip.Note.Text ~= "DEFAULT" and strip.Hint.Text:find("COINS", 1, true) ~= nil, "a skin not owned: previewed on the fighter in the middle, with its price")
	check(pd.Equipped.Skins[fname] == nil, "a skin not owned is never worn")
	click(strip.Swatch1)
	check(sel.Fighter.Skin == nil, "DEFAULT: the fighter in their own colours again")
	pd.Owned[skin.Id] = true
	send(p1, "GetProfile")
	E.__STEP(0.1)
	check(not strip.Swatch2.Lock.Visible, "an owned skin is unlocked")
	click(strip.Swatch2)
	E.__STEP(0.2)
	check(pd.Equipped.Skins[fname] == skin.Id and sel.Fighter.Skin == skin.Id, "pressing an owned skin wears it (the server equips it)")
	check(strip.Hint.Text == "WEARING" and strip.Swatch2.On.Visible and not strip.Swatch1.On.Visible, "the worn palette is marked")
	check(sel.Tiles[n].Face.Skin == skin.Id, "the roster tile wears the skin too")
	check(strip.Swatch2.C1.BackgroundColor3 ~= strip.Swatch1.C1.BackgroundColor3, "the skin's palette is in its own colours")
	sel:SetCursor(n == 1 and 2 or 1)
	E.__STEP(0.3)
	sel:SetCursor(n)
	E.__STEP(0.6)
	check(sel.Fighter.Skin == skin.Id, "coming back to the fighter: shown in the skin they wear")
	click(strip.Swatch1)
	E.__STEP(0.2)
	check(pd.Equipped.Skins[fname] == nil and sel.Fighter.Skin == nil, "DEFAULT takes the skin off")
	-- the HUD and the cut-in: the skin's damage faces once that sheet is uploaded, else the skin-coloured bust
	local P = DuelConfig.Art.Portraits
	local savedSkinId = P.SkinId
	P.SkinId = 0
	check(DuelConfig.PortraitSheet(n, skin.Id) == nil and DuelConfig.PortraitSheet(n, nil) == P.Id, "no skin faces uploaded: a skin wearer gets the skin-coloured bust, never the default faces")
	P.SkinId = 4242
	check(DuelConfig.PortraitSheet(n, skin.Id) == 4242 and DuelConfig.PortraitSheet(n == 1 and 2 or 1, skin.Id) == P.Id, "skin faces uploaded: the skin's sheet, only for its own fighter")
	P.SkinId = savedSkinId
	pd.Owned[skin.Id], pd.Equipped.Skins[fname] = hadOwn, hadWorn
	send(p1, "GetProfile")
	E.__STEP(0.1)
	sel:SetCursor(1)
	E.__STEP(0.3)
end
-- SHARP PIXELS in the menus: the showcase art, roster faces and the exhibition bout draw at a whole-number
-- scale with their corners on whole screen pixels, at every screen size
do
	local FighterArtM = env.require(cfolder.FighterArt)
	local function sharpLabel(img, w, h)
		local sz, ap = img.AbsoluteSize, img.AbsolutePosition
		local sc = sz.Y / h
		local even = (sc >= 1 and math.abs(sc - math.floor(sc + 0.5)) < 1e-6) or math.abs(sc - 0.5) < 1e-6 or math.abs(sc - 0.25) < 1e-6
		return even and math.abs(sz.X / w - sc) < 1e-6
			and math.abs(ap.X - math.floor(ap.X + 0.5)) < 1e-6 and math.abs(ap.Y - math.floor(ap.Y + 0.5)) < 1e-6, sc
	end
	for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 764 }, { 844, 390 } }) do
		E.__VIEWPORT(vp[1], vp[2])
		E.__STEP(0.05)
		local fl = sel.Fighter.Label
		local rs = fl.ImageRectSize
		local okF, scF = sharpLabel(fl, math.abs(rs.X), rs.Y)
		check(okF, vp[1] .. "x" .. vp[2] .. ": select showcase art at a whole-number scale (" .. tostring(scF) .. ")")
		local face = ss.Grid.Tile1.FaceBox.Face
		local okT = sharpLabel(face, math.abs(face.ImageRectSize.X), face.ImageRectSize.Y)
		check(okT, vp[1] .. "x" .. vp[2] .. ": roster face at a whole-number scale (" .. face.AbsoluteSize.X .. "," .. face.AbsoluteSize.Y .. " rect " .. face.ImageRectSize.X .. "," .. face.ImageRectSize.Y .. " pos " .. face.AbsolutePosition.X .. "," .. face.AbsolutePosition.Y .. ")")
	end
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.05)
end
local nTiles = 0
for _, c in ipairs(ss.Grid:GetChildren()) do
	nTiles += c.Name:sub(1, 4) == "Tile" and 1 or 0
end
check(nTiles == DuelConfig.RosterSlots and DuelConfig.RosterSlots == 18 and DuelConfig.RosterCols == 6, "6 x 3 roster grid")
check(#DuelConfig.Roster == 17, "17 drawn fighters")
do -- SIZING: at every screen shape the parts keep to their places and never cover each other
	local okAll, why = true, ""
	for _, vp in ipairs({ { 2340, 1080 }, { 1920, 1080 }, { 1366, 768 }, { 1024, 768 } }) do -- (phones have their own page, checked at the end)
		E.__VIEWPORT(vp[1], vp[2])
		E.__STEP(0.05)
		local function ends(o)
			return o.AbsolutePosition.X, o.AbsolutePosition.Y, o.AbsolutePosition.X + o.AbsoluteSize.X, o.AbsolutePosition.Y + o.AbsoluteSize.Y
		end
		local _, _, gr, gb = ends(ss.Grid)
		local _, mt, _, mb = ends(ss.Mastery)
		local _, lt, _, lb = ends(ss.Lore)
		local il, it, ir, ib = ends(ss.Info)
		local _, bt = ends(ss.Btn_CONFIRM)
		local ratio = ss.Grid.Tile1.AbsoluteSize.X / ss.Grid.Tile1.AbsoluteSize.Y
		local good = gb <= mt and mb <= lt and gr < il and ib <= bt and lb <= bt and ir <= ss.AbsolutePosition.X + ss.AbsoluteSize.X and math.abs(ratio - 42 / 50) < 0.02
		if not good then
			okAll, why = false, vp[1] .. "x" .. vp[2]
		end
	end
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.05)
	check(okAll, "CHARACTERS lays out for wide phones, 16:9, 4:3; tiles keep their shape " .. why)
end
check(ss.Grid.Tile1.Accent.NameTag.Text == DuelConfig.Roster[1].Name, "each tile names its fighter")
do -- KODI and RIME hold their pose on CHARACTERS (their idle rows shift the feet and read as walking off)
	check(DuelConfig.Roster[1].HoldPose and DuelConfig.Roster[9].HoldPose, "KODI and RIME are marked to hold their CHARACTERS pose")
	local was = sel.Cursor
	sel:SetCursor(9)
	E.__STEP(4)
	local rimeHeld = sel.Fighter.Anim == "victory"
	sel:SetCursor(3)
	E.__STEP(4)
	local gantoIdles = sel.Fighter.Anim ~= "victory"
	sel:SetCursor(was)
	E.__STEP(0.05)
	check(rimeHeld and gantoIdles, "RIME stays in the pose; other fighters go back to idle after it")
end
check(ss.Info.ZIndex > ss.Showcase.Fighter.ZIndex and ss.Grid.ZIndex > ss.Showcase.Fighter.ZIndex and ss.Mastery.ZIndex > ss.Showcase.Fighter.ZIndex and ss.Lore.ZIndex > ss.Showcase.Fighter.ZIndex, "a big fighter goes under the roster and the panels, never over the lore or a name")
do -- Global ZIndex sorting (a script-made ScreenGui in Studio): nothing inside a panel may sit below the panel's fill
	local under = nil
	for _, pn in ipairs({ ss.Info, ss.Mastery, ss.Skins, ss.Grid }) do
		for _, d in ipairs(pn:GetDescendants()) do
			if d:IsA("GuiObject") and d.ZIndex < pn.ZIndex then under = pn.Name .. "." .. d.Name end
		end
	end
	check(under == nil, "every part of the CHARACTERS panels draws above the panel itself under Global sorting (" .. tostring(under) .. ")")
end
do -- the pointed-at fighter's name is over its strip
	local acc = ss.Grid["Tile" .. sel.Cursor].Accent
	check(acc.NameTag.ZIndex > acc.ZIndex, "the pointed-at fighter's name stays on top of its strip")
end
check(ss.Grid.Tile18.Q.Text == "?" and ss.Mastery.Level.Text:find("MASTERY", 1, true) and ss.Mastery.Track.Shine and ss.Mastery.Next.Text ~= "", "the \"?\" tile, and a slim mastery bar (XP bar with a shine, the next reward) under the grid")
do -- SKINS: the default palette first; the skin's palette only when that fighter has a skin with its art uploaded
	local CSm = env.require(cfolder.CharacterSelect)
	local has = CSm.SkinFor(sel.Cursor) ~= nil
	check(ss.Skins.Swatch1.C1.BackgroundColor3 == DuelConfig.Roster[sel.Cursor].Accent and ss.Skins.Swatch2.Visible == has and ss.Skins:FindFirstChild("Swatch3") == nil, "SKINS: the default palette, and the skin's only when it exists (nothing faked)")
end
check(ss.Grid.Tile18:FindFirstChild("Q") ~= nil and ss.Grid.Tile17.FaceBox:FindFirstChild("Face") ~= nil and ss.Grid.Tile17.Pip1 ~= nil, "drawn fighters have faces and a difficulty pip, the spare slot is a \"?\" tile")
check(ss.Grid.Tile1.FaceBox.Face.ImageRectSize.X == math.floor((DuelConfig.Art.Showcase > 0 and Sheet.Fighters[1].Show.Head.Size or Sheet.Fighters[1].Head.Size) * 1.15), "roster portraits crop the head (a little wider)")
check(sel.Cursor == Menu.Chosen and ss.Story.NameClip.FighterName.Text == DuelConfig.Roster[Menu.Chosen].Name, "cursor starts on the chosen fighter")
sel:OnKey(E.Enum.KeyCode.Right)
E.__STEP(0.05)
check(sel.Cursor == 2 and ss.Grid.Tile2.P1.Visible and not ss.Grid.Tile1.P1.Visible, "right moves the P1 marker")
check(ss.Showcase:FindFirstChild("Ghost") == nil and ss.Story.NameClip.Size.X.Scale < 1 and ss.Lore.FighterBio.MaxVisibleGraphemes >= 0, "switching fighters: one fighter at a time, the name wipes in, the lore types in")
check(math.abs(ss.Grid.Tile1.Position.Y.Scale - ss.Grid.Tile2.Position.Y.Scale - 4 / 162) < 1e-4 and ss.Grid.Tile2.PixFrame.Up.BackgroundColor3 == DuelConfig.Ui.Paper and ss.Grid.Tile2.Shade.BackgroundTransparency == 1 and ss.Grid.Tile1.Shade.BackgroundTransparency == 0.7, "the pointed-at tile rises 4 UI pixels with a white border; the others are darker")
E.__STEP(0.4)
check(ss.Showcase.Fighter.ImageTransparency == 0, "transition finishes quickly")
do -- the showcase fighter fits the showcase with room above the head, and the grid is big
	local f, box = ss.Showcase.Fighter, ss.Showcase
	local k = f.AbsoluteSize.Y / 256
	check(k == 3 and box.AbsoluteSize.Y == 184 * k and f.AbsolutePosition.Y + f.AbsoluteSize.Y * 0.2 >= ss.Header.AbsolutePosition.Y + ss.Header.AbsoluteSize.Y, "the showcase fighter is big (two UI pixels per art pixel), and the head stays under the header (" .. f.AbsoluteSize.Y .. ")")
	check(ss.Grid.AbsoluteSize.X >= ss.AbsoluteSize.X * 0.42, "the roster grid takes a big share of the left side")
	local sel1 = sel.Fighter
	check(sel1.NoSettle == true, "the showcase holds its winning pose, then idles (no rocking loop)")
end
check(ss.Story.NameClip.FighterName.Text == DuelConfig.Roster[2].Name and ss.Info.FighterStyle.Text == DuelConfig.Roster[2].Style:upper(), "info panel follows the cursor")
check(ss.Story.NameClip.Size.X.Scale > 0.8, "name wipes into view")
check(ss.NameRoll.BigName.Text == DuelConfig.Roster[2].Name and ss.NameRoll.BigName2.Text == DuelConfig.Roster[2].Name and ss.NameRoll.BigName.TextTransparency == 0.9 and ss.Band.Row1.BackgroundColor3 == DuelConfig.Roster[2].Accent, "stage takes the fighter's name (huge, faint, rolling) and colour")
check(ss.Lore.FighterBio.MaxVisibleGraphemes == -1 or ss.Lore.FighterBio.MaxVisibleGraphemes > 20, "the lore is typing in")
local r2 = DuelConfig.Roster[2]
check(ss.Info.FighterDifficulty.Text == r2.Difficulty:upper() and ss.Lore.FighterBio.Text == r2.Lore and ss.Info.Rival.Visible and ss.Info.Rival.Who.Text ~= "", "difficulty, lore and their rival")
do
	local CS = env.require(cfolder.CharacterSelect)
	local ok = true
	for _, st in ipairs(DuelConfig.StatNames) do
		for k = 1, 5 do
			ok = ok and (ss.Info["Bar" .. st]["Cell" .. k].In.BackgroundColor3 == CS.StatColors[st]) == (k <= r2.Stats[st])
		end
	end
	check(ok, "stat bars: filled to the stat, coloured by stat")
end
check(ss.Info.Ability1.AbilityName.Text == r2.Kit.S1Name and ss.Info.Ability3.AbilityName.Text == r2.Kit.Ult and ss.Info.Ability1.Key.Label.Text == "Q", "ability and ultimate previews with the player's keys")
ss.Info.Ability2.Activated:Fire()
E.__STEP(0.05)
for n, r in ipairs(DuelConfig.Roster) do
	local u = env.require(RS.Duels.Moves).Get("Ult_" .. r.Name)
	check(type(u.Text) == "string" and #u.Text >= 20 and #u.Text <= 52 and u.Text:sub(-1) ~= ".", r.Name .. "'s ultimate says what it does, in one short line")
end
check(ss.Info.Ability2:GetAttribute("Focus") and sel.PreviewSlot == 2 and ss.Info.MoveType.Visible and ss.Info.MoveText.Text ~= "" and not ss.Info.Rival.Visible, "choosing an ability previews it and says what it does")
do -- hovering a fighter: their winning pose, held on its last frame, then idle
	local c0 = sel.Cursor
	sel:SetCursor(c0 % 17 + 1)
	E.__STEP(1.2)
	local held = sel.Fighter.Anim == "victory"
	E.__STEP(4)
	check(held and sel.Fighter.Anim == "idle", "hover: the victory pose holds a while, then the fighter goes idle")
	sel:SetCursor(c0)
	E.__STEP(0.3)
end
local tot = 0
for _, st in ipairs(DuelConfig.StatNames) do
	tot += DuelConfig.Roster[5].Stats[st]
end
check(tot == 12 and DuelConfig.StatMul(5, "Power") > 1 and DuelConfig.StatMul(2, "Power") == 1, "stats are balanced (12 points) and real")
local SettingsScreenM = env.require(cfolder.SettingsScreen)
check(ss.Header.Mode.Text:find("ROSTER", 1, true) ~= nil and not ss.Btn_CONFIRM.Visible and ss.Btn_FAVOURITE.Visible and not ss.Header.Mode.Text:find("SELECT", 1, true), "CHARACTERS is a gallery: no picking, a FAVOURITE button instead")
check(ss.Showcase.Backdrop.Spot.Beam1.BackgroundColor3 == DuelConfig.Roster[sel.Cursor].Accent, "the spotlight takes the fighter's colour")
do
	sel.Enter = true
	E.__STEP(0.03)
	local infoX = ss.Info.Position.X.Scale
	E.__STEP(1.2)
	check(infoX > 480 / 640 and math.abs(ss.Info.Position.X.Scale - 476 / 640) < 1e-3 and math.abs(ss.Mastery.Position.X.Scale - 16 / 640) < 1e-3, "entrance: the info panel and the left column slide in and settle")
end
sel:OnKey(E.Enum.KeyCode.Down)
E.__STEP(0.05)
check(sel.Cursor == 8, "down moves a row (6 columns)")
sel:OnKey(E.Enum.KeyCode.Down)
for _ = 1, 4 do
	sel:OnKey(E.Enum.KeyCode.Right)
end
E.__STEP(0.3)
check(sel.Cursor == 18 and ss.Showcase.Mystery.Visible and not ss.Showcase.Fighter.Visible and ss.Story.NameClip.FighterName.Text == "RANDOM", "the \"?\" tile shows a question mark, not a fake fighter")
sel:Confirm()
check(not sel.Locked and not SettingsScreenM.IsFav(18) and sel.Cursor >= 1 and sel.Cursor <= #DuelConfig.Roster and Menu.Current == "Select", "the \"?\" tile lands on a random fighter (in the gallery: no pick, no star)")
sel:SetCursor(18)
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
E.__STEP(0.05)
check(not sel.Locked and Menu.Current == "Select" and SettingsScreenM.IsFav(4) and ss.Grid.Tile4.Star.Visible and ss.Btn_FAVOURITE.Label.Text == "FAVOURITED", "in the gallery a second tap stars the fighter (saved with the settings)")
check(table.find(SettingsScreenM.Snapshot().Favs, 4) ~= nil, "favourites go to the server with the settings")
do -- MOBILE: in the gallery only a quick double tap stars a fighter
	local KitM = env.require(cfolder.UIKit)
	local touchWas = KitM.TouchOnly
	KitM.TouchOnly = function() return true end
	local CSM = env.require(cfolder.CharacterSelect)
	click(ss.Grid.Tile5)
	E.__STEP(CSM.DoubleTap + 0.3)
	click(ss.Grid.Tile5) -- a slow second tap: nothing
	E.__STEP(0.05)
	local slow = SettingsScreenM.IsFav(5)
	E.__STEP(CSM.DoubleTap + 0.3)
	click(ss.Grid.Tile5)
	E.__STEP(0.1)
	click(ss.Grid.Tile5) -- quick double tap: starred
	E.__STEP(0.05)
	local quick = SettingsScreenM.IsFav(5)
	E.__STEP(CSM.DoubleTap + 0.3)
	ss.Btn_FAVOURITE.Activated:Fire() -- one tap on the button: only a hint
	E.__STEP(0.05)
	local btnOnce = SettingsScreenM.IsFav(5)
	E.__STEP(0.1)
	ss.Btn_FAVOURITE.Activated:Fire()
	E.__STEP(0.05)
	local btnTwice = not SettingsScreenM.IsFav(5)
	KitM.TouchOnly = touchWas
	sel:SetCursor(4)
	E.__STEP(0.05)
	check(not slow and quick and btnOnce and btnTwice, "mobile: a fighter is favourited only by a double tap (tile or button); one tap or a slow second tap does nothing")
end
check(sel.Fighter.Anim == "victory", "the showcased fighter does its victory pose")
sel:Confirm()
check(not SettingsScreenM.IsFav(4) and not ss.Grid.Tile4.Star.Visible, "ENTER again un-stars")
Menu.Picked(4, "choose")
E.__STEP(0.3)
check(Menu.Current == "Main" and Menu.Chosen == 4, "the menu keeps the fighter you last chose")
check(Menu.Screens.Main.Bout.A ~= nil, "the menu bout stays random after picking")
-- FIGHT: leave the arena first, then pick through FIGHT
Menu.ToHome()
do -- in the middle of an online match: it asks first, and says what leaving costs
	local ask = p1.PlayerGui.DuelOver.Confirm
	check(ask.Visible and ask.Box.Body.Text:find("1-MINUTE COOLDOWN", 1, true) and p1.Character ~= nil, "leaving a match asks first: " .. ask.Box.Body.Text)
	click(ask.Box.Btn_NO)
	check(not ask.Visible and p1.Character ~= nil, "KEEP FIGHTING: still in it")
	Menu.ToHome()
	click(ask.Box.Btn_YES)
	forgive()
end
settle()
check(p1.Character == nil and p1:GetAttribute("Slot") == 0, "leaving the arena despawns")
do -- back to the menu from a VS CPU match: both bodies go (the CPU too), nothing left standing behind the menu
	local function bodies()
		local n = 0
		for _, m in ipairs(E.workspace:GetChildren()) do
			if m:IsA("Model") and m:GetAttribute("FighterId") and (m:GetAttribute("MatchId") == nil or m:GetAttribute("MatchId") == p1:GetAttribute("MatchId") or true) then
				n += 1
			end
		end
		return n
	end
	local before = bodies()
	E.__STEP(DuelConfig.PickCooldown or 1)
	send(p1, "VsCpu", 2, "Easy", 5, "LanternShrine")
	E.__STEP(1)
	local during = bodies()
	Menu.ToHome()
	E.__STEP(0.5)
	check(during >= before + 2 and bodies() == before and p1.Character == nil, "home from a CPU match: your body and the CPU's are both gone (" .. before .. " / " .. during .. " / " .. bodies() .. ")")
	settle()
end
click(ms.Nav.Opt_Play)
settle()
check(gui:FindFirstChild("Play").Stage.Box.Grid:FindFirstChild("Btn_ARCADE") ~= nil, "PLAY offers ARCADE")
check(Menu.Current == "Play" and gui:FindFirstChild("Play").Stage.Box.Grid:FindFirstChild("Btn_VSCPU") and gui:FindFirstChild("Play").Stage.Box.Grid:FindFirstChild("Btn_CASUAL1V1") and gui:FindFirstChild("Play").Stage.Box.Grid:FindFirstChild("Btn_RANKED2V2"), "PLAY offers VS CPU, casual and ranked")
for i, m in ipairs(Menu.PlayModes) do -- (VS CPU: a mode that uses the level)
	if m.Id == "Cpu" then
		Menu.Screens.Play:SetCursor(i)
	end
end
click(gui:FindFirstChild("Play").Stage.Box.Feature.Btn_LEVEL)
check(Menu.CpuLevel == "Hard" and gui:FindFirstChild("Play").Stage.Box.Feature.Btn_LEVEL.Label.Text == "HARD", "CPU level cycles")
click(gui:FindFirstChild("Play").Stage.Box.Feature.Btn_LEVEL)
do
	local pb = gui:FindFirstChild("Play").Stage.Box.Grid
	local n = 0
	for _, m in ipairs(Menu.PlayModes) do
		local b = pb:FindFirstChild("Btn_" .. m.Label:gsub("%W", ""))
		if b and b.Desc.Text ~= "" and b.Art then
			n += 1
		end
	end
	check(n == 9 and #Menu.PlayModes == 9, "PLAY: nine mode panels, each with art and one line")
	-- ranked is closed until the tutorial is done and level 5 is reached, and says so
	click(pb.Btn_RANKED1V1)
	settle()
	check(Menu.Current == "Play" and p1.PlayerGui.DuelOver.Toast.Visible and p1.PlayerGui.DuelOver.Toast.Text:find("RANKED", 1, true) and gui:FindFirstChild("Play").Stage.Box.Feature.Info2.Text == Menu.RankedLock() and gui:FindFirstChild("Play").Stage.Box.Grid.Btn_RANKED1V1.Lock.Visible, "a closed ranked mode says why: " .. p1.PlayerGui.DuelOver.Toast.Text)
	click(pb.Btn_TRAINING)
	settle()
	Menu.Go("Play")
	settle()
	check(pb.Btn_TRAINING.Last.Visible and not pb.Btn_VSCPU.Last.Visible, "the last mode you chose wears LAST")
	do -- the redesigned PLAY: the cursor starts on the last mode, the feature panel follows it, arrows move it
		local ps = Menu.Screens.Play
		local box = gui:FindFirstChild("Play").Stage.Box
		check(Menu.PlayModes[ps.Cursor].Id == "Train" and box.Feature.ModeName.Text == "TRAINING", "PLAY opens on the mode you played last")
		check(pb.Btn_TRAINING.Plate.PixFrame.Up.BackgroundColor3 == DuelConfig.Ui.Paper and pb.Btn_ARCADE.Plate.PixFrame.Up.BackgroundColor3 == DuelConfig.Ui.Ink and pb.Btn_TRAINING.Plate.BackgroundColor3 ~= pb.Btn_ARCADE.Plate.BackgroundColor3, "the chosen card has a white edge and its colour, the others stay dark")
		check(math.abs(pb.Btn_TUTORIAL.Position.Y.Scale - pb.Btn_TRAINING.Position.Y.Scale - 2 / 360) < 1e-4, "the chosen card rises 2 UI pixels")
		do
			local seen = {}
			for _, m in ipairs(Menu.PlayModes) do
				check(not seen[m.Icon], "every mode has its own icon: " .. m.Id)
				seen[m.Icon] = true
			end
		end
		check(box.Feature.Info1.Text ~= "" and box.Feature.Tags.Chip1.T.Text == "SOLO" and box.Feature.ArtBox.Art_Train.Visible, "the feature panel shows the mode's lines, tags and icon")
		for i, t in ipairs(ps.Tiles) do
			local w, card = t.Who, t.B
			check(w.AbsoluteSize.X == w.AbsoluteSize.Y and w.AbsolutePosition.Y > card.AbsolutePosition.Y and w.AbsolutePosition.X + w.AbsoluteSize.X <= card.AbsolutePosition.X + card.AbsoluteSize.X + 0.5, "PLAY: the whole head fits on card " .. i)
		end
		do -- the preview's fighters: a small part of its height, on the floor of its stage
			local M, view = ps.Ground(), box.Feature.Snippet
			check(112 * M.Scale < view.AbsoluteSize.Y * 0.45, "PLAY preview: the fighters are small in the stage")
			local sky = nil
			for _, c in ipairs(view.Stage:GetChildren()) do
				sky = c.Visible and c:FindFirstChild("Part1") or sky
			end
			check(sky ~= nil and math.abs(sky.Size.X.Offset / sky.ImageRectSize.X - 2 * M.Scale) < 1e-6 and sky.Position.X.Offset <= 0 and sky.Position.X.Offset + sky.Size.X.Offset >= view.AbsoluteSize.X, "PLAY preview: the stage in a match's proportion to them, filling the window")
			check(box.Feature.Tags.Chip1.AbsoluteSize.Y >= 16 * env.require(cfolder.Theme).U - 0.5, "PLAY: the tags are easy to read")
		end
		do -- the snippet window
			local PlayS = env.require(cfolder.PlayScreen)
			local function kind(id)
				for i, m in ipairs(Menu.PlayModes) do
					if m.Id == id then
						ps:SetCursor(i)
						return #ps.Bout.Sim.F, ps.Bout.Sim
					end
				end
			end
			for _, m in ipairs(Menu.PlayModes) do
				check(PlayS.Shows[m.Id] ~= nil, "every mode has a snippet: " .. m.Id)
			end
			check(kind("Casual1") == 2 and kind("Ranked1") == 2, "1V1 modes show a 1V1 bout")
			check(kind("Casual2") == 4 and kind("Ranked2") == 4, "2V2 modes show four fighters")
			local _, sim = kind("Casual2")
			E.__STEP(PlayS.Snippet.Pause + 0.3)
			local t0 = sim.T
			for _ = 1, 30 do
				E.__STEP(1 / 30)
			end
			check(math.abs((sim.T - t0) / PlayS.Snippet.Rate - 1) < 0.15, "the snippet plays faster than the home screen's bout")
			check(box.Feature.Snippet.Ring.Bout.Rival2.Visible, "the partners are drawn")
			local _, tr = kind("Train")
			check(tr.Dummy and tr.F[1].N == (ps.Router and ps.Router.Chosen or tr.F[1].N) and not box.Feature.Snippet.Ring.Bout.Rival2.Visible, "TRAINING shows a fighter and a dummy")
			local KitS = env.require(cfolder.UIKit)
			KitS.StillMenus = true
			local _, still = kind("Casual1")
			E.__STEP(PlayS.Snippet.Pause + 0.3)
			local s0 = still.T
			E.__STEP(0.5)
			check(still.T == s0, "MENU MOTION STILL: the snippet is a still picture")
			KitS.StillMenus = false
			kind("Train")
			E.__STEP(0.1)
		end
		check(box.Feature.Btn_LEVEL.Visible and box.Feature.Btn_LEVEL.Label.Text == string.upper(Menu.CpuLevel), "CPU LEVEL is there for a mode that uses it")
		ps:OnKey(E.Enum.KeyCode.Up)
		check(Menu.PlayModes[ps.Cursor].Row == 3, "up moves a row up")
		ps:OnKey(E.Enum.KeyCode.Left)
		ps:OnKey(E.Enum.KeyCode.Right)
		ps:SetCursor(5)
		check(box.Feature.ModeName.Text == "ARCADE" and not box.Feature.Btn_LEVEL.Visible, "ARCADE does not use the CPU level: it is not shown")
		ps:OnKey(E.Enum.KeyCode.Down)
		check(Menu.PlayModes[ps.Cursor].Row == 4, "down moves to the bottom row")
		ps:OnKey(E.Enum.KeyCode.Right)
		ps:SetCursor(3)
		check(box:FindFirstChild("Hint") and box.Hint.Cap1.Label.Text == "ARROWS" and box.Hint.Cap3.Label.Text == "BKSP" and box.Btn_BACK.Visible, "PLAY: keycap hints and a BACK button")
		E.__VIEWPORT(844, 390)
		E.__STEP(0.1)
		check(not ps.Frame.Stage.Visible and ps.Frame.Mobile.Visible, "PLAY on a phone: its own page, not the big one made small")
		E.__VIEWPORT(1920, 1080)
		E.__STEP(0.1)
		check(pb.Btn_ARCADE.Desc.Visible, "PLAY on a big screen: the tiles say what they are")
	end
	click(pb.Btn_VSCPU)
	settle()
	check(Menu.Rules == "Duel", "VS CPU is a Duel")
	Menu.Go("Play")
	settle()
end
click(gui:FindFirstChild("Play").Stage.Box.Grid.Btn_CASUAL1V1)
settle()
check(Menu.Current == "Select" and sel.Intent == "queue", "CASUAL 1V1 goes through character select")
sel:OnKey(E.Enum.KeyCode.Return)
E.__STEP(1.6)
check(p1:GetAttribute("Slot") == 1 and p1.Character and p1.Character:GetAttribute("FighterId") == 4, "FIGHT puts you in line, on the practice stage, as the chosen fighter")
check(Menu.Current == "Game" and hud.Enabled and not gui.Enabled, "in the arena: only the HUD shows")
check(Menu.CameraOffset(10) == E.Vector3.zero, "no camera pan in a fight")
click(hud.Top.Btn_PAUSE)
click(hud.PauseMenu.Box.Btn_QUITTOMENU)
settle()
check(Menu.Current == "Main" and p1:GetAttribute("Slot") == 0, "PAUSE > QUIT TO MENU leaves the arena")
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
check(partnerModel:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and mfolder(p1):GetAttribute("Kind") == "training", "training is a private match instance")
local p4 = addPlayer("Mika", 4)
send(p4, "Queue", "Casual1", 6)
check(p4:GetAttribute("MatchId") ~= p1:GetAttribute("MatchId") and partnerModel.Parent ~= nil, "someone going online meanwhile never walks into your practice")
local trainingFolder = mfolder(p1)
send(p4, "Leave")
E.__STEP(0.5)
pair(p1, 2, p4, 6)
check(partnerModel.Parent == nil and trainingFolder.Parent == nil, "going online ends your practice: its instance closes")
check(p1:GetAttribute("Slot") == 1 and p4:GetAttribute("Slot") == 2 and p4:GetAttribute("MatchId") == p1:GetAttribute("MatchId"), "two players online are paired")
local c4 = p4.Character
r1, c1 = p1.Character.HumanoidRootPart, p1.Character
local r4 = c4.HumanoidRootPart
local function placeAt(r, x)
	r.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
	r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
end
local CB = DuelConfig.Combat
local MV = DuelConfig.Moves
local RD = DuelConfig.Rounds
-- two real players: a MATCH starts (versus screen, ROUND 1, FIGHT!) and nobody acts until it says so
check(mattr("DuelPhase") == "intro" and mattr("DuelRound") == 1, "a new pairing starts a match: intro, round 1")
send(p1, "Attack", 1)
check((c1:GetAttribute("Action") or "") == "", "no attacks during the intro")
E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime)
check(mattr("DuelPhase") == "fight" and (mattr("DuelRoundEnd") or 0) > DuelConfig.Now(), "FIGHT: the round clock runs")
local function settleCombat()
	E.__STEP(0.9)
end
-- one ultimate, start to finish: the damage it did, how many separate hits landed, the frame-by-frame
-- health of anyone who must not be touched, and whether the attacker is free again at the end
local function runUlt(att, vic, sendIt, keep)
	local m = MV[env.require(RS.Duels.Moves).Ult(att:GetAttribute("FighterId"))]
	att:SetAttribute("Meter", CB.MeterMax)
	local hp0, last, hits = vic:GetAttribute("Health"), vic:GetAttribute("Health"), 0
	local keep0 = keep and keep:GetAttribute("Health")
	sendIt()
	local fired = att:GetAttribute("Move") == m.Key
	local t = 0
	while t < m.Startup + m.Active + env.require(RS.Duels.Moves).Cine(m.Key).Len + 0.6 do
		E.__STEP(1 / 30)
		t += 1 / 30
		local h = vic:GetAttribute("Health")
		if h < last then
			hits += 1
		end
		last = h
	end
	local free = att:GetAttribute("Action") ~= "attack" and att:GetAttribute("Action") ~= "cine"
	return { Move = m, Fired = fired, Damage = hp0 - last, Hits = hits, Free = free, Kept = keep == nil or keep:GetAttribute("Health") == keep0 }
end
local function ultHits(m) -- the opening hit, the flurry, the final blow
	return 1 + #env.require(RS.Duels.Moves).Cine(m.Key).Blows
end
placeAt(r1, 0)
placeAt(r4, 2)
check(c1:GetAttribute("Health") == CB.MaxHealth and c4:GetAttribute("Health") == CB.MaxHealth, "both start at full health")
-- bad requests do nothing
send(p1, "Attack", "1")
send(p1, "Attack", 2)
send(p1, "Dodge", 0)
send(p1, "Block", "yes")
send(p1, "Special", 3, 1)
send(p1, "Special", 1, 0)
send(p1, "Ultimate", 1)
check((c1:GetAttribute("Action") or "") == "", "bad combat requests are refused (and no ultimate without meter)")
send(p3, "Attack", 1)
check(c4:GetAttribute("Health") == CB.MaxHealth, "a player without a body cannot attack")
-- a hit
Net.OnServerEvent:Fire(p1, "Attack", 1)
local at1 = c1:GetAttribute("ActionAt")
check(c1:GetAttribute("Action") == "attack" and c1:GetAttribute("Move") == "J1" and c1:GetAttribute("Face") == 1, "attack starts as J1, pointing right")
Net.OnServerEvent:Fire(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") == at1 and c1:GetAttribute("Move") == "J1", "no second attack before the first one's impact")
E.__STEP(0.1)
check(c4:GetAttribute("Health") == CB.MaxHealth - MV.J1.Damage, "the hit lands at the impact frame: " .. tostring(c4:GetAttribute("Health")))
check(c4:GetAttribute("Action") == "hurt" and c4:GetAttribute("Face") == -1 and c4:GetAttribute("HitAt") ~= nil, "victim is hurt, turned toward the hit")
check((c1:GetAttribute("Meter") or 0) > 0, "landing hits builds the ultimate meter")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "hurt", "a hurt fighter cannot attack (hit stun)")
-- the chain: J2 and J3 follow while they are still reeling; each hit counts and scales
placeAt(r4, 2)
send(p1, "Attack", 1)
check(c1:GetAttribute("Move") == "J2", "the next press chains into J2")
E.__STEP(0.12)
placeAt(r4, 2)
local hpBefore = c4:GetAttribute("Health")
send(p1, "Attack", 1)
check(c1:GetAttribute("Move") == "J3", "then the J3 finisher")
E.__STEP(0.2)
check(c1:GetAttribute("Combo") == 3, "combo counter: 3 hits (" .. tostring(c1:GetAttribute("Combo")) .. ")")
local j3 = math.floor(MV.J3.Damage * CB.ComboScale ^ 2 + 0.5)
check(hpBefore - c4:GetAttribute("Health") == j3, "combo damage scales down (" .. tostring(hpBefore - c4:GetAttribute("Health")) .. " vs " .. j3 .. ")")
check(c1:GetAttribute("ComboDamage") == MV.J1.Damage + math.floor(MV.J2.Damage * CB.ComboScale + 0.5) + j3, "total combo damage tracked")
settleCombat()
check((c1:GetAttribute("Action") or "") == "" and (c4:GetAttribute("Action") or "") == "", "actions clear when they end")
E.__STEP(1.1)
check(c1:GetAttribute("Combo") == 0, "the combo ends after a quiet moment")
-- heavy on the ground = launcher; the attacker is free to follow up
placeAt(r1, 0)
placeAt(r4, 2)
local launchedHp = c4:GetAttribute("Health")
send(p1, "Heavy", 1, "Up")
check(c1:GetAttribute("Move") == "Launch", "UP + heavy on the ground is the launcher")
E.__STEP(MV.Launch.Startup + 0.04)
check(launchedHp - c4:GetAttribute("Health") == math.floor(MV.Launch.Damage * trimOf(c1) + 0.5) and c4:GetAttribute("Action") == "hurt", "the launcher lands (the knock-up goes to the victim's own machine)")
E.__STEP(0.14)
send(p1, "Attack", 1)
check(c1:GetAttribute("ActionAt") > 0 and c1:GetAttribute("Move") ~= "Launch", "free to attack again after a landed launcher")
settleCombat()
-- specials: per-fighter kit, cooldowns
placeAt(r1, 0)
placeAt(r4, 3)
local s1 = DuelConfig.Roster[c1:GetAttribute("FighterId")].Kit.S1
send(p1, "Special", 1, 1)
check(c1:GetAttribute("Move") == s1 and (c1:GetAttribute("Cd1") or 0) > DuelConfig.Now(), "ability 1 is this fighter's " .. s1 .. " and starts its cooldown")
settleCombat()
local cdAt = c1:GetAttribute("ActionAt")
send(p1, "Special", 1, 1)
check(c1:GetAttribute("ActionAt") == cdAt, "not again until the cooldown ends")
E.__STEP(MV[s1].Cooldown)
-- a projectile ability flies on the server (NYX's SIGNAL PULSE)
local fidWas = c1:GetAttribute("FighterId")
c1:SetAttribute("FighterId", 8)
settleCombat()
placeAt(r1, 0)
placeAt(r4, 8)
local hpS = c4:GetAttribute("Health")
send(p1, "Special", 1, 1)
E.__STEP(MV.Q_NYX.Startup + 0.02)
local shots = E.workspace:FindFirstChild("DuelShots")
check(shots and (#shots:GetChildren() == 1 or c4:GetAttribute("Health") < hpS), "the projectile is out")
E.__STEP(0.4)
check(c4:GetAttribute("Health") < hpS and #shots:GetChildren() == 0, "it flies, hits from range and is gone")
c1:SetAttribute("FighterId", fidWas)
-- ultimate: needs a full meter, plays the fighter's own ultimate, can be guarded (chip only), empties the meter
settleCombat()
placeAt(r1, 0)
placeAt(r4, 3)
c1:SetAttribute("Meter", CB.MeterMax)
local hpU = c4:GetAttribute("Health")
local ULT = env.require(RS.Duels.Moves).Ult(c1:GetAttribute("FighterId"))
send(p4, "Block", true)
send(p1, "Ultimate", 1)
check(c1:GetAttribute("Move") == ULT and c1:GetAttribute("Meter") == 0, "ULTIMATE: fires the fighter's own ultimate (" .. ULT .. ") on a full meter and spends it")
check((c4:GetAttribute("FrozenUntil") or 0) > E.workspace:GetServerTimeNow(), "SUPER FLASH: the other fighter is held for a moment")
send(p4, "Dodge", 1)
check(c4:GetAttribute("Action") ~= "dodge", "held: no dodging out of the flash")
E.__STEP(MV[ULT].Startup + MV[ULT].Active + env.require(RS.Duels.Moves).Cine(ULT).Len + 0.6)
local lostU = hpU - c4:GetAttribute("Health")
check(lostU >= MV[ULT].Damage * 0.7, "UNBLOCKABLE: a guard does not stop it (" .. tostring(lostU) .. " of " .. MV[ULT].Damage .. ")")
do -- the wind-up after the flash is free: a dodge timed to the blow slips it
	E.__STEP(CB.KoTime)
	send(p4, "Block", false)
	c4:SetAttribute("Health", CB.MaxHealth)
	placeAt(r1, 0)
	placeAt(r4, 3)
	c1:SetAttribute("Meter", CB.MeterMax)
	send(p1, "Ultimate", 1)
	local t0U = c1:GetAttribute("ActionAt") or DuelConfig.Now() -- (when the ultimate started on the server)
	for _ = 1, 60 do -- frame by frame until the flash lets go
		if (c4:GetAttribute("FrozenUntil") or 0) <= E.workspace:GetServerTimeNow() then
			break
		end
		E.__STEP(1 / 60)
	end
	check(DuelConfig.Now() - t0U < MV[ULT].Steps[1].At - 0.12, "the flash lets go well before the first blow")
	for _ = 1, 200 do -- then wait for the blow, and dodge just before it lands
		if DuelConfig.Now() - t0U >= MV[ULT].Steps[1].At - 0.12 then
			break
		end
		E.__STEP(1 / 60)
	end
	send(p4, "Dodge", 1)
	check(c4:GetAttribute("Action") == "dodge", "after the flash a dodge comes out (" .. tostring(c4:GetAttribute("Action")) .. ", " .. ULT .. string.format(" at %.2f s", MV[ULT].Steps[1].At - 0.12) .. ")")
	E.__STEP(MV[ULT].Startup + MV[ULT].Active)
	check(c4:GetAttribute("Health") == CB.MaxHealth, "a dodge timed to the blow slips the ultimate")
	check(c1:GetAttribute("Meter") == CB.MeterMax * DuelConfig.UltCine.Refund and (c1:GetAttribute("CineAt") or 0) < t0U, "a miss: no scene, and half of the meter comes back (" .. c1:GetAttribute("Meter") .. ")")
	E.__STEP(CB.KoTime)
	c4:SetAttribute("Health", CB.MaxHealth)
	placeAt(r1, 0)
	placeAt(r4, 3)
	c1:SetAttribute("Meter", CB.MeterMax)
	send(p1, "Ultimate", 1)
	E.__STEP(MV[ULT].Startup + MV[ULT].Active + env.require(RS.Duels.Moves).Cine(ULT).Len + 0.6)
	check(CB.MaxHealth - c4:GetAttribute("Health") >= MV[ULT].Damage * 0.5 and c1:GetAttribute("UltHitAt") ~= nil, "unguarded, the ultimate lands in full and its impact is announced (" .. tostring(CB.MaxHealth - c4:GetAttribute("Health")) .. ")")
end
-- EVERY FIGHTER'S ULTIMATE, 1V1: it fires, every hit of it lands (the right count), the damage adds up,
-- and the fighter is free again once it is over (no endless stun: the victim gets up)
do
	local fid0 = c1:GetAttribute("FighterId")
	local bad = {}
	for id, r in ipairs(DuelConfig.Roster) do
		E.__STEP(CB.KoTime)
		local inst1 = env.require(sfolder.MatchManager).Of(p1)
		if inst1 and inst1.Match.st.RoundEnd then -- (a long test: the round clock is held back)
			inst1.Match.st.RoundEnd = DuelConfig.Now() + 60
		end
		c1:SetAttribute("FighterId", id)
		c4:SetAttribute("Health", CB.MaxHealth)
		c1:SetAttribute("Health", CB.MaxHealth)
		placeAt(r1, 0)
		placeAt(r4, 3)
		E.__STEP(0.05)
		local res = runUlt(c1, c4, function()
			send(p1, "Ultimate", 1)
		end)
		local want = ultHits(res.Move)
		if not (res.Fired and res.Hits == want and res.Damage >= res.Move.Damage * 0.5 and res.Free) then
			table.insert(bad, string.format("%s fired=%s hits=%d/%d dmg=%d/%d free=%s", r.Name, tostring(res.Fired), res.Hits, want, res.Damage, res.Move.Damage, tostring(res.Free)))
		end
	end
	check(#bad == 0, "1V1: all " .. #DuelConfig.Roster .. " ultimates land every hit and end cleanly " .. table.concat(bad, "; "))
	E.__STEP(CB.KoTime)
	check(c4:GetAttribute("Action") ~= "hurt" and c4:GetAttribute("Action") ~= "down", "the victim of the last one is back up: no stun outlasts the ultimate")
	c1:SetAttribute("FighterId", fid0)
	c4:SetAttribute("Health", CB.MaxHealth)
end
settleCombat()
send(p4, "Block", false)
c4:SetAttribute("Health", CB.MaxHealth)
-- out of reach / wrong way
placeAt(r1, 0)
placeAt(r4, 2 + MV.J1.Reach + 1)
local hpW = c4:GetAttribute("Health")
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == hpW, "out of reach: a whiff")
placeAt(r4, -2)
local autoFace = CB.AutoFace
CB.AutoFace = nil
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") == hpW, "swinging the other way misses (with auto-face off)")
CB.AutoFace = autoFace
placeAt(r1, 0)
placeAt(r4, -2)
send(p1, "Attack", 1)
settleCombat()
check(c4:GetAttribute("Health") < hpW, "auto-face: a normal turns to a close opponent behind you and connects")
c4:SetAttribute("Health", CB.MaxHealth)
hpW = CB.MaxHealth
-- block
placeAt(r4, 2)
send(p4, "Block", true)
check(c4:GetAttribute("Action") == "block" and c4:GetAttribute("Face") == -1, "block raises the guard toward the opponent")
local hp = c4:GetAttribute("Health")
send(p1, "Attack", 1)
local chip = math.max(1, math.floor(MV.J1.Damage * CB.Block.Chip + 0.5))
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
E.__STEP(MV.J1.Startup + 0.05)
check(c4:GetAttribute("Health") == hp, "attacks pass through a dodge")
Net.OnServerEvent:Fire(p4, "Dodge", 1)
check(c4:GetAttribute("ActionAt") == dodgeAt, "dodge has a cooldown")
settleCombat()
E.__STEP(CB.Dodge.Cooldown)
-- KO and reset
placeAt(r4, 2)
c4:SetAttribute("Health", 3)
send(p1, "Attack", 1)
check(c4:GetAttribute("Health") == 0 and c4:GetAttribute("Action") == "ko", "the last hit is a K.O.")
E.__STEP(1 / 30) -- (the hit can land after this frame's HUD update)
E.__STEP(0.1)
check((function()
	E.__STEP(0.4)
	local g = p1.PlayerGui.DuelScenes
	local k = g.Ko.Visible and g.Ko or g.Perfect
	return k.Visible and k.Banner.Visible and (k.Banner:GetAttribute("Text") == "K.O." or k.Banner:GetAttribute("Text") == "PERFECT") and k.Banner.Word:FindFirstChild("Block")
end)() and not hud:FindFirstChild("KO"), "one K.O. banner, the one with the thick black outline")
send(p4, "Attack", -1)
check(c4:GetAttribute("Action") == "ko", "a KO'd fighter cannot act")
E.__STEP(CB.VictoryDelay + 0.1)
check(c1:GetAttribute("Action") == "victory", "the winner celebrates")
E.__STEP(CB.KoTime - 0.5)
check(c4:GetAttribute("Health") == CB.MaxHealth and c1:GetAttribute("Health") == CB.MaxHealth and (c4:GetAttribute("Action") or "") == "", "both are set back up after the KO")
check(math.abs(r4.Position.X - DuelConfig.Arena.Spawns[2]) < 1e-6 and math.abs(r1.Position.X - DuelConfig.Arena.Spawns[1]) < 1e-6, "back on their marks")
check(mattr("DuelWins1") == 1 and mattr("DuelRound") == 2 and mattr("DuelPhase") == "intro", "the K.O. wins round 1 for P1; round 2 starts")
E.__STEP(RD.IntroTime + 0.1)
check(mattr("DuelPhase") == "fight", "round 2: FIGHT")
-- settings are saved (only what is valid)
local Settings = env.require(sfolder.Settings)
local clean = Settings.Clean({ Keys = { Light = "H", Jump = "bad key!", Nope = "X" }, Sfx = 7, Music = 0.2 })
check(clean.Keys.Light == "H" and clean.Keys.Jump == nil and clean.Keys.Nope == nil and clean.Sfx == 1 and clean.Music == 0.2, "saved settings are checked before they are kept")
send(p1, "SaveSettings", { Keys = { Light = "H" } })
check(Settings.Get(p1).Keys.Light == "H", "SaveSettings keeps the player's binds")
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
check(c4:GetAttribute("Health") == CB.MaxHealth - MV.J1.Damage, "the client's attack reaches the server and hits")
E.__STEP(0.3)
check(hud.Top.Bar2.Fill.Size.X.Scale < 1, "opponent's health bar slides down")
check(hud.Top.Bar2.Drain.Size.X.Scale > hud.Top.Bar2.Fill.Size.X.Scale - 1e-6, "the pale damage chunk trails behind")
check(hud.Top.FighterName1.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Name, "HUD carries the fighters' names")
check(hud.Top.Ability1_1.Key.Text == "Q" and hud.Top.Ability3_1.Key.Text == "R", "ability slots show the player's keys")
c4:SetAttribute("Health", 12)
E.__STEP(0.1)
check(hud.Top.Portrait2.State.Text == "CRITICAL", "portrait shows the fighter's condition")
-- the drawn damage-state faces (once the portrait sheet is uploaded)
local PA = DuelConfig.Art.Portraits
local realId = PA.Id
PA.Id = 4242
local fid4 = c4:GetAttribute("FighterId")
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
local i4 = fid4 - 1
local cellX = ((i4 % PA.PerRow) * 4 + 3) * PA.Cell
local face = hud.Top.Portrait2.In:FindFirstChild("DrawnFace")


check(face and face.Image == "rbxassetid://4242" and face.ImageRectOffset.X == cellX + PA.Cell and face.ImageRectOffset.Y == math.floor(i4 / PA.PerRow) * PA.Cell and face.ImageRectSize.X == -PA.Cell, "critical: the CRITICAL face, mirrored to face the centre")
check(not hud.Top.Portrait2.Mark1.Visible, "drawn faces carry their own damage (no overlay marks)")
c4:SetAttribute("Health", CB.MaxHealth * 0.5)
E.__STEP(0.05)
check(face.ImageRectOffset.X == ((i4 % PA.PerRow) * 4 + 1) * PA.Cell + PA.Cell, "half health: the STRAINED face")
PA.Id = 0
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
check(not face.Visible and hud.Top.Portrait2.In.Face.Visible, "not uploaded: the bust with marks again")
PA.Id = realId
c4:SetAttribute("FighterId", fid4 % #DuelConfig.Roster + 1)
E.__STEP(0.05)
c4:SetAttribute("FighterId", fid4)
E.__STEP(0.05)
check(face.Visible and face.Image == "rbxassetid://" .. realId, "the uploaded portrait sheet is in use")
c4:SetAttribute("Health", CB.MaxHealth)
-- combos on the client: presses during the swing chain
settleCombat()
placeAt(r1, 0)
placeAt(r4, 2)
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic
Input.Press("Light")
E.__STEP(1 / 60)
Input.Release("Light")
E.__STEP(0.14)
Input.Press("Light")
E.__STEP(1 / 60)
Input.Release("Light")
E.__STEP(1 / 30)
check(c1:GetAttribute("Move") == "J2", "pressing again mid-swing chains (J2)")
E.__STEP(0.12)
Input.Press("Heavy")
E.__STEP(1 / 60)
Input.Release("Heavy")
E.__STEP(1 / 60)
check(c1:GetAttribute("Move") == "Heavy", "a light string cancels into the heavy")
settleCombat()
c1:SetAttribute("Meter", CB.MeterMax)
E.__STEP(0.05)
check(hud.Top.Meter1.Label.Text == "READY", "full meter: READY")
placeAt(r1, 0)
placeAt(r4, 2)
Input.Press("Ultimate")
E.__STEP(1 / 60)
Input.Release("Ultimate")
E.__STEP(0.1)
check(env.require(RS.Duels.Moves).IsUlt(c1:GetAttribute("Move") or "") and not p1.PlayerGui.DuelScenes.Ultimate.Visible, "the ultimate is thrown: no scene until its opening hit connects")
do -- ULTIMATE SCENE on the client: eyes, bust and name, the arena in their colour, the damage at the end
	local pics = DuelConfig.Art.Pictures[c1:GetAttribute("FighterId")] -- (as a fighter with no big pictures yet: the portrait art)
	local picsId = pics and pics.Id
	if pics then pics.Id = 0 end
	local dg = p1.PlayerGui.DuelScenes
	local Scn, CutM = env.require(cfolder.Scenes), env.require(cfolder.Cutscene)
	local MvU = env.require(RS.Duels.Moves)
	local thrown = DuelConfig.Now() - 0.3 -- (an earlier ultimate's time may still be on the body)
	for _ = 1, 60 do
		if (c1:GetAttribute("CineAt") or 0) > thrown then
			break
		end
		E.__STEP(1 / 60)
	end
	check((c1:GetAttribute("CineAt") or 0) > thrown, "the ultimate's opening hit connects: the scene starts")
	E.__STEP(0.3)
	local u = dg.Ultimate
	check(u.Visible and u.Eyes.Visible and u.Eyes.Image:find(tostring(DuelConfig.Art.Portraits.Id), 1, true) ~= nil and u.BarTop.Size.Y.Scale > 0.05 and u.Dim.BackgroundTransparency < 0.1, "scene: the screen dark, the bars in, the eyes from the portrait art")
	E.__STEP(0.9)
	check(u.Bust.Visible and u.Bust.Position.X.Scale < 0.5 and u.UltName.Text == DuelConfig.Roster[c1:GetAttribute("FighterId")].Kit.Ult and u.UltName.Visible and not u.Eyes.Visible, "scene: the bust on their own side (left), and the ultimate's name")
	E.__STEP(0.6)
	local shadeGui = E.workspace:FindFirstChild("Shade", true)
	check(u.Visible and not u.Dim.Visible and u.Tint.Visible and shadeGui ~= nil and shadeGui.Canvas.Enabled, "scene: the flurry in the arena, tinted, the stage dark behind them")
	local onlyEdges = true
	for _, mo in ipairs(u.Edges:GetChildren()) do
		onlyEdges = onlyEdges and (not mo.Visible or mo.Position.Y.Scale < 0.2 or mo.Position.Y.Scale > 0.8)
	end
	check(onlyEdges, "scene: the emblems keep to the top and the bottom, off the fighters")
	E.__STEP(MvU.Cine(c1:GetAttribute("CineOf")).FinalAt - 1.8 + 0.4)
	check(not u.Visible and dg.UltEnd.Visible and dg.UltEnd.Total.Text == math.floor(c1:GetAttribute("CineTotal") + 0.5) .. " DAMAGE" and not shadeGui.Canvas.Enabled, "scene: after the final blow, the damage it did (" .. dg.UltEnd.Total.Text .. ")")
	E.__STEP(3)
	check(not dg.UltEnd.Visible and not u.Visible, "and returns to the fight")
	-- the scenes are data: every track is a known kind, inside its scene, with its keys in order
	local bad = {}
	for name, s in pairs(Scn) do
		for i, tr in ipairs(s.Tracks) do
			local last = -1
			for _, k in ipairs(tr.Keys or {}) do
				if k[1] < last then
					table.insert(bad, name .. i .. " keys")
				end
				last = k[1]
			end
			if (tr.At or tr.In or 0) >= s.Length or (tr.Out or math.huge) <= (tr.In or 0) then
				table.insert(bad, name .. i .. " time")
			end
			if tr.Kind == "Sound" and not DuelConfig.Sfx[tr.Name] then
				table.insert(bad, name .. i .. " sound " .. tostring(tr.Name))
			end
		end
	end
	check(#bad == 0, "scenes: every track in time, in order, with a real sound (" .. table.concat(bad, ", ") .. ")")
	-- every ultimate's blow looks resolve
	local FxU = env.require(cfolder.Fx)
	for n, uc in pairs(DuelConfig.UltCine.Fighters) do
		check(FxU.UltLooks[uc.Look] ~= nil, "ultimate scene: " .. tostring(n) .. "'s flurry has its own look (" .. tostring(uc.Look) .. ")")
	end
	-- REDUCE MOTION: no shake, nothing travels
	local KitC = env.require(cfolder.UIKit)
	local was = KitC.ReduceMotion
	KitC.ReduceMotion = true
	CutM.AddShake(1, 1)
	check(CutM.Shake(os.clock()).Magnitude == 0, "scenes: REDUCE MOTION stops their shake")
	KitC.ReduceMotion = was
	-- the words: 15+ rivalries between real fighters, two quotes each
	local StoryM = env.require(RS.Duels.Story)
	local names = {}
	for _, r in ipairs(DuelConfig.Roster) do
		names[r.Name] = true
		local q = StoryM.Quotes[r.Name]
		check(q ~= nil and #q >= 2, r.Name .. ": two victory quotes or more")
	end
	local okRivals = #StoryM.Rivals >= 15
	for _, r in ipairs(StoryM.Rivals) do
		okRivals = okRivals and names[r[1]] and names[r[2]] and #r == 5
	end
	check(okRivals and StoryM.Rivalry("RIME", "KODI") == StoryM.Rivalry("KODI", "RIME") and select(2, StoryM.Quote("KODI", "RIME", 1)) == true and StoryM.Quote("KODI", "RIME", 1) ~= StoryM.Quote("RIME", "KODI", 1), "story: " .. #StoryM.Rivals .. " rivalries, each side with its own line")
	if pics then pics.Id = picsId end
end
-- PIXEL-ART EFFECTS: every shape has every frame drawn inside its grid in the four shades; every swing
-- smear is a real shape for a real move; the ultimate's pieces are stepped onto the pixel grid
do
	local PixelFx = env.require(cfolder.PixelFx)
	local FxM = env.require(cfolder.Fx)
	local okShapes = true
	for name, sh in pairs(PixelFx.Shapes) do
		for f = 1, sh.Frames do
			local runs = PixelFx.Runs(name, f)
			if #runs == 0 then
				okShapes = false
				print("  nothing drawn: " .. name .. " frame " .. f)
			end
			for _, r in ipairs(runs) do
				if r.X < 0 or r.X + r.Len > sh.N or r.Y < 0 or r.Y >= sh.N or r.Shade < 1 or r.Shade > 4 then
					okShapes = false
				end
			end
		end
	end
	check(okShapes, "pixel effects: every frame of every shape is drawn inside its own grid")
	local okSwings = true
	for move, sw in pairs(FxM.Swings) do
		okSwings = okSwings and MV[move] ~= nil and PixelFx.Shapes[sw[1]] ~= nil
	end
	check(okSwings, "every swing smear belongs to a real move and a real shape")
	local host = E.__inst("Frame")
	local before = PixelFx.Live()
	local fx = PixelFx.Play(host, "Slash", E.Color3.new(1, 0, 0), { Mirror = true })
	check(PixelFx.Live() == before + 1 and #host:GetChildren() == 1, "a pixel effect plays in its host")
	E.__STEP(0.5)
	check(fx.Dead and #host:GetChildren() == 0, "and is gone when its frames are done")
	local piece = E.__inst("Frame")
	piece.Rotation = 31
	piece.Size = E.UDim2.fromScale(0.0001, 0.3)
	FxM.PixelSnap(piece)
	check(piece.Rotation == 45 and piece.Size.X.Scale > 0, "ultimate pieces turn in 45-degree steps and never vanish to nothing")
	-- every fighter's ultimate has its own pixel-drawn emblem (16 x 16, inks k/a/b/w) and a motion for it
	local UltMotifs = env.require(cfolder.UltMotifs)
	local okMotifs, kinds = true, {}
	for _, rr in ipairs(DuelConfig.Roster) do
		local kind = rr.Kit.UltFx
		local g, mo = UltMotifs.Grids[kind], FxM.UltMotion[kind]
		local good = g ~= nil and #g == 16 and mo ~= nil and FxM.UltMotions[mo[1]] ~= nil and #UltMotifs.Runs(kind) > 8
		for _, row in ipairs(g or {}) do
			good = good and #row == 16 and row:match("^[%.kabw]+$") ~= nil
		end
		for i = 1, mo and mo[2] or 0 do
			local x, y, m = FxM.UltMotions[mo[1]](i, (i - 1) / mo[2], 0.5, 1)
			good = good and x > -0.5 and x < 1.5 and y > -0.5 and y < 1.5 and m > 0
		end
		if not good then
			okMotifs = false
			print("ult motif:", rr.Name, kind)
		end
		kinds[kind] = true
	end
	local nk = 0
	for _ in pairs(kinds) do
		nk += 1
	end
	check(okMotifs and nk == #DuelConfig.Roster, "every fighter's ultimate fills the cut-in with its own pixel emblem (" .. nk .. " kinds)")
	do -- the cut-in is a short name card now: no emblem rain over the fight (the blows draw their own looks)
		local fighter = nil
		for _, m in ipairs(env.require(cfolder.MatchLink).Fighters()) do
			fighter = fighter or m
		end
		if fighter then
			FxM.Ultimate(fighter)
			check(not p1.PlayerGui.DuelScenes.Ultimate.Visible, "throwing an ultimate opens no scene by itself")
		end
		for name, u in pairs(DuelConfig.Ultimates) do
			for _, step in ipairs(u.Steps) do
				local info = step.Hit or step.Shot or step.Roots
				check(FxM.UltLooks[info.Look] ~= nil and (not step.Shot or FxM.UltShots[info.Look] ~= nil) and (not info.Then or FxM.UltLooks[info.Then.Look] ~= nil), name .. ": every blow has its own pixel look (" .. tostring(info.Look) .. ")")
			end
			for _, cue in ipairs(u.Cues or {}) do
				check(cue.Fx ~= nil, name .. ": cue " .. tostring(cue.Fx))
			end
		end
		for shape in pairs(env.require(cfolder.PixelFx).Shapes) do
			local PX = env.require(cfolder.PixelFx)
			local any = false
			for f = 1, PX.Frames(shape) do
				any = any or #PX.Runs(shape, f) > 0
			end
			check(any, shape .. ": the pixel effect draws something")
		end
		check(FxM.Wings == nil and DuelConfig.Art.Fx == nil, "AUREL's old separate wings are gone: they are part of his drawings now")
	end
	local mf = UltMotifs.Build(E.__inst("Frame"), "Bell", E.Color3.new(1, 0, 0), E.Color3.new(0, 0, 1))
	check(#mf:GetChildren() == #UltMotifs.Runs("Bell") + 1, "an emblem is one frame per run of pixels (plus its square constraint)")
end
c4:SetAttribute("Health", CB.MaxHealth)
settleCombat()
-- pause: the menu covers the fight and the fighter stops taking keys
hud.Top.Btn_PAUSE.Activated:Fire()
E.__STEP(0.05)
check(Menu.Paused and hud.PauseMenu.Visible and not Input.Enabled(), "pause menu opens; keys no longer reach the fighter")
check(hud.PauseMenu.Box.Btn_RESUME.Visible and hud.PauseMenu.Box.Btn_QUITTOMENU.Visible, "RESUME / QUIT TO MENU")
hud.PauseMenu.Box.Btn_RESUME.Activated:Fire()
E.__STEP(0.05)
check(not Menu.Paused and Input.Enabled(), "resume")
settleCombat()
c1.Humanoid.FloorMaterial = E.Enum.Material.Plastic -- standing on the floor (the guard is a ground move)
Input.Press("Block")
E.__STEP(1 / 60)
check(c1:GetAttribute("Action") == "block", "the block key holds the guard")
Input.Release("Block")
E.__STEP(1 / 60)
check((c1:GetAttribute("Action") or "") == "", "releasing it drops the guard")
E.__STEP(0.2)
Input.Press("Dodge")
E.__STEP(1 / 60)
Input.Release("Dodge")
check(c1:GetAttribute("Action") == "dodge" and c1:GetAttribute("ActionDir") == -1, "dodge slips back (away from the way you face)")
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X < -1, "the dodge dashes the body")
settleCombat()
Net:FireClient(p1, "Knock", 9, 0, 0.3)
E.__STEP(1 / 60)
check(r1.AssemblyLinearVelocity.X > 1, "server knockback moves our own body")
-- MATCH: the second K.O. takes the match; the results; a rematch needs both players
local MatchScreens = env.require(cfolder.MatchScreens)
local ms = hud.Match
local scr = p1.PlayerGui.DuelScenes
local function wsa(k)
	return mattr(k)
end
local function toFight()
	for _ = 1, 300 do
		if wsa("DuelPhase") == "fight" then
			return true
		end
		E.__STEP(0.1)
	end
	return false
end
settleCombat()
check(toFight(), "round 2 is being fought")
local Profile2 = env.require(sfolder.Profile)
local W1, L1 = Profile2.Get(p1).Wins, Profile2.Get(p4).Losses
placeAt(r1, 0)
placeAt(r4, 2)
c4:SetAttribute("Health", 3)
send(p1, "Attack", 1)
E.__STEP(0.3)
check(wsa("DuelPhase") == "ko" and wsa("DuelRoundWinner") == 1, "round 2 K.O.")
do
	local FV = env.require(cfolder.FighterView)
	check(FV.KoLag() > 0.1, "K.O.: the final blow is drawn in slow motion")
	E.__STEP(0.3)
	local k = scr.Ko.Visible and scr.Ko or scr.Perfect
	check(k.Visible and k.Banner.Visible and (k.Banner:GetAttribute("Text") == "K.O." or k.Banner:GetAttribute("Text") == "PERFECT"), "K.O. slams in on the client")
	E.__STEP(0.6)
	check(FV.KoLag() < 0.4, "K.O.: the picture catches up")
	E.__STEP(0.3)
	check(FV.KoLag() == 0 and k.Sub.Visible and k.Sub.Text:find("TAKES THE ROUND", 1, true) ~= nil, "K.O.: and who took the round")
end
E.__STEP(RD.KoTime + 0.1)
check(wsa("DuelPhase") == "over" and wsa("DuelWinner") == 1 and wsa("DuelWins1") == 2, "two rounds: P1 takes the match")
check(Profile2.Get(p1).Wins == W1 + 1 and Profile2.Get(p4).Losses == L1 + 1, "the match result pays both players and counts in their record")
E.__STEP(0.1)
do -- what it paid: line by line, counting up to the total; the buttons are thumb-sized
	local rb = ms.Results.Rewards
	local KitR = env.require(cfolder.UIKit)
	local still = KitR.ReduceMotion
	KitR.ReduceMotion = false
	local RBX = env.require(cfolder.RewardBox)
	RBX.Set(RBX.Data) -- (from its start)
	E.__STEP(0.05)
	check(rb.Visible and not rb.List.Row1.Visible, "results: the rewards box waits a beat")
	E.__STEP(0.6)
	check(rb.List.Row1.Visible and not rb.List.Row2.Visible and rb.List.Row1.What.Text == "MATCH WON", "results: the first line")
	E.__STEP(4)
	KitR.ReduceMotion = still
	local RB = env.require(cfolder.RewardBox)
	check(rb.List["Row" .. #RB.Data.Lines].Visible and rb.Total.Text == tostring(RB.Data.Coins) and rb.TotalXp.Text == "+" .. RB.Data.Xp .. " XP" and rb.Level.Text:find("LEVEL", 1, true), "results: every line, the totals and your level: " .. rb.Total.Text)
	check(ms.Results.Btn_REPORT.Visible and ms.Results.Btn_MAINMENU.Visible, "results: REPORT after an online match")
end
local winName = DuelConfig.Roster[c1:GetAttribute("FighterId")].Name
check(ms.Results.Visible and ms.Results.Band.Winner.Text:find(winName, 1, true) ~= nil, "results: the winner's name")
local DuelMusic = env.require(cfolder.DuelMusic)
check(DuelMusic.Track == "Victory", "results: the victory jingle")
check(ms.Results.Stats.S12.Text == "YOU" and tonumber(ms.Results.Stats.S32.Text) > 0 and ms.Results.Stats.S41.Text == "GRABS", "results: your numbers beside your rival's")
check(ms.Results.Outcome.Text == "VICTORY" or ms.Results.Outcome.Text == "DEFEAT", "results: VICTORY or DEFEAT for you")
check(ms.Results.Spot.Beam6.BackgroundColor3 == DuelConfig.Roster[c1:GetAttribute("FighterId")].Accent, "results: the spotlight takes the winner's colour")
check(not hud.Top.Visible, "results: the fight HUD steps aside")
check(ms.Results.Btn_REMATCH.BackgroundColor3 == DuelConfig.Ui.Gold and ms.Results.Btn_MAINMENU.BackgroundColor3 ~= DuelConfig.Ui.Gold, "results: the next fight is the main button")
check(hud.Top.Clock:FindFirstChild("Round") ~= nil, "HUD: the round under the clock")
do -- the 8-bit look: flat palette, white-line frames, ten chunky blocks, no shrine fittings or scanlines
	local CH = env.require(cfolder.CombatHud)
	local P = CH.Pixel
	local shown, scan = 0, 0
	for _, c in ipairs(hud.Top:GetChildren()) do
		if (c.Name == "Rail" or c.Name == "PortMat" or c.Name == "LanternCap") and c.Visible then
			shown += 1
		end
	end
	for _, d in ipairs(hud.Top:GetDescendants()) do
		scan += d.Name == "Scanlines" and 1 or 0
	end
	check(shown == 0 and scan == 0 and hud.Top.Clock:FindFirstChild("PixFrame") ~= nil, "HUD: a framed clock panel, no shrine fittings or scanlines")
	check(hud.Top.Bar1:FindFirstChild("Slant") and hud.Top.Bar2:FindFirstChild("Slant"), "HUD: a health meter on each side")
	check(hud.Top.Pip1_1:FindFirstChild("Glow") ~= nil, "HUD: rounds won are round lanterns")
	do -- the shared look
		local Theme = env.require(cfolder.Theme)
		local host = E.Instance.new("Frame")
		host.Size, host.Parent = E.UDim2.fromOffset(300, 200), gui
		local b = E.Instance.new("TextButton")
		b.Size, b.BackgroundColor3, b.BackgroundTransparency, b.Parent = E.UDim2.fromOffset(161, 53), Theme.Tone.Wood, 0, host
		Theme.Dress(host)
		local slab = b:FindFirstChild("SkinSlab")
		local whole = slab ~= nil
		for _, p in ipairs(slab and slab:GetChildren() or {}) do
			whole = whole and (not p:IsA("GuiObject") or p.Position.X.Offset % 1 == 0 and p.Size.X.Offset % 1 == 0 and p.Size.Y.Offset % 1 == 0)
		end
		check(whole and b.BackgroundTransparency == 1, "theme: a button gets its pixel plate on whole pixels")
		local rest = slab.Body.BackgroundColor3
		b.MouseEnter:Fire()
		check(slab.Body.BackgroundColor3 ~= rest, "theme: hovered, it lights up")
		b.MouseLeave:Fire()
		check(slab.Body.BackgroundColor3 == rest, "theme: and goes back")
		b.BackgroundColor3 = DuelConfig.Ui.Jade
		check(slab.Body.BackgroundColor3 == DuelConfig.Ui.Jade, "theme: a screen's own colours still reach the slab")
		Theme.Dress(host)
		local slabs = 0
		for _, c in ipairs(b:GetChildren()) do
			slabs += c.Name == "SkinSlab" and 1 or 0
		end
		check(slabs == 1, "theme: dressing twice changes nothing")
		local m = Theme.Meter(host, { Layers = 1 })
		m:Draw({ { 0.5, DuelConfig.Ui.Jade } })
		check(math.abs(m.Fill[1][1].Size.X.Scale - 0.5) < 0.02, "theme: a meter at half is half full")
		host:Destroy()
	end
	check(hud.Top.FighterName1.TextColor3 == env.require(cfolder.UIKit).playerColor(1) and hud.Top.FighterName2.TextColor3 == env.require(cfolder.UIKit).playerColor(2), "HUD: names in their side's colour (the same as the tag under the fighter)")
	local res = ms.Results
	check(res.Band.WinnerTitle.Text ~= "", "results: the winner's title under the name")
	check(res:FindFirstChild("Step1") and res.Step1.BackgroundColor3 == res.Spot.Beam6.BackgroundColor3 and res:FindFirstChild("Wing") and res:FindFirstChild("Confetti"), "results: the winner on a podium in their colour, with petals")
	local under = nil
	local function walk(o, z)
		for _, c in ipairs(o:GetChildren()) do
			local cz = z
			if c:IsA("GuiObject") then
				if c.ZIndex < z then under = c.Name end
				cz = c.ZIndex
			end
			walk(c, cz)
		end
	end
	walk(res, res.ZIndex)
	check(under == nil, "results: every part draws above the part it sits in, so Studio's Global sorting keeps it all visible (" .. tostring(under) .. ")")
	local art = res.ArtBox:FindFirstChild("Art")
	check(art and art.ZIndex > res.ZIndex, "results: the winner's art draws above the dark results sheet")
	local pm = hud:FindFirstChild("PauseMenu")
	check(pm ~= nil, "pause: the menu is there")
end
check(not Input.Enabled() or MatchScreens.Locked(), "no fighting on the results screen")
ms.Results.Btn_REMATCH.Activated:Fire()
E.__STEP(0.1)
check(wsa("DuelPhase") == "over" and wsa("DuelRematch1") == true and ms.Results.Btn_REMATCH.Label.Text == "WAITING...", "REMATCH waits for the other player")
send(p4, "Rematch")
check(wsa("DuelPhase") == "intro" and wsa("DuelRound") == 1 and wsa("DuelWins1") == 0, "both agreed: a new match")
check(c4:GetAttribute("Health") == CB.MaxHealth, "healed for the rematch")
E.__STEP(0.05)
E.__STEP(0.6)
check(scr.Versus.Visible and scr.Versus.Name1.Text == winName and scr.Versus.Name1.Visible and not ms.Results.Visible, "the versus screen plays")
check(hud.Top.Visible, "the fight HUD comes back after the results")
check(scr.Versus.Half1.BackgroundColor3 == DuelConfig.Shop.Items[1].Color, "an equipped banner colours your half of the versus screen")
check(scr:FindFirstChild("Skip") == nil and MatchScreens.Skip == nil, "versus: there is no SKIP button")
do -- nobody can cut a scene short: not with a key, not by asking the server
	local at0 = wsa("DuelPhaseAt")
	send(p1, "Skip")
	send(p4, "Skip")
	E.__STEP(0.1)
	check(wsa("DuelPhaseAt") == at0 and scr.Versus.Visible, "both players asking the server changes nothing: the versus screen plays on")
	E.__STEP(math.max(0, RD.VersusTime - (DuelConfig.Now() - at0)))
end
E.__STEP(0.35)
check(not scr.Versus.Visible, "and the arena is there")
do -- ENTRANCES: after the versus screen each fighter arrives their own way, on the sprite only, before ROUND 1
	local EntranceM = env.require(cfolder.Entrance)
	local b1 = env.require(cfolder.MatchLink).Fighter(1)
	check(b1 ~= nil and EntranceM.Clock(b1) ~= nil and EntranceM.Clock(b1) >= 0, "round 1: the entrances play after the versus screen")
	check(not scr.Round.Visible and not scr.Fight.Visible, "no ROUND 1 banner over the entrances")
	check(wsa("DuelPhase") == "intro", "the fight waits for the entrances")
	E.__STEP(RD.EntranceTime)
	check(EntranceM.Clock(b1) == nil and EntranceM.For(b1) == nil, "the entrance is over when ROUND 1 opens")
end
check(scr.Round.Visible and scr.Round.Banner:GetAttribute("Text") == "ROUND 1", "ROUND 1 stamps in")
do
	local mapNow = env.require(RS.Duels.Maps).Get(wsa("MapId"))
	check(ms.StageCard.Visible and ms.StageCard.MapName.Text == mapNow.Name and ms.StageCard.Tagline.Text ~= "", "round 1 opens with the arena's name card (" .. ms.StageCard.MapName.Text .. ")")
	for _ = 1, 120 do
		if wsa("DuelPhase") == "fight" then
			break
		end
		E.__STEP(1 / 60)
	end
	E.__STEP(1 / 60)
	check(scr.Fight.Visible and not scr.Round.Visible and Input.Enabled() and not MatchScreens.Locked(), "FIGHT! bursts on the frame control is given")
	check(not ms.StageCard.Visible, "the arena card is gone by the time the fight starts")
	E.__STEP(0.7)
	check(not scr.Fight.Visible, "and FIGHT! is gone")
end
check(DuelMusic.Track == "Battle" or (DuelMusic.Track or ""):match("^Map:") ~= nil, "rounds: the battle theme (or the stage's own)")
-- VS CPU: rounds against the AI; your rematch is enough
send(p4, "Leave")
E.__STEP(0.3)
send(p1, "VsCpu", 3, "Hard")
local cpu
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		cpu = m
	end
end
check(cpu and cpu:GetAttribute("Cpu") == true and cpu:GetAttribute("CpuLevel") == "Hard", "VS CPU: a Hard CPU opponent")
check(p1:GetAttribute("Slot") == 1 and p1.Character:GetAttribute("FighterId") == 3, "you fight as your pick")
E.__STEP(0.2)
check(wsa("DuelPhase") == "intro", "VS CPU is a real match (not training)")
local Sparring = env.require(sfolder.Sparring)
c1, r1 = p1.Character, p1.Character.HumanoidRootPart
local rc = cpu.HumanoidRootPart
check(toFight(), "VS CPU: FIGHT")
local cpuActed = false
placeAt(r1, 0)
placeAt(rc, 2.5)
for _ = 1, 30 do
	E.__STEP(0.1)
	cpuActed = cpuActed or (cpu:GetAttribute("Action") or "") ~= ""
end
check(cpuActed or c1:GetAttribute("Health") < CB.MaxHealth or math.abs(rc.Position.X - DuelConfig.Arena.Spawns[2]) > 0.5, "the CPU fights")
Sparring.SetMode(cpu, "stand")
for round = 1, 2 do
	toFight()
	settleCombat()
	for _ = 1, 80 do -- (a throw or an ultimate the CPU had begun plays out first)
		if (c1:GetAttribute("Action") or "") == "" and (cpu:GetAttribute("Action") or "") == "" then
			break
		end
		E.__STEP(0.1)
	end
	placeAt(r1, 0)
	placeAt(rc, 2)
	cpu:SetAttribute("Health", 3)
	cpu:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	E.__STEP(RD.KoTime + 0.4)
end
check(wsa("DuelPhase") == "over" and wsa("DuelWinner") == 1, "you beat the CPU")
send(p1, "Rematch")
check(wsa("DuelPhase") == "intro" and wsa("DuelRound") == 1, "VS CPU rematch starts at once")
-- PRACTICE: you choose who the CPU is and how hard it fights
E.__STEP(DuelConfig.PickCooldown)
send(p1, "Train", 2, 5, "Hard")
local prac
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		prac = m
	end
end
check(prac and prac:GetAttribute("FighterId") == 5 and prac:GetAttribute("CpuLevel") == "Hard" and prac:GetAttribute("CpuMode") == "stand", "TRAINING: the CPU is the fighter you chose, and starts as a still dummy")
do
	local r0 = prac.HumanoidRootPart.Position
	E.__STEP(2)
	check((prac.HumanoidRootPart.Position - r0).Magnitude < 0.05 and (prac:GetAttribute("Action") or "") ~= "attack", "the training dummy does not move or attack on its own")
end
send(p1, "PartnerMode", "fight")
check(prac:GetAttribute("CpuMode") == "fight", "changed in the pause menu: it fights back")
check(wsa("DuelPhase") == "training", "practice has no rounds")
E.__STEP(DuelConfig.PickCooldown)
send(p1, "VsCpu", 3, "Easy", 6)
for _, m in ipairs(E.workspace:GetChildren()) do
	if m:GetAttribute("Partner") then
		prac = m
	end
end
check(prac and prac:GetAttribute("FighterId") == 6 and prac:GetAttribute("CpuLevel") == "Easy", "VS CPU: the opponent you chose")
-- ARCADE: a ladder of CPU fights; a loss retries the stage, the last win clears it
local oldStages = DuelConfig.Arcade.Stages
DuelConfig.Arcade.Stages = 2
local coinsBefore = Profile2.Get(p1).Coins
E.__STEP(DuelConfig.PickCooldown)
send(p1, "Arcade", 4)
local function arcadeCpu()
	for _, m in ipairs(E.workspace:GetChildren()) do
		if m:GetAttribute("Partner") then
			return m
		end
	end
end
local a1 = arcadeCpu()
check(a1 and a1:GetAttribute("Cpu") and a1:GetAttribute("FighterId") ~= 4 and a1:GetAttribute("CpuLevel") == DuelConfig.Arcade.Levels[1], "ARCADE: stage 1 is a CPU fighter")
check(p1:GetAttribute("ArcadeStage") == 1 and p1:GetAttribute("ArcadeStages") == 2 and p1.Character:GetAttribute("FighterId") == 4, "ARCADE: stage 1 of 2, as your pick")
E.__STEP(0.7)
check(scr.Versus.Stage.Visible and scr.Versus.Stage.Text:find("STAGE 1", 1, true) ~= nil, "the versus screen names the arcade stage")
local function winArcade(cpuM)
	Sparring.SetMode(cpuM, "stand")
	c1, r1 = p1.Character, p1.Character.HumanoidRootPart
	for _ = 1, 2 do
		toFight()
		settleCombat()
		placeAt(r1, 0)
		placeAt(cpuM.HumanoidRootPart, 2)
		cpuM:SetAttribute("Health", 3)
		cpuM:SetAttribute("Action", "")
		send(p1, "Attack", 1)
		E.__STEP(RD.KoTime + 0.4)
	end
end
winArcade(a1)
check(wsa("DuelPhase") == "over" and p1:GetAttribute("ArcadeResult") == "won", "ARCADE: stage 1 won")
E.__STEP(0.1)
check(ms.Results.Btn_REMATCH.Label.Text == "NEXT FIGHT" and ms.Results.ArcadeLine.Visible, "results: NEXT FIGHT")
ms.Results.Btn_REMATCH.Activated:Fire()
E.__STEP(0.2)
local a2 = arcadeCpu()
check(p1:GetAttribute("ArcadeStage") == 2 and a2 and a2 ~= a1 and a2:GetAttribute("FighterId") ~= a1:GetAttribute("FighterId") and a2:GetAttribute("CpuLevel") == DuelConfig.Arcade.Levels[2], "NEXT FIGHT: stage 2, a new opponent")
check(wsa("DuelPhase") == "intro" and wsa("DuelWins1") == 0, "stage 2 is a fresh match")
winArcade(a2)
check(wsa("DuelPhase") == "over" and p1:GetAttribute("ArcadeResult") == "clear", "ARCADE CLEAR")
check(Profile.Get(p1).Prog.Endings[DuelConfig.Roster[4].Name] == true, "ARCADE CLEAR: your fighter's ending is kept (" .. DuelConfig.Roster[4].Name .. ")")
check(Profile2.Get(p1).Coins >= coinsBefore + 830 and Profile2.Get(p1).Clears[DuelConfig.Roster[4].Name], "clearing the arcade pays the bonus, and the first clear with that fighter")
E.__STEP(0.1)
check(ms.Results.Btn_REMATCH.Label.Text == "ARCADE CLEAR!", "results: ARCADE CLEAR!")
send(p1, "ArcadeNext")
check(wsa("DuelPhase") == "over", "nothing after the last stage")
DuelConfig.Arcade.Stages = oldStages
send(p1, "Leave")
E.__STEP(0.3)
check((p1:GetAttribute("ArcadeStage") or 0) == 0, "leaving ends the arcade run")
-- TUTORIAL (brief v3 Part 15): five short steps and a practice fight, watched and moved on by the server
do
	Menu.Go("Main")
	E.__STEP(0.6)
	local Tutorial = env.require(cfolder.Tutorial)
	local TC = env.require(RS.Duels.TutorialConfig)
	local MM = env.require(sfolder.MatchManager)
	local PD = Profile.Get(p1)
	PD.TutorialDone = false
	local coins = PD.Coins
	for _, st in ipairs(TC.Steps) do
		local _, n = st.Text:gsub("%S+", "")
		check(n <= 8, "tutorial text is eight words at most: " .. st.Text)
	end
	Menu.Chosen = 2
	Menu.StartTutorial()
	Menu.Go("Game")
	E.__STEP(0.8)
	local box = hud.Tutorial
	local function stepIs(id)
		local st = TC.Steps[p1:GetAttribute("TutStep") or 0]
		return st ~= nil and st.Id == id
	end
	local function got(id)
		return ("," .. (p1:GetAttribute("TutGoals") or "") .. ","):find("," .. id .. ",", 1, true) ~= nil
	end
	check(Tutorial.Active and box.Visible and hud.Btn_SKIP.Visible and stepIs("Move"), "TUTORIAL starts at MOVE, with SKIP on screen")
	check(wsa("DuelPhase") == "training", "the tutorial is training (no rounds)")
	check(box.Goal1.KeyCap.K.Text == Input.Label("Left") and box.Goal3.KeyCap.K.Text == Input.Label("Jump"), "goals show your own keys as keycaps")
	Input.SetDevice("Pad")
	check(box.Goal3.KeyCap.K.Text == Input.LabelOf(Input.Pad("Jump")), "the keycaps follow a gamepad")
	Input.SetDevice("Touch")
	check(box.Goal3.KeyCap.K.Text == "JUMP" and env.require(cfolder.TouchControls).Glow.Jump == true, "on touch the button's name, and it glows")
	Input.SetDevice("Keys")
	local inst = MM.Of(p1)
	local dm = MM.Cpu(inst)
	local ox = p1:GetAttribute("MatchX") or 0
	local h0 = DuelConfig.RootHeight()
	local function at(x, y)
		p1.Character.HumanoidRootPart.CFrame = E.CFrame.new(ox + x, h0 + (y or 0), 0)
	end
	local function near()
		at(0)
		dm.HumanoidRootPart.CFrame = E.CFrame.new(ox + 2.2, h0, 0)
	end
	at(0)
	E.__STEP(0.1)
	for i = 1, 8 do
		at(-i * 0.5)
		E.__STEP(1 / 30)
	end
	check(got("Left") and not got("Right"), "walking left ticks one goal")
	E.__STEP(0.1)
	check(box.Goal1.KeyCap.K.Text == "OK" and hud.TutorialPop.Text == "GOOD!", "a tick and GOOD!")
	for i = 1, 16 do
		at(-4 + i * 0.5)
		E.__STEP(1 / 30)
	end
	at(4, 3)
	E.__STEP(0.1)
	check(got("Right") and got("Jump"), "walking right and jumping")
	at(4)
	E.__STEP(TC.Pause + 0.3)
	check(stepIs("Attack"), "a finished step moves on by itself")
	near()
	send(p1, "Attack", 1)
	E.__STEP(0.9)
	check(got("Light"), "a light that lands")
	for _ = 1, TC.Tries do -- never close enough: the third try still counts
		at(-12)
		send(p1, "Heavy", 1)
		E.__STEP(1.3)
	end
	E.__STEP(TC.Pause + 0.3)
	check(stepIs("Defend") and dm:GetAttribute("CpuMode") == "swing", "a third miss still counts; then DEFEND, the dummy swings")
	at(-12)
	p1.Character.Humanoid.FloorMaterial = E.Enum.Material.Plastic -- standing on the floor
	Input.Press("Block")
	E.__STEP(TC.BlockTime + 0.3)
	Input.Release("Block")
	check(got("Block") and dm:GetAttribute("CpuMode") == "stand", "holding block; the dummy then stands still for the grab")
	E.__STEP(0.6)
	near()
	send(p1, "Throw", 1)
	E.__STEP(TC.Pause + 2.2)
	check(stepIs("Abilities"), "GRAB, then ABILITIES")
	for slot = 1, 2 do
		near()
		send(p1, "Special", slot, 1)
		E.__STEP(1.6)
	end
	E.__STEP(TC.Pause)
	check(stepIs("Ultimate") and p1.Character:GetAttribute("Meter") == DuelConfig.Combat.MeterMax, "ULTIMATE: the meter is full at once")
	at(-14)
	send(p1, "Ultimate", 1)
	E.__STEP(0.2)
	check((p1.Character:GetAttribute("Meter") or 0) < DuelConfig.Combat.MeterMax, "a miss spends it")
	local full
	for _ = 1, 60 do
		E.__STEP(0.1)
		full = full or p1.Character:GetAttribute("Meter") == DuelConfig.Combat.MeterMax
	end
	check(full and stepIs("Ultimate"), "and it fills again by itself")
	near()
	send(p1, "Ultimate", 1)
	for _ = 1, 60 do
		if stepIs("Fight") then
			break
		end
		E.__STEP(0.1)
	end
	check(stepIs("Fight") and dm:GetAttribute("CpuMode") == "fight" and PD.TutorialDone ~= true, "then the practice fight; nothing paid yet")
	E.__STEP(TC.Steps[6].Fight + 0.5)
	check((p1:GetAttribute("TutStep") or 0) > #TC.Steps and PD.TutorialDone == true and PD.Coins >= coins + env.require(RS.Duels.RewardConfig).Tutorial[1], "the time running out is enough: complete, and paid by the server")
	check(box.Head.Text == "TUTORIAL COMPLETE" and hud.Btn_SKIP.Label.Text == "PLAY" and box.Gift.Visible, "the last page leads to PLAY")
	Menu.ToHome()
	E.__STEP(0.6)
	check(not Tutorial.Active and not box.Visible and p1:GetAttribute("TutStep") == 0, "leaving stops the tutorial")
	Menu.StartTutorial()
	E.__STEP(0.5)
	click(hud.Btn_SKIP)
	E.__STEP(0.6)
	check(not Tutorial.Active and Menu.Current == "Main", "SKIP leaves at any time")
	check(DuelMusic.Track == "Menu", "menus: the menu theme")
	errors("tutorial")
end

-- MATCH INSTANCES (master plan phase 1.1): many matches on one server, each with its own stage and rounds
local MM = env.require(sfolder.MatchManager)
local Sec = env.require(sfolder.Security)
local MatchLinkC = env.require(cfolder.MatchLink)
local many = {}
do
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	check(MM.Count() == 0, "every instance closed when its players left")
	for i = 1, 8 do
		many[i] = addPlayer("Many" .. i, 800 + i)
	end
	E.__STEP(0.5)
	pair(many[1], 1, many[2], 2)
	send(many[3], "VsCpu", 3, "Hard", 4)
	send(many[4], "Arcade", 5)
	send(many[5], "Train", 6, 7)
	send(many[6], "Tutorial", 8)
	check(MM.Count() == 5, "five match instances run side by side (online, VS CPU, arcade, training, tutorial)")
	local seenX, distinct = {}, true
	for i = 2, 6 do
		local x = many[i]:GetAttribute("MatchX")
		if seenX[x] then
			distinct = false
		end
		seenX[x] = true
	end
	check(distinct and many[1]:GetAttribute("MatchId") == many[2]:GetAttribute("MatchId"), "each has its own stage; the online pair share one")
	local kinds = {}
	for i, k in ipairs({ "online", "online", "cpu", "arcade", "training", "tutorial" }) do
		kinds[i] = mfolder(many[i]):GetAttribute("Kind") == k
	end
	check(kinds[1] and kinds[3] and kinds[4] and kinds[5] and kinds[6], "instance kinds")
	local st3 = mfolder(many[3]).DuelArena
	check(st3 and math.abs(st3.Floor.Position.X - many[3]:GetAttribute("MatchX")) < 1e-6, "a private instance builds its own stage at its origin")
	E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 0.5)
	check(mfolder(many[1]):GetAttribute("DuelPhase") == "fight" and mfolder(many[3]):GetAttribute("DuelPhase") == "fight" and mfolder(many[5]):GetAttribute("DuelPhase") == "training", "each instance runs its own rounds")
	-- a hit in one match never lands in another, even from the same spot on its own stage
	local a, b = many[1].Character, many[2].Character
	local o1, o3 = many[1]:GetAttribute("MatchX"), many[3]:GetAttribute("MatchX")
	local cpu3 = MM.Cpu(MM.Of(many[3]))
	local function put(m, x)
		m.HumanoidRootPart.CFrame = E.CFrame.new(x, DuelConfig.RootHeight(), 0)
		m.HumanoidRootPart.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	cpu3:SetAttribute("CpuMode", "stand")
	env.require(sfolder.Sparring).SetMode(cpu3, "stand")
	put(a, o1)
	put(b, o1 + 2)
	put(many[3].Character, o3 + 20) -- far from its CPU
	put(cpu3, o1 + 2 - o1 + o3) -- the same local spot as b, in another instance
	local hb, h3 = b:GetAttribute("Health"), cpu3:GetAttribute("Health")
	send(many[1], "Attack", 1)
	E.__STEP(0.4)
	check(b:GetAttribute("Health") < hb and cpu3:GetAttribute("Health") == h3, "a hit lands only in its own match")
	-- what a machine draws: only the bodies of its own match
	check(#MatchLinkC.Fighters() == 0 and p1:GetAttribute("MatchId") == 0, "outside a match: no bodies are ours (11 are in play elsewhere)")
	send(p1, "VsCpu", 2, "Easy")
	local mine = MatchLinkC.Fighters()
	check(#mine == 2 and mine[1]:GetAttribute("MatchId") == p1:GetAttribute("MatchId") and mine[2]:GetAttribute("MatchId") == p1:GetAttribute("MatchId"), "in a match: exactly its two bodies")
	E.__STEP(0.1)
	check(math.abs(cam.CFrame.Position.X - p1:GetAttribute("MatchX")) < DuelConfig.Arena.HalfWidth, "the camera looks at our own stage")
	-- leaving a private instance closes it (stage and CPU gone)
	local f3 = mfolder(many[3])
	send(many[3], "Leave")
	check(f3.Parent == nil and cpu3.Parent == nil, "leaving a private match closes its instance")
	-- the cap: no room left -> a private mode is refused; an online player still gets in line, and in when room frees
	send(many[2], "Leave")
	local oldMax = DuelConfig.Matches.Max
	DuelConfig.Matches.Max = MM.Count()
	E.__STEP(0.5)
	send(many[7], "VsCpu", 1)
	check(many[7]:GetAttribute("MatchId") == 0 and many[7].Character == nil, "every instance in use: a private match is refused (Busy)")
	E.__STEP(0.5)
	send(many[7], "Queue", "Casual1", 1)
	send(many[8], "Queue", "Casual1", 2)
	E.__STEP(3)
	check(many[7]:GetAttribute("Slot") == 0 and many[7]:GetAttribute("Queue") == "Casual1" and many[8]:GetAttribute("Queue") == "Casual1", "no room online: they stay in line")
	send(many[4], "Leave")
	E.__STEP(3)
	check(many[7]:GetAttribute("Slot") == 1 and many[7]:GetAttribute("MatchId") > 0 and many[7]:GetAttribute("MatchId") == many[8]:GetAttribute("MatchId"), "room frees: they get in")
	send(many[7], "Leave")
	send(many[8], "Leave")
	E.__STEP(0.5)
	DuelConfig.Matches.Max = oldMax
	errors("match instances")
end

-- SECURITY (master plan phase 1.3)
do
	-- rate limits: a flood is cut down to the burst allowance
	local d0 = Sec.Dropped(many[1])
	for _ = 1, 200 do
		Net.OnServerEvent:Fire(many[1], "Block", false)
	end
	local dropped = Sec.Dropped(many[1]) - d0
	check(dropped >= 200 - DuelConfig.Security.Rates.Combat[2] - 2, "a message flood is dropped past the burst (" .. dropped .. " of 200)")
	E.__STEP(3)
	local okAfter = Sec.Allow(many[1], "Attack")
	check(okAfter, "the allowance refills")
	-- bad arguments are refused, never crash a handler
	local hp = many[1].Character:GetAttribute("Health")
	for _, args in ipairs({
		{ "Attack", 0 / 0 }, { "Attack", math.huge }, { "Special", 1.5, 1 }, { "Special", 0 / 0, 1 }, { "Dodge", -math.huge },
		{ "Queue", "Casual1", 0 / 0 }, { "Queue", 7, math.huge }, { "Buy", string.rep("x", 500) }, { "Equip", {} }, { "SaveSettings", "nope" },
		{ "VsCpu", 1, string.rep("H", 999) }, { "PartnerMode", 5 }, { "Block", "yes" }, { (string.rep("A", 99)) }, { 42 },
	}) do
		Net.OnServerEvent:Fire(many[1], table.unpack(args))
	end
	E.__STEP(0.5)
	check(many[1].Character and many[1].Character:GetAttribute("Health") == hp, "NaN, infinity, wrong types and huge strings are refused")
	errors("bad arguments")
	check(Sec.Validate.Int(3, 1, 5) == 3 and Sec.Validate.Int(3.5, 1, 5) == nil and Sec.Validate.Num(0 / 0) == nil and Sec.Validate.Str(string.rep("x", 41)) == nil and Sec.Validate.Dir(-1) == -1, "Validate helpers")
	-- the speed check: a body its owner teleports is put back; walking is fine
	DuelConfig.Security.MaxSpeed = realMaxSpeed
	local r = many[1].Character.HumanoidRootPart
	E.__STEP(0.2)
	local x0, flags = r.Position.X, Sec.Mover.Flags
	r.CFrame = E.CFrame.new(x0 + 15, r.Position.Y, 0)
	E.__STEP(1 / 30)
	check(math.abs(r.Position.X - x0) < 0.5 and Sec.Mover.Flags == flags + 1, "a teleporting body is put back")
	for _ = 1, 20 do
		r.CFrame = E.CFrame.new(r.Position.X + 0.4, r.Position.Y, 0) -- 12 studs/s, walking
		E.__STEP(1 / 30)
	end
	check(Sec.Mover.Flags == flags + 1 and r.Position.X > x0 + 7, "walking speed is never flagged")
	-- a slow connection: still for 0.15 s, then the ground of it at once; sliding for good is not that
	flags = Sec.Mover.Flags
	r.CFrame = E.CFrame.new(0 + (many[1]:GetAttribute("MatchX") or 0), r.Position.Y, 0)
	Sec.Mover.Trust(many[1].Character)
	for _ = 1, 4 do
		E.__STEP(0.15)
		r.CFrame = E.CFrame.new(r.Position.X + 26 * 0.15, r.Position.Y, 0)
		E.__STEP(1 / 31)
	end
	check(Sec.Mover.Flags == flags, "a dash that arrives in jumps (a slow connection) is not flagged")
	r.CFrame = E.CFrame.new(-15 + (many[1]:GetAttribute("MatchX") or 0), r.Position.Y, 0)
	Sec.Mover.Trust(many[1].Character)
	E.__STEP(1 / 31)
	for _ = 1, 10 do
		r.CFrame = E.CFrame.new(r.Position.X + 2.9, r.Position.Y, 0) -- (87 studs/s: under the old check's slack)
		E.__STEP(1 / 31)
	end
	check(Sec.Mover.Flags > flags, "a body that keeps sliding faster than any move is put back")
	r.CFrame = E.CFrame.new(0 / 0, r.Position.Y, 0)
	E.__STEP(1 / 31)
	check(r.Position.X == r.Position.X and math.abs(r.Position.X - (many[1]:GetAttribute("MatchX") or 0)) < 20, "a place that is not a number is never believed")
	local floorY = r.Position.Y
	for _ = 1, 10 * (DuelConfig.Security.MaxAir + 1) do
		if r.Position.Y > floorY + 5 or _ < 3 then
			r.CFrame = E.CFrame.new(r.Position.X, floorY + 8, 0)
		end
		E.__STEP(0.1)
	end
	check(r.Position.Y < floorY + 1, "a body that floats out of reach is set back on the floor")
	DuelConfig.Security.MaxSpeed = 1e9
	errors("security")
end
-- PART SPLIT (tests/run_duels.py): from here on every section starts afresh and may run in its own process

-- NEW SPRITE FORMAT (master plan phase 2.3): 128 px frames, several sheets, flipped by a negative rect, per-frame
-- timing and events, side by side with the old art. A made-up v2 entry (test only) stands in for real art.
do
	local SpriteSet = env.require(RS.Duels.SpriteSet)
	local fake = { Sheets = 2, Head = { X = 50, Y = 8, Size = 28 }, Anims = {} }
	local cell = 0
	for _, name in ipairs(SpriteSet.MustHave) do
		local frames, durs = {}, {}
		for i = 1, 4 do
			table.insert(frames, { cell // 64 + 1, cell % 64 })
			table.insert(durs, 0.1)
			cell += 1
		end
		fake.Anims[name] = { Loop = name == "idleA" or name == "walkA", Frames = frames, Durations = durs, Impact = (name:match("^J") or name == "Launch") and 3 or nil,
			Events = name == "walkA" and { [1] = { "step" }, [3] = { "step" } } or nil }
	end
	local realThree = SpriteSet.Sheet2.Fighters[3]
	SpriteSet.Sheet2.Fighters[3] = fake
	SpriteSet.Reset()
	do -- art drawn later sits on a sheet of its own: nothing changes until its id is set
		local MovesK = env.require(RS.Duels.Moves)
		local V2, key = { Sheets = REAL_V2[16].Sheets }, SpriteSet.Sheet2.Fighters[16]
		DuelConfig.Art.V2[16] = V2
		V2.New = { 0 }
		SpriteSet.Reset()
		local set = SpriteSet.For(16)
		check(set.V == 2 and not set.New and not set.Anims.run and select(2, SpriteSet.Def(set, "heavy")) == "J3", "KAGE's new sheet not uploaded: the stand-ins, on the old sheet")
		V2.New = { 555, 0, 0 }
		SpriteSet.Reset()
		set = SpriteSet.For(16)
		local hole = false
		for _, d in pairs(set.Anims) do
			for _, cell in ipairs(d.Frames) do
				hole = hole or not set.Sheets[cell[1]]
			end
		end
		check(set.New and set.Anims.run and set.Anims.special2 == SpriteSet.Sheet2.Fighters[16].Anims.special2 and not hole, "one of KAGE's new sheets uploaded: its moves are in, the rest keep their stand-ins, never a hole")
		V2.New = { 555, 556, 557 }
		SpriteSet.Reset()
		set = SpriteSet.For(16)
		check(set.New and #set.Anims.run.Frames == 8 and #set.Anims.grab_throw.Frames == 8 and #set.Anims.thrown.Frames == 5 and set.Anims.apex and set.Anims.crouch_block and set.Anims.heavy.Impact == 5 and set.Anims.heavy.Hit ~= nil and set.Sheets[key.New] == "rbxassetid://555", "uploaded: KAGE runs, hits and grabs with his own drawings")
		check(set.Hurt[key.New] and next(set.Hurt[key.New]) ~= nil, "the new frames have body boxes")
		check(key.Anims.run == nil, "the shared data is not changed by it")
		local impact = SpriteSet.MoveFrame(set, "Heavy", MovesK.Get("Heavy").Startup + 0.001)
		check(impact == set.Anims.heavy and select(2, SpriteSet.MoveFrame(set, "Heavy", MovesK.Get("Heavy").Startup + 0.001)) == 5, "HEAVY's biggest pose is on screen the moment it hits")
		for _, move in ipairs({ "Low", "Sweep", "Launch", "DashHit", "Air", "Air2", "Spike", "Q_KAGE" }) do
			local M = MovesK.Get(move)
			local def, i = SpriteSet.MoveFrame(set, move, M.Startup + 0.001)
			check(def and def.Frames[i][1] >= key.New and i == def.Impact, "KAGE's own drawing for " .. move .. ", its impact pose as it hits (" .. tostring(i) .. ")")
		end
		do -- TWIN RISE: each blow on its own drawing. The ultimate: a new cut on every beat, then the last blow
			local E_ = MovesK.Get("E_KAGE")
			local seen = {}
			for _, st in ipairs(E_.Steps) do
				local d, i = SpriteSet.MoveFrame(set, "E_KAGE", st.At + 0.001)
				seen[#seen + 1] = d == set.Anims.special2 and i or 0
			end
			check(table.concat(seen, " ") == "2 5", "TWIN RISE: the two cuts are frames 2 and 5 (" .. table.concat(seen, " ") .. ")")
			local U_ = MovesK.Get("Ult_KAGE")
			local d, i = SpriteSet.MoveFrame(set, "Ult_KAGE", U_.Steps[1].At + 0.001)
			check(d == set.Anims.ult_loop and i == 4 and #d.Frames == 8, "NIGHT WITHOUT MOON opens with the crossing cut (" .. i .. ")")
			local line, got, same = MovesK.Cine("Ult_KAGE"), {}, false
			for k, at in ipairs(line.Beats) do
				local dd, ii = SpriteSet.CineFrame(set, "Ult_KAGE", DuelConfig.UltCine.Cut + at + 0.001)
				same = same or dd ~= set.Anims.ult_loop or got[k - 1] == ii
				got[k] = ii
			end
			check(not same, "every beat of its flurry is a different cut from the one before (" .. table.concat(got, " ") .. ")")
			local w, wi = SpriteSet.CineFrame(set, "Ult_KAGE", line.FinalAt - 0.05)
			local f, fi = SpriteSet.CineFrame(set, "Ult_KAGE", line.FinalAt + 0.001)
			local z, zi = SpriteSet.CineFrame(set, "Ult_KAGE", line.Len)
			check(w == set.Anims.ult_end and wi == 1 and f == w and fi == 2 and z == w and zi == 6, "blades up, the last blow, then the quiet pose")
		end
		do -- the thrown strip: held, upside down, falling, flat, rolling up; breaking free or a later hit ends it
			local FV = env.require(cfolder.FighterView)
			local body = { GetAttribute = function() return nil end }
			local T = DuelConfig.Combat.Throw
			local function frames(list)
				local view = setmetatable({ Set = set, Model = body, Face = 1 }, FV)
				local out = {}
				for _, s in ipairs(list) do
					local def, i = view:FrameV2(s[1], s[2], { Name = "idle", Since = 0 }, s[3], s[4], E.Vector3.new(0, 0, 0), 0)
					out[#out + 1] = (def == set.Anims.thrown and "T" or def == set.Anims.grabbed and "G" or "-") .. (def == set.Anims.thrown and i or "")
				end
				return table.concat(out, " ")
			end
			local rel = T.Tech + 0.42
			local got = frames({ { "thrown", 0.05, true, 10.05 }, { "thrown", T.Tech + 0.02, false, 10.17 }, { "thrown", rel - 0.02, false, 10 + rel - 0.02 },
				{ "hurt", 0.02, false, 11.02 }, { "hurt", 0.2, false, 11.2 }, { "hurt", 0.3, true, 11.3 }, { "hurt", 0.5, true, 11.5 } })
			check(got == "G T1 T2 T2 T3 T4 T5", "a thrown KAGE is held, tumbles, hits the floor and rolls up (" .. got .. ")")
			got = frames({ { "thrown", 0.05, true, 10.05 }, { "thrown", T.Tech - 0.01, true, 10.14 }, { "hurt", 0.02, true, 10.17 } })
			check(got == "G G -", "breaking free of a grab is not a tumble (" .. got .. ")")
			got = frames({ { "thrown", rel, false, 10 + rel }, { "hurt", 0.02, false, 11.02 }, { "hurt", 0.02, false, 11.4 } })
			check(got == "T2 T2 -", "a new hit ends the tumble (" .. got .. ")")
		end
		do -- the last six strips: each on screen when its moment comes, and only then
			local FV, Link, EntM = env.require(cfolder.FighterView), env.require(cfolder.MatchLink), env.require(cfolder.Entrance)
			local names = {}
			for name, def in pairs(set.Anims) do
				names[def] = name
			end
			local at = {}
			local body = { GetAttribute = function(_, k) return at[k] end }
			local view = setmetatable({ Set = set, Model = body, Face = 1 }, FV)
			local function see(act, age, grounded, now, state)
				local def, i = view:FrameV2(act, age, { Name = state or "idle", Since = 0, At = 0, Phase = 0, T0 = 0 }, grounded, now, E.Vector3.new(0, 0, 0), 0)
				return names[def] .. " " .. i
			end
			at.HitHard = true
			check(see("hurt", 0.06, true, 20) == "knockback 2" and see("hurt", 0.06, false, 20) == "knockback 2", "a heavy hit throws him back, its little hop included")
			at.HitHard = false
			check(see("hurt", 0.01, false, 20) == "hurt_air 1" and see("hurt", 0.35, false, 20.3) == "hurt_air 4", "hit in the air: his own tumble")
			at.HitLow, at.HitHard = true, true
			check(see("hurt", 0.06, true, 21) == "hurt_low 1", "a low hit still shows the low reaction")
			at.HitHard, at.HitLow = false, false
			check(see("hurt", 0.06, true, 22) == "hurt_light 1", "a light hit still shows the flinch")
			-- the clock
			local get, result = Link.Get, "TIME"
			Link.Get = function(k, d)
				if k == "DuelResult" then
					return result
				end
				return get(k, d)
			end
			at.Action, at.Health, at.ActionAt = "ko", 40, DuelConfig.Now() - 0.5
			check(see("knockback", 0.1, true, 23) == "timeover 2" and see("defeat", 0.1, true, 23) == "timeover 2", "beaten by the clock: TIME OVER, not knocked down")
			at.Health = 0
			check(see("knockback", 0.1, false, 23) == "downed 1", "a real K.O.: thrown off his feet")
			view.KoLand = 23
			check(see("defeat", 0.1, true, 23.1) == "downed 2" and see("defeat", 0.6, true, 24) == "downed 4" and see("defeat", 9, true, 33) == "downed 4", "...then down on the floor, and he stays down")
			at.Health, result = 40, "KO"
			check(see("defeat", 0.1, true, 24) == "downed 4", "...and so does a side that left")
			view.KoLand = nil
			Link.Get = get
			-- the taunt comes with an emote
			at.Action, at.EmoteN = nil, 0
			local before = see(nil, nil, true, 30)
			at.EmoteN = 1
			local a, b = see(nil, nil, true, 30.1), see(nil, nil, true, 30.7)
			check(before:match("^idleA") and a == "taunt 1" and b == "taunt 4", "an emote while standing: the taunt (" .. a .. ", " .. b .. ")")
			see("hurt", 0.1, true, 30.8)
			check(see(nil, nil, true, 30.9):match("^idleA") ~= nil, "a hit ends it for good")
			at.EmoteN = 2
			check(see(nil, nil, true, 31, "walk"):match("^taunt") == nil and see(nil, nil, true, 31.1):match("^idleA") ~= nil, "no taunt on the move")
			-- the entrance
			local p0, p1_, len = EntM.Drawn(set, -1), EntM.Drawn(set, 1), SpriteSet.Length(set.Anims.intro)
			check(p0 and p0.Anim == "intro" and p0.T == 0 and p1_.T == 1 and p1_.A == 0 and EntM.Drawn(set, len + 0.01) == nil, "the drawn entrance plays once, on his mark")
			check(len <= DuelConfig.Rounds.EntranceTime - DuelConfig.Entrances.Stagger + 1e-6 and SpriteSet.Index(set.Anims.intro, 1) == 5, "...and fits before ROUND 1 (" .. len .. " s)")
			check(EntM.Drawn(SpriteSet.For(1), 0) == nil, "fighters without one keep their entrance")
			check(math.abs(SpriteSet.Length(set.Anims.run_stop) - DuelConfig.Locomotion.StopTime) < 0.02, "the skid lasts as long as the stop")
		end
		DuelConfig.Art.V2[16] = nil
		SpriteSet.Reset()
	end
	-- ODO, BRAKKA, AUREL, GRIMHOLD, TESSHIN, MARLO, PIP, VESPER, SEIRYU, RIME, TINK and GANTO: every animation drawn anew, all of it on once the sheets are uploaded
	SpriteSet.Sheet2.Fighters[3] = realThree -- (GANTO himself, not the made-up one)
	for n, sheets in pairs({ [3] = 3, [4] = 3, [5] = 3, [6] = 4, [7] = 3, [9] = 4, [11] = 4, [12] = 3, [13] = 3, [14] = 3, [15] = 3, [17] = 4 }) do
		local who, zero, ids = DuelConfig.Roster[n].Name, table.create(sheets, 0), {}
		for i = 1, sheets do ids[i] = 570 + i end
		DuelConfig.Art.V2[n] = { Sheets = REAL_V2[n].Sheets, New = zero }
		SpriteSet.Reset()
		local old, key = SpriteSet.For(n), SpriteSet.Sheet2.Fighters[n]
		check(key.NewSheets == sheets and #REAL_V2[n].New == sheets, who .. ": an id slot for each new sheet")
		check(old.Anims.idleA == key.Anims.idleA and old.Anims.idleA.Frames[1][1] == 1 and not old.Anims.run, who .. "'s new sheets not uploaded: they keep what they had")
		DuelConfig.Art.V2[n].New = ids
		SpriteSet.Reset()
		local set, left = SpriteSet.For(n), {}
		for a in pairs(key.Anims) do
			if set.Anims[a].Frames[1][1] < key.New then table.insert(left, a) end
		end
		check(#left == 0, who .. " uploaded: nothing of the old drawings is left (" .. table.concat(left, " ") .. ")")
		local down = set.Anims.downed
		check(down and down.Frames[1][1] >= key.New and not down.Loop, who .. " beaten: their own downed pose")
		check(#set.Anims.idleA.Frames == 24, who .. "'s idle: 24 frames")
		check(SpriteSet.Length(set.Anims.intro) <= DuelConfig.Rounds.EntranceTime - DuelConfig.Entrances.Stagger + 1e-6, who .. "'s entrance fits before ROUND 1")
		local U = DuelConfig.Ultimates[who]
		check(math.abs(SpriteSet.Length(set.Anims.ult_start) - U.Startup) < 0.002 and math.abs(SpriteSet.Length(set.Anims.ult_loop) - U.Active) < 0.002 and math.abs(SpriteSet.Length(set.Anims.ult_end) - U.Recovery) < 0.002, who .. "'s ultimate lasts as long as the move")
		local list = env.require(RS.Duels.Abilities).List[who]
		local blows = {
			BRAKKA = { { set.Anims.ability_2 or set.Anims.special2, { 5, 6 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 7 }, U.Startup, U.Steps } },
			AUREL = { { set.Anims.ability_2 or set.Anims.special2, { 5, 6 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 7 }, U.Startup, U.Steps } },
			GRIMHOLD = { { set.Anims.ability_2 or set.Anims.special2, { 4, 6 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 1, 3, 7 }, U.Startup, U.Steps } },
			TESSHIN = { { set.Anims.ability_1 or set.Anims.special1, { 3, 7 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 3, 6 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 1, 3, 5, 8 }, U.Startup, U.Steps } },
			ODO = { { set.Anims.ability_1 or set.Anims.special1, { 3 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 5 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 7 }, U.Startup, U.Steps } },
			MARLO = { { set.Anims.ability_1 or set.Anims.special1, { 3 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 3, 6 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 7 }, U.Startup, U.Steps } },
			PIP = { { set.Anims.ability_1 or set.Anims.special1, { 4 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 3 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 3 }, U.Startup, U.Steps } },
			VESPER = { { set.Anims.ability_1 or set.Anims.special1, { 4 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 5 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 3, 4, 7 }, U.Startup, U.Steps } },
			SEIRYU = { { set.Anims.ability_1 or set.Anims.special1, { 4 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 3 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 6 }, U.Startup, U.Steps } },
			TINK = { { set.Anims.ability_2 or set.Anims.special2, { 3, 5 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 8 }, U.Startup, U.Steps } },
			GANTO = { { set.Anims.ability_1 or set.Anims.special1, { 2, 4, 6 }, 0, list.Q.Steps }, { set.Anims.ability_2 or set.Anims.special2, { 3 }, 0, list.E.Steps }, { set.Anims.ult_loop, { 2, 4, 6, 8 }, U.Startup, U.Steps } },
		}
		if blows[who] then
			for _, m in ipairs(blows[who]) do
				for i, frame in ipairs(m[2]) do
					local t = m[3]
					for k = 1, frame - 1 do t += m[1].Durations[k] end
					check(math.abs(t - m[4][i].At) < 0.011, who .. ": blow " .. i .. " lands on its own drawing (" .. t .. ")")
				end
			end
		end
		DuelConfig.Art.V2[n] = nil
		SpriteSet.Reset()
	end
	do -- SUMI: all of hers on the base sheets
		DuelConfig.Art.V2[10] = { Sheets = { 0, 0, 0, 0 } }
		SpriteSet.Reset()
		check(SpriteSet.For(10).V == 1, "SUMI's sheets not uploaded: the old art of the slot, never a hole")
		DuelConfig.Art.V2[10] = { Sheets = { 980010, 980110, 980210, 980310 } }
		SpriteSet.Reset()
		local set, U = SpriteSet.For(10), DuelConfig.Ultimates.SUMI
		local list = env.require(RS.Duels.Abilities).List.SUMI
		local function starts(def, frame, t)
			for k = 1, frame - 1 do t += def.Durations[k] end
			return t
		end
		check(set.V == 2 and #set.Anims.idleA.Frames == 24, "SUMI uploaded: her own drawings, 24 frames of idle")
		check(math.abs(starts(set.Anims.special1, 6, 0) - (list.Q.Steps[1].At + list.Q.Steps[1].Zone.Arm)) < 0.011, "SUMI: her arm comes down as the hand lands")
		check(math.abs(starts(set.Anims.special2, 5, 0) - list.E.Steps[1].At) < 0.011, "SUMI: the blast leaves on its own drawing")
		for i, frame in ipairs({ 1, 3, 7 }) do
			check(math.abs(starts(set.Anims.ult_loop, frame, U.Startup) - U.Steps[i].At) < 0.011, "SUMI: ultimate blow " .. i .. " lands on its own drawing")
		end
		check(math.abs(SpriteSet.Length(set.Anims.ult_start) - U.Startup) < 0.002 and math.abs(SpriteSet.Length(set.Anims.ult_loop) - U.Active) < 0.002 and math.abs(SpriteSet.Length(set.Anims.ult_end) - U.Recovery) < 0.002 and math.abs(SpriteSet.Length(set.Anims.partner) - U.Active) < 0.002, "SUMI's ultimate lasts as long as the move, and so does the doll's")
		check(SpriteSet.Length(set.Anims.intro) <= DuelConfig.Rounds.EntranceTime - DuelConfig.Entrances.Stagger + 1e-6, "SUMI's entrance fits before ROUND 1")
		DuelConfig.Art.V2[10] = nil
		SpriteSet.Reset()
	end
	SpriteSet.Sheet2.Fighters[3] = fake
	SpriteSet.Reset()
	do -- VOLT's first strips
		DuelConfig.Art.V2[2] = { Sheets = REAL_V2[2].Sheets, New = { 0, 0, 0, 0 } }
		SpriteSet.Reset()
		check(not SpriteSet.For(2).New and not SpriteSet.For(2).Anims.run, "VOLT's new sheet not uploaded: he keeps what he had")
		DuelConfig.Art.V2[2].New = { 561, 562, 563, 0 }
		SpriteSet.Reset()
		local set, bad = SpriteSet.For(2), {}
		for name, n in pairs({ run = 8, run_stop = 2, turn = 2, apex = 2, crouch_down = 2, crouch_block = 2, hurt_low = 3, knockback = 4, hurt_air = 4, heavy = 8, grabbed = 3, thrown = 5, getup = 4, Launch = 7, crouch_light = 5, sweep = 7, Air = 5, Spike = 6, dash_attack = 6,
			grab_start = 4, grab_miss = 4, grab_connect = 3, grab_throw = 8, special1 = 8, special2 = 8, ult_start = 6, ult_loop = 8, ult_end = 6, intro = 8, taunt = 6, timeover = 4 }) do
			local def = set.Anims[name]
			if not (def and #def.Frames == n and def.Frames[1][1] >= SpriteSet.Sheet2.Fighters[2].New) then
				table.insert(bad, name)
			end
		end
		check(set.New and #bad == 0 and set.Anims.heavy.Impact == 5 and set.Anims.crouch_light.Impact == 3 and set.Anims.Spike.Impact == 4, "uploaded: VOLT's own drawings " .. table.concat(bad, ", "))
		-- the punch, the beam and each blow of the ultimate show their own strike as they land
		local MoveS, wrong = env.require(RS.Duels.Moves), {}
		for move, want in pairs({ Q_VOLT = { "special1", 4 }, E_VOLT = { "special2", 4 }, Ult_VOLT = { "ult_loop", 2 } }) do
			local def, i = SpriteSet.MoveFrame(set, move, MoveS.Get(move).Steps[1].At + 0.03)
			if def ~= set.Anims[want[1]] or i ~= want[2] then
				table.insert(wrong, move .. " shows " .. tostring(i))
			end
		end
		check(#wrong == 0, "VOLT: abilities and ultimate land on their strike poses " .. table.concat(wrong, ", "))
		local line, got, same = MoveS.Cine("Ult_VOLT"), {}, false
		for k, at in ipairs(line.Beats) do
			local def, i = SpriteSet.CineFrame(set, "Ult_VOLT", DuelConfig.UltCine.Cut + at + 0.001)
			same = same or def ~= set.Anims.ult_loop or got[k - 1] == i
			got[k] = i
		end
		check(not same and #got == 7, "VOLT's ultimate: a different blow on every beat (" .. table.concat(got, " ") .. ")")
		check(#set.Anims.idleA.Frames == 6, "VOLT's new idle not uploaded: the old one, never a hole")
		DuelConfig.Art.V2[2].New = { 561, 562, 563, 564 }
		SpriteSet.Reset()
		set = SpriteSet.For(2)
		check(#set.Anims.idleA.Frames == 24 and set.Anims.idleA.Loop and set.Sheets[set.Anims.idleA.Frames[1][1]] == "rbxassetid://564", "uploaded: VOLT's new idle (24 frames), alone on its sheet")
		DuelConfig.Art.V2[2] = nil
		SpriteSet.Reset()
	end
	do -- NYX: all 31 animations, and every older pose again in full colour
		local key = SpriteSet.Sheet2.Fighters[8]
		local ids = table.create(key.NewSheets, 0)
		DuelConfig.Art.V2[8] = { Sheets = REAL_V2[8].Sheets, New = ids }
		SpriteSet.Reset()
		check(not SpriteSet.For(8).New and not SpriteSet.For(8).Anims.run, "NYX's new sheets not uploaded: they keep what they had")
		for i in ipairs(ids) do
			ids[i] = 570 + i
		end
		SpriteSet.Reset()
		local set, bad = SpriteSet.For(8), {}
		for name, n in pairs({ run = 8, run_stop = 2, turn = 2, apex = 2, crouch_down = 2, crouch_block = 2, hurt_low = 3, knockback = 4, hurt_air = 4, grabbed = 3, thrown = 5, getup = 4, heavy = 8, Launch = 7,
			crouch_light = 5, sweep = 7, Air = 5, Spike = 6, dash_attack = 6, grab_start = 4, idleA = 12, walkA = 8, walkbackA = 8, J1 = 4, J2 = 6, J3 = 7, block_hit = 2, dodge_back = 4, hurt_heavy = 3, victory = 6, defeat = 4,
			grab_miss = 4, grab_connect = 3, grab_throw = 8, special1 = 8, special2 = 8, ult_start = 6, ult_loop = 8, ult_end = 6, intro = 8, taunt = 6, timeover = 4 }) do
			local def = set.Anims[name]
			if not (def and #def.Frames == n and def.Frames[1][1] >= key.New) then
				table.insert(bad, name)
			end
		end
		check(set.New and #bad == 0 and set.Anims.J1.Impact == 2 and set.Anims.crouch_light.Impact == 3 and set.Anims.Spike.Impact == 4, "uploaded: NYX's own drawings, the old poses in full colour " .. table.concat(bad, ", "))
		local MoveS, wrong = env.require(RS.Duels.Moves), {}
		for move, want in pairs({ Q_NYX = { "special1", 4 }, E_NYX = { "special2", 4 }, Ult_NYX = { "ult_loop", 2 } }) do
			local steps = MoveS.Get(move).Steps
			local def, i = SpriteSet.MoveFrame(set, move, (steps and steps[1] and steps[1].At or MoveS.Get(move).Startup) + 0.03)
			if def ~= set.Anims[want[1]] or i ~= want[2] then
				table.insert(wrong, move .. " shows " .. tostring(i))
			end
		end
		check(#wrong == 0, "NYX: abilities and ultimate land on their strike poses " .. table.concat(wrong, ", "))
		local got, same = {}, false
		for k, at in ipairs(MoveS.Cine("Ult_NYX").Beats) do
			local def, i = SpriteSet.CineFrame(set, "Ult_NYX", DuelConfig.UltCine.Cut + at + 0.001)
			same = same or def ~= set.Anims.ult_loop or got[k - 1] == i
			got[k] = i
		end
		check(not same and #got == 7, "NYX's ultimate: a different blow on every beat (" .. table.concat(got, " ") .. ")")
		local lo, hi = 999, 0 -- he stands planted: no rocking from side to side
		for _, cell in ipairs(set.Anims.idleA.Frames) do
			local box = key.Hurt[cell[1]][cell[2]]
			lo, hi = math.min(lo, box[1]), math.max(hi, box[1])
		end
		check(hi - lo == 0, "NYX's idle does not sway")
		ids[5] = 0
		SpriteSet.Reset()
		check(not SpriteSet.For(8).Anims.intro and SpriteSet.For(8).Anims.idleA == set.Anims.idleA and SpriteSet.For(8).Anims.timeover == set.Anims.timeover, "his drawn entrance not uploaded: only what is on that sheet is missing")
		check(set.Anims.downed and set.Anims.downed.Frames[1][1] >= key.New, "NYX beaten: the downed pose, from the new drawings")
		DuelConfig.Art.V2[8] = nil
		SpriteSet.Reset()
	end
	do -- KODI's 31 strips, everything there is: on her own new sheets, stand-ins until its id is set
		DuelConfig.Art.V2[1] = { Sheets = REAL_V2[1].Sheets, New = { 0, 0, 0 } }
		SpriteSet.Reset()
		local set, key = SpriteSet.For(1), SpriteSet.Sheet2.Fighters[1]
		check(set.V == 2 and not set.New and not set.Anims.run, "KODI's new sheet not uploaded: she keeps what she had")
		DuelConfig.Art.V2[1].New = { 556, 557, 558 }
		SpriteSet.Reset()
		set = SpriteSet.For(1)
		local want, bad = { run = 8, run_stop = 2, turn = 2, apex = 2, crouch_down = 2, crouch_block = 2, hurt_low = 3, knockback = 4, hurt_air = 4, grabbed = 3, thrown = 5, getup = 4,
			heavy = 8, Launch = 7, crouch_light = 5, sweep = 7, Air = 5, Spike = 6, dash_attack = 6, grab_start = 4, grab_miss = 4, grab_connect = 3, grab_throw = 8,
			special1 = 8, special2 = 8, ult_start = 6, ult_loop = 8, ult_end = 6, intro = 8, taunt = 6, timeover = 4 }, {}
		for name, n in pairs(want) do
			if not (set.Anims[name] and #set.Anims[name].Frames == n) then
				table.insert(bad, name)
			end
		end
		check(set.New and #bad == 0 and set.Sheets[key.New] == "rbxassetid://556" and set.Sheets[key.New + 2] == "rbxassetid://558", "uploaded: all 31 are KODI's own drawings " .. table.concat(bad, ", "))
		check(set.Anims.idleA == key.Anims.idleA, "her new idle's sheet not uploaded: the old idle, never a hole")
		DuelConfig.Art.V2[1].New = { 556, 557, 558, 559 }
		SpriteSet.Reset()
		set = SpriteSet.For(1)
		local idle, alone = set.Anims.idleA, true
		for _, cell in ipairs(idle.Frames) do
			alone = alone and cell[1] == key.New + 3
		end
		check(idle.Loop and #idle.Frames == 24 and alone and set.Sheets[key.New + 3] == "rbxassetid://559", "uploaded: KODI's new idle (24 frames), alone on its sheet")
		-- each claw of MAUL RUSH, the roar and each blow of the ultimate shows its own strike as it lands
		local MoveS = env.require(RS.Duels.Moves)
		local wrong = {}
		for move, poses in pairs({ Q_KODI = { 2, 4, 6 }, E_KODI = { 4 } }) do
			for k, step in ipairs(MoveS.Get(move).Steps) do
				local def, i = SpriteSet.MoveFrame(set, move, step.At + 0.01)
				if def ~= set.Anims[move == "Q_KODI" and "special1" or "special2"] or i ~= poses[k] then
					table.insert(wrong, move .. " " .. k .. " shows " .. tostring(i))
				end
			end
		end
		check(#wrong == 0, "KODI: every hit of the abilities lands on its strike pose " .. table.concat(wrong, ", "))
		local fl, same = set.Anims.ult_loop.Flurry, false
		for k = 2, #(fl or {}) do
			same = same or fl[k] == fl[k - 1]
		end
		check(fl and #fl == #DuelConfig.UltCine.Fighters.KODI.Beats and not same, "KODI's ultimate: a different cut on each of the six beats")
		DuelConfig.Art.V2[1] = nil
		SpriteSet.Reset()
	end
	check(SpriteSet.For(3).V == 1, "new art without uploaded sheets keeps the old art")
	DuelConfig.Art.V2[3] = { Sheets = { 111, 0 } }
	SpriteSet.Reset()
	check(SpriteSet.For(3).V == 1, "...even with only some sheets uploaded")
	DuelConfig.Art.V2[3] = { Sheets = { 111, 222 } }
	SpriteSet.Reset()
	local v2, v1 = SpriteSet.For(3), SpriteSet.For(2)
	check(v2.V == 2 and v1.V == 1 and v2.FrameW == 128 and math.abs(v2.Pixel - DuelConfig.Pixel / 2) < 1e-9, "uploaded: that fighter is on the new art, the others stay on the old (side by side)")
	check(math.abs(v2.FrameH * 0.875 * v2.Pixel - 62 * DuelConfig.Pixel) < 0.6, "a 112 px v2 body is about as tall in studs as the old one")
	local d, n = SpriteSet.Def(v1, "hurt_air")
	check(n == "knockback" and d == v1.Anims.knockback, "fallbacks: an old fighter asked for hurt_air shows knockback")
	d, n = SpriteSet.Def(v2, "idle_lowhp")
	check(n == "idleA", "fallbacks: a missing second-wave animation shows the must-have one")
	local walk = v2.Anims.walkA
	check(SpriteSet.Index(walk, 0.05) == 1 and SpriteSet.Index(walk, 0.25) == 3 and SpriteSet.Index(walk, 0.45) == 1, "per-frame durations; loops wrap")
	check(SpriteSet.Index(v2.Anims.land, 9) == 4, "one-shots hold their last frame")
	do -- a held pose rocks through its last frames instead of freezing
		local seq = {}
		for k = 0, 5 do
			seq[#seq + 1] = SpriteSet.Settle(6, k * SpriteSet.SettleStep + 0.01)
		end
		check(table.concat(seq, ",") == "6,5,4,5,6,5", "held victory rocks 6,5,4,5,6: " .. table.concat(seq, ","))
		check(SpriteSet.Settle(1, 3) == 1 and SpriteSet.Settle(2, SpriteSet.SettleStep + 0.01) == 1, "short poses settle safely")
		local _, _, _, _, i = SpriteSet.Pose(v2, "victory", 50, false, true)
		local n = #v2.Anims.victory.Frames
		check(i >= n - 2 and i <= n, "Pose(settle) stays in the last frames")
	end
	local ev = SpriteSet.Events(walk, 0.15, 0.65)
	check(#ev == 3 and ev[1] == "step", "frame events fire once per frame passed (" .. #ev .. ")")
	local mv = DuelConfig.Moves.J1
	local _, a = SpriteSet.MoveFrame(v2, "J1", mv.Startup * 0.5)
	local _, b = SpriteSet.MoveFrame(v2, "J1", mv.Startup + mv.Active * 0.5)
	local _, c = SpriteSet.MoveFrame(v2, "J1", mv.Startup + mv.Active + mv.Recovery * 0.99)
	check(a < 3 and b == 3 and c == 4, "a move's own animation puts its impact frame on the move's Active time (" .. a .. b .. c .. ")")
	local sp = env.require(RS.Duels.Moves).Special(3, 2)
	local d2 = SpriteSet.MoveFrame(v2, sp, 0.01)
	check(d2 == v2.Anims.special2, "a special plays special1 / special2 by its slot")
	local img, off, size = SpriteSet.Rect(v2, v2.Anims.J1, 1, false)
	local _, offL, sizeL = SpriteSet.Rect(v2, v2.Anims.J1, 1, true)
	check(size.X == 128 and sizeL.X == -128 and offL.X == off.X + 128 and img == "rbxassetid://111", "facing left flips with a negative ImageRectSize.X (no mirrored copies)")
	local lastFrame = v2.Anims[SpriteSet.MustHave[#SpriteSet.MustHave]].Frames[4]
	local img2 = SpriteSet.Rect(v2, { Frames = { lastFrame } }, 1, false)
	check(img2 == "rbxassetid://222", "frames past 64 come from the second sheet")
	check(#SpriteSet.Missing(3) == 0 and #SpriteSet.Missing(99) == #SpriteSet.MustHave, "the must-have checklist")
	-- in a match: drawn at half-arena-pixel size on an even camera scale, whole screen pixels
	send(p1, "Train", 3)
	E.__STEP(0.6)
	local r = p1.Character.HumanoidRootPart
	for _, vp in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1599, 764 }, { 844, 390 } }) do
		E.__VIEWPORT(vp[1], vp[2])
		E.__STEP(0.15)
		local sc = CameraRig.Scale()
		local x, y, sw = spriteRect(r)
		check(sc % 2 == 0 and math.abs(sw - 128 * sc / 2) < 1e-3 and whole(x) and whole(y), vp[1] .. "x" .. vp[2] .. ": new-art pixels are exactly " .. (sc / 2) .. " screen pixel(s), on whole pixels")
	end
	local label = r.Sprite.Frame
	check(label.Image == "rbxassetid://111" and math.abs(label.ImageRectSize.X) == 128, "the sprite shows the new sheet")
	send(p1, "Leave")
	E.__STEP(0.3)
	DuelConfig.Art.V2[3] = nil
	SpriteSet.Sheet2.Fighters[3] = realThree
	SpriteSet.Reset()
	-- the REAL new art in this build: every fighter with sheets in DuelSheet2 and uploaded ids switches over
	DuelConfig.Art.V2 = REAL_V2
	SpriteSet.Reset()
	for n, f in pairs(SpriteSet.Sheet2.Fighters) do
		local ids = REAL_V2[n] and REAL_V2[n].Sheets or {}
		local packed = f.Extra and f.Extra or f.Sheets
		check(#ids == packed, DuelConfig.Roster[n].Name .. ": " .. packed .. " new-art sheet(s) packed, " .. #ids .. " id(s) in DuelConfig.Art.V2")
		local waiting = table.find(ids, 0) ~= nil and table.find(ids, 0) <= f.Sheets
		if f.Extra then
			-- the ultimate-only sheet: until it is uploaded those frames show stand-in poses from sheet 1
			local set = SpriteSet.For(n)
			check(set.V == 2 and (ids[f.Extra] > 0) == (set.Extra == true), DuelConfig.Roster[n].Name .. ": the ultimate's own frames wait for their sheet (stand-in poses meanwhile)")
			for _, it in ipairs(env.require(RS.Duels.Cosmetics).Items) do
				if it.Kind == "Skin" and it.Fighter == n and (tonumber(it.Sheets[1]) or 0) > 0 then
					local ss = SpriteSet.For(n, it.Id)
					check(ss.Sheets[1]:find(tostring(it.Sheets[1]), 1, true) ~= nil and ss.Extra == ((it.UltSheet or 0) > 0), it.Id .. ": the skin's colours in the ultimate too (its own ultimate sheet, else stand-ins from its own sheet)")
				end
			end
		end
		if waiting then
			-- a re-packed sheet waiting for its upload: the fighter keeps the old art until the new id is in
			check(SpriteSet.For(n).V ~= 2, DuelConfig.Roster[n].Name .. " waits for a sheet upload (id 0) and keeps the old art meanwhile")
		else
			check(SpriteSet.For(n).V == 2 and #SpriteSet.Missing(n) == 0, DuelConfig.Roster[n].Name .. " is on the new art, nothing missing")
			local e = SpriteSet.Sheet2.Fighters[n]
			local want = DuelConfig.Pixel / (SpriteSet.Sheet2.Ratio or 2) * (e.Scale or 1)
			check(e.Scale ~= nil and math.abs(SpriteSet.For(n).Pixel - want) < 1e-9, DuelConfig.Roster[n].Name .. " is drawn at its packed size (x" .. tostring(e.Scale) .. ", as tall as the old art)")
		end
	end
	-- the menus use the same sharp frames: a menu picture of a v2 fighter shows its v2 sheet, cut at the soles
	do
		local FA = env.require(cfolder.FighterArt)
		local holder = E.Instance.new("Frame")
		holder.Size = E.UDim2.fromOffset(300, 300)
		holder.Parent = p1.PlayerGui
		local rec = FA.Sprite(holder, 2, { Size = E.UDim2.fromScale(1, 1) })
		local set = SpriteSet.For(2)
		check(set.V == 2 and rec.Label.Image == set.Sheets[set.Anims.idleA.Frames[1][1]] and rec.Label.ImageRectSize.Y == SpriteSet.Rows(set), "menu art uses the sharp v2 frames (cut just under the soles)")
		local face = FA.Sprite(holder, 2, { Size = E.UDim2.fromScale(0.14, 0.14) }, "face")
		local fs = face.Label.ImageRectSize
		check(fs.X % 4 == 0 and face.Label.AbsoluteSize.X == fs.X * 0.5, "a v2 face in a small tile draws at exactly half size (even, crisp)")
		do -- ROSTER TILES: one framing for every fighter (head and a bit of the shoulders) at every screen size
			local wasV = gui.Select.Visible
			gui.Select.Visible = true
			local same, worst = true, ""
			for _, vpw in ipairs({ { 1920, 1080 }, { 1366, 768 }, { 1600, 624 }, { 844, 390 } }) do
				E.__VIEWPORT(vpw[1], vpw[2])
				E.__STEP(0.05)
				for ti = 1, #DuelConfig.Roster do
					local st = SpriteSet.For(ti)
					if st.V == 2 then
						local fx = ss.Grid["Tile" .. ti].FaceBox.Face
						local win = math.min(math.abs(fx.ImageRectSize.X), fx.ImageRectSize.Y)
						local want = st.Head.Size * FA.FaceFrame
						if math.abs(win - want) > 2 or fx.ImageTransparency ~= 0 then
							same, worst = false, vpw[1] .. " " .. DuelConfig.Roster[ti].Name .. " window " .. win .. " want " .. want
						end
					end
				end
			end
			check(same, "roster tiles: every fighter framed the same, head and shoulders, at every screen size " .. worst)
			E.__VIEWPORT(1920, 1080)
			E.__STEP(0.05)
			gui.Select.Visible = wasV
		end
		FA.Play(rec, "victory")
		local _, vn = SpriteSet.Def(set, "victory")
		check(rec.Anim == "victory" and vn == "victory", "menu art can play the victory pose")
		holder:Destroy()
	end
	DuelConfig.Art.V2 = {}
	SpriteSet.Reset()
	E.__VIEWPORT(1920, 1080)
	E.__STEP(0.2)
	errors("sprite format v2")
end

-- SCREEN SHAKE setting (master plan 2.2: shake respects reduced motion)
do
	local KitC = env.require(cfolder.UIKit)
	local SettingsM = env.require(sfolder.Settings)
	check(SettingsM.Clean({ ReduceMotion = true }).ReduceMotion == true and SettingsM.Clean({ ReduceMotion = "yes" }).ReduceMotion == nil, "the setting is saved only as a true / false")
	check(SettingsM.Clean({ StillMenus = true }).StillMenus == true, "MENU MOTION is saved as a true / false")
	do
		local f = SettingsM.Clean({ Favs = { 4, 4, 999, "x", 2.5, 3 } }).Favs
		check(f and #f == 2 and f[1] == 4 and f[2] == 3, "favourites: real roster numbers only, each once")
	end
	local SS = env.require(cfolder.SettingsScreen)
	SS.Apply({ ReduceMotion = true })
	check(KitC.ReduceMotion == true and SS.Snapshot().ReduceMotion == true, "SCREEN SHAKE OFF applies and is saved")
	local FxC = env.require(cfolder.Fx)
	FxC.Shake(2, 0.5)
	local off = FxC.Step(os.clock(), 1 / 60, {})
	check(off.Magnitude == 0, "no shake when it is off")
	SS.Apply({ ReduceMotion = false })
	errors("shake setting")
end

-- DATA SAFETY (master plan phase 1.2): session-locked saves, a failed load never overwrites, old profiles migrate
do
	local ProfileM = env.require(sfolder.Profile)
	local SafeStoreM = env.require(sfolder.SafeStore)
	SafeStoreM.Config.Backoff = 0.2
	SafeStoreM.Config.LockWait = 0.5
	local store = E.__shared.STORES["DuelProfile_v1"]
	local item = DuelConfig.Shop.Items[1]
	local G = DuelConfig.Progression.Login[1] -- every join on a new day gives the next login gift
	G += DuelConfig.Achievements[1].Coins -- 4 old wins earn FIRST LIGHT (and its coins) on the first join
	local function v1(coins)
		return { Coins = coins, Wins = 4, Losses = 2, Owned = { [item.Id] = true }, Equipped = { [item.Kind] = item.Id }, TutorialDone = true }
	end
	-- an old (v1) profile loads with nothing lost, saves as v2 and gives its lock back on leave
	store.data["u701"] = v1(321)
	local pa = addPlayer("Old", 701)
	E.__STEP(0.5)
	local d = ProfileM.Get(pa)
	check(ProfileM.Loaded(pa) and d.Coins == 321 + G and d.Wins == 4 and d.Losses == 2 and d.Owned[item.Id] and d.Equipped[item.Kind] == item.Id and d.TutorialDone, "an old profile loads with every field")
	check(type(store.data["u701"]._Lock) == "table", "a loaded profile is session-locked")
	Players.PlayerRemoving:Fire(pa)
	E.__STEP(0.3)
	check(store.data["u701"].SchemaVersion == ProfileM.Version and store.data["u701"].Coins == 321 + G and type(store.data["u701"].Receipts) == "table" and type(store.data["u701"].Prog) == "table" and store.data["u701"].Prog.Xp == 0 and store.data["u701"]._Lock == nil, "on leave: saved as the current schema (" .. ProfileM.Version .. "), lock released")
	-- a failed load: the player plays on a blank profile that is never saved; purchases are off
	store.data["u702"] = v1(999)
	store.Fail = 1000
	local pb = addPlayer("Unlucky", 702)
	E.__STEP(5)
	store.Fail = 0
	check(not ProfileM.Loaded(pb) and pb:GetAttribute("DataLoaded") == false, "a failed load is flagged (DATA NOT LOADED)")
	ProfileM.Grant(pb, 5000, "test")
	check(not ProfileM.Buy(pb, DuelConfig.Shop.Items[2].Id), "purchases are off while the data is not loaded")
	Players.PlayerRemoving:Fire(pb)
	E.__STEP(0.3)
	check(store.data["u702"].Coins == 999 and store.data["u702"].SchemaVersion == nil, "the real save is untouched after a failed load")
	-- another live server holds the record: we wait, then give up without writing; a stale lock is taken over
	store.data["u703"] = v1(50)
	store.data["u703"]._Lock = { Job = "other-server", At = 1700000000 + 999999 }
	local pc = addPlayer("Busy", 703)
	E.__STEP(6)
	check(not ProfileM.Loaded(pc) and store.data["u703"]._Lock.Job == "other-server", "a record locked by a live server is left alone")
	Players.PlayerRemoving:Fire(pc)
	E.__STEP(0.3)
	store.data["u704"] = v1(60)
	store.data["u704"]._Lock = { Job = "dead-server", At = 1700000000 - 10000 }
	local pd = addPlayer("Rescued", 704)
	E.__STEP(0.5)
	check(ProfileM.Loaded(pd) and ProfileM.Get(pd).Coins == 60 + G, "a stale lock (crashed server) is taken over")
	-- grants are logged; shutdown saves everyone
	ProfileM.Grant(pd, 40, "test:grant")
	local log = ProfileM.Get(pd).Log
	check(log[#log].R == "test:grant" and log[#log].N == 40, "every grant is logged with its reason")
	for _, fn in ipairs(E.__shared.CLOSE) do
		E.task.spawn(fn)
	end
	E.__STEP(1)
	check(store.data["u704"].Coins == 100 + G and store.data["u704"]._Lock == nil, "server shutdown saves and releases every profile")
	-- WHAT A MATCH PAYS (RewardConfig): every bonus is its own line, and the lines add up to what is paid
	local RC, Rw = env.require(RS.Duels.RewardConfig), env.require(sfolder.Rewards)
	local function sum(r)
		local c, x = 0, 0
		for _, l in ipairs(r.Lines) do
			c += l.Coins
			x += l.Xp
		end
		return c == r.Coins and x == r.Xp
	end
	local function has(r, id)
		for _, l in ipairs(r.Lines) do
			if l.Id == id then
				return l
			end
		end
	end
	local r = RC.Lines({ Mode = "Ranked1", Won = true, Seconds = 90, Streak = 4, FirstWin = true, Perfects = 2, Comeback = true, Same = 1, Today = 0 })
	check(r.Coins == 80 + 24 + 40 + 25 + 150 and r.Xp == 150 and sum(r) and #r.Lines == 5, "a ranked win: base, streak +30%, two perfect rounds, comeback, first win (" .. r.Coins .. ")")
	r = RC.Lines({ Mode = "Casual1", Won = true, Seconds = 90, Streak = 30 })
	check(r.Coins == 75 and r.Xp == 100, "the streak bonus stops at +50%")
	r = RC.Lines({ Mode = "Casual2", Won = false, Seconds = 90 })
	check(r.Coins == 15 and r.Xp == 40, "a casual loss pays 15 / 40")
	r = RC.Lines({ Mode = "Casual1", Won = true, Seconds = 12, Forfeit = true, FirstWin = true })
	check(r.Coins == 0 and r.Xp == 0 and has(r, "Short"), "over in seconds because someone left: nothing, and it says so")
	r = RC.Lines({ Mode = "Casual1", Won = true, Seconds = 60, Forfeit = true })
	check(r.Coins == 50, "someone left a real match: the winner is paid in full")
	r = RC.Lines({ Mode = "Casual1", Won = true, Seconds = 90, Same = 7 })
	check(r.Coins == 25 and r.Xp == 50 and sum(r) and has(r, "Same"), "the seventh match in a row against one opponent pays half")
	r = RC.Lines({ Mode = "Ranked1", Won = true, Seconds = 90, Today = RC.DailyCap - 20 })
	check(r.Coins == 20 + 15 and has(r, "Cap") and sum(r) and r.Xp == 150, "past the daily limit: a quarter of the coins, all of the XP, and it says why")
	r = RC.Lines({ Mode = "Arcade", Won = true, Seconds = 90, Clear = true, FirstClear = true, Vip = true })
	check(r.Coins == 830 * 1.5 and sum(r), "arcade: stage, clear, first clear; VIP half more")
	check(#RC.Lines({ Mode = "party", Won = true }).Lines == 0, "a mode that is not in the table pays nothing")
	local paid = {}
	for i = 1, 8 do
		local before = ProfileM.Get(pd).Coins
		local res = Rw.Match(pd, { Mode = "Casual1", Won = false, Seconds = 90, Opponent = "9999", Online = true })
		paid[i] = res.Coins
	end
	check(paid[1] == 15 and paid[5] == 15 and paid[6] < 15 and paid[8] < paid[6] and paid[8] > 0, "the same opponent again and again pays less (" .. table.concat(paid, ",") .. ")")
	check(Rw.Match(pd, { Mode = "Casual1", Won = false, Seconds = 90, Opponent = "8888", Online = true }).Coins == 15, "a new opponent: full pay again")
	local w1 = Rw.Match(pd, { Mode = "Casual1", Won = true, Seconds = 90, Opponent = "8888", Online = true })
	local w2 = Rw.Match(pd, { Mode = "Casual1", Won = true, Seconds = 90, Opponent = "8888", Online = true })
	check(has(w1, "FirstWin") and not has(w2, "FirstWin") and has(w2, "Streak"), "the first win of the day once; then a streak")
	Rw.Now = function()
		return os.time() + 86400
	end
	check(has(Rw.Match(pd, { Mode = "Casual1", Won = true, Seconds = 90 }), "FirstWin"), "and again tomorrow")
	Rw.Now = os.time
	Players.PlayerRemoving:Fire(pd)
	E.__STEP(0.3)
	errors("data safety")
end

-- STAGES (master plan phases 4 and 5): maps are data, each match carries its map, the client draws it,
-- and VS CPU / TRAINING go through a stage pick
do
	local MapsS = env.require(RS.Duels.Maps)
	local AVk = env.require(cfolder.ArenaView)
	local list = MapsS.List()
	check(#list == 8 and list[1].Id == "LanternShrine" and list[8].Id == "ShatteredRealm", "eight fight stages, the Moonlit Shrine first, the Shattered Realm last (" .. #list .. ")")
	check(#MapsS.List({ Training = true }) == 9 and MapsS.Get("PracticeHall").Training, "the practice hall is listed only for training")
	local ids, everyHome = {}, true
	for _, m in ipairs(MapsS.List({ Training = true })) do
		local ok = type(m.Name) == "string" and m.Art and #m.Art.Sky == 4 and #m.Palette.Sky >= 2 and #m.Palette.Floor == 3
			and m.Duel.HalfWidth == DuelConfig.Arena.HalfWidth and m.Duel.FloorY == DuelConfig.Arena.FloorY
			and m.Duel.Spawns[1] == DuelConfig.Arena.Spawns[1] and m.Duel.Spawns[2] == DuelConfig.Arena.Spawns[2]
		check(ok, m.Id .. ": complete data, and the fight geometry every stage shares")
		check(type(m.Art.Atlas) == "number" and m.Art.Atlas >= 0 and m.Art.Atlas % 1 == 0, m.Id .. ": its atlas is an uploaded image id, or 0 until uploaded")
		check(not ids[m.Name], m.Id .. ": its own name")
		ids[m.Name] = true
		for _, e in ipairs(m.Effects) do
			check(AVk.EffectKinds[e.Kind] == true, m.Id .. ": effect " .. tostring(e.Kind) .. " is one the view knows")
		end
		for _, e in ipairs(m.Before and m.Before.Effects or {}) do
			check(AVk.EffectKinds[e.Kind] == true, m.Id .. ": its previous art's effect " .. tostring(e.Kind) .. " is one the view knows")
		end
	end
	for _, f in ipairs(DuelConfig.Roster) do
		everyHome = everyHome and MapsS.Valid(MapsS.HomeOf(f.Name))
	end
	check(everyHome and MapsS.HomeOf("BRAKKA") == "GreatForge", "every fighter has a home stage")
	check(MapsS.Get("Nope").Id == MapsS.Default and not MapsS.Valid(5), "an unknown id falls back to the default")

	-- the server: VS CPU on the stage you picked; a bad id or the practice hall gets a fight stage instead
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "NeonRooftops")
	check(mfolder(p1):GetAttribute("MapId") == "NeonRooftops", "VS CPU starts on the picked stage")
	E.__STEP(0.6)
	E.__STEP(0.3)
	local cview = E.workspace:FindFirstChild("ArenaView")
	check(cview and cview:GetAttribute("MapId") == "NeonRooftops", "the client redraws the arena for its match's stage")
	do -- a stage with no atlas yet is drawn from its stand-in shapes
		local AV0 = env.require(cfolder.ArenaView)
		local art = MapsS.Get("NeonRooftops").Art
		local saved = art.Atlas
		art.Atlas = 0
		AV0.Build("NeonRooftops")
		local v0 = E.workspace:FindFirstChild("ArenaView")
		check(v0 and v0.Middle.Canvas:FindFirstChild("Frame") ~= nil, "a stage with no atlas yet is drawn from its palette")
		art.Atlas = saved
		AV0.Build("NeonRooftops")
	end
	do -- every stage with its atlas in place: the pinned effects (banners, train, signs, lava...) build and move
		local AV = env.require(cfolder.ArenaView)
		local allOk, foreOk, maxStage = true, true, 0
		for _, m in ipairs(MapsS.List({ Training = true })) do
			local saved = m.Art.Atlas
			if saved == 0 then
				m.Art.Atlas = 1
			end
			local ok, err = pcall(AV.Build, m.Id)
			local v = E.workspace:FindFirstChild("ArenaView")
			check(v and v:GetAttribute("MapId") == m.Id, m.Id .. ": the arena draws it")
			local n = 0
			for _, d in ipairs(v and v.Middle.Canvas:GetDescendants() or {}) do
				n += d:IsA("Frame") and 1 or 0
			end
			if not ok or (m.Id ~= "LanternShrine" and n < 3) then
				allOk = false
				print("stage effects:", m.Id, err, n)
			end
			local total = v and #v:GetDescendants() or 0
			maxStage = math.max(maxStage, total)
			if total > 700 then
				allOk = false
				print("stage over its instance budget:", m.Id, total)
			end
			-- the foreground: in front of the fighters, tiled across the stage, its top edge under the feet row on screen
			local fore = v and v:FindFirstChild("Fore")
			if m.Art.Painted then
				-- a painted stage: the front of the platform is in its floor strip; no separate foreground
				if fore then
					foreOk = false
					print("painted stage with a foreground:", m.Id)
				end
			elseif not fore then
				foreOk = false
				print("no foreground:", m.Id)
			else
				local cv = CameraRig.View()
				local kf = (cv.Distance - fore.Position.Z) / cv.Distance
				local topOnScreen = cv.CenterY + (fore.Position.Y + fore.Size.Y / 2 - cv.CenterY) / kf
				local tiles = 0
				for _, d in ipairs(fore.Canvas:GetChildren()) do
					tiles += d:IsA("ImageLabel") and 1 or 0
				end
				if fore.Position.Z <= 0 or topOnScreen > DuelConfig.Arena.FloorY - 4 * DuelConfig.Pixel or tiles < 2 then
					foreOk = false
					print("foreground:", m.Id, fore.Position.Z, topOnScreen, tiles)
				end
			end
			E.__STEP(0.3) -- the effects run a few frames
			m.Art.Atlas = saved
		end
		AV.Build("NeonRooftops")
		check(allOk, "every stage builds with its art and its animated effects")
		check(maxStage > 0, "performance: the busiest stage is " .. maxStage .. " instances (budget 700)")
		check(foreOk, "every stage has a foreground layer in front of the fighters that never covers their feet")
		do -- PAINTED stages: before the upload, the previous art; after, the painting with the effects canvas over it
			local shrine, temple = MapsS.Get("LanternShrine"), MapsS.Get("SunkenTemple")
			local upShrine, upTemple = shrine.Art.Atlas, temple.Art.Atlas
			local upThumb = shrine.Preview.Thumb
			shrine.Art.Atlas, temple.Art.Atlas, shrine.Preview.Thumb = 0, 0, 0 -- as they were before their upload
			check(shrine.Art.Painted and MapsS.Layout(shrine) == shrine.Before.Art and MapsS.ThumbOf(shrine) == shrine.Before.Thumb, "a painted stage waiting for its upload keeps its previous art and thumbnail")
			check(MapsS.Layout(MapsS.Get("SunkenTemple")) == MapsS.StandIn and #MapsS.EffectsOf(MapsS.Get("SunkenTemple")) == 0, "a new painted stage waits with its stand-in scenery and no pinned effects")
			AV.Build("LanternShrine")
			local v0 = E.workspace:FindFirstChild("ArenaView")
			local img = v0.Sky.Canvas:FindFirstChildOfClass("ImageLabel")
			check(img and img.Image == "rbxassetid://" .. shrine.Before.Art.Atlas, "before the upload: the shrine's old uploaded art")
			temple.Art.Atlas, shrine.Preview.Thumb = upTemple, upThumb
			check(MapsS.ThumbOf(shrine) == upThumb, "uploaded: the painting's own thumbnail")
			local saved = upShrine
			shrine.Art.Atlas = 4242
			AV.Build("LanternShrine")
			local v1 = E.workspace:FindFirstChild("ArenaView")
			img = v1.Sky.Canvas:FindFirstChildOfClass("ImageLabel")
			check(img and img.Image == "rbxassetid://4242" and img.ImageRectSize.X == shrine.Art.Sky[3] and img.ImageRectSize.Y == shrine.Art.Sky[4], "uploaded: the whole painting on the sky layer")
			check(math.abs(v1.Middle.Position.X - v1.Sky.Position.X) < 0.5 and v1.Middle.Position.Z > v1.Sky.Position.Z and v1.Middle.Position.Z < v1.Sky.Position.Z + 0.2
				and v1.Middle.Canvas:FindFirstChildOfClass("ImageLabel") == nil, "the effects canvas sits just in front of the painting, lined up with it")
			check(v1.Platform.Canvas:FindFirstChildOfClass("ImageLabel").ImageRectOffset.Y == shrine.Art.Floor[2], "the walk surface strip is cut from the painting")
			check(CameraRig.StageWidth == shrine.Art.Sky[3], "the camera pans across the painting's width")
			shrine.Art.Atlas = saved
			AV.Build("NeonRooftops")
		end
		do -- with no atlas there is no foreground (the strip lives in the atlas)
			local art = MapsS.Get("PracticeHall").Art
			local saved = art.Atlas
			art.Atlas = 0
			AV.Build("PracticeHall")
			check(E.workspace:FindFirstChild("ArenaView"):FindFirstChild("Fore") == nil, "no atlas: no foreground layer")
			art.Atlas = saved
		end
		errors("stage effects")
	end
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "PracticeHall")
	local got = mfolder(p1):GetAttribute("MapId")
	check(MapsS.Valid(got) and not MapsS.Get(got).Training, "VS CPU cannot be sent to the practice hall (got " .. tostring(got) .. ")")
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, { "bad" })
	check(MapsS.Valid(mfolder(p1):GetAttribute("MapId")), "a bad map argument: a valid stage anyway")
	E.__STEP(0.6)
	send(p1, "VsCpu", 2, "Easy", 5, "Random")
	check(MapsS.Valid(mfolder(p1):GetAttribute("MapId")) and not MapsS.Get(mfolder(p1):GetAttribute("MapId")).Training, "RANDOM: a fight stage")
	E.__STEP(0.6)
	send(p1, "Train", 2, 5, "Hard")
	check(mfolder(p1):GetAttribute("MapId") == "PracticeHall", "training with no stage: the practice hall")
	E.__STEP(0.6)
	send(p1, "Train", 2, 5, "Hard", "OldWood")
	check(mfolder(p1):GetAttribute("MapId") == "OldWood", "training on a picked stage")
	E.__STEP(0.6)
	send(p1, "Arcade", 1)
	local inst = MM.Of(p1)
	local opp = MM.Cpu(inst):GetAttribute("FighterId")
	check(mfolder(p1):GetAttribute("MapId") == MapsS.HomeOf(DuelConfig.Roster[opp].Name), "arcade: each rival on their home stage")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)

	-- the client: after the opponent pick, the stage pick; confirming starts the match there
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Main")
	E.__STEP(1)
	MenuC.Chosen = 2
	MenuC.Picked(6, "cpuvs")
	E.__STEP(1)
	local ms = MenuC.Screens.MapSelect
	check(MenuC.Current == "MapSelect" and ms.Intent == "cpuvs" and #ms.Entries == 9, "after the opponent: CHOOSE A STAGE (8 stages + RANDOM)")
	check(ms.Entries[#ms.Entries].Id == "Random", "RANDOM is offered")
	local mgui = p1.PlayerGui.DuelMenu.MapSelect.Stage.Box
	check(mgui.Preview.ArtNote.Text:find("ART IN PROGRESS", 1, true) ~= nil or ms.Entries[ms.Cursor].Id == "LanternShrine", "a stage without art says so")
check(mgui.Grid:FindFirstChild("Thumb", true) ~= nil or mgui.Grid:FindFirstChild("AtlasSky", true) ~= nil, "each stage card shows its thumbnail (or its atlas until one is uploaded)")
	ms:OnKey(E.Enum.KeyCode.Right)
	local pickId = ms.Entries[ms.Cursor].Id
	check(mgui.Preview.MapName.Text == MapsS.Get(pickId).Name, "the preview follows the cursor")
	E.__STEP(0.3)
	local AVm = env.require(cfolder.ArenaView)
	check(AVm.MapId() == pickId and mgui.Parent.Show.Visible and ms.Pair.A == 2 and ms.Pair.B == 6, "the stage under the cursor is the real one behind the page, with both fighters on it")
	check(#ms.Pair.Sim.Events == 0 and ms.Pair.Sim.F[1].Act == "idle", "they only stand there")
	ms:SetCursor(#ms.Entries)
	E.__STEP(0.3)
	check(mgui.Parent.Mystery.Visible and AVm.MapId() == pickId and mgui.Preview.Home.Text == "", "RANDOM: a question mark over the dark stage")
	ms:SetCursor(table.find((function()
		local ids = {}
		for i, e in ipairs(ms.Entries) do
			ids[i] = e.Id
		end
		return ids
	end)(), pickId))
	E.__STEP(0.3)
	check(mgui.Preview.Home.Text:find("HOME OF", 1, true) == 1, "whose home the stage is")
	ms:OnKey(E.Enum.KeyCode.Return)
	E.__STEP(1)
	check(mfolder(p1):GetAttribute("MapId") == pickId and MM.Cpu(MM.Of(p1)):GetAttribute("FighterId") == 6 and MenuC.LastMap == pickId, "confirming starts VS CPU on that stage against the picked opponent")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	MenuC.Go("Main")
	E.__STEP(1)
	MenuC.Picked(6, "trainvs")
	E.__STEP(1)
	check(MenuC.Current == "MapSelect" and ms.Entries[1].Id == "PracticeHall" and #ms.Entries == 10, "TRAINING offers the practice hall first")
	local before = AVm.MapId()
	ms:SetCursor(3)
	E.__STEP(0.3)
	ms:OnKey(E.Enum.KeyCode.Backspace)
	E.__STEP(1)
	check(AVm.MapId() == before, "BACK: the menus' own stage again")
	check(MenuC.Current == "Select" and MenuC.Screens.Select.Intent == "trainvs", "BACK returns to the opponent pick")
	MenuC.Go("Main")
	E.__STEP(1)
	errors("stages")
end

-- NO STANCES: the system is gone everywhere (brief v3 Part 3)
do
	check(DuelConfig.Stances == nil and DuelConfig.StanceMod == nil and DuelConfig.StanceOf == nil, "no stance data left")
	check(DuelConfig.Controls.Keys.Stance == nil and DuelConfig.Controls.Pad.Stance == nil and table.find(DuelConfig.Controls.Order, "Stance") == nil, "no stance control left")
	for _, m in ipairs(DuelConfig.Progression.Missions.Pool) do
		check(m.Stat ~= "StanceHits", m.Id .. ": no stance mission")
	end
	local CombatS = env.require(sfolder.Combat)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = 1e9
	send(p1, "Train", 16, 2, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local function at(r, x)
		r.CFrame = E.CFrame.new(ox + x, DuelConfig.RootHeight(), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	send(p1, "Stance")
	check(CombatS.Stance == nil and me:GetAttribute("Stance") == nil, "an old client asking for a stance gets nothing")
	-- ANTI-SPAM: the same move again soon does less (stale); waiting resets it; the crouch sweep
	do
		local MovesS = env.require(RS.Duels.Moves)
		check(MovesS.NextLight(nil, nil, false, true) == "Low" and MovesS.NextLight(nil, nil, true, true) == "Air", "crouch + light is the low sweep on the ground (not in the air)")
		local J1 = DuelConfig.Moves.J1
		local after = J1.Startup + J1.Active + 0.01
		check(MovesS.CanCancel("J1", after, "Low") and not MovesS.CanCancel("J1", 0.02, "Low") and not MovesS.CanCancel("Low", 0.2, "J1"), "a jab chains into the sweep after its impact; the sweep ends the string")
		check(not DuelConfig.Moves.Low.Final and DuelConfig.Moves.Sweep.Final and DuelConfig.Moves.Sweep.Recovery > J1.Recovery * 2, "the low is a quick poke; the sweep knocks down and is slow to recover")
		E.__STEP(3)
		local function launchHit()
			at(rme, -2)
			at(rdu, 0.5)
			E.__STEP(0.05)
			send(p1, "Heavy", 1, "Up")
			E.__STEP(0.3)
			local d = dummy:GetAttribute("LastDamage")
			E.__STEP(1.1)
			return d
		end
		local first = launchHit()
		local second = launchHit()
		check(first == math.floor(DuelConfig.Moves.Launch.Damage * trimOf(me) + 0.5) and second < first, "the same move again soon is stale: less damage (" .. tostring(first) .. " -> " .. tostring(second) .. ")")
		E.__STEP(DuelConfig.Combat.Stale.Memory + 0.5)
		check(launchHit() == first, "after a pause it is fresh again")
		E.__STEP(3)
		at(rme, -2)
		at(rdu, 0.5)
		E.__STEP(0.05)
		send(p1, "Attack", 1, true)
		check(me:GetAttribute("Move") == "Low", "Attack with low = the sweep on the server")
		E.__STEP(0.3)
		check(dummy:GetAttribute("LastDamage") == math.floor(DuelConfig.Moves.Low.Damage * trimOf(me) + 0.5), "the sweep connects for its damage")
		E.__STEP(2)
		send(p1, "Attack", 1, "yes")
		check(me:GetAttribute("Move") ~= "J1" or (me:GetAttribute("Action") or "") ~= "attack", "a low flag that is not true/false is refused")
		E.__STEP(2)
	end
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("no stances")
end

-- DEFENCE (master plan 3.4): guard meter, parry, throw (and its escape), burst, getting up
do
	local CB = DuelConfig.Combat
	local CombatS = env.require(sfolder.Combat)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = 1e9
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function place()
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
	end
	local function calm()
		E.__STEP(1.5)
		place()
		E.__STEP(0.05)
	end
	local InputC = env.require(cfolder.Input)
	local hum = me:FindFirstChildOfClass("Humanoid")
	local floorWas = hum.FloorMaterial
	hum.FloorMaterial = E.Enum.Material.Plastic -- the mock never lands bodies: the client's guard needs the ground
	calm()
	check(me:GetAttribute("Guard") == CB.Guard.Max and dummy:GetAttribute("BurstUsed") == false, "everyone starts with a full guard and a burst")
	-- GUARD: a blocked hit wears it down
	CombatS.Block(dummy, true)
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	local hitCost = DuelConfig.Moves.J1.Damage * CB.Guard.PerDamage
	local g1 = dummy:GetAttribute("Guard") or 0
	check(dummy:GetAttribute("BlockedAt") ~= nil and g1 <= CB.Guard.Max - hitCost + 0.5 and g1 >= CB.Guard.Max - hitCost - CB.Guard.PerSecond * 0.3 - 1, "a blocked hit costs guard (" .. tostring(dummy:GetAttribute("Guard")) .. ")")
	check(dummy:GetAttribute("ParryAt") == nil, "the CPU parries only when it means to")
	-- holding the guard drains it; empty, it breaks
	for _ = 1, 80 do -- (looked at often: the break itself lasts under a second)
		E.__STEP(0.25)
		if dummy:GetAttribute("Action") == "guardbreak" then
			break
		end
	end
	check(dummy:GetAttribute("Action") == "guardbreak" and dummy:GetAttribute("GuardBreakAt") ~= nil and dummy:GetAttribute("Guard") == 0, "a guard held too long breaks")
	check(not CombatS.Block(dummy, true), "no blocking while the guard is broken")
	E.__STEP(CB.Guard.BreakTime + 0.1)
	check((dummy:GetAttribute("Action") or "") == "" and dummy:GetAttribute("Guard") >= CB.Guard.Refill, "back up after " .. CB.Guard.BreakTime .. " s with part of a guard")
	E.__STEP(4)
	check(dummy:GetAttribute("Guard") == CB.Guard.Max, "the guard comes back when not blocking")
	-- PARRY: block just before the hit lands
	calm()
	local hp = me:GetAttribute("Health")
	CombatS.Attack(dummy, -1)
	E.__STEP(1 / 60)
	InputC.Press("Block")
	E.__STEP(0.15)
	check(me:GetAttribute("ParryAt") ~= nil and me:GetAttribute("Health") == hp and dummy:GetAttribute("Action") ~= "hurt", "PERFECT BLOCK: no chip damage, and the attacker is not stunned")
	local hud = p1.PlayerGui:FindFirstChild("DuelHud")
	E.__STEP(0.05)
	local call = hud and hud:FindFirstChild("Call1", true)
	check(call and call.Text == "PARRY!", "the HUD calls the parry (" .. tostring(call and call.Text) .. ")")
	InputC.Release("Block")
	-- an early block is a plain block (chip), not a parry
	calm()
	local parries = me:GetAttribute("ParryAt")
	InputC.Press("Block")
	E.__STEP(0.3)
	CombatS.Attack(dummy, -1)
	E.__STEP(0.2)
	check(me:GetAttribute("ParryAt") == parries and me:GetAttribute("BlockedAt") ~= nil, "a block held early just blocks")
	InputC.Release("Block")
	-- a quick tap that parries nothing: a brief opening
	E.__STEP(0.5)
	InputC.Press("Block")
	E.__STEP(0.05)
	InputC.Release("Block")
	E.__STEP(1 / 30)
	local blocked0, hp0 = me:GetAttribute("BlockedAt"), me:GetAttribute("Health")
	InputC.Press("Block")
	E.__STEP(1 / 30)
	CombatS.Attack(dummy, -1)
	E.__STEP(0.12)
	check(me:GetAttribute("BlockedAt") == blocked0 and me:GetAttribute("Health") < hp0, "a whiffed parry tap: no guard for a moment (the next hit gets through)")
	InputC.Release("Block")
	E.__STEP(0.8)
	InputC.Press("Block")
	E.__STEP(0.3)
	local b1 = me:GetAttribute("BlockedAt")
	CombatS.Attack(dummy, -1)
	E.__STEP(0.15)
	check(me:GetAttribute("BlockedAt") ~= b1, "then the guard works again")
	InputC.Release("Block")
	-- THROW: beats a block
	calm()
	CombatS.Block(dummy, true)
	local dhp = dummy:GetAttribute("Health")
	send(p1, "Throw", 1)
	check(me:GetAttribute("Action") == "throw", "THROW starts")
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") == "thrown" and me:GetAttribute("ThrowAt") ~= nil, "a blocking opponent is grabbed")
	check(CombatS.Untouchable(dummy) and CombatS.Untouchable(me), "nobody else can hit either of them during the grab")
	E.__STEP(CB.Throw.Tech + DuelConfig.GrabOf(1).Release + 0.05)
	local thrownFor = dhp - dummy:GetAttribute("Health")
	check(thrownFor >= CB.Throw.Damage - 2 and thrownFor <= CB.Throw.Damage + 2 and dummy:GetAttribute("Action") == "hurt", "the throw lands (" .. thrownFor .. " damage)")
	-- getting up: a moment untouchable once the knockdown ends
	E.__STEP(CB.Throw.HitStun + 0.05)
	check(CombatS.Untouchable(dummy), "untouchable right after getting up")
	E.__STEP(CB.GetupInvuln)
	check(not CombatS.Untouchable(dummy), "then hittable again")
	-- a throw loses to an attack
	calm()
	CombatS.Attack(dummy, -1)
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") ~= "thrown", "an attacking opponent is not grabbed")
	-- the escape: press Throw within Tech
	calm()
	dhp = dummy:GetAttribute("Health")
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + 0.03)
	check(dummy:GetAttribute("Action") == "thrown", "grabbed")
	check(CombatS.Throw(dummy, -1) and dummy:GetAttribute("TechAt") ~= nil, "ESCAPED within " .. CB.Throw.Tech .. " s")
	E.__STEP(CB.Throw.Tech + 0.1)
	check(dummy:GetAttribute("Health") == dhp, "an escaped throw does no damage")
	-- a late escape does nothing
	calm()
	send(p1, "Throw", 1)
	E.__STEP(CB.Throw.Startup + CB.Throw.Tech * 0.6 + 0.03)
	E.__STEP(CB.Throw.Tech * 0.6)
	check(not CombatS.Throw(dummy, -1), "too late to escape")
	-- BURST: while being hit, for meter, throws the attacker off
	calm()
	dummy:SetAttribute("Meter", 10)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	check(dummy:GetAttribute("Action") == "hurt" and not CombatS.Burst(dummy), "no burst without " .. CB.Burst.Meter .. " meter")
	calm()
	check(not CombatS.Burst(dummy), "no burst when not being hit")
	dummy:SetAttribute("Meter", 60)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	local m0 = dummy:GetAttribute("Meter")
	check(CombatS.Burst(dummy) and dummy:GetAttribute("BurstAt") ~= nil and dummy:GetAttribute("Meter") == m0 - CB.Burst.Meter and me:GetAttribute("Action") == "hurt", "BURST: meter spent, the attacker thrown off")
	check(dummy:GetAttribute("BurstUsed") == true and CombatS.Untouchable(dummy), "used (once per match), briefly untouchable")
	-- the client: GRAB has its own key, and works out of a held block
	calm()
	InputC.Press("Block")
	E.__STEP(0.1)
	InputC.Press("Grab")
	E.__STEP(0.05)
	InputC.Release("Grab")
	check(me:GetAttribute("Action") == "throw", "GRAB grabs, even from behind your guard")
	InputC.Release("Block")
	E.__STEP(1)
	hum.FloorMaterial = floorWas
	check(DuelConfig.Controls.Keys.Burst and DuelConfig.Controls.Pad.Burst, "Burst is a rebindable action")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("defence")
end

-- COMBAT CORE (brief v3 Part 5): drawn hitboxes, nothing slips through, high / low, grabs, the dash attack, trades
do
	local CombatS = env.require(sfolder.Combat)
	local Boxes = env.require(RS.Duels.Boxes)
	local MovesS = env.require(RS.Duels.Moves)
	local T = CB.Throw
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = 1e9
	send(p1, "Train", 16, 5, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function at(r, x, y)
		r.CFrame = E.CFrame.new(ox + x, DuelConfig.RootHeight() + (y or 0), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	local function calm(gap)
		CombatS.Block(dummy, false)
		CombatS.Block(me, false)
		CombatS.Crouch(dummy, false)
		CombatS.Crouch(me, false)
		E.__STEP(3)
		at(rme, -1)
		at(rdu, -1 + (gap or 2))
		E.__STEP(0.1)
	end
	-- the timings of the brief, in order: startup, active, recovery, damage
	for name, w in pairs({ J1 = { 0.08, 0.05, 0.14, 5 }, J2 = { 0.08, 0.05, 0.14, 6 }, J3 = { 0.12, 0.07, 0.28, 9 }, Heavy = { 0.22, 0.08, 0.38, 13 }, Launch = { 0.18, 0.08, 0.34, 10 }, Low = { 0.1, 0.05, 0.18, 6 }, Sweep = { 0.2, 0.08, 0.4, 10 }, DashHit = { 0.1, 0.16, 0.3, 11 } }) do
		local m = DuelConfig.Moves[name]
		check(m.Startup == w[1] and m.Active == w[2] and m.Recovery == w[3] and m.Damage == w[4], name .. ": the brief's timing and damage")
	end
	-- boxes come from the drawings, flip with Face, and stay fair for all 17
	do
		local fair, narrow = true, true
		for n = 1, #DuelConfig.Roster do
			local h = Boxes.Hit(n, "J1", 1)
			local want = DuelConfig.Moves.J1.Reach - DuelConfig.Boxes.Body
			fair = fair and math.abs(h.R - want) <= DuelConfig.Boxes.Give + 1e-6
			local f = Boxes.Hit(n, "J1", -1)
			fair = fair and math.abs(f.L + h.R) < 1e-6
			dummy:SetAttribute("FighterId", n)
			local b = Boxes.Hurt(dummy, false)
			narrow = narrow and b.R - b.L <= 2 * DuelConfig.Boxes.MaxHalf + 1e-6 and b.T > 3.5 and b.B < 0.2
		end
		dummy:SetAttribute("FighterId", 5)
		check(fair, "every fighter's jab reaches as far as drawn, within the fair limit, and flips with Face")
		check(narrow, "every body box stands on the floor, at a fair width")
		local hit = Boxes.Hit(16, "J1", 1)
		local body = { L = -1, R = 1, B = 0, T = 5 }
		check(not Boxes.Swept(hit, body, 0, 0, 0, 0, 9, 0, 9, 0, 0) and not Boxes.Swept(hit, body, 0, 0, 0, 0, -9, 0, -9, 0, 0), "out of reach either side: no hit")
		check(Boxes.Swept(hit, body, 0, 0, 0, 0, 9, 0, -9, 0, 0), "a body that flew past between two checks is still hit")
	end
	-- a dash special from one side of the foe to the other in one step still connects
	calm(3.6)
	local hp = dummy:GetAttribute("Health")
	CombatS.Special(me, 1, 1)
	E.__STEP(DuelConfig.Moves[(MovesS.Special(me:GetAttribute("FighterId"), 1))].Startup)
	at(rme, 4.9)
	E.__STEP(0.1)
	check(dummy:GetAttribute("Health") < hp, "DASH-THROUGH fixed: the strike lands even when the body jumps past in one step")
	-- HIGH and LOW
	local function guarded(move, crouch)
		calm(move == "Air" and 1.6 or 2)
		local b0 = dummy:GetAttribute("BlockedAt")
		CombatS.Crouch(dummy, crouch)
		CombatS.Block(dummy, true)
		if move == "Low" then
			CombatS.Attack(me, 1, true)
		elseif move == "Sweep" then
			CombatS.Heavy(me, 1, "Down")
		elseif move == "Air" then
			at(rme, -1, 1.6)
			CombatS.Attack(me, 1)
		else
			CombatS.Attack(me, 1)
		end
		local h0 = dummy:GetAttribute("Health")
		E.__STEP(0.3)
		return dummy:GetAttribute("BlockedAt") ~= b0, dummy:GetAttribute("Health") < h0
	end
	check(guarded("J1", false) and guarded("J1", true), "a jab is blocked standing and crouching")
	check(not guarded("Low", false) and guarded("Low", true), "a low goes through a standing guard; a crouching guard stops it")
	check(not guarded("Sweep", false) and guarded("Sweep", true), "so does the sweep")
	check(guarded("Air", false) and not guarded("Air", true), "a jump attack is blocked standing, and hits a crouching guard")
	-- GRAB: reach, misses, what beats it, and breaking free
	local function grab(gap, before)
		calm(gap)
		if before then
			before()
		end
		CombatS.Throw(me, 1)
		E.__STEP(T.Startup + 0.05)
		return dummy:GetAttribute("Action") == "thrown"
	end
	check(grab(2.6), "a standing opponent in reach is grabbed")
	E.__STEP(0.2)
	local dx = (rdu.Position.X - rme.Position.X) * me:GetAttribute("Face")
	local wx = MovesS.HeldAt(16, DuelConfig.Now() - dummy:GetAttribute("ActionAt"))
	check(math.abs(dx - wx) < 0.6, "the victim is held where this fighter's throw puts them")
	E.__STEP(0.6)
	check(rdu.Position.X < rme.Position.X or rdu.AssemblyLinearVelocity.X <= 0, "KAGE's throw swaps sides")
	check(not grab(T.Range + DuelConfig.Boxes.MaxHalf + 0.6), "out of reach: a miss")
	check(CombatS.Busy(me), "a missed grab leaves you open")
	E.__STEP(T.Recovery - 0.15)
	check(CombatS.Busy(me), "for its whole recovery")
	check(not grab(2, function()
		at(rdu, 1, 2)
	end), "jumping avoids a grab")
	calm(2)
	hp = me:GetAttribute("Health")
	CombatS.Attack(dummy, -1)
	CombatS.Throw(me, 1)
	E.__STEP(0.2)
	check(dummy:GetAttribute("Action") ~= "thrown" and me:GetAttribute("Health") < hp, "an attack beats a grab")
	check(grab(2), "grabbed again")
	hp = dummy:GetAttribute("Health")
	check(CombatS.Throw(dummy, -1) and (dummy:GetAttribute("TechAt") or 0) > 0, "pressing G in time breaks free (BREAK!)")
	E.__STEP(0.8)
	check(dummy:GetAttribute("Health") == hp and dummy:GetAttribute("GrabBy") == 0, "no damage, and both are free")
	grab(2)
	E.__STEP(T.Tech + 0.05)
	check(not CombatS.Throw(dummy, -1), "too late: no escape")
	for _, r in ipairs(DuelConfig.Roster) do
		check(DuelConfig.Grabs[r.Name] ~= nil, r.Name .. " has a throw of their own")
	end
	-- DASH ATTACK
	calm(6)
	hp = dummy:GetAttribute("Health")
	CombatS.Dodge(me, 1)
	check(not CombatS.Attack(me, 1, false, true), "not in the dash's first instant")
	E.__STEP(CB.DashCancel + 0.03)
	check(CombatS.Attack(me, 1, false, true) and me:GetAttribute("Move") == "DashHit", "LIGHT during a dash: the dash attack")
	at(rme, 2.6)
	E.__STEP(0.3)
	check(hp - dummy:GetAttribute("Health") >= DuelConfig.Moves.DashHit.Damage - 2, "and it hits")
	calm(2)
	CombatS.Attack(me, 1, false, true)
	check(me:GetAttribute("Move") == "J1", "without a dash it is just a jab")
	-- TRADE and COUNTER
	calm(2)
	local h1, h2 = me:GetAttribute("Health"), dummy:GetAttribute("Health")
	CombatS.Attack(me, 1)
	CombatS.Attack(dummy, -1)
	E.__STEP(0.2)
	check(me:GetAttribute("Health") < h1 and dummy:GetAttribute("Health") < h2, "two jabs in the same instant: both hit (a trade)")
	calm(2)
	h2 = dummy:GetAttribute("Health")
	CombatS.Heavy(dummy, -1)
	E.__STEP(0.03)
	CombatS.Attack(me, 1)
	E.__STEP(0.13)
	local plain = DuelConfig.Moves.J1.Damage * DuelConfig.Trim[DuelConfig.Roster[16].Name] * DuelConfig.StatMul(16, "Power") / DuelConfig.StatMul(5, "Defence")
	check(h2 - dummy:GetAttribute("Health") == math.floor(plain * CB.Counter.Damage + 0.5), "a counter-hit does 25% more")
	-- LAG: the victim is taken where the attacker saw them, never more than Rewind back
	calm(2)
	at(rdu, 9)
	E.__STEP(0.1)
	local x = CombatS.PlaceAt(dummy, 0.14)
	check(math.abs(x - ox - 1) < 0.2 and math.abs(CombatS.PlaceAt(dummy, 0) - ox - 9) < 0.01, "the server remembers where a body was a moment ago")
	check(CB.Rewind <= 0.25, "and never looks back more than a quarter of a second")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("combat core")
end

-- ABILITIES (brief v3 Part 8): 34 moves from Abilities.lua, each run on the server the way a player asks for it
do
	local CombatS = env.require(sfolder.Combat)
	local AbilityS = env.require(sfolder.AbilityServer)
	local MovesS = env.require(RS.Duels.Moves)
	local A = env.require(RS.Duels.Abilities)
	local SpriteSetS = env.require(RS.Duels.SpriteSet)
	local FxC = env.require(cfolder.Fx)
	local PixelFxC = env.require(cfolder.PixelFx)
	local KitC = env.require(cfolder.UIKit)
	local SparringS = env.require(sfolder.Sparring)
	local InputC = env.require(cfolder.Input)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	local wasV2 = DuelConfig.Art.V2
	DuelConfig.Art.V2 = REAL_V2 -- (the uploaded art: every animation named here must be drawn)
	SpriteSetS.Reset()
	-- the data: everyone has both, inside the brief's cooldowns, with a look, a sound and frames that exist
	local names, bad = {}, {}
	local function want(ok, text)
		if not ok then
			table.insert(bad, text)
		end
	end
	for n, r in ipairs(DuelConfig.Roster) do
		for _, slot in ipairs(A.Order) do
			local a = A.List[r.Name] and A.List[r.Name][slot]
			local key = slot .. "_" .. r.Name
			local m = DuelConfig.Moves[key]
			want(a and m, key .. " missing")
			want(a.Cooldown >= 3 and a.Cooldown <= 8, key .. " cooldown " .. a.Cooldown)
			want(A.Kinds[a.Kind] and KitC.Icons[A.Kinds[a.Kind].Icon], key .. " kind / icon")
			want(DuelConfig.Sfx[a.Sound] ~= nil and DuelConfig.SfxStandIn[a.Sound] and (DuelConfig.Sfx[DuelConfig.SfxStandIn[a.Sound][1]] or 0) > 0, key .. " sound")
			want(m.Damage >= 5 and m.Damage <= 17, key .. " damage " .. m.Damage)
			want(#a.Text <= 48 and not names[a.Name], key .. " text / name")
			names[a.Name] = true
			local set = SpriteSetS.For(n)
			for _, s in ipairs(a.Show or {}) do
				local _, got = SpriteSetS.Def(set, s[2])
				want(got == s[2], key .. " shows " .. s[2] .. ", which is not drawn")
			end
			for t = 0, DuelConfig.MoveTime(m), 0.03 do
				local def, i = SpriteSetS.MoveFrame(set, key, t)
				want(def and def.Frames[i], key .. " frame at " .. t)
			end
			for _, c in ipairs(a.Cues or {}) do
				want(FxC.CueLooks[c.Fx] == nil or PixelFxC.Shapes[FxC.CueLooks[c.Fx][1]], key .. " cue " .. c.Fx)
			end
			for _, step in ipairs(a.Steps) do
				want(step.At <= DuelConfig.MoveTime(m), key .. " step after its end")
				local h = step.Hit or (step.Land and step.Land.Hit) or (step.Zone and step.Zone.Hit) or (step.Shot and step.Shot.Burst and step.Shot.Burst.Hit) or step.Shot
				want(not h or FxC.UltLooks[h.Look] or FxC.UltShots[h.Look], key .. " look " .. tostring(h and h.Look))
				want(not step.Shot or FxC.UltShots[step.Shot.Look], key .. " projectile look")
				local z = step.Zone or step.Wall or (step.Shot and step.Shot.Burst)
				want(not z or FxC.ZoneLooks[z.Look], key .. " place look")
			end
		end
	end
	check(#bad == 0, "ABILITIES: 17 fighters, two each, complete (" .. table.concat(bad, "; ") .. ")")
	DuelConfig.Art.V2 = wasV2
	SpriteSetS.Reset()
	check(DuelConfig.Moves.Dash == nil and DuelConfig.Moves.Wave == nil and DuelConfig.Moves.Rise ~= nil, "the shared dash and wave are gone; RISE stays as Knockout's recovery")
	-- the brief's names, Q then E
	local BRIEF = { VOLT = "OVERCLOCK|VISOR BEAM", GANTO = "TEMPLE RUSH|RISING PRAYER", ODO = "VINE HOOK|STAFF VAULT", BRAKKA = "FULL CARVE|SPARK DRAG", SEIRYU = "SCROLL SEAL|SAGE ASCENT",
		MARLO = "FIRESTARTER|CURB SLIDE", NYX = "SIGNAL PULSE|STATIC HOP", SUMI = "THE HAND|HEART BLAST", TINK = "PISTON PUNCH|ROCKET GAUNTLETS", AUREL = "SUNWING DIVE|FEATHER GUARD", PIP = "INKBLOT|CHAPTER RUSH",
		GRIMHOLD = "THE ANVIL|GATEBREAKER", TESSHIN = "LATE CUT|RED STRING", KAGE = "SHADOW STEP|TWIN RISE", VESPER = "KNIFE FAN|DUSK STEP" }
	local named = true
	for _, r in ipairs(DuelConfig.Roster) do
		named = named and (BRIEF[r.Name] == nil or BRIEF[r.Name] == r.Kit.S1Name .. "|" .. r.Kit.S2Name)
	end
	check(named, "Q and E carry the brief's names, in its order")
	do
		local ok = true
		local Motifs = env.require(cfolder.UltMotifs)
		for _, r in ipairs(DuelConfig.Roster) do
			ok = ok and FxC.Patterns[r.Kit.UltFx] and Motifs.Grids[r.Kit.UltFx] and FxC.UltMotion[r.Kit.UltFx]
		end
		check(ok and DuelConfig.Roster[1].Kit.UltFx == "Claws" and DuelConfig.Roster[9].Kit.UltFx == "Frost" and not FxC.Patterns.Gust and not FxC.Patterns.Pierce and not Motifs.Grids.Gust and not Motifs.Grids.Pierce, "ultimate looks: KODI Claws, RIME Frost, no Gust or Pierce")
	end

	local keepSpeed = DuelConfig.Security.MaxSpeed
	DuelConfig.Security.MaxSpeed = 1e9
	send(p1, "Train", 2, 7, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, foe = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rfoe = me.HumanoidRootPart, foe.HumanoidRootPart
	local ID = {}
	for i, r in ipairs(DuelConfig.Roster) do
		ID[r.Name] = i
	end
	local function at(r, x, y)
		r.CFrame = E.CFrame.new(ox + x, DuelConfig.RootHeight() + (y or 0), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	local function hx(r)
		return r.Position.X - ox
	end
	local function zones()
		return E.workspace.DuelZones:GetChildren()
	end
	-- a fresh start: me as `name` at 0, the other fighter `gap` away
	local function fresh(name, gap)
		CombatS.Block(foe, false)
		CombatS.Crouch(foe, false)
		CombatS.Setup(me)
		CombatS.Setup(foe)
		me:SetAttribute("FighterId", ID[name])
		foe:SetAttribute("FighterId", 7)
		me:SetAttribute("Face", 1)
		at(rme, 0)
		at(rfoe, gap or 2.4)
		E.__STEP(0.05)
	end
	local function lost()
		return CB.MaxHealth - foe:GetAttribute("Health")
	end
	-- every ability does something to someone in its range (counters and walls aside), and never twice at once
	do
		local quiet = {}
		for _, r in ipairs(DuelConfig.Roster) do
			for slot = 1, 2 do
				local m = MV[(MovesS.Special(ID[r.Name], slot))]
				if not m.Counter then
					local gap = ({ Q_ODO = 6, Q_PIP = 9, Q_SEIRYU = 4.5, E_SEIRYU = 5, Q_VESPER = 7, E_VESPER = 4, Q_NYX = 8, E_VOLT = 8 })[m.Key] or 2.6
					fresh(r.Name, gap)
					check(CombatS.Special(me, slot, 1), m.Key .. " starts")
					if m.Charge then
						E.__STEP(0.3)
						CombatS.Release(me)
					end
					for _ = 1, 90 do
						-- what the owner's own machine does: carry the body along (Moves.Drive), and gravity
						local age = DuelConfig.Now() - me:GetAttribute("ActionAt")
						local v = me:GetAttribute("Action") == "attack" and MovesS.Drive(me:GetAttribute("Move"), age) or 0
						local y = math.max(0, rme.Position.Y - DuelConfig.RootHeight() - 0.35)
						at(rme, hx(rme) + v * (me:GetAttribute("Face") or 1) / 60, y)
						if m.Key == "E_NYX" and #zones() > 0 then
							at(rfoe, 0)
						end
						E.__STEP(1 / 60)
						if lost() > 0 then
							break
						end
					end
					if lost() == 0 then
						table.insert(quiet, m.Key)
					end
					check(not CombatS.Special(me, slot, 1), m.Key .. " waits for its cooldown")
				end
			end
		end
		check(#quiet == 0, "every attacking ability connects in its range (" .. table.concat(quiet, ", ") .. ")")
	end
	-- SLOW: the visor beam slows, and goes over a crouch
	fresh("VOLT", 8)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.4)
	check(DuelConfig.SpeedOf(foe) < DuelConfig.StatMul(7, "Speed") * 0.6, "VISOR BEAM slows them")
	E.__STEP(1.6)
	check(math.abs(DuelConfig.SpeedOf(foe) - DuelConfig.StatMul(7, "Speed")) < 1e-6, "and it wears off")
	fresh("VOLT", 8)
	CombatS.Crouch(foe, true)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.6)
	check(lost() == 0, "crouch and the beam passes over you")
	CombatS.Crouch(foe, false)
	-- INVULNERABLE start
	fresh("GANTO", 2)
	CombatS.Attack(foe, -1)
	E.__STEP(0.03)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.12)
	check(me:GetAttribute("Health") == CB.MaxHealth and me:GetAttribute("Action") == "attack", "RISING PRAYER goes through a jab untouched")
	-- ARMOUR: one jab hurts BRAKKA but does not stop the wind-up of FULL CARVE; a second would
	fresh("BRAKKA", 2)
	CombatS.Attack(foe, -1)
	E.__STEP(0.03)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.2)
	check(me:GetAttribute("Health") < CB.MaxHealth and me:GetAttribute("Move") == "Q_BRAKKA_HOLD" and me:GetAttribute("Action") == "attack" and (me:GetAttribute("ArmourAt") or 0) > 0, "FULL CARVE: the wind-up shrugs off one hit")
	check(not AbilityS.Armoured(me, {}), "...one, not two")
	CombatS.Release(me)
	E.__STEP(0.35)
	check(lost() > 0, "and the swing lands")
	-- all the way round: it catches a foe behind him too, and sends them away from him
	fresh("BRAKKA", 2)
	at(rfoe, -2.6)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.85)
	local behindV = rfoe.AssemblyLinearVelocity.X
	E.__STEP(0.2)
	check(lost() > 0 and rfoe.Position.X < me.HumanoidRootPart.Position.X, "FULL CARVE hits behind him, and knocks them away from him (" .. tostring(behindV) .. ")")
	-- SPARK DRAG: runs in, low cut, then up they go
	fresh("BRAKKA", 2.8)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.5)
	check(lost() >= 11 and rfoe.AssemblyLinearVelocity.Y ~= 0, "SPARK DRAG: the low cut, then up they go (" .. lost() .. ")")
	check(DuelConfig.Ultimates.BRAKKA.Steps[3].Hit.Look == "Heirloom" and DuelConfig.Ultimates.BRAKKA.Steps[3].Hit.Final, "HEIRLOOM ends in his grandmother's cleaver")
	-- SUNWING DIVE: up on his wings, down in front of them, and only then the blow
	fresh("AUREL", 6)
	CombatS.Special(me, 1, 1)
	do
		local kicks, tops, vy, kicked = MovesS.Kicks("Q_AUREL"), 0, 0, 0
		for _ = 1, 60 do
			local age = DuelConfig.Now() - me:GetAttribute("ActionAt")
			local go = me:GetAttribute("Action") == "attack"
			local v = go and MovesS.Rush("Q_AUREL", age, MovesS.Ahead(rme, 1, { foe })) or 0
			if go and kicks[kicked + 1] and age >= kicks[kicked + 1][1] then
				kicked += 1
				vy = kicks[kicked][2]
			end
			local y = math.max(0, rme.Position.Y - DuelConfig.RootHeight() + vy / 60)
			vy = y > 0 and vy - DuelConfig.Move.Gravity / 60 or 0
			tops = math.max(tops, y)
			if y > 1 then
				check(lost() == 0 or kicked == 3, "no blow while he climbs")
			end
			at(rme, hx(rme) + v / 60, y)
			E.__STEP(1 / 60)
		end
		check(kicked == 3 and tops > 1.5 and tops < 5 and lost() >= 10 and hx(rme) < hx(rfoe), "SUNWING DIVE: two beats up, a dive, and it lands in front of them (" .. string.format("%.1f", tops) .. " up, " .. lost() .. " damage)")
	end
	-- FEATHER GUARD: the closed wings take one hit, then open on both sides
	fresh("AUREL", 2)
	CombatS.Attack(foe, -1)
	E.__STEP(0.03)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.2)
	check(me:GetAttribute("Health") < CB.MaxHealth and me:GetAttribute("Action") == "attack" and (me:GetAttribute("ArmourAt") or 0) > 0, "FEATHER GUARD: the wings take one hit")
	E.__STEP(0.45)
	check(lost() >= 11, "...then burst open, and the cut lands too (" .. lost() .. ")")
	fresh("AUREL", 2)
	at(rfoe, -2.6)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.4)
	check(lost() > 0 and lost() < 10, "FEATHER GUARD hits behind him too, but only with the wings (" .. lost() .. ")")
	-- he flies in: from above, on the floor by the time he kneels, gone when it ends
	do
		local EntM = env.require(cfolder.Entrance)
		local set = { Anims = { intro = { Frames = { { 1, 1 }, { 1, 2 } }, Durations = { 1, 0.9 }, Fps = 8 } } }
		local a, b, c = EntM.Drawn(set, -0.2, "AUREL"), EntM.Drawn(set, 0.5, "AUREL"), EntM.Drawn(set, 1, "AUREL")
		check(a and b and c and a.Y >= 8 and b.Y > 0 and b.Y < a.Y and b.X < a.X and c.Y == 0 and c.X == 0 and EntM.Drawn(set, 0.5, "KODI").Y == 0, "AUREL flies in from above and is on his spot when he kneels; nobody else's drawn entrance moves")
		local fly = DuelConfig.Entrances.AUREL.Fly
		check(fly[1][3] >= 8 and fly[#fly][2] == 0 and fly[#fly][3] == 0 and fly[#fly][1] < 1.2, "AUREL's entrance starts high and ends on his spot")
	end
	-- a grab goes through armour
	fresh("KODI", 2)
	CombatS.Special(me, 2, 1)
	check(AbilityS.Armoured(me, { Throw = true }) == false and AbilityS.Armoured(me, { UltStep = true }) == false and AbilityS.Armoured(me, {}) and AbilityS.Armoured(me, {}) and not AbilityS.Armoured(me, {}), "ELDER ROAR: two hits, never a grab or an ultimate")
	-- TRAPS: the seal waits, catches once, and is gone
	fresh("SEIRYU", 14)
	CombatS.Special(me, 1, 1)
	E.__STEP(1.2)
	check(#zones() == 1 and lost() == 0 and zones()[1]:GetAttribute("Look") == "Seal", "SCROLL SEAL waits on the floor")
	at(rfoe, 4.5)
	E.__STEP(0.1)
	check(lost() > 0 and #zones() == 0, "whoever walks in is caught, once")
	fresh("SEIRYU", 14)
	CombatS.Special(me, 1, 1)
	E.__STEP(4.8)
	check(#zones() == 0, "an unused seal fades")
	-- a new round clears them
	fresh("SEIRYU", 14)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.4)
	CombatS.Setup(me)
	check(#zones() == 0, "a new round starts on a clean floor")
	-- BLINKS
	fresh("KAGE", 8)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.2)
	check(hx(rme) > hx(rfoe) and me:GetAttribute("Face") == -1, "SHADOW STEP: behind them, facing them (" .. string.format("%.1f", hx(rme)) .. ")")
	local half = me:GetAttribute("HalfWidth") or DuelConfig.Arena.HalfWidth
	fresh("KAGE", 8)
	at(rme, half - 6)
	at(rfoe, half - 0.5)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.2)
	check(hx(rme) <= half and hx(rme) < hx(rfoe), "nobody is ever put outside the stage: against the edge it appears in front")
	fresh("SEIRYU", 9)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.2)
	check(math.abs(hx(rme) - 9) < 0.6 and rme.Position.Y - DuelConfig.RootHeight() > 4, "SAGE ASCENT: above them")
	fresh("NYX", 2)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.2)
	check(hx(rme) < -5 and #zones() == 1, "STATIC HOP: back, with a live wire where NYX stood")
	-- PROJECTILES: a charm eats one, a cut stops one, a wall breaks one
	fresh("SUMI", 12)
	foe:SetAttribute("FighterId", ID.NYX)
	local eater = MovesS.Get("E_SUMI").Steps[1].Shot.Shot -- (nobody's shot eats another now that LIN rests: lent to the blast)
	eater.Eats = 1
	CombatS.Special(me, 2, 1)
	CombatS.Special(foe, 1, -1)
	E.__STEP(0.55)
	check(me:GetAttribute("Health") == CB.MaxHealth, "a shot with Eats eats the shot coming the other way")
	eater.Eats = nil
	E.__STEP(0.4)
	check(lost() > 0, "and flies on")
	fresh("GRIMHOLD", 6)
	foe:SetAttribute("FighterId", ID.NYX)
	CombatS.Special(foe, 1, -1)
	E.__STEP(0.12)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.2)
	check(me:GetAttribute("Health") == CB.MaxHealth and (me:GetAttribute("CutAt") or 0) > 0, "a counter cuts a projectile out of the air")
	-- TESSHIN: his cuts land late, and only on the one they were meant for
	do
		local function late(gap, during, slot)
			fresh("TESSHIN", gap)
			CombatS.Special(me, slot, 1)
			local first, name = nil, slot == 1 and "Q_TESSHIN" or "E_TESSHIN"
			for _ = 1, 56 do
				local age = DuelConfig.Now() - me:GetAttribute("ActionAt")
				if me:GetAttribute("Action") == "attack" then
					at(rme, hx(rme) + MovesS.Rush(name, age, nil) / 60)
				end
				E.__STEP(1 / 60)
				if not first and DuelConfig.Now() - me:GetAttribute("ActionAt") >= 0.44 then
					first = lost()
					if during then during() end
				end
			end
			return first, lost()
		end
		local a, b = late(2.6, nil, 1)
		check(a >= 3 and a <= 6 and b - a >= 9 and hx(rme) > hx(rfoe), "LATE CUT: a light cut on the way past (" .. a .. "), the real one when the sword is home (" .. (b - a) .. ")")
		check(rfoe.AssemblyLinearVelocity.X < 0 or hx(rfoe) < 2.6, "...and it throws them away from him")
		a, b = late(2.6, function() CombatS.Setup(me) end, 1)
		check(a > 0 and a == b, "LATE CUT: stopped before the click, the second cut never comes")
		a, b = late(2.6, function() foe:SetAttribute("Action", "idle") end, 1)
		check(a > 0 and a == b, "...nor on someone who got out of it")
		a, b = late(-3, nil, 1)
		check(b == 0, "...nor on someone the first cut missed")
		a, b = late(6, nil, 2)
		check(a >= 3 and a <= 6 and b - a >= 8, "RED STRING: ties them (" .. a .. "), then the pluck cuts (" .. (b - a) .. ")")
		check(rfoe.AssemblyLinearVelocity.X < 0 or hx(rfoe) < 6, "...and drags them in")
		a, b = late(12, nil, 2)
		check(b == 0, "RED STRING only reaches so far, and plucking an empty string cuts nobody")
		fresh("TESSHIN", 5)
		foe:SetAttribute("Face", -1)
		CombatS.Block(foe, true)
		CombatS.Special(me, 2, 1)
		E.__STEP(0.9)
		check(lost() < 4, "RED STRING, blocked: nobody is tied and nothing follows (" .. lost() .. ")")
		CombatS.Block(foe, false)
		local line = MovesS.Cine("Ult_TESSHIN")
		check(#line.Beats == 3 and line.Wind > DuelConfig.UltCine.Wind and line.Blows[4].Info.Look == "OneBreath" and line.Blows[4].Info.Final, "ONE BREATH: three cuts, a long silence, then the last one")
		local u, prev, ok = DuelConfig.Ultimates.TESSHIN, 0, true
		for t = line.FinalAt - line.Wind + 0.02, line.FinalAt - 0.02, 0.05 do
			local age = MovesS.CineAge("Ult_TESSHIN", t)
			ok = ok and age > prev and age > u.Steps[3].At and age < u.Steps[4].At
			prev = age
		end
		check(ok and prev > u.Steps[4].At - 0.1, "...and in that silence he is seen turning away and putting the sword home")
		check(MovesS.CineAge("Ult_TESSHIN", line.FinalAt) == u.Steps[4].At, "...the last cut opens on the click")
	end
	fresh("RIME", 12)
	foe:SetAttribute("FighterId", ID.NYX)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.5)
	local w = zones()[1]
	check(w and w:GetAttribute("Wall") and w.CanCollide, "GLACIER WALL: solid once nobody stands in it")
	CombatS.Special(foe, 1, -1)
	E.__STEP(0.5)
	check(me:GetAttribute("Health") == CB.MaxHealth and #E.workspace.DuelShots:GetChildren() == 0, "a shot breaks on it")
	at(rfoe, 4.4)
	at(rme, 1.6)
	CombatS.Attack(foe, -1)
	E.__STEP(0.2)
	check(me:GetAttribute("Health") == CB.MaxHealth, "and a strike does not reach through it")
	E.__STEP(1.4)
	check(#zones() == 0, "it stands for two seconds")
	-- CHARGE: longer = harder; the server times it, and lets go by itself
	local function punch(hold)
		fresh("TINK", 2.6)
		CombatS.Special(me, 1, 1)
		check(me:GetAttribute("Move") == "Q_TINK_HOLD", "PISTON PUNCH winds up while held")
		E.__STEP(hold)
		if hold < 0.8 then
			CombatS.Release(me)
		end
		E.__STEP(0.3)
		return lost()
	end
	local weak, strong = punch(0.05), punch(0.95)
	check(strong >= weak * 1.8, "a full charge hits far harder (" .. weak .. " -> " .. strong .. ")")
	check(not CombatS.Release(me), "letting go of nothing does nothing")
	fresh("TINK", 2)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.2)
	CombatS.Attack(foe, -1)
	E.__STEP(0.2)
	check(me:GetAttribute("Action") == "hurt" and not CombatS.Release(me), "hit while winding up: the charge is lost")
	-- PUDDLE
	fresh("PIP", 14)
	CombatS.Special(me, 1, 1)
	E.__STEP(1.6)
	local z = zones()[1]
	check(z and z:GetAttribute("Look") == "Puddle", "INKBLOT leaves a puddle")
	if z then
		at(rfoe, z.Position.X - ox)
		E.__STEP(0.1)
		check(DuelConfig.SpeedOf(foe) < 0.7, "standing in it slows")
		at(rfoe, z.Position.X - ox + 6)
		E.__STEP(0.5)
		check(DuelConfig.SpeedOf(foe) > 0.9, "and stepping out frees you")
	end
	-- KNIFE FAN: three knives at three heights
	fresh("VESPER", 14)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.26)
	local heights = {}
	for _, s in ipairs(E.workspace.DuelShots:GetChildren()) do
		heights[math.floor(s.Position.Y * 2)] = true
	end
	local n = 0
	for _ in pairs(heights) do
		n += 1
	end
	check(n == 3, "KNIFE FAN: three knives spread out (" .. n .. ")")
	E.__STEP(1)
	-- SUMI: the hand comes down where they stand and flattens them; the doll's blast throws them; the doll grows and helps
	do
		local list = env.require(RS.Duels.Abilities).List.SUMI
		local z = list.Q.Steps[1].Zone
		for _, gap in ipairs({ 3, 8.5 }) do
			fresh("SUMI", gap)
			CombatS.Special(me, 1, 1)
			E.__STEP(list.Q.Steps[1].At + 0.06)
			local hand = E.workspace.DuelZones:FindFirstChild("Zone")
			check(hand and math.abs(hand.Position.X - rfoe.Position.X) < 0.4 and hand:GetAttribute("Look") == "GiantHand" and lost() == 0, "THE HAND: it hangs over them, " .. gap .. " studs away, and has not fallen yet")
			E.__STEP(z.Arm + 0.06)
			local first = lost()
			check(first >= 13 and first <= 16 and foe:GetAttribute("UltLook") == "HandPress", "...and comes down: squashed (" .. lost() .. ")")
			E.__STEP(0.5)
			check(lost() == first, "...once")
		end
		fresh("SUMI", 8)
		CombatS.Special(me, 1, 1)
		E.__STEP(list.Q.Steps[1].At + 0.06)
		at(rfoe, hx(rfoe) + 5)
		E.__STEP(0.7)
		check(lost() == 0, "...but whoever steps away in time is safe")
		fresh("SUMI", 5)
		CombatS.Special(me, 2, 1)
		E.__STEP(list.E.Steps[1].At + 0.3)
		check(lost() >= 11 and foe:GetAttribute("UltLook") == "HeartBlast", "HEART BLAST: the doll's heart hits (" .. lost() .. ")")
		fresh("SUMI", 18)
		CombatS.Special(me, 2, 1)
		E.__STEP(1.1)
		check(lost() == 0, "...and does not cross the whole stage")
		local line, u = MovesS.Cine("Ult_SUMI"), DuelConfig.Ultimates.SUMI
		check(#line.Beats == 2 and line.Blows[3].Info.Final and MovesS.CineAge("Ult_SUMI", line.FinalAt) == u.Steps[3].At, "ODETTE AWAKENS: two blows from both sides, and the one that ends it")
		-- the second body: a frame of the doll for each of hers, on the far side, facing back; gone when it is over
		local Pt, FxPoolC = env.require(cfolder.Partner), env.require(cfolder.FxPool)
		local was = DuelConfig.Art.V2
		DuelConfig.Art.V2 = REAL_V2
		SpriteSetS.Reset()
		local set = SpriteSetS.For(10)
		check(set.Anims.partner and #set.Anims.partner.Frames == #set.Anims.ult_loop.Frames and set.Anims.giant_hand, "her sheets hold the grown doll and the giant hand")
		fresh("SUMI", 2.6)
		local view = { Set = set, Face = 1, Root = rme, LastV2 = { set.Anims.ult_loop, 3 } }
		me:SetAttribute("Action", "cine")
		me:SetAttribute("CineWith", foe:GetAttribute("Slot"))
		foe:SetAttribute("HoldX", rme.Position.X + 2.6)
		Pt.Step(me, view)
		local b = Pt.Bodies[me]
		check(b and b.X > rme.Position.X + 2 and b.Body.Gui.Enabled and b.Body.Image.ImageRectSize.X < 0, "ODETTE stands on the other side of them, facing SUMI")
		view.LastV2 = { set.Anims.ult_end, 1 }
		Pt.Step(me, view)
		check(Pt.Bodies[me] == nil and not b.Body.Gui.Enabled, "...and is small again when it is over")
		DuelConfig.Art.V2 = was
		SpriteSetS.Reset()
		foe:SetAttribute("HoldX", nil)
		me:SetAttribute("CineWith", nil)
		me:SetAttribute("Action", "idle")
	end
	-- GRIMHOLD: an anvil that hits back, a ram that carries them along, and a gate that shuts and breaks
	do
		local list = env.require(RS.Duels.Abilities).List.GRIMHOLD
		fresh("GRIMHOLD", 2)
		CombatS.Special(me, 1, 1)
		E.__STEP(0.3)
		CombatS.Attack(foe, -1)
		E.__STEP(0.14)
		check(me:GetAttribute("Move") == "Q_GRIMHOLD_HIT" and me:GetAttribute("Health") == CB.MaxHealth and lost() == 0, "THE ANVIL: the blow stops on him, and he turns into his swing")
		E.__STEP(list.Q.Answer.Startup + 0.1)
		check(lost() >= 14 and me:GetAttribute("Health") == CB.MaxHealth and (me:GetAttribute("CounterAt") or 0) > 0, "...then the hammer comes round (" .. lost() .. ")")
		fresh("GRIMHOLD", 2)
		CombatS.Special(me, 1, 1)
		E.__STEP(0.62)
		CombatS.Attack(foe, -1)
		E.__STEP(0.14)
		check(me:GetAttribute("Health") < CB.MaxHealth and lost() == 0, "...held too long, he is open")
		fresh("GRIMHOLD", 2)
		CombatS.Special(me, 1, 1)
		check(not AbilityS.Countered(foe, me, -1, { Throw = true }) and not AbilityS.Countered(foe, me, -1, { UltStep = true }), "...and a grab or an ultimate goes through")
		local function ram(gap, during)
			fresh("GRIMHOLD", gap)
			CombatS.Special(me, 2, 1)
			local first, up
			for _ = 1, 48 do
				local age = DuelConfig.Now() - me:GetAttribute("ActionAt")
				if me:GetAttribute("Action") == "attack" then
					at(rme, hx(rme) + MovesS.Rush("E_GRIMHOLD", age, nil) / 60)
				end
				if during then
					during(age)
				end
				E.__STEP(1 / 60)
				if not first and age >= 0.42 then
					first, up = lost(), rfoe.AssemblyLinearVelocity.Y
				end
			end
			return first, lost(), up
		end
		local a, b = ram(3)
		check(a >= 5 and b - a >= 7, "GATEBREAKER: the ram (" .. a .. "), then the heave (" .. (b - a) .. ")")
		check(rfoe.AssemblyLinearVelocity.Y > 0 or rfoe.Position.Y > DuelConfig.RootHeight() + 0.3 or foe:GetAttribute("Action") == "hurt", "...which throws them up")
		check(ram(-3) == 0, "...and it hits nobody behind him")
		local hit = false
		ram(3.4, function(age)
			if not hit and age >= 0.12 then
				hit = true
				check(AbilityS.Armoured(me, { Damage = 4 }), "GATEBREAKER shrugs off one hit")
				check(not AbilityS.Armoured(me, { Damage = 4 }), "...and only one")
			end
		end)
		local line, u = MovesS.Cine("Ult_GRIMHOLD"), DuelConfig.Ultimates.GRIMHOLD
		check(#line.Beats == 2 and line.Blows[3].Info.Final and line.Blows[3].Info.Look == "GateBreak" and MovesS.CineAge("Ult_GRIMHOLD", line.FinalAt) == u.Steps[3].At, "BREAK THE GATE: two swings, and the leap that breaks it")
		local FxG = env.require(cfolder.Fx)
		local cues, names = FxG.SceneCues("Ult_GRIMHOLD", 100), {}
		for _, c in ipairs(cues) do
			names[c.Cue.Fx] = c.From
		end
		check(#cues == 2 and names.GateFrame and names.GateFrame == names.GateDoors and names.GateFrame > 100 + line.FinalAt - line.Wind and names.GateFrame < 100 + line.FinalAt - 0.5, "...in the scene the gate shuts between them, in time to be seen")
		check(math.abs(MovesS.CineAge("Ult_GRIMHOLD", names.GateFrame - 100) - 0.92) < 0.02, "...just as he orders it shut")
		check(#FxG.SceneCues("Ult_KODI", 100) == 0 and #FxG.SceneCues("", 100) == 0, "...and scenes without such a pause play nothing extra")
	end
	-- ROCKET GAUNTLETS: one, then the other; both land, and his dash stays on Q
	fresh("TINK", 9)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.2)
	local rockets = E.workspace.DuelShots:GetChildren()
	check(#rockets == 1 and rockets[1]:GetAttribute("Look") == "Gauntlet", "the first gauntlet is off (" .. #rockets .. ")")
	E.__STEP(0.12)
	local once = lost()
	E.__STEP(0.5)
	check(lost() > once and once >= 0 and #E.workspace.DuelShots:GetChildren() == 0, "the second hits as well (" .. once .. " -> " .. lost() .. ")")
	check(MV.Q_TINK.Charge ~= nil and MV.Q_TINK.Drive[1][3] == 4, "PISTON PUNCH keeps its dash")
	-- VINE HOOK: a clean hit drags them in to arm's length (never past him), a guard or a crouch does not budge
	local pushed
	local function hook(from, stance)
		fresh("ODO", from)
		if stance == "Crouch" then
			foe:SetAttribute("Crouch", true)
		elseif stance == "Block" then
			CombatS.Block(foe, true, -1)
		end
		CombatS.Special(me, 1, 1)
		pushed = nil
		for _ = 1, 30 do
			E.__STEP(1 / 60)
			pushed = pushed or CombatS.Push(foe)
		end
		foe:SetAttribute("Crouch", nil)
		CombatS.Block(foe, false, -1)
		return lost()
	end
	for _, from in ipairs({ 4, 6, 9 }) do
		local hurt = hook(from)
		local to = from + (pushed or 0) * DuelConfig.Combat.PullTime
		check(hurt > 0 and pushed and pushed < 0 and math.abs(to - MV.Q_ODO.Steps[1].Hit.Pull) < 0.3, "VINE HOOK drags them in from " .. from .. " studs (to " .. math.floor(to * 100) / 100 .. ")")
	end
	hook(2)
	check(not pushed or pushed >= 0, "...and never through him")
	check(hook(6, "Crouch") == 0, "...ducked, it goes over them")
	hook(6, "Block")
	check(not pushed or pushed >= 0, "...guarded, it pulls nobody")
	check(MV.Q_ODO.HitStun > DuelConfig.MoveTime(MV.Q_ODO) - MV.Q_ODO.Startup, "...and he is free before they are")
	-- STAFF VAULT: crosses the screen, stops in front of them and sends them far
	fresh("ODO", 3)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.4)
	check(lost() > 0 and (CombatS.Push(foe) or 0) >= 20, "STAFF VAULT kicks them away (" .. lost() .. ", " .. tostring(CombatS.Push(foe)) .. ")")
	-- WORLDROOT: the tree is wood and leaves, and stands on the floor whatever height they are hit at
	check(MV.Ult_ODO.Steps[3].Hit.Look == "Worldroot" and MV.Ult_ODO.Steps[3].Hit.Final, "WORLDROOT ends in the tree")
	-- FIRESTARTER: the smash hurts, then the floor burns: it stays, and hurts whoever is in it once
	fresh("MARLO", 2.6)
	CombatS.Special(me, 1, 1)
	E.__STEP(0.4)
	local smash = lost()
	check(smash > 0 and #zones() == 1 and zones()[1]:GetAttribute("Look") == "Fire", "the smash lands and leaves a fire (" .. smash .. ", " .. #zones() .. ")")
	at(rfoe, zones()[1].Position.X - ox)
	E.__STEP(0.6)
	local burnt = lost()
	check(burnt > smash and #zones() == 1, "standing in the fire burns, and it goes on burning (" .. smash .. " -> " .. burnt .. ")")
	at(rfoe, zones()[1].Position.X - ox)
	E.__STEP(0.6)
	check(lost() <= burnt, "...but each only once")
	E.__STEP(2.5)
	check(#zones() == 0, "the fire dies down by itself")
	-- CURB SLIDE: the slide trips them, the uppercut takes them off the floor
	fresh("MARLO", 2.6)
	CombatS.Special(me, 2, 1)
	E.__STEP(0.3)
	local slid = lost()
	E.__STEP(0.2)
	check(slid > 0 and lost() > slid, "the slide connects, then the uppercut (" .. slid .. " -> " .. lost() .. ")")
	check(MV.E_MARLO.KnockUp >= 20, "...which launches")
	-- (this engine moves nobody: the slide's speed near a foe, step by step, is what keeps the uppercut in reach)
	for _, from in ipairs({ 1.9, 2.8, 4, 6 }) do
		local gap, dt = from, 1 / 60
		for k = 0, math.floor(MV.E_MARLO.Steps[2].At / dt) do
			gap -= env.require(RS.Duels.Moves).Rush("E_MARLO", k * dt, gap) * dt
		end
		check(gap > 1 and gap < MV.E_MARLO.Steps[2].Hit.Reach, "the slide stops in front of them, the uppercut reaches (from " .. from .. ": " .. math.floor(gap * 100) / 100 .. ")")
	end
	-- one use of an ability counts once for missions, however many blows it has
	local follow = 0
	for _, step in ipairs(MV.Q_KODI.Steps) do
		follow += step.Hit.Follow and 1 or 0
	end
	check(follow == 2, "three claws, one ability used")
	-- MESSAGES: Release is checked like the rest
	fresh("TINK", 2.6)
	E.__STEP(0.3)
	send(p1, "Special", 1, 1)
	E.__STEP(0.1)
	send(p1, "Release", "junk", {}, 1e9)
	check(me:GetAttribute("Move") == "Q_TINK", "the owner's release fires the punch; extra arguments are ignored")
	-- MOVER: a blink is not mistaken for a speed cheat
	DuelConfig.Security.MaxSpeed = keepSpeed
	fresh("KAGE", 9)
	E.__STEP(0.3)
	local flags = Sec.Mover.Flags
	CombatS.Special(me, 1, 1)
	E.__STEP(0.5)
	check(Sec.Mover.Flags == flags and hx(rme) > 9, "the server's own blink never trips the movement check")
	-- THE PLAYER'S SIDE: Q held charges, let go it fires; the slow slows the walk
	fresh("TINK", 6)
	E.__STEP(0.3)
	local hum = me:FindFirstChildOfClass("Humanoid")
	InputC.Press("Ability1")
	E.__STEP(0.15)
	check(me:GetAttribute("Move") == "Q_TINK_HOLD", "client: hold Q, it winds up")
	InputC.Release("Ability1")
	E.__STEP(0.05)
	check(me:GetAttribute("Move") == "Q_TINK", "client: let go, it punches")
	E.__STEP(1)
	AbilityS.Slow(me, { Time = 1, Mul = 0.5 })
	E.__STEP(0.05)
	check(math.abs(hum.WalkSpeed - DuelConfig.Move.WalkSpeed * DuelConfig.StatMul(ID.TINK, "Speed") * 0.5) < 0.01, "client: slowed, you walk at half speed (" .. hum.WalkSpeed .. ")")
	-- CPU: uses each ability where it makes sense
	check(SparringS.Fits(ID.VOLT, 2, 8, false, false) and not SparringS.Fits(ID.VOLT, 2, 2, false, false), "CPU: the beam from afar, not up close")
	check(not SparringS.Fits(ID.GRIMHOLD, 1, 2, false, false) and SparringS.Fits(ID.GRIMHOLD, 1, 2, false, true), "CPU: a counter only in answer to an attack")
	check(SparringS.Fits(ID.BRAKKA, 2, 4, true, false) and not SparringS.Fits(ID.BRAKKA, 2, 4, false, false), "CPU: the anti-air for someone in the air")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	DuelConfig.Security.MaxSpeed = keepSpeed
	errors("abilities")
end

-- AUDIO (master plan 11): volume groups, old settings keep their level, stage tracks, ducking, danger layer,
-- defence sounds
do
	local UISoundC = env.require(cfolder.UISound)
	local SettingsC = env.require(cfolder.SettingsScreen)
	local SettingsS = env.require(sfolder.Settings)
	local DuelMusicC = env.require(cfolder.DuelMusic)
	local FxC = env.require(cfolder.Fx)
	check(UISoundC.Group("Hover") == "Ui" and UISoundC.Group("Fight") == "Voice" and UISoundC.Group("Parry") == "Sfx", "sounds sort into MENU, ANNOUNCER and FIGHT volumes")
	local keepS, keepU, keepV = UISoundC.Volume, UISoundC.Volumes.Ui, UISoundC.Volumes.Voice
	SettingsC.Apply({ Sfx = 0.3 })
	check(UISoundC.Volume == 0.3 and UISoundC.Volumes.Ui == 0.3 and UISoundC.Volumes.Voice == 0.3, "an old settings record (one sound level) keeps that level for every group")
	SettingsC.Apply({ Sfx = 0.3, Ui = 0, Voice = 1 })
	check(UISoundC.Volumes.Ui == 0 and UISoundC.Volumes.Voice == 1, "each group has its own level")
	local clean = SettingsS.Clean({ Sfx = 0.5, Ui = 2, Voice = "x" })
	check(clean.Ui == 1 and clean.Voice == nil, "the server checks the new levels")
	SettingsC.Apply({ Sfx = keepS, Ui = keepU, Voice = keepV })
	local box = p1.PlayerGui.DuelMenu.Settings.Stage.Box.Audio
	check(box:FindFirstChild("Btn_Voice") and box:FindFirstChild("Btn_Ui") and box:FindFirstChild("Btn_Music") and box:FindFirstChild("Btn_Sfx"), "SETTINGS > AUDIO: music, fight, announcer and menu sliders")
	-- pitch varies on hits
	local a, b = FxC.HitPitch(0), FxC.HitPitch(8)
	check(a >= 0.94 and a <= 1.06 and b > 1, "hit sounds vary in pitch and rise with the combo")
	local idsOk = true
	for _, t in ipairs({ DuelConfig.Sfx, DuelConfig.Music }) do
		for _, id in pairs(t) do
			idsOk = idsOk and type(id) == "number" and id >= 0 and id % 1 == 0
		end
	end
	do -- the big moments have a sound of their own, and a stand-in until it is uploaded
		local US = env.require(cfolder.UISound)
		local fine = true
		for _, k in ipairs({ "LevelUp", "RankUp", "Mission", "Buy", "Claim", "Found", "Tick" }) do
			local st = DuelConfig.SfxStandIn[k]
			fine = fine and DuelConfig.Sfx[k] ~= nil and st ~= nil and (DuelConfig.Sfx[st[1]] or 0) > 0
		end
		check(fine and US.Group("RankUp") == "Ui" and US.Group("Tick") == "Sfx", "level up, rank up, mission, buy, claim, match found, last seconds: each has a sound")
	end
	check(idsOk and DuelConfig.Sfx.Parry ~= nil and DuelConfig.Music.Danger ~= nil, "every sound key holds an uploaded id, or 0 (silent) until uploaded")
	-- music: a stage with its own track plays it; ultimates duck; low health brings the heartbeat
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "OldWood")
	send(p1, "PartnerMode", "stand")
	E.__STEP(1)
	local MapsM = env.require(RS.Duels.Maps)
	local realMusic = MapsM.Get("OldWood").Music
	MapsM.Get("OldWood").Music = 0
	check(DuelMusicC.Want("Game") == "Battle", "a stage without its own track plays BATTLE")
	MapsM.Get("OldWood").Music = 12345
	check(DuelMusicC.Want("Game") == "Map:OldWood", "a stage with its own track plays it")
	MapsM.Get("OldWood").Music = realMusic
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	dummy:SetAttribute("Action", "attack")
	dummy:SetAttribute("Move", "Ult_VOLT")
	DuelMusicC.Step("Game", 0.1)
	check(DuelMusicC.Ducked, "the music dips while an ultimate plays")
	dummy:SetAttribute("Action", "")
	dummy:SetAttribute("Move", "")
	me:SetAttribute("Health", 10)
	DuelMusicC.Step("Game", 0.1)
	check(DuelMusicC.Danger and not DuelMusicC.Ducked, "low health: the heartbeat layer")
	me:SetAttribute("Health", 100)
	DuelMusicC.Step("Game", 0.1)
	check(not DuelMusicC.Danger, "healthy again: no heartbeat")
	-- stage ambience: the stage's loop under the music in the arena, none on the menus
	local realAmb = MapsM.Get("OldWood").Ambience
	MapsM.Get("OldWood").Ambience = 4242
	DuelMusicC.Step("Game", 0.1)
	local ambS = E.game:GetService("SoundService"):FindFirstChild("Ambience_OldWood")
	check(DuelMusicC.Ambience == "Amb:OldWood" and ambS ~= nil and (ambS.SoundId == "rbxassetid://4242" or ambS.SoundId == "rbxassetid://" .. tostring(realAmb)), "in the arena: the stage's ambience loop plays")
	do -- turned off in SETTINGS and on again: both must come back (the bug: silent for the rest of the visit)
		local UISoundM = env.require(cfolder.UISound)
		local v0, s0 = DuelMusicC.Volume, UISoundM.Volume
		local function loops()
			local on = 0
			for _, s in ipairs(E.game:GetDescendants()) do
				if s.ClassName == "Sound" and s.Looped and s.IsPlaying then
					on += 1
				end
			end
			return on
		end
		DuelMusicC.Volume, UISoundM.Volume = math.max(v0, 0.5), math.max(s0, 0.5)
		for _ = 1, 40 do
			DuelMusicC.Step("Game", 0.1)
		end
		local before = loops()
		DuelMusicC.Volume, UISoundM.Volume = 0, 0
		for _ = 1, 80 do
			DuelMusicC.Step("Game", 0.1)
		end
		local off = loops()
		DuelMusicC.Volume, UISoundM.Volume = 0.5, 0.5
		for _ = 1, 40 do
			DuelMusicC.Step("Game", 0.1)
		end
		check(before >= 2 and off < before and loops() == before, "sound off and on again: music and stage ambience come back (" .. before .. " > " .. off .. " > " .. loops() .. ")")
		DuelMusicC.Volume, UISoundM.Volume = v0, s0
		DuelMusicC.Step("Game", 0.1)
	end
	DuelMusicC.Step("Menu", 0.1)
	check(DuelMusicC.Ambience == nil, "on the menus: no stage ambience")
	MapsM.Get("OldWood").Ambience = realAmb
	-- defence moments play their sound
	dummy:SetAttribute("ParryAt", DuelConfig.Now())
	E.__STEP(0.1)
	check(UISoundC.Last == "Parry", "a parry plays its sound (" .. tostring(UISoundC.Last) .. ")")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("audio")
end

-- SPRITE VIEWER (brief v3 7.4): Studio only; every fighter and animation, stepping, guides, the walk lane
do
	local SV = env.require(cfolder.SpriteViewer)
	local oldV2 = DuelConfig.Art.V2
	DuelConfig.Art.V2 = table.clone(REAL_V2)
	DuelConfig.Art.V2[16] = { Sheets = table.clone(REAL_V2[16].Sheets) }
	env.require(RS.Duels.SpriteSet).Reset()
	SV.Open(true)
	local g = p1.PlayerGui:FindFirstChild("SpriteViewer")
	check(g ~= nil and g.Enabled and SV.State.Fighter == 16, "F7 opens the SPRITE VIEWER on KAGE")
	local s = SV.State
	SV.Pick(16, "J1")
	s.Playing = false
	s.Frame = 1
	SV.Step(0)
	local n = #SV.Def().Frames
	SV.StepFrame(1)
	check(s.Frame == 2, "STEP goes one frame on")
	SV.StepFrame(-2)
	check(s.Frame == n, "and wraps round backwards")
	SV.Step(0)
	local art = g.Panel.Stage.Art
	check(art.Size.X.Offset % 128 == 0 and art.Size.X.Offset == art.Size.Y.Offset, "drawn at a whole-number scale (" .. art.Size.X.Offset / 128 .. "x)")
	check(math.abs((g.Panel.Stage.Baseline.Position.Y.Offset - art.Position.Y.Offset) - art.Size.Y.Offset * 121 / 128) < 1.01, "the baseline guide sits just under row 120")
	s.Onion = true
	SV.Step(0)
	check(g.Panel.Stage.Onion.Visible, "ONION SKIN shows the frame before")
	local seen = true
	for f = 1, #DuelConfig.Roster do
		SV.Pick(f)
		for _, name in ipairs(SV.Names()) do
			SV.Pick(f, name)
			for _ = 1, #SV.Def().Frames do
				SV.StepFrame(1)
				SV.Step(0)
			end
			if art.ImageRectSize.Y ~= 128 then
				seen = false
				print("  viewer: " .. f .. " " .. name .. " " .. tostring(art.ImageRectSize))
			end
		end
	end
	check(seen, "every animation of all 17 fighters steps through")
	SV.Pick(16, "walkA")
	s.Playing, s.Walk = true, true
	local x0 = s.Lane
	for _ = 1, 30 do
		SV.Step(1 / 60)
	end
	check(math.abs(s.Lane - x0 - s.Speed / 2) < 0.02, "WALK TEST: the floor passes at the real walking speed")
	SV.SheetId(16, 1, "12345")
	check(DuelConfig.Art.V2[16].Sheets[1] == 12345, "a new sheet id can be tried without restarting")
	SV.Reload()
	SV.Open(false)
	DuelConfig.Art.V2 = oldV2
	env.require(RS.Duels.SpriteSet).Reset()
	check(not g.Enabled, "and closes")
	errors("sprite viewer")
end

-- TRAINING TOOLS (master plan 3.6): partner guard settings, infinite meter, input history, frame data, hitboxes
do
	local FD = env.require(RS.Duels.FrameData)
	local TP = env.require(cfolder.TrainingPanel)
	local InputC = env.require(cfolder.Input)
	local Spar = env.require(sfolder.Sparring)
	local j1 = FD.Of("J1")
	check(j1 and j1.Startup == 5 and j1.Active == 3 and j1.Recovery == 8 and j1.Total == 16, "J1 frame data comes from the move numbers (5 / 3 / 8)")
	check(j1.OnHit == 12 and j1.OnBlock == -1, "J1 advantage: +12 on hit, -1 on block (" .. tostring(j1.OnHit) .. " / " .. tostring(j1.OnBlock) .. ")")
	check(FD.Of("Ult_GANTO").Damage == 3 * 6 + 16 and FD.Of("Ult_SEIRYU").Projectile and FD.Of("Q_NYX").Projectile, "multi-hit damage adds up; projectiles are marked")
	check(FD.Of("Nope") == nil and FD.Text("Nope") == "" and FD.Sign(3) == "+3" and FD.Sign(-2) == "-2", "unknown moves show nothing; signs read +3 / -2")
	for name in pairs(DuelConfig.Moves) do
		local d = FD.Of(name)
		check(d.Startup >= 1 and d.Active >= 1 and d.Recovery >= 1 and string.find(FD.Text(name), "STARTUP"), name .. ": readable frame data")
	end
	-- the partner's guard settings
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	for _, mode in ipairs(DuelConfig.Ai.Modes) do
		send(p1, "PartnerMode", mode)
		check(dummy:GetAttribute("CpuMode") == mode and DuelConfig.Ai.ModeNames[mode] ~= nil, "CPU mode " .. mode .. " is accepted and named")
	end
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function calm()
		E.__STEP(1.5)
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
		E.__STEP(0.05)
	end
	-- BLOCK AFTER HIT: the first hit lands, then the guard goes up for the rest of the string
	send(p1, "PartnerMode", "guardafter")
	calm()
	local hitWas = dummy:GetAttribute("HitAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("HitAt") or 0) > hitWas, "BLOCK AFTER HIT: the first hit gets through")
	E.__STEP(0.5)
	check(dummy:GetAttribute("Action") == "block", "BLOCK AFTER HIT: then it guards (" .. tostring(dummy:GetAttribute("Action")) .. ")")
	E.__STEP(1.5)
	check((dummy:GetAttribute("Action") or "") == "", "BLOCK AFTER HIT: it lets go once you stop")
	-- BLOCK RANDOM: decided per attack (forced here to always, then never)
	send(p1, "PartnerMode", "guardrandom")
	local keep = Spar.RandomGuard
	Spar.RandomGuard = 1
	calm()
	local blockedWas = dummy:GetAttribute("BlockedAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("BlockedAt") or 0) > blockedWas, "BLOCK RANDOM: a roll to block blocks the attack")
	Spar.RandomGuard = 0
	calm()
	E.__STEP(1)
	hitWas = dummy:GetAttribute("HitAt") or 0
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check((dummy:GetAttribute("HitAt") or 0) > hitWas, "BLOCK RANDOM: a roll not to block lets it land")
	Spar.RandomGuard = keep
	send(p1, "PartnerMode", "stand")
	-- INFINITE METER (the server's), only in TRAINING, only with real arguments
	send(p1, "TrainingOption", "InfiniteMeter", "yes")
	send(p1, "TrainingOption", "Health", true)
	check(me:GetAttribute("InfMeter") == nil and me:GetAttribute("Health") ~= true, "bad training options are ignored")
	send(p1, "TrainingOption", "InfiniteMeter", true)
	me:SetAttribute("Meter", 0)
	E.__STEP(0.1)
	check(me:GetAttribute("InfMeter") == true and me:GetAttribute("Meter") == CB.MeterMax, "INFINITE METER keeps the meter full")
	send(p1, "TrainingOption", "InfiniteMeter", false)
	check(me:GetAttribute("InfMeter") == nil, "and turns off")
	-- the read-outs (this machine)
	local hud = p1.PlayerGui:FindFirstChild("DuelHud")
	check(TP.Active(), "TRAINING shows the training read-outs")
	InputC.Press("Light")
	InputC.Release("Light")
	InputC.Press("Dodge")
	InputC.Release("Dodge")
	local h = InputC.History()
	check(h[#h].Action == "Dodge" and h[#h - 1].Action == "Light" and #h <= 12, "presses go into the input history (newest last, at most 12)")
	me:SetAttribute("Move", "J1")
	me:SetAttribute("Action", "attack")
	me:SetAttribute("ActionAt", DuelConfig.Now())
	TP.Step(os.clock())
	local panel = hud.TrainingPanel
	check(panel.Visible and string.find(panel.Inputs.Line1.Text, "DASH") and string.find(panel.Inputs.Line2.Text, "LIGHT"), "INPUTS: newest press on top (" .. panel.Inputs.Line1.Text .. ")")
	check(string.find(panel.Frames.Body.Text, "STARTUP 5") and string.find(panel.Frames.Body.Text, "ON BLOCK %-1"), "FRAME DATA shows the move you used (" .. panel.Frames.Body.Text .. ")")
	dummy:SetAttribute("BlockedAt", DuelConfig.Now() + 0.01)
	TP.Step(os.clock())
	check(panel.Frames.Result.Text == "BLOCKED", "and how it ended: BLOCKED (" .. panel.Frames.Result.Text .. ")")
	-- hitboxes: off by default; on, a box the size of the move's reach while it can still land
	check(TP.Hitboxes == false, "hitboxes start off")
	TP.Hitboxes = true
	TP.Step(os.clock())
	local boxPart
	for _, c in ipairs(E.workspace:GetChildren()) do
		if c.Name == "Hitbox" and c.Transparency < 1 then
			boxPart = c
		end
	end
	local want = env.require(RS.Duels.Boxes).Hit(me:GetAttribute("FighterId"), "J1", me:GetAttribute("Face"), me:GetAttribute("Skin"))
	check(boxPart and math.abs(boxPart.Size.X - (want.R - want.L)) < 1e-6 and math.abs(boxPart.Size.Y - (want.T - want.B)) < 1e-6, "HITBOXES: the server's own box over the swing")
	local bodies = 0
	for _, c in ipairs(E.workspace:GetChildren()) do
		bodies += c.Name == "Hurtbox" and c.Transparency < 1 and 1 or 0
	end
	check(bodies == 2, "and a body box on each fighter")
	me:SetAttribute("Action", "")
	me:SetAttribute("Move", "")
	TP.Step(os.clock())
	local live = 0
	for _, c in ipairs(E.workspace:GetChildren()) do
		live += c.Name == "Hitbox" and c.Transparency < 1 and 1 or 0
	end
	check(live == 0, "the box goes when the swing ends")
	TP.Hitboxes = false
	-- the pause menu fits the training rows
	Menu.LayoutPause(true)
	local box = hud.PauseMenu.Box
	local last = 0
	for _, n in ipairs({ "Btn_CPUMODE", "Btn_INFINITEMETER", "Btn_TRAININGDATA", "Btn_HITBOXES", "Btn_QUITTOMENU" }) do
		local b = box:FindFirstChild(n)
		check(b and b.Visible, "TRAINING pause menu: " .. n)
		last = math.max(last, b and b.AbsolutePosition.Y + b.AbsoluteSize.Y or 0)
	end
	check(last > 0 and last <= box.AbsolutePosition.Y + box.AbsoluteSize.Y, "every row fits in the box (" .. last .. ")")
	click(box.Btn_INFINITEMETER)
	check(me:GetAttribute("InfMeter") == true and string.find(box.Btn_INFINITEMETER.Label.Text, "ON"), "INFINITE METER from the pause menu")
	click(box.Btn_INFINITEMETER)
	click(box.Btn_TRAININGDATA)
	TP.Step(os.clock())
	check(not panel.Visible, "TRAINING DATA: OFF hides the read-outs")
	click(box.Btn_TRAININGDATA)
	Menu.LayoutPause(false)
	check(not box.Btn_INFINITEMETER.Visible, "outside TRAINING those rows hide")
	-- SWAP FIGHTER: training only, a new fighter in place (same instance, same partner, options kept)
	Menu.LayoutPause(true)
	check(box.Btn_SWAPFIGHTER.Visible, "TRAINING pause menu: SWAP FIGHTER")
	send(p1, "TrainingOption", "InfiniteMeter", true)
	local matchWas, cur = p1:GetAttribute("MatchId"), p1:GetAttribute("Fighter")
	local other = cur % #DuelConfig.Roster + 1
	E.__STEP(DuelConfig.PickCooldown + 0.1)
	Menu.Pause(true, true)
	click(box.Btn_SWAPFIGHTER)
	E.__STEP(0.8)
	check(Menu.Current == "Select" and Menu.Screens.Select.Intent == "trainswap", "SWAP FIGHTER opens the fighter picker")
	Menu.Picked(other, "trainswap")
	E.__STEP(0.2)
	local nb = p1.Character
	check(Menu.Current == "Game" and nb and nb ~= me and nb:GetAttribute("FighterId") == other and p1:GetAttribute("MatchId") == matchWas, "the new fighter appears in the same training match")
	check(dummy.Parent ~= nil and MM.Cpu(MM.Of(p1)) == dummy and MM.Of(p1).Kind == "training", "the partner stays")
	check(nb:GetAttribute("InfMeter") == true, "training options carry over to the new fighter")
	send(p1, "TrainSwap", "x")
	send(p1, "TrainSwap", 999)
	check(p1.Character == nb, "bad swaps are ignored")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("training tools")
end

-- BEATEN = LYING DOWN, for every fighter: the last frame is low and wide in the art itself
do
	local V2was = DuelConfig.Art.V2
	DuelConfig.Art.V2 = REAL_V2
	local SSd = env.require(RS.Duels.SpriteSet)
	SSd.Reset()
	for n, r in ipairs(DuelConfig.Roster) do
		local set = SSd.For(n)
		local d = set.Anims.downed
		local last = d and d.Frames[#d.Frames]
		local how = DuelConfig.Art.Downed[n]
		local src = set.Anims[how and how.Knockdown and "knockdown" or "defeat"]
		local lie = src.Frames[#src.Frames]
		check(set.V == 2 and last and last[1] == lie[1] and last[2] == lie[2] and not d.Loop, r.Name .. " beaten: ends lying on the floor")
	end
	local own = { Frames = { { 1, 1 } } }
	local k = SSd.Sheet2.Fighters[2].Anims
	k.downed = own
	SSd.Reset()
	check(SSd.For(2).Anims.downed == own, "a fighter with a downed strip of their own uses it")
	k.downed = nil
	local _, off, size = SSd.Rect(SSd.For(3), { Frames = { { 1, 0, true } } }, 1, false)
	check(size.X == -128 and off.X == 128, "one frame can be turned round")
	DuelConfig.Art.V2 = V2was
	SSd.Reset()
end
-- THE BIG PICTURES: used once uploaded, mirrored on the right, never over a skin or for one not drawn yet
do
	local Cs, Scn = env.require(cfolder.Cutscene), env.require(cfolder.Scenes)
	local own = DuelConfig.Art.Pictures[16]
	local was, wasMissing = own.Id, own.Missing
	own.Id, own.Missing = 0, { "Hurt" }
	local without = DuelConfig.Art.Pictures[3] -- (GANTO stands in for a fighter who has none)
	local withoutWas = without.Id
	without.Id = 0
	local gui = E.Instance.new("Frame")
	local function bind(def, ctx, t)
		local sc = Cs.Build(gui, def, 50)
		Cs.Bind(sc, ctx)
		Cs.At(sc, t)
		return sc.By
	end
	local function seen(f)
		return f.Visible and f.ImageTransparency < 1
	end
	local function ult(id, side, skin, t)
		return bind(Scn.Ultimate, { Id = id, Side = side, Skin = skin, Name = "X", Who = "Y", Accent = E.Color3.new(1, 1, 1), C1 = E.Color3.new(1, 1, 1), C2 = E.Color3.new(1, 1, 1), Motif = "Shadow", Motion = env.require(cfolder.Fx).UltMotions.rise, Middle = function() return 0 end, Dir = -side, Total = function() return 0 end, X1 = 0, X2 = 0, Blows = {}, Final = 3, Len = 4 }, t)
	end
	local by = ult(16, -1, nil, 1)
	check(seen(by.Bust) and not seen(by.BigBust), "big pictures not uploaded: the ultimate shows the small face")
	own.Id = 777
	by = ult(16, -1, nil, 1)
	check(seen(by.BigBust) and not seen(by.Bust) and by.BigBust.Image == "rbxassetid://777" and by.BigBust.ImageRectSize.X == 256, "uploaded: KAGE's own bust")
	by = ult(16, 1, nil, 0.4)
	check(seen(by.BigEyes) and not seen(by.Eyes) and by.BigEyes.ImageRectSize.X == -256 and by.BigEyes.ImageRectOffset.X == 256, "...and his eyes, mirrored on the right")
	by = ult(3, -1, nil, 1)
	check(seen(by.Bust) and not seen(by.BigBust), "a fighter without big pictures keeps theirs")
	local kodi = DuelConfig.Art.Pictures[1]
	local kodiWas = kodi.Id
	kodi.Id = 778
	by = ult(1, -1, nil, 1)
	check(seen(by.BigBust) and by.BigBust.Image == "rbxassetid://778", "...KODI's own too, once her pictures are uploaded")
	kodi.Id = kodiWas
	local volt = DuelConfig.Art.Pictures[2]
	local voltWas = volt.Id
	volt.Id = 0
	check(DuelConfig.Picture(2, "Bust") == nil, "VOLT's pictures not uploaded: his small face stays")
	volt.Id = 779
	check(DuelConfig.Picture(2, "Bust") == 779 and DuelConfig.Picture(2, "Hurt") == 779 and DuelConfig.Picture(2, "Card") == 779, "...and all his own once they are")
	volt.Id = voltWas
	local nyx = DuelConfig.Art.Pictures[8]
	local nyxWas = nyx.Id
	nyx.Id = 0
	check(DuelConfig.Picture(8, "Bust") == nil, "NYX's pictures not uploaded: his small face stays")
	nyx.Id = 780
	check(DuelConfig.Picture(8, "Bust") == 780 and DuelConfig.Picture(8, "Full") == 780 and DuelConfig.Picture(8, "Eyes") == 780, "...and all his own once they are")
	nyx.Id = nyxWas
	local rime = DuelConfig.Art.Pictures[9]
	local rimeWas = rime.Id
	rime.Id = 0
	check(DuelConfig.Picture(9, "Bust") == nil, "RIME's pictures not uploaded: the small face stays")
	rime.Id = 781
	check(DuelConfig.Picture(9, "Bust") == 781 and DuelConfig.Picture(9, "Hurt") == 781 and DuelConfig.Picture(9, "Eyes") == 781, "...and the big ones once they are")
	rime.Id = rimeWas
	local tink = DuelConfig.Art.Pictures[11]
	local tinkWas = tink.Id
	tink.Id = 0
	check(DuelConfig.Picture(11, "Bust") == nil, "TINK's pictures not uploaded: the small face stays")
	tink.Id = 782
	check(DuelConfig.Picture(11, "Bust") == 782 and DuelConfig.Picture(11, "Hurt") == 782 and DuelConfig.Picture(11, "Eyes") == 782, "...and the big ones once they are")
	tink.Id = tinkWas
	local seiryu = DuelConfig.Art.Pictures[6]
	local seiryuWas = seiryu.Id
	seiryu.Id = 0
	check(DuelConfig.Picture(6, "Bust") == nil, "SEIRYU's pictures not uploaded: the small face stays")
	seiryu.Id = 784
	check(DuelConfig.Picture(6, "Bust") == 784 and DuelConfig.Picture(6, "Hurt") == 784 and DuelConfig.Picture(6, "Eyes") == 784, "...and all five once they are")
	seiryu.Id = seiryuWas
	local pip = DuelConfig.Art.Pictures[13]
	local pipWas = pip.Id
	pip.Id = 0
	check(DuelConfig.Picture(13, "Bust") == nil, "PIP's pictures not uploaded: the small face stays")
	pip.Id = 786
	check(DuelConfig.Picture(13, "Bust") == 786 and DuelConfig.Picture(13, "Hurt") == 786 and DuelConfig.Picture(13, "Eyes") == 786, "...and all five once they are")
	pip.Id = pipWas
	local marlo = DuelConfig.Art.Pictures[7]
	local marloWas = marlo.Id
	marlo.Id = 0
	check(DuelConfig.Picture(7, "Bust") == nil, "MARLO's pictures not uploaded: the small face stays")
	marlo.Id = 787
	check(DuelConfig.Picture(7, "Bust") == 787 and DuelConfig.Picture(7, "Hurt") == 787 and DuelConfig.Picture(7, "Eyes") == 787, "...and all five once they are")
	marlo.Id = marloWas
	local vesper = DuelConfig.Art.Pictures[17]
	local vesperWas = vesper.Id
	vesper.Id = 0
	check(DuelConfig.Picture(17, "Bust") == nil, "VESPER's pictures not uploaded: the small face stays")
	vesper.Id = 785
	check(DuelConfig.Picture(17, "Bust") == 785 and DuelConfig.Picture(17, "Hurt") == 785 and DuelConfig.Picture(17, "Eyes") == 785, "...and all five once they are")
	vesper.Id = vesperWas
	local ganto = DuelConfig.Art.Pictures[3]
	local gantoWas = ganto.Id
	ganto.Id = 0
	check(DuelConfig.Picture(3, "Bust") == nil, "GANTO's pictures not uploaded: his small face stays")
	ganto.Id = 783
	check(DuelConfig.Picture(3, "Bust") == 783 and DuelConfig.Picture(3, "Hurt") == 783 and DuelConfig.Picture(3, "Card") == 783, "...and all his own once they are")
	ganto.Id = gantoWas
	local skin
	for id, it in pairs(DuelConfig.ShopById) do
		if it.Kind == "Skin" and it.Fighter == 16 and DuelConfig.Cosmetics.Uploaded(it) then
			skin = id
		end
	end
	check(skin and DuelConfig.Picture(16, "Bust", skin) == nil and DuelConfig.Picture(16, "Bust") == 777, "a skin is never shown in his first clothes (" .. tostring(skin) .. ")")
	check(DuelConfig.Picture(16, "Hurt") == nil, "a picture that is not drawn is left out")
	by = bind(Scn.Ko, { Text = "K.O.", Sub = "", Winner = { Id = 16, Side = 1 }, Loser = { Id = 3, Side = -1 } }, 1.5)
	check(seen(by.Winner) and by.Winner.Position.X.Scale > 0.5 and not seen(by.Loser), "K.O.: the winner's portrait in their own corner; none for a fighter without one")
	own.Missing = nil
	by = bind(Scn.Time, { Text = "TIME", Sub = "", Winner = { Id = 3, Side = 1 }, Loser = { Id = 16, Side = -1 } }, 1.5)
	check(seen(by.Loser) and by.Loser.Position.X.Scale < 0.5 and by.Loser.ImageRectOffset.X == 512 and not seen(by.Winner), "...and the loser's worn-out one in theirs")
	by = bind(Scn.Draw, { Text = "DRAW", Sub = "" }, 1.5)
	check(not seen(by.Winner) and not seen(by.Loser), "a draw shows nobody's")
	-- VERSUS on a wide window and a tall one: the cards keep their shape, KAGE's picture fills his, the rest reach the edges
	own.Id = 777
	local P1, P2 = {}, {}
	for k, id in ipairs({ 16, 3 }) do
		local r = DuelConfig.Roster[id]
		local o = k == 1 and P1 or P2
		o.Id, o.Name, o.Title, o.Accent, o.Dark, o.Who, o.Motif, o.C1, o.C2 = id, r.Name, r.Title, r.Accent, r.Accent, "X", r.Kit.UltFx, r.Kit.UltColor, r.Kit.UltColor2
	end
	gui.Parent = p1.PlayerGui.DuelScenes
	for _, size in ipairs({ { 1920, 1080 }, { 2079, 945 }, { 1024, 768 } }) do
		E.__VIEWPORT(size[1], size[2])
		gui.Size = E.UDim2.fromOffset(size[1], size[2])
		by = bind(Scn.Versus, { P = { P1, P2 }, Map = "M" }, 2.6)
		local plate, card, two = by.Plate1.AbsoluteSize, by.Card1.AbsoluteSize, by.Plate2
		local at = size[1] .. "x" .. size[2] .. ": "
		check(math.abs(plate.X / plate.Y - 196 / 62) < 0.02 and card.Y > plate.Y * 0.97, at .. "a name card keeps its shape")
		check(two.AbsolutePosition.X > size[1] / 2 and two.AbsolutePosition.X + two.AbsoluteSize.X <= size[1], at .. "the enemy's card is on the screen")
		check(by.Half1.Size.Y.Scale > 1.6 and by.Half2.AbsoluteSize.X > size[1] * 0.6, at .. "both colours still reach the edges")
		check(seen(by.Card1) and not seen(by.CardFace1) and seen(by.CardFace2) and not seen(by.Card2), at .. "no card is empty: a picture, or the portrait until one is drawn")
	end
	E.__VIEWPORT(1920, 1080)
	own.Id, own.Missing = was, wasMissing
	without.Id = withoutWas
	check(DuelConfig.Picture(3, "Bust") == withoutWas and withoutWas ~= 0, "GANTO's own pictures are on")
	gui:Destroy()
end
do -- BIG WORDS in blocks (PixelWord): past Roblox's largest text size, whole pixels, nothing drawn outside its box
	local PW = env.require(cfolder.PixelWord)
	local list, W, H = PW.Blocks("FINAL ROUND")
	local inside, body = true, 0
	for _, b in ipairs(list) do
		inside = inside and b.X >= 0 and b.Y >= 0 and b.X + b.W <= W and b.Y + b.H <= H
		body += b.Tone > 0 and b.W * b.H or 0
	end
	check(inside and body > 200 and #list < 260 and H == 10, "a big word: its blocks stay in its box, few of them (" .. #list .. ")")
	local host = E.Instance.new("Frame")
	host.Size = E.UDim2.fromOffset(500, 203)
	host.Parent = E.Instance.new("ScreenGui", p1.PlayerGui)
	local w = PW.New(host, 3)
	w:Set("VS", DuelConfig.Ui.Gold)
	check(w.Cell == 20 and w.Box.Size.X.Offset == w.W * 20 and w.Box.Block.Size.X.Offset % 20 == 0, "VS is drawn 140 pixels tall, in whole pixels")
	w:Set("K.O.", DuelConfig.Ui.Red)
	host.Size = E.UDim2.fromOffset(40, 30)
	w:Fit()
	check(w.Cell == 1, "and small on a small box")
	host.Parent:Destroy()
	local Scn, Cut = env.require(cfolder.Scenes), env.require(cfolder.Cutscene)
	local gui = E.Instance.new("ScreenGui", p1.PlayerGui)
	local s = Cut.Build(gui, Scn.Round, 40)
	Cut.Bind(s, { Text = "ROUND 1" })
	Cut.At(s, DuelConfig.Rounds.IntroTime - 0.2)
	check(s.By.Banner.Word.Block.BackgroundTransparency == 0 and s.By.Seal.Visible, "ROUND 1 stays solid until it leaves, on its red seal")
	gui:Destroy()
end
-- FEEL (master plan 3.5): hit-stop by kind of hit; COUNTER, PUNISH and FIRST HIT callouts
do
	local CombatS = env.require(sfolder.Combat)
	local HS = CB.HitStops
	local MV = DuelConfig.Moves
	check(CombatS.HitStopOf(MV.J1) == HS.Light and CombatS.HitStopOf(MV.Launch) == HS.Heavy and CombatS.HitStopOf(MV.Q_VOLT) == HS.Special, "hit-stop: light < special < heavy")
	check(CombatS.HitStopOf(MV.Q_NYX.Steps[1].Shot) == HS.Shot and CombatS.HitStopOf(MV.J3) == HS.Final and CombatS.HitStopOf({ Throw = true }) == HS.Throw and CombatS.HitStopOf({ Ultimate = true }) == HS.UltFinal, "shots, finishers, throws and the ultimate's last blow each have their own")
	check(HS.Light < HS.Heavy and HS.Heavy < HS.UltFinal and HS.UltFinal <= HS.Ko, "the bigger the blow, the longer the stop")
	-- FRAME DATA AUDIT: every chain and cancel is a TRUE combo (the next blow lands before the stun from the
	-- last one ends), even pressed 0.15 s late; light hits are only a little unsafe
	-- on block, never so much that a blocked jab loses to everything
	local slow = 1
	local function stunEnd(m)
		return m.Startup + m.HitStun + CombatS.HitStopOf(m)
	end
	for _, pair in ipairs({ { "J1", "J2" }, { "J2", "J3" }, { "J1", "Launch" }, { "J2", "Launch" }, { "J2", "Q_VOLT" }, { "J2", "Q_GANTO" }, { "J2", "E_BRAKKA" }, { "J2", "Q_NYX" }, { "J2", "E_TINK" }, { "Air", "Air2" }, { "Air", "Spike" }, { "Air2", "Spike" } }) do
		local a, b = MV[pair[1]], MV[pair[2]]
		local earliest = (a.Startup + a.Active - 0.02) * slow
		local lands = earliest + 0.15 + b.Startup * slow + (b.Shot and 3 / b.Shot.Speed or 0)
		check(lands < stunEnd(a), "true combo: " .. pair[1] .. " into " .. pair[2] .. string.format(" (%.2f s spare)", stunEnd(a) - lands))
	end
	for _, n in ipairs({ "J1", "J2" }) do
		local m = MV[n]
		local adv = (m.Startup + CB.Block.Stun) - DuelConfig.MoveTime(m) * slow
		check(adv > -0.12, n .. " on block: at most a little unsafe" .. string.format(" (%.2f s)", adv))
	end
	-- the super flash plus what is left of the wind-up still beats the stun of a J2 it cancels from
	for name, _ in pairs(DuelConfig.Ultimates) do
		local m = MV["Ult_" .. name]
		local first = m.Steps[1].At
		check(first - CB.UltFreeze >= CB.UltReact, name .. ": the first threat comes at least a reaction after the flash")
	end
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	send(p1, "PartnerMode", "stand")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local ox = p1:GetAttribute("MatchX")
	local rme, rdu = me.HumanoidRootPart, dummy.HumanoidRootPart
	local function fresh()
		E.__STEP(1.5)
		CombatS.Setup(me, true)
		CombatS.Setup(dummy, true)
		for _, pair in ipairs({ { rme, -2 }, { rdu, 0.5 } }) do
			pair[1].CFrame = E.CFrame.new(ox + pair[2], DuelConfig.RootHeight(), 0)
			pair[1].AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
		end
		E.__STEP(0.05)
	end
	local hudF = p1.PlayerGui:FindFirstChild("DuelHud")
	local CombatHudC = env.require(cfolder.CombatHud)
	local function call()
		CombatHudC.Step(os.clock(), 1 / 60)
		return hudF.Top["Call" .. (me:GetAttribute("Slot") or 1)].Text
	end
	do -- the hit-stop holds the blow, not the picture before it
		fresh()
		E.__STEP(0.3)
		local FV = env.require(cfolder.FighterView)
		local view = FV.Of(dummy)
		local before, was = view and view.LastI, dummy:GetAttribute("HitAt")
		local light = HS.Light
		HS.Light = 0.2 -- (longer than the test's own steps)
		send(p1, "Attack", 1)
		for _ = 1, 30 do
			E.__STEP(1 / 60)
			if dummy:GetAttribute("HitAt") ~= was then
				break
			end
		end
		E.__STEP(1 / 60)
		local first = view and view.LastI
		local hurt = false
		for _, f in ipairs(view and view.Char.Anims.hurt.Frames or {}) do
			hurt = hurt or first == view.Char.Start + f - 1 or first == view.Char.Start + f - 1 + view.Char.Count
		end
		check(view and dummy:GetAttribute("HitAt") ~= was and hurt, "the moment a blow lands the victim is seen hurt, not standing (" .. tostring(before) .. " -> " .. tostring(first) .. ")")
		local held = true
		for _ = 1, 4 do
			E.__STEP(1 / 60)
			if DuelConfig.Now() - (dummy:GetAttribute("HitAt") or 0) < 0.19 then
				held = held and view and view.LastI == first
			end
		end
		HS.Light = light
		check(held, "...and that picture is held through the hit-stop")
		local soft = dummy:GetAttribute("HitHard")
		E.__STEP(1)
		fresh()
		send(p1, "Heavy", 1)
		E.__STEP(MV.Heavy.Startup + 0.1)
		check(soft == false and dummy:GetAttribute("HitHard") == true, "a light hit only flinches; a heavy one throws them back")
		E.__STEP(1.2)
	end
	-- FIRST HIT, then never again that round
	fresh()
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	local first = me:GetAttribute("FirstHitAt")
	check(first ~= nil and me:GetAttribute("HitStop") == HS.Light and dummy:GetAttribute("HitStop") == HS.Light, "the round's first clean hit is marked; a light hit stops " .. HS.Light .. " s")
	check(call() == "FIRST HIT!", "FIRST HIT! on the HUD (" .. call() .. ")")
	E.__STEP(0.6)
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check(me:GetAttribute("FirstHitAt") == first, "only the first hit of the round")
	-- COUNTER: hit them while they wind up a heavy (and that beats FIRST HIT when both happen at once)
	fresh()
	local stunWas
	local heavyOk = CombatS.Heavy(dummy, -1)
	local dAct, dMove = dummy:GetAttribute("Action"), dummy:GetAttribute("Move")
	E.__STEP(0.02)
	send(p1, "Attack", 1)
	E.__STEP(0.11)
	check(me:GetAttribute("CounterAt") ~= nil and me:GetAttribute("PunishAt") == nil, "a hit during their wind-up is a COUNTER (" .. tostring(heavyOk) .. " " .. tostring(dAct) .. " " .. tostring(dMove) .. " hit " .. tostring(dummy:GetAttribute("HitAt")) .. ")")
	check(math.abs((me:GetAttribute("HitStop") or 0) - (HS.Light + CB.Counter.Stop)) < 1e-6, "a counter stops a little longer")
	check(call() == "COUNTER!", "COUNTER! wins over FIRST HIT! (" .. call() .. ")")
	-- the counter's stagger is longer: still reeling after a normal J1 hitstun would have ended
	-- step until a plain J1's stagger would be over: a counter's is still going
	while DuelConfig.Now() - (dummy:GetAttribute("HitAt") or 0) < MV.J1.HitStun + 0.04 do
		E.__STEP(1 / 60)
	end
	check(dummy:GetAttribute("Action") == "hurt", "and staggers them longer (" .. tostring(dummy:GetAttribute("Action")) .. ")")
	-- PUNISH: hit them in their follow-through (here, a swing the wrong way)
	fresh()
	local af = DuelConfig.Combat.AutoFace
	DuelConfig.Combat.AutoFace = nil -- (so the dummy really swings the wrong way)
	CombatS.Attack(dummy, 1)
	DuelConfig.Combat.AutoFace = af
	E.__STEP(MV.J1.Startup + MV.J1.Active + 0.01)
	send(p1, "Attack", 1)
	E.__STEP(0.12)
	check(me:GetAttribute("PunishAt") ~= nil, "a hit in their follow-through is a PUNISH")
	-- a blocked hit is none of these
	fresh()
	CombatS.Block(dummy, true)
	E.__STEP(0.05)
	first = me:GetAttribute("FirstHitAt")
	send(p1, "Attack", 1)
	E.__STEP(0.2)
	check(dummy:GetAttribute("BlockedAt") ~= nil and me:GetAttribute("FirstHitAt") == first, "a blocked hit is not the first hit")
	CombatS.Block(dummy, false)
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("feel")
end

-- ACCESSIBILITY (master plan 11): reduce flashes, block toggle, large text, colour-safe P1 / P2 tags,
-- one-handed keys; all saved with the settings (NEEDS THE SECTION ABOVE: a client that has fought)
do
	local SettingsC = env.require(cfolder.SettingsScreen)
	local SettingsS = env.require(sfolder.Settings)
	local KitC = env.require(cfolder.UIKit)
	local InputC = env.require(cfolder.Input)
	local clean = SettingsS.Clean({ ReduceFlash = true, BlockToggle = "yes", LargeText = false, SafeColors = 1 })
	check(clean.ReduceFlash == true and clean.LargeText == false and clean.BlockToggle == nil and clean.SafeColors == nil, "the server keeps the access switches only as true / false")
	SettingsC.Apply({ Sfx = 0.5 })
	check(not KitC.ReduceFlash and not InputC.BlockToggle and not KitC.LargeText and not KitC.SafeColors, "an older settings record leaves every access switch off")
	SettingsC.Apply({ ReduceFlash = true, BlockToggle = true, LargeText = true, SafeColors = true })
	local snap = SettingsC.Snapshot()
	check(snap.ReduceFlash and snap.BlockToggle and snap.LargeText and snap.SafeColors, "the switches load and are saved again")
	-- flashes
	check(KitC.flash(0) == 0.75 and KitC.flash(0.9) == 0.9, "REDUCE FLASHES: a full-screen flash is never more than a quarter strong")
	-- large text
	local probe = KitC.text(p1.PlayerGui, { Name = "A11yProbe", Text = "A LONG LINE IN A SMALL BOX", Size = E.UDim2.fromOffset(70, 40) })
	check(probe.TextSize >= KitC.MinText, "LARGE TEXT: labels never shrink below " .. KitC.MinText .. " px")
	SettingsC.Apply({ LargeText = false })
	check(probe.TextSize < KitC.MinText, "and back off again for labels already on screen")
	probe:Destroy()
	-- block toggle
	InputC.Press("Block")
	InputC.Release("Block")
	check(InputC.BlockHeld(), "BLOCK: TOGGLE keeps the guard up after the key is let go")
	InputC.Press("Block")
	InputC.Release("Block")
	check(not InputC.BlockHeld(), "a second press lowers it")
	InputC.Press("Block")
	InputC.Release("Block")
	InputC.SetEnabled(false)
	InputC.SetEnabled(true)
	check(not InputC.BlockHeld(), "a menu over the fight drops a toggled guard")
	SettingsC.Apply({ BlockToggle = false })
	InputC.Press("Block")
	InputC.Release("Block")
	check(not InputC.BlockHeld(), "BLOCK: HOLD again")
	-- the ACCESS tab
	local box = p1.PlayerGui.DuelMenu.Settings.Stage.Box
	check(box:FindFirstChild("Tab_ACCESS") and box.Access:FindFirstChild("Btn_ReduceFlash") and box.Access:FindFirstChild("Btn_BlockToggle") and box.Access:FindFirstChild("Btn_LargeText") and box.Access:FindFirstChild("Btn_SafeColors"), "SETTINGS > ACCESS lists the switches")
	click(box.Tab_ACCESS)
	check(box.Access.Visible and not box.Audio.Visible, "the ACCESS tab opens")
	local was = KitC.ReduceFlash
	click(box.Access.Btn_ReduceFlash)
	check(KitC.ReduceFlash ~= was and box.Access.Btn_ReduceFlash.Label.Text == (KitC.ReduceFlash and "ON" or "OFF"), "a switch flips and says so")
	-- EFFECTS LITE: half the stage particles, no mist or smoke; saved with the settings
	do
		local AVl = env.require(cfolder.ArenaView)
		local function frames()
			local n = 0
			for _, d in ipairs(E.workspace.ArenaView:GetDescendants()) do
				n += d:IsA("Frame") and 1 or 0
			end
			return n
		end
		AVl.Build("SunkenTemple")
		local full = frames()
		local Q = env.require(cfolder.Quality)
		check(Q.Choice == "Auto" and box.Access.Btn_Quality.Label.Text == "AUTO", "GRAPHICS: AUTO to begin with")
		click(box.Access.Btn_Quality)
		check(KitC.LiteFx and box.Access.Btn_Quality.Label.Text == "LOW" and AVl.Lite, "GRAPHICS: LOW")
		local lite = frames()
		check(lite < full * 0.75, "lite effects: far fewer stage particles (" .. full .. " -> " .. lite .. ")")
		check(env.require(cfolder.SettingsScreen).Snapshot().Quality == "Low", "the graphics choice is saved with the settings")
		click(box.Access.Btn_Quality)
		check(not KitC.LiteFx and not AVl.Lite and box.Access.Btn_Quality.Label.Text == "HIGH", "GRAPHICS: HIGH")
		click(box.Access.Btn_Quality)
		for _ = 1, 30 do
			Q.Step(1 / 60, true)
		end
		Q.Step(0.3, true)
		check(not KitC.LiteFx, "AUTO: one hitch changes nothing")
		for _ = 1, 150 do
			Q.Step(1 / 30, true)
		end
		check(KitC.LiteFx, "AUTO: five slow seconds in a fight drop it to low")
		Q.Set("Auto")
		check(not KitC.LiteFx, "AUTO chosen again: high again")
	end
	-- MENU MOTION: STILL stops the menu camera pan and the moving menu art; saved with the settings
	do
		local MenuS = env.require(cfolder.Menu)
		click(box.Access.Btn_StillMenus)
		check(KitC.StillMenus and box.Access.Btn_StillMenus.Label.Text == "STILL", "MENU MOTION: STILL")
		check(MenuS.CameraOffset(10) == E.Vector3.zero, "still menus: no camera pan")
		check(env.require(cfolder.SettingsScreen).Snapshot().StillMenus == true, "the menu motion choice is saved")
		click(box.Access.Btn_StillMenus)
		check(not KitC.StillMenus and box.Access.Btn_StillMenus.Label.Text == "FULL", "MENU MOTION: back to FULL")
	end
	click(box.Access.Btn_OneHanded)
	check(InputC.Key("Jump") == "Space" and InputC.Key("Light") == "F" and InputC.Key("Block") == "LeftShift" and InputC.Key("Ultimate") == "G", "ONE-HANDED KEYS: everything under the left hand")
	local seen, dup = {}, false
	for _, a in ipairs(DuelConfig.Controls.Order) do
		dup = dup or seen[InputC.Key(a)] ~= nil
		seen[InputC.Key(a)] = true
	end
	check(not dup, "the one-handed keys never share a key")
	InputC.ResetBinds()
	click(box.Tab_AUDIO)
	-- P1 / P2 tags under the fighters
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	send(p1, "Train", 1, 2, "Easy", "PracticeHall")
	E.__STEP(0.6)
	local me, dummy = p1.Character, MM.Cpu(MM.Of(p1))
	local sprite = me.HumanoidRootPart:FindFirstChild("Sprite")
	local tag = sprite and sprite:FindFirstChild("Tag")
	local slot = me:GetAttribute("Slot")
	check(tag and tag.Text == "P" .. slot, "your fighter wears a P" .. tostring(slot) .. " tag (" .. tostring(tag and tag.Text) .. ")")
	local dtag = dummy.HumanoidRootPart:FindFirstChild("Sprite") and dummy.HumanoidRootPart.Sprite:FindFirstChild("Tag")
	check(dtag and dtag.Text == "CPU", "the partner's says CPU")
	check(tag and tag.TextColor3 == DuelConfig.PlayerColors.Safe[slot], "COLOUR-SAFE: the tag takes the colour-safe pair")
	SettingsC.Apply({ SafeColors = false, ReduceFlash = false })
	E.__STEP(0.1)
	check(tag and tag.TextColor3 == DuelConfig.PlayerColors.Standard[slot], "STANDARD colours otherwise")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	errors("accessibility")
end

-- PURCHASES (master plan 10.7): one ProcessReceipt, never twice, never lost; passes with retries
do
	local Purch = env.require(sfolder.Purchases)
	local ProfileM = env.require(sfolder.Profile)
	local MPS = E.game:GetService("MarketplaceService")
	local Dec = E.Enum.ProductPurchaseDecision
	local store = E.__shared.STORES["DuelProfile_v1"]
	local PR = DuelConfig.Products
	check(MPS.ProcessReceipt == Purch.ProcessReceipt, "the game has ONE ProcessReceipt: Duels.Purchases")
	for _, c in ipairs(PR.Coins) do
		check(c.Id == 0, c.Key .. ": no made-up product id (0 until you create it)")
	end
	for _, pass in ipairs(PR.Passes) do
		check(pass.Id == 0 and pass.Price == nil, pass.Key .. ": no made-up pass id and no written price")
	end
	-- (test only) pretend a coin pack and VIP exist
	PR.Coins[1].Id, PR.Passes[1].Id = 1111, 2222
	Purch.Backoff = 0.1
	local buyer = addPlayer("Buyer", 901)
	E.__STEP(0.6)
	check(ProfileM.Loaded(buyer), "buyer's profile loaded")
	local c0 = ProfileM.Get(buyer).Coins
	local function receipt(id, product, uid)
		local out
		E.task.spawn(function()
			out = Purch.ProcessReceipt({ PlayerId = uid or 901, ProductId = product or 1111, PurchaseId = id, CurrencySpent = 1 })
		end)
		E.__STEP(3)
		return out
	end
	check(receipt("r-1") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == c0 + PR.Coins[1].Coins, "a coin pack: granted")
	check(store.data["u901"].Coins == c0 + PR.Coins[1].Coins and store.data["u901"].Receipts["r-1"] ~= nil, "the coins and the receipt id were saved together before saying granted")
	check(receipt("r-1") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == c0 + PR.Coins[1].Coins, "the same receipt again: granted, nothing added twice")
	check(receipt("r-2", 999) == Dec.NotProcessedYet, "an unknown product is kept for later, not granted")
	check(receipt("r-3", 1111, 424242) == Dec.NotProcessedYet, "a buyer who left mid-purchase: not processed yet (granted next visit)")
	store.Fail = 99
	local before = ProfileM.Get(buyer).Coins
	check(receipt("r-4") == Dec.NotProcessedYet and ProfileM.Get(buyer).Coins == before and not ProfileM.Get(buyer).Receipts["r-4"], "a failed save: not processed yet, and the grant is rolled back")
	store.Fail = 0
	-- two at once, the first one's save fails: the second is kept whole, and coins earned meanwhile are not lost
	do
		store.Fail = 99
		local a, b
		E.task.spawn(function()
			a = Purch.ProcessReceipt({ PlayerId = 901, ProductId = 1111, PurchaseId = "r-6", CurrencySpent = 1 })
		end)
		E.task.spawn(function()
			b = Purch.ProcessReceipt({ PlayerId = 901, ProductId = 1111, PurchaseId = "r-7", CurrencySpent = 1 })
		end)
		check(b == nil, "a second receipt waits for the first")
		ProfileM.Grant(buyer, 5, "test")
		for _ = 1, 200 do
			if a then
				break
			end
			E.__STEP(0.1)
		end
		store.Fail = 0
		for _ = 1, 200 do
			if b then
				break
			end
			E.__STEP(0.1)
		end
		check(a == Dec.NotProcessedYet and b == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == before + 5 + PR.Coins[1].Coins, "the failed one is taken back, the other and the coins earned meanwhile stay (" .. ProfileM.Get(buyer).Coins - before .. ")")
		before = ProfileM.Get(buyer).Coins
	end
	check(receipt("r-4") == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == before + PR.Coins[1].Coins, "Roblox retries it later: granted once")
	-- a profile that did not load never takes a receipt
	store.Fail = 99
	local broke = addPlayer("NoLoad", 902)
	E.__STEP(15)
	store.Fail = 0
	check(not ProfileM.Loaded(broke) and receipt("r-5", 1111, 902) == Dec.NotProcessedYet, "profile not loaded: the receipt waits")
	Players.PlayerRemoving:Fire(broke)
	-- passes: owned -> perks and items; a failing check keeps what the profile says; a purchase grants at once
	E.__shared.OWNS = { ["901:2222"] = true }
	Purch.CheckPasses(buyer)
	E.__STEP(0.2)
	check(ProfileM.Get(buyer).Vip and buyer:GetAttribute("Vip") and ProfileM.Get(buyer).Owned.TitleVip and ProfileM.Get(buyer).Owned.BannerVip, "VIP owned: perks on, its title and banner granted")
	E.__shared.OWNS = {}
	E.__shared.PASS_FAIL = 99
	E.task.spawn(Purch.CheckPasses, buyer)
	E.__STEP(2)
	E.__shared.PASS_FAIL = 0
	check(ProfileM.Get(buyer).Vip, "the pass check failed every retry: VIP is NOT taken away")
	local w = env.require(sfolder.Rewards).Match(buyer, { Mode = "Casual1", Won = true, Seconds = 90 }).Coins
	check(w == 75 + 150, "VIP earns the bonus (" .. w .. ")")
	local fresh = addPlayer("Fresh", 903)
	E.__STEP(0.6)
	check(not ProfileM.Get(fresh).Vip, "no pass: no VIP")
	MPS.PromptGamePassPurchaseFinished:Fire(fresh, 2222, false)
	check(not ProfileM.Get(fresh).Vip, "a cancelled pass purchase changes nothing")
	MPS.PromptGamePassPurchaseFinished:Fire(fresh, 2222, true)
	check(ProfileM.Get(fresh).Vip and fresh:GetAttribute("Vip"), "a finished pass purchase is granted at once")
	-- the shop: categories appear once a product is set up, with the live price from Roblox
	local ShopC = env.require(cfolder.ShopScreen)
	local tabs = table.concat(ShopC.Tabs(), ",")
	check(tabs:find("Robux", 1, true) and tabs:find("Robux", 1, true) == tabs:find(",", 1, true) + 1, "the ROBUX STORE appears (second) when products exist (" .. tabs .. ")")
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Shop")
	E.__STEP(1)
	local shop = p1.PlayerGui.DuelMenu.Shop.Stage.Box
	click(shop.Tab_ROBUX)
	E.__STEP(0.2)
	check(shop.Chip_COINS.Visible and shop.Chip_EXCLUSIVE.Visible and shop.Chip_BUNDLES.Visible and shop.Chip_PASSES.Visible and not shop.Chip_TRAIL.Visible, "the ROBUX STORE's chips: COINS / EXCLUSIVES / BUNDLES / PASSES")
	click(shop.Chip_COINS)
	E.__STEP(0.2)
	check(shop.Card1.Visible and shop.Card1.ItemName.Text == "+500 CLASH COINS" and shop.Card1.PriceBox.Price.Text == "R$ 10" and not shop.Card2.Visible, "a coin pack card with the price Roblox gives (mock: 10)")
	click(shop.Card1)
	local logN = #E.__shared.LOG
	click(shop.Panel.Btn_ACTION)
	E.__STEP(0.1)
	local prompted = false
	for i = logN + 1, #E.__shared.LOG do
		prompted = prompted or E.__shared.LOG[i]:find("PromptProductPurchase", 1, true) ~= nil and E.__shared.LOG[i]:find("1111", 1, true) ~= nil
	end
	check(prompted, "BUY opens Roblox's own purchase window for that product (no coins from the client)")
	click(shop.Chip_PASSES)
	E.__STEP(0.2)
	check(ShopC.Entries()[1] and ShopC.Entries()[1].Kind == "pass" and shop.Panel.Btn_ACTION.Label.Text == "BUY", "VIP: the pass with its live price and BUY")
	-- a bundle: its contents listed before buying; the club: the local price and period from Roblox
	DuelConfig.Cosmetics.Bundles[1].Id = 3333
	DuelConfig.Cosmetics.Club.Id = "EXP-SHOP"
	click(shop.Chip_BUNDLES)
	E.__STEP(0.2)
	click(shop.Card1)
	E.__STEP(0.2)
	check(shop.Panel.Desc.Text:find(DuelConfig.ShopById[DuelConfig.Cosmetics.Bundles[1].Grants[1]].Name, 1, true) and shop.Panel.Kind.Text == "BUNDLE" and shop.Card1.PriceBox.Price.Text == "R$ 10", "BUNDLES: every item inside is listed, with the live price")
	click(shop.Chip_PASSES)
	E.__STEP(0.3)
	check(ShopC.Entries()[1].Kind == "club" and shop.Card1.PriceBox.Price.Text == "$4.99 /MONTH" and shop.Panel.Desc.Text:find("CANCEL ANY TIME", 1, true), "the CLUB shows the price and period Roblox gives, and that it can be cancelled")
	DuelConfig.Cosmetics.Bundles[1].Id = 0
	DuelConfig.Cosmetics.Club.Id = ""
	click(shop.Tab_FEATURED)
	MenuC.Go("Main")
	E.__STEP(1)
	PR.Coins[1].Id, PR.Passes[1].Id = 0, 0
	local after = table.concat(ShopC.Tabs(), ",")
	check(not after:find("Robux", 1, true), "ids back to 0: hidden again")
	-- a ROBUX EXCLUSIVE: listed once its product exists, live price, Roblox's window, granted by the receipt
	local royal = DuelConfig.ShopById.TrailRoyal
	check(royal.Robux and royal.Price == nil and not DuelConfig.Cosmetics.ForSale(royal), "a Robux exclusive is never sold for coins")
	royal.Robux.Id = 4444
	MenuC.Go("Shop")
	E.__STEP(1)
	click(shop.Tab_ROBUX)
	click(shop.Chip_EXCLUSIVE)
	E.__STEP(0.2)
	check(#ShopC.Entries() == 1 and ShopC.Entries()[1].Item == royal and shop.Card1.PriceBox.Price.Text == "R$ 10" and shop.Panel.Desc.Text:find("NEVER SOLD FOR COINS", 1, true), "EXCLUSIVES: the item with its live price")
	click(shop.Card1)
	logN = #E.__shared.LOG
	click(shop.Panel.Btn_ACTION)
	E.__STEP(0.1)
	prompted = false
	for i = logN + 1, #E.__shared.LOG do
		prompted = prompted or E.__shared.LOG[i]:find("PromptProductPurchase", 1, true) ~= nil and E.__shared.LOG[i]:find("4444", 1, true) ~= nil
	end
	check(prompted, "BUY on an exclusive opens Roblox's window for its own product")
	local cB = ProfileM.Get(buyer).Coins
	check(receipt("r-x1", 4444) == Dec.PurchaseGranted and ProfileM.Get(buyer).Owned.TrailRoyal and ProfileM.Get(buyer).Coins == cB, "its receipt: the item is yours")
	check(receipt("r-x2", 4444) == Dec.PurchaseGranted and ProfileM.Get(buyer).Coins == cB + royal.Robux.Refund, "bought again while owned: its refund in coins, never nothing")
	royal.Robux.Id = 0
	click(shop.Tab_FEATURED)
	MenuC.Go("Main")
	E.__STEP(1)
	Players.PlayerRemoving:Fire(buyer)
	Players.PlayerRemoving:Fire(fresh)
	E.__STEP(0.5)
	errors("purchases")
end
-- (NEEDS THE SECTION ABOVE: tests/run_duels.py keeps the two in one part)

-- THE ADMIN PANEL: only admins, own profile only, every action, a TEST BUY of every product through the real grant
do
	local AdminS = env.require(sfolder.Admin)
	local ProfileM = env.require(sfolder.Profile)
	local Purch = env.require(sfolder.Purchases)
	local SeasonM = env.require(sfolder.Season)
	local Sec = env.require(sfolder.Security)
	local C = DuelConfig.Cosmetics
	local PR = DuelConfig.Products
	check(Sec.Group("Admin") == "Menu", "admin requests are rate-limited like the menu")
	local studio = AdminS.IsStudio
	AdminS.IsStudio = function()
		return false
	end
	check(AdminS.Check(p1) and p1:GetAttribute("Admin") == true, "the place's owner is an admin (outside Studio too)")
	local nobody = addPlayer("Nobody", 961)
	E.__STEP(0.6)
	check(not AdminS.Check(nobody) and nobody:GetAttribute("Admin") == nil, "anyone else is not")
	local d2 = ProfileM.Get(nobody)
	local c2 = d2.Coins
	send(nobody, "Admin", "Coins", 100000)
	send(nobody, "Admin", "GiveAll")
	send(nobody, "Admin", "Product", "Coins500")
	send(nobody, "Admin", "Pass", "Vip", true)
	check(d2.Coins == c2 and not d2.Owned.TrailRoyal and not d2.Passes.Vip and not AdminS.Handle(nobody, "Coins", 5), "a non-admin's admin requests change nothing")
	Players.PlayerRemoving:Fire(nobody)
	-- a tester by UserId (their own fresh profile, so nothing else is touched)
	table.insert(DuelConfig.Admins, 960)
	local adm = addPlayer("Tester", 960)
	E.__STEP(0.6)
	check(AdminS.Is(adm) and adm:GetAttribute("Admin") == true, "a UserId in DuelConfig.Admins is an admin")
	local d = ProfileM.Get(adm)
	local function H(...) -- like a request: in its own thread (a test purchase saves, which waits)
		local args = table.pack(...)
		local out
		E.task.spawn(function()
			out = AdminS.Handle(adm, table.unpack(args, 1, args.n))
		end)
		E.__STEP(0.3)
		return out
	end
	local c0 = d.Coins
	check(H("Coins", 1000) and d.Coins == c0 + 1000 and d.Log[#d.Log].R == "admin", "COINS: added and logged as admin")
	check(not H("Coins", 10 ^ 9) and not H("Coins", "lots") and d.Coins == c0 + 1000, "COINS: out of range or not a number: refused")
	check(H("Coins", -DuelConfig.AdminCoinsMax) and d.Coins == 0, "COINS: taking more than you have stops at 0")
	H("Coins", c0)
	check(H("Give", "TrailRoyal") and d.Owned.TrailRoyal and not H("Give", "Nope"), "GIVE one item (a made-up id is refused)")
	ProfileM.Equip(adm, "TrailRoyal")
	check(d.Equipped.Trail == "TrailRoyal", "a given item can be worn")
	check(H("Take", "TrailRoyal") and not d.Owned.TrailRoyal and d.Equipped.Trail ~= "TrailRoyal", "TAKE: gone, and taken off")
	check(H("GiveAll"), "GIVE ALL")
	local all = true
	for _, it in ipairs(DuelConfig.Shop.Items) do
		all = all and d.Owned[it.Id] == true
	end
	check(all, "GIVE ALL: every cosmetic owned")
	check(H("TakeAll") and next(d.Owned) == nil, "TAKE ALL: nothing owned")
	-- a TEST BUY of every product, ids still 0, through Purchases' own grant
	local kinds = {}
	for _, c in ipairs(PR.Coins) do
		local before = d.Coins
		check(H("Product", c.Key) and d.Coins == before + c.Coins, "TEST BUY " .. c.Key .. ": +" .. c.Coins)
		kinds.coins = true
	end
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Robux then
			local before = d.Coins
			check(H("Product", it.Robux.Key) and d.Owned[it.Id] and d.Coins == before, "TEST BUY " .. it.Robux.Key .. ": owned")
			check(H("Product", it.Robux.Key) and d.Coins == before + it.Robux.Refund, "TEST BUY " .. it.Robux.Key .. " again: its refund")
			kinds.item = true
		end
	end
	for _, b in ipairs(PR.Bundles) do
		local before = d.Coins
		check(H("Product", b.Key), "TEST BUY " .. b.Key)
		local got = true
		for _, id in ipairs(b.Grants) do
			got = got and d.Owned[id] == true
		end
		check(got and d.Coins == before + (b.Coins or 0), b.Key .. ": every item inside, and its coins")
		kinds.bundle = true
	end
	local before = d.Coins
	check(H("Product", C.Season.PremiumProduct.Key) and d.Coins == before + Purch.SeasonRefund and not d.Season.Premium, "TEST BUY season premium with no season running: its refund (as a real purchase would)")
	for _, pass in ipairs(PR.Passes) do
		check(H("Product", pass.Key) and d.Passes[pass.Key], "TEST BUY pass " .. pass.Key)
		check(H("Pass", pass.Key, false) and not d.Passes[pass.Key], "pass " .. pass.Key .. " OFF")
	end
	check(H("Product", "Club") and d.Club.Active and adm:GetAttribute("Club") == true, "TEST BUY the club: on, with its monthly coins and items")
	check(H("Pass", "Club", false) and not d.Club.Active, "the club OFF")
	check(not H("Product", "NoSuchThing") and not H("Pass", "Nope", true) and not H("Dance"), "unknown product, pass or action: refused")
	check(kinds.coins and kinds.item and kinds.bundle, "every kind of product was test-bought")
	-- THE SEASON: a test season (Studio only), XP, premium, reset
	check(not H("SeasonTest", true) and not C.SeasonActive(E.os.time()), "SEASON TEST outside Studio: refused (it would change the season for the whole server)")
	check(not H("SeasonXp", 1000), "SEASON XP with no season: refused")
	AdminS.IsStudio = studio
	check(H("SeasonTest", true) and C.SeasonActive(E.os.time()) and E.workspace:GetAttribute("SeasonTestEnd") == C.Season.EndsAt, "SEASON TEST in Studio: the season runs, and clients are told the dates")
	check(H("SeasonXp", 2500) and d.Season.Id == C.Season.Id and d.Season.Xp == 2500, "+SEASON XP")
	check(H("SeasonPremium", true) and d.Season.Premium, "PREMIUM ON")
	before = d.Coins
	check(H("Product", C.Season.PremiumProduct.Key) and d.Coins == before + Purch.SeasonRefund, "season premium bought while premium: its refund")
	check(H("SeasonReset") and d.Season.Xp == 0 and not d.Season.Premium, "RESET MY SEASON")
	check(H("Product", C.Season.PremiumProduct.Key) and d.Season.Premium, "TEST BUY season premium while a season runs: the premium track")
	check(H("SeasonTest", false) and not C.SeasonActive(E.os.time()), "SEASON TEST off")
	-- THE PANEL (client, p1 is an admin in Studio): the button, the pages, SHOP TEST MODE
	local pg = p1.PlayerGui
	local ag = pg:FindFirstChild("DuelAdmin")
	local AdminC = env.require(cfolder.AdminPanel)
	local ShopC = env.require(cfolder.ShopScreen)
	check(ag and ag.Btn_ADMIN.Visible and not ag.Box.Visible, "ADMIN button shown to an admin, the panel closed")
	click(ag.Btn_ADMIN)
	check(ag.Box.Visible and #AdminC.Rows() > 0, "ADMIN opens the panel on COINS")
	click(ag.Box.Tab_ITEMS)
	check(#AdminC.Rows() == #DuelConfig.Shop.Items + 1, "ITEMS: GIVE ALL / TAKE ALL and a line per cosmetic")
	click(ag.Box.Tab_PASSES)
	check(#AdminC.Rows() == #PR.Passes + 1, "PASSES: every pass and the club")
	click(ag.Box.Tab_SEASON)
	check(#AdminC.Rows() == 4, "SEASON: test, XP, premium, reset")
	click(ag.Box.Tab_ROBUX)
	check(#AdminC.Rows() == #AdminC.Products() + 1, "ROBUX: test mode and a TEST BUY per product")
	local logN = #E.__shared.LOG
	click(AdminC.Rows()[2].Btn_BUY)
	local fired = false
	for i = logN + 1, #E.__shared.LOG do
		fired = fired or E.__shared.LOG[i]:find("FireServer", 1, true) ~= nil and E.__shared.LOG[i]:find("Admin", 1, true) ~= nil and E.__shared.LOG[i]:find(PR.Coins[1].Key, 1, true) ~= nil
	end
	check(fired, "TEST BUY asks the server (which checks the sender is an admin)")
	click(AdminC.Rows()[1].Btn_TESTMODE)
	check(ShopC.Test, "SHOP TEST MODE on")
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Shop")
	E.__STEP(1)
	local shop = pg.DuelMenu.Shop.Stage.Box
	check(shop.Tab_ROBUX.Visible and shop.TestTag.Visible, "test mode: the ROBUX STORE is listed with ids at 0, marked TEST MODE")
	click(shop.Tab_ROBUX)
	click(shop.Chip_EXCLUSIVE)
	E.__STEP(0.2)
	local nEx = 0
	for _, it in ipairs(DuelConfig.Shop.Items) do
		nEx += it.Robux and 1 or 0
	end
	check(#ShopC.Entries() == nEx and nEx >= 5, "EXCLUSIVES: every Robux exclusive (" .. nEx .. ")")
	click(shop.Card1)
	check(shop.Panel.Btn_ACTION.Label.Text == "TEST BUY", "the button says TEST BUY")
	logN = #E.__shared.LOG
	click(shop.Panel.Btn_ACTION)
	local tested, prompted = false, false
	for i = logN + 1, #E.__shared.LOG do
		tested = tested or E.__shared.LOG[i]:find("Admin", 1, true) ~= nil and E.__shared.LOG[i]:find(ShopC.Entries()[1].Item.Robux.Key, 1, true) ~= nil
		prompted = prompted or E.__shared.LOG[i]:find("Prompt", 1, true) ~= nil
	end
	check(tested and not prompted, "test mode BUY: the admin test buy, never Roblox's purchase window")
	for _, it in ipairs(DuelConfig.Shop.Items) do -- (they were all test-bought above, and what you own stays listed)
		if it.Robux then
			AdminS.Handle(p1, "Take", it.Id)
		end
	end
	E.__STEP(0.1)
	ShopC.SetTest(false)
	check(not shop.Tab_ROBUX.Visible and not shop.TestTag.Visible, "test mode off: back to only what is really on sale")
	click(shop.Tab_FEATURED)
	MenuC.Go("Main")
	click(ag.Box.Btn_CLOSE)
	check(not ag.Box.Visible, "the panel closes")
	table.remove(DuelConfig.Admins)
	Players.PlayerRemoving:Fire(adm)
	E.__STEP(0.5)
	errors("admin")
end

-- BRAKKA's block frames are drawn facing left: played flipped, so he guards towards his opponent; AUREL's
-- ultimate is a dash along the ground (no jump)
do
	local SS = env.require(RS.Duels.SpriteSet)
	local sheet2 = env.require(RS.Duels.DuelSheet2)
	local bdef = sheet2.Fighters[5] and sheet2.Fighters[5].Anims.block_hold
	check(bdef and bdef.Flip == true and sheet2.Fighters[5].Anims.block_hit.Flip == true and not sheet2.Fighters[5].Anims.idleA.Flip, "BRAKKA: only his block frames are marked as drawn facing left")
	check(not sheet2.Fighters[5].NewAnims.block_hold.Flip and not sheet2.Fighters[5].NewAnims.block_hit.Flip, "...and his new ones face right")
	local set = { V = 2, FrameW = 128, FrameH = 128, Cols = 8, Sheets = { "a" } }
	local _, _, right = SS.Rect(set, bdef, 1, false)
	local _, _, left = SS.Rect(set, bdef, 1, true)
	local _, _, idle = SS.Rect(set, sheet2.Fighters[5].Anims.idleA, 1, false)
	check(right.X < 0 and left.X > 0 and idle.X > 0, "a Flip animation is mirrored when facing right (and drawn as is facing left)")
	local u = DuelConfig.Ultimates.AUREL
	check((u.Jump or 0) == 0 and u.Drive[1][3] >= 6 and #u.Steps == 3 and u.Steps[3].Hit.Final and u.Steps[3].Hit.Look == "Dawn", "DAWNBREAKER: a rush on the wing, two cuts, and the dawn at the end")
end

-- COSMETICS, BUNDLES, THE SEASON, THE CLUB (monetisation phases 1-8): every flow, with ids still 0
do
	local Purch = env.require(sfolder.Purchases)
	local ProfileM = env.require(sfolder.Profile)
	local SeasonM = env.require(sfolder.Season)
	local ProgM = env.require(sfolder.Progress)
	local C = DuelConfig.Cosmetics
	local Dec = E.Enum.ProductPurchaseDecision
	local store = E.__shared.STORES["DuelProfile_v1"]
	local MPS = E.game:GetService("MarketplaceService")
	local byId = DuelConfig.ShopById
	-- the catalogue: every item real, every grant and reward points at a real item, nothing paid is random
	local kinds, bad = {}, {}
	for k in pairs(C.Kinds) do
		kinds[k] = true
	end
	for _, it in ipairs(C.Items) do
		if not kinds[it.Kind] or byId[it.Id] ~= it then
			table.insert(bad, it.Id)
		end
	end
	local function real(list, where)
		for _, id in ipairs(list or {}) do
			if not byId[id] then
				table.insert(bad, where .. ":" .. id)
			end
		end
	end
	for _, pass in ipairs(C.Passes) do
		real(pass.Grants, pass.Key)
		check(pass.Id == 0, pass.Key .. ": no made-up pass id")
	end
	for _, b in ipairs(C.Bundles) do
		real(b.Grants, b.Key)
		check(b.Id == 0, b.Key .. ": no made-up product id")
	end
	for _, id in pairs(C.Club.Monthly) do
		real({ id }, "club")
	end
	for _, track in ipairs({ "Free", "Premium" }) do
		for level, r in pairs(C.Season[track]) do
			if r.Item then
				real({ r.Item }, "season" .. track .. level)
			end
			check(level >= 1 and level <= C.Season.Levels and (r.Item or (r.Coins or 0) > 0), "season " .. track .. " " .. level .. ": a real reward")
		end
	end
	check(#bad == 0, "every cosmetic, grant and reward is a real item (" .. table.concat(bad, ",") .. ")")
	check(C.Club.Id == "" and C.Season.PremiumProduct.Id == 0 and C.Season.StartsAt == 0, "no made-up subscription or season product, and the season is off until you date it")
	local skins, sig = 0, {}
	for _, it in ipairs(C.Items) do
		if it.Kind == "Skin" and it.Season then
			check(DuelConfig.Roster[it.Fighter] and not C.ForSale(it) and DuelConfig.PortraitSheet, it.Id .. ": a season skin, never sold on its own")
		elseif it.Signature then
			sig[it.Fighter] = (sig[it.Fighter] or 0) + 1
			check(not C.Uploaded(it) and not C.ForSale(it) and (it.Tier == "Epic" or it.Tier == "Legendary") and it.Look and it.Fx.Spark and (it.Price or it.Source), it.Id .. ": designed, not drawn yet, so not sold")
		elseif it.Kind == "Skin" then
			skins += 1
			check(DuelConfig.Roster[it.Fighter] and C.ForSale(it) == C.Uploaded(it), it.Id .. ": a skin for a real fighter, on sale exactly when its art is uploaded")
		end
	end
	for n = 1, #DuelConfig.Roster do
		check(sig[n] == 1, DuelConfig.Roster[n].Name .. ": one signature skin designed")
	end
	do -- a worn signature skin colours the sparks; a spark the player chose wins
		local HF = env.require(cfolder.HitFx)
		local m = E.Instance.new("Model")
		m:SetAttribute("FighterId", 1)
		m:SetAttribute("Skin", "SkinSigKodi")
		check(HF.Color(m) == C.ById.SkinSigKodi.Fx.Spark, "a skin's own spark colour")
		m:SetAttribute("Skin", "SkinKodi")
		check(HF.Color(m) == DuelConfig.Roster[1].Accent, "a palette skin keeps the fighter's")
	end
	check(skins == #DuelConfig.Roster, "one shop skin for each of the " .. #DuelConfig.Roster .. " fighters")
	-- THE BATTLE PASS (Part 17): 8 weeks, 50 tiers; free pays at tier 1 and every second tier, premium has skins at 1, 25
	-- and 50 and every kind it promises; a normal player finishes it in 3 to 4 hours a week without buying tiers
	do
		local S = C.Season
		check(S.Weeks == 8 and S.Levels == 50, "the season: 8 weeks, 50 tiers")
		local gap = 0
		for lv = 2, S.Levels, 2 do
			gap += S.Free[lv] and 0 or 1
		end
		check(S.Free[1] and gap == 0, "the free track gives something at tier 1 and at least every second tier")
		local function kind(track, lv)
			local r = S[track][lv]
			return r and r.Item and C.ById[r.Item].Kind
		end
		check(kind("Premium", 1) == "Skin" and kind("Premium", 25) == "Skin" and kind("Premium", 50) == "Skin", "premium: a skin at 1, 25 and 50")
		local has, moving, freeHas = {}, 0, {}
		for lv, r in pairs(S.Premium) do
			has[kind("Premium", lv) or "Coins"] = true
			moving += r.Item and C.ById[r.Item].Anim and 1 or 0
			check(not r.Item or C.ById[r.Item].Season == S.Id, "premium " .. lv .. ": a season item")
		end
		for lv in pairs(S.Free) do
			freeHas[kind("Free", lv) or "Coins"] = true
		end
		check(has.Ko and has.Trail and has.Victory and has.Banner and has.Border and moving >= 1, "premium: K.O. effects, trails, victory poses, animated banners and frames")
		check(freeHas.Coins and freeHas.Banner and freeHas.Title and freeHas.Emote and freeHas.Skin, "free: coins, a banner, titles, emotes and a palette")
		-- the pace: 40 matches a week (half won, about 5 minutes each with queues), four days of dailies, most weeklies
		local M, RC = DuelConfig.Progression.Missions, env.require(RS.Duels.RewardConfig)
		local function mean(list)
			local n = 0
			for _, m in ipairs(list) do
				n += m.Xp
			end
			return n / #list
		end
		local daily, weekly = {}, {}
		for _, m in ipairs(M.Pool) do
			table.insert(m.Every == "Weekly" and weekly or daily, m)
		end
		check(M.Daily == 3 and M.Weekly == 5, "3 daily and 5 weekly missions")
		local once = 0
		for _, m in ipairs(S.Missions) do
			once += m.Xp
		end
		local casual = RC.Modes.Casual1
		check(casual.Win[2] > casual.Loss[2] and casual.Loss[2] > 0, "every match gives season XP, a win more")
		local week = 40 * (casual.Win[2] + casual.Loss[2]) / 2 + 4 * M.Daily * mean(daily) + 0.8 * M.Weekly * mean(weekly) + once / S.Weeks
		local weeks = S.Levels * S.XpPerLevel / week
		check(weeks > 5.5 and weeks < S.Weeks, string.format("the pace: about 3.5 hours a week finishes the track in %.1f of %d weeks", weeks, S.Weeks))
	end
	-- buying, equipping and taking off; club and pass items are never sold for coins
	local u = addPlayer("Collector", 951)
	E.__STEP(0.6)
	local d = ProfileM.Get(u)
	ProfileM.Grant(u, 20000, "test")
	local trail = byId.TrailEmber or C.Items[1]
	for _, it in ipairs(C.Items) do
		if it.Kind == "Trail" and (it.Price or 0) > 0 then
			trail = it
			break
		end
	end
	send(u, "Buy", trail.Id)
	check(d.Owned[trail.Id] and d.Equipped.Trail == trail.Id and u:GetAttribute("Trail") == trail.Id, "a trail: bought for coins, worn at once, on the player")
	send(u, "Equip", "Trail")
	check(d.Equipped.Trail == nil and u:GetAttribute("Trail") == "", "Equip(kind) takes it off")
	local c0 = d.Coins
	send(u, "Buy", "BannerClub")
	send(u, "Buy", "EmoteThanks")
	check(d.Coins == c0 and not d.Owned.BannerClub and not d.Owned.EmoteThanks, "club and pass items are never sold for coins")
	-- a skin, once its art is uploaded
	local skin
	for _, it in ipairs(C.Items) do
		if it.Kind == "Skin" then
			skin = it
			break
		end
	end
	local fname = DuelConfig.Roster[skin.Fighter].Name
	local realSheets = skin.Sheets
	skin.Sheets = { 0 }
	send(u, "Buy", skin.Id)
	check(not d.Owned[skin.Id], "a skin without art cannot be bought")
	skin.Sheets = realSheets
	send(u, "Buy", skin.Id)
	check(d.Owned[skin.Id] and d.Equipped.Skins[fname] == skin.Id and ProfileM.SkinOf(u, fname) == skin.Id, "art uploaded: the skin is sold and worn by " .. fname)
	send(u, "Train", skin.Fighter)
	E.__STEP(0.5)
	check(u.Character and u.Character:GetAttribute("Skin") == skin.Id, "the fighter's body carries the skin for every client")
	send(u, "Equip", "Skin", fname)
	check(d.Equipped.Skins[fname] == nil and u.Character:GetAttribute("Skin") == "", "Equip(Skin, fighter): own colours again, the body too")
	send(u, "Equip", skin.Id)
	-- emotes: owned, in a match, not too often
	local emote
	for _, it in ipairs(C.Items) do
		if it.Kind == "Emote" and (it.Price or 0) > 0 then
			emote = it
			break
		end
	end
	send(u, "Emote", emote.Id)
	check(u.Character:GetAttribute("EmoteN") == nil, "an emote you do not own does nothing")
	-- the EMOTE WHEEL: the 3 free emotes are everyone's and start on it; a bought one joins it
	for _, id in ipairs(C.FreeEmotes) do
		check(d.Owned[id] == true and C.ById[id].Price == nil, "free for everyone: " .. id)
	end
	check(#C.FreeEmotes == 3 and u:GetAttribute("EmoteWheel") == table.concat(C.FreeEmotes, ","), "a new player's wheel: the 3 free emotes")
	send(u, "Buy", emote.Id)
	check(string.find(u:GetAttribute("EmoteWheel"), emote.Id, 1, true) ~= nil, "a bought emote goes on the wheel")
	send(u, "Equip", "Wheel", emote.Id)
	check(string.find(u:GetAttribute("EmoteWheel"), emote.Id, 1, true) == nil and d.Owned[emote.Id], "TAKE OFF: off the wheel, still owned")
	send(u, "Equip", "Wheel", 12345)
	check(u:GetAttribute("EmoteWheel") == table.concat(C.FreeEmotes, ","), "a bad id changes nothing")
	local many = {}
	for _, it in ipairs(C.Items) do
		if it.Kind == "Emote" and not it.Club and not it.Season then
			d.Owned[it.Id] = true
			table.insert(many, it.Id)
		end
	end
	check(#many > C.WheelSize, "(more emotes than places to test the cap)")
	for _, id in ipairs(many) do
		send(u, "Equip", id)
		E.__STEP(0.5) -- (under the server's request limit)
	end
	local list = string.split(u:GetAttribute("EmoteWheel"), ",")
	check(#list == C.WheelSize and list[#list] == many[#many], "at most " .. C.WheelSize .. " on the wheel; a new one takes the last place")
	for _, id in ipairs(many) do
		if not table.find(C.FreeEmotes, id) and id ~= emote.Id then
			d.Owned[id] = nil
		end
	end
	d.Equipped.Wheel = nil
	E.__STEP(2)
	send(u, "Equip", emote.Id)
	send(u, "Emote", emote.Id)
	check(u.Character:GetAttribute("EmoteId") == emote.Id and u.Character:GetAttribute("EmoteN") == 1, "an owned emote shows over the fighter")
	send(u, "Emote", emote.Id)
	check(u.Character:GetAttribute("EmoteN") == 1, "not again before " .. C.EmoteGap .. "s")
	E.__STEP(C.EmoteGap)
	send(u, "Emote", emote.Id)
	check(u.Character:GetAttribute("EmoteN") == 2, "and again after")
	-- loadouts: 2 slots, 5 with the pass; a preset puts everything back
	send(u, "SaveLoadout", 1, "MAIN")
	send(u, "Equip", emote.Kind)
	send(u, "Equip", "Skin", fname)
	send(u, "UseLoadout", 1)
	check(d.Loadouts[1].Name == "MAIN" and d.Equipped.Emote == emote.Id and d.Equipped.Skins[fname] == skin.Id, "a saved loadout puts every slot and skin back")
	do -- the EMOTE WHEEL on screen: one key opens it, 8 places, a pick sends that emote and closes it
		local EW = env.require(cfolder.EmoteWheel)
		local pg = p1.PlayerGui
		local sent = {}
		local fake = { FireServer = function(_, ...) table.insert(sent, { ... }) end }
		local had = p1:GetAttribute("EmoteWheel")
		p1:SetAttribute("EmoteWheel", "EmoteGG,EmoteWow,EmoteHmm," .. emote.Id)
		local g = EW.Build(pg, fake)
		check(g.Name == "DuelEmoteWheel" and not g.Enabled and #g.Wheel:GetChildren() >= C.WheelSize, "the wheel is built (" .. C.WheelSize .. " places) and hidden")
		EW.Press()
		check(EW.IsOpen() and g.Enabled and EW.List()[4] == emote.Id, "the EMOTE key opens it with the player's emotes")
		local said = false
		for _, o in ipairs(g:GetDescendants()) do
			said = said or (o:IsA("TextLabel") and o.Text:find("FREE", 1, true) ~= nil)
		end
		check(g.Wheel.Slot2.Title.Visible and g.Wheel.Slot2.Title.Text == C.ById.EmoteWow.Name and g.Wheel.Slot4.Title.Text:gsub("\n", " ") == emote.Name and not said and g.Wheel.Slot5.Empty.Visible and not g.Wheel.Slot5.Title.Visible, "every emote has its name under it and nothing says FREE; empty places say where more come from")
		do -- the shop sells emotes; the free ones are only in the LOCKER
			local Sh = env.require(cfolder.ShopScreen)
			local tab = Sh.Tab
			local function has(key)
				Sh.Tab = key
				for _, e in ipairs(Sh.Entries()) do
					if e.Item and e.Item.Free then
						return true
					end
				end
				return false
			end
			check(not has("Emotes") and not has("Featured") and #Sh.Entries() > 0, "SHOP: no free emotes among the ones for sale")
			check(has("Locker"), "LOCKER: the free emotes are there to put on the wheel")
			Sh.Tab = tab
		end
		EW.Scroll(1)
		EW.Scroll(1)
		check(g.Wheel.Hub.EmoteName.Text == C.ById.EmoteWow.Name, "the mouse wheel goes round the filled places")
		EW.Press()
		check(not EW.IsOpen() and sent[1] and sent[1][1] == "Emote" and sent[1][2] == "EmoteWow", "pressing again sends the one picked and closes")
		EW.Press()
		click(g.Wheel.Slot4)
		check(sent[2] and sent[2][2] == emote.Id and not EW.IsOpen(), "clicking a place sends it")
		EW.Press()
		click(g.Wheel.Slot7)
		check(#sent == 2 and not EW.IsOpen(), "an empty place sends nothing")
		EW.Press()
		EW.Step(0, false)
		check(not EW.IsOpen(), "out of the match (menu or pause) it closes")
		p1:SetAttribute("EmoteWheel", had)
		EW.Build(pg, Net)
	end
	send(u, "SaveLoadout", 3, "X")
	check(d.Loadouts[3] == nil, "slot 3 needs the loadout pass")
	ProfileM.SetPass(u, "Loadouts", true)
	send(u, "SaveLoadout", 3, "X")
	check(d.Loadouts[3] and d.Loadouts[3].Name == "X", "with the pass: " .. C.LoadoutSlots(d.Passes) .. " slots")
	-- bundles: the items for good, plus coins; all owned already: the refund instead
	local B = C.Bundles[1]
	B.Id = 7001
	local function receipt(id, product)
		local out
		E.task.spawn(function()
			out = Purch.ProcessReceipt({ PlayerId = 951, ProductId = product, PurchaseId = id, CurrencySpent = 1 })
		end)
		E.__STEP(1)
		return out
	end
	c0 = d.Coins
	check(receipt("b-1", 7001) == Dec.PurchaseGranted, "a bundle receipt: granted")
	local all = true
	for _, id in ipairs(B.Grants) do
		all = all and d.Owned[id] == true
	end
	check(all and d.Coins == c0 + (B.Coins or 0) and store.data["u951"].Receipts["b-1"], "every bundle item owned, its coins paid, saved with the receipt")
	check(receipt("b-1", 7001) == Dec.PurchaseGranted and d.Coins == c0 + (B.Coins or 0), "the same receipt twice: nothing twice")
	check(receipt("b-2", 7001) == Dec.PurchaseGranted and d.Coins == c0 + 2 * (B.Coins or 0) + (B.Refund or 0), "bought again with everything owned: the refund in coins, nothing lost")
	B.Id = 0
	-- THE SEASON: off until dated; then XP, missions, claims, premium, and the end pays what was left
	local S = C.Season
	local now = 1700000000 + 100
	SeasonM.Now = function()
		return now
	end
	check(SeasonM.Ensure(u).Id == nil, "no season dated: nothing runs")
	S.StartsAt, S.EndsAt = 1700000000, 1700000000 + 30 * 86400
	S.PremiumProduct.Id = 7002
	local s = SeasonM.Ensure(u)
	check(s.Id == S.Id and s.Xp == 0, "the season starts: the profile joins it")
	do -- dated by its start alone: eight weeks later it is over
		local def = { StartsAt = 1000, EndsAt = 0, Weeks = 8 }
		check(C.SeasonEnds(def) == 1000 + 56 * 86400 and C.SeasonActive(1000 + 55 * 86400, def) and C.SeasonEnded(1000 + 56 * 86400, def) and not C.SeasonActive(5, { StartsAt = 0, EndsAt = 0 }), "StartsAt alone dates the season: 8 weeks")
	end
	ProgM.Match(u, { Won = true, Cpu = "Normal", Fighter = fname, Rate = 1, Xp = 90 })
	check(d.Season.Xp > 0, "a match's XP counts for the season (" .. d.Season.Xp .. ")")
	SeasonM.Count(u, "ArcadeClears", 3)
	check(d.Season.Done.S_Arcade3 == true, "a season mission completes and pays season XP")
	send(u, "SeasonClaim", S.Levels, "Free")
	check(not d.Season.Free[tostring(S.Levels)], "a tier not reached cannot be claimed")
	d.Season.Xp = 5 * S.XpPerLevel
	c0 = d.Coins
	send(u, "SeasonClaim", 1, "Free")
	check(d.Season.Free["1"] and d.Coins == c0 + S.Free[1].Coins, "tier 1 free: claimed, coins paid")
	send(u, "SeasonClaim", 1, "Free")
	check(d.Coins == c0 + S.Free[1].Coins, "claimed twice: paid once")
	send(u, "SeasonClaim", 1, "Premium")
	check(not d.Season.Prem["1"] and not d.Owned[S.Premium[1].Item], "premium not bought: its tiers pay nothing")
	send(u, "SeasonClaim", 3, "Free")
	check(not d.Season.Free["3"], "a tier with no reward on that track: nothing")
	-- premium bought late: every premium tier reached is granted inside the purchase itself
	c0 = d.Coins
	check(receipt("sp-0", 7002) == Dec.PurchaseGranted and d.Season.Premium, "the premium track: bought (a receipt, saved)")
	check(d.Owned[S.Premium[1].Item] and d.Owned[S.Premium[3].Item] and d.Season.Prem["5"] and not d.Season.Prem["6"] and d.Coins == c0 + S.Premium[2].Coins + S.Premium[5].Coins, "premium bought at tier 5: tiers 1 to 5 granted at once, tier 6 not")
	c0 = d.Coins
	check(receipt("sp-0", 7002) == Dec.PurchaseGranted and d.Coins == c0, "the same receipt again: nothing twice")
	check(receipt("sp-1", 7002) == Dec.PurchaseGranted and d.Coins == c0 + Purch.SeasonRefund, "premium again: refunded in coins")
	-- CLAIM ALL: what is left on both tracks, once
	c0 = d.Coins
	send(u, "SeasonClaimAll")
	check(d.Season.Free["2"] and d.Owned[S.Free[4].Item] and d.Coins == c0 + S.Free[2].Coins, "CLAIM ALL: everything reached and waiting")
	send(u, "SeasonClaimAll")
	check(d.Coins == c0 + S.Free[2].Coins, "CLAIM ALL again: nothing twice")
	-- TIER SKIP: one tier a purchase, optional; at the top it is paid back in coins
	S.TierSkip.Id = 7003
	check(receipt("sk-0", 7003) == Dec.PurchaseGranted and d.Season.Xp == 6 * S.XpPerLevel, "a tier skip: exactly one tier")
	check(receipt("sk-0", 7003) == Dec.PurchaseGranted and d.Season.Xp == 6 * S.XpPerLevel, "the same skip receipt again: nothing")
	d.Season.Xp = S.Levels * S.XpPerLevel
	c0 = d.Coins
	check(receipt("sk-1", 7003) == Dec.PurchaseGranted and d.Season.Xp == S.Levels * S.XpPerLevel and d.Coins == c0 + S.TierSkip.Refund, "a skip at the last tier: coins instead")
	d.Season.Xp = 6 * S.XpPerLevel
	S.TierSkip.Id = 0
	ProfileM.Leave(u)
	E.__STEP(0.5)
	check(store.data["u951"].Season.Free["1"] == true and store.data["u951"].Season.Premium == true, "the season saves (string keys: a DataStore cannot hold gaps)")
	u = addPlayer("Collector", 951)
	E.__STEP(0.6)
	d = ProfileM.Get(u)
	check(d.Season.Id == S.Id and d.Season.Premium and d.Season.Free["1"] and d.Season.Xp == 6 * S.XpPerLevel, "and loads back the same")
	now = S.EndsAt + 10
	c0 = d.Coins
	SeasonM.Ensure(u)
	check(d.Season.Free["6"] and d.Season.Prem["6"] and d.Owned[S.Premium[6].Item] and d.Coins == c0 + S.Free[6].Coins, "the season ended: everything reached and not claimed is paid")
	ProgM.Match(u, { Won = true, Cpu = "Normal", Fighter = fname, Rate = 1, Xp = 90 })
	check(d.Season.Xp == 6 * S.XpPerLevel, "after the end: no more season XP")
	S.StartsAt, S.EndsAt, S.PremiumProduct.Id = 0, 0, 0
	SeasonM.Now = os.time
	-- THE CLUB: subscription checked with retries; coins once a month, the month's gift kept, club items only while on
	C.Club.Id = "EXP-TEST"
	E.__shared.SUBS = { ["951:EXP-TEST"] = true }
	c0 = d.Coins
	Purch.CheckClub(u)
	local month = C.Month()
	check(d.Club.Active and u:GetAttribute("Club") and d.Owned.BannerClub and d.Coins == c0 + C.Club.MonthlyCoins and d.Club.Month == month, "subscribed: club on, its items, the month's coins")
	Purch.CheckClub(u)
	check(d.Coins == c0 + C.Club.MonthlyCoins, "checked again the same month: coins once")
	send(u, "Equip", "BannerClub")
	check(d.Equipped.Banner == "BannerClub", "club nameplate worn")
	E.__shared.SUB_FAIL = 99
	Purch.Backoff = 0.05
	E.task.spawn(Purch.CheckClub, u)
	E.__STEP(1)
	E.__shared.SUB_FAIL = 0
	check(d.Club.Active, "a failed check takes nothing away")
	E.__shared.SUBS = {}
	MPS.Parent = MPS.Parent
	Players.UserSubscriptionStatusChanged:Fire(u, "EXP-TEST")
	E.__STEP(0.5)
	check(not d.Club.Active and d.Equipped.Banner == nil and d.Owned.BannerClub, "the subscription ended (Roblox says so): club items come off, still owned for a return")
	send(u, "Equip", "BannerClub")
	check(d.Equipped.Banner == nil, "and cannot be worn until the club is back")
	C.Club.Id = ""
	skin.Sheets = realSheets -- (put back as it was)
	Players.PlayerRemoving:Fire(u)
	E.__STEP(0.5)
	-- THE SEASON SCREEN (client): no button while no season runs; then the track, CLAIM, the missions
	local MenuC = env.require(cfolder.Menu)
	MenuC.Go("Progress")
	E.__STEP(1.2)
	local pbox = p1.PlayerGui.DuelMenu.Progress.Stage.Box
	check(not pbox.Btn_SEASON.Visible, "no season dated: no SEASON button (no half-made pass on screen)")
	local t0 = E.os.time()
	S.StartsAt, S.EndsAt = t0 - 100, t0 + 3 * 86400 + 3600
	SeasonM.Now = E.os.time
	SeasonM.Ensure(p1)
	ProfileM.Get(p1).Season.Xp = 2 * S.XpPerLevel + 10
	ProfileM.Send(p1)
	E.__STEP(0.2)
	MenuC.Go("Main")
	E.__STEP(1.2)
	MenuC.Go("Progress")
	E.__STEP(1.2)
	check(pbox.Btn_SEASON.Visible, "a season running: the SEASON button shows")
	click(pbox.Btn_SEASON)
	E.__STEP(1.2)
	local sbox = p1.PlayerGui.DuelMenu.Season.Stage.Box
	local SeasonC = env.require(cfolder.SeasonScreen)
	local function cell(lv, track)
		return SeasonC.Cell(lv, track)
	end
	check(MenuC.Current == "Season" and S.Name:find(sbox.Title.Text, 1, true) and sbox.Left.Text:find("3D", 1, true) and sbox.Left.Text:find("LEFT", 1, true) and sbox.Left.Text:find("%d%d %u%u%u") and sbox.Level.Text == "TIER 2 / " .. S.Levels, "SEASON: name, time left and the end date, tier")
	check(cell(1, "Free").Edge.Color ~= cell(4, "Free").Edge.Color and not cell(1, "Free").Shade.Visible and cell(4, "Free").Shade.Visible and cell(1, "Premium").Lock.Visible, "reached rewards can be claimed; premium shows its lock; later tiers are dimmed")
	check(sbox.PremiumNote.Text == "PREMIUM: NOT ON SALE YET" and not sbox.Btn_PREMIUM.Visible and not sbox.Btn_SKIP.Visible, "premium and tier skip with product id 0: said so, no buttons")
	S.PremiumProduct.Id = 7002
	SeasonC.Refresh()
	check(not C.PremiumOnSale(S) and not sbox.Btn_PREMIUM.Visible, "a product but skins not uploaded yet: still not sold")
	do -- every premium skin uploaded: sold, with Roblox's own price
		local was = {}
		for _, r in pairs(S.Premium) do
			local it = r.Item and C.ById[r.Item]
			if it and it.Kind == "Skin" then
				was[it] = it.Sheets
				it.Sheets = { 5 }
			end
		end
		SeasonC.Refresh()
		E.__STEP(0.3)
		SeasonC.Refresh()
		check(C.PremiumOnSale(S) and sbox.Btn_PREMIUM.Visible and not sbox.PremiumNote.Visible, "every skin uploaded and a product: UNLOCK PREMIUM shows (" .. sbox.Btn_PREMIUM.Label.Text .. ")")
		for it, sheets in pairs(was) do
			it.Sheets = sheets
		end
	end
	S.PremiumProduct.Id = 0
	SeasonC.Refresh()
	if not ProfileM.Loaded(p1) then
		local c0 = ProfileM.Get(p1).Coins
		click(cell(1, "Free").Frame)
		E.__STEP(0.3)
		check(ProfileM.Get(p1).Coins == c0 and not cell(1, "Free").Done.Visible, "a claim on a profile that did not load: refused (nothing paid that cannot be saved)")
		ProfileM.Load(p1)
		SeasonM.Ensure(p1)
		ProfileM.Get(p1).Season.Xp = 2 * S.XpPerLevel + 10
		ProfileM.Send(p1)
		E.__STEP(0.3)
	end
	local c1 = ProfileM.Get(p1).Coins
	click(cell(1, "Free").Frame)
	E.__STEP(0.3)
	check(ProfileM.Get(p1).Coins == c1 + S.Free[1].Coins and cell(1, "Free").Done.Visible, "a waiting tier pressed: paid by the server, shown CLAIMED")
	check(sbox.Btn_CLAIMALL.Label.Text == "CLAIM ALL (1)", "CLAIM ALL counts what is waiting")
	click(sbox.Btn_CLAIMALL)
	E.__STEP(0.3)
	check(ProfileM.Get(p1).Coins == c1 + S.Free[1].Coins + S.Free[2].Coins and sbox.Btn_CLAIMALL.Label.Text == "NOTHING TO CLAIM", "CLAIM ALL: all paid")
	-- missions: today, this week, the season
	check(sbox.Mission3.Visible and not sbox.Mission4.Visible, "TODAY: three daily missions")
	click(sbox.Tab_WEEK)
	check(sbox.Mission5.Visible and not sbox.Mission6.Visible, "THIS WEEK: five weekly missions")
	click(sbox.Tab_SEASON)
	check(sbox.Mission1.Desc.Text == S.Missions[1].Text and sbox.Mission1.Count.Text:find("/ " .. S.Missions[1].Goal, 1, true), "THE SEASON: its missions with their progress")
	-- every reward can be seen before buying: each tier of both tracks previews without an error
	local names, bare = 0, {}
	for lv = 1, S.Levels do
		for _, track in ipairs({ "Free", "Premium" }) do
			if S[track][lv] then
				SeasonC.Select(lv, track, true)
				SeasonC.ScrollTo(lv, true)
				E.__STEP(0.04)
				local it = S[track][lv].Item and C.ById[S[track][lv].Item]
				names += sbox.Preview.ItemName.Text == (it and it.Name or S[track][lv].Coins .. " CLASH COINS") and 1 or 0
				if #sbox.Preview.Well:GetChildren() < 6 or not cell(lv, track) or not cell(lv, track).Pic.Visible then
					table.insert(bare, track .. lv)
				end
			else
				names += 1
			end
		end
	end
	check(names == 2 * S.Levels and #bare == 0, "every tier of both tracks has its picture and a live preview (" .. table.concat(bare, ",") .. ")")
	check(cell(S.Levels, "Premium") ~= nil and not sbox.Btn_NEXT.Visible, "the row scrolls to tier " .. S.Levels)
	click(sbox.Btn_PREV)
	E.__STEP(1)
	check(sbox.Btn_NEXT.Visible, "< goes back along the row")
	click(sbox.Btn_BACK)
	E.__STEP(1.2)
	check(MenuC.Current == "Progress", "BACK returns to PROGRESS")
	S.StartsAt, S.EndsAt = 0, 0
	MenuC.Go("Main")
	E.__STEP(1.2)
	errors("cosmetics")
end

-- PROGRESSION (master plan phase 9): levels, mastery, missions, login gifts; all in the profile, schema 4
do
	local ProfileM = env.require(sfolder.Profile)
	local Prog = env.require(sfolder.Progress)
	local PG = env.require(RS.Duels.Progression)
	local PC = DuelConfig.Progression
	-- a fixed midday clock: the whole block happens on one UTC day (the mock clock runs for hours)
	local realNow = Prog.Now
	local noon = (PG.Day(realNow()) + 2) * 86400 + 43200
	Prog.Now = function()
		return noon
	end
	-- the curve
	local l1, into1, need1 = PG.LevelOf(0)
	local l2, into2 = PG.LevelOf(PC.LevelBase + 5)
	check(l1 == 1 and into1 == 0 and need1 == PC.LevelBase and l2 == 2 and into2 == 5, "levels: LevelBase XP to level 2")
	check(PG.LevelOf(10 ^ 9) == PC.MaxLevel and PG.MasteryOf(10 ^ 9) == PC.Mastery.Max, "levels and mastery stop at their max")
	check(PG.Week(PG.Day(1700438400)) == PG.Week(PG.Day(1700438400 + 6 * 86400)) and PG.Week(PG.Day(1700438400)) ~= PG.Week(PG.Day(1700438400 + 7 * 86400)), "a week is Monday to Sunday (UTC)")
	-- saved data is checked
	local junk = PG.Clean({ Xp = -4, Mastery = { KODI = 50, NOBODY = 9 }, Daily = { { Id = "D_Play3", N = 99 }, { Id = "W_Win8", N = 1 }, { Id = "nope" } }, Rerolls = 50, LoginStep = 99 })
	check(junk.Xp == 0 and junk.Mastery.KODI == 50 and junk.Mastery.NOBODY == nil and #junk.Daily == 1 and junk.Daily[1].N == 3 and junk.Rerolls == PC.Missions.Rerolls and junk.LoginStep == #PC.Login, "saved progression is checked before it is kept")
	-- a new player: three dailies, three weeklies, the first login gift
	local pp = addPlayer("Climber", 1801)
	E.__STEP(0.5)
	local d = ProfileM.Get(pp)
	local g = d.Prog
	check(#g.Daily == PC.Missions.Daily and #g.Weekly == PC.Missions.Weekly and g.Rerolls == PC.Missions.Rerolls, "missions are dealt on join")
	check(g.LoginStep == 1 and d.Coins == DuelConfig.Shop.StartCoins + PC.Login[1], "the first login gift")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	pp = addPlayer("Climber", 1801)
	E.__STEP(0.5)
	check(ProfileM.Get(pp).Prog.LoginStep == 1, "joining again the same day: no second gift")
	d, g = ProfileM.Get(pp), ProfileM.Get(pp).Prog
	-- a match: XP, mastery, missions that count matches
	for i = 1, #g.Daily do
		g.Daily[i] = { Id = ({ "D_Play3", "D_Combo5", "D_Fighters2" })[i], N = 0 }
	end
	local c0 = d.Coins
	local out = Prog.Match(pp, { Won = true, Cpu = "Hard", Fighter = "KODI", Rate = 1, Xp = 120 })
	check(out and out.Xp == 120 and g.Xp >= 120 and g.Mastery.KODI == PC.Mastery.Win, "a CPU win pays XP and fighter mastery")
	check(g.Daily[1].N == 1 and g.Daily[3].N == 1, "missions count the match and the fighter")
	Prog.Match(pp, { Won = false, Fighter = "KODI", Rate = 1, Xp = 90 })
	check(g.Daily[3].N == 1, "the same fighter twice is still one fighter")
	check(Prog.Match(pp, { Won = true, Fighter = "VOLT", Rate = 0, Xp = 90 }) == nil and g.Daily[1].N == 2, "a match too short to pay coins pays no XP and counts for nothing")
	Prog.Match(pp, { Won = false, Fighter = "VOLT", Rate = 1, Xp = 90 })
	check(g.Daily[1].N == 3 and g.Daily[3].N == 2, "missions finish")
	check(d.Coins >= c0 + PG.Mission("D_Play3").Coins + PG.Mission("D_Fighters2").Coins, "finished missions pay their coins")
	-- hits: counted in the profile, a 5-hit combo finishes its mission
	Prog.Hit(pp, { Damage = 5 }, 4)
	check(g.Daily[2].N == 0, "a 4-hit combo is not a 5-hit combo")
	Prog.Hit(pp, { Damage = 5 }, 5)
	check(g.Daily[2].N == 1, "a 5-hit combo")
	do
		local twice = 0
		for _ = 1, 60 do
			for every, n in pairs({ Daily = PC.Missions.Daily, Weekly = PC.Missions.Weekly }) do
				local seen, ids = {}, PG.Pick(every, n)
				twice += #ids == n and 0 or 1
				for _, id in ipairs(ids) do
					twice += seen[PG.Mission(id).Stat] and 1 or 0
					seen[PG.Mission(id).Stat] = true
				end
			end
		end
		check(twice == 0, "a list never asks for the same thing twice")
	end
	-- the whole list done: a bonus, once
	check(PG.Done(g.Daily) == 3 and g.AllDaily == true, "all three dailies done: the bonus is marked as paid")
	do
		local c, x = d.Coins, g.Xp
		Prog.Hit(pp, { Damage = 5 }, 6)
		check(d.Coins == c and g.Xp == x, "and it is not paid again")
		check(PG.Clean({ AllDaily = true }).AllDaily == true and PG.Clean({ AllDaily = 5 }).AllDaily == false, "the paid mark is saved, and checked on load")
		local keep, was = g.Weekly, g.AllWeekly
		g.Weekly, g.AllWeekly = { { Id = "W_Special60", N = 59 }, { Id = "W_Grab25", N = 25 } }, false
		Prog.Hit(pp, { Damage = 5, Special = true }, 2)
		check(g.AllWeekly and d.Coins >= c + PG.Mission("W_Special60").Coins + PC.Missions.AllWeekly.Coins, "the last weekly pays its coins and the weekly bonus")
		g.Weekly, g.AllWeekly = keep, was
	end
	-- levels pay coins and the milestone titles
	local lv = PG.LevelOf(g.Xp)
	local c1 = d.Coins
	Prog.Tutorial(pp, 150)
	check(g.Xp > 0 and (PG.LevelOf(g.Xp) == lv or d.Coins > c1), "a level up pays coins")
	g.Xp = 0
	local need = 0
	for l = 1, 9 do
		need += PC.LevelBase + (l - 1) * PC.LevelStep
	end
	Prog.Arcade(pp)
	g.Xp = need - 1
	Prog.Tutorial(pp, 150)
	check(PG.LevelOf(g.Xp) >= 10 and d.Owned.TitleLevel10 == true, "level 10 gives its title (not sold for coins)")
	check(not ProfileM.Buy(pp, "TitleLevel10") and DuelConfig.ShopById.TitleLevel10.Price == nil, "progression titles have no price")
	-- reroll: once a day, only an unfinished daily
	local done = g.Daily[1].Id
	send(pp, "Reroll", 1)
	check(g.Daily[1].Id == done and g.Rerolls == 1, "a finished mission cannot be rerolled")
	local old = g.Daily[2].Id
	g.Daily[2].N = 0
	send(pp, "Reroll", 2)
	check(g.Daily[2].Id ~= old and g.Rerolls == 0 and g.Daily[2].N == 0, "REROLL swaps an unfinished daily")
	local now2 = g.Daily[2].Id
	send(pp, "Reroll", 2)
	send(pp, "Reroll", "x")
	send(pp, "Reroll", 99)
	check(g.Daily[2].Id == now2, "no free reroll left: nothing changes")
	-- the next day: new dailies, the next gift; the weekly list stays until Monday
	local weekly = g.Weekly[1].Id
	local today = PG.Day(Prog.Now())
	local tomorrow = (today + 1) * 86400 + 60
	Prog.Now = function()
		return tomorrow
	end
	local c2 = d.Coins
	Prog.Join(pp)
	check(g.LoginStep == 2 and d.Coins == c2 + PC.Login[2] and g.Rerolls == PC.Missions.Rerolls and g.Day == PG.Day(tomorrow), "a new day: the next login gift and fresh dailies")
	check(PG.Week(today + 1) ~= PG.Week(today) or g.Weekly[1].Id == weekly, "weekly missions last the week")
	-- the gift cycle never resets: after the last step it starts again, without a penalty for missed days
	g.LoginStep = #PC.Login
	Prog.Now = function()
		return tomorrow + 9 * 86400
	end
	Prog.Join(pp)
	check(g.LoginStep == 1, "after the last gift the cycle starts again")
	Prog.Now = function()
		return noon
	end
	-- saved with the profile
	local store = E.__shared.STORES["DuelProfile_v1"]
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	check(store.data["u1801"].Prog and store.data["u1801"].Prog.Xp == g.Xp and store.data["u1801"].SchemaVersion == ProfileM.Version, "progression is saved in the profile (current schema)")
	-- the PROGRESS screen (the local player's own profile, on the real clock)
	Prog.Now = realNow
	local MenuC = env.require(cfolder.Menu)
	local g1 = ProfileM.Get(p1).Prog
	g1.Daily[1] = { Id = "D_Play3", N = 1 }
	g1.Rerolls = 1
	ProfileM.Changed(p1)
	E.__STEP(0.2)
	MenuC.Go("Main")
	E.__STEP(1)
	local mmNav = p1.PlayerGui.DuelMenu.Main.Stage.Left.Nav
	click(mmNav.Opt_Progress)
	E.__STEP(1)
	local pbox = p1.PlayerGui.DuelMenu.Progress.Stage.Box
	local lvl = PG.LevelOf(g1.Xp)
	check(p1.PlayerGui.DuelMenu.Progress.Visible and pbox.Level.Text == "LEVEL " .. lvl, "PROGRESS shows your level")
	local row = pbox.Daily.Mission1
	check(row.Desc.Text == "PLAY 3 MATCHES" and row.Count.Text == "1 / 3" and row.Btn_REROLL.Visible, "a daily mission row: text, count, REROLL")
	check(pbox.Gift1.BackgroundColor3 == DuelConfig.Ui.Gold, "today's login gift is lit")
	click(row.Btn_REROLL)
	E.__STEP(0.3)
	check(g1.Daily[1].Id ~= "D_Play3" and g1.Rerolls == 0 and not row.Btn_REROLL.Visible, "REROLL from the screen")
	local PS = env.require(cfolder.ProgressScreen)
	PS.Event({ Kind = "Level", Level = 3, Coins = 25 })
	PS.Event({ Kind = "Mission", Text = "WIN 2 MATCHES", Coins = 40 })
	E.__STEP(0.1)
	local toastL = p1.PlayerGui.DuelOver.Toast
	check(toastL.Visible and toastL.Text:find("LEVEL 3", 1, true), "level up toast")
	E.__STEP(2.5)
	check(toastL.Text:find("MISSION DONE", 1, true), "toasts queue: the next one follows")
	pbox.Btn_BACK.Activated:Fire()
	E.__STEP(1)
	check(MenuC.Current == "Main", "BACK leaves PROGRESS")
	errors("progression")
end

-- PROFILE (master plan 9): profile card numbers, achievements (badges only once created), arcade endings
do
	local PG = env.require(RS.Duels.Progression)
	local EndingsM = env.require(RS.Duels.Endings)
	local Prog = env.require(sfolder.Progress)
	local ProfileM = env.require(sfolder.Profile)
	-- data: every fighter has an ending; achievements are sane and wait for their badges
	for _, r in ipairs(DuelConfig.Roster) do
		local e = EndingsM[r.Name]
		check(e and type(e.Title) == "string" and #e.Lines >= 3, r.Name .. ": an arcade ending")
	end
	local nEnd = 0
	for _ in pairs(EndingsM) do
		nEnd += 1
	end
	check(nEnd == #DuelConfig.Roster, "one ending per fighter, no extras")
	local ids, blank = {}, PG.Blank()
	for _, a in ipairs(DuelConfig.Achievements) do
		check(not ids[a.Id] and a.Goal > 0 and a.Badge == 0 and type(PG.AchValue(a.Stat, blank, 0, false)) == "number", a.Id .. ": a known stat, a goal, no made-up badge id")
		ids[a.Id] = true
	end
	-- old records: the new fields start empty, junk is dropped
	local old = PG.Clean({ Xp = 50, Mastery = { KODI = 10 } })
	-- slot 1: KAZE, then HOKU, now KODI; slot 9: HAYATE, now RIME. Saves keyed by the old names are carried over
	local mig = PG.Clean({ Mastery = { KAZE = 40, HAYATE = 7 }, Stats = { Played = { HOKU = 3, HAYATE = 2 } }, Endings = { KAZE = true, HAYATE = true } })
	check(mig.Mastery.KODI == 40 and mig.Mastery.KAZE == nil and mig.Stats.Played.KODI == 3 and mig.Endings.KODI == true, "old KAZE / HOKU progress (mastery, matches played, ending) moves to KODI")
	check(mig.Mastery.RIME == 7 and mig.Stats.Played.RIME == 2 and mig.Endings.RIME == true and mig.Mastery.HAYATE == nil, "old HAYATE progress moves to RIME")
	local names = {}
	for _, r in ipairs(DuelConfig.Roster) do
		names[r.Name] = true
		for _, gone in ipairs({ "KAZE", "HOKU", "HAYATE", "LIN BRINGS", "LIN'S" }) do
			check(not string.find(string.upper(r.Lore), gone, 1, true), r.Name .. "'s story no longer mentions " .. gone)
		end
		check(EndingsM[r.Name] ~= nil and r.Kit.UltFx ~= nil, r.Name .. " has an ending and an ultimate look")
	end
	check(not names.KAZE and not names.HOKU and not names.HAYATE and DuelConfig.Roster[1].Name == "KODI" and DuelConfig.Roster[9].Name == "RIME" and #DuelConfig.Roster == 17, "KODI holds slot 1 and RIME slot 9")
	local mig2 = PG.Clean({ Mastery = { LIN = 12 }, Stats = { Played = { LIN = 4 } }, Endings = { LIN = true } })
	check(mig2.Mastery.SUMI == 12 and mig2.Mastery.LIN == nil and mig2.Stats.Played.SUMI == 4 and mig2.Endings.SUMI == true, "old LIN progress moves to SUMI")
	local R = DuelConfig.Reserve.LIN
	check(not names.LIN and DuelConfig.Roster[10].Name == "SUMI" and R.Entry.Name == "LIN" and R.Sheets[1] > 0 and R.Abilities.Q and R.Abilities.E and R.Ultimate and #R.Ending.Lines == 3, "SUMI holds slot 10; LIN waits in the reserve with her moves, art and ending")
	check(DuelConfig.Reserve.HAYATE.Entry.Name == "HAYATE" and DuelConfig.Reserve.HAYATE.Sheet > 0, "HAYATE waits in the reserve with his art, for a future release")
	local junk = PG.Clean({ Stats = { Played = { KODI = 3, NOPE = 9 }, BestCombo = -4, Streak = 2, BestStreak = 1 }, Endings = { KODI = true, VOLT = "yes", NOPE = true }, Ach = { FirstWin = true, Fake = true } })
	check(junk.Stats.Played.KODI == 3 and junk.Stats.Played.NOPE == nil and junk.Stats.BestCombo == 0 and junk.Stats.BestStreak == 2, "saved stats are checked (names, ranges, best streak never below the current one)")
	check(junk.Endings.KODI and not junk.Endings.VOLT and not junk.Endings.NOPE and junk.Ach.FirstWin and not junk.Ach.Fake, "saved endings and achievements are checked")
	-- the server: a fresh player
	local pp = addPlayer("Carder", 1901)
	E.__STEP(0.5)
	local d = ProfileM.Get(pp)
	local g = d.Prog
	check(g.Stats and g.Endings and g.Ach and next(g.Ach) == nil, "a new player starts with an empty card")
	for _ = 1, 5 do
		Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "KODI", Rate = 1, Xp = 90 })
	end
	Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "VOLT", Rate = 1, Xp = 90 })
	check(g.Stats.Played.KODI == 5 and g.Stats.Played.VOLT == 1 and PG.Favourite(g) == "KODI", "fighters played are counted; the favourite is the most played")
	check(g.Stats.Streak == 6 and g.Stats.BestStreak == 6 and g.Ach.Streak5, "the win streak, and ON A ROLL at 5")
	Prog.Match(pp, { Won = false, Cpu = "Easy", Fighter = "VOLT", Rate = 1, Xp = 90 })
	check(g.Stats.Streak == 0 and g.Stats.BestStreak == 6, "a loss ends the streak; the best stays")
	Prog.Match(pp, { Won = true, Cpu = "Easy", Fighter = "KODI", Rate = 0, Xp = 90 })
	check(g.Stats.Played.KODI == 5, "a match too short to pay does not count on the card either")
	check(not g.Ach.FirstWin, "FIRST LIGHT waits for a real win on the record")
	d.Wins = 1
	Prog.Achievements(pp)
	check(g.Ach.FirstWin, "and comes with it")
	Prog.Hit(pp, { Damage = 5 }, 10, nil)
	check(g.Stats.BestCombo == 10 and g.Ach.Combo10, "the best combo, and TEN-HIT STRING at 10")
	Prog.Hit(pp, { Damage = 5 }, 4, nil)
	check(g.Stats.BestCombo == 10, "a shorter combo leaves the best alone")
	Prog.Arcade(pp, "KODI")
	check(g.Endings.KODI and g.Ach.Arcade1 and not g.Ach.ArcadeAll, "an arcade clear keeps that fighter's ending (FIRST ENDING)")
	Prog.Arcade(pp, "NOPE")
	check(g.Endings.NOPE == nil, "only real fighters' endings")
	check(#Prog.Awarded == 0, "no Roblox badge is asked for while the badge ids are 0")
	DuelConfig.Achievements[1].Badge = 4242 -- (test only) pretend FIRST LIGHT has a badge
	g.Ach.FirstWin = nil
	Prog.Achievements(pp)
	check(#Prog.Awarded == 1 and Prog.Awarded[1][2] == 4242 and Prog.Awarded[1][1] == 1901, "a created badge is awarded with the achievement")
	DuelConfig.Achievements[1].Badge = 0
	-- it saves and loads back
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	pp = addPlayer("Carder", 1901)
	E.__STEP(0.5)
	local g2 = ProfileM.Get(pp).Prog
	check(g2.Stats.BestCombo == 10 and g2.Stats.BestStreak == 6 and g2.Endings.KODI and g2.Ach.Combo10, "the card, endings and achievements are saved")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	-- the screen (p1)
	local d1 = ProfileM.Get(p1)
	local g1 = d1.Prog
	Prog.Arcade(p1, "VOLT")
	E.__STEP(0.2)
	local ES = env.require(cfolder.EndingScreen)
	local endGui = p1.PlayerGui:FindFirstChild("DuelEnding")
	check(ES.Open == "VOLT" and endGui and endGui.Enabled and endGui.Stage.Title.Text:find("PAID IN FULL", 1, true) and ES.Shown == 1, "the arcade ending plays after the clear, a line at a time")
	ES.Next()
	check(ES.Shown == 2 and endGui.Stage.Line2.Text == EndingsM.VOLT.Lines[2], "a click shows the next line")
	E.__STEP(ES.LineTime + 0.1)
	check(ES.Shown == 3 and endGui.Stage.Btn_CONTINUE.Visible, "the last line brings CONTINUE")
	click(endGui.Stage.Btn_CONTINUE)
	check(ES.Open == nil and not endGui.Enabled, "CONTINUE closes it")
	do -- ALL MASTERY: every fighter, their level and the next reward
		local MSc = env.require(cfolder.MasteryScreen)
		Menu.Go("Progress")
		E.__STEP(1)
		click(p1.PlayerGui.DuelMenu.Progress.Stage.Box.Btn_MASTERY)
		E.__STEP(1)
		local mbox = p1.PlayerGui.DuelMenu.Mastery.Stage.Box
		check(Menu.Current == "Mastery" and #MSc.Data.Mastery == 0 and mbox.List["Row" .. #DuelConfig.Roster].Visible, "ALL MASTERY lists every fighter")
		MSc.Apply({ Mastery = { KODI = 1e9 } })
		check(mbox.List.Row1.Gift.Text == "MASTERED" and mbox.List.Row2.Gift.Text == "LV 5: +50 COINS", "a mastered fighter, and the next reward of the rest")
		check(select(3, MSc.Next(15)) == true and MSc.Next(20) == nil, "the last level gives the title, then nothing more")
		mbox.Btn_BACK.Activated:Fire()
		E.__STEP(1)
		check(Menu.Current == "Progress", "BACK returns to PROGRESS")
	end
	Menu.Go("Main")
	E.__STEP(1)
	click(p1.PlayerGui.DuelMenu.Main.Stage.Left.Nav.Opt_Profile)
	E.__STEP(1)
	local pbox = p1.PlayerGui.DuelMenu.Profile.Stage.Box
	check(p1.PlayerGui.DuelMenu.Profile.Visible and pbox.Card.Rows.Level.Value.Text == "LEVEL " .. PG.LevelOf(g1.Xp), "PROFILE shows your level")
	check(pbox.Card.Rows.Record.Value.Text == (d1.Wins .. " W  /  " .. d1.Losses .. " L"), "your record (" .. pbox.Card.Rows.Record.Value.Text .. ")")
	check(pbox.Endings.End_VOLT.Label.Text == "VOLT" and pbox.Endings.End_KODI.Label.Text == (g1.Endings.KODI and "KODI" or "???"), "the gallery shows endings you have seen, ??? for the rest")
	check(pbox.Achievements.Arcade1.State.Text == "DONE" and pbox.Achievements.Wins50.State.Text:find("/ 50", 1, true), "achievements: DONE, or how far along")
	click(pbox.Endings.End_VOLT)
	check(ES.Open == "VOLT", "a seen ending plays again from the gallery")
	ES.Close()
	click(pbox.Endings.End_TINK)
	check(ES.Open == nil or g1.Endings.TINK, "an ending not seen yet stays locked")
	pbox.Btn_BACK.Activated:Fire()
	E.__STEP(1)
	check(Menu.Current == "Main", "BACK leaves PROFILE")
	errors("profile")
end

-- ONLINE (master plan 8, part): waiting alone shows the time and offers a CPU after 20 s (labelled CPU);
-- leaderboards of online wins and best online streak (OrderedDataStore, gentle writes, cached reads)
do
	local LB = env.require(sfolder.Leaderboard)
	local Prog = env.require(sfolder.Progress)
	local ProfileM = env.require(sfolder.Profile)
	local BS = env.require(cfolder.BoardScreen)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	-- in line: the box over the game says what is going on
	forgive()
	send(p1, "Queue", "Casual1", 3)
	E.__STEP(0.6)
	local wbox = p1.PlayerGui.DuelOver:FindFirstChild("QueueBox")
	do -- waiting alone you can still move about the stage
		local InputX = env.require(cfolder.Input)
		local hw = p1.Character and p1.Character:FindFirstChildOfClass("Humanoid")
		InputX.Press("Right")
		E.__STEP(0.1)
		local dir = hw and hw.MoveDirection
		InputX.Release("Right")
		E.__STEP(0.05)
		check(dir and dir.X > 0, "in line: you can walk while you wait")
	end
	check(wbox and wbox.Visible and wbox.Mode.Text == "CASUAL 1V1" and wbox.Time.Text == "0:00" and wbox.Well.Visible and wbox.Btn_CANCEL.Visible and not wbox.Btn_PLAYWITHCPUS.Visible, "in line: the mode, the time waited, CANCEL")
	E.__STEP(12)
	local waited = math.floor(DuelConfig.Now() - p1:GetAttribute("QueueAt"))
	check(waited >= 12 and waited <= 13 and wbox.Time.Text == string.format("0:%02d", waited) and not wbox.Well.Visible and wbox.Btn_CANCEL.Visible and not wbox.Btn_PLAYWITHCPUS.Visible, "the time waited counts up, in a slim pill that leaves the hall free")
	send(p1, "QueueCpu")
	E.__STEP(2.5)
	check(p1:GetAttribute("Queue") == "Casual1", "no CPU before the offer is up")
	E.__STEP(ModesM.CpuAfter - 14)
	check(wbox.Btn_PLAYWITHCPUS.Visible, "after " .. ModesM.CpuAfter .. " s: PLAY WITH CPUS")
	click(wbox.Btn_PLAYWITHCPUS)
	E.__STEP(0.3)
	check(p1.PlayerGui.DuelOver.Found.Visible and p1.PlayerGui.DuelOver.Found.Banner:GetAttribute("Text") == "MATCH FOUND!" and not wbox.Visible, "MATCH FOUND! across the screen")
	E.__STEP(ModesM.FoundTime)
	local inst = MM.Of(p1)
	local cpuBody = MM.Cpu(inst)
	check(inst and inst.Kind == "online" and cpuBody and cpuBody:GetAttribute("Cpu") == true and cpuBody:GetAttribute("Partner") and p1:GetAttribute("Fighter") == 3, "a casual match against a CPU, labelled CPU, with your fighter")
	E.__STEP(0.1)
	check(not wbox.Visible and not p1.PlayerGui.DuelOver.Found.Visible, "and it goes")
	Net.OnServerEvent:Fire(p1, "Leave")
	E.__STEP(0.6)
	-- online stats: only matches against a real player count
	local pp = addPlayer("Boarder", 2001)
	E.__STEP(0.5)
	local st = ProfileM.Get(pp).Prog.Stats
	Prog.Match(pp, { Won = true, Cpu = "Hard", Fighter = "KODI", Rate = 1, Xp = 120 })
	check(st.OnlineWins == 0, "a CPU win never reaches the online numbers")
	Prog.Match(pp, { Won = true, Fighter = "KODI", Rate = 1, Online = true, Xp = 90 })
	Prog.Match(pp, { Won = true, Fighter = "KODI", Rate = 1, Online = true, Xp = 90 })
	Prog.Match(pp, { Won = false, Fighter = "KODI", Rate = 1, Online = true, Xp = 90 })
	check(st.OnlineWins == 2 and st.OnlineStreak == 0 and st.OnlineBest == 2, "online wins and the best online streak")
	-- writes: the first goes out at once, later ones wait out the gap, lower values are ignored
	LB.Submit(pp, "Streak", 2)
	LB.Step()
	E.__STEP(0.05)
	local wins = E.__shared.STORES["DuelBoardStreak_v1"]
	check(wins and wins.data["2001"] == 2, "a board value is written under the UserId")
	LB.Submit(pp, "Streak", 2)
	check(LB.Pending[pp] == nil, "the same value is never sent twice")
	LB.Submit(pp, "Streak", 3)
	LB.Step()
	E.__STEP(0.05)
	check(wins.data["2001"] == 2 and LB.Pending[pp] and LB.Pending[pp].Streak == 3, "the next write waits for the gap")
	E.__STEP(DuelConfig.Online.BoardWriteGap)
	LB.Step()
	E.__STEP(0.05)
	check(wins.data["2001"] == 3, "and then goes out")
	LB.Submit(pp, "Streak", 4)
	LB.Flush(pp)
	E.__STEP(0.05)
	check(wins.data["2001"] == 4, "leaving sends the last value straight away")
	LB.Submit(pp, "Nope", 9)
	LB.Submit(pp, "Streak", 0 / 0)
	check(LB.Pending[pp] == nil, "unknown boards and bad numbers are ignored")
	-- reads: sorted, ranked, named, cached
	wins.data["9001"], wins.data["9002"] = 10, 1
	local rows = LB.Get("Streak")
	check(#rows >= 3 and rows[1].UserId == 9001 and rows[1].Rank == 1 and rows[2].UserId == 2001, "a board is sorted and ranked")
	wins.data["9003"] = 99
	check(LB.Get("Streak")[1].UserId == 9001, "boards are cached between refreshes")
	E.__STEP(DuelConfig.Online.BoardRefresh + 1)
	check(LB.Get("Streak")[1].UserId == 9003, "and fetched again when stale")
	ProfileM.Leave(pp)
	E.__STEP(0.3)
	-- the screen
	send(p1, "Board", "Nope")
	send(p1, "Board", 42)
	Menu.Go("Profile")
	E.__STEP(1)
	click(p1.PlayerGui.DuelMenu.Profile.Stage.Box.Btn_BOARDS)
	E.__STEP(1)
	local bbox = p1.PlayerGui.DuelMenu.Boards.Stage.Box
	check(Menu.Current == "Boards" and BS.Tab == "Ranked1" and BS.Data.Ranked1, "LEADERBOARDS opens on RANKED 1V1")
	click(bbox.Tab_Streak)
	E.__STEP(0.5)
	check(bbox.List.Row1.Visible and bbox.List.Row1.Who.Text == "User9003" and bbox.List.Row1.Rank.Text == "#1", "the top of the board, with names")
	check(bbox.Mine.Text:find("YOU: ", 1, true), "and your own number")
	check(bbox.List.Row1.Chip.BackgroundColor3 == DuelConfig.Ui.Gold and bbox.Cols.Value.Text ~= "", "the top three get medal chips; the value column says what it counts")
	click(bbox.Btn_FRIENDS)
	E.__STEP(0.5)
	check(BS.Friends and BS.Data["Streak/F"], "FRIENDS")
	click(bbox.Btn_WORLD)
	click(bbox.Btn_RANKED)
	E.__STEP(0.5)
	local ladder = p1.PlayerGui.DuelMenu.Rank.Stage.Box
	click(ladder.Ladder.Tier_Gold)
	check(Menu.Current == "Rank" and ladder.Info.TierName.Text == "GOLD" and ladder.Info.Gift1.What.Text:find("700 COINS", 1, true) and ladder.Info.Gift1.State.Text == "LOCKED" and ladder.You.NoRank.Visible, "the rank ladder: nine ranks, and what each one gives")
	click(ladder.Btn_BACK)
	E.__STEP(0.5)
	check(BS.Tab == "Streak" and BS.Data.Streak ~= nil and bbox.Empty.Visible == (#BS.Data.Streak.Rows == 0), "the streak board (an empty board says so)")
	click(bbox.Btn_BACK)
	E.__STEP(1)
	check(Menu.Current == "Profile", "BACK goes back to PROFILE")
	Menu.Go("Main")
	E.__STEP(1)
	errors("online")
end

-- ONLINE MODES: the queues, 2V2 pairing, ranked rules, held disconnects, and matches across servers
do
	local Mk = env.require(sfolder.Matchmaker)
	local Cross = env.require(sfolder.CrossServer)
	local ProfileM = env.require(sfolder.Profile)
	local PartyS = env.require(sfolder.Party)
	local Md = ModesM
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
		Net.OnServerEvent:Fire(p, "PartyLeave")
	end
	E.__STEP(0.6)
	-- the pairing rules on their own
	local function tk(id, at, skill, n)
		local ps = {}
		for i = 1, n or 1 do
			ps[i] = id .. i
		end
		return { Id = id, At = at, Skill = skill, Players = ps }
	end
	local C1, R1, C2 = Md.Get("Casual1"), Md.Get("Ranked1"), Md.Get("Casual2")
	local g = Md.Group({ tk("a", 0, 1000), tk("b", 1, 1300), tk("c", 2, 1080) }, R1, 3)
	check(g and g[1][1].Id == "a" and g[2][1].Id == "c", "ranked pairs the longest wait with the nearest skill")
	check(Md.Group({ tk("a", 0, 1000), tk("b", 0, 1300) }, R1, 5) == nil and Md.Group({ tk("a", 0, 1000), tk("b", 0, 1300) }, R1, 26) ~= nil, "ranked: far apart waits, and the window widens")
	check(Md.Group({ tk("a", 0, 1000), tk("b", 0, 2600) }, R1, 9999) == nil, "ranked never pairs players who are worlds apart")
	check(Md.Group({ tk("a", 0, 1000), tk("b", 0, 1400) }, C1, 1) ~= nil, "casual pairs loosely, at once")
	g = Md.Group({ tk("a", 0, 1000), tk("b", 1, 1100), tk("c", 2, 1200), tk("d", 3, 1300) }, C2, 4)
	check(g and #g[1] == 2 and #g[2] == 2 and g[1][1].Skill + g[1][2].Skill == g[2][1].Skill + g[2][2].Skill, "2V2 of four solo players: even sides")
	g = Md.Group({ tk("duo", 0, 1000, 2), tk("b", 1, 1000), tk("c", 2, 1000), tk("d2", 3, 1000, 2) }, C2, 4)
	check(g and g[1][1].Id == "duo" and g[2][1].Id == "d2", "two friends meet two friends when there are any")
	g = Md.Group({ tk("b", 0, 1000), tk("duo", 1, 1000, 2), tk("c", 2, 1000) }, C2, 4)
	check(g and #g[1] == 2 and g[2][1].Id == "duo", "else two solo players")
	check(Md.Group({ tk("duo", 0, 1000, 2), tk("b", 1, 1000) }, C2, 4) == nil and Md.Strength({ 1000, 1200 }) == 1100 + Md.DuoBonus, "three are not enough; a pair counts a little stronger")

	local q = {}
	for i = 1, 6 do
		q[i] = addPlayer("Queuer" .. i, 3100 + i)
	end
	E.__STEP(0.6)
	-- CASUAL 2V2: a party of two and two solo players
	send(q[1], "PartyCreate")
	send(q[2], "PartyJoin", PartyS.Of(q[1]).Code)
	send(q[2], "PartyQueue", "Casual2")
	check(q[2]:GetAttribute("Queue") ~= "Casual2", "only the party's host can queue it")
	send(q[1], "PartyQueue", "Casual1")
	send(q[1], "PartyQueue", "Casual2")
	check(q[1]:GetAttribute("Queue") == "Casual2" and q[2]:GetAttribute("Queue") == "Casual2" and Mk.Of(q[1]) == Mk.Of(q[2]), "a party queues together")
	send(q[3], "Queue", "Casual2", 3)
	send(q[4], "Queue", "Casual2", 4)
	E.__STEP(Md.Tick + Md.FoundTime + 0.3)
	local inst = MM.Of(q[1])
	check(inst and inst.Size == 4 and inst.Kind == "online" and MM.Of(q[2]) == inst and MM.Of(q[3]) == inst and MM.Of(q[4]) == inst
		and q[1]:GetAttribute("Side") == q[2]:GetAttribute("Side") and q[3]:GetAttribute("Side") == q[4]:GetAttribute("Side") and q[1]:GetAttribute("Side") ~= q[3]:GetAttribute("Side"), "CASUAL 2V2: friends on one side, the others against them")
	E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 0.2)
	local before = q[3].Character.HumanoidRootPart.Position.X
	Net.OnServerEvent:Fire(q[4], "Leave")
	E.__STEP(0.1)
	check(inst.Folder:GetAttribute("DuelPhase") == "fight" and MM.IsCpu(inst.Slots[4]) and MM.Of(q[3]) == inst and before, "2V2: a CPU plays on for whoever leaves")
	for i = 1, 3 do
		Net.OnServerEvent:Fire(q[i], "Leave")
	end
	Net.OnServerEvent:Fire(q[2], "PartyLeave")
	Net.OnServerEvent:Fire(q[1], "PartyLeave")
	E.__STEP(0.6)
	forgive()
	-- MATCH FOUND, then someone cancels: the other goes back in line with the time they had
	send(q[1], "Queue", "Casual1", 1)
	local at0 = q[1]:GetAttribute("QueueAt")
	E.__STEP(2)
	send(q[2], "Queue", "Casual1", 2)
	E.__STEP(Md.Tick + 0.1)
	check(q[1]:GetAttribute("QueueFound") == true, "found")
	send(q[2], "Leave")
	check(q[1]:GetAttribute("QueueFound") == false and q[1]:GetAttribute("Queue") == "Casual1" and q[1]:GetAttribute("QueueAt") == at0 and q[2]:GetAttribute("Queue") == "", "someone cancels a found match: the other keeps their place in line")
	send(q[1], "Leave")
	E.__STEP(0.6)
	forgive()
	-- RANKED: closed until the tutorial is done and level 5
	send(q[1], "Queue", "Ranked1", 1)
	check(q[1]:GetAttribute("Queue") == "", "ranked is closed without the tutorial")
	for i = 1, 2 do
		local d = ProfileM.Get(q[i])
		d.TutorialDone = true
	end
	E.__STEP(0.5)
	send(q[1], "Queue", "Ranked1", 1)
	check(q[1]:GetAttribute("Queue") == "", "and below level " .. Md.RankedLevel)
	for i = 1, 2 do
		ProfileM.Get(q[i]).Prog.Xp = 100000
	end
	E.__STEP(0.5)
	send(q[1], "Queue", "Ranked1", 1)
	check(q[1]:GetAttribute("Queue") == "Ranked1", "then it opens")
	E.__STEP(Md.CpuAfter + 1)
	send(q[1], "QueueCpu")
	E.__STEP(3)
	check(q[1]:GetAttribute("Queue") == "Ranked1", "ranked never offers a CPU")
	send(q[2], "Queue", "Ranked1", 2)
	E.__STEP(Md.Tick + Md.FoundTime + 0.3)
	inst = MM.Of(q[1])
	check(inst and inst.Ranked and MM.Of(q[2]) == inst, "RANKED 1V1 starts")
	E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 2)
	-- a disconnect is held: the match pauses, the clock stops, and they come back as they were
	local b2 = q[2].Character
	b2:SetAttribute("Health", 44)
	b2:SetAttribute("Meter", 30)
	local s2 = q[2]:GetAttribute("Slot")
	local leftClock = inst.Match.st.RoundEnd - DuelConfig.Now()
	local function drop(p)
		table.remove(E.__players, table.find(E.__players, p))
		Players.PlayerRemoving:Fire(p)
		p.Parent = nil
	end
	drop(q[2])
	E.__STEP(0.2)
	check(inst.Folder:GetAttribute("DuelPhase") == "fight" and (inst.Folder:GetAttribute("DuelPausedUntil") or 0) > DuelConfig.Now() + Md.Hold - 2 and not inst.Match:CanAct(), "a ranked disconnect: the match waits " .. Md.Hold .. " s")
	E.__STEP(10)
	local back = addPlayer("Queuer2", 3102)
	E.__STEP(0.2)
	local bb = back.Character
	check(ProfileM.Get(back).Fair.Score == 100 and #ProfileM.Get(back).Fair.Leaves == 0, "back in time: the leave is taken back whole")
	check(MM.Of(back) == inst and back:GetAttribute("Slot") == s2 and bb and bb:GetAttribute("Health") == 44 and bb:GetAttribute("Meter") == 30 and not bb:GetAttribute("Partner"), "back in time: the same seat, health and meter")
	check(inst.Match:CanAct() and inst.Folder:GetAttribute("DuelPausedUntil") == 0 and math.abs((inst.Match.st.RoundEnd - DuelConfig.Now()) - leftClock) < 0.6, "and the clock goes on where it stopped")
	drop(back)
	E.__STEP(Md.Hold + 0.5)
	check(E.game:GetService("DataStoreService"):GetDataStore("DuelProfile_v1").data.u3102.Fair.Score == 90, "a ranked disconnect that never came back: -10, saved")
	check(inst.Folder:GetAttribute("DuelPhase") == "over" and inst.Folder:GetAttribute("DuelWinner") == q[1]:GetAttribute("Side"), "not back in time: the match is the other player's")
	send(q[1], "Rematch")
	check(inst.Folder:GetAttribute("DuelPhase") == "over", "no rematches in ranked")
	send(q[1], "Leave")
	E.__STEP(0.5)

	-- ACROSS SERVERS: this server, and a pretend one that reads and writes the same shared lists
	local realOn = Cross.On
	Cross.On = function()
		return true
	end
	local mem = E.__shared.MEM
	local tp = E.__shared.TELEPORTS
	send(q[3], "Queue", "Casual1", 5)
	E.__STEP(2)
	check(not (mem.DuelQueue1_Casual1 and next(mem.DuelQueue1_Casual1.data)), "this server's own players come first: not shared straight away")
	E.__STEP(Md.Cross.After)
	local L = mem.DuelQueue1_Casual1
	local mineKey, mineRow = next(L.data)
	check(mineRow and mineRow.U[1] == 3103 and mineRow.F[1] == 5 and mineRow.J == E.game.JobId, "after a while: on the shared list, UserId and fighter only")
	-- a player on another server waits too: this server makes the match
	L:SetAsync("other", { U = { 77001 }, F = { 9 }, S = 1000, T = E.os.time(), J = "server-2" }, 45, 1000)
	E.__STEP(Md.Cross.Poll + 2)
	local go = tp[#tp]
	check(go and go.Players[1] == q[3] and go.Options.ReservedServerId and go.Data.m == go.Options.ReservedServerId, "matched across servers: sent to a reserved server")
	local rec = go and mem.DuelMatch1.data[go.Data.m]
	check(rec and rec.Ready and rec.Mode == "Casual1" and #rec.Seats == 2 and L.data.other.C == go.Data.m, "the record has both seats, and the other ticket is claimed for its own server to follow")
	-- the other way round: another server claims ours
	send(q[3], "Leave")
	E.__STEP(0.6)
	check(L.data[mineKey] == nil, "CANCEL takes the ticket off the shared list")
	send(q[4], "Queue", "Casual1", 6)
	E.__STEP(Md.Cross.After + 1)
	local key4
	for k, v in pairs(L.data) do
		if v.U[1] == 3104 then
			key4 = k
		end
	end
	mem.DuelMatch1:SetAsync("their-match", { Mode = "Casual1", Ready = true, Seats = { { U = 77002, F = 2, S = 1 }, { U = 3104, F = 6, S = 2 } } }, 300)
	L:UpdateAsync(key4, function(v, s)
		v.C, v.CT = "their-match", E.os.time()
		return v, s
	end, 45)
	E.__STEP(Md.Cross.Poll + 2)
	check(tp[#tp].Players[1] == q[4] and tp[#tp].Options.ReservedServerId == "their-match", "claimed by another server: follow to its match")
	send(q[4], "Leave")
	-- on the match server: only the listed players get a seat, and it starts when both are there
	check(not Cross.Arrive(q[5], "their-match") and not Cross.Arrive(q[5], "no-such-match") and not Cross.Arrive(q[5], 42), "nobody walks into a match that is not theirs")
	Cross.Host = nil
	mem.DuelMatch1:SetAsync("hosted", { Mode = "Casual1", Ready = true, Seats = { { U = 3105, F = 7, S = 1 }, { U = 3106, F = 8, S = 2 } } }, 300)
	check(Cross.Arrive(q[5], "hosted") and q[5]:GetAttribute("QueueFound") == true and MM.Of(q[5]) == nil, "the first to arrive waits")
	check(Cross.Arrive(q[6], "hosted"), "the second arrives")
	E.__STEP(0.7)
	inst = MM.Of(q[5])
	check(inst and MM.Of(q[6]) == inst and q[5]:GetAttribute("Slot") == 1 and q[6].Character:GetAttribute("FighterId") == 8 and q[5]:GetAttribute("Queue") == "", "both there: the match starts with the fighters they picked")
	send(q[5], "Leave")
	send(q[6], "Leave")
	-- nobody else comes
	Cross.Host = nil
	mem.DuelMatch1:SetAsync("empty", { Mode = "Casual1", Ready = true, Seats = { { U = 3105, F = 7, S = 1 }, { U = 77003, F = 8, S = 2 } } }, 300)
	Cross.Arrive(q[5], "empty")
	E.__STEP(Md.Cross.Arrive + 1)
	check(MM.Of(q[5]) == nil and q[5]:GetAttribute("Queue") == "", "the other player never arrives: no match, no penalty")
	Cross.Host = nil
	-- the service is down: nobody is stuck and nothing breaks
	E.__shared.MEM_FAIL = 50
	send(q[3], "Queue", "Casual1", 1)
	E.__STEP(Md.Cross.After + Md.Cross.Poll * 2)
	send(q[4], "Queue", "Casual1", 2)
	E.__STEP(Md.Tick + Md.FoundTime + 0.4)
	check(MM.Of(q[3]) and MM.Of(q[3]) == MM.Of(q[4]), "shared lists down: this server still pairs its own players")
	E.__shared.MEM_FAIL = 0
	Cross.On = realOn
	-- RANKED: the maths, then real matches through the server
	do
		local RK, RanksS, LB2 = env.require(RS.Duels.RankConfig), env.require(sfolder.Ranks), env.require(sfolder.Leaderboard)
		local tier, div, inside = RK.Place(0)
		check(tier == 1 and div == 3 and inside == 0 and RK.Name(tier, div) == "PAPER III", "0 RP: PAPER III")
		tier, div, inside = RK.Place(1240)
		check(RK.Name(tier, div) == "GOLD III" and inside == 40, "1240 RP: GOLD III, 40")
		tier, div = RK.Place(2099)
		check(RK.Name(tier, div) == "LANTERN I", "2099 RP: LANTERN I")
		local top = { Placed = 0, Rp = 2300 }
		check((RK.Tier(top, 10)) == RK.Index.Last and (RK.Tier(top, 11)) == RK.Index.Master and (RK.Tier(top, 500)) == RK.Index.Master and (RK.Tier(top, 501)) == RK.Index.Lantern and (RK.Tier(top)) == RK.Index.Lantern, "past LANTERN I: the top 10 and the top 500")
		check((RK.Tier({ Placed = 2, Rp = 0 })) == 0 and (RK.Tier({ Placed = 0, Rp = 50 }, 1)) == 1, "no rank in placements; first place at 50 RP is still PAPER")
		local l = RK.Blank()
		l.Placed, l.Games, l.Rp = 0, 20, 480
		local n, c = RK.Apply(l, { Won = true, Opp = 1000, Team = 1000 })
		check(c.Delta == 20 and n.Rp == 500 and c.Up and n.Shield == RK.ShieldGames and n.Mmr > 1000, "an even win: +20, and into BRONZE's next division")
		local _, c2 = RK.Apply(l, { Won = false, Opp = 1000, Team = 1000 })
		check(c2.Delta == -15 and not c2.Down, "an even loss: -15")
		local _, big = RK.Apply(l, { Won = true, Opp = 2500, Team = 1000 })
		local _, small = RK.Apply(l, { Won = true, Opp = 200, Team = 1000 })
		check(big.Delta == 35 and small.Delta == 10, "a win is always between +10 and +35")
		local n3, c3 = RK.Apply(n, { Won = false, Opp = 1000, Team = 1000 })
		check(n3.Rp == 500 and c3.Kept and not c3.Down and n3.Shield == 2, "just promoted: a loss cannot drop them")
		local n4, c4 = RK.Apply(n, { Won = false, Left = true, Opp = 1000, Team = 1000 })
		check(c4.Down and n4.Rp == 475, "leaving is not protected: 15 and 10 more")
		local _, c5 = RK.Apply(l, { Won = false, Saved = true, Opp = 1000 })
		check(c5.Delta == 0 and c5.Saved, "a teammate left: no points lost")
		local p = RK.Blank()
		for i = 1, 5 do
			p, c = RK.Apply(p, { Won = i > 1, Opp = 1000, Team = p.Mmr })
		end
		check(c.Revealed and p.Placed == 0 and p.Rp > 480 and p.Rp <= RK.PlaceMax, "five placement matches, then a rank (" .. p.Rp .. ")")
		local rs = RK.Reset({ Mmr = 1600 })
		check(rs.Mmr == 1300 and rs.Placed == 5 and rs.Rp == 0, "a new season: halfway back to 1000, placements again")
		-- the climb is honest: 400 matches at an even 55% end up near the skill that says so
		local rng, sim = E.Random.new(5), RK.Blank()
		for _ = 1, 400 do
			sim = RK.Apply(sim, { Won = rng:NextNumber() < RK.Expected(1300, sim.Mmr), Opp = sim.Mmr, Team = sim.Mmr })
		end
		check(math.abs(sim.Mmr - 1300) < 200, "the hidden number finds a 1300 player (" .. math.floor(sim.Mmr) .. ")")

		-- through the server
		local function ready(p2, rp, mmr)
			local d = ProfileM.Get(p2)
			d.TutorialDone, d.Prog.Xp = true, 100000
			d.Rank.One = RK.CleanLadder({ Rp = rp, Mmr = mmr, Placed = 0, Games = 20, Best = 1 })
			d.Rank.First = {}
			return d
		end
		local function play(a, b)
			send(a, "Leave")
			send(b, "Leave")
			E.__STEP(0.6)
			forgive()
			send(a, "Queue", "Ranked1", 1)
			send(b, "Queue", "Ranked1", 2)
			E.__STEP(Md.Tick + Md.FoundTime + 0.4)
			return MM.Of(a)
		end
		local da, db = ready(q[1], 595, 1050), ready(q[4], 640, 1050)
		local coins = da.Coins
		check(RanksS.Skill(q[1], Md.Get("Casual1")) == 1050 and RanksS.Skill(q[1], Md.Get("Casual2")) == da.Rank.Two.Mmr, "matches are found by the hidden skill, one for 1V1 and one for 2V2")
		local inst = play(q[1], q[4])
		check(inst and inst.Ranked and MM.Of(q[4]) == inst, "a ranked match")
		E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 0.2)
		send(q[4], "Leave")
		E.__STEP(0.3)
		check(db.Rank.One.Rp < 640 - 20 and db.Rank.One.Losses == 1, "left: the loss and more (" .. db.Rank.One.Rp - 640 .. ")")
		check(da.Rank.One.Rp >= 605 and da.Rank.One.Wins == 1 and da.Rank.First.Bronze and da.Coins >= coins + 200 and da.Owned.BorderRankBronze, "the other one climbs into BRONZE: 200 coins and the frame, the first time")
		check(q[1]:GetAttribute("RankOne") == RK.Index.Bronze * 10 + 3, "others can see the emblem")
		local pub = RanksS.Public(q[1])
		check(pub.One.Mmr == nil and pub.One.Tier == 3 and pub.One.In == da.Rank.One.Rp - 600, "the hidden number is never sent")
		-- a disconnect that comes back: every point is put back
		local snap = RanksS.Snapshot(q[1], Md.Get("Ranked1"))
		local before = da.Rank.One.Rp
		RanksS.Lost(q[1], Md.Get("Ranked1"))
		check(da.Rank.One.Rp < before, "disconnected: charged")
		RanksS.Restore(q[1], snap)
		check(da.Rank.One.Rp == before and da.Rank.One.Losses == 0, "back in time: as if nothing happened")
		-- the season ends
		RK.SeasonStart = RanksS.Now() - RK.SeasonDays * 86400 - 10
		check((RK.SeasonAt(RanksS.Now())) == 2, "season 2 has begun")
		da.Rank.One.Best, da.Rank.Season = RK.Index.Gold, 1
		RanksS.Join(q[1])
		check(da.Rank.Season == 2 and da.Rank.One.Placed == 5 and da.Rank.One.Rp == 0 and da.Owned.BannerR1Gold and da.Owned.TitleR1Gold and da.Owned.KoR1Gold and not da.Owned.KoR1Jade, "season over: GOLD's plate, title and K.O. effect; placements again")
		check(da.Rank.First.Bronze == true, "first-time rewards are never paid twice")
		RK.SeasonStart = 0
		da.Rank.Season = 1
		-- the boards
		da.Rank.One = RK.CleanLadder({ Rp = 777, Placed = 0, Games = 9, Wins = 3, Losses = 1 })
		RanksS.Submit(q[1])
		LB2.Flush(q[1])
		E.__STEP(0.1)
		local dso = E.game:GetService("DataStoreService"):GetOrderedDataStore("DuelRankOne_S1")
		dso.data["5001"] = 2400 * 1000000 + 61 * 1000 + 2
		dso.data["5002"] = 900 * 1000000 + 100 * 1000 + 16
		E.__STEP(61)
		local rows = LB2.Get("Ranked1")
		check(rows[1].UserId == 5001 and rows[1].Value == 2400 and rows[1].Rate == 61 and rows[1].Fighter == DuelConfig.Roster[2].Name and rows[2].Rate == 100, "a row carries points, win rate and main fighter")
		local mineAt = LB2.Position("Ranked1", q[1].UserId)
		check(mineAt and rows[mineAt].Value == 777 and rows[mineAt].Rate == 75, "and your own place is known")
		E.__shared.FRIENDS[q[1].UserId] = { 5002, 5009 }
		local got
		LB2.Init({ FireClient = function(_, _, _, t)
			got = t
		end })
		LB2.Send(q[1], "Ranked1", 777, true)
		check(got and #got.Rows == 2 and got.Rows[1].UserId == 5002 and got.Rows[1].Name == "Friend5002" and got.Rows[2].UserId == q[1].UserId, "FRIENDS: only you and the friends on the board")
		LB2.Init(Net)
		-- hidden: by choice, or while under review
		send(q[1], "BoardHide", true)
		E.__STEP(0.1)
		check(dso.data[tostring(q[1].UserId)] == nil and da.Rank.Hide, "HIDE ME: off the boards")
		RanksS.Submit(q[1])
		LB2.Flush(q[1])
		check(dso.data[tostring(q[1].UserId)] == nil, "and stays off")
		send(q[1], "BoardHide", false)
		LB2.Flush(q[1])
		check(dso.data[tostring(q[1].UserId)] ~= nil, "SHOW ME: back on")
		local flaggedWas = LB2.Flagged
		LB2.Flagged = function()
			return { [5001] = true }
		end
		E.__STEP(61)
		check(LB2.Get("Ranked1")[1].UserId ~= 5001, "a player under review is not shown")
		LB2.Flagged = flaggedWas
		send(q[1], "Leave")
		send(q[4], "Leave")
		E.__STEP(0.6)
	end
	-- FAIR PLAY: leaving, dodging and being away cost what FairConfig says; a returning player gets it all back
	do
		local FC, FairS, Rep = env.require(RS.Duels.FairConfig), env.require(sfolder.Fair), env.require(sfolder.Reports)
		local rec = FC.Blank()
		check(rec.Score == 100 and FC.Cooldown(rec, "Casual", 0) == 60 and FC.Cooldown(rec, "Ranked", 0) == 300, "the first leave: 1 minute casual, 5 ranked")
		for i = 1, 3 do
			table.insert(rec.Leaves, { T = 100, G = "Ranked" })
		end
		check(FC.Cooldown(rec, "Ranked", 200) == 86400 and FC.Cooldown(rec, "Casual", 200) == 60 and FC.Cooldown(rec, "Ranked", 90000) == 300, "ranked: 5, 15, 60 minutes, then a day; forgotten after a day; casual counts apart")
		check(FC.LeaveText(FC.Blank(), Md.Get("Ranked1"), 0) == "LEAVING NOW COUNTS AS A LOSS AND GIVES A 5-MINUTE COOLDOWN. LEAVE?", "the warning says exactly what leaving costs")
		local function duel(a, b, mode)
			for _, p in ipairs({ a, b }) do
				send(p, "Leave")
				local d = ProfileM.Get(p)
				d.Fair = FC.Blank()
				d.TutorialDone, d.Prog.Xp = true, 100000
			end
			E.__STEP(0.6)
			send(a, "Queue", mode, 1)
			send(b, "Queue", mode, 2)
			E.__STEP(Md.Tick + Md.FoundTime + 0.4)
			return MM.Of(a)
		end
		local function toBell()
			E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 0.2)
		end
		-- casual: gone on the versus screen = a dodge, not a leave
		local i1 = duel(q[1], q[4], "Casual1")
		check(i1 and MM.Of(q[4]) == i1, "a casual match")
		send(q[4], "Leave")
		local f4 = ProfileM.Get(q[4]).Fair
		check(f4.Score == 95 and #f4.Leaves == 0 and #f4.Dodges == 1, "gone on the versus screen: a dodge, -5")
		-- casual: a real leave
		duel(q[1], q[4], "Casual1")
		toBell()
		E.__STEP(31)
		local d1, d4 = ProfileM.Get(q[1]), ProfileM.Get(q[4])
		local l4, w1, c4b, c1b = d4.Losses, d1.Wins, d4.Coins, d1.Coins
		FairS.Input(q[1])
		send(q[4], "Leave")
		E.__STEP(0.1)
		check(d4.Fair.Score == 90 and d4.Losses == l4 + 1 and d4.Coins == c4b and d1.Wins == w1 + 1 and d1.Coins >= c1b + 50 and d1.Fair.Score == 100, "leaving: a loss, no coins, -10; the one who stayed wins and is paid")
		E.__STEP(0.6)
		send(q[4], "Queue", "Casual1", 2)
		check(q[4]:GetAttribute("Queue") == "", "and the queue is closed to them for a while")
		check(FairS.Block(q[4], C1):find("WAIT", 1, true) ~= nil and FairS.Block(q[4], R1) == nil, "casual only: " .. tostring(FairS.Block(q[4], C1)))
		-- the log and the report
		local log = FairS.Log(q[1].UserId)
		check(log and #log.Players == 2 and log.Players[2].Left == true, "the match's short log remembers who left")
		local ds = E.game:GetService("DataStoreService")
		local store = ds:GetDataStore("DuelReports_v1")
		local ok, text = Rep.Send(q[1], { Target = q[4].UserId, Category = "Leaving", Note = "he is a badword" })
		local case = store.data["r" .. q[4].UserId]
		check(ok and text == "THANKS, WE'VE RECEIVED YOUR REPORT" and case.List[1].By == q[1].UserId and case.List[1].Note == "he is a #######" and case.List[1].Log.Left == true, "a report saves who, why, the filtered note and the log")
		check(not Rep.Send(q[1], { Target = q[4].UserId, Category = "Other" }), "one report per player per match")
		check(not Rep.Send(q[1], { Target = 1, Category = "Other" }) and not Rep.Send(q[1], { Target = q[4].UserId, Category = "Nonsense" }) and not Rep.Send(q[1], 5) and not Rep.Send(q[1], { Target = q[1].UserId, Category = "Other" }), "only players from your last match, only real reasons, never yourself")
		local review = ds:GetOrderedDataStore("DuelReview_v1")
		check(review.data[tostring(q[4].UserId)] == nil and d4.Fair.Score == 90, "one report raises no flag and changes nothing for them")
		for k = 1, FC.ReviewFrom - 1 do
			table.insert(case.List, { By = 5000 + k, Cat = "Other", Note = "", Match = "x", Mode = "Casual1", T = os.time(), Log = {} })
		end
		d1.Fair.Reports = {}
		log.Id = "another-match"
		Rep.Send(q[1], { Target = q[4].UserId, Category = "Leaving" })
		check(review.data[tostring(q[4].UserId)] == FC.ReviewFrom, "reports from " .. FC.ReviewFrom .. " different players: on the review list")
		d1.Fair.Reports = { os.time(), os.time(), os.time(), os.time(), os.time() }
		log.Id = "a-third-match"
		check(not Rep.Send(q[1], { Target = q[4].UserId, Category = "Leaving" }), "five reports an hour at most")
		-- the owner's review
		local AdminS = env.require(sfolder.Admin)
		check(AdminS.Handle(q[1], "ReviewList") and AdminS.Handle(q[1], "ReviewOpen", q[4].UserId), "the review list opens")
		check(AdminS.Handle(q[1], "ReviewBan", q[4].UserId, 7) and E.__shared.BANS[q[4].UserId].Duration == 7 * 86400 and not AdminS.Handle(q[1], "ReviewBan", q[4].UserId, 9999) and not AdminS.Handle(q[1], "ReviewBan", q[1].UserId, 7), "a ban only for the lengths offered, never yourself")
		AdminS.Handle(q[1], "ReviewUnban", q[4].UserId)
		AdminS.Handle(q[1], "ReviewClear", q[4].UserId)
		check(E.__shared.BANS[q[4].UserId] == nil and review.data[tostring(q[4].UserId)] == nil and #store.data["r" .. q[4].UserId].List == 0, "the ban lifted, the case cleared")
		local isAdmin = AdminS.Is
		AdminS.Is = function()
			return false
		end
		check(not AdminS.Handle(q[4], "ReviewBan", q[1].UserId, 7) and E.__shared.BANS[q[1].UserId] == nil, "nobody but an admin")
		AdminS.Is = isAdmin
		-- away: a warning at 20 s, out at 40 s
		FairC.AfkWarn, FairC.AfkKick, FairC.StillRound = AWAY[1], AWAY[2], AWAY[3]
		local i2 = duel(q[1], q[4], "Casual1")
		toBell()
		E.__STEP(FC.AfkWarn - 5)
		FairS.Input(q[1])
		check((q[4]:GetAttribute("AfkAt") or 0) == 0, "no warning yet")
		E.__STEP(6)
		check(q[4]:GetAttribute("AfkAt") > DuelConfig.Now() + 15 and (q[1]:GetAttribute("AfkAt") or 0) == 0, "20 s without input: a warning, only for who is away")
		Net.OnServerEvent:Fire(q[4], "Block", false)
		check(q[4]:GetAttribute("AfkAt") == 0, "any input takes it back")
		i2.Match.st.RoundEnd += 60 -- (a longer round, so it is not the bell that saves them)
		for _ = 1, 9 do
			FairS.Input(q[1])
			E.__STEP(5)
		end
		check(MM.Of(q[4]) == nil and ProfileM.Get(q[4]).Fair.Score == 92 and i2.Folder:GetAttribute("DuelPhase") == "over", "40 s away: out of the match, -8, and the other player wins")
		FairC.AfkWarn, FairC.AfkKick, FairC.StillRound = 1e9, 1e9, 1e9
		-- low behaviour: no ranked, and only each other
		ProfileM.Get(q[4]).Fair = FC.Clean({ Score = 60 })
		send(q[4], "Queue", "Ranked1", 1)
		check(q[4]:GetAttribute("Queue") == "" and FairS.Pool(q[4]) == "", "under 70: no ranked")
		ProfileM.Get(q[4]).Fair = FC.Clean({ Score = 40 })
		send(q[1], "Leave")
		E.__STEP(0.6)
		send(q[4], "Queue", "Casual1", 1)
		send(q[1], "Queue", "Casual1", 2)
		E.__STEP(3)
		check(q[4]:GetAttribute("Queue") == "Casual1" and q[1]:GetAttribute("Queue") == "Casual1", "under 50: never put with everyone else")
		send(q[1], "Leave")
		E.__STEP(0.6)
		ProfileM.Get(q[3]).Fair = FC.Clean({ Score = 30 })
		send(q[3], "Leave")
		E.__STEP(0.6)
		send(q[3], "Queue", "Casual1", 2)
		E.__STEP(3.2)
		check(MM.Of(q[3]) and MM.Of(q[3]) == MM.Of(q[4]), "but with each other")
		-- a server going down: nobody left
		local before = ProfileM.Get(q[4]).Fair.Score
		check(before == 40, "nothing changed yet")
		send(q[3], "Leave")
		send(q[4], "Leave")
	end
	for i = 1, 6 do
		if q[i].Parent then
			Net.OnServerEvent:Fire(q[i], "Leave")
		end
	end
	E.__STEP(0.6)
	errors("online modes")
end

-- KNOCKOUT (master plan 7): VS CPU on the Knockout ruleset: open stage with platforms, damage percent,
-- knockback that grows with it, lives and ring-outs, respawn protection, air dodge and recovery once per airtime,
-- time (lives, then damage), sudden death
do
	local CombatS = env.require(sfolder.Combat)
	local KO = env.require(RS.Duels.Knockout)
	local K = DuelConfig.Knockout
	local Sparring = env.require(sfolder.Sparring)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	-- the shared sums
	local st0 = KO.Stage("LanternShrine")
	check(st0.HalfWidth > 0 and #st0.Platforms == 3 and KO.Stage("Nope") == K.Stage, "every stage has a Knockout layout (or the default)")
	check(KO.Ground(st0, 0, 0) == 0 and KO.Ground(st0, -8, 4.5) == 4.5 and KO.Ground(st0, 0, 3) == nil and KO.Ground(st0, st0.HalfWidth + 3, 0) == nil, "standing: the floor, a platform, the air, past the edge")
	check(KO.Out(st0, st0.HalfWidth + K.Blast.Side + 1, 0) and KO.Out(st0, 0, K.Blast.Bottom - 1) and KO.Out(st0, 0, K.Blast.Top + 1) and not KO.Out(st0, st0.HalfWidth + 2, 5), "blast lines on both sides, below and above")
	local info = { Knock = 10, KnockUp = 10, HitStun = 0.5 }
	local vx0, vy0 = KO.Launch(info, 0)
	local vx1, vy1, fly1 = KO.Launch(info, 160)
	check(vx0 == 10 and vy0 == 10 and math.abs(vx1 - 30) < 1e-6 and vy1 > 30 and fly1 > 0.5, "knockback = knock x (1 + damage / " .. K.Growth .. "), with lift")
	check(KO.Scale(1e6) == K.MaxScale and KO.Launch({ Knock = 1, KnockUp = -10, HitStun = 0.3 }, 80) < 0 == false, "knockback has a ceiling")
	check(select(2, KO.Launch({ Knock = 1, KnockUp = -10, HitStun = 0.3 }, 80)) < -10, "spikes drive down harder")
	local function rgb(c)
		return math.floor(c.R * 255 + 0.5) .. "," .. math.floor(c.G * 255 + 0.5) .. "," .. math.floor(c.B * 255 + 0.5)
	end
	check(rgb(KO.Heat(0)) == "255,255,255" and rgb(KO.Heat(60)) == "255,200,60" and rgb(KO.Heat(500)) == "230,50,40" and KO.Heat(30).B < KO.Heat(0).B, "damage warms from white to gold to red (" .. rgb(KO.Heat(60)) .. ")")
	check(KO.Leader(3, 2, 99, 0) == 1 and KO.Leader(1, 1, 10, 50) == 1 and KO.Leader(1, 1, 50, 10) == 2 and KO.Leader(2, 2, 30, 30) == 0, "at time: lives, then damage, else level")
	local withRise, without
	for i, f in ipairs(DuelConfig.Roster) do
		local up = MV[f.Kit.S1].Kind == "Rise" or MV[f.Kit.S2].Kind == "Rise"
		if up and not withRise then
			withRise = i
		elseif not up and not without then
			without = i
		end
	end
	check(withRise and KO.Recovery(withRise) ~= K.RecoverName and without and KO.Recovery(without) == K.RecoverName, "fighters without an uppercut get an equal recovery (" .. K.RecoverName .. ")")
	check(KO.Zoom(10, 5, 1280, 720, DuelConfig.Pixel) >= KO.Zoom(80, 5, 1280, 720, DuelConfig.Pixel) and math.floor(KO.Zoom(40, 20, 1280, 720, DuelConfig.Pixel)) == KO.Zoom(40, 20, 1280, 720, DuelConfig.Pixel), "the camera zooms in whole steps, out as they spread")
	-- a Duel VS CPU is untouched
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Easy", 2, "LanternShrine", "Nope")
	local dinst = MM.Of(p1)
	check(dinst and dinst.Rules == "Duel" and dinst.Stage == nil and dinst.Folder.DuelArena:FindFirstChild("WallL"), "VS CPU is a Duel unless Knockout is asked for")
	-- KNOCKOUT
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Easy", 2, "LanternShrine", "Knockout")
	local inst = MM.Of(p1)
	local cpu = MM.Cpu(inst)
	local arena = inst.Folder.DuelArena
	local nPlat, nCpuPlat = 0, 0
	for _, part in ipairs(arena:GetChildren()) do
		if part.Name == "Platform" and part.CollisionGroup == "DuelPlat" then
			nPlat += 1
		elseif part.Name == "CpuPlatform" and part.CollisionGroup == "DuelCpuPlat" then
			nCpuPlat += 1
		end
	end
	check(inst.Rules == "Knockout" and inst.Folder:GetAttribute("Rules") == "Knockout" and inst.Stage == st0, "VS CPU KNOCKOUT")
	check(not arena:FindFirstChild("WallL") and not arena:FindFirstChild("WallR") and nPlat == 3 and nCpuPlat == 3, "an open stage: no walls, platforms for players and their own copies for the CPU")
	check(cpu.HumanoidRootPart.CollisionGroup == "DuelCpu" and p1.Character:GetAttribute("Rules") == "Knockout" and cpu:GetAttribute("Percent") == 0, "both fighters know the ruleset and start at 0%")
	check(toFight(), "KNOCKOUT: FIGHT")
	check(mattr("DuelRules") == "Knockout" and mattr("DuelLives1") == K.Lives and mattr("DuelLives2") == K.Lives and mattr("DuelRoundsToWin") == 1, "three lives each, one long round")
	check(math.abs(mattr("DuelRoundEnd") - DuelConfig.Now() - K.Time) < 1, "a " .. K.Time .. " s clock")
	Sparring.SetMode(cpu, "stand")
	local c1, r1, rc = p1.Character, p1.Character.HumanoidRootPart, cpu.HumanoidRootPart
	local ox = inst.OriginX
	local function at(r, x, y)
		r.CFrame = E.CFrame.new(ox + x, (y or 0) + DuelConfig.RootHeight(), 0)
		r.AssemblyLinearVelocity = E.Vector3.new(0, 0, 0)
	end
	-- THE CLIENT: our own body's platform rules, the extra jump, recovery, fast fall, the HUD and the stage art
	do
		local KP = env.require(cfolder.KnockoutPlay)
		local In = env.require(cfolder.Input)
		local hum1 = c1:FindFirstChildOfClass("Humanoid")
		local wasOn = In.Enabled()
		In.SetEnabled(true)
		at(rc, 11) -- (the CPU stands well away while we try the moves)
		check(KP.Active(), "client: this match plays KNOCKOUT")
		local plat
		for _, part in ipairs(arena:GetChildren()) do
			if part.Name == "Platform" and part:GetAttribute("Index") == 1 then
				plat = part
			end
		end
		at(r1, -8, 7)
		KP.Pre(c1, r1, hum1, false)
		check(plat.CanCollide == true, "client: above a platform it is solid (we can land)")
		at(r1, -8, 1)
		KP.Pre(c1, r1, hum1, false)
		check(plat.CanCollide == false, "client: under it we jump up through")
		at(r1, -8, 4.5)
		KP.Pre(c1, r1, hum1, true)
		In.Press("Down")
		In.Release("Down")
		KP.Pre(c1, r1, hum1, true)
		check(KP.State().DropUntil > DuelConfig.Now() and plat.CanCollide == false, "client: DOWN on a platform drops through it")
		KP.State().DropUntil = 0
		at(r1, -12, 6)
		KP.Pre(c1, r1, hum1, true) -- (landed: jumps and recovery back)
		In.Press("Jump")
		In.Release("Jump")
		check(KP.Air(c1, r1, hum1, false, 1) == "jump" and r1.AssemblyLinearVelocity.Y > 0, "client: a second jump in the air")
		c1:SetAttribute("Action", "")
		In.Press("Jump")
		In.Release("Jump")
		local how = KP.Air(c1, r1, hum1, false, 1)
		E.__STEP(0.05)
		check(how == "recover" and r1.AssemblyLinearVelocity.Y >= K.Recover.Up * 0.5 and c1:GetAttribute("Move") == "Rise", "client: jump again with none left = the RECOVERY (the server runs it)")
		In.Press("Jump")
		In.Release("Jump")
		check(KP.Air(c1, r1, hum1, false, 1) == nil, "client: one recovery until you land")
		at(r1, -12, 8)
		In.Press("Down")
		In.Release("Down")
		check(KP.Air(c1, r1, hum1, false, 1) == "fall" and r1.AssemblyLinearVelocity.Y <= -K.Air.FastFall + 0.01, "client: DOWN in the air: fast fall")
		In.SetEnabled(wasOn)
		at(r1, 0)
		c1:SetAttribute("Action", "")
		E.__STEP(0.6)
		-- (a shot the CPU threw as the round began may have caught us mid-test: let it pass, start clean)
		E.__STEP(0.9)
		c1:SetAttribute("Percent", 0)
		c1:SetAttribute("Action", "")
		local av = E.workspace:FindFirstChild("ArenaView")
		check(av and av:FindFirstChild("KoStage") and av:GetAttribute("MapId") == "LanternShrine", "client: the stage draws its platforms and open edges")
		check(hud.Top.Ko1.Visible and hud.Top.Ko2.Visible and not hud.Top.Bar1.Visible, "client HUD: damage % and lives in place of health bars")
		check(hud.Top.Ko2.Percent.Text == "0%" and #hud.Top.Ko2:GetChildren() >= K.Lives, "client HUD: 0% and " .. K.Lives .. " lanterns")
	end
	-- hits add damage percent, never take health; the same hit pushes harder at high damage
	at(r1, 0)
	at(rc, 2)
	send(p1, "Attack", 1)
	E.__STEP(0.25)
	local pct = cpu:GetAttribute("Percent") or 0
	local v0 = math.abs(rc.AssemblyLinearVelocity.X)
	check(pct > 0 and cpu:GetAttribute("Health") == CB.MaxHealth, "a hit adds damage percent (" .. pct .. "%) instead of taking health")
	E.__STEP(0.9)
	at(r1, 0)
	at(rc, 2)
	cpu:SetAttribute("Percent", 200)
	cpu:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	E.__STEP(0.25)
	local v1 = math.abs(rc.AssemblyLinearVelocity.X)
	check(v1 > v0 * 2.5, "at 200% the same hit sends them much further (" .. v0 .. " -> " .. v1 .. ")")
	check(cpu:GetAttribute("Action") ~= "ko" and (cpu:GetAttribute("Health") or 0) > 0, "damage never knocks out by itself")
	E.__STEP(1.2)
	-- standing on a platform is not the air; the CPU's own platforms are solid only under its feet
	at(rc, -8, 4.5)
	check(not CombatS.Airborne(cpu), "a fighter on a platform stands")
	at(rc, 12, 7)
	check(CombatS.Airborne(cpu), "and off it they are in the air")
	at(rc, -8, 7)
	E.__STEP(0.1)
	local cpuPlat
	for _, part in ipairs(arena:GetChildren()) do
		if part.Name == "CpuPlatform" and part:GetAttribute("Index") == 1 then
			cpuPlat = part
		end
	end
	check(cpuPlat.CanCollide == true, "a CPU above a platform can land on it")
	at(rc, -8, 1)
	E.__STEP(0.1)
	check(cpuPlat.CanCollide == false, "below it, it can jump up through")
	cpu:SetAttribute("DropUntil", DuelConfig.Now() + 0.5)
	at(rc, -8, 7)
	E.__STEP(0.1)
	check(cpuPlat.CanCollide == false, "dropping through: not solid")
	cpu:SetAttribute("DropUntil", 0)
	-- a fighting CPU knocked off the stage comes back: drifts home, extra jump, then its recovery
	Sparring.SetMode(cpu, "fight")
	cpu:SetAttribute("Action", "")
	at(rc, st0.HalfWidth + 3, -1)
	rc.AssemblyLinearVelocity = E.Vector3.new(0, -5, 0)
	E.__STEP(0.05)
	check(rc.AssemblyLinearVelocity.Y > 0 and cpu:GetAttribute("Face") == -1, "KNOCKOUT CPU: off the edge it jumps back toward the stage")
	at(rc, st0.HalfWidth + 3, -1)
	rc.AssemblyLinearVelocity = E.Vector3.new(0, -5, 0)
	E.__STEP(0.05)
	check(cpu:GetAttribute("Move") == "Rise" and (cpu:GetAttribute("RecoverAt") or 0) > 0, "KNOCKOUT CPU: then it uses its recovery")
	Sparring.SetMode(cpu, "stand")
	E.__STEP(1)
	at(rc, 2)
	cpu:SetAttribute("Percent", 0)
	-- RING-OUT: past a blast line, a life is lost and they come back on a sinking lantern, protected
	at(rc, st0.HalfWidth + K.Blast.Side + 2, 3)
	E.__STEP(0.1)
	check(mattr("DuelLives2") == K.Lives - 1 and mattr("DuelRingOutSlot") == 2, "a ring-out costs a life")
	local lan = arena:FindFirstChild("Lantern2")
	check(math.abs(rc.Position.X - ox) < 0.01 and math.abs(rc.Position.Y - (K.Respawn.Height + DuelConfig.RootHeight())) < 0.01 and cpu:GetAttribute("Percent") == 0, "back above the centre at 0%")
	check(lan ~= nil and (cpu:GetAttribute("ProtectUntil") or 0) > DuelConfig.Now(), "on a lantern platform, protected")
	local y0 = lan.Position.Y
	E.__STEP(0.5)
	check(lan.Position.Y < y0, "the lantern sinks")
	at(r1, 0)
	at(rc, 2)
	send(p1, "Attack", 1)
	E.__STEP(0.3)
	check((cpu:GetAttribute("Percent") or 0) == 0, "protected: hits pass through")
	E.__STEP(K.Respawn.Protect)
	check(arena:FindFirstChild("Lantern2") == nil and cpu:GetAttribute("ProtectUntil") == 0, "the lantern goes out and the protection ends")
	CombatS.Protect(c1, 2)
	E.__STEP(0.6)
	c1:SetAttribute("Action", "")
	send(p1, "Attack", 1)
	check(c1:GetAttribute("ProtectUntil") == 0, "attacking ends your own protection early")
	E.__STEP(1)
	-- in the air: one dodge and one recovery until you land
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") == "dodge", "an air dodge")
	E.__STEP(CB.Dodge.Cooldown + 0.1)
	at(r1, -12, 7)
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") ~= "dodge", "only one until you land")
	at(r1, -12, 0)
	E.__STEP(0.1)
	E.__STEP(CB.Dodge.Cooldown)
	at(r1, -12, 7)
	send(p1, "Dodge", 1)
	check(c1:GetAttribute("Action") == "dodge", "landing gives it back")
	E.__STEP(0.5)
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Move") == "Rise" and (c1:GetAttribute("RecoverAt") or 0) > 0, "RECOVER: the rising special in the air")
	E.__STEP(1)
	at(r1, -12, 7)
	c1:SetAttribute("Action", "")
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Action") ~= "attack", "one recovery per airtime")
	at(r1, 0)
	E.__STEP(0.2)
	send(p1, "Recover", 1)
	check(c1:GetAttribute("Action") ~= "attack", "no recovery on the ground")
	-- the last life ends the match
	for _ = 1, K.Lives - 1 do
		at(rc, 0, K.Blast.Bottom - 2)
		E.__STEP(0.1)
	end
	check(mattr("DuelLives2") == 0 and mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1, "the last life lost: K.O.")
	E.__STEP(RD.KoTime + 0.2)
	check(mattr("DuelPhase") == "over" and mattr("DuelWinner") == 1 and (mattr("DuelDamage1") or 0) > 0, "you win the match")
	-- TIME: more lives wins, then lower damage; level: SUDDEN DEATH
	local realTime = K.Time
	K.Time = 3
	send(p1, "Rematch")
	check(toFight(), "a rematch")
	check(mattr("DuelLives1") == K.Lives and mattr("DuelLives2") == K.Lives, "lives refilled")
	c1:SetAttribute("Percent", 10)
	cpu:SetAttribute("Percent", 50)
	E.__STEP(K.Time + 0.2)
	check(mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1 and mattr("DuelResult") == "TIME", "at time, level on lives: lower damage wins")
	E.__STEP(RD.KoTime + 0.2)
	send(p1, "Rematch")
	check(toFight(), "another")
	c1:SetAttribute("Percent", 30)
	cpu:SetAttribute("Percent", 30)
	E.__STEP(K.Time + 0.2)
	check(mattr("DuelPhase") == "fight" and mattr("DuelSudden") == true and mattr("DuelLives1") == 1 and mattr("DuelLives2") == 1, "level at time: SUDDEN DEATH, one life each")
	check(c1:GetAttribute("Percent") == K.SuddenDeath.Percent and cpu:GetAttribute("Percent") == K.SuddenDeath.Percent, "starting from " .. K.SuddenDeath.Percent .. "%")
	at(rc, 0, K.Blast.Top + 3)
	E.__STEP(0.1)
	check(mattr("DuelPhase") == "ko" and mattr("DuelRoundWinner") == 1, "the first ring-out in sudden death wins")
	K.Time = realTime
	-- leaving closes it
	send(p1, "Leave")
	E.__STEP(0.3)
	check(inst.Closed, "leaving closes the Knockout match")
	E.__STEP(0.2)
	check(not (E.workspace:FindFirstChild("ArenaView") and E.workspace.ArenaView:FindFirstChild("KoStage")), "client: back on the menu the stage is plain again")
	errors("knockout")
end

-- ONE ERROR NEVER FREEZES THE MATCHES: a combat step or a CPU step that throws every frame is reported (once,
-- with where it failed) and the rounds still run: before, it froze the round in its intro (no hits, no timer, a
-- still CPU, no arcade opponent)
do
	local CombatS = env.require(sfolder.Combat)
	local Sparring = env.require(sfolder.Sparring)
	local Report = env.require(sfolder.Report)
	local MM = env.require(sfolder.MatchManager)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 0.6)
	local realStep, realSpar = CombatS.Step, Sparring.Step
	CombatS.Step = function()
		error("broken combat step")
	end
	Sparring.Step = function()
		error("broken cpu step")
	end
	local before = #E.__shared.LOG
	mattrPlayer = p1
	send(p1, "VsCpu", 1, "Easy", 2)
	local reached = false
	for _ = 1, 120 do
		E.__STEP(0.1)
		if mattr("DuelPhase") == "fight" then
			reached = true
			break
		end
	end
	E.__STEP(0.5)
	CombatS.Step, Sparring.Step = realStep, realSpar
	local said, sayCount = false, 0
	for k = before + 1, #E.__shared.LOG do
		local line = E.__shared.LOG[k]
		if line:find("[Duels] combat step failed", 1, true) and line:find("broken combat step", 1, true) then
			said = true
			sayCount += 1
		end
	end
	check(reached, "a combat step that throws every frame no longer freezes the round in its intro")
	check(said and sayCount <= 2, "the error is said in Output with where it failed, not every frame (" .. sayCount .. "x)")
	check((RS.Duels:GetAttribute("ServerError") or ""):find("failed", 1, true) ~= nil, "in Studio the newest server error is on ReplicatedStorage.Duels for the red bar")
	check(Report.Run("test", function() end) == true and Report.Run("test", error, "x") == false, "Report.Run says whether it ran cleanly")
	RS.Duels:SetAttribute("ServerError", nil)
	local inst = MM.Of(p1)
	check(inst ~= nil and inst.Match:CanAct(), "and the fight is on")
	-- HUD: the controls line names our fighter's moves
	E.__STEP(0.2)
	local Hud = env.require(cfolder.CombatHud)
	local kit = DuelConfig.Roster[1].Kit
	local line = Hud.Keys and Hud.Keys.Text or ""
	check(line:find(kit.S1Name, 1, true) and line:find(kit.S2Name, 1, true) and line:find(kit.Ult, 1, true), "the controls line names your moves: " .. line)
	check(Hud.KeysText(nil):find("ABILITIES", 1, true) ~= nil, "with no fighter it says ABILITIES")
	local hudGui = p1.PlayerGui:FindFirstChild("DuelHud")
	local box = hudGui and hudGui:FindFirstChild("Ability1_1", true)
	local nameL = hudGui and hudGui:FindFirstChild("FighterName1", true)
	check(box and nameL and nameL.Position.X.Scale + nameL.Size.X.Scale <= box.Position.X.Scale, "name and ability icons side by side without overlapping")
	table.clear(E.__shared.ERRORS)
	E.__STEP(0.2)
	errors("one error never freezes the matches")
end

do -- PARTY: friends make a party (code / invite), the host starts 1V1 or 2V2; CPU fills empty 2V2 seats
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(0.6)
	-- BOTH DOWN IN THE SAME INSTANT: a draw, whoever was counted first; a blow a moment later changes nothing
	for _, gap in ipairs({ 0, 0.1 }) do
		send(p1, "VsCpu", 1, "Easy", 2, 1)
		E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + DuelConfig.Rounds.IntroTime + 0.2)
		local inst = MM.Of(p1)
		local me, foe
		for _, m in ipairs(E.workspace:GetChildren()) do
			if m:GetAttribute("MatchId") == inst.Folder:GetAttribute("MatchId") and m:GetAttribute("Slot") then
				if m:GetAttribute("Slot") == 1 then
					me = m
				elseif m:GetAttribute("Slot") == 2 then
					foe = m
				end
			end
		end
		local f = inst.Folder
		check(me and foe and f:GetAttribute("DuelPhase") == "fight", "(a round is on)")
		foe:SetAttribute("Health", 0)
		inst.Match:OnKo(foe, me)
		check(f:GetAttribute("DuelWins1") == 1 and f:GetAttribute("DuelRoundWinner") == 1, "(the first one down)")
		if gap > 0 then
			E.__STEP(gap)
		end
		me:SetAttribute("Health", 0)
		inst.Match:OnKo(me, foe)
		if gap == 0 then
			check(f:GetAttribute("DuelWins1") == 0 and f:GetAttribute("DuelRoundWinner") == 0 and f:GetAttribute("DuelResult") == "DRAW", "both down in the same instant: a DRAW, no round for anyone")
			E.__STEP(DuelConfig.Rounds.KoTime + DuelConfig.Rounds.IntroTime + 1)
			check(f:GetAttribute("DuelPhase") == "fight" and (f:GetAttribute("DuelWins1") or 0) == 0 and (f:GetAttribute("DuelWins2") or 0) == 0, "and it is played again")
		else
			check(f:GetAttribute("DuelWins1") == 1 and f:GetAttribute("DuelRoundWinner") == 1, "a moment later: the round stays won")
		end
		send(p1, "Leave")
		E.__STEP(1)
	end
	errors("both down")
	local PartyS = env.require(sfolder.Party)
	local SparringS = env.require(sfolder.Sparring)
	local InputC = env.require(cfolder.Input)
	local pa = {}
	for i = 1, 4 do
		pa[i] = addPlayer("Friend" .. i, 950 + i)
	end
	E.__STEP(0.5)
	send(pa[1], "PartyCreate")
	local pt = PartyS.Of(pa[1])
	check(pt and #pt.Code == DuelConfig.Party.CodeLength and pt.Host == pa[1] and pa[1]:GetAttribute("PartyCode") == pt.Code, "PARTY: create one, with a short code")
	send(pa[2], "PartyJoin", pt.Code:lower())
	check(PartyS.Of(pa[2]) == pt and pt.Team[pa[1]] == 1 and pt.Team[pa[2]] == 2, "a friend joins with the code (any case) on the other side")
	send(pa[3], "PartyJoin", "QQQQ")
	send(pa[3], "PartyJoin", { "x" })
	check(PartyS.Of(pa[3]) == nil, "a wrong code joins nothing")
	E.__STEP(0.5)
	send(pa[2], "PartyStart")
	check(MM.Of(pa[1]) == nil, "only the host can start")
	send(pa[1], "PartyFighter", 3)
	send(pa[2], "PartyFighter", 99)
	send(pa[1], "PartyStart")
	local inst = MM.Of(pa[1])
	check(inst and inst.Kind == "party" and inst.Size == 2 and MM.Of(pa[2]) == inst and pa[1]:GetAttribute("Slot") == 1 and pa[2]:GetAttribute("Slot") == 2
		and pa[1]:GetAttribute("Fighter") == 3 and pt.InMatch, "1V1: both in one party match, each on their side with their fighter")
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + DuelConfig.Rounds.IntroTime + 0.2)
	check(inst.Folder:GetAttribute("DuelPhase") == "fight", "the party match plays the full rounds")
	send(pa[2], "Leave")
	check(MM.Of(pa[1]) == nil and pa[1]:GetAttribute("MatchId") == 0 and not pt.InMatch and PartyS.Of(pa[1]) == pt, "a friend leaves the match: everyone is back in the party lobby")
	-- invites (players on this server), sides, 2V2 with a CPU in the empty seat
	send(pa[1], "PartyInvite", pa[3].UserId)
	send(pa[3], "PartyAnswer", "ZZZZ", true)
	check(PartyS.Of(pa[3]) == nil, "an answer to an invite that was never sent joins nothing")
	send(pa[3], "PartyAnswer", pt.Code, true)
	check(PartyS.Of(pa[3]) == pt and pt.Team[pa[3]] == 1, "an invited player accepts and joins the side with room")
	E.__STEP(0.5)
	send(pa[1], "PartyStart")
	check(MM.Of(pa[1]) == nil, "1V1 refuses three players")
	-- a member still waiting in an online line when the party's own match starts is taken out of that line
	E.__STEP(DuelConfig.PickCooldown)
	send(pa[2], "Queue", "Casual1", 2)
	check(env.require(sfolder.Matchmaker).Of(pa[2]) ~= nil, "(a party member waits for a casual match)")
	send(pa[2], "PartyMode", "2v2")
	check(pt.Mode == "1v1", "only the host picks the mode")
	send(pa[1], "PartyMode", "3v3")
	send(pa[1], "PartyMode", "2v2")
	check(pt.Mode == "2v2", "the host switches to 2V2")
	E.__STEP(0.5)
	send(pa[1], "PartyStart")
	inst = MM.Of(pa[1])
	check(env.require(sfolder.Matchmaker).Of(pa[2]) == nil and pa[2]:GetAttribute("Queue") == "", "the party's match starts: nobody in it is still in line (they would have been pulled out half way)")
	check(inst and inst.Size == 4 and inst.Folder:GetAttribute("Size") == 4 and pa[3]:GetAttribute("Slot") == 3 and pa[3]:GetAttribute("Side") == 1
		and pa[2]:GetAttribute("Slot") == 2, "2V2: left team in slots 1 and 3, right team in 2 and 4")
	local cpu = inst.Slots[4] and inst.Slots[4].Character
	check(cpu and cpu:GetAttribute("Partner") and cpu:GetAttribute("Cpu") and cpu:GetAttribute("Side") == 2, "the empty seat is a CPU fighter (labelled CPU) on the right team")
	local b1, b2, b3 = pa[1].Character, pa[2].Character, pa[3].Character
	local foes = MM.Foes(b1)
	check(#foes == 2 and (foes[1] == b2 or foes[1] == cpu) and foes[1] ~= b3 and foes[2] ~= b3, "teammates are never targets: only the other team")
	E.__STEP(DuelConfig.Rounds.VersusTime + DuelConfig.Rounds.EntranceTime + DuelConfig.Rounds.IntroTime + 0.2)
	check(inst.Folder:GetAttribute("DuelPhase") == "fight", "2V2 round starts")
	SparringS.SetMode(cpu, "stand")
	E.__STEP(1) -- (anything the CPU was doing ends)
	local r1, r2, rc, r3 = b1.HumanoidRootPart, b2.HumanoidRootPart, cpu.HumanoidRootPart, b3.HumanoidRootPart
	local ox = inst.OriginX
	placeAt(r1, ox)
	placeAt(rc, ox + 1.8)
	placeAt(r2, ox + 15)
	placeAt(r3, ox - 15)
	E.__STEP(0.05)
	local hp = cpu:GetAttribute("Health")
	send(pa[1], "Attack", 1)
	E.__STEP(0.9)
	check(cpu:GetAttribute("Health") < hp and b2:GetAttribute("Health") == CB.MaxHealth, "a swing hits the enemy in reach (the nearer one), not the far one")
	do -- EVERY ULTIMATE IN 2V2: it hits the enemy, never the teammate standing right next to that enemy
		local fid0 = b1:GetAttribute("FighterId")
		local bad = {}
		for id, r in ipairs(DuelConfig.Roster) do
			E.__STEP(CB.KoTime)
			inst.Match.st.RoundEnd = DuelConfig.Now() + 60 -- (a long test: the round clock is held back)
			b1:SetAttribute("FighterId", id)
			for _, b in ipairs({ b1, b2, b3, cpu }) do
				b:SetAttribute("Health", CB.MaxHealth)
			end
			placeAt(r1, ox)
			placeAt(rc, ox + 3)
			placeAt(r3, ox + 2.2) -- the teammate, in the way
			placeAt(r2, ox + 30)
			E.__STEP(0.05)
			local res = runUlt(b1, cpu, function()
				send(pa[1], "Ultimate", 1)
			end, b3)
			if not (res.Fired and res.Hits == ultHits(res.Move) and res.Kept and res.Free) then
				table.insert(bad, string.format("%s fired=%s hits=%d/%d teammate=%s free=%s", r.Name, tostring(res.Fired), res.Hits, ultHits(res.Move), tostring(res.Kept), tostring(res.Free)))
			end
		end
		check(#bad == 0, "2V2: all ultimates hit the enemy, every hit, and never the teammate " .. table.concat(bad, "; "))
		b1:SetAttribute("FighterId", fid0)
		E.__STEP(CB.KoTime)
		for _, b in ipairs({ b1, b2, b3, cpu }) do
			b:SetAttribute("Health", CB.MaxHealth)
		end
	end
	do -- THE ULTIMATE'S SCENE ON THE SERVER: who stands still, the clock, skipping, the final blow, a miss
		local MvC = env.require(RS.Duels.Moves)
		local U = DuelConfig.UltCine
		local folder = inst.Folder
		local function throw(gap)
			for _, b in ipairs({ b1, b2, b3, cpu }) do
				b:SetAttribute("Health", CB.MaxHealth)
			end
			placeAt(r1, ox)
			placeAt(rc, ox + gap)
			placeAt(r3, ox - 10)
			placeAt(r2, ox + 30)
			E.__STEP(0.05)
			b1:SetAttribute("Meter", CB.MeterMax)
			b1:SetAttribute("CineAt", 0)
			Net.OnServerEvent:Fire(pa[1], "Ultimate", 1)
			for _ = 1, 90 do
				if (b1:GetAttribute("CineAt") or 0) > 0 then
					return true
				end
				E.__STEP(1 / 60)
			end
			return false
		end
		inst.Match.st.RoundEnd = DuelConfig.Now() + 60
		check(throw(2), "scene: the opening hit starts it")
		local line = MvC.Cine(b1:GetAttribute("CineOf"))
		local ends = inst.Match.st.RoundEnd
		check((b2:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() + 1 and (b3:GetAttribute("FrozenUntil") or 0) > DuelConfig.Now() + 1, "scene: in 2V2 the other two stand frozen")
		check((folder:GetAttribute("DuelHoldUntil") or 0) > DuelConfig.Now() + 1 and ends > DuelConfig.Now() + 60, "scene: the round clock waits for it")
		local hp3, x3 = b3:GetAttribute("Health"), b2:GetAttribute("Action")
		Net.OnServerEvent:Fire(pa[2], "Attack", -1)
		check(b2:GetAttribute("Action") == x3 and b3:GetAttribute("Health") == hp3, "scene: a frozen fighter cannot act")
		-- nobody can cut it short, not even everyone together
		E.__STEP(0.55)
		local at0 = b1:GetAttribute("CineAt")
		for _, who in ipairs(pa) do
			Net.OnServerEvent:Fire(who, "Skip")
		end
		E.__STEP(1 / 60)
		check(b1:GetAttribute("CineAt") == at0 and inst.Match.st.RoundEnd == ends, "scene: everyone asks to skip: it plays on all the same")
		-- the flurry cannot K.O.; only the final blow can
		cpu:SetAttribute("Health", 3)
		local floorHp, t = 3, 0
		while DuelConfig.Now() - b1:GetAttribute("CineAt") < line.FinalAt - 0.06 do
			floorHp = math.min(floorHp, cpu:GetAttribute("Health"))
			E.__STEP(1 / 60)
		end
		check(floorHp >= 1 and cpu:GetAttribute("Action") ~= "ko", "scene: the flurry never knocks out")
		E.__STEP(0.3)
		check(cpu:GetAttribute("Health") <= 0 and cpu:GetAttribute("Action") == "ko", "scene: the final blow does")
		cpu:SetAttribute("Health", CB.MaxHealth)
		cpu:SetAttribute("Action", "")
		E.__STEP(CB.KoTime)
		-- a miss: half the meter comes back
		check(not throw(20), "scene: out of reach there is none")
		check(math.abs((b1:GetAttribute("Meter") or 0) - CB.MeterMax * U.Refund) < CB.MeterMax * 0.1, "a missed ultimate gives half the meter back (" .. tostring(b1:GetAttribute("Meter")) .. ")")
		inst.Match.st.RoundEnd = DuelConfig.Now() + 60
	end
	-- one of a team down: the round goes on; the whole team down: the round is won
	cpu:SetAttribute("Health", 0)
	MM.Combat.Ko(cpu, b1)
	E.__STEP(0.1)
	check(inst.Folder:GetAttribute("DuelPhase") == "fight" and MM.Combat.TeamStanding(cpu), "one fighter down while a teammate stands: the round goes on")
	b2:SetAttribute("Health", 0)
	MM.Combat.Ko(b2, b1)
	E.__STEP(0.1)
	check(inst.Folder:GetAttribute("DuelPhase") == "ko" and inst.Folder:GetAttribute("DuelRoundWinner") == 1 and inst.Folder:GetAttribute("DuelWins1") == 1, "the whole right team down: the left team wins the round")
	E.__STEP(DuelConfig.Rounds.KoTime + 0.1)
	check(inst.Folder:GetAttribute("DuelPhase") == "intro" and b2:GetAttribute("Health") == CB.MaxHealth and cpu:GetAttribute("Health") == CB.MaxHealth, "next round: everyone back up")
	-- kick and host hand-over (back in the lobby)
	send(pa[1], "PartyLeave")
	check(PartyS.Of(pa[1]) == nil and pt.Host ~= pa[1] and MM.Of(pa[2]) == inst and inst.Owner ~= pa[1] and inst.Slots[1].Character:GetAttribute("Cpu"), "the host leaves mid-match: the host passes on, a CPU plays for them, the others fight on")
	send(pa[2], "Leave")
	send(pa[3], "Leave")
	check(not pt.InMatch and MM.Count() == 0, "everyone gone: the match closes and the party is free again")
	local host = pt.Host
	local other = host == pa[2] and pa[3] or pa[2]
	send(host, "PartyKick", other.UserId)
	check(PartyS.Of(other) == nil and #pt.Members == 1, "the host can remove a member")
	for i = 1, 4 do
		Net.OnServerEvent:Fire(pa[i], "PartyLeave")
	end
	check(PartyS.Of(host) == nil, "an empty party is gone")
	-- a Roblox game invite into this server: its launch data joins the party
	send(pa[1], "PartyCreate")
	local pt2 = PartyS.Of(pa[1])
	PartyS.Arrived(pa[4], { c = pt2.Code, j = E.game.JobId })
	check(PartyS.Of(pa[4]) == pt2, "a friend arriving from a game invite joins the party")
	for i = 1, 4 do
		Net.OnServerEvent:Fire(pa[i], "PartyLeave")
	end
	E.__STEP(0.3)
end

do -- NEEDS THE SECTION ABOVE: PARTY on screen: PLAY > PARTY, create, a friend joins, 2V2 with a CPU seat, START, back to the lobby
	local PartyC = env.require(cfolder.PartyScreen)
	local PartyS = env.require(sfolder.Party)
	local friend = addPlayer("Buddy", 990)
	E.__STEP(0.5)
	Menu.Go("Play")
	settle()
	click(gui:FindFirstChild("Play").Stage.Box.Grid.Btn_PRIVATEMATCH)
	settle()
	local pb = gui:FindFirstChild("Party").Stage.Box
	check(Menu.Current == "Party" and pb.Out.Visible and not pb.In.Visible, "PARTY: not in one yet, CREATE or JOIN WITH A CODE")
	check(PartyC.Want == "Private", "the PRIVATE MATCH tile makes a party for that")
	click(pb.Out.Btn_CREATE)
	E.__STEP(0.2)
	local snap = PartyC.State
	check(snap and pb.In.Visible and pb.In.CodeBar.Code.Text == snap.Code, "create: the lobby shows the code to share")
	check(pb.In.Side1.Seat1.Who.Text == string.upper(p1.DisplayName) and pb.In.Side2.Seat1.Who.Text == "OPEN" and not pb.In.Side2.Seat2.Visible, "1V1: you on the left, an open seat on the right")
	local listed = false
	for i = 1, 6 do
		local row = pb.In.Server["Row" .. i]
		if row.Visible and row.Who.Text == string.upper(friend.DisplayName) then
			listed = true
			click(row.Btn_INVITE)
		end
	end
	check(listed, "players on this server are listed with INVITE")
	send(friend, "PartyAnswer", snap.Code, true)
	E.__STEP(0.2)
	check(pb.In.Side2.Seat1.Who.Text == string.upper(friend.DisplayName) and PartyC.Problem(PartyC.State) == nil, "the friend accepts: on the right, ready to start")
	click(pb.In.Btn_MODE)
	E.__STEP(0.2)
	check(PartyC.State.Mode == "2v2" and pb.In.Side1.Seat2.Visible and pb.In.Side1.Seat2.Who.Text == "CPU", "2V2: the empty seats say CPU")
	E.__STEP(0.5)
	click(pb.In.Btn_START)
	E.__STEP(0.3)
	check(Menu.Current == "Game" and (p1:GetAttribute("MatchId") or 0) > 0 and #MatchLinkC.Fighters() == 4, "START: everyone in the arena, four fighters")
	E.__STEP(0.3)
	local top = p1.PlayerGui.DuelHud:FindFirstChild("Top", true)
	local p3, p4 = top and top:FindFirstChild("Partner3"), top and top:FindFirstChild("Partner4")
	check(p3 and p4 and p3.Visible and p4.Visible and p3.Who.Text:find("CPU", 1, true) ~= nil and p4.Who.Text:find("CPU", 1, true) ~= nil, "2V2 HUD: each side's second fighter has a slim bar (CPU seats say CPU)")
	check(DuelConfig.TeamOf(3) == 1 and DuelConfig.TeamOf(4) == 2 and DuelConfig.TeamOf(0) == 0 and DuelConfig.TeamOf(nil) == 0, "sides: slots 1 and 3 left, 2 and 4 right, no slot no side")
	check(p3.Face:FindFirstChild("Art") and p4.Face:FindFirstChild("Art"), "with a face each: four portraits")
	do -- ONE SPRITE PER BODY (the KAGE who appeared twice), with four KAGEs, and every fighter in turn
		local FV = env.require(cfolder.FighterView)
		local inst = MM.Of(p1)
		local function sprites(m)
			local n = 0
			for _, d in ipairs(m:GetDescendants()) do
				n += d.Name == "Sprite" and 1 or 0
			end
			return n
		end
		local marks, rings, tags = {}, 0, {}
		for i = 1, 4 do
			local m = inst.Slots[i].Character
			marks[i] = m:GetAttribute("Mark")
			local g = m.HumanoidRootPart.Sprite
			rings += g:FindFirstChild("TeamRing") and g.TeamRing.Visible and 1 or 0
			tags[i] = g.Tag.Text
		end
		check(marks[1] == -5 and marks[3] == -9 and marks[2] == 5 and marks[4] == 9, "2V2 marks: -9, -5 and 5, 9")
		check(rings == 4 and tags[1] == "YOU" and tags[3] == "CPU ALLY" and tags[2] == "P2" and tags[4] == "CPU", "a team ring under everyone, and a tag that says who is on your side")
		local bad, d0 = {}, FV.Doubles
		for id, r in ipairs(DuelConfig.Roster) do
			for slot = 1, 4 do -- the same fighter four times: respawned in place, as a fighter change or a rematch does
				local o = inst.Slots[slot]
				local old = o.Character
				old:SetAttribute("FighterId", id)
			end
			-- a body that arrives before its root part, scanned again and again while it waits
			local late = E.Instance.new("Model")
			late.Name = "Late"
			late:SetAttribute("Fighter", true)
			late:SetAttribute("FighterId", id)
			late:SetAttribute("MatchId", inst.Id)
			late.Parent = E.workspace
			E.__STEP(0.2)
			local root = E.Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Position = E.Vector3.new(inst.OriginX, 3, 0)
			root.Parent = late
			E.__STEP(0.2)
			if sprites(late) ~= 1 then
				table.insert(bad, r.Name .. " late " .. sprites(late))
			end
			late:Destroy()
			for slot = 1, 4 do
				if sprites(inst.Slots[slot].Character) ~= 1 then
					table.insert(bad, r.Name .. " slot " .. slot)
				end
			end
		end
		check(#bad == 0 and FV.Doubles == d0, "all 17 fighters, four of a kind, bodies arriving in pieces: exactly one sprite each " .. table.concat(bad, "; "))
		-- a CPU in slot 4 comes as KAGE against your KAGE: the later one is drawn a shade cooler
		inst.Slots[1].Character:SetAttribute("FighterId", 16)
		inst.Slots[2].Character:SetAttribute("FighterId", 16)
		E.__STEP(0.7)
		check(not FV.Of(inst.Slots[1].Character):Mirror() and FV.Of(inst.Slots[2].Character):Mirror(), "KAGE against KAGE: the second is tinted")
		local v = FV.Of(p1.Character)
		local gui0 = p1.Character.HumanoidRootPart.Sprite
		local again = FV.new(p1.Character)
		check(FV.Doubles == d0 + 1 and again.Id ~= v.Id and sprites(p1.Character) == 1 and gui0.Parent == nil, "a second view on one body replaces the first, with a warning")
	end
	-- the friend drops out mid-match: a CPU takes the body over, and the match goes on
	for _ = 1, 100 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	local inst = MM.Of(p1)
	local round, left = mattr("DuelMatchId"), friend.Character
	left:SetAttribute("Health", 61)
	left:SetAttribute("Meter", 40)
	local lx = left.HumanoidRootPart.Position.X
	send(friend, "Leave")
	local sub = inst.Slots[2] and inst.Slots[2].Character
	check(sub and sub ~= left and sub:GetAttribute("Cpu") and sub:GetAttribute("Partner") and sub:GetAttribute("Health") == 61 and sub:GetAttribute("Meter") == 40
		and math.abs(sub.HumanoidRootPart.Position.X - lx) < 1, "2V2: a player who leaves is replaced by a CPU as they stood (health, meter, place)")
	E.__STEP(0.3)
	check(Menu.Current == "Game" and MM.Of(p1) == inst and mattr("DuelPhase") == "fight" and mattr("DuelMatchId") == round, "the same match goes on, and says CPU")
	check(MM.Of(friend) == nil and friend:GetAttribute("MatchId") == 0, "the one who left is out")
	send(p1, "Leave")
	E.__STEP(0.5)
	Menu.Go("Party") -- (QUIT in the pause menu goes there by itself)
	settle()
	check(not PartyC.State.InMatch and MM.Count() == 0, "the last player leaves: the match closes and the party is free again")
	click(pb.In.Btn_LEAVE)
	E.__STEP(0.2)
	check(PartyC.State == nil and pb.Out.Visible and PartyS.Of(p1) == nil, "LEAVE PARTY")
	Net.OnServerEvent:Fire(friend, "PartyLeave")
	-- the home screen's party panel, and what a party is for
	local MainC = Menu.Screens.Main
	check(MainC.PartyHead.Text == "PARTY" and MainC.PartyLine.Text == "INVITE" and MainC.PartyCount.Text == "1/2", "home: no party: you, a free seat and INVITE")
	send(p1, "PartyCreate", "Nonsense")
	E.__STEP(0.2)
	check(PartyC.State.Plan == "Casual2" and pb.In.Btn_START.Label.Text == "FIND MATCH" and not pb.In.Btn_MODE.Visible and pb.In.Side2.Seat1.Who.Text == "RIVAL 1", "a new party is for CASUAL 2V2: one button, FIND MATCH")
	check(MainC.PartyHead.Text == "CASUAL 2V2" and MainC.PartyCount.Text == "1/2" and MainC.PartySlots[1].Lead.Visible, "home: the panel shows the party (" .. MainC.PartyHead.Text .. ")")
	click(pb.In.Btn_PLANRANKED2)
	E.__STEP(0.2)
	check(PartyC.State.Plan == "Ranked2", "RANKED 2V2 tab")
	send(p1, "PartyPlan", "Cheats")
	send(p1, "PartyPlan", 5)
	E.__STEP(0.2)
	check(PartyC.State.Plan == "Ranked2", "an unknown plan changes nothing")
	send(p1, "PartyLeave")
	E.__STEP(0.2)
	-- an invite pops up over the menus and over a fight, on a computer and on a phone, for every mode: its words can be
	-- read and its buttons pressed
	local over = p1.PlayerGui:FindFirstChild("DuelOver")
	local UiCheck = env.require(cfolder.UiCheck)
	local WORDS = { Casual2 = "INVITED YOU TO CASUAL 2V2", Ranked2 = "INVITED YOU TO RANKED 2V2", Private = "INVITED YOU TO A PRIVATE MATCH" }
	local keepGap = DuelConfig.Party.InviteGap
	DuelConfig.Party.InviteGap = 0
	send(friend, "PartyCreate")
	local fcode = PartyS.Of(friend).Code
	for _, where in ipairs({ "Main", "Game" }) do
		if where == "Game" then
			E.__STEP(DuelConfig.PickCooldown)
			send(p1, "Train", 1)
			E.__STEP(1)
		else
			Menu.Go("Main")
			settle()
		end
		for _, size in ipairs({ { 1920, 1080 }, { 640, 360 } }) do
			E.__VIEWPORT(size[1], size[2])
			E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(size[1], size[2])
			E.__STEP(0.4)
			for _, plan in ipairs(DuelConfig.Party.PlanOrder) do
				send(friend, "PartyPlan", plan)
				E.__STEP(0.3)
				send(friend, "PartyInvite", p1.UserId)
				E.__STEP(0.2)
				local w = over:FindFirstChild("PartyInvite")
				check(w and w.Line.Text:find(WORDS[plan], 1, true) and w.Btn_JOIN.Label.Text:find("JOIN", 1, true), where .. " " .. size[2] .. "p: " .. plan .. " invite names the player and the mode")
				local bad = w and UiCheck.Scan(w, size[2] < 500 and { Text = 14, Touch = 48 } or {}) or {}
				check(#bad == 0, "  its text shows and its buttons can be pressed" .. (bad[1] and (": " .. bad[1].Kind .. " " .. bad[1].Path .. " " .. bad[1].Info) or ""))
				if plan == "Ranked2" then
					send(friend, "PartyLeave") -- (the code dies: joining is refused, and the window still closes)
					PartyC.OnKey(E.Enum.KeyCode.N)
					send(friend, "PartyCreate")
				elseif w then
					click(plan == "Casual2" and w.Btn_JOIN or w.Btn_DECLINE)
					E.__STEP(0.2)
					check((PartyS.Of(p1) ~= nil) == (plan == "Casual2") and over:FindFirstChild("PartyInvite") == nil and (Menu.Current == "Game") == (where == "Game"), "  the answer counts, and " .. (where == "Game" and "the fight goes on" or "JOIN opens the party"))
					send(p1, "PartyLeave")
					if where == "Main" then
						settle()
						Menu.Go("Main")
						settle()
					end
				end
				E.__STEP(0.3)
			end
		end
		E.__VIEWPORT(1920, 1080)
		E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(1920, 1080)
	end
	send(p1, "Leave")
	Net.OnServerEvent:Fire(friend, "PartyLeave")
	E.__STEP(0.3)
	-- DECLINE
	send(friend, "PartyCreate")
	send(friend, "PartyInvite", p1.UserId)
	E.__STEP(0.1)
	local pop = over:FindFirstChild("PartyInvite")
	check(pop ~= nil and pop.Line.Text:find("INVITED YOU", 1, true) ~= nil, "a friend's invite pops up with JOIN / DECLINE")
	click(pop.Btn_DECLINE)
	E.__STEP(0.1)
	check(over:FindFirstChild("PartyInvite") == nil and PartyS.Of(p1) == nil, "DECLINE: not in the party")
	DuelConfig.Party.InviteGap = keepGap
	send(friend, "PartyInvite", p1.UserId)
	E.__STEP(0.1)
	check(over:FindFirstChild("PartyInvite") == nil, "turned down: the same player cannot pop it up again at once")
	Net.OnServerEvent:Fire(friend, "PartyLeave")
	Menu.Go("Main")
	settle()
end

-- EVERY SCREEN ON EVERY PHONE (brief part 16): no words under 14 px, no button under 48 px, blank, hidden behind its
-- panel or off the screen, on the phones and tablets Roblox players hold; the fight and every window over it too.
do
	local UC, K, pg = env.require(cfolder.UiCheck), env.require(cfolder.UIKit), p1.PlayerGui
	local TCp, ConfirmP, ReportP, TutP, RankP = env.require(cfolder.TouchControls), env.require(cfolder.Confirm), env.require(cfolder.ReportScreen), env.require(cfolder.TutorialPrompt), env.require(cfolder.RankView)
	local touchWas = K.TouchOnly
	releaseSkins(false) -- (as the game ships)
	K.TouchOnly = function()
		return true
	end
	env.require(sfolder.Profile).Get(p1).TutorialDone = true
	env.require(sfolder.Profile).Changed(p1)
	send(p1, "Leave")
	E.__STEP(1)
	TutP.Visible = false
	local bad, looks = {}, 0
	local function look(where)
		looks += 1
		for _, g in ipairs(pg:GetChildren()) do
			if g:IsA("ScreenGui") and g.Enabled then
				E.__RESIZED(g)
				for _, p in ipairs(UC.Scan(g, { Text = 14, Touch = 48 })) do
					table.insert(bad, where .. ": " .. p.Kind .. " " .. p.Path .. " " .. p.Info)
				end
			end
		end
	end
	local function view(w, h)
		E.__VIEWPORT(w, h)
		E.workspace.CurrentCamera.ViewportSize = E.Vector2.new(w, h)
		E.__STEP(0.1)
		return w .. "x" .. h .. " "
	end
	for _, v in ipairs({ { 640, 360 }, { 667, 375 }, { 932, 430 }, { 853, 711 } }) do -- (the last: a phone that unfolds)
		local at = view(v[1], v[2])
		local small = v[2] < 500
		for _, name in ipairs({ "Main", "Play", "Select", "MapSelect", "Progress", "Profile", "Settings", "Boards", "Rank", "Party", "Shop", "Season", "Mastery" }) do
			Menu.Busy = false
			Menu.Go(name)
			E.__STEP(1.2)
			look(at .. name)
		end
		if small then
			local box = Menu.Screens.Settings.Frame.Stage.Box
			for _, tab in ipairs({ "ACCESS", "CONTROLS", "TOUCH" }) do
				Menu.Busy = false
				Menu.Go("Settings")
				E.__STEP(0.6)
				box["Tab_" .. tab].Activated:Fire()
				E.__STEP(0.3)
				look(at .. "Settings " .. tab)
			end
		end
	end
	-- the phone's own pages: every line of a label is narrower than its box (the pixel letters are one size wide each)
	do
		view(640, 360)
		for _, name in ipairs({ "Main", "Play", "Select" }) do
			Menu.Busy = false
			Menu.Go(name)
			E.__STEP(1.2)
			local cut = {}
			for _, t in ipairs(Menu.Screens[name].Frame.Mobile:GetDescendants()) do
				if t:IsA("TextLabel") and t.Visible and t:GetAttribute("Pixel") then
					local room = math.floor(t.AbsoluteSize.X / (t.TextSize * (t:GetAttribute("Pixel") and 0.56 or 1)) + 0.05)
					for word in t.Text:gmatch(t.TextWrapped and "%S+" or "[^\n]+") do
						if #word > room then
							table.insert(cut, t.Name .. " '" .. word .. "'")
						end
					end
				end
			end
			check(#cut == 0, "phone " .. name .. ": no word is cut off " .. table.concat(cut, ", "))
		end
		-- the logo: in the middle, and out of the way when Roblox's buttons grow (the microphone)
		Menu.Busy = false
		Menu.Go("Main")
		E.__STEP(1.2)
		local home = Menu.Screens.Main.Frame.Mobile
		local logo = home:FindFirstChild("Logo")
		local GSl = E.game:GetService("GuiService")
		check(math.abs(logo.AbsolutePosition.X + logo.AbsoluteSize.X / 2 - 320) <= 2, "phone home: the logo is in the middle")
		GSl.TopbarInset = E.Rect.new(E.Vector2.new(250, 0), E.Vector2.new(640, 58))
		E.__STEP(0.3)
		check(logo.AbsolutePosition.X >= 250 and logo.AbsolutePosition.X + logo.AbsoluteSize.X <= home.Card.AbsolutePosition.X, "phone home: Roblox's buttons grow, the logo moves clear of them and of your card")
		GSl.TopbarInset = nil
		E.__STEP(0.3)
		check(home.Opt_Shop.Chip.Icon.Art.Px.ZIndex >= home.Opt_Shop.Chip.ZIndex, "phone home: the icons are drawn over their chips")
		local play = Menu.Screens.Play.Frame.Mobile
		check(play.Tile_Casual1.Shut.Visible == false and play.Tile_Train.Shut.Visible == false, "phone PLAY: only a closed ranked mode says CLOSED")
	end
	-- a tablet has the regular UI, not the mobile one; its words can be read and its buttons pressed
	do
		for _, v in ipairs({ { 1024, 768 }, { 1180, 820 } }) do
			local at = "tablet " .. view(v[1], v[2])
			check(not K.Compact(), at .. "has the regular UI")
			local small, worst = 0, ""
			for _, name in ipairs({ "Main", "Play", "Select", "MapSelect", "Progress", "Profile", "Settings", "Boards", "Rank", "Party", "Shop", "Season", "Mastery" }) do
				Menu.Busy = false
				Menu.Go(name)
				E.__STEP(1.2)
				E.__RESIZED(pg.DuelMenu)
				for _, p in ipairs(UC.Scan(pg.DuelMenu, { Text = 5.5, Touch = 20 })) do
					small += 1
					worst = p.Kind .. " " .. p.Path .. " " .. p.Info
				end
			end
			check(small == 0, at .. "every page of the regular UI can be read and pressed (" .. small .. ") " .. worst)
		end
		local pb = Menu.Screens.Progress.Frame.Stage.Box
		view(844, 390)
		Menu.Busy = false
		Menu.Go("Progress")
		E.__STEP(1.2)
		check(pb.AbsoluteSize.Y >= 380, "phone: the page fills the screen again")
		Menu.Busy = false
		Menu.Go("Credits")
		E.__STEP(1)
		local roll = Menu.Screens.Credits.Frame:FindFirstChild("Roll", true)
		local tc = roll.Reel.TitleCard
		check(tc.AbsolutePosition.Y > roll.AbsolutePosition.Y and tc.AbsolutePosition.Y + tc.AbsoluteSize.Y <= roll.AbsolutePosition.Y + roll.AbsoluteSize.Y + 1, "phone: the credits open on their title, not on an empty page")
		local tiny = 99
		for _, l in ipairs(roll.Reel:GetChildren()) do
			tiny = l:IsA("TextLabel") and math.min(tiny, l.AbsoluteSize.Y) or tiny
		end
		check(tiny >= 14, "phone: every line of the credits can be read (" .. tiny .. ")")
	end
	-- a real phone: a camera notch on both sides, a home bar, and Roblox's own buttons in the top-left corner
	do
		local PhoneM, KitN, CamN = env.require(cfolder.Phone), env.require(cfolder.UIKit), env.require(cfolder.CameraRig)
		local pg = E.game:GetService("Players").LocalPlayer.PlayerGui
		local UISn, GSn = E.game:GetService("UserInputService"), E.game:GetService("GuiService")
		local wasTouch, wasInsets = UISn.TouchEnabled, {}
		for _, n in ipairs({ "DuelMenu", "DuelHud", "DuelOver" }) do
			wasInsets[n] = pg[n].ScreenInsets or false
		end
		UISn.TouchEnabled = true
		local onlyTouch = KitN.TouchOnly
		KitN.TouchOnly = function() return false end
		view(1180, 820) -- (the size is not a phone's yet, as when the game has just started)
		for n in pairs(wasInsets) do
			KitN.Whole(pg[n])
		end
		check(pg.DuelMenu.ScreenInsets == E.Enum.ScreenInsets.CoreUISafeInsets, "a big touch screen's pages stay below Roblox's bar ")
		KitN.TouchOnly = onlyTouch
		for _, dev in ipairs({ { 852, 393, 59, 21 }, { 932, 430, 59, 21 }, { 800, 360, 30, 0 } }) do
			local w, h, side, foot = table.unpack(dev)
			E.__INSETS(side, 0, side, foot, 58)
			GSn.TopbarInset = E.Rect.new(E.Vector2.new(side + 206, 0), E.Vector2.new(w - side, 58))
			local at = "notch " .. view(w, h)
			E.__STEP(0.4)
			check(pg.DuelMenu.ScreenInsets == E.Enum.ScreenInsets.DeviceSafeInsets and pg.DuelHud.ScreenInsets == E.Enum.ScreenInsets.DeviceSafeInsets and pg.DuelMenu.ClipToDeviceSafeArea == false, at .. "the pages take the whole phone once its size is known ")
			for _, name in ipairs({ "Main", "Play", "Select", "MapSelect", "Progress", "Profile", "Settings", "Boards", "Rank", "Party", "Shop", "Season", "Mastery", "Credits" }) do
				Menu.Busy = false
				Menu.Go(name)
				E.__STEP(1.2)
				look(at .. name)
				local own = Menu.Screens[name].Frame:FindFirstChild("Mobile")
				check((own ~= nil) == (name == "Main" or name == "Play" or name == "Select") and (own == nil or own.Visible and not Menu.Screens[name].Frame.Stage.Visible), at .. name .. ": the phone's own page")
				local st = own or Menu.Screens[name].Frame.Stage
				check(st.AbsoluteSize.X >= (w - 2 * side) * 0.98 and st.AbsolutePosition.Y <= 1 and st.AbsoluteSize.Y >= (h - foot) * 0.98, at .. name .. " fills it from side to side and top to bottom")
				-- nothing with words or a press sits under Roblox's buttons
				local under
				local function scan(o)
					for _, c in ipairs(o:GetChildren()) do
						if c:IsA("GuiObject") and c.Visible then
							local p, z = c.AbsolutePosition, c.AbsoluteSize
							local says = (c:IsA("TextLabel") and c.Text ~= "") or c:IsA("GuiButton")
							if says and z.X > 0 and p.X < side + 200 and p.X + z.X > side + 6 and p.Y + z.Y > 6 and p.Y < 44 and p.Y + z.Y <= 62 then
								under = c:GetFullName()
							end
							if not c:IsA("ScrollingFrame") then
								scan(c)
							end
						end
					end
				end
				scan(st)
				check(under == nil, at .. name .. ": clear of Roblox's buttons " .. tostring(under))
			end
			local v = CamN.View()
			check(v.Cols <= CamN.StageWidth, at .. "the stage's painting covers the screen (" .. v.Cols .. " of " .. CamN.StageWidth .. ")")
			PhoneM.Step()
			local top = pg.DuelHud.Top
			local b1, b2 = top.Bar1, top.Bar2
			local pt, half = top.Portrait1, (w - 2 * side) / 2
			check(b1.AbsolutePosition.Y >= 52 and b1.AbsoluteSize.X >= half * 0.75 and math.abs(b1.AbsoluteSize.X - b2.AbsoluteSize.X) <= 1, at .. "the health bars run under Roblox's buttons, long and equal (" .. b1.AbsoluteSize.X .. ")")
			check(b1.AbsolutePosition.X + b1.AbsoluteSize.X < b2.AbsolutePosition.X and math.abs(side + half - (b1.AbsolutePosition.X + b1.AbsoluteSize.X + b2.AbsolutePosition.X) / 2) <= 1, at .. "they meet in the middle, under the clock")
			check(pt.AbsoluteSize.X == pt.AbsoluteSize.Y and pt.AbsolutePosition.X + pt.AbsoluteSize.X <= b1.AbsolutePosition.X, at .. "the portraits are square, in the corners beside them")
		end
		E.__INSETS()
		GSn.TopbarInset = nil
		UISn.TouchEnabled = wasTouch
		for n, v in pairs(wasInsets) do
			pg[n].ScreenInsets = v or nil
		end
		-- the pixel font: Roblox calling its load a failure is not enough to give it up; it is measured too
		local CP, TS = E.game:GetService("ContentProvider"), E.game:GetService("TextService")
		local wasLoad, wasBounds, wasPlain = CP.PreloadAsync, TS.GetTextBoundsAsync, KitN.UsePlainFont
		local plain, even = 0, true
		KitN.UsePlainFont = function()
			plain += 1
		end
		CP.PreloadAsync = function(_, _, fn)
			fn("rbxasset://fonts", E.Enum.AssetFetchStatus.Failure)
		end
		TS.GetTextBoundsAsync = function(_, q)
			return E.Vector2.new((even or q.Text == "WWWW") and 80 or 22, 20)
		end
		KitN.CheckFont(pg)
		check(plain == 0, "the pixel font stays when it measures right, whatever the load said")
		even = false
		KitN.CheckFont(pg)
		check(plain == 1, "a pixel font that is not there is replaced by a plain one")
		CP.PreloadAsync, TS.GetTextBoundsAsync, KitN.UsePlainFont = wasLoad, wasBounds, wasPlain
	end
	local at = view(640, 360)
	Menu.Busy = false
	Menu.Go("Main")
	E.__STEP(1.2)
	ConfirmP.Ask({ Title = "LEAVE THE PARTY?", Text = "YOUR FRIENDS STAY TOGETHER AND ONE OF THEM BECOMES THE LEADER", Yes = "LEAVE", No = "STAY" }, function() end)
	E.__STEP(0.3)
	look(at .. "Confirm")
	ConfirmP.Close()
	ReportP.Show()
	E.__STEP(0.3)
	look(at .. "Report")
	ReportP.Close()
	env.require(cfolder.FeedbackScreen).Show()
	E.__STEP(0.3)
	look(at .. "Feedback")
	env.require(cfolder.FeedbackScreen).Close()
	TutP.Show()
	E.__STEP(0.6)
	look(at .. "TutorialPrompt")
	TutP.Skip()
	E.__STEP(0.3)
	look(at .. "Toast")
	RankP.Show({ Mode = "Ranked1", From = 100, To = 130, Delta = 30, Won = true, Tier = 2, Div = 1, WasTier = 1, WasDiv = 1, Up = true })
	E.__STEP(2.5)
	look(at .. "RankUp")
	RankP.Close()
	send(p1, "Queue", 1, "Casual1")
	E.__STEP(1)
	look(at .. "Queue")
	send(p1, "Leave")
	E.__STEP(1)
	-- the fight
	local shown = TCp.Root.Visible
	TCp.Root.Visible = true
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", 1, "Easy", 2)
	E.__STEP(1.2)
	look(at .. "Versus")
	E.__STEP(4.5)
	look(at .. "Round 1")
	E.__STEP(3.5)
	check(Menu.Current == "Game" and pg.DuelHud.Enabled, "a phone in a fight")
	for id, b in pairs(env.require(cfolder.TouchControls).Buttons) do -- (bold Gotham capitals are about 0.75 of their size wide)
		if b.Label then
			check(b.Label:GetAttribute("Prose") == true and b.Label.Size.X.Scale <= 1 and #b.Label.Text * 0.75 * b.Label.TextSize <= b.Px, id .. ": its name fits on the touch button")
		end
	end
	look(at .. "Fight")
	-- nothing of the HUD under Roblox's own buttons (top left), and neither side's strip under a touch button
	local under, strip = 0, pg.DuelHud.Top
	for _, o in ipairs({ strip.Portrait1, strip.Bar1, strip.FighterName1, strip.Meter1 }) do
		under += o.AbsolutePosition.X < 116 and o.AbsolutePosition.Y < 50 and 1 or 0
	end
	check(under == 0 and strip.Btn_PAUSE.AbsolutePosition.X + strip.Btn_PAUSE.AbsoluteSize.X <= 640, "phone HUD: clear of Roblox's corner buttons, PAUSE inside the right corner")
	local scaled = 0
	for _, d in ipairs(strip:GetDescendants()) do
		if d:IsA("TextLabel") and d.TextScaled and d.Visible then
			scaled += 1
		end
	end
	check(scaled == 0, "fight HUD: no TextScaled labels (" .. scaled .. ")")
	Menu.Pause(true)
	E.__STEP(0.3)
	look(at .. "Pause")
	Menu.Pause(false)
	local inst = env.require(sfolder.MatchManager).Of(p1)
	inst.Match:Forfeit(1)
	E.__STEP(5)
	look(at .. "Results")
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	Menu.StartTutorial()
	E.__STEP(2)
	look(at .. "Tutorial")
	send(p1, "Leave")
	E.__STEP(1)
	TCp.Root.Visible = shown
	for i = 1, math.min(#bad, 12) do
		print("  " .. bad[i])
	end
	releaseSkins(true)
	check(looks >= 45 and #bad == 0, "phones: every screen, window and fight view reads and presses well (" .. looks .. " looks, " .. #bad .. " problems)")
	-- a window made large again: everything goes back
	K.TouchOnly = touchWas
	view(1920, 1080)
	E.__STEP(0.3)
	check(math.abs(pg.DuelHud.Top.Portrait1.AbsolutePosition.X - 30) <= 1 and pg.DuelHud.Top.Ability1_1.Parent == pg.DuelHud.Top, "back on a big screen the fight HUD has its own layout again")
	Menu.Busy = false
	Menu.Go("Main")
	E.__STEP(1)
end

-- THE FIGHT'S EFFECTS: a look per kind of hit, a trail per fighter, all behind the fighters, all from the pool
do
	local FxC = env.require(RS.Duels.FxConfig)
	local PixelFx, FxPool, HitFx = env.require(cfolder.PixelFx), env.require(cfolder.FxPool), env.require(cfolder.HitFx)
	local AV = env.require(cfolder.ArenaView)
	-- the data
	local first, okData = {}, true
	for _, kind in ipairs({ "Light", "Heavy", "Counter", "Block", "Perfect", "Grab" }) do
		local d = FxC.Hits[kind]
		okData = okData and d ~= nil and first[d.Layers[1][1]] == nil and (DuelConfig.Sfx[d.Sound] ~= nil) and #d.Layers > 0
		if d then
			first[d.Layers[1][1]] = true
			for _, l in ipairs(d.Layers) do
				okData = okData and PixelFx.Shapes[l[1]] ~= nil
			end
		end
	end
	check(okData, "effects: six kinds of hit, each its own shape and a sound")
	local okTrails, used = true, {}
	for _, r in ipairs(DuelConfig.Roster) do
		local f = FxC.Fighters[r.Name]
		okTrails = okTrails and f ~= nil and FxC.Trails[f.Trail] ~= nil and not used[f.Trail] and PixelFx.Trail("Slash", f.Trail) == "Slash:" .. f.Trail
		used[f and f.Trail or ""] = true
	end
	check(okTrails, "effects: every fighter has a weapon trail nobody else has")
	local okSound = true
	for key, v in pairs(DuelConfig.Sfx) do
		okSound = okSound and (v ~= 0 or DuelConfig.SfxStandIn[key] ~= nil)
	end
	check(okSound, "effects: a sound without an id has a stand-in")
	-- a real fight
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", 5, "Easy", 14, "LanternShrine")
	E.__STEP(RD.VersusTime + RD.EntranceTime + RD.IntroTime + 0.4)
	check(mattr("DuelPhase") == "fight" and FxPool.Ready(), "effects: the pool is made before the fight starts")
	local inst = MM.Of(p1)
	local cpu, me = MM.Cpu(inst), p1.Character
	Sparring.SetMode(cpu, "stand")
	local function near(gap)
		me.HumanoidRootPart.CFrame = E.CFrame.new(inst.OriginX, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
		cpu.HumanoidRootPart.CFrame = E.CFrame.new(inst.OriginX + gap, DuelConfig.Arena.FloorY + DuelConfig.RootHeight(), 0)
		E.__STEP(0.05)
	end
	local anchor = E.workspace.FxAnchor
	local function showing()
		local list = {}
		for _, g in ipairs(anchor:GetChildren()) do
			if g.Enabled and g.Name ~= "Bit" then
				list[g.Name] = (list[g.Name] or 0) + 1
			end
		end
		return list
	end
	local drawn = {}
	local draw0 = HitFx.Draw
	HitFx.Draw = function(kind, ...)
		drawn[kind] = (drawn[kind] or 0) + 1
		return draw0(kind, ...)
	end
	-- warm-up: one round of everything, then nothing more may be made
	local function round()
		for _ = 1, 3 do
			near(1.8)
			send(p1, "Attack", 1)
			E.__STEP(0.25)
		end
		E.__STEP(0.8)
		near(1.8)
		send(p1, "Dodge", -1)
		E.__STEP(0.7)
		near(1.8)
		send(p1, "Special", 1, 1)
		E.__STEP(1.6)
		near(1.8)
		send(p1, "Special", 2, 1)
		E.__STEP(1.6)
		near(1.4)
		send(p1, "Throw", 1)
		E.__STEP(2)
		cpu:SetAttribute("Health", CB.MaxHealth)
	end
	round()
	local made, who = 0, {}
	E.__MADE.Trace = function(class)
		local at = debug.traceback()
		if at:find("FxPool", 1, true) or at:find("PixelFx", 1, true) or at:find("HitFx", 1, true) or at:find("MoveFx", 1, true) or at:find("client.Fx", 1, true) or at:find("UISound", 1, true)
			or class == "Frame" or class == "ImageLabel" or class == "TextLabel" or class == "BillboardGui" or class == "Sound" then
			made += 1
			table.insert(who, class .. " " .. at:gsub("\n", " < "))
		end
	end
	round()
	E.__MADE.Trace = nil
	for i = 1, math.min(#who, 4) do
		print("  made in a fight: " .. string.sub(who[i], 1, 400))
	end
	check(made == 0, "effects: no picture, pixel or sound is created during a fight (" .. made .. ")")
	check((drawn.Light or 0) + (drawn.Heavy or 0) > 0, "effects: hits draw their look")
	-- a counter hit, a block, a perfect block and a grab each draw their own
	table.clear(drawn)
	me:SetAttribute("CounterAt", DuelConfig.Now())
	cpu:SetAttribute("LastDamage", 6)
	cpu:SetAttribute("HitAt", DuelConfig.Now())
	E.__STEP(1 / 60)
	local on = showing()
	check(drawn.Counter == 1 and not drawn.Light and (on.Number or 0) >= 1 and (on.PixelFx or 0) >= 2, "a counter hit has its own look and a damage number")
	do -- BREAK THE GATE's scene: the gate is really drawn, once, and only when he orders it
		local FxG, MovesG = env.require(cfolder.Fx), env.require(RS.Duels.Moves)
		local pixel0, gate = FxG.Pixel, {}
		local t0 = DuelConfig.Now()
		FxG.Pixel = function(pos, shape, ...)
			if shape == "GateFrame" or shape == "GateDoors" then
				table.insert(gate, DuelConfig.Now() - t0)
			end
			return pixel0(pos, shape, ...)
		end
		local was = me:GetAttribute("FighterId")
		me:SetAttribute("FighterId", 14)
		me:SetAttribute("Meter", CB.MeterMax)
		near(2)
		send(p1, "Ultimate", 1)
		E.__STEP(DuelConfig.Ultimates.GRIMHOLD.Startup + 0.2)
		t0 = me:GetAttribute("CineAt")
		local line = MovesG.Cine("Ult_GRIMHOLD")
		E.__STEP(line.FinalAt)
		FxG.Pixel = pixel0
		check(#gate == 2 and math.abs(gate[1] - (line.FinalAt - line.Wind * 0.77)) < 0.1, "BREAK THE GATE: the gate is drawn in the scene (" .. #gate .. " at " .. tostring(gate[1]) .. ")")
		E.__STEP(2)
		me:SetAttribute("FighterId", was)
		cpu:SetAttribute("Health", CB.MaxHealth)
		near(1.8)
	end
	for a, kind in pairs({ BlockedAt = "Block", ParryAt = "Perfect", GrabbedAt = "Grab" }) do
		table.clear(drawn)
		cpu:SetAttribute(a, DuelConfig.Now())
		E.__STEP(1 / 60)
		check(drawn[kind] == 1, "a " .. string.lower(kind) .. " has its own look")
	end
	local behind = true
	for _, g in ipairs(anchor:GetChildren()) do
		if g.Name ~= "Number" and g.ClassName == "BillboardGui" and (g.AlwaysOnTop or g.StudsOffsetWorldSpace.Z >= 0.6) and g.Size.X.Scale > 3.7 then
			behind = false
		end
	end
	check(behind, "effects stand behind the fighters; only a hit's small core is in front")
	E.__STEP(2)
	on = showing()
	check(not on.Number and not on.PixelFx and not on.Ghost, "and all are put back when they end")
	-- a dodge leaves afterimages
	send(p1, "Dodge", 1)
	E.__STEP(0.12)
	check((showing().Ghost or 0) >= 1, "a dodge leaves afterimages")
	-- the shake moves in whole art pixels, grows with the damage, and respects REDUCE MOTION
	local FxM = env.require(cfolder.Fx)
	E.__STEP(1)
	local Kf = env.require(cfolder.UIKit)
	local scale0, still0 = Kf.ShakeScale, Kf.ReduceMotion
	Kf.ShakeScale, Kf.ReduceMotion = 1, false
	FxM.Shake(0.4, 1)
	local okShake, moved = true, false
	for _ = 1, 20 do
		local o = FxM.Step(E.os.clock(), 0, {})
		moved = moved or o.X ~= 0 or o.Y ~= 0
		local q = o.X / DuelConfig.Pixel
		okShake = okShake and math.abs(q - math.floor(q + 0.5)) < 1e-4
	end
	check(okShake and moved, "the camera shake moves in whole art pixels")
	Kf.ReduceMotion = true
	local o = FxM.Step(E.os.clock(), 0, {})
	check(o.X == 0 and o.Y == 0, "REDUCE MOTION: no shake")
	Kf.ShakeScale, Kf.ReduceMotion = scale0, still0
	HitFx.Draw = draw0
	-- the stage answers on every map without an error
	for _, k in ipairs({ "Heavy", "Ko", "Ult" }) do
		AV.React(k, 0, DuelConfig.Ui.Gold)
		E.__STEP(0.2)
	end
	send(p1, "Leave")
	E.__STEP(1)
end

-- ANALYTICS (C204): every funnel in order, once, with the right words; nothing a client says can fake a win, a
-- purchase or a reward; nothing personal is ever sent; a broken service never reaches the game
do
	local An, Tr, Ins = env.require(sfolder.Analytics), env.require(sfolder.Track), env.require(sfolder.Insights)
	local AC, MM, Purch = env.require(RS.Duels.AnalyticsConfig), env.require(sfolder.MatchManager), env.require(sfolder.Purchases)
	local PR, ProfileM, RD, Md = DuelConfig.Products, env.require(sfolder.Profile), DuelConfig.Rounds, env.require(RS.Duels.Modes)
	local sink, got = An.Sink, {}
	An.PerMinute = 1e6
	An.Sink = function(player, kind, ...)
		table.insert(got, { P = player, Kind = kind, A = { ... } })
	end
	local F1, F2, F3 = "CustomField01", "CustomField02", "CustomField03"
	local function words(e)
		local w = e.A[#e.A]
		return type(w) == "table" and w or {}
	end
	-- the steps of a funnel one player went through, as "1 2 3"; its sessions and first words
	local function path(p, name, field, is)
		local out, ids, first, idOf = {}, {}, nil, {}
		for _, e in ipairs(got) do
			if e.P == p and (name == "Onboarding" and e.Kind == "Onboarding" or e.Kind == "Funnel" and e.A[1] == name) then
				local id = name == "Onboarding" and "one" or e.A[2]
				if not idOf[id] and (not field or words(e)[field] == is) then
					idOf[id] = true
					table.insert(ids, id)
					first = first or words(e)
				end
				if idOf[id] then
					table.insert(out, name == "Onboarding" and e.A[1] or e.A[3])
				end
			end
		end
		return table.concat(out, " "), ids, first or {}
	end
	local function flowPath(p, name)
		local out = {}
		for _, e in ipairs(got) do
			if e.P == p and e.Kind == "Event" and e.A[1] == "FlowStep" and words(e)[F1] == name then
				table.insert(out, words(e)[F2]:match("^%d+"))
			end
		end
		return table.concat(out, " ")
	end
	local function events(p, name)
		local out = {}
		for _, e in ipairs(got) do
			if (p == nil or e.P == p) and e.Kind == "Event" and e.A[1] == name then
				table.insert(out, { V = e.A[2], W = words(e) })
			end
		end
		return out
	end
	local function coins(p)
		local out = {}
		for _, e in ipairs(got) do
			if e.P == p and e.Kind == "Economy" then
				table.insert(out, { Flow = e.A[1].Name, Cur = e.A[2], N = e.A[3], After = e.A[4], Why = e.A[5], Item = e.A[6] })
			end
		end
		return out
	end
	local function ui(p, t)
		send(p, "Ui", t)
		E.__STEP(0.6)
	end
	local function near(inst)
		local o, y = inst.OriginX, DuelConfig.Arena.FloorY + DuelConfig.RootHeight()
		for slot = 1, 2 do
			local b = inst.Match.hooks.Body(slot)
			b.HumanoidRootPart.CFrame = E.CFrame.new(o + (slot == 1 and 0 or 2), y, 0)
		end
	end
	local function bell(inst)
		local n = 0
		while inst.Match:Phase() ~= "fight" and inst.Match:Phase() ~= "over" and n < 200 do
			E.__STEP(0.1)
			n += 1
		end
		E.__STEP(1.1)
	end
	local function win(inst, slot, p) -- slot (a real player) takes the match with real blows
		for _ = 1, 4 do
			bell(inst)
			if inst.Match:Phase() ~= "fight" then
				break
			end
			near(inst)
			local foe = inst.Match.hooks.Body(3 - slot)
			foe:SetAttribute("Health", 3)
			send(p, "Attack", slot == 1 and 1 or -1)
			E.__STEP(RD.KoTime + 0.4)
		end
		return inst.Match:Phase() == "over"
	end

	-- the list itself keeps to Roblox's limits
	local nf, ne = 0, 0
	for name, f in pairs(AC.Funnels) do
		nf += 1
		for _, c in ipairs(f.Client or {}) do
			check(table.find(f.Steps, c) ~= nil, "analytics: " .. name .. " " .. c .. " is a step")
		end
		check(#f.Fields <= 3 and #f.Steps <= 100, "analytics: " .. name .. " keeps to Roblox's limits")
	end
	local combos, biggest = 0, ""
	for name, lists in pairs(AC.Events) do
		ne += 1
		local n = 1
		for _, l in ipairs(lists) do
			check(type(AC.Lists[l]) == "table", "analytics: " .. name .. "'s words come from a list (" .. l .. ")")
			n *= #AC.Lists[l]
		end
		if n > combos and name ~= "FlowStep" and name ~= "ClientError" and name ~= "ButtonClicked" then
			combos, biggest = n, name
		end
	end
	check(nf == 10 and ne <= 100, "analytics: 10 funnels (Roblox's most) and " .. ne .. " events of 100")
	check(combos <= 8000, "analytics: at most " .. combos .. " combinations of words (" .. biggest .. "), Roblox groups the rest after 8000")

	-- a new player's first visit
	local a = addPlayer("Counted Alice", 97701)
	local b = addPlayer("Counted Bob", 97702)
	E.__STEP(0.5)
	check(path(a, "Onboarding") == "", "analytics: the first step waits for the device")
	ui(a, { D = { "Phone", "Touch", 390 }, F = { { "Onboarding", "Loaded" }, { "Onboarding", "TitlePassed" }, { "Onboarding", "HomeShown" }, { "Session", "HomeShown" } } })
	local at, _, w = path(a, "Onboarding")
	check(at == "1 2 3 4" and w[F1] == "Phone Touch New", "analytics: a new player's first four steps, in order, with who they are (" .. at .. ")")
	local di = events(a, "DeviceInfo")[1]
	check(di and di.W[F1] == "Phone" and di.W[F3] == "under 480", "analytics: DeviceInfo")
	E.__STEP(Tr.Wait + 0.5)
	at, _, w = path(b, "Onboarding")
	check(at == "1" and w[F1] == "Unknown", "analytics: no word from their screen: counted after " .. Tr.Wait .. " s")
	ui(b, { D = { "Desktop", "Keyboard", 1080 } })

	-- the tutorial, step by step as Lessons tells it
	send(a, "Tutorial", 1)
	E.__STEP(0.5)
	for i, st in ipairs(env.require(RS.Duels.TutorialConfig).Steps) do
		if i > 1 then -- (the first began by itself)
			Tr.Tutorial(a, st.Id)
		end
	end
	Tr.Tutorial(a, "Done")
	Tr.Tutorial(a, "Done")
	check(path(a, "Onboarding") == "1 2 3 4 5 6 7 8 9 10 11", "analytics: the tutorial's steps follow in the first-visit funnel")
	at, _, w = path(a, "Tutorial")
	check(at == "1 2 3 4 5 6 7" and w[F2] == "Yes", "analytics: the TUTORIAL funnel, marked as a first time (" .. at .. ", " .. tostring(w[F2]) .. ")")
	send(b, "TutorialSkip")
	check(#events(b, "TutorialSkipped") == 1 and events(b, "TutorialSkipped")[1].W[F1] == "Prompt", "analytics: a skip says where")
	send(a, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 0.6)
	check(#events(a, "FighterPicked") == 0, "analytics: the tutorial picks no fighter")

	-- ONLINE, two players: the whole funnel
	local function queue(mode, na, nb)
		forgive()
		ui(a, { F = { { "Session", "PlayOpened" }, { "Match", "ModePicked", mode }, { "Select", "Opened" }, { "Select", "Browsed" }, { "Select", "Locked", "Yes" } } })
		send(a, "Queue", mode, na)
		E.__STEP(1.2)
		send(b, "Queue", mode, nb)
		E.__STEP(Md.Tick + Md.FoundTime + 0.4)
		return MM.Of(a)
	end
	local inst = queue("Casual1", 1, 2)
	check(inst and inst.Kind == "online" and MM.Of(b) == inst, "analytics: a real 1V1 to count")
	local sa = a:GetAttribute("Slot")
	bell(inst)
	near(inst)
	send(a, "Throw", sa == 1 and 1 or -1)
	E.__STEP(2.5)
	near(inst)
	a.Character:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
	send(a, "Ultimate", sa == 1 and 1 or -1)
	E.__STEP(5)
	near(inst)
	send(a, "Special", 1, sa == 1 and 1 or -1)
	E.__STEP(1.5)
	check(win(inst, sa, a), "analytics: the 1V1 is over")
	send(a, "Rematch")
	at, _, w = path(a, "Match")
	check(at == "1 2 3 4 5 6 7 8 9" and w[F1] == "Phone Touch New" and w[F2] == "Casual1" and w[F3] == "Solo", "analytics: ONLINE MATCH, all nine steps once and in order (" .. at .. ")")
	check(path(b, "Match") == "1 2 3 4 5 6 7 8", "analytics: the other one: the same, without playing again (" .. path(b, "Match") .. ")")
	at = path(a, "Onboarding")
	check(at == "1 2 3 4 5 6 7 8 9 10 11 12 13 14", "analytics: first fighter, first match, first match finished (" .. at .. ")")
	check(#events(a, "FirstWin") == 1 and events(a, "FirstWin")[1].V == 1, "analytics: their first win, in match 1")
	check(path(a, "Session") == "1 2 3 4", "analytics: the visit: joined, home, PLAY, a match")
	check(flowPath(a, "Select") == "1 2 4", "analytics: CHARACTER SELECT")
	local fp = events(a, "FighterPicked")
	check(#fp == 1 and fp[1].W[F1] == DuelConfig.Roster[1].Name and fp[1].W[F2] == "Casual1" and fp[1].W[F3] == "Yes", "analytics: FighterPicked, by the dice")
	local mf = events(nil, "MatchFinished")
	check(#mf == 1 and mf[1].W[F1] == "Casual1" and mf[1].W[F3] == "KO", "analytics: MatchFinished once for the match, not once a player")
	check(#events(a, "FighterResult") == 1 and events(a, "FighterResult")[1].W[F3] == "Win" and events(b, "FighterResult")[1].W[F3] == "Loss", "analytics: FighterResult for each")
	local st = {}
	for _, e in ipairs(events(a, "MatchStat")) do
		st[e.W[F1]] = e.V
	end
	check(st.GrabsTried == 1 and st.GrabsLanded == 1 and st.UltimatesUsed == 1 and st.UltimatesLanded == 1 and st.Damage > 0, string.format("analytics: one total of each a match (grab %s of %s, ultimate %s of %s, damage %s)", tostring(st.GrabsLanded), tostring(st.GrabsTried), tostring(st.UltimatesLanded), tostring(st.UltimatesUsed), tostring(st.Damage)))
	check(#events(a, "AbilityUse") == 3 and #events(a, "MatchStat") == 7, "analytics: totals only, never a hit at a time")
	check(#events(a, "FighterMatchup") == 0, "analytics: matchups are for ranked only")
	local sum, down = 0, ProfileM.Get(a).Coins
	for _, c in ipairs(coins(a)) do
		sum += c.Flow == "Source" and c.N or -c.N
	end
	check(sum == down - DuelConfig.Shop.StartCoins and coins(a)[#coins(a)].After <= down, "analytics: the coins counted add up to what they really got (" .. sum .. ")")
	send(a, "Leave")
	send(b, "Leave")
	E.__STEP(0.6)
	check(#events(b, "Rematch") == 1 and events(b, "Rematch")[1].W[F2] == "No", "analytics: no rematch is an answer too")

	-- LEAVING a running match, and what it cost
	inst = queue("Casual1", 1, 2)
	bell(inst)
	ui(b, { F = { { "Leave", "Pressed", "Casual1" }, { "Leave", "Warned", "Casual1" } } })
	send(b, "Leave")
	E.__STEP(0.3)
	local lv = events(b, "Leave")
	check(#lv == 1 and lv[1].W[F1] == "Casual1" and lv[1].W[F2] == "Round" and lv[1].W[F3] == "Yes", "analytics: Leave: the mode, the moment, and that it cost them")
	check(flowPath(b, "Leave") == "1 2 4", "analytics: LEAVE WARNING: pressed, warned, left anyway")
	check(#events(b, "PenaltyApplied") == 1 and events(b, "PenaltyApplied")[1].W[F1] == "Leave", "analytics: PenaltyApplied")
	check(events(nil, "MatchFinished")[2].W[F3] == "Leave", "analytics: a match someone left ended by leaving")
	send(a, "Leave")
	E.__STEP(0.6)
	ProfileM.Get(b).Fair.Score = 71
	Tr.Penalty(b, "Leave", "Casual1", 71, 61, 0)
	Tr.Penalty(b, "Leave", "Casual1", 61, 51, 0)
	check(#events(b, "BehaviourScoreBand") == 1 and events(b, "BehaviourScoreBand")[1].W[F1] == "50-70", "analytics: the behaviour score, only when it crosses 70 or 50")

	-- the line: left, and CPU fighters taken
	forgive()
	send(b, "Queue", "Casual1", 2)
	E.__STEP(12)
	send(b, "Leave")
	local qc = events(b, "QueueCancelled")
	check(#qc == 1 and qc[1].V >= 11 and qc[1].W[F2] == "10-30s", "analytics: QueueCancelled, with how long they waited")
	check(#events(b, "QueueTime") == 2 and events(b, "QueueTime")[1].W[F2] == "0-10s", "analytics: QueueTime when a match was found")
	E.__STEP(0.6)

	-- RANKED: the season's journey
	ui(a, { F = { { "Ranked", "LockedSeen" } } })
	for _, p in ipairs({ a, b }) do
		ProfileM.Get(p).TutorialDone, ProfileM.Get(p).Prog.Xp = true, 100000
	end
	inst = queue("Ranked1", 3, 4)
	check(inst and inst.Ranked and win(inst, a:GetAttribute("Slot"), a), "analytics: a ranked match")
	at, _, w = path(a, "Ranked", F2, "Ranked1")
	check(at == "1 2 3" and w[F2] == "Ranked1", "analytics: RANKED: locked, unlocked, the first placement (" .. at .. ")")
	check(#events(a, "FighterMatchup") == 1 and events(a, "FighterMatchup")[1].W[F1] == DuelConfig.Roster[3].Name .. "_" .. DuelConfig.Roster[4].Name, "analytics: the matchup, for ranked")
	local r1 = ProfileM.Get(a).Rank.One
	for i = 3, 0, -1 do
		r1.Placed = i
		Tr.Ranked(a, Md.Get("Ranked1"), { Revealed = i == 0 })
	end
	r1.Rp = env.require(RS.Duels.RankConfig).PlaceMax
	for _, tier in ipairs(env.require(RS.Duels.RankConfig).Tiers) do
		r1.Rp = tier.Rp or tier.From or tier.At or r1.Rp
	end
	Tr.Ranked(a, Md.Get("Ranked1"), { Up = true })
	at = path(a, "Ranked", F2, "Ranked1")
	check(at:find("^1 2 3 4 5 6 7 8 9") ~= nil and select(2, at:gsub("%d+", "")) <= 11, "analytics: five placements, a rank, a promotion (" .. at .. ")")
	send(a, "Leave")
	send(b, "Leave")
	E.__STEP(0.6)

	-- 2V2: a party of two and two alone
	local PartyS = env.require(sfolder.Party)
	local c, d = addPlayer("Counted Cleo", 97703), addPlayer("Counted Dan", 97704)
	for _, p in ipairs({ c, d }) do
		ui(p, { D = { "Tablet", "Touch", 800 } })
	end
	send(c, "PartyCreate")
	send(c, "PartyInvite", 97704)
	check(flowPath(c, "Party") == "1" and flowPath(d, "Party") == "2", "analytics: PARTY: an invite sent, and received")
	send(d, "PartyAnswer", PartyS.Of(c).Code, true)
	forgive()
	send(c, "PartyQueue", "Casual2")
	send(a, "Queue", "Casual2", 3)
	send(b, "Queue", "Casual2", 4)
	E.__STEP(Md.Tick + Md.FoundTime + 0.4)
	inst = MM.Of(c)
	check(inst and inst.Size == 4 and MM.Of(a) == inst, "analytics: a real 2V2 to count")
	bell(inst)
	inst.Match:Forfeit(DuelConfig.TeamOf(c:GetAttribute("Slot")))
	E.__STEP(1)
	at, _, w = path(c, "Match")
	check(at == "1 2 3 4 5 6 7 8" and w[F2] == "Casual2" and w[F3] == "Duo", "analytics: 2V2 with a friend: the funnel, marked Duo (" .. at .. ")")
	at, _, w = path(a, "Match", F2, "Casual2")
	check(at == "1 2 3 4 5 6 7 8" and w[F3] == "Solo", "analytics: 2V2 alone: Solo")
	check(flowPath(d, "Party") == "2 3 4 5 6", "analytics: PARTY: accepted, joined, in line together, a match together (" .. flowPath(d, "Party") .. ")")
	check(#events(nil, "FriendInvite") == 2, "analytics: FriendInvite sent and accepted")
	for _, p in ipairs({ a, b, c, d }) do
		send(p, "Leave")
	end
	send(d, "PartyLeave")
	send(c, "PartyLeave")
	E.__STEP(0.6)

	-- VS CPU, ARCADE, TRAINING
	send(b, "VsCpu", 2, "Easy", 3, "OldWood")
	inst = MM.Of(b)
	env.require(sfolder.Sparring).SetMode(MM.Cpu(inst), "stand")
	check(win(inst, 1, b) and flowPath(b, "VsCpu") == "1 2 3 4", "analytics: VS CPU: started, round one, finished, won (" .. flowPath(b, "VsCpu") .. ")")
	local mp = events(b, "MapPicked")
	check(mp[#mp].W[F1] == "OldWood" and mp[#mp].W[F2] == "Cpu" and mp[#mp].W[F3] == "Yes", "analytics: the stage, picked by them")
	send(b, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 0.5)
	local levels = DuelConfig.Arcade.Stages
	DuelConfig.Arcade.Stages = 2
	send(b, "Arcade", 2)
	inst = MM.Of(b)
	env.require(sfolder.Sparring).SetMode(MM.Cpu(inst), "stand")
	inst.Match:Forfeit(2)
	E.__STEP(0.5)
	send(b, "ArcadeNext")
	check(#events(b, "ContinueUsed") == 1 and events(b, "ContinueUsed")[1].V == 1, "analytics: ARCADE: a continue, and at which stage")
	for _ = 1, 2 do
		env.require(sfolder.Sparring).SetMode(MM.Cpu(inst), "stand")
		win(inst, 1, b)
		send(b, "ArcadeNext")
	end
	DuelConfig.Arcade.Stages = levels
	check(path(b, "Arcade") == "1 2 3", "analytics: ARCADE: started and each stage cleared (" .. path(b, "Arcade") .. ")")
	send(b, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 0.5)
	send(b, "Train", 2, 3)
	send(b, "PartnerMode", "jump")
	ui(b, { F = { { "Training", "HitboxesOn" } } })
	E.__STEP(3)
	Tr.Of(b).TrainAt = E.os.clock() - AC.TrainingLong
	E.__STEP(1.5)
	check(flowPath(b, "Training") == "1 2 3 4", "analytics: TRAINING: opened, dummy changed, hitboxes, two minutes (" .. flowPath(b, "Training") .. ")")
	send(b, "Leave")
	E.__STEP(0.3)

	-- THE SHOP, with coins
	local item
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if DuelConfig.Cosmetics.ForSale(it) and it.Kind ~= "Skin" and not item then
			item = it
		end
	end
	ProfileM.Get(a).Coins = 50000
	ui(a, { F = { { "Shop", "Opened" }, { "Shop", "TabOpened", "Weapon" }, { "Shop", "Previewed", "Weapon", "COMMON" }, { "Shop", "BuyPressed", "Weapon", "COMMON" }, { "Shop", "ConfirmShown", "Weapon", "COMMON" } } })
	send(a, "Buy", item.Id)
	check(path(a, "Shop") == "1 2 3 4 5 6", "analytics: SHOP: opened to bought (" .. path(a, "Shop") .. ")")
	local last = coins(a)[#coins(a)]
	check(last.Flow == "Sink" and last.Cur == "Coins" and last.N == item.Price and last.After == 50000 - item.Price and last.Item == item.Id, "analytics: the coins spent, on what, and what is left")
	send(a, "Buy", item.Id)
	send(a, "Buy", "NoSuchThing")
	check(#events(a, "ItemBought") == 1, "analytics: only a purchase that went through counts")

	-- ROBUX: only from a receipt
	PR.Coins[1].Id = 1111
	local key = PR.Coins[1].Key
	ui(a, { F = { { "Robux", "Shown", key }, { "Robux", "BuyPressed", key }, { "Robux", "PromptShown", key } } })
	local MPS = E.game:GetService("MarketplaceService")
	MPS.PromptProductPurchaseFinished:Fire(97701, 1111, false)
	check(#events(a, "PromptCancelled") == 1 and events(a, "PromptCancelled")[1].W[F1] == key, "analytics: a closed Roblox window: PromptCancelled")
	local function receipt(id)
		E.task.spawn(function()
			Purch.ProcessReceipt({ PlayerId = 97701, ProductId = 1111, PurchaseId = id, CurrencySpent = 80 })
		end)
		E.__STEP(3)
	end
	local store = E.__shared.STORES["DuelProfile_v1"]
	store.Fail = 99
	receipt("an-0")
	check(#events(a, "RobuxPurchase") == 0, "analytics: a purchase that was not saved is not counted yet")
	store.Fail = 0
	receipt("an-1")
	receipt("an-1")
	check(path(a, "Robux") == "1 2 3 4 5" and #events(a, "RobuxPurchase") == 1 and events(a, "RobuxPurchase")[1].V == 80, "analytics: ROBUX: shown to granted, once, however often the receipt comes (" .. path(a, "Robux") .. ")")
	local rb, cp = 0, 0
	for _, e in ipairs(coins(a)) do
		rb += e.Cur == "Robux" and e.N or 0
		cp += e.Why == "CoinPack" and e.N or 0
	end
	check(rb == 80 and cp == PR.Coins[1].Coins, "analytics: the Robux spent and the coins they gave, once each")
	local function told(p)
		local n = 0
		for _, e in ipairs(got) do
			n += e.P == p and 1 or 0
		end
		return n
	end
	local n0 = told(a)
	E.task.spawn(Purch.Simulate, a, key)
	E.__STEP(2)
	check(told(a) == n0, "analytics: the owner's test purchases are not counted")
	PR.Coins[1].Id = 0

	-- THE GROUP: Roblox is asked, the player's word is not taken
	local GS = E.game:GetService("GroupService")
	E.__shared.GROUPS = {}
	ui(b, { F = { { "Group", "PromptShown", "Tutorial" }, { "Group", "Joined", "Tutorial" }, { "Group", "Answered" } } })
	check(path(b, "Group") == "1 2" and #events(b, "GroupJoined") == 0 and GS ~= nil, "analytics: GROUP: closed without joining is not a join")
	E.__shared.GROUPS[97702] = { { Id = DuelConfig.GroupId } }
	ui(b, { F = { { "Group", "PromptShown", "Tutorial" }, { "Group", "Answered" } } })
	check(path(b, "Group") == "1 2 1 2 3" and events(b, "GroupJoined")[1].W[F1] == "Tutorial", "analytics: GROUP: joined, when Roblox says so (" .. path(b, "Group") .. ")")
	check(#events(a, "GroupStatus") == 1 and events(a, "GroupStatus")[1].W[F1] == "Not in the group", "analytics: in the group or not, told once")

	-- reports, settings, buttons and screens
	ui(a, { F = { { "Report", "Opened", "Results" }, { "Report", "CategoryPicked", "Leaving" }, { "Report", "Cancelled" } } })
	check(flowPath(a, "Report") == "1 2" and events(a, "ReportCancelled")[1].W[F1] == "2 CategoryPicked", "analytics: REPORT given up, and where")
	Tr.Ui(a, { F = { { "Report", "Opened", "Pause" }, { "Report", "CategoryPicked", "Cheating" }, { "Report", "NoteTyped" } } })
	Tr.Reported(a, "Cheating")
	check(events(a, "ReportSubmitted")[1].W[F1] == "Cheating" and events(a, "ReportSubmitted")[1].W[F2] == "Pause", "analytics: ReportSubmitted: why, and from where")
	E.__STEP(AC.ButtonsEvery)
	ui(a, { B = { ["Main/Card"] = 3, ["Main/Btn_MADEUP"] = 2, ["Nowhere/Card"] = 9, ["Main/Counted Bob"] = 1 }, S = { Main = 2, Nowhere = 1 }, T = { Main = 42, Shop = -5 }, P = { 58, 71 }, E = { { "Counted Bob", "NilIndex" } } })
	local bc = {}
	for _, e in ipairs(events(a, "ButtonClicked")) do
		bc[e.W[F1] .. "/" .. e.W[F2]] = e.V
	end
	check(bc["Main/Card"] == 3 and bc["Main/Other"] == 3 and bc["Nowhere/Card"] == nil and #events(a, "ButtonClicked") == 2, "analytics: buttons by their name and how often; an unknown one is Other")
	check(events(a, "ScreenViewed")[1].V == 2 and #events(a, "ScreenViewed") == 1 and events(a, "ScreenTime")[1].W[F2] == "15-60s", "analytics: screens seen, and for how long")
	check(events(a, "PerformanceBand")[1].W[F1] == "50+" and events(a, "PerformanceBand")[1].W[F2] == "under 80", "analytics: PerformanceBand")
	check(events(a, "ClientError")[1].W[F1] == "Other", "analytics: a made-up script name does not get through")

	-- A CHEAT: none of this may count
	n0 = told(b)
	for _, junk in ipairs({ 5, "x", { F = 5 }, { F = { 1, "a", {} } }, { F = { { "Robux", "Paid", key }, { "Robux", "Granted", key }, { "Shop", "Bought" }, { "Match", "MatchFinished" }, { "Match", "ModePicked", "Nonsense" }, { "Onboarding", "MatchFinished" },
		{ "Ranked", "Lantern" }, { "Arcade", "Stage6" }, { "BattlePass", "PremiumBought" }, { "VsCpu", "Won" } } }, { F = { { "Session", "TenMatches" }, { "Group", "Joined" }, { "Tutorial", "Finished" }, { "Party", "Joined" }, { "Missions", "AllDone" }, { "Leave", "Left" }, { "Robux", "Shown", "FreeRobux" } } },
		{ B = { [5] = 1, a = "b" }, S = 1, T = "x", P = { "a", {} }, E = { 1 } }, { P = { 0 / 0, math.huge } }, { D = { "Fridge", "Mind", 1 } } }) do
		ui(b, junk)
	end
	check(told(b) == n0, "analytics: made-up wins, purchases, ranks and rubbish from a client count for nothing (" .. (told(b) - n0) .. ")")
	n0 = told(b)
	for _ = 1, 100 do
		Net.OnServerEvent:Fire(b, "Ui", { F = { { "Session", "PlayOpened" }, { "Shop", "TabOpened", "Weapon" }, { "Shop", "TabOpened", "Weapon" }, { "Shop", "TabOpened", "Weapon" } } })
	end
	check(told(b) - n0 <= Tr.UiPerMinute + 5, "analytics: a flood from one client is held to its share (" .. (told(b) - n0) .. ")")

	-- moved to another server for a match found there: the same search goes on
	local ds = E.game:GetService("DataStoreService"):GetDataStore("DuelProfile_v1")
	ds.data.u97705 = { v = 1, Coins = 5, Wins = 0, Losses = 0, Track = { On = 12, M = 0, Match = { Id = "from-the-other-server", Step = 4, Mode = "Ranked2", At = E.os.time() - 20 } } }
	local e5 = addPlayer("Counted Eve", 97705)
	ui(e5, { D = { "Console", "Gamepad", 1080 } })
	Tr.ServerReady(e5, "Ranked2")
	local p5, ids = path(e5, "Match")
	check(p5 == "5" and ids[1] == "from-the-other-server", "analytics: across servers the same search goes on (" .. p5 .. ")")
	local old = AC.Record(nil, true)
	check(old.On == 99 and AC.Record({ On = "x", Match = { Id = 5 } }).On == 0 and AC.Record({ Match = { Id = "a", Mode = "Bad" } }).Match == nil, "analytics: who played before this existed is not a new player; a damaged record is a fresh one")
	check(path(e5, "Onboarding") == "", "analytics: a first-visit step is counted once ever, across visits")

	-- nothing personal, anywhere
	local clean = true
	for _, e in ipairs(got) do
		for i, v in ipairs(e.A) do
			if type(v) == "string" and not (e.Kind == "Funnel" and i == 2) then
				clean = clean and not v:find("Counted") and not v:find("9770") and #v <= 40
			elseif type(v) == "table" and rawget(v, F1) then
				for _, x in pairs(v) do
					clean = clean and type(x) == "string" and not x:find("Counted") and not x:find("9770")
				end
			end
		end
	end
	check(clean, "analytics: " .. #got .. " things counted, and not one name or id in them")
	check(An.Refused == 0, "analytics: everything the game counts is on the list")

	-- THE OWNER'S PAGE: totals, admins only
	local today = Ins.Read().Today
	check(today["G/Casual1"] >= 2 and today["F/Shop/6"] >= 1 and today["P/Casual1/" .. DuelConfig.Roster[1].Name] >= 1, "stats: today's totals")
	local AdminS = env.require(sfolder.Admin)
	local studio = AdminS.IsStudio
	AdminS.IsStudio = function()
		return false
	end
	AdminS.Check(b)
	check(not AdminS.Handle(b, "Stats"), "stats: refused to anyone but an admin")
	table.insert(DuelConfig.Admins, 97701)
	check(AdminS.Handle(a, "Stats") == true, "stats: an admin gets them")
	table.remove(DuelConfig.Admins)
	AdminS.IsStudio = studio
	E.__shared.MEM_FAIL = 3
	Ins.Hear("Event", "MatchFinished", 9, { "Casual1", "x", "KO" })
	local before = Ins.Total["G/Casual1"]
	check(Ins.Share() == nil, "stats: the shared numbers are down")
	E.__shared.MEM_FAIL = 0
	local all = Ins.Share()
	check(all and all["G/Casual1"] == before, "stats: nothing is lost, it is added the next time")
	Ins.Store()
	check(E.__shared.STORES["DuelStats_v1"] ~= nil, "stats: the day is saved in its own DataStore")

	-- Roblox is down; and the limit
	An.Sink = function()
		error("Roblox is down")
	end
	check(pcall(An.Event, a, "FirstWin", 1, { "Casual1", "Unknown" }) and pcall(An.Step), "analytics: a failed send never reaches the game")
	local guard = Tr.Guard("test", function()
		error("a fault in the counting")
	end)
	check(pcall(guard), "analytics: neither does a fault in the counting itself")
	An.PerMinute = 100
	local n, order = 0, {}
	An.Sink = function(_, kind)
		n += 1
		table.insert(order, kind)
	end
	for _ = 1, 500 do
		An.Event(a, "ScreenViewed", 1, { "Main", "Phone" })
	end
	An.Economy(a, "Source", "Coins", 5, 10, "Mission", "x")
	An.Economy(a, "Source", "Coins", 0, 10, "Mission", "x")
	local room = An.PerMinute + An.PerPlayer * #Players:GetPlayers()
	check(n <= room and room <= 120 + 20 * #Players:GetPlayers(), "analytics: never more than the server's share of Roblox's limit a minute (" .. n .. ")")
	n, order = 0, {}
	E.__STEP(3)
	check(order[1] == "Economy" and n > 1, "analytics: what waits goes out later, coins before screens")
	for _ = 1, 3000 do
		An.Event(a, "ScreenViewed", 1, { "Main", "Phone" })
	end
	check(An.Waiting() <= An.Queue and An.Lost > 0, "analytics: the line has an end (" .. An.Lost .. " let go)")
	An.Leaving(a)
	E.__STEP(0.1)
	An.Sink = function() end
	for _, p in ipairs({ a, b, c, d, e5 }) do
		Players.PlayerRemoving:Fire(p)
	end
	E.__STEP(0.5)
	check(rawget(Tr, "Of") ~= nil and An.Waiting() == 0 or An.Waiting() < An.Queue, "analytics: whoever left waits for nothing")
	An.Sink = sink
	errors("analytics")
end

-- ANALYTICS, the player's side: every button of the interface is on the list, and what is pressed is counted by name
do
	local UT, AC = env.require(cfolder.UiTrack), env.require(RS.Duels.AnalyticsConfig)
	local known, missing, n = {}, {}, 0
	for _, b in ipairs(AC.Buttons) do
		known[b] = true
	end
	for _, d in ipairs(p1.PlayerGui:GetDescendants()) do
		if d:IsA("GuiButton") then
			local name = UT.Name(d)
			if name then
				n += 1
				if not known[name] and not table.find(missing, name) then
					table.insert(missing, name)
				end
			end
		end
	end
	table.sort(missing)
	check(#missing == 0 and n > 150, "analytics: all " .. n .. " buttons are in AnalyticsConfig.Buttons" .. (#missing > 0 and " (missing: " .. table.concat(missing, ", ") .. ")" or ""))
	local names = {}
	for name in pairs(Menu.Screens) do
		if not table.find(AC.Screens, name) then
			table.insert(names, name)
		end
	end
	check(#names == 0, "analytics: every screen is on the list " .. table.concat(names, ", "))
	-- a press on a real button, sent within the half minute
	local An, got = env.require(sfolder.Analytics), {}
	local sink, per = An.Sink, An.PerMinute
	An.PerMinute = 1e6
	An.Sink = function(p, kind, name, value, f)
		if p == p1 and kind == "Event" then
			table.insert(got, { name, value, type(f) == "table" and f or {} })
		end
	end
	Menu.Go("Shop")
	E.__STEP(1.5)
	gui.Shop.Stage.Box.Tab_WEAPON.Activated:Fire()
	E.__STEP(AC.ButtonsEvery + 3)
	local hit, view, step
	for _, g in ipairs(got) do
		hit = hit or g[1] == "ButtonClicked" and g[3].CustomField02 == "Tab_WEAPON" and g[3].CustomField01 == "Shop"
		view = view or g[1] == "ScreenViewed" and g[3].CustomField01 == "Shop"
		step = step or g[1] == "ShopAction" and g[3].CustomField01 == "TabOpened" and g[3].CustomField02 == "Weapon"
	end
	check(hit and view and step, "analytics: a press in the SHOP reaches the server: the button, the screen, the step")
	UT.Error("Players.Kai.PlayerGui: attempt to index nil with 'X'", E.__inst("LocalScript"))
	Menu.Go("Main")
	E.__STEP(1.5)
	An.Sink, An.PerMinute = sink, per
	-- the owner's STATS page: bars from the server's totals, asked for again every minute while it is open
	local AP = env.require(cfolder.AdminPanel)
	AP.Open(true)
	AP.Page("Stats")
	check(AP.Shown and #AP.Rows() == 1 and AP.Rows()[1]:FindFirstChild("Btn_LOAD") ~= nil, "STATS: nothing until it is loaded")
	click(AP.Rows()[1].Btn_LOAD)
	E.__STEP(0.5)
	check(type(AP.Stats) == "table" and AP.Stats.Server.Players > 0 and #AP.Rows() > 5, "STATS: LOAD brings the server's numbers")
	AP.StatsData({ Shared = true, Server = { Players = 7, Matches = 2, Queue = 1 }, Today = { ["G/Casual1"] = 30, ["G/Cpu"] = 10, ["P/Casual1/KODI"] = 10, ["P/Casual1/VOLT"] = 30, ["N/Casual1/VOLT"] = 30, ["W/Casual1/VOLT"] = 15,
		["Q/Casual1"] = 200, ["q/Casual1"] = 20, ["M/OldWood"] = 5, ["F/Shop/1"] = 50, ["F/Shop/6"] = 5, ["L/Casual1"] = 3 } })
	local seen = {}
	for i, r in ipairs(AP.Rows()) do
		seen[r.Title.Text] = { I = i, Value = r:FindFirstChild("Value") and r.Value.Text, Fill = r:FindFirstChild("Track") and r.Track.Fill.Size.X.Scale }
	end
	check(seen.CASUAL1 and seen.CASUAL1.Value == "75%" and seen["CASUAL1: 10 S IN LINE ON AVERAGE"], "STATS: modes in percent, the average wait")
	check(seen.VOLT and seen.VOLT.Value == "75% / 50% W" and seen.VOLT.Fill == 1 and seen.VOLT.I < seen.KODI.I and math.abs(seen.KODI.Fill - 1 / 3) < 0.01, "STATS: fighters picked and won, most picked first")
	check(seen["6 BOUGHT"] and seen["6 BOUGHT"].Value == "10%" and seen["LEFT A MATCH: CASUAL1"], "STATS: how many of those who opened the shop bought; who left")
	AP.Stats = nil
	AP.Page("Coins")
	AP.Open(false)
	errors("analytics screens")
end

do -- RECORD MODE: the HUD leaves the picture and comes back; a menu opened meanwhile is respected
	local RM = env.require(cfolder.RecordMode)
	local pg = p1.PlayerGui
	local h, g = pg:FindFirstChild("DuelHud"), pg:FindFirstChild("DuelMenu")
	local h0, g0 = h.Enabled, g.Enabled
	h.Enabled, g.Enabled = true, false
	RM.Set(true)
	check(RM.On and not h.Enabled and not g.Enabled, "record mode: no HUD in the picture")
	h.Enabled = true
	check(not h.Enabled, "record mode: a HUD the game opens stays hidden")
	RM.Set(false)
	check(h.Enabled, "record mode off: the HUD is back")
	RM.Set(true)
	g.Enabled = true
	RM.Set(false)
	check(not h.Enabled and g.Enabled, "record mode off in a menu: the fight HUD does not cover it")
	h.Enabled, g.Enabled = h0, g0
end

do -- RUSH ULTIMATES (VOLT, KAGE, AUREL, TESSHIN): the rush stops at a foe who is close, so the blow never comes out behind them
	local MovesU = env.require(RS.Duels.Moves)
	local function body(x, attrs, y)
		attrs = attrs or {}
		local root = { Position = E.Vector3.new(x, y or 0, 0) }
		return { FindFirstChild = function() return root end, GetAttribute = function(_, k) return attrs[k] end }, root
	end
	for _, name in ipairs({ "Ult_VOLT", "Ult_KAGE", "Ult_AUREL", "Ult_TESSHIN" }) do
		local m = MovesU.Get(name)
		local d = m.Drive[1]
		local step = m.Steps[1]
		for _, gap0 in ipairs({ 0, 0.5, 1.5, 2, 3, 4.5, 6, 7 }) do
			local gap, ok = 0, true
			for _, fps in ipairs({ 60, 30, 20 }) do -- (a slow phone too)
				local _, me = body(0)
				local foe = body(gap0)
				for i = 0, fps * 2 do
					local v = MovesU.Rush(name, i / fps, MovesU.Ahead(me, 1, { foe }))
					me.Position = E.Vector3.new(me.Position.X + v / fps, 0, 0)
					if (i + 1) / fps >= step.At + 0.02 then
						break
					end
				end
				gap = gap0 - me.Position.X
				ok = ok and gap >= 0 and gap <= step.Hit.Reach
			end
			check(ok, name .. ": from " .. gap0 .. " studs away, at 60, 30 and 20 frames a second, the foe is in front and in reach when the blow comes (" .. string.format("%.1f", gap) .. ")")
		end
		local mid = (d[1] + d[2]) / 2
		local _, me = body(0)
		local full = d[3] / (d[2] - d[1])
		check(MovesU.Rush(name, mid, nil) == full and MovesU.Rush(name, mid, 5) == full, name .. ": nobody close: the full rush")
		check(MovesU.Ahead(me, 1, { (body(1, { Action = "dodge" })) }) == nil, name .. ": a foe who dodges is run past")
		check(MovesU.Ahead(me, 1, { (body(1, {}, 5)) }) == nil and MovesU.Ahead(me, 1, { (body(-1)) }) == nil and MovesU.Ahead(me, 1, { (body(1, { Health = 0 })) }) == nil, name .. ": nor does one in the air, behind or knocked out stop it")
	end
	check(MovesU.Rush("Q_VOLT", 0.2, 0.5) == MovesU.Drive("Q_VOLT", 0.2), "other rushes are as they were")
end

do -- the whole run: no server request, match loop or CPU failed (they only warn, so look for the warnings)
	errors("end of the run") -- (anything a section left behind)
	local bad = {}
	for _, l in ipairs(E.__shared.LOG) do
		l = tostring(l)
		if l:find("[Duels]", 1, true) and l:find("failed", 1, true) and not (l:find("simulated", 1, true) or l:find("broken ", 1, true) or l:find("test failed: x", 1, true) or l:find("(mock)", 1, true)) then -- (the ones tests cause on purpose)
			table.insert(bad, l)
		end
	end
	for i = 1, math.min(#bad, 8) do
		print("  " .. bad[i])
	end
	check(#bad == 0, "no server request, match loop or CPU failed during the whole run (" .. #bad .. ")")
end
print(FAILS == 0 and "DUELS: ALL CHECKS PASSED" or ("DUELS: " .. FAILS .. " CHECK(S) FAILED"))
