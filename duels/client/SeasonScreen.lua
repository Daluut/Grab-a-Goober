--[[
	SEASON SCREEN  (StarterPlayerScripts.Duels.SeasonScreen)   the battle pass
	Only reachable while a season runs (Duels.Cosmetics.SeasonActive): the PROGRESS screen shows its SEASON button
	only then, so a half-made pass is never on screen.
	  The track     every tier in one row you drag, wheel or arrow along: FREE above, PREMIUM below, your progress in
	                between. A padlock = premium not bought or tier not reached; a gold edge = press to claim; CLAIMED.
	  The preview   whatever tier you point at, playing on a fighter: skins on their own fighter, effects, poses and
	                emotes on the one you picked, plates and frames as they look. Everything is shown before buying.
	  CLAIM ALL, UNLOCK PREMIUM (its live price from Roblox; not offered before the product exists and every skin on
	  the track is uploaded), SKIP A TIER (optional; hidden while its product id is 0).
	  Missions      TODAY and THIS WEEK (the account's own missions: their XP counts here) and THE SEASON's.
	Only 11 columns exist; they are moved and refilled as the row scrolls.
	Everything comes from the server (the profile). Requests: Net "SeasonClaim" tier, track; Net "SeasonClaimAll";
	and Roblox's own purchase window.
	SeasonScreen.Build(router, stage, net) -> screen    SeasonScreen.Apply(profile)    SeasonScreen.Data
	SeasonScreen.Progress() -> the season in short (home page)
	SeasonScreen.Available() -> bool    SeasonScreen.Left(now) -> "12D 4H" | "3H 20M"
	SeasonScreen.Select(tier, track, quiet)    SeasonScreen.ScrollTo(tier, now)    SeasonScreen.Cell(tier, track) -> cell | nil
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Progression = require(RS.Duels:WaitForChild("Progression"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local UiTrack = require(script.Parent:WaitForChild("UiTrack"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))
local CosmeticFx = require(script.Parent:WaitForChild("CosmeticFx"))
local ShopScreen = require(script.Parent:WaitForChild("ShopScreen"))

local SeasonScreen = { Data = nil, X = 0, Tier = 1, Track = "Free", Tab = "Day" }
local C = Kit.C
local COS = DuelConfig.Cosmetics
local S = COS.Season
local POOL = 11
local GREEN, PURPLE = C.Gold, Color3.fromRGB(150, 90, 236)
local TRACKS = { "Free", "Premium" }
local ICON = { Trail = "Dash", Spark = "Burst", UltFx = "Beam", Victory = "Trophy", Ko = "Slam", Title = "Medal", Banner = "Profile" }
local ui = {}
local router, net
local prices, asked = {}, {}
local drag

function SeasonScreen.Available(now)
	return COS.SeasonActive(now or os.time())
end

function SeasonScreen.Left(now)
	local s = math.max(0, COS.SeasonEnds(S) - (now or os.time()))
	local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
	if d > 0 then
		return d .. "D " .. h .. "H"
	end
	return h .. "H " .. m .. "M"
end

local function leftText()
	return SeasonScreen.Left() .. " LEFT (" .. string.upper(os.date("!%d %b", COS.SeasonEnds(S))) .. ")"
end

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Coal }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, b)
	Kit.cap(Kit.text(b, { Name = "Label", Text = label, TextWrapped = true, Position = UDim2.fromScale(0.05, 0.2), Size = UDim2.fromScale(0.9, 0.6) }), 20)
	return b
end

-- how many tiers are in view (a phone's row is narrower)
local function seen()
	return Kit.Compact() and 6 or 9
end

local function season()
	local d = SeasonScreen.Data
	local s = d and d.Season
	return s and s.Id == S.Id and s or nil
end

-- what a tier's reward is for this player: "none" | "claimed" | "claim" | "tier" (not reached) | "premium"
local function stateOf(lv, track)
	local s = season()
	if not S[track][lv] then
		return "none"
	end
	if s and s[track == "Premium" and "Prem" or "Free"][tostring(lv)] then
		return "claimed"
	end
	if track == "Premium" and not (s and s.Premium) then
		return "premium"
	end
	return s and lv <= COS.SeasonLevel(s.Xp, S) and "claim" or "tier"
end

local function itemOf(r)
	return r and r.Item and DuelConfig.ShopById[r.Item] or nil
end

-- a live price from Roblox, asked once: "R$ 99" or nil
local function price(id)
	if prices[id] == nil and not asked[id] then
		asked[id] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[id] = "R$ " .. info.PriceInRobux
				SeasonScreen.Refresh()
			else
				asked[id] = nil -- (asked again next time the screen opens)
			end
		end)
	end
	return prices[id]
end

-- THE PREVIEW: the reward playing on a fighter -----------------------------------------------------------
local function clearWell()
	CosmeticFx.Stop(ui.Fx)
	ui.Fx, ui.Actor = nil, nil
	for _, c in ipairs(ui.Well:GetChildren()) do
		if c:IsA("GuiObject") and c.Name ~= "Glow" and c.Name ~= "Floor" then
			c:Destroy()
		end
	end
end

local function preview()
	local lv, track = SeasonScreen.Tier, SeasonScreen.Track
	local r = S[track][lv]
	local it = itemOf(r)
	local key = tostring(r and (r.Item or r.Coins)) .. ":" .. tostring(router and router.Chosen)
	if ui.Shown ~= key then
		ui.Shown = key
		clearWell()
		local well = ui.Well
		local z = well.ZIndex + 2
		if r and r.Coins then
			Kit.icon(well, "Coin", C.Gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.5, 0.5), ZIndex = z })
		elseif it then
			local kind = it.Kind
			local n = kind == "Skin" and it.Fighter or router and router.Chosen or 1
			local flat = kind == "Border" or kind == "Banner" or kind == "Title"
			if flat then
				ShopScreen.DrawItem(Kit.make("Frame", { Name = "Item", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z }, well), it, true)
			else
				local rec = FighterArt.Sprite(well, n, { Name = "Actor", Size = UDim2.fromScale(0.94, 0.92), Position = UDim2.fromScale(0.5, 0.96), ZIndex = z })
				rec.Skin = kind == "Skin" and it.Id or nil
				ui.Actor = { Rec = rec, Kind = kind, Next = 0 }
				if kind == "Emote" then
					CosmeticFx.Bubble(well, it.Sticker, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.78, 0.05), Size = UDim2.fromScale(0.26, 0.3), ZIndex = z + 1 })
				elseif kind ~= "Skin" then
					ui.Fx = CosmeticFx.Play(well, it, { ZIndex = z + 1, Clip = true })
				end
			end
		end
	end
	ui.ItemName.Text = not r and "NO REWARD HERE" or it and it.Name or (r.Coins .. " CLASH COINS")
	local kind = it and COS.Kinds[it.Kind]
	ui.Kind.Text = "TIER " .. lv .. "  /  " .. (track == "Premium" and "PREMIUM" or "FREE") .. (kind and "  /  " .. kind.Label or "")
	ui.Kind.TextColor3 = track == "Premium" and C.Gold or C.Cyan
	local st = stateOf(lv, track)
	ui.State.Text = it and not COS.Uploaded(it) and "THIS SKIN IS NOT OUT YET: SHOWN IN THE FIGHTER'S OWN COLOURS"
		or st == "claimed" and "YOURS" or st == "claim" and "PRESS IT TO CLAIM" or st == "premium" and "ON THE PREMIUM TRACK" or st == "tier" and "REACH TIER " .. lv .. " TO CLAIM IT" or ""
	ui.State.TextColor3 = st == "claim" and C.Gold or C.Dim
end

-- the fighter acts the reward out again every few seconds: a swing for trails and hit effects, a win, a fall
local ACT = { Trail = { "J1", 1 }, Spark = { "J1", 1 }, UltFx = { "special1", 2.4 }, Victory = { "victory", 4 }, Ko = { "downed", 2 }, Skin = { "J3", 3 } }
local function act(now)
	local a = ui.Actor
	local move = a and ACT[a.Kind]
	if move and now >= a.Next and not Kit.StillMenus then
		a.Next = now + move[2]
		FighterArt.PlayHold(a.Rec, move[1], move[2] * 0.5)
	end
end

-- THE ROW ------------------------------------------------------------------------------------------------
local function fill(cell, lv, track)
	local r = S[track][lv]
	local key = lv .. track
	if cell.Key ~= key then
		cell.Key = key
		for _, c in ipairs(cell.Pic:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local it = itemOf(r)
		local z = cell.Pic.ZIndex + 1
		local mid = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), ZIndex = z }
		if it and it.Kind == "Skin" then
			local rec = FighterArt.Sprite(cell.Pic, it.Fighter, { Name = "Bust", Size = UDim2.fromScale(1, 1), ZIndex = z }, "face")
			rec.Skin, rec.Still = it.Id, true
		elseif it and it.Kind == "Emote" then
			CosmeticFx.Sticker(cell.Pic, it.Sticker, mid)
		elseif it and it.Kind == "Border" then
			local sq = Kit.make("Frame", { Name = "Square", BackgroundColor3 = C.Navy, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), ZIndex = z }, cell.Pic)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, sq)
			CosmeticFx.Border(sq, it)
		elseif r then
			local ic = Kit.icon(cell.Pic, it and ICON[it.Kind] or "Coin", it and it.Color or C.Gold, mid)
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, ic)
		end
		local short = { UltFx = "ULTIMATE", Spark = "SPARKS", Banner = "PLATE", Border = "FRAME", Ko = "K.O.", Victory = "POSE" }
		cell.Amount.Text = r and (it and (short[it.Kind] or it.Kind:upper()) or tostring(r.Coins)) or "-"
	end
	local st = stateOf(lv, track)
	cell.Tier, cell.Track = lv, track
	cell.Frame.BackgroundTransparency = r and 0 or 0.75
	cell.Frame.BackgroundColor3 = st == "claimed" and C.Navy or st == "claim" and C.Plum or C.Coal
	cell.Pic.Visible = r ~= nil
	cell.Shade.Visible = st == "tier" or st == "premium"
	cell.Lock.Visible = st == "premium"
	cell.Done.Visible = st == "claimed"
	cell.Amount.Visible = st ~= "claimed"
	cell.Amount.TextColor3 = st == "claim" and C.Gold or C.Paper
	local on = SeasonScreen.Tier == lv and SeasonScreen.Track == track
	cell.Edge.Color = on and C.Paper or st == "claim" and C.Gold or C.Ink
	cell.Edge.Thickness = on and 4 or 3
end

local function row()
	local V = seen()
	local max = math.max(0, S.Levels - V)
	SeasonScreen.X = math.clamp(SeasonScreen.X, 0, max)
	local s = season()
	local level = s and COS.SeasonLevel(s.Xp, S) or 0
	ui.Rail.Size = UDim2.fromScale(S.Levels / V, 1)
	ui.Rail.Position = UDim2.fromScale(-SeasonScreen.X / V, 0)
	local part = s and level < S.Levels and (s.Xp % S.XpPerLevel) / S.XpPerLevel or 0
	ui.Line.Fill.Size = UDim2.fromScale(math.clamp((level - 0.5 + part) / S.Levels, 0, 1), 1)
	local first = math.floor(SeasonScreen.X)
	for i = 0, POOL - 1 do -- column i holds the tier that is i modulo POOL, so scrolling refills only the ones that left
		local lv = first + (i - first) % POOL + 1
		local col = ui.Cols[i + 1]
		col.Frame.Visible = lv <= S.Levels and lv <= first + V + 1
		if col.Frame.Visible then
			col.Frame.Position = UDim2.fromScale((lv - 1) / S.Levels, 0)
			col.Frame.Size = UDim2.fromScale(1 / S.Levels, 1)
			col.Num.Text = tostring(lv)
			col.Num.TextColor3 = lv <= level and C.Ink or C.Dim
			col.Num.BackgroundColor3 = lv <= level and C.Gold or C.Ink
			for _, track in ipairs(TRACKS) do
				fill(col[track], lv, track)
			end
		end
	end
	ui.Prev.Visible, ui.Next.Visible = SeasonScreen.X > 0, SeasonScreen.X < max
end

function SeasonScreen.Cell(lv, track)
	for _, col in ipairs(ui.Cols or {}) do
		local c = col[track]
		if c.Tier == lv and col.Frame.Visible then
			return c
		end
	end
	return nil
end

function SeasonScreen.ScrollTo(lv, now)
	local V = seen()
	local to = math.clamp(lv - 0.5 - V / 2, 0, math.max(0, S.Levels - V))
	ui.Going = nil
	if now or Kit.StillMenus or Kit.ReduceMotion then
		SeasonScreen.X = to
		row()
	else
		ui.Going = to
	end
end

function SeasonScreen.Select(lv, track, quiet)
	SeasonScreen.Tier, SeasonScreen.Track = math.clamp(lv, 1, S.Levels), track
	if not quiet then
		UISound.Play("Move")
		UiTrack.Step("BattlePass", "Previewed")
	end
	local V = seen()
	if lv - 1 < SeasonScreen.X or lv > SeasonScreen.X + V then
		SeasonScreen.ScrollTo(lv)
	end
	row()
	preview()
end

local function claim(lv, track)
	if stateOf(lv, track) == "claim" then
		UISound.Play("Claim")
		net:FireServer("SeasonClaim", lv, track)
	end
end

-- MISSIONS -----------------------------------------------------------------------------------------------
local function missions()
	local list = {} -- { Text, N, Goal, Xp }
	local d, s = SeasonScreen.Data, season()
	if SeasonScreen.Tab == "Season" then
		for _, m in ipairs(S.Missions) do
			local n = s and s.Stats[m.Stat]
			if type(n) == "table" then -- (a set: different fighters)
				local c = 0
				for _ in pairs(n) do
					c += 1
				end
				n = c
			end
			table.insert(list, { m.Text, s and s.Done[m.Id] and m.Goal or tonumber(n) or 0, m.Goal, m.Xp })
		end
	else
		local g = d and d.Prog
		for _, e in ipairs(g and (SeasonScreen.Tab == "Day" and g.Daily or g.Weekly) or {}) do
			local m = Progression.Mission(e.Id)
			if m then
				table.insert(list, { m.Text, e.N, m.Goal, m.Xp })
			end
		end
	end
	for k, b in pairs(ui.Tabs) do
		b.BackgroundColor3 = k == SeasonScreen.Tab and C.Red or C.Plum
	end
	for i, r in ipairs(ui.Missions) do
		local m = list[i]
		r.Visible = m ~= nil
		if m then
			local done = m[2] >= m[3]
			r.Desc.Text = m[1]
			r.Desc.TextColor3 = done and C.Dim or C.Paper
			r.Reward.Text = "+" .. m[4] .. " SEASON XP"
			r.Count.Text = done and "DONE" or (math.min(m[2], m[3]) .. " / " .. m[3])
			r.Count.TextColor3 = done and C.Gold or C.Paper
			r.Bar.Fill.Size = UDim2.fromScale(math.clamp(m[2] / m[3], 0, 1), 1)
		end
	end
end

local function refresh()
	if not ui.Box then
		return
	end
	local s = season()
	local xp = s and s.Xp or 0
	local level = COS.SeasonLevel(xp, S)
	local into = level >= S.Levels and S.XpPerLevel or xp - level * S.XpPerLevel
	ui.Left.Text = leftText()
	ui.Level.Text = "TIER " .. level .. " / " .. S.Levels
	ui.Xp.Text = level >= S.Levels and "ALL TIERS REACHED" or (into .. " / " .. S.XpPerLevel .. " XP")
	ui.XpBar.Fill.Size = UDim2.fromScale(math.clamp(into / S.XpPerLevel, 0, 1), 1)
	-- CLAIM ALL
	local waiting = 0
	for lv = 1, level do
		for _, track in ipairs(TRACKS) do
			waiting += stateOf(lv, track) == "claim" and 1 or 0
		end
	end
	ui.ClaimAll.Label.Text = waiting > 0 and "CLAIM ALL (" .. waiting .. ")" or "NOTHING TO CLAIM"
	ui.ClaimAll.BackgroundColor3 = waiting > 0 and GREEN or C.Coal
	ui.ClaimAll.Label.TextColor3 = waiting > 0 and C.Ink or C.Dim
	ui.ClaimAll.AutoButtonColor = waiting > 0
	ui.Waiting = waiting
	-- the premium track and the tier skip
	local premium = s and s.Premium
	local sale = COS.PremiumOnSale(S)
	ui.Premium.Visible = not premium and sale
	ui.PremiumNote.Visible = not ui.Premium.Visible
	ui.PremiumNote.Text = premium and "PREMIUM TRACK UNLOCKED" or "PREMIUM: NOT ON SALE YET"
	ui.PremiumNote.TextColor3 = premium and C.Gold or C.Dim
	if ui.Premium.Visible then
		local p = price(S.PremiumProduct.Id)
		ui.Premium.Label.Text = p and ("UNLOCK PREMIUM  " .. p) or "UNLOCK PREMIUM"
	end
	local skip = S.TierSkip and tonumber(S.TierSkip.Id) or 0
	ui.Skip.Visible = skip > 0 and level < S.Levels
	if ui.Skip.Visible then
		local p = price(skip)
		ui.Skip.Label.Text = p and ("SKIP A TIER  " .. p) or "SKIP A TIER"
	end
	row()
	missions()
	preview()
end
SeasonScreen.Refresh = refresh

-- the season in short, for the home page: { Name, Tier, Tiers, Into, Need, Left, Claim }
function SeasonScreen.Progress()
	local s = season()
	local xp = s and s.Xp or 0
	local level = COS.SeasonLevel(xp, S)
	local top = level >= S.Levels
	return { Name = S.Name:match(":%s*(.+)$") or S.Name, Tier = level, Tiers = S.Levels, Into = top and S.XpPerLevel or xp - level * S.XpPerLevel, Need = S.XpPerLevel, Left = SeasonScreen.Left(), Claim = ui.Waiting or 0 }
end

function SeasonScreen.Apply(t)
	if type(t) == "table" then
		SeasonScreen.Data = t
		refresh()
	end
end

function SeasonScreen.Build(r, stage, remote)
	router, net = r, remote
	local L, R = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9) })
	ui.Box = box
	Kit.header(box, { Title = S.Name:match(":%s*(.+)$") or S.Name, Icon = "Star", X = 0.03, Y = 0.03, Height = 0.06, Width = 0.5, NoRule = true, Aspect = 16 / 9 })
	Kit.text(box, { Name = "Season", Text = S.Name:match("^(.-):") or "", TextColor3 = C.Dim, TextXAlignment = R, Position = UDim2.fromScale(0.62, 0.03), Size = UDim2.fromScale(0.35, 0.026) })
	ui.Left = Kit.text(box, { Name = "Left", Text = "", TextColor3 = C.Cyan, TextXAlignment = R, Position = UDim2.fromScale(0.62, 0.062), Size = UDim2.fromScale(0.35, 0.028) })
	-- the preview
	local pv = Kit.make("Frame", { Name = "Preview", BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0.03, 0.12), Size = UDim2.fromScale(0.26, 0.47) }, box)
	Kit.make("UIStroke", { Color = C.Gold, Thickness = 3 }, pv)
	ui.Well = Kit.make("Frame", { Name = "Well", BackgroundColor3 = C.Ink, ClipsDescendants = true, Position = UDim2.fromScale(0.03, 0.03), Size = UDim2.fromScale(0.94, 0.68), ZIndex = 2 }, pv)
	for i = 1, 3 do -- a stepped glow behind and the boards under the fighter
		Kit.make("Frame", { Name = "Glow", BackgroundColor3 = C.Gold, BackgroundTransparency = 0.95 - i * 0.03, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(1.05 - i * 0.24, 0.98 - i * 0.2), ZIndex = 2 }, ui.Well)
	end
	Kit.make("Frame", { Name = "Floor", BackgroundColor3 = C.Navy, Position = UDim2.fromScale(0, 0.9), Size = UDim2.fromScale(1, 0.1), ZIndex = 2 }, ui.Well)
	Kit.make("Frame", { Name = "Floor", BackgroundColor3 = C.Plum, Position = UDim2.fromScale(0, 0.89), Size = UDim2.fromScale(1, 0.012), ZIndex = 2 }, ui.Well)
	ui.ItemName = Kit.text(pv, { Name = "ItemName", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.04, 0.73), Size = UDim2.fromScale(0.92, 0.1) })
	ui.Kind = Kit.text(pv, { Name = "Kind", Text = "", Position = UDim2.fromScale(0.03, 0.845), Size = UDim2.fromScale(0.94, 0.045) })
	ui.State = Kit.text(pv, { Name = "State", Text = "", TextWrapped = true, Position = UDim2.fromScale(0.03, 0.905), Size = UDim2.fromScale(0.94, 0.07) })
	-- your progress and the buttons
	ui.Level = Kit.text(box, { Name = "Level", Text = "", TextXAlignment = L, Position = UDim2.fromScale(0.32, 0.12), Size = UDim2.fromScale(0.25, 0.045) })
	ui.Xp = Kit.text(box, { Name = "Xp", Text = "", TextColor3 = C.Dim, TextXAlignment = R, Position = UDim2.fromScale(0.72, 0.13), Size = UDim2.fromScale(0.25, 0.03) })
	ui.XpBar = Kit.make("Frame", { Name = "XpBar", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.32, 0.175), Size = UDim2.fromScale(0.65, 0.02) }, box)
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, ui.XpBar)
	ui.ClaimAll = button(box, "Btn_CLAIMALL", "CLAIM ALL", { Position = UDim2.fromScale(0.32, 0.215), Size = UDim2.fromScale(0.2, 0.065) }, GREEN)
	ui.ClaimAll.Activated:Connect(function()
		if (ui.Waiting or 0) > 0 then
			UISound.Play("Claim")
			net:FireServer("SeasonClaimAll")
		else
			UISound.Play("Locked")
		end
	end)
	ui.Premium = button(box, "Btn_PREMIUM", "UNLOCK PREMIUM", { Position = UDim2.fromScale(0.73, 0.215), Size = UDim2.fromScale(0.24, 0.065), Visible = false }, PURPLE)
	ui.Premium.Activated:Connect(function()
		if COS.PremiumOnSale(S) then
			UISound.Play("Select")
			UiTrack.Step("BattlePass", "BuyPressed")
			UiTrack.Step("Robux", "BuyPressed", S.PremiumProduct.Key)
			UiTrack.Step("Robux", "PromptShown", S.PremiumProduct.Key)
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, S.PremiumProduct.Id) -- Roblox's own confirm; the server grants
		end
	end)
	ui.PremiumNote = Kit.text(box, { Name = "PremiumNote", Text = "", TextColor3 = C.Dim, TextWrapped = true, TextXAlignment = R, Position = UDim2.fromScale(0.73, 0.235), Size = UDim2.fromScale(0.24, 0.025) })
	ui.Skip = button(box, "Btn_SKIP", "SKIP A TIER", { Position = UDim2.fromScale(0.535, 0.215), Size = UDim2.fromScale(0.18, 0.065), Visible = false }, C.Plum)
	ui.Skip.Activated:Connect(function()
		local id = tonumber(S.TierSkip.Id) or 0
		if id > 0 then
			UISound.Play("Select")
			UiTrack.Step("Robux", "BuyPressed", S.TierSkip.Key)
			UiTrack.Step("Robux", "PromptShown", S.TierSkip.Key)
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
		end
	end)
	-- missions
	ui.Tabs = {}
	for i, t in ipairs({ { "Day", "TODAY" }, { "Week", "THIS WEEK" }, { "Season", "THE SEASON" } }) do
		local b = button(box, "Tab_" .. t[1]:upper(), t[2], { Position = UDim2.fromScale(0.32 + (i - 1) * 0.135, 0.305), Size = UDim2.fromScale(0.128, 0.045) }, C.Plum)
		b.Activated:Connect(function()
			SeasonScreen.Tab = t[1]
			UISound.Play("Move")
			missions()
		end)
		ui.Tabs[t[1]] = b
	end
	Kit.text(box, { Name = "MissionNote", Text = "EVERY MATCH GIVES XP, A WIN MORE", TextColor3 = C.Dim, TextXAlignment = R, Position = UDim2.fromScale(0.735, 0.316), Size = UDim2.fromScale(0.235, 0.022) })
	ui.Missions = {}
	for i = 1, 6 do
		local col, n = (i - 1) % 2, math.floor((i - 1) / 2)
		local m = Kit.make("Frame", { Name = "Mission" .. i, BackgroundColor3 = C.Coal, BackgroundTransparency = 0.2, Position = UDim2.fromScale(0.32 + col * 0.328, 0.362 + n * 0.077), Size = UDim2.fromScale(0.322, 0.068) }, box)
		Kit.make("Frame", { Name = "Accent", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0.012, 1) }, m)
		Kit.cap(Kit.text(m, { Name = "Desc", Text = "", TextXAlignment = L, Position = UDim2.fromScale(0.04, 0.12), Size = UDim2.fromScale(0.64, 0.42) }), 18)
		Kit.cap(Kit.text(m, { Name = "Reward", Text = "", TextColor3 = C.Gold, TextXAlignment = L, Position = UDim2.fromScale(0.04, 0.6), Size = UDim2.fromScale(0.62, 0.3) }), 14)
		Kit.cap(Kit.text(m, { Name = "Count", Text = "", TextXAlignment = R, Position = UDim2.fromScale(0.7, 0.14), Size = UDim2.fromScale(0.27, 0.36) }), 16)
		local b = Kit.make("Frame", { Name = "Bar", BackgroundColor3 = C.Ink, Position = UDim2.fromScale(0.7, 0.64), Size = UDim2.fromScale(0.27, 0.2) }, m)
		Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, b)
		ui.Missions[i] = m
	end
	-- the row of tiers
	Kit.text(box, { Name = "FreeHead", Text = "FREE", TextColor3 = C.Cyan, TextXAlignment = L, Position = UDim2.fromScale(0.03, 0.675), Size = UDim2.fromScale(0.08, 0.03) })
	Kit.text(box, { Name = "PremHead", Text = "PREMIUM", TextColor3 = C.Gold, TextXAlignment = L, Position = UDim2.fromScale(0.03, 0.835), Size = UDim2.fromScale(0.08, 0.03) })
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.4, ClipsDescendants = true, Active = true, Position = UDim2.fromScale(0.12, 0.615), Size = UDim2.fromScale(0.85, 0.295) }, box)
	ui.Track = track
	track:SetAttribute("Rolls", true) -- (a strip that slides: its ends are cut off on purpose)
	ui.Rail = Kit.make("Frame", { Name = "Rail", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, track)
	ui.Line = Kit.make("Frame", { Name = "Line", BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0, 0.485), Size = UDim2.fromScale(1, 0.03) }, ui.Rail)
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1) }, ui.Line)
	local function grab(io) -- a finger or the mouse button on the row: it follows until let go
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			drag = { Io = io, X = io.Position.X, From = SeasonScreen.X, Moved = false }
			ui.Going = nil
		end
	end
	track.InputBegan:Connect(grab)
	ui.Cols = {}
	for i = 1, POOL do
		local f = Kit.make("Frame", { Name = "Col" .. i, BackgroundTransparency = 1 }, ui.Rail)
		local col = { Frame = f }
		col.Num = Kit.text(f, { Name = "Num", Text = "", BackgroundTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.44, 0.135), ZIndex = 7 })
		for t, name in ipairs(TRACKS) do
			local cell = Kit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Coal, Position = UDim2.fromScale(0.05, t == 1 and 0.02 or 0.57), Size = UDim2.fromScale(0.9, 0.41) }, f)
			local edge = Kit.make("UIStroke", { Color = C.Ink, Thickness = 3 }, cell)
			local pic = Kit.make("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromScale(0.1, 0.05), Size = UDim2.fromScale(0.8, 0.62), ZIndex = 2 }, cell)
			local shade = Kit.make("Frame", { Name = "Shade", BackgroundColor3 = C.Ink, BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, cell)
			local amount = Kit.text(cell, { Name = "Amount", Text = "", Position = UDim2.fromScale(0.04, 0.71), Size = UDim2.fromScale(0.92, 0.24), ZIndex = 6 })
			local done = Kit.text(cell, { Name = "Done", Text = "CLAIMED", TextColor3 = C.Gold, Visible = false, Position = UDim2.fromScale(0.04, 0.71), Size = UDim2.fromScale(0.92, 0.24), ZIndex = 6 })
			local lock = Kit.icon(cell, "Lock", C.Paper, { Name = "Lock", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.04), Size = UDim2.fromScale(0.22, 0.28), Visible = false, ZIndex = 6 })
			Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, lock)
			local c = { Frame = cell, Edge = edge, Pic = pic, Shade = shade, Amount = amount, Done = done, Lock = lock }
			cell.InputBegan:Connect(grab)
			cell.Activated:Connect(function()
				if drag and drag.Moved or not c.Tier then
					return -- (it was a drag, not a press)
				end
				SeasonScreen.Select(c.Tier, c.Track)
				claim(c.Tier, c.Track)
			end)
			col[name] = c
		end
		ui.Cols[i] = col
	end
	UIS.InputChanged:Connect(function(io)
		if not (ui.Open and ui.Box) then
			return
		end
		if drag and (io == drag.Io or drag.Io.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseMovement) then
			local w = math.max(1, track.AbsoluteSize.X)
			local dx = io.Position.X - drag.X
			drag.Moved = drag.Moved or math.abs(dx) > 8
			if drag.Moved then
				SeasonScreen.X = drag.From - dx / w * seen()
				row()
			end
		elseif io.UserInputType == Enum.UserInputType.MouseWheel then
			local p, a, z = io.Position, track.AbsolutePosition, track.AbsoluteSize
			if p.X >= a.X and p.X <= a.X + z.X and p.Y >= a.Y and p.Y <= a.Y + z.Y then
				ui.Going = nil
				SeasonScreen.X -= p.Z * 2
				row()
			end
		end
	end)
	UIS.InputEnded:Connect(function(io)
		if drag and (io == drag.Io or io.UserInputType == Enum.UserInputType.MouseButton1) then
			local was = drag
			task.defer(function() -- (after the button's own Activated has looked at it)
				if drag == was then
					drag = nil
				end
			end)
		end
	end)
	ui.Prev = button(box, "Btn_PREV", "<", { Position = UDim2.fromScale(0.12, 0.925), Size = UDim2.fromScale(0.05, 0.05) }, C.Plum)
	ui.Next = button(box, "Btn_NEXT", ">", { Position = UDim2.fromScale(0.18, 0.925), Size = UDim2.fromScale(0.05, 0.05) }, C.Plum)
	for b, dir in pairs({ [ui.Prev] = -1, [ui.Next] = 1 }) do
		b.Activated:Connect(function()
			UISound.Play("Move")
			SeasonScreen.ScrollTo(SeasonScreen.X + 0.5 + seen() / 2 + dir * (seen() - 1))
		end)
	end
	Kit.text(box, { Name = "Foot", Text = "COSMETICS AND COINS ONLY  /  NOTHING RANDOM  /  REWARDS YOU REACHED ARE NEVER LOST", TextColor3 = C.Dim, Position = UDim2.fromScale(0.25, 0.94), Size = UDim2.fromScale(0.54, 0.022) })
	local back = button(box, "Btn_BACK", "BACK", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.977), Size = UDim2.fromScale(0.14, 0.05) })
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Progress")
	end)
	refresh()
	local self = {}
	function self:OnShow()
		ui.Open = true
		ui.Shown = nil
		UiTrack.Step("BattlePass", "Opened")
		UiTrack.Step("Missions", "Viewed")
		if COS.PremiumOnSale(S) and not (season() or {}).Premium then
			UiTrack.Step("BattlePass", "PremiumShown")
			UiTrack.Step("Robux", "Shown", S.PremiumProduct.Key)
		end
		-- open on the first reward waiting, else on the next one to reach
		local s = season()
		local level = s and COS.SeasonLevel(s.Xp, S) or 0
		local tier, side = math.clamp(level + 1, 1, S.Levels), S.Free[level + 1] and "Free" or "Premium"
		for lv = level, 1, -1 do
			for _, tr in ipairs(TRACKS) do
				if stateOf(lv, tr) == "claim" then
					tier, side = lv, tr
				end
			end
		end
		SeasonScreen.Tier, SeasonScreen.Track = tier, side
		SeasonScreen.ScrollTo(tier, true)
		refresh()
	end
	function self:OnHide()
		ui.Open, drag = false, nil
	end
	function self:Step(now)
		if router.Current ~= "Season" then
			ui.Open = false
			return
		end
		act(os.clock())
		if ui.Going then -- glide to where it was sent
			local d = ui.Going - SeasonScreen.X
			SeasonScreen.X = math.abs(d) < 0.03 and ui.Going or SeasonScreen.X + d * 0.25
			if SeasonScreen.X == ui.Going then
				ui.Going = nil
			end
			row()
		end
		if math.floor(now) ~= ui.LastTick then
			ui.LastTick = math.floor(now)
			ui.Left.Text = leftText()
		end
	end
	function self:OnKey(k)
		local K = Enum.KeyCode
		local tier, side = SeasonScreen.Tier, SeasonScreen.Track
		if k == K.Backspace or k == K.ButtonB then
			router.Go("Progress")
		elseif k == K.Right or k == K.DPadRight or k == K.Left or k == K.DPadLeft then
			SeasonScreen.Select(tier + ((k == K.Right or k == K.DPadRight) and 1 or -1), side)
		elseif k == K.Up or k == K.Down or k == K.DPadUp or k == K.DPadDown then
			SeasonScreen.Select(tier, (k == K.Up or k == K.DPadUp) and "Free" or "Premium")
		elseif k == K.Return or k == K.ButtonA then
			claim(tier, side)
		end
	end
	return self
end

return SeasonScreen
