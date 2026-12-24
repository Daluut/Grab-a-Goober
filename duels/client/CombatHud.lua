--[[
	COMBAT HUD  (StarterPlayerScripts.Duels.CombatHud)   the match HUD
	Across the top, mirrored for the two players: a large portrait at the far edge, facing the centre (it
	reacts to damage: steady > strained > hurt > critical, a flash and shudder on heavy hits), the fighter's
	name, a long health bar running to the centre (the bar drops first; a pale chunk behind it catches up a
	moment later; it heats up and pulses when the fighter is close to defeat), the ULTIMATE meter beneath it
	(fills smoothly, glows "READY" when full), and the two ability slots with their keys and cooldowns.
	In the centre: the round timer, round pips for both players and a pause button.
	Combo counters pop up on the attacker's side (hits + total damage, milestone callouts) and fade after.
	Every key shown comes from the player's own bindings (Input.Label).
	Match data (timer, rounds) comes from our match instance's attributes (MatchLink) the server's match controller sets:
	  DuelRoundEnd (server time the round ends, 0 = no clock), DuelRound, DuelWins1, DuelWins2, DuelRoundsToWin.
	Portrait art: DuelConfig.Art.Portraits (tools/duel_portraits.py: four faces per fighter, from the fighter's
	own idle and hurt drawings, with sweat, scratches, bruises and a bleeding cut painted on as it gets worse)
	when uploaded; until then the detailed showcase bust, with the damage shown by tint, marks and motion.

	CombatHud.Build(hud)   once, into the in-game ScreenGui
	CombatHud.Step(now, dt)   every frame
	CombatHud.OnPause(fn)   the pause button
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local MatchLink = require(script.Parent:WaitForChild("MatchLink"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Knockout = require(RS.Duels:WaitForChild("Knockout"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local Input = require(script.Parent:WaitForChild("Input"))
local PixelFx = require(script.Parent:WaitForChild("PixelFx"))
local RankView = require(script.Parent:WaitForChild("RankView"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local CombatHud = {}
local C = DuelConfig.Ui
local CB = DuelConfig.Combat
local sides = {}
local ko, tag, timer, pips, pauseFn -- (ko: true once built; the K.O. text itself is MatchScreens' banner)
local STATES = { "STEADY", "STRAINED", "HURT", "CRITICAL" }
local MILESTONES = { [5] = "NICE!", [10] = "GREAT!", [15] = "AMAZING!", [20] = "UNSTOPPABLE!" }

local keysFighter, refreshKeys -- the controls line names our own fighter's moves

-- the controls line; with a fighter, its abilities and ultimate by name ("U GALE RUSH")
function CombatHud.KeysText(fighterId)
	local L = Input.Label
	local f = fighterId and DuelConfig.Roster[fighterId]
	local kit = f and f.Kit
	local abilities = kit and string.format("%s %s   %s %s   %s ULT: %s", L("Ability1"), kit.S1Name, L("Ability2"), kit.S2Name, L("Ultimate"), kit.Ult)
		or string.format("%s %s ABILITIES   %s ULT", L("Ability1"), L("Ability2"), L("Ultimate"))
	return string.format("%s %s MOVE   %s JUMP   %s LIGHT   %s HEAVY   %s BLOCK   %s GRAB   %s DASH   %s",
		L("Left"), L("Right"), L("Jump"), L("Light"), L("Heavy"), L("Block"), L("Grab"), L("Dodge"), abilities)
end

local function bodyIn(slot)
	return MatchLink.Fighter(slot) -- only bodies in our own match instance
end
CombatHud.BodyIn = bodyIn

local function stateOf(k)
	if k > 0.6 then
		return 1
	elseif k > 0.35 then
		return 2
	elseif k > 0.15 then
		return 3
	end
	return 4
end
CombatHud.StateOf = stateOf

-- THE LOOK: the palette's names for what the bars mean
local PX = {
	Black = C.Ink, Panel = C.Coal, Track = Kit.Theme.Tone.WoodDark, White = C.Paper, Grey = C.Dim,
	Full = C.Jade, Yellow = C.Gold, Orange = C.Ember, Red = C.Red, Ult = C.Cyan,
}
CombatHud.Pixel = PX

-- a box in the pixel frame; returns it and its frame (SetEdge)
local function softBox(parent, props)
	props.BackgroundColor3 = props.BackgroundColor3 or PX.Panel
	local f = Kit.make("Frame", props, parent)
	return f, Kit.Theme.Frame(f, { Kind = "Panel" })
end

local function buildSide(top, slot)
	local right = slot == 2
	local ax = right and 1 or 0
	local s = { Slot = slot, Right = right, Shown = 1, Trail = 1, Meter = 0, State = 1, Fighter = nil, HitSeen = 0, ComboShown = 0, Ready = false }
	-- portrait (square, far edge)
	local port, portLine = softBox(top, {
		Name = "Portrait" .. slot,
		BackgroundTransparency = 0.08,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 or 0, 0.02),
		Size = UDim2.fromScale(0.1, 0.9),
	}, 12)
	s.Port, s.PortLine = port, portLine
	-- (the face is cut off by the frame; the frame itself lies outside the box)
	s.In = Kit.make("Frame", { Name = "In", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, port)
	s.PortScale = Kit.make("UIScale", { Scale = 1 }, port)
	-- damage overlays: marks (strained+), red wash (hurt+), pulse (critical)
	s.Wash = Kit.make("Frame", { Name = "Wash", BackgroundColor3 = C.Red, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, port)
	s.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, port)
	s.Marks = {}
	local marks = { { 0.22, 0.3 }, { 0.7, 0.42 }, { 0.35, 0.68 }, { 0.62, 0.2 } }
	for i, pos in ipairs(marks) do
		local mk = Kit.make("Frame", { Name = "Mark" .. i, BackgroundTransparency = 1, Position = UDim2.fromScale(pos[1], pos[2]), Size = UDim2.fromScale(0.14, 0.14), ZIndex = 4, Visible = false }, port)
		-- a short diagonal scratch, three pixels
		for j = 0, 2 do
			Kit.make("Frame", { BackgroundColor3 = Color3.fromRGB(150, 20, 30), Position = UDim2.fromScale(j / 3, j / 3), Size = UDim2.fromScale(0.34, 0.34), ZIndex = 4 }, mk)
		end
		s.Marks[i] = mk
	end
	-- a CPU opponent is always labelled CPU (a badge on its portrait)
	s.CpuTag = Kit.text(port, { Name = "CpuTag", Text = "CPU", Visible = false, TextColor3 = C.Paper, BackgroundColor3 = C.Plum, BackgroundTransparency = 0, ZIndex = 7, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 0.05 or 0.95, 0.05), Size = UDim2.fromScale(0.34, 0.16) })
	s.StateTag = Kit.text(port, { Name = "State", Text = "", TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.9, 0.13), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- the name, over the health bar
	local barX = 0.105
	s.Name = Kit.text(top, {
		Pixel = true,
		Name = "FighterName" .. slot,
		Text = "",
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.03),
		Size = UDim2.fromScale(0.2, 0.15),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	-- their rank, beside the name (online, for a player who has one)
	s.Emblem = RankView.Emblem(top, 0, { Name = "Rank" .. slot, Visible = false, ZIndex = 3 })
	-- defence callouts (PARRY! / GUARD BREAK! / THROW! / ESCAPED! / BURST!), beside the name
	s.CallPlate, s.CallSlant = Kit.Theme.Slant(top, { Name = "CallPlate" .. slot, Color = Kit.playerColor(slot), ZIndex = 3 })
	s.CallPlate.Visible = false
	s.Call = Kit.text(top, {
		ZIndex = 4,
		Name = "Call" .. slot,
		Text = "",
		TextColor3 = C.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.78),
		Size = UDim2.fromScale(0.2, 0.17),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
		TextTransparency = 1,
	})
	s.CallSeen, s.CallAt = {}, -math.huge
	-- health bar: runs from the portrait to the centre (Theme.Meter draws it; Fill and Drain keep the numbers)
	local bar = Kit.make("Frame", {
		Name = "Bar" .. slot,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.23),
		Size = UDim2.fromScale(0.335, 0.23),
	}, top)
	s.Bar = bar
	local anchor = Vector2.new(ax, 0) -- bars empty from the centre back towards the portrait
	local pos = UDim2.fromScale(right and 1 or 0, 0)
	s.Drain = Kit.make("Frame", { Name = "Drain", BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	s.Fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	s.Slant = Kit.Theme.Meter(bar, { Right = right, Layers = 2, Track = PX.Track, Slant = true })
	-- KNOCKOUT: the bar's place shows damage percent (white > gold > red) and the lives left as lanterns
	local ko = Kit.make("Frame", { Name = "Ko" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0), Size = UDim2.fromScale(0.335, 0.42) }, top)
	s.Ko = ko
	s.KoPct = Kit.text(ko, { Pixel = true, Name = "Percent", Text = "0%", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(right and 0 or 1, 0.5), Position = UDim2.fromScale(right and 0 or 1, 0.5), Size = UDim2.fromScale(0.45, 0.9), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.KoScale = Kit.make("UIScale", { Scale = 1 }, s.KoPct)
	s.Lanterns = {}
	for i = 1, DuelConfig.Knockout.Lives do
		local l = Kit.make("Frame", { Name = "Life" .. i, BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromScale(right and 1 - (i - 1) * 0.1 or (i - 1) * 0.1, 0.5), Size = UDim2.fromScale(0.07, 0.5) }, ko)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, l)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, l)
		Kit.make("Frame", { Name = "Glow", BackgroundColor3 = Color3.new(1, 1, 0.85), Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.4, 0.4) }, l)
		s.Lanterns[i] = l
	end
	s.KoShown = 0
	-- ultimate meter, in four parts
	local meter = Kit.make("Frame", {
		Name = "Meter" .. slot,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.55),
		Size = UDim2.fromScale(0.222, 0.12),
	}, top)
	s.MeterBox = meter
	s.MeterFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, BackgroundTransparency = 1, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(0, 1) }, meter)
	s.MeterSlant = Kit.Theme.Meter(meter, { Right = right, Track = PX.Track, Chunks = 4 })
	s.MeterText = Kit.text(meter, { Name = "Label", Text = "", ZIndex = 4, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.8), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- guard: a thin bar under the meter, shown only while it is not full
	local guard = Kit.make("Frame", { Name = "Guard" .. slot, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0.71), Size = UDim2.fromScale(0.222, 0.035), Visible = false }, top)
	s.Guard = guard
	s.GuardFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, guard)
	-- ability slots + ultimate key, beside the meter
	s.Slots = {}
	for i = 1, 3 do
		local x = barX + 0.2325 + (i - 1) * 0.0355
		local box = softBox(top, {
			Name = "Ability" .. i .. "_" .. slot,
			BackgroundTransparency = 0.08,
			AnchorPoint = Vector2.new(ax, 0),
			Position = UDim2.fromScale(right and 1 - x or x, 0.55),
			Size = UDim2.fromScale(0.0315, 0.4),
		})
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
		local cd = Kit.make("Frame", { Name = "Cooldown", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 4 }, box)
		cd.BackgroundTransparency = 1 -- (the numbers; what is seen are the tiles below)
		-- the cooldown: 16 dark tiles that go away one by one, clockwise from the top
		local tiles = {}
		for ty = 0, 3 do
			for tx = 0, 3 do
				local a = math.atan2(tx - 1.5, 1.5 - ty)
				table.insert(tiles, { At = a < 0 and a + 2 * math.pi or a, F = Kit.make("Frame", { Name = "Tile", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, Visible = false, Position = UDim2.fromScale(tx / 4, ty / 4), Size = UDim2.fromScale(0.25, 0.25), ZIndex = 4 }, box) })
			end
		end
		table.sort(tiles, function(a, b)
			return a.At < b.At
		end)
		local left = Kit.text(box, { Name = "Left", Text = "", ZIndex = 5, Position = UDim2.fromScale(0, 0.2), Size = UDim2.fromScale(1, 0.55) })
		Kit.make("UIStroke", { Color = C.Ink }, left)
		local flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = C.Paper, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, box)
		-- its key, as a keycap on the lower edge
		local key = Kit.text(box, { Name = "Key", Text = "", TextColor3 = C.Ink, BackgroundColor3 = C.Paper, BackgroundTransparency = 0, ZIndex = 6, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromScale(1.1, 0.3) })
		Kit.Theme.Frame(key, { Kind = "Raised", Thin = true })
		s.Slots[i] = { Box = box, Cd = cd, Key = key, Tiles = tiles, Left = left, Flash = flash, On = 0, Icon = nil, Kind = nil }
	end
	-- combo counter (beside the attacker's side, under the HUD)
	s.Combo = Kit.make("Frame", { Name = "Combo" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 0.985 or 0.015, 1.35), Size = UDim2.fromScale(0.2, 1.1) }, top)
	s.ComboScale = Kit.make("UIScale", { Scale = 1 }, s.Combo)
	s.ComboHits = Kit.text(s.Combo, { Pixel = true, Name = "Hits", Text = "", TextColor3 = C.Gold, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 0.5), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboDmg = Kit.text(s.Combo, { Name = "Damage", Text = "", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.52), Size = UDim2.fromScale(0.8, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboPlate, s.ComboSlant = Kit.Theme.Slant(s.Combo, { Name = "CalloutPlate", Color = C.Red, ZIndex = 1 })
	s.ComboPlate.Visible = false
	s.ComboCall = Kit.text(s.Combo, { ZIndex = 2, Name = "Callout", Text = "", TextColor3 = C.Cyan, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.76), Size = UDim2.fromScale(0.9, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- fight text: fixed sizes, worked out from the longest thing each label ever says
	for t, n in pairs({ [s.CpuTag] = 3, [s.StateTag] = 8, [s.Name] = 8, [s.Call] = 12, [s.KoPct] = 4, [s.ComboHits] = 7, [s.ComboDmg] = 7, [s.ComboCall] = 12 }) do
		Kit.fixed(t, n)
	end
	Kit.fixed(s.MeterText)
	for i = 1, 3 do
		Kit.fixed(s.Slots[i].Key)
	end
	return s
end

function CombatHud.Build(hud)
	sides = {}
	-- the top strip keeps its shape on any screen: full width, height from the width
	local top = Kit.make("Frame", { Name = "Top", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromScale(0.97, 0.2) }, hud)
	-- a dark plate behind the strip that fades downward, so the HUD reads over bright scenery
	local plate = Kit.make("Frame", { Name = "Plate", ZIndex = 0, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(-0.03, -0.15), Size = UDim2.fromScale(1.06, 1.45) }, top)
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.55, 0.62), NumberSequenceKeypoint.new(1, 1) }) }, plate)
	for slot = 1, 2 do
		sides[slot] = buildSide(top, slot)
	end
	-- 2V2: each side's second fighter (slots 3 and 4) gets a slim bar under the strip: name and health
	CombatHud.Partners = {}
	for slot = 3, 4 do
		local right = slot == 4
		local f = Kit.make("Frame", { Name = "Partner" .. slot, Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(right and 1 or 0, 0),
			Position = UDim2.fromScale(right and 0.895 or 0.105, 1.04), Size = UDim2.fromScale(0.26, 0.36) }, top)
		local neon = Kit.playerColor(DuelConfig.TeamOf(slot))
		Kit.make("Frame", { Name = "Rule", BackgroundColor3 = neon, BorderSizePixel = 0, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 1 or 0, 0), Size = UDim2.fromScale(0.012, 1) }, f)
		local name = Kit.text(f, { Name = "Who", Text = "", TextColor3 = neon, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.08), Size = UDim2.fromScale(0.92, 0.38), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local back = Kit.make("Frame", { Name = "Back", BackgroundColor3 = PX.Track, BorderSizePixel = 0, Position = UDim2.fromScale(0.04, 0.56), Size = UDim2.fromScale(0.92, 0.3) }, f)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = neon, BorderSizePixel = 0, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 1 or 0, 0), Size = UDim2.fromScale(1, 1) }, back)
		back.BackgroundTransparency, fill.BackgroundTransparency = 1, 1
		local slant = Kit.Theme.Meter(back, { Right = right })
		local dot = Kit.make("Frame", { Name = "Ready", BackgroundColor3 = C.Gold, Visible = false }, f) -- their ultimate is ready
		Kit.Theme.Frame(dot, { Kind = "Raised", Thin = true })
		local face = Kit.make("Frame", { Name = "Face", BackgroundColor3 = C.Plum, ClipsDescendants = true, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 1.02 or -0.02, 0), Size = UDim2.fromScale(0.3, 1) }, f)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, face)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 6 }, face)
		Kit.fixed(name)
		-- a skull over the face of a fighter who is out
		local skull = Kit.make("Frame", { Name = "Skull", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), ZIndex = 9 }, face)
		for _, q in ipairs({ { 1, 0, 6, 5, C.Paper }, { 0, 1, 8, 3, C.Paper }, { 2, 5, 4, 2, C.Paper }, { 1, 2, 2, 2, C.Ink }, { 5, 2, 2, 2, C.Ink }, { 3, 4, 1, 1, C.Ink }, { 3, 6, 1, 1, C.Ink } }) do
			Kit.make("Frame", { Name = "Bone", BackgroundColor3 = q[5], Position = UDim2.fromScale(q[1] / 8, q[2] / 8), Size = UDim2.fromScale(q[3] / 8, q[4] / 8), ZIndex = 9 }, skull)
		end
		CombatHud.Partners[slot] = { Skull = skull, Frame = f, Who = name, Fill = fill, Slant = slant, Dot = dot, Neon = neon, Face = face, Right = right }
	end
	-- centre: timer, round pips, pause
	local clock = softBox(top, { Name = "Clock", BackgroundTransparency = 0.08, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.02), Size = UDim2.fromScale(0.068, 0.6) })
	timer = Kit.text(clock, { Pixel = true, Name = "Timer", Text = "--", TextColor3 = PX.White, Position = UDim2.fromScale(0.1, 0.1), Size = UDim2.fromScale(0.8, 0.54) })
	CombatHud.ClockPad = Kit.make("UIPadding", { Name = "Shake" }, timer)
	CombatHud.RoundText = Kit.text(clock, { Name = "Round", Text = "", TextColor3 = PX.Grey, Position = UDim2.fromScale(0.08, 0.72), Size = UDim2.fromScale(0.84, 0.17) })
	Kit.make("UIStroke", { Color = C.Ink }, CombatHud.RoundText)
	Kit.fixed(timer, 2)
	Kit.fixed(CombatHud.RoundText)
	pips = {}
	for slot = 1, 2 do
		pips[slot] = {}
		for i = 1, 2 do
			local x = slot == 1 and (0.5 - 0.048 - (i - 1) * 0.014) or (0.5 + 0.048 + (i - 1) * 0.014)
			local p = Kit.make("Frame", { Name = "Pip" .. slot .. "_" .. i, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.06), Size = UDim2.fromScale(0.0095, 0.09) }, top)
			local ring = Kit.make("Frame", { Name = "Ring", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, p)
			ring:SetAttribute("Pix", true)
			Kit.Theme.Frame(p, { Kind = "Raised" }) -- a paper lantern, lit gold when a round is won
			Kit.make("Frame", { Name = "Glow", BackgroundColor3 = PX.White, BackgroundTransparency = 0.3, Visible = false, Position = UDim2.fromScale(0.34, 0.28), Size = UDim2.fromScale(0.34, 0.45) }, p)
			pips[slot][i] = p
		end
	end
	local pause = Kit.make("TextButton", { Name = "Btn_PAUSE", Text = "", AutoButtonColor = true, BackgroundColor3 = PX.Panel, BackgroundTransparency = 0.08, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.71), Size = UDim2.fromScale(0.03, 0.29) }, top)
	Kit.make("UIStroke", { Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pause)
	Kit.icon(pause, "Pause", PX.White, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7) })
	pause.Activated:Connect(function()
		if pauseFn then
			pauseFn()
		end
	end)
	-- (no K.O. text here: the round-end banner in MatchScreens says K.O. with its thick black outline)
	ko = true
	tag = Kit.text(top, {
		Name = "TrainingTag",
		Text = "",
		Visible = false,
		TextColor3 = C.Cyan,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -30),
		Size = UDim2.new(0.7, 0, 0, 12),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	CombatHud.Keys = Kit.text(top, {
		Name = "Keys",
		Text = "",
		TextColor3 = C.Paper,
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(0.7, 0, 0, 12),
	})
	local function keys()
		local L = Input.Label
		CombatHud.Keys.Text = CombatHud.KeysText(keysFighter)
		for _, s in ipairs(sides) do
			s.Slots[1].Key.Text = L("Ability1")
			s.Slots[2].Key.Text = L("Ability2")
			s.Slots[3].Key.Text = L("Ultimate")
		end
	end
	refreshKeys = keys
	keys()
	Input.OnChanged(keys)
	tag.Text = "TRAINING   PAUSE FOR RESET, CPU MODE AND CPU LEVEL"
	Kit.fixed(tag)
	Kit.fixed(CombatHud.Keys)
end

function CombatHud.OnPause(fn)
	pauseFn = fn
end

-- the damage-state faces (DuelConfig.Art.Portraits), once uploaded. With a fighter: nil if the uploaded sheet
-- is older than that fighter (Portraits.Stale), so a new fighter shows their own art, never the old face.
-- (skin: the skin the body wears; its faces come from Portraits.SkinId)
local function portraitArt(n, skin)
	local P = DuelConfig.Art.Portraits
	local id = DuelConfig.PortraitSheet(n, skin)
	return id and P or nil, id
end
CombatHud.PortraitArt = portraitArt

local function showFace(s, state)
	local P = portraitArt(s.Fighter, s.Skin)
	if not (P and s.Face) then
		return
	end
	local i = (s.Fighter or 1) - 1
	local col = (i % P.PerRow) * 4 + state - 1
	local off = Vector2.new(col * P.Cell, math.floor(i / P.PerRow) * P.Cell)
	if s.Right then -- facing the centre: drawn mirrored (a negative rect width)
		s.Face.ImageRectOffset = off + Vector2.new(P.Cell, 0)
		s.Face.ImageRectSize = Vector2.new(-P.Cell, P.Cell)
	else
		s.Face.ImageRectOffset = off
		s.Face.ImageRectSize = Vector2.new(P.Cell, P.Cell)
	end
	-- whole-number scale, the nearest that fills the box (its edge is cut by the frame: art pixels all the same width)
	local raw = s.In.AbsoluteSize.Y / P.Cell
	Kit.pixelPlace(s.Face, P.Cell, P.Cell, { Scale = raw >= 0.75 and math.floor(raw + 0.5) or 0.5, Pos = UDim2.fromScale(0.5, 0.5), Anchor = Vector2.new(0.5, 0.5) })
	s.FaceState = state
end

local function setFighter(s, n, skin)
	s.Fighter, s.Skin = n, skin
	local P, sheet = portraitArt(n, skin)
	if P then
		if not s.Face then
			s.Face = Kit.make("ImageLabel", { Name = "DrawnFace", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, Image = "rbxassetid://" .. tostring(sheet), Size = UDim2.fromScale(1, 1), ZIndex = 2 }, s.In)
		end
		s.Face.Visible = true
		s.Face.Image = "rbxassetid://" .. tostring(sheet)
		showFace(s, s.State or 1)
		if s.Art then
			s.Art.Label.Visible = false
		end
	elseif s.Face then
		s.Face.Visible = false
	end
	if P then
		-- the drawn faces replace the bust
	elseif s.Art then
		FighterArt.Set(s.Art, n, skin)
	else
		s.Art = FighterArt.Sprite(s.In, n, { Name = "Face", ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, "bust", false)
		FighterArt.Set(s.Art, n, skin) -- (in their skin's colours)
	end
	if s.Art and not P then
		s.Art.Label.Visible = true
		s.Art.Flip = s.Right -- facing the centre
		s.Art.Still = false
	end
	local r = DuelConfig.Roster[n]
	local accent = r and r.Accent or C.Paper
	s.PortLine.SetEdge(Kit.playerColor(s.Slot))
	s.MeterFill.BackgroundColor3 = PX.Ult
	-- ability icons for this kit
	for i = 1, 3 do
		local kind = i == 3 and "Star" or (Moves.Icon((Moves.Special(n, i))))
		local sl = s.Slots[i]
		if sl.Kind ~= kind then
			if sl.Icon then
				sl.Icon:Destroy()
			end
			sl.Icon = Kit.icon(sl.Box, kind, i == 3 and C.Gold or accent, { Position = UDim2.fromScale(0.14, 0.08), Size = UDim2.fromScale(0.72, 0.72), ZIndex = 3 })
			sl.Kind = kind
		end
	end
end

-- callouts by the attribute that marks the moment; when two land together the earlier one in the list wins
CombatHud.Calls = {
	{ "BurstAt", "BURST!" }, { "GuardBreakAt", "GUARD BREAK!" }, { "ParryAt", "PARRY!" }, { "CounterAt", "COUNTER!" },
	{ "PunishAt", "PUNISH!" }, { "ThrowAt", "GRAB!" }, { "TechAt", "BREAK!" }, { "FirstHitAt", "FIRST HIT!" },
}
local CALLS = CombatHud.Calls

-- one ability's cooldown: share = how much of it is left. Touched only when a tile or the number changes
local function coolSlot(sl, share, left)
	sl.Cd.Size = UDim2.fromScale(1, share)
	local on = math.ceil(share * #sl.Tiles - 1e-4)
	if on ~= sl.On then
		if on == 0 and sl.On > 0 then -- ready again
			Kit.anim(0.25, function(t)
				sl.Flash.BackgroundTransparency = Kit.flash(0.2 + 0.8 * t)
			end)
		end
		sl.On = on
		for i, tile in ipairs(sl.Tiles) do
			tile.F.Visible = i > #sl.Tiles - on
		end
	end
	local n = left > 0 and tostring(math.ceil(left)) or ""
	if sl.Left.Text ~= n then
		sl.Left.Text = n
	end
end

-- a slanted plate right behind a short word (letters px UI pixels wide), as long as the word; big screens only
local function plateFor(plate, slant, word, px)
	local see = word.TextTransparency
	plate.Visible = word.Text ~= "" and see < 1 and not Kit.Compact()
	word.TextColor3 = plate.Visible and C.Paper or C.Gold
	if not plate.Visible then
		return
	end
	local u = Kit.Theme.U
	local a, b, p = word.AbsolutePosition, word.AbsoluteSize, plate.Parent.AbsolutePosition
	local w, al = #word.Text * px * u + 24 * u, word.TextXAlignment
	local x = al == Enum.TextXAlignment.Center and (b.X - w) / 2 or al == Enum.TextXAlignment.Right and b.X - w + 12 * u or -12 * u
	plate.AnchorPoint = Vector2.zero
	plate.Position = UDim2.fromOffset(a.X - p.X + x, a.Y - p.Y - 4 * u)
	plate.Size = UDim2.fromOffset(w, b.Y + 7 * u)
	slant.Set(nil, see)
end

-- grabs and perfect blocks of this match, counted from the marks the server puts on the bodies (for the results)
CombatHud.Tally = { { Grabs = 0, Blocks = 0 }, { Grabs = 0, Blocks = 0 } }
local tallied, tallySeen
local function tally(tnow)
	local id = tostring(MatchLink.Id()) .. ":" .. tostring(MatchLink.Get("DuelMatchId", 0))
	if tallied ~= id then
		tallied, tallySeen = id, {}
		for i = 1, 2 do
			CombatHud.Tally[i] = { Grabs = 0, Blocks = 0 }
		end
	end
	for slot = 1, 4 do
		local m = bodyIn(slot)
		for key, attr in pairs({ Grabs = "ThrowAt", Blocks = "ParryAt" }) do
			local at = m and m:GetAttribute(attr) or 0
			if at > (tallySeen[slot .. key] or 0) then
				tallySeen[slot .. key] = at
				if tnow - at < 1 then
					CombatHud.Tally[DuelConfig.TeamOf(slot)][key] += 1
				end
			end
		end
	end
end

local function stepSide(s, m, now, dt, tnow)
	local n = m:GetAttribute("FighterId") or 1
	local skin = m:GetAttribute("Skin")
	skin = (skin ~= nil and skin ~= "") and skin or nil
	if s.Fighter ~= n or s.Skin ~= skin then
		setFighter(s, n, skin) -- the fighter, in the skin they wear
	end
	local r = DuelConfig.Roster[n]
	s.Name.Text = r and r.Name or "?"
	s.CpuTag.Visible = m:GetAttribute("Partner") == true
	s.Name.TextColor3 = Kit.playerColor(s.Slot) -- (the same colour as the tag and the ring under them)
	local tier = 0
	if MatchLink.Get("Kind", "") == "online" and not Kit.Compact() then
		local owner = game:GetService("Players"):GetPlayerFromCharacter(m)
		tier = owner and RankView.Decode(owner:GetAttribute((MatchLink.Get("Size", 2) or 2) > 2 and "RankTwo" or "RankOne")) or 0
	end
	s.Emblem.Visible = tier > 0
	if tier > 0 then
		RankView.Set(s.Emblem, tier)
		local u = Kit.Theme.U
		local x = (62 + #s.Name.Text * 8 + 5) * u
		s.Emblem.AnchorPoint = Vector2.new(s.Right and 1 or 0, 0)
		s.Emblem.Position, s.Emblem.Size = UDim2.new(s.Right and 1 or 0, s.Right and -x or x, 0, 4 * u), UDim2.fromOffset(14 * u, 14 * u)
	end
	local max = m:GetAttribute("MaxHealth") or CB.MaxHealth
	local k = math.clamp((m:GetAttribute("Health") or max) / max, 0, 1)
	local isKo = MatchLink.Get("DuelRules") == "Knockout"
	s.Ko.Visible, s.Bar.Visible = isKo, not isKo
	if isKo then
		local pct = math.floor(m:GetAttribute("Percent") or 0)
		if pct ~= s.KoShown then
			if pct > s.KoShown then -- the number jumps when it grows
				Kit.anim(0.18, function(t)
					s.KoScale.Scale = 1 + 0.35 * (1 - t)
				end)
			end
			s.KoShown = pct
		end
		s.KoPct.Text = pct .. "%"
		s.KoPct.TextColor3 = Knockout.Heat(pct)
		local lives = MatchLink.Get("DuelLives" .. s.Slot, DuelConfig.Knockout.Lives)
		for i, l in ipairs(s.Lanterns) do
			l.BackgroundColor3 = i <= lives and C.Gold or C.Coal
			l.Glow.Visible = i <= lives
		end
		-- the portrait wears the damage the same way: hot = hurt
		k = math.clamp(1 - pct / 160, 0.05, 1)
	end
	-- the bar slides down quickly; the pale chunk waits, then catches up slowly
	if k < s.Shown then
		s.Shown = math.max(k, s.Shown - dt * 1.6)
		s.HurtAt = now
	else
		s.Shown = k
	end
	if s.Shown >= s.Trail then
		s.Trail = s.Shown
	elseif now - (s.HurtAt or 0) > 0.45 then
		s.Trail = math.max(s.Shown, s.Trail - dt * 0.5)
	end
	s.Fill.Size = UDim2.fromScale(s.Shown, 1)
	s.Drain.Size = UDim2.fromScale(s.Trail, 1)
	-- the bar heats up: green, gold, ember; under a quarter it is red and pulses
	local hot = k > 0.5 and PX.Full or (k > 0.35 and PX.Yellow or (k > 0.25 and PX.Orange or PX.Red))
	if k <= 0.25 and k > 0 and math.floor(now * 5) % 2 == 0 then
		hot = PX.Orange
	end
	s.Fill.BackgroundColor3 = hot
	s.Slant:Draw({ { s.Trail, PX.White }, { s.Shown, hot } })
	-- portrait condition
	local state = stateOf(k)
	if state ~= s.State then
		s.State = state
		s.StateTag.Text = state > 1 and STATES[state] or ""
		s.StateTag.TextColor3 = state >= 3 and C.Red or C.Gold
		-- (no size pop: a scaled portrait would draw its art pixels at uneven widths)
	end
	local drawn = portraitArt(n, s.Skin) ~= nil -- the faces have their damage drawn in: no overlay marks or label
	s.StateTag.Visible = not drawn
	if drawn then
		showFace(s, state) -- every frame: also re-placed on whole pixels when the screen changes
	end
	for i, mk in ipairs(s.Marks) do
		mk.Visible = not drawn and state >= 2 and i <= (state == 2 and 1 or state == 3 and 3 or 4)
	end
	local tint = ({ Color3.new(1, 1, 1), Color3.fromRGB(245, 232, 226), Color3.fromRGB(235, 200, 196), Color3.fromRGB(225, 170, 170) })[state]
	if s.Art then
		s.Art.Label.ImageColor3 = tint
	end
	if drawn then -- the face shows it; only a light red pulse at the very end
		s.Wash.BackgroundTransparency = state == 4 and (0.82 + 0.12 * math.sin(now * 6)) or 1
	else
		s.Wash.BackgroundTransparency = state == 4 and (0.65 + 0.2 * math.sin(now * 6)) or (state == 3 and 0.85 or 1)
	end
	-- heavy hits: the portrait flashes and shudders
	local hitAt = m:GetAttribute("HitAt") or 0
	if hitAt > s.HitSeen then
		s.HitSeen = hitAt
		local heavy = (m:GetAttribute("LastDamage") or 0) >= 9
		s.Flash.BackgroundTransparency = Kit.flash(heavy and 0.2 or 0.6)
		s.ShakeUntil = now + (heavy and 0.3 or 0.12)
	end
	s.Flash.BackgroundTransparency = math.min(1, s.Flash.BackgroundTransparency + dt * 5)
	local shake = (s.ShakeUntil or 0) > now and (math.floor(now * 50) % 2 == 0 and 3 or -3) or 0
	-- (pushed from wherever its layout put it, and back)
	if shake ~= 0 then
		s.PortAt = s.PortAt or s.Port.Position
		s.Port.Position = s.PortAt + UDim2.fromOffset(shake, 0)
	elseif s.PortAt then
		s.Port.Position = s.PortAt
		s.PortAt = nil
	end
	-- meter
	local meter = math.clamp((m:GetAttribute("Meter") or 0) / CB.MeterMax, 0, 1)
	s.Meter += (meter - s.Meter) * math.min(1, dt * 8)
	s.MeterFill.Size = UDim2.fromScale(s.Meter, 1)
	local ready = meter >= 1
	if ready and not s.Ready then
		PixelFx.Play(s.MeterBox, "Lantern", C.Gold, { Fps = 12, ZIndex = 6 }).Box.Size = UDim2.fromScale(0.3, 5)
	end
	s.Ready = ready
	s.MeterText.Text = ready and "READY" or ""
	local blink = math.floor(now * 4) % 2 == 0
	s.MeterText.TextColor3 = blink and PX.Yellow or PX.White
	s.MeterFill.BackgroundColor3 = ready and PX.Yellow or PX.Ult
	s.MeterSlant:Draw({ { s.Meter, s.MeterFill.BackgroundColor3 } })
	s.MeterSlant:Edge(ready and blink and PX.Yellow or PX.Black)
	-- guard
	local gmax = CB.Guard.Max
	local gk = math.clamp((m:GetAttribute("Guard") or gmax) / gmax, 0, 1)
	s.Guard.Visible = gk < 1
	s.GuardFill.Size = UDim2.fromScale(gk, 1)
	s.GuardFill.BackgroundColor3 = gk < 0.3 and C.Red or C.Cyan
	-- defence callouts: the newest event wins
	local best, bestAt
	for _, c in ipairs(CALLS) do
		local attr = c[1]
		local at = m:GetAttribute(attr) or 0
		if at > (s.CallSeen[attr] or 0) then
			s.CallSeen[attr] = at
			if tnow - at < 1 and (not bestAt or at > bestAt + 0.001) then
				best, bestAt = c[2], at
			end
		end
	end
	if best then
		s.Call.Text = best
		s.CallAt = now
		s.CallSlant.Set(Kit.Theme.Fill(Kit.playerColor(s.Slot)), 0)
	end
	-- (a stamp in the middle of their half, gone after 0.6 s; a phone has the words alone, beside the name)
	s.Call.TextTransparency = math.clamp((now - s.CallAt - 0.45) / 0.15, 0, 1)
	plateFor(s.CallPlate, s.CallSlant, s.Call, 16)
	s.Call.TextStrokeTransparency = s.Call.TextTransparency
	-- abilities: the dark cover shrinks as the cooldown runs out
	for i = 1, 2 do
		local name = Moves.Special(n, i)
		local cdTotal = (Moves.Get(name) or {}).Cooldown or 1
		local left = math.max(0, (m:GetAttribute("Cd" .. i) or 0) - tnow)
		coolSlot(s.Slots[i], math.clamp(left / cdTotal, 0, 1), left)
	end
	coolSlot(s.Slots[3], 1 - meter, 0)
	-- combo counter
	local combo = m:GetAttribute("Combo") or 0
	local comboAge = tnow - (m:GetAttribute("ComboAt") or -math.huge)
	local line = Moves.Cine(m:GetAttribute("CineOf") or "") -- (an ultimate's scene counts its own damage)
	local inScene = line ~= nil and tnow - (m:GetAttribute("CineAt") or 0) < line.Len + 1.5
	if combo >= 2 and comboAge < 1.4 and not inScene then
		s.Combo.Visible = true
		if combo ~= s.ComboShown then
			s.ComboShown = combo
			s.ComboHits.Text = combo .. " HITS"
			Kit.anim(0.18, function(t)
				s.ComboScale.Scale = 1.25 - 0.25 * t
			end)
			local call
			for at, txt in pairs(MILESTONES) do
				if combo >= at and (not call or at > call[1]) then
					call = { at, txt }
				end
			end
			s.ComboCall.Text = call and call[2] or ""
		end
		s.ComboDmg.Text = (m:GetAttribute("ComboDamage") or 0) .. " DMG"
		local fade = math.clamp((comboAge - 0.9) / 0.5, 0, 1)
		s.ComboHits.TextTransparency, s.ComboDmg.TextTransparency, s.ComboCall.TextTransparency = fade, fade, fade
		s.ComboHits.TextStrokeTransparency, s.ComboDmg.TextStrokeTransparency, s.ComboCall.TextStrokeTransparency = fade, fade, fade
		plateFor(s.ComboPlate, s.ComboSlant, s.ComboCall, 8)
	else
		s.Combo.Visible = false
		s.ComboShown = 0
	end
end

function CombatHud.Step(now, dt)
	dt = dt or 1 / 60
	local tnow = DuelConfig.Now()
	local lp = game:GetService("Players").LocalPlayer
	local mine = lp and bodyIn(lp:GetAttribute("Slot") or 0)
	tally(tnow)
	local mineId = mine and mine:GetAttribute("FighterId") or nil
	if mineId ~= keysFighter then
		keysFighter = mineId
		if refreshKeys then
			refreshKeys()
		end
	end
	-- 2V2: on your own side the big bar is always you, and the slim one your teammate
	local mySlot = lp and lp:GetAttribute("Slot") or 0
	local function shown(slot)
		if mySlot > 2 and DuelConfig.TeamOf(slot) == DuelConfig.TeamOf(mySlot) then
			return slot > 2 and slot - 2 or slot + 2
		end
		return slot
	end
	for slot, pr in pairs(CombatHud.Partners or {}) do
		local m = bodyIn(shown(slot))
		pr.Frame.Visible = m ~= nil
		if m then
			local f = DuelConfig.Roster[m:GetAttribute("FighterId") or 1]
			local hp, max = math.max(0, m:GetAttribute("Health") or 0), m:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth
			local share = max > 0 and hp / max or 0
			local down = hp <= 0
			local id, skin = m:GetAttribute("FighterId") or 1, m:GetAttribute("Skin")
			if not pr.Art then
				pr.Art = FighterArt.Sprite(pr.Face, id, { Name = "Art", Size = UDim2.fromScale(1, 1) }, "face", false)
				pr.Art.Fill = true
			end
			if pr.Id ~= id or pr.Skin ~= skin then
				pr.Id, pr.Skin = id, skin
				FighterArt.Set(pr.Art, id, skin)
				pr.Art.Flip = pr.Right
			end
			pr.Art.Label.ImageColor3 = down and Color3.fromRGB(90, 80, 100) or Color3.new(1, 1, 1)
			pr.Neon = Kit.playerColor(DuelConfig.TeamOf(slot))
			pr.Who.Text = (f and f.Name or "") .. (m:GetAttribute("Partner") and "  CPU" or "") .. (down and "  K.O." or "")
			pr.Fill.Size = UDim2.fromScale(share, 1)
			pr.Fill.BackgroundColor3 = share > 0.5 and PX.Full or (share > 0.25 and PX.Yellow or PX.Red)
			pr.Who.TextColor3 = down and C.Dim or C.Paper
			pr.Skull.Visible = down
			pr.Dot.Visible = not down and (m:GetAttribute("Meter") or 0) >= CB.MeterMax
			pr.Slant:Draw({ { share, pr.Fill.BackgroundColor3 } })
		end
	end
	local partner = false
	for slot, s in ipairs(sides) do
		local m = bodyIn(shown(slot))
		for _, o in ipairs({ s.Port, s.Bar, s.MeterBox, s.Name, s.Slots[1].Box, s.Slots[2].Box, s.Slots[3].Box }) do
			o.Visible = m ~= nil
		end
		-- (abilities: only your own, in your corner; a touch screen has them on its buttons)
		local own = m ~= nil and m == mine and not Kit.TouchOnly()
		for i = 1, 3 do
			s.Slots[i].Box.Visible = own
		end
		if m then
			stepSide(s, m, now, dt, tnow)
			if m:GetAttribute("Partner") and not m:GetAttribute("Cpu") then
				partner = true
			end
		else
			s.Combo.Visible = false
		end
	end
	-- match clock and rounds (set by the server's match controller)
	if timer then
		local roundEnd = MatchLink.Get("DuelRoundEnd") or 0
		if roundEnd > 0 then
			local held = math.max(0, (MatchLink.Get("DuelHoldUntil") or 0) - tnow) -- (an ultimate scene stops the clock)
			local left = math.max(0, math.ceil(roundEnd - tnow - held))
			timer.Text = tostring(left)
			if left ~= CombatHud.Left then -- the last seconds are counted out loud
				CombatHud.Left = left
				if left > 0 and left <= 5 and MatchLink.Get("DuelPhase") == "fight" then
					UISound.Play("Tick")
				end
			end
			-- the last ten seconds: red, and the digits shake one pixel
			local shake = left <= 10 and left > 0 and not Kit.ReduceMotion and MatchLink.Get("DuelPhase") == "fight" and math.floor(now * 12) % 2 == 0
			CombatHud.ClockPad.PaddingLeft = UDim.new(0, shake and 2 * Kit.Theme.Px() or 0)
			timer.TextColor3 = left <= 10 and (math.floor(now * 4) % 2 == 0 and PX.Red or PX.White) or PX.White
		else
			timer.Text = "--"
			timer.TextColor3 = C.Paper
		end
		local need = MatchLink.Get("DuelRoundsToWin") or 2
		for slot = 1, 2 do
			local wins = MatchLink.Get("DuelWins" .. slot) or 0
			for i, p in ipairs(pips[slot]) do
				p.Visible = i <= need
				if i <= wins and p:GetAttribute("Lit") == false then -- the round's lantern lights
					PixelFx.Play(p, "Lantern", PX.Yellow, { Fps = 12, ZIndex = p.ZIndex + 2 }).Box.Size = UDim2.fromScale(4, 4)
					UISound.Play("Lantern")
				end
				p:SetAttribute("Lit", i <= wins)
				p.BackgroundColor3 = i <= wins and PX.Yellow or PX.Track
				p.Glow.Visible = i <= wins
			end
		end
		local round = MatchLink.Get("DuelRound") or 0
		CombatHud.RoundText.Text = (roundEnd > 0 and round > 0) and ((Kit.Compact() and "RD " or "ROUND ") .. round) or ""
	end
	if ko then
		tag.Visible = partner and not CombatHud.Touch and (game:GetService("Players").LocalPlayer:GetAttribute("TutStep") or 0) == 0
	end
end

return CombatHud
