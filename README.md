# Anime Multiverse RPG

A Roblox anime action RPG with real-time 2D pixel-art fighting. You create your own fighter, roll a race, build your stats, collect techniques, transform, explore themed worlds, and take on bosses, raids and other players.

This repo has a **playable first slice** of the game: it covers the v1 scope from the concept (section 15). The full design, plus the improvements on the original idea, is in **[DESIGN.md](DESIGN.md)**.

## What's playable right now

| System | In this build |
|---|---|
| Character creator | Name, 7 hairstyles, hair, skin, eye, top, pants and belt colours, aura, 3 builds, live animated preview |
| Races | 8 original races from Common to Mythical. Published odds, a pity system, passives and race-only techniques |
| Stats | STR / SPD / DEF / ENG / POT, a random starting roll, 2 free rerolls, stat points every level |
| Combat | Light chain (4-hit finisher), heavy (guard break), launcher into aerial juggles, dash strike, double jump, dash with i-frames, block, **parry**, Ki charge |
| Techniques | 14 abilities + 3 ultimates: projectile, beam, rush, nova, teleport, barrier, counter, buff and volley. Burn, Freeze, Shock and Shadow elements. Mastery levels |
| Transformations | Race forms (Vanari has 3 stages). They boost stats, change hair and aura, and drain Ki |
| Worlds | Nexus Plaza hub, Dragonfist Valley, Shinobi Mistwood, Multiverse Colosseum (PvP) and The Fracture (raid). 4 more worlds show as "coming soon" portals |
| Enemies | 4 AI styles (Brawler, Shooter, Ninja, Guard). They telegraph attacks by glowing red |
| Bosses | Bandit King and Mist Shogun, plus the roaming rival Kaizen. Bosses have a poise/stagger meter and an enrage phase. The 3-phase raid boss summons adds and has a "Rift Collapse" mechanic |
| Quests | 14 quests: kill, boss, combo and level types, quest chains, repeatables, and rewards of race spins and techniques |
| PvP | Free-for-all arena with partial stat normalisation and an Elo-style rating |
| Controls | PC (keys below), touch buttons on mobile, gamepad |
| Saving | DataStore with retries, autosave, save on leave and on shutdown. Never overwrites your data if loading failed |

**PC controls:** A/D move · Space jump (press again in the air to double jump) · Z light · X heavy · C block (tap it just before a hit lands to parry) · Shift dash · 1–4 techniques · R ultimate · Q charge Ki · T transform · M menu · E talk/travel

## Setting it up in Roblox Studio

Make a new Baseplate place, **delete the Baseplate part**, then create these 4 scripts. Paste each file's contents in and use the exact names:

| File | Type | Name | Where |
|---|---|---|---|
| `src/1_Config_ModuleScript.lua` | ModuleScript | `Config` | ReplicatedStorage |
| `src/2_Sprites_ModuleScript.lua` | ModuleScript | `Sprites` | ReplicatedStorage |
| `src/3_GameServer_Script.lua` | Script | `GameServer` | ServerScriptService |
| `src/4_GameClient_LocalScript.lua` | LocalScript | `GameClient` | StarterPlayer > StarterPlayerScripts |

For saving in Studio: **Game Settings > Security > Enable Studio Access to API Services**.

Press Play. The server builds every world from `Config`, so the place doesn't need any parts.

## Adding content (no code needed)

Everything lives in `src/1_Config_ModuleScript.lua`:
- **New enemy:** add it to `Config.Enemies` (stats, AI style, look, drops).
- **New world:** add it to `Config.Worlds` (colours, spawns, boss, NPCs). The hub portal appears automatically.
- **New technique:** add it to `Config.Abilities` and pick one of the 9 kinds.
- **New quest:** add it to `Config.Quests`.
- **New hairstyle:** draw a 10×8 map in `Sprites.HairMaps` and add its name to `Config.HairStyles`.

## Tests

There's a headless smoke test. It boots the real server inside a mock Roblox engine and plays through character creation, race spins, combat, quests, abilities, blocking, KO and respawn, the boss fight, world travel and saving:

    python3 tests/build.py && luau tests/all.luau

You need the standalone `luau` binary from github.com/luau-lang/luau/releases. It should end with `ALL CHECKS PASSED`.
