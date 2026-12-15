# Build Plan: one section at a time

The concept doc has 17 sections. We perfect them in batches of three: build, test in Studio, tick off, then move on.
Each session: pick the next unticked items, build them, run the tests, playtest in Studio, then commit.

| Session | Sections | Focus |
|---|---|---|
| **1 (today)** | 1 Identity · 2 Character creation · 3 Stats & progression | Look and feel, your fighter, how you grow |
| 2 | 4 Combat · 5 Abilities · 6 Worlds | Fighting feel, technique collection, world content |
| 3 | 7 Quests & enemies · 8 Raids · 9 PvP | PvE variety, raid mechanics, 1v1/2v2 queues |
| 4 | 10 Equipment · 11 Social · 12 Art & animation | Gear and crafting, parties and Dojos, hand-drawn art layers |
| 5 | 13 Gameplay loop · 14 Dev workflow · 15–17 Release | Long-term goals, performance, closed test, launch |

---

## Session 1: Sections 1–3

### Section 1: Overall identity (how the game looks and feels)
- [ ] **Final name + logo**: pick the title and show it on a title screen with a "Press any key" start.
- [ ] **Pixel-style worlds**: replace plain blocks with chunky pixel textures and stepped edges. Ground tiles, layered parallax backgrounds and distant sprites (birds, clouds).
- [ ] **One UI theme**: a shared colour palette, pixel font, 9-slice pixel panel borders and button press feedback across the HUD, creator and menus.
- [ ] **Camera feel**: hit-stop (a few frames' freeze on big hits), zoom-in on ultimates, smoother look-ahead, and a check that it never shows the world's edge.
- [ ] **Sound hooks**: a central `Sounds` table (hit, block, parry, dash, level up, UI click, per-world music). Uses placeholder IDs until real audio is chosen.
- [ ] **Performance check**: 20+ sprites on screen holds 60 FPS on PC and stays smooth on mobile in Studio's device emulator.

### Section 2: Character creation
- [ ] **Races look different**: Oni horns, Beastkin ears and tail, Construct visor and panel lines, Wraith glow and wisp, Celestial halo, Primordial markings, Vanari tail.
- [ ] **More hairstyles** (7 → 12) and **eye shapes** (round, sharp, sleepy, determined).
- [ ] **Body presentation** option (masculine / feminine / neutral silhouette) on top of build.
- [ ] **Accessories**: headband, scarf, gloves, shoulder pads (cosmetic layer).
- [ ] **Randomise button** and **colour pickers** shown as swatches, not "#3".
- [ ] **Race reveal**: a dramatic roll animation with rarity colour, flash and sound. Epic and above get a special effect.
- [ ] **Name rules**: show why a name was rejected and filter it before confirming.
- [ ] **Change appearance later**: a Stylist NPC in the hub (race stays a spin).
- [ ] **Starter story**: a 3-panel intro after creation ("the multiverse is fracturing…") that leads into the first quest.

### Section 3: Stats and progression
- [ ] **Training activities** that raise stats directly (concept: "improve weaker stats through training"):
      punching bag (STR, timing minigame), sprint track (SPD), meditation (ENG, hold Q), endurance (DEF, survive waves).
      Each has diminishing daily returns.
- [ ] **Stat preview**: hover "+1 STR" to see the before → after numbers (damage, HP, speed).
- [ ] **Respec**: a free respec until level 10, then one that costs Gold.
- [ ] **Hidden Potential awakenings** at POT 25 / 50 / 100, each unlocking a race passive upgrade.
- [ ] **Training ranks** (White → Black belt) shown on the nameplate, earned from total training.
- [ ] **Level-up moment**: a better banner and sound, a "what's new" popup (new technique or form), and a stat point reminder badge.
- [ ] **Balance pass**: an XP curve so level 12 (Mistwood) takes about 2 hours and level 22 (raid) about 6 hours, checked with a script.
- [ ] **Power Level** explained in the menu, plus a leaderboard board in the hub.

---

## Session 2 preview: Sections 4–6
- Combat: hit-stop, input buffering, cancels (dash-cancel), wall bounce, air dash, grabs/throws, beam clash
- Abilities: 15 → 30 techniques, upgrade paths at mastery 5 and 10, Technique Fusion, ability scroll drops
- Worlds: hidden areas, secret bosses, Corsair Isles, materials, world-specific events

## Done log
| Date | Section | What changed |
|---|---|---|
| 2026-12-15 | All | First playable slice (see README) |
