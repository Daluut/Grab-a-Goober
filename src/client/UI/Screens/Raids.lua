--[[
	SCREEN: RAIDS
	Boss illustration, lore, phases, difficulty (Hard needs a Normal clear, Extreme a Hard clear),
	rewards, Enter (solo, or the whole party if you lead one) and Find a group (raid matchmaking).
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local raid = Content.Raids[1]
local diffIndex = 1
local rewardsBox, diffTabs, enterBtn, noteL, bossView, matchBtn
local queued, qWait, qNeed -- current raid queue (difficulty name) from the server
local data

local function drawRewards()
	Kit.Clear(rewardsBox)
	local diff = raid.Difficulties[diffIndex]
	for i, r in ipairs(diff.Rewards) do
		local row = Kit.Well({ Size = UDim2.new(1, 0, 0, 52), LayoutOrder = i, ZIndex = 4, Parent = rewardsBox })
		Icons.Draw(row, i == 1 and "Star" or "Gift", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(32, 32), ZIndex = 5 })
		Kit.Label({ Text = string.upper(r), Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -60, 1, 0), TextSize = T.Small, TextColor3 = diff.Available and C.Text or C.Dim, ZIndex = 5, Parent = row })
	end
end

local function refreshEnter()
	local d = data
	local diff = raid.Difficulties[diffIndex]
	local w = Config.WorldById(raid.World)
	local need = w and w.Level or raid.Level
	local clears = d.RaidClears or {}
	local locked = not diff.Available or d.Level < need or (diff.Requires and (clears[diff.Requires] or 0) < 1)
	matchBtn:SetDisabled(locked and not queued, "Locked")
	if queued then
		matchBtn:SetText("Searching " .. string.upper(queued) .. " " .. (qWait or 1) .. "/" .. (qNeed or raid.PartySize) .. "  -  Cancel")
		matchBtn:SetStyle("Gold")
	else
		matchBtn:SetText("Find a group")
		matchBtn:SetStyle("Dark")
	end
	if not diff.Available then
		enterBtn:SetDisabled(true, "Locked")
		noteL.Text = string.upper(diff.Note or "")
	elseif d.Level < need then
		enterBtn:SetDisabled(true, "Needs LV " .. need)
		noteL.Text = "REACH LEVEL " .. need .. " TO ENTER THE FRACTURE"
	elseif diff.Requires and (clears[diff.Requires] or 0) < 1 then
		enterBtn:SetDisabled(true, "Clear " .. diff.Requires)
		noteL.Text = "CLEAR " .. string.upper(diff.Requires) .. " FIRST TO UNLOCK " .. string.upper(diff.Name)
	else
		local party = d.Party
		local leader = party and party.Leader == game:GetService("Players").LocalPlayer.UserId
		enterBtn:SetDisabled(false)
		enterBtn:SetText(leader and ("Enter with party (" .. #party.Members .. ")") or "Enter raid")
		noteL.Text = party and not leader and "YOUR PARTY LEADER STARTS THE RAID" or ("CLEARS ON " .. string.upper(diff.Name) .. ": " .. (clears[diff.Name] or 0))
	end
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local new = Kit.new
	-- boss illustration
	local _, art = Kit.Panel({ Parent = frame, Name = "BossArt", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -640, 1, -44), Frame = raid.Accent, ZIndex = 3, Clip = true })
	art.BackgroundColor3 = Color3.fromRGB(40, 10, 30)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 30, 50)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(50, 10, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 8, 26)) }), Parent = art })
	new("Frame", { Name = "Moon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.36), Size = UDim2.fromOffset(300, 300), BackgroundColor3 = Color3.fromRGB(230, 60, 60), BackgroundTransparency = 0.15, ZIndex = 3, Parent = art })
	for i = 1, 9 do -- ruined pillars
		local h = 80 + (i * 37) % 160
		new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / 9, 0, 1, -40), Size = UDim2.new(1 / 14, 0, 0, h), BackgroundColor3 = Color3.fromRGB(26, 10, 30), ZIndex = 3, Parent = art })
	end
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Color3.fromRGB(18, 6, 20), ZIndex = 3, Parent = art })
	local boss = Config.Enemies[raid.Boss]
	bossView = ctx.CharacterView.new(art, { Name = "Boss", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.62, 0, 1, -30), Size = UDim2.fromOffset(470, 610), Mirror = true, ZIndex = 4, Pedestal = false, ParticleCount = 30 })
	local bl = table.clone(boss.Look)
	bl.Aura = 3
	bossView:Set(bl, nil, 0)
	Kit.Label({ Text = string.upper(raid.BossTitle), Position = UDim2.fromOffset(30, 24), Size = UDim2.fromOffset(800, 60), TextSize = T.H1, TextColor3 = C.Red, TextStrokeTransparency = 0, ZIndex = 5, Parent = art })
	Kit.Label({ Text = string.upper(raid.Name) .. "  -  RAID BOSS  -  LV " .. boss.Level .. "  -  " .. raid.PartySize .. " PLAYERS", Position = UDim2.fromOffset(30, 84), Size = UDim2.fromOffset(900, 30), TextSize = T.Small, TextColor3 = C.Gold, ZIndex = 5, Parent = art })
	Kit.Label({ Text = string.upper(raid.Desc), Position = UDim2.fromOffset(30, 122), Size = UDim2.fromOffset(560, 90), TextSize = T.Small, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5, Parent = art })
	local phases = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 230), Size = UDim2.fromOffset(520, 300), ZIndex = 5, Parent = art })
	Kit.List(phases, 8)
	for i, p in ipairs(raid.Phases or {}) do
		local w = Kit.Well({ Size = UDim2.new(1, 0, 0, 80), LayoutOrder = i, ZIndex = 5, Parent = phases, BackgroundColor3 = Color3.fromRGB(30, 12, 34) })
		Kit.Label({ Text = string.upper(p), Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 1, -12), TextSize = T.Tiny, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6, Parent = w })
	end
	-- right side: difficulty, rewards, enter
	local _, side = Kit.Section({ Parent = frame, Name = "RaidPanel", Title = "Raid", Icon = "Skull", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), Size = UDim2.new(0, 590, 1, -44), ZIndex = 3 })
	Kit.Label({ Text = "DIFFICULTY", Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(300, 28), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 4, Parent = side })
	local names = {}
	for _, dd in ipairs(raid.Difficulties) do
		table.insert(names, dd.Name)
	end
	diffTabs = Kit.Tabs({ Parent = side, Items = names, Position = UDim2.fromOffset(18, 44), Size = UDim2.fromOffset(176, 56), SelectedStyle = "Red", TextSize = T.Small, OnSelect = function(_, i)
		diffIndex = i
		drawRewards()
		refreshEnter()
	end })
	Kit.Label({ Text = "REWARDS", Position = UDim2.fromOffset(18, 118), Size = UDim2.fromOffset(300, 28), TextSize = T.Small, TextColor3 = C.Sub, ZIndex = 4, Parent = side })
	rewardsBox = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 150), Size = UDim2.new(1, -36, 0, 260), ZIndex = 4, Parent = side })
	Kit.List(rewardsBox, 6)
	noteL = Kit.Label({ Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -186), Size = UDim2.new(1, -36, 0, 60), TextSize = T.Tiny, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = side })
	enterBtn = Kit.Button({ Parent = side, Name = "Btn_EnterRaid", Text = "Enter raid", Icon = "Skull", Style = "Red", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104), Size = UDim2.new(1, -36, 0, 76), TextSize = T.H3, ZIndex = 4, OnClick = function()
		local party = data.Party
		if party and party.Leader ~= game:GetService("Players").LocalPlayer.UserId then
			ctx.Kit.Toast("Your party leader starts the raid", C.Gold)
			return
		end
		ctx.Store.Send("RaidEnter", raid.Difficulties[diffIndex].Name)
		ctx.App.Close()
	end })
	matchBtn = Kit.Button({ Parent = side, Name = "Btn_Matchmake", Text = "Find a group", Style = "Dark", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -36, 0, 70), ZIndex = 4, OnClick = function()
		if queued then
			ctx.Store.Send("RaidQueueLeave")
		else
			ctx.Store.Send("RaidQueue", raid.Difficulties[diffIndex].Name)
		end
	end })
	ctx.Store.On("RaidQueue", function(name, waiting, need)
		queued, qWait, qNeed = name, waiting, need
		if data then
			refreshEnter()
		end
	end)
	drawRewards()
end

function Screen.Refresh(d)
	data = d
	if enterBtn then
		refreshEnter()
	end
end

return Screen
