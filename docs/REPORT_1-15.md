# PIXEL CLASH: REPORT FOR PHASES 1 TO 15

Everything below was checked in a simulated Roblox (`tests/mock.luau`) and in pictures drawn from the game's own interface
code. **Nothing has been run in Roblox Studio**: that is your checklist in part 2. Phase 14 is designed, not built.

## 1. What changed
| Phase | In plain words | Main scripts (`duels/`) |
|---|---|---|
| 1 Audit | Most of the listed safety work already existed: saves that cannot wipe, one owner per save, checked and limited messages, several matches per server. The findings are in `HANDOFF.md`. | server/SafeStore, Profile, Security, MatchManager |
| 2 Controls | Stances and KAZE, HOKU, HAYATE are gone from the game (old saves still move over). The new keys, with your own choices kept. | client/Input, SettingsScreen; shared/DuelConfig |
| 3 Sprites and movement | Fighters are drawn at whole-pixel sizes, so no blur. Lean, walk, run, skid, turn, jump, landings and crouch. Sprite Viewer on F7 in Studio. | client/FighterView, SpriteViewer; shared/Locomotion, PixelScale, SpriteSet |
| 4 Combat | Hits come from the drawn weapon, and dashes no longer pass through. Heavy, launcher, sweep, high and low block, grab with a break. | server/Combat; shared/Boxes, Moves |
| 5 KAGE twice, 2v2 | Two sprites on one body was a loading race; it cannot happen now. Four fighters have marks, rings, tags and portraits. | client/FighterView, CombatHud; server/MatchManager |
| 6 Modes | Casual and ranked queues for 1v1 and 2v2, this server first and then others. You practise while waiting. Parties queue together. | server/Matchmaker, CrossServer, Party; shared/Modes |
| 7 Rewards, fair play | Rewards counted line by line. Behaviour Score, growing cooldowns for leaving, reports, a review page for you. | server/Rewards, Fair, Reports, Admin; shared/RewardConfig, FairConfig |
| 8 Ranked | Nine ranks, placements, protection after a promotion, five leaderboards. | server/Ranks, Leaderboard; shared/RankConfig; client/RankScreen, BoardScreen |
| 9 Tutorial | About 90 seconds. The server watches what you do. The ultimate is full the moment its step starts. | server/Lessons; shared/TutorialConfig; client/Tutorial |
| 10 Mobile | New touch controls with a button editor, a phone layout for every screen, graphics quality, the empty JOIN button fixed. | client/TouchControls, Phone, Quality, UiCheck; shared/TouchConfig |
| 11 Abilities | 34 different abilities and 17 ultimates, each with its own hitbox, effect and sound. | shared/Abilities; server/AbilityServer |
| 12 Cutscenes | Title, versus, rounds, K.O. in slow motion, the ultimate scene, rank up, victory quotes. None can be skipped (changed Dec 24). | client/Cutscene, Scenes; server/UltCine |
| 13 Effects | Each kind of hit looks different; 17 weapon trails, dust, cracks, pixel damage numbers; stages react. | client/FxPool, HitFx, MoveFx; shared/FxConfig |
| 14 New UI | **Designed only**: 12 pictures in `docs/ui/`. You asked to see them before they are built. | tools/ui_design.py |
| 15 Battle pass, shop | Season 1 with 50 tiers and a live preview, CLAIM ALL, weekly missions, four skins, a phone shop. | server/Season, Purchases; shared/Cosmetics; client/SeasonScreen, ShopScreen |
| Other | Analytics (counts only), the CPU balance check, a full audio list. | server/Analytics; tools/duel_balance.py, audio_list.py |

## 2. Test checklist (Studio)
Save a version of the place first (File > Version History). Run `rojo serve duels.project.json`, press Connect, then Play.
For two players: Test tab > Clients and Servers > 2 players > Start.

1. **Start**: the title shows, any key opens the home page. Turn the sound on.
2. **Tutorial**: do each step. The R meter must be full the moment the ultimate step starts. Miss once: it fills again. You get coins once only.
3. **Moves (Training)**: J, K, W+K, S+K, S+J, J in the air, SHIFT then J. Turn on HITBOXES: the box sits on the weapon. Dash at the dummy and attack: it must hit.
4. **Grab**: G next to a blocking dummy throws it. With two players: B presses G at once: BREAK!
5. **Abilities**: with each fighter press Q, E, then R at a full meter. If R misses, half the meter comes back.
6. **KAGE**: play KAGE against KAGE, rematch three times: one sprite each, always. If you ever see two, send me the yellow warning from Output.
7. **Sprite Viewer**: F7. Orange labels are stand-ins for art not drawn yet.
8. **Casual with 2 clients**: both queue Casual 1v1: MATCH FOUND, versus, fight. On the results press REMATCH on both.
9. **Leaving**: A leaves in the middle of a casual match: B wins, A loses 10 Behaviour Score and waits 1 minute.
10. **Ranked with 2 clients** (tutorial done on both; for the test set `Modes.RankedLevel = 1`, then put 5 back): play one, look at the RP line. Then A leaves in the middle: A gets a loss, loses 10 RP more and waits 5 minutes. B wins.
11. **Away**: touch nothing in an online round: a warning at 20 seconds, out at 40.
12. **2v2**: four clients, or two in a party plus CPU after 30 seconds. Four portraits, tags on everybody, no hits on your partner. Close one client: a CPU labelled CPU takes over.
13. **Party**: A creates, B joins with the code, B sees a readable JOIN button in a menu and in a fight.
14. **Private match**: DUEL and KNOCKOUT. No coins are paid.
15. **Report**: report the other player from the results, then open the admin panel > REVIEW.
16. **Leaderboards**: WORLD, FRIENDS, HIDE ME.
17. **Battle pass**: it is off until `Cosmetics.Season.StartsAt` is set; in Studio the ADMIN panel can run the season as a test and give season XP. Drag the road, tap rewards for the preview, CLAIM ALL. PREMIUM says it is not on sale until the skins have ids.
18. **Shop**: buy, wear, change skin in the SKINS strip of the select screen. The item shows in a fight.
19. **Phone**: Test > Device, iPhone SE and iPhone 14, sideways. Walk, run at the edge of the pad, swipe up on HEAVY. SETTINGS > TOUCH > move a button, rejoin: it stays.
20. **Settings**: Reduce Motion, Reduce Flashing, Screen Shake, Colour-safe, bigger text, one-handed keys, toggle block.
21. **Saving**: Game Settings > Security > Studio Access to API Services on. Play a match, stop, start: coins, rank and settings are back.
22. **Speed**: Ctrl+F6 (MicroProfiler) in a 2v2 with ultimates. Tell me if frames go over 16 ms, or 33 ms on a phone.

Other servers (ranked rejoin on another server, cross-server matches) work only in the published game, not in Studio.

## 3. What was tested
| What | How | Result |
|---|---|---|
| Server rules, saves, purchases, security, rewards, rank, penalties, party, queues, tutorial, abilities, ultimates, season, analytics | `python3 tests/run_duels.py <luau>` | passed: 4,941 checks |
| Art pipeline and one body per frame | `tests/test_duels_v2_pipeline.py`, `tests/test_one_body.py` | passed |
| Every screen on 4 phone and tablet sizes: text 14 px or more, buttons 48 px or more, none blank, hidden or off screen | part of the suite | passed |
| Look of the screens | pictures from `tests/shots.py`, looked at by eye | looked right |
| Balance | CPU against CPU, `tools/duel_balance.py` | passed: about 1,000 bouts per fighter, all 17 between 47.9% and 52.7% (`docs/BALANCE.md`). Before tuning GRIMHOLD won 73% and KAGE 35% |
| Studio, real phones, frame rate, sound by ear, real network delay, real purchases, teleports between servers, Roblox receiving analytics | - | **not tested**: needs Studio or the live game |

## 4. Known problems and unfinished work
- **Phase 14 is not built**: it waits for your look at the designs. They are in `docs/ui/` and, as editable layers, in Figma: https://www.figma.com/design/ebFb9C1Qu5SoWYpQP6hmyG
- **Animations are not finished.** 31 of 47 strips per fighter are not drawn (158 frames each, 2,686 in all). Running, turning, the grab, heavy, low, air attacks, abilities and ultimates borrow the closest pose. Each one is labelled in the Sprite Viewer.
- The four season skins are recoloured copies, not new outfits, and use the fighter's normal face.
- 25 new sounds are made but not uploaded; similar uploaded sounds play until then. Four stages have no background ambience.
- The fighters' and stages' effects are drawn in code; no effect sheets are painted.
- Lanterns painted into the stage pictures cannot sway: only their light moves.
- The balance check shows how the CPU does, not good players. GRIMHOLD deals 20% less, SEIRYU 15% less, and KAGE, TINK, ODO, NYX and RIME 15% more than their stats say (`DuelConfig.Trim`).
- Roblox has no official way to open its own report window from a script, so REPORT sends to your review page only.

### Where the game differs from the brief
- KNOCKOUT is kept, inside PRIVATE MATCH. Burst, guard meter and emotes are kept too.
- A casual match filled only with CPUs pays like VS CPU, so waiting for CPUs is not a way to farm.
- Fighters keep their natural heights (112 to 119 px); stretching them equal caused the blur.
- Gamepad B plus a direction is also dash, so it grabs only with someone in reach. L3 always grabs.
- The old all-time ONLINE WINS board is now weekly CASUAL WINS. The old numbers are kept.
- KAZE, HOKU and HAYATE appear nowhere; `Progression.Renamed` and `DuelConfig.Reserve` stay so old saves still load.
- GANTO's and GRIMHOLD's Q and E were swapped to match the brief.

## 5. You must upload or create
| What | Where it goes |
|---|---|
| 25 sounds in `assets/duels/audio/sfx/` (the rows marked "needs an id" in `docs/AUDIO_LIST.md`) | `DuelConfig.Sfx`, the key of the same name |
| 4 skins: `assets/duels/v2/skins/SkinS1Kage_1.png`, `SkinS1Tesshin_1.png`, `SkinS1Aurel_1.png`, `SkinS1Pip_1.png` | `Sheets = { 0 }` of that skin in `Cosmetics.lua`. Premium goes on sale only once its three are in |
| `assets/ui/rank_emblems.png` (optional) | `RankConfig.EmblemSheet` |
| Season start time | `Cosmetics.Season.StartsAt` (battle pass), `RankConfig.SeasonStart` (ranked) |
| Developer product for skipping a tier (optional; hidden without it) | `Cosmetics.Season.TierSkip.Id` |
| Private servers | Creator Hub > Experience > Access |
| Badges (optional): one per achievement | `Badge = 0` lines under ACHIEVEMENTS in `DuelConfig.lua`; achievements work without them |

## 6. Sprite list
`docs/SPRITE_LIST.md`, KAGE first, with frames, poses, size, file name, victim sprite and effect for each strip.
A ready prompt for each strip: `docs/sprites/kage.md` and one file per fighter. Start with KAGE's 14 essentials (58 frames).

**Tools that help:** *Aseprite* to clean each strip (fix the palette to 32 colours, line the feet up on row 120 with onion skin,
export one horizontal strip). *Blender* with a simple mannequin to pose hard moves (heavy, throw, ultimate) and draw over the
render at 128 px. *Figma* for the screens only, not for sprites.

## 7. Numbers to tune
| What | Now | Where |
|---|---|---|
| Casual win / loss, coins and XP | 50, 100 / 15, 40 | RewardConfig.Modes |
| Ranked win / loss | 80, 150 / 20, 50 | RewardConfig.Modes |
| VS CPU win: Easy, Normal, Hard / loss | 20, 35, 60 coins / 5 | RewardConfig.Cpu |
| Arcade: fight, clear, first clear | 30, 300, 500 coins | RewardConfig.Arcade |
| First win of the day, perfect round, comeback | 150, 20, 25 coins | RewardConfig |
| Win streak | +10% a win, up to 50% | RewardConfig.StreakStep, StreakMax |
| Soft daily limit | 3,000 coins, then 25% | RewardConfig.DailyCap, OverCap |
| Ranked win / loss | about +20 / -15 RP (between 10 and 35) | RankConfig.Win, Loss, Least, Most |
| Extra for leaving ranked | -10 RP | RankConfig.LeaveExtra |
| Protected matches after a promotion | 3 | RankConfig.ShieldGames |
| Placements, best start | 5, GOLD III | RankConfig.Placements, PlaceMax |
| Behaviour Score: finish, leave, away, dodge | +1, -10, -8, -5 | FairConfig |
| Cooldown after leaving casual | 1, 3, 10 min | FairConfig.Steps |
| Cooldown after leaving ranked | 5, 15, 60 min, 24 h | FairConfig.Steps |
| No ranked below / low pool below | 70 / 50 | FairConfig.RankedScore, LowScore |
| Away: warning, out | 20 s, 40 s | FairConfig.AfkWarn, AfkKick |
| CPU offer in casual | after 30 s | Modes.CpuAfter |
| Ability cooldowns and damage | 3 to 8 s | Abilities.lua |
| Balance multiplier per fighter | 0.80 to 1.15 | DuelConfig.Trim |
| Battle pass | 8 weeks, 50 tiers, 1,000 XP a tier: about 3.5 hours of play a week | Cosmetics.Season |

## 8. Questions
1. The 12 screen designs: build them as they are, or what should change?
2. KNOCKOUT: keep it in PRIVATE MATCH, or take it out?
3. When should Season 1 start?
4. The season skins are recolours for now. Sell premium with them, or wait for real redesigns (Part 27)?
