-- THE LAG METER (tests/perf.py runs it after the suite's boot): for each scene it steps the real client and server
-- code and counts, per frame: script time, properties that really CHANGE on screen (each makes Roblox lay out or
-- draw again), writes of the value already there (free to draw, not free to do) and objects created or destroyed.
-- It cannot measure Roblox's own drawing: that is the MicroProfiler's job in Studio.
local MT = getmetatable(E.__inst("Frame"))
local real, info, clock = MT.__newindex, debug.info, os.clock
local on, who, changed, same = false, {}, 0, 0
local GUI = { Frame = 1, TextLabel = 1, TextButton = 1, ImageLabel = 1, ImageButton = 1, UIStroke = 1, UIGradient = 1, UIScale = 1, ScrollingFrame = 1, CanvasGroup = 1, BillboardGui = 1, SurfaceGui = 1, ScreenGui = 1 }
MT.__newindex = function(o, k, v)
	if on and type(k) == "string" and k ~= "Parent" and k:sub(1, 2) ~= "__" and GUI[rawget(o, "ClassName")] then
		local old = rawget(o, "__props")[k]
		local s, l = info(2, "sl")
		local key = tostring(s) .. ":" .. tostring(l) .. " " .. k
		local w = who[key]
		if not w then
			w = { 0, 0 }
			who[key] = w
		end
		if old == v then
			same += 1
			w[2] += 1
		else
			changed += 1
			w[1] += 1
		end
	end
	return real(o, k, v)
end
local function count(o)
	local n = 1
	for _, c in ipairs(rawget(o, "__children")) do
		n += count(c)
	end
	return n
end
local made, madeBy = 0, {}
E.__MADE.Trace = function(class)
	if on then
		made += 1
		for lv = 3, 7 do
			local s, l = info(lv, "sl")
			if s and not tostring(s):find("UIKit") and not tostring(s):find("mock") then
				local key = tostring(s) .. ":" .. tostring(l) .. " new " .. class
				madeBy[key] = (madeBy[key] or 0) + 1
				break
			end
		end
	end
end
local function top(t, n, f)
	local keys = {}
	for k in pairs(t) do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return f(t[a]) > f(t[b])
	end)
	for i = 1, math.min(n, #keys) do
		if f(t[keys[i]]) > 0 then
			print(string.format("      %8.1f  %s", f(t[keys[i]]), keys[i]))
		end
	end
end
function METER(name, seconds, each)
	on, who, changed, same, made, madeBy = true, {}, 0, 0, 0, {}
	local worst, total, n = 0, 0, 0
	local e0 = #E.__shared.LOG
	while n < seconds * 30 do
		if each then
			each(n)
		end
		local t = clock()
		E.__STEP(1 / 31)
		t = clock() - t
		total += t
		worst = math.max(worst, t)
		n += 1
	end
	on = false
	print(string.format("PERF|%s|%.2f|%.2f|%.0f|%.0f|%.2f|%d", name, total / n * 1000, worst * 1000, changed / n, same / n, made / n, count(p1.PlayerGui) + count(E.workspace)))
	if PERF_TOP > 0 then
		print("   changed a frame:")
		top(who, PERF_TOP, function(w) return w[1] / n end)
		print("   written, not changed:")
		top(who, PERF_TOP // 2, function(w) return w[2] / n end)
		print("   created in all:")
		top(madeBy, PERF_TOP // 2, function(w) return w end)
	end
end

DuelConfig.Art.V2 = REAL_V2
env.require(RS.Duels.SpriteSet).Reset()
E.__VIEWPORT(1600, 900)
for _, p in ipairs(Players:GetPlayers()) do
	Net.OnServerEvent:Fire(p, "Leave")
end
E.__STEP(1)
local MenuS, InputS, MMs = env.require(cfolder.Menu), env.require(cfolder.Input), env.require(sfolder.MatchManager)
env.require(cfolder.TutorialPrompt).Asked = true
env.require(cfolder.TitleScreen).Close()
E.__STEP(2.5)
env.require(cfolder.TutorialPrompt).Visible = false
local function go(name, arg)
	MenuS.Busy = false
	MenuS.Go(name, arg)
	E.__STEP(1.2)
end
local KEYS = { "Light", "Heavy", "Light", "Ability1", "Jump", "Light", "Ability2", "Dodge", "Light", "Grab" }
local function mash(n)
	if n % 6 == 0 then
		local k = KEYS[n // 6 % #KEYS + 1]
		InputS.Press(k)
		E.task.delay(0.05, InputS.Release, k)
	end
end
local function fight(mode, a, b, map)
	for _, p in ipairs(Players:GetPlayers()) do
		Net.OnServerEvent:Fire(p, "Leave")
	end
	go("Main")
	E.__STEP(DuelConfig.PickCooldown)
	send(p1, "VsCpu", a, "Hard", b, map, mode)
	for _ = 1, 200 do
		if mattr("DuelPhase") == "fight" then
			break
		end
		E.__STEP(0.1)
	end
	E.__STEP(0.5)
	return MMs.Of(p1)
end
local function pin() -- nobody dies while it is measured
	for _, m in ipairs(E.workspace:GetDescendants()) do
		if m.ClassName == "Model" and m:GetAttribute("Health") then
			m:SetAttribute("Health", m:GetAttribute("MaxHealth") or 200)
			m:SetAttribute("Meter", DuelConfig.Combat.MeterMax)
		end
	end
end
if PERF_PART == 1 then
	for _, s in ipairs({ "Main", "Play", "Select", "MapSelect", "Shop" }) do
		go(s)
		METER("menu " .. s, 3)
	end
elseif PERF_PART == 2 then
	for _, s in ipairs({ "Progress", "Profile", "Settings", "Boards", "Mastery", "Season", "Rank" }) do
		go(s)
		METER("menu " .. s, 2)
	end
elseif PERF_PART == 3 then
	fight(nil, 1, 16, "LanternShrine")
	METER("fight, standing", 3, pin)
	METER("fight, busy", 6, function(n)
		pin()
		mash(n)
	end)
	METER("fight, ultimates", 6, function(n)
		pin()
		if n % 90 == 0 then
			InputS.Press("Ultimate")
			E.task.delay(0.05, InputS.Release, "Ultimate")
		end
	end)
else
	for _, map in ipairs({ "NeonRooftops", "OldWood", "GreatForge", "SunwingKeep", "BloodmoonThrone", "SunkenTemple", "ShatteredRealm" }) do
		fight(nil, 2, 7, map)
		METER("stage " .. map, 2, pin)
	end
end
if PERF_PART == 1 and PERF_TOP > 0 then -- where the objects are
	print("PERF|objects by place|0|0|0|0|0|0")
	local function walk(o, path, depth)
		local n = count(o)
		if n >= 250 then
			print(string.format("   %6d  %s", n, path))
			if depth < 4 then
				for _, c in ipairs(rawget(o, "__children")) do
					walk(c, path .. "/" .. c.Name, depth + 1)
				end
			end
		end
	end
	walk(p1.PlayerGui, "PlayerGui", 0)
	walk(E.workspace, "workspace", 0)
end
