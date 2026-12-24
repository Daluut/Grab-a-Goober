--[[
	CHARACTER SELECT  (StarterPlayerScripts.Duels.CharacterSelect)
	CharacterSelectController + CharacterRoster + CharacterShowcase + CharacterInformationPanel.
	CHARACTERS (a gallery) and SELECT YOUR FIGHTER (before a match) are the same screen:
	  behind   the shrine, darkened, and a slanted band in the fighter's colour (it glides to the next fighter's on a
	           switch); their name, huge and faint, rolls sideways.
	  left     the roster, six across (DuelConfig.RosterSlots, RosterCols): the pointed-at face lifts 4 pixels, gets a white
	           edge and moves, the others are darker. The slot after the last fighter is "?": a random fighter. Under it
	           your MASTERY and their story, typed in.
	  centre   the fighter on a lit platform. Picking a fighter: the old one slides out, the new one slides in and
	           strikes their intro pose, then idles; now and then a taunt or an attack.
	  right    their name on a banner, title, style, difficulty, stat blocks that fill, the Q / E / R moves as cards
	           (pointing at a card plays that move and says what it does), and their rival.
	  foot     BACK, the keys, one big SELECT in their colour.
	Everything is placed in UI pixels (Kit.place). The phone has its own page (MobileSelect.lua).
	MENU MOTION STILL (Settings > Access; Kit.StillMenus) turns all of that movement off: everything is
	drawn in its settled state.
	Keys: arrows / WASD / d-pad move, Enter / Z / A confirm, R random, Esc / Backspace / B back. Mouse: hover
	previews, click confirms. Touch: tap previews, tap again confirms.
	Confirm: tile flash, the fighter's pose, READY!, then the router enters the arena (FIGHT) or returns to
	the main menu with the fighter chosen (CHARACTER SELECT).
	The cursor lives per player index (Markers[1]) so a second player's marker can be added later.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local Input = require(script.Parent:WaitForChild("Input"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))

local CharacterSelect = {}
local Story = require(RS.Duels:WaitForChild("Story"))
local C, Theme = Kit.C, Kit.Theme
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

-- stat bar colours (the four stats in DuelConfig.StatNames)
CharacterSelect.StatColors = {
	Power = Color3.fromRGB(226, 64, 64),
	Speed = Color3.fromRGB(92, 232, 246),
	Defence = Color3.fromRGB(255, 200, 92),
	Technique = Color3.fromRGB(96, 214, 110),
}
CharacterSelect.TauntEvery = 6 -- seconds between the showcase fighter's taunts / attacks
CharacterSelect.DoubleTap = 0.4 -- mobile: the most seconds between the two taps that favourite a fighter
CharacterSelect.LoreCps = 60 -- characters per second the lore types in at
CharacterSelect.Veil = 0.42 -- how much of the shrine shows through the dark behind the screen

local DIFF = { Easy = { 1, C.Jade }, Normal = { 2, C.Gold }, Hard = { 3, C.Red } }

local function outCubic(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function outBack(t) -- overshoots a little, then settles (the slide-in bounce)
	t = math.clamp(t, 0, 1)
	local c1 = 1.9
	return 1 + (c1 + 1) * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end
local function moving()
	return not Kit.StillMenus
end

-- SKINS (Duels.Cosmetics, Kind "Skin"): the profile is the shop's copy (ShopScreen.Data)
local function profile()
	local ok, Shop = pcall(require, script.Parent:WaitForChild("ShopScreen"))
	return ok and Shop.Data or nil
end
-- the skins of fighter n whose art is uploaded; a season skin only once it is yours or its season is running
function CharacterSelect.SkinsFor(n)
	local list = {}
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Kind == "Skin" and it.Fighter == n and DuelConfig.Cosmetics.Uploaded(it) and (not it.Season or CharacterSelect.OwnsSkin(it.Id) or DuelConfig.Cosmetics.SeasonActive(os.time())) then
			table.insert(list, it)
		end
	end
	return list
end
-- the one the second swatch holds: the skin being looked at or worn, else the first (nil: none yet)
function CharacterSelect.SkinFor(n, view)
	local list = CharacterSelect.SkinsFor(n)
	for _, it in ipairs(list) do
		if it.Id == view then
			return it
		end
	end
	return list[1]
end
function CharacterSelect.WornSkin(name)
	local d = profile()
	local id = d and d.Equipped and d.Equipped.Skins and d.Equipped.Skins[name]
	return (id and id ~= "" and DuelConfig.Cosmetics.Uploaded(DuelConfig.ShopById[id])) and id or nil
end
function CharacterSelect.OwnsSkin(id)
	local d = profile()
	return d ~= nil and d.Owned ~= nil and d.Owned[id] == true
end
-- a palette colour for a skin: the fighter's colour turned the way the skin's Recolor turns the art
function CharacterSelect.SkinColor(accent, it)
	if it.Swatch then
		return it.Swatch
	end
	local rc = it.Recolor or { 0, 1, 1 }
	local h, sat, v = accent:ToHSV()
	return Color3.fromHSV((h + (rc[1] or 0) / 360) % 1, math.clamp(sat * (rc[2] or 1), 0, 1), math.clamp(v * (rc[3] or 1), 0, 1))
end

function CharacterSelect.Build(router, stage)
	local Roster = DuelConfig.Roster
	local slots = DuelConfig.RosterSlots
	local POSE_HOLD = 1.2 -- seconds a fighter holds the last frame of their pose before going idle
	-- a fighter whose roster entry says HoldPose stays in the last frame of their pose (KODI, RIME: their idle
	-- rows shift their feet, which read as walking off after the pose)
	local function poseHold(n, hold)
		local r = n and Roster[n]
		return (r and r.HoldPose) and math.huge or hold
	end
	local COLS = DuelConfig.RosterCols
	local ROWS = math.ceil(slots / COLS)
	local RANDOM_SLOT = #Roster < slots and #Roster + 1 or nil -- the "?" tile
	local self = { Cursor = 1, Tiles = {}, Locked = false, Intent = "choose" }
	Kit.canvas(stage, 640, 360)
	local function box(parent, name, x, y, w, h, z, props)
		local p = { Name = name, BackgroundTransparency = 1, ZIndex = z or 1 }
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		return Kit.place(Kit.make("Frame", p, parent), x, y, w, h)
	end
	local function solid(parent, name, color, x, y, w, h, z, see)
		return box(parent, name, x, y, w, h, z, { BackgroundColor3 = color, BackgroundTransparency = see or 0 })
	end
	local function plate(parent, name, x, y, w, h, z, props)
		local p = { Name = name, ZIndex = z }
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		return Kit.place(Kit.panel(parent, p), x, y, w, h)
	end
	local function words(parent, name, text, x, y, w, z, props)
		local p = { Name = name, Text = text, TextXAlignment = LEFT, ZIndex = z }
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		return Kit.place(Kit.text(parent, p), x, y, w, 9)
	end

	-- BACKDROP: the shrine, darkened, and a slanted band in the fighter's colour (a stair of rows, 12 degrees)
	Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = CharacterSelect.Veil, Position = UDim2.fromScale(-1.5, -1), Size = UDim2.fromScale(4, 3) }, stage)
	local band = box(stage, "Band", 0, 0, 640, 360, 1)
	self.Bands = {}
	for i = 1, 45 do
		self.Bands[i] = solid(band, "Row" .. i, C.Red, 332 + (45 - i) * 2, (i - 1) * 8, 104, 8, 1, 0.78)
	end
	-- the fighter's name, huge and faint, rolling sideways in a seamless loop (three copies, end to end)
	local roll = box(stage, "NameRoll", 0, 62, 640, 50, 1, { ClipsDescendants = true })
	self.Rolls = {}
	for i = 1, 3 do
		self.Rolls[i] = Kit.place(Kit.text(roll, { Pixel = true, Name = i == 1 and "BigName" or "BigName" .. i, Text = "", TextTransparency = 0.9, TextXAlignment = LEFT, ZIndex = 1 }), 0, 0, 640, 49)
	end
	-- petals drift over the whole screen
	self.Petals = {}
	local rng = Random.new(11)
	local fall = box(stage, "Petals", 0, 0, 640, 360, 1)
	for i = 1, 14 do
		local pf = solid(fall, "Petal" .. i, i % 3 == 0 and Color3.fromRGB(255, 214, 226) or Color3.fromRGB(240, 132, 172), 0, 0, 2, 1, 1, 0.15)
		table.insert(self.Petals, { F = pf, X = rng:NextNumber(0, 1), Sp = rng:NextNumber(0.03, 0.07), Ph = rng:NextNumber(0, 1), Sw = rng:NextNumber(0, 6) })
	end

	-- HEADER
	local head = box(stage, "Header", 0, 0, 640, 40, 6)
	self.Title = Kit.place(Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", TextXAlignment = LEFT, ZIndex = 6 }), 16, 14, 312, 17)
	Kit.make("UIStroke", { Color = C.Ink }, self.Title)
	Kit.shadow(self.Title)
	self.Mode = words(head, "Mode", "", 336, 19, 288, 6, { TextXAlignment = RIGHT })
	Kit.make("UIStroke", { Color = C.Ink }, self.Mode)

	-- CENTRE: the fighter on a lit platform -------------------------------------------------------------------
	local HERO, FLOOR = 392, 310 -- (their middle, and the floor their feet stand on)
	local show = box(stage, "Showcase", HERO - 80, FLOOR - 184, 160, 184, 2) -- (not clipped: a weapon may reach past it)
	local back = box(show, "Backdrop", 0, 0, 160, 184, 2)
	self.Spot = box(back, "Spot", 0, 0, 160, 184, 2)
	self.Beam = {}
	for i = 1, 16 do
		local w = 40 + i * 7
		self.Beam[i] = solid(self.Spot, "Beam" .. i, C.Red, 80 - w / 2, 184 - (17 - i) * 15, w, 15, 2, 0.95 - 0.006 * i)
	end
	self.Floor = {}
	for i, w in ipairs({ 152, 144, 128, 104 }) do
		self.Floor[i] = solid(show, "Step" .. i, C.Red, 80 - w / 2, 180 + (i - 1) * 4, w, 4, 2)
	end
	self.Aura = Kit.aura(show, Roster[1].Accent, 18)
	-- (the frame is 128 art pixels with the feet on row 120, drawn at two UI pixels each)
	local FEET = 200 / 184
	self.Fighter = FighterArt.Sprite(show, 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, FEET), Size = UDim2.fromScale(256 / 160, 256 / 184), ZIndex = 3 }, nil, false)
	self.Fighter.NoSettle = true -- a pose plays once, holds, then the fighter idles (no rocking loop)
	-- the quick flash and pixel sparks of a new pick
	self.Flash = solid(show, "Flash", C.Red, 30, 10, 100, 174, 4, 1)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, self.Flash)
	local burst = box(show, "Burst", 0, 0, 160, 184, 5)
	self.Sparks = {}
	for i = 1, 16 do
		local sp = solid(burst, "Px" .. i, C.Red, 0, 0, 3, 3, 5)
		sp.Visible = false
		table.insert(self.Sparks, { F = sp, A = (i - 1) / 16 * math.pi * 2, R = 60 + (i % 3) * 18 })
	end
	-- the "?" tile: a big question mark instead of a fighter
	self.Mystery = Kit.place(Kit.text(show, { Pixel = true, Name = "Mystery", Text = "?", TextColor3 = C.Gold, Visible = false, ZIndex = 3 }), 30, 60, 100, 97)
	Kit.make("UIStroke", { Color = C.Ink }, self.Mystery)
	-- READY!: a slanted stamp over their feet
	local ready = box(show, "Ready", -36, 128, 232, 32, 7, { Visible = false })
	self.Ready = ready
	local stamp
	stamp, self.ReadySlant = Theme.Slant(ready, { Name = "Stamp", Color = C.Red, ZIndex = 7 })
	Kit.place(stamp, 0, 0, 232, 32)
	self.ReadyText = Kit.place(Kit.text(ready, { Name = "T", Text = "READY!", ZIndex = 8 }), 6, 8, 220, 17)
	Kit.make("UIStroke", { Color = C.Ink }, self.ReadyText)

	-- LEFT: the roster --------------------------------------------------------------------------------------------
	local TW, TH, SX, SY = 42, 50, 46, 56 -- (a tile, and from one to the next)
	local grid = box(stage, "Grid", 16, 44, COLS * SX - 4, ROWS * SY - 6, 6)
	self.Grid = grid
	local function tileAt(n)
		return (n - 1) % COLS * SX, math.floor((n - 1) / COLS) * SY
	end
	-- the soft glow round the pointed-at tile (one, moved to that tile)
	self.Glow = solid(grid, "Glow", C.Red, 0, 0, TW + 8, TH + 8, 6, 0.5)
	for n = 1, slots do
		local r = Roster[n]
		local isRandom = n == RANDOM_SLOT
		local accent = r and r.Accent or C.Plum
		local x, y = tileAt(n)
		local tile = Kit.make("ImageButton", { Name = "Tile" .. n, Image = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, ZIndex = 7 }, grid)
		Kit.place(tile, x, y, TW, TH)
		tile:SetAttribute("NoSkin", true)
		-- dark at the top, their colour at the foot, in hard steps
		for i = 1, 6 do
			solid(tile, "Tone" .. i, C.Coal:Lerp(accent, 0.12 + 0.13 * i), 0, (i - 1) * 8, TW, i == 6 and 10 or 8, 7)
		end
		local frame = Theme.Frame(tile, { Kind = "Panel", ZIndex = 9 })
		local t = { Tile = tile, Frame = frame, Open = r ~= nil, Random = isRandom, X = x, Y = y, N = n }
		if r then
			local fb = box(tile, "FaceBox", 1, 1, TW - 2, TH - 12, 8, { ClipsDescendants = true })
			t.Face = FighterArt.Sprite(fb, n, { Name = "Face", ZIndex = 8, Size = UDim2.fromScale(1, 1) }, "face", false)
			t.Face.Fill = true -- head and a bit of the shoulders, filling the tile, the same for every fighter
			t.Face.Still = true -- one frame, except on the pointed-at tile
		elseif isRandom then
			t.Q = Kit.place(Kit.text(tile, { Name = "Q", Text = "?", TextColor3 = C.Gold, ZIndex = 8 }), 3, 8, 38, 25)
			Kit.make("UIStroke", { Color = C.Ink }, t.Q)
		else
			Kit.place(Kit.icon(tile, "Lock", C.Dim, { Name = "Lock", ZIndex = 8 }), 14, 12, 13, 13)
		end
		local strip = solid(tile, "Accent", C.Ink, 0, TH - 12, TW, 12, 9, 0.1)
		t.NameTag = words(strip, "NameTag", r and r.Name or (isRandom and "RANDOM" or "LOCKED"), 1, 2, TW - 2, 10, { TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = isRandom and C.Gold or C.Paper })
		-- how hard they are to play: one, two or three squares up the left edge
		if r then
			local d = DIFF[r.Difficulty] or DIFF.Normal
			for k = 1, d[1] do
				local p = solid(tile, "Pip" .. k, C.Ink, 2, 2 + (k - 1) * 6, 5, 5, 10)
				solid(p, "In", d[2], 1, 1, 3, 3, 10)
			end
		end
		-- every tile but the pointed-at one is a little darker
		t.Shade = solid(tile, "Shade", C.Ink, 0, 0, TW, TH - 12, 9, 0.7)
		t.Flash = solid(tile, "Flash", C.Paper, 0, 0, TW, TH, 11, 1)
		-- whose cursor it is
		local p1 = solid(tile, "P1", Theme.Fill(C.Red), TW - 20, 0, 20, 11, 12)
		p1.Visible = false
		Theme.Frame(p1, { Kind = "Raised", Thin = true })
		words(p1, "T", "P1", 0, 1, 20, 13, { TextXAlignment = Enum.TextXAlignment.Center })
		t.Marker = p1
		-- FAVOURITE: a gold star in the corner of a fighter you starred in CHARACTERS
		t.Star = Kit.place(Kit.icon(tile, "Star", C.Gold, { Name = "Star", Visible = false, ZIndex = 11 }), TW - 13, 24, 11, 11)
		tile.MouseEnter:Connect(function()
			if router.Current == "Select" and not self.Locked then
				self:SetCursor(n)
			end
		end)
		tile.Activated:Connect(function()
			self:Tap(n)
		end)
		self.Tiles[n] = t
	end

	-- UNDER THE GRID: your MASTERY with them (slim: level, XP, the next reward), and their story --------------------
	local mast = plate(stage, "Mastery", 16, 214, 272, 32, 6)
	self.MasteryIcon = Kit.place(Kit.icon(mast, "Medal", C.Gold, { Name = "Medal", ZIndex = 7 }), 7, 4, 13, 13)
	self.MasteryLevel = words(mast, "Level", "", 25, 6, 92, 7, { TextColor3 = C.Gold })
	self.MasteryXp = words(mast, "Xp", "", 118, 6, 82, 7)
	self.MasteryNext = words(mast, "Next", "", 200, 6, 50, 7, { TextXAlignment = RIGHT })
	self.MasteryPrize = Kit.place(Kit.icon(mast, "Coin", C.Gold, { Name = "NextIcon", ZIndex = 7 }), 253, 5, 11, 11)
	local track = box(mast, "Track", 10, 22, 252, 5, 7, { ClipsDescendants = false })
	self.MasteryBar = Theme.Meter(track, { Layers = 1, Thin = true })
	self.MasteryShine = solid(track, "Shine", C.Paper, 0, 0, 6, 5, 8, 0.5)

	local lore = plate(stage, "Lore", 16, 251, 272, 66, 6)
	self.Bio = Kit.place(Kit.prose(lore, { Name = "FighterBio", Text = "", TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 }), 8, 3, 258, 61)
	self.LoreBox = lore
	-- SKINS: the fighter's colours (DEFAULT) and their skin, as palettes. Pressing one shows it on the fighter
	-- in the middle; an owned one is worn at once (the server checks you own it); one not owned says where
	-- to get it. Only released skins whose art is uploaded are shown (nothing faked), and with none released
	-- (Cosmetics.SkinsOut) the whole strip is hidden.
	local skins = plate(stage, "Skins", 16, 261, 272, 44, 6)
	words(skins, "Head", "SKINS", 8, 18, 42, 7, { TextColor3 = C.Cyan })
	self.Swatches = {}
	for i = 1, 2 do
		local sw = Kit.make("TextButton", { Name = "Swatch" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, ZIndex = 7 }, skins)
		Kit.place(sw, 56 + (i - 1) * 34, 9, 28, 24)
		sw:SetAttribute("NoSkin", true) -- (it is filled with its colours, not with a button's slab)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sw)
		local cells = {}
		for k = 1, 3 do
			cells[k] = Kit.make("Frame", { Name = "C" .. k, BackgroundColor3 = C.Coal, Position = UDim2.fromScale((k - 1) / 3, 0), Size = UDim2.fromScale(1 / 3 + 0.001, 1), ZIndex = 8 }, sw)
		end
		local lock = Kit.place(Kit.icon(sw, "Lock", C.Paper, { Name = "Lock", Visible = false, ZIndex = 9 }), 8, 6, 13, 13)
		local on = solid(sw, "On", C.Gold, 6, 26, 16, 2, 9)
		on.Visible = false
		self.Swatches[i] = { Frame = sw, Cells = cells, Edge = edge, Lock = lock, On = on }
		sw.Activated:Connect(function()
			self:PickSkin(i)
		end)
	end
	self.SkinNote = words(skins, "Note", "DEFAULT", 128, 10, 140, 7)
	self.SkinHint = words(skins, "Hint", "", 128, 25, 140, 7, { TextColor3 = C.Dim })

	-- RIGHT: who they are, what they can do ----------------------------------------------------------------------
	local story = box(stage, "Story", 468, 40, 160, 30, 7)
	local clip = box(story, "NameClip", 0, 0, 160, 30, 7, { ClipsDescendants = true })
	self.NameClip = clip
	local banner
	banner, self.BannerSlant = Theme.Slant(clip, { Name = "Banner", Color = C.Red, ZIndex = 7 })
	Kit.place(banner, 0, 0, 160, 30)
	self.Banner = banner
	self.Name = Kit.place(Kit.text(clip, { Name = "FighterName", Text = "", ZIndex = 8 }), 8, 7, 144, 17)
	self.NameEdge = Kit.make("UIStroke", { Color = C.Ink }, self.Name)

	local info = plate(stage, "Info", 476, 74, 148, 238, 6)
	self.TitleText = words(info, "FighterTitle", "", 8, 8, 134, 7, { TextColor3 = C.Gold })
	self.Style = words(info, "FighterStyle", "", 8, 20, 90, 7, { TextColor3 = C.Dim })
	self.Difficulty = words(info, "FighterDifficulty", "", 92, 20, 48, 7, { TextXAlignment = RIGHT })
	-- STATS: five blocks each (the values are real: see DuelConfig.StatMul), filling left to right
	self.StatBars = {}
	for i, stat in ipairs(DuelConfig.StatNames) do
		local y = 36 + (i - 1) * 12
		words(info, "Stat" .. stat, stat:upper(), 8, y, 74, 7)
		local bar = box(info, "Bar" .. stat, 84, y, 56, 8, 7)
		local cells = {}
		for k = 1, 5 do
			local c = solid(bar, "Cell" .. k, C.Ink, (k - 1) * 11, 0, 10, 8, 7)
			cells[k] = solid(c, "In", Theme.Tone.WoodDark, 1, 1, 8, 6, 8)
		end
		self.StatBars[stat] = { Bar = bar, Cells = cells, Color = CharacterSelect.StatColors[stat] or C.Gold, From = 0, To = 0 }
	end
	function self:DrawStat(b, v) -- v = 0 to 5: whole blocks light up one after another
		b.Now = v
		for k, c in ipairs(b.Cells) do
			c.BackgroundColor3 = k <= v + 0.01 and b.Color or Theme.Tone.WoodDark
		end
	end
	-- MOVES: cards (key, name, icon); pointing at one plays that move on the fighter and says what it does
	self.AbilityRows = {}
	for i, act in ipairs({ "Ability1", "Ability2", "Ultimate" }) do
		local card = Kit.make("TextButton", { Name = "Ability" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, ZIndex = 7 }, info)
		Kit.place(card, 6, 88 + (i - 1) * 24, 136, 20)
		local key = Kit.keycap(card, Input.Label(act), 4, 4, { ZIndex = 8 })
		key.Name = "Key"
		self.AbilityRows[i] = {
			Row = card, Key = key.Label, Action = act,
			Name = words(card, "AbilityName", "", 23, 6, 94, 8, { TextColor3 = i == 3 and C.Gold or C.Paper }),
			Icon = Kit.place(Kit.icon(card, "Star", i == 3 and C.Gold or C.Cyan, { Name = "Icon", ZIndex = 8 }), 120, 4, 13, 13),
		}
		card.MouseEnter:Connect(function()
			self:Preview(i)
		end)
		card.Activated:Connect(function()
			self:Preview(i)
		end)
	end
	-- under the moves: what the move you point at does, or else their rival (Story.Rivals)
	self.Type = words(info, "MoveType", "", 8, 164, 134, 7, { TextColor3 = C.Cyan })
	self.MoveText = Kit.place(Kit.prose(info, { Name = "MoveText", Text = "", TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 }), 8, 176, 134, 60)
	local rival = box(info, "Rival", 0, 160, 148, 78, 7)
	local rf = plate(rival, "FaceBox", 8, 6, 32, 32, 7, { Kind = "Inset", ClipsDescendants = true })
	self.RivalFace = FighterArt.Sprite(rf, 2, { Name = "Face", ZIndex = 7, Size = UDim2.fromScale(1, 1) }, "face", true)
	self.RivalFace.Fill, self.RivalFace.Still = true, true
	words(rival, "Key", "RIVAL", 48, 11, 90, 7, { TextColor3 = C.Dim })
	self.RivalName = words(rival, "Who", "", 48, 25, 94, 7)
	self.RivalLine = Kit.place(Kit.prose(rival, { Name = "Line", Text = "", TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 }), 8, 46, 134, 30)
	self.RivalBox = rival
	self.Story, self.Info, self.ShowBox, self.MasteryBox, self.SkinBox = story, info, show, mast, skins

	-- FOOT: BACK, the keys, the one big button -----------------------------------------------------------------------
	local backBtn = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, ZIndex = 6 }, stage)
	Kit.place(backBtn, 16, 324, 78, 26)
	Kit.place(Kit.icon(backBtn, "Back", C.Paper, { Name = "Icon", ZIndex = 7 }), 12, 7, 11, 11)
	words(backBtn, "Label", "BACK", 29, 9, 40, 7)
	backBtn.Activated:Connect(function()
		self:Back()
	end)
	self.BackBtn = backBtn
	local pick = Kit.make("TextButton", { Name = "Btn_CONFIRM", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Red, ZIndex = 6 }, stage)
	Kit.place(pick, 472, 320, 152, 34)
	self.PickLabel = Kit.place(Kit.text(pick, { Name = "Label", Text = "SELECT", ZIndex = 7 }), 0, 9, 152, 17)
	pick.Activated:Connect(function()
		self:Confirm()
	end)
	self.ConfirmBtn = pick
	local fav = Kit.make("TextButton", { Name = "Btn_FAVOURITE", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, Visible = false, ZIndex = 6 }, stage)
	Kit.place(fav, 472, 320, 152, 34)
	self.FavIcon = Kit.place(Kit.icon(fav, "Star", C.Gold, { Name = "Icon", ZIndex = 7 }), 18, 10, 13, 13)
	self.FavLabel = words(fav, "Label", "FAVOURITE", 40, 13, 106, 7)
	fav.Activated:Connect(function()
		if Kit.TouchOnly() then
			self:DoubleTap(true) -- mobile: double tap here too
		else
			self:ToggleFav()
		end
	end)
	self.FavBtn = fav
	-- key hints (Kit.keycap: a pad's buttons with a pad in hand, gone with touch)
	self.HintSets = {
		pick = { { "ARROWS", "MOVE" }, { "ENTER", "SELECT" }, { "R", "RANDOM" } },
		browse = { { "ARROWS", "BROWSE" }, { "ENTER", "FAVOURITE" } },
	}
	local hints = box(stage, "Hint", 108, 330, 330, 16, 6)
	self.HintText = hints
	self.HintRows = {}
	for name, set in pairs(self.HintSets) do
		local row, x = box(hints, name, 0, 0, 330, 16, 6), 0
		for i, h in ipairs(set) do
			local cap, w = Kit.keycap(row, h[1], x, 2, { ZIndex = 6 })
			cap.Name = "Cap" .. i
			Kit.make("UIStroke", { Color = C.Ink }, words(row, "Do" .. i, h[2], x + w + 6, 4, #h[2] * 8 + 2, 6))
			x += w + #h[2] * 8 + 18
		end
		self.HintRows[name] = row
	end
	function self:SetHints(name)
		for k, row in pairs(self.HintRows) do
			row.Visible = k == name
		end
	end
	self:SetHints("pick")

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	-- every piece that takes the fighter's colour, and the colour it is gliding from / to
	local function paint(c)
		for _, list in ipairs({ self.Bands, self.Beam }) do
			for _, o in ipairs(list) do
				o.BackgroundColor3 = c
			end
		end
		self.Flash.BackgroundColor3, self.Glow.BackgroundColor3 = c, c
		for _, o in ipairs(self.Rolls) do
			o.TextColor3 = c:Lerp(C.Paper, 0.5)
		end
		for i, o in ipairs(self.Floor) do
			o.BackgroundColor3 = i == 1 and Theme.Light(c) or c:Lerp(C.Ink, (i - 2) * 0.22)
		end
		for _, s in ipairs(self.Sparks) do
			s.F.BackgroundColor3 = c
		end
		local fill = Theme.Fill(c)
		self.BannerSlant.Set(fill)
		self.ReadySlant.Set(fill)
		self.Name.TextColor3 = Theme.On(fill)
		self.NameEdge.Enabled = Theme.On(fill) ~= C.Ink
		self.ConfirmBtn.BackgroundColor3 = fill
		self.PickLabel.TextColor3 = Theme.On(fill)
		self.ReadyText.TextColor3 = C.Paper
	end
	self.Paint = paint
	self.ColorTo = C.Red

	-- the small things the screen animates: the slide, the colour, the bars, the lore, the flash and sparks
	local function slideIn(n)
		local tok = self.SlideTok
		FighterArt.Set(self.Fighter, n, self.SkinView)
		FighterArt.PlayHold(self.Fighter, "victory", poseHold(n, POSE_HOLD)) -- their intro pose, held a moment, then idle
		self.TauntAt = os.clock() + CharacterSelect.TauntEvery
		self.Fighter.Label.ImageTransparency = 0
		if not moving() then
			FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, FEET))
			return
		end
		self.FxAt = os.clock() -- the accent flash and the spark burst
		Kit.anim(0.22, function(t)
			if self.SlideTok ~= tok then
				return
			end
			FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5 + 0.32 * (1 - outBack(t)), FEET))
		end)
	end

	function self:Show(n, instant)
		local r = Roster[n]
		local isRandom = n == RANDOM_SLOT
		local accent = r and r.Accent or (isRandom and C.Gold or C.Dim)
		self.Aura:SetColor(accent)
		-- the colour glides from the old fighter's to the new one's (at once on the first show, or held still)
		self.ColorFrom = instant and accent or (self.ColorNow or self.ColorTo or accent)
		self.ColorTo = accent
		self.ColorAt = os.clock()
		if instant or not moving() then
			self.ColorFrom = accent
			paint(accent)
		end
		-- the big rolling name: three copies end to end, so the loop has no seam
		local nm = r and r.Name or (isRandom and "RANDOM" or "???")
		for _, o in ipairs(self.Rolls) do
			o.Text = nm
		end
		self.RollLen = #nm
		self:ShowMastery(r)
		-- who they are
		self.Name.Text = nm
		self.TitleText.Text = r and r.Title:upper() or (isRandom and "ANYONE CAN TURN UP" or "LOCKED")
		self.Style.Text = r and r.Style:upper() or ""
		self.Bio.Text = r and r.Lore or (isRandom and "Cannot choose? This tile lands on one of the fighters at random and picks them." or "This fighter is still being drawn. They join in a roster update.")
		self.LoreAt = os.clock()
		self.Bio.MaxVisibleGraphemes = (instant or not moving()) and -1 or 0
		self.Difficulty.Text = r and r.Difficulty:upper() or ""
		self.Difficulty.TextColor3 = r and (DIFF[r.Difficulty] or DIFF.Normal)[2] or C.Dim
		for stat, b in pairs(self.StatBars) do
			b.From, b.To = b.Now or 0, r and r.Stats[stat] or 0
			if instant or not moving() then
				b.From = b.To
				self:DrawStat(b, b.To)
			end
		end
		self.BarsAt = os.clock()
		for i, row in ipairs(self.AbilityRows) do
			row.Key.Text = Input.Label(row.Action)
			row.Kind = r and (i == 1 and r.Kit.S1 or (i == 2 and r.Kit.S2 or Moves.Ult(n))) or nil
			row.Row.Visible = row.Kind ~= nil
			row.Name.Text = r and (i == 1 and r.Kit.S1Name or (i == 2 and r.Kit.S2Name or r.Kit.Ult)) or ""
			local icon = Moves.Icon(row.Kind)
			if row.IconName ~= icon then
				row.IconName = icon
				row.Icon.Art:ClearAllChildren()
				Kit.drawIcon(row.Icon, icon, i == 3 and C.Gold or C.Cyan)
			end
		end
		self:ShowSaying(nil)
		-- their rival: the first one Story has for them
		local foe, line
		for _, p in ipairs(r and Story.Rivals or {}) do
			if p[1] == r.Name or p[2] == r.Name then
				foe, line = p[1] == r.Name and p[2] or p[1], p[3]
				break
			end
		end
		self.HasRival = foe ~= nil
		self.RivalBox.Visible = foe ~= nil
		if foe then
			for k, rr in ipairs(Roster) do
				if rr.Name == foe then
					FighterArt.Set(self.RivalFace, k)
				end
			end
			self.RivalName.Text = foe
			self.RivalLine.Text = line:lower():gsub("^%l", string.upper):gsub("([%.%?!] )(%l)", function(a, b)
				return a .. b:upper()
			end)
		end
		self.SkinView = r and CharacterSelect.WornSkin(r.Name) or nil -- the fighter in the middle wears what you wear
		self:ShowSkins()
		self.PreviewAt, self.PreviewSlot = os.clock(), 0
		self.Mystery.Visible = r == nil
		self.Fighter.Label.Visible = r ~= nil
		self.SlideTok = (self.SlideTok or 0) + 1
		local tok = self.SlideTok
		if r then
			if self.ShowFavs then
				self:ShowFavs()
			end
			if instant or not moving() or not self.HadFighter then
				slideIn(n)
				if instant or not moving() then
					FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, FEET))
				end
			else
				-- the old fighter slides out (0.12 s), then the new one slides in with a small bounce
				local x0 = self.Fighter.Spec.Pos and self.Fighter.Spec.Pos.X.Scale or 0.5
				Kit.anim(0.12, function(t)
					if self.SlideTok ~= tok then
						return
					end
					FighterArt.MoveTo(self.Fighter, UDim2.fromScale(x0 - 0.35 * t, FEET))
					self.Fighter.Label.ImageTransparency = t
				end, function()
					if self.SlideTok == tok then
						slideIn(n)
					end
				end)
			end
		end
		self.HadFighter = r ~= nil
		if not instant and moving() then
			Kit.anim(0.2, function(t) -- the name wipes in with its banner
				self.NameClip.Size = UDim2.fromScale(t, 1)
			end)
		else
			self.NameClip.Size = UDim2.fromScale(1, 1)
		end
	end

	-- what move i does, under the cards (nil: their rival stands there)
	function self:ShowSaying(i)
		self.PreviewSlot = i or 0
		if i then
			UiTrack.Step("Select", "MoveRead")
		end
		local row = i and self.AbilityRows[i]
		local mv = row and row.Kind and Moves.Get(row.Kind)
		for k, rw in ipairs(self.AbilityRows) do
			rw.Row:SetAttribute("Focus", k == i or nil)
		end
		self.Type.Visible, self.MoveText.Visible, self.RivalBox.Visible = mv ~= nil, mv ~= nil, mv == nil and self.HasRival == true
		if mv then
			local _, kind = Moves.Icon(row.Kind)
			self.Type.Text = mv.Cooldown and string.format("%s  %ss", kind, tostring(mv.Cooldown)) or kind
			self.MoveText.Text = mv.Text and mv.Text .. "." or ""
		end
	end

	function self:SetCursor(n, silent)
		n = math.clamp(n, 1, slots)
		local changed = n ~= self.Cursor or not self.Shown
		if changed and not silent and not self.Rolling then
			UiTrack.Step("Select", "Browsed")
		end
		self.Cursor = n
		for i, t in ipairs(self.Tiles) do
			local on = i == n
			-- the pointed-at tile: a white border, full brightness, 4 pixels up; the others stand a little darker
			t.Marker.Visible = on
			t.Frame.SetEdge(on and C.Paper or C.Ink)
			t.Shade.BackgroundTransparency = on and 1 or 0.7
			Kit.place(t.Tile, t.X, t.Y - (on and 4 or 0), TW, TH)
			if t.Face then
				t.Face.Still = not on -- the pointed-at face moves; the others hold one frame
			end
		end
		local ct = self.Tiles[n]
		if ct then -- the glow sits behind the pointed-at tile
			Kit.place(self.Glow, ct.X - 4, ct.Y - 8, TW + 8, TH + 8)
		end
		if changed then
			self:Show(n, not self.Shown)
			self.Shown = true
			if not silent then
				UISound.Play("Move")
			end
		end
	end

	function self:Move(dx, dy)
		local c, r = (self.Cursor - 1) % COLS, math.floor((self.Cursor - 1) / COLS)
		c = (c + dx) % COLS
		r = (r + dy) % ROWS
		self:SetCursor(r * COLS + c + 1)
	end

	-- a tile pressed, here or on the phone's page (MobileSelect)
	function self:Tap(n)
		if router.Current ~= "Select" or self.Locked then
			return
		end
		if self.Cursor ~= n then
			self:SetCursor(n) -- touch: first tap previews
			self.TapAt, self.TapKey = os.clock(), n
		elseif self.Intent == "choose" and Kit.TouchOnly() then
			-- MOBILE GALLERY: a fighter is starred only by a quick double tap, never by a slow second tap
			self:DoubleTap()
		else
			self:Confirm()
		end
	end

	-- the animations that show move i of the fighter under the cursor, in order (nil: no fighter there)
	function self:MoveShow(i)
		local row = self.AbilityRows[i]
		if not row or not row.Kind or self.Locked then
			return nil
		end
		local list = i == 3 and { "victory", "attack" } or { "attack" }
		if FighterArt.V2(self.Fighter.Fighter) then -- the sharp art plays the move just as a fight does
			list = i == 3 and { "ult_start", "ult_loop", "ult_end" } or { "move:" .. row.Kind }
			if Moves.Start(row.Kind) ~= row.Kind then
				table.insert(list, 1, "move:" .. Moves.Start(row.Kind))
			end
		end
		return list
	end

	-- the showcase fighter shows a move: the card lights up and the fighter plays the move's animation
	function self:Preview(i)
		local row = self.AbilityRows[i]
		if not row or not row.Kind or self.Locked then
			return
		end
		self:ShowSaying(i)
		FighterArt.Play(self.Fighter, table.unpack(self:MoveShow(i)))
		self.TauntAt = os.clock() + CharacterSelect.TauntEvery
	end

	-- the stars: shown on every tile you starred, in every select screen
	function self:ShowFavs()
		for n, t in pairs(self.Tiles) do
			if t.Star then
				t.Star.Visible = t.Open and SettingsScreen.IsFav(n)
			end
		end
		if self.FavBtn then
			local on = SettingsScreen.IsFav(self.Cursor)
			self.FavLabel.Text = on and "FAVOURITED" or "FAVOURITE"
			self.FavBtn.BackgroundColor3 = on and C.Gold or C.Plum
			self.FavLabel.TextColor3 = on and C.Ink or C.Paper
			Kit.tint(self.FavIcon, on and C.Paper or C.Gold)
		end
	end

	-- MOBILE: favouriting needs two taps within DOUBLE_TAP seconds; a lone tap only says so
	function self:DoubleTap(fromButton)
		local now = os.clock()
		local key = fromButton and "button" or self.Cursor
		if self.TapKey == key and self.TapAt and now - self.TapAt <= CharacterSelect.DoubleTap then
			self.TapAt, self.TapKey = nil, nil
			self:ToggleFav()
		else
			self.TapAt, self.TapKey = now, key
			if fromButton then
				router.Toast("DOUBLE TAP TO FAVOURITE")
			end
		end
	end

	function self:ToggleFav()
		local n = self.Cursor
		if router.Current ~= "Select" or not Roster[n] then
			return
		end
		local on = SettingsScreen.ToggleFav(n)
		UISound.Play(on and "Confirm" or "Back")
		router.Toast(on and (Roster[n].Name .. " ADDED TO FAVOURITES") or (Roster[n].Name .. " REMOVED FROM FAVOURITES"))
		self:ShowFavs()
		if on then
			FighterArt.PlayHold(self.Fighter, "victory", poseHold(self.Fighter.Fighter, POSE_HOLD))
			self.TauntAt = os.clock() + CharacterSelect.TauntEvery
		end
	end

	function self:Confirm(random)
		if router.Current ~= "Select" or self.Locked then
			return
		end
		local n = self.Cursor
		local t = self.Tiles[n]
		if n == RANDOM_SLOT then -- the "?" tile: a random fighter (picked at once outside the gallery)
			if self.Intent == "choose" then
				UISound.Play("Confirm")
				self:SetCursor(math.random(1, #Roster), true)
			else
				self:Random()
			end
			return
		end
		if self.Intent == "choose" then -- CHARACTERS is a gallery: ENTER stars the fighter instead of picking
			self:ToggleFav()
			return
		end
		if not Roster[n] then
			UISound.Play("Locked")
			router.Toast("LOCKED: THIS FIGHTER IS STILL BEING DRAWN")
			return
		end
		self.Locked = true
		UiTrack.Step("Select", "Locked", random and "Yes" or "No")
		UISound.Play("Confirm")
		-- picked before the last fighter had slid out: the one you picked stands there now, never the one before
		if self.Fighter.Fighter ~= n or (self.Fighter.Skin or nil) ~= (self.SkinView or nil) then
			FighterArt.Set(self.Fighter, n, self.SkinView)
		end
		Kit.anim(0.4, function(k)
			t.Flash.BackgroundTransparency = Kit.flash(0.1) + (1 - Kit.flash(0.1)) * k
		end)
		self.SlideTok = (self.SlideTok or 0) + 1
		FighterArt.PlayHold(self.Fighter, "victory", poseHold(self.Fighter.Fighter, POSE_HOLD)) -- the winning pose (standing: no hop)
		FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, FEET))
		self.Fighter.Label.ImageTransparency = 0
		self.FxAt = moving() and os.clock() or nil
		self.ReadyText.Text = self.Opponent and "RIVAL SET!" or "READY!"
		self.Ready.Visible = true
		Kit.anim(0.2, function(k)
			Kit.place(self.Ready, -36, 128 - math.floor(24 * (1 - k) + 0.5), 232, 32)
		end)
		task.delay(0.9, function()
			if router.Current == "Select" and self.Locked then
				router.Picked(n, self.Intent)
			end
		end)
	end

	-- SKINS: what the strip shows for the fighter under the cursor, and the fighter in the middle in it
	function self:ShowSkins()
		skins.Visible = #DuelConfig.Cosmetics.SkinsOut > 0
		self.LoreBox.Visible = not skins.Visible
		local r = Roster[self.Cursor]
		local worn = r and CharacterSelect.WornSkin(r.Name)
		local skin = r and CharacterSelect.SkinFor(self.Cursor, self.SkinView or worn)
		local accent = r and r.Accent or C.Coal
		for k, sw in ipairs(self.Swatches) do
			local it = k == 2 and skin or nil -- (1: DEFAULT, 2: the skin)
			sw.Frame.Visible = r ~= nil and (k == 1 or it ~= nil)
			local base = (k == 2 and it) and CharacterSelect.SkinColor(accent, it) or accent
			local cols = { base, base:Lerp(Color3.new(0, 0, 0), 0.55), base:Lerp(Color3.new(1, 1, 1), 0.55) }
			for j, cell in ipairs(sw.Cells) do
				cell.BackgroundColor3 = cols[j]
			end
			local id = it and it.Id or nil
			local shown = (self.SkinView or nil) == id
			sw.Edge.Color = shown and C.Paper or C.Plum
			sw.Edge.Thickness = shown and 3 or 2
			sw.On.Visible = (worn or nil) == id
			sw.Lock.Visible = it ~= nil and not CharacterSelect.OwnsSkin(it.Id)
		end
		local it = self.SkinView and DuelConfig.ShopById[self.SkinView]
		if not r then
			self.SkinNote.Text, self.SkinHint.Text = "", ""
		elseif not it then
			self.SkinNote.Text = "DEFAULT"
			self.SkinHint.Text = worn == nil and "WEARING" or (skin and "PRESS TO WEAR" or "NO SKINS YET")
		else
			local name = it.Name:match(":%s*(.+)$") or it.Name
			self.SkinNote.Text = name
			if worn == it.Id then
				self.SkinHint.Text = "WEARING"
			elseif CharacterSelect.OwnsSkin(it.Id) then
				self.SkinHint.Text = "PRESS TO WEAR"
			else
				self.SkinHint.Text = it.Price and ("SHOP: " .. it.Price .. " COINS") or ("FROM: " .. string.upper(it.Source or "THE SHOP"))
			end
		end
		self.SkinHint.TextColor3 = (it and not CharacterSelect.OwnsSkin(it.Id)) and C.Gold or C.Dim
		if r and self.Fighter.Skin ~= self.SkinView then
			self.Fighter.Skin = self.SkinView
		end
		-- the roster tiles wear what you wear
		for n, t in pairs(self.Tiles) do
			local rr = Roster[n]
			if t.Face and rr then
				t.Face.Skin = CharacterSelect.WornSkin(rr.Name)
			end
		end
	end

	-- a palette pressed: shown on the fighter; worn if it is yours
	function self:PickSkin(i)
		local r = Roster[self.Cursor]
		if not r then
			return
		end
		local it = i == 2 and CharacterSelect.SkinFor(self.Cursor, self.SkinView or CharacterSelect.WornSkin(r.Name)) or nil
		if it and self.SkinView == it.Id then -- pressed again: the fighter's next skin
			local list = CharacterSelect.SkinsFor(self.Cursor)
			it = list[(table.find(list, it) or 0) % #list + 1]
		end
		if i == 2 and not it then
			return
		end
		self:WearSkin(it)
	end

	-- a skin (nil: their own colours) looked at, and worn if it is yours
	function self:WearSkin(it)
		local r = Roster[self.Cursor]
		if not r then
			return
		end
		self.SkinView = it and it.Id or nil
		local worn = CharacterSelect.WornSkin(r.Name)
		local net = router.Net
		if it and CharacterSelect.OwnsSkin(it.Id) then
			if worn ~= it.Id and net then
				net:FireServer("Equip", it.Id)
			end
			UISound.Play("Confirm")
		elseif not it then
			if worn and net then
				net:FireServer("Equip", "Skin", r.Name) -- back to their own colours
			end
			UISound.Play("Confirm")
		else
			UISound.Play("Move") -- not yours: a look only
		end
		self.FxAt = moving() and os.clock() or self.FxAt -- the accent flash on the fighter
		self:ShowSkins()
	end

	function self:ShowMastery(r)
		local data = require(script.Parent:WaitForChild("ProgressScreen")).Data -- the saved progress, once it arrives
		local xp = r and data and data.Mastery and data.Mastery[r.Name] or 0
		local lv, into, need = Progression.MasteryOf(xp)
		self.MasteryLevel.Text = "MASTERY " .. lv
		self.MasteryXp.Text = need > 0 and (into .. "/" .. need) or "MAX"
		self.MasteryK = need > 0 and math.clamp(into / need, 0, 1) or 1
		self.MasteryBar:Draw({ { self.MasteryK, r and r.Accent or C.Dim } })
		-- the next thing it pays: coins at some levels, a title at the last
		local M = DuelConfig.Progression.Mastery
		local text, icon = "DONE", "Trophy"
		if lv < M.Max then
			text, icon = "TITLE", "Medal"
			for l = lv + 1, M.Max do
				if M.Coins[l] then
					text, icon = "+" .. M.Coins[l], "Coin"
					break
				end
			end
		end
		self.MasteryNext.Text = r and text or ""
		self.MasteryPrize.Visible = r ~= nil
		if self.MasteryPrizeName ~= icon then
			self.MasteryPrizeName = icon
			self.MasteryPrize.Art:ClearAllChildren()
			Kit.drawIcon(self.MasteryPrize, icon, C.Gold)
		end
	end

	-- RANDOM: a random drawn fighter (never an empty slot), then the normal confirm
	function self:Random()
		if router.Current ~= "Select" or self.Locked or self.Intent == "choose" then
			return
		end
		self.Rolling = true -- (the dice moved the cursor, not the player: UiTrack)
		self:SetCursor(math.random(1, #Roster))
		self.Rolling = nil
		self:Confirm(true)
	end

	function self:Back()
		if self.Locked then
			return
		end
		UISound.Play("Back")
		if self.Intent == "trainvs" or self.Intent == "cpuvs" then
			router.Go("Select", self.Intent:sub(1, -3)) -- back to picking your own fighter
		elseif self.Intent == "party" then
			router.Go("Party")
		elseif self.Intent == "trainswap" then
			router.Go("Game") -- back to the training match, fighter unchanged
		else
			router.Go("Main")
		end
	end

	function self:OnShow(intent)
		UiTrack.Step("Select", "Opened")
		self.Intent = intent or "choose"
		self.Title.Text = self.Intent == "choose" and "CHARACTERS" or "SELECT YOUR FIGHTER"
		local browse = self.Intent == "choose"
		self.ConfirmBtn.Visible = not browse
		self.FavBtn.Visible = browse
		self:SetHints(browse and "browse" or "pick")
		local lvl = string.upper(router.CpuLevel or "Normal")
		self.Mode.Text = ({ fight = "MODE: ONLINE DUEL", train = "TRAINING: PICK YOUR FIGHTER", trainswap = "TRAINING: SWAP YOUR FIGHTER", choose = Kit.TouchOnly() and "DOUBLE TAP A FIGHTER TO FAVOURITE" or "THE ROSTER: EVERY FIGHTER, THEIR MOVES AND STORY",
			cpu = (router.Rules == "Knockout" and "KNOCKOUT " or "VS CPU ") .. lvl .. ": PICK YOUR FIGHTER", arcade = "ARCADE: PICK YOUR FIGHTER", party = "PARTY: PICK YOUR FIGHTER",
			trainvs = "TRAINING: PICK YOUR OPPONENT (CPU " .. lvl .. ")", cpuvs = (router.Rules == "Knockout" and "KNOCKOUT" or "VS CPU") .. ": PICK YOUR OPPONENT (" .. lvl .. ")" })[self.Intent] or ""
		self.Opponent = self.Intent == "trainvs" or self.Intent == "cpuvs"
		self.Locked = false
		self.Ready.Visible = false
		self.Shown = false
		self.HadFighter = false
		-- picking the opponent: start on the fighter after yours (the last one you fought, if any)
		local start = router.Chosen
		if self.Opponent then
			start = router.Opponent or (router.Chosen % #Roster + 1)
		end
		self:SetCursor(start, true)
		self:ShowFavs()
		self.Enter = true -- the entrance plays from the next frame
	end

	function self:OnKey(k)
		if self.Locked then
			return
		end
		local K = Enum.KeyCode
		if k == K.A or k == K.Left or k == K.DPadLeft then
			self:Move(-1, 0)
		elseif k == K.D or k == K.Right or k == K.DPadRight then
			self:Move(1, 0)
		elseif k == K.W or k == K.Up or k == K.DPadUp then
			self:Move(0, -1)
		elseif k == K.S or k == K.Down or k == K.DPadDown then
			self:Move(0, 1)
		elseif k == K.Return or k == K.Z or k == K.ButtonA or k == K.KeypadEnter then
			self:Confirm()
		elseif k == K.Backspace or k == K.ButtonB then
			self:Back()
		elseif k == K.R or k == K.ButtonY then
			self:Random()
		end
	end

	function self:Step(now)
		local move = moving()
		if self.Enter then
			self.Enter = false
			self.T0 = (Kit.ReduceMotion or not move) and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		if e < 1 or not self.Settled then -- ENTRANCE: the panels slide in from their sides, the tiles from below, in turn
			self.Settled = e >= 1
			local function off(from, delay)
				return math.floor(from * (1 - outCubic((e - delay) / 0.25)) + 0.5)
			end
			Kit.place(self.Info, 476 + off(32, 0), 74, 148, 238)
			Kit.place(self.Story, 468 + off(32, 0.03), 40, 160, 30)
			Kit.place(self.MasteryBox, 16 - off(32, 0.03), 214, 272, 32)
			Kit.place(self.LoreBox, 16 - off(32, 0.06), 251, 272, 66)
			for i, t in ipairs(self.Tiles) do
				local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
				Kit.place(t.Tile, t.X, t.Y - (i == self.Cursor and 4 or 0) + off(16, (c + r) * 0.03), TW, TH)
			end
		end
		self.HintText.Visible = not Kit.TouchOnly()
		-- the colour glides to the new fighter's
		if self.ColorAt then
			local k = move and math.clamp((now - self.ColorAt) / 0.3, 0, 1) or 1
			local c = k >= 1 and self.ColorTo or self.ColorFrom:Lerp(self.ColorTo, outCubic(k))
			if c ~= self.ColorNow then
				self.ColorNow = c
				paint(c)
			end
			if k >= 1 then
				self.ColorAt = nil
			end
		end
		-- the stat blocks light up left to right over 0.3 s
		if self.BarsAt then
			local k = move and math.clamp((now - self.BarsAt) / 0.3, 0, 1) or 1
			for _, b in pairs(self.StatBars) do
				self:DrawStat(b, k >= 1 and b.To or math.floor(b.From + (b.To - b.From) * outCubic(k) + 0.5))
			end
			if k >= 1 then
				self.BarsAt = nil
			end
		end
		-- the lore types in
		if self.LoreAt and self.Bio.MaxVisibleGraphemes >= 0 then
			local n = math.floor((now - self.LoreAt) * CharacterSelect.LoreCps)
			if not move or n >= #self.Bio.Text then
				self.Bio.MaxVisibleGraphemes = -1
			else
				self.Bio.MaxVisibleGraphemes = n
			end
		end
		-- the flash and the burst of pixel sparks on a new pick
		local fx = self.FxAt and (now - self.FxAt) or 99
		if fx < 0.5 and move then
			self.Flash.BackgroundTransparency = 0.55 + 0.45 * math.clamp(fx / 0.18, 0, 1)
			local d = outCubic(fx / 0.45)
			for _, s in ipairs(self.Sparks) do
				s.F.Visible = fx < 0.45
				Kit.place(s.F, math.floor(80 + math.cos(s.A) * s.R * d), math.floor(100 + math.sin(s.A) * s.R * d * 0.9), 3, 3)
				s.F.BackgroundTransparency = math.floor(d * 3) / 4
			end
		elseif self.FxAt then
			self.FxAt = nil
			self.Flash.BackgroundTransparency = 1
			for _, s in ipairs(self.Sparks) do
				s.F.Visible = false
			end
		end
		-- every few seconds the fighter throws a taunt (their pose) or an attack, then idles again
		if move and not self.Locked and self.TauntAt and now >= self.TauntAt and self.Fighter.Anim == "idle" and Roster[self.Cursor] then
			self.TauntN = (self.TauntN or 0) + 1
			if self.TauntN % 2 == 1 then
				FighterArt.Taunt(self.Fighter)
			else
				FighterArt.Play(self.Fighter, "attack")
			end
			self.TauntAt = now + CharacterSelect.TauntEvery
		end
		self.MasteryShine.Visible = move and (self.MasteryK or 0) > 0.05
		if not move then
			self.Glow.BackgroundTransparency = 0.5
			return
		end
		self.Aura:Step(now)
		-- the pointed-at tile's glow pulses (in steps)
		self.Glow.BackgroundTransparency = 0.35 + (math.floor(now * 6) % 3) * 0.15
		-- a glint runs along the mastery bar now and then
		local far = math.floor(252 * (self.MasteryK or 0))
		local at = math.floor(now * 120) % 400
		self.MasteryShine.Visible = at + 6 <= far
		Kit.place(self.MasteryShine, math.min(at, 246), 0, 6, 5)
		-- the big name rolls sideways (three copies end to end: no seam)
		local wide = ((self.RollLen or 6) + 2) * 48
		if wide < 640 / 2 then
			wide = 640 / 2 -- (a short name: still no gap at the right end)
		end
		local x = -(math.floor(now * 16) % wide)
		for i, o in ipairs(self.Rolls) do
			Kit.place(o, x + (i - 1) * wide, 0, wide, 49)
		end
		-- petals drift down and sideways
		for _, p in ipairs(self.Petals) do
			local k = (p.Ph + now * p.Sp) % 1
			local px = (p.X + k * 0.25 + math.sin(now * 0.9 + p.Sw) * 0.02) % 1
			Kit.place(p.F, math.floor(px * 640), math.floor(k * 372) - 6, 2, 1)
		end
	end

	return self
end

return CharacterSelect
