# Anime Multiverse RPG: notes for Claude Code

Roblox anime action RPG with 2D pixel-art combat. Luau. Read `DESIGN.md` for the game design and `SECTIONS.md` for the build plan.

## How we work
- The game is built **section by section** from `SECTIONS.md` (3 sections per session). Only work on the section(s) the user names, tick checklist items when they're done, and add a row to the Done log.
- Keep content in data: new races, techniques, enemies, worlds and quests go in `src/shared/Config.lua`, not in code.
- The server is authoritative. The client only sends requests (`Net:FireServer("Light", dir)`); the server validates cooldowns, Ki, range and stun.
- After every change: run the tests, then tell the user what to look at in Studio.
- Original names only. No characters, names or logos from existing anime.

## Layout (synced into Studio by Rojo via `default.project.json`)
| File | Becomes |
|---|---|
| `src/shared/Config.lua` | ReplicatedStorage.Config (ModuleScript): all game numbers and content |
| `src/shared/Sprites.lua` | ReplicatedStorage.Sprites (ModuleScript): modular pixel sprites |
| `src/server/GameServer.server.lua` | ServerScriptService.GameServer (Script) |
| `src/client/GameClient.client.lua` | StarterPlayerScripts.GameClient (LocalScript) |

## Commands (Windows PowerShell)
- Live sync to Studio: `rojo serve`, then press Connect in the Rojo plugin in Studio
- Smoke test: `python tests/build.py; luau tests/all.luau` → must end with `ALL CHECKS PASSED` and every stage `0 errors`
- Compile check: `luau-compile --null src/shared/Config.lua` (any file)

## Conventions
- Tabs for indentation, PascalCase config keys, camelCase locals.
- The 2D plane is Z = 0 (X = left/right, Y = up); the camera is on +Z looking at -Z.
- Remotes: one RemoteEvent `Remotes.Net` (first argument = message name) and one RemoteFunction `Remotes.Fn`.
- New server messages: add a `Handlers.X` function in the server and validate every argument. New client messages: add a `Handlers.X` function in the client.
- When adding a server feature, extend `tests/run.luau` with a check for it.
