--[[
	OVERLAYS  (ModuleScript: StarterPlayerScripts.UI.Overlays)
	Big moments drawn above everything (menus and the world):
	  Overlays.RaceReveal(raceId, onDone)   Bloodline Rift: race cards light up in turn, slow down,
	                                        land on the result with rarity light + particles, then a reveal card
	  Overlays.LevelUp(level, pts, news, nextText)
	  Overlays.Reward(title, rows, body, buttonText, onClose)   "You're ready!"-style reward popup
	  Overlays.CastBanner(title, subtitle, color, look, race)   full-width stripe when a big move is used
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("Config"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Icons = require(script.Parent:WaitForChild("Icons"))
local CharacterView = require(script.Parent:WaitForChild("CharacterView"))
local Audio = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("Audio"))

local C, T = Theme.C, Theme.T
local new = Kit.new
local Overlays = {}
local layer
local ctx

function Overlays.Init(overlayGui, context)
	layer = overlayGui
	ctx = context
end

local function rarityOf(raceId)
	local r = Config.Races[raceId]
	return r and r.Rarity or "Common"
end

----------------------------------------------------------------
-- RACE REVEAL
----------------------------------------------------------------
Overlays.Revealing = false
function Overlays.RaceReveal(raceId, onDone)
	local race = Config.Races[raceId]
	if not race then
		if onDone then
			onDone()
		end
		return
	end
	Overlays.Revealing = true
	Kit.HideTooltip()
	local rarity = race.Rarity
	local rc = Theme.RarityColor(rarity)
	local order = Config.RaceOrder
	local dim = new("TextButton", { Name = "RaceReveal", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Void, BackgroundTransparency = 0.15, ZIndex = 120, Parent = layer })
	local glow = new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Purple, BackgroundTransparency = 0.85, ZIndex = 120, Parent = dim })
	local pf = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 121, Parent = dim })
	local stopP = Kit.Particles(pf, { Count = 40, Color = { C.Cyan, C.Purple }, ZIndex = 121, Speed = 2 })
	local title = Kit.Label({ Text = "THE BLOODLINE RIFT OPENS...", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.1, 0), Size = UDim2.fromOffset(1400, 70), TextSize = T.H1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Cyan, TextStrokeTransparency = 0, ZIndex = 125, Parent = dim })
	-- the card row
	local row = new("Frame", { Name = "Cards", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(#order * 210, 300), BackgroundTransparency = 1, ZIndex = 122, Parent = dim })
	local cards = {}
	for i, id in ipairs(order) do
		local r = Config.Races[id]
		local col = Theme.RarityColor(r.Rarity)
		local panel, body = Kit.Panel({ Parent = row, Name = "Card_" .. id, Size = UDim2.fromOffset(190, 280), Position = UDim2.fromOffset((i - 1) * 210, 10), Frame = Theme.Darker(col, 0.55), Color = C.Bg2, ZIndex = 122 })
		Icons.Draw(body, r.Symbol, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(96, 96), ZIndex = 123 })
		Kit.Label({ Text = string.upper(r.Name), Position = UDim2.fromOffset(6, 150), Size = UDim2.new(1, -12, 0, 50), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 123, Parent = body })
		Kit.Label({ Text = string.upper(r.Rarity), Position = UDim2.fromOffset(6, 205), Size = UDim2.new(1, -12, 0, 30), TextSize = T.Small, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 123, Parent = body })
		cards[i] = { panel = panel, color = col }
	end
	local target = table.find(order, raceId) or 1
	-- spin: the light travels along the cards, slowing down, and stops on the result
	local steps = #order * 3 + target - 1
	local function light(i)
		for j, c in ipairs(cards) do
			local on = j == i
			c.panel.BackgroundColor3 = on and c.color or Theme.Darker(c.color, 0.55)
			c.panel.Position = UDim2.fromOffset((j - 1) * 210, on and 0 or 10)
		end
	end
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		stopP()
		dim:Destroy()
		Overlays.Revealing = false
		if onDone then
			onDone()
		end
	end
	task.spawn(function()
		for s = 0, steps do
			if not dim.Parent then
				return
			end
			light((s % #order) + 1)
			Audio.Play("RaceRoll", 0.35, 1 + s / steps * 0.5)
			local p = s / steps
			task.wait(0.05 + p * p * 0.28)
		end
		-- landed
		glow.BackgroundColor3 = rc
		Kit.Tween(glow, 0.5, { BackgroundTransparency = 0.6 })
		title.Text = string.upper(rarity) .. "!"
		title.TextColor3 = rc
		Audio.Play("RaceReveal", 0.7)
		local big = Config.Rarities[rarity] and Config.Rarities[rarity].Order or 1
		if big >= 4 then -- Epic or better: an extra beat of light
			local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.2, ZIndex = 130, Parent = dim })
			Kit.Tween(flash, 0.8, { BackgroundTransparency = 1 })
			Kit.Particles(pf, { Count = 50, Color = { rc, Color3.new(1, 1, 1) }, ZIndex = 131, Speed = 4, Size = 9 })
			task.wait(1)
		else
			task.wait(0.6)
		end
		if not dim.Parent then
			return
		end
		row.Visible = false
		-- reveal card
		local panel, body = Kit.Panel({ Parent = dim, Name = "RevealCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(1100, 620), Frame = rc, ZIndex = 124 })
		Kit.Lift(panel, 124)
		local look = (ctx and ctx.Store.Data and ctx.Store.Data.Look) or Config.DefaultAppearance
		CharacterView.new(body, { Look = look, Race = raceId, Size = UDim2.fromOffset(330, 430), Position = UDim2.fromOffset(40, 60), ZIndex = 125 }):Set(look, raceId, 0)
		Icons.Draw(body, race.Symbol, { Position = UDim2.fromOffset(410, 50), Size = UDim2.fromOffset(84, 84), ZIndex = 125 })
		Kit.Label({ Text = string.upper(race.Name), Position = UDim2.fromOffset(510, 46), Size = UDim2.fromOffset(560, 56), TextSize = T.H1, TextColor3 = rc, TextStrokeTransparency = 0, ZIndex = 125, Parent = body })
		Kit.Label({ Text = string.upper(rarity) .. " BLOODLINE", Position = UDim2.fromOffset(510, 100), Size = UDim2.fromOffset(560, 30), TextSize = T.Body, TextColor3 = C.Sub, ZIndex = 125, Parent = body })
		Kit.Label({ Text = race.Desc, Position = UDim2.fromOffset(410, 150), Size = UDim2.fromOffset(650, 110), TextSize = T.Body, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 125, Parent = body })
		local pbox = Kit.Well({ Position = UDim2.fromOffset(410, 270), Size = UDim2.fromOffset(650, 120), ZIndex = 125, Parent = body })
		Kit.Label({ Text = "PASSIVE: " .. string.upper(race.Passive), Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 30), TextSize = T.Body, TextColor3 = C.Gold, ZIndex = 126, Parent = pbox })
		Kit.Label({ Text = race.PassiveDesc, Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -28, 0, 70), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 126, Parent = pbox })
		local forms = {}
		for _, tr in ipairs(Config.Transformations[raceId] or {}) do
			table.insert(forms, tr.Name .. " (LV " .. tr.Level .. ")")
		end
		Kit.Label({ Text = "TRANSFORMATIONS: " .. string.upper(table.concat(forms, "  /  ")), Position = UDim2.fromOffset(410, 400), Size = UDim2.fromOffset(650, 60), TextSize = T.Small, TextColor3 = C.Cyan, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 125, Parent = body })
		Kit.Button({ Parent = body, Name = "Btn_Continue", Text = "Continue", Style = "Green", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -26), Size = UDim2.fromOffset(300, 70), ZIndex = 126, OnClick = finish })
	end)
	return finish
end

----------------------------------------------------------------
-- LEVEL UP
----------------------------------------------------------------
function Overlays.LevelUp(level, pts, news, nextText)
	Audio.Play("LevelUp", 0.7)
	local rows = { { Icon = "Star", Text = "+" .. tostring(pts or 0) .. " STAT POINTS", Color = C.Gold } }
	for _, n in ipairs(type(news) == "table" and news or {}) do
		table.insert(rows, { Icon = "Bolt", Text = tostring(n), Color = C.Cyan })
	end
	local m = Kit.Modal({
		Title = "Level Up!", Width = 820, Height = 460 + math.max(0, #rows - 2) * 40, NoClose = false,
		Content = function(holder)
			local lv = Kit.Label({ Text = "LEVEL " .. tostring(level), Size = UDim2.new(1, 0, 0, 80), TextSize = T.Hero, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 103, Parent = holder })
			lv.TextSize = T.H1
			Kit.Tween(lv, 0.35, { TextSize = T.Hero }, Enum.EasingStyle.Back)
			for i, r in ipairs(rows) do
				local y = 90 + (i - 1) * 42
				Icons.Draw(holder, r.Icon, { Position = UDim2.new(0.5, -260, 0, y), Size = UDim2.fromOffset(32, 32), ZIndex = 103 })
				Kit.Label({ Text = string.upper(r.Text), Position = UDim2.new(0.5, -215, 0, y - 2), Size = UDim2.fromOffset(560, 36), TextSize = T.Body, TextColor3 = r.Color, ZIndex = 103, Parent = holder })
			end
			if nextText and nextText ~= "" then
				Kit.Label({ Text = string.upper(nextText), Position = UDim2.new(0, 0, 1, -34), Size = UDim2.new(1, 0, 0, 30), TextSize = T.Small, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 103, Parent = holder })
			end
		end,
		Buttons = {
			{ Text = "OK", Style = "Dark" },
			{ Text = "Spend points", Style = "Gold", OnClick = function()
				if ctx and ctx.App then
					ctx.App.Go("Character")
				end
			end },
		},
	})
	local stop = Kit.Particles(m.Instance, { Count = 30, Color = { C.Gold, Color3.new(1, 1, 1) }, ZIndex = 100, Speed = 3 })
	task.delay(4, stop)
	return m
end

----------------------------------------------------------------
-- REWARD POPUP
----------------------------------------------------------------
-- rows: { { Icon = "Gem", Text = "+10", Color = Color3 } }
function Overlays.Reward(title, rows, body, buttonText, onClose)
	Audio.Play("Reward", 0.6)
	return Kit.Modal({
		Title = title, Width = 860, Height = 440, NoClose = true,
		Content = function(holder)
			local line = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 20), ZIndex = 103, Parent = holder })
			local l = Kit.List(line, 34, true, Enum.HorizontalAlignment.Center)
			l.VerticalAlignment = Enum.VerticalAlignment.Center
			for i, r in ipairs(rows or {}) do
				local cell = new("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 64), LayoutOrder = i, ZIndex = 103, Parent = line })
				Kit.List(cell, 12, true).VerticalAlignment = Enum.VerticalAlignment.Center
				Icons.Draw(cell, r.Icon, { Size = UDim2.fromOffset(56, 56), LayoutOrder = 1, ZIndex = 103 })
				Kit.Label({ Text = string.upper(r.Text), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 64), TextWrapped = false, TextSize = T.H1, TextColor3 = r.Color or C.Cyan, TextStrokeTransparency = 0, LayoutOrder = 2, ZIndex = 103, Parent = cell })
			end
			if body then
				Kit.Label({ Text = string.upper(body), Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 90), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 103, Parent = holder })
			end
		end,
		Buttons = { { Text = buttonText or "Awesome!", Style = "Gold", Size = UDim2.fromOffset(420, 70), OnClick = onClose } },
	})
end

----------------------------------------------------------------
-- CAST BANNER: a stripe sweeps across the middle of the screen with the fighter's portrait
----------------------------------------------------------------
function Overlays.CastBanner(titleText, subtitle, color, look, race)
	color = color or C.Orange
	local band = new("Frame", { Name = "CastBanner", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(-1, 0, 0.4, 0), Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = color, ZIndex = 90, Parent = layer })
	new("Frame", { Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = Theme.Lighter(color, 0.45), ZIndex = 90, Parent = band })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = Theme.Lighter(color, 0.45), ZIndex = 90, Parent = band })
	Kit.Stroke(band, C.Line, 3)
	if look then
		local view = CharacterView.new(band, { Look = look, Race = race, Aura = true, Pedestal = false, Particles = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.03, 0, 1, 20), Size = UDim2.fromOffset(150, 190), ZIndex = 91 })
		view:Set(look, race, 0)
		view:Play("cast", 2)
	end
	Kit.Label({ Text = string.upper(titleText), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.92, 0, 0, 14), Size = UDim2.fromOffset(1300, 60), TextSize = T.H1 + 8, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, ZIndex = 92, Parent = band })
	if subtitle then
		Kit.Label({ Text = string.upper(subtitle), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.84, 0, 0, 74), Size = UDim2.fromOffset(1000, 32), TextSize = T.Body, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, ZIndex = 92, Parent = band })
	end
	Audio.Play("Whoosh", 0.6)
	Kit.Tween(band, 0.18, { Position = UDim2.new(0, 0, 0.4, 0) })
	task.delay(1.3, function()
		if band.Parent then
			Kit.Tween(band, 0.18, { Position = UDim2.new(1, 0, 0.4, 0) })
			task.delay(0.25, function()
				band:Destroy()
			end)
		end
	end)
	return band
end

return Overlays
