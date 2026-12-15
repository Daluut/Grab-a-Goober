--[[
	SCREEN: STORY  (locked teaser)
	Story mode is the last development phase (Phase 9). This screen says so plainly and shows what's coming;
	nothing here pretends to be playable.
]]
local RS = game:GetService("ReplicatedStorage")
local Content = require(RS:WaitForChild("Content"))

local Screen = {}

function Screen.Build(ctx, frame)
	local Kit, Theme, Icons = ctx.Kit, ctx.Theme, ctx.Icons
	local C, T = Theme.C, Theme.T
	local new = Kit.new
	local _, body = Kit.Panel({ Parent = frame, Name = "StoryPanel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1400, 760), Clip = true, ZIndex = 3 })
	body.BackgroundColor3 = Color3.fromRGB(18, 12, 40)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 30, 110), Color3.fromRGB(8, 10, 24)), Parent = body })
	-- a cracked sky: the Fracture
	for i = 1, 7 do
		new("Frame", { Name = "Crack", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5 + (i - 4) * 0.035, 0, 0.12 + i * 0.045, 0), Size = UDim2.fromOffset(10 + (i % 3) * 6, 70), Rotation = (i % 2 == 0) and 24 or -24, BackgroundColor3 = C.Cyan, BackgroundTransparency = 0.2, ZIndex = 3, Parent = body })
	end
	Kit.Particles(body, { Count = 30, Color = { C.Cyan, C.Purple }, ZIndex = 3, Speed = 0.7 })
	Icons.Draw(body, "Lock", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 380), Size = UDim2.fromOffset(72, 72), ZIndex = 4 })
	Kit.Label({ Text = string.upper(Content.Story.Title), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 470), Size = UDim2.fromOffset(1200, 60), TextSize = T.H1, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 4, Parent = body })
	Kit.Label({ Text = string.upper(Content.Story.Teaser), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 540), Size = UDim2.fromOffset(1100, 80), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4, Parent = body })
	Kit.Label({ Name = "StoryStatus", Text = "NOT AVAILABLE YET - " .. string.upper(Content.Story.Status), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(1200, 40), TextSize = T.Small, TextColor3 = C.Red, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = body })
	Kit.Button({ Parent = body, Name = "Btn_Story", Text = "Locked", Style = "Dark", Disabled = true, DisabledText = "Coming in phase 9", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(460, 70), ZIndex = 4 })
end

return Screen
