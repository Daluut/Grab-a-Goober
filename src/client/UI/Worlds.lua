--[[
	WORLD SELECT  (ModuleScript: StarterPlayerScripts.UI.Worlds)
	Worlds.Open(ctx, focusId) shows every world as a card: scenery, level gate, ENTER.
	Entering sends "Travel" (the server checks the level gate and quests) and closes the menu.
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))

local Worlds = {}

-- tiny pixel landscape in the world's colour (layered like the game's parallax)
local function scenery(Kit, parent, color, seed, z)
	local rng = Random.new(seed)
	local sky = Kit.new("Frame", { Name = "Scenery", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.72), ClipsDescendants = true, ZIndex = z, Parent = parent })
	Kit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(Color3.new(0, 0, 0), 0.4), color:Lerp(Color3.new(0, 0, 0), 0.85)), Parent = sky })
	Kit.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.75, 0.3), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6), ZIndex = z, Parent = sky })
	for layer = 1, 3 do
		local shade = color:Lerp(Color3.new(0, 0, 0), 0.75 - layer * 0.18)
		local x = 0
		while x < 1 do
			local w = rng:NextNumber(0.08, 0.2)
			local h = rng:NextNumber(0.15, 0.32) + layer * 0.08
			Kit.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(x, 0, 1, 0), Size = UDim2.new(w, 1, h, 0), BackgroundColor3 = shade, ZIndex = z, Parent = sky })
			x += w
		end
	end
	return sky
end

-- onPick(worldId) replaces the normal Enter (used for "travel together" with a party)
function Worlds.Open(ctx, focusId, onPick)
	local Kit, Theme, Icons = ctx.Kit, ctx.Theme, ctx.Icons
	local C, T = Theme.C, Theme.T
	local d = ctx.Store.Data
	local m
	m = Kit.Modal({
		Title = onPick and "Travel together" or "Select World", Width = 1500, Height = 860,
		Content = function(holder)
			local scroll = Kit.Scroll({ Parent = holder, Name = "WorldList", Grid = UDim2.fromOffset(330, 330), Padding = 18, ZIndex = 102 })
			for i, w in ipairs(Config.Worlds) do
				local info = Content.WorldInfo[w.Id] or { Tag = "", Desc = "", Color = C.Purple }
				local soon = w.Kind == "soon"
				local locked = d and d.Level < (w.Level or 1)
				local here = d and d.World == w.Id
				local panel, body = Kit.Panel({ Parent = scroll, Name = "World_" .. w.Id, LayoutOrder = i, Frame = here and C.Cyan or (soon and C.Dim or C.Frame), ZIndex = 102 })
				local art = Kit.new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1, ZIndex = 102, Parent = body })
				scenery(Kit, art, info.Color, i * 17, 102)
				Kit.Label({ Text = info.Tag, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 24), TextSize = T.Tiny, TextColor3 = info.Color, ZIndex = 103, Parent = art })
				if here then
					Kit.Label({ Text = "YOU ARE HERE", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(200, 24), TextSize = T.Tiny, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 103, Parent = art })
				end
				Kit.Label({ Text = string.upper(w.Name), Position = UDim2.fromOffset(12, 126), Size = UDim2.new(1, -24, 0, 34), TextSize = T.Body, TextColor3 = soon and C.Sub or C.Text, ZIndex = 102, Parent = body })
				Kit.Label({ Text = string.upper(info.Desc), Position = UDim2.fromOffset(12, 160), Size = UDim2.new(1, -24, 0, 70), TextSize = T.Tiny, TextColor3 = C.Sub, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 102, Parent = body })
				local label, style, disabled = "Enter", "Green", false
				if soon then
					label, style, disabled = "Coming soon", "Dark", true
				elseif locked then
					label, disabled = "Needs LV " .. w.Level, true
				elseif here then
					label, style = "Return", "Blue"
				end
				Kit.Button({ Parent = body, Name = "Btn_Enter_" .. w.Id, Text = label, Style = style, Disabled = disabled, DisabledText = label, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 56), TextSize = T.Body, ZIndex = 103, OnClick = function()
					m.Close()
					if onPick then
						onPick(w.Id)
					else
						Worlds.Enter(ctx, w.Id)
					end
				end })
				if w.Id == focusId then
					panel.BackgroundColor3 = C.Gold
				end
			end
		end,
	})
	return m
end

function Worlds.Enter(ctx, id)
	local d = ctx.Store.Data
	if d and d.World ~= id then
		ctx.Store.Send("Travel", id)
		local w = Config.WorldById(id)
		ctx.Kit.Toast("Travelling to " .. (w and w.Name or id) .. "...", ctx.Theme.C.Cyan, "Map")
	end
	ctx.App.Close()
end

return Worlds
