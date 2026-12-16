--[[
	SYSTEM: PARTY  (ModuleScript in ServerScriptService.Systems)
	Parties of up to 4 players on this server. Following a friend from another server is in Systems.Social.
	Client messages: PartyCreate(public), PartyInvite(userId), PartyAccept(partyId), PartyDecline(partyId),
	                 PartyJoin(partyId), PartyQuickJoin(), PartyLeave(), PartyKick(userId), PartyPromote(userId),
	                 PartySetPublic(bool), PartyTravel(worldId)
	Requests (Fn):   PartyList -> public parties with free slots; ServerPlayers -> people you can invite
	Server -> client: "Party" (state or nil), "PartyInvite" (partyId, fromName)
]]
local Party = {}
local MAX = 4
local Parties = {} -- [id] = { Id, Leader = player, Members = { player }, Public, Invites = { [player] = true } }
local PartyOf = {} -- [player] = party
local nextId = 1
local ctx

local function card(p)
	local prof = ctx.Profiles[p]
	if not prof then
		return nil
	end
	return {
		UserId = p.UserId, Name = prof.Name ~= "" and prof.Name or p.DisplayName, Level = prof.Level, Race = prof.Race,
		Look = prof.Look, Power = ctx.Config.PowerLevel(ctx.effectiveStats(prof), prof.Level), World = prof.World,
	}
end

function Party.StateFor(player)
	local party = PartyOf[player]
	if not party then
		return nil
	end
	local members = {}
	for _, m in ipairs(party.Members) do
		local c = card(m)
		if c then
			c.Leader = (m == party.Leader)
			table.insert(members, c)
		end
	end
	return { Id = party.Id, Public = party.Public, Leader = party.Leader.UserId, Members = members, Max = MAX }
end

local function broadcast(party)
	for _, m in ipairs(party.Members) do
		ctx.Net:FireClient(m, "Party", Party.StateFor(m))
	end
end

-- a member changed world or level: everyone's party frames update
function Party.MemberChanged(player)
	local party = PartyOf[player]
	if party then
		broadcast(party)
	end
end

local function playerById(userId)
	for p in pairs(ctx.Profiles) do
		if p.UserId == userId and p.Parent then
			return p
		end
	end
	return nil
end

local function removeMember(player)
	local party = PartyOf[player]
	if not party then
		return
	end
	PartyOf[player] = nil
	table.remove(party.Members, table.find(party.Members, player))
	if player.Parent then
		ctx.Net:FireClient(player, "Party", nil)
	end
	if #party.Members == 0 then
		Parties[party.Id] = nil
		return
	end
	if party.Leader == player then
		party.Leader = party.Members[1]
	end
	broadcast(party)
end

local function addMember(party, player)
	if PartyOf[player] or #party.Members >= MAX then
		return false
	end
	table.insert(party.Members, player)
	PartyOf[player] = party
	party.Invites[player] = nil
	broadcast(party)
	return true
end

local function create(player, public)
	local party = { Id = nextId, Leader = player, Members = {}, Public = public == true, Invites = {} }
	nextId += 1
	Parties[party.Id] = party
	addMember(party, player)
	return party
end

function Party.Init(c)
	ctx = c
	local Handlers, Profiles = ctx.Handlers, ctx.Profiles

	local function ready(player)
		local prof = Profiles[player]
		return prof and prof.Created
	end

	function Handlers.PartyCreate(player, F, public)
		if not ready(player) or PartyOf[player] then
			return
		end
		create(player, public == true)
	end

	function Handlers.PartyInvite(player, F, userId)
		local party = PartyOf[player]
		if type(userId) ~= "number" or not ready(player) then
			return
		end
		if not party then
			party = create(player, false)
		end
		local target = playerById(userId)
		if not target or target == player or not ready(target) or PartyOf[target] == party then
			return
		end
		if #party.Members >= MAX then
			ctx.notify(player, "Your party is full.", Color3.fromRGB(255, 120, 120))
			return
		end
		party.Invites[target] = true
		local prof = Profiles[player]
		ctx.Net:FireClient(target, "PartyInvite", party.Id, prof.Name ~= "" and prof.Name or player.DisplayName)
		ctx.notify(player, "Invite sent.", Color3.fromRGB(120, 230, 255))
	end

	function Handlers.PartyAccept(player, F, id)
		local party = type(id) == "number" and Parties[id]
		if not party or not party.Invites[player] or not ready(player) then
			return
		end
		removeMember(player)
		if not addMember(party, player) then
			ctx.notify(player, "That party is full.", Color3.fromRGB(255, 120, 120))
		end
	end

	function Handlers.PartyDecline(player, F, id)
		local party = type(id) == "number" and Parties[id]
		if party then
			party.Invites[player] = nil
		end
	end

	function Handlers.PartyJoin(player, F, id)
		local party = type(id) == "number" and Parties[id]
		if not party or not party.Public or not ready(player) or PartyOf[player] then
			return
		end
		if not addMember(party, player) then
			ctx.notify(player, "That party is full.", Color3.fromRGB(255, 120, 120))
		end
	end

	-- Join the fullest public party with room, or open a new public one
	function Handlers.PartyQuickJoin(player)
		if not ready(player) or PartyOf[player] then
			return
		end
		local best
		for _, party in pairs(Parties) do
			if party.Public and #party.Members < MAX and (not best or #party.Members > #best.Members) then
				best = party
			end
		end
		if best then
			addMember(best, player)
		else
			create(player, true)
			ctx.notify(player, "No open parties right now, so you started a public one.", Color3.fromRGB(120, 230, 255))
		end
	end

	function Handlers.PartyLeave(player)
		removeMember(player)
	end

	local function leaderAction(player, userId)
		local party = PartyOf[player]
		if not party or party.Leader ~= player or type(userId) ~= "number" then
			return nil
		end
		local target = playerById(userId)
		if not target or target == player or PartyOf[target] ~= party then
			return nil
		end
		return party, target
	end

	function Handlers.PartyKick(player, F, userId)
		local party, target = leaderAction(player, userId)
		if party then
			removeMember(target)
			ctx.notify(target, "You were removed from the party.", Color3.fromRGB(255, 160, 120))
		end
	end

	function Handlers.PartyPromote(player, F, userId)
		local party, target = leaderAction(player, userId)
		if party then
			party.Leader = target
			broadcast(party)
		end
	end

	function Handlers.PartySetPublic(player, F, public)
		local party = PartyOf[player]
		if party and party.Leader == player and type(public) == "boolean" then
			party.Public = public
			broadcast(party)
		end
	end

	-- Leader takes the whole party to a world
	function Handlers.PartyTravel(player, F, worldId)
		local party = PartyOf[player]
		local w = type(worldId) == "string" and ctx.WorldById[worldId]
		if not party or party.Leader ~= player or not w or w.Kind == "soon" then
			return
		end
		for _, m in ipairs(party.Members) do
			ctx.teleportTo(m, worldId)
		end
		broadcast(party)
	end

	ctx.FnHandlers.PartyList = function(player)
		local list = {}
		for _, party in pairs(Parties) do
			if party.Public and #party.Members < MAX and PartyOf[player] ~= party then
				local leader = card(party.Leader)
				table.insert(list, { Id = party.Id, Leader = leader and leader.Name or "?", Count = #party.Members, Max = MAX, Level = leader and leader.Level or 1 })
			end
		end
		table.sort(list, function(a, b)
			return a.Id < b.Id
		end)
		return list
	end

	ctx.FnHandlers.ServerPlayers = function(player)
		local list = {}
		for p in pairs(Profiles) do
			if p ~= player and p.Parent and ready(p) then
				local c = card(p)
				c.InParty = PartyOf[p] ~= nil
				table.insert(list, c)
			end
		end
		return list
	end

	game:GetService("Players").PlayerRemoving:Connect(removeMember)
end

return Party
