# Anime Duels — the current focus

One polished 2D multiplayer fighting mode: two players, one arena, best of five rounds (first to 3).
It is its own Roblox place, synced from `duels.project.json`. The RPG in `src/` is parked and untouched; the duel
reuses only the fighter sprite sheets (`src/shared/FighterSheet.lua`, `assets/characters/sheet_N.png`).

Scope is fixed: movement, one basic attack, block, dodge, rounds, HUD, results and rematch. No abilities,
progression, extra arenas or menus until this mode is finished.

## Run it
- New place in Studio (Baseplate template is fine: the server removes the baseplate).
- `rojo serve duels.project.json`, then Connect in the Rojo plugin.
- Upload `assets/duels/arena.png` (Asset Manager > Import) and paste its id into `DuelConfig.Art.Arena`.
- Tests: `python tests/build_duels.py; luau tests/duels_all.luau` → must end with `DUELS: ALL CHECKS PASSED`.
- Arena art: `python tools/arena_art.py` (writes the atlas and `arena_preview.png`).

## Layout
| Path | Becomes |
|---|---|
| `duels/shared/DuelConfig.lua` | ReplicatedStorage.Duels.DuelConfig: every number and asset id |
| `duels/shared/Motion.lua` | animation state + facing rules every client agrees on |
| `duels/server/` | ServerScriptService.Duels: `Main` (slots, bounds), `Arena` (colliders), `Rig` (fighter body) |
| `duels/client/` | StarterPlayerScripts.Duels: `Main`, `Input`, `CameraRig`, `ArenaView`, `FighterView` |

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
