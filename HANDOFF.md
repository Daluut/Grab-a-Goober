# PIXEL CLASH: HANDOFF

Working through the COMPLETE OVERHAUL BRIEF (v3), Phases 1 to 15, then stop for the owner's feedback (report = brief Part 26).
Branch: `claude/eloquent-edison-j2wzqs`. Game code: `duels/` (project file `duels.project.json`). `src/` is another, parked game.


**Latest (C192):** the CPU bout is on the home page all the time, on the stage's real floor; PLAY redrawn; every text drawn at its planned size (`Theme.Notes`, `Kit.wordSize`, `UiType.Em`). Seen in test renders only, not yet in Studio.

## Checklist
- [x] 1 Audit, save safety, security, match instances (most existed already; see the audit)
- [x] 2 Stances and old fighters out, new controls
- [x] 3 Sprite pipeline, whole-pixel display, movement state machine, Sprite Viewer, sprite list
- [x] 4 Combat core: drawn hitboxes, swept hits, light / heavy, grab, block
- [x] 5 KAGE duplicate and full 2v2
- [x] 6 Modes, matchmaking, parties
- [x] 7 Rewards, penalties, Behaviour Score, reports, admin review
- [x] 8 Ranked
- [x] 9 Short tutorial with instant ultimate
- [x] 10 Mobile fit and smoothness, invite button, button scan
- [x] 11 Abilities and ultimates
- [x] 12 Cutscenes
- [x] 13 Effects
- [x] 14 UI redesign (Figma first, the owner looks before it is built)
- [x] 15 Battle pass and shop
- [x] 16 Progression: missions, mastery, account level
- [x] 17 Audio
- [ ] 18 Remaining fighters' art and skins: code, designs and prompts DONE; the drawings wait for the owner's art
- [x] 19 Full regression testing, final missing-art report
- [ ] 20 Trailer and TikTok content: record mode, shot list and cutting tool DONE; the videos wait for the owner's recordings

## How to run things
- All checks (about 20 s): `python3 tests/run_duels.py <luau>`   Art pipeline: `python3 tests/test_duels_v2_pipeline.py`
- Pictures without Studio: `LUAU=<luau> python3 tests/shots.py [part of a name]` -> `shots/`
- Sheets after new art: `python3 tools/duel_fighters_v2.py`; list of missing art: `python3 tools/sprite_list.py`
- These are a simulated Roblox (tests/mock.luau). Nothing here has been run in Roblox Studio: that is the owner's test checklist.

## Audit: the brief's list of known problems (17 Dec)
| # | Problem | Found | Now |
|---|---|---|---|
| 1 | All attacks reuse one row | partly true: LIGHT 1, 2, 3 have their own strips; heavy, launcher, lows, grabs, abilities borrow | stand-ins until drawn (docs/SPRITE_LIST.md) |
| 2 | Crouch is a landing frame | true | own crouch states; crouch_idle has 1 drawn frame, 4 wanted |
| 3 | Hits measured from the body's centre | true | fixed: drawn boxes |
| 4 | Dash-through misses | true | fixed: swept tests |
| 5 | Specials are three shared types | true | Phase 11 |
| 6 | E bound to Interact | already fixed | |
| 7 | Tutorial completion claimed by the client | mostly fixed (time and hits checked) | every step checked in Phase 9 |
| 8 | Failed load can wipe a save | already fixed (SafeStore: UpdateAsync, session lock, retries, BindToClose) | |
| 9 | One match per server | already fixed (MatchManager) | |
| 10 | Sound ids 0 | already fixed; 4 ambience loops still 0 | |
| 11 | Blurry, uneven scaling | true (1.06 to 1.13) | fixed: whole pixels |
| 12 | One global floor | true | fixed: each match's own FloorY and HalfWidth |
| 13 | Thin cutscenes | true | Phase 12 |

## KAGE appearing twice: which cause was true
- Shadow clone in the drawings: no (every frame of every fighter checked, tests/test_one_body.py). Wrong Start / Count / mirror: no (same test).
- Two views on one body: YES, a race while the body loads in. Fixed at the root, with a warning if it ever happens again.
- Views left behind after a respawn or rematch, or effect afterimages left over: not found.

## Decisions and disagreements with the brief (tell the owner)
- KODI and RIME already have a name, title, lore, stats and ultimate.
- KAZE and HAYATE are kept only in `Progression.Renamed` (moves old saves over) and `DuelConfig.Reserve`; nothing shows them.
- In the game but not in the brief, kept: Knockout mode, burst, guard meter, stale moves, emotes.
- Gamepad "B + direction = grab": the same press is a directional dash, so it grabs only with a foe in reach; L3 always grabs.
- Roblox's Input Action System is not used: the game's own controller already does rebinding, swapping, buffers and touch.
- Fighters are drawn at their natural height (112 to 119 px) instead of stretched to equal height (that caused the blur).
- Colour limit raised from 24 to 32, as the brief says. Both art folder layouts work.

## Abilities (Phase 11)
- All 34 are data in `duels/shared/Abilities.lua` (numbers, frames, effect, sound, hitbox, when the CPU uses them), run by `duels/server/AbilityServer.lua`.
- Names chosen where the brief left them open: KODI MAUL RUSH (Q) and ELDER ROAR (E); RIME FROST LINE (Q) and GLACIER WALL (E).
- GANTO and GRIMHOLD had Q and E the other way round from the brief: swapped to the brief's order. The Reserve fighter needs two abilities written before he can return.
- Knockout's recovery jump is still the shared RISE, the same for everybody.
- STAND-IN FRAMES: each ability plays `ability_1` / `ability_2` where they were drawn, else the closest drawn animation (listed per fighter in docs/SPRITE_LIST.md). Multi-part ones reuse others: MAUL RUSH and TEMPLE RUSH (J1, J2), SAGE ASCENT (rise, Spike, land), ANVIL DROP (rise, Spike), LOTUS PALM (block_hold), TWIN RISE (Launch), DUSK STEP (dodge_back), ELDER ROAR (ult_start).

## Cutscenes (Phase 12)
- `duels/client/Cutscene.lua` plays, `duels/client/Scenes.lua` is the data (tracks and keys on a 480 x 270 grid), `duels/shared/Story.lua` the words
  (18 rivalries, 3 quotes per fighter). Scenes run on the server's clock, so both players see the same frame.
- Title: `TitleScreen.lua` (3.5 s once, then 1 s; `SeenTitle` is saved with the settings).
- Ultimate: `duels/server/UltCine.lua` owns it (who is held, the blows, the refund); numbers in `DuelConfig.UltCine`. Unblockable, but it can be
  dodged, jumped or outranged; the flurry cannot K.O.; the round clock waits.
- No match scene can be skipped (versus, entrances, K.O., ultimates; the SKIP button and its server message were taken out Dec 24, asked for by the owner). The tutorial, the title and the boot wipe still can.
- The slow "camera push" of the brief is a camera move onto the two fighters and closing bars, not a zoom: the camera only has whole-pixel zooms,
  and a half zoom would smear the pixel art.
- Stand-ins: the bust and eyes are the 64 px HUD portraits, enlarged. A drawn 256 px bust per fighter would replace them (see the art report).

## Effects (Phase 13)
- All looks and numbers: `duels/shared/FxConfig.lua`. `HitFx` (six kinds of hit), `MoveFx` (dash, jump, landing, afterimages, 17 weapon trails), `Fx`
  (abilities, ultimates, projectiles, shake), all drawn from `FxPool`, which is made while the menus are up: the test plays a round and
  counts what is created in the client (0). The server still makes one Part per projectile or trap (they have to replicate).
- Effects stand behind the fighters. One exception: a hit has a small core in front at the point of contact, inside the bodies; behind only, a
  hit at close range could not be seen.
- `ArenaView.React`: lights swing, petals are blown loose, embers rise in an ultimate. The lanterns are painted into the stage pictures, so it is their
  light that sways, not the lantern; swaying lanterns need them as separate sprites.
- Not measured here: frame time in Studio (MicroProfiler).

## Battle pass and shop (Phase 15)
- Season 1 "THE FIRST LANTERN" is data in `Cosmetics.Season`: 8 weeks, 50 tiers, 1000 XP each. It is OFF until you put its start (os.time seconds) in `StartsAt`; the end is worked out from `Weeks`.
- The pace is added up in the tests: about 40 matches a week (3.5 hours) with most missions finishes it in 6 to 7 of the 8 weeks.
- PREMIUM is not offered until its product id is set AND the three premium skins are uploaded (`Cosmetics.PremiumOnSale`). The product id you gave earlier is in place.
- Premium bought late pays every reached premium tier inside the purchase itself. A tier skip exists but stays hidden while `Season.TierSkip.Id` is 0.
- The four season skins are dyed copies of the fighters' own frames (`tools/skin_sheets.py`, the `Dye` line in Cosmetics): same silhouette, new colours, not new drawings.
- Season skins use the fighter's normal face in portraits that need the face sheet: they have no face sheet of their own.
- Private servers cannot be sold from inside the game: turn them on in the Creator Hub (Experience > Access).
- Test it in Studio: ADMIN > SEASON > TEST ON, then +10000 XP and PREMIUM ON.

## UI redesign, December 24 (overnight job): where it stands
Order and state (each finished screen is one commit, pictures in `screenshots/`, choices in `DECISIONS.md`):
- [x] Design system and kit - [x] Home - [x] Play
- [x] Character select - [x] battle HUD 1v1 and 2v2 - [x] results - [x] pause - [x] tutorial
- [x] on the new grid, first pass: settings, shop, battle pass, rank, leaderboards, profile, map select, credits, party, report; toasts and the party invite
- [x] matchmaking, versus and round stamps
- [x] loading and title (`duels/first`, ReplicatedFirst: restart `rojo serve` after pulling), map select, tidy pass, toasts, phone pass, blank-button scan
- The report is `MORNING_REPORT.md`: decisions, tests, art list, what to test first. Not seen in Roblox Studio yet.
- Fighters: BRAKKA and AUREL are done, ids set (DUELS.md C191). Fighters still on their old art: LIN (being replaced, see below).
- TESSHIN (15) is in (DUELS.md C197) with his new drawings on (C199).
  His late cuts use `Marks` / `Marked` (Abilities.lua): the second blow only lands on the one the first tied. A fighter's own `Wind` in `UltCine.Fighters` makes the pause before the last blow longer.
- SIZE (C200): TESSHIN, BRAKKA, ODO, AUREL and SEIRYU were cut again 5 to 10% bigger. All 16 new ids are set.
- GRIMHOLD (14): DONE in the code (DUELS.md C207). Waiting for the owner to upload `fighter_14_new_1`, `_2`, `_3` (ids go in `Art.V2[14].New`) and `pictures_14` (id goes in `Art.Pictures[14].Id`), all in `assets/duels/v2/`. Until then: old drawings, new moves.
- ORDER (owner, Dec 24): GRIMHOLD first. After him a NEW female fighter with her own kind of weapon and moves, instead of finishing LIN's art (DECIDED: she takes LIN's place, slot 10; LIN moves to `DuelConfig.Reserve` next to the first one, with her moves, art, prompts and ids kept, and players' LIN progress carried by `Progression.Renamed`). Ideas offered (owner picks): WREN, umbrella dancer and rooftop courier (opens it to bounce shots back, rides a gust, storm under the giant umbrella: my pick); SUMI, calligrapher with a brush as tall as she is; MABEL, clockmaker with a pendulum whose last hit echoes. The owner wanted ideas less like the roster: JUNO, glassblower (glass bubbles that trap, shards that fly back: my pick); HAZEL, beekeeper (a swarm that fights on its own); ODETTE, puppeteer (a puppet as a second body). LIN's prompts are on hold; LIN stays in the game as she is until then.
- SUMI (next, slot 10, CHOSEN by the owner): a puppeteer, she/her, who fights with a second body on strings: ODETTE, a cracked porcelain doll with glowing gold seams and a little clockwork heart you can see ticking in her chest (the owner: "make the doll special, not just wooden").
  Her moves use the second body (swap places with it, it strikes from the other side, strings that turn their own blow on them); keep clear of TESSHIN's RED STRING (tie and pluck). DESIGNED (look CHOSEN by the owner Dec 25: `assets/duels/source/user/sumi/sumi_design.png`), prompt with the owner: TWO prompts, because the big pictures made the AI draw her tall: `docs/prompts/sumi_1_strips.txt` (36 strips) with ONLY `sumi_chibi.png`, and `sumi_2_big5.txt` with `sumi_design.png` and `style_big5.png`. GREEN page. Her moves go in WITH the art, as the owner asked:
  Big 5: ALL FIVE IN (`assets/duels/source/user/sumi/`). The card's cut-off hair was mended (`sumi_name_card_cut.png` is as it came). At import take out the gold thread from the hand to her upper arm in portrait_full and portrait_hurt. Strips 1 to 31 are in (idle ... intro); missing: 32 to 36 (taunt, victory, timeover, odette_awake, odette_hand). getup pose 1 has the doll lying down, thrown pose 6 has her sitting: use thrown pose 6 as getup 1. crouch_block barely crouches (93% of her height): a lower one was asked for; without it use sweep pose 5 as the crouch. To mend at import, no redraw needed: light_2 poses 3 to 5 overlap (cut them apart by hand, paste the whole doll from pose 2 over the covered ones); low poses 1 and 5 stand (use 2 and 4).
  RULE: ODETTE is a toy doll at every size: flat straight body, dress closed to the collar, heart worn like a brooch.
  SUMI fights herself (palms, elbows, long kicks), ODETTE floats behind her. Q THE HAND (a giant porcelain hand appears over the enemy and squashes them flat, with a blast to both sides), E HEART BLAST (the doll fires a blast from her clockwork heart; not a head-height beam like VOLT's),
  ultimate ODETTE AWAKENS, up close (the doll grows to SUMI's size, both strike at the same moment, one from each side, then she is small again).
  `odette_awake` (in time with ult_loop) and `odette_hand` are drawn by the game as a second body: needs a cue that draws a sheet frame at a place in the world. The blast is drawn in code (PixelFx). ALONE in the prompt = without the doll. Hits by pose: ability_1 6 (odette_hand 4 lands then), ability_2 5, ult_loop and odette_awake 1, 3, 7.
- LIN (10): ONE prompt for all 38 pictures (`docs/prompts/lin_all_38.txt`, with `lin_small.png` and `style_lin.png`; the image AI refused `style_big5.png` with her), on a MAGENTA page (she wears green: the import and picture tools must learn to key it).
  Her new kit goes in WITH the art. Q PAPER CRANE (a `Shot` that flies out and comes back, may hit both ways, eats one enemy projectile; the server needs a returning shot), E BELL CORD (a short `Shot` that `Marks`,
  then she flies in to them and a palm lands), ultimate RINGING BELLS (slaps a paper charm on them, a giant bronze bell drops over them (drawn by the game, PixelFx), she strikes it, the last double palm bursts it).
  Hits by pose: ability_1 4 and 7 (the catch), ability_2 3 and 7, ult_loop 1, 3, 5, 8. LOTUS PALM, her counter, and CHARM TOSS go: the counter tests then need a made-up fighter.
  Strips 1 to 15 are in `assets/duels/source/user/lin/` (ability_1 and _2 from the first set she was drawn in, ult_* from the second). `"_green": "pink"` in her `import.json`
  keys the magenta page. Still to do when all 33 are there: the gold rings and slashes come out coral at the edge, turn them gold; light_1 pose 4 leans back with both feet off, use pose 2; light_2 pose 4 has a loose charm; low poses 1 and 5 stand up and the palm is too high (not drawn again: use sweep pose 1, low 2, 3, 4, sweep pose 1).
  The strips still missing and the big 5 are one prompt: `docs/prompts/lin_remaining_28.txt` (with `lin_small.png`, `style_lin.png`, `lin_done.png`); its numbers 1 to 23 are strips 11 to 33 of the first prompt.
  The image AI refused it, so there is a plainer pair: `lin_strips_23.txt` and `lin_big5.txt`, each with only `lin_done.png`, without her name (same numbers for the strips; big 5 are 1 to 5).
  That gave 11 to 15, then it refused again: the other 18 strips are in four short prompts, `lin_strips_1_of_4.txt` to `_4_of_4`, each in a NEW chat with `lin_done.png`.
  Files to come: `fighter_10_new_1` to `_3`, `pictures_10`.
- The twelve designs are pictures in `docs/ui/` (principles: `docs/ui/README.md`; drawn by `tools/ui_design.py`). Built.
- The same twelve screens as editable layers in Figma: https://www.figma.com/design/ebFb9C1Qu5SoWYpQP6hmyG

## Feedback (C201)
- Players write on the FEEDBACK window (`duels/client/FeedbackScreen.lua`); `duels/server/Feedback.lua` filters and saves it. Read it with ADMIN (F8) > FEEDBACK > LOAD, in the live game or in Studio with API access on.
- DataStores `DuelFeedback_v1` and `DuelFeedbackIndex_v1` (the order). User id and name are kept with a message: if Roblox sends an erase request for a user, delete that user's messages.
- Ratings and comments from Roblox's own window are not readable by the game: Creator Dashboard > Audience > Feedback.
- Times and limits: `DuelConfig.RatePromptAfter`, `DuelConfig.Feedback`.

## Analytics
- `docs/TRACKING_PLAN.md` is the whole plan (funnels, events, words, tests, the owner's guide). Data: `duels/shared/AnalyticsConfig.lua`. Chain: the game -> `server/Track.lua` (what it means) -> `server/Analytics.lua` (checks, limits, sends). Screens tell only through `client/UiTrack.lua` (Net "Ui").
- A new button, screen, mode or event: add its name to `AnalyticsConfig`; a test fails when a button or screen is missing. Never more than 10 funnels, 3 fields.
- `Debug = true` prints every event in Studio (nothing is sent from there). Leave it `false` in Git.
- `server/Insights.lua`: today's totals for F8 > STATS (MemoryStore `DuelStats1`, DataStore `DuelStats_v1`).

## Balance
- `python3 tools/duel_balance.py <luau>` plays CPU against CPU and writes `docs/BALANCE.md` (about a minute). `DuelConfig.Trim` is each fighter's damage multiplier from it; ability numbers are in `Abilities.lua`.
- It shows how the CPU does with each fighter, not how good players do. Real win rates: the MatchSeconds event above.

## Skins are held back until after the public release
- `Cosmetics.SkinsOut` (`duels/shared/Cosmetics.lua`) lists the skins that are out. It is EMPTY: no SKINS strip on CHARACTERS (PC and phone), no SKINS tab, nothing in the LOCKER, the server neither sells nor wears one. Anything a player already owns stays in their save.
- To release a batch: make the art again from the fighters' CURRENT drawings (`tools/skin_sheets.py`; the 17 uploaded palette sheets come from the FIRST drawings), upload, put the new ids in each skin's `Sheets`, add the skin Ids to `SkinsOut`.
- Season 1 has skins on its tracks (free tier 40, premium 1, 25, 50). The season is off; release those four, or swap those tiers, before you date it. PREMIUM is not sold while they are held back.

## Signature skins (Phase 18, Part 27)
- 17 designs in `duels/shared/SkinDesigns.lua`, none drawn: never shown or sold until their sheet has an id. Prompts `docs/skins/`, packing `tools/skin_art.py`.
- A skin may colour its sparks and trail (`Fx`); one the player wears wins. The Legendary extras (own projectiles, intro, ultimate art, sounds) are only described in `Extra`: they need art first.
- ODO's is called WARDEN OF AUTUMN, since his palette skin already had the brief's name. LANTERN CHAMPION (rank reward) is not in the data yet.

## Trailer (Phase 20)
- `docs/trailer/README.md`: clips to film, F6 = clean picture (`client/RecordMode.lua`), `tools/trailer.py` cuts and zips. No footage exists yet.
- Roblox page video (30 s at most, reviewed by people), ten thumbnails: `docs/trailer/README.md`. The 26 `PIXELCLASH_*` Shorts: `docs/trailer/SHORTS.md` (`SET=4 bash tools/shorts/make.sh`).
- `tools/cinematic_trailer.py`: the silent release trailer (JANUARY 1), animated from the game art, not gameplay; how to run it is in `docs/trailer/README.md`.

## YOU MUST UPLOAD / CREATE (running list)
- UPLOADED, ids set: **MARLO's whole new look**: `assets/duels/v2/fighter_07_new_1.png` to `_new_3.png` -> `DuelConfig.Art.V2[7].New = { id1, id2, id3 }` (in order). Until then his older look shows (his new Q plays over the old throwing pose). And `assets/duels/v2/pictures_07.png` (his 5 big pictures) -> `DuelConfig.Art.Pictures[7].Id`
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): MARLO's new moves: Q FIRESTARTER (ultimate + heavy frames), E CURB SLIDE (dash attack + uppercut frames); and rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect, idle (`tools/idle_life.py`). `low` and `crouch_block` were drawn standing and are lowered. The drawn lantern throw and shoulder charge are kept in `source/user/marlo` but not used
- UPLOADED, ids set: **ODO's whole new look**: `assets/duels/v2/fighter_04_new_1.png` to `_new_3.png` -> `DuelConfig.Art.V2[4].New = { id1, id2, id3 }` (in order), and `assets/duels/v2/pictures_04.png` (his 5 big pictures) -> `DuelConfig.Art.Pictures[4].Id`. Until then his older look shows (his new moves already work)
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): ODO rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect, idle (`tools/idle_life.py`). `low` and `crouch_block` are lowered; strips 22 on came in paler colours and were matched (`tools/odo_match.py`; the originals are in `source/user/odo/as_sent`); walk 1, 6 and run 3, 7 are left out (the staff changed hands). The vine and the tree are drawn by the game (`client/PixelFx.lua`: VineHook, Trunk, Crown)
- UPLOADED, ids set: **PIP's whole new look**: `assets/duels/v2/fighter_13_new_1.png` to `_new_3.png` -> `DuelConfig.Art.V2[13].New = { id1, id2, id3 }` (in order), and `assets/duels/v2/pictures_13.png` (his 5 big pictures) -> `DuelConfig.Art.Pictures[13].Id`. Until then his older look shows
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): PIP rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect (from his throw strip), idle (`tools/idle_life.py`). `low` and `crouch_block` were drawn nearly standing and are lowered (`"crouch"`); six moves end in the guard of `light_2` (they were drawn without the lantern); his eyes in two big pictures were green and are brown (the originals are in `source/user/pip/as_sent`). In `bust_ult` he wears a knitted cap, not the soft hat of the others: worth one redo some day
- UPLOADED, ids set: **VESPER's whole new look**: `assets/duels/v2/fighter_17_new_1.png` to `_new_4.png` -> `DuelConfig.Art.V2[17].New = { id1, id2, id3, id4 }` (in order), and `assets/duels/v2/pictures_17.png` (his 5 big pictures) -> `DuelConfig.Art.Pictures[17].Id`. Until then his older look shows
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): VESPER rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect (from his throw strip), idle (`tools/idle_life.py`). `low` and `crouch_block` were drawn nearly standing and are lowered
- UPLOADED, ids set: **SEIRYU's whole new look**: `assets/duels/v2/fighter_06_new_1.png` to `_new_4.png` -> `DuelConfig.Art.V2[6].New = { id1, id2, id3, id4 }` (in order), and `assets/duels/v2/pictures_06.png` (the 5 big pictures) -> `DuelConfig.Art.Pictures[6].Id`
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): SEIRYU rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect (from the throw strip), idle (`tools/idle_life.py`). `crouch_block` was drawn nearly standing and is lowered
- UPLOADED, ids set: **GANTO's whole new look**: `assets/duels/v2/fighter_03_new_1.png`, `_new_2.png`, `_new_3.png` -> `DuelConfig.Art.V2[3].New = { id1, id2, id3 }` (in order), and `assets/duels/v2/pictures_03.png` (his 5 big pictures) -> `DuelConfig.Art.Pictures[3].Id`.
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): GANTO rise, fall, land, apex, jump_start, crouch_down, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, run_stop, grab_start, grab_connect (from his throw strip), idle (`tools/idle_life.py`). His `low` 1 and 5 were drawn standing and are lowered; the far arm in three run poses was removed
- UPLOADED, ids set: **RIME's whole new look**: `assets/duels/v2/fighter_09_new_1.png` to `_new_4.png` -> `DuelConfig.Art.V2[9].New = { id1, id2, id3, id4 }` (in order; the older idle image 94992450005260 is no longer used)
- UPLOADED, ids set: **TINK's whole new look**: `assets/duels/v2/fighter_11_new_1.png` to `_new_4.png` -> `DuelConfig.Art.V2[11].New = { id1, id2, id3, id4 }` (in order)
- PUT TOGETHER FROM DRAWN POSES (no strip of their own): RIME rise, jump_start, crouch_idle, walkback, dash_back, block_hit, hurt_high, hurt_heavy, knockdown, defeat, downed, idle (`tools/idle_life.py`); TINK the same plus fall, land, apex, crouch_down, run_stop, grab_start and grab_connect (cut from his throw strip). TINK's `low` was drawn standing and is lowered 8 px
- SOUND: TINK's rockets borrow `Shot` (`Rocket` = 0)
- UPLOADED, id set: `assets/duels/v2/pictures_11.png` (TINK's 5 big pictures -> `DuelConfig.Art.Pictures[11].Id`)
- UPLOADED, id set: `assets/duels/v2/pictures_09.png` (RIME's 5 big pictures -> `DuelConfig.Art.Pictures[9].Id`)
- UPLOADED, ids set: `assets/duels/v2/pictures_08.png` (NYX's 5 big pictures -> `DuelConfig.Art.Pictures[8].Id`) and `fighter_08_new_5.png` (NYX's drawn intro and taunt, on a sheet of their own; timeover may join them; replaced drawings wait in `assets/fighters/nyx/held/` so that sheets 1 to 4 stay as uploaded). Sheets 1 to 4 are UPLOADED, ids set (his idle plays only frames 4 to 10 of its 24, there and back, so that he does not rock: `"play"` in `assets/fighters/nyx/anims.json`). **NYX's new art**, `assets/duels/v2/fighter_08_new_1.png` to `_4.png` -> `DuelConfig.Art.V2[8].New` (all 31 animations). 28 strips are drawn; intro, taunt and timeover are STAND-INS put together from frames of those (`"_made"` in `assets/duels/source/user/nyx/import.json`): a drawn strip put in the source folder takes over. The older poses are in it again in full colour (`tools/classic_v2.py --again 08_nyx`) with a new idle on the last sheet.
- UPLOADED, ids set. **VOLT's own art, complete** (31 strips; `heavy` came with the wrong head, put right by `tools/strip_head.py`): `assets/duels/v2/fighter_02_new_1.png`, `_2`, `_3` and his new idle `_4` (`tools/idle_life.py`, made from the guard at the end of his taunt) -> `DuelConfig.Art.V2[2].New = { id, id, id, id }`.
- UPLOADED, id set. **VOLT's big pictures**: `assets/duels/v2/pictures_02.png` -> `DuelConfig.Art.Pictures[2].Id`.
- UPLOADED, id set. **KODI's new idle**: `assets/duels/v2/fighter_01_new_4.png` -> the fourth number of `DuelConfig.Art.V2[1].New`. Made by `tools/idle_life.py` (parts of one drawing, each on its own beat; not hand-drawn frames). It is on a sheet of its own (`LATER` in `tools/duel_fighters_v2.py`) so the three uploaded ones stay as they are.
- UPLOADED, ids set. **KODI's own art, complete** (31 strips): `assets/duels/v2/fighter_01_new_1.png`, `_2`, `_3` -> `DuelConfig.Art.V2[1].New = { id, id, id }`.
- UPLOADED, ids set. **KODI's big pictures** (eyes, bust, both portraits, name card): `assets/duels/v2/pictures_01.png` -> `DuelConfig.Art.Pictures[1].Id`.
- UPLOADED, ids set. **KAGE's new moves** (run, heavy, grab x4, turn, apex, crouch_down, crouch_block, hurt_low, getup, grabbed, thrown, launcher, low, sweep, air_light, air_heavy, dash_attack, ability_1, ability_2, the ultimate, run_stop, hurt_air, knockback, intro, taunt, timeover): `assets/duels/v2/fighter_16_new_1.png`, `fighter_16_new_2.png` and `fighter_16_new_3.png` -> `DuelConfig.Art.V2[16].New = { id1, id2, id3 }`. Each sheet works as soon as its id is set; the others' moves keep their stand-ins. A sheet only changes if one of its strips is redrawn; `fighter_16_1.png` never changes. Strips that arrive at any size: put them in `assets/duels/source/user/<name>/`, run `tools/strip_import.py <name>`, then `tools/duel_fighters_v2.py`. KAGE's skins keep the stand-ins until they get their own copy of this sheet.
- UPLOADED, ids set. **KAGE's big pictures** (eyes, bust, both portraits, name card): `assets/duels/v2/pictures_16.png` -> `DuelConfig.Art.Pictures[16].Id`. Until then the scenes use the small faces. All five are drawn. A skin never shows them.
- BEATEN = LYING DOWN: SpriteSet makes a `downed` animation for every fighter from their knockdown and the last two frames of `defeat` (exceptions: `DuelConfig.Art.Downed`). New drawings use it by themselves: a new `defeat` strip must END LYING FLAT. A strip named `downed` replaces it.
- MOBILE UI: a small screen (`Kit.Compact()`: under 560 px high, or a narrow touch screen) has pages of its own: `MobileHome`, `MobilePlay`, `MobileSelect`, and the queue's strip `MobileQueue` (all on `Mobile.lua`: units, `P:Put/Text/Button`). They only draw and press; what a press does stays in MainMenu / PlayScreen / CharacterSelect. The fight's bars are `Phone.Specs.Hud` (`hudSide`, `Phone.BarY`), the floor's height is `Camera.PhoneFloorAt`. The other pages are still laid out for a phone by `Phone.lua`. Tablets and computers show the regular UI only.
- VERSUS SCREEN: a scene with `Fit = true` (Scenes.lua) keeps its pieces in the middle 16:9 of any screen; tracks with `Full = true` still reach the edges. A fighter without a name-card picture shows their portrait there.
- PHONES AND TABLETS: `Phone.Most` (how far a tablet may grow a page), `Phone.Words` (largest wrapped or button text), `TouchConfig.Buttons` (fight buttons). Look at every page with `python3 tests/shots.py 92_` (640x360), `93_` (844x390), `94_` (932x430), `95_` (tablet).
- NOTCH AND ROBLOX'S BUTTONS: `Kit.Whole(gui)` gives a gui the whole phone (kept up to date by `Kit.Insets`); `Phone.Wide` is how far a page may stretch sideways; `Phone.Head` keeps the header row clear of Roblox's buttons. The test world has both: `E.__INSETS(left, top, right, bottom, bar)`, used by the `93_` shots and the "notch" checks.
- Every sound and its key: `docs/AUDIO_LIST.md`. Every file is made; the ones marked **needs an id** only have to be uploaded.
- `assets/ui/rank_emblems.png` -> `RankConfig.EmblemSheet` (optional: drawn by the game until then).
- `assets/ui/shop_art.png` -> `DuelConfig.Shop.ArtSheet` (optional: one image instead of small rectangles; the game draws
  the same pixels until then). `assets/ui/products/<Key>.png` (512 x 512) are icons for the products on the Creator Hub.
- Ranked seasons: `RankConfig.SeasonStart` (0 = the season never resets).
- Fighter art: `docs/SPRITE_LIST.md`, one ready prompt per strip in `docs/sprites/`.
- 22 ability sounds, `assets/duels/audio/sfx/`: claw roar zap beam palm seed cleave seal lantern punch blink ice bell piston charge spring wing ink quake blade shadow knife (.ogg) -> `DuelConfig.Sfx` keys of the same names. Until then an uploaded sound stands in (`DuelConfig.SfxStandIn`).
- 3 effect sounds, same folder: counter_hit -> `CounterHit`, land_heavy -> `LandHeavy`, combo -> `Combo`.
- 4 season skins, `assets/duels/v2/skins/SkinS1Kage_1.png`, `SkinS1Tesshin_1.png`, `SkinS1Aurel_1.png`, `SkinS1Pip_1.png`: each id into that skin's `Sheets = { 0 }` in `duels/shared/Cosmetics.lua`.
- Season start: `Cosmetics.Season.StartsAt`. Optional tier skip: a developer product, its id into `Cosmetics.Season.TierSkip.Id`.

## YouTube Shorts (Dec 23)

Five tall Shorts for Dec 27 to 31, made by `tools/shorts/` from the game's own code against the CPU (see
`docs/trailer/README.md`). Found while filming: VOLT's and KAGE's
rush ultimates ran past a foe within about 3 studs and missed. Fixed Dec 23 with `Stop = 1.7` on both
(DuelConfig.Ultimates; `Moves.Rush` / `Moves.Ahead`), and up close they turn to the foe. AUREL and TESSHIN
had the same flaw and got the same `Stop`.

## TikToks for Dec 26 to 30 (Dec 24)

`tools/shorts/shorts2.py`, see `docs/trailer/README.md`. Found while filming: MARLO's CURB SLIDE slid past the foe, so the uppercut missed; abilities now take `Stop` too (`Abilities.lua`).

## SEIRYU's art (Dec 23)

All 33 strips and 5 pictures are packed (`tools/strip_import.py`, settings in `assets/duels/source/user/seiryu/import.json`).
Silver hair on a white page needs its own handling: `_page`, `_slivers` (strips) and `silver` (pictures). Changed by hand:
`walk` 4 has the top of pose 1 (scroll in the wrong hand), `thrown` 3 and 5 got the scroll of pose 4, the three small seals of
`ult_start` 5 were redrawn with eight points, wide slashes were squeezed into the frame.

