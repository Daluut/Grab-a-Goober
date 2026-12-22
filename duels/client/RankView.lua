--[[
	RANK VIEW  (StarterPlayerScripts.Duels.RankView)   how a rank looks: its emblem, and the promotion screen
	  RankView.Emblem(parent, tier, props) -> frame    tier 1..9 (RankConfig.Tiers); 0 = nothing to show yet
	  RankView.Set(frame, tier)                        change it (does nothing when it is the same)
	  RankView.Decode(attribute) -> tier, division     the player attributes RankOne / RankTwo
	  RankView.Text(ladder) -> "GOLD II  40 / 100"     ladder = Net "Profile" Rank.One / Rank.Two
	  RankView.Build(gui, router)   RankView.Show(change)   RankView.Season(t)   RankView.OnKey(k)   RankView.Step(now)
	Show: a promotion, a drop, or the end of the placements, over the results (Net "Rank"). PRESS to close it.
	The emblems are drawn from RankArt; once RankConfig.EmblemSheet has an id, the uploaded sheet is used instead.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Rank = require(RS.Duels:WaitForChild("RankConfig"))
local RankArt = require(script.Parent:WaitForChild("RankArt"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local RankView = { Open = false, Queue = {} }
local C = Kit.C
local ui = {}

function RankView.Decode(v)
	v = tonumber(v) or 0
	return v // 10, v % 10
end

function RankView.Set(box, tier)
	local def = Rank.Tiers[tier or 0]
	if box:GetAttribute("Tier") == (def and tier or 0) then
		return
	end
	box:SetAttribute("Tier", def and tier or 0)
	for _, c in ipairs(box:GetChildren()) do
		if c.Name == "Px" then
			c:Destroy()
		end
	end
	if not def then
		return
	end
	if (Rank.EmblemSheet or 0) > 0 then
		local n = RankArt.Size
		Kit.make("ImageLabel", { Name = "Px", BackgroundTransparency = 1, Image = "rbxassetid://" .. Rank.EmblemSheet, ResampleMode = Enum.ResamplerMode.Pixelated, ImageRectSize = Vector2.new(n, n), ImageRectOffset = Vector2.new((tier - 1) * n, 0), Size = UDim2.fromScale(1, 1), ZIndex = box.ZIndex }, box)
		return
	end
	local n = RankArt.Size
	for _, r in ipairs(RankArt[def.Id]) do
		local c = r[5]
		Kit.make("Frame", { Name = "Px", ZIndex = box.ZIndex, BackgroundColor3 = Color3.fromRGB(c // 65536, c // 256 % 256, c % 256), Position = UDim2.fromScale(r[1] / n, r[2] / n), Size = UDim2.fromScale(r[3] / n + 0.003, r[4] / n + 0.003) }, box)
	end
end

function RankView.Emblem(parent, tier, props)
	local box = Kit.make("Frame", { Name = "Emblem", BackgroundTransparency = 1 }, parent)
	for k, v in pairs(props or {}) do
		box[k] = v
	end
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, box)
	RankView.Set(box, tier)
	return box
end

function RankView.Text(l)
	if type(l) ~= "table" then
		return "UNRANKED"
	end
	if (l.Placed or 0) > 0 then
		return "PLACEMENTS: " .. l.Placed .. " TO GO"
	end
	return Rank.Name(l.Tier, l.Div) .. "  " .. (l.Div == 0 and l.Rp .. " RP" or l.In .. (l.Rp < Rank.TopRp and " / " .. Rank.PerDivision or "") .. " RP")
end

local function itemName(id)
	local it = DuelConfig.ShopById[id]
	return it and it.Name or id
end

function RankView.Build(gui)
	ui.Veil = Kit.make("TextButton", { Name = "RankUp", Text = "", AutoButtonColor = false, Visible = false, BackgroundColor3 = C.Ink, BackgroundTransparency = 0.12, Size = UDim2.fromScale(1, 1), ZIndex = 54 }, gui)
	ui.Rays = {}
	ui.RayBox = Kit.make("Frame", { Name = "Rays", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.9, 0.9), ZIndex = 54 }, ui.Veil)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ui.RayBox)
	for i = 1, 8 do
		ui.Rays[i] = Kit.make("Frame", { Name = "Ray" .. i, BackgroundTransparency = 0.8, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.05, 1.1), Rotation = i * 22.5, ZIndex = 54 }, ui.RayBox)
	end
	ui.Head = Kit.text(ui.Veil, { Name = "Head", Text = "", ZIndex = 57, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.09), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.Emblem = RankView.Emblem(ui.Veil, 0, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.46, 0.46), ZIndex = 56 })
	ui.EmblemScale = Kit.make("UIScale", { Scale = 1 }, ui.Emblem)
	-- the pieces it breaks into: 24 square shards on a 6 x 4 grid, each with its own way out
	ui.Shards = {}
	local rng = Random.new(11)
	for i = 1, 24 do
		local gx, gy = ((i - 1) % 6 - 2.5) / 6, ((i - 1) // 6 - 1.5) / 4
		local s = 0.05 + rng:NextInteger(0, 2) * 0.0125
		ui.Shards[i] = { I = i, X = 0.5 + gx * 0.4, Y = 0.5 + gy * 0.4, Dx = gx * 1.1 + rng:NextNumber(-0.08, 0.08), Dy = gy * 1.1 + rng:NextNumber(-0.08, 0.08), F = Kit.make("Frame", { Name = "Shard" .. i, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(s, s), ZIndex = 56 }, ui.RayBox) }
	end
	ui.Name = Kit.text(ui.Veil, { Name = "Rank", Text = "", ZIndex = 57, Position = UDim2.fromScale(0.1, 0.68), Size = UDim2.fromScale(0.8, 0.085), TextStrokeTransparency = 0, TextStrokeColor3 = C.Ink })
	ui.Sub = Kit.text(ui.Veil, { Name = "Sub", Text = "", ZIndex = 57, Position = UDim2.fromScale(0.1, 0.785), Size = UDim2.fromScale(0.8, 0.045) })
	ui.Gift = Kit.text(ui.Veil, { Name = "Gift", Text = "", TextColor3 = C.Gold, ZIndex = 57, Position = UDim2.fromScale(0.05, 0.845), Size = UDim2.fromScale(0.9, 0.042) })
	ui.Hint = Kit.text(ui.Veil, { Name = "Hint", Text = "PRESS TO CONTINUE", TextColor3 = C.Dim, ZIndex = 57, Position = UDim2.fromScale(0.2, 0.93), Size = UDim2.fromScale(0.6, 0.042) })
	ui.Flash = Kit.make("Frame", { Name = "Flash", BackgroundColor3 = C.Paper, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 58 }, ui.Veil)
	ui.Veil.Activated:Connect(function()
		RankView.Close()
	end)
end

local function present(p)
	RankView.Open, RankView.Item, RankView.At = true, p, os.clock()
	RankView.Boom, RankView.Broke = false, false
	local old = Rank.Tiers[p.From or p.Tier]
	local t = Rank.Tiers[p.Tier]
	local color = t and t.Color or C.Paper
	ui.Head.Text, ui.Head.TextColor3 = p.Head, p.Down and C.Dim or C.Gold
	ui.Name.Text, ui.Name.TextColor3 = p.Name, color
	ui.Sub.Text, ui.Gift.Text = p.Sub or "", p.Gift or ""
	RankView.Set(ui.Emblem, p.From or p.Tier)
	for _, r in ipairs(ui.Rays) do
		r.BackgroundColor3 = color
	end
	ui.OldColor, ui.NewColor = old and old.Color or C.Paper, color
	ui.RayBox.Visible = not p.Down
	ui.Veil.Visible = true
end

local function push(p)
	if RankView.Open then
		table.insert(RankView.Queue, p)
	else
		present(p)
	end
end

function RankView.Close()
	if not RankView.Open or os.clock() - RankView.At < 0.6 then
		return
	end
	local nextOne = table.remove(RankView.Queue, 1)
	if nextOne then
		present(nextOne)
	else
		RankView.Open = false
		ui.Veil.Visible = false
	end
end

-- Net "Rank": only a change of rank gets this screen; a few points up or down are a line on the results
function RankView.Show(c)
	if type(c) ~= "table" or not ui.Veil or not (c.Up or c.Down or c.Revealed) then
		return
	end
	local gift
	if c.First then
		gift = "FIRST TIME HERE: +" .. c.First.Coins .. " COINS"
		if c.First.Items and c.First.Items[1] then
			gift ..= "  AND  " .. itemName(c.First.Items[#c.First.Items])
		end
	end
	local from = Rank.Place(c.From or 0)
	push({
		Tier = c.Tier, From = c.Up and not c.Revealed and from or c.Tier, Down = c.Down,
		Head = c.Revealed and "YOUR RANK" or (c.Up and "PROMOTED!" or "YOU DROPPED A DIVISION"),
		Name = Rank.Name(c.Tier, c.Div), Sub = c.Down and "WIN TO CLIMB BACK" or (c.Up and "YOU CANNOT DROP FOR " .. Rank.ShieldGames .. " MATCHES" or "FROM HERE EVERY WIN COUNTS"), Gift = gift,
	})
end

function RankView.Season(t)
	if type(t) ~= "table" or not ui.Veil then
		return
	end
	local names = {}
	for _, id in ipairs(t.Items or {}) do
		table.insert(names, itemName(id))
	end
	if (t.Coins or 0) > 0 then
		table.insert(names, t.Coins .. " COINS")
	end
	push({ Tier = t.Tier, Head = "SEASON " .. tostring(t.Was) .. " IS OVER", Name = t.Tier > 0 and "BEST: " .. Rank.Name(t.Tier, 0) or "SEASON " .. tostring(t.Season) .. " BEGINS", Sub = "A NEW SEASON: PLAY " .. Rank.Placements .. " PLACEMENT MATCHES", Gift = table.concat(names, "  +  ") })
end

function RankView.OnKey(k)
	if not RankView.Open then
		return false
	end
	if k == Enum.KeyCode.Return or k == Enum.KeyCode.Space or k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonA or k == Enum.KeyCode.ButtonB then
		RankView.Close()
	end
	return true
end

-- 0 the old emblem shakes, 0.7 it bursts into the new one, then it settles; a drop just sinks in
-- UP: the old emblem shakes, cracks and flies apart (0.7 s), the pieces turn round and the new one is there in a burst
-- of light with its rays. DOWN: it sinks and dims, no show.
local BREAK, FORM = 0.45, 0.95
function RankView.Step(now)
	if not RankView.Open then
		return
	end
	local p, t = RankView.Item, now - RankView.At
	local still = Kit.ReduceMotion
	local quick = p.Down or still
	local form = quick and 0 or FORM
	if not quick and t >= BREAK and not RankView.Broke then
		RankView.Broke = true
		UISound.Play("GuardBreak")
	end
	if t >= form and not RankView.Boom then
		RankView.Boom = true
		RankView.Set(ui.Emblem, p.Tier)
		UISound.Play(p.Down and "Back" or "RankUp")
	end
	local after = t - form
	local flying = not quick and t >= BREAK and after < 0
	ui.Emblem.Visible = not flying
	for _, s in ipairs(ui.Shards) do
		s.F.Visible = flying
		if flying then
			-- out for the first half (still the old colour), back in for the second (already the new one)
			local k = (t - BREAK) / (FORM - BREAK)
			local d = k < 0.5 and 1 - (1 - k * 2) ^ 3 or 1 - ((k - 0.5) * 2) ^ 3
			s.F.Position = UDim2.fromScale(math.floor((s.X + s.Dx * d) * 64 + 0.5) / 64, math.floor((s.Y + s.Dy * d) * 64 + 0.5) / 64)
			s.F.BackgroundColor3 = (s.I % 4 == 0) and C.Paper or (k < 0.5 and ui.OldColor or ui.NewColor)
		end
	end
	local jump = p.Down and 1 - 0.06 * math.clamp(after / 0.4, 0, 1) or 1 + 0.5 * math.max(0, 1 - after / 0.25) ^ 2
	ui.EmblemScale.Scale = after < 0 and 0.85 + 0.05 * math.sin(t * 60) or (still and 1 or jump)
	ui.Emblem.Position = UDim2.fromScale(0.5 + (after < 0 and math.sin(t * 47) * 0.004 or 0), 0.42 + (p.Down and not still and 0.02 * math.clamp(after / 0.4, 0, 1) or 0))
	local flash = (after >= 0 and after < 0.35) and after / 0.35 or (flying and t - BREAK < 0.1) and 0.3 + (t - BREAK) * 7 or 1
	ui.Flash.BackgroundTransparency = quick and 1 or Kit.flash(math.min(flash, 1))
	for i, r in ipairs(ui.Rays) do
		r.Rotation = i * 22.5 + (still and 0 or math.floor(t * 14 / 3) * 3)
		r.BackgroundTransparency = after < 0 and 1 or 0.84
	end
	local show = after > 0.25
	ui.Name.Visible = after >= 0
	ui.Name.Size = UDim2.fromScale(0.8, 0.085 * ((still or p.Down) and 1 or 1 + 0.8 * math.max(0, 1 - after / 0.16)))
	ui.Sub.Visible, ui.Gift.Visible = show, show
	ui.Hint.Visible = after > 0.7
end

return RankView
