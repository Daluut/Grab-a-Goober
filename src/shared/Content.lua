--[[
	RIFT ASCENSION  -  CONTENT
	Script type : ModuleScript
	Name        : Content         (must be exactly "Content")
	Location    : ReplicatedStorage

	Menu-facing content that is not a combat number: items, raid cards, PvP modes, ranked divisions,
	news posts, featured activities and the tutorial script. Add entries here; the UI and the server
	both read this file, so a new item or news post needs no code changes.
]]

local Content = {}

----------------------------------------------------------------
-- ITEMS
-- Category: Clothing | Armour | Accessories | Weapons | Materials | Consumables | Cosmetics
-- Slot (equippable categories only): Clothing | Armour | Accessory | Weapon | Cosmetic
-- Stats: flat bonuses added to your stats while equipped. Stack: max per inventory entry.
-- Icon: pixel icon name in the client's Icons module. Use: what a consumable does (server-side).
----------------------------------------------------------------
Content.ItemCategories = { "Clothing", "Armour", "Accessories", "Weapons", "Materials", "Consumables", "Cosmetics" }
Content.Slots = { "Clothing", "Armour", "Accessory", "Weapon", "Cosmetic" }
Content.CategoryIcon = {
	Clothing = "Shirt", Armour = "Shield", Accessories = "Ring", Weapons = "Sword",
	Materials = "Crystal", Consumables = "Potion", Cosmetics = "Star",
}
Content.Items = {
	-- clothing
	TrainingGi = { Name = "Training Gi", Category = "Clothing", Slot = "Clothing", Rarity = "Common", Icon = "Shirt", Stats = { DEF = 1 }, Desc = "Plain and sturdy. Every legend started in one." },
	DriftwalkerCoat = { Name = "Driftwalker Coat", Category = "Clothing", Slot = "Clothing", Rarity = "Rare", Icon = "Shirt", Stats = { SPD = 3, DEF = 1 }, Desc = "A long coat that never seems to catch the wind." },
	-- armour
	BambooPlate = { Name = "Bamboo Plate", Category = "Armour", Slot = "Armour", Rarity = "Common", Icon = "Shield", Stats = { DEF = 2 }, Desc = "Light lacquered bamboo strips." },
	IronMonkGuard = { Name = "Iron Monk Guard", Category = "Armour", Slot = "Armour", Rarity = "Uncommon", Icon = "Shield", Stats = { DEF = 4, SPD = -1 }, Desc = "Heavy temple armour. Slows you a little." },
	-- accessories
	TravelersBand = { Name = "Traveler's Band", Category = "Accessories", Slot = "Accessory", Rarity = "Common", Icon = "Ring", Stats = { SPD = 1 }, Desc = "A worn wristband from the road." },
	RiftPendant = { Name = "Rift Pendant", Category = "Accessories", Slot = "Accessory", Rarity = "Epic", Icon = "Ring", Stats = { ENG = 4, POT = 1 }, Desc = "A shard of the Fracture, humming quietly." },
	-- weapons
	WoodenBo = { Name = "Wooden Bo", Category = "Weapons", Slot = "Weapon", Rarity = "Common", Icon = "Staff", Stats = { STR = 1 }, Desc = "A practice staff. Hits harder than it looks." },
	ValleyBlade = { Name = "Valley Blade", Category = "Weapons", Slot = "Weapon", Rarity = "Uncommon", Icon = "Sword", Stats = { STR = 3 }, Desc = "Forged in Dragonfist Valley." },
	EmberGauntlets = { Name = "Ember Gauntlets", Category = "Weapons", Slot = "Weapon", Rarity = "Legendary", Icon = "Fist", Stats = { STR = 6, ENG = 2 }, Desc = "Still warm from the Bandit King's forge." },
	-- materials
	RiftShard = { Name = "Rift Shard", Category = "Materials", Rarity = "Uncommon", Icon = "Crystal", Stack = 999, Desc = "Crystallised Rift energy. Used for upgrades (coming in Phase 7)." },
	SpiritThread = { Name = "Spirit Thread", Category = "Materials", Rarity = "Rare", Icon = "Crystal", Stack = 999, Desc = "Thread spun from a wisp. Used for crafting (coming in Phase 7)." },
	-- consumables
	-- ability scrolls: use one to learn its ability for good (dropped by enemies, see Content.EnemyDrops)
	Scroll_InfernoWave = { Name = "Scroll: Inferno Wave", Category = "Consumables", Rarity = "Rare", Icon = "Scroll", Stack = 99, Use = { Ability = "InfernoWave" }, Desc = "Read it to learn Inferno Wave, a burning beam." },
	Scroll_GlacierBloom = { Name = "Scroll: Glacier Bloom", Category = "Consumables", Rarity = "Rare", Icon = "Scroll", Stack = 99, Use = { Ability = "GlacierBloom" }, Desc = "Read it to learn Glacier Bloom, a freezing burst." },
	Scroll_GaleDash = { Name = "Scroll: Gale Dash", Category = "Consumables", Rarity = "Epic", Icon = "Scroll", Stack = 99, Use = { Ability = "GaleDash" }, Desc = "Read it to learn Gale Dash, a piercing wind rush." },
	SmallElixir = { Name = "Small Elixir", Category = "Consumables", Rarity = "Common", Icon = "Potion", Stack = 99, Use = { HealPct = 0.3 }, Desc = "Restores 30% HP. Use it while in a world." },
	KiTonic = { Name = "Ki Tonic", Category = "Consumables", Rarity = "Uncommon", Icon = "Potion", Stack = 99, Use = { EnergyPct = 0.5 }, Desc = "Restores 50% energy. Use it while in a world." },
	-- cosmetics
	RiftCrown = { Name = "Rift Crown", Category = "Cosmetics", Slot = "Cosmetic", Rarity = "Mythical", Icon = "Star", Stats = {}, Desc = "A crown of frozen Rift light. Only from Extreme raids." },
	FoundersScarf = { Name = "Founder's Scarf", Category = "Cosmetics", Slot = "Cosmetic", Rarity = "Legendary", Icon = "Star", Stats = {}, Desc = "For the first fighters of the Rift. Pure style, no stats." },
}
-- Every new fighter gets these (id, count)
-- what regular enemies can drop (on top of gold and XP). Chance per kill, per player who gets the kill.
Content.EnemyDrops = {
	Thug = { { Item = "SmallElixir", Chance = 0.06 }, { Item = "RiftShard", Chance = 0.08 } },
	Bandit = { { Item = "SmallElixir", Chance = 0.06 }, { Item = "Scroll_InfernoWave", Chance = 0.025 } },
	KiStudent = { { Item = "KiTonic", Chance = 0.08 }, { Item = "Scroll_InfernoWave", Chance = 0.03 } },
	IronMonk = { { Item = "RiftShard", Chance = 0.15 }, { Item = "Scroll_GaleDash", Chance = 0.025 } },
	MistGenin = { { Item = "SpiritThread", Chance = 0.1 }, { Item = "Scroll_GlacierBloom", Chance = 0.03 } },
	ShurikenAce = { { Item = "KiTonic", Chance = 0.1 }, { Item = "Scroll_GlacierBloom", Chance = 0.03 } },
	SwampOgre = { { Item = "SmallElixir", Chance = 0.12 }, { Item = "RiftShard", Chance = 0.25 } },
}

Content.StarterItems = { { "TrainingGi", 1 }, { "WoodenBo", 1 }, { "TravelersBand", 1 }, { "SmallElixir", 3 }, { "KiTonic", 2 }, { "RiftShard", 5 }, { "FoundersScarf", 1 } }

----------------------------------------------------------------
-- RAIDS (the menu card; the fight itself uses Config.Enemies + Config.Worlds)
----------------------------------------------------------------
Content.Raids = {
	{
		Id = "Fracture", Boss = "RiftTyrant", World = "Rift", Name = "The Fracture", BossTitle = "Rift Tyrant Vexxar",
		Desc = "A tyrant who feeds on collapsing worlds. He tears the arena apart as his health drops.",
		Level = 22, PartySize = 4, Accent = Color3.fromRGB(190, 90, 255),
		Phases = {
			"PHASE 1 - Rift Tyrant tests you with rushes and energy volleys.",
			"PHASE 2 (50% HP) - ENRAGED: faster attacks and shorter cooldowns.",
			"PHASE 3 (20% HP) - The Fracture collapses: meteors rain on the arena.",
		},
		-- HPMult / AtkMult scale the boss. Requires = the difficulty to clear first. Drops roll per player per clear.
		Difficulties = {
			{ Name = "Normal", Available = true, HPMult = 1, AtkMult = 1, Gems = 5, Drops = {}, Rewards = { "Spirit Sun (ultimate) - 20%", "9000 XP, 1200 Gold", "5 Gems" } },
			{ Name = "Hard", Available = true, Requires = "Normal", HPMult = 1.8, AtkMult = 1.35, Gems = 15, Drops = { { Item = "RiftPendant", Chance = 0.15 } }, Rewards = { "Rift Pendant - 15%", "15 Gems", "Clear Normal first" } },
			{ Name = "Extreme", Available = true, Requires = "Hard", HPMult = 3, AtkMult = 1.8, Gems = 40, Drops = { { Item = "EmberGauntlets", Chance = 0.1 }, { Item = "RiftCrown", Chance = 0.05 } }, Rewards = { "Ember Gauntlets - 10%", "Rift Crown cosmetic - 5%", "40 Gems", "Clear Hard first" } },
		},
	},
}

----------------------------------------------------------------
-- SHOP  (Systems/Shop.lua). Everything is bought with Gold or Rift Gems earned in play.
-- Offer: Id, Tab, Price, Currency ("Gold" | "Gems"), and Item (+ N) or Grant (a profile counter).
-- One offer from DealPool is the Daily Deal: Discount off, once per player per day.
----------------------------------------------------------------
Content.Shop = {
	Tabs = { "Featured", "Gear", "Items", "Special" },
	Offers = {
		{ Id = "Elixir5", Tab = "Items", Item = "SmallElixir", N = 5, Price = 250, Currency = "Gold", Badge = "Value" },
		{ Id = "Elixir", Tab = "Items", Item = "SmallElixir", N = 1, Price = 60, Currency = "Gold" },
		{ Id = "Tonic", Tab = "Items", Item = "KiTonic", N = 1, Price = 90, Currency = "Gold" },
		{ Id = "Shards", Tab = "Items", Item = "RiftShard", N = 5, Price = 400, Currency = "Gold" },
		{ Id = "Gi", Tab = "Gear", Item = "TrainingGi", Price = 250, Currency = "Gold" },
		{ Id = "Bo", Tab = "Gear", Item = "WoodenBo", Price = 200, Currency = "Gold" },
		{ Id = "Plate", Tab = "Gear", Item = "BambooPlate", Price = 300, Currency = "Gold" },
		{ Id = "Band", Tab = "Gear", Item = "TravelersBand", Price = 400, Currency = "Gold" },
		{ Id = "Blade", Tab = "Gear", Item = "ValleyBlade", Price = 900, Currency = "Gold", Badge = "Hot" },
		{ Id = "Guard", Tab = "Gear", Item = "IronMonkGuard", Price = 1500, Currency = "Gold" },
		{ Id = "Coat", Tab = "Gear", Item = "DriftwalkerCoat", Price = 1800, Currency = "Gold" },
		{ Id = "Inferno", Tab = "Special", Item = "Scroll_InfernoWave", Price = 2500, Currency = "Gold" },
		{ Id = "Glacier", Tab = "Special", Item = "Scroll_GlacierBloom", Price = 3000, Currency = "Gold" },
		{ Id = "RaceSpin", Tab = "Special", Grant = "RaceSpins", Name = "Race Spin", Icon = "Crest", Rarity = "Epic", Desc = "One more roll at the Bloodline Rift.", Price = 40, Currency = "Gems", Badge = "Hot" },
		{ Id = "StatReroll", Tab = "Special", Grant = "StatRerolls", Name = "Stat Reroll", Icon = "Dice", Rarity = "Rare", Desc = "Re-roll your base stats once.", Price = 25, Currency = "Gems" },
	},
	Featured = { "Blade", "Elixir5", "RaceSpin", "Inferno" },
	DealPool = { "Blade", "Guard", "Coat", "Inferno", "Glacier", "Elixir5", "Shards" },
	Discount = 0.5,
}

----------------------------------------------------------------
-- PVP
----------------------------------------------------------------
-- Queue = matchmade by Systems/Arena (Players per match). Ranked = rating changes.
Content.PvPModes = {
	{ Id = "Casual1v1", Name = "1v1 Casual", Desc = "Jump into the Colosseum and duel anyone there. No rating on the line.", Available = true, World = "Colosseum", Art = "Duel" },
	{ Id = "Ranked1v1", Name = "1v1 Ranked", Desc = "Matchmade duels for rating. Beat stronger players to climb faster.", Available = true, Queue = true, Ranked = true, Players = 2, World = "Colosseum", Art = "DuelRanked" },
	{ Id = "Casual2v2", Name = "2v2 Casual", Desc = "Matchmade tag-team fights with a random partner. No rating.", Available = true, Queue = true, Players = 4, World = "Colosseum", Art = "Team" },
	{ Id = "Ranked2v2", Name = "2v2 Ranked", Desc = "Matchmade team battles for rating. Climb the divisions together.", Available = true, Queue = true, Ranked = true, Players = 4, World = "Colosseum", Art = "TeamRanked" },
}
Content.Divisions = {
	{ Name = "Bronze", Rating = 0, Color = Color3.fromRGB(205, 127, 50) },
	{ Name = "Silver", Rating = 1100, Color = Color3.fromRGB(200, 205, 215) },
	{ Name = "Gold", Rating = 1250, Color = Color3.fromRGB(255, 200, 70) },
	{ Name = "Platinum", Rating = 1400, Color = Color3.fromRGB(110, 230, 210) },
	{ Name = "Diamond", Rating = 1600, Color = Color3.fromRGB(120, 170, 255) },
	{ Name = "Mythic", Rating = 1850, Color = Color3.fromRGB(255, 70, 110) },
}
function Content.DivisionFor(rating)
	local best, nextD = Content.Divisions[1], nil
	for i, d in ipairs(Content.Divisions) do
		if rating >= d.Rating then
			best, nextD = d, Content.Divisions[i + 1]
		end
	end
	return best, nextD
end

----------------------------------------------------------------
-- HOME SCREEN
----------------------------------------------------------------
Content.News = {
	{ Tag = "UPDATE", Title = "A whole new interface", Body = "Every menu has been rebuilt: Home, Character, Inventory, Abilities, Races and more.", Color = Color3.fromRGB(90, 220, 255) },
	{ Tag = "RACES", Title = "Six bloodlines", Body = "Human, Astral, Demonborn, Spiritborn, Celestial and the Mythical Ancient Bloodline.", Color = Color3.fromRGB(190, 110, 255) },
	{ Tag = "EVENT", Title = "Founder's Scarf", Body = "Every fighter who joins during early access keeps the Founder's Scarf forever.", Color = Color3.fromRGB(255, 200, 80) },
	{ Tag = "SOON", Title = "Raids & Ranked", Body = "Raid matchmaking, Hard/Extreme raids and ranked PvP arrive in Phase 6.", Color = Color3.fromRGB(255, 90, 110) },
}
-- One featured activity per day (rotates by date)
Content.Featured = {
	{ Name = "Training Day", Desc = "Train at the Nexus stations and earn bonus XP from every session.", Action = "Training", Icon = "Dumbbell" },
	{ Name = "Bandit Uprising", Desc = "Bandits are raiding Dragonfist Valley. Drive them out!", Action = "World:Dragonfist", Icon = "Sword" },
	{ Name = "Colosseum Night", Desc = "Prove yourself in the Colosseum duels.", Action = "PvP", Icon = "Swords" },
	{ Name = "Rift Watch", Desc = "The Fracture is unstable. Gather a party and face Vexxar.", Action = "Raids", Icon = "Skull" },
}

----------------------------------------------------------------
-- TUTORIAL
-- Menu tour: Target is a UI element id the App registers (nav tabs, home buttons). Shown once after creation.
-- World basics: each step completes when the player performs the action (checked by the world client).
----------------------------------------------------------------
Content.MenuTour = {
	{ Target = nil, Title = "Welcome, fighter", Body = "This is your home base. Everything in the game is one click away." },
	{ Target = "NavBar", Title = "Navigation", Body = "These tabs take you to every part of the game. Press M in a world to come back here." },
	{ Target = "Nav:CHARACTER", Title = "Character", Body = "Level up, spend stat points and see exactly what each one does." },
	{ Target = "Nav:ABILITIES", Title = "Abilities", Body = "Equip techniques to keys 1-4 and your ultimate to R. Using them raises their mastery." },
	{ Target = "Nav:SHOP", Title = "Shop", Body = "Spend the gold and gems you earn on gear, potions and race spins. A new half-price deal every day." },
	{ Target = "Home:EnterWorld", Title = "Enter the world", Body = "Ready? Enter a world to learn the basics of combat." },
}
Content.WorldTutorial = {
	{ Id = "Move", Text = "Move with A / D", Mobile = "Move with the joystick" },
	{ Id = "Jump", Text = "Jump with SPACE (press again in the air to double jump)", Mobile = "Tap JUMP" },
	{ Id = "Light", Text = "Basic attack with Z", Mobile = "Tap HIT" },
	{ Id = "Heavy", Text = "Heavy attack with X", Mobile = "Tap HEAVY" },
	{ Id = "Dash", Text = "Dash with SHIFT", Mobile = "Tap DASH" },
	{ Id = "Block", Text = "Hold C to block (time it right to parry)", Mobile = "Hold BLOCK" },
	{ Id = "Charge", Text = "Hold V to charge energy", Mobile = "Hold CHARGE" },
	{ Id = "Ability", Text = "Use an ability with 1", Mobile = "Tap ability slot 1" },
}

----------------------------------------------------------------
-- WORLD CARDS (world select screen). Worlds themselves are in Config.Worlds.
----------------------------------------------------------------
Content.WorldInfo = {
	Nexus = { Tag = "HUB", Desc = "The city between worlds. Training grounds, the stylist and the power leaderboard.", Color = Color3.fromRGB(90, 200, 255) },
	Dragonfist = { Tag = "MARTIAL ARTS", Desc = "Mountain dojos and bandit camps. Where every fighter learns to fight.", Color = Color3.fromRGB(255, 150, 70) },
	Mistwood = { Tag = "ANCIENT FOREST", Desc = "A fog-drowned forest of shinobi clans and tricks.", Color = Color3.fromRGB(120, 220, 150) },
	Colosseum = { Tag = "PVP ARENA", Desc = "Duel other players. Win to raise your rating.", Color = Color3.fromRGB(255, 90, 110) },
	Rift = { Tag = "RAID", Desc = "The Fracture. Rift Tyrant Vexxar waits inside.", Color = Color3.fromRGB(190, 110, 255) },
	Corsair = { Tag = "COMING SOON", Desc = "Pirate isles on a sea of clouds.", Color = Color3.fromRGB(80, 170, 255) },
	Netherveil = { Tag = "COMING SOON", Desc = "A volcanic battlefield where demons wage war.", Color = Color3.fromRGB(255, 80, 50) },
	NeoArcadia = { Tag = "COMING SOON", Desc = "A neon future city of cyber-ninjas and mechs.", Color = Color3.fromRGB(80, 255, 230) },
	Empyrean = { Tag = "COMING SOON", Desc = "The throne at the top of the multiverse.", Color = Color3.fromRGB(255, 220, 120) },
}

----------------------------------------------------------------
-- STORY (future expansion - shown as a locked teaser)
----------------------------------------------------------------
Content.Story = {
	Title = "Chapter One: The Fracture",
	Teaser = "Something broke beyond the edge of the known worlds. Someone out there knows what you are. You don't - yet.",
	Status = "Story mode begins after the multiplayer game is complete (Phase 9).",
}

return Content
