--[[
	PARTY SCREEN  (StarterPlayerScripts.Duels.PartyScreen)   play with friends: 1V1 or 2V2  (PLAY > PARTY)
	Not in a party: CREATE PARTY, or type a friend's code and JOIN.
	In a party: the CODE to share, INVITE FRIENDS (Roblox's own invite prompt, when this player may send one;
	its launch data brings the friend to this server and party), the two sides with two
	seats each, the players on this server with an INVITE button, and what the party is for: CASUAL 2V2, RANKED 2V2 (one or two friends
	go online together, FIND MATCH) or PRIVATE MATCH (the leader's MODE / STAGE / START; an empty 2V2 seat is a CPU
	fighter, and says CPU). Everything here is a request: the server (Duels.Party)
	decides and sends the party back (Net "Party" snapshot | false), and "PartyNote" lines become toasts.
	A friend's invite (Net "PartyInvite") pops up over menus and fights with JOIN / DECLINE (PartyScreen.Invite).

	PartyScreen.Build(router, stage, net) -> screen    PartyScreen.Apply(snapshot | false)
	PartyScreen.Invite(gui, t)   PartyScreen.State -> the snapshot (nil: not in a party)
	PartyScreen.Problem(snapshot) -> why START cannot go yet (nil = it can)
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local Maps = require(RS.Duels:WaitForChild("Maps"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local NameTag = require(script.Parent:WaitForChild("NameTag"))
local UISound = require(script.Parent:WaitForChild("UISound"))
local FighterArt = require(script.Parent:WaitForChild("FighterArt"))

local PartyScreen = { State = nil }
local C = Kit.C
local SIDE = { C.Red, C.Blue }
local BLACK = C.Coal
local VIOLET = C.Plum
local LIST_ROWS = 6
local ui = {}
local router, net

local function me()
	return Players.LocalPlayer
end

local function button(parent, name, label, pos, size, color)
	local b = Kit.make("TextButton", { Name = "Btn_" .. name, Text = "", AutoButtonColor = true, BackgroundColor3 = color or C.Plum, Position = pos, Size = size }, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = VIOLET, Thickness = 1 }, b)
	Kit.text(b, { Name = "Label", Text = label, TextColor3 = Kit.Theme.On(b.BackgroundColor3), Position = UDim2.fromScale(0.06, 0.22), Size = UDim2.fromScale(0.88, 0.56) })
	return b
end

local function send(...)
	if net then
		net:FireServer(...)
	end
end

local function count(snap, team)
	local n = 0
	for _, m in ipairs(snap.Members) do
		if m.Team == team then
			n += 1
		end
	end
	return n
end

function PartyScreen.Problem(snap)
	if not snap then
		return "NOT IN A PARTY"
	end
	if snap.Plan ~= "Private" then
		return #snap.Members > 2 and "ONLINE 2V2: TWO FRIENDS AT MOST" or nil
	end
	local n1, n2 = count(snap, 1), count(snap, 2)
	if #snap.Members < DuelConfig.Party.MinPlayers then
		return "INVITE A FRIEND FIRST"
	end
	if snap.Mode == "1v1" and not (n1 == 1 and n2 == 1 and #snap.Members == 2) then
		return "1V1: ONE PLAYER ON EACH SIDE"
	end
	if n1 > 2 or n2 > 2 then
		return "TWO PLAYERS A SIDE AT MOST"
	end
	return nil
end

local function isHost(snap)
	local p = me()
	return snap ~= nil and p ~= nil and snap.Host == p.UserId
end

local function mapName(id)
	if id == "Random" or not Maps.Valid(id) then
		return "RANDOM"
	end
	return Maps.Get(id).Name or id
end

-- one seat card: face, name, fighter, HOST tag; empty = OPEN (1V1) or CPU (2V2)
local function makeSeat(parent, team, i)
	local y = 0.2 + (i - 1) * 0.36
	local s = Kit.make("Frame", { Name = "Seat" .. i, BackgroundColor3 = BLACK, BackgroundTransparency = 0.1, Position = UDim2.fromScale(0.04, y), Size = UDim2.fromScale(0.92, 0.32) }, parent)
	Kit.make("UIStroke", { Name = "Edge", Color = SIDE[team], Thickness = 1, Transparency = 0.55 }, s)
	Kit.make("Frame", { Name = "Bar", BackgroundColor3 = SIDE[team], BorderSizePixel = 0, Size = UDim2.fromScale(0.025, 1) }, s)
	local faceBox = Kit.make("Frame", { Name = "FaceBox", BackgroundColor3 = Kit.Theme.Tone.WoodDark, Position = UDim2.fromScale(0.06, 0.1), Size = UDim2.fromScale(0.26, 0.8) }, s)
	Kit.make("UIAspectRatioConstraint", { AspectRatio = 1 }, faceBox)
	local rec = FighterArt.Sprite(faceBox, 1, { Name = "Face", Size = UDim2.fromScale(1, 1) }, "face", team == 2)
	local who = Kit.text(s, { Name = "Who", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.36, 0.16), Size = UDim2.fromScale(0.6, 0.26) })
	local fighter = Kit.text(s, { Name = "Fighter", Text = "", TextColor3 = SIDE[team], TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.36, 0.52), Size = UDim2.fromScale(0.42, 0.2) })
	local host = Kit.text(s, { Name = "Host", Text = "LEADER", Visible = false, TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.7, 0.06), Size = UDim2.fromScale(0.26, 0.16) })
	local kick = button(s, "KICK", "REMOVE", UDim2.fromScale(0.72, 0.56), UDim2.fromScale(0.25, 0.3), C.Red)
	kick.Visible = false
	return { Frame = s, Face = rec, FaceBox = faceBox, Who = who, Fighter = fighter, Host = host, Kick = kick }
end

local function refresh()
	if not ui.Box then
		return
	end
	local snap = PartyScreen.State
	ui.Out.Visible = snap == nil
	ui.In.Visible = snap ~= nil
	if not snap then
		return
	end
	local host = isHost(snap)
	ui.Code.Text = snap.Code
	local online = snap.Plan ~= "Private"
	ui.Title1.Text = online and "YOUR TEAM" or "RED SIDE"
	ui.Title2.Text = online and "THEIR TEAM" or "BLUE SIDE"
	for id, b in pairs(ui.Plans) do
		b.BackgroundColor3 = id == snap.Plan and C.Red or C.Plum
		b.Label.TextColor3 = id == snap.Plan and C.Paper or (host and C.Paper or C.Dim)
	end
	-- the sides (online: the party is one team and the other one is found)
	local seated = { {}, {} }
	for _, m in ipairs(snap.Members) do
		if online then
			table.insert(seated[#seated[1] < 2 and 1 or 2], m)
		elseif m.Team == 1 or m.Team == 2 then
			table.insert(seated[m.Team], m)
		end
	end
	for team = 1, 2 do
		for i, seat in ipairs(ui.Seats[team]) do
			local m = seated[team][i]
			local shown = m ~= nil or online or snap.Mode == "2v2" or i == 1
			seat.Frame.Visible = shown
			seat.FaceBox.Visible = m ~= nil or snap.Mode == "2v2"
			seat.Host.Visible = m ~= nil and m.Host == true
			seat.Kick.Visible = host and m ~= nil and m.UserId ~= (me() and me().UserId)
			seat.UserId = m and m.UserId
			if m then
				local f = DuelConfig.Roster[m.Fighter or 1]
				FighterArt.Set(seat.Face, m.Fighter or 1)
				NameTag.Set(seat.Who, string.upper(tostring(m.Name)), NameTag.Is(m.UserId))
				seat.Who.TextColor3 = (me() and m.UserId == me().UserId) and C.Gold or C.Paper
				seat.Fighter.Text = f and f.Name or ""
			elseif online then
				NameTag.Set(seat.Who, team == 1 and "OPEN" or "RIVAL " .. i)
				seat.Who.TextColor3 = C.Dim
				seat.Fighter.Text = team == 1 and "FRIEND OR ONLINE" or "FOUND ONLINE"
				seat.FaceBox.Visible = false
			elseif snap.Mode == "2v2" then
				NameTag.Set(seat.Who, "CPU")
				seat.Who.TextColor3 = C.Dim
				seat.Fighter.Text = "FILLS THE EMPTY SEAT"
				seat.FaceBox.Visible = false
			else
				NameTag.Set(seat.Who, "OPEN")
				seat.Who.TextColor3 = C.Dim
				seat.Fighter.Text = "WAITING FOR A FRIEND"
			end
		end
	end
	ui.ModeTag.Text = (online or snap.Mode == "2v2") and "2V2" or "1V1"
	ui.Mode.Label.Text = "MODE: " .. (snap.Rules == "Knockout" and "KNOCKOUT" or ui.ModeTag.Text)
	ui.Start.Label.Text = online and "FIND MATCH" or "START MATCH"
	ui.Map.Label.Text = "STAGE: " .. mapName(snap.MapId)
	ui.Mode.Visible, ui.Map.Visible, ui.Start.Visible = host and not online, host and not online, host
	ui.Side.Visible = not online
	local why = PartyScreen.Problem(snap)
	ui.Start.BackgroundColor3 = why and C.Plum or C.Gold
	ui.Start.Label.TextColor3 = why and C.Dim or C.Ink
	ui.Status.Text = snap.InMatch and "THE PARTY IS IN A MATCH" or (why or (host and (online and "READY: PRESS FIND MATCH" or "READY: PRESS START") or "WAITING FOR THE LEADER"))
	ui.Status.TextColor3 = why and C.Dim or C.Gold
	if not online and snap.Mode == "2v2" and not why and not snap.InMatch then
		ui.Status.Text ..= "  (EMPTY SEATS: CPU)"
	end
	PartyScreen.RefreshList()
end

-- players on this server who are not in the party yet, each with INVITE
function PartyScreen.RefreshList()
	local snap = PartyScreen.State
	if not (ui.Rows and snap) then
		return
	end
	local inParty = {}
	for _, m in ipairs(snap.Members) do
		inParty[m.UserId] = true
	end
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if not inParty[p.UserId] then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.DisplayName < b.DisplayName
	end)
	for i, row in ipairs(ui.Rows) do
		local p = list[i]
		row.Frame.Visible = p ~= nil
		row.UserId = p and p.UserId
		if p then
			NameTag.Set(row.Who, string.upper(p.DisplayName), NameTag.Is(p))
		end
	end
	ui.NoOne.Visible = #list == 0
end

function PartyScreen.Apply(snap)
	local was = PartyScreen.State
	PartyScreen.State = type(snap) == "table" and snap or nil
	refresh()
	local main = router and router.Screens and router.Screens.Main
	if main and main.ShowParty then
		main:ShowParty(PartyScreen.State)
	end
	-- the party match ended (someone left it): back to the lobby
	if router and was and was.InMatch and PartyScreen.State and not PartyScreen.State.InMatch and router.Current == "Game" and (me():GetAttribute("MatchId") or 0) == 0 then
		router.Go("Party")
	end
end

-- Roblox's invite prompt, when this player may send one; the launch data names this party and server
local function canInvite()
	local ok, yes = pcall(function()
		return game:GetService("SocialService"):CanSendGameInviteAsync(me())
	end)
	return ok and yes == true
end

local function promptInvite()
	local snap = PartyScreen.State
	if not snap then
		return
	end
	pcall(function()
		local HttpService = game:GetService("HttpService")
		local opts = Instance.new("ExperienceInviteOptions")
		opts.PromptMessage = "Invite friends to your party"
		opts.LaunchData = HttpService:JSONEncode({ c = snap.Code, j = game.JobId })
		game:GetService("SocialService"):PromptGameInvite(me(), opts)
	end)
end

-- an invite from a player on this server: over any menu and over a fight, JOIN / DECLINE, gone after InviteTime.
-- Keys: Y / N, and on a gamepad in the menus the Y / B buttons. (gui is the DuelOver layer, so nothing covers it.)
function PartyScreen.InviteText(t)
	local plan = DuelConfig.Party.Plans[t.Plan] or "A PARTY"
	return string.upper(tostring(t.From or "A PLAYER")):sub(1, 24) .. " INVITED YOU TO " .. (t.Plan == "Private" and "A " or "") .. plan
end

function PartyScreen.Invite(gui, t)
	if type(t) ~= "table" or type(t.Code) ~= "string" or not gui then
		return
	end
	if PartyScreen.Asking then
		PartyScreen.Asking.Box:Destroy()
	end
	-- a slanted sheet at the top: who, what for, ACCEPT and DECLINE, and a bar that runs out with the invite
	local phone = Kit.Compact()
	local u = Kit.Theme.U
	local w, h = phone and 420 or 300, phone and 132 or 92
	local box = Kit.make("Frame", { Name = "PartyInvite", BackgroundTransparency = 1, AnchorPoint = Vector2.new(phone and 0.5 or 1, 0),
		Position = phone and UDim2.new(0.5, 0, 0, 6 * u) or UDim2.new(1, -16 * u, 0, 44 * u), Size = UDim2.fromOffset(w * u, h * u) }, gui)
	Kit.canvas(box, w, h)
	local function put(o, ...)
		return Kit.place(o, ...)
	end
	put(Kit.panel(box, { Name = "Plate" }), 0, 0, w, h)
	put(Kit.make("Frame", { Name = "Rule", BackgroundColor3 = C.Red }, box), 0, 0, w, 4)
	Kit.Theme.Slant(box, { Name = "Flag", Color = C.Red, Position = UDim2.fromScale(0, 4 / h), Size = UDim2.fromScale((phone and 60 or 44) / w, ((phone and 78 or 54) - 4) / h) })
	put(Kit.icon(box, "Select", C.Paper, { Name = "Icon" }), phone and 14 or 11, phone and 24 or 18, phone and 30 or 20, phone and 30 or 20)
	put(Kit.text(box, { Name = "Line", Text = PartyScreen.InviteText(t), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }), phone and 68 or 52, phone and 12 or 14, w - (phone and 76 or 60), phone and 62 or 36)
	local no = button(box, "DECLINE", phone and "DECLINE" or "DECLINE [N]", UDim2.new(), UDim2.new(), C.Plum)
	local yes = button(box, "JOIN", phone and "JOIN" or "JOIN [Y]", UDim2.new(), UDim2.new(), C.Gold)
	put(no, 8, h - (phone and 56 or 34), w / 2 - 12, phone and 48 or 24)
	put(yes, w / 2 + 4, h - (phone and 56 or 34), w / 2 - 12, phone and 48 or 24)
	for b, name in pairs({ [yes] = "Fight", [no] = "Back" }) do
		local bw, bh = w / 2 - 12, phone and 48 or 24
		Kit.canvas(b, bw, bh)
		put(Kit.icon(b, name, Kit.Theme.On(b.BackgroundColor3), { Name = "Icon" }), 8, (bh - (phone and 20 or 12)) / 2, phone and 20 or 12, phone and 20 or 12)
		put(b.Label, phone and 32 or 24, phone and 16 or 8, bw - (phone and 38 or 28), phone and 17 or 9)
	end
	local left = put(Kit.make("Frame", { Name = "Left", BackgroundColor3 = C.Gold }, box), 0, h - 4, w, 4)
	Kit.raise(box, 60) -- the words with it: a label left at 1 is drawn behind its own button
	local ends = os.clock() + DuelConfig.Party.InviteTime
	task.spawn(function()
		while box.Parent do
			left.Size = UDim2.fromScale(math.clamp((ends - os.clock()) / DuelConfig.Party.InviteTime, 0, 1), left.Size.Y.Scale)
			task.wait(0.1)
		end
	end)
	UISound.Play("Select")
	local ask = { Box = box, Code = t.Code }
	PartyScreen.Asking = ask
	local function shut()
		if PartyScreen.Asking == ask then
			PartyScreen.Asking = nil
		end
		if box.Parent then
			box:Destroy()
		end
	end
	function ask.Answer(ok)
		if PartyScreen.Asking ~= ask then
			return
		end
		send("PartyAnswer", t.Code, ok)
		shut()
		UISound.Play(ok and "Confirm" or "Back")
		if ok and router and router.Current ~= "Game" then
			router.Go("Party")
		elseif ok and router then
			router.Toast("JOINED. YOU MEET IN THE PARTY AFTER THIS MATCH", 4)
		end
	end
	yes.Activated:Connect(function()
		ask.Answer(true)
	end)
	no.Activated:Connect(function()
		ask.Answer(false)
	end)
	task.delay(DuelConfig.Party.InviteTime, shut)
	return box
end

-- Y / N on the keyboard; the pad's Y / B only in the menus (in a fight they are moves)
function PartyScreen.OnKey(k)
	local ask = PartyScreen.Asking
	if not ask then
		return false
	end
	local menus = router and router.Current ~= "Game"
	if k == Enum.KeyCode.Y or (menus and k == Enum.KeyCode.ButtonY) then
		ask.Answer(true)
		return true
	elseif k == Enum.KeyCode.N or (menus and k == Enum.KeyCode.ButtonB) then
		ask.Answer(false)
		return true
	end
	return false
end

function PartyScreen.Build(r, stage, remote)
	router, net = r, remote
	local box = Kit.page(stage, { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86) })
	ui.Box = box
	Kit.header(box, { Title = "PARTY", Icon = "Select", Sub = "ONLINE 2V2 TOGETHER, OR A PRIVATE MATCH", Aspect = (0.86 * 16) / (0.86 * 9) })

	-- NOT IN A PARTY: create, or join with a code
	local out = Kit.make("Frame", { Name = "Out", BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, 0.17), Size = UDim2.fromScale(0.92, 0.7) }, box)
	ui.Out = out
	local create = button(out, "CREATE", "CREATE PARTY", UDim2.fromScale(0.08, 0.12), UDim2.fromScale(0.38, 0.22), C.Gold)
	Kit.text(out, { Name = "CreateHelp", Text = "GET A CODE, THEN INVITE YOUR FRIENDS", TextColor3 = C.Dim, Position = UDim2.fromScale(0.08, 0.37), Size = UDim2.fromScale(0.38, 0.06) })
	Kit.text(out, { Name = "JoinTitle", Text = "HAVE A CODE?", TextColor3 = SIDE[1], Position = UDim2.fromScale(0.54, 0.06), Size = UDim2.fromScale(0.38, 0.07) })
	local field = Kit.make("TextBox", { Name = "CodeBox", Text = "", PlaceholderText = "CODE", ClearTextOnFocus = false, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = C.Paper, PlaceholderColor3 = C.Dim, BackgroundColor3 = BLACK, Position = UDim2.fromScale(0.54, 0.16), Size = UDim2.fromScale(0.24, 0.16) }, out)
	Kit.make("UIStroke", { Color = SIDE[1], Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, field)
	ui.CodeBox = field
	local join = button(out, "JOIN", "JOIN", UDim2.fromScale(0.8, 0.16), UDim2.fromScale(0.14, 0.16), C.Plum)
	Kit.text(out, { Name = "Rules", Text = "PLAY EACH OTHER, OR GO ONLINE TOGETHER IN CASUAL AND RANKED 2V2.  A PRIVATE MATCH IS FOR FUN: EMPTY 2V2 SEATS ARE CPU FIGHTERS, AND THERE ARE NO REWARDS.", TextColor3 = C.Dim, TextWrapped = true, Position = UDim2.fromScale(0.08, 0.62), Size = UDim2.fromScale(0.84, 0.12) })
	create.Activated:Connect(function()
		UISound.Play("Confirm")
		send("PartyCreate", PartyScreen.Want)
	end)
	local function doJoin()
		local code = (field.Text or ""):upper():gsub("[^%w]", "")
		if #code > 0 then
			UISound.Play("Confirm")
			send("PartyJoin", code:sub(1, 12))
		end
	end
	join.Activated:Connect(doJoin)
	field.FocusLost:Connect(function(enter)
		if enter then
			doJoin()
		end
	end)

	-- IN A PARTY
	local inn = Kit.make("Frame", { Name = "In", BackgroundTransparency = 1, Visible = false, Position = UDim2.fromScale(0.03, 0.165), Size = UDim2.fromScale(0.94, 0.8) }, box)
	ui.In = inn
	local codeBar = Kit.make("Frame", { Name = "CodeBar", BackgroundColor3 = BLACK, Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(0.64, 0.12) }, inn)
	Kit.make("UIStroke", { Color = VIOLET, Thickness = 1 }, codeBar)
	Kit.text(codeBar, { Name = "CodeKey", Text = "CODE", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.3), Size = UDim2.fromScale(0.14, 0.4) })
	ui.Code = Kit.text(codeBar, { Name = "Code", Text = "", TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.18, 0.15), Size = UDim2.fromScale(0.3, 0.7) })
	ui.ModeTag = Kit.text(codeBar, { Name = "ModeTag", Text = "1V1", TextColor3 = SIDE[2], Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.14, 0.6) })
	ui.InviteFriends = button(codeBar, "INVITEFRIENDS", "INVITE FRIENDS", UDim2.fromScale(0.66, 0.16), UDim2.fromScale(0.32, 0.68), C.Plum)
	ui.InviteFriends.Visible = false
	ui.InviteFriends.Activated:Connect(function()
		UISound.Play("Select")
		promptInvite()
	end)
	-- the two sides
	ui.Seats = {}
	for team = 1, 2 do
		local col = Kit.make("Frame", { Name = "Side" .. team, BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, Position = UDim2.fromScale((team - 1) * 0.33, 0.15), Size = UDim2.fromScale(0.31, 0.62) }, inn)
		Kit.make("UIStroke", { Color = SIDE[team], Thickness = 1, Transparency = 0.5 }, col)
		ui["Title" .. team] = Kit.text(col, { Name = "Title", Text = "", TextColor3 = SIDE[team], Position = UDim2.fromScale(0.04, 0.04), Size = UDim2.fromScale(0.92, 0.1) })
		ui.Seats[team] = { makeSeat(col, team, 1), makeSeat(col, team, 2) }
		for _, seat in ipairs(ui.Seats[team]) do
			seat.Kick.Activated:Connect(function()
				if seat.UserId then
					UISound.Play("Back")
					send("PartyKick", seat.UserId)
				end
			end)
		end
	end
	-- your own buttons
	local side = button(inn, "SIDE", "SWITCH SIDE", UDim2.fromScale(0.44, 0.8), UDim2.fromScale(0.2, 0.08))
	ui.Side = side
	local fighter = button(inn, "FIGHTER", "FIGHTER", UDim2.fromScale(0, 0.8), UDim2.fromScale(0.22, 0.08))
	local leave = button(inn, "LEAVE", "LEAVE PARTY", UDim2.fromScale(0.23, 0.8), UDim2.fromScale(0.2, 0.08), C.Red)
	side.Activated:Connect(function()
		local snap = PartyScreen.State
		for _, m in ipairs(snap and snap.Members or {}) do
			if m.UserId == me().UserId then
				UISound.Play("Select")
				send("PartyTeam", 3 - (m.Team or 1))
			end
		end
	end)
	fighter.Activated:Connect(function()
		UISound.Play("Select")
		router.Go("Select", "party")
	end)
	leave.Activated:Connect(function()
		UISound.Play("Back")
		send("PartyLeave")
	end)
	-- the host
	ui.Mode = button(inn, "MODE", "MODE: 1V1", UDim2.fromScale(0.68, 0.79), UDim2.fromScale(0.155, 0.09))
	ui.Map = button(inn, "MAP", "STAGE: RANDOM", UDim2.fromScale(0.845, 0.79), UDim2.fromScale(0.155, 0.09))
	ui.Start = button(inn, "START", "FIND MATCH", UDim2.fromScale(0.68, 0.9), UDim2.fromScale(0.32, 0.095), C.Gold)
	ui.Status = Kit.text(inn, { Name = "Status", Text = "", TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.68, 0.72), Size = UDim2.fromScale(0.32, 0.045) })
	-- what the party is for: two online modes, or a private match
	ui.Plans = {}
	for i, id in ipairs(DuelConfig.Party.PlanOrder) do
		local b = button(inn, "PLAN" .. id:upper(), DuelConfig.Party.Plans[id], UDim2.fromScale((i - 1) * 0.2167, 0.905), UDim2.fromScale(0.2067, 0.085))
		b.Activated:Connect(function()
			if isHost(PartyScreen.State) then
				UISound.Play("Select")
				send("PartyPlan", id)
			else
				UISound.Play("Locked")
				router.Toast("THE LEADER PICKS THE MODE")
			end
		end)
		ui.Plans[id] = b
	end
	ui.Mode.Activated:Connect(function()
		local snap = PartyScreen.State
		UISound.Play("Select")
		local at = snap and (snap.Rules == "Knockout" and "ko" or snap.Mode) or "1v1"
		send("PartyMode", at == "1v1" and "2v2" or (at == "2v2" and "ko" or "1v1"))
	end)
	ui.Map.Activated:Connect(function()
		local snap = PartyScreen.State
		local ids = { "Random" }
		for _, m in ipairs(Maps.List()) do
			table.insert(ids, m.Id)
		end
		local i = table.find(ids, snap and snap.MapId or "Random") or 1
		UISound.Play("Select")
		send("PartyMap", ids[i % #ids + 1])
	end)
	ui.Start.Activated:Connect(function()
		local snap = PartyScreen.State
		local why = PartyScreen.Problem(snap)
		if why then
			UISound.Play("Back")
			router.Toast(why)
			return
		end
		UISound.Play("Confirm")
		if snap.Plan == "Private" then
			send("PartyStart")
		else
			send("PartyQueue", snap.Plan)
		end
	end)
	-- players on this server
	local list = Kit.make("Frame", { Name = "Server", BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, Position = UDim2.fromScale(0.68, 0.15), Size = UDim2.fromScale(0.32, 0.55) }, inn)
	Kit.make("UIStroke", { Color = VIOLET, Thickness = 1, Transparency = 0.5 }, list)
	Kit.text(list, { Name = "Title", Text = "ON THIS SERVER", TextColor3 = C.Paper, Position = UDim2.fromScale(0.04, 0.04), Size = UDim2.fromScale(0.92, 0.08) })
	ui.NoOne = Kit.text(list, { Name = "NoOne", Text = "NOBODY ELSE HERE YET: USE INVITE FRIENDS OR SHARE THE CODE", TextWrapped = true, TextColor3 = C.Dim, Position = UDim2.fromScale(0.06, 0.3), Size = UDim2.fromScale(0.88, 0.2) })
	ui.Rows = {}
	for i = 1, LIST_ROWS do
		-- a plain table per row: a Roblox Frame cannot carry extra fields (row.Who on the Frame stopped the client)
		local frame = Kit.make("Frame", { Name = "Row" .. i, BackgroundColor3 = C.Ink, BackgroundTransparency = i % 2 == 0 and 0.7 or 0.4, Visible = false, Position = UDim2.fromScale(0.03, 0.15 + (i - 1) * 0.14), Size = UDim2.fromScale(0.94, 0.12) }, list)
		local row = { Frame = frame }
		row.Who = Kit.text(frame, { Name = "Who", Text = "", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.04, 0.25), Size = UDim2.fromScale(0.58, 0.5) })
		local inv = button(frame, "INVITE", "INVITE", UDim2.fromScale(0.64, 0.1), UDim2.fromScale(0.33, 0.8), C.Plum)
		inv.Activated:Connect(function()
			if row.UserId then
				UISound.Play("Select")
				send("PartyInvite", row.UserId)
			end
		end)
		row.Invite = inv
		ui.Rows[i] = row
	end
	local back = button(box, "BACK", "BACK", UDim2.fromScale(0.8, 0.045), UDim2.fromScale(0.16, 0.07))
	back.Visible = true
	back.Activated:Connect(function()
		UISound.Play("Back")
		router.Go("Play")
	end)
	ui.Back = back
	refresh()

	local self = { Ui = ui, NextList = 0 }
	function self:OnShow(plan)
		PartyScreen.Want = plan == "Private" and plan or nil -- (the PRIVATE MATCH tile: a party made now is for that)
		ui.Back.Visible = true
		refresh()
		task.spawn(function()
			ui.InviteFriends.Visible = canInvite()
		end)
	end
	function self:Step(now)
		if now >= self.NextList then
			self.NextList = now + 1
			PartyScreen.RefreshList()
		end
	end
	function self:OnKey(k)
		if k == Enum.KeyCode.Backspace or k == Enum.KeyCode.ButtonB then
			router.Go("Play")
		end
	end
	return self
end

return PartyScreen
