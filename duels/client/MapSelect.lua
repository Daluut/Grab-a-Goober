--[[
	MAP SELECT  (StarterPlayerScripts.Duels.MapSelect)   choose the stage for VS CPU or TRAINING
	Comes after both fighter picks. On a computer the whole screen IS the stage under the cursor, alive (ArenaView), with
	your fighter and the rival already standing on it; its name, what it is and whose home it is stand on a plate, and every
	fight stage plus RANDOM (TRAINING also offers the PRACTICE HALL, first) is a picture in one row at the bottom.
	A phone keeps a page of its own (Phone.Specs): big cards and a still picture, nothing rebuilt behind them. CONFIRM sends the choice to the server, which checks it against the Maps registry.
	Keys: arrows / WASD / D-pad move, Enter / Z / A confirm, Esc / Backspace / B back to the fighter pick.

	MapSelect.Build(router, stage, net) -> screen object (OnShow(intent), OnKey(key), Step(now))
	  intent "cpuvs" fires Net "VsCpu" (fighter, level, opponent, mapId, rules: router.Rules "Knockout" or nil)
	  intent "trainvs" fires Net "Train" (fighter, opponent, level, mapId)
	router.LastMap remembers the last stage picked (the cursor starts there).
]]
local RS = game:GetService("ReplicatedStorage")
local Maps = require(RS:WaitForChild("Duels"):WaitForChild("Maps"))
local Scenery = require(RS.Duels:WaitForChild("Scenery"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local PixelWord = require(script.Parent:WaitForChild("PixelWord"))
local ArenaView = require(script.Parent:WaitForChild("ArenaView"))
local MenuFight = require(script.Parent:WaitForChild("MenuFight"))

local MapSelect = {}
local SETTLE = 0.12 -- seconds the cursor rests before the stage behind changes (running along the row builds nothing)
local C = Kit.C
local COLS = 3

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- the stage drawn small: its thumbnail if uploaded, otherwise its Scenery shapes (as in the arena)
local function preview(parent, map, name, detail)
	local box = Kit.make("Frame", { Name = name, BackgroundColor3 = rgb(map.Palette.Backdrop), ClipsDescendants = true, Size = UDim2.fromScale(1, 1) }, parent)
	local thumb = Maps.ThumbOf(map)
	if thumb > 0 then
		local img = Kit.make("ImageLabel", { Name = "Thumb", BackgroundTransparency = 1, Image = "rbxassetid://" .. thumb, ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1) }, box)
		pcall(function()
			img.ResampleMode = Enum.ResamplerMode.Pixelated
		end)
		return box
	end
	-- no thumbnail: the part around the horizon, from the stage's atlas when it has one, else its Scenery shapes
	local art = Maps.Layout(map)
	local W, horizon, MH = art.Sky[3], art.SkyTop, art.Mid[4]
	local top, bottom = math.max(0, horizon - 150), horizon + 30
	local x0, x1 = W * 0.18, W * 0.82
	local offset = { Sky = 0, Mid = horizon - MH, Floor = horizon }
	local atlas = tonumber(art.Atlas) or 0
	if atlas > 0 then
		-- (a painted stage: the whole picture is its sky; the middle layer is only for effects)
		for i, part in ipairs(art.Painted and { { "Sky", art.Sky }, { "Floor", art.Floor } } or { { "Sky", art.Sky }, { "Mid", art.Mid }, { "Floor", art.Floor } }) do
			local r, y = part[2], offset[part[1]]
			local img = Kit.make("ImageLabel", { Name = "Atlas" .. part[1], BackgroundTransparency = 1, Image = "rbxassetid://" .. atlas, ImageRectOffset = Vector2.new(r[1], r[2]), ImageRectSize = Vector2.new(r[3], r[4]), ZIndex = (parent.ZIndex or 1) + i,
				Position = UDim2.fromScale(-x0 / (x1 - x0), (y - top) / (bottom - top)), Size = UDim2.fromScale(r[3] / (x1 - x0), r[4] / (bottom - top)) }, box)
			pcall(function()
				img.ResampleMode = Enum.ResamplerMode.Pixelated
			end)
		end
		return box
	end
	for _, r in ipairs(Scenery.Rects(map, detail or 3)) do
		local y = r.Y + offset[r.Layer]
		local yA, yB = math.max(y, top), math.min(y + r.H, bottom)
		local xA, xB = math.max(r.X, x0), math.min(r.X + r.W, x1)
		if yB > yA and xB > xA then
			Kit.make("Frame", { Name = "Px", BorderSizePixel = 0, BackgroundColor3 = rgb(r.Color), BackgroundTransparency = r.T, ZIndex = (parent.ZIndex or 1) + r.Z + (r.Layer == "Mid" and 3 or (r.Layer == "Floor" and 6 or 0)),
				Position = UDim2.fromScale((xA - x0) / (x1 - x0), (yA - top) / (bottom - top)), Size = UDim2.fromScale((xB - xA) / (x1 - x0) + 0.002, (yB - yA) / (bottom - top) + 0.002) }, box)
		end
	end
	return box
end

MapSelect.Thumb = preview -- (parent, map, name, detail) -> the picture; the PLAY screen's snippets stand on it

function MapSelect.Build(router, stage, net)
	local self = { Cursor = 1, Intent = "cpuvs", Tiles = {}, Entries = {}, Locked = false }
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.86) })
	Kit.header(box, { Title = "CHOOSE A STAGE", Icon = "Map", X = 0.03, Y = 0.03, Height = 0.06, Width = 0.5, NoRule = true, Aspect = (0.9 * 16) / (0.86 * 9) })
	Kit.make("Frame", { Name = "Rule", BorderSizePixel = 0, BackgroundColor3 = C.Red, Position = UDim2.fromScale(0.03, 0.11), Size = UDim2.fromScale(0.94, 0.006) }, box)
	local grid = Kit.make("Frame", { Name = "Grid", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.14), Size = UDim2.fromScale(0.5, 0.72) }, box)
	local side = Kit.make("Frame", { Name = "Preview", BackgroundTransparency = 1, Position = UDim2.fromScale(0.56, 0.14), Size = UDim2.fromScale(0.41, 0.72) }, box)
	local bigHolder = Kit.make("Frame", { Name = "Big", BackgroundColor3 = C.Ink, Size = UDim2.fromScale(1, 0.56) }, side)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, bigHolder)
	local nameL = Kit.text(side, { Name = "MapName", Text = "", TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.6), Size = UDim2.fromScale(1, 0.09) })
	local tagL = Kit.text(side, { Name = "Tagline", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.71), Size = UDim2.fromScale(1, 0.06) })
	local noteL = Kit.text(side, { Name = "ArtNote", Text = "", TextColor3 = C.Gold, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.12) })
	local hint = Kit.text(box, { Name = "Hint", Text = "ENTER  CONFIRM     BKSP  BACK", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.9), Size = UDim2.fromScale(0.4, 0.045) })
	local homeL = Kit.text(side, { Name = "Home", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.06) })
	-- (computer) RANDOM: the stage goes dark behind a big question mark; the two fighters on the floor
	local dark = Kit.make("Frame", { Name = "Mystery", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), Visible = false, ZIndex = 0 }, stage)
	local spot = Kit.make("Frame", { Name = "Mark", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, dark)
	local mark = PixelWord.New(spot, 1)
	mark:Set("?", C.Gold)
	local show = Kit.make("Frame", { Name = "Show", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0 }, stage)
	self.Pair = MenuFight.new(show, { Plain = true, Still = true, Map = function()
		return MenuFight.OnStage(show, 0, 250)
	end })
	self.Dark, self.Show = dark, show
	Kit.cap(tagL, 40)
	Kit.cap(noteL, 18)
	Kit.cap(hint, 20)
	local confirm = Kit.make("TextButton", { Name = "Btn_CONFIRM", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Gold, Position = UDim2.fromScale(0.74, 0.885), Size = UDim2.fromScale(0.23, 0.08) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, confirm)
	Kit.text(confirm, { Name = "Label", Text = "FIGHT!", TextColor3 = C.Ink, Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	local back = Kit.make("TextButton", { Name = "Btn_BACK", Text = "", AutoButtonColor = true, BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.52, 0.885), Size = UDim2.fromScale(0.2, 0.08) }, box)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, back)
	Kit.text(back, { Name = "Label", Text = "BACK", Position = UDim2.fromScale(0.08, 0.22), Size = UDim2.fromScale(0.84, 0.56) })
	self.Hint = hint
	local big

	local function entries(intent)
		local list = {}
		for _, m in ipairs(Maps.List({ Training = intent == "trainvs" })) do
			if m.Training then
				table.insert(list, 1, { Id = m.Id, Map = m })
			else
				table.insert(list, { Id = m.Id, Map = m })
			end
		end
		table.insert(list, { Id = "Random" })
		return list
	end

	local function rebuild()
		for _, t in ipairs(self.Tiles) do
			t.Button:Destroy()
		end
		self.Tiles = {}
		local rows = math.ceil(#self.Entries / COLS)
		local cw, ch = 1 / COLS, 1 / math.max(rows, 3)
		for i, e in ipairs(self.Entries) do
			local col, row = (i - 1) % COLS, (i - 1) // COLS
			local b = Kit.make("TextButton", { Name = "Map_" .. e.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Ink, Position = UDim2.fromScale(col * cw + 0.01, row * ch + 0.01), Size = UDim2.fromScale(cw - 0.02, ch - 0.02) }, grid)
			local edge = Kit.make("UIStroke", { Name = "Edge", Color = C.Ink, Thickness = 3 }, b)
			local pic = Kit.make("Frame", { Name = "Pic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.72) }, b)
			if e.Map then
				preview(pic, e.Map, "Mini")
			else
				Kit.make("Frame", { Name = "Mini", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 1) }, pic)
				Kit.text(pic, { Name = "Mark", Text = "?", TextColor3 = C.Gold, Position = UDim2.fromScale(0.35, 0.15), Size = UDim2.fromScale(0.3, 0.7) })
			end
			Kit.cap(Kit.text(b, { Name = "Label", Text = e.Map and e.Map.Name or "RANDOM", Position = UDim2.fromScale(0.04, 0.76), Size = UDim2.fromScale(0.92, 0.2) }), 15)
			b.MouseEnter:Connect(function()
				if not self.Locked and self.Cursor ~= i then
					self:SetCursor(i)
				end
			end)
			b.Activated:Connect(function()
				if self.Locked then
					return
				end
				if self.Cursor ~= i then
					self:SetCursor(i)
				end
				self:Confirm()
			end)
			self.Tiles[i] = { Button = b, Edge = edge }
		end
	end

	function self:SetCursor(i, quiet)
		self.Cursor = math.clamp(i, 1, #self.Entries)
		for j, t in ipairs(self.Tiles) do
			t.Edge.Color = j == self.Cursor and C.Gold or C.Ink
			t.Edge.Thickness = 3
		end
		if big then
			big:Destroy()
		end
		local e = self.Entries[self.Cursor]
		if e.Map then
			big = preview(bigHolder, e.Map, "Stage", 2)
			nameL.Text = e.Map.Name
			tagL.Text = string.upper(e.Map.Tagline or "")
			local home = e.Map.Home or {}
			homeL.Text = #home > 0 and "HOME OF " .. table.concat(home, ", ") or ""
			local art = (tonumber(Maps.Layout(e.Map).Atlas) or 0) > 0
			noteL.Text = art and "" or "ART IN PROGRESS: STAND-IN SCENERY UNTIL THIS STAGE'S PAINTED ART IS UPLOADED."
		else
			big = Kit.make("Frame", { Name = "Stage", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 1) }, bigHolder)
			Kit.text(big, { Name = "Mark", Text = "?", TextColor3 = C.Gold, Position = UDim2.fromScale(0.4, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
			nameL.Text = "RANDOM"
			tagL.Text = "ANY OF THE FIGHT STAGES"
			homeL.Text = ""
			noteL.Text = ""
		end
		self.MovedAt = quiet and 0 or os.clock()
		if not quiet then
			UISound.Play("Hover")
		end
	end

	function self:Move(dx, dy)
		local n = #self.Entries
		local i = self.Cursor + dx + dy * (Kit.Compact() and COLS or 0) -- (a computer has them in one row)
		if i < 1 or i > n then
			i = dy ~= 0 and self.Cursor or ((i - 1) % n + 1)
		end
		self:SetCursor(i)
	end

	function self:Confirm()
		local e = self.Entries[self.Cursor]
		if not e or self.Locked then
			return
		end
		self.Locked = true
		UISound.Play("Select")
		router.LastMap = e.Id
		if self.Intent == "trainvs" then
			net:FireServer("Train", router.Chosen, router.Opponent, router.CpuLevel, e.Id)
		else
			net:FireServer("VsCpu", router.Chosen, router.CpuLevel, router.Opponent, e.Id, router.Rules == "Knockout" and "Knockout" or nil)
		end
	end

	function self:Back()
		UISound.Play("Back")
		if self.Was and self.Was ~= ArenaView.MapId() then
			ArenaView.Build(self.Was) -- (the menus' own stage again)
		end
		router.Go("Select", self.Intent)
	end

	function self:OnShow(intent)
		hint.Visible = not Kit.TouchOnly() -- (keys, so only where there are keys)
		self.Intent = intent == "trainvs" and "trainvs" or "cpuvs"
		self.Locked = false
		self.Was = ArenaView.MapId()
		if not self.Loaded and not Kit.Compact() then -- (every stage's picture, before the cursor gets there)
			self.Loaded = true
			task.spawn(function()
				local list = {}
				for _, m in ipairs(Maps.List({ Training = true })) do
					table.insert(list, "rbxassetid://" .. tostring(Maps.Layout(m).Atlas or 0))
				end
				pcall(function()
					game:GetService("ContentProvider"):PreloadAsync(list)
				end)
			end)
		end
		self.Pair:Start(router.Chosen, router.Opponent)
		self.Entries = entries(self.Intent)
		rebuild()
		local start = 1
		for i, e in ipairs(self.Entries) do
			if e.Id == router.LastMap then
				start = i
			end
		end
		self:SetCursor(start, true)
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
		end
	end

	-- the stage under the cursor, for real, behind the page (a computer only)
	local function live(now)
		local desk = not Kit.Compact()
		stage.Parent.BackgroundTransparency = desk and 1 or 0.35
		-- (on a squarer screen the floor lies behind the row of stages: nobody stands there then)
		show.Visible = desk and MenuFight.OnStage(show, 0, 250).Floor <= 288 * Kit.Theme.U
		local e = self.Entries[self.Cursor]
		dark.Visible = desk and e ~= nil and e.Map == nil
		if not desk or not e then
			return
		end
		if dark.Visible then
			local u = Kit.Theme.U
			spot.Size = UDim2.fromOffset(90 * u, 120 * u)
			mark:Fit()
		elseif e.Id ~= ArenaView.MapId() and os.clock() - (self.MovedAt or 0) >= SETTLE and not self.Locked then
			ArenaView.Build(e.Id)
		end
		self.Pair:Step(now)
	end

	function self:Step(now)
		live(now)
		local t = self.Tiles[self.Cursor]
		if t and not self.Locked then
			t.Edge.Thickness = (math.floor(now * 4) % 2 == 0) and 4 or 6 -- the cursor pulses in two hard steps
		end
	end

	confirm.Activated:Connect(function()
		self:Confirm()
	end)
	back.Activated:Connect(function()
		if not self.Locked then
			self:Back()
		end
	end)
	return self
end

return MapSelect
