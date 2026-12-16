# Build Plan: Rift Ascension, phase by phase

The game is built in phases. Each phase is built, tested (`tests/`), playtested in Studio, ticked off here, then committed.
Anything a phase cannot finish is shown in the game as **unfinished, with the phase it arrives in**: no fake systems.

| Phase | Focus | Status |
|---|---|---|
| **1** | Visual foundation: premium pixel UI, nav bar, every screen, creator, races, tutorial | **Done** |
| 2 | Character polish: more creator options, race-roll drama, stat tuning | Partly done in the old sections 1–3 |
| 3 | Combat and controls: input buffer, dash-cancel, air dash, throws, beam clash, mobile joystick | Planned |
| **4** | Abilities and transformations: 30 abilities across the 6 categories, mastery upgrades, ability drops | **Done** |
| **5** | Multiplayer and social: cross-server friends (invite / join), party finder polish | **Done** |
| 6 | Raids and PvP: Hard / Extreme raids, 4-player matchmaking, Ranked 1v1, 2v2 | Next |
| 7 | Gear and crafting: materials, crafting, gear upgrades | Planned |
| 8 | Worlds: the 4 "coming soon" worlds, hidden areas, events | Planned |
| 9 | Story mode | Planned |

---

## Phase 1: Visual foundation (done)
- [x] **Pixel UI kit** (`src/client/UI/Kit.lua`): gold-framed panels with rivets, block buttons with a pressing lip (hover / press / selected / disabled / click sound), tiles with badges, bars, tabs, tooltips, toasts, popups, particles, and auto UI scale.
- [x] **Theme**: dark navy / indigo base, purple / electric blue / cyan accents, gold for premium, red for danger (`UI/Theme.lua`). 12×12 pixel icons (`UI/Icons.lua`).
- [x] **Main menu**: animated gradient logo, drifting rift particles, an animated fighter showcase, and Play / Controls.
- [x] **Nav bar**: HOME | CHARACTER | INVENTORY | ABILITIES | RACES | MULTIPLAYER | RAIDS | PVP | STORY | SETTINGS. The selected tab gets an accent underline, a bobbing icon and a highlight. Badges show stat points, rolls and the daily reward.
- [x] **Home**: the fighter on a pedestal (idle, blink, stance shift, aura), name / level / race / rating / form / gold / gems / XP. Activities (Enter World, Multiplayer, Raid Bosses, PvP Arena, Training), a featured panel, 7-day daily rewards and an updates feed.
- [x] **Character creator**: preview in the centre, 11 categories on the left, options with live mini-previews on the right. Randomise / Reset / Confirm, and a live name check.
- [x] **Six races** (Human, Astral, Demonborn, Spiritborn, Celestial, Ancient Bloodline) with rarities, passives, rank paths and transformations. The **Bloodline Rift** roll has a decelerating light, a rarity flash and a reveal card. Rolls are earned in play, never sold.
- [x] **Character**: form tabs, STR / SPD / DEF / ENG / POT rows with +1 / +5 and breakdown tooltips, respec, combat numbers and gear slots.
- [x] **Inventory**: category tabs, rarity-bordered grid, detail panel with comparison, equip / unequip / use. Gear stats count on the server.
- [x] **Abilities**: 4 slots + ultimate, category tabs, detail panel, equip / remove.
- [x] **Multiplayer**: create (private / public), quick join, party browser, invite players on this server, member cards with lead / kick, travel together, leave.
- [x] **Raids** (Normal playable), **PvP** (Casual 1v1 playable; divisions, leaderboard, match history), **Story** (teaser), **Settings** (music / SFX, screen shake, damage numbers, control hints, UI scale, replay tutorial, controls list).
- [x] **Tutorial**: a menu tour ("TIP 1 / 6", spotlight, arrow, Skip tips) and a Battle Basics checklist in the world. Finishing it gives a reward popup ("You're ready!": +150 gold, +10 gems, +1 roll).
- [x] **World HUD** restyled: fighter card, wallet, menu button with badge, quick rail, ability bar with category icons, boss bar.
- [x] Code split into modules: `Main` + `Core/`, `UI/`, `UI/Screens/`, `World/` on the client, `Systems/` on the server.

Shown as unfinished in the game: crafting (Phase 7); story (Phase 9); mobile joystick (Phase 3).

## Phase 4: Abilities (done)
- [x] **31 abilities** (14 new): at least 3 in each category: Physical, Energy, Elemental, Defensive, Movement, Ultimate.
- [x] **A race technique for every race**: Human Indomitable Spirit, Astral Starfall Barrage, Demonborn Void Orb, Spiritborn Spirit Ward, Celestial Blink Strike, Ancient Bloodline Ancestral Wrath (ultimate). Shadow Step stays with Demonborn / Spiritborn.
- [x] **More level unlocks**: Cyclone Kick 6, Iron Breaker 10, Chain Spark 14, Mirror Guard 16, Heavenly Judgement 28.
- [x] **Mastery milestones**: mastery 5 = *Refined* (cooldown -15%). Mastery 10 = *Mastered*, a perk by kind (bigger projectiles, +3 volley shots, longer beams, bigger novas, piercing rushes and more). The server applies them (`Config.AbilityAt`) and announces each milestone. The Abilities screen shows both, highlighted once earned.
- [x] **Ability scrolls**: enemies drop scrolls (Inferno Wave, Glacier Bloom, Gale Dash) plus potions and materials (`Content.EnemyDrops`). "Learn ability" in the bag teaches the ability for good. A known scroll is never wasted.

## Phase 5: Multiplayer and social (done)
- [x] **Invite friend** opens the Roblox game-invite prompt (needs a published game; Studio says so).
- [x] **Friends online**: lists Roblox friends playing Rift Ascension. Friends on this server get *Invite* (to your party); friends on another server get *Join*. The server checks the friendship and finds their server, then teleports you there (`Systems/Social.lua`). Rate-limited, and both players are told on arrival.
- [x] **Party frames** in the world HUD: each member's name, level and HP, or the world they are in. They update when someone travels.

## Phase 6: Raids and PvP (done)
- [x] **Raid difficulties**: Normal, Hard (clear Normal first), Extreme (clear Hard first). The boss gets more HP and attack (`HPMult`, `AtkMult`), and each clear pays Gems plus rare drops (Rift Pendant, Ember Gauntlets, Rift Crown). Clears are saved.
- [x] **Raid entry and matchmaking** (`Systems/Raids.lua`): *Enter* brings your whole party if you lead one. *Find a group* queues you per difficulty and starts at 4 players, or at 2+ after 30 s.
- [x] **Ranked 1v1, Casual 2v2, Ranked 2v2** (`Systems/Arena.lua`): solo queues. A match gets a 3 s countdown, then only the two teams can hit each other. A team is out when everyone on it is K.O.'d. Ranked moves rating; casual pays gold and XP only. Leaving the game counts as a loss, and a match draws after 3 minutes.
- [x] **Free-for-all Colosseum** is the Casual 1v1 mode: gold and XP, no rating.
- [x] **8-bit cutscenes** (`UI/Cutscene.lua`): block-wipe title card on world travel, a VS card with a 3-2-1 count, a WARNING boss intro, and VICTORY / DEFEAT cards.

## Shop (done)
- [x] **Shop screen** (`Screens/Shop.lua`): a gold board with a SHOP ribbon, tabs (Featured, Gear, Items, Special) and item cards framed in their rarity colour, with HOT / VALUE tags and gold or gem price buttons. Open it from the wallet in the nav bar or from *Shop* on Home.
- [x] **Daily Deal**: one offer at half price, once per player per day. It rotates daily.
- [x] **Server checks** (`Systems/Shop.lua`): the offer, the price, the wallet and the deal limit. Everything costs Gold or Gems earned in play.

## Audio and feel (done)
- [x] **8-bit audio** (`tools/chiptune.py` -> `assets/audio`): 7 music loops (title, each world, raid, shop) and 34 sound effects. Every ability has a cast sound that fits it (`Config.AbilitySound`): fire crackle, ice chimes, thunder crack, shadow drone, beam hum, rush, teleport blips. Upload the files and paste the ids into `Config.Sounds`.
- [x] **Input buffer**: Z/X pressed up to 0.2 s early is held and fired the moment the attack is ready, so mashed combos never drop inputs. The server allows a 40 ms leeway for network jitter.

## Done log
| Date | Phase | What changed |
|---|---|---|
| 2026-12-15 | Old sections 1–3 | First playable slice, identity, creator, stats and training |
| 2026-12-15 | 1 | Reshape: pixel UI, nav, 12 screens, 6 races, inventory / gear, daily rewards, parties, settings, tutorial |
| 2026-12-16 | 5 | Friend invites, follow a friend to their server, party frames in the HUD |
| 2026-12-16 | 4 | 31 abilities, race techniques for all 6 races, mastery milestones, ability scrolls and enemy item drops |
| 2026-12-16 | 6 | Raid difficulties and matchmaking, ranked/casual arena queues, 8-bit transition cutscenes |
| 2026-12-16 | Shop | Reference-style shop with tabs, rarity cards and a daily deal |
| 2026-12-16 | Audio / feel | 8-bit music and SFX, per-ability sounds, combo input buffer |
| 2026-12-16 | Art | Hi-res layered character art (5 atlases, tinted layers), screen-fit UI scaling for phone/tablet/PC |
| 2026-12-16 | Art | Fighter 01: rigged pixel fighter, 20 animations with eased in-betweens on one sheet, player renderer |
| 2026-12-16 | Art | All 13 enemies redrawn as animated pixel fighters on the shared rig; new face design (taller eyes, angled brows) |
| 2026-12-16 | Art | Player customisation on the Fighter 01 rig (2 bodies, 6 hairstyles, tinted colours), 5 NPCs in the same style, feet on the ground, HUD below the Roblox buttons, wood and parchment UI theme |
| 2026-12-16 | Art | Painted parallax backdrops (sunset castle, night castle, great wall) with far / mid / near / ground bands |
