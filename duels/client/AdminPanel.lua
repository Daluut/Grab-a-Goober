--[[
	ADMIN PANEL  (StarterPlayerScripts.Duels.AdminPanel)   test every monetised thing without spending Robux
	Only shown to admins (the server sets the player attribute "Admin": Duels.Admin decides who, and checks
	again on every request, so this screen gives nobody else anything). Open it with the ADMIN button (top
	right) or F8. Everything changes YOUR OWN profile only.
	  COINS    add or take Clash Coins
	  ITEMS    every cosmetic: GIVE / TAKE one, GIVE ALL, TAKE ALL (press twice)
	  ROBUX    a TEST BUY for every Robux product (coin packs, Robux exclusives, bundles, season premium) by its
	           Key, ids or not: the server runs the real grant (Duels.Purchases.Simulate). SHOP TEST MODE lists
	           every product in the ROBUX STORE (id or not) and makes its BUY a test buy.
	  PASSES   every game pass and the club: ON / OFF
	  SEASON   SEASON TEST (Studio only: runs the season now), +SEASON XP, PREMIUM ON / OFF, RESET
	  REVIEW   players several others reported: read the reports and each match's short log, then clear them or ban
	  FEEDBACK what players wrote on the FEEDBACK screen, newest first (Duels.Feedback)
	  STATS    today in numbers, every server together: modes, fighters, maps, funnels (Duels.Insights; read only)
	AdminPanel.Build(playerGui, net, shop)   AdminPanel.Apply(profile)   AdminPanel.Open(on)   AdminPanel.Page(name)
	AdminPanel.Result(t)   AdminPanel.Rows() (tests: the buttons of the open page)
]]
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UISound = require(script.Parent:WaitForChild("UISound"))

local AdminPanel = { Data = nil, Shown = false, Current = "Coins" }
local C = Kit.C
local COS = DuelConfig.Cosmetics
local PRODUCTS = DuelConfig.Products
local SLATE = Color3.fromRGB(88, 84, 122)
local GREEN = Color3.fromRGB(64, 186, 84)
local PURPLE = Color3.fromRGB(150, 90, 236)
local PAGES = { "Coins", "Items", "Robux", "Passes", "Season", "Review", "Feedback", "Stats" }
local ui = {}
local net, shop

local function stroke(t)
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, t)
	return t
end

local function button(parent, name, label, props, color)
	local b = Kit.make("TextButton", { Name = name, Text = "", BackgroundColor3 = color or SLATE, AutoButtonColor = true }, parent)
	for k, v in pairs(props) do
		b[k] = v
	end
	Kit.make("UIStroke", { Color = C.Ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	stroke(Kit.text(b, { Name = "Label", Text = label, Position = UDim2.fromScale(0.05, 0.15), Size = UDim2.fromScale(0.9, 0.7) }))
	return b
end

local function send(action, a, b)
	if net then
		net:FireServer("Admin", action, a, b)
	end
	UISound.Play("Select")
end

-- every product the panel can test-buy: { Key, Name, Kind, Id }
function AdminPanel.Products()
	local out = {}
	for _, c in ipairs(PRODUCTS.Coins) do
		table.insert(out, { Key = c.Key, Name = "+" .. c.Coins .. " COINS", Kind = "COIN PACK", Id = c.Id })
	end
	for _, it in ipairs(DuelConfig.Shop.Items) do
		if it.Robux then
			table.insert(out, { Key = it.Robux.Key, Name = it.Name, Kind = "EXCLUSIVE", Id = it.Robux.Id, Item = it.Id })
		end
	end
	for _, b in ipairs(PRODUCTS.Bundles or {}) do
		table.insert(out, { Key = b.Key, Name = b.Name, Kind = "BUNDLE", Id = b.Id })
	end
	local sp = COS.Season.PremiumProduct
	table.insert(out, { Key = sp.Key, Name = COS.Season.Name .. " PREMIUM", Kind = "SEASON", Id = sp.Id })
	return out
end

-- ROWS: one line per thing on the open page (rebuilt when the page or the profile changes)
local function clearRows()
	for _, r in ipairs(ui.Rows) do
		r:Destroy()
	end
	ui.Rows, ui.Y = {}, 0
end

-- body: longer words under the line, wrapped (a player's message): the row grows with them
local function row(i, title, sub, buttons, body)
	local k = math.max(1, ui.Gui.AbsoluteSize.Y / 720) -- (rows are drawn for 720 lines: bigger on a bigger screen)
	local function px(n)
		return math.floor(n * k + 0.5)
	end
	local tall = px(34)
	if body then
		local across = math.max(24, math.floor((ui.List.AbsoluteSize.X - px(36)) / px(9))) -- (letters on a line, at size 15)
		tall += math.ceil(utf8.len(body) / across + 0.4) * px(18) + px(6)
	end
	local f = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = i % 2 == 0 and C.Coal or C.Navy, Position = UDim2.fromOffset(0, ui.Y), Size = UDim2.new(1, -12, 0, tall) }, ui.List)
	ui.Y += tall + px(4)
	if body then
		Kit.field(Kit.make("TextLabel", { Name = "Body", Text = body, BackgroundTransparency = 1, Font = Enum.Font.Arcade, TextSize = px(15), TextWrapped = true, TextColor3 = C.Paper, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(px(8), px(35)), Size = UDim2.new(1, -px(16), 1, -px(38)) }, f))
	end
	stroke(Kit.text(f, { Name = "Title", Text = title, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, px(8), 0, px(3)), Size = UDim2.new(#buttons > 2 and 0.42 or 0.6, -px(8), 0, px(16)) }))
	if sub then
		Kit.text(f, { Name = "Sub", Text = sub, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, px(8), 0, px(20)), Size = UDim2.new(#buttons > 2 and 0.42 or 0.6, -px(8), 0, px(12)) })
	end
	local x = 1
	for j = #buttons, 1, -1 do
		local spec = buttons[j]
		local w = spec.W or 0.14
		x -= w + 0.01
		local b = button(f, "Btn_" .. spec.Name, spec.Label, { Position = UDim2.new(x, 0, 0, px(4)), Size = UDim2.new(w, 0, 0, px(26)) }, spec.Color)
		b.Activated:Connect(spec.Fn)
	end
	table.insert(ui.Rows, f)
	return f
end

local armed = nil -- TAKE ALL / RESET need a second press
local function arm(name, fn)
	return function()
		if armed == name then
			armed = nil
			fn()
		else
			armed = name
			AdminPanel.Result({ Ok = false, Text = "PRESS AGAIN TO CONFIRM" })
			AdminPanel.Refresh()
		end
	end
end

local BUILD = {}

function BUILD.Coins(d)
	row(1, "CLASH COINS: " .. (d and d.Coins or "..."), "ADDED TO YOUR OWN PROFILE, LOGGED AS ADMIN", {})
	local i = 2
	for _, n in ipairs({ 100, 1000, 10000, 100000 }) do
		row(i, "+" .. n .. " COINS", nil, { { Name = "ADD", Label = "ADD", Color = GREEN, Fn = function()
			send("Coins", n)
		end } })
		i += 1
	end
	row(i, "-1000 COINS", nil, { { Name = "TAKE", Label = "TAKE", Color = C.Red, Fn = function()
		send("Coins", -1000)
	end } })
	row(i + 1, "COINS TO 0", "TEST WHAT A PLAYER WITH NO COINS SEES", { { Name = "ZERO", Label = "ZERO", Color = C.Red, Fn = arm("Zero", function()
		send("Coins", -math.min((AdminPanel.Data and AdminPanel.Data.Coins) or 0, DuelConfig.AdminCoinsMax))
	end) } })
end

function BUILD.Items(d)
	local owned = d and d.Owned or {}
	row(1, "EVERY COSMETIC", #DuelConfig.Shop.Items .. " ITEMS", {
		{ Name = "GIVEALL", Label = "GIVE ALL", Color = GREEN, W = 0.16, Fn = function()
			send("GiveAll")
		end },
		{ Name = "TAKEALL", Label = armed == "TakeAll" and "SURE?" or "TAKE ALL", Color = C.Red, W = 0.16, Fn = arm("TakeAll", function()
			send("TakeAll")
		end) },
	})
	for i, it in ipairs(DuelConfig.Shop.Items) do
		local kind = COS.Kinds[it.Kind]
		local mine = owned[it.Id] == true
		local how = it.Robux and "ROBUX EXCLUSIVE" or it.Price and (it.Price .. " COINS") or string.upper(it.Source or "")
		row(i + 1, it.Name, (kind and kind.Label or it.Kind) .. "  /  " .. how, {
			mine and { Name = "TAKE", Label = "TAKE", Color = C.Red, Fn = function()
				send("Take", it.Id)
			end } or { Name = "GIVE", Label = "GIVE", Color = GREEN, Fn = function()
				send("Give", it.Id)
			end },
		})
	end
end

function BUILD.Robux(d)
	local on = shop and shop.Test == true
	row(1, "SHOP TEST MODE: " .. (on and "ON" or "OFF"), "ROBUX STORE LISTS EVERYTHING; BUY = A FREE TEST BUY", {
		{ Name = "TESTMODE", Label = on and "TURN OFF" or "TURN ON", Color = on and C.Red or PURPLE, W = 0.18, Fn = function()
			if shop then
				shop.SetTest(not shop.Test)
			end
			UISound.Play("Select")
			AdminPanel.Refresh()
		end },
	})
	for i, p in ipairs(AdminPanel.Products()) do
		local ready = (tonumber(p.Id) or 0) > 0
		local mine = p.Item and d and d.Owned and d.Owned[p.Item]
		row(i + 1, p.Name, p.Kind .. "  /  " .. (ready and ("ID " .. p.Id) or "ID 0: NOT CREATED YET") .. (mine and "  /  OWNED" or ""), {
			{ Name = "BUY", Label = "TEST BUY", Color = PURPLE, W = 0.18, Fn = function()
				send("Product", p.Key)
			end },
		})
	end
end

function BUILD.Passes(d)
	local passes = d and d.Passes or {}
	local list = {}
	for _, p in ipairs(PRODUCTS.Passes) do
		table.insert(list, { Key = p.Key, Name = p.Name, On = passes[p.Key] == true, Id = p.Id })
	end
	table.insert(list, { Key = "Club", Name = COS.Club.Name, On = d and d.Club and d.Club.Active == true, Id = COS.Club.Id })
	for i, p in ipairs(list) do
		local id = p.Key == "Club" and (p.Id ~= "" and p.Id or "NOT CREATED YET") or ((tonumber(p.Id) or 0) > 0 and ("ID " .. p.Id) or "ID 0: NOT CREATED YET")
		row(i, p.Name .. ": " .. (p.On and "ON" or "OFF"), (p.Key == "Club" and "SUBSCRIPTION  /  " or "GAME PASS  /  ") .. id, {
			{ Name = "ON", Label = "ON", Color = p.On and C.Gold or GREEN, Fn = function()
				send("Pass", p.Key, true)
			end },
			{ Name = "OFF", Label = "OFF", Color = p.On and C.Red or SLATE, Fn = function()
				send("Pass", p.Key, false)
			end },
		})
	end
end

function BUILD.Season(d)
	local active = COS.SeasonActive(os.time())
	local s = d and d.Season or {}
	row(1, "SEASON: " .. (active and "RUNNING" or "OFF"), "SEASON TEST RUNS IT NOW (STUDIO ONLY, NOT SAVED IN THE GAME)", {
		{ Name = "SEASONON", Label = "TEST ON", Color = GREEN, Fn = function()
			send("SeasonTest", true)
		end },
		{ Name = "SEASONOFF", Label = "OFF", Color = C.Red, Fn = function()
			send("SeasonTest", false)
		end },
	})
	row(2, "SEASON XP: " .. tostring(s.Xp or 0) .. "  /  LEVEL " .. (COS.SeasonLevel(s.Xp or 0) or 0), nil, {
		{ Name = "XP1", Label = "+1000", Color = GREEN, Fn = function()
			send("SeasonXp", 1000)
		end },
		{ Name = "XP10", Label = "+10000", Color = GREEN, Fn = function()
			send("SeasonXp", 10000)
		end },
	})
	row(3, "PREMIUM TRACK: " .. (s.Premium and "ON" or "OFF"), "OR TEST-BUY IT ON THE ROBUX PAGE", {
		{ Name = "PREMON", Label = "ON", Color = GREEN, Fn = function()
			send("SeasonPremium", true)
		end },
		{ Name = "PREMOFF", Label = "OFF", Color = C.Red, Fn = function()
			send("SeasonPremium", false)
		end },
	})
	row(4, "RESET MY SEASON", "XP, CLAIMS AND PREMIUM BACK TO NOTHING", {
		{ Name = "RESET", Label = armed == "Reset" and "SURE?" or "RESET", Color = C.Red, Fn = arm("Reset", function()
			send("SeasonReset")
		end) },
	})
end

-- REVIEW: { List } or { Case } from the server (Duels.Reports)
local FairConfig = require(RS.Duels:WaitForChild("FairConfig"))
function BUILD.Review()
	local r = AdminPanel.Reviews or {}
	if not r.Case then
		row(1, "REPORTED PLAYERS: " .. (r.List and #r.List or "-"), FairConfig.ReviewFrom .. " DIFFERENT PLAYERS REPORTED THEM. NOTHING HAPPENS UNTIL YOU DECIDE", { { Name = "LOAD", Label = "LOAD", Color = GREEN, Fn = function()
			send("ReviewList")
		end } })
		for i, e in ipairs(r.List or {}) do
			row(i + 1, tostring(e.Name), "REPORTED BY " .. tostring(e.Count) .. " PLAYERS  /  ID " .. tostring(e.Id), { { Name = "OPEN", Label = "OPEN", Color = PURPLE, Fn = function()
				send("ReviewOpen", e.Id)
			end } })
		end
		return
	end
	local c = r.Case
	row(1, tostring(c.Name) .. "  /  ID " .. tostring(c.Id), tostring(c.Reporters) .. " DIFFERENT PLAYERS, " .. #c.List .. " REPORTS", {
		{ Name = "BACK", Label = "BACK", Fn = function()
			AdminPanel.Reviews = { List = AdminPanel.Reviews.List }
			AdminPanel.Refresh()
		end },
		{ Name = "CLEAR", Label = "NOTHING WRONG", Color = GREEN, W = 0.22, Fn = function()
			send("ReviewClear", c.Id)
		end },
	})
	local bans = {}
	for _, days in ipairs(FairConfig.BanDays) do
		local key = "Ban" .. days
		table.insert(bans, { Name = "BAN" .. (days == -1 and "ALWAYS" or days), Label = armed == key and "SURE?" or (days == -1 and "FOR GOOD" or days .. (days == 1 and " DAY" or " DAYS")), Color = C.Red, W = 0.11, Fn = arm(key, function()
			send("ReviewBan", c.Id, days)
		end) })
	end
	table.insert(bans, { Name = "UNBAN", Label = "LIFT BAN", Color = GREEN, W = 0.11, Fn = function()
		send("ReviewUnban", c.Id)
	end })
	row(2, "BAN", "THEY SEE: UNFAIR PLAY IN ONLINE MATCHES", bans)
	for i = #c.List, 1, -1 do
		local e = c.List[i]
		local l = type(e.Log) == "table" and e.Log or {}
		row(#ui.Rows + 1, string.upper(tostring(e.Cat)) .. "  " .. tostring(e.Mode) .. (e.Note ~= "" and ("  \"" .. tostring(e.Note) .. "\"") or ""), string.format("INPUTS/S %s   AWAY %s   STILL ROUNDS %s   DAMAGE %s   FOUGHT %s S%s", tostring(l.PerSecond), tostring(l.Afk), tostring(l.Still), tostring(l.Damage), tostring(l.Seconds), l.Left and "   LEFT" or ""), {})
	end
end

function AdminPanel.Review(t)
	if type(t) == "table" then
		AdminPanel.Reviews = { List = t.List or (AdminPanel.Reviews and AdminPanel.Reviews.List), Case = t.Case }
		if AdminPanel.Current == "Review" then
			AdminPanel.Refresh()
		end
	end
end

-- STATS: today's numbers from the server (Duels.Insights): read only. MODE picks whose fighters are shown
local AnalyticsConfig = require(RS.Duels:WaitForChild("AnalyticsConfig"))
local FUNNELS = { { "Onboarding", "FIRST VISIT" }, { "Tutorial", "TUTORIAL" }, { "Match", "ONLINE MATCH" }, { "Shop", "SHOP" }, { "Robux", "ROBUX PURCHASES" }, { "Group", "GROUP JOIN" } }
local STAT_MODES = { "All", "Casual1", "Casual2", "Ranked1", "Ranked2", "Cpu", "Arcade", "Private", "Training" }
AdminPanel.StatsMode = "All"

local function percent(a, b)
	return b > 0 and math.floor(a / b * 100 + 0.5) or 0
end

-- a line with a bar: part = how much of it is filled (0..1)
local function bar(title, value, part, color)
	local f = row(#ui.Rows + 1, title, nil, {})
	local track = Kit.make("Frame", { Name = "Track", BackgroundColor3 = C.Ink, BorderSizePixel = 0, Position = UDim2.fromScale(0.42, 0.28), Size = UDim2.fromScale(0.36, 0.44) }, f)
	Kit.make("Frame", { Name = "Fill", BackgroundColor3 = color or C.Gold, BorderSizePixel = 0, Size = UDim2.fromScale(math.clamp(part, 0, 1), 1) }, track)
	f.Title.Size = UDim2.new(0.4, -8, 0.5, 0)
	f.Title.Position = UDim2.new(0, 8, 0.25, 0)
	stroke(Kit.text(f, { Name = "Value", Text = value, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.79, 0.25), Size = UDim2.fromScale(0.2, 0.5) }))
end

-- the totals of one kind: "P/Casual1/KAGE" -> sums by the last part (mode "All" = every mode)
local function sums(today, kind, mode)
	local out, all = {}, 0
	for key, n in pairs(today) do
		local parts = string.split(key, "/")
		if parts[1] == kind and type(n) == "number" and (not parts[3] or mode == nil or mode == "All" or parts[2] == mode) then
			local name = parts[#parts]
			out[name] = (out[name] or 0) + n
			all += n
		end
	end
	local list = {}
	for name, n in pairs(out) do
		table.insert(list, { Name = name, N = n })
	end
	table.sort(list, function(a, b)
		return a.N > b.N or (a.N == b.N and a.Name < b.Name)
	end)
	return list, all, out
end

local function head(title, sub)
	row(#ui.Rows + 1, title, sub, {}).Title.TextColor3 = C.Gold
end

function BUILD.Stats()
	local s = AdminPanel.Stats
	local live = s and s.Server or {}
	row(1, s and string.format("NOW ON THIS SERVER: %d PLAYERS, %d MATCHES, %d IN LINE", live.Players or 0, live.Matches or 0, live.Queue or 0) or "TODAY'S NUMBERS", s and (s.Shared and "BELOW: TODAY, EVERY SERVER TOGETHER (UTC DAY)" or "THE SHARED NUMBERS ARE NOT ANSWERING: ONLY THIS SERVER IS SHOWN") or "READ ONLY, A MINUTE OLD AT MOST", {
		{ Name = "LOAD", Label = s and "RELOAD" or "LOAD", Color = GREEN, Fn = function()
			AdminPanel.AskedAt = os.clock()
			send("Stats")
		end },
	})
	if not s then
		return
	end
	local today = type(s.Today) == "table" and s.Today or {}
	local modes, matches = sums(today, "G")
	head("MODES: " .. matches .. " MATCHES", "SHARE OF ALL MATCHES")
	local _, _, wait = sums(today, "Q")
	local _, _, found = sums(today, "q")
	for _, m in ipairs(modes) do
		bar(m.Name:upper(), percent(m.N, matches) .. "%", m.N / matches, C.Cyan)
	end
	for _, name in ipairs({ "Casual1", "Casual2", "Ranked1", "Ranked2" }) do
		if (found[name] or 0) > 0 then
			row(#ui.Rows + 1, name:upper() .. ": " .. math.floor((wait[name] or 0) / found[name] + 0.5) .. " S IN LINE ON AVERAGE", nil, {})
		end
	end
	local picks, picked = sums(today, "P", AdminPanel.StatsMode)
	local _, _, played = sums(today, "N", AdminPanel.StatsMode)
	local _, _, won = sums(today, "W", AdminPanel.StatsMode)
	row(#ui.Rows + 1, "FIGHTERS: " .. AdminPanel.StatsMode:upper(), "PICKED % AND WON %, MOST PICKED FIRST", { { Name = "MODE", Label = "MODE", Color = PURPLE, Fn = function()
		local i = table.find(STAT_MODES, AdminPanel.StatsMode) or 0
		AdminPanel.StatsMode = STAT_MODES[i % #STAT_MODES + 1]
		UISound.Play("Select")
		AdminPanel.Refresh()
	end } }).Title.TextColor3 = C.Gold
	for _, p in ipairs(picks) do
		bar(p.Name, percent(p.N, picked) .. "% / " .. ((played[p.Name] or 0) > 0 and percent(won[p.Name] or 0, played[p.Name]) .. "% W" or "-"), p.N / picks[1].N, C.Gold)
	end
	local maps, seen = sums(today, "M")
	head("MAPS", "SHARE OF ALL MATCHES")
	for _, m in ipairs(maps) do
		bar(m.Name:upper(), percent(m.N, seen) .. "%", m.N / maps[1].N, C.Cyan)
	end
	for _, f in ipairs(FUNNELS) do
		local steps = AnalyticsConfig.Funnels[f[1]].Steps
		local first = tonumber(today["F/" .. f[1] .. "/1"]) or 0
		head(f[2] .. ": " .. first .. " STARTED", "HOW MANY OF THEM GOT TO EACH STEP TODAY")
		for i = 2, #steps do
			local n = tonumber(today["F/" .. f[1] .. "/" .. i]) or 0
			if first > 0 then
				bar(i .. " " .. steps[i]:gsub("(%l)(%u)", "%1 %2"):upper(), percent(n, first) .. "%", n / first, GREEN)
			end
		end
	end
	head("LEFT, REPORTED, PENALTIES", "TODAY")
	for _, k in ipairs({ { "L", "LEFT A MATCH: " }, { "R", "REPORTS: " }, { "X", "PENALTY: " } }) do
		local list, all = sums(today, k[1])
		for _, e in ipairs(list) do
			bar(k[2] .. e.Name:upper(), tostring(e.N), e.N / all, C.Red)
		end
	end
end

function AdminPanel.StatsData(t)
	if type(t) == "table" then
		AdminPanel.Stats = t
		if AdminPanel.Current == "Stats" and AdminPanel.Shown then
			AdminPanel.Refresh()
		end
	end
end

-- FEEDBACK: pages of messages from the server (Duels.Feedback), newest first
local function ago(t)
	local s = math.max(0, os.time() - (tonumber(t) or 0))
	if s < 3600 then
		return math.floor(s / 60) .. " MIN AGO"
	elseif s < 86400 then
		return math.floor(s / 3600) .. " H AGO"
	end
	return math.floor(s / 86400) .. " D AGO"
end

function BUILD.Feedback()
	local r = AdminPanel.Messages or {}
	local list = r.List or {}
	row(1, "MESSAGES: " .. (r.List and #list .. (r.More and "+" or "") or "-"), "NEWEST FIRST  /  RATINGS: ROBLOX CREATOR DASHBOARD", { { Name = "LOAD", Label = r.List and "RELOAD" or "LOAD", Color = GREEN, Fn = function()
		send("FeedbackList")
	end } })
	for i, e in ipairs(list) do
		local key = "Del" .. tostring(e.Id)
		local kind = tostring(e.Kind)
		for _, k in ipairs(DuelConfig.Feedback.Kinds) do
			kind = k.Id == e.Kind and k.Name or kind
		end
		row(i + 1, kind .. "  /  " .. tostring(e.Name), ago(e.T) .. (e.Level and "  /  LEVEL " .. tostring(e.Level) or "") .. "  /  ID " .. tostring(e.By), { { Name = "DELETE", Label = armed == key and "SURE?" or "DELETE", Color = C.Red, Fn = arm(key, function()
			send("FeedbackDelete", e.Id)
		end) } }, tostring(e.Text))
	end
	if r.More then
		row(#list + 2, "OLDER MESSAGES", nil, { { Name = "OLDER", Label = "OLDER", Color = PURPLE, Fn = function()
			send("FeedbackList", r.Before)
		end } })
	end
end

function AdminPanel.Feedback(t)
	if type(t) ~= "table" then
		return
	end
	local r = AdminPanel.Messages or {}
	if t.Gone then
		for i, e in ipairs(r.List or {}) do
			if e.Id == t.Gone then
				table.remove(r.List, i)
				break
			end
		end
	elseif type(t.List) == "table" then
		if t.From and r.List then -- (an older page goes under what is there; pressed twice, it comes once)
			local have = {}
			for _, e in ipairs(r.List) do
				have[e.Id] = true
			end
			for _, e in ipairs(t.List) do
				if not have[e.Id] then
					table.insert(r.List, e)
				end
			end
			r.Before, r.More = t.Before, t.More
		else
			r = t
		end
	end
	AdminPanel.Messages = r
	if AdminPanel.Current == "Feedback" then
		AdminPanel.Refresh()
	end
end

function AdminPanel.Refresh()
	if not ui.Box then
		return
	end
	for _, name in ipairs(PAGES) do
		local b = ui.Tabs[name]
		b.BackgroundColor3 = name == AdminPanel.Current and C.Gold or SLATE
	end
	clearRows()
	BUILD[AdminPanel.Current](AdminPanel.Data)
	ui.List.CanvasSize = UDim2.fromOffset(0, ui.Y + 8)
end

function AdminPanel.Page(name)
	if BUILD[name] then
		AdminPanel.Current = name
		armed = nil
		ui.List.CanvasPosition = Vector2.zero
		AdminPanel.Refresh()
	end
end

function AdminPanel.Rows()
	return ui.Rows
end

function AdminPanel.Apply(t)
	if type(t) == "table" then
		AdminPanel.Data = t
		if AdminPanel.Shown then
			AdminPanel.Refresh()
		end
	end
end

function AdminPanel.Result(t)
	if type(t) == "table" and ui.Note then
		ui.Note.Text = string.upper(tostring(t.Text or ""))
		ui.Note.TextColor3 = t.Ok and GREEN or C.Red
	end
end

function AdminPanel.Open(on)
	if on == nil then
		on = not AdminPanel.Shown
	end
	AdminPanel.Shown = on and Players.LocalPlayer:GetAttribute("Admin") == true
	if ui.Box then
		ui.Box.Visible = AdminPanel.Shown
		if AdminPanel.Shown then
			ui.Note.Text = ""
			AdminPanel.Refresh()
		end
	end
end

-- the season dates the server runs with in a SEASON TEST (workspace attributes): this client follows them
local function followSeason()
	local a, b = workspace:GetAttribute("SeasonTestStart"), workspace:GetAttribute("SeasonTestEnd")
	if type(a) == "number" and type(b) == "number" then
		COS.Season.StartsAt, COS.Season.EndsAt = a, b
	end
end

function AdminPanel.Build(pg, remote, shopScreen)
	net, shop = remote, shopScreen
	followSeason()
	workspace:GetAttributeChangedSignal("SeasonTestEnd"):Connect(function()
		followSeason()
		AdminPanel.Refresh()
	end)
	local old = pg:FindFirstChild("DuelAdmin")
	if old then
		old:Destroy()
	end
	local gui = Kit.make("ScreenGui", { Name = "DuelAdmin", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 30 }, pg)
	Kit.Whole(gui)
	ui.Gui = gui
	local me = Players.LocalPlayer
	ui.Open = button(gui, "Btn_ADMIN", "ADMIN", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(64, 22), Visible = false }, C.Coal)
	ui.Open.Activated:Connect(function()
		AdminPanel.Open()
	end)
	-- a phone's corner holds BACK: there the admin button is in the top row of SETTINGS (not on its CONTROLS tab)
	local function seat(screen, tab)
		local phone = Kit.Compact()
		ui.Open.AnchorPoint = phone and Vector2.new(0.5, 0) or Vector2.new(1, 0)
		ui.Open.Position = phone and UDim2.new(0.62, 0, 0, 4) or UDim2.new(1, -6, 0, 4)
		ui.Open.Size = phone and UDim2.fromOffset(120, 48) or UDim2.fromOffset(64, 22)
		ui.Open.Visible = me:GetAttribute("Admin") == true and (not phone or (screen == "Settings" and tab ~= "controls"))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		seat()
	end)
	seat()
	AdminPanel.Seat = function(screen, tab)
		seat(screen, tab)
		if AdminPanel.Shown and AdminPanel.Current == "Stats" and AdminPanel.Stats and me:GetAttribute("Admin") == true and os.clock() - (AdminPanel.AskedAt or 0) >= 60 then
			AdminPanel.AskedAt = os.clock()
			net:FireServer("Admin", "Stats") -- (open: asked for again every minute)
		end
	end
	local function who()
		seat()
		if me:GetAttribute("Admin") ~= true then
			AdminPanel.Open(false)
		end
	end
	me:GetAttributeChangedSignal("Admin"):Connect(who)

	local box = Kit.panel(gui, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.8), BackgroundColor3 = C.Navy, Visible = false, ZIndex = 1 })
	ui.Box = box
	stroke(Kit.text(box, { Name = "Title", Text = "ADMIN TEST PANEL", TextColor3 = C.Gold, Position = UDim2.fromScale(0.03, 0.015), Size = UDim2.fromScale(0.6, 0.05), TextXAlignment = Enum.TextXAlignment.Left }))
	Kit.text(box, { Name = "Hint", Text = "YOUR OWN PROFILE ONLY  /  F8 OPENS AND CLOSES", TextColor3 = C.Dim, Position = UDim2.fromScale(0.03, 0.068), Size = UDim2.fromScale(0.7, 0.025), TextXAlignment = Enum.TextXAlignment.Left })
	local close = button(box, "Btn_CLOSE", "X", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.985, 0, 0.015, 0), Size = UDim2.fromScale(0.06, 0.06) }, C.Red)
	close.Activated:Connect(function()
		AdminPanel.Open(false)
	end)
	ui.Tabs = {}
	for i, name in ipairs(PAGES) do
		local b = button(box, "Tab_" .. name:upper(), name:upper(), { Position = UDim2.fromScale(0.03 + (i - 1) * 0.1181, 0.11), Size = UDim2.fromScale(0.1133, 0.06) }, SLATE)
		b.Activated:Connect(function()
			AdminPanel.Page(name)
		end)
		ui.Tabs[name] = b
	end
	ui.List = Kit.make("ScrollingFrame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromScale(0.03, 0.19), Size = UDim2.fromScale(0.94, 0.72), ScrollBarThickness = 8, CanvasSize = UDim2.fromOffset(0, 0) }, box)
	ui.Rows, ui.Y = {}, 0
	ui.Note = stroke(Kit.text(box, { Name = "Note", Text = "", TextColor3 = GREEN, Position = UDim2.fromScale(0.03, 0.93), Size = UDim2.fromScale(0.94, 0.04), TextXAlignment = Enum.TextXAlignment.Left }))
	who()
	UIS.InputBegan:Connect(function(io, processed)
		if not processed and io.KeyCode == Enum.KeyCode.F8 and me:GetAttribute("Admin") == true then
			AdminPanel.Open()
		end
	end)
	return AdminPanel
end

return AdminPanel
