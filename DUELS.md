# Anime Duels — the current focus

One polished 2D multiplayer fighting mode: two players, one arena, best of five rounds (first to 3).
It is its own Roblox place, synced from `duels.project.json`. The RPG in `src/` is parked and untouched; the duel
shares nothing with it. The fighters are the user's own six drawings (`assets/duels/source/`), animated by
`tools/duel_fighters.py` into `assets/duels/fighters_N.png` + `duels/shared/DuelSheet.lua`.

Scope is fixed: movement, one basic attack, block, dodge, rounds, HUD, results and rematch. No abilities,
progression, extra arenas or menus until this mode is finished.

## Run it
- New place in Studio (Baseplate template is fine: the server removes the baseplate).
- `rojo serve duels.project.json`, then Connect in the Rojo plugin.
- Upload `assets/duels/arena.png`, `fighters_1.png` and `fighters_2.png`; paste the ids into `DuelConfig.Art`
  (`Arena`, `Sheets = { fighters_1, fighters_2 }`).
- Tests: `python tests/build_duels.py; luau tests/duels_all.luau` → must end with `DUELS: ALL CHECKS PASSED`.
- Arena art: `python tools/arena_art.py`; fighters: `python tools/duel_fighters.py`.

## Layout
| Path | Becomes |
|---|---|
| `duels/shared/DuelConfig.lua` | ReplicatedStorage.Duels.DuelConfig: every number and asset id |
| `duels/shared/Motion.lua` | animation state + facing rules every client agrees on |
| `duels/server/` | ServerScriptService.Duels: `Main` (Net remote, Pick/Leave, slots + queue, bounds), `Arena` (colliders), `Rig` (fighter body) |
| `duels/client/` | StarterPlayerScripts.Duels: `Main`, `Input`, `CameraRig`, `ArenaView`, `FighterView`, `Menu` (screen router + wipes), `MainMenu`, `CharacterSelect`, `FighterArt` (portraits + menu animation), `UIKit` (pixel panels, icons, animation runner), `UISound` |

## Phases
### A — arena, character rendering, movement
- [x] One arena, "Lantern Shrine": 16-bit-resolution art at the fighters' pixel size (one upload)
- [x] Animated arena: drifting clouds and fog, twinkling stars, flickering lanterns, falling petals, embers
- [x] Same invisible body for every player (no Roblox avatars), locked to the 2D plane, walls at both ends
- [x] Pixel sprites snapped to the art grid, feet on the floor row, face the opponent, back-step walk
- [x] A/D move, Space jump (tap = short hop, hold = full), jump buffer and coyote time
- [x] Idle, walk, jump, fall, land states
### B — attack, block, dodge, damage (server-authoritative hitboxes)
### C — full animation set and combat effects
### D — two-player match flow and round management
### E — HUD, countdown, round won, results, rematch
### F — polish, test, fix

## Done log
| Phase | What |
|---|---|
| A | Arena art + animated view, fighter rig, sprite rendering, movement, 64 automated checks |
| A | Fighters switched to the user's own drawings: lifted pixel-for-pixel, animated by moving their pixels (101 checks) |
| A+ | Home screen, controls list, arcade-style character select (animated bust, face grid, full-body stance), pick/queue/leave on the server; every fighter has their own stance, flowing tails, forward walk and guarded back-step (145 checks) |
| A+ | Main menu (logo, 5 options with pixel icons, big animated fighter, parallax camera pan), 4x3 arcade character select (showcase transitions, info panel, locked slots), settings, credits, original UI sounds (tools/ui_sfx.py), MENU button moved under the top bar (172 checks) |
| A+ | Roster replaced with 17 of the user's character drawings (tools/cut_roster.py): own stances and flowing cloth in game, detailed 2x showcase art with breathing idle for menus, 6 x 3 select grid (one slot locked) |
| A+ | Fighters now use the user's own 17 hand-made 8 x 8 animation sheets (tools/sheet_cut.py + tools/duel_fighters.py): 52 frames each (idle, walk, jump, fall, land, attack with impact frame, block, dodge, hurt, knockback, victory, defeat), 9 game sheets + showcase; combat animations wait for phase B (431 checks) |
