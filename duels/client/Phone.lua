--[[
	PHONE LAYOUTS  (StarterPlayerScripts.Duels.Phone)   every menu screen on a small phone
	A short screen (Kit.Compact) shows each menu in its own layout: the panel fills the screen, a header row as tall
	as Roblox's top bar (the title starts to the right of Roblox's buttons, BACK sits on the right), and under it
	stacked panels that scroll. Everything is placed on a canvas 640 wide and 360 high and scaled as one piece, so a
	word is never under 14 px and a button never under 48 (checked at 640x360, 667x375, 932x430 by the tests).
	The screens themselves do not know: this puts their own parts in new places, and puts them back on a big screen.

	Phone.Specs[screen] = {
	  Box = "Stage.Box",                       the panel that becomes the whole screen
	  Pages = { Name = { x, y, w, h, tall } }  scrolling areas; tall = height of what is inside (number or fn(box))
	  Put = { { "Path", x, y, w, h, In = "Page", Wrap = true, Left = true, Flow = true (hidden ones leave no gap; needs At), Fit = true (refit a slanted Plate), Kids = { Name = { x, y, w, h } } } }
	          "Row#" = Row1, Row2 ... ("Map_*" = every Map_ in order): x, y, w, h may come from At = fn(i)
	          a button's Label fills it unless Kids says otherwise
	  Away = { "Path" }                        not shown on a phone
	}
	Phone.Apply(name, frame)   lay a screen out for the size it has now (cheap when nothing changed)
	  At = { x, y, w, h }                      a window: its own place on the canvas instead of the whole screen
	  Top = true                               a tablet: at the top of the screen, not in the middle
	  Fn = function(W) return x, y, w, h end   (in Put) the fight HUD: a place worked out from the phone's own width
	A big screen: the same engine lays out Desk.Specs (Desk.lua) on the same canvas, at a whole number of screen pixels per
	UI pixel (Kit.Unit), with nothing stretched.
	Phone.On() -> bool         Phone.HeadX() -> where the header may start (canvas units)
]]
local GuiService = game:GetService("GuiService")
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Desk = require(script.Parent:WaitForChild("Desk"))

local Phone = {
	W = 640, H = 360,
	Most = 1.4, -- a tablet: the canvas is never drawn bigger than this (a button of 48 = 67 px); the screen sits in the middle
	Wide = 1.3, -- a phone is wider than the canvas: a page may stretch this much sideways (pictures keep their shape)
	Words = 17, -- the most a wrapped line or a button's word may grow to, in canvas units: words in a row stay one size
}

-- how much the canvas grows on an area this size, and how much of the area it then covers (1 = all, on every phone)
function Phone.Fit(a)
	local k = math.min(a.X / Phone.W, a.Y / Phone.H)
	return math.min(k, Phone.Most), k > 0 and math.min(1, Phone.Most / k) or 1
end

function Phone.On()
	return Kit.Compact()
end

-- the width Roblox's own buttons take in the top-left corner, in canvas units
function Phone.HeadX(k)
	local ok, inset = pcall(function()
		return GuiService.TopbarInset
	end)
	local x = ok and typeof(inset) == "Rect" and inset.Min.X - Kit.Left() or 0
	return math.clamp(x / (k or 1) + 8, 116, 240)
end

-- the canvas on an area: its height scale, its width scale (a page fills the phone from side to side)
function Phone.Span(a)
	local k = Phone.Fit(a)
	return k, math.clamp(a.X / Phone.W, k, k * Phone.Wide)
end

-- a header row between Roblox's buttons and the page's own (canvas units): x moves right as the buttons need more room
function Phone.Head(x, headX, right)
	right = right or 512
	return x >= right and x or right - (right - math.max(x, 124)) * (right - math.max(headX, 124)) / (right - 124)
end
-- a square picture, face or button stays square when its page is stretched sideways
local function square(w, h)
	return math.max(w, h) <= 130 and math.abs(w - h) <= 0.12 * math.max(w, h)
end

local HEAD = { 0, 4, 0, 48 }
local function back(name)
	return { name or "Btn_BACK", 520, HEAD[2], 112, HEAD[4] }
end
local function title(name, w)
	return { name or "Title", 124, 14, w or 270, 28, Left = true, Head = true }
end
local MISSION = {
	Accent = { 0, 0, 4, 60 }, Star = { 12, 18, 24, 24 }, Desc = { 46, 4, 350, 34, Wrap = true, Left = true },
	Reward = { 46, 40, 350, 16, Left = true }, Count = { 404, 10, 116, 16 }, Bar = { 404, 36, 116, 6 }, Btn_REROLL = { 528, 6, 94, 48 },
}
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
-- SETTINGS: a page of "words, button" rows
local function pairsOf(list)
	local out = {}
	for i, k in ipairs(list) do
		out[k .. "Key"] = { 4, (i - 1) * 54 + 16, 330, 16, Left = true }
		out["Btn_" .. k] = { 344, (i - 1) * 54 + 2, 270, 48 }
	end
	return out
end
local AUDIO, ACCESS = pairsOf({ "Music", "Sfx", "Voice", "Ui", "Shake" }), pairsOf({ "ReduceFlash", "BlockToggle", "LargeText", "SafeColors", "StillMenus", "OneHanded", "Quality" })
local TOUCH = pairsOf({ "Arrows", "Simple", "Haptics" })
TOUCH.EditKey, TOUCH.Btn_Edit = { 4, 178, 330, 16, Left = true }, { 344, 164, 270, 48 }
TOUCH.TouchNote = { 4, 220, 610, 108, Wrap = true, Left = true }
AUDIO.AudioNote = { 4, 276, 610, 52, Wrap = true, Left = true }
ACCESS.OneHandedNote = { 4, 384, 610, 72, Wrap = true, Left = true }

-- THE FIGHT: under Roblox's buttons, over the whole width: each side's portrait in its corner, a long health bar that
-- ends under the clock, below it the meter, the round lanterns and the name. The clock hangs in the middle of the top
-- edge, PAUSE in the right corner; the cooldowns are on the touch buttons themselves
Phone.BarY = 54 -- units: where the bars start (Roblox's buttons end above it)
local function hudSide(i)
	local r, y0 = i == 2, Phone.BarY
	local function at(place, kids)
		return { "", Fn = function(W)
			local x, y, w, h = place(W)
			return r and W - x - w or x, y, w, h
		end, Kids = kids }
	end
	local function box(x, y, w, h, kids)
		return at(function()
			return x, y0 + y, w, h
		end, kids)
	end
	local function bar(y, h) -- from the portrait to the middle
		return at(function(W)
			return 58, y0 + y, W / 2 - 58 - 6, h
		end)
	end
	local list = {
		Portrait = box(8, 0, 46, 46, { CpuTag = { 0, 47, 46, 15 }, State = { 0, 31, 46, 15 } }), Bar = bar(1, 17), Ko = bar(-3, 24), Guard = bar(20, 3),
		Meter = at(function(W)
			return 58, y0 + 26, math.min(170, W / 2 - 58 - 146), 18
		end),
		FighterName = at(function(W)
			return W / 2 - 140, y0 + 27, 100, 17
		end), Call = box(60, 50, 176, 15),
		Combo = { "", Fn = function(W)
			return r and W - 184 or 8, y0 + 70, 176, 66
		end, Kids = { Hits = { 0, 0, 176, 26 }, Damage = { 0, 29, 176, 16 }, Callout = { 0, 48, 176, 15 } } },
	}
	for n = 1, 2 do
		list["Pip" .. i .. "_" .. n] = at(function(W)
			return W / 2 - 6 - n * 16, y0 + 29, 12, 12
		end)
	end
	local out = {}
	for k, e in pairs(list) do
		e[1] = k:find("^Pip") and k or k .. i
		table.insert(out, e)
	end
	table.insert(out, { "Partner" .. (i + 2), Fn = function(W)
		return r and W - 198 or 30, y0 + 68, 168, 20
	end, Kids = { Who = { 4, 0, 160, 14 }, Back = { 4, 14, 160, 5 }, Face = { r and 170 or -22, 0, 20, 20 } } })
	return out
end
local HUD = { { "Clock", Fn = function(W)
	return W / 2 - 34, 2, 68, 48
end, Kids = { Timer = { 4, 3, 60, 27 }, Round = { 1, 31, 66, 15 } } }, { "Btn_PAUSE", Fn = function(W)
	return W - 54, 2, 48, 48
end } }
for i = 1, 2 do
	for _, e in ipairs(hudSide(i)) do
		table.insert(HUD, e)
	end
end

Phone.Specs = {
	Hud = { Box = "", Top = true, Away = { "Ability1_#", "Ability2_#", "Ability3_#", "Plate", "Keys", "TrainingTag" }, Put = HUD },
	TrainingPanel = { Box = "", Top = true, Away = { "Inputs" }, Put = { { "Frames", 160, 104, 320, 62, Kids = { Title = { 8, 4, 150, 15 }, Result = { 160, 4, 152, 15 }, Body = { 8, 24, 304, 34, Wrap = true } } } } },
	Pause = { Box = "", Put = { { "Title", 180, 12, 280, 26 } } }, -- (its buttons: Menu.LayoutPause)
	Results = { Box = "", Away = { "Quote", "Band.WinnerTitle", "Rewards.TotalWord", "Rewards.Head", "Rewards.TotalCoin" }, Put = {
		{ "Outcome", 120, 10, 400, 24, Up = true }, { "ArcadeLine", 236, 38, 396, 16 },
		{ "Spot", -21, 108, 256, 196 }, { "ArtBox", -2, 90, 218, 196 }, { "VictoryFx", -53, 54, 320, 232 }, { "Step1", 23, 283, 168, 8 }, { "Step2", 32, 290, 150, 7 }, { "Step3", 46, 296, 122, 6 },
		{ "LoserBox", 160, 206, 70, 80 }, { "Band", 226, 38, 406, 32, Kids = { Winner = { 10, 6, 386, 20 } } },
		{ "Stats", 236, 74, 396, 124, Kids = { Row3 = { 4, 51, 388, 24 }, Row5 = { 4, 99, 388, 23 }, S11 = { 8, 7, 190, 14 }, S12 = { 200, 7, 90, 14 }, S13 = { 296, 7, 92, 14 }, S21 = { 8, 31, 190, 14 }, S22 = { 200, 31, 90, 14 }, S23 = { 296, 31, 92, 14 }, S31 = { 8, 55, 190, 14 }, S32 = { 200, 55, 90, 14 }, S33 = { 296, 55, 92, 14 }, S41 = { 8, 79, 190, 14 }, S42 = { 200, 79, 90, 14 }, S43 = { 296, 79, 92, 14 }, S51 = { 8, 103, 232, 14 }, S52 = { 242, 103, 48, 14 }, S53 = { 296, 103, 92, 14 } } },
		{ "Rewards", 236, 202, 396, 100, Kids = { List = { 8, 6, 250, 88 }, Total = { 280, 8, 106, 18 }, TotalXp = { 280, 30, 106, 15 }, Level = { 270, 52, 116, 15 }, LevelBar = { 270, 74, 116, 8 } } },
		{ "Btn_REMATCH", 8, 306, 150, 50 }, { "Btn_CHARACTERS", 166, 306, 158, 50 }, { "Btn_MAINMENU", 332, 306, 150, 50 }, { "Btn_REPORT", 490, 306, 142, 50 }, { "RivalReady", 8, 288, 150, 16 },
	} },
	StageCard = { Box = "", At = { 20, 64, 600, 64 }, Away = { "Kicker" }, Put = { { "MapName", 14, 6, 570, 32 }, { "Tagline", 14, 46, 580, 15 } } },
	Tutorial = { Box = "", At = { 82, 54, 456, 122 }, Put = { { "Head", 10, 8, 320, 15 }, { "Lantern1", 340, 8, 12, 14 }, { "Lantern2", 358, 8, 12, 14 }, { "Lantern3", 376, 8, 12, 14 }, { "Lantern4", 394, 8, 12, 14 }, { "Lantern5", 412, 8, 12, 14 }, { "Lantern6", 430, 8, 12, 14 }, { "Gift", 10, 70, 436, 20 }, { "Time", 40, 74, 376, 10 }, { "Objective", 10, 28, 436, 36, Wrap = true } } },
	Confirm = { Box = "", At = { 50, 60, 540, 230 }, Put = { { "Title", 16, 14, 508, 26 }, { "Body", 16, 50, 508, 92, Wrap = true } } },
	Report = { Box = "", At = { 2, 0, 636, 360 }, Put = {
		{ "Title", 124, 14, 380, 24 }, { "Who", 14, 54, 100, 15 }, { "Btn_WHO#", At = cells(14, 72, 198, 48, 7, 3), Wrap = true }, { "Why", 14, 126, 100, 15 },
		{ "Btn_Reason#", At = cells(14, 144, 198, 48, 7, 3), Wrap = true }, { "Note", 14, 250, 608, 30 }, { "Answer", 14, 284, 608, 15 },
		{ "Btn_CLOSE", 14, 304, 150, 48 }, { "Btn_SEND", 440, 304, 182, 48 }, { "Roblox", 172, 304, 260, 48, Wrap = true },
	} },
	Feedback = { Box = "", At = { 2, 0, 636, 360 }, Put = {
		{ "Title", 124, 14, 380, 24 }, { "What", 14, 48, 400, 15 }, { "Btn_Kind#", At = cells(14, 68, 198, 48, 7, 3) },
		{ "Note", 14, 124, 608, 86 }, { "Answer", 14, 216, 500, 15 }, { "Count", 522, 216, 100, 15 },
		{ "Btn_RATE", 14, 238, 300, 48 }, { "Btn_JOIN", 322, 238, 300, 48 }, { "Btn_CLOSE", 14, 304, 150, 48 }, { "Btn_SEND", 440, 304, 182, 48 }, { "Like", 172, 304, 260, 48, Wrap = true },
	} },
	TutorialPrompt = { Box = "", Away = { "Btn_PLAYTUTORIAL.KeyCap", "Btn_SKIP.KeyCap" }, At = { 80, 60, 480, 240 }, Put = { { "Line", 20, 58, 440, 40, Wrap = true }, { "Line2", 20, 106, 440, 50, Wrap = true }, { "Btn_PLAYTUTORIAL", 14, 180, 222, 50, Kids = { Label = { 8, 16, 206, 18 } } }, { "Btn_SKIP", 244, 180, 222, 50, Kids = { Label = { 8, 16, 206, 18 } } } } },
	Progress = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 58, 624, 298, 838 } },
		Away = { "HeadIcon" },
		Put = {
			title(), back(), { "Btn_SEASON", 400, 4, 112, 48, Keep = true },
			{ "Level", 0, 2, 150, 20, In = "Body", Left = true }, { "XpBar", 160, 6, 270, 12, In = "Body" }, { "Xp", 440, 4, 180, 16, In = "Body" }, { "Next", 0, 28, 620, 16, In = "Body", Left = true },
			{ "DailyHead", 0, 54, 620, 16, In = "Body", Left = true },
			{ "Daily", 0, 76, 624, 192, In = "Body" }, { "Daily.Mission#", At = rows(0, 0, 624, 60, 6), Kids = MISSION },
			{ "WeeklyHead", 0, 278, 620, 16, In = "Body", Left = true },
			{ "Weekly", 0, 300, 624, 324, In = "Body" }, { "Weekly.Mission#", At = rows(0, 0, 624, 60, 6), Kids = MISSION },
			{ "GiftHead", 0, 636, 620, 16, In = "Body", Left = true },
			{ "Gift#", At = cells(0, 658, 82, 28, 8, 7), In = "Body", Kids = { Amount = { 4, 5, 74, 18 } } },
			{ "GiftNext", 0, 692, 620, 34, In = "Body", Wrap = true, Left = true },
			{ "Mastery", 0, 736, 620, 16, In = "Body", Left = true }, { "MasteryBar", 0, 760, 620, 10, In = "Body" }, { "Btn_MASTERY", 0, 782, 200, 48, In = "Body" },
		},
	},
	Season = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 58, 624, 298, 882 } },
		Away = { "HeadIcon", "Season", "Btn_PREV", "Btn_NEXT", "Foot", "MissionNote" }, -- (the row is dragged)
		Put = {
			title("Title", 388), back(),
			{ "Preview", 2, 2, 212, 218, In = "Body", Kids = { Well = { 6, 6, 200, 106 }, ItemName = { 6, 116, 200, 34, Wrap = true }, Kind = { 4, 151, 204, 30, Wrap = true }, State = { 6, 182, 200, 32, Wrap = true } } },
			{ "Level", 224, 2, 190, 20, In = "Body", Left = true }, { "Xp", 420, 4, 202, 16, In = "Body" }, { "XpBar", 224, 28, 398, 10, In = "Body" },
			{ "Btn_CLAIMALL", 226, 48, 190, 52, In = "Body", Wrap = true }, { "Btn_PREMIUM", 428, 48, 192, 52, In = "Body", Wrap = true }, { "PremiumNote", 428, 52, 192, 44, In = "Body", Wrap = true },
			{ "Btn_SKIP", 226, 110, 190, 50, In = "Body", Wrap = true }, { "Left", 224, 172, 398, 16, In = "Body", Left = true },
			{ "FreeHead", 0, 228, 300, 16, In = "Body", Left = true }, { "Track", 0, 248, 624, 166, In = "Body" }, { "PremHead", 0, 418, 300, 16, In = "Body", Left = true },
			{ "Tab_DAY", 2, 442, 200, 48, In = "Body" }, { "Tab_WEEK", 210, 442, 202, 48, In = "Body" }, { "Tab_SEASON", 420, 442, 202, 48, In = "Body" },
			{ "Mission#", At = rows(0, 498, 624, 58, 6), In = "Body", Kids = { Accent = { 0, 0, 4, 58 }, Desc = { 14, 6, 430, 20, Left = true }, Reward = { 14, 34, 430, 16, Left = true }, Count = { 460, 8, 154, 16 }, Bar = { 460, 36, 154, 8 } } },
		},
	},
	Profile = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 58, 624, 298, 1316 } },
		Away = { "HeadIcon", "Card.Plate.Face" },
		Put = {
			title("Head"), back(),
			{ "Btn_BOARDS", 0, 0, 240, 48, In = "Body", Kids = { Icon = { 10, 12, 24, 24 }, Label = { 42, 14, 190, 20 } } }, { "Btn_REPORT", 248, 0, 184, 48, In = "Body" }, { "Btn_RANK", 440, 0, 184, 48, In = "Body" },
			{ "Card", 0, 58, 624, 440, In = "Body" },
			{ "Card.Plate", 8, 8, 608, 70, Kids = { PlateName = { 16, 8, 470, 28, Left = true }, PlateTitle = { 16, 44, 470, 18, Left = true }, LevelBadge = { 526, 7, 72, 56 } } },
			{ "Card.Rows", 8, 86, 608, 346 },
			{ "Card.Rows.*", At = rows(0, 0, 608, 26, 0.6), Kids = { Key = { 8, 5, 190, 16, Left = true }, Value = { 204, 5, 396, 16 } } },
			{ "AchHead", 0, 510, 620, 18, In = "Body", Left = true },
			{ "Achievements", 0, 534, 624, 552, In = "Body" },
			{ "Achievements.*", At = rows(0, 0, 624, 42, 4), Kids = { Medal = { 6, 11, 20, 20 }, Name_ = { 36, 3, 440, 17, Left = true }, Desc = { 36, 23, 440, 16, Left = true }, State = { 484, 13, 132, 16 } } },
			{ "EndHead", 0, 1092, 620, 18, In = "Body", Left = true },
			{ "Endings", 0, 1114, 624, 200, In = "Body" }, { "Endings.*", At = cells(0, 0, 98, 48, 7, 6) },
		},
	},
	Shop = {
		Box = "Stage.Box",
		Pages = { Tabs = { 4, 58, 146, 246, 648 }, List = { 152, 110, 280, 246, 552 } },
		Away = { "TitleBanner", "Trim", "Stud", "Foot", "TestTag", "TopBar.Purse.CoinName", "Btn_BACK.Label", "Tab_*.Icon", "Card#.Stud", "Card#.Kind", "Panel.Stud", "Panel.Desc", "Chip_*" }, -- (KIND turns through the kinds)
		Put = {
			{ "Btn_BACK", 584, 4, 48, 48, Bare = true },
			{ "TopBar", 124, 4, 452, 48, Kids = { Purse = { 4, 4, 150, 40, Kids = { Coins = { 32, 11, 114, 18, Left = true } } }, Search = { 160, 0, 288, 48 }, Btn_OWNED = { 28, 54, 420, 48 } } },
			{ "Tab_*", At = rows(0, 0, 144, 48, 6), In = "Tabs", Flow = true, Kids = { Label = { 2, 16, 140, 16 } } },
			{ "Load#", At = cells(152, 58, 62, 48, 4, 5), Wrap = true },
			{ "Btn_WEAR", 486, 58, 72, 48 }, { "Btn_SAVE", 562, 58, 72, 48 }, { "Btn_KIND", 4, 308, 146, 48, Wrap = true },
			{ "Card#", At = cells(0, 2, 136, 158, 6, 2), In = "List", Kids = { Well = { 5, 5, 126, 74 }, ItemName = { 2, 82, 132, 48, Wrap = true }, PriceBox = { 4, 134, 128, 20, Kids = { Price = { 1, 2, 126, 16 } } }, Ribbon = { 54, 2, 80, 18, Kids = { Label = { 3, 2, 74, 14 } } } } },
			{ "Btn_PREV", 0, 498, 80, 48, In = "List" }, { "Page", 84, 514, 108, 16, In = "List" }, { "Btn_NEXT", 196, 498, 80, 48, In = "List" }, { "Empty", 152, 200, 250, 34, Wrap = true },
			{ "Panel", 436, 110, 200, 246, Kids = { Well = { 6, 6, 188, 92 }, ItemName = { 4, 102, 192, 34, Wrap = true }, Kind = { 4, 138, 192, 30, Wrap = true }, PriceLine = { 4, 171, 192, 18, Kids = { Coin = { 26, 0, 18, 18 } } }, Btn_ACTION = { 6, 193, 188, 48 } } },
			{ "Modal.Window", 100, 70, 440, 220, Kids = { Question = { 12, 14, 416, 44, Wrap = true }, PriceLine = { 60, 66, 320, 26 }, After = { 12, 104, 416, 18 }, Btn_YES = { 16, 150, 196, 54 }, Btn_NO = { 228, 150, 196, 54 } } },
		},
	},
	Settings = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 112, 624, 244, function(box)
			local c, a = box:FindFirstChild("Controls", true), box:FindFirstChild("Access", true)
			return c and c.Visible and 1000 or (a and a.Visible and 470 or 330)
		end } },
		Away = { "HeadIcon", "Hint", "Audio.Level#", "Audio.Stripe#", "Audio.Says_*", "Access.Says_*", "TouchTab.Says_*", "Access.Stripe#", "TouchTab.Stripe#", "Controls.Stripe" },
		Put = {
			title("Title", 150), back(), { "Btn_RESET", 290, 4, 222, 48 },
			{ "Tab_AUDIO", 8, 58, 150, 48 }, { "Tab_ACCESS", 166, 58, 150, 48 }, { "Tab_CONTROLS", 324, 58, 150, 48 }, { "Tab_TOUCH", 482, 58, 150, 48 },
			{ "Audio", 0, 0, 624, 330, In = "Body", Kids = AUDIO },
			{ "Access", 0, 0, 624, 470, In = "Body", Kids = ACCESS },
			{ "TouchTab", 0, 0, 624, 330, In = "Body", Kids = TOUCH },
			{ "Controls", 0, 0, 624, 1000, In = "Body", Kids = { HeadAction = { 4, 2, 280, 16, Left = true }, HeadKey = { 300, 2, 150, 16 }, HeadPad = { 460, 2, 160, 16 } } },
			{ "Controls.Name_*", At = rows(4, 42, 290, 16, 36), Left = true }, { "Controls.Key_*", At = rows(300, 26, 150, 48, 4) }, { "Controls.Pad_*", At = rows(460, 42, 160, 16, 36) },
			{ "Clash", 8, 298, 624, 58, Kids = { Text = { 10, 4, 330, 50, Wrap = true, Left = true }, Btn_SWAP = { 350, 5, 130, 48 }, Btn_CANCEL = { 486, 5, 130, 48 } } },
		},
	},
	Boards = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 162, 624, 140, 232 } },
		Away = { "Podium", "HeadTitle", "HeadIcon" },
		Put = {
			{ "Tab_Ranked1", 8, 58, 120, 48, Wrap = true }, { "Tab_Ranked2", 134, 58, 120, 48, Wrap = true }, { "Tab_Casual", 260, 58, 120, 48, Wrap = true }, { "Tab_Arcade", 386, 58, 120, 48, Wrap = true }, { "Tab_Streak", 512, 58, 120, 48, Wrap = true },
			{ "Btn_RANKED", 124, 4, 180, 48 }, { "Btn_HIDE", 312, 4, 200, 48 }, back(),
			{ "Btn_WORLD", 8, 110, 120, 48 }, { "Btn_FRIENDS", 134, 110, 130, 48 }, { "Mine", 274, 114, 358, 40, Wrap = true },
			{ "Cols", 0, 0, 624, 18, In = "Body", Kids = { Rank = { 0, 1, 74, 16, Left = true }, Who = { 108, 1, 230, 16, Left = true }, Value = { 372, 1, 66, 16, Left = true }, Rate = { 442, 1, 60, 16, Left = true }, Main = { 508, 1, 116, 16, Left = true } } },
			{ "List", 0, 20, 624, 210, In = "Body" },
			{ "List.Row#", At = rows(0, 0, 624, 28, 2), Kids = { Chip = { 2, 3, 62, 22 }, Rank = { 4, 6, 58, 16 }, Face = { 72, 1, 26, 26 }, Who = { 108, 6, 230, 16, Left = true }, Emblem = { 342, 2, 24, 24 }, Value = { 372, 6, 66, 16, Left = true }, Rate = { 442, 6, 60, 16, Left = true }, Main = { 508, 6, 116, 16, Left = true } } },
			{ "Empty", 40, 200, 560, 40, Wrap = true },
			{ "Btn_PREV", 200, 306, 80, 48 }, { "Page", 286, 322, 70, 16 }, { "Btn_NEXT", 362, 306, 80, 48 },
		},
	},
	Mastery = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 58, 624, 298, 9 * 68 } },
		Away = { "HeadTitle", "HeadIcon", "How" },
		Put = {
			{ "Total", 124, 18, 380, 20, Left = true }, back(),
			{ "List", 0, 0, 624, 9 * 68, In = "Body" },
			{ "List.Row#", At = cells(0, 0, 308, 62, 6, 2), Kids = { Accent = { 0, 0, 4, 62 }, Face = { 10, 6, 50, 50 }, Who = { 68, 5, 150, 18, Left = true }, Level = { 222, 5, 80, 18 }, Bar = { 68, 28, 232, 6 }, Gift = { 68, 40, 232, 16, Left = true } } },
		},
	},
	Rank = {
		Box = "Stage.Box",
		Pages = { Steps = { 206, 58, 196, 298, 468 }, Gifts = { 408, 58, 226, 298, 554 } },
		Away = { "Rules", "You.Ends", "HeadTitle", "HeadIcon" },
		Put = {
			{ "Tab_One", 124, 4, 190, 48 }, { "Tab_Two", 322, 4, 190, 48 }, back(),
			{ "You", 6, 58, 194, 246, Kids = { Emblem = { 61, 4, 72, 72 }, NoRank = { 75, 20, 44, 44 }, RankName = { 5, 80, 184, 18, Wrap = false }, Points = { 5, 98, 184, 46, Wrap = true }, BarBack = { 12, 146, 170, 6 }, Record = { 5, 156, 184, 15 }, Best = { 5, 174, 184, 46, Wrap = true }, Shield = { 5, 222, 184, 16 } } },
			{ "Btn_BOARDS", 6, 308, 194, 48 },
			{ "Ladder", 0, 0, 190, 468, In = "Steps" },
			{ "Ladder.Tier_*", At = function(i)
				return 0, (9 - i) * 52, 190, 48
			end, Kids = { Strip = { 0, 0, 4, 48 }, Emblem = { 8, 10, 28, 28 }, Label = { 42, 6, 104, 36, Wrap = true, Left = true }, You = { 146, 17, 42, 14 } } },
			{ "Info", 0, 0, 220, 554, In = "Gifts", Kids = { TierName = { 4, 4, 212, 20 }, Need = { 4, 28, 212, 16 }, NoGifts = { 4, 70, 212, 50, Wrap = true } } },
			{ "Info.Gift#", At = rows(4, 52, 212, 78, 4), Kids = { What = { 6, 4, 202, 50, Wrap = true, Left = true }, State = { 6, 58, 202, 15, Left = true } } },
		},
	},
	MapSelect = {
		Box = "Stage.Box",
		Pages = { Maps = { 8, 58, 380, 298, 560 } },
		Away = { "HeadIcon", "Hint", "Rule", "Preview.ArtNote" },
		Put = {
			title(), back(), { "Btn_CONFIRM", 396, 306, 236, 50 },
			{ "Grid", 0, 0, 380, 560, In = "Maps" },
			{ "Grid.Map_*", At = cells(2, 2, 184, 104, 6, 2), Kids = { Pic = { 0, 0, 184, 66 }, Label = { 2, 68, 180, 34, Wrap = true } } },
			{ "Preview", 396, 58, 236, 240, Kids = { Big = { 0, 0, 236, 118 }, MapName = { 0, 124, 236, 36, Left = true, Wrap = true }, Tagline = { 0, 168, 236, 40, Wrap = true, Left = true }, Home = { 0, 212, 236, 28, Wrap = true, Left = true } } },
		},
	},
	Party = {
		Box = "Stage.Box",
		Pages = { Lobby = { 8, 58, 624, 298, function(box)
			local i = box:FindFirstChild("In", true)
			return i and i.Visible and 850 or 298
		end } },
		Away = { "HeadIcon", "Note" },
		Put = {
			title("Title", 200), back(),
			{ "Out", 0, 0, 624, 298, In = "Lobby", Kids = {
				CreateHelp = { 10, 76, 290, 40, Wrap = true }, JoinTitle = { 324, 3, 290, 16 }, CodeBox = { 324, 24, 160, 48 }, Rules = { 10, 140, 604, 100, Wrap = true } } },
			{ "Out.Btn_CREATE", 10, 16, 290, 56 }, { "Out.Btn_JOIN", 494, 24, 120, 48 },
			{ "In", 0, 0, 624, 850, In = "Lobby" },
			{ "In.CodeBar", 0, 0, 400, 56, Kids = { CodeKey = { 6, 20, 62, 16, Left = true }, Code = { 72, 12, 94, 32, Left = true }, ModeTag = { 166, 16, 54, 24 } } }, { "In.CodeBar.Btn_INVITEFRIENDS", 226, 4, 170, 48 },
			{ "In.Btn_START", 410, 0, 210, 56 }, { "In.Status", 0, 64, 616, 16, Left = true },
			{ "In.Btn_PLAN*", At = cells(0, 86, 201, 48, 8, 3) },
			{ "In.Side1", 0, 142, 306, 210, Kids = { Title = { 8, 4, 290, 18 } } }, { "In.Side2", 314, 142, 306, 210, Kids = { Title = { 8, 4, 290, 18 } } },
			{ "In.Side1.Seat#", At = rows(4, 28, 298, 86, 6), Kids = { FaceBox = { 14, 10, 66, 66 }, Who = { 88, 6, 116, 18, Left = true }, Host = { 206, 7, 90, 16 }, Fighter = { 88, 28, 116, 54, Wrap = true, Left = true }, Btn_KICK = { 212, 32, 82, 48 } } },
			{ "In.Side2.Seat#", At = rows(4, 28, 298, 86, 6), Kids = { FaceBox = { 14, 10, 66, 66 }, Who = { 88, 6, 116, 18, Left = true }, Host = { 206, 7, 90, 16 }, Fighter = { 88, 28, 116, 54, Wrap = true, Left = true }, Btn_KICK = { 212, 32, 82, 48 } } },
			{ "In.Btn_FIGHTER", 0, 360, 201, 48 }, { "In.Btn_LEAVE", 209, 360, 201, 48 }, { "In.Btn_SIDE", 418, 360, 201, 48 },
			{ "In.Btn_MODE", 0, 414, 201, 48 }, { "In.Btn_MAP", 209, 414, 410, 48 },
			{ "In.Server", 0, 470, 620, 372, Kids = { Title = { 8, 8, 600, 18 }, NoOne = { 30, 70, 560, 60, Wrap = true } } },
			{ "In.Server.Row#", At = rows(6, 34, 608, 52, 4), Kids = { Who = { 12, 17, 400, 18, Left = true }, Btn_INVITE = { 446, 2, 156, 48 } } },
		},
	},
	Credits = {
		Box = "Stage.Box",
		Pages = { Body = { 8, 58, 624, 298, 298 } },
		Away = { "HeadIcon", "Hint", "Roster" },
		Put = { title(), back(), { "Roll", 0, 0, 624, 268, In = "Body" }, { "Thanks", 0, 276, 624, 16, In = "Body" } },
	},
}

-- FINDING THE PARTS ----------------------------------------------------------------------------------------
local found = Kit.Theme.Notes() -- [frame] = { Parts, Pages, On, ... }

local function child(o, name)
	return o:FindFirstChild(name)
end

-- "A.B#" -> every part it names, in order
local function resolve(box, path)
	local list = { box }
	for seg in string.gmatch(path, "[^%.]+") do
		local nxt = {}
		for _, o in ipairs(list) do
			if seg:sub(-1) == "#" then
				local i = 1
				while child(o, seg:sub(1, -2) .. i) do
					table.insert(nxt, child(o, seg:sub(1, -2) .. i))
					i += 1
				end
				-- (several with the same name and number: take them all)
				if #nxt > 0 then
					local seen = {}
					for _, x in ipairs(nxt) do
						seen[x] = true
					end
					for _, x in ipairs(o:GetChildren()) do
						if x:IsA("GuiObject") and not seen[x] and x.Name:match("^" .. seg:sub(1, -2) .. "%d+$") then
							table.insert(nxt, x)
						end
					end
				end
			elseif seg:sub(-1) == "*" then
				for _, x in ipairs(o:GetChildren()) do
					if x:IsA("GuiObject") and x.Name:sub(1, #seg - 1) == seg:sub(1, -2) then
						table.insert(nxt, x)
					end
				end
			else
				for _, x in ipairs(o:GetChildren()) do
					if x.Name == seg and x:IsA("GuiObject") then
						table.insert(nxt, x)
					end
				end
			end
		end
		list = nxt
	end
	return list
end

local function props(o)
	local isText = o:IsA("TextLabel") or o:IsA("TextButton")
	return { Parent = o.Parent, Position = o.Position, Size = o.Size, AnchorPoint = o.AnchorPoint, TextWrapped = isText and o.TextWrapped or nil, TextXAlignment = isText and o.TextXAlignment or nil }
end

local function build(name, frame, spec, desk)
	local box = frame
	for seg in string.gmatch(spec.Box, "[^%.]+") do
		box = box and child(box, seg)
	end
	if not box then
		return nil
	end
	local S = { Box = box, Spec = spec, Desk = desk, Was = {}, Order = {}, Faces = {}, Pages = {}, Holders = {} }
	local function keep(o)
		if not S.Was[o] then
			S.Was[o] = props(o)
			table.insert(S.Order, o)
		end
	end
	keep(box)
	for id in pairs(spec.Pages or {}) do
		local page = Kit.make("ScrollingFrame", { Name = "Phone" .. id, BackgroundTransparency = 1, Visible = false, ScrollBarThickness = 6, ScrollBarImageColor3 = Kit.C.Gold, CanvasSize = UDim2.new(), ClipsDescendants = true, ZIndex = box.ZIndex + 1 }, box)
		pcall(function()
			page.ScrollingDirection = Enum.ScrollingDirection.Y
			page.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
		end)
		S.Pages[id] = page
		S.Holders[id] = Kit.make("Frame", { Name = "All", BackgroundTransparency = 1 }, page)
	end
	if desk and spec.Page then
		Phone.Page(S, box, spec)
	end
	S.Aside = Kit.make("Frame", { Name = "PhoneAside", ZIndex = box:IsA("GuiObject") and box.ZIndex or 1, Visible = false, BackgroundTransparency = 1 }, box)
	-- one flat list of { Object, x, y, w, h (canvas units), parent's size }
	S.Items, S.Away, S.Fixed = {}, {}, {}
	for _, rule in ipairs(box:GetChildren()) do
		if rule:IsA("UIAspectRatioConstraint") or rule:IsA("UISizeConstraint") then
			S.Fixed[rule] = box
		end
	end
	local away = table.clone(spec.Away or {})
	if not desk then -- (a phone's header is only its words: no red mark beside them, no line under them)
		table.insert(away, "TitleSlab")
		table.insert(away, "Rule")
		table.insert(away, "Btn_BACK.Icon")
	end
	for _, path in ipairs(away) do
		for _, o in ipairs(resolve(box, path)) do
			keep(o)
			table.insert(S.Away, o)
		end
	end
	local size = { [box] = spec.At and { spec.At[3], spec.At[4] } or { Phone.W, Phone.H } }
	local function put(o, e, x, y, w, h, within)
		keep(o)
		local fixed = o:FindFirstChildOfClass("UIAspectRatioConstraint")
		if fixed and o ~= box then
			S.Fixed[fixed] = o -- (its own shape rule would fight the phone place)
		end
		size[o] = { w, h }
		if e.Prose and o:IsA("TextLabel") then -- (the readable font, in this layout)
			S.Faces[o] = o:GetAttribute("Face") or "auto"
			Kit.useFace(o, "prose")
		end
		table.insert(S.Items, { O = o, X = x, Y = y, W = w, H = h, E = e, In = within, Up = not within and o.Parent or nil })
		for k, kid in pairs(e.Kids or {}) do
			for _, c in ipairs(resolve(o, k)) do
				local x, y, w2, h2 = kid[1], kid[2], kid[3], kid[4]
				if kid.At then
					x, y, w2, h2 = kid.At(tonumber(c.Name:match("%d+$")) or 1)
				end
				put(c, kid, x, y, w2, h2)
			end
		end
		local label = not e.Bare and o:IsA("GuiButton") and child(o, "Label")
		if label and not (e.Kids and e.Kids.Label) then
			if desk then -- (whole UI pixels: 9 is one line of small letters)
				local lh = e.Wrap and 18 or (e.Big and 17 or 9)
				put(label, { Wrap = e.Wrap }, 4, math.floor((h - lh) / 2 + 0.5) + (e.Wrap and 0 or 1), w - 8, lh)
			else
				put(label, { Wrap = e.Wrap }, w * 0.04, h * (e.Wrap and 0.12 or 0.3), w * 0.92, h * (e.Wrap and 0.76 or 0.4))
			end
		end
	end
	for _, e in ipairs(spec.Put) do
		for i, o in ipairs(resolve(box, e[1])) do
			local x, y, w, h = e[2], e[3], e[4], e[5]
			if e.Fn then
				x, y, w, h = e.Fn(Phone.W, Phone.H)
			end
			if e.At then
				x, y, w, h = e.At(i)
			end
			put(o, e, x, y, w, h, e.In)
		end
	end
	for _, it in ipairs(S.Items) do
		it.Of = it.Up and size[it.Up]
	end
	return S
end

-- A PAGE (Desk only): the box itself is not drawn. Behind its parts: a shade over the backdrop and the panels of
-- Page = { { x, y, w, h, Kind, Bar }, ... }; Skin = { name = kind } gives a part of the screen itself a panel's frame
function Phone.Page(S, box, spec)
	S.Clear = box.BackgroundTransparency
	box.BackgroundTransparency = 1
	local C, Theme = Kit.C, Kit.Theme
	local page = child(box, "PageBack")
	if page then
		page.Visible = true
		if not child(page, "Shade") then
			Kit.canvas(page, Phone.W, Phone.H)
			Kit.make("Frame", { Name = "Shade", Visible = not spec.Bare, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, Position = UDim2.fromScale(-1.5, -1), Size = UDim2.fromScale(4, 3) }, page)
			S.Sheet = Kit.make("Frame", { Name = "Sheet", BackgroundTransparency = 1 }, page)
			for i, d in ipairs(spec.Page) do
				local f = Kit.panel(S.Sheet, { Name = "Panel" .. i, Kind = d[5], Bar = d[6] and C[d[6]] })
				f.Position, f.Size = UDim2.fromScale(d[1] / Phone.W, d[2] / Phone.H), UDim2.fromScale(d[3] / Phone.W, d[4] / Phone.H)
			end
		end
		S.Sheet = child(page, "Sheet")
	end
	for path, kind in pairs(spec.Skin or {}) do
		for _, o in ipairs(resolve(box, path)) do
			for _, line in ipairs(o:GetChildren()) do
				if line:IsA("UIStroke") then
					line.Enabled = false
				end
			end
			o.BackgroundTransparency = 0
			o.BackgroundColor3 = kind == "Inset" and Theme.Tone.WoodDark or (kind == "Raised" and C.Plum or C.Coal)
			Theme.Frame(o, { Kind = kind })
		end
	end
	for _, path in ipairs(spec.Clear or {}) do
		for _, o in ipairs(resolve(box, path)) do
			o.BackgroundTransparency = 1
			for _, line in ipairs(o:GetChildren()) do
				if line:IsA("UIStroke") then
					line.Enabled = false
				end
			end
		end
	end
	for _, name in ipairs({ "Title", "Head", "HeadTitle" }) do
		local t = child(box, name)
		if t and t:IsA("TextLabel") and not child(box, name .. "Shadow") then
			Kit.shadow(t)
		end
	end
	local back = child(box, "Btn_BACK")
	if back then
		back.BackgroundColor3 = C.Plum
		if not child(back, "Icon") then
			Kit.icon(back, "Back", C.Paper, { Name = "Icon", ZIndex = back.ZIndex + 1 })
		end
	end
end

local function same(a, b)
	return a.X.Scale == b.X.Scale and a.X.Offset == b.X.Offset and a.Y.Scale == b.Y.Scale and a.Y.Offset == b.Y.Offset
end
local function place(o, pos, size)
	if o.AnchorPoint ~= Vector2.zero then
		o.AnchorPoint = Vector2.zero
	end
	if not same(o.Position, pos) then
		o.Position = pos
	end
	if not same(o.Size, size) then
		o.Size = size
		if o:IsA("TextLabel") then
			Kit.sizeText(o)
		end
	end
end

-- words in a row stay one size: none grows past `most` pixels (Kit keeps every word whole)
function Phone.WholeWords(t, most)
	Kit.wordCap(t, math.max(1, math.floor(most)))
end

local function lay(S)
	local box, spec, desk = S.Box, S.Spec, S.Desk
	local U = Kit.Theme.U
	if not S.On then
		S.On = true
		Kit.Theme.Stale = true
		for _, o in ipairs(S.Away) do
			o.Parent = S.Aside
		end
		for rule in pairs(S.Fixed) do
			rule.Parent = nil
		end
	end
	local a, k, ox, oy
	local kx -- (the width's own scale: a page over the whole phone)
	if spec.At then -- a window over the screen: its own place on the canvas
		a = box.Parent.AbsoluteSize
		k = desk and U or Phone.Fit(a)
		if k <= 0 or a.X <= 0 then
			return
		end
		place(box, UDim2.fromOffset(math.floor((a.X - Phone.W * k) / 2) + spec.At[1] * k, (spec.Top and 0 or math.floor((a.Y - Phone.H * k) / 2)) + spec.At[2] * k), UDim2.fromOffset(spec.At[3] * k, spec.At[4] * k))
		ox, oy = 0, 0
	else
		if box.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			box.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		local whole = spec.Box == "" -- (the fight HUD, the results: over the whole screen, however big)
		local up = box.Parent.AbsoluteSize
		local share = (whole or desk) and 1 or select(2, Phone.Fit(up))
		local size = share < 1 and UDim2.fromOffset(Phone.W * Phone.Most, Phone.H * Phone.Most) or UDim2.fromScale(1, 1)
		if not same(box.Size, size) then
			box.Size = size
		end
		if not box:GetAttribute("Entering") and not same(box.Position, UDim2.fromScale(0.5, 0.5)) then
			box.Position = UDim2.fromScale(0.5, 0.5)
		end
		a = share < 1 and Vector2.new(Phone.W * Phone.Most, Phone.H * Phone.Most) or box.AbsoluteSize
		k = desk and U or Phone.Fit(a)
		if k <= 0 or a.X <= 0 then
			return
		end
		if not desk and not whole and share == 1 then
			k, kx = Phone.Span(a)
		end
		ox, oy = (a.X - Phone.W * (kx or k)) / 2, spec.Top and 0 or (a.Y - Phone.H * k) / 2
		if desk then
			ox, oy = math.floor(ox + 0.5), math.floor(oy + 0.5)
		end
	end
	kx = kx or k
	if S.Sheet then
		place(S.Sheet, UDim2.fromOffset(ox, oy), UDim2.fromOffset(Phone.W * k, Phone.H * k))
	end
	S.Even = {} -- parts that are not stretched, and so nothing in them is
	for id, page in pairs(S.Pages) do
		local p = spec.Pages[id]
		local tall = type(p[5]) == "function" and p[5](box) or p[5]
		page.Visible = true
		page.ScrollBarThickness = desk and math.floor(4 * U) or 6
		place(page, UDim2.fromOffset(ox + p[1] * kx, oy + p[2] * k), UDim2.fromOffset(p[3] * kx, p[4] * k))
		place(S.Holders[id], UDim2.new(), UDim2.fromOffset((p[3] - 8) * kx, tall * k))
		local canvas = UDim2.fromOffset(0, tall * k)
		if not same(page.CanvasSize, canvas) then
			page.CanvasSize = canvas
		end
	end
	local headX = Phone.HeadX(k) * k / kx
	if S.Laid ~= a then -- (a new size: the slabs and title plates follow at once)
		S.Laid = a
		Kit.Theme.Stale = true
	end
	local edge = 512 -- where the header's own buttons begin
	for _, it in ipairs(S.Items) do
		edge = it.E.Keep and math.min(edge, it.X - 6) or edge
	end
	local flow = {} -- Flow = true: only the parts that show take a place in the row
	for _, it in ipairs(S.Items) do
		if it.E.Flow and it.O.Visible then
			flow[it.E] = (flow[it.E] or 0) + 1
			it.X, it.Y = it.E.At(flow[it.E])
		end
	end
	for _, it in ipairs(S.Items) do
		local o = it.O
		if it.In then
			local p, holder = spec.Pages[it.In], S.Holders[it.In]
			if o.Parent ~= holder then
				o.Parent = holder
			end
			local squeeze = (p[3] - 8) / p[3] * kx
			local w, dx = it.W * squeeze, 0
			if kx > k and square(it.W, it.H) then
				S.Even[o] = true
				w, dx = it.W * k, (it.W * squeeze - it.W * k) / 2
			end
			place(o, UDim2.fromOffset(it.X * squeeze + dx, it.Y * k), UDim2.fromOffset(w, it.H * k))
		elseif it.E.Fn then
			local x, y, w, h = it.E.Fn(a.X / k, a.Y / k)
			it.W, it.H = w, h
			place(o, UDim2.fromOffset(math.floor(x * k + 0.5), math.floor(y * k + 0.5)), UDim2.fromOffset(math.floor(w * k + 0.5), math.floor(h * k + 0.5)))
		elseif it.Up == box then
			local x, w, y = it.X, it.W, it.Y
			if not desk and spec.Box ~= "" and not spec.At and it.Y < 50 and it.Y + it.H <= 56 and x >= 116 and x < 512 and not it.E.Keep then
				local right = math.max(it.E.Head and edge or 512, x + w)
				local x2 = Phone.Head(x + w, headX, right)
				x = Phone.Head(x, headX, right)
				w = x2 - x
			end
			local wide, dx = w * kx, 0
			if kx > k and square(it.W, it.H) then
				S.Even[o] = true
				wide, dx = w * k, w * (kx - k) / 2
			end
			-- Edge: kept in the screen's right corner; Up: counted from the top of the screen
			place(o, UDim2.fromOffset(it.E.Edge and a.X - (Phone.W - x) * k or ox + x * kx + dx, (it.E.Up and 0 or oy) + y * k), UDim2.fromOffset(wide, it.H * k))
		elseif it.Of then
			local x, w = it.X, it.W
			if S.Even[it.Up] then
				S.Even[o] = true
			elseif kx > k then
				if it.E.Head then -- (a title inside a header bar)
					local x2 = Phone.Head(x + w, headX)
					x = Phone.Head(x, headX)
					w = x2 - x
				elseif square(it.W, it.H) then
					S.Even[o] = true
					w = it.W * k / kx
					x += (it.W - w) / 2
				end
			end
			place(o, UDim2.fromScale(x / it.Of[1], it.Y / it.Of[2]), UDim2.fromScale(w / it.Of[1], it.H / it.Of[2]))
		end
		if not desk and it.E.Wrap and o:IsA("TextLabel") then
			Phone.WholeWords(o, Phone.Words * k)
		end
		local word = not desk and not it.E.Kids and o:IsA("GuiButton") and o:FindFirstChild("Label")
		if word and word:IsA("TextLabel") then
			Phone.WholeWords(word, Phone.Words * k)
		end
		if it.E.Fit and it.FitFor ~= k then
			it.FitFor = k
		end
		if it.E.Wrap and not o.TextWrapped then -- (never off: Roblox stops scaling a label whose wrap is turned off)
			o.TextWrapped = true
		end
		if it.E.Mid and o.TextXAlignment ~= Enum.TextXAlignment.Center then
			o.TextXAlignment = Enum.TextXAlignment.Center
		end
		if it.E.Right and o.TextXAlignment ~= Enum.TextXAlignment.Right then
			o.TextXAlignment = Enum.TextXAlignment.Right
		end
		if it.E.Left and o.TextXAlignment ~= Enum.TextXAlignment.Left then
			o.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
end

local function undo(S)
	S.On = false
	if S.Clear then
		S.Box.BackgroundTransparency = S.Clear
		local page = child(S.Box, "PageBack")
		if page then
			page.Visible = false
		end
	end
	for _, o in ipairs(S.Order) do
		if o.Parent ~= nil then
			for key, v in pairs(S.Was[o]) do
				o[key] = v
			end
		end
	end
	for rule, o in pairs(S.Fixed) do
		rule.Parent = o
	end
	for o, face in pairs(S.Faces) do
		Kit.useFace(o, face)
	end
	for _, it in ipairs(S.Items) do -- (words back to the size a big screen gives them)
		local word = it.O:IsA("TextLabel") and it.O or it.O:FindFirstChild("Label")
		if word and word:IsA("TextLabel") then
			Kit.wordCap(word, nil)
		end
	end
	for _, page in pairs(S.Pages) do
		page.Visible = false
	end
end

-- lay the screen out for the size it has now. Called when a screen opens and a few times a second: parts a screen
-- moves by itself while it is open go back to their phone place
function Phone.Apply(name, frame)
	local desk = not Phone.On()
	local spec = (desk and Desk.Specs or Phone.Specs)[name]
	if not frame then
		return false
	end
	local S = found[frame]
	if S and (S.Desk ~= desk or not spec) then -- (the window went from one to the other)
		undo(S)
		found[frame] = nil
		for _, page in pairs(S.Pages) do
			page:Destroy()
		end
		S.Aside:Destroy()
		S = nil
	end
	if not spec then
		return false
	end
	if S then
		for _, it in ipairs(S.Items) do
			if it.O.Parent == nil then -- the screen rebuilt some of its parts: find them again
				Phone.Again(name, frame)
				return true
			end
		end
	end
	S = S or build(name, frame, spec, desk)
	if not S then
		return false
	end
	found[frame] = S
	lay(S)
	return true
end

-- the parts of a fight and the windows over it, laid out with the screens: Phone.Watch(name, frame)
local watched = {}
function Phone.Watch(name, frame)
	watched[frame] = name
	Phone.Apply(name, frame)
end
function Phone.Step()
	for frame, name in pairs(watched) do
		Phone.Apply(name, frame)
	end
	Kit.refit()
end

-- the screen made new parts (a rebuilt grid): look them up again
function Phone.Again(name, frame)
	local S = frame and found[frame]
	if S and S.On then
		undo(S)
		for _, page in pairs(S.Pages) do
			page:Destroy()
		end
		S.Aside:Destroy()
		found[frame] = nil
		Phone.Apply(name, frame)
	end
end

return Phone
