--[[
	SEASON SCREEN  (StarterPlayerScripts.Duels.SeasonScreen)   the season track
	Only reachable while a season runs (Duels.Cosmetics.SeasonActive: both dates set, now between them): the
	PROGRESS screen shows its SEASON button only then, so a half-made pass is never on screen.
	Shows: the season's name and the time left, your season level and XP, the FREE and PREMIUM rewards ten
	levels at a time (locked / CLAIM / CLAIMED), the season missions with their progress, and the premium track's
	state (UNLOCK with its live price from Roblox when the product is set up; "NOT ON SALE" while its id is 0).
	Everything comes from the server (the profile's Season); the only requests are Net "SeasonClaim" level,
	track and Roblox's own purchase window for the premium track.
	SeasonScreen.Build(router, stage, net) -> screen    SeasonScreen.Apply(profile)    SeasonScreen.Data
	SeasonScreen.Available() -> bool    SeasonScreen.Left(now) -> "12D 4H" | "3H 20M"
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local SeasonScreen = { Data = nil, Page = 1 }
local C = Kit.C
local COS = DuelConfig.Cosmetics
local S = COS.Season
local PER = 10
local ui = {}
local router, net
local premiumPrice

function SeasonScreen.Available(now)
	return COS.SeasonActive(now or os.time())
end

function SeasonScreen.Left(now)
	local s = math.max(0, (tonumber(S.EndsAt) or 0) - (now or os.time()))
	local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
	if d > 0 then
		return d .. "D " .. h .. "H"
	end
	return h .. "H " .. m .. "M"
end

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.cap(Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) }), 22)
	return b
end

local function rewardText(r)
	if not r then
		return ""
	end
	if r.Coins then
		return r.Coins .. " COINS"
	end
	local it = DuelConfig.ShopById[r.Item or ""]
	return it and it.Name or "?"
end

local function rewardKind(r)
	local it = r and r.Item and DuelConfig.ShopById[r.Item]
	return it and COS.Kinds[it.Kind] and COS.Kinds[it.Kind].Label or (r and r.Coins and "CLASH COINS" or "")
end

local function season()
	local d = SeasonScreen.Data
	local s = d and d.Season
	return s and s.Id == S.Id and s or nil
end

local function refresh()
	if not ui.Box then
		return
	end
	local s = season()
	local xp = s and s.Xp or 0
	local level = COS.SeasonLevel(xp, S)
	local into = level >= S.Levels and S.XpPerLevel or xp - level * S.XpPerLevel
	ui.Title.Text = S.Name
	ui.Left.Text = "ENDS IN " .. SeasonScreen.Left()
	ui.Level.Text = "SEASON LEVEL " .. level .. " / " .. S.Levels
	ui.Xp.Text = level >= S.Levels and "MAX" or (into .. " / " .. S.XpPerLevel .. " XP")
	ui.XpBar.Fill.Size = UDim2.fromScale(math.clamp(into / S.XpPerLevel, 0, 1), 1)
	-- the premium track
	local premium = s and s.Premium
	local pid = tonumber(S.PremiumProduct.Id) or 0
	ui.Premium.Visible = not premium and pid > 0
	ui.PremiumNote.Text = premium and "PREMIUM TRACK UNLOCKED" or (pid > 0 and "" or "PREMIUM TRACK: NOT ON SALE")
	ui.PremiumNote.TextColor3 = premium and C.Gold or C.Dim
	if pid > 0 and not premium then
		if premiumPrice == nil then
			premiumPrice = false
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(pid, Enum.InfoType.Product)
				end)
				premiumPrice = ok and type(info) == "table" and type(info.PriceInRobux) == "number" and info.PriceInRobux or nil
				refresh()
			end)
		end
		ui.Premium.Label.Text = premiumPrice and ("UNLOCK PREMIUM  R$ " .. premiumPrice) or "UNLOCK PREMIUM"
	end
	-- the track, ten levels a page
	local pages = math.ceil(S.Levels / PER)
	SeasonScreen.Page = math.clamp(SeasonScreen.Page, 1, pages)
	ui.Page.Text = SeasonScreen.Page .. " / " .. pages
	for i, col in ipairs(ui.Cols) do
		local lv = (SeasonScreen.Page - 1) * PER + i
		col.Num.Text = tostring(lv)
		col.Num.TextColor3 = lv <= level and C.Gold or C.Dim
		for _, track in ipairs({ "Free", "Premium" }) do
			local cell = col[track]
			local r = S[track][lv]
			local claimed = s and s[track == "Premium" and "Prem" or "Free"][tostring(lv)]
			local reached = lv <= level
			local open = reached and (track == "Free" or premium)
			cell.Reward.Text = rewardText(r)
			cell.Kind.Text = rewardKind(r)
			cell.Reward.TextTransparency = r and (reached and 0 or 0.35) or 1
			cell.Frame.BackgroundColor3 = not r and C.Ink or (claimed and C.Navy or (open and C.Plum or C.Coal))
			cell.Edge.Color = r and open and not claimed and C.Gold or C.Ink
			cell.Claim.Visible = r ~= nil and open and not claimed
			cell.Done.Visible = r ~= nil and claimed == true
			cell.Lock.Visible = r ~= nil and not open and not claimed
			cell.Entry = r and open and not claimed and { lv, track } or nil
		end
	end
	-- season missions
	for i, row in ipairs(ui.Missions) do
		local m = S.Missions[i]
		row.Visible = m ~= nil
		if m then
			local n = s and s.Stats[m.Stat]
			if type(n) == "table" then
				local c = 0
				for _ in pairs(n) do
					c += 1
				end
				n = c
			end
			n = math.min(tonumber(n) or 0, m.Goal)
			local done = s and s.Done[m.Id]
			row.Desc.Text = m.Text
			row.Count.Text = done and "DONE" or (n .. " / " .. m.Goal)
			row.Count.TextColor3 = done and C.Gold or C.Paper
			row.Reward.Text = "+" .. m.Xp .. " SEASON XP"
			row.Bar.Fill.Size = UDim2.fromScale(done and 1 or n / m.Goal, 1)
		end
	end
end
SeasonScreen.Refresh = refresh

function SeasonScreen.Apply(t)
	if type(t) == "table" then
		SeasonScreen.Data = t
		refresh()
	end
end

function SeasonScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.panel(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86) })
	ui.Box = box
	local head = Kit.header(box, { Title = S.Name, Icon = "Star", X = 0.03, Y = 0.03, Height = 0.06, Width = 0.6, NoRule = true, Aspect = (0.86 * 16) / (0.86 * 9) })
	ui.Title = head.Title
	ui.Left = Kit.text(box, { Name = "Left", Text = "", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.62, 0.04), Size = UDim2.fromScale(0.35, 0.04) })
	ui.Level = Kit.text(box, { Name = "Level", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.115), Size = UDim2.fromScale(0.3, 0.04) })
	local bar = Kit.make("Frame", { Name = "XpBar", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.33, 0.125), Size = UDim2.fromScale(0.3, 0.025) }, box)
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, bar)
	ui.XpBar = bar
	ui.Xp = Kit.text(box, { Name = "Xp", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.64, 0.12), Size = UDim2.fromScale(0.14, 0.035) })
	ui.PremiumNote = Kit.text(box, { Name = "PremiumNote", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.62, 0.17), Size = UDim2.fromScale(0.35, 0.03) })
	ui.Premium = button(box, "Btn_PREMIUM", "UNLOCK PREMIUM", { Position = UDim2.fromScale(0.75, 0.105), Size = UDim2.fromScale(0.22, 0.06), Visible = false }, Color3.fromRGB(150, 90, 236))
	ui.Premium.Activated:Connect(function()
		local pid = tonumber(S.PremiumProduct.Id) or 0
		if pid > 0 then
			UISound.Play("Select")
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, pid) -- Roblox's own confirm; the server grants
		end
	end)
	-- the track: level numbers, then FREE and PREMIUM rows
	Kit.text(box, { Name = "FreeHead", Text = "FREE", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.31), Size = UDim2.fromScale(0.08, 0.035) })
	Kit.text(box, { Name = "PremHead", Text = "PREMIUM", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.5), Size = UDim2.fromScale(0.08, 0.035) })
	ui.Cols = {}
	local x0, cw = 0.115, 0.083
	for i = 1, PER do
		local x = x0 + (i - 1) * cw
		local col = {}
		col.Num = Kit.text(box, { Name = "Lv" .. i, Text = "", Position = UDim2.fromScale(x, 0.215), Size = UDim2.fromScale(cw - 0.008, 0.035) })
		for t, track in ipairs({ "Free", "Premium" }) do
			local y = t == 1 and 0.26 or 0.45
			local cell = Kit.make("TextButton", { Name = track .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(cw - 0.008, 0.17) }, box)
			local edge = Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, cell)
			local rw = Kit.text(cell, { Name = "Reward", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.06, 0.08), Size = UDim2.fromScale(0.88, 0.4) })
			local kd = Kit.text(cell, { Name = "Kind", Text = "", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.88, 0.16) })
			local claim = button(cell, "Btn_CLAIM", "CLAIM", { Position = UDim2.fromScale(0.08, 0.7), Size = UDim2.fromScale(0.84, 0.24), Visible = false }, Color3.fromRGB(64, 186, 84))
			local done = Kit.text(cell, { Name = "Done", Text = "CLAIMED", TextColor3 = C.Gold, Visible = false, Position = UDim2.fromScale(0.06, 0.72), Size = UDim2.fromScale(0.88, 0.2) })
			local lock = Kit.icon(cell, "Lock", C.Dim, { Name = "Lock", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.3, 0.24), Visible = false })
			local c = { Frame = cell, Edge = edge, Reward = rw, Kind = kd, Claim = claim, Done = done, Lock = lock }
			local function go()
				local e = c.Entry
				if e then
					UISound.Play("Confirm")
					net:FireServer("SeasonClaim", e[1], e[2])
				end
			end
			claim.Activated:Connect(go)
			cell.Activated:Connect(go)
			col[track] = c
		end
		ui.Cols[i] = col
	end
	ui.Prev = button(box, "Btn_PREV", "<", { Position = UDim2.fromScale(0.75, 0.635), Size = UDim2.fromScale(0.05, 0.055) }, C.Navy)
	ui.Next = button(box, "Btn_NEXT", ">", { Position = UDim2.fromScale(0.91, 0.635), Size = UDim2.fromScale(0.05, 0.055) }, C.Navy)
	ui.Page = Kit.text(box, { Name = "Page", Text = "", Position = UDim2.fromScale(0.8, 0.645), Size = UDim2.fromScale(0.11, 0.035) })
	ui.Prev.Activated:Connect(function()
		SeasonScreen.Page -= 1
		UISound.Play("Move")
		refresh()
	end)
	ui.Next.Activated:Connect(function()
		SeasonScreen.Page += 1
		UISound.Play("Move")
		refresh()
	end)
	-- season missions: 2 columns of 3
	Kit.text(box, { Name = "MissionHead", Text = "SEASON MISSIONS", TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.03, 0.645), Size = UDim2.fromScale(0.3, 0.035) })
	ui.Missions = {}
	for i = 1, 6 do
		local col, rowN = (i - 1) % 2, math.floor((i - 1) / 2)
		local row = Kit.make("Frame", { Name = "Mission" .. i, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.03 + col * 0.47, 0.7 + rowN * 0.075), Size = UDim2.fromScale(0.45, 0.065) }, box)
		Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0.01, 1) }, row)
		Kit.cap(Kit.text(row, { Name = "Desc", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.08), Size = UDim2.fromScale(0.62, 0.48) }), 18)
		Kit.cap(Kit.text(row, { Name = "Reward", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.6), Size = UDim2.fromScale(0.62, 0.32) }), 14)
		Kit.cap(Kit.text(row, { Name = "Count", Text = "", TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.68, 0.1), Size = UDim2.fromScale(0.29, 0.45) }), 16)
		local b = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.68, 0.64), Size = UDim2.fromScale(0.29, 0.2) }, row)
		Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, b)
		ui.Missions[i] = row
	end
	Kit.text(box, { Name = "Foot", Text = "SEASON XP COMES FROM EVERY MATCH AND THE SEASON MISSIONS  /  REWARDS REACHED ARE NEVER LOST", TextColor3 = C.Dim, Position = UDim2.fromScale(0.03, 0.935), Size = UDim2.fromScale(0.75, 0.025) })
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.975), Size = UDim2.fromScale(0.14, 0.06) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Progress")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		premiumPrice = nil
		-- open on the page with the first reward you can claim, else the page you are on
		local s = season()
		local level = s and COS.SeasonLevel(s.Xp, S) or 0
		SeasonScreen.Page = math.max(1, math.ceil(math.max(level, 1) / PER))
		refresh()
	end
	function self:Step(now)
		if ui.Box.Parent and math.floor(now) ~= ui.LastTick then
			ui.LastTick = math.floor(now)
			ui.Left.Text = "ENDS IN " .. SeasonScreen.Left()
		end
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Progress")
		elseif k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
			SeasonScreen.Page += 1
			refresh()
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
			SeasonScreen.Page -= 1
			refresh()
		end
	end
	return self
end

return SeasonScreen
