--[[
	PIXEL WORD  (StarterPlayerScripts.Duels.PixelWord)   big words drawn in blocks: VS, ROUND, FIGHT!, K.O.
	Roblox stops a label at size 100, so a word that should fill half the screen stayed small. Here every letter is its
	8 x 8 pattern in real blocks, a whole number of screen pixels each: a light top, the colour, a darker foot, an Ink
	outline and a hard shadow. A word is made when its text changes; a new size only moves the blocks.

	PixelWord.New(parent, z) -> w      parent = the box the word fills, as big as fits, in the middle
	w:Set(text, color)                 capitals, digits, space, . and !
	w:Fit()                            call when the box may have changed size
	w:Fade(0..1)                       w.Cell = screen pixels in one block
	PixelWord.Blocks(text) -> list, W, H      { X, Y, W, H, Tone } (Tone 0 ink, 1 light, 2 colour, 3 dark); pure
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local PixelWord = {}
PixelWord.__index = PixelWord
local INK, WHITE = DuelConfig.Ui.Ink, Color3.new(1, 1, 1)
-- seven rows a letter, two hex digits a row (the pixel font's own shapes)
local GLYPH = {
	["A"] = "386CC6C6FEC6C6", ["B"] = "FCC6C6FCC6C6FC", ["C"] = "3C66C0C0C0663C", ["D"] = "F8CCC6C6C6CCF8", ["E"] = "FEC0C0FCC0C0FE", ["F"] = "FEC0C0FCC0C0C0",
	["G"] = "3E60C0CEC6663E", ["H"] = "C6C6C6FEC6C6C6", ["I"] = "7E18181818187E", ["J"] = "0606060606C67C", ["K"] = "C6CCD8F0F8DCCE", ["L"] = "6060606060607E",
	["M"] = "C6EEFED6D6C6C6", ["N"] = "C6E6F6DECEC6C6", ["O"] = "7CC6C6C6C6C67C", ["P"] = "FCC6C6C6FCC0C0", ["Q"] = "7CC6C6C6DECC7A", ["R"] = "FCC6C6CEF8DCCE",
	["S"] = "7CC6C07C06C67C", ["T"] = "7E181818181818", ["U"] = "C6C6C6C6C6C67C", ["V"] = "C6C6C6EE7C3810", ["W"] = "D6D6D6D6FEEE44", ["X"] = "C6C66C386CC6C6",
	["Y"] = "6666663C181818", ["Z"] = "FE0E1C3870E0FE", ["0"] = "384CC6C6C66438", ["1"] = "1838181818187E", ["2"] = "7CC60E3C78E0FE", ["3"] = "7E0C183C06C67C",
	["4"] = "1C3C6CCCFE0C0C", ["5"] = "FCC0FC0606C67C", ["6"] = "3C60C0FCC6C67C", ["7"] = "FEC60C18303030", ["8"] = "78C4E4789E867C", ["9"] = "7CC6C67E060C78",
	["."] = "00000000003030", ["!"] = "38383830300030", ["?"] = "7CFEC60C380038",
}
local TONE = { 1, 1, 2, 2, 2, 3, 3 } -- row by row, from the top
local GAP = 4 -- a space

local known = {}
function PixelWord.Blocks(text)
	if known[text] then
		return known[text].List, known[text].W, known[text].H
	end
	local on, x = {}, 1
	for ch in string.gmatch(text, ".") do
		local g = GLYPH[ch]
		if g then
			for r = 1, 7 do
				local bits = tonumber(string.sub(g, r * 2 - 1, r * 2), 16)
				for c = 0, 7 do
					if bit32.band(bits, bit32.rshift(128, c)) ~= 0 then
						on[(r) * 1000 + x + c] = TONE[r]
					end
				end
			end
		end
		x += g and 8 or GAP
	end
	local W, H = x, 10 -- (the last letter's own empty column holds the outline)
	local list = {}
	-- runs along each row; the same run in the row below makes it one taller block
	local function layer(tone)
		local open = {}
		for y = 0, H - 1 do
			local new, start, was = {}, 0, nil
			for cx = 0, W do
				local s = cx < W and tone(cx, y) or nil
				if s ~= was then
					if was then
						local key = start .. ":" .. cx .. ":" .. was
						local b = open[key]
						if b then
							b.H += 1
						else
							b = { X = start, Y = y, W = cx - start, H = 1, Tone = was }
							table.insert(list, b)
						end
						new[key] = b
					end
					start, was = cx, s
				end
			end
			open = new
		end
	end
	layer(function(cx, y)
		for dy = -1, 2 do -- (one more below: the shadow)
			for dx = -1, 1 do
				if on[(y - dy) * 1000 + cx - dx] then
					return 0
				end
			end
		end
		return nil
	end)
	layer(function(cx, y)
		return on[y * 1000 + cx]
	end)
	known[text] = { List = list, W = W, H = H }
	return list, W, H
end

function PixelWord.New(parent, z)
	local box = Instance.new("Frame")
	box.Name = "Word"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.ZIndex = z or 1
	box:SetAttribute("Pix", true)
	box.Parent = parent
	return setmetatable({ Parent = parent, Box = box, Pool = {}, Z = z or 1, Text = "", Cell = 0, See = 0 }, PixelWord)
end

function PixelWord:Set(text, color)
	if text == self.Text and color == self.Color then
		return
	end
	self.Text, self.Color = text, color
	self.List, self.W, self.H = PixelWord.Blocks(text)
	local tones = { [0] = INK, color:Lerp(WHITE, 0.42), color, color:Lerp(INK, 0.3) }
	for i, b in ipairs(self.List) do
		local p = self.Pool[i]
		if not p then
			p = Instance.new("Frame")
			p.Name = "Block"
			p.BorderSizePixel = 0
			p.Parent = self.Box
			self.Pool[i] = p
		end
		p.ZIndex = self.Z + (b.Tone > 0 and 1 or 0)
		p.BackgroundColor3 = tones[b.Tone]
		p.BackgroundTransparency = self.See
		p.Visible = true
	end
	for i = #self.List + 1, #self.Pool do
		self.Pool[i].Visible = false
	end
	self.Cell = 0
	self:Fit()
end

function PixelWord:Fit()
	local a = self.Parent.AbsoluteSize
	if not self.List or self.W < 1 or a.X <= 0 or a.Y <= 0 then
		return
	end
	local cell = math.max(1, math.floor(math.min(a.X / self.W, a.Y / self.H) + 0.02))
	if cell == self.Cell then
		return
	end
	self.Cell = cell
	self.Box.Size = UDim2.fromOffset(self.W * cell, self.H * cell)
	for i, b in ipairs(self.List) do
		local p = self.Pool[i]
		p.Position = UDim2.fromOffset(b.X * cell, b.Y * cell)
		p.Size = UDim2.fromOffset(b.W * cell, b.H * cell)
	end
end

function PixelWord:Fade(see)
	see = math.floor(see * 5 + 0.5) / 5 -- (in steps, like everything drawn in pixels)
	if see ~= self.See then
		self.See = see
		for _, p in ipairs(self.Pool) do
			p.BackgroundTransparency = see
		end
	end
end

return PixelWord
