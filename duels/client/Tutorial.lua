--[[
	TUTORIAL  (StarterPlayerScripts.Duels.Tutorial)   the TutorialController
	Thirteen lessons played in the arena against a training dummy, each one: a short objective, the keys to press
	(always the player's own bindings, read from Input), a checklist that ticks as the game sees you do it,
	"GOOD!" feedback on each tick, and "LESSON COMPLETE" before the next one. What it watches is what the
	server decided (hits, combos, blocks, the ultimate landing), so a lesson is passed by really doing it.
	  1 MOVEMENT   2 JUMPING   3 LIGHT AND HEAVY   4 GROUND COMBOS   5 BLOCK AND DODGE   6 LAUNCHERS AND AIR
	  7 ABILITY 1   8 ABILITY 2   9 ULTIMATE   10 STANCES   11 THROWS   12 PARRY   13 PRACTICE FIGHT
	The dummy changes per lesson (stands still, swings at you, fights back) through Net "PartnerMode".
	PAUSE offers RESTART LESSON, SKIP LESSON and LEAVE TUTORIAL.

	Tutorial.Build(hud, router, net)   Tutorial.Start(fighter)   Tutorial.Stop()   Tutorial.Step(now)
	Tutorial.Restart()   Tutorial.Skip()   Tutorial.Active -> bool   Tutorial.Lesson -> number
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Input = require(script.Parent:WaitForChild("Input"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local Tutorial = { Active = false, Lesson = 1 }
local C = DuelConfig.Ui
local net, router, ui
local ev -- what the player has done this lesson
local watch -- last seen attribute values
local doneAt -- when the lesson's goals were all met

local function key(a)
	return "[" .. Input.Label(a) .. "]"
end

local function myBody()
	return Players.LocalPlayer.Character
end

local function dummy()
	for _, m in ipairs(MatchLink.Fighters()) do
		if m:GetAttribute("Partner") then
			return m
		end
	end
	return nil
end

local function specialName(slot)
	local me = myBody()
	local fid = me and me:GetAttribute("FighterId") or 1
	local _, name = Moves.Special(fid, slot)
	return name, Moves.Special(fid, slot)
end

-- each goal: label, how many, and which counter in ev
Tutorial.Lessons = {
	{ Title = "MOVEMENT", Mode = "stand", Text = function()
		return "Walk with " .. key("Left") .. " and " .. key("Right") .. ". Tap a direction twice to RUN. Hold " .. key("Down") .. " to crouch."
	end, Goals = { { "WALK LEFT", 1, "WalkL" }, { "WALK RIGHT", 1, "WalkR" }, { "RUN", 1, "Run" }, { "CROUCH", 1, "Crouch" } } },
	{ Title = "JUMPING", Mode = "stand", Text = function()
		return "Press " .. key("Jump") .. " to jump: hold it for a full jump, tap it for a short hop. Steer in the air with " .. key("Left") .. " " .. key("Right") .. "."
	end, Goals = { { "JUMP", 3, "Jumps" }, { "MOVE IN THE AIR", 1, "AirMove" } } },
	{ Title = "LIGHT AND HEAVY", Mode = "stand", Text = function()
		return key("Light") .. " is a fast light attack. " .. key("Heavy") .. " is a slower heavy hit that launches. Hit the dummy with both."
	end, Goals = { { "LAND A LIGHT ATTACK", 2, "LightHits" }, { "LAND A HEAVY ATTACK", 1, "HeavyHits" } } },
	{ Title = "GROUND COMBOS", Mode = "stand", Text = function()
		return "Press " .. key("Light") .. " again as each hit lands: three lights chain into a finisher. Then end a string with " .. key("Heavy") .. ". Hold " .. key("Down") .. " and press " .. key("Light") .. " to sweep low. Mix them up: the same hit over and over does less."
	end, Goals = { { "3-HIT COMBO", 1, "Combo3" }, { "LIGHTS INTO HEAVY", 1, "LightHeavy" } } },
	{ Title = "BLOCK AND DODGE", Mode = "swing", Text = function()
		return "The dummy swings now. Hold " .. key("Block") .. " to guard (you only take a scratch). Press " .. key("Dodge") .. " to dash through an attack."
	end, Goals = { { "BLOCK A HIT", 2, "Blocks" }, { "DODGE", 2, "Dodges" } } },
	{ Title = "LAUNCHERS AND AIR COMBOS", Mode = "stand", Text = function()
		return "Hit with " .. key("Heavy") .. " to launch, jump straight after them with " .. key("Jump") .. ", then hit in the air with " .. key("Light") .. ". " .. key("Heavy") .. " in the air slams them down."
	end, Goals = { { "LAUNCH THEM", 1, "Launches" }, { "HIT THEM IN THE AIR", 2, "AirHits" } } },
	{ Title = "ABILITY 1", Mode = "stand", Text = function()
		local name = specialName(1)
		return "Press " .. key("Ability1") .. " for " .. name .. ". Abilities hit hard but have a cooldown (the dark cover on its HUD slot)."
	end, Goals = { { "LAND ABILITY 1", 2, "S1Hits" } } },
	{ Title = "ABILITY 2", Mode = "stand", Text = function()
		local name = specialName(2)
		return "Press " .. key("Ability2") .. " for " .. name .. ". Cancel a light string into an ability for a combo."
	end, Goals = { { "LAND ABILITY 2", 2, "S2Hits" } } },
	{ Title = "ULTIMATE", Mode = "stand", Text = function()
		return "Hits fill the meter under your health. When it reads ULTIMATE READY, get close and press " .. key("Ultimate") .. ". (Training fills it for you after a moment.)"
	end, Goals = { { "LAND YOUR ULTIMATE", 1, "Ults" } } },
	{ Title = "STANCES", Mode = "stand", Text = function()
		local me = myBody()
		local sd = me and DuelConfig.StanceOf(me:GetAttribute("FighterId"))
		local names = sd and (sd.A .. " and " .. sd.B) or "two stances"
		return "Every fighter has two stances: " .. names .. ". Press " .. key("Stance") .. " on the ground to switch. Stance B trades a little of one thing for another: watch the badge by your name."
	end, Goals = { { "SWITCH STANCE", 2, "Stances" }, { "HIT IN STANCE B", 2, "BHits" } } },
	{ Title = "THROWS", Mode = "block", Text = function()
		return "The dummy hides behind its guard. Walk up close and press " .. key("Light") .. " while holding " .. key("Block") .. " to THROW: it goes through any guard. (Thrown yourself? Press " .. key("Light") .. " at once to escape.)"
	end, Goals = { { "THROW THE DUMMY", 2, "Throws" } } },
	{ Title = "PARRY", Mode = "swing", Text = function()
		return "Press " .. key("Block") .. " just before a hit lands to PARRY it: no damage, a little meter, and the attacker reels. Tap it too early and you are open for a moment. Last: " .. key("Burst") .. " while being comboed BURSTS free, once a match, for half your meter."
	end, Goals = { { "PARRY A HIT", 1, "Parries" } } },
	{ Title = "PRACTICE FIGHT", Mode = "fight", Text = function()
		return "Put it all together: the dummy fights back now. Knock it out!"
	end, Goals = { { "WIN THE FIGHT", 1, "Kos" } } },
}

function Tutorial.Build(hud, r, remote)
	router, net = r, remote
	ui = {}
	local box = Kit.panel(hud, { Name = "Tutorial", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.fromScale(0.5, 0.2), ZIndex = 12 })
	ui.Box = box
	ui.Head = Kit.text(box, { Name = "Head", Text = "", TextColor3 = C.Gold, ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.94, 0.14) })
	ui.Text = Kit.text(box, { Name = "Objective", Text = "", TextScaled = true, TextWrapped = true, ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.03, 0.28), Size = UDim2.fromScale(0.94, 0.32) })
	ui.Goals = {}
	for i = 1, 4 do
		local g = Kit.text(box, { Name = "Goal" .. i, Text = "", ZIndex = 13, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03 + ((i - 1) % 2) * 0.48, 0.64 + math.floor((i - 1) / 2) * 0.16), Size = UDim2.fromScale(0.46, 0.12) })
		ui.Goals[i] = g
	end
	ui.Pop = Kit.text(hud, { Name = "TutorialPop", Text = "", Visible = false, TextColor3 = C.Gold, ZIndex = 14, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.09), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.PopScale = Kit.make("UIScale", { Scale = 1 }, ui.Pop)
	Input.OnChanged(function()
		if Tutorial.Active then
			ui.Text.Text = Tutorial.Lessons[Tutorial.Lesson].Text()
		end
	end)
end

local function pop(text, color)
	ui.Pop.Text = text
	ui.Pop.TextColor3 = color or C.Gold
	ui.Pop.Visible = true
	Kit.anim(0.25, function(t)
		ui.PopScale.Scale = 1.6 - 0.6 * t
	end)
	task.delay(0.9, function()
		if ui.Pop.Text == text then
			ui.Pop.Visible = false
		end
	end)
end

local function begin(n)
	Tutorial.Lesson = n
	ev = {}
	watch = nil
	doneAt = nil
	local L = Tutorial.Lessons[n]
	ui.Head.Text = string.format("LESSON %d/%d  %s", n, #Tutorial.Lessons, L.Title)
	ui.Text.Text = L.Text()
	net:FireServer("PartnerMode", L.Mode)
	net:FireServer("Reset")
	pop("LESSON " .. n .. ": " .. L.Title, C.Paper)
end

function Tutorial.Start(fighter)
	Tutorial.Active = true
	ui.Box.Visible = true
	net:FireServer("Tutorial", fighter or 1)
	task.delay(0.5, function()
		if Tutorial.Active then
			begin(1)
		end
	end)
	ev = {}
end

function Tutorial.Stop()
	Tutorial.Active = false
	if ui then
		ui.Box.Visible = false
		ui.Pop.Visible = false
	end
end

function Tutorial.Restart()
	if Tutorial.Active then
		begin(Tutorial.Lesson)
	end
end

function Tutorial.Skip()
	if Tutorial.Active then
		if Tutorial.Lesson < #Tutorial.Lessons then
			begin(Tutorial.Lesson + 1)
		else
			Tutorial.Finish()
		end
	end
end

function Tutorial.Finish()
	net:FireServer("TutorialDone") -- the server pays the tutorial reward once
	require(script.Parent:WaitForChild("GroupPrompt")).Want("Tutorial") -- then Roblox's join-group window
	pop("TUTORIAL COMPLETE!", C.Gold)
	UISound.Play("Confirm")
	ui.Head.Text = "TUTORIAL COMPLETE"
	ui.Text.Text = "You know everything. Try VS CPU from PLAY, or keep practising here. PAUSE > LEAVE TUTORIAL to go back."
	for _, g in ipairs(ui.Goals) do
		g.Text = ""
	end
	Tutorial.Lesson = #Tutorial.Lessons + 1
end

local function add(k, n)
	ev[k] = (ev[k] or 0) + (n or 1)
end

-- read what happened since the last frame
local function observe(dt)
	local me, dm = myBody(), dummy()
	if not (me and dm) then
		return
	end
	local root = me:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local w = watch or {}
	local v = root.AssemblyLinearVelocity
	local grounded = root.Position.Y - DuelConfig.RootHeight() <= DuelConfig.Arena.FloorY + 0.2
	local mv = Input.Move()
	if grounded and mv < 0 and math.abs(v.X) > 2 then
		add("WalkLT", dt)
	end
	if grounded and mv > 0 and math.abs(v.X) > 2 then
		add("WalkRT", dt)
	end
	if (ev.WalkLT or 0) > 0.4 then
		ev.WalkL = 1
	end
	if (ev.WalkRT or 0) > 0.4 then
		ev.WalkR = 1
	end
	if math.abs(v.X) > DuelConfig.Move.WalkSpeed + 2 and grounded and (me:GetAttribute("Action") or "") == "" then
		add("RunT", dt)
		if ev.RunT > 0.3 then
			ev.Run = 1
		end
	end
	if me:GetAttribute("Crouch") then
		add("CrouchT", dt)
		if ev.CrouchT > 0.3 then
			ev.Crouch = 1
		end
	end
	if v.Y > 10 and not w.Rising then
		add("Jumps")
	end
	w.Rising = v.Y > 10
	if not grounded and math.abs(v.X) > 3 then
		add("AirT", dt)
		if ev.AirT > 0.25 then
			ev.AirMove = 1
		end
	end
	-- hits on the dummy, by the move we were doing
	local hit = dm:GetAttribute("HitAt") or 0
	if watch and hit > (w.Hit or 0) and (dm:GetAttribute("BlockedAt") or 0) < hit - 0.01 then
		local move = me:GetAttribute("Move") or ""
		local m = Moves.Get(move)
		if m and m.Light then
			add("LightHits")
			if m.Air then
				add("AirHits")
			end
		end
		if m and m.Heavy then
			add("HeavyHits")
			if move == "Launch" then
				add("Launches")
			else
				add("AirHits")
			end
			if (me:GetAttribute("Combo") or 0) >= 2 then
				ev.LightHeavy = 1
			end
		end
		local fid = me:GetAttribute("FighterId") or 1
		if move == Moves.Special(fid, 1) then
			add("S1Hits")
		end
		if move == Moves.Special(fid, 2) then
			add("S2Hits")
		end
		if me:GetAttribute("Stance") == "B" then
			add("BHits")
		end
		pop("GOOD!", C.Cyan)
	end
	w.Hit = hit
	local sAt = me:GetAttribute("StanceAt") or 0
	if watch and sAt > (w.StanceAt or 0) then
		add("Stances")
	end
	w.StanceAt = sAt
	if (me:GetAttribute("Combo") or 0) >= 3 then
		ev.Combo3 = 1
	end
	local blocked = me:GetAttribute("BlockedAt") or 0
	if watch and blocked > (w.Blocked or 0) then
		add("Blocks")
		pop("BLOCKED!", C.Cyan)
	end
	w.Blocked = blocked
	local thrown = me:GetAttribute("ThrowAt") or 0
	if watch and thrown > (w.Thrown or 0) then
		add("Throws")
		pop("THROW!", C.Gold)
	end
	w.Thrown = thrown
	local parried = me:GetAttribute("ParryAt") or 0
	if watch and parried > (w.Parried or 0) then
		add("Parries")
		pop("PARRY!", C.Gold)
	end
	w.Parried = parried
	local act = me:GetAttribute("Action")
	if act == "dodge" and w.Act ~= "dodge" then
		add("Dodges")
	end
	w.Act = act
	local ult = me:GetAttribute("UltHitAt") or 0
	if watch and ult > (w.Ult or 0) then
		add("Ults")
	end
	w.Ult = ult
	local dact = dm:GetAttribute("Action")
	if dact == "ko" and w.DAct ~= "ko" and watch then
		add("Kos")
	end
	w.DAct = dact
	watch = w
end

function Tutorial.Step(now, dt)
	if not Tutorial.Active or not ui or Tutorial.Lesson > #Tutorial.Lessons or not ev then
		return
	end
	observe(math.min(dt or 1 / 60, 0.1))
	local L = Tutorial.Lessons[Tutorial.Lesson]
	local all = true
	for i, g in ipairs(ui.Goals) do
		local goal = L.Goals[i]
		if goal then
			local have = math.min(math.floor(ev[goal[3]] or 0), goal[2])
			local done = have >= goal[2]
			g.Text = (done and "[X] " or "[ ] ") .. goal[1] .. (goal[2] > 1 and (" " .. have .. "/" .. goal[2]) or "")
			g.TextColor3 = done and C.Gold or C.Paper
			all = all and done
		else
			g.Text = ""
		end
	end
	if all and not doneAt then
		doneAt = now
		pop("LESSON COMPLETE!", C.Gold)
		UISound.Play("Confirm")
	elseif doneAt and now - doneAt > 1.6 then
		Tutorial.Skip()
	end
end

return Tutorial
