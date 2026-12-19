# Next upload batch (Anime Duels): 35 files

**Status (Dec 19): one file to re-upload.**

## Now: KAZE's new side-on idle (1 image)
`assets/duels/v2/fighter_01_1.png` was remade (KAZE now stands side-on, looking at his opponent, instead of facing the camera).
Upload it again and put the new ID in `duels/shared/DuelConfig.lua`, `DuelConfig.Art.V2`, the `[1] = { Sheets = { 0 } }` line.
Until then KAZE uses his old in-game frames (still sharp); every other fighter uses the new art.

The pixel-art hit and ultimate effects are drawn in code: nothing to upload for them.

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
