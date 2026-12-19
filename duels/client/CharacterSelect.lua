--[[
	CHARACTER SELECT  (StarterPlayerScripts.Duels.CharacterSelect)
	CharacterSelectController + CharacterRoster + CharacterShowcase + CharacterInformationPanel.
	Arcade versus-screen layout on a 16:9 stage:
	  left     roster grid of face portraits (DuelConfig.RosterSlots, RosterCols across). Drawn fighters are bright;
	           empty slots show a lock until their fighter is drawn. The cursor tile brightens, its border
	           pulses and a P1 marker sits on it.
	  behind   the arena, dimmed, with a slanted slash band in the highlighted fighter's colour
	  centre   the highlighted fighter, full body and large, on a spotlit stage: their name huge behind them,
	           drifting speed lines, a glowing floor and corner brackets, all in their colour, plus a rising
	           aura. Switching fighters: the old one slides out and fades, the new one slides in, wipe bars
	           cross and pixel sparks burst.
	  right    name (revealed by a wipe), title, fighting style, a line about them, and their real moves
	           (damage, block, dodge numbers from DuelConfig.Combat).
	Keys: arrows / WASD / d-pad move, Enter / Z / A confirm, Esc / Backspace / B back. Mouse: hover previews,
	click confirms. Touch: tap previews, tap again confirms.
	Confirm: tile flash, the fighter's jump-and-land intro, READY!, then the router enters the arena
	(FIGHT) or returns to the main menu with the fighter chosen (CHARACTER SELECT).
	The cursor lives per player index (Markers[1]) so a second player's marker can be added later.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local Input = require(script.Parent:WaitForChild("Input"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))

local CharacterSelect = {}
local C = Kit.C

function CharacterSelect.Build(router, stage)
	local Roster = DuelConfig.Roster
	local slots = DuelConfig.RosterSlots
	local POSE_HOLD = 3 -- seconds a fighter holds the last frame of their winning pose before going idle
	local COLS = DuelConfig.RosterCols
	local ROWS = math.ceil(slots / COLS)
	local self = { Cursor = 1, Tiles = {}, Locked = false, Intent = "choose" }

	-- BACKDROP: the arena dimmed, darker at the edges, and a slanted band in the fighter's colour
	local dim = Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1) }, stage)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0.1) }) }, dim)
	self.Band = Kit.make("Frame", { Name = "Band", BackgroundColor3 = C.Red, BackgroundTransparency = 0.78, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.52, 0.5), Size = UDim2.fromScale(0.2, 1.6), Rotation = 14 }, stage)
	self.BandEdge = Kit.make("Frame", { Name = "BandEdge", BackgroundColor3 = C.Red, BackgroundTransparency = 0.4, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.645, 0.5), Size = UDim2.fromScale(0.006, 1.6), Rotation = 14 }, stage)

	-- HEADER: P1 badge, the title, a slanted accent underline and the mode you are picking for
	local head = Kit.make("Frame", { Name = "Header", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.1, Size = UDim2.fromScale(1, 0.085) }, stage)
	self.HeadRule = Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Red, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.94), Size = UDim2.fromScale(1, 0.06) }, head)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, self.HeadRule)
	local badge = Kit.make("Frame", { Name = "P1Badge", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.03, 0.22), Size = UDim2.fromScale(0.042, 0.54) }, head)
	Kit.make("UIStroke", { Color = C.Paper, Thickness = 2 }, badge)
	Kit.text(badge, { Text = "P1", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	self.Title = Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.085, 0.3), Size = UDim2.fromScale(0.4, 0.4) })
	self.Mode = Kit.text(head, { Name = "Mode", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.55, 0.36), Size = UDim2.fromScale(0.42, 0.28) })

	-- CENTRE: showcase
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.37, 0.11), Size = UDim2.fromScale(0.31, 0.78) }, stage)
	-- the stage: a spotlight in the fighter's colour fading to ink, their name huge behind them, speed lines
	local back = Kit.make("Frame", { Name = "Backdrop", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, show)
	-- a stepped pixel spotlight: wider and brighter towards the floor, soft at the sides
	self.Spot = Kit.make("Frame", { Name = "Spot", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, back)
	self.Beam = {}
	for k = 0, 7 do
		local w = 0.34 + k * 0.08
		local strip = Kit.make("Frame", { Name = "Beam" .. k, BackgroundColor3 = C.Red, BackgroundTransparency = 0.9 - k * 0.05, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1 + k * 0.1), Size = UDim2.fromScale(w, 0.1) }, self.Spot)
		Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(0.75, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, strip)
		table.insert(self.Beam, strip)
	end
	self.BigName = Kit.text(show, { Name = "BigName", Text = "", TextColor3 = C.Red, TextTransparency = 0.82, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(1.5, 0.24), Rotation = -8, ZIndex = 1 })
	self.Lines = {}
	for i = 1, 7 do -- speed lines that drift upward, in pixel steps
		local ln = Kit.make("Frame", { Name = "Line" .. i, BackgroundColor3 = C.Paper, BackgroundTransparency = 0.82, BorderSizePixel = 0, Size = UDim2.fromScale(0.012, 0.18 + (i % 3) * 0.06), ZIndex = 1 }, show)
		table.insert(self.Lines, ln)
	end
	self.Aura = Kit.aura(show, Roster[1].Accent, 26)
	-- glowing floor disc under the feet, then the shadow
	self.Floor = {}
	for r = 0, 3 do
		local w = 0.9 - r * 0.17
		local f = Kit.make("Frame", { Name = "Floor" .. r, BackgroundColor3 = C.Red, BackgroundTransparency = 0.82 - r * 0.12, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(w, 0.05 - r * 0.009), ZIndex = 2 }, show)
		table.insert(self.Floor, f)
	end
	for r = 0, 2 do
		local w = 0.5 - r * 0.12
		Kit.make("Frame", { Name = "Shadow" .. r, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.905 + r * 0.01), Size = UDim2.fromScale(w, 0.012), ZIndex = 2 }, show)
	end
	self.Corners = {}
	-- (the room it may fill is wider than the showcase: a frame's empty margins may spill past its edges,
	-- so the fighter is sized by height and comes out as big as the screen allows)
	self.Fighter = FighterArt.Sprite(show, 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(2, 0.9), ZIndex = 3 }, nil, false)
	self.Ghost = FighterArt.Sprite(show, 1, { Name = "Ghost", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(2, 0.9), ZIndex = 3, Visible = false }, nil, false)
	self.LockBig = Kit.icon(show, "Lock", C.Dim, { Name = "LockBig", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.36, 0.36), Visible = false, ZIndex = 3 })
	self.Wipes = {}
	for i = 1, 3 do
		table.insert(self.Wipes, Kit.make("Frame", { Name = "Wipe" .. i, BackgroundColor3 = C.Paper, Visible = false, ZIndex = 6, Position = UDim2.fromScale(0, 0.2 + i * 0.18), Size = UDim2.fromScale(0.3, 0.025) }, show))
	end
	self.Sparks = {}
	for i = 1, 12 do
		table.insert(self.Sparks, Kit.make("Frame", { Name = "Spark", BackgroundColor3 = C.Gold, Visible = false, ZIndex = 6, Size = UDim2.fromScale(0.025, 0.016) }, show))
	end
	self.Ready = Kit.text(show, { Name = "Ready", Text = "READY!", TextColor3 = C.Gold, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.9, 0.1), ZIndex = 7 })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, self.Ready)

	-- LEFT: roster grid
	-- square tiles: the grid keeps COLS : ROWS, so every cell is square at any screen shape
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.12), Size = UDim2.fromScale(0.325, 0.6) }, stage)
	local TILE_TALL = 1.15 -- tiles are a little taller than wide: room for the face and the name strip
	Kit.make("UIAspectRatioConstraint", { AspectRatio = COLS / (ROWS * TILE_TALL) }, grid)
	self.Grid = grid
	for n = 1, slots do
		local c, r = (n - 1) % COLS, math.floor((n - 1) / COLS)
		local tile = Kit.make("ImageButton", {
			Name = "Tile" .. n,
			Image = "",
			AutoButtonColor = false,
			BackgroundColor3 = C.Coal,
			Position = UDim2.fromScale(c / COLS + 0.012, r / ROWS + 0.012),
			Size = UDim2.fromScale(1 / COLS - 0.024, 1 / ROWS - 0.024),
		}, grid)
		local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, tile)
		Kit.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 115, 140)) }, tile)
		local t = { Tile = tile, Edge = edge, Open = Roster[n] ~= nil, Scale = Kit.make("UIScale", { Scale = 1 }, tile) }
		if t.Open then
			t.Face = FighterArt.Sprite(tile, n, { Name = "Face", ZIndex = 2, Size = UDim2.fromScale(1, 0.84), ImageColor3 = Color3.fromRGB(150, 145, 170) }, "face", false)
			t.Face.Fill = true -- head and a bit of the shoulders, filling the tile, the same for every fighter
			t.Face.Still = true -- portraits hold one frame: a bobbing crop looks choppy at tile size
			t.Accent = Kit.make("Frame", { Name = "Accent", BackgroundColor3 = Roster[n].Accent, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0.82), Size = UDim2.fromScale(1, 0.18), ZIndex = 2 }, tile)
			t.NameTag = Kit.text(t.Accent, { Name = "NameTag", Text = Roster[n].Name, TextColor3 = C.Ink, ZIndex = 3, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.76) })
		else
			tile.BackgroundColor3 = C.Navy
			Kit.icon(tile, "Lock", C.Plum, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.42, 0.42) })
		end
		t.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, tile)
		local p1 = Kit.make("Frame", { Name = "P1", BackgroundColor3 = C.Red, Visible = false, Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.4, 0.24), ZIndex = 5 }, tile)
		Kit.text(p1, { Text = "P1", ZIndex = 6, Position = UDim2.fromScale(0.12, 0.15), Size = UDim2.fromScale(0.76, 0.7) })
		t.Marker = p1
		-- FAVOURITE: a gold star in the corner of a fighter you starred in CHARACTERS
		t.Star = Kit.icon(tile, "Star", C.Gold, { Name = "Star", Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.03), Size = UDim2.fromScale(0.26, 0.26), ZIndex = 6 })
		tile.MouseEnter:Connect(function()
			if router.Current == "Select" and not self.Locked then
				self:SetCursor(n)
			end
		end)
		tile.Activated:Connect(function()
			if router.Current ~= "Select" or self.Locked then
				return
			end
			if self.Cursor ~= n then
				self:SetCursor(n) -- touch: first tap previews
			else
				self:Confirm()
			end
		end)
		self.Tiles[n] = t
	end
	self.Markers = { [1] = function()
		return self.Cursor
	end }
	self.HintText = Kit.text(stage, { Name = "Hint", Text = "ARROWS MOVE   ENTER PICK   R RANDOM   ESC BACK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.035, 0.925), Size = UDim2.fromScale(0.3, 0.022) })

	-- RANDOM: a wide tile under the grid; it lands on a random drawn fighter and picks it
	local rnd = Kit.make("TextButton", { Name = "Random", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.035, 0.45), Size = UDim2.fromScale(0.315, 0.058) }, stage)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, rnd)
	local q = Kit.make("Frame", { Name = "Icon", BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.035, 0.18), Size = UDim2.fromScale(0.075, 0.64) }, rnd)
	Kit.text(q, { Name = "Q", Text = "?", TextColor3 = C.Ink, Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })
	Kit.text(rnd, { Name = "Label", Text = "RANDOM FIGHTER", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.14, 0.3), Size = UDim2.fromScale(0.6, 0.4) })
	Kit.text(rnd, { Name = "Key", Text = "R", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.8, 0.3), Size = UDim2.fromScale(0.15, 0.4) })
	rnd.Activated:Connect(function()
		self:Random()
	end)

	-- MASTERY of the highlighted fighter (from your saved progress)
	local mast = Kit.panel(stage, { Name = "Mastery", Position = UDim2.fromScale(0.035, 0.53), Size = UDim2.fromScale(0.315, 0.19) })
	self.MasteryHead = Kit.text(mast, { Name = "Head", Text = "MASTERY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.13), Size = UDim2.fromScale(0.6, 0.15) })
	self.MasteryLevel = Kit.text(mast, { Name = "Level", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.66, 0.11), Size = UDim2.fromScale(0.28, 0.19) })
	self.MasteryXp = Kit.text(mast, { Name = "Xp", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.44, 0.12) })
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.06, 0.57), Size = UDim2.fromScale(0.88, 0.08) }, mast)
	self.MasteryFill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, track)
	self.MasteryNext = Kit.text(mast, { Name = "Next", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.75), Size = UDim2.fromScale(0.88, 0.1) })

	-- RIGHT: information panel
	local info = Kit.panel(stage, { Name = "Info", Position = UDim2.fromScale(0.7, 0.12), Size = UDim2.fromScale(0.27, 0.76), ClipsDescendants = true })
	local nameClip = Kit.make("Frame", { Name = "NameClip", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.07, 0.05), Size = UDim2.fromScale(0.86, 0.09) }, info)
	self.NameClip = nameClip
	self.Name = Kit.text(nameClip, { Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1 / 0.88 * 0.88, 0, 1, 0) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, self.Name)
	self.TitleText = Kit.text(info, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.155), Size = UDim2.fromScale(0.86, 0.035) })
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.32), Size = UDim2.fromScale(0.86, 0.004) }, info)
	-- STYLE and DIFFICULTY
	Kit.text(info, { Name = "StyleKey", Text = "STYLE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.215), Size = UDim2.fromScale(0.4, 0.03) })
	self.Style = Kit.text(info, { Name = "FighterStyle", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.255), Size = UDim2.fromScale(0.5, 0.034) })
	Kit.text(info, { Name = "DifficultyKey", Text = "DIFFICULTY", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.53, 0.215), Size = UDim2.fromScale(0.4, 0.03) })
	self.Difficulty = Kit.text(info, { Name = "FighterDifficulty", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.53, 0.255), Size = UDim2.fromScale(0.4, 0.034) })
	-- STATS: five pips each (they are real: see DuelConfig.StatMul)
	self.StatPips = {}
	for i, stat in ipairs(DuelConfig.StatNames) do
		local y = 0.345 + (i - 1) * 0.045
		Kit.text(info, { Name = "Stat" .. stat, Text = stat:upper(), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, y), Size = UDim2.fromScale(0.36, 0.027) })
		local pips = {}
		for k = 1, 5 do
			pips[k] = Kit.make("Frame", { Name = "Pip" .. stat .. k, BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.46 + (k - 1) * 0.097, y + 0.004), Size = UDim2.fromScale(0.085, 0.024) }, info)
		end
		self.StatPips[stat] = pips
	end
	-- CHARACTER LORE
	Kit.make("Frame", { Name = "Rule2", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.53), Size = UDim2.fromScale(0.86, 0.004) }, info)
	Kit.text(info, { Name = "LoreKey", Text = "CHARACTER LORE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.07, 0.55), Size = UDim2.fromScale(0.6, 0.03) })
	self.Bio = Kit.text(info, { Name = "FighterBio", Text = "", TextColor3 = C.Paper, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.07, 0.595), Size = UDim2.fromScale(0.86, 0.18) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 14 }, self.Bio)
	self.InfoEdge = Kit.make("Frame", { Name = "AccentEdge", BackgroundColor3 = C.Red, BorderSizePixel = 0, Size = UDim2.fromScale(0.018, 1) }, info)
	-- ABILITIES: two abilities and the ultimate, with the player's keys; the showcase previews each in turn
	Kit.make("Frame", { Name = "Rule3", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.07, 0.79), Size = UDim2.fromScale(0.86, 0.004) }, info)
	self.AbilityRows = {}
	for i, act in ipairs({ "Ability1", "Ability2", "Ultimate" }) do
		local y = 0.805 + (i - 1) * 0.062
		local row = Kit.make("TextButton", { Name = "Ability" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Plum, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromScale(0.04, y), Size = UDim2.fromScale(0.92, 0.054) }, info)
		local key = Kit.make("Frame", { Name = "Key", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.1, 0.8) }, row)
		Kit.make("UIStroke", { Color = i == 3 and C.Gold or C.Paper, Thickness = 1 }, key)
		local kl = Kit.text(key, { Name = "Label", Text = "", Position = UDim2.fromScale(0.1, 0.15), Size = UDim2.fromScale(0.8, 0.7) })
		local icon = Kit.icon(row, "Star", i == 3 and C.Gold or C.Cyan, { Name = "Icon", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.07, 0.7) })
		local name = Kit.text(row, { Name = "AbilityName", Text = "", TextColor3 = i == 3 and C.Gold or C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.25, 0.2), Size = UDim2.fromScale(0.73, 0.6) })
		self.AbilityRows[i] = { Row = row, Key = kl, Icon = icon, Name = name, Action = act }
		row.MouseEnter:Connect(function()
			self:Preview(i)
		end)
		row.Activated:Connect(function()
			self:Preview(i)
		end)
	end
	self.Info = info
	self.ShowBox = show
	self.RandomBtn, self.MasteryBox = rnd, mast

	-- BOTTOM: buttons
	local function btn(label, x, color, icon)
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.935), Size = UDim2.fromScale(0.145, 0.068) }, stage)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		Kit.icon(b, icon, C.Paper, { Position = UDim2.fromScale(0.07, 0.22), Size = UDim2.fromScale(0.2, 0.56) })
		Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.62, 0.5) })
		return b
	end
	btn("BACK", 0.448, C.Coal, "Back").Activated:Connect(function()
		self:Back()
	end)
	self.ConfirmBtn = btn("CONFIRM", 0.602, C.Red, "Fight")
	self.ConfirmBtn.Activated:Connect(function()
		self:Confirm()
	end)
	self.FavBtn = btn("FAVOURITE", 0.602, C.Coal, "Star")
	self.FavBtn.Visible = false
	self.FavBtn.Activated:Connect(function()
		self:ToggleFav()
	end)

	-- BEHAVIOUR -------------------------------------------------------------------------------------------
	local function burst()
		for i, s in ipairs(self.Sparks) do
			local ang = (i / #self.Sparks) * math.pi * 2
			s.Visible = true
			Kit.anim(0.35, function(t)
				local r = 0.05 + 0.3 * t
				local x = math.floor((0.5 + math.cos(ang) * r * 0.9) * 80) / 80
				local y = math.floor((0.5 + math.sin(ang) * r * 0.6) * 80) / 80
				s.Position = UDim2.fromScale(x, y)
				s.BackgroundTransparency = t
			end, function()
				s.Visible = false
			end)
		end
	end

	function self:Show(n, instant)
		local r = Roster[n]
		local accent = r and r.Accent or C.Dim
		self.Aura:SetColor(accent)
		for _, o in ipairs({ self.Spot, self.Band, self.BandEdge, self.HeadRule, self.InfoEdge, self.BigName }) do
			if o:IsA("TextLabel") then
				o.TextColor3 = accent
			else
				o.BackgroundColor3 = accent
			end
		end
		for _, o in ipairs(self.Floor) do
			o.BackgroundColor3 = accent
		end
		for _, o in ipairs(self.Beam) do
			o.BackgroundColor3 = accent
		end
		for _, o in ipairs(self.Corners) do
			o.BackgroundColor3 = accent
		end
		self.BigName.Text = r and r.Name or "???"
		self:ShowMastery(r)
		-- info panel
		self.Name.Text = r and r.Name or "???"
		self.Name.TextColor3 = accent
		self.TitleText.Text = r and r.Title:upper() or "LOCKED"
		self.Style.Text = r and r.Style or "-"
		self.Bio.Text = r and r.Lore or "This fighter is still being drawn. They join in a roster update."
		self.Difficulty.Text = r and r.Difficulty:upper() or "-"
		self.Difficulty.TextColor3 = r and (r.Difficulty == "Hard" and C.Red or (r.Difficulty == "Easy" and C.Cyan or C.Gold)) or C.Dim
		for stat, pips in pairs(self.StatPips) do
			local v = r and r.Stats[stat] or 0
			for k, pip in ipairs(pips) do
				pip.BackgroundColor3 = k <= v and accent or C.Ink
			end
		end
		local ICONS = { Dash = "Dash", Wave = "Wave", Rise = "Rise" }
		for i, row in ipairs(self.AbilityRows) do
			row.Key.Text = Input.Label(row.Action)
			row.Kind = r and (i == 1 and r.Kit.S1 or (i == 2 and r.Kit.S2 or "Ult")) or nil
			row.Name.Text = r and (i == 1 and r.Kit.S1Name or (i == 2 and r.Kit.S2Name or r.Kit.Ult)) or "-"
			local pos, size = row.Icon.Position, row.Icon.Size
			row.Icon:Destroy()
			row.Icon = Kit.icon(row.Row, ICONS[row.Kind] or "Star", i == 3 and C.Gold or C.Cyan, { Name = "Icon", Position = pos, Size = size })
		end
		self.PreviewAt, self.PreviewSlot = os.clock(), 0
		-- the old fighter slides out as a ghost, the new one slides in
		local had = self.Fighter.Label.Visible
		if had and not instant then
			FighterArt.Set(self.Ghost, self.Fighter.Fighter)
			self.Ghost.Label.Visible = true
			Kit.anim(0.14, function(t)
				FighterArt.MoveTo(self.Ghost, UDim2.fromScale(0.5 - 0.25 * t, 0.92))
				self.Ghost.Label.ImageTransparency = t
			end, function()
				self.Ghost.Label.Visible = false
			end)
		end
		self.LockBig.Visible = r == nil
		self.Fighter.Label.Visible = r ~= nil
		if r then
			FighterArt.Set(self.Fighter, n)
			FighterArt.PlayHold(self.Fighter, "victory", POSE_HOLD) -- their winning pose, held a while, then idle
			if self.ShowFavs then
				self:ShowFavs()
			end
			if not instant then
				Kit.anim(0.16, function(t)
					FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5 + 0.25 * (1 - t), 0.92))
					self.Fighter.Label.ImageTransparency = 1 - t
				end)
			else
				FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, 0.92))
				self.Fighter.Label.ImageTransparency = 0
			end
		end
		if not instant then
			for i, w in ipairs(self.Wipes) do
				w.Visible = true
				w.BackgroundColor3 = i == 2 and accent or C.Paper
				Kit.anim(0.18 + i * 0.03, function(t)
					w.Position = UDim2.fromScale(-0.3 + 1.4 * t, 0.2 + i * 0.18)
				end, function()
					w.Visible = false
				end)
			end
			if r then
				burst()
			end
			Kit.anim(0.2, function(t) -- name wipes in, panel lines nudge
				self.NameClip.Size = UDim2.fromScale(0.86 * t, 0.09)
				self.TitleText.Position = UDim2.fromScale(0.07 + 0.04 * (1 - t), 0.155)
			end)
		end
	end

	function self:SetCursor(n, silent)
		n = math.clamp(n, 1, slots)
		local changed = n ~= self.Cursor or not self.Shown
		self.Cursor = n
		for i, t in ipairs(self.Tiles) do
			local on = i == n
			t.Marker.Visible = on
			t.Edge.Color = on and (Roster[i] and Roster[i].Accent or C.Dim) or C.Ink
			-- the hovered tile is lifted above its neighbours; its face and stripe are lifted with it (they were
			-- left under the tile, which hid the face of the fighter you were pointing at)
			t.Tile.ZIndex = on and 3 or 1
			if t.Accent then
				t.Accent.ZIndex = on and 5 or 2
				-- the name rides on the stripe: lifted with it, or the stripe covers the name of the fighter you point at
				t.NameTag.ZIndex = on and 6 or 3
			end
			if t.Face then
				t.Face.Label.ZIndex = on and 4 or 2
				t.Face.Label.ImageColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(150, 145, 170)
			end
			local target = on and 1.1 or 1
			if t.Scale.Scale ~= target then
				local from = t.Scale.Scale
				Kit.anim(0.12, function(k)
					t.Scale.Scale = from + (target - from) * k
				end)
			end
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

	-- the showcase fighter shows an ability: the row lights up and the fighter plays the move's animation
	local PREVIEW = { Dash = { "dodge", "attack" }, Wave = { "attack" }, Rise = { "jump", "attack", "land" }, Ult = { "victory", "attack" } }
	function self:Preview(i)
		local row = self.AbilityRows[i]
		if not row or not row.Kind or self.Locked then
			return
		end
		self.PreviewSlot, self.PreviewAt = i, os.clock()
		for k, rw in ipairs(self.AbilityRows) do
			rw.Row.BackgroundTransparency = k == i and 0.35 or 1
		end
		local list = PREVIEW[row.Kind]
		if FighterArt.V2(self.Fighter.Fighter) then -- the sharp art has each ability's own animation
			list = row.Kind == "Ult" and { "ult_start", "ult_loop", "ult_end" } or { "special" .. i }
		end
		FighterArt.Play(self.Fighter, table.unpack(list))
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
			self.FavBtn.BackgroundColor3 = on and C.Gold or C.Coal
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
			FighterArt.PlayHold(self.Fighter, "victory", POSE_HOLD)
		end
	end

	function self:Confirm()
		if router.Current ~= "Select" or self.Locked then
			return
		end
		if self.Intent == "choose" then -- CHARACTERS is a gallery: ENTER stars the fighter instead of picking
			self:ToggleFav()
			return
		end
		local n = self.Cursor
		local t = self.Tiles[n]
		if not Roster[n] then
			UISound.Play("Locked")
			router.Toast("LOCKED: THIS FIGHTER IS STILL BEING DRAWN")
			Kit.anim(0.25, function(k)
				t.Edge.Thickness = 3 + 3 * math.abs(math.sin(k * 12)) * (1 - k)
			end)
			return
		end
		self.Locked = true
		UISound.Play("Confirm")
		Kit.anim(0.4, function(k)
			t.Flash.BackgroundTransparency = Kit.flash(0.1) + (1 - Kit.flash(0.1)) * k
		end)
		FighterArt.PlayHold(self.Fighter, "victory", POSE_HOLD) -- the winning pose (standing: no hop)
		FighterArt.MoveTo(self.Fighter, UDim2.fromScale(0.5, 0.92))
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
		local nextReward
		for l = lv + 1, M.Max do
			if M.Coins[l] then
				nextReward = "LV " .. l .. ": +" .. M.Coins[l] .. " COINS"
				break
			end
		end
		if not nextReward and lv < M.Max then
			nextReward = "LV " .. M.Max .. ": MASTER TITLE"
		end
		self.MasteryNext.Text = not r and "" or (nextReward and ("NEXT  " .. nextReward) or "FULLY MASTERED")
	end

	-- RANDOM: a random drawn fighter (never the locked slots), then the normal confirm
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
		self.RandomBtn.Visible = not browse
		if self.HintText then
			self.HintText.Text = browse and "ARROWS BROWSE   ENTER FAVOURITE   ESC BACK" or "ARROWS MOVE   ENTER PICK   R RANDOM   ESC BACK"
		end
		local lvl = string.upper(router.CpuLevel or "Normal")
		self.Mode.Text = ({ fight = "MODE: ONLINE DUEL", train = "TRAINING: PICK YOUR FIGHTER", choose = "THE ROSTER: EVERY FIGHTER, THEIR MOVES AND STORY",
			cpu = (router.Rules == "Knockout" and "KNOCKOUT " or "VS CPU ") .. lvl .. ": PICK YOUR FIGHTER", arcade = "ARCADE: PICK YOUR FIGHTER", party = "PARTY: PICK YOUR FIGHTER",
			trainvs = "TRAINING: PICK YOUR OPPONENT (CPU " .. lvl .. ")", cpuvs = (router.Rules == "Knockout" and "KNOCKOUT" or "VS CPU") .. ": PICK YOUR OPPONENT (" .. lvl .. ")" })[self.Intent] or ""
		self.Opponent = self.Intent == "trainvs" or self.Intent == "cpuvs"
		self.Locked = false
		self.Ready.Visible = false
		self.Shown = false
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
		elseif k == K.Escape or k == K.Backspace or k == K.ButtonB then
			self:Back()
		elseif k == K.R or k == K.ButtonY then
			self:Random()
		end
	end

	-- ENTRANCE: the info panel slides in from the right, the random button and mastery from the left,
	-- and the roster tiles pop up in a diagonal wave
	local function ease(t)
		t = math.clamp(t, 0, 1)
		return 1 - (1 - t) ^ 3
	end
	-- LAYOUT for the screen it is on: the roster grid takes as much of the left side as it can (wide screens
	-- give it more width, the showcase less), the showcase fighter gets the full height, and the random
	-- button and mastery panel sit right under the grid; reworked whenever the screen size changes
	function self:Layout()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize
		if not vp or vp.X <= 0 or vp.Y <= 0 then
			return
		end
		if self.LaidFor == vp then
			return
		end
		self.LaidFor = vp
		local a = vp.X / vp.Y
		local wide = a > 1.95
		local narrow = a < 1.6 -- tablets and old 4:3 screens
		local gridW = wide and 0.39 or (narrow and 0.4 or 0.35)
		local top = 0.11
		local hMax = 0.9 - 0.19 - 0.09 - top -- room left for the random button and the mastery panel
		local aspect = COLS / (ROWS * TILE_TALL)
		local W, H = gridW * vp.X, hMax * vp.Y
		if W / H > aspect then
			W = H * aspect
		else
			H = W / aspect
		end
		self.Grid.Position = UDim2.fromScale(0.03, top)
		self.Grid.Size = UDim2.fromScale(W / vp.X, H / vp.Y)
		local below = top + H / vp.Y
		local colW = math.max(W / vp.X, 0.3)
		local L = { RandY = below + 0.015, MastY = below + 0.09, InfoX = narrow and 0.69 or 0.7, InfoY = 0.11 }
		self.L = L
		self.RandomBtn.Size = UDim2.fromScale(colW - 0.01, 0.058)
		self.RandomBtn.Position = UDim2.fromScale(0.035, L.RandY)
		self.MasteryBox.Size = UDim2.fromScale(colW - 0.01, 0.19)
		self.MasteryBox.Position = UDim2.fromScale(0.035, L.MastY)
		self.Info.Size = UDim2.fromScale(narrow and 0.29 or 0.27, 0.78)
		self.Info.Position = UDim2.fromScale(L.InfoX, L.InfoY)
		-- the showcase: between the left column and the info panel, nearly the full height
		local left = 0.03 + colW + 0.02
		self.ShowBox.Position = UDim2.fromScale(left, 0.09)
		self.ShowBox.Size = UDim2.fromScale(L.InfoX - 0.015 - left, 0.86)
		-- key hints: only with a keyboard, kept left of the buttons in the middle
		self.HintText.Visible = not Kit.TouchOnly()
		self.HintText.Position = UDim2.fromScale(0.035, 0.935)
		self.HintText.Size = UDim2.fromScale(math.min(colW, 0.3), 0.018)
	end

	function self:Step(now)
		self:Layout()
		if self.Enter then
			self.Enter = false
			self.T0 = Kit.ReduceMotion and now - 10 or now
		end
		local e = now - (self.T0 or now - 10)
		if e < 1 then
			local ti = ease(e / 0.4)
			self.Info.Position = UDim2.fromScale((self.L and self.L.InfoX or 0.7) + 0.32 * (1 - ti), self.L and self.L.InfoY or 0.12)
			local tl = ease((e - 0.08) / 0.4)
			local L = self.L or {}
			self.RandomBtn.Position = UDim2.fromScale(0.035 - 0.42 * (1 - tl), L.RandY or 0.45)
			self.MasteryBox.Position = UDim2.fromScale(0.035 - 0.42 * (1 - ease((e - 0.14) / 0.4)), L.MastY or 0.53)
			for i, t in ipairs(self.Tiles) do
				local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
				local k = ease((e - (c + r) * 0.03) / 0.22)
				t.Scale.Scale = (i == self.Cursor and 1.1 or 1) * (0.4 + 0.6 * k)
			end
		end
		self.Aura:Step(now)
		-- (abilities play when you point at their row: the fighter itself holds its winning pose, then idles)
		-- the cursor border pulses in two hard steps
		local t = self.Tiles[self.Cursor]
		if t and not self.Locked then
			t.Edge.Thickness = (math.floor(now * 4) % 2 == 0) and 4 or 6
		end
		for i, ln in ipairs(self.Lines) do -- speed lines rise, in pixel steps
			local y = 1.1 - ((now * (0.35 + (i % 3) * 0.12) + i * 0.37) % 1.4)
			ln.Position = UDim2.fromScale((i * 0.137) % 0.95 + 0.02, math.floor(y * 60) / 60)
		end
		-- the floor glow breathes in two steps
		local glow = (math.floor(now * 2) % 2) * 0.06
		for r, f in ipairs(self.Floor) do
			f.BackgroundTransparency = 0.82 - (r - 1) * 0.12 - glow
		end
	end

	return self
end

return CharacterSelect
