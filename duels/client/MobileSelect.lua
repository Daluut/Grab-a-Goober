--[[
	MOBILE CHARACTER SELECT  (StarterPlayerScripts.Duels.MobileSelect)   on a phone (Mobile.lua)
	  left    the fighter, big, in their colour, with their name, title and how hard they are to play
	  right   every fighter as a big face (tap: look, tap again: pick; the "?" picks at random), under them their three
	          moves (tap one: the fighter shows it and it says what it does), then the SKIN button and a big SELECT
	CHARACTERS is the same page with FAVOURITE in place of SELECT (or a double tap on the face).
	What is picked, starred and worn is CharacterSelect's (screen:Tap, Confirm, ToggleFav, PickSkin).
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Moves = require(RS.Duels:WaitForChild("Moves"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Mobile = require(script.Parent:WaitForChild("Mobile"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local SettingsScreen = require(script.Parent:WaitForChild("SettingsScreen"))
local CharacterSelect = require(script.Parent:WaitForChild("CharacterSelect"))

local C = Kit.C
local RIGHT, COLS, GAP = 374, 6, 5 -- units: the right side, faces in a row, between them
local SAY = 4 -- seconds a move's description stays
local TITLES = { fight = "PICK A FIGHTER", choose = "CHARACTERS", trainvs = "YOUR OPPONENT", cpuvs = "YOUR OPPONENT" }
local DIFF = { Easy = { 1, C.Cyan }, Normal = { 2, C.Gold }, Medium = { 2, C.Gold }, Hard = { 3, C.Red } }

local function build(P, screen, router)
	local Roster = DuelConfig.Roster
	local function rx(W)
		return W - RIGHT - 8
	end
	Kit.make("Frame", { Name = "Dim", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, Size = UDim2.fromScale(1, 1) }, P.F)
	-- the fighter's colour behind them, fading out to both sides
	local glow = Kit.make("Frame", { Name = "Glow", BackgroundColor3 = C.Red, BackgroundTransparency = 0.45 }, P.F)
	Kit.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, glow)
	P:Put(glow, function(W, H)
		return 0, 0, rx(W), H
	end)
	local stand = Kit.make("Frame", { Name = "Stand", BackgroundTransparency = 1 }, P.F)
	P:Put(stand, function(W, H)
		return 0, 48, rx(W), H - 48 - 74
	end)
	local floor = Kit.make("Frame", { Name = "Floor", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.45 }, stand)
	P:Put(floor, function(W, H)
		return W / 2 - 62, H - 10, 124, 12
	end)
	local hero = FighterArt.Sprite(stand, router.Chosen or 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, 0.99), Size = UDim2.fromScale(2, 1.25) }, nil, false)
	hero.NoSettle = true
	local mystery = P:Text(stand, { Name = "Mystery", Text = "?", TextColor3 = C.Gold, Visible = false }, 120, function(W, H)
		return 0, 0, W, H
	end)
	local ready = P:Text(P.F, { Name = "Ready", Text = "READY!", TextColor3 = C.Gold, Visible = false, ZIndex = 5 }, 26, function(W)
		return 0, 70, rx(W), 40
	end)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 4 }, ready)
	-- who it is
	local plate = Kit.make("Frame", { Name = "NamePlate", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15, ZIndex = 3 }, P.F)
	P:Put(plate, function(W, H)
		return 8, H - 72, rx(W) - 16, 66
	end)
	local edge = Kit.make("Frame", { Name = "Edge", BackgroundColor3 = C.Red, ZIndex = 3 }, plate)
	P:Put(edge, function(_, H)
		return 0, 0, 6, H
	end)
	local name = P:Text(plate, { Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, 22, function(W)
		return 14, 6, W - 60, 24
	end)
	local pips = {}
	for k = 1, 3 do -- how hard they are to play: 1 to 3 squares
		pips[k] = Kit.make("Frame", { Name = "Hard" .. k, ZIndex = 3 }, plate)
		P:Put(pips[k], function(W)
			return W - 48 + (k - 1) * 14, 12, 10, 10
		end)
	end
	local title = P:Text(plate, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 3 }, 14, function(W)
		return 14, 32, W - 16, 32
	end)
	local headText = Mobile.Head(P, "PICK A FIGHTER", function()
		screen:Back()
	end)
	headText.Parent.ZIndex = 1

	-- the faces
	local tiles = {}
	for n, t in ipairs(screen.Tiles) do
		local r = Roster[n]
		local b = Kit.make("TextButton", { Name = "Face_" .. n, Text = "", AutoButtonColor = false, BackgroundColor3 = r and r.Accent:Lerp(C.Ink, 0.55) or C.Plum }, P.F)
		b:SetAttribute("NoSkin", true)
		local line = Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		P:Put(b, function(W)
			local w = (RIGHT - GAP * (COLS - 1)) / COLS
			return rx(W) + (n - 1) % COLS * (w + GAP), 56 + math.floor((n - 1) / COLS) * (w + GAP), w, w
		end)
		local e = { B = b, Line = line }
		if r then
			e.Face = FighterArt.Sprite(b, n, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", false)
			e.Face.Fill, e.Face.Still = true, true
			P:Put(Kit.make("Frame", { Name = "Foot", BackgroundColor3 = r.Accent }, b), function(W, H)
				return 0, H - 5, W, 5
			end)
			e.Star = Kit.icon(b, "Star", C.Gold, { Name = "Star", Visible = false })
			P:Put(e.Star, function(W)
				return W - 18, 2, 16, 16
			end)
		else
			P:Text(b, { Name = "Q", Text = t.Random and "?" or "-", TextColor3 = C.Gold }, 32, function(W, H)
				return 0, 0, W, H
			end)
		end
		b.Activated:Connect(function()
			screen:Tap(n)
		end)
		tiles[n] = e
	end

	-- the three moves: a button each, and what the chosen one is beside them
	local function my(H)
		return H - 112
	end
	local moves, at = {}, 1
	for i = 1, 3 do
		local b = P:Button(P.F, "Btn_MOVE" .. i, nil, C.Coal, function(W, H)
			return rx(W) + (i - 1) * 54, my(H), 48, 50
		end, function()
			at = i
			P.SaidAt = os.clock()
			P.Fresh = nil
			local list = screen:MoveShow(i)
			if list then
				FighterArt.Play(hero, table.unpack(list))
			end
		end)
		moves[i] = { B = b }
	end
	local info = Kit.make("Frame", { Name = "MoveInfo", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.15 }, P.F)
	P:Put(info, function(W, H)
		return rx(W) + 164, my(H), RIGHT - 164, 50
	end)
	local moveName = P:Text(info, { Name = "MoveName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, 14, function(W)
		return 8, 2, W - 10, 30
	end)
	local moveKind = P:Text(info, { Name = "MoveKind", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left }, 14, function(W)
		return 8, 33, W - 10, 15
	end)
	local say = Kit.make("Frame", { Name = "MoveSays", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.05, Visible = false, ZIndex = 6 }, P.F)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 2 }, say)
	P:Put(say, function(W, H)
		return rx(W), my(H) - 80, RIGHT, 74 -- (three lines on the smallest phone)
	end)
	local sayText = P:Text(say, { Name = "Line", Text = "", TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 }, 14, function(W, H)
		return 10, 0, W - 20, H
	end)

	-- the bottom row
	local skin = P:Button(P.F, "Btn_SKIN", "", C.Plum, function(W, H)
		return rx(W), H - 56, 148, 50
	end, function()
		local r = Roster[screen.Cursor]
		local list = r and CharacterSelect.SkinsFor(screen.Cursor) or {}
		if #list == 0 then
			return
		end
		local now = 0
		for k, it in ipairs(list) do
			now = it.Id == screen.SkinView and k or now
		end
		if now == #list then
			screen:PickSkin(1) -- (their own colours again)
		else
			screen:WearSkin(list[now + 1])
		end
		P.Fresh = nil
	end, 14)
	local go = P:Button(P.F, "Btn_SELECT", "SELECT", C.Red, function(W, H)
		return rx(W) + 154, H - 56, RIGHT - 154, 50
	end, function()
		if screen.Intent == "choose" then
			screen:ToggleFav()
		else
			screen:Confirm()
		end
	end, 20)

	local function fresh()
		local n = screen.Cursor
		local r = Roster[n]
		local accent = r and r.Accent or C.Gold
		name.Text = r and r.Name or "RANDOM"
		title.Text = r and string.upper(r.Title) or "ANYONE CAN TURN UP"
		edge.BackgroundColor3, glow.BackgroundColor3 = accent, accent
		local d = r and (DIFF[r.Difficulty] or DIFF.Normal)
		for k, p in ipairs(pips) do
			p.Visible = d ~= nil
			p.BackgroundColor3 = d and k <= d[1] and d[2] or C.Coal
		end
		hero.Label.Visible, mystery.Visible = r ~= nil, r == nil
		if r then
			local skinId = screen.SkinView
			if hero.Fighter ~= n or hero.Skin ~= skinId or P.HeroFor ~= n then
				P.HeroFor = n
				FighterArt.Set(hero, n, skinId)
				FighterArt.PlayHold(hero, "victory", r.HoldPose and math.huge or 1.2)
			end
		end
		for i, t in ipairs(tiles) do
			local on = i == n
			t.Line.Color, t.Line.Thickness = on and Color3.new(1, 1, 1) or C.Ink, on and 4 or 2
			if t.Face then
				t.Face.Still = not on
				t.Face.Skin = CharacterSelect.WornSkin(Roster[i].Name)
			end
			if t.Star then
				t.Star.Visible = SettingsScreen.IsFav(i)
			end
		end
		for i, m in ipairs(moves) do
			local kind = r and (i == 1 and r.Kit.S1 or i == 2 and r.Kit.S2 or Moves.Ult(n)) or nil
			local icon, what = Moves.Icon(kind)
			m.B.Visible = r ~= nil
			m.B.BackgroundColor3 = i == at and (i == 3 and C.Gold or C.Blue) or C.Coal
			if m.IconFor ~= icon or m.IconOn ~= (i == at) then
				m.IconFor, m.IconOn = icon, i == at
				if m.Icon then
					m.Icon:Destroy()
				end
				m.Icon = Kit.icon(m.B, icon, i == at and i == 3 and C.Ink or i == 3 and C.Gold or C.Paper, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.6, 0.6), ZIndex = 2 })
			end
			if i == at then
				local mv = kind and Moves.Get(kind)
				moveName.Text = r and (i == 1 and r.Kit.S1Name or i == 2 and r.Kit.S2Name or r.Kit.Ult) or ""
				moveKind.Text = mv and (mv.Cooldown and what .. "  " .. tostring(mv.Cooldown) .. "s" or what) or ""
				sayText.Text = mv and mv.Text and mv.Text .. "." or ""
			end
		end
		info.Visible = r ~= nil
		local list = r and CharacterSelect.SkinsFor(n) or {}
		local it = screen.SkinView and DuelConfig.ShopById[screen.SkinView]
		skin.Visible = #list > 0
		if it then
			local own = CharacterSelect.OwnsSkin(it.Id)
			skin.Label.Text = (it.Name:match(":%s*(.+)$") or it.Name) .. (own and "" or "\n" .. (it.Price and it.Price .. " COINS" or "LOCKED"))
		else
			skin.Label.Text = "SKIN:\nDEFAULT"
		end
		if screen.Intent == "choose" then
			go.Visible = r ~= nil
			go.Label.Text = r and SettingsScreen.IsFav(n) and "FAVOURITED" or "FAVOURITE"
			go.BackgroundColor3 = r and SettingsScreen.IsFav(n) and C.Gold or C.Plum
			go.Label.TextColor3 = r and SettingsScreen.IsFav(n) and C.Ink or C.Paper
		else
			go.Visible = true
			go.Label.Text = "SELECT"
			go.BackgroundColor3, go.Label.TextColor3 = C.Red, C.Paper
		end
		P:Title(TITLES[screen.Intent] or "PICK A FIGHTER")
	end

	function P.Show()
		P.Fresh, P.SaidAt = nil, nil
	end
	function P.Step(now)
		if screen.Cursor ~= P.Last then
			P.Last, P.SaidAt, at = screen.Cursor, nil, 1
		end
		local fav = screen.Cursor <= #Roster and SettingsScreen.IsFav(screen.Cursor)
		local key = table.concat({ screen.Cursor, tostring(screen.SkinView), at, tostring(fav), screen.Intent, tostring(Roster[screen.Cursor] and CharacterSelect.WornSkin(Roster[screen.Cursor].Name)) }, "|")
		if P.Fresh ~= key then
			P.Fresh = key
			fresh()
		end
		say.Visible = P.SaidAt ~= nil and now - P.SaidAt < SAY and sayText.Text ~= ""
		if ready.Visible ~= screen.Locked then
			ready.Visible = screen.Locked
			if screen.Locked then
				ready.Text = screen.Opponent and "RIVAL SET!" or "READY!"
				FighterArt.PlayHold(hero, "victory", 1.2)
			end
		end
	end
end

Mobile.Register("Select", build)
return build
