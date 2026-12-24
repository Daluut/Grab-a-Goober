--[[
	CHARACTER SELECT  (StarterPlayerScripts.Duels.CharacterSelect)
	CharacterSelectController + CharacterRoster + CharacterShowcase + CharacterInformationPanel.
	A 16:9 stage, laid out like a modern fighting game:
	  behind   the live arena under a deep midnight veil, and one wide soft light in the fighter's colour (it
	           glides to the next fighter's on a switch); their name, huge and faint, rolls sideways.
	  left     who they are: the name in the pixel font, title, style, difficulty, the lore typed in, your MASTERY.
	  centre   the fighter, big, in a pool of light. Picking a fighter: the old one slides out, the new one slides
	           in with a small bounce and strikes their intro pose, then idles; now and then a taunt or an attack.
	  right    stat bars that fill, and the Q / E / R moves as cards (pointing at a card plays that move).
	  foot     the whole roster in two rows (DuelConfig.RosterSlots, RosterCols across): the pointed-at face lifts,
	           lights up and moves. The slot after the last fighter is a "?" tile: a random fighter.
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
local Input = require(script.Parent:WaitForChild("Input"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))

local CharacterSelect = {}
local C = Kit.C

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
CharacterSelect.Veil = 0.16 -- how much of the arena shows through the veil behind the screen

local DIFF = { Easy = { 1, C.Cyan }, Normal = { 2, C.Gold }, Hard = { 3, C.Red } }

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
	local PANEL_Z = 4 -- the roster, mastery, skins and info panels: above the showcase (fighter 3, flash 4)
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

	-- BACKDROP -------------------------------------------------------------------------------------------
	Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = CharacterSelect.Veil, Size = UDim2.fromScale(1, 1) }, stage)
	-- one wide soft light behind the fighter, in their colour, and a darker foot under the roster
	self.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 1.5), Rotation = 12 }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.62), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.7, 0.62), NumberSequenceKeypoint.new(1, 1) }) }, self.Band)
	local foot = Kit.make("Frame", { Name = "BottomFade", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromScale(1, 0.45) }, stage)
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.15), NumberSequenceKeypoint.new(1, 0) }) }, foot)
	-- the fighter's name, huge and faint, rolling sideways in a seamless loop (three copies, end to end)
	local roll = Kit.make("Frame", { Name = "NameRoll", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0, 0.24), Size = UDim2.fromScale(1, 0.3) }, stage)
	self.NameRoll = roll
	self.BigName = Kit.text(roll, { Pixel = true, Name = "BigName", Text = "", TextColor3 = C.Red, TextTransparency = 0.93, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 1) })
	self.BigName2 = Kit.text(roll, { Pixel = true, Name = "BigName2", Text = "", TextColor3 = C.Red, TextTransparency = 0.93, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 1) })
	self.BigName3 = Kit.text(roll, { Pixel = true, Name = "BigName3", Text = "", TextColor3 = C.Red, TextTransparency = 0.93, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(1, 1) })
	self.Rolls = { self.BigName, self.BigName2, self.BigName3 }
	-- drifting petals (square pixels, in screen pixel steps)
	self.Petals = {}
	local petalBox = Kit.make("Frame", { Name = "Petals", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, stage)
	local rngP = Random.new(11)
	for i = 1, 8 do
		local pf = Kit.make("Frame", { Name = "Petal" .. i, BackgroundColor3 = i % 3 == 0 and Color3.fromRGB(255, 214, 226) or Color3.fromRGB(240, 132, 172), BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.fromOffset(4, 4) }, petalBox)
		table.insert(self.Petals, { F = pf, X = rngP:NextNumber(0, 1), Sp = rngP:NextNumber(0.03, 0.07), Ph = rngP:NextNumber(0, 1), Sw = rngP:NextNumber(0, 6) })
	end

	-- HEADER: the title and, beside it, what you are picking for
	local head = Kit.make("Frame", { Name = "Header", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.035), Size = UDim2.fromScale(0.9, 0.05) }, stage)
	local badge = Kit.slant(head, { Name = "P1Badge", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0, 0.06), Size = UDim2.fromScale(0.036, 0.88) })
	Kit.text(badge, { Text = "P1", Position = UDim2.fromScale(0.1, 0.2), Size = UDim2.fromScale(0.8, 0.6) })
	self.Badge = badge
	self.Title = Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.05, 0.12), Size = UDim2.fromScale(0.36, 0.76) })
	self.Mode = Kit.text(head, { Name = "Mode", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.42, 0.3), Size = UDim2.fromScale(0.5, 0.4) })

	-- CENTRE: showcase
	-- (not clipped: a weapon may reach past the edges; the roster, mastery, skins and info panels have ZIndex 3
	-- against the showcase's 1, so a long weapon or cape goes under them, never over the lore or a name)
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, ClipsDescendants = false, Position = UDim2.fromScale(0.37, 0.09), Size = UDim2.fromScale(0.31, 0.86) }, stage)
	local back = Kit.make("Frame", { Name = "Backdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, show)
	-- a soft pool of light behind them, rising from the floor
	self.Spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, back)
	self.Beam = {}
	local pool = Kit.make("Frame", { Name = "Beam1", BackgroundColor3 = C.Red, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1.02), Size = UDim2.fromScale(0.7, 1.25) }, self.Spot)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }) }, pool)
	table.insert(self.Beam, pool)
	self.Aura = Kit.aura(show, Roster[1].Accent, 26)
	-- the light on the floor under their feet: soft rings in their colour round a shadow
	self.Floor, self.FloorBase = {}, {}
	local FEET = 0.93
	for r = 0, 2 do
		local f = Kit.make("Frame", { Name = "Glow" .. r, BackgroundColor3 = C.Red, BackgroundTransparency = 0.86 - r * 0.08, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, FEET + 0.008), Size = UDim2.fromScale(0.78 - r * 0.15, 0.05 - r * 0.013), ZIndex = 2 }, show)
		Kit.make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
		table.insert(self.Floor, f)
	end
	self.Rim = Kit.make("Frame", { Name = "Rim", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, FEET + 0.008), Size = UDim2.fromScale(0.36, 0.016), ZIndex = 2 }, show)
	Kit.make("UICorner", { CornerRadius = UDim.new(1, 0) }, self.Rim)
	table.insert(self.FloorBase, self.Rim)
	self.Corners = {}
	-- the fighter, big: the frame may be wider than the showcase (empty margins and long weapons reach past it)
	self.Fighter = FighterArt.Sprite(show, 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, FEET), Size = UDim2.fromScale(3, 0.9), ZIndex = 3 }, nil, false)
	self.Fighter.NoSettle = true -- a pose plays once, holds, then the fighter idles (no rocking loop)
	-- the quick accent flash and pixel sparks of a new pick
	self.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = C.Red, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, FEET), Size = UDim2.fromScale(0.5, 0.7), ZIndex = 4 }, show)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, self.Flash)
	local burst = Kit.make("Frame", { Name = "Burst", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, show)
	self.Sparks = {}
	for i = 1, 16 do
		local a = (i - 1) / 16 * math.pi * 2
		local sp = Kit.make("Frame", { Name = "Px" .. i, BackgroundColor3 = C.Red, BorderSizePixel = 0, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), ZIndex = 5 }, burst)
		table.insert(self.Sparks, { F = sp, A = a, R = 0.22 + (i % 3) * 0.07 })
	end
	-- the "?" tile: a big question mark instead of a fighter
	self.Mystery = Kit.text(show, { Pixel = true, Name = "Mystery", Text = "?", TextColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.36), ZIndex = 3 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, self.Mystery)
	self.LockBig = self.Mystery
	self.Ready = Kit.text(show, { Pixel = true, Name = "Ready", Text = "READY!", TextColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.9, 0.1), ZIndex = 7 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, self.Ready)

	-- FOOT: the roster ------------------------------------------------------------------------------------
	-- square-ish tiles: the grid keeps COLS : ROWS x TILE_TALL, so every cell keeps its shape at any screen
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.12), Size = UDim2.fromScale(0.325, 0.6) }, stage)
	local TILE_TALL = 0.92 -- tiles are a little wider than tall
	Kit.make("UIAspectRatioConstraint", { AspectRatio = COLS / (ROWS * TILE_TALL) }, grid)
	self.Grid = grid
	-- the pulsing outer glow of the pointed-at tile (one, moved to that tile)
	self.Glow = Kit.make("Frame", { Name = "Glow", BackgroundColor3 = C.Red, BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 2 }, grid)
	Kit.make("UICorner", { CornerRadius = UDim.new(0, 13) }, self.Glow)
	self.GlowScale = Kit.make("UIScale", { Scale = 1 }, self.Glow)
	local function tilePos(n)
		local c, r = (n - 1) % COLS, math.floor((n - 1) / COLS)
		return UDim2.fromScale((c + 0.04) / COLS, (r + 0.045) / ROWS)
	end
	local TILE_SIZE = UDim2.fromScale(0.92 / COLS, 0.91 / ROWS)
	for n = 1, slots do
		local r = Roster[n]
		local isRandom = n == RANDOM_SLOT
		local tile = Kit.make("ImageButton", {
			Name = "Tile" .. n,
			Image = "",
			AutoButtonColor = false,
			BackgroundColor3 = r and r.Accent or C.Plum,
			Position = tilePos(n),
			Size = TILE_SIZE,
			ZIndex = 1,
		}, grid)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Plum, Thickness = 1 }, tile)
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 8) }, tile)
		-- dark at the top, the fighter's colour at the bottom
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 60, 84)), ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 170, 196)) }) }, tile)
		local t = { Tile = tile, Edge = edge, Open = r ~= nil, Random = isRandom, Home = tilePos(n), Scale = Kit.make("UIScale", { Scale = 1 }, tile) }
		if r then
			t.Face = FighterArt.Sprite(tile, n, { Name = "Face", ZIndex = 2, Size = UDim2.fromScale(1, 1) }, "face", false)
			t.Face.Fill = true -- head and a bit of the shoulders, filling the tile, the same for every fighter
			t.Face.Still = true -- one frame, except on the pointed-at tile
			t.Accent = Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.1, Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), ZIndex = 2 }, tile)
			Kit.make("UICorner", { CornerRadius = UDim.new(0, 8) }, t.Accent)
			Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.15), NumberSequenceKeypoint.new(1, 0) }) }, t.Accent)
			t.NameTag = Kit.text(t.Accent, { Name = "NameTag", Text = r.Name, ZIndex = 3, Position = UDim2.fromScale(0.05, 0.5), Size = UDim2.fromScale(0.9, 0.4) })
		elseif isRandom then
			t.Q = Kit.text(tile, { Name = "Q", Text = "?", TextColor3 = C.Gold, ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.46) })
			t.Accent = Kit.make("Frame", { Name = "Accent", BackgroundTransparency = 1, Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), ZIndex = 2 }, tile)
			t.NameTag = Kit.text(t.Accent, { Name = "NameTag", Text = "RANDOM", TextColor3 = C.Gold, ZIndex = 3, Position = UDim2.fromScale(0.05, 0.5), Size = UDim2.fromScale(0.9, 0.4) })
		else
			Kit.icon(tile, "Lock", C.Dim, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.42, 0.42) })
		end
		-- every tile but the pointed-at one is a little darker
		t.Shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.72, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, tile)
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 8) }, t.Shade)
		t.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, tile)
		Kit.make("UICorner", { CornerRadius = UDim.new(0, 8) }, t.Flash)
		local p1 = Kit.make("Frame", { Name = "P1", BackgroundColor3 = C.Red, Visible = false, Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.28, 0.22), ZIndex = 5 }, tile)
		Kit.text(p1, { Text = "P1", ZIndex = 6, Position = UDim2.fromScale(0.12, 0.15), Size = UDim2.fromScale(0.76, 0.7) })
		t.Marker = p1
		-- FAVOURITE: a gold star in the corner of a fighter you starred in CHARACTERS
		t.Star = Kit.icon(tile, "Star", C.Gold, { Name = "Star", Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.95, 0.05), Size = UDim2.fromScale(0.22, 0.22), ZIndex = 6 })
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
	self.Markers = { [1] = function()
		return self.Cursor
	end }

	-- UNDER THE GRID: a slim MASTERY bar, then the SKINS strip --------------------------------------------
	local mast = Kit.panel(stage, { Name = "Mastery", Position = UDim2.fromScale(0.035, 0.75), Size = UDim2.fromScale(0.42, 0.06) })
	self.MasteryHead = Kit.text(mast, { Name = "Head", Text = "MASTERY", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.17), Size = UDim2.fromScale(0.36, 0.27) })
	self.MasteryLevel = Kit.text(mast, { Name = "Level", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.55), Size = UDim2.fromScale(0.12, 0.3) })
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Ink, BorderSizePixel = 0, ClipsDescendants = true, Position = UDim2.fromScale(0.17, 0.62), Size = UDim2.fromScale(0.5, 0.16) }, mast)
	self.MasteryFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) }, track)
	self.MasteryShine = Kit.make("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.new(0, 10, 1, 0) }, self.MasteryFill)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, self.MasteryShine)
	self.MasteryXp = Kit.text(mast, { Name = "Xp", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.4, 0.17), Size = UDim2.fromScale(0.27, 0.27) })
	-- the next reward, as an icon and a short line
	local nxt = Kit.make("Frame", { Name = "NextBox", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, BorderSizePixel = 0, Position = UDim2.fromScale(0.7, 0.16), Size = UDim2.fromScale(0.27, 0.68) }, mast)
	self.MasteryIcon = Kit.icon(nxt, "Coin", C.Gold, { Name = "NextIcon", Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.2, 0.76) })
	self.MasteryNextBox = nxt
	self.MasteryNext = Kit.text(nxt, { Name = "Next", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.3, 0.26), Size = UDim2.fromScale(0.66, 0.48) })
	-- SKINS: the fighter's colours (DEFAULT) and their skin, as palettes. Pressing one shows it on the fighter
	-- in the middle; an owned one is worn at once (the server checks you own it); one not owned says where
	-- to get it. Only released skins whose art is uploaded are shown (nothing faked), and with none released
	-- (Cosmetics.SkinsOut) the whole strip is hidden.
	local skins = Kit.panel(stage, { Name = "Skins", Position = UDim2.fromScale(0.035, 0.82), Size = UDim2.fromScale(0.42, 0.07) })
	Kit.text(skins, { Name = "Head", Text = "SKINS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.025, 0.3), Size = UDim2.fromScale(0.12, 0.4) })
	self.Swatches = {}
	for i = 1, 2 do
		local sw = Kit.make("TextButton", { Name = "Swatch" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.16 + (i - 1) * 0.105, 0.14), Size = UDim2.fromScale(0.09, 0.72) }, skins)
		sw:SetAttribute("NoSkin", true) -- (it is filled with its colours, not with a button's slab)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Plum, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sw)
		local cells = {}
		for k = 1, 3 do
			cells[k] = Kit.make("Frame", { Name = "C" .. k, BackgroundColor3 = C.Coal, BorderSizePixel = 0, Position = UDim2.fromScale((k - 1) / 3, 0), Size = UDim2.fromScale(1 / 3 + 0.001, 1) }, sw)
		end
		local lock = Kit.icon(sw, "Lock", C.Paper, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.55, 0.55), Visible = false })
		local on = Kit.make("Frame", { Name = "On", BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.08), Size = UDim2.fromScale(0.6, 0.1), Visible = false }, sw)
		self.Swatches[i] = { Frame = sw, Cells = cells, Edge = edge, Lock = lock, On = on }
		sw.Activated:Connect(function()
			self:PickSkin(i)
		end)
	end
	self.SkinNote = Kit.text(skins, { Name = "Note", Text = "DEFAULT", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.39, 0.16), Size = UDim2.fromScale(0.59, 0.32) })
	self.SkinHint = Kit.text(skins, { Name = "Hint", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.39, 0.54), Size = UDim2.fromScale(0.59, 0.28) })

	-- LEFT: who they are ----------------------------------------------------------------------------------------
	local story = Kit.make("Frame", { Name = "Story", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.14), Size = UDim2.fromScale(0.29, 0.44) }, stage)
	local nameClip = Kit.make("Frame", { Name = "NameClip", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 0.19) }, story)
	self.NameClip = nameClip
	self.Name = Kit.text(nameClip, { Pixel = true, Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.12), Size = UDim2.fromScale(1, 0.76) })
	Kit.cap(self.Name, 72)
	self.Banner = Kit.slant(story, { Name = "Banner", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0, 0.215), Size = UDim2.new(0.18, 0, 0, 4) })
	self.TitleText = Kit.text(story, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.26), Size = UDim2.fromScale(1, 0.066) })
	local function fact(name, key, x, w)
		local b = Kit.make("Frame", { Name = name .. "Box", BackgroundColor3 = C.Navy, BackgroundTransparency = 0.25, Position = UDim2.fromScale(x, 0.37), Size = UDim2.fromScale(w, 0.16) }, story)
		Kit.text(b, { Name = name .. "Key", Text = key, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.17), Size = UDim2.fromScale(0.84, 0.22) })
		return Kit.text(b, { Name = "Fighter" .. name, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, 0.52), Size = UDim2.fromScale(0.84, 0.3) })
	end
	self.Style = fact("Style", "STYLE", 0, 0.53)
	self.Difficulty = fact("Difficulty", "DIFFICULTY", 0.56, 0.44)
	-- the lore, typed in
	self.Bio = Kit.prose(story, { Name = "FighterBio", Text = "", TextColor3 = Color3.fromRGB(206, 212, 236), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0, 0.59), Size = UDim2.fromScale(1, 0.4) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 20 }, self.Bio)
	self.Story = story

	-- RIGHT: stats and moves ---------------------------------------------------------------------------------------
	local info = Kit.panel(stage, { Name = "Info", Position = UDim2.fromScale(0.7, 0.14), Size = UDim2.fromScale(0.26, 0.55), ClipsDescendants = true })
	Kit.text(info, { Name = "StatsKey", Text = "STATS", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.045), Size = UDim2.fromScale(0.5, 0.032) })
	-- STATS: a bar each (the values are real: see DuelConfig.StatMul), filling left to right
	self.StatBars = {}
	for i, stat in ipairs(DuelConfig.StatNames) do
		local sy = 0.105 + (i - 1) * 0.062
		Kit.text(info, { Name = "Stat" .. stat, Text = stat:upper(), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, sy), Size = UDim2.fromScale(0.34, 0.034) })
		local bar = Kit.make("Frame", { Name = "Bar" .. stat, BackgroundColor3 = Kit.Theme.Tone.WoodDark, Position = UDim2.fromScale(0.42, sy + 0.007), Size = UDim2.fromScale(0.52, 0.02) }, info)
		local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = CharacterSelect.StatColors[stat] or C.Gold, Size = UDim2.fromScale(0, 1) }, bar)
		self.StatBars[stat] = { Bar = bar, Fill = fill, From = 0, To = 0 }
	end
	Kit.text(info, { Name = "MovesKey", Text = "MOVES", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.39), Size = UDim2.fromScale(0.5, 0.032) })
	-- MOVES: cards (key, icon, name, type); pointing at one plays that move on the fighter
	self.AbilityRows = {}
	for i, act in ipairs({ "Ability1", "Ability2", "Ultimate" }) do
		local cy = 0.445 + (i - 1) * 0.177
		local ult = i == 3
		local card = Kit.make("TextButton", { Name = "Ability" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, BackgroundTransparency = 1, Position = UDim2.fromScale(0.05, cy), Size = UDim2.fromScale(0.9, 0.158) }, info)
		card:SetAttribute("NoSkin", true)
		local plate = Kit.make("Frame", { Name = "Plate", BackgroundColor3 = ult and Color3.fromRGB(58, 46, 56) or C.Navy, Size = UDim2.fromScale(1, 1) }, card)
		Kit.make("UIStroke", { Name = "Edge", Color = ult and C.Gold or C.Plum, Thickness = 1, Transparency = ult and 0.3 or 0 }, plate)
		local icon = Kit.icon(card, "Star", ult and C.Gold or C.Cyan, { Name = "Icon", Position = UDim2.fromScale(0.05, 0.24), Size = UDim2.fromScale(0.12, 0.52) })
		local name = Kit.text(card, { Name = "AbilityName", Text = "", TextColor3 = ult and C.Gold or C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.21, 0.2), Size = UDim2.fromScale(0.62, 0.3) })
		local kind = Kit.text(card, { Name = "MoveType", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.21, 0.6), Size = UDim2.fromScale(0.62, 0.21) })
		local key = Kit.make("Frame", { Name = "Key", BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(0.11, 0.5) }, card)
		Kit.make("UIStroke", { Color = C.Plum, Thickness = 1 }, key)
		local kl = Kit.text(key, { Name = "Label", Text = "", Position = UDim2.fromScale(0.1, 0.22), Size = UDim2.fromScale(0.8, 0.56) })
		self.AbilityRows[i] = { Row = card, Plate = plate, Key = kl, Icon = icon, Name = name, Type = kind, Action = act }
		card.MouseEnter:Connect(function()
			self:Preview(i)
		end)
		card.Activated:Connect(function()
			self:Preview(i)
		end)
	end
	self.Info = info
	self.ShowBox = show
	self.MasteryBox, self.SkinBox = mast, skins
	-- Keep the panels and everything in them above the showcase fighter (ZIndex 3) however the ScreenGui sorts:
	-- with Global sorting (what a script-made ScreenGui gets in Studio) a child with a lower ZIndex than its
	-- panel draws UNDER the panel's own fill, which hid the name, stats and lore behind a dark sheet. So each
	-- panel sits at PANEL_Z and every descendant is raised by the same amount, keeping their order among themselves.
	for _, p in ipairs({ grid, mast, skins, info, story }) do
		p.ZIndex = PANEL_Z
		local function up(d)
			-- (a button's slab is made at its button's own, already raised place: raised again it would hide the button)
			if d:IsA("GuiObject") and d.Name ~= "SkinSlab" and not d:FindFirstAncestor("SkinSlab") then
				d.ZIndex += PANEL_Z
			end
		end
		for _, d in ipairs(p:GetDescendants()) do
			up(d)
		end
		p.DescendantAdded:Connect(up)
	end

	-- BOTTOM: the buttons with their keys, and key hints ------
	local function btn(name, label, key, x, w, color, icon)
		local b = Kit.make("TextButton", { Name = "Btn_" .. name, Text = "", AutoButtonColor = true, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.946), Size = UDim2.fromScale(w, 0.06), ZIndex = 6 }, stage)
		b:SetAttribute("NoSkin", true)
		local plate = Kit.slant(b, { Name = "Plate", BackgroundColor3 = color, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, 0.35, 4)
		Kit.icon(b, icon, C.Paper, { Name = "Icon", Position = UDim2.fromScale(0.07, 0.25), Size = UDim2.fromScale(0.14, 0.5), ZIndex = 7 })
		Kit.text(b, { Name = "Label", Text = label, ZIndex = 7, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.25, 0.3), Size = UDim2.fromScale(0.45, 0.4) })
		local kc = Kit.make("Frame", { Name = "KeyCap", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.95, 0.5), Size = UDim2.fromScale(0.19, 0.5), ZIndex = 7 }, b)
		Kit.text(kc, { Name = "K", Text = key, ZIndex = 8, TextColor3 = C.Dim, Position = UDim2.fromScale(0.1, 0.24), Size = UDim2.fromScale(0.8, 0.52) })
		return b, plate
	end
	local backBtn = btn("BACK", "BACK", "BKSP", 0.7, 0.12, C.Navy, "Back")
	backBtn.Activated:Connect(function()
		self:Back()
	end)
	self.BackBtn = backBtn
	self.ConfirmBtn, self.ConfirmPlate = btn("CONFIRM", "SELECT", "ENTER", 0.865, 0.19, C.Red, "Fight")
	self.ConfirmBtn.Activated:Connect(function()
		self:Confirm()
	end)
	self.FavBtn, self.FavPlate = btn("FAVOURITE", "FAVOURITE", "ENTER", 0.865, 0.19, C.Navy, "Star")
	self.FavBtn.Visible = false
	self.FavBtn.Activated:Connect(function()
		if Kit.TouchOnly() then
			self:DoubleTap(true) -- mobile: double tap here too
		else
			self:ToggleFav()
		end
	end)
	-- key hints: pixel keycaps, bigger and brighter than before (keyboard only)
	local hints = Kit.make("Frame", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.93), Size = UDim2.fromScale(0.34, 0.032) }, stage)
	self.HintText = hints
	self.HintSets = {
		pick = { { "ARROWS", "MOVE" }, { "ENTER", "PICK" }, { "R", "RANDOM" }, { "BKSP", "BACK" } },
		browse = { { "ARROWS", "BROWSE" }, { "ENTER", "STAR" }, { "BKSP", "BACK" } },
	}
	function self:SetHints(set)
		for _, c in ipairs(hints:GetChildren()) do
			c:Destroy()
		end
		local x = 0
		for i, h in ipairs(set) do
			local kw = 0.035 + #h[1] * 0.018
			local cap = Kit.make("Frame", { Name = "Cap" .. i, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(x, 0.05), Size = UDim2.fromScale(kw, 0.9) }, hints)
			Kit.make("UICorner", { CornerRadius = UDim.new(0, 6) }, cap)
			Kit.text(cap, { Name = "K", Text = h[1], TextColor3 = C.Paper, Position = UDim2.fromScale(0.1, 0.24), Size = UDim2.fromScale(0.8, 0.52) })
			local lw = 0.02 + #h[2] * 0.02
			Kit.text(hints, { Name = "Do" .. i, Text = h[2], TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(x + kw + 0.015, 0.22), Size = UDim2.fromScale(lw, 0.56) })
			x += kw + lw + 0.035
		end
	end
	self:SetHints(self.HintSets.pick)

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	-- every piece that takes the fighter's colour, and the colour it is gliding from / to
	local function paint(c)
		self.Band.BackgroundColor3 = c
		self.Flash.BackgroundColor3 = c
		self.Glow.BackgroundColor3 = c
		for _, o in ipairs(self.Rolls) do
			o.TextColor3 = c
		end
		Kit.slantColor(self.Banner, c)
				for _, o in ipairs(self.Floor) do
			o.BackgroundColor3 = c
		end
		for _, o in ipairs(self.Beam) do
			o.BackgroundColor3 = c
		end
		for _, s in ipairs(self.Sparks) do
			s.F.BackgroundColor3 = c
		end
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
		-- info panel
		self.Name.Text = r and r.Name or (isRandom and "RANDOM" or "???")
		self.TitleText.Text = r and r.Title:upper() or (isRandom and "ANY FIGHTER, PICKED FOR YOU" or "LOCKED")
		self.Style.Text = r and r.Style:upper() or "-"
		self.Bio.Text = r and r.Lore or (isRandom and "Cannot choose? This tile lands on one of the fighters at random and picks them." or "This fighter is still being drawn. They join in a roster update.")
		self.LoreAt = os.clock()
		self.Bio.MaxVisibleGraphemes = (instant or not moving()) and -1 or 0
		self.Difficulty.Text = r and r.Difficulty:upper() or "-"
		self.Difficulty.TextColor3 = r and (DIFF[r.Difficulty] or DIFF.Normal)[2] or C.Dim
		for stat, b in pairs(self.StatBars) do
			b.From = b.Fill.Size.X.Scale
			b.To = (r and r.Stats[stat] or 0) / 5
			if instant or not moving() then
				b.From = b.To
				b.Fill.Size = UDim2.fromScale(b.To, 1)
			end
		end
		self.BarsAt = os.clock()
		for i, row in ipairs(self.AbilityRows) do
			row.Key.Text = Input.Label(row.Action)
			row.Kind = r and (i == 1 and r.Kit.S1 or (i == 2 and r.Kit.S2 or Moves.Ult(n))) or nil
			local mv = row.Kind and Moves.Get(row.Kind)
			local icon, kind = Moves.Icon(row.Kind)
			row.Name.Text = r and (i == 1 and r.Kit.S1Name or (i == 2 and r.Kit.S2Name or r.Kit.Ult)) or "-"
			row.Type.Text = mv and (mv.Cooldown and string.format("%s  %ss", kind, tostring(mv.Cooldown)) or kind) or "" -- (what it is, and its cooldown)
			local pos, size = row.Icon.Position, row.Icon.Size
			row.Icon:Destroy()
			row.Icon = Kit.icon(row.Row, icon, i == 3 and C.Gold or C.Cyan, { Name = "Icon", Position = pos, Size = size })
			row.Row.BackgroundTransparency = 1
			row.Plate.BackgroundTransparency = 0
			local edge = row.Plate:FindFirstChild("Edge")
			if edge then
				edge.Color = i == 3 and C.Gold or C.Plum
			end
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
			Kit.anim(0.2, function(t) -- the name wipes in along its banner
				self.NameClip.Size = UDim2.fromScale(t, 0.19)
				self.TitleText.Position = UDim2.fromScale(0.05 * (1 - t), 0.26)
				self.Banner.Size = UDim2.new(0.18 * t, 0, 0, 4)
			end)
		else
			self.NameClip.Size = UDim2.fromScale(1, 0.19)
			self.TitleText.Position = UDim2.fromScale(0, 0.26)
		end
	end

	function self:SetCursor(n, silent)
		n = math.clamp(n, 1, slots)
		local changed = n ~= self.Cursor or not self.Shown
		self.Cursor = n
		for i, t in ipairs(self.Tiles) do
			local on = i == n
			t.Marker.Visible = on
			-- the pointed-at tile: a 2 px white border, full brightness, lifted above its neighbours (with its face
			-- and stripe: they sit on the tile), and it rises 4 px
			t.Edge.Color = on and Color3.new(1, 1, 1) or C.Plum
			t.Edge.Thickness = on and 3 or 1
			t.Shade.BackgroundTransparency = on and 1 or 0.72
			t.Tile.ZIndex = PANEL_Z + (on and 3 or 1)
			t.Tile.Position = on and (t.Home + UDim2.fromOffset(0, -4)) or t.Home
			if t.Accent then
				t.Accent.ZIndex = PANEL_Z + (on and 5 or 2)
				-- the name rides on the stripe: lifted with it, or the stripe covers the name of the fighter you point at
				t.NameTag.ZIndex = PANEL_Z + (on and 6 or 3)
			end
			if t.Face then
				t.Face.Label.ZIndex = PANEL_Z + (on and 4 or 2)
				t.Face.Still = not on -- the pointed-at face moves; the others hold one frame
			end
			local target = on and 1.1 or 1
			if t.Scale.Scale ~= target then
				local from = t.Scale.Scale
				Kit.anim(0.12, function(k)
					t.Scale.Scale = from + (target - from) * k
				end)
			end
		end
		local ct = self.Tiles[n]
		if ct then -- the glow sits behind the pointed-at tile
			self.Glow.Position = ct.Home + UDim2.fromOffset(-6, -10)
			self.Glow.Size = TILE_SIZE + UDim2.fromOffset(12, 12)
			self.GlowScale.Scale = 1.1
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
		self.PreviewSlot, self.PreviewAt = i, os.clock()
		for k, rw in ipairs(self.AbilityRows) do
			rw.Row.BackgroundTransparency = k == i and 0.35 or 1
			rw.Plate.BackgroundTransparency = k == i and 0 or 0.2
			local e = rw.Plate:FindFirstChild("Edge")
			if e then
				e.Color = k == i and Color3.new(1, 1, 1) or (k == 3 and C.Gold or C.Plum)
			end
		end
		-- what it does, where the lore was, until another card or fighter is pointed at
		local mv = Moves.Get(row.Kind)
		if mv and mv.Text then
			self.Bio.Text = mv.Text .. "."
			self.LoreAt, self.Bio.MaxVisibleGraphemes = os.clock(), -1
		end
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
			local label = self.FavBtn:FindFirstChild("Label")
			if label then
				label.Text = on and "FAVOURITED" or "FAVOURITE"
			end
			Kit.slantColor(self.FavPlate, on and C.Gold or C.Coal)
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

	function self:Confirm()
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
		self.Ready.Text = self.Opponent and "CHALLENGER SET!" or "READY!"
		self.Ready.Visible = true
		Kit.anim(0.2, function(k)
			self.Ready.Size = UDim2.fromScale(0.9 * (0.4 + 0.6 * k), 0.1)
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
		self.MasteryHead.Text = r and (r.Name .. " MASTERY") or "MASTERY"
		self.MasteryLevel.Text = "LV " .. lv
		self.MasteryXp.Text = need > 0 and (into .. " / " .. need .. " XP") or "MAX"
		self.MasteryFill.Size = UDim2.fromScale(need > 0 and math.clamp(into / need, 0, 1) or 1, 1)
		self.MasteryFill.BackgroundColor3 = r and r.Accent or C.Dim
		local M = DuelConfig.Progression.Mastery
		local text, icon = nil, "Coin"
		for l = lv + 1, M.Max do
			if M.Coins[l] then
				text = "LV" .. l .. " +" .. M.Coins[l]
				break
			end
		end
		if not text and lv < M.Max then
			text, icon = "LV" .. M.Max .. " TITLE", "Medal"
		end
		if not text then
			text, icon = "MASTERED", "Trophy"
		end
		self.MasteryNext.Text = r and text or ""
		self.MasteryNextBox.Visible = r ~= nil
		if self.MasteryIconName ~= icon then
			local pos, size = self.MasteryIcon.Position, self.MasteryIcon.Size
			self.MasteryIcon:Destroy()
			self.MasteryIcon = Kit.icon(self.MasteryNextBox, icon, C.Gold, { Name = "NextIcon", Position = pos, Size = size })
			self.MasteryIconName = icon
		end
	end

	-- RANDOM: a random drawn fighter (never an empty slot), then the normal confirm
	function self:Random()
		if router.Current ~= "Select" or self.Locked or self.Intent == "choose" then
			return
		end
		self:SetCursor(math.random(1, #Roster))
		self:Confirm()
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
		self.Intent = intent or "choose"
		self.Title.Text = self.Intent == "choose" and "CHARACTERS" or "SELECT YOUR FIGHTER"
		local browse = self.Intent == "choose"
		self.ConfirmBtn.Visible = not browse
		self.FavBtn.Visible = browse
		self:SetHints(browse and self.HintSets.browse or self.HintSets.pick)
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

	-- LAYOUT for the screen it is on: the roster grid takes the left side (big tiles: easy to read and to tap
	-- on a phone), the mastery bar and skins strip sit right under it, the showcase fighter between it and the
	-- info panel. Measured on the 16:9 menu stage (not the whole window: on a wide window the stage is
	-- narrower than the screen), reworked whenever its size changes.
	function self:Layout()
		local st = stage.AbsoluteSize
		if st.X <= 0 or st.Y <= 0 then
			return
		end
		if self.LaidFor == st then
			return
		end
		self.LaidFor = st
		local vp = st
		-- the roster across the foot: as big as two rows fit between the panels and the buttons
		local top, room = 0.71, 0.195
		local aspect = COLS / (ROWS * TILE_TALL)
		local H = room * vp.Y
		local W = math.min(H * aspect, 0.92 * vp.X)
		H = W / aspect
		self.Grid.AnchorPoint = Vector2.new(0.5, 0)
		self.Grid.Position = UDim2.fromScale(0.5, top)
		self.Grid.Size = UDim2.fromScale(W / vp.X, H / vp.Y)
		local L = { MastY = 0.6, SkinY = 0.675, InfoX = 0.7, InfoY = 0.14, Left = 0.04, StoryY = 0.14 }
		self.L = L
		self.MasteryBox.Size = UDim2.fromScale(0.29, 0.07)
		self.MasteryBox.Position = UDim2.fromScale(L.Left, L.MastY)
		self.SkinBox.Size = UDim2.fromScale(0.29, 0.03)
		self.SkinBox.Position = UDim2.fromScale(L.Left, L.SkinY)
		self.Info.Size = UDim2.fromScale(0.26, 0.55)
		self.Info.Position = UDim2.fromScale(L.InfoX, L.InfoY)
		self.ShowBox.Position = UDim2.fromScale(0.345, 0.1)
		self.ShowBox.Size = UDim2.fromScale(0.34, 0.61)
		-- the platform glow and sparks at a pixel size that suits the screen
		local px = math.max(2, math.floor(st.Y / 180))
		for _, s in ipairs(self.Sparks) do
			s.F.Size = UDim2.fromOffset(px * 2, px * 2)
		end
		for _, p in ipairs(self.Petals) do
			p.F.Size = UDim2.fromOffset(px * 2, px)
		end
		self.Aura:SetPixel(px)
		self.MasteryShine.Size = UDim2.new(0, px * 6, 1, 0)
		-- the rolling name: big, the full name on one line at any length
		local rh = 0.3 * st.Y
		local w = (self.RollLen or 6) + 2
		local wpx = w * rh * 0.82
		self.RollW = wpx / st.X
		for _, o in ipairs(self.Rolls) do
			o.Size = UDim2.fromScale(self.RollW, 1)
		end
		-- key hints: only with a keyboard
		self.HintText.Visible = not Kit.TouchOnly()
		for _, b in ipairs({ self.BackBtn, self.ConfirmBtn, self.FavBtn }) do
			local cap = b:FindFirstChild("KeyCap")
			if cap then
				cap.Visible = not Kit.TouchOnly()
			end
		end
	end

	function self:Step(now)
		if self.RollLenFor ~= self.RollLen then -- a new name: lay the roll out again
			self.RollLenFor = self.RollLen
			self.LaidFor = nil
		end
		self:Layout()
		local move = moving()
		if self.Enter then
			self.Enter = false
			self.T0 = (Kit.ReduceMotion or not move) and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		local L = self.L or {}
		if e < 1 then -- ENTRANCE: the info panel slides in from the right, the bars from the left, tiles pop up
			local ti = outCubic(e / 0.4)
			self.Info.Position = UDim2.fromScale((L.InfoX or 0.7) + 0.32 * (1 - ti), L.InfoY or 0.14)
			self.Story.Position = UDim2.fromScale((L.Left or 0.04) - 0.32 * (1 - ti), L.StoryY or 0.14)
			self.MasteryBox.Position = UDim2.fromScale(0.04 - 0.5 * (1 - outCubic((e - 0.08) / 0.4)), L.MastY or 0.6)
			self.SkinBox.Position = UDim2.fromScale(0.04 - 0.5 * (1 - outCubic((e - 0.14) / 0.4)), L.SkinY or 0.675)
			for i, t in ipairs(self.Tiles) do
				local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
				local k = outCubic((e - (c + r) * 0.03) / 0.22)
				t.Scale.Scale = (i == self.Cursor and 1.1 or 1) * (0.4 + 0.6 * k)
			end
		elseif not self.Settled then
			self.Settled = true
			self.Info.Position = UDim2.fromScale(L.InfoX or 0.7, L.InfoY or 0.14)
			self.Story.Position = UDim2.fromScale(L.Left or 0.04, L.StoryY or 0.14)
			self.MasteryBox.Position = UDim2.fromScale(0.04, L.MastY or 0.6)
			self.SkinBox.Position = UDim2.fromScale(0.04, L.SkinY or 0.675)
		end
		if e < 1 then
			self.Settled = false
		end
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
		-- stat bars fill left to right over 0.3 s
		if self.BarsAt then
			local k = move and math.clamp((now - self.BarsAt) / 0.3, 0, 1) or 1
			for _, b in pairs(self.StatBars) do
				local v = k >= 1 and b.To or (b.From + (b.To - b.From) * outCubic(k))
				b.Fill.Size = UDim2.fromScale(v, 1)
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
		-- the accent flash and the burst of pixel sparks on a new pick
		local fx = self.FxAt and (now - self.FxAt) or 99
		if fx < 0.5 and move then
			self.Flash.BackgroundTransparency = 0.55 + 0.45 * math.clamp(fx / 0.18, 0, 1)
			local d = outCubic(fx / 0.45)
			for _, s in ipairs(self.Sparks) do
				s.F.Visible = fx < 0.45
				local rr = s.R * d
				local x = 0.5 + math.cos(s.A) * rr
				local yy = 0.52 + math.sin(s.A) * rr * 0.8
				s.F.Position = UDim2.fromScale(math.floor(x * 80) / 80, math.floor(yy * 80) / 80)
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
		local t = self.Tiles[self.Cursor]
		if not move then
			self.Glow.BackgroundTransparency = 0.5
			return
		end
		self.Aura:Step(now)
		-- the pointed-at tile's glow pulses (in steps)
		if t and not self.Locked then
			self.Glow.BackgroundTransparency = 0.35 + (math.floor(now * 6) % 3) * 0.15
		end
		-- the mastery bar shimmers
		self.MasteryShine.Position = UDim2.new((now * 0.6) % 1.6 - 0.3, 0, 0, 0)
		-- the big name rolls sideways (three copies end to end: no seam)
		if self.RollW and self.RollW > 0 then
			local x = -((now * 0.025) % self.RollW)
			for i, o in ipairs(self.Rolls) do
				o.Position = UDim2.fromScale(x + (i - 1) * self.RollW, 0)
			end
		end
		-- petals drift down and sideways
		for _, p in ipairs(self.Petals) do
			local k = (p.Ph + now * p.Sp) % 1
			local x = (p.X + k * 0.25 + math.sin(now * 0.9 + p.Sw) * 0.02) % 1
			p.F.Position = UDim2.fromScale(math.floor(x * 320) / 320, math.floor((k * 1.1 - 0.05) * 180) / 180)
		end
		-- the platform glow breathes in two steps
		local glow = (math.floor(now * 2) % 2) * 0.06
		for r, f in ipairs(self.Floor) do
			f.BackgroundTransparency = 0.86 - (r - 1) * 0.08 - glow
		end
	end

	return self
end

return CharacterSelect
