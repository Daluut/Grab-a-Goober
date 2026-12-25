--[[
	ANALYTICS CONFIG  (ReplicatedStorage.Duels.AnalyticsConfig)   everything that can be counted, in one list
	Duels.Analytics (server) sends nothing that is not written here: a funnel, step or event it does not know is
	refused, and a field value that is not on its list is sent as "Other". So no name, chat line, report note or
	user id can ever leave the game. The owner's plan of all of it: docs/TRACKING_PLAN.md.

	Roblox's limits, which shaped this file: 10 funnels, 100 event names, 3 breakdown fields on an event, and only
	the FIRST step's fields can filter a funnel. So the ten journeys worth a funnel page are Config.Funnels, and the
	short ones are Config.Flows: each step goes out as the custom event FlowStep (Flow, Step, Detail).

	Funnels / Flows   Steps in order. Client = the steps a player's own screen may report (opened, looked at); every
	                  other step is only ever counted by the server. Once = "ever" | "season" | nil (each visit).
	Starts            the steps that may begin a flow (nil = only the first)
	Events            name = the lists its fields must come from (Config.Lists)
	Config.Range(name, value) -> the range's label      Config.Record(t, old) -> the saved part, checked (Duels.Profile)
]]
local RS = game:GetService("ReplicatedStorage")
local Duels = RS:WaitForChild("Duels")
local DuelConfig = require(Duels:WaitForChild("DuelConfig"))
local Modes = require(Duels:WaitForChild("Modes"))
local Maps = require(Duels:WaitForChild("Maps"))
local RankConfig = require(Duels:WaitForChild("RankConfig"))
local FairConfig = require(Duels:WaitForChild("FairConfig"))

local A = {}

A.Debug = false -- true: every event is printed to Output as it is counted. Off in the live game
A.ButtonsEvery = 30 -- seconds: a screen's button and screen counts are sent together at most this often
A.PerformanceEvery = 300 -- seconds between two frame rate and ping samples
A.MaxErrors = 5 -- client errors counted per visit
A.TrainingLong = 120 -- seconds in TRAINING that count as really practising

-- ranges: { below this, label }, the last one has no end
A.Ranges = {
	Wait = { { 10, "0-10s" }, { 30, "10-30s" }, { 60, "30-60s" }, { 120, "60-120s" }, { math.huge, "120s+" } },
	Length = { { 30, "0-30s" }, { 60, "30-60s" }, { 120, "60-120s" }, { 180, "120-180s" }, { math.huge, "180s+" } },
	Screen = { { 5, "0-5s" }, { 15, "5-15s" }, { 60, "15-60s" }, { 300, "1-5m" }, { math.huge, "5m+" } },
	Fps = { { 30, "under 30" }, { 50, "30-50" }, { math.huge, "50+" } },
	Ping = { { 80, "under 80" }, { 150, "80-150" }, { 250, "150-250" }, { math.huge, "250+" } },
	Size = { { 480, "under 480" }, { 720, "480-720" }, { 1080, "720-1080" }, { 1440, "1080-1440" }, { math.huge, "1440+" } }, -- pixels high
	Score = { { 50, "under 50" }, { 70, "50-70" }, { math.huge, "70+" } }, -- the behaviour score (FairConfig)
}
function A.Range(name, v)
	for _, r in ipairs(A.Ranges[name]) do
		if v < r[1] then
			return r[2]
		end
	end
	return "Other"
end
local function labels(name)
	local out = {}
	for _, r in ipairs(A.Ranges[name]) do
		table.insert(out, r[2])
	end
	return out
end
local function pick(list, key)
	local out = {}
	for _, v in ipairs(list) do
		table.insert(out, v[key])
	end
	return out
end

A.Funnels = {
	Onboarding = { Once = "ever", Steps = { "Joined", "Loaded", "TitlePassed", "HomeShown", "TutorialStarted", "MoveDone", "AttackDone", "DefendDone", "AbilitiesDone", "UltimateDone", "TutorialFinished", "FighterPicked", "MatchStarted", "MatchFinished", "SecondMatch" },
		Client = { "Loaded", "TitlePassed", "HomeShown" } },
	Tutorial = { Steps = { "Opened", "Move", "Attack", "Defend", "Abilities", "Ultimate", "Finished" } }, -- (Ultimate done = the practice fight begins)
	Match = { Steps = { "ModePicked", "FighterLocked", "QueueStarted", "MatchFound", "ServerReady", "VersusShown", "RoundOne", "MatchFinished", "PlayedAgain" },
		Client = { "ModePicked" } },
	Ranked = { Once = "season", Steps = { "LockedSeen", "Unlocked", "Placement1", "Placement2", "Placement3", "Placement4", "Placement5", "FirstRank", "FirstPromotion", "Gold", "Lantern" },
		Client = { "LockedSeen" } },
	Arcade = { Steps = { "Started", "Stage1", "Stage2", "Stage3", "Stage4", "Stage5", "Stage6" } }, -- (Stage6 cleared = arcade complete)
	Shop = { Steps = { "Opened", "TabOpened", "Previewed", "BuyPressed", "ConfirmShown", "Bought" }, Client = { "Opened", "TabOpened", "Previewed", "BuyPressed", "ConfirmShown" } },
	Robux = { Steps = { "Shown", "BuyPressed", "PromptShown", "Paid", "Granted" }, Client = { "Shown", "BuyPressed", "PromptShown" } },
	BattlePass = { Once = "season", Steps = { "Opened", "Previewed", "FreeClaimed", "PremiumShown", "BuyPressed", "PremiumBought" }, Client = { "Opened", "Previewed", "PremiumShown", "BuyPressed" } },
	Group = { Steps = { "PromptShown", "Answered", "Joined" }, Client = { "PromptShown", "Answered" } },
	Session = { Steps = { "Joined", "HomeShown", "PlayOpened", "MatchStarted", "ThreeMatches", "TenMatches" }, Client = { "HomeShown", "PlayOpened" } },
}

A.Flows = {
	VsCpu = { Steps = { "Started", "RoundOne", "Finished", "Won" } },
	Training = { Steps = { "Opened", "DummyChanged", "HitboxesOn", "TwoMinutes" }, Client = { "HitboxesOn" } },
	Select = { Steps = { "Opened", "Browsed", "MoveRead", "Locked" }, Client = { "Opened", "Browsed", "MoveRead", "Locked" } },
	Report = { Steps = { "Opened", "CategoryPicked", "NoteTyped", "Submitted" }, Client = { "Opened", "CategoryPicked", "NoteTyped" } },
	Party = { Steps = { "InviteSent", "InviteReceived", "Accepted", "Joined", "QueuedTogether", "FinishedTogether" }, Starts = { "InviteSent", "InviteReceived", "Joined" } },
	Leave = { Steps = { "Pressed", "Warned", "Stayed", "Left" }, Client = { "Pressed", "Warned", "Stayed" } },
	Missions = { Steps = { "Viewed", "FirstDone", "AllDone" }, Client = { "Viewed" }, Starts = { "Viewed", "FirstDone" } },
	Settings = { Steps = { "Opened", "TabOpened", "Changed", "KeyChanged", "TouchEdited" }, Client = { "Opened", "TabOpened", "Changed", "KeyChanged", "TouchEdited" } },
	Board = { Steps = { "Opened", "TabChanged", "OwnRowSeen" }, Client = { "Opened", "TabChanged", "OwnRowSeen" } },
	Profile = { Steps = { "Opened", "LookChanged" }, Client = { "Opened" }, Starts = { "Opened", "LookChanged" } },
	Skins = { Steps = { "Previewed", "Bought", "Equipped", "UsedInMatch" }, Client = { "Previewed" }, Starts = { "Previewed", "Bought", "Equipped", "UsedInMatch" } }, -- (silent until skins are released)
	PassTiers = { Steps = { "Tier10", "Tier25", "Tier50" }, Starts = { "Tier10", "Tier25", "Tier50" } },
}

local modes = pick(Modes.List, "Id")
for _, m in ipairs({ "Cpu", "Arcade", "Knockout", "Private", "Training", "Tutorial" }) do
	table.insert(modes, m)
end
local fighters = pick(DuelConfig.Roster, "Name")
local pairings = {}
for _, a in ipairs(fighters) do
	for _, b in ipairs(fighters) do
		table.insert(pairings, a .. "_" .. b)
	end
end
local maps = {}
for id in pairs(Maps.ById) do
	table.insert(maps, id)
end
table.sort(maps)
local products, items, kinds, skins = {}, {}, { "Coins", "Bundle", "Season", "Skip", "Item", "Pass", "Club" }, { "None" }
for _, list in ipairs({ DuelConfig.Products.Passes, DuelConfig.Products.Coins, DuelConfig.Products.Bundles or {}, { DuelConfig.Cosmetics.Season.PremiumProduct, DuelConfig.Cosmetics.Season.TierSkip, { Key = "Club" } } }) do
	for _, p in ipairs(list) do
		table.insert(products, p.Key)
	end
end
for _, it in ipairs(DuelConfig.Shop.Items) do
	table.insert(items, it.Id)
	if it.Robux then
		table.insert(products, it.Robux.Key)
	end
	if it.Kind == "Skin" then
		table.insert(skins, it.Id)
	end
end
local who, details = { "Unknown" }, { "None", "Yes", "No", "Results", "Pause", "Profile", "Playtime", "Tutorial", "Feedback" }
for _, d in ipairs({ "Desktop", "Phone", "Tablet", "Console" }) do
	for _, i in ipairs({ "Keyboard", "Gamepad", "Touch" }) do
		table.insert(who, d .. " " .. i .. " New")
		table.insert(who, d .. " " .. i .. " Returning")
	end
end
local flowSteps, flowNames = {}, {}
for name, f in pairs(A.Flows) do
	table.insert(flowNames, name)
	for i, s in ipairs(f.Steps) do
		table.insert(flowSteps, i .. " " .. s)
	end
end
table.sort(flowNames)
for _, list in ipairs({ modes, DuelConfig.Ai.Order, { "audio", "access", "touch", "controls" }, pick(DuelConfig.Online.Boards, "Id"), pick(FairConfig.Categories, "Id"), DuelConfig.Cosmetics.Slots, { "stand", "block", "jump", "swing", "fight" } }) do
	for _, v in ipairs(list) do
		table.insert(details, v)
	end
end
local tutorialSteps = { "Prompt" }
for i = 1, 6 do
	table.insert(tutorialSteps, "Step" .. i)
end

A.Screens = { "Main", "Play", "Select", "MapSelect", "Party", "Shop", "Season", "Mastery", "Progress", "Profile", "Boards", "Rank", "Settings", "Credits", "Game" }
-- every button of every screen by its name, its number taken off (a card, a tile). A test builds the whole
-- interface and fails when a button is missing here
A.Buttons = {
	"Ability", "Btn_ACTION", "Btn_ARCADE", "Btn_Arrows", "Btn_BACK", "Btn_BOARDS", "Btn_BlockToggle", "Btn_CANCEL", "Btn_CASUAL1V", "Btn_CASUAL2V", "Btn_CHARACTERS", "Btn_CLAIMALL", "Btn_CLOSE",
	"Btn_CONFIRM", "Btn_CONTINUE", "Btn_CONTROLS", "Btn_CPULEVELEASY", "Btn_CPULEVELHARD", "Btn_CPULEVELNORMAL", "Btn_CPUMODE", "Btn_CREATE", "Btn_CREDITS", "Btn_DECLINE", "Btn_Edit", "Btn_FAVOURITE",
	"Btn_FEEDBACK", "Btn_FIGHTER", "Btn_FRIENDS", "Btn_HIDE", "Btn_HITBOXES", "Btn_Haptics", "Btn_INFINITEMETER", "Btn_INVITE", "Btn_INVITEFRIENDS", "Btn_JOIN", "Btn_KICK", "Btn_KIND", "Btn_Kind",
	"Btn_LADDER", "Btn_LEAVE", "Btn_LEAVETUTORIAL", "Btn_LEVEL", "Btn_LEVELEASY", "Btn_LEVELHARD", "Btn_LEVELNORMAL", "Btn_LargeText", "Btn_MAINMENU", "Btn_MAP", "Btn_MASTERY", "Btn_MODE", "Btn_MOVE",
	"Btn_Music", "Btn_NEXT", "Btn_NO", "Btn_OWNED", "Btn_OneHanded", "Btn_PARTY", "Btn_PAUSE", "Btn_PLANCASUAL", "Btn_PLANPRIVATE", "Btn_PLANRANKED", "Btn_PLAYTUTORIAL", "Btn_PLAYWITHCPUS", "Btn_PREMIUM",
	"Btn_PREV", "Btn_PRIVATEMATCH", "Btn_QUITTOMENU", "Btn_Quality", "Btn_RANK", "Btn_RANKED", "Btn_RANKED1V", "Btn_RANKED2V", "Btn_RATE", "Btn_REMATCH", "Btn_REPORT", "Btn_REROLL", "Btn_RESET",
	"Btn_RESETPOSITIONS", "Btn_RESUME", "Btn_REWARDS", "Btn_Reason", "Btn_ReduceFlash", "Btn_SAVE", "Btn_SEASON", "Btn_SELECT", "Btn_SEND", "Btn_SETTINGS", "Btn_SIDE", "Btn_SKIN", "Btn_SKIP", "Btn_START",
	"Btn_SWAP", "Btn_SWAPFIGHTER", "Btn_SafeColors", "Btn_Sfx", "Btn_Shake", "Btn_Simple", "Btn_StillMenus", "Btn_TRAINING", "Btn_TRAININGDATA", "Btn_TUTORIAL", "Btn_Ui", "Btn_VSCPU", "Btn_Voice",
	"Btn_WEAR", "Btn_WHO", "Btn_WORLD", "Btn_YES", "Card", "Chip_ALL", "Chip_BANNER", "Chip_BORDER", "Chip_BUNDLES", "Chip_COINS", "Chip_EMOTE", "Chip_EXCLUSIVE", "Chip_KO", "Chip_PASSES", "Chip_SKIN",
	"Chip_SPARK", "Chip_TITLE", "Chip_TRAIL", "Chip_ULTFX", "Chip_VICTORY", "Confirm", "End_AUREL", "End_BRAKKA", "End_GANTO", "End_GRIMHOLD", "End_KAGE", "End_KODI", "End_MARLO", "End_NYX",
	"End_ODO", "End_PIP", "End_RIME", "End_SEIRYU", "End_SUMI", "End_TESSHIN", "End_TINK", "End_VESPER", "End_VOLT", "Face_", "Feedback", "Free", "Key_Ability", "Key_Block", "Key_Burst", "Key_Dodge", "Key_Down",
	"Key_Emote", "Key_Grab", "Key_Heavy", "Key_Interact", "Key_Jump", "Key_Left", "Key_Light", "Key_Pause", "Key_Right", "Key_Ultimate", "Key_Up", "Load", "Map_BloodmoonThrone", "Map_GreatForge",
	"Map_LanternShrine", "Map_NeonRooftops", "Map_OldWood", "Map_PracticeHall", "Map_Random", "Map_ShatteredRealm", "Map_SunkenTemple", "Map_SunwingKeep", "Modal", "Move", "Opt_Boards", "Opt_Credits",
	"Opt_Feedback", "Opt_Play", "Opt_Profile", "Opt_Progress", "Opt_Season", "Opt_Select", "Opt_Settings", "Opt_Shop", "Opt_Tutorial", "Other", "Premium", "RankUp", "Report", "Slot", "Swatch",
	"Tab_ACCESS", "Tab_AUDIO", "Tab_Arcade", "Tab_CONTROLS", "Tab_Casual", "Tab_DAY", "Tab_EMOTES", "Tab_FEATURED", "Tab_LOCKER", "Tab_One", "Tab_PROFILE", "Tab_ROBUX", "Tab_Ranked", "Tab_SEASON",
	"Tab_SKINS", "Tab_Streak", "Tab_TOUCH", "Tab_Two", "Tab_VICTORY", "Tab_WEAPON", "Tab_WEEK", "Tier_Bronze", "Tier_Gold", "Tier_Jade", "Tier_Lantern", "Tier_Last", "Tier_Master", "Tier_Paper",
	"Tier_Silver", "Tier_Wood", "Tile", "Tile_Arcade", "Tile_Casual", "Tile_Cpu", "Tile_Party", "Tile_Ranked", "Tile_Train", "Tile_Tutorial", "TutorialPrompt", "Veil",
}
A.ErrorTypes = { "NilIndex", "NilCall", "Arithmetic", "Compare", "BadArgument", "Yield", "Asset" }
A.Sources = { "MatchWin", "MatchLoss", "MatchBonus", "FirstWinOfDay", "Streak", "ArcadeStage", "ArcadeClear", "Mission", "LevelUp", "Mastery", "Achievement", "LoginGift", "BattlePass", "RankReward", "Tutorial", "CoinPack", "Refund", "Club" }

A.Lists = {
	Who = who, Mode = modes, Fighter = fighters, Pair = pairings, Map = maps, Product = products, Item = items, Kind = kinds, Skin = skins,
	Flow = flowNames, FlowStep = flowSteps, Detail = details, YesNo = { "Yes", "No" }, Result = { "Win", "Loss", "Draw" }, End = { "KO", "Time", "Leave", "Draw" },
	Party = { "Solo", "Duo" }, Stat = { "MaxCombo", "Damage", "UltimatesUsed", "UltimatesLanded", "GrabsTried", "GrabsLanded", "PerfectBlocks" }, Slot = { "Q", "E", "R" },
	Phase = { "Versus", "Round", "Results" }, Penalty = { "Leave", "Disconnect", "Away", "Dodge" }, Category = pick(FairConfig.Categories, "Id"),
	From = { "Results", "Pause", "Profile", "Playtime", "Tutorial", "Feedback" }, Group = { "In the group", "Not in the group" }, Invite = { "Sent", "Accepted", "Declined", "Expired" },
	Screen = A.Screens, Button = A.Buttons, Device = { "Desktop", "Phone", "Tablet", "Console" }, Input = { "Keyboard", "Gamepad", "Touch" }, ErrorType = A.ErrorTypes,
	TutorialStep = tutorialSteps, Level = DuelConfig.Ai.Order, Season = { DuelConfig.Cosmetics.Season.Id }, Script = {}, -- (Script: Duels.Track fills in the game's own script names)
	Tab = { "Featured", "Skins", "Weapon", "Victory", "Emotes", "Profile", "Robux", "Locker" }, Currency = { "Coins", "Robux" }, ShopStep = A.Funnels.Shop.Steps,
	Rarity = { "None" },
	Wait = labels("Wait"), Length = labels("Length"), ScreenTime = labels("Screen"), Fps = labels("Fps"), Ping = labels("Ping"), Size = labels("Size"), Score = labels("Score"),
}
for _, t in ipairs(DuelConfig.Shop.Tiers) do
	table.insert(A.Lists.Rarity, t.Name)
end
table.insert(A.Lists.Rarity, DuelConfig.Shop.Special.Name)

-- what each funnel is broken down by (told with its first step: Roblox uses only those)
A.Funnels.Onboarding.Fields = { "Who" }
A.Funnels.Tutorial.Fields = { "Who", "YesNo" } -- (the first time?)
A.Funnels.Match.Fields = { "Who", "Mode", "Party" }
A.Funnels.Ranked.Fields = { "Who", "Mode" }
A.Funnels.Arcade.Fields = { "Who", "Fighter" }
A.Funnels.Shop.Fields = { "Who" }
A.Funnels.Robux.Fields = { "Who", "Product" }
A.Funnels.BattlePass.Fields = { "Who", "Season" }
A.Funnels.Group.Fields = { "Who", "From" }
A.Funnels.Session.Fields = { "Who" }

A.Events = {
	FlowStep = { "Flow", "FlowStep", "Detail" },
	TutorialSkipped = { "TutorialStep", "Who" },
	FirstWin = { "Mode", "Who" }, -- value = which match it was
	FighterPicked = { "Fighter", "Mode", "YesNo" }, -- (by the RANDOM button?)
	FighterResult = { "Fighter", "Mode", "Result" },
	FighterMatchup = { "Pair", "Result" },
	SkinUsed = { "Fighter", "Skin" },
	MapPicked = { "Map", "Mode", "YesNo" }, -- (by the player, or by the game?)
	MapResult = { "Map", "Mode", "Length" },
	MatchFinished = { "Mode", "Length", "End" }, -- value = seconds, once per match
	MatchStat = { "Stat", "Fighter", "Mode" }, -- value = the match's total
	AbilityUse = { "Slot", "Fighter", "Mode" }, -- value = uses in the match
	Rematch = { "Mode", "YesNo" },
	Leave = { "Mode", "Phase", "YesNo" }, -- (did it cost them anything?)
	AfkKick = { "Mode" },
	MatchDodge = { "Mode" },
	QueueTime = { "Mode", "Wait" }, -- value = seconds, a match was found
	QueueCancelled = { "Mode", "Wait" },
	QueueCpu = { "Mode", "Wait" }, -- gave up waiting for players and took CPU fighters
	ContinueUsed = { "Fighter", "Level" }, -- value = the stage
	ReportSubmitted = { "Category", "From" },
	ReportCancelled = { "FlowStep", "From" },
	PenaltyApplied = { "Penalty", "Mode" },
	BehaviourScoreBand = { "Score" },
	GroupStatus = { "Group", "Who" },
	GroupJoined = { "From", "Who" },
	FriendInvite = { "Invite" },
	ShopAction = { "ShopStep", "Tab", "Rarity" },
	ItemBought = { "Item", "Currency" },
	RobuxPurchase = { "Product", "Kind", "Who" }, -- value = Robux spent (0 = Roblox did not say, as for a pass)
	PromptCancelled = { "Product" },
	ButtonClicked = { "Screen", "Button" },
	ScreenViewed = { "Screen", "Device" },
	ScreenTime = { "Screen", "ScreenTime", "Device" },
	DeviceInfo = { "Device", "Input", "Size" },
	PerformanceBand = { "Fps", "Ping", "Device" },
	ClientError = { "Script", "ErrorType" },
}
A.Paths = { "Account", "BattlePass", "Mastery", "RankedOne", "RankedTwo", "Arcade" } -- progression

-- once-ever and once-a-season progress, saved with the profile: { On = onboarding step reached, M = matches started,
-- Won, Group, Match = { Id, Step, Mode, At } (the search a player was moved to another server in), Ranked, Pass = { S, N } }
local function int(v, hi)
	return type(v) == "number" and v == v and math.clamp(math.floor(v), 0, hi) or 0
end
local function mark(t)
	return type(t) == "table" and { S = type(t.S) == "string" and t.S:sub(1, 12) or "", N = int(t.N, 20) } or { S = "", N = 0 }
end
function A.Record(t, old)
	local fresh = type(t) ~= "table"
	t = fresh and {} or t
	local ranked = type(t.Ranked) == "table" and t.Ranked or {}
	local out = { On = fresh and old and 99 or int(t.On, 99), M = fresh and old and 99 or int(t.M, 99), Won = fresh and old or t.Won == true, Group = t.Group == true, Ranked = { One = mark(ranked.One), Two = mark(ranked.Two) }, Pass = mark(t.Pass) }
	local m = t.Match
	if type(m) == "table" and type(m.Id) == "string" and #m.Id <= 40 and Modes.Get(m.Mode) then
		out.Match = { Id = m.Id, Step = int(m.Step, 20), Mode = m.Mode, At = int(m.At, 2 ^ 40) }
	end
	return out
end

return A
