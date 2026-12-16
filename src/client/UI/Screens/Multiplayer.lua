--[[
	SCREEN: MULTIPLAYER
	Your party (up to 4 character cards, leader controls), the public party browser and the players
	on this server you can invite. Friends: "Invite friend" opens the Roblox invite prompt, "Friends online"
	lists Roblox friends playing this game (join their server, or invite them if they are here).
]]
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Sprites = require(RS:WaitForChild("Sprites"))
local CharArt = require(RS:WaitForChild("CharArt"))

local Screen = {}
local ctx, Kit, Theme, Icons, C, T
local partyBody, browser, invites, partyTitle
local data
local Players = game:GetService("Players")
local inviteFriend, openFriends -- defined below Build's helpers

local function miniSprite(parent, look, race, z)
	local holder = Kit.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.new(0.7, 0, 0, 170), ZIndex = z, Parent = parent })
	Kit.new("UIAspectRatioConstraint", { AspectRatio = Sprites.W / Sprites.H, Parent = holder })
	CharArt.Paint(holder, Sprites.Colors(Config, look or Config.DefaultAppearance), Sprites.Options(Config, look or Config.DefaultAppearance, race), "idle1", false)
	return holder
end

local function memberCard(parent, m, party, i)
	local me = Players.LocalPlayer.UserId
	local amLeader = party.Leader == me
	local r = Config.Races[m.Race] or {}
	local panel, body = Kit.Panel({ Parent = parent, Name = "Member_" .. m.UserId, LayoutOrder = i, Frame = m.Leader and C.Gold or Theme.RarityColor(r.Rarity), Size = UDim2.new(0.25, -12, 1, 0), ZIndex = 3 })
	miniSprite(body, m.Look, m.Race, 4)
	if m.Leader then
		Icons.Draw(body, "Crown", { Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(34, 34), ZIndex = 5 })
	end
	Kit.Label({ Text = string.upper(m.Name), Position = UDim2.fromOffset(8, 190), Size = UDim2.new(1, -16, 0, 30), TextSize = T.Body, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = m.UserId == me and C.Cyan or C.Text, ZIndex = 4, Parent = body })
	Kit.Label({ Text = "LV " .. m.Level .. "  " .. string.upper(r.Name or ""), Position = UDim2.fromOffset(8, 222), Size = UDim2.new(1, -16, 0, 26), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.RarityColor(r.Rarity), ZIndex = 4, Parent = body })
	local w = Config.WorldById(m.World or "")
	Kit.Label({ Text = "RATING " .. Kit.Fmt(m.Power) .. "\n" .. string.upper(w and w.Name or ""), Position = UDim2.fromOffset(8, 250), Size = UDim2.new(1, -16, 0, 50), TextSize = T.Tiny, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Sub, ZIndex = 4, Parent = body })
	if amLeader and m.UserId ~= me then
		Kit.Button({ Parent = body, Name = "Btn_Promote_" .. m.UserId, Text = "Lead", Style = "Gold", Position = UDim2.new(0, 8, 1, -58), Size = UDim2.new(0.5, -12, 0, 50), TextSize = T.Tiny, ZIndex = 4, OnClick = function()
			ctx.Store.Send("PartyPromote", m.UserId)
		end })
		Kit.Button({ Parent = body, Name = "Btn_Kick_" .. m.UserId, Text = "Kick", Style = "Red", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 1, -58), Size = UDim2.new(0.5, -12, 0, 50), TextSize = T.Tiny, ZIndex = 4, OnClick = function()
			Kit.Confirm("Kick " .. m.Name .. "?", "They can rejoin if invited again.", "Kick", function()
				ctx.Store.Send("PartyKick", m.UserId)
			end, "Red")
		end })
	end
	return panel
end

local function emptySlot(parent, i)
	local well = Kit.Well({ Name = "EmptySlot" .. i, Size = UDim2.new(0.25, -12, 1, 0), LayoutOrder = i, ZIndex = 3, Parent = parent })
	Icons.Draw(well, "Plus", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(56, 56), ZIndex = 4 }, C.Dim)
	Kit.Label({ Text = "OPEN SLOT\nINVITE SOMEONE", Position = UDim2.new(0, 0, 0.6, 0), Size = UDim2.new(1, 0, 0, 60), TextSize = T.Tiny, TextColor3 = C.Dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = well })
end

local function drawParty()
	Kit.Clear(partyBody)
	local party = data and data.Party
	local new = Kit.new
	if not party then
		partyTitle.Text = "YOU ARE NOT IN A PARTY"
		local col = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 300), ZIndex = 3, Parent = partyBody })
		Kit.List(col, 14, false, Enum.HorizontalAlignment.Center)
		Kit.Button({ Parent = col, Name = "Btn_QuickJoin", Text = "Quick join", Icon = "Play", Style = "Green", Size = UDim2.fromOffset(520, 76), LayoutOrder = 1, ZIndex = 3, OnClick = function()
			ctx.Store.Send("PartyQuickJoin")
		end })
		Kit.Button({ Parent = col, Name = "Btn_CreateParty", Text = "Create party", Icon = "Group", Style = "Blue", Size = UDim2.fromOffset(520, 70), LayoutOrder = 2, ZIndex = 3, OnClick = function()
			ctx.Store.Send("PartyCreate", false)
		end })
		Kit.Button({ Parent = col, Name = "Btn_CreatePublic", Text = "Create public party", Style = "Purple", Size = UDim2.fromOffset(520, 70), LayoutOrder = 3, ZIndex = 3, OnClick = function()
			ctx.Store.Send("PartyCreate", true)
		end })
		return
	end
	local me = Players.LocalPlayer.UserId
	local amLeader = party.Leader == me
	partyTitle.Text = (party.Public and "PUBLIC" or "PRIVATE") .. " PARTY  -  " .. #party.Members .. "/" .. party.Max
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 1, -110), ZIndex = 3, Parent = partyBody })
	Kit.List(row, 14, true)
	for i, m in ipairs(party.Members) do
		memberCard(row, m, party, i)
	end
	for i = #party.Members + 1, party.Max do
		emptySlot(row, i)
	end
	local bar = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.new(1, -28, 0, 72), ZIndex = 3, Parent = partyBody })
	Kit.List(bar, 12, true).VerticalAlignment = Enum.VerticalAlignment.Center
	if amLeader then
		Kit.Button({ Parent = bar, Name = "Btn_PartyTravel", Text = "Travel together", Icon = "Map", Style = "Green", Size = UDim2.fromOffset(330, 66), LayoutOrder = 1, ZIndex = 3, OnClick = function()
			ctx.Flow.PartyTravel()
		end })
		Kit.Button({ Parent = bar, Name = "Btn_TogglePublic", Text = party.Public and "Make private" or "Make public", Style = "Purple", Size = UDim2.fromOffset(270, 66), LayoutOrder = 2, ZIndex = 3, OnClick = function()
			ctx.Store.Send("PartySetPublic", not party.Public)
		end })
	else
		Kit.Label({ Text = "THE LEADER PICKS WHERE THE PARTY GOES", Size = UDim2.fromOffset(600, 66), TextSize = T.Small, TextColor3 = C.Sub, LayoutOrder = 1, ZIndex = 3, Parent = bar })
	end
	Kit.Button({ Parent = bar, Name = "Btn_LeaveParty", Text = "Leave party", Style = "Red", Size = UDim2.fromOffset(250, 66), LayoutOrder = 3, ZIndex = 3, OnClick = function()
		ctx.Store.Send("PartyLeave")
	end })
end

local function refreshLists()
	-- public parties
	Kit.Clear(browser)
	local list = ctx.Store.Ask("PartyList") or {}
	if #list == 0 then
		Kit.Label({ Text = "NO PUBLIC PARTIES RIGHT NOW. CREATE ONE!", Size = UDim2.new(1, -10, 0, 60), TextSize = T.Small, TextColor3 = C.Dim, ZIndex = 3, Parent = browser })
	end
	for i, p in ipairs(list) do
		local row = Kit.Well({ Name = "Party_" .. p.Id, Size = UDim2.new(1, -16, 0, 70), LayoutOrder = i, ZIndex = 3, Parent = browser })
		Kit.Label({ Text = string.upper(p.Leader) .. "'S PARTY", Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -170, 0, 32), TextSize = T.Small, ZIndex = 4, Parent = row })
		Kit.Label({ Text = p.Count .. "/" .. p.Max .. " PLAYERS  -  LEADER LV " .. p.Level, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -170, 0, 28), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = row })
		Kit.Button({ Parent = row, Name = "Btn_Join_" .. p.Id, Text = "Join", Style = "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 54), TextSize = T.Small, ZIndex = 4, Disabled = data and data.Party ~= nil and data.Party ~= false, DisabledText = "In party", OnClick = function()
			ctx.Store.Send("PartyJoin", p.Id)
		end })
	end
	-- players on this server
	Kit.Clear(invites)
	local people = ctx.Store.Ask("ServerPlayers") or {}
	if #people == 0 then
		Kit.Label({ Text = "NOBODY ELSE IS ON THIS SERVER YET", Size = UDim2.new(1, -10, 0, 60), TextSize = T.Small, TextColor3 = C.Dim, ZIndex = 3, Parent = invites })
	end
	for i, p in ipairs(people) do
		local r = Config.Races[p.Race] or {}
		local row = Kit.Well({ Name = "Player_" .. p.UserId, Size = UDim2.new(1, -16, 0, 70), LayoutOrder = i, ZIndex = 3, Parent = invites })
		Icons.Draw(row, r.Symbol or "Person", { Position = UDim2.fromOffset(12, 17), Size = UDim2.fromOffset(36, 36), ZIndex = 4 })
		Kit.Label({ Text = string.upper(p.Name), Position = UDim2.fromOffset(58, 4), Size = UDim2.new(1, -220, 0, 32), TextSize = T.Small, ZIndex = 4, Parent = row })
		Kit.Label({ Text = "LV " .. p.Level .. "  -  RATING " .. Kit.Fmt(p.Power), Position = UDim2.fromOffset(58, 34), Size = UDim2.new(1, -220, 0, 28), TextSize = T.Tiny, TextColor3 = C.Sub, ZIndex = 4, Parent = row })
		Kit.Button({ Parent = row, Name = "Btn_Invite_" .. p.UserId, Text = p.InParty and "In a party" or "Invite", Style = "Blue", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 54), TextSize = T.Tiny, ZIndex = 4, Disabled = p.InParty, DisabledText = "In a party", OnClick = function()
			ctx.Store.Send("PartyInvite", p.UserId)
		end })
	end
end

-- Roblox game invite prompt (friends get a notification that opens this game)
inviteFriend = function()
	local SocialService = game:GetService("SocialService")
	local me = Players.LocalPlayer
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(me)
	end)
	if not ok or not can then
		Kit.Toast("Invites aren't available here (they need a published game).", C.Red)
		return
	end
	pcall(function()
		SocialService:PromptGameInvite(me)
	end)
end

-- friends online: Join (another server of this game) or Invite (on this server)
openFriends = function()
	local me = Players.LocalPlayer
	local ok, list = pcall(function()
		return me:GetFriendsOnline(50)
	end)
	local here, elsewhere = {}, {}
	for _, f in ipairs(ok and type(list) == "table" and list or {}) do
		if f.PlaceId == game.PlaceId and f.VisitorId then
			local onServer = Players:GetPlayerByUserId(f.VisitorId) ~= nil
			table.insert(onServer and here or elsewhere, f)
		end
	end
	Kit.Modal({
		Title = "Friends online", Width = 900, Height = 760,
		Content = function(holder)
			local scroll = Kit.Scroll({ Parent = holder, Name = "FriendList", Padding = 8, ZIndex = 102 })
			local function row(f, i, isHere)
				local w = Kit.Well({ Name = "Friend_" .. f.VisitorId, Size = UDim2.new(1, -16, 0, 70), LayoutOrder = i, ZIndex = 102, Parent = scroll })
				Kit.Label({ Text = string.upper(f.DisplayName or f.UserName or "?"), Position = UDim2.fromOffset(16, 4), Size = UDim2.new(1, -260, 0, 34), TextSize = T.Body, ZIndex = 103, Parent = w })
				Kit.Label({ Text = isHere and "ON THIS SERVER" or "PLAYING ON ANOTHER SERVER", Position = UDim2.fromOffset(16, 36), Size = UDim2.new(1, -260, 0, 26), TextSize = T.Tiny, TextColor3 = isHere and C.Green or C.Cyan, ZIndex = 103, Parent = w })
				Kit.Button({ Parent = w, Name = (isHere and "Btn_FriendInvite_" or "Btn_FriendJoin_") .. f.VisitorId, Text = isHere and "Invite" or "Join", Style = isHere and "Blue" or "Green", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(200, 54), TextSize = T.Small, ZIndex = 104, OnClick = function()
					if isHere then
						ctx.Store.Send("PartyInvite", f.VisitorId)
					else
						ctx.Store.Send("FollowFriend", f.VisitorId)
					end
				end })
			end
			for i, f in ipairs(here) do
				row(f, i, true)
			end
			for i, f in ipairs(elsewhere) do
				row(f, 100 + i, false)
			end
			if #here + #elsewhere == 0 then
				Kit.Label({ Text = "NONE OF YOUR ROBLOX FRIENDS ARE PLAYING RIFT ASCENSION RIGHT NOW.\nUSE INVITE FRIEND TO SEND THEM AN INVITE!", Size = UDim2.new(1, -16, 0, 120), TextSize = T.Small, TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 103, Parent = scroll })
			end
		end,
		Buttons = { { Text = "Invite friend", Style = "Purple", OnClick = inviteFriend }, { Text = "Close", Style = "Dark" } },
	})
end

function Screen.Build(c, frame)
	ctx, Kit, Theme, Icons = c, c.Kit, c.Theme, c.Icons
	C, T = Theme.C, Theme.T
	local _, pb, title = Kit.Section({ Parent = frame, Name = "Party", Title = "Your party", Icon = "Group", Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -56, 0, 470), ZIndex = 3 })
	partyBody = pb
	partyTitle = Kit.Label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, -44), Size = UDim2.fromOffset(600, 40), TextSize = T.Small, TextColor3 = C.Cyan, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = pb })
	local _ = title
	local _, bb = Kit.Section({ Parent = frame, Name = "PublicParties", Title = "Public parties", Icon = "Map", Position = UDim2.fromOffset(28, 510), Size = UDim2.new(0.5, -40, 1, -532), ZIndex = 3 })
	browser = Kit.Scroll({ Parent = bb, Name = "PartyBrowser", Padding = 8, ZIndex = 3, Size = UDim2.new(1, 0, 1, -76) })
	Kit.Button({ Parent = bb, Name = "Btn_Refresh", Text = "Refresh", Style = "Blue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -28, 0, 58), TextSize = T.Small, ZIndex = 3, OnClick = refreshLists })
	local _, ib = Kit.Section({ Parent = frame, Name = "Invite", Title = "Invite players", Icon = "Person", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 510), Size = UDim2.new(0.5, -40, 1, -532), ZIndex = 3 })
	invites = Kit.Scroll({ Parent = ib, Name = "PlayerList", Padding = 8, ZIndex = 3, Size = UDim2.new(1, 0, 1, -76) })
	local row = Kit.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -28, 0, 58), ZIndex = 3, Parent = ib })
	Kit.List(row, 10, true)
	Kit.Button({ Parent = row, Name = "Btn_InviteFriend", Text = "Invite friend", Icon = "Plus", IconSize = 20, Style = "Purple", Size = UDim2.new(0.5, -5, 1, 0), TextSize = T.Tiny, LayoutOrder = 1, ZIndex = 3, OnClick = inviteFriend })
	Kit.Button({ Parent = row, Name = "Btn_JoinFriend", Text = "Friends online", Icon = "Group", IconSize = 20, Style = "Cyan", Size = UDim2.new(0.5, -5, 1, 0), TextSize = T.Tiny, LayoutOrder = 2, ZIndex = 3, OnClick = openFriends })
end

function Screen.OnShow()
	task.spawn(refreshLists)
end

function Screen.Refresh(d)
	local partyChanged = not data or (data.Party ~= d.Party)
	data = d
	if not partyBody then
		return
	end
	drawParty()
	if partyChanged then
		task.spawn(refreshLists)
	end
end

return Screen
