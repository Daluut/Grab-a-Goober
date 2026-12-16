--[[
	WORLD: HUD  (ModuleScript: StarterPlayerScripts.World.Hud)
	The in-world heads-up display, in the same pixel style as the menus:
	  top-left    fighter card (portrait, level badge, HP / KI / XP bars, form or power)
	  top-right   gold + gems and the MENU button (badge = things to do)
	  icon row    quick buttons into the menu (character, bag, abilities, races) with badges
	  party       a frame per party member: name, level, HP (or the world they are in)
	  bottom      ability bar (1-4 + R) with category icons, Ki cost and cooldown sweep
	  also        combo counter, boss bar, banners, K.O. text and a full-screen flash
	Init(W) receives the shared world table built by WorldClient.
]]
local TweenService = game:GetService("TweenService")

local Hud = {}

function Hud.Init(W)
	local Config, Store, Kit, Theme, Icons = W.Config, W.Store, W.Kit, W.ctx.Theme, W.ctx.Icons
	local new, clock, player, isTouch = W.new, W.clock, W.player, W.isTouch
	local C, TS = Theme.C, Theme.T
	local App = W.ctx.App

	local gui = W.gui
	local hud = new("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	Hud.Frame = hud

	----------------------------------------------------------------
	-- fighter card
	----------------------------------------------------------------
	local card, body = Kit.Panel({ Name = "FighterCard", Position = UDim2.fromOffset(20, 84), Size = UDim2.fromOffset(560, 178), Parent = hud })
	local portraitWell = Kit.Well({ Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(120, 150), BackgroundColor3 = C.Bg2, ClipsDescendants = true, Parent = body })
	local portrait = W.ctx.CharacterView.new(portraitWell, { Size = UDim2.fromScale(1, 1.15), Position = UDim2.fromScale(0, -0.02), Aura = false, Pedestal = false, Particles = false })
	local lvlBadge = new("Frame", { Name = "Level", Position = UDim2.fromOffset(4, 118), Size = UDim2.fromOffset(70, 34), BackgroundColor3 = C.Gold, ZIndex = 3, Parent = body })
	Kit.Stroke(lvlBadge, C.Line, 3)
	local lvlLbl = Kit.Label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = TS.Small, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Line, TextStrokeTransparency = 1, ZIndex = 4, Parent = lvlBadge })
	local nameLbl = Kit.Label({ Position = UDim2.fromOffset(144, 6), Size = UDim2.new(1, -154, 0, 30), Text = "", TextSize = TS.H3, Parent = body })
	local hpBar = Kit.Bar({ Name = "HP", Position = UDim2.fromOffset(144, 40), Size = UDim2.new(1, -154, 0, 34), Color = C.Green, TextSize = TS.Small, Parent = body })
	local enBar = Kit.Bar({ Name = "KI", Position = UDim2.fromOffset(144, 80), Size = UDim2.new(1, -154, 0, 26), Color = C.Blue, TextSize = TS.Tiny, Parent = body })
	local xpBar = Kit.Bar({ Name = "XP", Position = UDim2.fromOffset(144, 112), Size = UDim2.new(1, -154, 0, 20), Color = C.Gold, TextSize = TS.Tiny, Parent = body })
	local formLbl = Kit.Label({ Position = UDim2.fromOffset(144, 136), Size = UDim2.new(1, -154, 0, 24), Text = "", TextSize = TS.Tiny, TextColor3 = C.Cyan, Parent = body })

	----------------------------------------------------------------
	-- currency + menu
	----------------------------------------------------------------
	local wallet = Kit.Well({ Name = "Wallet", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -250, 0, 24), Size = UDim2.fromOffset(330, 56), Parent = hud })
	Icons.Draw(wallet, "Gold", { Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(32, 32) })
	local goldLbl = Kit.Label({ Position = UDim2.fromOffset(50, 0), Size = UDim2.fromOffset(120, 56), Text = "0", TextColor3 = C.Gold, TextSize = TS.Body, Parent = wallet })
	Icons.Draw(wallet, "Gem", { Position = UDim2.fromOffset(176, 12), Size = UDim2.fromOffset(32, 32) })
	local gemLbl = Kit.Label({ Position = UDim2.fromOffset(216, 0), Size = UDim2.fromOffset(110, 56), Text = "0", TextColor3 = C.Cyan, TextSize = TS.Body, Parent = wallet })
	local menuBtn = Kit.Button({ Name = "Btn_Menu", Text = isTouch and "Menu" or "Menu [M]", Icon = "Home", Style = "Purple", TextSize = TS.Small, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.fromOffset(214, 64), Parent = hud, OnClick = function()
		W.openMenu()
	end })
	local menuBadge = new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.Red, Visible = false, ZIndex = 6, Parent = menuBtn.Instance })
	Kit.Stroke(menuBadge, C.Line, 2)

	-- quick rail (left): straight into a menu screen
	local rail = new("Frame", { Name = "Rail", Position = UDim2.fromOffset(20, 214), Size = UDim2.fromOffset(4 * 108, 96), BackgroundTransparency = 1, Parent = hud })
	Kit.List(rail, 12, true) -- a row of icon buttons under the card
	local railTiles = {}
	for i, e in ipairs({ { "Character", "Person", "Hero" }, { "Inventory", "Bag", "Bag" }, { "Abilities", "Bolt", "Skills" }, { "Shop", "Gold", "Shop" } }) do
		railTiles[e[1]] = Kit.Tile({ Name = "Rail_" .. e[1], Text = e[3], Icon = e[2], IconSize = 34, Size = UDim2.fromOffset(92, 88), LayoutOrder = i, Parent = rail, OnClick = function()
			W.openMenu(e[1])
		end })
	end

	----------------------------------------------------------------
	-- party frames (left, under the rail)
	----------------------------------------------------------------
	local Players = game:GetService("Players")
	local partyHolder = new("Frame", { Name = "PartyFrames", Position = UDim2.fromOffset(20, 626), Size = UDim2.fromOffset(330, 3 * 74), BackgroundTransparency = 1, Parent = hud })
	Kit.List(partyHolder, 6)
	local partyKey = ""
	local partyRows = {}
	local function drawParty(d)
		local party = d.Party
		local key = ""
		if party then
			for _, m in ipairs(party.Members) do
				key ..= m.UserId .. ":" .. tostring(m.World) .. ":" .. m.Level .. ";"
			end
		end
		if key ~= partyKey then
			partyKey = key
			Kit.Clear(partyHolder)
			partyRows = {}
			for i, m in ipairs(party and party.Members or {}) do
				if m.UserId ~= player.UserId then
					local f = Kit.Well({ Name = "PartyMember_" .. m.UserId, Size = UDim2.fromOffset(330, 68), LayoutOrder = i, BackgroundColor3 = C.Bg2, Parent = partyHolder })
					if m.Leader then
						Icons.Draw(f, "Crown", { Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(22, 22) }, C.Gold)
					end
					Kit.Label({ Text = string.upper(m.Name) .. "  LV " .. m.Level, Position = UDim2.fromOffset(m.Leader and 36 or 10, 2), Size = UDim2.new(1, -46, 0, 30), TextSize = TS.Tiny, TextWrapped = false, Parent = f })
					local bar = Kit.Bar({ Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -20, 0, 24), Color = C.Green, TextSize = TS.Tiny, Parent = f })
					partyRows[m.UserId] = { Bar = bar, World = m.World }
				end
			end
		end
		local myWorld = d.World
		for uid, r in pairs(partyRows) do
			local p = Players:GetPlayerByUserId(uid)
			local c = p and p.Character
			if r.World ~= myWorld then
				local w = Config.WorldById(r.World or "")
				r.Bar:Set(0, "IN " .. string.upper(w and w.Name or "ANOTHER WORLD"))
			elseif c then
				local hp, mhp = c:GetAttribute("HP") or 0, c:GetAttribute("MaxHP") or 1
				r.Bar:Set(hp / mhp, hp <= 0 and "K.O." or (math.floor(hp) .. " / " .. math.floor(mhp)))
				r.Bar:SetColor(hp / mhp < 0.3 and C.Red or C.Green)
			end
		end
	end

	----------------------------------------------------------------
	-- combo counter, boss bar
	----------------------------------------------------------------
	local comboFrame = new("Frame", { Name = "Combo", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0.26, 0), Size = UDim2.fromOffset(340, 150), BackgroundTransparency = 1, Visible = false, Parent = hud })
	local comboNum = Kit.Label({ Size = UDim2.new(1, 0, 0, 84), Text = "", TextSize = 72, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, Parent = comboFrame })
	local comboRank = Kit.Label({ Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 40), Text = "", TextSize = TS.H2, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0, Parent = comboFrame })
	local comboUntil = 0

	local bossPanel, bossBody = Kit.Panel({ Name = "BossBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(820, 86), Frame = C.Red, Visible = false, Parent = hud })
	local bossName = Kit.Label({ Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -24, 0, 30), Text = "", TextSize = TS.Body, TextColor3 = C.Text, TextXAlignment = Enum.TextXAlignment.Center, Parent = bossBody })
	local bossBar = Kit.Bar({ Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 28), Color = C.Red, Parent = bossBody })

	-- keep everything at the top below Roblox's own buttons (top-left logo / menu)
	local function placeTop()
		local top = gui:GetAttribute("SafeTop") or 84
		card.Position = UDim2.fromOffset(20, top)
		rail.Position = UDim2.fromOffset(20, top + 194)
		partyHolder.Position = UDim2.fromOffset(20, top + 306)
		wallet.Position = UDim2.new(1, -250, 0, top)
		menuBtn.Instance.Position = UDim2.new(1, -20, 0, top - 4)
		bossPanel.Position = UDim2.new(0.5, 0, 0, top + 80)
	end
	placeTop()
	gui:GetAttributeChangedSignal("SafeTop"):Connect(placeTop)

	----------------------------------------------------------------
	-- ability bar
	----------------------------------------------------------------
	local Cooldowns = {} -- [abilityId] = { Start, Duration }
	local Slots = {}
	local keyNames = { "1", "2", "3", "4", "R" }
	local SLOT = isTouch and 124 or 116
	local abilityBar = new("Frame", { Name = "AbilityBar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(5 * (SLOT + 12), SLOT + 10), BackgroundTransparency = 1, Parent = hud })
	Kit.List(abilityBar, 12, true, Enum.HorizontalAlignment.Center)
	for i = 1, 5 do
		local ult = i == 5
		local f = new("Frame", { Name = "Slot_" .. keyNames[i], Size = UDim2.fromOffset(SLOT, SLOT), BackgroundColor3 = ult and C.Gold or C.Frame, LayoutOrder = i, Parent = abilityBar })
		Kit.Stroke(f, C.Line, 3)
		local inner = new("Frame", { Name = "Inner", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundColor3 = ult and Color3.fromRGB(92, 30, 70) or C.Inset, Parent = f })
		local iconHolder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, Parent = inner })
		local nm = Kit.Label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(1, -6, 0, 30), Text = "", TextSize = TS.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Parent = inner })
		local cost = Kit.Label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -6, 0, 18), Text = "", TextSize = TS.Tiny, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Center, Parent = inner })
		local keyTag = new("Frame", { Position = UDim2.fromOffset(-8, -8), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.Line, Visible = not isTouch, ZIndex = 4, Parent = f })
		Kit.Label({ Size = UDim2.fromScale(1, 1), Text = keyNames[i], TextSize = TS.Small, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = keyTag })
		local cd = new("Frame", { Name = "Cooldown", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, ZIndex = 3, Parent = inner })
		local cdTxt = Kit.Label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = TS.H3, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, ZIndex = 4, Parent = inner })
		Slots[i] = { Frame = f, Inner = inner, Icon = iconHolder, Name = nm, Cost = cost, Cd = cd, CdTxt = cdTxt, IconKey = "" }
	end
	Hud.Slots, Hud.Cooldowns, Hud.AbilityBar = Slots, Cooldowns, abilityBar

	function Hud.SlotAbility(i)
		local d = Store.Data
		if not d then
			return nil
		end
		if i == 5 then
			return d.Ultimate ~= "" and d.Ultimate or nil
		end
		local id = d.Equipped and d.Equipped[i]
		return id and id ~= "" and id or nil
	end

	----------------------------------------------------------------
	-- banner, K.O., flash
	----------------------------------------------------------------
	local banner = Kit.Label({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(1400, 90), Text = "", TextSize = 64, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, Visible = false, ZIndex = 70, Parent = gui })
	local bannerToken = 0
	function Hud.Banner(msg, color, dur)
		bannerToken += 1
		local my = bannerToken
		banner.Text = tostring(msg)
		banner.TextColor3 = color or C.Text
		banner.Visible = true
		banner.TextSize = 80
		TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { TextSize = 64 }):Play()
		task.delay(dur or 2.2, function()
			if bannerToken == my then
				banner.Visible = false
			end
		end)
	end

	local koLabel = Kit.Label({ Name = "KO", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 140), Text = "K.O.", TextSize = 120, TextColor3 = C.Red, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0, Visible = false, ZIndex = 30, Parent = gui })
	function Hud.KO(t)
		koLabel.Visible = true
		task.delay(t, function()
			koLabel.Visible = false
		end)
	end

	local flashFrame = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 90, Parent = gui })
	function Hud.Flash(color, strength, time)
		flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
		flashFrame.BackgroundTransparency = 1 - (strength or 0.7)
		TweenService:Create(flashFrame, TweenInfo.new(time or 0.5), { BackgroundTransparency = 1 }):Play()
	end

	function Hud.Combo(hits)
		comboUntil = clock() + Config.ComboTimeout
		comboNum.Text = hits .. " HITS"
		local best = Config.StyleRanks[1]
		for _, r in ipairs(Config.StyleRanks) do
			if hits >= r.Hits then
				best = r
			end
		end
		comboRank.Text = "STYLE " .. best.Rank
		comboRank.TextColor3 = best.Color
		comboNum.TextColor3 = best.Color
		comboNum.TextSize = 92
		TweenService:Create(comboNum, TweenInfo.new(0.12), { TextSize = 72 }):Play()
	end

	----------------------------------------------------------------
	-- refresh (10 Hz)
	----------------------------------------------------------------
	local lookKey = ""
	function Hud.Refresh()
		local d = Store.Data
		local c = player.Character
		-- the HUD only shows in the world: hidden while the menus are open
		hud.Visible = d ~= nil and d.Created == true and not App.IsOpen()
		if not (d and c and hud.Visible) then
			return
		end
		local hp, mhp = c:GetAttribute("HP") or 0, c:GetAttribute("MaxHP") or 1
		local en, men = c:GetAttribute("EN") or 0, c:GetAttribute("MaxEN") or 1
		hpBar:Set(hp / mhp, "HP " .. math.floor(hp) .. " / " .. math.floor(mhp))
		hpBar:SetColor(hp / mhp < 0.3 and C.Red or C.Green)
		enBar:Set(en / men, "KI " .. math.floor(en) .. " / " .. math.floor(men))
		xpBar:Set(d.XP / math.max(1, d.XPNext), Kit.Fmt(d.XP) .. " / " .. Kit.Fmt(d.XPNext) .. " XP")
		lvlLbl.Text = "LV " .. d.Level
		local race = Config.Races[d.Race]
		nameLbl.Text = string.upper(d.Name or "?")
		nameLbl.TextColor3 = race and Config.Rarities[race.Rarity].Color or C.Text
		local tf = c:GetAttribute("Transform")
		formLbl.Text = (tf and tf ~= "") and ("FORM: " .. string.upper(tf)) or ("POWER " .. Kit.Fmt(d.Power) .. "  " .. string.upper(race and race.Name or d.Race))
		goldLbl.Text = Kit.Fmt(d.Gold)
		gemLbl.Text = Kit.Fmt(d.Gems or 0)
		local key = d.Race .. tostring(tf)
		for _, f in ipairs(Config.AppearanceFields) do
			key ..= "," .. tostring((d.Look or {})[f[1]])
		end
		if key ~= lookKey then
			lookKey = key
			portrait:Set(d.Look or {}, d.Race, d.Transform or 0)
		end
		-- badges: stat points, unspent race spins, daily reward
		local daily = d.Daily and d.Daily.CanClaim
		railTiles.Character:SetBadge(d.StatPoints > 0 and d.StatPoints or nil)
		railTiles.Shop:SetBadge(nil)
		railTiles.Inventory:SetBadge(nil)
		railTiles.Abilities:SetBadge(nil)
		menuBadge.Visible = d.StatPoints > 0 or daily == true
		for i, slot in ipairs(Slots) do
			local id = Hud.SlotAbility(i)
			local ab = id and Config.Abilities[id]
			slot.Name.Text = ab and string.upper(ab.Name) or "EMPTY"
			slot.Name.TextColor3 = ab and C.Text or C.Dim
			slot.Cost.Text = ab and (math.floor(ab.Cost) .. " KI") or ""
			local iconKey = ab and (ab.Category or "Bolt") or "Lock"
			if iconKey ~= slot.IconKey then
				slot.IconKey = iconKey
				Kit.Clear(slot.Icon)
				Icons.Draw(slot.Icon, iconKey, { Size = UDim2.fromScale(1, 1) }, ab and ab.Color or C.Dim)
			end
			slot.Inner.BackgroundTransparency = (ab and en < ab.Cost) and 0.5 or 0
			local cd = id and Cooldowns[id]
			if cd and clock() < cd.Start + cd.Duration then
				local left = cd.Start + cd.Duration - clock()
				slot.Cd.Size = UDim2.fromScale(1, left / cd.Duration)
				slot.CdTxt.Text = string.format("%.1f", left)
			else
				slot.Cd.Size = UDim2.fromScale(1, 0)
				slot.CdTxt.Text = ""
			end
		end
		comboFrame.Visible = clock() < comboUntil
		drawParty(d)
		-- boss bar: nearest living boss in view
		local r = W.myRoot()
		local best, bd = nil, 90
		if r then
			for m, st in pairs(W.Render.State) do
				if m:GetAttribute("Boss") and (m:GetAttribute("HP") or 0) > 0 then
					local dist = (st.root.Position - r.Position).Magnitude
					if dist < bd then
						best, bd = m, dist
					end
				end
			end
		end
		bossPanel.Visible = best ~= nil
		if best then
			bossName.Text = string.upper((best:GetAttribute("Name") or "?") .. "  LV " .. (best:GetAttribute("Level") or "?")) .. (best:GetAttribute("Enraged") and "  [ENRAGED]" or "")
			bossBar:Set((best:GetAttribute("HP") or 0) / (best:GetAttribute("MaxHP") or 1))
		end
	end

	task.spawn(function()
		while true do
			task.wait(0.1)
			local ok, err = pcall(Hud.Refresh)
			if not ok then
				warn("[AMRPG] HUD: " .. tostring(err))
			end
		end
	end)
end

return Hud
