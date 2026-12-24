--[[
	MAP SELECT  (StarterPlayerScripts.Duels.MapSelect)   choose the stage for VS CPU or TRAINING
	Comes after both fighter picks. A grid of every fight stage plus RANDOM (TRAINING also offers the
	PRACTICE HALL, first). The big preview on the right shows the highlighted stage: its thumbnail once one is
	uploaded (Maps/<Id>.lua Preview.Thumb), until then its palette drawn as bands, with a note that its art is
	not finished. CONFIRM sends the choice to the server, which checks it against the Maps registry.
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

local MapSelect = {}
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
	Kit.cap(tagL, 20)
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
			local art = (tonumber(Maps.Layout(e.Map).Atlas) or 0) > 0
			noteL.Text = art and "" or "ART IN PROGRESS: STAND-IN SCENERY UNTIL THIS STAGE'S PAINTED ART IS UPLOADED."
		else
			big = Kit.make("Frame", { Name = "Stage", BackgroundColor3 = C.Plum, Size = UDim2.fromScale(1, 1) }, bigHolder)
			Kit.text(big, { Name = "Mark", Text = "?", TextColor3 = C.Gold, Position = UDim2.fromScale(0.4, 0.2), Size = UDim2.fromScale(0.2, 0.6) })
			nameL.Text = "RANDOM"
			tagL.Text = "ANY OF THE FIGHT STAGES"
			noteL.Text = ""
		end
		if not quiet then
			UISound.Play("Hover")
		end
	end

	function self:Move(dx, dy)
		local n = #self.Entries
		local i = self.Cursor + dx + dy * COLS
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
		router.Go("Select", self.Intent)
	end

	function self:OnShow(intent)
		self.Intent = intent == "trainvs" and "trainvs" or "cpuvs"
		self.Locked = false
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

	function self:Step(now)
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
