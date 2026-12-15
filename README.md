# Rift Ascension (Anime Multiverse RPG)

A Roblox anime action RPG with real-time 2D pixel-art fighting. You create your own fighter, roll a race, build your stats, collect techniques, transform, explore themed worlds, and take on bosses, raids and other players.

This repo has a **playable first slice** of the game: it covers the v1 scope from the concept (section 15). The full design, plus the improvements on the original idea, is in **[DESIGN.md](DESIGN.md)**. The section-by-section build plan is in **[SECTIONS.md](SECTIONS.md)**.

## What's in this build (Phase 1)

A full menu game in a chunky 16-bit pixel style: a main menu, a character creator, the Bloodline Rift race roll, a top nav bar with ten working sections (Home, Character, Inventory, Abilities, Races, Multiplayer, Raids, PvP, Story, Settings), a tutorial, and the 2D side-view fighting world underneath. See [SECTIONS.md](SECTIONS.md) for the full list and for what is marked unfinished.

**PC controls:** A/D move · Space jump (twice for a double jump) · Shift dash · Z basic · X heavy · C block (tap just before a hit to parry) · V charge energy · 1–4 abilities · R ultimate · F transform · M menu · E talk / train

## Setting it up in Roblox Studio

**Recommended: Rojo live sync** (edits from Claude Code show up in Studio straight away)
1. Install the Rojo plugin in Studio, and get `rojo.exe` from github.com/rojo-rbx/rojo/releases.
2. In the project folder run `rojo serve`. In Studio, open a Baseplate place and press **Connect** in the Rojo plugin.

Rojo maps `src/server` into ServerScriptService, `src/client` into StarterPlayerScripts and `src/shared/*.lua` into ReplicatedStorage (see `default.project.json`). There are too many modules now to copy by hand, so use Rojo.

For saving in Studio: **Game Settings > Security > Enable Studio Access to API Services**. Press Play. The server builds every world itself (and removes the template Baseplate).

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
