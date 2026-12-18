# Anime Duels: art spec (what to make, exact sizes, where to put it)

This is everything the game needs from the art side. The code is being built to read exactly these formats.
Anything you have not made yet falls back to the current art, so deliver in any order, one piece at a time.

**Golden rules for every image**
- True 1:1 pixels. No blur, anti-aliasing, gradients, soft brushes or semi-transparent edge pixels.
  Every pixel is either fully opaque or fully transparent (alpha 0 or 255).
- PNG, transparent background (except map sky layers, which fill their frame).
- No text inside art (names, numbers, buttons are drawn by the game in its pixel font).
- Original designs only. Nothing copied from other games or anime.
- Palette: keep the game's UI colours in mind: Ink #0E0D14, Coal #1E1D26, Navy #121834, Plum #3A2A52,
  Blue #2E6EEC, Cyan #5CE8F6, Red #D63440, Gold #F6C448, Paper #F0ECE2, Dim #7E7A96.

---

## 1. FIGHTERS (the big one)

### 1.1 Frame format
| Rule | Value |
|---|---|
| Frame size | **128 x 128 px** |
| Character height | about **112 px** standing (head to sole) |
| Facing | always **right**. The game mirrors for left. Never draw left-facing frames. |
| Baseline | the **lowest pixel of the soles is on row 120** (counting rows 0-127) in every frame on the ground |
| Centre | the body's centre line (belly button, standing) is on **column 64** |
| Airborne frames | draw them where they are in the air relative to that same baseline; the game moves the body, so a jump strip should stay near the baseline unless the pose itself rises |
| Outline | 1 px dark outline |
| Colours | 16 to 24 per fighter, 3 shades per material, light from the upper left |
| Proportions | about 3.5 heads tall, identical in every frame |

Weapons may stick out of the 128 px frame? **No**: keep everything inside the frame. Long weapons are
drawn shorter or angled; the game does not need to match the old reach visually to the pixel.

### 1.2 How to deliver
One folder per fighter, one PNG per animation, frames in a single horizontal strip, left to right:

```
assets/duels/source/v2/01_kaze/idleA.png        6 frames  -> 768 x 128 px
assets/duels/source/v2/01_kaze/walkA.png        8 frames  -> 1024 x 128 px
assets/duels/source/v2/01_kaze/J1.png           5 frames  -> 640 x 128 px
...
```
Folder names match the roster: `01_kaze 02_volt 03_ganto 04_odo 05_brakka 06_seiryu 07_marlo 08_nyx 09_hayate
10_lin 11_tink 12_aurel 13_pip 14_grimhold 15_tesshin 16_kage 17_vesper`.
File names are exactly the animation names below (case matters). Push them to the repo (or send them to me);
`python tools/duel_fighters.py` checks them (size, baseline, colour count, stray half-transparent pixels) and
packs them into sheets. It tells you clearly what is wrong with a file.

You can deliver a different frame count than listed (within reason); the game reads the count from the
strip width. The impact frame of each attack is listed below: put the big hit pose on that frame.

**Timing (optional).** Every animation gets a default speed. To time frames yourself, add
`assets/duels/source/v2/01_kaze/anims.json`, for example:
```json
{ "J1": { "durations": [0.04, 0.04, 0.08, 0.1, 0.12], "impact": 3, "events": { "3": ["hit"], "2": ["swing", "trail_on"] } } }
```
Events you can use: `hit`, `step`, `swing`, `trail_on`, `trail_off`. Attack wind-up and recovery are stretched
to the move's real timing, so durations change the feel of idles, walks and reactions more than attacks.

**Checking your files:** `python tools/duel_fighters_v2.py --check` lists every problem without writing
anything. A fighter switches to the new art only when its whole must-have list is there and its sheets are
uploaded; until then the game keeps using the current art for that fighter.

**Screen sizes:** new-art fighters are drawn at 2 screen pixels per art pixel on 1920x1080 and on 1366x768
(the camera picks even zoom levels while one is on screen, so every pixel stays whole). On a 1366x768 screen
this zooms out compared to today, so the map's sky can show its edges: if you can, paint the sky layer a
little past its frame edges in a plain colour (the game fills the rest with that colour).

**Raw images instead of strips (easiest with an image AI):** put one pose per image in
`assets/duels/source/v2/01_kaze/raw/<anim>_<k>.png` (`.webp`/`.jpg` too), e.g. `raw/J1_1.png raw/J1_2.png`, any size
and scale (drawn big is fine, like 1024 x 1024 at 8 screen pixels per art pixel, on a plain background). Then
`python tools/duel_frames.py` finds the scale, shrinks each image to true pixels, removes the background, puts
the soles on row 120 and the body on column 64, puts all frames on one 24-colour palette and writes the strips.

**Not everything has to be drawn:** a missing must-have animation borrows the frames of a similar one that is
drawn (`BORROW` in tools/duel_fighters_v2.py; e.g. walkbackA plays walkA backwards, J2 uses J1). Only `idleA`
and at least one attack are required; every animation drawn later replaces its stand-in. The smallest set that
reads well in a fight (15 images): idleA, walkA x2, rise, J1, J3, Launch, Air, special1, special2, ult_end,
block_hold, hurt_light, knockdown, victory (one frame each unless noted).

### 1.3 Animation list per fighter
**Must-have first (the fighter is fully upgraded with just these):**

| File | Frames | Notes |
|---|---|---|
| idleA | 6 | stance A, looping breathing |
| walkA | 8 | forward walk loop |
| walkbackA | 8 | backing away, still facing right, guard up |
| jump_start | 2 | crouch and push off |
| rise | 3 | going up |
| fall | 2 | coming down, loops |
| land | 3 | touch down, recover |
| crouch_idle | 4 | low guard, loops (replaces the old landing-frame crouch) |
| dodge_forward | 5 | quick roll/step forward |
| dodge_back | 5 | quick step back |
| J1 | 5 | light 1: fast jab. Impact frame 3 |
| J2 | 5 | light 2: different arm/side from J1. Impact frame 3 |
| J3 | 7 | light finisher: big, wide. Impact frame 4 |
| Air | 5 | air light. Impact frame 3 |
| Air2 | 5 | second air light, different pose. Impact frame 3 |
| Launch | 7 | ground heavy that knocks UP. Impact frame 4 |
| Spike | 6 | air heavy that slams DOWN. Impact frame 3 |
| special1 | 8 | the fighter's first special (see 1.5). Impact frame 4 |
| special2 | 8 | the fighter's second special. Impact frame 4 |
| ult_start | 6 | ultimate wind-up / power-up pose |
| ult_loop | 8 | ultimate flurry, loops while it hits |
| ult_end | 6 | the one big final hit + hold. Impact frame 2 |
| block_hold | 2 | guard up, loops |
| block_hit | 3 | guard shoved by a blocked hit |
| hurt_light | 3 | flinch |
| hurt_heavy | 4 | big recoil |
| hurt_air | 4 | spinning/flying back in the air |
| knockdown | 5 | falls to the floor, ends lying down |
| getup | 4 | from lying to standing |
| victory | 8 | win pose, ends held |
| defeat | 5 | collapse, ends lying |

**Second wave (adds personality):**

| File | Frames | Notes |
|---|---|---|
| idleB, walkB, walkbackB | 6, 8, 8 | stance B versions (stance list in 1.4) |
| switch | 4 | changing stance A -> B (the game plays it reversed for B -> A) |
| idle_bored | 8 | after 5 s standing still |
| idle_lowhp | 6 | under 25% health: hunched, panting |
| idle_charged | 6 | full meter: glowing, eager |
| run | 8 | double-tap run loop |
| run_stop | 3 | skid |
| turn | 3 | turning around |
| crouch_down | 2 | going into crouch |
| apex | 2 | top of a jump |
| doublejump | 5 | flip / second jump (maps with platforms) |
| fastfall | 2 | diving down |
| air_dodge | 5 | dodge in the air |
| crouch_light | 4 | low poke. Impact 2 |
| forward_light | 6 | step-in light. Impact 3 |
| up_light | 6 | anti-air light. Impact 3 |
| forward_heavy | 8 | big forward heavy. Impact 4 |
| sweep | 7 | low heavy, knocks down. Impact 4 |
| air_up | 5 | upward air attack. Impact 3 |
| throw | 8 | grab and toss. Grab frame 2, toss frame 6 (now in the game: the grab connects at 0.1 s, the toss lands 0.15 s later) |
| throw_whiff | 5 | grab misses |
| thrown | 6 | being thrown (generic poses work) |
| block_start | 2 | raising guard |
| parry | 4 | perfect deflect, flash pose on frame 2 |
| guard_break | 6 | guard shattered, dizzy |
| burst | 5 | once-a-match burst out of a combo: a flash of energy pushing outward (falls back to ult_start) |
| hurt_low | 3 | hit in the legs |
| getup_roll | 5 | roll while getting up |
| intro | 8 | walk-in / pose before round 1 |
| taunt | 8 | |
| timeover | 4 | loses on time |

**Story stills (optional, later):** `ending.png` 256 x 144, one per fighter, for their arcade ending.

### 1.4 Stances (for idleB / walkB / walkbackB and the B-version J3 + one special)
| Fighter | Stance A | Stance B |
|---|---|---|
| KAZE | Flowing Staff: long pokes | Broken Wind: staff held short |
| VOLT | Guard Protocol: steady | Overload: sparking, aggressive |
| GANTO | Open Palm: balanced | Iron Prayer: heavy, rooted |
| ODO | Rooted: planted staff | Vine Step: light on the feet |
| BRAKKA | Cleaver Low | Cleaver High: overhead |
| SEIRYU | Closed Scroll | Open Scroll |
| MARLO | Street Guard | Lantern Swing |
| NYX | Signal: ranged | Static: crackling, close |
| HAYATE | Pass Guard: long grip | Half-Grip: short grip |
| LIN | Still Bell | Ringing Bell |
| TINK | Workshop | Pistons Hot |
| AUREL | Knight's Guard | Sunwing: wings spread |
| PIP | Note-taking | Final Draft |
| GRIMHOLD | Anvil: shield-like | Forge: hammer raised |
| TESSHIN | Sheathed: hand on hilt | Drawn: blade out |
| KAGE | Twin Guard | Shadow: low, coiled |
| VESPER | Dealer: knives fanned | All In: knives close |

Stance B files that differ from A: `J3_B.png` (7) and `special1_B.png` or `special2_B.png` (8, whichever
special the stance changes; I will tell you which per fighter once the moveset is built).

### 1.5 Specials (what to draw for special1 / special2)
Each fighter has two specials built on one of three base types. Draw the fighter's own version:
- **Dash**: a lunge across the screen (body stretched forward, speed lines are drawn by the game)
- **Wave**: a projectile thrown/fired forward (draw the throw pose; the projectile is a separate sprite, 1.6)
- **Rise**: a rising anti-air (body going up)
The special names are in `DuelConfig.Roster[n].Kit` (e.g. KAZE: GALE RUSH = Dash, WIND PILLAR = Rise).

### 1.6 Per-fighter extras
| File | Size | Notes |
|---|---|---|
| `projectile.png` | strip of 4 frames, 32 x 32 each (128 x 32) | for fighters whose special is a Wave |
| `portrait.png` | 4 frames, 64 x 64 each (256 x 64) | HUD face: steady, strained, hurt, critical (bruises drawn in), facing right |
| `select.png` | 6 frames, 256 x 256 each (1536 x 256, may be split in 2 rows of 3: 768 x 512) | large character-select / home-screen art, idle loop, facing right, feet on row 248 |

If you skip `portrait.png` and `select.png`, the game builds them from `idleA` as it does now.

**Optional, for the accessibility setting FIGHTER OUTLINES (not built yet):** a high-contrast outline needs a
silhouette of every frame. Roblox can only tint an image by multiplying, so code cannot make a flat
one-colour shape from your coloured frames. If you want this option, export each sheet a second time with
every non-transparent pixel pure white (same size, same layout, file name `<sheet>_mask.png`). Code then
draws the mask one pixel out in the player's colour behind the fighter.

### 1.7 Skins and palettes
- **Palettes**: no art needed. Send a list of colour swaps per fighter (old hex -> new hex), two per fighter.
- **Full skins** (later, KAZE, VOLT, NYX, TESSHIN, BRAKKA first): the same file set in
  `assets/duels/source/v2/01_kaze_skin_<name>/`, same silhouette and size as the base.

### 1.8 Order to work in (most visible first)
1. KAZE complete must-have list (proves the pipeline end to end)
2. The must-have list for everyone else
3. Stance B files
4. Second-wave files

---

## 2. MAPS (8 stages + practice hall)
One **1024 x 512 PNG atlas per map**, laid out exactly like the current Lantern Shrine (`assets/duels/arena.png`):

| Layer | Top-left in the atlas | Size | Notes |
|---|---|---|---|
| Sky | 0, 0 | 576 x 256 | far background, fills the frame, dithering allowed here only |
| Mid | 0, 256 | 576 x 192 | transparent, landmarks; keep the middle third calm (fighters stand there) |
| Floor | 0, 448 | 576 x 64 | flat walking surface across the full width; the **top surface row is row 9** of this layer |
| Drift strip 1 | 576, 0 | 448 x 40 | tiles left/right (clouds, rain, snow) |
| Drift strip 2 | 576, 40 | 448 x 24 | tiles (fog, steam) |
| Platforms & props | 576, 64 | 448 x 448 | transparent pieces (see below) |

**Platform pieces** (in the props area, anywhere; send me the rects or leave a 1 px magenta #FF00FF box
around each piece and the tool finds them):
- soft platform: 96 x 16 and 160 x 16, top surface on row 3 of the piece
- the Knockout main stage for that map: up to 448 x 96 (the floating island the fight happens on)

**Thumbnail**: `thumb.png` 192 x 108 per map (for the map select grid).

**Max 48 colours per map. Keep the area behind the fighters darker and lower in contrast than the fighters.**

| # | Folder | Map | Mood |
|---|---|---|---|
| 1 | `maps/lantern_shrine` | LANTERN SHRINE | exists; just needs the props area + thumb |
| 2 | `maps/mountain_pass` | MOUNTAIN PASS | cold dawn, rope bridge, prayer flags, snow |
| 3 | `maps/neon_rooftops` | NEON ROOFTOPS | rain, signs, train, steam, water tower |
| 4 | `maps/old_wood` | THE OLD WOOD | giant roots, fireflies, mushrooms, green light |
| 5 | `maps/temple_gate` | BROKEN TEMPLE GATE | gold sunset, broken gate, bells, incense |
| 6 | `maps/great_forge` | THE GREAT FORGE | molten metal, hammers, sparks, floor vent |
| 7 | `maps/undershrine` | THE UNDERSHRINE | lantern-lit gambling hall, cards, crowd, chandelier |
| 8 | `maps/sunwing_keep` | SUNWING KEEP | white castle courtyard, banners, clouds below |
| 9 | `maps/practice_hall` | PRACTICE HALL | plain grid with distance markers (simple) |

Path: `assets/duels/source/maps/<folder>/atlas.png` and `.../thumb.png`.

**Where the ids go:** every map is a data module in `duels/shared/Maps/` (e.g. `NeonRooftops.lua`). Upload the
atlas and the thumbnail as Decals, then set `Art.Atlas` and `Preview.Thumb` there. Until an id is set the
game draws that map from its `Palette` (flat colour bands) and map select says "ART IN PROGRESS", so every
map is already playable. If you light things in the art (windows, lanterns), put their centres (Mid-layer
pixels) in that map's `Glow` effect `At` list; the falling-petal tree goes in `Petals.Tree`.

---

## 3. UI ART
| Item | Size | Notes |
|---|---|---|
| Logo "ANIME DUELS" | 320 x 128 | one locked-up mark, transparent. `assets/duels/source/ui/logo.png` |
| Small logo | 160 x 64 | the same mark redrawn small (not just shrunk) |
| Icons | 16 x 16 each, one strip `icons.png` | order: play (crossed blades), characters, training (fist), tutorial (scroll), shop (coin pouch), settings (gear), credits, leaderboards, back, lock, coin, star, pause, arcade, vs cpu, ranked, casual, knockout, private, favourite, random, mission, gift, profile |
| Rank badges | 32 x 32 each, strip `ranks.png` | Paper, Wood, Bronze, Silver, Gold, Jade, Lantern Master |
| Mode panels | 256 x 128 each | RANKED, CASUAL, ARCADE, VS CPU, KNOCKOUT, PRIVATE MATCH (illustration only, no text) |
| Round lantern | 16 x 24, 2 frames (unlit, lit) | HUD round wins |
| Stance icons | 16 x 16, A and B per fighter (34) | or one generic A / B pair to start |
| Poster textures (optional) | 64 x 64 tiles | torn-paper edge, brush stroke, red seal stamp |

## 4. EFFECTS
All as horizontal strips, transparent, at the same pixel size as fighters (1:1 in a 128 frame world).
| File | Frame size x count | Notes |
|---|---|---|
| spark_light | 32 x 32 x 4 | small hit |
| spark_heavy | 48 x 48 x 5 | big hit |
| spark_block | 32 x 32 x 4 | blue/white, blocked |
| spark_parry | 48 x 48 x 5 | |
| spark_counter | 48 x 48 x 5 | |
| dust_land | 64 x 16 x 5 | |
| dust_run | 32 x 16 x 4 | |
| slash_trail | 96 x 96 x 3 | a generic arc, tinted per fighter by the game |
| ko_<name> | 128 x 128 x 8 | six KO effects (shop items) |
| spark style sets | same as the sparks above | six alternative styles (shop items) |
Path: `assets/duels/source/fx/`.

## 5. AUDIO (if you want to replace my generated sounds)
OGG, mono for effects (stereo fine for music), effects under 1 s, music loops seamlessly.
Already generated and waiting to be uploaded: `assets/duels/audio/music/{menu,battle,victory}.ogg` and
`assets/duels/audio/sfx/{block,dash,fight,hit_heavy,hit_light,jump,ko,land,round,shot,swing,ult}.ogg`.
Still needed (made by me unless you want to): ui hover/move/confirm/back/locked/wipe, parry, guard break,
throw, crowd reactions, one track per map, select and results music, low-health layer.

## 6. UPLOADING
Roblox needs every image uploaded (Creator Hub > Development Items > Decals/Images, or Studio Asset Manager)
and its **image id** pasted into the game. The pack tool prints exactly which file goes in which config key,
e.g. `DuelConfig.Art.Fighters[1].Sheets[1] = <id of fighters_v2_01_1.png>`. Send me the ids and I paste them.
