local UISs = E.game:GetService("UserInputService")
local SparS = env.require(sfolder.Sparring)
local START = 0
-- the art as it will be: sheets that wait for their upload are drawn from the files (tests/shots.py asset_map); `then_` = the look
-- every fighter had before the new art
local function art(then_)
	for n, v in pairs(DuelConfig.Art.V2) do
		if v.New then
			for i, id in ipairs(v.New) do
				v.New[i] = then_ and 0 or id > 0 and id or 980000 + n + 100 * (i - 1)
			end
		end
	end
	for n, p in pairs(DuelConfig.Art.Pictures) do
		if type(n) == "number" then
			p.Id = p.Id > 0 and p.Id or 985000 + n
		end
	end
	env.require(RS.Duels.SpriteSet).Reset()
end
art(false)
local function hrp(m) return m and m:FindFirstChild("HumanoidRootPart") end
local function state(m)
	if not m or not hrp(m) then return nil end
	return { h = m:GetAttribute("Health") or 0, a = m:GetAttribute("Action") or "", mv = m:GetAttribute("Move") or "", x = hrp(m).Position.X, y = hrp(m).Position.Y,
		c = m:GetAttribute("Combo") or 0, f = m:GetAttribute("FighterId") or 0, m = m:GetAttribute("Meter") or 0 }
end
local function foeOf()
	local inst = MMs.Of(p1)
	if inst and inst.Size == 4 and hrp(p1.Character) then -- 2V2: the nearest one still standing on the other side
		local best, near
		for _, slot in ipairs({ 2, 4 }) do
			local m = inst.Slots[slot] and inst.Slots[slot].Character
			local d = hrp(m) and math.abs(hrp(m).Position.X - hrp(p1.Character).Position.X) + ((m:GetAttribute("Health") or 0) <= 0 and 1000 or 0)
			if d and (not near or d < near) then best, near = m, d end
		end
		return best
	end
	return inst and MMs.Cpu(inst)
end
local function mates() -- everyone in a 2V2, slots 1 to 4
	local inst, out = MMs.Of(p1), {}
	if inst and inst.Size == 4 then
		for slot = 1, 4 do out[slot] = inst.Slots[slot] and inst.Slots[slot].Character end
	end
	return out
end
INFO = function()
	local cam = E.workspace.CurrentCamera
	local all = {}
	for slot, m in pairs(mates()) do all["s" .. slot] = state(m) end
	return { all = all, me = state(p1.Character), foe = state(foeOf()), phase = mattr("DuelPhase") or "", camx = cam.CFrame.Position.X, camy = cam.CFrame.Position.Y, camz = cam.CFrame.Position.Z, fov = cam.FieldOfView }
end
local n, clip = 0, ""
-- the test engine moves nothing by itself: velocity, gravity, the floor and the walls, as Roblox does them
MOVES = setmetatable({}, { __mode = "k" })
local function physics(dt)
	local inst = MMs.Of(p1)
	local all = { p1.Character }
	if inst then
		if inst.Size == 4 then
			for _, c in pairs(mates()) do if c ~= p1.Character then table.insert(all, c) end end
		else
			table.insert(all, foeOf())
		end
	end
	for _, m in ipairs(all) do
		local r = hrp(m)
		local hum = m and m:FindFirstChildOfClass("Humanoid")
		if r and hum and not r.Anchored then
			local v, p = r.AssemblyLinearVelocity or E.Vector3.zero, r.Position
			local floor = (m:GetAttribute("FloorY") or 0) + DuelConfig.RootHeight()
			local ox, hw = m:GetAttribute("OriginX") or 0, m:GetAttribute("HalfWidth") or 19
			local vy, y = v.Y, p.Y
			local vx = v.X
			local go = hum.MoveDirection and hum.MoveDirection.X or 0
			if go and go ~= 0 then vx = go * (hum.WalkSpeed or 16) else vx = v.X end
			if hum.Jump == true then
				hum.Jump = false
				if y <= floor + 0.01 then vy = DuelConfig.JumpPower() end
			end
			if y > floor + 0.01 or vy > 0 then
				vy -= DuelConfig.Move.Gravity * dt
				y += vy * dt
			end
			local air = y > floor + 0.01
			if not air then y, vy = floor, 0 end
			r.CFrame = E.CFrame.new(math.clamp(p.X + vx * dt, ox - hw, ox + hw), y, 0)
			r.AssemblyLinearVelocity = E.Vector3.new((go and go ~= 0) and vx or vx * 0.7, vy, 0)
			hum.FloorMaterial = air and E.Enum.Material.Air or E.Enum.Material.WoodPlanks
		end
	end
end
local function frame(on)
	FILMDT = 1 / 60
	E.__STEP(1 / 61)
	physics(1 / 60)
	FILMDT = nil
	if on then
		local hud = p1.PlayerGui:FindFirstChild("DuelHud")
		local t = hud and hud:FindFirstChild("Touch", true)
		if t then t.Visible = false end
		n += 1
		SHOT(string.format("%s_%05d", clip, n), E, p1)
	end
end
local function begin(name, me, foe, map, level, rules)
	clip, n = name, 0
	UISs.TouchEnabled, UISs.KeyboardEnabled = false, true
	InputS.SetDevice("Keys")
	p1:SetAttribute("Admin", false)
	E.__VIEWPORT(1920, 1080)
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	send(p1, "VsCpu", me, level or "Normal", foe, map, rules)
	for _ = 1, 200 do
		if mattr("DuelPhase") == "fight" then break end
		E.__STEP(1 / 30)
	end
end
local function begin4(name, map, a, b, c, d, level) -- 2V2: a (you) and c against b and d
	clip, n = name, 0
	UISs.TouchEnabled, UISs.KeyboardEnabled = false, true
	InputS.SetDevice("Keys")
	p1:SetAttribute("Admin", false)
	E.__VIEWPORT(1920, 1080)
	send(p1, "Leave")
	E.__STEP(DuelConfig.PickCooldown + 1)
	MMs.Group("party", p1, { { Player = p1, Slot = 1, Fighter = a }, { Slot = 2, Fighter = b }, { Slot = 3, Fighter = c }, { Slot = 4, Fighter = d } }, 4, { MapId = map, Level = level or "Hard" })
	for _ = 1, 400 do
		if mattr("DuelPhase") == "fight" then break end
		E.__STEP(1 / 30)
	end
end
-- THE PLAYER: walks in, opens with a light and runs a route, blocks now and then, uses the ultimate when it is there
local ROUTES = {
	{ "L", "L", "U", "J", "L", "L", "H" }, { "L", "L", "Q" }, { "L", "L", "H" }, { "L", "L", "E" }, { "L", "U", "J", "L", "L", "H" }, { "L", "L", "L" },
}
local KEY = { L = "Light", H = "Heavy", U = "Heavy", Q = "Ability1", E = "Ability2", J = "Jump", R = "Ultimate", D = "Dodge" }
local down = {}
local function tap(a)
	InputS.Release(a) InputS.Press(a)
	down[a] = 3
end
local function walk(dir)
	if dir > 0 then InputS.Release("Left") InputS.Press("Right") elseif dir < 0 then InputS.Release("Right") InputS.Press("Left") else InputS.Release("Left") InputS.Release("Right") end
end
local bot = { route = nil, i = 0, wait = 0, k = 0 }
local function think()
	for a, c in pairs(down) do
		down[a] = c - 1
		if c <= 1 then InputS.Release(a) down[a] = nil end
	end
	local me, foe = p1.Character, foeOf()
	if not (hrp(me) and hrp(foe)) or mattr("DuelPhase") ~= "fight" then walk(0) bot.route = nil return end
	local dx = hrp(foe).Position.X - hrp(me).Position.X
	local dist, dir = math.abs(dx), dx > 0 and 1 or -1
	local act = me:GetAttribute("Action") or ""
	if act == "hurt" or act == "thrown" then bot.route = nil walk(0) return end
	bot.wait -= 1
	if bot.route then
		if bot.wait > 0 then return end
		local st = bot.route[bot.i]
		if not st or (dist > 6 and bot.i > 1 and st ~= "Q") then bot.route = nil bot.wait = bot.rest or 6 InputS.Release("Up") return end
		if st == "U" then InputS.Press("Up") else InputS.Release("Up") end
		walk((st == "J" or st == "L" and bot.i > 4) and dir or 0)
		tap(KEY[st])
		bot.i += 1
		bot.wait = st == "U" and 14 or st == "J" and 7 or st == "H" and 22 or 13
		return
	end
	if bot.wait > 0 then return end
	if (me:GetAttribute("Meter") or 0) >= DuelConfig.Combat.MeterMax and dist < 5 and bot.ult ~= false then walk(0) tap("Ultimate") bot.wait = 60 return end
	if dist > 3 then
		if dist > 9 and act == "" and bot.dash ~= false then walk(dir) tap("Dodge") bot.wait = 14 else walk(dir) end
		return
	end
	if dist < 1.3 and not bot.back then walk(-dir) bot.back = true bot.wait = 7 return end
	bot.back = nil
	walk(0)
	if act ~= "" then return end
	bot.k += 1
	bot.route, bot.i = (bot.routes or ROUTES)[(bot.k - 1) % #(bot.routes or ROUTES) + 1], 1
end
local function fightFor(secs, stop)
	for _ = 1, math.floor(secs * 60) do
		think()
		frame(true)
		if stop and stop() then break end
	end
	for a in pairs(KEY) do InputS.Release(KEY[a]) end
	InputS.Release("Up") walk(0)
end
local function place(d)
	local me, foe = p1.Character, foeOf()
	hrp(foe).CFrame = hrp(me).CFrame + E.Vector3.new(d, 0, 0)
end
--JOB
