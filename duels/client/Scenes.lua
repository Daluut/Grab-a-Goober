--[[
	SCENES  (StarterPlayerScripts.Duels.Scenes)   every cutscene as data (played by Cutscene.lua, see its header)
	Times are seconds from the scene's start, places are cells on a 480 x 270 grid (240, 135 = the middle).
	  Title / TitleShort   joining: the lantern, the shrine, the logo, PRESS ANY KEY        (TitleScreen.lua)
	  Versus / Versus4     before a match, 1V1 and 2V2                                    (MatchScreens.lua)
	  Round, Final, Fight  the round's start; FIGHT! begins on the frame control is given (MatchScreens.lua)
	  Ko, Perfect, Time, Draw   the round's end                                           (MatchScreens.lua)
	  Ultimate             once an ultimate's opening hit connects                        (Fx.lua)
	The ctx each one is given is listed above it.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Scenes = {}
local C = DuelConfig.Ui
local R, U = DuelConfig.Rounds, DuelConfig.UltCine
local WHITE, BLACK, RED = Color3.new(1, 1, 1), Color3.new(0, 0, 0), Color3.fromRGB(214, 30, 44)

local function add(list, more)
	for _, t in ipairs(more) do
		table.insert(list, t)
	end
	return list
end

-- ===== VERSUS =====
-- ctx: P = { [slot] = { Id, Name, Title, Accent, Dark, Who, Tier, RankText, Skin, Motif, C1, C2 } }, Rival, Map, Line
local V = R.VersusTime
local function half(side) -- one side of the split: the colour, the fighter's own emblems drifting, the hot edge
	local dir = side == 1 and -1 or 1
	local who = function(ctx)
		return ctx.P[side]
	end
	local x = side == 1 and 98 or 382
	return {
		{ Kind = "Box", Id = "Half" .. side, Full = true, Z = 1, In = 0.1, Turn = side == 1 and 0 or 180, Color = function(ctx)
			return who(ctx).Dark
		end, Shade = 0.5, Keys = { { 0.1, X = x + dir * 330, Y = 135, W = 300, H = 460, R = 12 }, { 0.36, X = x, E = "Out" }, { V, X = x } } },
		-- two bands of their colour behind them, leaning like the split
		{ Kind = "Box", Id = "Band" .. side, Full = true, Z = 1, In = 0.16, Color = function(ctx)
			return who(ctx).Accent
		end, Keys = { { 0.16, X = x + dir * 330, Y = 135, W = 74, H = 460, R = 12, A = 0.84 }, { 0.44, X = x + dir * 6 }, { V, X = x + dir * 14, E = "Linear" } } },
		{ Kind = "Box", Id = "Thin" .. side, Full = true, Z = 1, In = 0.2, Color = function(ctx)
			return who(ctx).Accent
		end, Keys = { { 0.2, X = x + dir * 330, Y = 135, W = 16, H = 460, R = 12, A = 0.7 }, { 0.5, X = x + dir * 62 }, { V, X = x + dir * 74, E = "Linear" } } },
		{ Kind = "Pattern", Id = "Pattern" .. side, Full = true, Z = 2, In = 0.3, Count = 6, Cell = 0.24, Alpha = 0.72, Motif = function(ctx)
			return who(ctx).Motif
		end, Color = function(ctx)
			return who(ctx).C1
		end, Color2 = function(ctx)
			return who(ctx).C2
		end, Keys = { { 0, X = side == 1 and 110 or 370, Y = 135, W = 220, H = 270 } } },
		{ Kind = "Box", Id = "Edge" .. side, Full = true, Z = 3, In = 0.1, Color = function(ctx)
			return who(ctx).Accent
		end, Keys = { { 0.1, X = 240 + dir * 330, Y = 135, W = 7, H = 460, R = 12 }, { 0.36, X = 240 + dir * 5 }, { V, X = 240 + dir * 5 } } },
	}
end

-- one fighter on their side: art with a smear and an overshoot, rim light, and the name card
-- o: X, Y (feet), W, H of the art; CX, CY of the card; CW its width; At = when they arrive
local function entrant(slot, o)
	local dir = o.X < 240 and -1 or 1
	local at = o.At
	local function p(key)
		return function(ctx)
			return ctx.P[slot] and ctx.P[slot][key]
		end
	end
	local here = function(ctx)
		return ctx.P[slot] ~= nil
	end
	local align = dir < 0 and "Left" or "Right"
	local ax = dir < 0 and 0 or 1
	local cx, cy, cw = o.CX, o.CY, o.CW
	local small = o.Small
	local list = {
		-- the smear: long bars of their colour that shrink into the pose
		{ Kind = "Box", Z = 4, If = here, In = at, Out = at + 0.2, AY = 1, Color = p("Accent"), Keys = { { at, X = o.X + dir * 120, Y = o.Y - 20, W = 200, H = o.H * 0.5, A = 0.3 }, { at + 0.2, X = o.X, W = 30, A = 0.85 } } },
		{ Kind = "Box", Z = 4, If = here, In = at, Out = at + 0.16, AY = 1, Color = WHITE, Keys = { { at, X = o.X + dir * 140, Y = o.Y - o.H * 0.45, W = 220, H = 8, A = 0.2 }, { at + 0.16, X = o.X, W = 20, A = 0.6 } } },
	}
	for _, rim in ipairs({ true, false }) do -- the light behind them, then the fighter
		table.insert(list, { Kind = "Art", Id = (rim and "Rim" or "Art") .. slot, Z = rim and 5 or 6, If = here, In = at, AY = 1, Fighter = p("Id"), Skin = p("Skin"), Anim = "block_hold", Mirror = function()
			return dir > 0
		end, Tint = rim and p("Accent") or nil, Keys = {
			{ at, X = o.X + dir * 220 + (rim and dir * 3 or 0), Y = o.Y - (rim and 2 or 0), W = o.W, H = o.H },
			{ at + 0.16, X = o.X - dir * 16 + (rim and dir * 3 or 0), E = "Out" },
			{ at + 0.28, X = o.X + (rim and dir * 3 or 0) },
			{ V, X = o.X + dir * 4 + (rim and dir * 3 or 0), E = "Linear" },
		} })
	end
	return add(list, {
		{ Kind = "Box", Id = "Plate" .. slot, Z = 7, If = here, In = at + 0.3, AX = ax, Color = C.Ink, Stroke = 2, StrokeColor = p("Accent"), Keys = { { at + 0.3, X = cx, Y = cy, W = cw, H = small and 40 or 62, S = 1.5 }, { at + 0.42, S = 1, E = "In" } } },
		{ Kind = "Face", Id = "Card" .. slot, Pic = "Card", Z = 8, If = function(ctx)
			return ctx.P[slot] ~= nil and not small
		end, In = at + 0.3, AX = ax, Fighter = p("Id"), Skin = p("Skin"), Side = dir, Keys = { { at + 0.3, X = cx, Y = cy, W = cw, H = 62, S = 1.5 }, { at + 0.42, S = 1, E = "In" } } },
		-- (no card picture drawn yet: their portrait stands in its place)
		{ Kind = "Face", Id = "CardFace" .. slot, Unless = "Card", Z = 8, If = function(ctx)
			return ctx.P[slot] ~= nil and not small
		end, In = at + 0.3, AX = 1 - ax, Fighter = p("Id"), Skin = p("Skin"), Side = dir, Keys = { { at + 0.3, X = cx - dir * cw, Y = cy, W = 62, H = 62, S = 1.5 }, { at + 0.42, S = 1, E = "In" } } },
		-- (their picture fades to dark under the words, whatever its colours)
		{ Kind = "Box", Id = "Shade" .. slot, Z = 8, If = function(ctx)
			return ctx.P[slot] ~= nil and not small
		end, In = at + 0.42, AX = ax, Color = C.Ink, Keys = { { 0, X = cx, Y = cy, W = cw - 66, H = 62, A = 0.4 } } },
		{ Kind = "Box", Z = 8, If = here, In = at + 0.42, AX = ax, Color = p("Accent"), Keys = { { at + 0.42, X = cx, Y = cy + (small and 18 or 29), W = 0, H = 4 }, { at + 0.6, W = cw } } },
		{ Kind = "Text", Id = "Name" .. slot, Z = 9, If = here, In = at + 0.3, AX = ax, Align = align, Color = p("Accent"), Text = p("Name"), Keys = { { at + 0.3, X = cx - dir * 7, Y = cy - (small and 8 or 16), W = cw - (small and 42 or 14), H = small and 16 or 22, S = 1.5 }, { at + 0.42, S = 1, E = "In" } } },
		{ Kind = "Text", Id = "Title" .. slot, Z = 9, If = function(ctx)
			return ctx.P[slot] ~= nil and not small
		end, In = at + 0.45, AX = ax, Align = align, Color = C.Gold, Stroke = 2, Text = p("Title"), Keys = { { at + 0.45, X = cx - dir * 7, Y = cy + 3, W = cw - 74, H = 7, T = 0 }, { at + 0.85, T = 1, E = "Linear" } } },
		{ Kind = "Text", Id = "Who" .. slot, Z = 9, If = here, In = at + 0.5, AX = ax, Align = align, Color = C.Paper, Stroke = 2, Text = p("Who"), Keys = { { 0, X = cx - dir * 7, Y = cy + (small and 9 or 17), W = cw - (small and 42 or 74), H = 8 } } },
		{ Kind = "Emblem", Id = "Emblem" .. slot, Z = 9, In = at + 0.6, If = function(ctx)
			return ctx.P[slot] ~= nil and (ctx.P[slot].Tier or 0) > 0
		end, Tier = p("Tier"), Keys = { { at + 0.6, X = small and cx - dir * (cw - 20) or cx - dir * 16, Y = small and cy or 26, W = 34, H = small and 28 or 36, S = 2 }, { at + 0.72, S = 1, E = "In" } } },
		{ Kind = "Text", Id = "Rank" .. slot, Z = 9, In = at + 0.75, If = function(ctx)
			return ctx.P[slot] ~= nil and ctx.P[slot].RankText ~= nil and not small
		end, AX = ax, Align = align, Color = C.Paper, Stroke = 2, Text = p("RankText"), Keys = { { 0, X = cx - dir * 38, Y = 26, W = 124, H = 8 } } },
	})
end

local function eyes(slot, y, from)
	local function p(key)
		return function(ctx)
			return ctx.P[slot][key]
		end
	end
	local dir = slot == 1 and 1 or -1
	return {
		{ Kind = "Box", Full = true, Z = 14, In = from, Out = from + 0.42, Color = BLACK, Stroke = 2, StrokeColor = p("Accent"), Keys = { { from, X = 240, Y = y, W = 490, H = 0 }, { from + 0.07, H = 58 }, { from + 0.34, H = 58 }, { from + 0.42, H = 0, E = "In" } } },
		{ Kind = "Lines", Full = true, Z = 15, In = from + 0.05, Out = from + 0.36, Count = 4, Color = p("Accent"), Dir = dir, Keys = { { 0, X = 240, Y = y, W = 480, H = 50 } } },
		{ Kind = "Face", Id = "Eyes" .. slot, Full = true, Eyes = true, Unless = "Eyes", Z = 16, In = from + 0.05, Out = from + 0.36, Fighter = p("Id"), Skin = p("Skin"), Side = -dir, Keys = { { from + 0.05, X = 240 - dir * 26, Y = y, W = 300, H = 54 }, { from + 0.36, X = 240 + dir * 10, E = "Linear" } } },
		{ Kind = "Face", Id = "BigEyes" .. slot, Full = true, Pic = "Eyes", Z = 16, In = from + 0.05, Out = from + 0.36, Fighter = p("Id"), Skin = p("Skin"), Side = -dir, Keys = { { from + 0.05, X = 240 - dir * 26, Y = y, W = 310, H = 58 }, { from + 0.36, X = 240 + dir * 10, E = "Linear" } } },
	}
end

local function versus(four)
	local t = {
		{ Kind = "Box", Full = true, Z = 0, Color = C.Ink, Out = V - 0.24, Keys = { { 0, W = 480, H = 270 } } },
		-- the crack: a white line runs down the screen and splits it
		{ Kind = "Box", Id = "Crack", Full = true, Z = 4, Out = 0.3, Color = WHITE, Keys = { { 0, W = 3, H = 0, R = 12 }, { 0.1, H = 460, E = "In" }, { 0.16, W = 12 }, { 0.3, W = 1, A = 1 } } },
		{ Kind = "Sound", At = 0, Name = "Swing", Pitch = 0.7 },
		{ Kind = "Sound", At = 0.1, Name = "GuardBreak", Pitch = 0.9 },
		{ Kind = "Shake", At = 0.1, Amount = 0.2, Len = 0.2 },
		{ Kind = "Duck", Out = V },
	}
	add(t, half(1))
	add(t, half(2))
	if four then
		add(t, entrant(3, { X = 62, Y = 198, W = 130, H = 150, At = 0.36, CX = 8, CY = 236, CW = 140, Small = true }))
		add(t, entrant(1, { X = 142, Y = 190, W = 150, H = 160, At = 0.24, CX = 8, CY = 192, CW = 140, Small = true }))
		add(t, entrant(4, { X = 418, Y = 198, W = 130, H = 150, At = 0.42, CX = 472, CY = 236, CW = 140, Small = true }))
		add(t, entrant(2, { X = 338, Y = 190, W = 150, H = 160, At = 0.3, CX = 472, CY = 192, CW = 140, Small = true }))
	else
		add(t, entrant(1, { X = 108, Y = 224, W = 210, H = 196, At = 0.24, CX = 10, CY = 221, CW = 196 }))
		add(t, entrant(2, { X = 372, Y = 224, W = 210, H = 196, At = 0.32, CX = 470, CY = 221, CW = 196 }))
	end
	add(t, {
		{ Kind = "Word", Id = "VS", Z = 12, In = 0.95, Text = four and "2 VS 2" or "VS", Color = C.Gold, Keys = { { 0.95, X = 240, Y = four and 48 or 104, W = four and 130 or 98, H = 64, S = 3, R = -14 }, { 1.08, S = 0.9, R = 0, E = "In" }, { 1.2, S = 1 } } },
		{ Kind = "Px", Z = 11, In = 1.07, Out = 1.6, Shape = "Burst", Color = C.Red, Fps = 16, Keys = { { 0, X = 240, Y = four and 48 or 104, W = 240, H = 240 } } },
		{ Kind = "Flash", At = 1.07, Len = 0.16, Alpha = 0.35, Z = 13 },
		{ Kind = "Shake", At = 1.07, Amount = 0.45, Len = 0.3 },
		{ Kind = "Sound", At = 1.07, Name = "Ko", Pitch = 1.1 },
		{ Kind = "Sound", At = 0.28, Name = "Dash" },
		{ Kind = "Sound", At = 0.36, Name = "Dash", Pitch = 0.9 },
	})
	if not four then
		add(t, eyes(1, 74, 1.42))
		add(t, eyes(2, 160, 1.5))
		add(t, { { Kind = "Sound", At = 1.42, Name = "Swing", Pitch = 1.2 }, { Kind = "Flash", At = 1.42, Len = 0.1, Alpha = 0.6, Z = 13 } })
	end
	local rival = function(ctx)
		return ctx.Rival ~= nil
	end
	add(t, {
		{ Kind = "Box", Z = 10, In = 1.95, If = rival, Color = C.Ink, Keys = { { 1.95, X = 240, Y = 172, W = 0, H = 22, A = 0.1 }, { 2.08, W = 300 } } },
		{ Kind = "Text", Id = "Rival", Z = 11, In = 2, If = rival, Color = C.Paper, Stroke = 2, Text = function(ctx)
			return ctx.Rival
		end, Keys = { { 2, X = 240, Y = 172, W = 286, H = 12, T = 0 }, { 2.4, T = 1, E = "Linear" } } },
		{ Kind = "Box", Z = 10, In = 1.2, Color = C.Ink, Keys = { { 1.2, X = 240, Y = 284, W = 250, H = 16 }, { 1.35, Y = 262 } } },
		{ Kind = "Text", Id = "Map", Z = 11, In = 1.3, Color = C.Gold, Stroke = 2, Text = function(ctx)
			return ctx.Map
		end, Keys = { { 0, X = 240, Y = 262, W = 240, H = 12 } } },
		{ Kind = "Text", Id = "Stage", Z = 11, In = 0.6, If = function(ctx)
			return ctx.Line ~= nil
		end, Color = C.Gold, Stroke = 2, Text = function(ctx)
			return ctx.Line
		end, Keys = { { 0, X = 240, Y = 14, W = 130, H = 11 } } },
		-- the pixels close over it all and break away into the arena
		{ Kind = "Shatter", Id = "Shatter", Full = true, Z = 17, In = V - 0.36, Cover = 0.12, Keys = { { 0, W = 480, H = 270 } } },
		{ Kind = "Sound", At = V - 0.26, Name = "Wipe" },
	})
	return { Name = "Versus", Fit = true, Length = V + 0.3, Hold = V - 0.24, Tracks = t }
end
Scenes.Versus = versus(false)
Scenes.Versus4 = versus(true)
for _, s in ipairs({ Scenes.Versus, Scenes.Versus4 }) do -- (everything but the blocks is gone before they break away)
	for _, t in ipairs(s.Tracks) do
		if t.Kind ~= "Shatter" and t.Kind ~= "Sound" and t.Kind ~= "Shake" and t.Kind ~= "Flash" then
			t.Out = math.min(t.Out or math.huge, s.Hold)
		end
	end
end

-- ===== THE ROUND =====
-- ctx: Text ("ROUND 1"). Stamped over a torn band; it leaves as FIGHT! begins
local function round(name, len, tracks)
	return { Name = name, Fit = true, Length = len, Tracks = add({
		{ Kind = "Box", Full = true, Id = "Band", Z = 1, Color = C.Ink, Keys = { { 0, X = 240, Y = 112, W = 0, H = 54, A = 0.12, R = -2 }, { 0.12, W = 500 }, { len - 0.12, W = 500, H = 54 }, { len, H = 0, E = "In" } } },
		{ Kind = "Box", Full = true, Z = 2, Color = C.Red, Keys = { { 0, X = -240, Y = 137, W = 480, H = 4, R = -2 }, { 0.18, X = 240 }, { len - 0.12, X = 240 }, { len, X = 720, E = "In" } } },
		{ Kind = "Box", Full = true, Z = 2, Color = C.Gold, Keys = { { 0, X = 720, Y = 87, W = 480, H = 4, R = -2 }, { 0.18, X = 240 }, { len - 0.12, X = 240 }, { len, X = -240, E = "In" } } },
	}, tracks) }
end
local roundLen = R.IntroTime
local stamp = { Kind = "Word", Id = "Banner", Z = 5, In = 0.06, Color = C.Paper, Text = function(ctx)
	return ctx.Text
end, Keys = { { 0.06, X = 240, Y = 112, W = 330, H = 42, S = 2.4, A = 0.6 }, { 0.2, S = 1, A = 0, E = "In" }, { roundLen - 0.12, S = 1, A = 0 }, { roundLen, S = 0.6, A = 1 } } }
Scenes.Round = round("Round", roundLen, {
	stamp,
	-- the red seal, stamped behind the number
	{ Kind = "Seal", Id = "Seal", Z = 3, In = 0.24, Color = C.Red, Keys = { { 0.24, X = 332, Y = 112, W = 82, H = 82, S = 1.8, R = 14, A = 0.5 }, { 0.36, S = 1, R = -8, A = 0, E = "In" }, { roundLen - 0.12, S = 1, A = 0 }, { roundLen, S = 0.6, A = 1 } } },
	{ Kind = "Shake", At = 0.36, Amount = 0.2, Len = 0.15 },
	{ Kind = "Sound", At = 0.02, Name = "Round" },
	{ Kind = "Shake", At = 0.2, Amount = 0.15, Len = 0.15 },
})
local final = table.clone(stamp)
final.Color = C.Gold
Scenes.Final = round("Final", roundLen, {
	final,
	{ Kind = "Px", Z = 3, In = 0.18, Out = 0.6, Shape = "Bolt", Color = C.Cyan, Fps = 16, Keys = { { 0, X = 96, Y = 104, W = 170, H = 170 } } },
	{ Kind = "Px", Z = 3, In = 0.42, Out = 0.9, Shape = "Bolt", Color = C.Cyan, Fps = 16, Mirror = true, Keys = { { 0, X = 384, Y = 104, W = 170, H = 170 } } },
	{ Kind = "Flash", At = 0.18, Len = 0.12, Alpha = 0.45, Z = 0, Color = C.Cyan },
	{ Kind = "Flash", At = 0.42, Len = 0.12, Alpha = 0.6, Z = 0, Color = C.Cyan },
	{ Kind = "Sound", At = 0.02, Name = "Round", Pitch = 0.85 },
	{ Kind = "Sound", At = 0.18, Name = "Shot", Pitch = 0.6 },
	-- the heartbeat: two beats, twice (the low thud of a heavy hit, far down)
	{ Kind = "Sound", At = 0.6, Name = "HitHeavy", Pitch = 0.4 },
	{ Kind = "Sound", At = 0.8, Name = "HitHeavy", Pitch = 0.35 },
	{ Kind = "Sound", At = 1.1, Name = "HitHeavy", Pitch = 0.4 },
	{ Kind = "Sound", At = 1.3, Name = "HitHeavy", Pitch = 0.35 },
	{ Kind = "Box", Full = true, Id = "Pulse", Z = 0, In = 0.6, Color = RED, Keys = { { 0.6, W = 480, H = 270, A = 0.75 }, { 0.8, A = 1 }, { 0.81, A = 0.8 }, { 1.05, A = 1 }, { 1.1, A = 0.75 }, { 1.3, A = 1 }, { 1.31, A = 0.8 }, { 1.5, A = 1 } } },
	{ Kind = "Shake", At = 0.2, Amount = 0.3, Len = 0.25 },
	{ Kind = "Duck", Out = roundLen },
})
-- FIGHT! starts with the fight itself (its first frame is the first frame anyone can move)
Scenes.Fight = { Name = "Fight", Fit = true, Length = 0.6, Tracks = {
	{ Kind = "Px", Z = 1, Out = 0.45, Shape = "Burst", Color = C.Gold, Fps = 18, Keys = { { 0, X = 240, Y = 112, W = 230, H = 230 } } },
	{ Kind = "Px", Z = 1, Out = 0.6, Shape = "Ring", Color = C.Paper, Fps = 12, Keys = { { 0, X = 240, Y = 112, W = 300, H = 300 } } },
	{ Kind = "Word", Id = "Banner", Z = 3, Color = C.Gold, Text = "FIGHT!", Keys = { { 0, X = 240, Y = 112, W = 300, H = 64, S = 0.5 }, { 0.1, S = 1.12 }, { 0.2, S = 1 }, { 0.4, S = 1, A = 0 }, { 0.6, S = 1.5, A = 1, E = "In" } } },
	{ Kind = "Sound", At = 0, Name = "Fight" },
	{ Kind = "Shake", At = 0, Amount = 0.25, Len = 0.2 },
} }

-- ===== THE ROUND'S END =====
-- ctx: Text, Sub ("KODI TAKES THE ROUND"), Winner and Loser (1V1: { Id, Skin, Side }; Side -1 = left)
-- a fighter's big picture in their own bottom corner (key: "Winner" or "Loser" in ctx, { Id, Skin, Side })
local function corner(key, pic)
	local function of(what)
		return function(ctx)
			return ctx[key] and ctx[key][what]
		end
	end
	local function x(base)
		return function(ctx)
			return ctx[key] and ctx[key].Side > 0 and 480 - base or base
		end
	end
	return { Kind = "Face", Id = key, Full = true, Pic = pic, Z = 4, In = 0.95, AY = 1, Fighter = of("Id"), Skin = of("Skin"), Side = of("Side"),
		Keys = { { 0.95, X = x(-80), Y = 272, W = 132, H = 132 }, { 1.2, X = x(64), E = "Out" }, { R.KoTime, X = x(68), E = "Linear" } } }
end
local function ending(name, tracks)
	return { Name = name, Fit = true, Length = R.KoTime, Tracks = add({
		{ Kind = "Text", Id = "Sub", Z = 6, In = 1.05, Color = C.Paper, Stroke = 3, Text = function(ctx)
			return ctx.Sub
		end, Keys = { { 1.05, X = 240, Y = 137, W = 320, H = 13, T = 0 }, { 1.4, T = 1, E = "Linear" } } },
		-- the two of them, for those who have big pictures: calm in the winner's corner, worn out in the other
		corner("Winner", "Full"),
		corner("Loser", "Hurt"),
		{ Kind = "Duck", Out = R.KoTime },
	}, tracks) }
end
local function slam(at, w, h, color)
	return { Kind = "Word", Id = "Banner", Z = 5, In = at, Color = color, Text = function(ctx)
		return ctx.Text
	end, Keys = { { at, X = 240, Y = 92, W = w, H = h, S = 3.4, R = -8 }, { at + 0.14, S = 0.92, R = 0, E = "In" }, { at + 0.24, S = 1 } } }
end
local function smash(perfect) -- black and red frames, then K.O. hits the screen and it cracks
	local t = {
		{ Kind = "Flash", Id = "K1", Strobe = true, Hard = true, Z = 8, At = 0, Len = 0.034, Alpha = 0.05, Color = BLACK },
		{ Kind = "Flash", Id = "K2", Strobe = true, Hard = true, Z = 8, At = 0.034, Len = 0.034, Alpha = 0.1, Color = RED },
		{ Kind = "Flash", Id = "K3", Strobe = true, Hard = true, Z = 8, At = 0.068, Len = 0.034, Alpha = 0.05, Color = BLACK },
		{ Kind = "Box", Full = true, Z = 0, Color = RED, Keys = { { 0, W = 480, H = 270, A = 0.7 }, { 0.6, A = 1, E = "Linear" } } },
		slam(0.34, 250, 78, perfect and C.Gold or C.Red),
		{ Kind = "Cracks", Id = "Cracks", Full = true, Z = 3, In = 0.48, Color = WHITE, Keys = { { 0, X = 240, Y = 92, W = 480, H = 270, A = 0 }, { 1.2, A = 0 }, { 1.7, A = 1, E = "Linear" } } },
		{ Kind = "Flash", At = 0.48, Len = 0.14, Alpha = 0.4, Z = 7 },
		{ Kind = "Shake", At = 0, Amount = 0.35, Len = 0.3 },
		{ Kind = "Shake", At = 0.48, Amount = 0.7, Len = 0.4 },
		{ Kind = "Sound", At = 0, Name = "HitHeavy", Pitch = 0.7 },
		{ Kind = "Sound", At = 0.46, Name = "Ko" },
	}
	if perfect then
		add(t, {
			{ Kind = "Px", Z = 2, In = 0.5, Out = 1.2, Shape = "Ring", Color = C.Gold, Fps = 9, Keys = { { 0, X = 240, Y = 92, W = 330, H = 330 } } },
			{ Kind = "Sound", At = 0.7, Name = "Confirm" },
		})
	end
	return t
end
Scenes.Ko = ending("Ko", smash(false))
Scenes.Perfect = ending("Perfect", smash(true))
local function band(edge, more) -- a dark band with an edge above and one below, the word stamped on it
	return add({
		{ Kind = "Box", Full = true, Z = 1, Color = C.Ink, Keys = { { 0, X = 240, Y = 92, W = 0, H = 74, A = 0.15 }, { 0.15, W = 480 } } },
		{ Kind = "Box", Full = true, Id = "EdgeTop", Z = 2, Color = edge[1], Keys = { { 0.05, X = -240, Y = 55, W = 480, H = 4 }, { 0.22, X = 240 } } },
		{ Kind = "Box", Full = true, Id = "EdgeFoot", Z = 2, Color = edge[2], Keys = { { 0.05, X = 720, Y = 129, W = 480, H = 4 }, { 0.22, X = 240 } } },
		slam(0.1, 230, 62, C.Paper),
		{ Kind = "Shake", At = 0.24, Amount = 0.3, Len = 0.2 },
		{ Kind = "Sound", At = 0.2, Name = "Round", Pitch = 0.8 },
	}, more)
end
Scenes.Time = ending("Time", band({ C.Gold, C.Gold }, { { Kind = "Px", Z = 2, In = 0.24, Out = 0.8, Shape = "Ring", Color = C.Gold, Fps = 9, Keys = { { 0, X = 240, Y = 92, W = 260, H = 260 } } } }))
-- nobody won: the two sides' colours meet in the middle
Scenes.Draw = ending("Draw", band({ C.Paper, C.Paper }, {
	{ Kind = "Box", Full = true, Id = "SideRed", Z = 1, Color = DuelConfig.PlayerColors.Standard[1], Keys = { { 0, X = -120, Y = 92, W = 240, H = 74, A = 0.45 }, { 0.2, X = 120 } } },
	{ Kind = "Box", Full = true, Id = "SideBlue", Z = 1, Color = DuelConfig.PlayerColors.Standard[2], Keys = { { 0, X = 600, Y = 92, W = 240, H = 74, A = 0.45 }, { 0.2, X = 360 } } },
}))

-- ===== ONLINE: MATCH FOUND =====
-- ctx: Text (the mode)
Scenes.Found = { Name = "Found", Fit = true, Length = 2.2, Tracks = {
	{ Kind = "Box", Full = true, Z = 0, Color = C.Ink, Keys = { { 0, W = 480, H = 270, A = 0.35 }, { 1.9, A = 0.35 }, { 2.2, A = 1, E = "Linear" } } },
	{ Kind = "Box", Full = true, Z = 1, Color = C.Red, Keys = { { 0, X = 240, Y = 120, W = 0, H = 74, R = -2 }, { 0.14, W = 520 }, { 2, H = 74 }, { 2.2, H = 0, E = "In" } } },
	{ Kind = "Box", Full = true, Z = 2, Color = C.Gold, Keys = { { 0, X = -260, Y = 81, W = 520, H = 4, R = -2 }, { 0.2, X = 240 }, { 2, X = 240 }, { 2.2, X = 760, E = "In" } } },
	{ Kind = "Box", Full = true, Z = 2, Color = C.Gold, Keys = { { 0, X = 740, Y = 159, W = 520, H = 4, R = -2 }, { 0.2, X = 240 }, { 2, X = 240 }, { 2.2, X = -280, E = "In" } } },
	{ Kind = "Word", Id = "Banner", Z = 4, In = 0.08, Out = 2.1, Color = C.Gold, Text = "MATCH FOUND!", Keys = { { 0.08, X = 240, Y = 113, W = 400, H = 44, S = 2.2, A = 0.4 }, { 0.22, S = 1, A = 0, E = "In" } } },
	{ Kind = "Text", Id = "Mode", Z = 4, In = 0.4, Out = 2.1, Color = C.Paper, Stroke = 3, Text = function(ctx)
		return ctx.Text .. "  GET READY"
	end, Keys = { { 0.4, X = 240, Y = 146, W = 360, H = 9, T = 0 }, { 0.8, T = 1, E = "Linear" } } },
	{ Kind = "Flash", At = 0.2, Len = 0.16, Alpha = 0.35, Z = 6 },
	{ Kind = "Sound", At = 0.02, Name = "Found" },
	{ Kind = "Sound", At = 0.2, Name = "Ko", Pitch = 1.2 },
} }

-- ===== THE ULTIMATE =====
-- ctx: Id, Skin, Side (-1 their picture is on the left), Name, Who, Accent, C1, C2, Motif, Motion, Dir, Total(), X1, X2
-- (world places to look at), Blows (times), Final (time), Len
local cut, name0 = U.Cut, 0.62 -- the name comes after the eyes
local function k(key)
	return function(ctx)
		return ctx[key]
	end
end
local function at(base, step) -- a place on their side of the screen
	return function(ctx)
		return 240 + ctx.Side * base + (step or 0) * ctx.Side
	end
end
Scenes.Ultimate = { Name = "Ultimate", Length = 8, Tracks = {
	-- the whole screen goes dark; two bars close in and stay until the last blow
	{ Kind = "Box", Id = "Dim", Z = 0, Out = cut, Color = C.Ink, Keys = { { 0, W = 480, H = 270, A = 1 }, { 0.08, A = 0.06 } } },
	{ Kind = "Box", Id = "BarTop", Z = 14, AY = 0, Color = BLACK, If = k("Scene"), Keys = { { 0, X = 240, Y = 0, W = 480, H = 0 }, { 0.12, H = 26 }, { cut, H = 26 }, { cut + 0.2, H = 18 } }, Out = 8 },
	{ Kind = "Box", Id = "BarBottom", Z = 14, AY = 1, Color = BLACK, If = k("Scene"), Keys = { { 0, X = 240, Y = 270, W = 480, H = 0 }, { 0.12, H = 26 }, { cut, H = 26 }, { cut + 0.2, H = 18 } }, Out = 8 },
	{ Kind = "Flash", At = 0, Len = 0.12, Alpha = 0.15, Z = 16 },
	{ Kind = "Shake", At = 0, Amount = 0.4, Len = 0.25 },
	{ Kind = "Sound", At = 0.02, Name = "Tech", Pitch = 0.6 },
	-- the eyes
	{ Kind = "Box", Id = "EyesBack", Z = 3, In = 0.1, Out = 0.66, Color = k("Dark"), Stroke = 3, StrokeColor = k("C2"), Keys = { { 0.1, X = 240, Y = 128, W = 490, H = 0 }, { 0.18, H = 92 }, { 0.58, H = 92 }, { 0.66, H = 0, E = "In" } } },
	{ Kind = "Lines", Z = 4, In = 0.16, Out = 0.6, Count = 6, Color = k("C1"), Color2 = k("C2"), Dir = k("Dir"), Keys = { { 0, X = 240, Y = 128, W = 480, H = 86 } } },
	{ Kind = "Face", Id = "Eyes", Eyes = true, Unless = "Eyes", Z = 5, In = 0.16, Out = 0.6, Fighter = k("Id"), Skin = k("Skin"), Side = k("Side"), Keys = { { 0.16, X = at(26), Y = 128, W = 440, H = 86 }, { 0.6, X = at(-10), E = "Linear" } } },
	{ Kind = "Face", Id = "BigEyes", Pic = "Eyes", Z = 5, In = 0.16, Out = 0.6, Fighter = k("Id"), Skin = k("Skin"), Side = k("Side"), Keys = { { 0.16, X = at(8), Y = 128, W = 500, H = 92 }, { 0.6, X = at(-8), E = "Linear" } } },
	{ Kind = "Sound", At = 0.12, Name = "Swing", Pitch = 1.3 },
	-- their picture on their own side, their emblems, the name on a band across the other
	{ Kind = "Pattern", Id = "Pattern", Z = 2, In = 0.6, Out = cut, Count = 8, Cell = 0.22, Alpha = 0.55, Motif = k("Motif"), Color = k("C1"), Color2 = k("C2"), Motion = k("Motion"), Dir = k("Dir"), Keys = { { 0, W = 480, H = 270 } } },
	{ Kind = "Box", Id = "Panel", Z = 3, In = 0.6, Out = cut, Color = k("Dark"), Keys = { { 0.6, X = at(440), Y = 135, W = 230, H = 460, R = 12 }, { 0.74, X = at(150) } } },
	{ Kind = "Box", Id = "PanelEdge", Z = 4, In = 0.6, Out = cut, Color = k("C2"), Keys = { { 0.6, X = at(320), Y = 135, W = 8, H = 460, R = 12 }, { 0.74, X = at(36) } } },
	{ Kind = "Face", Id = "Bust", Unless = "Bust", Z = 5, In = 0.62, Out = cut, AY = 1, Fighter = k("Id"), Skin = k("Skin"), Side = k("Side"), Keys = { { 0.62, X = at(420), Y = 262, W = 240, H = 228 }, { 0.76, X = at(128), E = "Out" }, { cut, X = at(142), E = "Linear" } } },
	-- (their big picture: it runs off the bottom of the screen and off its own side)
	{ Kind = "Face", Id = "BigBust", Pic = "Bust", Z = 5, In = 0.62, Out = cut, AY = 1, Fighter = k("Id"), Skin = k("Skin"), Side = k("Side"), Keys = { { 0.62, X = at(420), Y = 272, W = 244, H = 244 }, { 0.76, X = at(126), E = "Out" }, { cut, X = at(122), E = "Linear" } } },
	{ Kind = "Box", Id = "NameBand", Z = 7, In = name0 + 0.12, Out = cut, Color = k("C1"), Keys = { { name0 + 0.12, X = 240, Y = 196, W = 0, H = 50, R = -4 }, { name0 + 0.24, W = 520 } } },
	{ Kind = "Box", Z = 8, In = name0 + 0.16, Out = cut, Color = C.Ink, Keys = { { name0 + 0.16, X = 240, Y = 196, W = 0, H = 40, R = -4 }, { name0 + 0.28, W = 520 } } },
	{ Kind = "Text", Id = "Who", Z = 10, In = name0 + 0.26, Out = cut, Color = C.Paper, Stroke = 3, Text = k("Who"), Keys = { { 0, X = 240, Y = 160, W = 200, H = 13, R = -4 } } },
	{ Kind = "Text", Id = "UltName", Z = 11, In = name0 + 0.22, Out = cut, Color = k("C2"), Stroke = 5, Text = k("Name"), Keys = { { name0 + 0.22, X = 240, Y = 195, W = 400, H = 30, S = 2.2, R = -4 }, { name0 + 0.34, S = 1, E = "In" } } },
	{ Kind = "Shake", At = name0 + 0.34, Amount = 0.5, Len = 0.25 },
	{ Kind = "Flash", At = name0 + 0.34, Len = 0.1, Alpha = 0.55, Z = 12 },
	{ Kind = "Sound", At = name0 + 0.32, Name = "Burst", Pitch = 0.9 },
	{ Kind = "Flash", At = cut - 0.03, Len = 0.16, Alpha = 0.1, Z = 16 },
	-- back in the arena: their colour over the stage, their emblems along the top and the bottom only
	{ Kind = "Box", Id = "Tint", Z = 1, In = cut, If = k("Scene"), Color = k("C1"), Keys = { { cut, W = 480, H = 270, A = 0.84 } }, Out = 8 },
	{ Kind = "Pattern", Id = "Edges", Z = 2, In = cut, Count = 8, Cell = 0.13, Alpha = 0.35, Band = 0.16, Motif = k("Motif"), Color = k("C1"), Color2 = k("C2"), Motion = k("Motion"), Dir = k("Dir"), Keys = { { 0, W = 480, H = 270 } } },
	{ Kind = "Camera", At = 0, X = k("Middle") and function(ctx)
		return ctx.Middle()
	end },
	{ Kind = "Duck", Out = 8 },
} }

-- the ending: how much it did (its own short scene, from the final blow). ctx: Total(), C2
Scenes.UltEnd = { Name = "UltEnd", Length = U.Pose + 0.5, Tracks = {
	{ Kind = "Flash", At = 0, Len = 0.2, Alpha = 0.1, Z = 8 },
	{ Kind = "Shake", At = 0, Amount = 0.8, Len = 0.45 },
	{ Kind = "Px", Z = 1, In = 0, Out = 0.6, Shape = "Ring", Color = k("C2"), Fps = 12, Keys = { { 0, X = 240, Y = 150, W = 300, H = 300 } } },
	{ Kind = "Box", Z = 3, In = 0.16, Color = C.Ink, Keys = { { 0.16, X = 240, Y = 62, W = 0, H = 30, A = 0.1 }, { 0.28, W = 190 }, { U.Pose + 0.35, W = 190 }, { U.Pose + 0.5, W = 0, E = "In" } } },
	{ Kind = "Text", Id = "Total", Z = 5, In = 0.2, Out = U.Pose + 0.4, Color = k("C2"), Stroke = 4, Text = "", Live = function(ctx)
		return ctx.Total() .. " DAMAGE"
	end, Keys = { { 0.2, X = 240, Y = 62, W = 170, H = 19, S = 2 }, { 0.32, S = 1, E = "In" } } },
} }

-- ===== THE TITLE =====
-- ctx: (nothing). The menu's own stage is behind it; the logo is TitleScreen's
Scenes.Title = { Name = "Title", Length = math.huge, Logo = 1.75, Press = 3.5, Tracks = {} }
Scenes.TitleShort = { Name = "Title", Length = math.huge, Logo = 0.15, Press = 1, Tracks = {} }
local function title(s, long)
	local L = s.Logo
	local t = s.Tracks
	add(t, long and {
		{ Kind = "Box", Id = "Night", Z = 0, Color = C.Ink, Keys = { { 0, W = 480, H = 270, A = 0 }, { 0.95, A = 0 }, { 1.05, A = 0.12, E = "Hold" }, { 1.2, A = 0.26, E = "Hold" }, { 1.35, A = 0.4, E = "Hold" }, { L, A = 0.45 } } },
		-- a lantern: unlit, a spark, then its light spreading in three hard steps
		{ Kind = "Box", Id = "Glow3", Z = 1, In = 0.62, Out = L, Color = Color3.fromRGB(110, 40, 40), Keys = { { 0.62, X = 240, Y = 120, W = 170, H = 150, A = 0.55 }, { 1.2, W = 230, H = 200, E = "Linear" }, { L, A = 1 } } },
		{ Kind = "Box", Id = "Glow2", Z = 2, In = 0.52, Out = L, Color = Color3.fromRGB(200, 90, 40), Keys = { { 0.52, X = 240, Y = 120, W = 104, H = 96, A = 0.5 }, { L, A = 0.9 } } },
		{ Kind = "Px", Id = "Spark", Z = 5, In = 0.3, Out = 0.9, Shape = "Burst", Color = C.Gold, Fps = 12, Keys = { { 0, X = 240, Y = 122, W = 60, H = 60 } } },
		{ Kind = "Box", Z = 4, Out = L, Color = Color3.fromRGB(60, 44, 40), Keys = { { 0, X = 240, Y = 91, W = 26, H = 5 } } },
		{ Kind = "Box", Z = 4, Out = L, Color = Color3.fromRGB(60, 44, 40), Keys = { { 0, X = 240, Y = 60, W = 2, H = 58 } } },
		{ Kind = "Box", Id = "Paper", Z = 3, Out = L, Color = Color3.fromRGB(70, 30, 36), Stroke = 3, Keys = { { 0, X = 240, Y = 120, W = 40, H = 50 } } },
		{ Kind = "Box", Id = "Lit", Z = 4, In = 0.42, Out = L, Color = C.Gold, Color2 = C.Red, Turn = 90, Keys = { { 0.42, X = 240, Y = 124, W = 8, H = 10 }, { 0.52, W = 24, H = 32, E = "Hold" }, { 0.62, W = 36, H = 46, E = "Hold" } } },
		{ Kind = "Box", Z = 5, Out = L, Color = Color3.fromRGB(60, 44, 40), Keys = { { 0, X = 240, Y = 149, W = 26, H = 5 } } },
		{ Kind = "Sound", At = 0.32, Name = "Lantern" },
		{ Kind = "Sound", At = 1, Name = "Wipe", Pitch = 0.7 },
	} or {
		{ Kind = "Box", Id = "Night", Z = 0, Color = C.Ink, Keys = { { 0, W = 480, H = 270, A = 0.45 } } },
	})
	add(t, {
		{ Kind = "Px", Id = "Dust1", Z = 8, In = L + 0.2, Out = L + 0.8, Shape = "Puff", Color = C.Paper, Fps = 10, Keys = { { 0, X = 120, Y = 172, W = 110, H = 110 } } },
		{ Kind = "Px", Id = "Dust2", Z = 8, In = L + 0.2, Out = L + 0.8, Shape = "Puff", Color = C.Paper, Fps = 10, Mirror = true, Keys = { { 0, X = 360, Y = 172, W = 110, H = 110 } } },
		{ Kind = "Flash", At = L + 0.2, Len = 0.14, Alpha = 0.4, Z = 9 },
		{ Kind = "Shake", At = L + 0.2, Amount = 0.8, Len = 0.35 },
		{ Kind = "Sound", At = L + 0.18, Name = "Ko", Pitch = 0.9 },
	})
	if long then -- the fighters, black against their own colour, a blink each
		for i = 1, 4 do
			local a = 2.35 + (i - 1) * 0.24
			local function who(key)
				return function(ctx)
					return ctx.Cast[i][key]
				end
			end
			add(t, {
				{ Kind = "Box", Z = 2, In = a, Out = a + 0.22, Color = who("Accent"), Keys = { { a, X = 240, Y = 200, W = 480, H = 128, A = 0.25 }, { a + 0.22, A = 0.6, E = "Linear" } } },
				{ Kind = "Art", Id = "Cast" .. i, Z = 3, In = a, Out = a + 0.22, AY = 1, Fighter = who("Id"), Anim = i % 2 == 0 and "J3" or "Heavy", Mirror = i % 2 == 0, Tint = BLACK, Keys = { { a, X = i % 2 == 0 and 350 or 130, Y = 262, W = 160, H = 130 }, { a + 0.22, X = i % 2 == 0 and 336 or 144, E = "Linear" } } },
				{ Kind = "Sound", At = a, Name = "Swing", Pitch = 0.9 + i * 0.1 },
			})
		end
	end
end
title(Scenes.Title, true)
title(Scenes.TitleShort, false)

return Scenes
