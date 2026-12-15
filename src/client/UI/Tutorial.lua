--[[
	TUTORIAL  (ModuleScript: StarterPlayerScripts.UI.Tutorial)
	1. Menu tour (Content.MenuTour): dims the screen, outlines one element, a gold arrow points at it and a
	   "TIP n / N" box explains it. NEXT / SKIP TIPS. Runs once after your first race roll.
	2. Battle basics (Content.WorldTutorial): a checklist in the world (move, jump, attack, heavy, dash,
	   block, charge, ability). The world client reports each action; finishing it pays a one-time reward.
	Tutorial.Replay() runs both again from Settings (the reward is only paid once).
]]
local RS = game:GetService("ReplicatedStorage")
local Content = require(RS:WaitForChild("Content"))
local Config = require(RS:WaitForChild("Config"))

local Tutorial = {}
local ctx, Kit, Theme, Icons, C, T
local layer
local tourFrame
local checklist, rows = nil, {}
local done = {}
local active = false -- world checklist running
local sentDone = false

----------------------------------------------------------------
-- MENU TOUR
----------------------------------------------------------------
local function uiScale()
	local s = layer:FindFirstChildOfClass("UIScale")
	return s and s.Scale or 1
end

local function closeTour()
	if tourFrame then
		tourFrame:Destroy()
		tourFrame = nil
	end
end

function Tutorial.RunTour(onDone)
	closeTour()
	local steps = Content.MenuTour
	local i = 1
	local finish
	local function show()
		closeTour()
		local step = steps[i]
		local s = uiScale()
		tourFrame = Kit.new("Frame", { Name = "Tour", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 140, Parent = layer })
		local target = step.Target and ctx.App.Element(step.Target)
		local box = UDim2.fromScale(0.5, 0.5)
		if target and target.Parent then
			-- four dark panels around the target = spotlight
			local p, z = target.AbsolutePosition / s, target.AbsoluteSize / s
			local pad = 8
			local x0, y0, x1, y1 = p.X - pad, p.Y - pad, p.X + z.X + pad, p.Y + z.Y + pad
			local function shade(pos, size)
				Kit.new("Frame", { Name = "Shade", Position = pos, Size = size, BackgroundColor3 = C.Void, BackgroundTransparency = 0.35, ZIndex = 140, Parent = tourFrame })
			end
			shade(UDim2.new(), UDim2.new(1, 0, 0, y0))
			shade(UDim2.fromOffset(0, y1), UDim2.new(1, 0, 1, -y1))
			shade(UDim2.fromOffset(0, y0), UDim2.fromOffset(x0, y1 - y0))
			shade(UDim2.fromOffset(x1, y0), UDim2.new(1, -x1, 0, y1 - y0))
			local ring = Kit.new("Frame", { Name = "Highlight", Position = UDim2.fromOffset(x0, y0), Size = UDim2.fromOffset(x1 - x0, y1 - y0), BackgroundTransparency = 1, ZIndex = 141, Parent = tourFrame })
			Kit.Stroke(ring, C.Gold, 5)
			-- tip box below (or above if no room) + arrow pointing at the target
			local below = y1 + 300 < (ctx.App.Gui and ctx.App.Gui.AbsoluteSize.Y / s or 1080)
			local bx = math.clamp(x0, 20, 1920 - 760)
			local by = below and (y1 + 70) or (y0 - 300)
			box = UDim2.fromOffset(bx, by)
			local arrow = Icons.Draw(tourFrame, "Arrow", { Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x0 + x1) / 2, below and (y1 + 36) or (y0 - 36)), Size = UDim2.fromOffset(56, 56), Rotation = below and -90 or 90, ZIndex = 142 })
			task.spawn(function() -- bob the arrow
				local t0 = os.clock()
				while arrow.Parent do
					local o = math.sin((os.clock() - t0) * 6) * 6
					arrow.Position = UDim2.fromOffset((x0 + x1) / 2, (below and (y1 + 36) or (y0 - 36)) + (below and o or -o))
					task.wait(0.03)
				end
			end)
		else
			Kit.new("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Void, BackgroundTransparency = 0.35, ZIndex = 140, Parent = tourFrame })
			box = UDim2.new(0.5, -370, 0.5, -130)
		end
		local panel, body = Kit.Panel({ Parent = tourFrame, Name = "TipBox", Position = box, Size = UDim2.fromOffset(740, 260), ZIndex = 143 })
		Kit.Lift(panel, 143)
		Kit.Label({ Text = "TIP " .. i .. " / " .. #steps, Position = UDim2.fromOffset(18, 10), Size = UDim2.fromOffset(300, 26), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 144, Parent = body })
		Kit.Label({ Name = "TipTitle", Text = string.upper(step.Title), Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -36, 0, 40), TextSize = T.H2, TextColor3 = C.Gold, TextStrokeTransparency = 0, ZIndex = 144, Parent = body })
		Kit.Label({ Text = string.upper(step.Body), Position = UDim2.fromOffset(18, 80), Size = UDim2.new(1, -36, 0, 90), TextSize = T.Body, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 144, Parent = body })
		local skip = Kit.new("TextButton", { Name = "Btn_SkipTips", Text = "SKIP TIPS", Font = Theme.F.Pixel, TextSize = T.Small, TextColor3 = C.Sub, BackgroundTransparency = 1, Position = UDim2.new(0, 18, 1, -56), Size = UDim2.fromOffset(160, 40), ZIndex = 144, Parent = body })
		skip.Activated:Connect(function()
			ctx.Audio.Play("Click", 0.4)
			finish()
		end)
		Kit.Button({ Parent = body, Name = "Btn_TipNext", Text = i == #steps and "Let's go!" or "Next", Style = "Green", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -16), Size = UDim2.fromOffset(260, 66), ZIndex = 144, OnClick = function()
			i += 1
			if i > #steps then
				finish()
			else
				show()
			end
		end })
	end
	finish = function()
		closeTour()
		if onDone then
			onDone()
		end
	end
	show()
end

function Tutorial.TourOpen()
	return tourFrame ~= nil
end

----------------------------------------------------------------
-- BATTLE BASICS CHECKLIST (in the world)
----------------------------------------------------------------
local function hintsOn()
	local d = ctx.Store.Data
	return not (d and d.Settings and d.Settings.ControlHints == false)
end

local function drawChecklist()
	if not checklist then
		return
	end
	local all = true
	for _, step in ipairs(Content.WorldTutorial) do
		local r = rows[step.Id]
		local ok = done[step.Id] == true
		all = all and ok
		r.check.Visible = ok
		r.box.BackgroundColor3 = ok and C.Green or C.Inset
		r.label.TextColor3 = ok and C.Sub or C.Text
	end
	checklist.Visible = active and hintsOn() and not ctx.App.IsOpen()
	return all
end

local function buildChecklist()
	if checklist then
		return
	end
	local panel, body = Kit.Panel({ Parent = layer, Name = "BattleBasics", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 150), Size = UDim2.fromOffset(470, 70 + #Content.WorldTutorial * 42), ZIndex = 30, Visible = false })
	checklist = panel
	Kit.Label({ Text = "BATTLE BASICS", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 36), TextSize = T.H3, TextColor3 = C.Gold, ZIndex = 31, Parent = body })
	local list = Kit.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 1, -56), ZIndex = 31, Parent = body })
	Kit.List(list, 6)
	for i, step in ipairs(Content.WorldTutorial) do
		local row = Kit.new("Frame", { Name = "Step_" .. step.Id, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = i, ZIndex = 31, Parent = list })
		local box = Kit.new("Frame", { Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.Inset, ZIndex = 31, Parent = row })
		Kit.Stroke(box, C.Line, 2)
		local check = Icons.Draw(box, "Check", { Size = UDim2.fromScale(1, 1), ZIndex = 32, Visible = false })
		local label = Kit.Label({ Text = string.upper(step.Text), Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -38, 1, 0), TextSize = T.Tiny, ZIndex = 31, Parent = row })
		rows[step.Id] = { box = box, check = check, label = label }
	end
	Kit.Lift(panel, 30)
	for _, r in pairs(rows) do
		r.check.ZIndex = 32
		for _, d in ipairs(r.check:GetChildren()) do
			d.ZIndex = 32
		end
	end
end

function Tutorial.StartBasics()
	local d = ctx.Store.Data
	if not d or not d.Created then
		return
	end
	buildChecklist()
	active = true
	sentDone = false
	drawChecklist()
end

-- the world client calls this for every action the player performs
function Tutorial.Report(id)
	if not active or done[id] then
		return
	end
	local valid = false
	for _, s in ipairs(Content.WorldTutorial) do
		if s.Id == id then
			valid = true
		end
	end
	if not valid then
		return
	end
	done[id] = true
	ctx.Audio.Play("Quest", 0.4)
	if drawChecklist() and not sentDone then
		sentDone = true
		active = false
		task.delay(0.6, function()
			if checklist then
				checklist.Visible = false
			end
			local dd = ctx.Store.Data
			if dd and dd.Tutorial and dd.Tutorial.Rewarded then
				ctx.Overlays.Reward("You're ready!", { { Icon = "Check", Text = "Done", Color = C.Green } }, "You know the basics. Go make your name in the multiverse!", "Start playing")
			else
				ctx.Store.Send("TutorialDone")
			end
		end)
	end
end

function Tutorial.IsActive()
	return active
end

function Tutorial.Replay()
	done = {}
	ctx.App.Go("Home")
	task.defer(function()
		Tutorial.RunTour(function()
			Tutorial.StartBasics()
		end)
	end)
end

function Tutorial.Init(context, overlayGui)
	ctx = context
	Kit, Theme, Icons = ctx.Kit, ctx.Theme, ctx.Icons
	C, T = Theme.C, Theme.T
	layer = overlayGui
	ctx.App.OnOpenChanged(function()
		drawChecklist()
	end)
	ctx.Store.OnData(function(d)
		if checklist then
			drawChecklist()
		end
		-- new players who skipped or haven't finished the basics get the checklist in the world
		if d.Created and d.Tutorial and not d.Tutorial.Rewarded and not active and not sentDone and d.SeenIntro then
			Tutorial.StartBasics()
		end
	end)
	ctx.Store.On("TutorialReward", function(r)
		local rowsOut = {}
		if r.Gold then
			table.insert(rowsOut, { Icon = "Gold", Text = "+" .. r.Gold, Color = C.Gold })
		end
		if r.Gems then
			table.insert(rowsOut, { Icon = "Gem", Text = "+" .. r.Gems, Color = C.Cyan })
		end
		if r.RaceSpins then
			table.insert(rowsOut, { Icon = "Dice", Text = "+" .. r.RaceSpins, Color = C.Purple })
		end
		ctx.Overlays.Reward("You're ready!", rowsOut, "Bonus rewards for learning the basics. Spend your race roll in RACES. Have fun!", "Start playing")
	end)
end

return Tutorial
