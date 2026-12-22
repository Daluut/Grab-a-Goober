# UI REDESIGN: the designs (Phase 14)

**Not built yet.** The brief says the owner looks at the designs first. These pictures are that look; the game still has its
earlier screens (plus the new shop, battle pass and mobile layouts from Phases 10 and 15).

The same screens as editable layers: https://www.figma.com/design/ebFb9C1Qu5SoWYpQP6hmyG

Drawn by `python3 tools/ui_design.py` (1920 x 1080 each). Names, prices and numbers on them are examples.

| File | Screen |
|---|---|
| 01_home | Home: PLAY, the five modes, party, rank, battle pass, coins, missions |
| 02_modes | Mode select |
| 03_select | Character select: lit platform, stat bars, move cards, skins |
| 04_hud, 05_hud2v2 | Fight HUD, for two and for four |
| 06_results | Results: rewards, RP, REMATCH, CHANGE FIGHTER, HOME, REPORT |
| 07_ladder | Rank ladder and rewards |
| 08_leaderboard | Leaderboards |
| 09_battlepass | Battle pass |
| 10_shop | Shop |
| 11_mobile | Mobile fight HUD |
| 12_kit | The pixel kit: buttons, panels, seals, keycaps, bars, icons, emblems, colours |

## Identity
An arcade cabinet at a night shrine: lacquered wood, washi paper, slanted shapes with a 2 unit dark outline, stamped red
seals, gold and cream. A fighter's own panels carry their accent colour.

## Principles
General habits of good 2D fighters and pixel games, written from knowledge of the genre. Nothing was copied or traced.
1. **One loud thing per screen.** PLAY, LOCK IN, FIND A MATCH, REMATCH: gold or red, and the biggest shape. All else is quieter.
2. **Health is read at the edge of the eye.** Bars start at the outside and drain to the middle; the hit just taken stays
   pale for a moment. The timer sits between them, rounds won right under.
3. **Whose is it?** Your side is told by place and by the word YOU, never by colour alone.
4. **The bottom belongs to moves.** Ability icons with their cooldown and key sit over the ultimate meter; the middle stays clear.
5. **Ranks change shape, not only colour.** Paper, plank, shield, gem, lantern: known at 32 px and without colour.
6. **A battle pass is a road.** Tiers in a line, where you are is lit, the next big prize is on the stand already.
7. **Show the thing itself.** Skins, plates and poses are shown on the fighter.
8. **Prices and rules in plain words, before the button.**
9. **Pixel type for labels, a plain face for sentences.** Press Start 2P in multiples of 8; Montserrat Bold to read.
10. **Movement never waits.** 0.25 s stepped wipes, staggered entrances, no press blocked over 0.3 s, all off with Reduce Motion.

## Grid and parts
960 x 540 units, 8 unit grid, one art pixel = 2 units. No rounded corners, soft shadows, purple washes or grey small print.
