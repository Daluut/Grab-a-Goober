# Anime Multiverse RPG: notes for Claude Code

> **Current focus: Anime Duels.** Work happens in `duels/` (its own place, `duels.project.json`) following
> `DUELS.md`, one phase at a time. Do not touch the RPG in `src/` unless the user asks.

Roblox anime action RPG with 2D pixel-art combat. Luau. Read `DESIGN.md` for the game design and `SECTIONS.md` for the build plan.

## How we work
- The game is built **phase by phase** from `SECTIONS.md` (3 phases per session). Only work on the section(s) the user names, tick checklist items when they're done, and add a row to the Done log.
- Keep content in data: races, techniques, enemies, worlds and quests go in `Config.lua`; items, raids, PvP modes and tutorial steps go in `Content.lua`. Not in code.
- No giant scripts: new server features go in `src/server/Systems/`, new screens go in `src/client/UI/Screens/`.
- Unfinished features are shown as unfinished, with the phase they arrive in. Never fake them.
- The server is authoritative. The client only sends requests (`Net:FireServer("Light", dir)`); the server validates cooldowns, Ki, range and stun.
- After every change: run the tests, then tell the user what to look at in Studio.
- Original names only. No characters, names or logos from existing anime.

## Layout (synced into Studio by Rojo via `default.project.json`)
| Path | Becomes |
|---|---|
| `src/shared/Config.lua` | ReplicatedStorage.Config: game numbers, races, abilities, enemies, worlds, quests |
| `src/shared/Content.lua` | ReplicatedStorage.Content: items, raids, PvP modes, divisions, news, tutorial steps |
| `src/shared/Sprites.lua` | ReplicatedStorage.Sprites: modular pixel sprites |
| `src/server/GameServer.server.lua` | ServerScriptService.GameServer (Script): combat, worlds, profiles, saving |
| `src/server/Systems/*.lua` | ServerScriptService.Systems: one ModuleScript per feature (Inventory, Meta, Party), each `Init(ctx)` |
| `src/client/Main.client.lua` | StarterPlayerScripts.Main (LocalScript): boots the client, owns the game flow |
| `src/client/Core/` | Store (server link + profile snapshot), Audio |
| `src/client/UI/` | Theme, Icons, Kit, CharacterView, Overlays, App (nav + screens), Worlds, Tutorial |
| `src/client/UI/Screens/` | One module per screen: `Build(ctx, frame)`, `Refresh(d)`, optional `OnShow(arg)` |
| `src/client/World/` | WorldClient + Render, Fx, Hud, Controls, Camera, Clouds, Training, Dialog |

## Commands (Windows PowerShell)
- Live sync to Studio: `rojo serve`, then press Connect in the Rojo plugin in Studio
- Smoke test: `python tests/build.py; luau tests/all.luau` → must end with `ALL CHECKS PASSED` and every stage `0 errors`
- Compile check: `luau-compile --null src/shared/Config.lua` (any file)

## Conventions
- Tabs for indentation, PascalCase config keys, camelCase locals.
- The 2D plane is Z = 0 (X = left/right, Y = up); the camera is on +Z looking at -Z.
- Remotes: one RemoteEvent `Remotes.Net` (first argument = message name) and one RemoteFunction `Remotes.Fn`.
- New server messages: add a `Handlers.X` (in GameServer or a System) and validate every argument. Client listens with `Store.On("X", fn)`.
- Controls: A/D, Space, Shift dash, Z, X, C block, V charge, 1-4, R ultimate, F transform, M menu.
- When adding a server feature, extend `tests/run.luau` with a check for it.
