--[[
	SKIN DESIGNS  (ReplicatedStorage.Duels.SkinDesigns)   the signature skins: one real redesign for every fighter
	None of them is drawn yet: their Sheets are { 0 }, so the game never shows or sells them. Each becomes an ordinary
	skin (Cosmetics.Items) the moment its sheet is uploaded and the id is pasted here.
	How one gets in: draw its strips (prompts: docs/skins/<fighter>.md, made by tools/skin_prompts.py), save them as
	assets/fighters/<name>/skins/<Slug>/<name>_<Slug>_<animation>.png, run tools/skin_art.py (it checks them, and a
	strip that is missing keeps the fighter's normal frames), upload assets/duels/v2/skins/<Id>_1.png, paste the id.
	  Tier      "Epic": redrawn clothes, hair and weapon   "Legendary": also its own effects, intro and ultimate art
	  Price     coins (it can always be earned)   Source  not for coins: where it will come from (no Robux price here)
	  Fx        the colours of its hit sparks and swing trail, unless the player wears a spark or trail of their own
	  Look      what the artist is told to draw   Extra   what changes round it (effects, intro, ultimate)
	A skin never changes reach, timing or boxes: those come from the fighter (DuelSheet2), never from the picture.
]]
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Designs = {
	{ Id = "SkinSigVolt", Slug = "storm_riot", Fighter = 2, Name = "VOLT: STORM RIOT", Tier = "Legendary", Set = "GLITCH", Source = "Robux, when it is drawn", Desc = "Riot armour that met the storm first.",
		Fx = { Spark = rgb(120, 220, 255), Trail = rgb(170, 240, 255) }, Look = "street-protest riot armour with cracked visor glass glowing blue, a torn hood and a lightning-bolt shoulder plate",
		Extra = "Lightning trails fork. Intro: the visor reboots with a glitch scan line. Ultimate background: a thunderstorm over the city." },
	{ Id = "SkinSigGanto", Slug = "mountain_abbot", Fighter = 3, Name = "GANTO: MOUNTAIN ABBOT", Tier = "Epic", Set = "RONIN", Price = 1800, Desc = "He carried the winter down with him.",
		Fx = { Spark = rgb(214, 236, 250), Trail = rgb(200, 224, 244) }, Look = "heavy grey winter robes, prayer beads as big as fists and a snow-covered straw hat",
		Extra = "Palm strikes leave frost-breath puffs. Intro: he tosses the hat aside." },
	{ Id = "SkinSigOdo", Slug = "warden_of_autumn", Fighter = 4, Name = "ODO: WARDEN OF AUTUMN", Tier = "Epic", Price = 1800, Desc = "The wood lets go of its leaves for him.",
		Fx = { Spark = rgb(255, 150, 60), Trail = rgb(230, 110, 50) }, Look = "an orange and red leaf cloak, an antler crown, and a staff with a lantern gourd hanging from the hook",
		Extra = "The seed shot becomes a spinning acorn. Falling-leaf trails." },
	{ Id = "SkinSigBrakka", Slug = "iron_butcher", Fighter = 5, Name = "BRAKKA: IRON BUTCHER", Tier = "Epic", Set = "FORGE", Price = 1800, Desc = "The anchor was cheaper by weight.",
		Fx = { Spark = rgb(255, 190, 90), Trail = rgb(196, 204, 214) }, Look = "a leather apron, chainmail sleeves and a cleaver forged from a ship's anchor",
		Extra = "Heavy hits throw sparks and metal chips. Intro: sharpens the cleaver on a whetstone." },
	{ Id = "SkinSigSeiryu", Slug = "moon_archivist", Fighter = 6, Name = "SEIRYU: MOON ARCHIVIST", Tier = "Legendary", Set = "LANTERN FESTIVAL", Source = "Season 1 premium track", Desc = "Every star is filed, and he knows where.",
		Fx = { Spark = rgb(200, 214, 255), Trail = rgb(150, 170, 240) }, Look = "deep-blue robes covered in silver constellations, with floating star-chart scrolls",
		Extra = "Seals become rotating star maps. Ultimate background: a night sky where stars connect into glyphs." },
	{ Id = "SkinSigMarlo", Slug = "night_market", Fighter = 7, Name = "MARLO: NIGHT MARKET", Tier = "Epic", Set = "LANTERN FESTIVAL", Source = "Season 1 premium track", Desc = "Closing time is whenever he says.",
		Fx = { Spark = rgb(255, 180, 80), Trail = rgb(255, 130, 90) }, Look = "a festival jacket with paper fans, a string of mini lanterns and a fish-shaped lantern as his weapon",
		Extra = "The lantern toss bursts into fireworks." },
	{ Id = "SkinSigNyx", Slug = "dead_signal", Fighter = 8, Name = "NYX: DEAD SIGNAL", Tier = "Legendary", Set = "GLITCH", Source = "Robux, when it is drawn", Desc = "No station. Still broadcasting.",
		Fx = { Spark = rgb(110, 255, 140), Trail = rgb(80, 230, 120) }, Look = "a black hooded jumpsuit, a cracked CRT screen as a mask that shows pixel faces, and a glove trailing loose cables",
		Extra = "Effects use green static and scan lines. Intro: boots up from a corrupted frame." },
	{ Id = "SkinSigLin", Slug = "paper_crane", Fighter = 10, Name = "SUMI: PAPER CRANE", Tier = "Epic", Set = "LANTERN FESTIVAL", Source = "Season 1 premium track", Desc = "A thousand folds, one wish left.",
		Fx = { Spark = rgb(255, 244, 226), Trail = rgb(226, 70, 70) }, Look = "a white and red coat with folded paper sleeves; ODETTE folded out of white paper with a red heart",
		Extra = "The hand becomes a giant folded paper hand. Sounds become paper rustles and a gong." },
	{ Id = "SkinSigTink", Slug = "clockwork_tinker", Fighter = 11, Name = "TINK: CLOCKWORK TINKER", Tier = "Epic", Set = "FORGE", Price = 1800, Desc = "It ticks. It is meant to tick.",
		Fx = { Spark = rgb(240, 190, 90), Trail = rgb(214, 160, 80) }, Look = "brass goggles, a backpack of gears and pipes, and gauntlets with visible pistons and pressure gauges",
		Extra = "Steam puffs on every heavy hit." },
	{ Id = "SkinSigAurel", Slug = "eclipse_knight", Fighter = 12, Name = "AUREL: ECLIPSE KNIGHT", Tier = "Legendary", Source = "Robux, when it is drawn", Desc = "He was the noon. Now he is what crosses it.",
		Fx = { Spark = rgb(255, 200, 80), Trail = rgb(240, 170, 50) }, Look = "black and gold armour, wings of shadow with a burning rim, and a sword with a cracked eclipse emblem",
		Extra = "Trails are gold with a black core. Ultimate: the sun goes dark, then a ring of light bursts out." },
	{ Id = "SkinSigPip", Slug = "ghost_writer", Fighter = 13, Name = "PIP: GHOST WRITER", Tier = "Epic", Price = 1800, Desc = "The book finished itself.",
		Fx = { Spark = rgb(196, 120, 255), Trail = rgb(160, 90, 240) }, Look = "a little spectral scholar's gown, a floating quill and a haunted, chattering book",
		Extra = "Ink splashes glow purple. Footsteps leave fading ink prints." },
	{ Id = "SkinSigGrimhold", Slug = "volcano_smith", Fighter = 14, Name = "GRIMHOLD: VOLCANO SMITH", Tier = "Legendary", Set = "FORGE", Source = "Robux, when it is drawn", Desc = "He did not light the forge. He is it.",
		Fx = { Spark = rgb(255, 130, 40), Trail = rgb(255, 90, 30) }, Look = "obsidian armour with lava cracks and a hammer with a molten head",
		Extra = "Ground shockwaves leave cooling magma pixels. Intro: plunges the hammer into the ground and the floor glows." },
	{ Id = "SkinSigTesshin", Slug = "crimson_ronin", Fighter = 15, Name = "TESSHIN: CRIMSON RONIN", Tier = "Epic", Set = "RONIN", Price = 1800, Desc = "The thread is all that still holds.",
		Fx = { Spark = rgb(240, 60, 60), Trail = rgb(220, 40, 50) }, Look = "a torn red travelling coat, a straw hat with a cut through it, and the red thread wrapped round the whole arm",
		Extra = "Cuts leave red thread lines that snap. Intro: one petal falls and is cut in half." },
	{ Id = "SkinSigKage", Slug = "moonless", Fighter = 16, Name = "KAGE: MOONLESS", Tier = "Legendary", Set = "RONIN", Source = "Robux, when it is drawn", Desc = "The night the moon did not come.",
		Fx = { Spark = rgb(230, 232, 244), Trail = rgb(70, 66, 96) }, Look = "pitch-black wrappings with a white fox mask, and twin blades of solid shadow with a pale edge so they stay readable",
		Extra = "Afterimages are inky silhouettes. Shadow Step leaves a smoke ring. Ultimate background: the moon going out." },
	{ Id = "SkinSigVesper", Slug = "high_roller", Fighter = 17, Name = "VESPER: HIGH ROLLER", Tier = "Epic", Price = 1800, Desc = "The house always wins. Vesper is the house.",
		Fx = { Spark = rgb(255, 214, 90), Trail = rgb(240, 240, 236) }, Look = "a white suit, a gold-trimmed card-dealer's visor, and knives designed as playing cards and dice",
		Extra = "The knife fan becomes a spread of cards. Victory: shuffles the deck." },
	{ Id = "SkinSigKodi", Slug = "frostbite_pelt", Fighter = 1, Name = "KODI: FROSTBITE PELT", Tier = "Epic", Set = "FROST", Price = 1800, Desc = "Winter came looking for its bear.",
		Fx = { Spark = rgb(170, 228, 255), Trail = rgb(220, 244, 255) }, Look = "a white bear-hide hood and icicle claws, with breath that fogs",
		Extra = "Claw marks freeze briefly. Intro: shakes snow off like an animal." },
	{ Id = "SkinSigRime", Slug = "spring_thaw", Fighter = 9, Name = "RIME: SPRING THAW", Tier = "Epic", Set = "FROST", Price = 1800, Desc = "Something green, under all that ice.",
		Fx = { Spark = rgb(255, 176, 206), Trail = rgb(196, 236, 255) }, Look = "cracked ice armour with cherry blossoms growing through it, and a sword of ice with a flowering branch inside",
		Extra = "Ice waves leave petals behind." },
}
for _, it in ipairs(Designs) do
	it.Kind = "Skin"
	it.Signature = true
	it.Sheets = it.Sheets or { 0 }
end
return Designs
