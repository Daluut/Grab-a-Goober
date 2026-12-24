--[[
	DESK LAYOUTS  (StarterPlayerScripts.Duels.Desk)   where every part of every screen sits on a computer or a tablet
	One table per screen, in UI PIXELS on the 640 x 360 canvas (Kit.Unit: 3 screen pixels each at 1920 x 1080). The engine
	is Phone.lua's: the same names, the same rules (Put, Kids, Pages, Away, At, Fn), nothing stretched. The screens build
	their parts and know what they do; this says where they go. The grid is 8 (4 for fine detail), margins 16, gaps 8.

	Desk.Specs[screen] = { Box = "Stage.Box", Put = { { "Name", x, y, w, h, Kids = { ... } } } }   see Phone.lua
	Page = { { x, y, w, h, Kind, Bar } }   a menu page: the panels behind its parts   Skin = { part = Kind }   Clear = { part }   Bare = no dark behind it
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

local BACK = { "Btn_BACK", 544, 334, 80, 22, Kids = { Icon = { 11, 6, 10, 10 }, Label = { 27, 7, 44, 9 } } }
local SEAT = { Bar = { 0, 0, 3, 58 }, FaceBox = { 9, 9, 40, 40 }, Who = { 58, 9, 122, 9, Left = true }, Fighter = { 58, 24, 122, 9, Left = true }, Host = { 58, 40, 60, 9, Left = true }, Btn_KICK = { 118, 36, 62, 18 } }
-- SETTINGS: rows of name, what it does, and the button that changes it
local function pairsOf(list, more)
	for i, k in ipairs(list) do
		local y = 8 + (i - 1) * 32
		more[k .. "Key"], more["Says_" .. k], more["Btn_" .. k] = { 14, y + 3, 260, 9, Left = true }, { 14, y + 14, 270, 11, Left = true }, { 354, y + 2, 128, 24 }
	end
	return more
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
	-- THE MENU PAGES: the title top left, BACK bottom right, panels over the shaded backdrop
	Party = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "Rule" }, Page = {},
		Skin = { Out = "Panel", ["In.CodeBar"] = "Panel", ["In.Side#"] = "Panel", ["In.Server"] = "Panel", ["In.Side1.Seat#"] = "Inset", ["In.Side2.Seat#"] = "Inset", ["In.Server.Row#"] = "Inset" },
		Put = {
			{ "Title", 16, 14, 200, 26 }, { "Note", 260, 24, 364, 9, Right = true }, BACK,
			{ "Out", 120, 90, 400, 180, Kids = { CreateHelp = { 16, 60, 176, 12, Prose = true }, JoinTitle = { 208, 18, 176, 9 }, CodeBox = { 208, 32, 96, 24 }, Rules = { 16, 108, 368, 60, Wrap = true, Prose = true } } },
			{ "Out.Btn_CREATE", 16, 18, 176, 36 }, { "Out.Btn_JOIN", 312, 32, 72, 24 },
			{ "In", 0, 0, 640, 360 },
			{ "In.CodeBar", 16, 50, 400, 34, Kids = { CodeKey = { 12, 13, 40, 9, Left = true }, Code = { 56, 9, 90, 17, Left = true }, ModeTag = { 160, 13, 40, 9 }, Btn_INVITEFRIENDS = { 266, 6, 126, 22 } } },
			{ "In.Side1", 16, 92, 196, 150, Kids = { Title = { 8, 8, 180, 9 } } }, { "In.Side2", 220, 92, 196, 150, Kids = { Title = { 8, 8, 180, 9 } } },
			{ "In.Side1.Seat#", At = rows(6, 24, 184, 58, 4), Kids = SEAT }, { "In.Side2.Seat#", At = rows(6, 24, 184, 58, 4), Kids = SEAT },
			{ "In.Server", 424, 50, 200, 192, Kids = { Title = { 8, 8, 184, 9 }, NoOne = { 12, 60, 176, 60, Wrap = true, Prose = true } } }, { "In.Server.Row#", At = rows(6, 24, 188, 24, 3), Kids = { Who = { 8, 9, 108, 9, Left = true }, Btn_INVITE = { 122, 3, 62, 18 } } },
			{ "In.Btn_PLAN*", At = cells(16, 250, 128, 26, 8, 3) }, { "In.Btn_FIGHTER", 16, 284, 128, 24 }, { "In.Btn_SIDE", 152, 284, 128, 24 }, { "In.Btn_LEAVE", 288, 284, 128, 24 },
			{ "In.Btn_MODE", 424, 250, 200, 20 }, { "In.Btn_MAP", 424, 274, 200, 20 }, { "In.Btn_START", 424, 298, 200, 28, Big = true }, { "In.Status", 16, 338, 400, 9, Left = true },
		},
	},
	Settings = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "Rule", "Audio.Stripe#", "Access.Stripe#", "TouchTab.Stripe#", "Controls.Stripe" }, Page = { { 128, 50, 496, 276 } },
		Put = {
			{ "Title", 16, 14, 300, 26 }, BACK,
			{ "Tab_AUDIO", 16, 50, 104, 26 }, { "Tab_ACCESS", 16, 80, 104, 26 }, { "Tab_CONTROLS", 16, 110, 104, 26 }, { "Tab_TOUCH", 16, 140, 104, 26 }, { "Btn_RESET", 16, 298, 104, 28, Wrap = true },
			{ "Audio", 128, 50, 496, 276, Kids = pairsOf({ "Music", "Sfx", "Voice", "Ui", "Shake" }, { AudioNote = { 14, 200, 468, 26, Prose = true, Wrap = true, Left = true }, ["Level#"] = { At = function(i)
				return 290 + (i - 1) % 3 * 18, 18 + math.floor((i - 1) / 3) * 32, 14, 8
			end } }) },
			{ "Access", 128, 50, 496, 276, Kids = pairsOf({ "ReduceFlash", "BlockToggle", "LargeText", "SafeColors", "StillMenus", "OneHanded", "Quality" }, { OneHandedNote = { 14, 238, 468, 30, Prose = true, Wrap = true, Left = true } }) },
			{ "TouchTab", 128, 50, 496, 276, Kids = pairsOf({ "Arrows", "Simple", "Haptics", "Edit" }, { TouchNote = { 14, 160, 468, 44, Prose = true, Wrap = true, Left = true } }) },
			{ "Controls", 128, 50, 496, 276, Kids = { HeadAction = { 14, 8, 150, 9, Left = true }, HeadKey = { 260, 8, 110, 9 }, HeadPad = { 384, 8, 98, 9 } } },
			{ "Controls.Name_*", At = rows(14, 24, 240, 9, 6.4), Left = true }, { "Controls.Key_*", At = rows(260, 21, 110, 14, 1.4), Kids = { Label = { 4, 3, 102, 9 } } }, { "Controls.Pad_*", At = rows(384, 24, 98, 9, 6.4) },
			{ "Clash", 128, 330, 408, 26, Kids = { Text = { 8, 9, 230, 9, Left = true }, Btn_SWAP = { 246, 3, 72, 20 }, Btn_CANCEL = { 326, 3, 76, 20 } } }, { "Hint", 16, 338, 400, 9, Left = true },
		},
	},
	Shop = {
		Box = "Stage.Box", Away = { "Tab_*.Icon", "Card#.Kind", "TopBar.Purse.CoinName", "Btn_BACK.Cross" }, Page = { { 128, 50, 300, 276 } },
		Skin = { Panel = "Panel", ["Card#"] = "Raised", ["Card#.Well"] = "Inset", ["Panel.Well"] = "Inset", ["TopBar.Purse"] = "Panel" }, Clear = { "TopBar", "Card#.PriceBox" },
		Put = {
			{ "TitleBanner", 16, 14, 140, 26, Kids = { Title = { 0, 0, 140, 26 } } }, BACK,
			{ "TopBar", 0, 0, 640, 48, Kids = { Purse = { 528, 14, 96, 24, Kids = { Icon = { 8, 5, 14, 14 }, Coins = { 26, 8, 62, 9, Right = true } } }, Search = { 300, 14, 110, 24 }, Btn_OWNED = { 418, 14, 102, 24 } } },
			{ "Tab_*", At = rows(16, 50, 104, 23, 3), Flow = true, Kids = { Label = { 4, 8, 96, 9, Mid = true } } }, { "Chip_*", At = rows(16, 236, 104, 16, 2), Flow = true },
			{ "Load#", At = cells(16, 236, 50, 20, 4, 2) }, { "Btn_WEAR", 16, 306, 50, 20 }, { "Btn_SAVE", 70, 306, 50, 20 }, { "Btn_KIND", 164, 14, 128, 24 },
			{ "Card#", At = cells(136, 58, 92, 128, 4, 3), Kids = { Well = { 6, 8, 80, 62 }, ItemName = { 4, 76, 84, 26, Wrap = true }, PriceBox = { 4, 106, 84, 16, Kids = { Coin = { 10, 2, 12, 12 }, Price = { 24, 4, 56, 9 } } }, Ribbon = { 38, 4, 50, 13, Kids = { Label = { 2, 2, 46, 9 } } } } },
			{ "Btn_PREV", 128, 334, 30, 22 }, { "Page", 162, 341, 56, 9 }, { "Btn_NEXT", 222, 334, 30, 22 }, { "Empty", 140, 180, 276, 9 }, { "Foot", 262, 336, 270, 18, Prose = true, Wrap = true }, { "TestTag", 16, 1, 300, 9 },
			{ "Panel", 436, 50, 188, 276, Kids = { Well = { 8, 8, 172, 128 }, ItemName = { 8, 144, 172, 9, Left = true }, Kind = { 8, 158, 172, 9, Left = true }, Desc = { 8, 172, 172, 48, Prose = true, Wrap = true, Left = true }, PriceLine = { 8, 224, 172, 14, Kids = { Coin = { 56, 1, 12, 12 }, Price = { 20, 3, 152, 9 } } }, Btn_ACTION = { 8, 242, 172, 26 } } },
			{ "Modal", 0, 0, 640, 360 },
			{ "Modal.Window", 160, 100, 320, 160, Kids = { Question = { 12, 14, 296, 30, Wrap = true }, PriceLine = { 60, 56, 200, 16, Kids = { Icon = { 0, 0, 16, 16 }, Price = { 20, 4, 180, 9 } } }, After = { 12, 84, 296, 9 }, Btn_NO = { 14, 116, 142, 30 }, Btn_YES = { 164, 116, 142, 30 } } },
		},
	},
	Season = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "MissionNote" }, Page = { { 208, 50, 416, 196 }, { 8, 250, 624, 80 } }, Skin = { Preview = "Panel", ["Preview.Well"] = "Inset" },
		Put = {
			{ "Title", 16, 14, 420, 26 }, BACK, { "Season", 444, 14, 180, 9, Right = true }, { "Left", 424, 28, 200, 9, Right = true },
			{ "Preview", 16, 50, 184, 196, Kids = { Well = { 8, 8, 168, 122 }, ItemName = { 8, 138, 168, 9 }, Kind = { 8, 152, 168, 9 }, State = { 8, 167, 168, 22, Wrap = true } } },
			{ "Level", 218, 58, 190, 17, Left = true }, { "Xp", 420, 64, 194, 9, Right = true }, { "XpBar", 218, 80, 396, 8 },
			{ "Btn_CLAIMALL", 218, 96, 150, 24 }, { "Btn_SKIP", 376, 96, 104, 24 }, { "Btn_PREMIUM", 488, 96, 126, 24 }, { "PremiumNote", 488, 98, 126, 20, Wrap = true, Prose = true },
			{ "Tab_DAY", 218, 128, 127, 20 }, { "Tab_WEEK", 353, 128, 126, 20 }, { "Tab_SEASON", 487, 128, 127, 20 },
			{ "Mission#", At = cells(218, 154, 194, 42, 4, 2), Kids = { Accent = { 0, 0, 3, 42 }, Desc = { 10, 6, 180, 9, Left = true }, Bar = { 10, 19, 180, 5 }, Reward = { 10, 29, 120, 9, Left = true }, Count = { 130, 29, 60, 9, Right = true } } },
			{ "FreeHead", 14, 268, 60, 9, Left = true }, { "PremHead", 14, 306, 60, 9, Left = true }, { "Track", 76, 250, 548, 78 },
			{ "Btn_PREV", 76, 334, 30, 22 }, { "Btn_NEXT", 110, 334, 30, 22 }, { "Foot", 150, 340, 384, 11, Prose = true },
		},
	},
	Rank = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab" }, Page = {}, Skin = { You = "Panel", Info = "Panel", ["Info.Gift#"] = "Inset" },
		Put = {
			{ "HeadTitle", 16, 14, 200, 26 }, BACK, { "Tab_One", 392, 14, 112, 26 }, { "Tab_Two", 512, 14, 112, 26 },
			{ "You", 16, 50, 196, 276, Kids = { Emblem = { 50, 10, 96, 96 }, NoRank = { 60, 30, 76, 52 }, RankName = { 8, 114, 180, 17 }, Points = { 8, 138, 180, 9 }, BarBack = { 12, 152, 172, 8 }, Record = { 8, 168, 180, 9 }, Best = { 8, 184, 180, 9 }, Shield = { 8, 200, 180, 9 }, Ends = { 8, 216, 180, 9 } } },
			{ "Btn_BOARDS", 24, 292, 180, 26 },
			{ "Ladder", 220, 50, 196, 276 }, { "Ladder.Tier_*", At = function(i)
				return 2, (9 - i) * 31, 192, 27
			end, Kids = { Strip = { 0, 0, 4, 27 }, Emblem = { 10, 3, 22, 22 }, Label = { 40, 10, 116, 9, Left = true }, You = { 158, 10, 30, 9 } } },
			{ "Info", 424, 50, 200, 276, Kids = { TierName = { 8, 10, 184, 17 }, Need = { 8, 34, 184, 9 }, NoGifts = { 8, 110, 184, 30, Prose = true, Wrap = true } } },
			{ "Info.Gift#", At = rows(8, 50, 184, 33, 3), Kids = { What = { 8, 5, 170, 12, Left = true, Prose = true }, State = { 8, 20, 170, 9, Left = true } } }, { "Rules", 16, 340, 500, 9, Left = true },
		},
	},
	Boards = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab" }, Page = { { 16, 102, 196, 224 }, { 220, 102, 404, 224 }, { 222, 306, 400, 18, "Inset" } },
		Put = {
			{ "HeadTitle", 16, 14, 300, 26 }, BACK, { "Btn_WORLD", 332, 14, 84, 24 }, { "Btn_FRIENDS", 422, 14, 92, 24 }, { "Btn_HIDE", 520, 14, 104, 24 },
			{ "Tab_Ranked1", 16, 50, 116, 24 }, { "Tab_Ranked2", 139, 50, 116, 24 }, { "Tab_Casual", 262, 50, 116, 24 }, { "Tab_Arcade", 385, 50, 116, 24 }, { "Tab_Streak", 508, 50, 116, 24 },
			{ "Podium", 22, 108, 184, 212 }, { "Mine", 228, 311, 388, 9 },
			{ "Cols", 224, 108, 396, 9, Kids = { Rank = { 4, 0, 46, 9 }, Who = { 72, 0, 130, 9 }, Value = { 232, 0, 48, 9 }, Rate = { 284, 0, 42, 9 }, Main = { 330, 0, 64, 9 } } },
			{ "List", 224, 120, 396, 184 },
			{ "List.Row#", At = rows(0, 0, 396, 24.5, 1.5), Kids = { Chip = { 3, 4, 32, 17 }, Rank = { 4, 8, 30, 9 }, Face = { 42, 2, 21, 21 }, Who = { 72, 8, 132, 9 }, Emblem = { 206, 3, 19, 19 }, Value = { 232, 8, 48, 9 }, Rate = { 284, 8, 42, 9 }, Main = { 330, 8, 64, 9 } } },
			{ "Empty", 240, 196, 364, 24, Prose = true, Wrap = true }, { "Btn_PREV", 16, 334, 30, 22 }, { "Page", 50, 341, 60, 9 }, { "Btn_NEXT", 114, 334, 30, 22 }, { "Btn_RANKED", 440, 334, 96, 22 },
		},
	},
	Profile = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "Card.Rows.Title", "Card.Rows.Banner", "Card.Plate.Stripe" }, Page = { { 256, 50, 368, 184 }, { 256, 242, 368, 84 } }, Skin = { Card = "Panel", ["Card.Plate.Face"] = "Inset" },
		Put = {
			{ "Head", 16, 14, 260, 26 }, BACK,
			{ "Card", 16, 50, 232, 276 }, { "Card.Plate", 8, 8, 216, 76, Kids = { Accent = { 0, 0, 3, 76 }, Face = { 8, 8, 60, 60, Kids = { Art = { 0, 0, 60, 60 } } }, PlateName = { 76, 10, 132, 17 }, PlateTitle = { 76, 34, 132, 9 }, LevelBadge = { 76, 48, 84, 20, Kids = { Lv = { 4, 6, 24, 9 }, Level = { 30, 2, 50, 17 } } } } },
			{ "Card.Rows", 8, 90, 216, 180 }, { "Card.Rows.*", At = function(i) -- (TITLE and BANNER are on the plate)
				return 0, ((i < 3 and i or i - 2) - 1) * 16.3, 216, 16
			end, Kids = { Key = { 2, 4, 100, 9, Left = true }, Value = { 104, 4, 110, 9 } } },
			{ "AchHead", 264, 58, 200, 9 }, { "Achievements", 264, 72, 352, 158 },
			{ "Achievements.*", At = cells(0, 0, 174, 24, 2, 2), Kids = { Medal = { 4, 5, 14, 14 }, Name_ = { 23, 3, 112, 9 }, State = { 136, 3, 35, 9 }, Desc = { 23, 13, 148, 10, Prose = true } } },
			{ "EndHead", 264, 248, 200, 9 }, { "Endings", 264, 260, 352, 62 }, { "Endings.*", At = cells(0, 0, 55, 18, 4, 6), Kids = { Label = { 2, 5, 51, 9 } } },
			{ "Btn_BOARDS", 16, 334, 128, 22, Kids = { Icon = { 6, 6, 10, 10 }, Label = { 20, 7, 104, 9 } } }, { "Btn_REPORT", 152, 334, 90, 22 }, { "Btn_RANK", 250, 334, 90, 22 },
		},
	},
	Progress = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab" }, Page = { { 16, 50, 608, 116 }, { 16, 172, 608, 112 }, { 16, 290, 608, 38 } },
		Put = {
			{ "Title", 16, 14, 230, 26 }, BACK, { "Level", 250, 12, 100, 9, Left = true }, { "XpBar", 350, 13, 170, 8 }, { "Xp", 526, 12, 98, 9, Right = true }, { "Next", 250, 28, 374, 9, Left = true },
			{ "DailyHead", 24, 58, 590, 9 }, { "Daily", 24, 72, 592, 92 },
			{ "Daily.Mission#", At = rows(0, 0, 592, 28, 3), Kids = { Accent = { 0, 0, 3, 28 }, Star = { 9, 8, 12, 12 }, Desc = { 30, 4, 330, 9, Left = true }, Reward = { 30, 16, 330, 9, Left = true }, Count = { 380, 4, 110, 9 }, Bar = { 380, 17, 110, 5 }, Btn_REROLL = { 500, 4, 90, 20 } } },
			{ "WeeklyHead", 24, 180, 590, 9 }, { "Weekly", 24, 193, 592, 90 },
			{ "Weekly.Mission#", At = cells(0, 0, 294, 28, 2, 2), Kids = { Accent = { 0, 0, 3, 28 }, Star = { 9, 8, 12, 12 }, Desc = { 28, 4, 180, 9, Left = true }, Reward = { 28, 16, 180, 9, Left = true }, Count = { 212, 4, 78, 9 }, Bar = { 212, 17, 78, 5 } } },
			{ "GiftHead", 24, 296, 100, 9 }, { "Gift#", At = cells(128, 293, 34, 15, 4, 7), Kids = { Amount = { 2, 4, 30, 9 } } }, { "GiftNext", 24, 312, 370, 11, Prose = true },
			{ "Mastery", 406, 297, 210, 9 }, { "MasteryBar", 406, 312, 210, 7 }, { "Btn_MASTERY", 420, 334, 116, 22 }, { "Btn_SEASON", 296, 334, 116, 22 },
		},
	},
	Mastery = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab" }, Page = {}, Skin = { ["List.Row#"] = "Panel" },
		Put = {
			{ "HeadTitle", 16, 14, 400, 26 }, BACK, { "List", 16, 50, 608, 280 }, { "Total", 424, 24, 200, 9, Right = true }, { "How", 16, 340, 400, 9, Left = true },
			{ "List.Row#", At = cells(0, 0, 200, 43, 4, 3), Kids = { Accent = { 0, 0, 3, 43 }, Face = { 8, 6, 31, 31 }, Who = { 46, 7, 86, 9 }, Level = { 136, 7, 58, 9 }, Bar = { 46, 20, 148, 5 }, Gift = { 46, 29, 148, 9 } } },
		},
	},
	MapSelect = { -- (the stage itself is the picture: the plate top left, the row of stages under the floor)
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "Rule", "Preview.Big", "Grid.Map_*.Label" }, Page = { { 16, 46, 336, 72 }, { 8, 286, 624, 72 } }, Bare = true,
		Put = {
			{ "Title", 16, 14, 420, 26 }, BACK, { "Btn_CONFIRM", 504, 291, 124, 38, Big = true }, { "Hint", 16, 340, 400, 9, Left = true }, { "Grid", 12, 291, 488, 38 },
			{ "Grid.Map_*", At = cells(0, 0, 45, 38, 4, 10), Kids = { Pic = { 2, 2, 41, 34 } } },
			{ "Preview", 24, 52, 320, 62, Kids = { MapName = { 0, 2, 320, 17, Left = true }, Tagline = { 0, 25, 320, 15, Left = true, Prose = true }, Home = { 0, 47, 320, 9, Left = true }, ArtNote = { 0, 47, 320, 9, Left = true } } },
		},
	},
	Credits = {
		Box = "Stage.Box", Away = { "HeadIcon", "TitleSlab", "Rule" }, Page = { { 112, 50, 416, 216 }, { 16, 274, 608, 36 } },
		Put = { { "Title", 16, 14, 260, 26 }, BACK, { "Roll", 120, 54, 400, 208 }, { "Roster", 20, 276, 600, 32 }, { "Thanks", 120, 316, 400, 9 }, { "Hint", 16, 340, 500, 9, Left = true } },
	},
	Report = { Box = "", At = { 130, 16, 380, 328 }, Put = {
		{ "Title", 16, 14, 340, 17 }, { "Who", 16, 42, 100, 9 }, { "Btn_WHO#", At = cells(16, 54, 112, 26, 6, 3) }, { "Why", 16, 124, 100, 9 },
		{ "Btn_Reason#", At = cells(16, 136, 112, 30, 6, 3), Wrap = true }, { "Note", 16, 212, 348, 28 }, { "Answer", 16, 246, 348, 9 }, { "Roblox", 16, 260, 348, 18, Prose = true, Wrap = true },
		{ "Btn_CLOSE", 16, 288, 166, 28 }, { "Btn_SEND", 198, 288, 166, 28 },
	} },
}

return Desk
