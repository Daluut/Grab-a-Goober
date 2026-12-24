--[[
	DESK LAYOUTS  (StarterPlayerScripts.Duels.Desk)   where every part of every screen sits on a computer or a tablet
	One table per screen, in UI PIXELS on the 640 x 360 canvas (Kit.Unit: 3 screen pixels each at 1920 x 1080). The engine
	is Phone.lua's: the same names, the same rules (Put, Kids, Pages, Away, At, Fn), nothing stretched. The screens build
	their parts and know what they do; this says where they go. The grid is 8 (4 for fine detail), margins 16, gaps 8.

	Desk.Specs[screen] = { Box = "Stage.Box", Put = { { "Name", x, y, w, h, Kids = { ... } } } }   see Phone.lua
]]
local Desk = {}

-- rows and cells: At = rows(x, y, w, h, gap) / cells(x, y, w, h, gap, columns)
local function rows(x, y, w, h, gap)
	return function(i)
		return x, y + (i - 1) * (h + gap), w, h
	end
end
local function cells(x, y, w, h, gap, cols)
	return function(i)
		return x + ((i - 1) % cols) * (w + gap), y + math.floor((i - 1) / cols) * (h + gap), w, h
	end
end
Desk.Rows, Desk.Cells = rows, cells

-- THE FIGHT: portraits in the corners, bars that run to the clock, the ultimate's four chunks and the round lanterns
-- under them. Your own abilities sit in your bottom corner; nothing lies over the floor between
local function hudSide(i)
	local r = i == 2
	local function at(x, y, w, h, kids) -- (x from the player's own edge)
		return { "", Fn = function(W, H)
			local ww = type(w) == "function" and w(W) or w
			local xx = type(x) == "function" and x(W) or x
			return r and W - xx - ww or xx, y < 0 and H + y or y, ww, h
		end, Kids = kids }
	end
	local function long(W)
		return W / 2 - 100
	end
	local list = {
		Portrait = at(10, 10, 42, 42, { CpuTag = { r and 2 or 14, 2, 26, 10 }, State = { 0, 32, 42, 9 } }),
		FighterName = at(62, 7, 120, 10),
		Bar = at(60, 20, long, 12), Ko = at(60, 4, long, 28),
		Meter = at(60, 39, 144, 6, { Label = { r and -46 or 150, -1, 40, 8 } }),
		Guard = at(60, 49, 144, 2),
		Call = at(function(W)
			return W / 2 - 232
		end, 94, 216, 17),
		Combo = at(16, 128, 210, 56, { Hits = { 0, 0, 210, 26 }, Damage = { 0, 30, 210, 9 }, Callout = { 0, 48, 210, 9 } }),
	}
	for n = 1, 2 do
		list["Pip" .. i .. "_" .. n] = at(function(W)
			return 60 + long(W) - 10 - (n - 1) * 15
		end, 37, 9, 11)
	end
	for n = 1, 3 do
		list["Ability" .. n .. "_" .. i] = at(16 + (n - 1) * 48, -60, 36, 36, { Key = { -2, 30, 40, 11 } })
	end
	local out = {}
	for k, e in pairs(list) do
		e[1] = (k:find("^Pip") or k:find("^Ability")) and k or k .. i
		table.insert(out, e)
	end
	table.insert(out, { "Partner" .. (i + 2), Fn = function(W)
		return r and W - 200 or 12, 62, 188, 26
	end, Kids = { Rule = { r and 188 or -4, 0, 4, 26 }, Face = { r and 160 or 2, 0, 26, 26 }, Who = { 36, 13, 116, 9 }, Back = { 36, 3, 116, 6 }, Ready = { r and 28 or 154, 3, 6, 6 } } })
	return out
end
local HUD = {
	{ "Clock", Fn = function(W)
		return W / 2 - 36, 4, 72, 42
	end, Kids = { Timer = { 2, 6, 70, 33 }, Round = { -8, 47, 88, 9 } } },
	{ "Btn_PAUSE", Fn = function(W, H)
		return W / 2 - 14, H - 40, 28, 20
	end },
	{ "Keys", Fn = function(W, H)
		return W / 2 - 230, H - 15, 460, 11
	end },
	{ "TrainingTag", Fn = function(W, H)
		return W / 2 - 230, 64, 460, 9
	end },
}
for i = 1, 2 do
	for _, e in ipairs(hudSide(i)) do
		table.insert(HUD, e)
	end
end

Desk.Specs = {
	Hud = { Box = "", Top = true, Away = { "Plate" }, Put = HUD },
	-- windows: At = where they stand
	Tutorial = { Box = "", Top = true, At = { 100, 66, 440, 100 }, Put = { { "Head", 10, 9, 250, 9 }, { "Lantern1", 332, 7, 10, 12 }, { "Lantern2", 349, 7, 10, 12 }, { "Lantern3", 366, 7, 10, 12 }, { "Lantern4", 383, 7, 10, 12 }, { "Lantern5", 400, 7, 10, 12 }, { "Lantern6", 417, 7, 10, 12 }, { "Objective", 8, 27, 424, 17 }, { "Gift", 8, 62, 424, 17 }, { "Time", 40, 62, 360, 8 } } },
	TutorialPrompt = { Box = "", At = { 150, 98, 340, 164 }, Put = {
		{ "Band", 0, 0, 340, 34, Kids = { Title = { 10, 9, 320, 17 } } }, { "Line", 20, 46, 300, 30, Wrap = true }, { "Line2", 20, 82, 300, 30, Wrap = true },
		{ "Btn_SKIP", 14, 120, 150, 32, Kids = { Label = { 8, 12, 80, 9 }, KeyCap = { 100, 10, 42, 13, Kids = { K = { 0, 3, 42, 9 } } } } }, { "Btn_PLAYTUTORIAL", 176, 120, 150, 32, Kids = { Label = { 8, 12, 92, 9 }, KeyCap = { 102, 10, 42, 13, Kids = { K = { 0, 3, 42, 9 } } } } },
	} },
	Confirm = { Box = "", At = { 150, 104, 340, 152 }, Put = { { "Title", 16, 16, 308, 17 }, { "Body", 16, 46, 308, 50, Wrap = true } } },
	StageCard = { Box = "", Away = { "Kicker" }, At = { 16, 76, 300, 44 }, Put = { { "MapName", 14, 7, 280, 17 }, { "Tagline", 14, 30, 280, 9 } } },
	Results = { Box = "", Put = {
		{ "Outcome", 24, 14, 280, 25 }, { "ArcadeLine", 26, 46, 260, 9 }, { "RankUp", 16, 46, 236, 46, Kids = { Emblem = { 6, 5, 36, 36 }, RankName = { 50, 7, 110, 9 }, Delta = { 160, 7, 68, 9 }, Back = { 50, 20, 178, 7 }, Line = { 50, 32, 178, 9 } } },
		{ "Spot", 40, 96, 220, 216 }, { "ArtBox", 40, 92, 220, 220 }, { "VictoryFx", 10, 70, 280, 242 }, { "LoserBox", 206, 222, 80, 90 },
		{ "Step1", 64, 309, 172, 7 }, { "Step2", 72, 315, 156, 6 }, { "Step3", 84, 320, 132, 5 },
		{ "Band", 276, 14, 348, 42, Kids = { Winner = { 12, 7, 324, 17 }, WinnerTitle = { 12, 28, 324, 9 } } },
		{ "Quote", 312, 62, 312, 32, Kids = { Line = { 8, 2, 296, 28, Wrap = true } } },
		{ "Stats", 312, 102, 312, 84, Kids = { S11 = { 10, 7, 160, 9 }, S12 = { 130, 7, 88, 9 }, S13 = { 222, 7, 78, 9 }, Row3 = { 4, 34, 304, 15 }, Row5 = { 4, 64, 304, 15 },
			S21 = { 10, 22, 150, 9 }, S22 = { 130, 22, 88, 9 }, S23 = { 222, 22, 78, 9 }, S31 = { 10, 37, 150, 9 }, S32 = { 130, 37, 88, 9 }, S33 = { 222, 37, 78, 9 },
			S41 = { 10, 52, 150, 9 }, S42 = { 130, 52, 88, 9 }, S43 = { 222, 52, 78, 9 }, S51 = { 10, 67, 150, 9 }, S52 = { 130, 67, 88, 9 }, S53 = { 222, 67, 78, 9 } } },
		{ "Rewards", 312, 192, 312, 114, Kids = { Head = { 10, 7, 180, 9, Kids = { Title = { 0, 0, 180, 9 } } }, List = { 10, 20, 178, 65 }, TotalWord = { 10, 94, 60, 9 }, Total = { 80, 90, 88, 17 }, TotalCoin = { 172, 90, 16, 16 },
			Level = { 202, 22, 100, 9 }, LevelBar = { 202, 36, 98, 8 }, TotalXp = { 202, 50, 98, 9 } } },
		{ "Btn_REMATCH", 312, 314, 132, 36, Kids = { Label = { 6, 14, 120, 9 } } }, { "Btn_CHARACTERS", 452, 314, 92, 36, Kids = { Label = { 4, 14, 84, 9 } } }, { "Btn_MAINMENU", 552, 314, 72, 36, Kids = { Label = { 4, 14, 64, 9 } } },
		{ "Btn_REPORT", 16, 330, 84, 22, Kids = { Label = { 4, 7, 76, 9 } } }, { "RivalReady", 318, 306, 120, 12 },
	} },
}

return Desk
