--[[
	CHARACTER SELECT  (StarterPlayerScripts.Duels.CharacterSelect)
	CharacterSelectController + CharacterRoster + CharacterShowcase + CharacterInformationPanel.
	Arcade versus-screen layout on a 16:9 stage:
	  left     roster grid of face portraits (DuelConfig.RosterSlots, RosterCols across). Drawn fighters are bright;
	           empty slots show a lock until their fighter is drawn. The cursor tile brightens, its border
	           pulses and a P1 marker sits on it.
	  centre   the highlighted fighter, full body and large, in their idle stance with a rising aura in their
	           colour over a stripe backdrop that changes to their colour. Switching fighters: the old one
	           slides out and fades, the new one slides in, wipe bars cross and pixel sparks burst.
	  right    name (revealed by a wipe), title, fighting style, a line about them.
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

local CharacterSelect = {}
local C = Kit.C

function CharacterSelect.Build(router, stage)
	local Roster = DuelConfig.Roster
	local slots = DuelConfig.RosterSlots
	local COLS = DuelConfig.RosterCols
	local ROWS = math.ceil(slots / COLS)
	local self = { Cursor = 1, Tiles = {}, Locked = false, Intent = "choose" }

	-- HEADER
	local head = Kit.make("Frame", { Name = "Header", BackgroundColor3 = C.Navy, Size = UDim2.fromScale(1, 0.1) }, stage)
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Blue, Position = UDim2.fromScale(0, 0.94), Size = UDim2.fromScale(1, 0.06) }, head)
	Kit.text(head, { Name = "Title", Text = "SELECT YOUR FIGHTER", Position = UDim2.fromScale(0.3, 0.26), Size = UDim2.fromScale(0.4, 0.46) })
	local badge = Kit.make("Frame", { Name = "P1Badge", BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.03, 0.22), Size = UDim2.fromScale(0.06, 0.56) }, head)
	Kit.text(badge, { Text = "P1", Position = UDim2.fromScale(0.15, 0.15), Size = UDim2.fromScale(0.7, 0.7) })

	-- CENTRE: showcase
	local show = Kit.make("Frame", { Name = "Showcase", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.375, 0.12), Size = UDim2.fromScale(0.3, 0.76) }, stage)
	local back = Kit.make("Frame", { Name = "Backdrop", BackgroundColor3 = C.Plum, BackgroundTransparency = 0.3, Size = UDim2.fromScale(1, 1) }, show)
	self.Stripes = {}
	for i = 0, 5 do -- stepped diagonal stripes, hard edges
		local s = Kit.make("Frame", { Name = "Stripe" .. i, BackgroundColor3 = C.Red, BackgroundTransparency = 0.6, Position = UDim2.fromScale(-0.2 + i * 0.25, 0), Size = UDim2.fromScale(0.08, 1) }, back)
		table.insert(self.Stripes, s)
	end
	Kit.make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 0.9) }, back)
	self.Aura = Kit.aura(show, Roster[1].Accent, 26)
	for r = 0, 2 do
		local w = 0.62 - r * 0.15
		Kit.make("Frame", { Name = "Shadow" .. r, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.905 + r * 0.012), Size = UDim2.fromScale(w, 0.014), ZIndex = 2 }, show)
	end
	self.Fighter = FighterArt.Sprite(show, 1, { Name = "Fighter", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(1, 0.9), ZIndex = 3 }, nil, false)
	self.Ghost = FighterArt.Sprite(show, 1, { Name = "Ghost", Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(1, 0.9), ZIndex = 3, Visible = false }, nil, false)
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
	Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, show)

	-- LEFT: roster grid
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.025, 0.16), Size = UDim2.fromScale(0.33, 0.66) }, stage)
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
		local t = { Tile = tile, Edge = edge, Open = Roster[n] ~= nil }
		if t.Open then
			t.Face = FighterArt.Sprite(tile, n, { Name = "Face", Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.fromRGB(185, 180, 200) }, "face", false)
			Kit.make("Frame", { Name = "Accent", BackgroundColor3 = Roster[n].Accent, Position = UDim2.fromScale(0, 0.9), Size = UDim2.fromScale(1, 0.1), ZIndex = 2 }, tile)
		else
			tile.BackgroundColor3 = C.Navy
			Kit.icon(tile, "Lock", C.Plum, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.42, 0.42) })
		end
		t.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, tile)
		local p1 = Kit.make("Frame", { Name = "P1", BackgroundColor3 = C.Red, Visible = false, Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.4, 0.24), ZIndex = 5 }, tile)
		Kit.text(p1, { Text = "P1", ZIndex = 6, Position = UDim2.fromScale(0.12, 0.15), Size = UDim2.fromScale(0.76, 0.7) })
		t.Marker = p1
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
	Kit.text(stage, { Name = "Hint", Text = "ARROWS MOVE   ENTER PICK   ESC BACK", TextColor3 = C.Dim, Position = UDim2.fromScale(0.025, 0.84), Size = UDim2.fromScale(0.33, 0.025) })

	-- RIGHT: information panel
	local info = Kit.panel(stage, { Name = "Info", Position = UDim2.fromScale(0.695, 0.16), Size = UDim2.fromScale(0.28, 0.62), ClipsDescendants = true })
	local nameClip = Kit.make("Frame", { Name = "NameClip", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.06, 0.07), Size = UDim2.fromScale(0.88, 0.14) }, info)
	self.NameClip = nameClip
	self.Name = Kit.text(nameClip, { Name = "FighterName", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1 / 0.88 * 0.88, 0, 1, 0) })
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, self.Name)
	self.TitleText = Kit.text(info, { Name = "FighterTitle", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.24), Size = UDim2.fromScale(0.88, 0.06) })
	Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0.06, 0.34), Size = UDim2.fromScale(0.88, 0.012) }, info)
	Kit.text(info, { Name = "StyleKey", Text = "STYLE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.39), Size = UDim2.fromScale(0.4, 0.045) })
	self.Style = Kit.text(info, { Name = "FighterStyle", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.06, 0.45), Size = UDim2.fromScale(0.88, 0.05) })
	self.Bio = Kit.text(info, { Name = "FighterBio", Text = "", TextColor3 = C.Paper, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromScale(0.06, 0.56), Size = UDim2.fromScale(0.88, 0.2) })
	Kit.make("UITextSizeConstraint", { MaxTextSize = 16 }, self.Bio)
	Kit.text(info, { Name = "StatsNote", Text = "STATS ARRIVE WITH COMBAT (PHASE B)", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.06, 0.85), Size = UDim2.fromScale(0.88, 0.08) })
	self.Info = info

	-- BOTTOM: buttons
	local function btn(label, x, color, icon)
		local b = Kit.make("TextButton", { Name = "Btn_" .. label:gsub("%W", ""), Text = "", AutoButtonColor = true, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.93), Size = UDim2.fromScale(0.16, 0.075) }, stage)
		Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
		Kit.icon(b, icon, C.Paper, { Position = UDim2.fromScale(0.07, 0.22), Size = UDim2.fromScale(0.2, 0.56) })
		Kit.text(b, { Text = label, Position = UDim2.fromScale(0.3, 0.25), Size = UDim2.fromScale(0.62, 0.5) })
		return b
	end
	btn("BACK", 0.41, C.Coal, "Back").Activated:Connect(function()
		self:Back()
	end)
	btn("CONFIRM", 0.6, C.Red, "Fight").Activated:Connect(function()
		self:Confirm()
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
		for _, s in ipairs(self.Stripes) do
			s.BackgroundColor3 = accent
		end
		-- info panel
		self.Name.Text = r and r.Name or "???"
		self.Name.TextColor3 = accent
		self.TitleText.Text = r and r.Title:upper() or "LOCKED"
		self.Style.Text = r and r.Style or "-"
		self.Bio.Text = r and r.Bio or "This fighter is still being drawn. They join in a roster update."
		-- the old fighter slides out as a ghost, the new one slides in
		local had = self.Fighter.Label.Visible
		if had and not instant then
			FighterArt.Set(self.Ghost, self.Fighter.Fighter)
			self.Ghost.Label.Visible = true
			Kit.anim(0.14, function(t)
				self.Ghost.Label.Position = UDim2.fromScale(0.5 - 0.25 * t, 0.92)
				self.Ghost.Label.ImageTransparency = t
			end, function()
				self.Ghost.Label.Visible = false
			end)
		end
		self.LockBig.Visible = r == nil
		self.Fighter.Label.Visible = r ~= nil
		if r then
			FighterArt.Set(self.Fighter, n)
			if not instant then
				Kit.anim(0.16, function(t)
					self.Fighter.Label.Position = UDim2.fromScale(0.5 + 0.25 * (1 - t), 0.92)
					self.Fighter.Label.ImageTransparency = 1 - t
				end)
			else
				self.Fighter.Label.Position = UDim2.fromScale(0.5, 0.92)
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
				self.NameClip.Size = UDim2.fromScale(0.88 * t, 0.14)
				self.TitleText.Position = UDim2.fromScale(0.06 + 0.04 * (1 - t), 0.24)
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
			if t.Face then
				t.Face.Label.ImageColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(185, 180, 200)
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

	function self:Confirm()
		if router.Current ~= "Select" or self.Locked then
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
			t.Flash.BackgroundTransparency = 0.1 + 0.9 * k
		end)
		FighterArt.Play(self.Fighter, "jump", "land")
		Kit.anim(0.45, function(k) -- the intro hop
			self.Fighter.Label.Position = UDim2.fromScale(0.5, 0.92 - 0.08 * math.sin(k * math.pi))
		end)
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

	function self:Back()
		if self.Locked then
			return
		end
		UISound.Play("Back")
		router.Go("Main")
	end

	function self:OnShow(intent)
		self.Intent = intent or "choose"
		self.Locked = false
		self.Ready.Visible = false
		self.Shown = false
		self:SetCursor(router.Chosen, true)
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
		end
	end

	function self:Step(now)
		self.Aura:Step(now)
		-- the cursor border pulses in two hard steps
		local t = self.Tiles[self.Cursor]
		if t and not self.Locked then
			t.Edge.Thickness = (math.floor(now * 4) % 2 == 0) and 4 or 6
		end
		for i, s in ipairs(self.Stripes) do -- stripes drift slowly, in pixel steps
			local x = ((-0.2 + i * 0.25 + now * 0.03) % 1.5) - 0.25
			s.Position = UDim2.fromScale(math.floor(x * 60) / 60, 0)
		end
	end

	return self
end

return CharacterSelect
