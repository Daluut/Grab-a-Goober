# Rift Ascension (Anime Multiverse RPG)

A Roblox anime action RPG with real-time 2D pixel-art fighting. You create your own fighter, roll a race, build your stats, collect techniques, transform, explore themed worlds, and take on bosses, raids and other players.

This repo has a **playable first slice** of the game: it covers the v1 scope from the concept (section 15). The full design, plus the improvements on the original idea, is in **[DESIGN.md](DESIGN.md)**. The section-by-section build plan is in **[SECTIONS.md](SECTIONS.md)**.

## What's in this build (Phases 1-6)

A full menu game in a chunky 16-bit pixel style: a main menu, a character creator, the Bloodline Rift race roll, a top nav bar with ten working sections (Home, Character, Inventory, Abilities, Races, Multiplayer, Raids, PvP, Story, Settings), a tutorial, and the 2D side-view fighting world underneath. It also has 31 abilities with mastery, raids on Normal / Hard / Extreme with group matchmaking, ranked and casual 1v1 / 2v2 PvP queues, a Shop with a daily deal, 8-bit cutscenes, and 8-bit music and sound effects. See [SECTIONS.md](SECTIONS.md) for the full list and for what is marked unfinished.

**PC controls:** A/D move · Space jump (twice for a double jump) · Shift dash · Z basic · X heavy · C block (tap just before a hit to parry) · V charge energy · 1–4 abilities · R ultimate · F transform · M menu · E talk / train

## Setting it up in Roblox Studio

**Recommended: Rojo live sync** (edits from Claude Code show up in Studio straight away)
1. Install the Rojo plugin in Studio, and get `rojo.exe` from github.com/rojo-rbx/rojo/releases.
2. In the project folder run `rojo serve`. In Studio, open a Baseplate place and press **Connect** in the Rojo plugin.

Rojo maps `src/server` into ServerScriptService, `src/client` into StarterPlayerScripts and `src/shared/*.lua` into ReplicatedStorage (see `default.project.json`). There are too many modules now to copy by hand, so use Rojo.

For saving in Studio: **Game Settings > Security > Enable Studio Access to API Services**. Press Play. The server builds every world itself (and removes the template Baseplate).

## Turning on the 8-bit music and sound effects

The audio files are in `assets/audio` (41 OGG files: 7 music loops plus sound effects). `tools/chiptune.py` generated them. Roblox only plays audio you have uploaded, so:
1. Open **Creator Hub > Creations > Audio** (or Studio's **Asset Manager > Bulk Import**) and upload the files in `assets/audio`.
2. Copy each asset id into `Config.Sounds` in `src/shared/Config.lua`, matching the file name. For example, `Hit.ogg` becomes `Hit = 1234567890`.
Any sound left at `0` stays silent, so the game works before you upload anything.

## Turning on the animated fighters (do this first)
The player and every enemy are animated pixel fighters drawn from 4 sprite sheets. The player has idle, walk, run,
jump, fall, 4 light attacks, heavy, launcher, air kick, block, hurt, knockdown, energy cast, charge, dash and rush;
each enemy has its own design with idle, run, jump, fall, wind-up, punch, heavy, cast, hurt, knockdown and block.
1. In Studio open **View > Asset Manager > Bulk Import** and import `assets/characters/sheet_1.png` to `sheet_4.png`.
2. Copy each Asset ID (right-click > **Copy Asset ID**) into `Config.FighterArt = { Sheets = { ... } }` in
   `src/shared/Config.lua`, in order: sheet_1 first.
3. Press Play. A character whose sheet id is still 0 keeps the older sprites.

**Town NPCs** (Master Hoshin, Mei, Professor Lumen, Stylist Mirai, Kasumi) are on `sheet_5.png`: import it and put its id
as the 5th number in `Sheets`.

**Your own fighter (character creator).** The player is Fighter 01 cut into colourable layers, so players can pick
male / female, 6 hairstyles (or bald), hair colour, skin tone, eye colour and outfit colours. Import
`assets/characters/layers_1.png` to `layers_8.png` and paste the 8 ids, in order, into `Config.FighterArt.Layers`.
Until all 8 are set every player is drawn as Fighter 01 with no customisation.
`assets/characters/custom_looks.png` shows a few looks made from the layers.

`assets/characters/lineup.png` shows every character, `fighter_01.gif` the player's animations. To change a design or
an animation, edit `tools/fighters.py` (DESIGNS and the key poses), run `python tools/fighters.py`, and re-upload the sheets.

## Turning on the painted backgrounds
Each world has a painted pixel-art backdrop with real parallax: a far sky and mountain layer, a middle layer (castle,
great wall, rock spires), a near layer of trees and a ground face for the walkway. One image per theme:
`assets/backdrops/dusk.png` (Dragonfist Valley: sunset castle), `night.png` (Shinobi Mistwood and the raid: night
castle), `wall.png` (Nexus Plaza and the Colosseum: great wall with pagodas). `assets/backdrops/preview.png` shows all three.
1. Import the three images (Asset Manager > Bulk Import).
2. Paste the ids into `Config.Backdrops = { Dusk = ..., Night = ..., Wall = ... }` in `src/shared/Config.lua`.
A world whose backdrop id is 0 keeps the older block scenery. To change the art, edit `tools/backdrops.py` and run it.

## Turning on the hi-res characters
The characters are layered pixel art in a chunky 64 px fighting-game style (bold outlines, big spiky hair, thick bodies, flat 2-tone shading). Each
body part, outfit, hairstyle, eye style, accessory and weapon is a separate layer; skin, hair, eye and
outfit colours are tinted in-game, so the character creator still works.
1. In Studio open **View > Asset Manager > Bulk Import** and import `assets/characters/atlas_1.png`.
2. Right-click it > **Copy Asset ID** and paste the number into `Config.CharacterArt.Atlases` in `src/shared/Config.lua`.
3. Press Play. Until the id is filled in, the game keeps drawing the old small sprites.

`assets/characters/preview.png` shows sample characters. To change the art, edit `tools/character_art.py`,
run `python tools/character_art.py`, and re-upload the atlases.

## Design files

- **Figma mockup and icon library:** "Rift Ascension - UI Mockup & Icons" in your Figma drafts. It has the Home screen with the left sidebar, plus Pixel Button and Nav Tile components and all 46 pixel icons as components.
- **Icon PNGs:** `assets/icons` holds 96×96 PNGs, crisp nearest-neighbour exports of the in-game icons, made by `tools/icons_export.py`. The game draws these icons in code, so you only need the PNGs for thumbnails, the game icon or promo art.

## Adding content (no code needed)

Game numbers and combat content live in `src/shared/Config.lua`; items, raids, PvP modes, news and tutorial steps live in `src/shared/Content.lua`:
- **New enemy:** add it to `Config.Enemies` (stats, AI style, look, drops).
- **New world:** add it to `Config.Worlds` (colours, spawns, boss, NPCs). The hub portal appears automatically.
- **New technique:** add it to `Config.Abilities` and pick one of the 9 kinds.
- **New quest:** add it to `Config.Quests`.
- **New hairstyle:** draw a 10×8 map in `Sprites.HairMaps` and add its name to `Config.HairStyles`.

## Tests

There's a headless smoke test. It boots the real server and client inside a mock Roblox engine. Then it plays through the main menu, creator, first roll, tour, every nav screen and its buttons, the battle checklist, combat, training, the stylist, dialog, effects, the boss fight, parties, daily rewards, world travel and saving:

    python3 tests/build.py && luau tests/all.luau

You need the standalone `luau` binary from github.com/luau-lang/luau/releases. It should end with `ALL CHECKS PASSED`.
