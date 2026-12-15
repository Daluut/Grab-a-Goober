# Anime Multiverse RPG: Design Document (v2)

This builds on the original concept (sections 1–17). It keeps the vision as it is and makes the parts that were still open more specific. The **Upgrades** below are changes made on top of the original idea, and most of them are already in the code.

Working title: **Anime Multiverse RPG**. Stronger store titles to test: *Multiverse Ascension*, *Limit Breakers*, *Pixel Ascension: Anime Multiverse*. A short, ownable name ranks better on Roblox than a generic genre label.

---

## 1. Pillars (what every feature is judged against)

1. **Skill beats grind, and grind still matters.** Stats raise your ceiling, but timing, combos and parries decide fights.
2. **Your fighter is yours.** Appearance, race, build, techniques and forms all differ from player to player.
3. **Always one more goal.** Every session should move at least one progress bar.
4. **Content is data.** Worlds, enemies, techniques and quests are table entries, so a solo developer can ship updates fast.
5. **Original IP only.** The feel is anime. The names, characters and designs are new.

---

## 2. Upgrades to the original idea

| # | Upgrade | Why it makes the game better | Status |
|---|---|---|---|
| 1 | **Style Rank (D → SSS)** on combos. Longer combos give up to +80% XP and gold from kills | Turns "reward skill" into an actual payout. Grinding *well* is faster than grinding a lot | ✅ built |
| 2 | **Parry window (0.2s)** on block, plus **guard-break heavies** | Blocking becomes a skill, not a button you hold. It also counters turtling in PvP | ✅ |
| 3 | **Telegraphed enemy attacks**: enemies glow red before swinging, and big moves draw warning zones | Damage you take is always your mistake. This is what makes action combat feel fair | ✅ |
| 4 | **Boss poise/stagger meter** instead of hit-stun | Bosses can't be stun-locked. Hitting hard breaks their poise and gives a punish window | ✅ |
| 5 | **Ki economy**: melee hits refill Ki, holding Q charges it (you can't move while charging) | Each fight has a rhythm: fight to build Ki, then decide when to cash it in | ✅ |
| 6 | **Launcher → aerial juggles, dash strike, double jump** | The Xenoverse-style combo routes from the concept, in 2D | ✅ |
| 7 | **Every race is viable**: Common races get the most flexible passives (Human +15% XP and bonus stat points) | A rare race is something to chase. It isn't required to compete | ✅ |
| 8 | **Race pity (Epic+ every 40 spins) and published odds**. Spins are earned from quests | Builds trust, and keeps race rolling earnable rather than pay-to-win | ✅ |
| 9 | **Roaming Rival (Kaizen)**: a rare encounter that scales to your level and drops War Cry | A recurring anime rival story beat, and a surprise during grinding | ✅ |
| 10 | **Co-op rewards**: anyone who deals 5%+ of the damage gets full rewards, and boss HP scales with player count | Helping strangers is never a loss. That's how public servers build community | ✅ |
| 11 | **Elements** (Burn DoT, Freeze, Shock +20% damage taken, Shadow ignores 30% DEF) | More build variety without needing more buttons | ✅ |
| 12 | **Modular auto-outlined sprites** (section 7) | Solves the biggest risk in the concept: art production for a solo developer | ✅ |
| 13 | **PvP partial normalisation + Elo** | Stats are pulled 60% toward a baseline in PvP, so veterans don't one-shot new players | ✅ (FFA arena) |
| 14 | **Mentors**: one master per world teaches a fighting style (e.g. Tiger: faster lights; Crane: aerial bonus) | Gives a second build axis on top of stats, and attaches story to each world | planned |
| 15 | **Technique Fusion**: two mastered techniques fuse into a new one (Ki Blast M10 + Frost Lance M10 → Glacier Cannon) | Gives mastery a payoff beyond +% numbers and creates "secret" discoveries | planned |
| 16 | **Hidden Potential awakenings** at POT 25/50/100: unlock a unique passive per race | Gives Potential a payoff and makes "discover your potential" literal | planned |
| 17 | **Multiverse Rifts**: a server-wide event every 30 min. A random world is invaded by enemies from another world | Brings servers together and gives a reason to log in at set times | planned |
| 18 | **Beam Clash**: two beams collide, both players mash, and the winner pushes through | Peak anime moment, and it's cheap to build on top of the existing beam system | planned |
| 19 | **Dojos** (guilds) with a shared training hall and weekly dojo-vs-dojo leaderboard | Social layer from concept section 11 | later |

---

## 3. Character creation and races

- **Appearance:** hairstyle, hair colour, skin, eyes, top, pants, belt/boots, aura and build. All are saved as palette indices, which keeps saves small and means palettes can be re-coloured later.
- **Race roll:** you start with 3 spins and can re-spin any time. Quests award more. Your level, stats and techniques are kept when you re-spin. The odds table is shown in-game.

| Race | Rarity | Odds | Identity | Passive | Form(s) |
|---|---|---|---|---|---|
| Human | Common | 26% | Balanced | Adaptable: +15% XP, +1 point every 5 levels | Limit Break |
| Beastkin | Common | 22% | Fast brawler | Feral: faster lights, heal on kill | Primal Rage |
| Oni | Uncommon | 22% | Glass cannon | Bloodlust: heavy attacks lifesteal | Demon Awakening |
| Vanari | Rare | 9% | Warrior race | Battle Born: up to +30% damage at low HP | Ascended I / II / III |
| Construct | Rare | 7% | Tank | Infinite Core: +60% Ki regen, burn immune | Overdrive |
| Wraith | Epic | 8% | Energy mage | Ethereal: −20% Ki costs, longer dashes | Spirit Form |
| Celestial | Legendary | 5% | High potential | Divine Spark: +10 POT, faster ultimate | Celestial Awakening |
| Primordial | Mythical | 1% | Ancient bloodline | Origin Blood: stats grow every 10 levels, survives one lethal hit per life | Origin Form |

## 4. Stats and progression

| Stat | Effect (formulas in `Config`) |
|---|---|
| STR | Physical attack value = 8 + 2·STR + level |
| SPD | Walk speed 18 + 0.35·SPD (cap 38), attack speed up to +60% |
| DEF | Max HP 100 + 12·DEF + 10·level. Damage taken × 100/(100 + 3·DEF) |
| ENG | Max Ki 100 + 5·ENG. Energy attack value uses ENG |
| POT | +2% XP per point, +1 stat point per level for every 10 POT. Costs 2 points to raise |

- Starting roll: 20 points split at random across STR/SPD/DEF/ENG (at least 2 each), plus POT 1–10. 2 free rerolls before level 5.
- 3 stat points per level, plus Potential and race bonuses. Level cap 100 (set in `Config`).
- **Power Level** is a single headline number (shown on the HUD and leaderboard) built from stats, level and POT. It's the anime scouter number.
- Long-term tracks: level, technique mastery (M0–M10), forms, best combo, race collection, PvP rating, boss kills.

## 5. Combat

| Input | Result |
|---|---|
| Z ×4 | Jab, jab, kick, then a **finisher** that blasts the target away |
| Z Z X | **Launcher** pops the target up. Then jump and press Z for **air hits** that keep them floating |
| X alone | Slower heavy that **breaks guard** |
| Shift → Z | Dash strike. The dash itself has i-frames (0.22s) |
| C | Block (−75% damage). **Parry** if pressed within 0.2s of a hit: no damage, attacker stunned, +15 Ki |
| Q (hold) | Charge Ki (32/s) but you can't move |
| 1–4 / R | Techniques / ultimate (Ki cost + cooldown). Ultimates play a cut-in banner and screen shake |
| T | Transform, or go up a stage. Drains Ki and reverts at 0 |

Damage = power × attack × 100 / (100 + 3 × defence) × random(0.92–1.08) × crit (6%, ×1.6) × buffs × mastery. Everything runs **server-side**: the client only sends "I pressed light, facing right".

## 6. Techniques (17 in this build)

| Kind | Examples | How it works |
|---|---|---|
| Projectile | Ki Blast, Frost Lance, Spirit Sun (ult) | Travels and hits the first target. Barriers reflect it |
| Volley | Spirit Volley | A burst of small projectiles |
| Beam | Power Wave, Galaxy Breaker (ult) | Wind-up, then multi-hit piercing |
| Rush | Rush Strike, Flame Fist, Shadow Step, Rising Dragon | Blitz forward and hit the first target (Shadow Step hits everything in the line) |
| Nova | Shockwave, Thunder Drop, Meteor Crash (ult) | Area burst that launches |
| Teleport | Afterimage | Appear behind the nearest enemy and hit |
| Barrier / Counter / Buff | Ki Barrier, Counter Stance, War Cry | Defensive and support |

Where techniques come from: starters, **level milestones** (3/5/8/12/18/20), **quest rewards**, **boss drops** (Bandit King → Flame Fist 35%, Mist Shogun → Frost Lance 35%, raid → Spirit Sun 20%), **race-only** (Shadow Step for Oni/Wraith), and the **rival**. Locked techniques show their source in the menu, so there's always a visible collection goal. Mastery: each hit gives +1 mastery XP, and each level adds +6% power and −2.5% Ki cost.

## 7. Pixel art pipeline (the answer to concept section 12)

Every fighter, players and enemies alike, is drawn from **one 20×24 skeleton**:

```
pose (limb joints)  +  build width  +  hairstyle map  +  palette  →  auto-outline  →  optional aura / hit-flash / telegraph tint
```

- 16 poses cover idle, run, jump, fall, 2 punches, kick, heavy, block, hurt, cast, charge, dash and windup. Animations are lists of poses.
- The outline pass makes every combination look hand-drawn. The aura is a flickering ring around the silhouette.
- Rendering merges each row into horizontal runs, so a sprite is about 60 UI frames instead of 480 and stays cheap on mobile.
- **Upgrade path:** when you have Aseprite art, keep the same skeleton and layer order. Hand-drawn layers (faces, weapons, outfits) can replace the generated ones one at a time without touching gameplay code.

## 8. Worlds

| World | Lv | Enemies | Boss | Notes |
|---|---|---|---|---|
| Nexus Plaza (hub) | – | Training dummies | – | Portals, Professor Lumen (raid and level quests) |
| Dragonfist Valley | 1 | Thug, Bandit, Rogue Ki Student, Iron Monk | Bandit King Rokuro | Teaches combos, Shooter AI, then Guard AI |
| Shinobi Mistwood | 12 | Mist Genin, Shuriken Ace, Swamp Ogre | Mist Shogun Kagero | Ninja AI blinks behind you when you swing carelessly |
| Multiverse Colosseum | 5 | Players | – | FFA PvP, rating |
| The Fracture (raid) | 22 | Adds in phase 2 | Rift Tyrant Vexxar | 3 phases. Rift Collapse hits everyone on the ground |
| Corsair Isles / Netherveil / Neo Arcadia / Empyrean Throne | 30–80 | – | – | Portals show "SOON" |

Each world is built from its `Config` entry: ground, platforms, parallax scenery, a sky gradient, a portal, NPCs and spawn zones.

## 9. Raids, PvP, equipment, social (beyond this build)

- **Raids:** 4–8 players, Normal/Hard/Nightmare difficulty via HP and damage multipliers, a weekly boss rotation, and drops of forms, outfits, titles and materials. The Fracture is the template: phases, adds, and arena-wide mechanics that make players jump or dash.
- **PvP:** next steps are 1v1 and 2v2 queues (reserved arena instances via TeleportService), ranked seasons with tiers (Bronze → Multiversal), and casual mode without normalisation.
- **Equipment:** 3 slots (Gloves / Gi / Charm) with small stat rolls. Cosmetics stay purely visual. Crafting uses world materials. Trading only for cosmetics and materials, with progression items account-bound.
- **Social:** parties first (shared quest credit, which co-op rewards already partly do), then Dojos, trading and tournaments.

## 10. Monetisation (Roblox-friendly, not pay-to-win)

- **Sell:** cosmetic outfits, auras and hairstyles, an extra appearance slot, a private server, a VIP title colour.
- **Sell carefully:** a race spin bundle. Spins are earnable and pity is shown, but keep this optional and note that Roblox requires published odds for paid random items.
- **Never sell:** stats, ultimates, raid-only drops, PvP advantages.

## 11. Roadmap (matches concept section 15)

| Stage | Contents | Status |
|---|---|---|
| 1 | Character creator, sprite format, movement, animation | ✅ |
| 2 | Light/heavy, block, dash, combos, hit detection, damage | ✅ |
| 3 | Abilities, Ki, stats, progression | ✅ |
| 4 | Enemies + AI, NPCs, quests, first full world | ✅ (2 worlds) |
| 5 | Bosses, rare drops, mastery | ✅ / equipment planned |
| 6 | Multiplayer polish, parties, 1v1/2v2 queues | FFA arena ✅, queues next |
| 7 | Raids + more worlds | Raid template ✅, worlds next |
| 8 | UI polish, balance, mobile performance, closed test, launch | next |

**Recommended next sessions, in order:** 1) playtest in Studio and tune `Config` numbers; 2) mentor fighting styles; 3) equipment and materials; 4) 1v1 queue; 5) Corsair Isles.

## 12. Legal note

All races, worlds, characters and technique names are original. Similar mechanics (transformations, energy beams) aren't protected. Names, character designs and logos are, so avoid them unless licensed.
