--[[
	CUTSCENE  (ModuleScript: StarterPlayerScripts.UI.Cutscene)
	Short 8-bit transitions drawn on the overlay layer. Blocks fill the screen in a stepped
	checker wipe, a title card is held, then the blocks clear in the other direction.
	  Cutscene.Travel(title, subtitle, color)       world travel (title card with the world name)
	  Cutscene.Versus(leftNames, rightNames, n)     match start: VS card, then a 3-2-1 count
	  Cutscene.Boss(name, title, color)             raid intro: WARNING stripes + boss name
	  Cutscene.Result(win, draw, line)              match end: VICTORY / DEFEAT / DRAW
	Only one plays at a time; a new one replaces the old. All of it is client-side decoration.
]]
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Audio = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("Audio"))

local C, T = Theme.C, Theme.T
local new = Kit.new
local Cutscene = {}
local layer, current
local COLS, ROWS = 16, 9
local STEP = 0.018 -- seconds between diagonals: 8-bit stepping, not smooth tweens

function Cutscene.Init(overlayGui)
	layer = overlayGui
end

local function blocks(root, color)
	local list = {}
	for x = 0, COLS - 1 do
		for y = 0, ROWS - 1 do
			local b = new("Frame", { Position = UDim2.fromScale(x / COLS, y / ROWS), Size = UDim2.new(1 / COLS, 1, 1 / ROWS, 1), BackgroundColor3 = (x + y) % 2 == 0 and color or Theme.Darker(color, 0.25), BorderSizePixel = 0, Visible = false, ZIndex = 150, Parent = root })
			list[#list + 1] = { b = b, d = x + y }
		end
	end
	return list
end

-- wipe in (show = true) or out, one diagonal per step
local function wipe(list, show, reverse)
	local maxD = COLS + ROWS - 2
	for step = 0, maxD do
		local d = reverse and (maxD - step) or step
		for _, e in ipairs(list) do
			if e.d == d then
				e.b.Visible = show
			end
		end
		task.wait(STEP)
	end
end

local function play(color, hold, build, sound)
	if not layer then
		return
	end
	if current then
		current:Destroy()
	end
	local root = new("Frame", { Name = "Cutscene", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 150, Parent = layer })
	current = root
	task.spawn(function()
		local list = blocks(root, color)
		Audio.Play(sound or "Whoosh", 0.6)
		wipe(list, true, false)
		if root.Parent then
			local card = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 152, Parent = root })
			build(card)
			task.wait(hold)
			card:Destroy()
			wipe(list, false, true)
		end
		if current == root then
			current = nil
		end
		root:Destroy()
	end)
	return root
end

local function title(parent, text, y, size, color)
	return Kit.Label({ Text = string.upper(text), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(1600, size + 20), TextSize = size, TextColor3 = color or C.Text, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 153, Parent = parent })
end

-- gold ribbon bar like the menu ribbons, with the text on it
local function ribbon(parent, text, y, color)
	local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromOffset(900, 96), BackgroundColor3 = color, ZIndex = 152, Parent = parent })
	Kit.Stroke(bar, C.Line, 6)
	new("Frame", { Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = Theme.Lighter(color, 0.35), BorderSizePixel = 0, ZIndex = 152, Parent = bar })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = Theme.Darker(color, 0.3), BorderSizePixel = 0, ZIndex = 152, Parent = bar })
	Kit.Label({ Text = string.upper(text), Size = UDim2.fromScale(1, 1), TextSize = T.H1 + 10, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 153, Parent = bar })
	return bar
end

-- stepped blink: text appears in hard on/off steps instead of fading
local function blink(inst, times)
	task.spawn(function()
		for _ = 1, times do
			inst.Visible = false
			task.wait(0.08)
			inst.Visible = true
			task.wait(0.08)
		end
	end)
end

function Cutscene.Travel(name, subtitle, color)
	return play(Theme.Darker(color or C.Purple, 0.55), 1.1, function(card)
		ribbon(card, name, 0.45, color or C.Purple)
		if subtitle then
			blink(title(card, subtitle, 0.58, T.H3, C.Gold), 3)
		end
	end, "Travel")
end

function Cutscene.Versus(left, right, count)
	return play(Color3.fromRGB(20, 12, 40), 0.9 + (count or 0), function(card)
		local l = title(card, table.concat(left, " + "), 0.32, T.H1, C.Cyan)
		local r = title(card, table.concat(right, " + "), 0.68, T.H1, C.Red)
		local vs = title(card, "VS", 0.5, 120, C.Gold)
		blink(vs, 4)
		l.Position = UDim2.fromScale(0.3, 0.32)
		r.Position = UDim2.fromScale(0.7, 0.68)
		if count and count > 0 then
			task.spawn(function()
				task.wait(0.9)
				for i = count, 1, -1 do
					vs.Text = tostring(i)
					Audio.Play("Click", 0.8)
					task.wait(1)
				end
				vs.Text = "FIGHT!"
				Audio.Play("Hit", 0.8)
			end)
		end
	end, "Whoosh")
end

function Cutscene.Boss(name, sub, color)
	color = color or C.Red
	return play(Color3.fromRGB(30, 6, 14), 1.8, function(card)
		for i = 0, 1 do -- hazard stripes top and bottom
			local s = new("Frame", { Position = UDim2.fromScale(0, i == 0 and 0.18 or 0.76), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.Red, BorderSizePixel = 0, ZIndex = 152, Parent = card })
			for k = 0, 23 do
				new("Frame", { Position = UDim2.fromScale(k / 24, 0), Size = UDim2.new(1 / 48, 0, 1, 0), BackgroundColor3 = C.Gold, BorderSizePixel = 0, ZIndex = 152, Parent = s })
			end
		end
		blink(title(card, "! WARNING !", 0.32, T.H1 + 8, C.Red), 5)
		title(card, name, 0.5, 84, color)
		title(card, sub or "", 0.62, T.H3, C.Gold)
	end, "Boss")
end

function Cutscene.Result(win, draw, line)
	local color = draw and C.Sub or (win and C.Gold or C.Red)
	return play(Theme.Darker(color, 0.6), 1.8, function(card)
		ribbon(card, draw and "Draw" or (win and "Victory!" or "Defeat"), 0.45, color)
		if line then
			title(card, line, 0.58, T.H3, C.Text)
		end
	end, win and "Reward" or "Whoosh")
end

return Cutscene
