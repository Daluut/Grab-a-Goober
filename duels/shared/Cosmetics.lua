--[[
	COSMETICS  (ReplicatedStorage.Duels.Cosmetics)   the PIXEL CLASH cosmetic catalogue (data, and the few
	pure rules the server and the shop share, at the end of the file)
	DuelConfig merges Items into DuelConfig.Shop.Items (so DuelConfig.ShopById finds every item), Passes into
	DuelConfig.Products.Passes and Bundles into DuelConfig.Products.Bundles. Nothing here changes a fight: every
	item only changes how a fighter, an effect or a name LOOKS. No random rewards anywhere: every price and every
	bundle's contents are shown before buying.

	KINDS (what an item is, and the slot it goes in when equipped):
	  Skin     a fighter's costume colours (palette swap of their own sheets, tools/skin_sheets.py); one per fighter.
	           Weapons are drawn into the fighter sprites, so a skin recolours the weapon with the costume (there is
	           no separate weapon skin: that needs weapon art drawn apart from the bodies).
	  Trail    the colour of the pixel smear every swing draws (Fx swings)
	  Spark    the colour of the sparks your hits throw (Fx hits)
	  UltFx    your ultimate cut-in's two colours (Fx.Ultimate)
	  Victory  a celebration around you on the results podium when you win (CosmeticFx.Victory)
	  (Intro: retired in C74. Every fighter now has their own entrance for free, DuelConfig.Entrances; the intro
	  items that were owned are refunded in coins once, Profile SchemaVersion 6, Cosmetics.Retired)
	  Emote    a pixel sticker bubble over your fighter on the EMOTE key (CosmeticFx.Emote; server rate-limited)
	  Border   the frame round your portrait on the versus, results and profile screens
	  Banner   your NAMEPLATE colour on the versus and results screens
	  Title    the line under your name there
	An item: { Id, Kind, Name, Desc, Price (coins) | Source (where it comes from: never sold for coins), Color,
	  Color2, Style (Trail / Victory / Border look), Sticker (Emote), Fighter + Sheets + Recolor (Skin),
	  Anim = "Embers" | "Shine" (a Banner that moves: CosmeticFx.Banner), Dye (Skin: named dyes instead of a hue turn),
	  Swatch (Skin: its colour chip), Club = true (usable only while subscribed to the PIXEL CLASH CLUB), Season = "S1" (from that season) }
	A Skin with an image id of 0 is not uploaded yet: not sold, not shown (DuelConfig.Products' rule for ids).
	UltSheet (KODI, VOLT): the skin's copy of the fighter's ultimate-only sheet (<SkinId>_2.png); 0 = the
	skin is still sold and shown, its ultimate uses stand-in poses from its own first sheet meanwhile.

	IDS YOU CREATE ON THE CREATOR HUB (all 0 / "" here until then; a 0 product is never shown or prompted):
	  Passes   (Monetization > Passes):             Products.Passes in DuelConfig + Cosmetics.Passes below
	  Products (Monetization > Developer Products):  coin packs in DuelConfig.Products.Coins, Cosmetics.Bundles,
	                                                 Cosmetics.Season.PremiumProduct
	  Subscription (Monetization > Subscriptions):   Cosmetics.Club.Id ("EXP-...")
	  Skin art (Creator Hub > Development Items > Decals, the image id):  each skin's Sheets
]]
local Cosmetics = {}
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Cosmetics.Kinds = {
	Skin = { Label = "CHARACTER SKIN", Plural = "SKINS", PerFighter = true },
	Trail = { Label = "ATTACK TRAIL", Plural = "TRAILS" },
	Spark = { Label = "HIT EFFECT", Plural = "HIT EFFECTS" },
	UltFx = { Label = "ULTIMATE EFFECT", Plural = "ULTIMATE FX" },
	Victory = { Label = "VICTORY ANIMATION", Plural = "VICTORY" },
	Emote = { Label = "EMOTE", Plural = "EMOTES" },
	Ko = { Label = "K.O. EFFECT", Plural = "K.O. EFFECTS" }, -- over whoever your team knocks out
	Border = { Label = "PROFILE BORDER", Plural = "BORDERS" },
	Banner = { Label = "NAMEPLATE", Plural = "NAMEPLATES" },
	Title = { Label = "PLAYER TITLE", Plural = "TITLES" },
}
-- the order slots are listed, saved and sent in (Skin is per fighter: Equipped.Skins[fighterName])
Cosmetics.Slots = { "Trail", "Spark", "UltFx", "Victory", "Ko", "Emote", "Border", "Banner", "Title" }

-- the shop's categories, in order (Kinds: what each one lists; Featured / Bundles / Vip are built in the shop)
Cosmetics.Categories = {
	{ Key = "Featured", Label = "FEATURED", Icon = "Star" },
	-- THE ROBUX STORE: everything bought with Robux in one place (coin packs, Robux-only cosmetics, bundles,
	-- passes, the club, the season's premium track); Groups are its chips
	{ Key = "Robux", Label = "ROBUX STORE", Icon = "Coin", Groups = { "Coins", "Exclusive", "Bundles", "Passes" } },
	{ Key = "Skins", Label = "CHARACTER SKINS", Icon = "Fight", Kinds = { "Skin" } },
	{ Key = "Weapon", Label = "WEAPON EFFECTS", Icon = "Fight", Kinds = { "Trail", "Spark", "UltFx", "Ko" } },
	{ Key = "Victory", Label = "VICTORY ANIMATIONS", Icon = "Medal", Kinds = { "Victory" } },
	{ Key = "Emotes", Label = "EMOTES", Icon = "Wave", Kinds = { "Emote" } },
	{ Key = "Profile", Label = "PROFILE COSMETICS", Icon = "Profile", Kinds = { "Banner", "Border", "Title" } },
}
-- SKINS OUT: the character skins players can see, buy and wear, by Id. EMPTY until after the public release: no
-- SKINS strip on CHARACTERS, no SKINS tab in the shop, nobody wears one. What somebody already owns stays saved.
-- TO RELEASE A BATCH: make the art again from the fighter's current drawings (the palette sheets below were made
-- from the first drawings), put the new image ids in Sheets, then add the Ids here: { "SkinKage", "SkinKodi" }
Cosmetics.SkinsOut = {}
-- FEATURED: hand-picked, in this order (anything not on sale or not uploaded is skipped)
Cosmetics.Featured = { "BundleStorm", "SkinKodi", "VictoryFireworks", "TrailComet", "UltGold", "VictoryLanterns", "EmoteFire", "BorderDragon", "SkinAurel", "BundleNight" }

-- loadout presets (save everything equipped, put it back in one press); the Loadouts pass adds Extra
Cosmetics.Loadouts = { Base = 2, Extra = 3, NameMax = 16 }
-- emotes: one per this many seconds, and never during the ultimate cut-in
Cosmetics.EmoteGap = 3
Cosmetics.EmoteTime = 1.8 -- how long the bubble stays up
-- THE EMOTE WHEEL: one button opens it, up to WheelSize emotes on it. FreeEmotes everyone owns from the start
-- (on the wheel already); the others (coins, the Emote Pack, the Supporter Pack, the season) go on it when
-- bought, or from SHOP > EMOTES (ADD TO WHEEL / TAKE OFF). Saved as Equipped.Wheel (nil: the default wheel).
Cosmetics.WheelSize = 8
Cosmetics.FreeEmotes = { "EmoteGG", "EmoteWow", "EmoteHmm" }
-- emotes that used to cost coins and are free now: what each one cost (paid back once, Profile SchemaVersion 7)
Cosmetics.MadeFree = { EmoteGG = 150, EmoteWow = 150, EmoteHmm = 150 }

Cosmetics.Items = {
	-- CHARACTER SKINS: one costume per fighter (Recolor = { hue turn in degrees, saturation x, brightness x [, grey tint hue, grey tint amount] })
	{ Id = "SkinKodi", Kind = "Skin", Fighter = 1, Name = "KODI: GLACIER HIDE", Price = 1000, Sheets = { 110095831571087 }, UltSheet = 130186663325756, Recolor = { 200, 0.95, 0.95 }, Desc = "A pelt bleached by the long winter." },
	{ Id = "SkinVolt", Kind = "Skin", Fighter = 2, Name = "VOLT: RED ALERT", Price = 1000, Sheets = { 121586626515025 }, UltSheet = 78377795563414, Recolor = { 150, 1.8, 0.9 }, Desc = "Armour painted for the emergency shift." },
	{ Id = "SkinGanto", Kind = "Skin", Fighter = 3, Name = "GANTO: JADE VOW", Price = 1000, Sheets = { 105524284339611 }, Recolor = { 110, 0.9, 0.95 }, Desc = "The robes of the inner temple." },
	{ Id = "SkinOdo", Kind = "Skin", Fighter = 4, Name = "ODO: AUTUMN WARDEN", Price = 1000, Sheets = { 116618246360355 }, Recolor = { -20, 1.2, 1 }, Desc = "The forest's colours after the first frost." },
	{ Id = "SkinBrakka", Kind = "Skin", Fighter = 5, Name = "BRAKKA: BLUE IRON", Price = 1000, Sheets = { 119638078438083 }, Recolor = { 190, 0.9, 0.95 }, Desc = "Furs from the northern ridge, iron to match." },
	{ Id = "SkinSeiryu", Kind = "Skin", Fighter = 6, Name = "SEIRYU: AMETHYST SAGE", Price = 1000, Sheets = { 77878248115741 }, Recolor = { 60, 2.2, 1 }, Desc = "Robes dyed in the old capital." },
	{ Id = "SkinMarlo", Kind = "Skin", Fighter = 7, Name = "MARLO: SODIUM NIGHTS", Price = 1000, Sheets = { 98802221281874 }, Recolor = { 170, 1.05, 1 }, Desc = "Under the orange street lamps." },
	{ Id = "SkinNyx", Kind = "Skin", Fighter = 8, Name = "NYX: GREEN SIGNAL", Price = 1000, Sheets = { 96007657421089 }, Recolor = { -120, 1.1, 1 }, Desc = "Every light on the board says go." },
	{ Id = "SkinRime", Kind = "Skin", Fighter = 9, Name = "RIME: BLOOD MOON", Price = 1000, Sheets = { 95388820603340 }, Recolor = { 150, 1.1, 0.9 }, Desc = "Ice that froze under a red sky." },
	{ Id = "SkinLin", Kind = "Skin", Fighter = 10, Name = "SUMI: PLUM BLOSSOM", Price = 1000, Sheets = { 0, 0, 0, 0 }, Recolor = { 170, 0.9, 1.05 }, Desc = "A coat dyed for the spring festival." }, -- (was LIN's: the id stays, so whoever owns it keeps it)
	{ Id = "SkinTink", Kind = "Skin", Fighter = 11, Name = "TINK: COBALT COIL", Price = 1000, Sheets = { 115833843406134 }, Recolor = { 180, 1, 1 }, Desc = "Painted in the workshop's spare blue." },
	{ Id = "SkinAurel", Kind = "Skin", Fighter = 12, Name = "AUREL: VERDIGRIS", Price = 1000, Sheets = { 117548310103494 }, Recolor = { 150, 1, 1, 30, 0.2 }, Desc = "Bronze armour gone green with age." },
	{ Id = "SkinPip", Kind = "Skin", Fighter = 13, Name = "PIP: MIDNIGHT INK", Price = 1000, Sheets = { 88440087120885 }, Recolor = { 200, 1, 0.9 }, Desc = "Read by lantern after lights out." },
	{ Id = "SkinGrimhold", Kind = "Skin", Fighter = 14, Name = "GRIMHOLD: FORGE-BORN", Price = 1000, Sheets = { 139703191627971 }, Recolor = { 0, 1, 1, 10, 0.45 }, Desc = "Still glowing from the foundry." },
	{ Id = "SkinTesshin", Kind = "Skin", Fighter = 15, Name = "TESSHIN: INDIGO THREAD", Price = 1000, Sheets = { 116899999001113 }, Recolor = { 220, 0.9, 1 }, Desc = "The thread dyed the colour of deep water." },
	{ Id = "SkinKage", Kind = "Skin", Fighter = 16, Name = "KAGE: CRIMSON SHADE", Price = 1000, Sheets = { 105748904670102 }, Recolor = { 140, 2.4, 1.15 }, Desc = "A shadow cast by a red lantern." },
	{ Id = "SkinVesper", Kind = "Skin", Fighter = 17, Name = "VESPER: RED VELVET", Price = 1000, Sheets = { 94296577974578 }, Recolor = { 70, 1.8, 1.2 }, Desc = "Dressed for the high-stakes table." },

	-- ATTACK TRAILS: the swing smear's colour
	{ Id = "TrailEmber", Kind = "Trail", Name = "EMBER TRAIL", Price = 200, Color = rgb(255, 120, 40), Desc = "Every swing leaves a line of coals." },
	{ Id = "TrailFrost", Kind = "Trail", Name = "FROST TRAIL", Price = 200, Color = rgb(150, 220, 255), Desc = "Cold enough to see your breath." },
	{ Id = "TrailJade", Kind = "Trail", Name = "JADE TRAIL", Price = 250, Color = rgb(90, 230, 140) },
	{ Id = "TrailSakura", Kind = "Trail", Name = "SAKURA TRAIL", Price = 250, Color = rgb(255, 150, 200) },
	{ Id = "TrailComet", Kind = "Trail", Name = "COMET TRAIL", Price = 450, Color = rgb(255, 246, 200), Desc = "White-hot, like a falling star." },
	{ Id = "TrailVoid", Kind = "Trail", Name = "VOID TRAIL", Price = 450, Color = rgb(150, 80, 255) },

	-- ULTIMATE EFFECTS: the cut-in's two colours (your fighter's own emblem, recoloured)
	{ Id = "UltGold", Kind = "UltFx", Name = "GOLDEN HOUR", Price = 700, Color = rgb(255, 214, 80), Color2 = rgb(255, 250, 220), Desc = "Your ultimate, cast in gold." },
	{ Id = "UltVoid", Kind = "UltFx", Name = "VOIDLIGHT", Price = 700, Color = rgb(150, 70, 255), Color2 = rgb(30, 10, 60) },
	{ Id = "UltSakura", Kind = "UltFx", Name = "PETAL STORM", Price = 600, Color = rgb(255, 140, 190), Color2 = rgb(255, 236, 244) },
	{ Id = "UltFrost", Kind = "UltFx", Name = "WHITEOUT", Price = 600, Color = rgb(170, 230, 255), Color2 = rgb(255, 255, 255) },

	-- VICTORY ANIMATIONS: around you on the results podium
	{ Id = "VictoryConfetti", Kind = "Victory", Name = "CONFETTI STORM", Price = 500, Style = "Confetti", Color = rgb(255, 214, 80), Color2 = rgb(90, 200, 255) },
	{ Id = "VictoryLanterns", Kind = "Victory", Name = "LANTERN RISE", Price = 650, Style = "Lanterns", Color = rgb(255, 150, 60), Color2 = rgb(255, 230, 150), Desc = "Paper lanterns drift up behind the champion." },
	{ Id = "VictoryThunder", Kind = "Victory", Name = "THUNDER CROWN", Price = 800, Style = "Thunder", Color = rgb(120, 220, 255), Color2 = rgb(255, 255, 255) },
	{ Id = "VictoryPetals", Kind = "Victory", Name = "PETAL FALL", Price = 650, Style = "Petals", Color = rgb(255, 150, 200), Color2 = rgb(255, 230, 240) },
	{ Id = "VictoryFireworks", Kind = "Victory", Name = "PIXEL FIREWORKS", Price = 900, Style = "Fireworks", Color = rgb(255, 90, 110), Color2 = rgb(255, 220, 90), Desc = "Bursts of pixels over the podium." },

	-- INTRO ANIMATIONS: on your fighter as round 1 starts

	-- EMOTES: a pixel sticker in a bubble over your fighter
	{ Id = "EmoteGG", Kind = "Emote", Name = "GG", Sticker = "GG", Free = true, Source = "Free for everyone" },
	{ Id = "EmoteWow", Kind = "Emote", Name = "WOW!", Sticker = "Bang", Free = true, Source = "Free for everyone" },
	{ Id = "EmoteHmm", Kind = "Emote", Name = "HMM?", Sticker = "Ask", Free = true, Source = "Free for everyone" },
	{ Id = "EmoteHeart", Kind = "Emote", Name = "RESPECT", Price = 200, Sticker = "Heart" },
	{ Id = "EmoteHaha", Kind = "Emote", Name = "HAHA", Price = 200, Sticker = "Haha" },
	{ Id = "EmoteSweat", Kind = "Emote", Name = "CLOSE ONE", Price = 200, Sticker = "Sweat" },
	{ Id = "EmoteSkull", Kind = "Emote", Name = "K.O.'D", Price = 300, Sticker = "Skull" },
	{ Id = "EmoteFire", Kind = "Emote", Name = "ON FIRE", Price = 300, Sticker = "Fire" },

	-- PROFILE BORDERS: the frame round your portrait
	{ Id = "BorderBronze", Kind = "Border", Name = "BRONZE FRAME", Price = 150, Style = "Solid", Color = rgb(196, 128, 70) },
	{ Id = "BorderSilver", Kind = "Border", Name = "SILVER FRAME", Price = 250, Style = "Double", Color = rgb(210, 214, 226), Color2 = rgb(120, 124, 140) },
	{ Id = "BorderGold", Kind = "Border", Name = "GOLD FRAME", Price = 400, Style = "Studs", Color = rgb(246, 196, 72), Color2 = rgb(150, 104, 24) },
	{ Id = "BorderSakura", Kind = "Border", Name = "SAKURA FRAME", Price = 300, Style = "Double", Color = rgb(255, 150, 200), Color2 = rgb(170, 60, 110) },
	{ Id = "BorderDragon", Kind = "Border", Name = "DRAGON FRAME", Price = 600, Style = "Studs", Color = rgb(214, 52, 64), Color2 = rgb(246, 196, 72), Desc = "Red lacquer with gold studs." },
	{ Id = "BorderPrism", Kind = "Border", Name = "PRISM FRAME", Price = 800, Style = "Rainbow", Color = rgb(255, 255, 255) },

	-- PASS ITEMS (Source: never sold for coins; the pass grants them for good)
	{ Id = "BorderVip", Kind = "Border", Name = "VIP FRAME", Style = "Studs", Color = rgb(246, 196, 72), Color2 = rgb(30, 20, 50), Source = "VIP pass" },
	{ Id = "TitleSupporter", Kind = "Title", Name = "SUPPORTER", Source = "Supporter Pack" },
	{ Id = "BannerSupporter", Kind = "Banner", Name = "SUPPORTER PLATE", Color = rgb(64, 186, 84), Source = "Supporter Pack" },
	{ Id = "BorderSupporter", Kind = "Border", Name = "SUPPORTER FRAME", Style = "Double", Color = rgb(64, 186, 84), Color2 = rgb(20, 70, 30), Source = "Supporter Pack" },
	{ Id = "EmoteThanks", Kind = "Emote", Name = "THANK YOU", Sticker = "Thanks", Source = "Supporter Pack" },
	{ Id = "EmoteStar", Kind = "Emote", Name = "STAR EYES", Sticker = "Star", Source = "Emote Pack" },
	{ Id = "EmoteRage", Kind = "Emote", Name = "FURIOUS", Sticker = "Rage", Source = "Emote Pack" },
	{ Id = "EmoteBow", Kind = "Emote", Name = "A BOW", Sticker = "Bow", Source = "Emote Pack" },
	{ Id = "EmoteZzz", Kind = "Emote", Name = "TOO EASY", Sticker = "Zzz", Source = "Emote Pack" },

	-- ROBUX EXCLUSIVES: never sold for coins. Each is its own developer product (Robux.Id, 0 = not set up: not
	-- shown); bought again while owned (it cannot be, the shop hides BUY) the receipt pays Robux.Refund coins
	{ Id = "TrailRoyal", Kind = "Trail", Name = "ROYAL FLAME TRAIL", Color = rgb(190, 110, 255), Source = "ROBUX STORE", Robux = { Key = "ItemTrailRoyal", Id = 3748900878, Refund = 400 }, Desc = "Violet fire with a gold edge." },
	{ Id = "SparkStarfall", Kind = "Spark", Name = "STARFALL SPARKS", Color = rgb(255, 236, 140), Source = "ROBUX STORE", Robux = { Key = "ItemSparkStarfall", Id = 3748900968, Refund = 400 }, Desc = "Every hit throws tiny stars." },
	{ Id = "UltEclipse", Kind = "UltFx", Name = "ECLIPSE", Color = rgb(30, 20, 40), Color2 = rgb(255, 200, 80), Source = "ROBUX STORE", Robux = { Key = "ItemUltEclipse", Id = 3748901037, Refund = 600 }, Desc = "Your ultimate under a black sun." },
	{ Id = "VictoryGoldRain", Kind = "Victory", Name = "GOLD RAIN", Style = "Fireworks", Color = rgb(255, 214, 80), Color2 = rgb(255, 250, 220), Source = "ROBUX STORE", Robux = { Key = "ItemVictoryGoldRain", Id = 3748901093, Refund = 600 }, Desc = "The podium showered in gold." },
	{ Id = "BorderLegend", Kind = "Border", Name = "LEGEND FRAME", Style = "Studs", Color = rgb(20, 14, 30), Color2 = rgb(255, 214, 80), Source = "ROBUX STORE", Robux = { Key = "ItemBorderLegend", Id = 3748901163, Refund = 400 }, Desc = "Black lacquer, gold studs." },
	{ Id = "TitleLegend", Kind = "Title", Name = "LEGEND", Source = "ROBUX STORE", Robux = { Key = "ItemTitleLegend", Id = 3748901231, Refund = 300 } },

	-- BUNDLE ITEMS (Source: only in their bundle)
	{ Id = "BannerStormcaller", Kind = "Banner", Name = "STORMCALLER PLATE", Color = rgb(60, 80, 150), Source = "Stormcaller Bundle" },
	{ Id = "BorderStormcaller", Kind = "Border", Name = "STORMCALLER FRAME", Style = "Studs", Color = rgb(120, 220, 255), Color2 = rgb(40, 50, 100), Source = "Stormcaller Bundle" },
	{ Id = "TitleStormcaller", Kind = "Title", Name = "STORMCALLER", Source = "Stormcaller Bundle" },
	{ Id = "BannerNightfall", Kind = "Banner", Name = "NIGHTFALL PLATE", Color = rgb(40, 24, 70), Source = "Nightfall Bundle" },
	{ Id = "BorderNightfall", Kind = "Border", Name = "NIGHTFALL FRAME", Style = "Double", Color = rgb(170, 90, 255), Color2 = rgb(20, 10, 40), Source = "Nightfall Bundle" },
	{ Id = "TitleNightfall", Kind = "Title", Name = "NIGHTFALL", Source = "Nightfall Bundle" },

	-- PIXEL CLASH CLUB (Club = true: usable while subscribed; kept in your inventory, greyed out after)
	{ Id = "BannerClub", Kind = "Banner", Name = "CLUB PLATE", Color = rgb(246, 196, 72), Club = true, Source = "PIXEL CLASH CLUB" },
	{ Id = "BorderClub", Kind = "Border", Name = "CLUB FRAME", Style = "Rainbow", Color = rgb(246, 196, 72), Club = true, Source = "PIXEL CLASH CLUB" },
	{ Id = "EmoteClubWave", Kind = "Emote", Name = "CLUB WAVE", Sticker = "Wave", Club = true, Source = "PIXEL CLASH CLUB" },
	{ Id = "EmoteClubCrown", Kind = "Emote", Name = "CLUB CROWN", Sticker = "Crown", Club = true, Source = "PIXEL CLASH CLUB" },
	-- monthly club cosmetics: given to subscribers during their month and KEPT for good (Club.Monthly)
	{ Id = "TrailClubAurora", Kind = "Trail", Name = "AURORA TRAIL", Color = rgb(120, 255, 200), Source = "PIXEL CLASH CLUB monthly" },
	{ Id = "SparkClubPrism", Kind = "Spark", Name = "PRISM SPARKS", Color = rgb(255, 255, 255), Source = "PIXEL CLASH CLUB monthly" },
	{ Id = "VictoryClubCrown", Kind = "Victory", Name = "CLUB CROWN", Style = "Thunder", Color = rgb(246, 196, 72), Color2 = rgb(255, 250, 220), Source = "PIXEL CLASH CLUB monthly" },

	-- SEASON 1 "THE FIRST LANTERN" (Season = "S1": from the battle pass only). The four skins are dyed copies of the
	-- fighters' own frames (assets/duels/v2/skins/SkinS1*_1.png): 0 until uploaded, and the premium track is not
	-- sold before every skin on it is
	{ Id = "SkinS1Kage", Kind = "Skin", Fighter = 16, Name = "KAGE: LAST EMBER", Season = "S1", Source = "Season 1 premium track", Sheets = { 0 }, Swatch = rgb(255, 154, 60), Dye = "180-300:3A2830:1.9,grey:FF9A3C:1.1,0-180:C8402A:1.6,300-360:C8402A:1.6", Desc = "Blades still glowing from the last lit lamp." },
	{ Id = "SkinS1Tesshin", Kind = "Skin", Fighter = 15, Name = "TESSHIN: FESTIVAL WHITE", Season = "S1", Source = "Season 1 premium track", Sheets = { 0 }, Swatch = rgb(240, 226, 192), Dye = "330-20:F0E2C0:1.6,20-330:C8402A:1.3,grey:C8402A:1.3", Desc = "Paper white and lamp red, for the first night." },
	{ Id = "SkinS1Aurel", Kind = "Skin", Fighter = 12, Name = "AUREL: THE FIRST FLAME", Season = "S1", Source = "Season 1 premium track", Sheets = { 0 }, Swatch = rgb(216, 58, 42), Dye = "180-300:D83A2A:1.7,grey:F0B84A:0.95,20-60:F0E8D8:1.1,300-20:C83020:1.2", Desc = "Gilded armour, and the cape that lit the road." },
	{ Id = "SkinS1Pip", Kind = "Skin", Fighter = 13, Name = "PIP: PAPER LANTERN", Season = "S1", Source = "Season 1 free track", Sheets = { 0 }, Swatch = rgb(240, 220, 176), Dye = "20-50:F0DCB0:1.1,0-20:C8402A:1.3,50-180:C8402A:1.4", Desc = "Folded, inked and lit from inside." },
	{ Id = "TitleS1", Kind = "Title", Name = "FIRST LIGHT", Season = "S1", Source = "Season 1 free track" },
	{ Id = "TitleS1Keeper", Kind = "Title", Name = "LAMPLIGHTER", Season = "S1", Source = "Season 1 free track" },
	{ Id = "BannerS1", Kind = "Banner", Name = "FIRST LIGHT PLATE", Color = rgb(255, 170, 90), Season = "S1", Source = "Season 1 free track" },
	{ Id = "EmoteS1", Kind = "Emote", Name = "DAWN SALUTE", Sticker = "Sun", Season = "S1", Source = "Season 1 free track" },
	{ Id = "EmoteS1Lantern", Kind = "Emote", Name = "LANTERN", Sticker = "Lantern", Season = "S1", Source = "Season 1 free track" },
	{ Id = "BorderS1Paper", Kind = "Border", Name = "PAPER FRAME", Style = "Double", Color = rgb(240, 220, 176), Color2 = rgb(200, 64, 42), Season = "S1", Source = "Season 1 free track" },
	{ Id = "TrailS1Ash", Kind = "Trail", Name = "ASH TRAIL", Color = rgb(214, 200, 186), Season = "S1", Source = "Season 1 free track" },
	{ Id = "BorderS1", Kind = "Border", Name = "FIRST LIGHT FRAME", Style = "Studs", Color = rgb(255, 170, 90), Color2 = rgb(120, 50, 30), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "TrailS1", Kind = "Trail", Name = "DAYBREAK TRAIL", Color = rgb(255, 200, 120), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "TrailS1Lamp", Kind = "Trail", Name = "LAMPLIGHT TRAIL", Color = rgb(255, 130, 60), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "SparkS1", Kind = "Spark", Name = "DAYBREAK SPARKS", Color = rgb(255, 230, 160), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "KoS1", Kind = "Ko", Name = "LANTERNS OUT", Style = "Lanterns", Color = rgb(255, 154, 60), Color2 = rgb(255, 236, 190), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "KoS1Flame", Kind = "Ko", Name = "SNUFFED", Style = "Flame", Color = rgb(255, 130, 60), Color2 = rgb(90, 40, 40), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "UltS1", Kind = "UltFx", Name = "FIRST LIGHT", Color = rgb(255, 170, 90), Color2 = rgb(255, 245, 220), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "VictoryS1", Kind = "Victory", Name = "DAYBREAK", Style = "Lanterns", Color = rgb(255, 190, 90), Color2 = rgb(255, 245, 220), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "VictoryS1Fire", Kind = "Victory", Name = "FESTIVAL NIGHT", Style = "Fireworks", Color = rgb(255, 150, 60), Color2 = rgb(255, 240, 190), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "BannerS1Embers", Kind = "Banner", Name = "EMBER PLATE", Anim = "Embers", Color = rgb(120, 42, 34), Color2 = rgb(255, 170, 80), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "BannerS1Shine", Kind = "Banner", Name = "GILDED PLATE", Anim = "Shine", Color = rgb(180, 122, 36), Color2 = rgb(255, 236, 170), Season = "S1", Source = "Season 1 premium track" },
	{ Id = "TitleS1Plus", Kind = "Title", Name = "DAWNBRINGER", Season = "S1", Source = "Season 1 premium track" },

	-- RANKED (Source: earned, never sold). The frame: the first time you ever reach that tier. The rest: at the end
	-- of season 1, for the best tier you reached (RankConfig.SeasonSets)
	{ Id = "BorderRankBronze", Kind = "Border", Name = "BRONZE RANK FRAME", Style = "Solid", Color = rgb(206, 132, 76), Color2 = rgb(104, 56, 34), Source = "Ranked: reach BRONZE" },
	{ Id = "BannerR1Bronze", Kind = "Banner", Name = "SEASON 1 BRONZE PLATE", Color = rgb(206, 132, 76), Source = "Ranked season 1: BRONZE" },
	{ Id = "TitleR1Bronze", Kind = "Title", Name = "BRONZE CHALLENGER", Source = "Ranked season 1: BRONZE" },
	{ Id = "BorderRankSilver", Kind = "Border", Name = "SILVER RANK FRAME", Style = "Double", Color = rgb(206, 214, 230), Color2 = rgb(98, 106, 132), Source = "Ranked: reach SILVER" },
	{ Id = "BannerR1Silver", Kind = "Banner", Name = "SEASON 1 SILVER PLATE", Color = rgb(206, 214, 230), Source = "Ranked season 1: SILVER" },
	{ Id = "TitleR1Silver", Kind = "Title", Name = "SILVER STRIKER", Source = "Ranked season 1: SILVER" },
	{ Id = "BorderRankGold", Kind = "Border", Name = "GOLD RANK FRAME", Style = "Studs", Color = rgb(246, 196, 72), Color2 = rgb(140, 88, 24), Source = "Ranked: reach GOLD" },
	{ Id = "BannerR1Gold", Kind = "Banner", Name = "SEASON 1 GOLD PLATE", Color = rgb(246, 196, 72), Source = "Ranked season 1: GOLD" },
	{ Id = "TitleR1Gold", Kind = "Title", Name = "GOLD CONTENDER", Source = "Ranked season 1: GOLD" },
	{ Id = "KoR1Gold", Kind = "Ko", Name = "GOLD K.O.", Style = "Fireworks", Color = rgb(246, 196, 72), Color2 = rgb(140, 88, 24), Source = "Ranked season 1: GOLD" },
	{ Id = "BorderRankJade", Kind = "Border", Name = "JADE RANK FRAME", Style = "Studs", Color = rgb(84, 210, 140), Color2 = rgb(20, 92, 72), Source = "Ranked: reach JADE" },
	{ Id = "BannerR1Jade", Kind = "Banner", Name = "SEASON 1 JADE PLATE", Color = rgb(84, 210, 140), Source = "Ranked season 1: JADE" },
	{ Id = "TitleR1Jade", Kind = "Title", Name = "JADE WARRIOR", Source = "Ranked season 1: JADE" },
	{ Id = "KoR1Jade", Kind = "Ko", Name = "JADE K.O.", Style = "Petals", Color = rgb(84, 210, 140), Color2 = rgb(20, 92, 72), Source = "Ranked season 1: JADE" },
	{ Id = "BorderRankLantern", Kind = "Border", Name = "LANTERN RANK FRAME", Style = "Studs", Color = rgb(255, 120, 70), Color2 = rgb(140, 32, 36), Source = "Ranked: reach LANTERN" },
	{ Id = "BannerR1Lantern", Kind = "Banner", Name = "SEASON 1 LANTERN PLATE", Color = rgb(255, 120, 70), Source = "Ranked season 1: LANTERN" },
	{ Id = "TitleR1Lantern", Kind = "Title", Name = "LANTERN BEARER", Source = "Ranked season 1: LANTERN" },
	{ Id = "KoR1Lantern", Kind = "Ko", Name = "LANTERN K.O.", Style = "Lanterns", Color = rgb(255, 120, 70), Color2 = rgb(140, 32, 36), Source = "Ranked season 1: LANTERN" },
	{ Id = "BorderRankMaster", Kind = "Border", Name = "LANTERN MASTER RANK FRAME", Style = "Studs", Color = rgb(255, 86, 120), Color2 = rgb(110, 20, 80), Source = "Ranked: reach LANTERN MASTER" },
	{ Id = "BannerR1Master", Kind = "Banner", Name = "SEASON 1 LANTERN MASTER PLATE", Color = rgb(255, 86, 120), Source = "Ranked season 1: LANTERN MASTER" },
	{ Id = "TitleR1Master", Kind = "Title", Name = "LANTERN MASTER", Source = "Ranked season 1: LANTERN MASTER" },
	{ Id = "KoR1Master", Kind = "Ko", Name = "LANTERN MASTER K.O.", Style = "Flame", Color = rgb(255, 86, 120), Color2 = rgb(110, 20, 80), Source = "Ranked season 1: LANTERN MASTER" },
	{ Id = "UltR1Master", Kind = "UltFx", Name = "LANTERN MASTER SKY", Color = rgb(255, 86, 120), Color2 = rgb(110, 20, 80), Source = "Ranked season 1: LANTERN MASTER" },
	{ Id = "BorderRankLast", Kind = "Border", Name = "LAST LANTERN RANK FRAME", Style = "Rainbow", Color = rgb(255, 236, 150), Color2 = rgb(150, 60, 200), Source = "Ranked: reach LAST LANTERN" },
	{ Id = "BannerR1Last", Kind = "Banner", Name = "SEASON 1 LAST LANTERN PLATE", Color = rgb(255, 236, 150), Source = "Ranked season 1: LAST LANTERN" },
	{ Id = "TitleR1Last", Kind = "Title", Name = "THE LAST LANTERN", Source = "Ranked season 1: LAST LANTERN" },
	{ Id = "KoR1Last", Kind = "Ko", Name = "LAST LANTERN K.O.", Style = "Thunder", Color = rgb(255, 236, 150), Color2 = rgb(150, 60, 200), Source = "Ranked season 1: LAST LANTERN" },
	{ Id = "UltR1Last", Kind = "UltFx", Name = "LAST LANTERN SKY", Color = rgb(255, 236, 150), Color2 = rgb(150, 60, 200), Source = "Ranked season 1: LAST LANTERN" },
}
-- the signature skins (Signature = true): designed, not drawn yet, so not shown anywhere until they are uploaded
for _, it in ipairs(require(script.Parent:WaitForChild("SkinDesigns"))) do
	table.insert(Cosmetics.Items, it)
end
Cosmetics.ById = {}
for _, it in ipairs(Cosmetics.Items) do
	Cosmetics.ById[it.Id] = it
end

-- RETIRED items (no longer in the catalogue): { [id] = coins refunded to anyone who owned it }. Profile's
-- SchemaVersion 6 pays it once and removes the item, so nothing anyone had is simply lost. Keep this list.
Cosmetics.Retired = {
	IntroLightning = 700, IntroSmoke = 500, IntroPetals = 600, IntroFlame = 750, -- (sold for coins: the price)
	IntroComet = 500, IntroShadow = 500, IntroBell = 500, -- (the INTRO PACK pass)
	IntroStorm = 600, -- (the ROBUX STORE exclusive: its Refund)
	IntroS1 = 250, -- (season 1 premium, level 18: what that level pays now)
}

-- GAME PASSES added to DuelConfig.Products.Passes (VIP, FIGHTER PASS and FOUNDER PACK are there already).
-- Every perk is cosmetic or a convenience; Grants are kept for good.
Cosmetics.Passes = {
	{ Key = "Supporter", Id = 2128763176, Name = "SUPPORTER PACK", Lines = { "SUPPORTER TITLE, PLATE AND FRAME", "THANK YOU EMOTE" }, Grants = { "TitleSupporter", "BannerSupporter", "BorderSupporter", "EmoteThanks" } },
	{ Key = "Loadouts", Id = 2131451119, Name = "EXTRA LOADOUT SLOTS", Lines = { "+3 COSMETIC LOADOUT SLOTS" } },
	{ Key = "EmotePack", Id = 2129885265, Name = "EMOTE PACK", Lines = { "4 EXCLUSIVE EMOTES" }, Grants = { "EmoteStar", "EmoteRage", "EmoteBow", "EmoteZzz" } },
}

-- BUNDLES: developer products (bought again only if something in them is not owned yet). Grants are items;
-- Coins come with it; if every item is owned already when the receipt arrives, Refund coins are given instead
-- so nothing paid for is ever lost.
Cosmetics.Bundles = {
	{ Key = "BundleStorm", Id = 3748901309, Name = "STORMCALLER BUNDLE", Grants = { "BannerStormcaller", "BorderStormcaller", "TitleStormcaller", "TrailFrost" }, Coins = 0, Refund = 1200 },
	{ Key = "BundleNight", Id = 3748901385, Name = "NIGHTFALL BUNDLE", Grants = { "BannerNightfall", "BorderNightfall", "TitleNightfall", "TrailVoid", "UltVoid" }, Coins = 0, Refund = 1200 },
	{ Key = "BundleStarter", Id = 3748901448, Name = "STARTER BUNDLE", Grants = { "TrailEmber", "SparkEmber", "EmoteHaha", "BorderBronze" }, Coins = 500, Refund = 500, Desc = "Four cosmetics and 500 Clash Coins." },
}

-- PIXEL CLASH CLUB: a Roblox subscription (Id = "EXP-..." from the Creator Hub; "" = not set up: never shown).
-- While subscribed: Club items usable, MonthlyCoins once per calendar month (UTC), the month's Monthly item kept
-- for good, a club ribbon and lanterns on your home page. Checked on join and when Roblox reports a change.
Cosmetics.Club = {
	Id = "",
	Name = "PIXEL CLASH CLUB",
	MonthlyCoins = 500,
	Lines = { "500 CLASH COINS EVERY MONTH", "A NEW EXCLUSIVE COSMETIC EVERY MONTH", "CLUB NAMEPLATE, FRAME AND 2 EMOTES", "CLUB LANTERNS ON YOUR HOME PAGE" },
	-- the monthly cosmetic, by "YYYY-MM" (UTC). Add a line per month; a month with none gives coins only.
	Monthly = { ["2027-01"] = "TrailClubAurora", ["2027-02"] = "SparkClubPrism", ["2027-03"] = "VictoryClubCrown" },
}

-- SEASON (the battle pass). TO START IT: put the start in StartsAt (os.time seconds, UTC); it runs for Weeks weeks
-- (EndsAt = 0) or until EndsAt. Until then it is shown nowhere and sold nowhere.
-- Season XP: account XP from every finished match (wins pay more), the daily and weekly missions, and each season
-- mission once. Pace: about 3.5 hours a week (some 40 matches, most missions) is about 7000 XP a week, so the
-- 50 tiers take about seven of the eight weeks (tests/duels.luau adds it up).
-- Free track: everyone, something at tier 1 and at every second tier. Premium: this season's PremiumProduct (sold
-- only while its Id is set AND every skin on the track is uploaded: Cosmetics.PremiumOnSale); buying it pays every
-- premium tier already reached at once. TierSkip: optional, one tier per purchase (Id 0 = never shown).
-- When a season ends, everything reached and not claimed is given at the player's next visit.
Cosmetics.Season = {
	Id = "S1",
	Name = "SEASON 1: THE FIRST LANTERN",
	StartsAt = 0,
	EndsAt = 0,
	Weeks = 8,
	Levels = 50,
	XpPerLevel = 1000,
	PremiumProduct = { Key = "SeasonPremiumS1", Id = 3748901503 },
	TierSkip = { Key = "SeasonSkipS1", Id = 0, Refund = 100 },
	-- season missions: counted over the whole season (the same stats as the daily missions)
	Missions = {
		{ Id = "S_Play50", Text = "PLAY 50 MATCHES", Stat = "Matches", Goal = 50, Xp = 2000 },
		{ Id = "S_Win25", Text = "WIN 25 MATCHES", Stat = "Wins", Goal = 25, Xp = 2500 },
		{ Id = "S_Hits1500", Text = "LAND 1500 HITS", Stat = "Hits", Goal = 1500, Xp = 2000 },
		{ Id = "S_Ult30", Text = "LAND 30 ULTIMATES", Stat = "Ults", Goal = 30, Xp = 2000 },
		{ Id = "S_Fighters8", Text = "PLAY 8 DIFFERENT FIGHTERS", Stat = "Fighters", Goal = 8, Xp = 1500 },
		{ Id = "S_Arcade3", Text = "CLEAR ARCADE 3 TIMES", Stat = "ArcadeClears", Goal = 3, Xp = 2000 },
	},
	-- tier -> reward: { Coins = n } or { Item = id }
	Free = {
		[1] = { Coins = 50 }, [2] = { Coins = 50 }, [4] = { Item = "TitleS1" }, [6] = { Coins = 50 }, [8] = { Coins = 50 }, [10] = { Item = "EmoteS1" },
		[12] = { Coins = 75 }, [14] = { Coins = 75 }, [16] = { Item = "BannerS1" }, [18] = { Coins = 75 }, [20] = { Coins = 100 },
		[22] = { Item = "TrailS1Ash" }, [24] = { Coins = 75 }, [26] = { Coins = 75 }, [28] = { Item = "EmoteS1Lantern" }, [30] = { Coins = 100 },
		[32] = { Coins = 100 }, [34] = { Item = "BorderS1Paper" }, [36] = { Coins = 100 }, [38] = { Coins = 100 }, [40] = { Item = "SkinS1Pip" },
		[42] = { Coins = 100 }, [44] = { Coins = 100 }, [46] = { Coins = 150 }, [48] = { Coins = 150 }, [50] = { Item = "TitleS1Keeper" },
	},
	Premium = {
		[1] = { Item = "SkinS1Kage" }, [2] = { Coins = 50 }, [3] = { Item = "BorderS1" }, [5] = { Coins = 75 }, [6] = { Item = "TrailS1" }, [8] = { Coins = 75 },
		[9] = { Item = "KoS1" }, [11] = { Coins = 100 }, [13] = { Item = "VictoryS1" }, [15] = { Coins = 100 }, [17] = { Item = "BannerS1Embers" },
		[19] = { Coins = 100 }, [21] = { Item = "SparkS1" }, [23] = { Coins = 100 }, [25] = { Item = "SkinS1Tesshin" }, [27] = { Coins = 100 },
		[29] = { Item = "UltS1" }, [31] = { Coins = 100 }, [33] = { Item = "TrailS1Lamp" }, [35] = { Coins = 150 }, [37] = { Item = "KoS1Flame" },
		[39] = { Coins = 150 }, [41] = { Item = "VictoryS1Fire" }, [43] = { Coins = 150 }, [45] = { Item = "BannerS1Shine" }, [47] = { Coins = 200 },
		[49] = { Item = "TitleS1Plus" }, [50] = { Item = "SkinS1Aurel" },
	},
}

-- seasons that have ended, by Id, so rewards reached but not claimed can still be paid at the next visit after a
-- new season starts. When Season 2 begins, move Season 1's table (as it is above) in here: PastSeasons.S1 = {...}
Cosmetics.PastSeasons = {}

----------------------------------------------------------------------------------------------------------------
-- RULES (pure functions: the server and the shop use the same ones)
----------------------------------------------------------------------------------------------------------------
-- a Robux-only cosmetic: its developer product is set up
function Cosmetics.RobuxOnSale(it)
	return it ~= nil and type(it.Robux) == "table" and (tonumber(it.Robux.Id) or 0) > 0
end

-- what a worn skin adds to the fight's look: kind = "Spark" | "Trail" -> a colour, or nil
function Cosmetics.SkinFx(it, kind)
	return it ~= nil and it.Kind == "Skin" and type(it.Fx) == "table" and it.Fx[kind] or nil
end

-- is this skin released (Cosmetics.SkinsOut)?
function Cosmetics.SkinOut(it)
	return it ~= nil and table.find(Cosmetics.SkinsOut, it.Id) ~= nil
end

-- a skin is real only once it is released and every one of its sheets is uploaded
function Cosmetics.Uploaded(it)
	if not it or it.Kind ~= "Skin" then
		return it ~= nil
	end
	if not Cosmetics.SkinOut(it) then
		return false
	end
	if type(it.Sheets) ~= "table" or #it.Sheets == 0 then
		return false
	end
	for _, id in ipairs(it.Sheets) do
		if (tonumber(id) or 0) <= 0 then
			return false
		end
	end
	return true
end

-- can it be bought for coins right now?
function Cosmetics.ForSale(it)
	return it ~= nil and type(it.Price) == "number" and it.Price > 0 and Cosmetics.Uploaded(it)
end

-- how many loadout slots a profile has (the Loadouts pass adds Extra)
function Cosmetics.LoadoutSlots(passes)
	local L = Cosmetics.Loadouts
	return L.Base + ((type(passes) == "table" and passes.Loadouts) and L.Extra or 0)
end

-- the club month key ("2027-01", UTC)
function Cosmetics.Month(t)
	return os.date("!%Y-%m", t or os.time())
end

function Cosmetics.ClubOn()
	return type(Cosmetics.Club.Id) == "string" and Cosmetics.Club.Id ~= ""
end

-- may this item be equipped by someone who owns it? (club items: only while subscribed)
function Cosmetics.Usable(it, clubActive)
	if not it then
		return false
	end
	if it.Club and not clubActive then
		return false
	end
	return Cosmetics.Uploaded(it)
end

-- THE EMOTE WHEEL for a profile: the saved one (only emotes owned and usable, no repeats, at most WheelSize),
-- or with none saved the free emotes and then every other owned emote in catalogue order
function Cosmetics.Wheel(equipped, owned, clubActive)
	local out, seen = {}, {}
	local function add(id)
		local it = Cosmetics.ById[id]
		if #out < Cosmetics.WheelSize and not seen[id] and it and it.Kind == "Emote" and owned and owned[id] and Cosmetics.Usable(it, clubActive) then
			seen[id] = true
			table.insert(out, id)
		end
	end
	local saved = type(equipped) == "table" and equipped.Wheel
	if type(saved) == "table" then
		for _, id in ipairs(saved) do
			add(id)
		end
		return out
	end
	for _, id in ipairs(Cosmetics.FreeEmotes) do
		add(id)
	end
	for _, it in ipairs(Cosmetics.Items) do
		add(it.Id)
	end
	return out
end

-- SEASON
function Cosmetics.SeasonDef(id)
	if id == Cosmetics.Season.Id then
		return Cosmetics.Season
	end
	return Cosmetics.PastSeasons[id]
end

-- when a season ends (0: not dated): EndsAt, or Weeks after StartsAt
function Cosmetics.SeasonEnds(season)
	season = season or Cosmetics.Season
	local a, b = tonumber(season.StartsAt) or 0, tonumber(season.EndsAt) or 0
	return a <= 0 and 0 or b > 0 and b or a + (season.Weeks or 8) * 7 * 86400
end

-- is a season running now? (dated, and now is inside it)
function Cosmetics.SeasonActive(now, season)
	season = season or Cosmetics.Season
	local a, b = tonumber(season.StartsAt) or 0, Cosmetics.SeasonEnds(season)
	now = now or os.time()
	return a > 0 and b > a and now >= a and now < b
end

-- has it ended? (it ran, and its end is past)
function Cosmetics.SeasonEnded(now, season)
	season = season or Cosmetics.Season
	local a, b = tonumber(season.StartsAt) or 0, Cosmetics.SeasonEnds(season)
	return a > 0 and b > a and (now or os.time()) >= b
end

-- may the premium track be sold? Its product is set up and nothing on it is still waiting for its art
function Cosmetics.PremiumOnSale(season)
	season = season or Cosmetics.Season
	if (tonumber(season.PremiumProduct.Id) or 0) <= 0 then
		return false
	end
	for _, r in pairs(season.Premium) do
		if r.Item and not Cosmetics.Uploaded(Cosmetics.ById[r.Item]) then
			return false
		end
	end
	return true
end

function Cosmetics.SeasonLevel(xp, season)
	season = season or Cosmetics.Season
	return math.clamp(math.floor((tonumber(xp) or 0) / season.XpPerLevel), 0, season.Levels)
end

return Cosmetics
