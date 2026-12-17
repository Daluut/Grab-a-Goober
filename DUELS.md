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
- Art pipeline test: `python tests/test_duels_v2_pipeline.py` → must end with `V2 PIPELINE: ALL CHECKS PASSED`.
- Arena art: `python tools/arena_art.py`; fighters: `python tools/duel_fighters.py`.

## Layout
| Path | Becomes |
|---|---|
| `duels/shared/DuelConfig.lua` | ReplicatedStorage.Duels.DuelConfig: every number and asset id |
| `duels/shared/Motion.lua` | animation state + facing rules every client agrees on |
| `duels/server/` | ServerScriptService.Duels: `Main` (Net remote, Pick/Train/Leave, slots + queue, bounds), `Arena` (colliders), `Rig` (fighter body), `Combat` (attack/block/dodge/damage rules), `Sparring` (CPU partner) |
| `duels/client/` | StarterPlayerScripts.Duels: `Main`, `Input`, `CameraRig`, `ArenaView`, `FighterView`, `Menu` (screen router + wipes), `MainMenu`, `CharacterSelect`, `FighterArt` (portraits + menu animation), `CombatHud` (health bars, K.O.), `UIKit` (pixel panels, icons, animation runner), `UISound` |

## Phases
### A — arena, character rendering, movement
- [x] One arena, "Lantern Shrine": 16-bit-resolution art at the fighters' pixel size (one upload)
- [x] Animated arena: drifting clouds and fog, twinkling stars, flickering lanterns, falling petals, embers
- [x] Same invisible body for every player (no Roblox avatars), locked to the 2D plane, walls at both ends
- [x] Pixel sprites snapped to the art grid, feet on the floor row, face the opponent, back-step walk
- [x] A/D move, Space jump (tap = short hop, hold = full), jump buffer and coyote time
- [x] Idle, walk, jump, fall, land states
### B — attack, block, dodge, damage (server-authoritative hitboxes)
- [x] Attack (J / Z / click): wind-up, impact frame, follow-through; the server tests the hit at the impact frame
- [x] Block (hold K / C): chip damage only, guard faces the opponent, blockstun and push
- [x] Dodge (L / Shift): dash with invulnerable frames and a cooldown; no direction held = slip back
- [x] Damage, hit stun, knockback (sent to the victim's own machine), K.O. with knockback + defeat, winner's victory
- [x] Health bars with drain trail, K.O. banner, hit / block flashes, combat keys on screen
- [x] TRAINING: a CPU sparring partner that uses the same rules (a real player who picks takes its place)
- [x] After a K.O. both fighters are healed and reset (best-of-five rounds come in phase D)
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
| A+ | Fixes: fighters face the way they move (turn to the opponent when still), feet planted, sharper native-size showcase art, more contrast, clean cut-outs |
| B | Combat: attack / block / dodge / damage / knockback / K.O., all decided by the server; health HUD; TRAINING with a CPU partner (470 checks) |
| B+ | Home screen: an exhibition bout behind the menu (MenuFight): two random fighters walk in, trade attacks, block, dodge, hit sparks, knockback finish, victory / defeat; the next bout stars your picked fighter |
| B+ | 8-bit sprite pass (sharpened, 20-colour palette per fighter, solid outline, more contrast); character select redesigned as a versus screen (colour slash, spotlit stage with giant name, speed lines, floor glow, corner brackets, popping tiles, real move numbers) |
| C1 | Fighting-game combat core: J1 > J2 > J3 light chain, heavy LAUNCHER (jump-cancel after it lands) and air SPIKE, Air > Air2 air string, juggle limit, combo counter + damage scaling + total damage, hit-stop, 2 specials per fighter (Dash / Wave projectile / Rise, own names + cooldowns), ULTIMATE meter + lock-on flurry (unblockable) with a per-fighter cinematic cut-in (17 different screen patterns), run (double-tap), crouch, CPU with Easy / Normal / Hard and TRAINING modes (fight / stand / block / jump), all server-decided |
| C1 | Fight HUD: big portraits facing the centre that react to damage (steady / strained / hurt / critical, flash + shudder on heavy hits), health bars with trailing damage and critical pulse, ultimate meter with READY state, ability slots with cooldowns and the player's keys, clock + round pips, combo counter with milestones; PAUSE menu (resume, reset, CPU mode / level, controls, quit); SETTINGS with AUDIO and CONTROLS (rebind every key, clash -> swap / cancel, reset, saved per player); touch controls for mobile; menus no longer let you move the fighter behind them; select-screen hover face fix (527 checks) |
| C2 | MATCHES: best-of-3 rounds with a 60 s clock (time-out = more health left wins, a draw replays), VERSUS screen (skippable), ROUND n / FINAL ROUND / FIGHT! / K.O. / PERFECT / TIME banners, RESULTS (winner + max combo + damage, REMATCH / CHARACTER SELECT / MAIN MENU); PLAY screen with VS CPU (Easy / Normal / Hard) and ONLINE DUEL; 10-lesson interactive TUTORIAL (movement, jumping, light/heavy, combos, block/dodge with a swinging dummy, launchers + air combos, ability 1, ability 2, ultimate, practice fight) that detects each goal, uses your keybinds, and can be restarted / skipped / left from PAUSE (565 checks) |
| C3 | MAIN MENU live exhibition bout: two random fighters really fight behind the menu with the game's moves (chains, launcher + air combo, spike, both abilities with cooldowns, ultimate with its name call, guards, dodges, jumps, knockback), health bars + meters + combo counts, random ODDS (adding up to 100%) that genuinely decide who usually wins (favourite at 80% wins ~85% in tests), K.O. / victory / defeat, "X WINS", new pair; it runs only while the main menu is shown |
| C4 | CHARACTER SELECT info panel: style + DIFFICULTY, four stat bars (POWER / SPEED / DEFENCE / TECHNIQUE, 12 points per fighter, and real: damage dealt, damage taken, walk/run speed, meter gain), CHARACTER LORE, ability 1 / ability 2 / ultimate rows with the player's keys and type icons; the showcase previews each ability in turn (or the one you point at); confirm plays the winning pose |
| C5 | 8-bit AUDIO (original, synthesised by tools/duel_audio.py): menu theme, battle theme, victory jingle (assets/duels/audio/music) and 12 fight sounds (hits light/heavy, block, swing, dash, jump, land, shot, ultimate, K.O., round, fight); DuelMusic crossfades menu / battle / results; fight sounds hooked to hits, guards, landings, shots, ultimates and the match banners. Ids are 0 until uploaded: silent, and SETTINGS > AUDIO says which are missing |
| C6 | SHOP + PROFILE: coins saved per player (DataStore DuelProfile_v1, server-only changes), paid for match wins / losses (VS CPU by level) and the tutorial (once); SHOP screen with BANNERS (your colour on the versus + results screens) and TITLES (replace the line under your name), buy / equip / take off; win-loss record; VIP game pass card (+50% coins) shown as COMING SOON while DuelConfig.Shop.VipPassId is 0 |
| C7 | HUD damage-state FACES: tools/duel_portraits.py draws four portraits per fighter from their own idle and hurt drawings (steady > strained > hurt > critical) with sweat, scratches, bruises, dirt, a black eye and a bleeding cut painted on, worse each step (assets/duels/portraits.png, preview portraits_preview.png); the HUD swaps faces with the health (P2 mirrored to face the centre) once DuelConfig.Art.Portraits.Id is set, until then the bust with overlay marks |
| C8 | SOLO: ARCADE (PLAY > ARCADE) is a ladder of 6 CPU fights against different fighters (Easy > Normal > Hard), full rounds each; results show NEXT FIGHT after a win, CONTINUE (retry the stage) after a loss, ARCADE CLEAR! and +300 coins after the last; the versus screen names the stage. PRACTICE: TRAINING and VS CPU now ask you to pick your fighter, then the CPU opponent; the training CPU fights back at the chosen LEVEL (no rounds) instead of standing still. Mode switches inside the pick cooldown are ignored whole |
| C9 | MENU BOUT fixes: a hit spark from the previous bout no longer grows and spins over the whole screen (the bout clock restarts at 0, old sparks are cleared and never drawn at a negative age); the meter bar under the health bars is hidden; bouts are less predictable: odds squeezed toward even, a hidden form on the day per fighter, COUNTER! hits (x1.45) and FIRED UP! comebacks at low health (full meter, heavier, faster; likelier for the underdog), ultimates more often |
| C10 | FACING: every fighter's drawings checked frame by frame; BRAKKA's idle, walk, last landing and last recovery frames were drawn facing left (he looked backwards while moving), now mirrored as they are cut (tools/sheet_cut.py DRAWN_LEFT); rebuilt fighters_3.png, showcase.png and portraits.png (to re-upload); the other 16 fighters face right throughout |
| C11 | SHARP PIXELS (early part of master-plan Phase 2): match camera picks a whole-number scale (4x at 1920x1080, 3x at 1366x768 / 1600x764, 1x on an 844x390 phone) from Camera.MinRows and the wall-to-wall fighter span, snaps its centre to the pixel grid, pans between the fighters and stops at the stage edges, and never lets a fighter leave the screen; arena canvases render at screen scale; fighter billboards corrected for their depth so fighter and arena pixels match exactly; menu art (select showcase, roster faces, HUD faces, exhibition bout) placed by Kit.pixelPlace at whole-number scales on whole pixels; the test mock now computes real GUI layout (AbsoluteSize / AbsolutePosition) and tests project every sprite at four screen sizes. tests/shots_driver.luau: element dump for screenshots (renderer not finished) |
| C12 | DATA SAFETY (master-plan Phase 1, part 1): new server/SafeStore.lua wraps DataStores with UpdateAsync, retries with backoff, a session lock (_Lock {Job, At}, stale after 300 s) and schema migration. Profile v2 keeps every v1 field (migration only stamps SchemaVersion); a profile that fails to load is never written and the player sees DATA NOT LOADED; purchases need a loaded profile; autosave every 60 s; BindToClose saves and releases everyone; coin changes go through Profile.Grant with a 25-entry log; wins under 20 s pay no coins; beating the same opponent again and again pays less (full for 3, then -25% each, min 25%). Settings use the same store. ART_SPEC.md: the full art spec for the user (fighters, maps, UI, FX, audio) |
| C13 | MANY MATCHES PER SERVER + SECURITY (master-plan Phase 1, done): server/MatchManager.lua runs every match as its own instance (own invisible stage 500 studs along X, own slots, own Match controller, attributes on workspace.DuelMatches.<id>), up to DuelConfig.Matches.Max = 20. Online pairs first come first paired (two players waiting alone are put together; a queue when every instance is in use); VS CPU, arcade, training and tutorial are private instances that close when their player leaves ("Busy" when there is no room). Match.lua is now one object per instance; Combat hooks answer per body. Client: MatchLink (our match's id, origin, attributes, bodies); camera, arena art, fighters, HUD, results, music, tutorial and projectiles follow only our own match. server/Security.lua: per-player rate limits by message group, Validate helpers (finite / whole / in range / short strings) on every handler, a speed check that puts back a body its owner teleports, and the SERVER AUTHORITY write-up. The tutorial reward needs 45 s in a real tutorial and 8 hits on the dummy; match rewards get the match length and opponent (anti-farming). Tests: 5 instances at once, hits never cross matches, the cap, the queue, rate limits, NaN/huge arguments, the teleport check, the tutorial reward |
| C14 | NEW SPRITE FORMAT, code side (master-plan Phase 2.3): tools/duel_fighters_v2.py checks ART_SPEC.md strips (128 px frames, soles on row 120, no half-transparent pixels, at most 24 colours, known names with a did-you-mean hint, body centred) with clear messages, packs 1024 sheets of 64 frames (no mirrored copies) and writes the generated duels/shared/DuelSheet2.lua (per-frame durations, impact frames, hit / step / swing / trail events, optional anims.json per fighter). shared/SpriteSet.lua serves old and new art side by side (a fighter switches once DuelConfig.Art.V2[n] has all its sheet ids), flips with a negative ImageRectSize.X, resolves missing animations through a fallback chain, and maps each move's own animation onto its unchanged Startup / Active / Recovery. FighterView draws v2 fighters at half an arena pixel (same size in studs) with their own state animations; the camera keeps an even scale while one is on screen so their pixels stay whole; the arena redraws on a scale change; only the current match's art (plus portraits) is preloaded. Fix: a save queued before shutdown could take a released profile lock back. Tests: python pipeline test on throwaway strips, Luau tests with a stand-in v2 entry at 4 screen sizes |
