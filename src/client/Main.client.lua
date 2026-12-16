--[[
	RIFT ASCENSION  -  CLIENT ENTRY
	Script type : LocalScript
	Name        : Main
	Location    : StarterPlayer > StarterPlayerScripts   (Rojo syncs the whole src/client folder there)

	Boots the client modules and owns the game flow:
	  main menu -> character creator -> first bloodline roll -> menu tour -> home -> world (basics checklist)
	Modules:
	  Core/Store      server link + profile snapshot       Core/Audio     sounds + volumes
	  UI/Theme, Kit, Icons, CharacterView, Overlays, App, Worlds, Tutorial, UI/Screens/*
	  World/WorldClient   side-view camera, controls, sprites, HUD, combat FX, training, NPC dialog
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Config"))
local Content = require(RS:WaitForChild("Content"))
local Sprites = require(RS:WaitForChild("Sprites"))

local root = script.Parent
local Core, UI, World = root:WaitForChild("Core"), root:WaitForChild("UI"), root:WaitForChild("World")
local Store = require(Core:WaitForChild("Store"))
local Audio = require(Core:WaitForChild("Audio"))
local Theme = require(UI:WaitForChild("Theme"))
local Icons = require(UI:WaitForChild("Icons"))
local Kit = require(UI:WaitForChild("Kit"))
local CharacterView = require(UI:WaitForChild("CharacterView"))
local Overlays = require(UI:WaitForChild("Overlays"))
local App = require(UI:WaitForChild("App"))
local Worlds = require(UI:WaitForChild("Worlds"))
local Tutorial = require(UI:WaitForChild("Tutorial"))
local Cutscene = require(UI:WaitForChild("Cutscene"))
local WorldClient = require(World:WaitForChild("WorldClient"))

local player = Players.LocalPlayer
local C = Theme.C

-- popups, toasts, tooltips and the tutorial sit above the menus and the world
local overlay = Instance.new("ScreenGui")
overlay.Name = "AMRPG_Overlay"
overlay.ResetOnSpawn = false
overlay.IgnoreGuiInset = true
overlay.DisplayOrder = 50
overlay.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
overlay.Parent = player:WaitForChild("PlayerGui")

local ctx = {
	Config = Config, Content = Content, Sprites = Sprites, Store = Store, Audio = Audio, Theme = Theme, Icons = Icons,
	Kit = Kit, CharacterView = CharacterView, Overlays = Overlays, App = App, Worlds = Worlds, Tutorial = Tutorial,
	Cutscene = Cutscene, World = WorldClient, Overlay = overlay,
}

----------------------------------------------------------------
-- FLOW
----------------------------------------------------------------
local Flow = {}
ctx.Flow = Flow

function Flow.ControlsList()
	return {
		{ "A / D", "Move left / right" },
		{ "SPACE", "Jump (press again for a double jump)" },
		{ "SHIFT", "Dash (brief invulnerability)" },
		{ "Z", "Basic attack - chain up to 4 hits" },
		{ "X", "Heavy attack - breaks guards, launches" },
		{ "C (HOLD)", "Block - tap just before a hit to parry" },
		{ "V (HOLD)", "Charge energy" },
		{ "1 - 4", "Abilities" },
		{ "R", "Ultimate" },
		{ "F", "Transform (race forms)" },
		{ "E", "Talk / train / interact" },
		{ "M", "Open / close the menu" },
		{ "GAMEPAD", "A jump, X hit, Y heavy, B dash, L2 block, R2 charge" },
		{ "MOBILE", "On-screen buttons (joystick arrives in phase 3)" },
	}
end

function Flow.ShowControls()
	Kit.Modal({
		Title = "How to play", Width = 980, Height = 820,
		Content = function(holder)
			local list = Kit.Scroll({ Parent = holder, Padding = 6, ZIndex = 102 })
			for i, row in ipairs(Flow.ControlsList()) do
				local w = Kit.Well({ Size = UDim2.new(1, -16, 0, 44), LayoutOrder = i, ZIndex = 102, Parent = list })
				Kit.Label({ Text = row[1], Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(200, 44), TextSize = Theme.T.Small, TextColor3 = C.Gold, ZIndex = 103, Parent = w })
				Kit.Label({ Text = string.upper(row[2]), Position = UDim2.fromOffset(220, 0), Size = UDim2.new(1, -230, 1, 0), TextSize = Theme.T.Small, ZIndex = 103, Parent = w })
			end
		end,
	})
end

function Flow.Play()
	local d = Store.Data
	if not d then
		return
	end
	if not d.Created then
		App.Go("Creator")
	elseif not d.SeenIntro then
		Flow.AfterFirstRoll()
	else
		App.Go("Home")
	end
end

-- after the first roll (or when a returning player never finished the intro): home + tour + battle basics
function Flow.AfterFirstRoll()
	App.Go("Home")
	task.defer(function()
		Tutorial.RunTour(function()
			Store.Send("IntroDone")
			Tutorial.StartBasics()
		end)
	end)
end

function Flow.Training()
	Worlds.Enter(ctx, "Nexus")
	Kit.Toast("Walk up to a training station and press E", C.Gold, "Dumbbell")
end

function Flow.PartyTravel()
	Worlds.Open(ctx, nil, function(id)
		Store.Send("PartyTravel", id)
		App.Close()
	end)
end

-- creation finished: the server sends a snapshot with Created = true -> first bloodline roll
Store.OnData(function(d, old)
	Audio.Apply(d.Settings)
	if d.Created and old and not old.Created then
		Audio.Play("LevelUp", 0.6)
		App.Go("Races", { First = true })
	end
end)

Store.On("RaceResult", function(result)
	Overlays.RaceReveal(result, function()
		local races = App.Screen("Races")
		if races and races.AfterReveal then
			races.AfterReveal()
		end
	end)
end)

Store.On("LevelUp", function(level, pts, news, nextText)
	Overlays.LevelUp(level, pts, news, nextText)
end)

Store.On("Stylist", function()
	App.Go("Creator", { Stylist = true })
end)

Store.On("PartyInvite", function(partyId, fromName)
	Kit.Modal({
		Title = "Party invite", Body = tostring(fromName) .. " invited you to their party.", Width = 760, Height = 330,
		Buttons = {
			{ Text = "Decline", Style = "Red", OnClick = function()
				Store.Send("PartyDecline", partyId)
			end },
			{ Text = "Join", Style = "Green", OnClick = function()
				Store.Send("PartyAccept", partyId)
			end },
		},
	})
end)

-- 8-bit transitions for matches and raids (world travel plays its own from WorldClient)
local matchUntil = 0
Store.On("MatchStart", function(_, countdown, names)
	matchUntil = os.clock() + 5
	local me = player.DisplayName
	local mine, theirs = names and names[1] or { me }, names and names[2] or { "?" }
	if table.find(theirs, me) then
		mine, theirs = theirs, mine
	end
	App.Close()
	Cutscene.Versus(mine, theirs, tonumber(countdown) or 3)
end)
Store.On("MatchEnd", function(r)
	if type(r) == "table" then
		local line = (r.Delta and r.Delta ~= 0) and string.format("%+d rating", r.Delta) or (r.Win and ("+" .. Config.PvP.WinGold .. " gold") or nil)
		Cutscene.Result(r.Win, r.Draw, line)
	end
end)
Store.On("RaidStart", function(raidId, diff)
	for _, r in ipairs(Content.Raids) do
		if r.Id == raidId then
			matchUntil = os.clock() + 5
			App.Close()
			Cutscene.Boss(r.BossTitle, tostring(diff) .. " raid  -  " .. r.Name, r.Accent)
		end
	end
end)
ctx.CutsceneBusy = function()
	return os.clock() < matchUntil
end

Store.On("Notify", function(text, color)
	Kit.Toast(tostring(text), typeof(color) == "Color3" and color or C.Text)
end)

----------------------------------------------------------------
-- START
----------------------------------------------------------------
Kit.Init(overlay)
Kit.AutoScale(overlay, function()
	local d = Store.Data
	return d and d.Settings and d.Settings.UIScale or 0
end)
Overlays.Init(overlay, ctx)
Cutscene.Init(overlay)
App.Start(ctx)
Tutorial.Init(ctx, overlay)
WorldClient.Start(ctx)
Audio.PlayMusic("Music_Title")
