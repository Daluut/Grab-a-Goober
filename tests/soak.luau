-- THE SOAK TEST (tests/soak.py runs it after the suite's boot): 1 = leaks (the same things over and over: nothing may pile
-- up), 2 = nonsense sent to every server message, 3 = random buttons and screens, with players leaving at any moment
local MenuS, InputS, MMs = env.require(cfolder.Menu), env.require(cfolder.Input), env.require(sfolder.MatchManager)
local ProfileS = env.require(sfolder.Profile)
DuelConfig.Security.Rates = { Combat = { 1e6, 1e6 }, Menu = { 1e6, 1e6 }, Default = { 1e6, 1e6 } }
DuelConfig.PickCooldown = 0
env.require(cfolder.TutorialPrompt).Asked = true
env.require(cfolder.TitleScreen).Close()
E.__STEP(3)
local rng = E.Random.new(SOAK_SEED)
local function pick(t)
	return t[rng:NextInteger(1, #t)]
end
local LOG = E.__shared.LOG
local function flush(where)
	local seen = {}
	for _, l in ipairs(LOG) do
		local s = tostring(l)
		if (s:find("failed") or s:find("attempt") or s:find("ERROR") or s:find("not a valid")) and not seen[s:sub(1, 90)] then
			seen[s:sub(1, 90)] = true
			print("SOAK-FAIL " .. where .. ": " .. s:sub(1, 420))
		end
	end
	table.clear(LOG)
	for _, e in ipairs(E.__shared.ERRORS or {}) do
		local s = tostring(e)
		if not seen[s:sub(1, 90)] then
			seen[s:sub(1, 90)] = true
			print("SOAK-FAIL " .. where .. ": " .. s:sub(1, 420))
		end
	end
	if E.__shared.ERRORS then
		table.clear(E.__shared.ERRORS)
	end
end
local function count(o)
	local n = 1
	for _, c in ipairs(rawget(o, "__children")) do
		n += count(c)
	end
	return n
end
local function handlers() -- live connections on the services and the objects that stay
	local n = 0
	local function of(o)
		for _, list in ipairs({ rawget(o, "__signals"), rawget(o, "__propSignals"), rawget(o, "__attrSignals") }) do
			for _, s in pairs(list or {}) do
				for _, h in ipairs(s.handlers) do
					n += h.connected and 1 or 0
				end
			end
		end
		for _, c in ipairs(rawget(o, "__children")) do
			of(c)
		end
	end
	of(E.game)
	return n
end
local function go(name, arg)
	MenuS.Busy = false
	MenuS.Go(name, arg)
	E.__STEP(0.7)
end
local SCREENS = { "Main", "Play", "Select", "MapSelect", "Shop", "Progress", "Profile", "Settings", "Boards", "Mastery", "Season", "Rank", "Party", "Credits" }
local function match(kind)
	if kind == "train" then
		send(p1, "Train", rng:NextInteger(1, 17), rng:NextInteger(1, 17), "Hard", "Random")
	elseif kind == "ko" then
		send(p1, "VsCpu", rng:NextInteger(1, 17), "Hard", rng:NextInteger(1, 17), "Random", "Knockout")
	elseif kind == "arcade" then
		send(p1, "Arcade", rng:NextInteger(1, 17))
	else
		send(p1, "VsCpu", rng:NextInteger(1, 17), "Hard", rng:NextInteger(1, 17), "Random")
	end
	E.__STEP(9)
	for _ = 1, 12 do
		local k = pick({ "Light", "Heavy", "Ability1", "Ability2", "Ultimate", "Jump", "Dodge", "Block", "Grab" })
		local me = p1.Character
		if me then
			me:SetAttribute("Meter", 100)
		end
		InputS.Press(k)
		E.__STEP(0.1)
		InputS.Release(k)
		E.__STEP(0.3)
	end
end

if SOAK_PART == 1 then
	local function round(i)
		for _, s in ipairs(SCREENS) do
			go(s)
		end
		for _, k in ipairs({ "cpu", "ko", "arcade", "train" }) do
			match(k)
			send(p1, "Leave")
			go("Main")
		end
		-- players come and go
		for n = 1, 6 do
			local p = addPlayer("Soak" .. n, 70000 + i * 10 + n)
			E.__STEP(0.3)
			send(p, "Queue", "Casual1", n)
			send(p, "PartyCreate")
			E.__STEP(0.2)
			Players.PlayerRemoving:Fire(p)
			table.remove(E.__players, table.find(E.__players, p))
			p.Parent = nil
		end
		E.__STEP(4)
	end
	round(1)
	round(2) -- (what is built once and kept is there now)
	local rows = {}
	for i = 3, 6 do
		collectgarbage("collect")
		rows[#rows + 1] = { count(E.game), handlers(), collectgarbage("count") / 1024 }
		print(string.format("SOAK|round %d|objects %d|connections %d|memory %.1f MB", i - 1, rows[#rows][1], rows[#rows][2], rows[#rows][3]))
		round(i)
	end
	flush("over and over")
elseif SOAK_PART == 2 then
	local NAMES = {}
	for name in string.gmatch(SOAK_HANDLERS, "%a+%d*") do
		table.insert(NAMES, name)
	end
	local deep = {}
	deep.Me = deep
	local JUNK = { 0, 1, 2, 3, 17, 18, -1, 1.5, 0 / 0, math.huge, -math.huge, 2 ^ 53, true, false, "", "x", "Random", "Skin", "Wheel", "Casual1", "Ranked2", "Private", "1v1", "2v2", "ko",
		"Easy", "Hard", "Up", "Down", "Free", "Premium", "InfiniteMeter", "fight", "Ranked1", string.rep("z", 40), string.rep("%", 30), "%d%s[", "\0\1\2", {}, { 1, 2 }, { Target = 0 / 0, Category = {}, Note = 5 },
		{ Target = 900, Category = "Cheating", Note = string.rep("a", 5000) }, { Keys = { Light = 5 }, Touch = { Buttons = { Light = { X = 0 / 0, Y = "a", S = {} } }, Opacity = 0 / 0 }, Shake = 0 / 0, Quality = "Ultra", Favs = { 0 / 0, "x", 1, 1 } }, deep, E.Vector3.new(1, 2, 3), E.workspace }
	local other = addPlayer("Other", 900)
	E.__STEP(1)
	local all = { p1, other }
	for i = 1, 6000 do
		local who, name = pick(all), pick(NAMES)
		local a = {}
		for k = 1, rng:NextInteger(0, 5) do
			a[k] = pick(JUNK)
		end
		Net.OnServerEvent:Fire(who, name, table.unpack(a, 1, 5))
		if i % 10 == 0 then
			E.__STEP(rng:NextNumber(0.05, 0.6))
		end
		if i % 200 == 0 then
			flush("nonsense")
		end
	end
	for _, p in ipairs(all) do
		local d = ProfileS.Get(p)
		local ok = d and d.Coins == d.Coins and d.Coins >= 0 and d.Coins < 1e7
		print("SOAK|" .. p.Name .. "|coins " .. tostring(d and d.Coins) .. "|" .. (ok and "profile fine" or "SOAK-FAIL profile"))
	end
else
	local KEYS = {}
	for _, k in ipairs({ "Return", "Escape", "Backspace", "W", "A", "S", "D", "Up", "Down", "Left", "Right", "Q", "E", "R", "F", "J", "K", "L", "Tab", "One", "Two", "Space", "ButtonA", "ButtonB", "ButtonY", "ButtonL1", "ButtonR1", "DPadDown", "DPadUp" }) do
		table.insert(KEYS, E.Enum.KeyCode[k])
	end
	local UIS = E.game:GetService("UserInputService")
	local SIZES = { { 640, 360 }, { 667, 375 }, { 932, 430 }, { 1024, 768 }, { 1920, 1080 }, { 2208, 1840 } }
	local function buttons()
		local out = {}
		local function walk(o)
			for _, c in ipairs(rawget(o, "__children")) do
				local cls = rawget(c, "ClassName")
				local vis = rawget(c, "__props").Visible
				if vis ~= false and rawget(c, "__props").Enabled ~= false then
					if cls == "TextButton" or cls == "ImageButton" then
						table.insert(out, c)
					end
					walk(c)
				end
			end
		end
		walk(p1.PlayerGui)
		return out
	end
	local foe
	for i = 1, 900 do
		local r = rng:NextNumber()
		if r < 0.4 then
			local b = buttons()
			if #b > 0 then
				local x = pick(b)
				x.MouseEnter:Fire()
				x.Activated:Fire({ KeyCode = E.Enum.KeyCode.Unknown, UserInputType = E.Enum.UserInputType.MouseButton1, Position = E.Vector3.new(5, 5, 0) }, 1)
				x.MouseButton1Click:Fire()
			end
		elseif r < 0.75 then
			local k = pick(KEYS)
			UIS.InputBegan:Fire({ KeyCode = k, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
			E.__STEP(0.05)
			UIS.InputEnded:Fire({ KeyCode = k, UserInputType = E.Enum.UserInputType.Keyboard, Position = E.Vector3.new(0, 0, 0) }, false)
		elseif r < 0.8 then
			local s = pick(SIZES)
			E.__VIEWPORT(s[1], s[2])
		elseif r < 0.84 then
			send(p1, pick({ "Leave", "VsCpu", "Arcade", "Tutorial", "Train", "Rematch", "Skip" }), rng:NextInteger(1, 17), pick({ "Hard", 3 }))
		elseif r < 0.88 then
			if foe then
				Players.PlayerRemoving:Fire(foe)
				table.remove(E.__players, table.find(E.__players, foe))
				foe.Parent = nil
				foe = nil
			else
				foe = addPlayer("Foe", 80000 + i)
				E.__STEP(0.3)
				send(foe, "Queue", "Casual1", rng:NextInteger(1, 17))
				send(p1, "Queue", "Casual1", rng:NextInteger(1, 17))
				E.__STEP(5)
			end
		elseif r < 0.92 then
			local me = p1.Character
			if me then
				me:SetAttribute("Meter", 100)
				InputS.Press("Ultimate")
				E.__STEP(0.05)
				InputS.Release("Ultimate")
			end
		end
		E.__STEP(rng:NextNumber(0.03, 0.8))
		if i % 50 == 0 then
			flush("random play, screen " .. tostring(MenuS.Current))
		end
	end
	E.__STEP(5)
	flush("random play")
	print("SOAK|random play ended on " .. tostring(MenuS.Current))
end
