# Overnight report: Anime Duels

All work is on branch `claude/youthful-sagan-dqqmvs`. Get it with `git pull origin claude/youthful-sagan-dqqmvs`, then `..\rojo serve duels.project.json`.
Tests: `DUELS: ALL CHECKS PASSED` after every change. Screens: `docs/morning/screens.png`.

## What changed

**Opening cutscene (new)**
- When you join, a short opening plays: a lantern lights in the dark and two lines type out. Three random fighters then flash past in slanted panels with their face, name and title, Persona-style. A flash, the ANIME DUELS logo slams in, then PRESS ANY KEY.
- Any key, click or tap skips it. It plays once per session. SETTINGS > AUDIO > OPENING: WATCH plays it again.
- The text and timing are in `DuelConfig.Intro`.

**Ultimate cut-in**
- Your fighter's face fills their side of the screen, with a strip of their eyes across the top. A slanted name plate shows the fighter and the ultimate's name, then the ultimate plays.
- New "super flash": while the cut-in plays, the opponent is frozen for 0.45 s of the 0.6 s wind-up. Before, they could walk away during the cinematic and make you waste a full meter. The last 0.15 s is left open so they can dodge it on reaction.

**Combat**
- A new frame-data check runs with the tests. It confirms every combo (J1>J2>J3, into heavy, into specials, air strings) connects even if you press 0.15 s late in the slower stance, and that jabs are only slightly unsafe when blocked.
- The check found one combo that dropped: J2 into WAVE. The Wave's wind-up is now 0.14 s (was 0.18 s), so that combo connects.
- The other combat numbers already held up well (buffered inputs, cancels, hit-stop by hit strength, coyote jump, short hops), so I left them as they were.
- Earlier tonight: one server error can no longer freeze a match, failing requests now show a warning in Output, and the CPU's body no longer gets stuck in collisions.

**Menus and UI**
- Main menu:
  - "Character Select" is renamed CHARACTERS and is clickable.
  - A new set of two-tone pixel icons, a different one for each menu entry.
  - A framed EXHIBITION BOUT card with a LIVE tag and odds.
- PLAY screen: six large mode panels (Arcade, VS CPU, Knockout, Online Duel, Training, Tutorial), each with an icon and a short description.
- CHARACTERS: square named tiles, a RANDOM fighter tile, a mastery panel, stat bars, lore and the move list.
- SHOP:
  - Cards preview your real nameplate in each banner's colour.
  - COMMON / RARE / EPIC tiers, an "ON" ribbon on what you're wearing, and icon tabs.
  - Cosmetics only, as before.
- PROFILE: a nameplate card, gold medals on achievements, and clearer stats.
- PROGRESS: mission rows with icons and stars.
- Text sizes now follow screen height, so nothing is huge on big screens or tiny on small ones.
- Fight HUD:
  - A CPU tag on the CPU's portrait.
  - The stance badge no longer covers the ability icons.
  - Touch buttons laid out with no overlaps (tested).

**Stages**
- All 7 stages without painted art now draw proper stand-in scenery made of layered shapes, each with its own look:
  - mountains and a rope bridge
  - neon rooftops
  - forest
  - temple gate
  - forge
  - underground shrine with lanterns
  - sky keep with battlements
- They show on the stage-select previews too. Each one is labelled "ART IN PROGRESS" until its painted art is uploaded.

**Knockout mode (playable)**
- 3 lives and damage percent.
- Platforms you can drop through, double jump, fast fall and recovery moves.
- Ring-outs and sudden death.
- The CPU knows how to recover back onto the stage.

## What I still need to do
- **Character sprites:** I left these for you as you asked. KAZE is on the new art; the other 16 fighters still need new sheets.
- **Touch buttons:** they work, but they still look like plain dark squares. They need a polish pass.
- **Settings, leaderboards and credits screens:** these need the same look pass the other menus got.
- **Online:** play-testing with 2 real players in a live server. It can't be tested here.

## YOU NEED TO UPLOAD / CREATE
Every one of these is `0` right now. The game works without them, and products with ID 0 stay hidden.
- **Products:** VIP, Fighter Pass, Founder pack, 4 coin packs (product IDs in DuelConfig).
- **Badges:** 12 badge IDs.
- **Stage art:** the atlases are now made: upload `assets/duels/maps/<Id>.png` (MountainPass, NeonRooftops, OldWood, TempleGate, GreatForge, Undershrine, SunwingKeep, PracticeHall) as Images in the Asset Manager, then put each image id in `Art.Atlas` of `duels/shared/Maps/<Id>.lua`. Until then those stages show their flat stand-in shapes. Still needed per stage: a thumbnail and a music track.
- **Sounds:** music tracks and sound effects (Settings > Audio lists which are missing).
- **Character art:** new-art V2 sprite sheets for the 16 fighters other than KAZE, plus their portraits if they change.
- **Leaderboards:** turn on the OrderedDataStores `DuelBoardWins_v1` and `DuelBoardStreak_v1` by publishing with API access enabled.
- **Before you publish:** save a version of the place. I haven't published anything.

## What to look at in Studio
1. Press Play. The opening should run; press any key to skip it.
2. Settings > Audio > OPENING: WATCH plays it again.
3. VS CPU: fill your meter in Training, press R. The CPU should freeze during the cut-in, then get hit.
4. Training: J then J then the WAVE special. It should combo without a gap.
5. Shop, Profile, Play, Characters and stage select: check the new looks.
