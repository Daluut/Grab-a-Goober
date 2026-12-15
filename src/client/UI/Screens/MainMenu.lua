--[[
	SCREEN: MAIN MENU  (full screen, no nav bar)
	Animated logo, a showcase fighter on a pedestal, PLAY / CREATE FIGHTER and a controls reference.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))

local Screen = {}
local ctx, Kit, Theme, C, T
local playBtn, view, status

local function demoLook()
	local look = {}
	for _, f in ipairs(Config.AppearanceFields) do
		look[f[1]] = math.random(1, #Config.FieldList(f[3]))
	end
	return look
end

function Screen.Build(c, frame)
	ctx, Kit, Theme = c, c.Kit, c.Theme
	C, T = Theme.C, Theme.T
	local new = Kit.new
	-- logo block
	local logo = new("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.new(0.06, 0, 0.14, 0), Size = UDim2.fromOffset(980, 260), ZIndex = 6, Parent = frame })
	local title = Kit.Label({ Name = "Title", Text = string.upper(Config.GameName), Size = UDim2.new(1, 0, 0, 130), TextSize = 112, TextColor3 = C.Text, TextStrokeTransparency = 0, TextWrapped = false, ZIndex = 7, Parent = logo })
	local grad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.Cyan), ColorSequenceKeypoint.new(0.5, C.Text), ColorSequenceKeypoint.new(1, C.Purple) }), Parent = title })
	Kit.Label({ Text = string.upper(Config.Tagline or ""), Position = UDim2.fromOffset(6, 132), Size = UDim2.new(1, 0, 0, 40), TextSize = T.H3, TextColor3 = C.Gold, ZIndex = 7, Parent = logo })
	new("Frame", { Name = "Underline", Position = UDim2.fromOffset(6, 182), Size = UDim2.fromOffset(520, 6), BackgroundColor3 = C.Cyan, ZIndex = 7, Parent = logo })
	new("Frame", { Name = "Underline2", Position = UDim2.fromOffset(530, 182), Size = UDim2.fromOffset(60, 6), BackgroundColor3 = C.Purple, ZIndex = 7, Parent = logo })
	task.spawn(function()
		local t = 0
		while frame.Parent do
			t += task.wait(0.05)
			if frame.Visible then
				grad.Offset = Vector2.new(math.sin(t * 0.8) * 0.5, 0)
			end
		end
	end)
	-- buttons
	local col = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.new(0.06, 0, 0.5, 0), Size = UDim2.fromOffset(460, 330), ZIndex = 6, Parent = frame })
	Kit.List(col, 18)
	playBtn = Kit.Button({ Parent = col, Name = "Btn_Play", Text = "Loading...", Style = "Gold", Icon = "Play", Size = UDim2.fromOffset(460, 92), TextSize = T.H2, LayoutOrder = 1, Disabled = true, DisabledText = "Loading...", ZIndex = 7, OnClick = function()
		ctx.Flow.Play()
	end })
	Kit.Button({ Parent = col, Name = "Btn_Controls", Text = "How to play", Style = "Blue", Icon = "Book", Size = UDim2.fromOffset(460, 70), LayoutOrder = 2, ZIndex = 7, OnClick = function()
		ctx.Flow.ShowControls()
	end })
	status = Kit.Label({ Name = "Status", Text = "", Size = UDim2.new(1, 0, 0, 60), TextSize = T.Small, TextColor3 = C.Sub, LayoutOrder = 3, ZIndex = 7, Parent = col })
	Kit.Label({ Text = "V" .. tostring(Config.Version) .. "  -  PHASE 1: VISUAL FOUNDATION", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -14), Size = UDim2.fromOffset(700, 30), TextSize = T.Tiny, TextColor3 = C.Dim, ZIndex = 7, Parent = frame })
	-- showcase fighter
	view = ctx.CharacterView.new(frame, { Name = "Showcase", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.72, 0, 0.92, 0), Size = UDim2.fromOffset(520, 680), ZIndex = 6, ParticleCount = 22 })
	view:Set(demoLook(), Config.RaceOrder[math.random(1, #Config.RaceOrder)], 0)
	-- the showcase changes outfit every few seconds until we know who the player is
	task.spawn(function()
		while frame.Parent do
			task.wait(4)
			local d = ctx.Store.Data
			if frame.Visible and not (d and d.Created) then
				view:Set(demoLook(), Config.RaceOrder[math.random(1, #Config.RaceOrder)], 0)
				view:Play("cast", 0.5)
			end
		end
	end)
end

function Screen.Refresh(d)
	if not playBtn then
		return
	end
	if d.Created then
		playBtn:SetText("Continue")
		playBtn:SetDisabled(false)
		view:Set(d.Look, d.Race, 0)
		status.Text = "WELCOME BACK, " .. string.upper(d.Name) .. "  -  LEVEL " .. d.Level .. " " .. string.upper((Config.Races[d.Race] or {}).Name or "")
	else
		playBtn:SetText("Create fighter")
		playBtn:SetDisabled(false)
		status.Text = "A NEW FIGHTER STEPS INTO THE RIFT..."
	end
end

return Screen
