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

-- a hard pixel frame: dark outer edge, coloured inner line
local function pixelBox(parent, props, inner)
	local f = Kit.make("Frame", props, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, f)
	local line = Kit.make("UIStroke", { Name = "Inner", Color = inner or C.Paper, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Kit.make("Frame", { Name = "InnerBox", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4) }, f))
	return f, line
end

-- shrine fittings: lacquer red and old gold, like the gates and lanterns on the stages
local LACQUER, LACQUER_DARK, BRASS, WOOD = Color3.fromRGB(176, 40, 46), Color3.fromRGB(70, 14, 24), Color3.fromRGB(222, 182, 92), Color3.fromRGB(34, 20, 18)

-- PIXEL SHADING: hard-edged bands of colour instead of smooth gradients, the way a pixel artist shades a
-- bar (a highlight row, the base, a shadow row). stepped({ { upTo, color }, ... }) -> ColorSequence
local function stepped(bands)
	local kps, from = {}, 0
	for i, b in ipairs(bands) do
		table.insert(kps, ColorSequenceKeypoint.new(from, b[2]))
		local to = i == #bands and 1 or b[1]
		table.insert(kps, ColorSequenceKeypoint.new(math.max(from, to - (i == #bands and 0 or 0.001)), b[2]))
		from = to
	end
	return ColorSequence.new(kps)
end
CombatHud.Stepped = stepped
CombatHud.Lacquer, CombatHud.Brass = LACQUER, BRASS

-- gold studs on the four corners of a framed box (outside its clip, so they sit on the frame)
local function studs(f, size)
	local holder = Kit.make("Frame", { Name = "Studs", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8 }, f.Parent)
	holder.AnchorPoint, holder.Position, holder.Size = f.AnchorPoint, f.Position, f.Size
	for i, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
		local st = Kit.make("Frame", { Name = "Stud" .. i, BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(size, size), ZIndex = 8 }, holder)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 1 }, st)
		Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.fromRGB(255, 244, 200), Size = UDim2.fromOffset(math.max(1, size // 3), math.max(1, size // 3)), ZIndex = 8 }, st)
	end
	return holder
end

local function buildSide(top, slot)
	local right = slot == 2
	local ax = right and 1 or 0
	local s = { Slot = slot, Right = right, Shown = 1, Trail = 1, Meter = 0, State = 1, Fighter = nil, HitSeen = 0, ComboShown = 0, Ready = false }
	-- portrait (square, far edge)
	local port, portLine = pixelBox(top, {
		Name = "Portrait" .. slot,
		BackgroundColor3 = C.Navy,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 or 0, 0),
		Size = UDim2.fromScale(0.1, 1),
		ClipsDescendants = true,
	})
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, port)
	Kit.make("UIGradient", { Rotation = 90, Color = stepped({ { 0.25, Color3.fromRGB(92, 50, 36) }, { 0.55, Color3.fromRGB(53, 34, 44) }, { 0.8, Color3.fromRGB(30, 20, 40) }, { 1, Color3.fromRGB(18, 12, 26) } }) }, port)
	-- a lacquered mat behind the portrait, peeking out as a red border
	local mat = Kit.make("Frame", { Name = "PortMat", BackgroundColor3 = LACQUER, AnchorPoint = port.AnchorPoint, Position = UDim2.new(port.Position.X.Scale, right and 4 or -4, 0, -4), Size = UDim2.new(0.1, 8, 1, 8), ZIndex = 0 }, top)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, mat)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, mat)
	Kit.make("UIGradient", { Rotation = 90, Color = stepped({ { 0.5, LACQUER }, { 0.8, LACQUER:Lerp(LACQUER_DARK, 0.5) }, { 1, LACQUER_DARK } }) }, mat)
	s.PortMat = mat
	s.Port, s.PortLine = port, portLine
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
	s.CpuTag = Kit.text(port, { Name = "CpuTag", Text = "CPU", Visible = false, TextColor3 = C.Paper, BackgroundColor3 = C.Plum, BackgroundTransparency = 0, ZIndex = 7, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 0.04 or 0.96, 0.04), Size = UDim2.fromScale(0.42, 0.16) })
	s.StateTag = Kit.text(port, { Name = "State", Text = "", TextColor3 = C.Paper, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.9, 0.13), ZIndex = 6, TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- name plate under the bar area
	local barX = 0.105
	s.Name = Kit.text(top, {
		Name = "FighterName" .. slot,
		Text = "",
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.64),
		Size = UDim2.fromScale(0.09, 0.17),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
	})
	-- defence callouts (PARRY! / GUARD BREAK! / THROW! / ESCAPED! / BURST!), beside the name
	s.Call = Kit.text(top, {
		Name = "Call" .. slot,
		Text = "",
		TextColor3 = C.Gold,
		TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX - 0.21 or barX + 0.21, 0.82),
		Size = UDim2.fromScale(0.2, 0.16),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = C.Ink,
		TextTransparency = 1,
	})
	s.CallSeen, s.CallAt = {}, -math.huge
	-- health bar: runs from the portrait to the centre
	local bar, barLine = pixelBox(top, {
		Name = "Bar" .. slot,
		BackgroundColor3 = C.Ink,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.08),
		Size = UDim2.fromScale(0.335, 0.3),
		ClipsDescendants = true,
	})
	s.Bar, s.BarLine = bar, barLine
	bar.BackgroundColor3 = WOOD
	-- a lacquered rail the bar is set into, with brass end caps (the inner end is a little tab)
	local rail = Kit.make("Frame", { Name = "Rail", BackgroundColor3 = LACQUER, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(right and 1 - barX or barX, right and 7 or -7, 0.23, 0), Size = UDim2.new(0.335, 14, 0.3, 12), ZIndex = 0 }, top)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, rail)
	Kit.make("UIGradient", { Rotation = 90, Color = stepped({ { 0.2, Color3.fromRGB(232, 92, 70) }, { 0.65, LACQUER }, { 1, LACQUER_DARK } }) }, rail)
	for e = 0, 1 do
		local cap = Kit.make("Frame", { Name = "Cap" .. (e + 1), BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(e, 0.5), Size = UDim2.new(0, 9, 1, 8), ZIndex = 2 }, rail)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, cap)
		Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.fromRGB(255, 244, 200), Size = UDim2.new(0, 2, 1, 0), ZIndex = 2 }, cap)
	end
	s.Rail = rail
	local anchor = Vector2.new(ax, 0) -- bars empty from the centre back towards the portrait
	local pos = UDim2.fromScale(right and 1 or 0, 0)
	s.Drain = Kit.make("Frame", { Name = "Drain", BackgroundColor3 = Color3.fromRGB(255, 236, 200), AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	s.Fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, bar)
	-- the fill in three hard bands (light top row, base, shadow), whatever colour the health makes it
	s.FillGrad = Kit.make("UIGradient", { Rotation = 90, Color = stepped({ { 0.22, Color3.new(1, 1, 1) }, { 0.7, Color3.fromRGB(226, 218, 206) }, { 1, Color3.fromRGB(170, 158, 150) } }) }, s.Fill)
	Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, 0.12), Size = UDim2.fromScale(1, 0.14) }, s.Fill)
	-- a dark ink seam across the fill, like the beam lines on the gates
	Kit.make("Frame", { Name = "Seam", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }, bar)
	-- cells every 10 % (an ink gap the full height of the bar, so the health reads as chunky blocks)
	for i = 1, 9 do
		Kit.make("Frame", { Name = "Notch", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Position = UDim2.new(i / 10, -1, 0, 0), Size = UDim2.new(0, 2, 1, 0), ZIndex = 3 }, bar)
	end
	-- KNOCKOUT: the bar's place shows damage percent (white > gold > red) and the lives left as lanterns
	local ko = Kit.make("Frame", { Name = "Ko" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0), Size = UDim2.fromScale(0.335, 0.42) }, top)
	s.Ko = ko
	s.KoPct = Kit.text(ko, { Name = "Percent", Text = "0%", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(right and 0 or 1, 0.5), Position = UDim2.fromScale(right and 0 or 1, 0.5), Size = UDim2.fromScale(0.45, 0.9), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.KoScale = Kit.make("UIScale", { Scale = 1 }, s.KoPct)
	s.Lanterns = {}
	for i = 1, DuelConfig.Knockout.Lives do
		local l = Kit.make("Frame", { Name = "Life" .. i, BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromScale(right and 1 - (i - 1) * 0.1 or (i - 1) * 0.1, 0.5), Size = UDim2.fromScale(0.07, 0.5) }, ko)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, l)
		Kit.make("Frame", { Name = "Glow", BackgroundColor3 = Color3.new(1, 1, 0.85), Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.4, 0.4) }, l)
		s.Lanterns[i] = l
	end
	s.KoShown = 0
	-- ultimate meter
	local meter, meterLine = pixelBox(top, {
		Name = "Meter" .. slot,
		BackgroundColor3 = C.Ink,
		AnchorPoint = Vector2.new(ax, 0),
		Position = UDim2.fromScale(right and 1 - barX or barX, 0.43),
		Size = UDim2.fromScale(0.22, 0.15),
		ClipsDescendants = true,
	}, Color3.fromRGB(120, 84, 52))
	s.MeterBox, s.MeterLine = meter, meterLine
	meter.BackgroundColor3 = WOOD
	s.MeterStuds = studs(meter, 5)
	s.MeterFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(0, 1) }, meter)
	for i = 1, 3 do
		Kit.make("Frame", { Name = "Seg", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(i / 4, 0), Size = UDim2.new(0, 2, 1, 0), ZIndex = 3 }, meter)
	end
	s.MeterText = Kit.text(meter, { Name = "Label", Text = "", ZIndex = 4, Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.8), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- guard: a thin bar under the meter, shown only while it is not full
	local guard = Kit.make("Frame", { Name = "Guard" .. slot, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 1 - barX or barX, 0.6), Size = UDim2.fromScale(0.22, 0.04), Visible = false }, top)
	s.Guard = guard
	s.GuardFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Cyan, AnchorPoint = anchor, Position = pos, Size = UDim2.fromScale(1, 1) }, guard)
	-- ability slots + ultimate key, beside the meter
	s.Slots = {}
	for i = 1, 3 do
		local x = barX + 0.228 + (i - 1) * 0.036
		local box = pixelBox(top, {
			Name = "Ability" .. i .. "_" .. slot,
			BackgroundColor3 = WOOD,
			AnchorPoint = Vector2.new(ax, 0),
			Position = UDim2.fromScale(right and 1 - x or x, 0.43),
			Size = UDim2.fromScale(0.03, 0.4),
		}, Color3.fromRGB(120, 84, 52))
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
		local cd = Kit.make("Frame", { Name = "Cooldown", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 4 }, box)
		local key = Kit.text(box, { Name = "Key", Text = "", ZIndex = 5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1.05, 1.08), Size = UDim2.fromScale(0.55, 0.35), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		s.Slots[i] = { Box = box, Cd = cd, Key = key, Icon = nil, Kind = nil }
	end
	-- combo counter (beside the attacker's side, under the HUD)
	s.Combo = Kit.make("Frame", { Name = "Combo" .. slot, BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(right and 0.97 or 0.03, 1.35), Size = UDim2.fromScale(0.2, 1.1) }, top)
	s.ComboScale = Kit.make("UIScale", { Scale = 1 }, s.Combo)
	s.ComboHits = Kit.text(s.Combo, { Name = "Hits", Text = "", TextColor3 = C.Gold, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 0.5), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboDmg = Kit.text(s.Combo, { Name = "Damage", Text = "", TextColor3 = C.Paper, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.52), Size = UDim2.fromScale(0.8, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	s.ComboCall = Kit.text(s.Combo, { Name = "Callout", Text = "", TextColor3 = C.Cyan, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.76), Size = UDim2.fromScale(0.9, 0.22), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	-- fight text: fixed sizes, worked out from the longest thing each label ever says
	for t, n in pairs({ [s.CpuTag] = 3, [s.StateTag] = 8, [s.Name] = 6, [s.Call] = 12, [s.KoPct] = 4, [s.ComboHits] = 7, [s.ComboDmg] = 7, [s.ComboCall] = 12 }) do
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
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 9.5 }, top)
	-- a dark plate behind the strip that fades downward, so the HUD reads over bright scenery
	local plate = Kit.make("Frame", { Name = "Plate", ZIndex = 0, BackgroundColor3 = Color3.fromRGB(20, 13, 28), Position = UDim2.fromScale(-0.03, -0.15), Size = UDim2.fromScale(1.06, 1.45) }, top)
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }) }, plate)
	for slot = 1, 2 do
		sides[slot] = buildSide(top, slot)
	end
	-- 2V2: each side's second fighter (slots 3 and 4) gets a slim bar under the strip: name and health
	CombatHud.Partners = {}
	for slot = 3, 4 do
		local right = slot == 4
		local f = Kit.make("Frame", { Name = "Partner" .. slot, Visible = false, BackgroundColor3 = Color3.fromRGB(20, 13, 28), BackgroundTransparency = 0.15, AnchorPoint = Vector2.new(right and 1 or 0, 0),
			Position = UDim2.fromScale(right and 0.895 or 0.105, 1.04), Size = UDim2.fromScale(0.26, 0.36) }, top)
		local neon = Kit.playerColor(DuelConfig.TeamOf(slot))
		Kit.make("Frame", { Name = "Rule", BackgroundColor3 = neon, BorderSizePixel = 0, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 1 or 0, 0), Size = UDim2.fromScale(0.012, 1) }, f)
		local name = Kit.text(f, { Name = "Who", Text = "", TextColor3 = neon, TextXAlignment = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.08), Size = UDim2.fromScale(0.92, 0.38), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
		local back = Kit.make("Frame", { Name = "Back", BackgroundColor3 = Color3.fromRGB(59, 33, 28), BorderSizePixel = 0, Position = UDim2.fromScale(0.04, 0.56), Size = UDim2.fromScale(0.92, 0.3) }, f)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = neon, BorderSizePixel = 0, AnchorPoint = Vector2.new(right and 1 or 0, 0), Position = UDim2.fromScale(right and 1 or 0, 0), Size = UDim2.fromScale(1, 1) }, back)
		back.BackgroundTransparency, fill.BackgroundTransparency = 1, 1
		local slant = Kit.Theme.Meter(back, { Right = right, Lean = 0.6, Edge = Color3.fromRGB(20, 13, 28) })
		local face = Kit.make("Frame", { Name = "Face", BackgroundColor3 = Color3.fromRGB(53, 34, 44), ClipsDescendants = true, AnchorPoint = Vector2.new(right and 0 or 1, 0), Position = UDim2.fromScale(right and 1.02 or -0.02, 0), Size = UDim2.fromScale(0.3, 1) }, f)
		Kit.make("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height }, face)
		Kit.make("UIStroke", { Color = neon, Thickness = 2 }, face)
		Kit.fixed(name)
		CombatHud.Partners[slot] = { Frame = f, Who = name, Fill = fill, Slant = slant, Neon = neon, Face = face, Right = right }
	end
	-- centre: timer, round pips, pause
	-- the clock is a paper lantern: lacquer body, brass cap and base, ink ribs
	local clock = pixelBox(top, { Name = "Clock", BackgroundColor3 = LACQUER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.04), Size = UDim2.fromScale(0.07, 0.58) }, Color3.fromRGB(255, 150, 90))
	Kit.make("UIGradient", { Rotation = 0, Color = stepped({ { 0.15, LACQUER_DARK }, { 0.32, LACQUER }, { 0.68, Color3.fromRGB(214, 70, 56) }, { 0.85, LACQUER }, { 1, LACQUER_DARK } }) }, clock)
	for k, y in ipairs({ 0.33, 0.66 }) do
		Kit.make("Frame", { Name = "Rib" .. k, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.6, Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 1), ZIndex = 1 }, clock)
	end
	for k, y in ipairs({ 0.04, 0.62 }) do
		local cap = Kit.make("Frame", { Name = k == 1 and "LanternCap" or "LanternBase", BackgroundColor3 = BRASS, AnchorPoint = Vector2.new(0.5, k == 1 and 1 or 0), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(0.082, 0, 0, 6), ZIndex = 3 }, top)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 2 }, cap)
	end
	timer = Kit.text(clock, { Name = "Timer", Text = "--", TextColor3 = Color3.fromRGB(255, 240, 210), TextStrokeTransparency = 0, TextStrokeColor3 = LACQUER_DARK, Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.8, 0.6) })
	CombatHud.RoundText = Kit.text(clock, { Name = "Round", Text = "", TextColor3 = BRASS, TextStrokeTransparency = 0, TextStrokeColor3 = LACQUER_DARK, Position = UDim2.fromScale(0.08, 0.72), Size = UDim2.fromScale(0.84, 0.18) })
	Kit.fixed(timer, 2)
	Kit.fixed(CombatHud.RoundText)
	pips = {}
	for slot = 1, 2 do
		pips[slot] = {}
		for i = 1, 2 do
			local x = slot == 1 and (0.5 - 0.045 - (i - 1) * 0.016) or (0.5 + 0.045 + (i - 1) * 0.016)
			local p = Kit.make("Frame", { Name = "Pip" .. slot .. "_" .. i, BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.12), Size = UDim2.fromScale(0.012, 0.12) }, top)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, p)
			Kit.make("UIStroke", { Name = "Ring", Color = C.Dim, Thickness = 2 }, p)
			p.Rotation = 45 -- small lacquer diamonds, lit gold when a round is won
			pips[slot][i] = p
		end
	end
	local pause = Kit.make("TextButton", { Name = "Btn_PAUSE", Text = "", AutoButtonColor = true, BackgroundColor3 = WOOD, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.03, 0.3) }, top)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, pause)
	Kit.make("UIStroke", { Color = BRASS, Thickness = 2 }, pause)
	Kit.icon(pause, "Pause", Color3.fromRGB(255, 240, 210), { Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	pause.Activated:Connect(function()
		if pauseFn then
			pauseFn()
		end
	end)
	-- (no K.O. text here: the round-end banner in MatchScreens says K.O. with its thick black outline)
	ko = true
	tag = Kit.text(hud, {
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
	CombatHud.Keys = Kit.text(hud, {
		Name = "Keys",
		Text = "",
		TextColor3 = C.Paper,
		TextTransparency = 0.25,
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
	CombatHud.Restyle(top)
end

-- THE LOOK THE HUD WEARS (docs/ui/04_hud.png): flat colours from a small palette, hard dark edges, slanted
-- stepped bars that lean towards the clock, round lanterns, a wooden clock; no gradients, glows or scanlines.
-- The pieces built above stay the same, so every readout works as before; this only dresses them.
local PX = {
	Black = Color3.fromRGB(20, 13, 28),
	Panel = Color3.fromRGB(35, 22, 32),
	Track = Color3.fromRGB(59, 33, 28),
	White = Color3.fromRGB(246, 235, 210),
	Grey = Color3.fromRGB(139, 133, 148),
	Yellow = Color3.fromRGB(246, 196, 72),
	Orange = Color3.fromRGB(252, 140, 36),
	Red = Color3.fromRGB(232, 36, 52),
	Ult = Color3.fromRGB(92, 196, 255),
}
CombatHud.Pixel = PX

-- a flat box with the 8-bit frame: a white inner line two pixels wide inside a black edge
local function pxFrame(f, fill, line)
	f.BackgroundColor3 = fill
	f.BackgroundTransparency = 0
	for _, g in ipairs(f:GetChildren()) do
		if g:IsA("UIGradient") or g.Name == "Scanlines" then
			g:Destroy()
		end
	end
	local edge = f:FindFirstChild("Edge")
	if edge then
		edge.Color, edge.Thickness = PX.Black, 3
	end
	local inner = f:FindFirstChild("InnerBox")
	local l = inner and inner:FindFirstChild("Inner")
	if l then
		l.Color, l.Thickness = line or PX.White, 2
	end
end

function CombatHud.Restyle(top)
	-- no strip behind the HUD: the boxes carry their own black edges, so they read over any stage
	local plate = top:FindFirstChild("Plate")
	if plate then
		for _, g in ipairs(plate:GetChildren()) do
			if g:IsA("UIGradient") then
				g:Destroy()
			end
		end
		plate.BackgroundTransparency = 1
	end
	-- no shrine fittings: the lacquer mats, rails, brass caps and studs go; no gradients anywhere (flat colour)
	for _, d in ipairs(top:GetDescendants()) do
		if d:IsA("UIGradient") then
			d:Destroy()
		elseif d.Name == "LanternCap" or d.Name == "LanternBase" or d.Name == "Studs" or d.Name:match("^Rib%d") or d.Name == "Seam" or d.Name == "Shine" then
			d.Visible = false
		end
	end
	for _, s in ipairs(sides) do
		s.Rail.Visible, s.PortMat.Visible = false, false
		if s.MeterStuds then
			s.MeterStuds.Visible = false
		end
		pxFrame(s.Port, PX.Panel)
		-- health: a slanted bar on dark wood; the chunk just lost shows pale, then catches up (Theme.Meter draws
		-- it; Fill and Drain keep the numbers)
		for _, n in ipairs(s.Bar:GetChildren()) do
			if n.Name == "Notch" or n:IsA("UIStroke") or n.Name == "InnerBox" then
				n:Destroy()
			end
		end
		s.FillGrad = nil
		s.Bar.ClipsDescendants = false
		s.Bar.BackgroundTransparency, s.Fill.BackgroundTransparency, s.Drain.BackgroundTransparency = 1, 1, 1
		s.Slant = Kit.Theme.Meter(s.Bar, { Right = s.Right, Lean = 0.6, Layers = 2, Track = PX.Track, Edge = PX.Black })
		-- the meter the same way, in four parts
		for _, n in ipairs(s.MeterBox:GetChildren()) do
			if n.Name == "Seg" then
				n.BackgroundTransparency = 0.35
			elseif n.Name == "Edge" or n.Name == "InnerBox" then
				n:Destroy()
			end
		end
		s.MeterBox.ClipsDescendants = false
		s.MeterBox.BackgroundTransparency, s.MeterFill.BackgroundTransparency = 1, 1
		s.MeterSlant = Kit.Theme.Meter(s.MeterBox, { Right = s.Right, Lean = 0.6, Track = PX.Track, Edge = PX.Black })
		for _, sl in ipairs(s.Slots) do
			pxFrame(sl.Box, PX.Panel)
		end
		s.Guard.BackgroundColor3 = PX.Black
	end
	-- the clock: a wooden plaque, a gold line and cream digits, the round under it; the rounds won are lanterns
	local clock = top:FindFirstChild("Clock")
	if clock then
		pxFrame(clock, PX.Track, C.Gold)
		timer.TextStrokeColor3 = PX.Black
		CombatHud.RoundText.TextColor3 = PX.Yellow
		CombatHud.RoundText.TextStrokeColor3 = PX.Black
	end
	for slot = 1, 2 do
		for _, p in ipairs(pips[slot]) do
			p.Rotation = 0
			for k = 0, 1 do -- a gold cap and foot: a small paper lantern
				Kit.make("Frame", { Name = "Cap" .. k, BackgroundColor3 = Kit.Theme.Tone.GoldDark, AnchorPoint = Vector2.new(0.5, k == 0 and 1 or 0), Position = UDim2.fromScale(0.5, k), Size = UDim2.new(0.7, 0, 0.22, 0), ZIndex = p.ZIndex }, p)
			end
			Kit.make("Frame", { Name = "Glow", BackgroundColor3 = PX.White, Visible = false, Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.4, 0.5), ZIndex = p.ZIndex }, p)
		end
	end
	local pause = top:FindFirstChild("Btn_PAUSE")
	if pause then
		pause.BackgroundColor3 = PX.Black
		local st = pause:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color, st.Thickness = PX.White, 2
		end
	end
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
	-- whole-number scale in the portrait box (art pixels all the same width)
	Kit.pixelPlace(s.Face, P.Cell, P.Cell, { Box = UDim2.fromScale(1, 1), Pos = UDim2.fromScale(0.5, 0.5), Anchor = Vector2.new(0.5, 0.5) })
	s.FaceState = state
end

local function setFighter(s, n, skin)
	s.Fighter, s.Skin = n, skin
	local P, sheet = portraitArt(n, skin)
	if P then
		if not s.Face then
			s.Face = Kit.make("ImageLabel", { Name = "DrawnFace", BackgroundTransparency = 1, ResampleMode = Enum.ResamplerMode.Pixelated, Image = "rbxassetid://" .. tostring(sheet), Size = UDim2.fromScale(1, 1), ZIndex = 2 }, s.Port)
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
		s.Art = FighterArt.Sprite(s.Port, n, { Name = "Face", ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, "bust", false)
		FighterArt.Set(s.Art, n, skin) -- (in their skin's colours)
	end
	if s.Art and not P then
		s.Art.Label.Visible = true
		s.Art.Flip = s.Right -- facing the centre
		s.Art.Still = false
	end
	local r = DuelConfig.Roster[n]
	local accent = r and r.Accent or C.Paper
	s.PortLine.Color = PX.White
	s.MeterFill.BackgroundColor3 = PX.Ult
	-- ability icons for this kit
	for i = 1, 3 do
		local kind = i == 3 and "Star" or (Moves.Icon((Moves.Special(n, i))))
		local sl = s.Slots[i]
		if sl.Kind ~= kind then
			if sl.Icon then
				sl.Icon:Destroy()
			end
			sl.Icon = Kit.icon(sl.Box, kind, i == 3 and C.Gold or accent, { Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7), ZIndex = 3 })
			for _, px in ipairs(sl.Icon:GetChildren()) do
				if px:IsA("GuiObject") then
					px.ZIndex = 3
				end
			end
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
	-- full health is yellow, then orange, then red; the last sliver blinks
	local hot = k > 0.5 and PX.Yellow or (k > 0.25 and PX.Orange or PX.Red)
	if k <= 0.15 and k > 0 and math.floor(now * 6) % 2 == 0 then
		hot = PX.White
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
		Kit.anim(0.4, function(t)
			s.MeterLine.Thickness = 2 + 4 * (1 - t)
		end)
	end
	s.Ready = ready
	s.MeterText.Text = ready and (Kit.Compact() and "READY" or "ULTIMATE READY") or ""
	local blink = math.floor(now * 4) % 2 == 0
	s.MeterText.TextColor3 = blink and PX.Yellow or PX.White
	s.MeterFill.BackgroundColor3 = ready and (blink and PX.Yellow or PX.Red) or Kit.playerColor(s.Slot)
	s.MeterSlant:Draw({ { s.Meter, s.MeterFill.BackgroundColor3 } })
	s.MeterLine.Color = ready and PX.Yellow or PX.White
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
	end
	s.Call.TextTransparency = math.clamp((now - s.CallAt - 0.7) / 0.3, 0, 1)
	s.Call.TextStrokeTransparency = s.Call.TextTransparency
	-- abilities: the dark cover shrinks as the cooldown runs out
	for i = 1, 2 do
		local name = Moves.Special(n, i)
		local cdTotal = (Moves.Get(name) or {}).Cooldown or 1
		local left = math.max(0, (m:GetAttribute("Cd" .. i) or 0) - tnow)
		s.Slots[i].Cd.Size = UDim2.fromScale(1, math.clamp(left / cdTotal, 0, 1))
	end
	s.Slots[3].Cd.Size = UDim2.fromScale(1, 1 - meter)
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
		s.ComboCall.TextColor3 = C.Cyan:Lerp(C.Gold, (math.sin(now * 10) + 1) / 2)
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
			end
			if pr.Id ~= id or pr.Skin ~= skin then
				pr.Id, pr.Skin = id, skin
				FighterArt.Set(pr.Art, id, skin)
				pr.Art.Flip = pr.Right
			end
			pr.Art.Label.ImageColor3 = down and Color3.fromRGB(90, 80, 100) or Color3.new(1, 1, 1)
			pr.Neon = Kit.playerColor(DuelConfig.TeamOf(slot))
			pr.Who.Text = (f and f.Name or "") .. (m:GetAttribute("Partner") and "  CPU" or "") .. (down and "  DOWN" or "")
			pr.Fill.Size = UDim2.fromScale(share, 1)
			pr.Fill.BackgroundColor3 = share > 0.5 and pr.Neon or (share > 0.15 and Color3.fromRGB(255, 190, 60) or Color3.fromRGB(255, 50, 60))
			pr.Slant:Draw({ { share, pr.Fill.BackgroundColor3 } })
		end
	end
	local partner = false
	for slot, s in ipairs(sides) do
		local m = bodyIn(shown(slot))
		for _, o in ipairs({ s.Port, s.Bar, s.MeterBox, s.Name, s.Slots[1].Box, s.Slots[2].Box, s.Slots[3].Box }) do
			o.Visible = m ~= nil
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
			timer.TextColor3 = left <= 10 and (math.floor(now * 4) % 2 == 0 and PX.Red or PX.White) or PX.White
		else
			timer.Text = partner and "--" or "--"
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
				p.Ring.Color = PX.Black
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
