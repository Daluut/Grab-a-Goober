# Next upload batch (Anime Duels): 35 files

**Status (Dec 19, later): 6 fighter sheets to re-upload** (background pockets removed, TINK no longer slides):
`assets/duels/v2/fighter_01_1.png`, `fighter_04_1.png`, `fighter_07_1.png`, `fighter_10_1.png`, `fighter_11_1.png`, `fighter_14_1.png`.
Upload each and replace its ID in `DuelConfig.Art.V2` ([1], [4], [7], [10], [11], [14]). The old IDs keep working until then (same frame layout).

Also: **the PIXEL CLASH logo**, `assets/duels/ui/logo_pixelclash.png` -> `DuelConfig.Art.Logo = <id>` (until then the menus draw it in type).
And rename the experience to **PIXEL CLASH** in Creator Hub (Experience > Configure > Basic info) - the place name is not in the code.

**Arenas (Dec 19, phase 4): re-upload all 10 stage atlases** (each now carries a foreground strip; the old IDs keep
working, they just show no foreground). Replace `Art.Atlas` in each `duels/shared/Maps/<Stage>.lua`:
`assets/duels/arena.png` (LanternShrine) and `assets/duels/maps/<Stage>.png` for MountainPass, NeonRooftops, OldWood,
TempleGate, GreatForge, Undershrine, SunwingKeep, PracticeHall.
**Crimson Battlefield**: art (71469578112151) and music (133545357700305) are set. Still to upload:
`assets/duels/maps/CrimsonBattlefield_thumb.png` -> `Preview.Thumb` in `duels/shared/Maps/CrimsonBattlefield.lua`
(until then the stage select draws it from its art). If the image you uploaded was the thumbnail and not the stage
art, swap the two ids.
**Stage ambience (9 audio)**: `assets/duels/audio/ambience/amb_<Stage>.ogg` -> the `Ambience = 0` line in each
`duels/shared/Maps/<Stage>.lua` (LanternShrine, MountainPass, NeonRooftops, OldWood, TempleGate, GreatForge,
Undershrine, SunwingKeep, CrimsonBattlefield). 0 = no ambience, nothing breaks.

Earlier status: nothing to upload. KAZE's side-on idle (`fighter_01_1.png`) is uploaded and set (91526687043350).

The pixel-art hit and ultimate effects and the neon HUD are drawn in code: nothing to upload for them.

---
Earlier batch (Dec 18): all 35 uploaded and set (17 fighter sheets, 9 stage themes, 9 thumbnails).

Everything here is already made and in the repo. Until an ID is set, the game keeps working:
fighters show the old frames, stages use the shared battle theme, and the stage select draws each stage from its atlas.
Bulk-import them in Studio's **Asset Manager** (Import, pick the files), then send Claude the names and IDs, or paste them in yourself.

## 1. Sharp fighter sheets (17 images): `assets/duels/v2/` → `duels/shared/DuelConfig.lua`, `DuelConfig.Art.V2`
`fighter_01_1.png` … `fighter_17_1.png`. Each ID goes in its fighter's line: `[1] = { Sheets = { <id of fighter_01_1> } }`, and so on.
The new (not blurry) art switches on only once **all 17** are set.

## 2. Stage music (9 audio): `assets/duels/audio/music/` → `duels/shared/Maps/<Stage>.lua`, the `Music = 0` line
| File | Map file |
|---|---|
| stage_LanternShrine.ogg | LanternShrine.lua |
| stage_MountainPass.ogg | MountainPass.lua |
| stage_NeonRooftops.ogg | NeonRooftops.lua |
| stage_OldWood.ogg | OldWood.lua |
| stage_TempleGate.ogg | TempleGate.lua |
| stage_GreatForge.ogg | GreatForge.lua |
| stage_Undershrine.ogg | Undershrine.lua |
| stage_SunwingKeep.ogg | SunwingKeep.lua |
| stage_PracticeHall.ogg | PracticeHall.lua |

## 3. Stage thumbnails (9 images): `assets/duels/maps/<Stage>_thumb.png` → the same map file, `Preview = { Thumb = 0 }`
One per stage, same names as above (for example `MountainPass_thumb.png` → `MountainPass.lua`).

Remade by: `python tools/duel_fighters_v2.py`, `python tools/stage_music.py`, `python tools/map_thumbs.py`.
