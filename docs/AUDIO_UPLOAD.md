# Audio upload checklist (Anime Duels)

**Status: all 29 uploaded and set (Dec 18).** Every sound is already made and is in the repo. Any ID left at 0 stays silent, and nothing breaks.
Upload each file at **create.roblox.com → Creations → Development Items → Audio → Upload Asset**, copy its ID,
and paste it where the table says. Or send the IDs to Claude and they get put in for you.

## Music: `assets/duels/audio/music/` → `duels/shared/DuelConfig.lua`, line `DuelConfig.Music = { ... }`
| File | Key |
|---|---|
| menu.ogg | Menu |
| battle.ogg | Battle |
| victory.ogg | Victory |
| danger.ogg | Danger |

## Fight sounds: `assets/duels/audio/sfx/` → `DuelConfig.Sfx = { ... }`
| File | Key | File | Key |
|---|---|---|---|
| hit_light.ogg | HitLight | shot.ogg | Shot |
| hit_heavy.ogg | HitHeavy | ult.ogg | Ult |
| block.ogg | Block | ko.ogg | Ko |
| swing.ogg | Swing | round.ogg | Round |
| step.ogg | Step | fight.ogg | Fight |
| dash.ogg | Dash | parry.ogg | Parry |
| jump.ogg | Jump | guard_break.ogg | GuardBreak |
| land.ogg | Land | throw.ogg | Throw |
| tech.ogg | Tech | burst.ogg | Burst |

## Menu sounds: `assets/duels/sfx/` → `DuelConfig.Sfx = { ... }` (same table)
| File | Key |
|---|---|
| hover.wav | Hover |
| move.wav | Move |
| select.wav | Select |
| confirm.wav | Confirm |
| locked.wav | Locked |
| wipe.wav | Wipe |
| back.wav | Back |

## Not made yet
- A music track and an ambience loop for each stage (`Music` / `Ambience` in `duels/shared/Maps/<Id>.lua`; 0 = the stage plays Battle).
