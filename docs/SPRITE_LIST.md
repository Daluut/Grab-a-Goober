# SPRITE LIST

Made by `tools/sprite_list.py` from the art folders: run it again after adding strips and it updates itself.
**Missing in all: 2686 frames, 158 for each fighter.** Art that is not a fighter strip is at the end (OTHER ART).
Every frame is 128 x 128, facing right, feet on row 120, body centred on column 64, about 112 px tall, at most 32 colours.
Files go in `assets/fighters/<name>/<name>_<animation>.png`, one horizontal strip each. No mirrored copies.

Until a strip is drawn the game shows the closest one the fighter has (a labelled stand-in in the Sprite Viewer, F7 in Studio).

| Fighter | Strips drawn | Essentials missing | Later missing | Frames missing | Cutscene pictures missing |
|---|---|---|---|---|---|
| KAGE | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| KODI | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| VOLT | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| GANTO | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| ODO | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| BRAKKA | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| SEIRYU | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| MARLO | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| NYX | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| RIME | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| LIN | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| TINK | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| AUREL | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| PIP | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| GRIMHOLD | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| TESSHIN | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |
| VESPER | 16 of 47 | 14 strips, 58 frames | 17 strips, 100 frames | 158 | 5 |

## KAGE

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/kage.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `kage_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `kage_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `kage_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `kage_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `kage_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `kage_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `kage_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: a deep crouch into a wide double X-slash; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `kage_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `kage_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `kage_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 slips in and hooks the victim's collar; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `kage_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: swaps to the far side and slashes them away; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `kage_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `kage_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `kage_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `kage_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `kage_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `kage_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `kage_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `kage_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `kage_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a short right-blade cut across, aimed down and forward; 4 back in; 5 falling pose | `kage_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `kage_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `kage_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: sinks into his own shadow, gone, then rises blades out | `kage_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: leaps spinning with both blades rising | `kage_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: vanishes into darkness, a storm of blade lines, lands sheathing | `kage_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: vanishes into darkness, a storm of blade lines, lands sheathing | `kage_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: vanishes into darkness, a storm of blade lines, lands sheathing. Frame 2 is the impact | `kage_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `kage_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `kage_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `kage_timeover.png` (512 x 128) | - | - | losing on time |

## KODI

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/kodi.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `kodi_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `kodi_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `kodi_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `kodi_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `kodi_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `kodi_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `kodi_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: rears up like a bear and mauls downward with both arms; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `kodi_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `kodi_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `kodi_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 bear-hugs the victim; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `kodi_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: lifts them overhead and slams them down; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `kodi_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `kodi_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `kodi_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `kodi_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `kodi_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `kodi_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `kodi_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `kodi_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `kodi_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a right claw swipe, aimed down and forward; 4 back in; 5 falling pose | `kodi_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `kodi_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `kodi_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: charges low, claws ripping forward three times | `kodi_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: plants his feet, throws his head back and roars | `kodi_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: calls the winter bear: rears, claws in a flurry, one last huge maul | `kodi_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: calls the winter bear: rears, claws in a flurry, one last huge maul | `kodi_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: calls the winter bear: rears, claws in a flurry, one last huge maul. Frame 2 is the impact | `kodi_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `kodi_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `kodi_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `kodi_timeover.png` (512 x 128) | - | - | losing on time |

## VOLT

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/volt.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `volt_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `volt_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `volt_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `volt_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `volt_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `volt_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `volt_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: winds the right fist far back, then an electric haymaker; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `volt_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `volt_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `volt_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 clamps a sparking hand on the victim's shoulder; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `volt_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: shocks them, then punches them away; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `volt_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `volt_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `volt_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `volt_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `volt_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `volt_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `volt_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `volt_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `volt_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a straight left jab, aimed down and forward; 4 back in; 5 falling pose | `volt_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `volt_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `volt_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: crackling dash, shoulder first, fist following | `volt_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: touches the visor and fires a flat beam from it | `volt_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: arms wide charging, lightning bursting out, arms drop smoking | `volt_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: arms wide charging, lightning bursting out, arms drop smoking | `volt_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: arms wide charging, lightning bursting out, arms drop smoking. Frame 2 is the impact | `volt_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `volt_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `volt_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `volt_timeover.png` (512 x 128) | - | - | losing on time |

## GANTO

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/ganto.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `ganto_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `ganto_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `ganto_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `ganto_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `ganto_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `ganto_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `ganto_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: sinks low, then thrusts both hands forward; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `ganto_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `ganto_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `ganto_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 takes the victim's wrist calmly; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `ganto_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: turns and pushes them off with one open palm; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `ganto_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `ganto_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `ganto_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `ganto_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `ganto_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `ganto_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `ganto_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `ganto_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `ganto_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a short left palm tap, aimed down and forward; 4 back in; 5 falling pose | `ganto_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `ganto_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `ganto_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: three advancing palm strikes | `ganto_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: hands together, then rises with an uppercut palm | `ganto_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: prays, a blur of a hundred palms, one final push | `ganto_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: prays, a blur of a hundred palms, one final push | `ganto_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: prays, a blur of a hundred palms, one final push. Frame 2 is the impact | `ganto_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `ganto_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `ganto_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `ganto_timeover.png` (512 x 128) | - | - | losing on time |

## ODO

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/odo.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `odo_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `odo_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `odo_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `odo_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `odo_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `odo_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `odo_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: a wide hooked staff sweep; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `odo_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `odo_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `odo_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 hooks the victim's neck with the staff crook; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `odo_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: vaults them over his shoulder behind him; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `odo_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `odo_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `odo_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `odo_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `odo_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `odo_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `odo_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `odo_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `odo_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a staff tip poke, aimed down and forward; 4 back in; 5 falling pose | `odo_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `odo_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `odo_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: digs a seed from his pouch and flicks it forward | `odo_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: stamps the staff: a sprout pillar rises | `odo_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: plants the staff, roots surge, stands tall as they sink | `odo_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: plants the staff, roots surge, stands tall as they sink | `odo_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: plants the staff, roots surge, stands tall as they sink. Frame 2 is the impact | `odo_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `odo_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `odo_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `odo_timeover.png` (512 x 128) | - | - | losing on time |

## BRAKKA

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/brakka.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `brakka_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `brakka_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `brakka_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `brakka_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `brakka_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `brakka_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `brakka_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: raises the cleaver overhead with both hands and chops down; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `brakka_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `brakka_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `brakka_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 grabs the victim by the front of their clothes; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `brakka_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: hoists them overhead and slams them into the floor; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `brakka_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `brakka_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `brakka_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `brakka_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `brakka_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `brakka_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `brakka_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `brakka_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `brakka_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a flat cleaver swipe, aimed down and forward; 4 back in; 5 falling pose | `brakka_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `brakka_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `brakka_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: lowers her head and charges behind the cleaver | `brakka_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: a rising two-handed chop from the floor up | `brakka_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: a furious flurry of chops ending in an overhead slam | `brakka_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: a furious flurry of chops ending in an overhead slam | `brakka_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: a furious flurry of chops ending in an overhead slam. Frame 2 is the impact | `brakka_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `brakka_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `brakka_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `brakka_timeover.png` (512 x 128) | - | - | losing on time |

## SEIRYU

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/seiryu.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `seiryu_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `seiryu_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `seiryu_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `seiryu_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `seiryu_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `seiryu_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `seiryu_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: swings a huge seal down and stamps it; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `seiryu_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `seiryu_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `seiryu_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 wraps the scroll round the victim; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `seiryu_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: yanks and unspools them away; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `seiryu_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `seiryu_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `seiryu_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `seiryu_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `seiryu_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `seiryu_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `seiryu_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `seiryu_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `seiryu_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a scroll flick like a whip, aimed down and forward; 4 back in; 5 falling pose | `seiryu_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `seiryu_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `seiryu_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: draws a glowing seal in the air and pushes it forward | `seiryu_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: folds into paper, reappears above and strikes down | `seiryu_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: a silver ring of scrolls spins round him, then bursts | `seiryu_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: a silver ring of scrolls spins round him, then bursts | `seiryu_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: a silver ring of scrolls spins round him, then bursts. Frame 2 is the impact | `seiryu_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `seiryu_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `seiryu_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `seiryu_timeover.png` (512 x 128) | - | - | losing on time |

## MARLO

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/marlo.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `marlo_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `marlo_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `marlo_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `marlo_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `marlo_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `marlo_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `marlo_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: swings his lantern on its chain in a big arc; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `marlo_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `marlo_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `marlo_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 grabs the victim's sleeve; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `marlo_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: rolls back and kicks them over himself; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `marlo_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `marlo_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `marlo_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `marlo_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `marlo_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `marlo_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `marlo_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `marlo_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `marlo_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a quick left jab, aimed down and forward; 4 back in; 5 falling pose | `marlo_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `marlo_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `marlo_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: lobs a lantern underhand | `marlo_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: runs in with alternating punches | `marlo_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: snuffs the light, eyes in the dark, lanterns burst at once | `marlo_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: snuffs the light, eyes in the dark, lanterns burst at once | `marlo_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: snuffs the light, eyes in the dark, lanterns burst at once. Frame 2 is the impact | `marlo_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `marlo_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `marlo_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `marlo_timeover.png` (512 x 128) | - | - | losing on time |

## NYX

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/nyx.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `nyx_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `nyx_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `nyx_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `nyx_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `nyx_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `nyx_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `nyx_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: charges both gloves, then a short blast; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `nyx_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `nyx_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `nyx_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 zaps a hand onto the victim's chest; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `nyx_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: a static pulse throws them off; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `nyx_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `nyx_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `nyx_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `nyx_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `nyx_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `nyx_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `nyx_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `nyx_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `nyx_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a glove zap at arm's length, aimed down and forward; 4 back in; 5 falling pose | `nyx_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `nyx_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `nyx_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: points two fingers and fires a pulse | `nyx_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: blinks up and back leaving a static mine | `nyx_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: gloves overload, looping copies of the same punch, one final blast | `nyx_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: gloves overload, looping copies of the same punch, one final blast | `nyx_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: gloves overload, looping copies of the same punch, one final blast. Frame 2 is the impact | `nyx_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `nyx_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `nyx_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `nyx_timeover.png` (512 x 128) | - | - | losing on time |

## RIME

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/rime.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `rime_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `rime_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `rime_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `rime_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `rime_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `rime_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `rime_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: steps back, then a long frozen lunge; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `rime_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `rime_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `rime_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 lays a frosted hand on the victim; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `rime_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: ice closes over them; a tap shatters it; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `rime_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `rime_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `rime_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `rime_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `rime_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `rime_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `rime_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `rime_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `rime_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: an ice-blade cut, aimed down and forward; 4 back in; 5 falling pose | `rime_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `rime_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `rime_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: sweeps a hand low, a wave of ice runs along the floor | `rime_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: raises both hands, a wall of ice stands up | `rime_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: breathes out, everything whitens, one slow cut | `rime_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: breathes out, everything whitens, one slow cut | `rime_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: breathes out, everything whitens, one slow cut. Frame 2 is the impact | `rime_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `rime_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `rime_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `rime_timeover.png` (512 x 128) | - | - | losing on time |

## LIN

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/lin.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `lin_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `lin_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `lin_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `lin_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `lin_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `lin_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `lin_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: a slow circle of the arms, then a double palm; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `lin_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `lin_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `lin_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 takes the victim's wrist with two fingers; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `lin_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: guides them round and lets their own weight throw them; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `lin_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `lin_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `lin_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `lin_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `lin_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `lin_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `lin_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `lin_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `lin_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a talisman tap, aimed down and forward; 4 back in; 5 falling pose | `lin_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `lin_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `lin_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: tosses a paper charm that opens like a shield | `lin_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: a still guard, then a flowing palm | `lin_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: rings the bells: soft steps, ringing palms, a bow | `lin_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: rings the bells: soft steps, ringing palms, a bow | `lin_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: rings the bells: soft steps, ringing palms, a bow. Frame 2 is the impact | `lin_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `lin_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `lin_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `lin_timeover.png` (512 x 128) | - | - | losing on time |

## TINK

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/tink.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `tink_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `tink_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `tink_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `tink_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `tink_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `tink_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `tink_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: pulls the piston back, steam, then a huge punch; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `tink_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `tink_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `tink_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 clamps the gauntlet on the victim; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `tink_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: the piston fires and launches them; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `tink_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `tink_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `tink_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `tink_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `tink_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `tink_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `tink_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `tink_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `tink_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a gauntlet jab, aimed down and forward; 4 back in; 5 falling pose | `tink_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `tink_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `tink_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: winds the piston up and holds it, then fires | `tink_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: a spring in the boots: a leaping uppercut | `tink_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: both gauntlets grinding round like gears, one last piston | `tink_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: both gauntlets grinding round like gears, one last piston | `tink_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: both gauntlets grinding round like gears, one last piston. Frame 2 is the impact | `tink_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `tink_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `tink_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `tink_timeover.png` (512 x 128) | - | - | losing on time |

## AUREL

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/aurel.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `aurel_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `aurel_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `aurel_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `aurel_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `aurel_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `aurel_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `aurel_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: drops low, then a rising sword cut; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `aurel_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `aurel_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `aurel_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 takes the victim by the collar; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `aurel_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: turns under one wing and throws them aside; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `aurel_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `aurel_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `aurel_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `aurel_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `aurel_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `aurel_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `aurel_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `aurel_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `aurel_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a quick sword cut, aimed down and forward; 4 back in; 5 falling pose | `aurel_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `aurel_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `aurel_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: wings out, a straight sword lunge | `aurel_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: sweeps the sword up: an arc of light above him | `aurel_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: wings spread, a dawn-gold dash, sword held high | `aurel_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: wings spread, a dawn-gold dash, sword held high | `aurel_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: wings spread, a dawn-gold dash, sword held high. Frame 2 is the impact | `aurel_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `aurel_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `aurel_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `aurel_timeover.png` (512 x 128) | - | - | losing on time |

## PIP

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/pip.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `pip_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `pip_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `pip_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `pip_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `pip_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `pip_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `pip_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: flings the ink pot in a wide splash; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `pip_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `pip_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `pip_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 tugs the victim by the belt; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `pip_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: trips them over a stack of pages; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `pip_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `pip_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `pip_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `pip_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `pip_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `pip_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `pip_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `pip_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `pip_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: swats with the book, aimed down and forward; 4 back in; 5 falling pose | `pip_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `pip_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `pip_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: shakes the pen: a blot flies out and lands | `pip_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: runs through the page, coming out the other side | `pip_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: writes furiously in the air, the page fills, a full stop | `pip_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: writes furiously in the air, the page fills, a full stop | `pip_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: writes furiously in the air, the page fills, a full stop. Frame 2 is the impact | `pip_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `pip_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `pip_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `pip_timeover.png` (512 x 128) | - | - | losing on time |

## GRIMHOLD

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/grimhold.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `grimhold_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `grimhold_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `grimhold_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `grimhold_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `grimhold_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `grimhold_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `grimhold_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: heaves the hammer overhead and drops it; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `grimhold_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `grimhold_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `grimhold_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 grabs with one huge hand; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `grimhold_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: swings the victim round and drops them like iron; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `grimhold_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `grimhold_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `grimhold_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `grimhold_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `grimhold_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `grimhold_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `grimhold_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `grimhold_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `grimhold_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a short hammer bump, aimed down and forward; 4 back in; 5 falling pose | `grimhold_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `grimhold_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `grimhold_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: hits the floor: a shockwave rolls out | `grimhold_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: leaps and falls hammer first | `grimhold_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: pounds the floor again and again, one last huge blow | `grimhold_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: pounds the floor again and again, one last huge blow | `grimhold_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: pounds the floor again and again, one last huge blow. Frame 2 is the impact | `grimhold_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `grimhold_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `grimhold_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `grimhold_timeover.png` (512 x 128) | - | - | losing on time |

## TESSHIN

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/tesshin.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `tesshin_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `tesshin_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `tesshin_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `tesshin_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `tesshin_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `tesshin_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `tesshin_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: stands still, hand on hilt, then one iai draw across the screen; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `tesshin_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `tesshin_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `tesshin_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 catches the victim's arm; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `tesshin_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: steps behind and cuts them loose; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `tesshin_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `tesshin_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `tesshin_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `tesshin_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `tesshin_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `tesshin_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `tesshin_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `tesshin_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `tesshin_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a short fast cut, aimed down and forward; 4 back in; 5 falling pose | `tesshin_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `tesshin_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `tesshin_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: sheathed, then already past, blade out | `tesshin_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: waits in guard, then a cut like a pulled thread | `tesshin_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: one breath, one white line, sheathes slowly | `tesshin_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: one breath, one white line, sheathes slowly | `tesshin_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: one breath, one white line, sheathes slowly. Frame 2 is the impact | `tesshin_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `tesshin_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `tesshin_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `tesshin_timeover.png` (512 x 128) | - | - | losing on time |

## VESPER

Drawn: idle, walk, jump_start, rise, fall, land, crouch_idle, block, hurt_high, knockdown, light_1, light_2, light_3, dash, victory, defeat.
Prompts: `docs/sprites/vesper.md`

| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |
|---|---|---|---|---|---|---|---|
| run | 8 | essential | as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back | `vesper_run.png` (1024 x 128) | - | - | running (double-tap) |
| turn | 2 | essential | 1 body side-on, weight back; 2 facing the viewer, feet crossing | `vesper_turn.png` (256 x 128) | - | - | turning round |
| apex | 2 | essential | 1 knees tucked, cloth floating; 2 same, hair a pixel higher | `vesper_apex.png` (256 x 128) | - | - | top of the jump |
| crouch_down | 2 | essential | 1 half down; 2 fully down | `vesper_crouch_down.png` (256 x 128) | - | - | going into a crouch |
| crouch_block | 2 | essential | 1 crouched, guard across the shins; 2 same, pushed | `vesper_crouch_block.png` (256 x 128) | - | - | low guard |
| hurt_low | 3 | essential | 1 folded over the belly; 2 knee buckling; 3 recovering | `vesper_hurt_low.png` (384 x 128) | - | - | hit in the legs or crouching |
| getup | 4 | essential | 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard | `vesper_getup.png` (512 x 128) | - | - | getting up |
| heavy | 8 | essential | 1 to 3 wind-up: throws a pair of knives at arm's length; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard | `vesper_heavy.png` (1024 x 128) | - | slash or impact | HEAVY |
| grab_start | 4 | essential | 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing | `vesper_grab_start.png` (512 x 128) | - | - | GRAB: reaching |
| grab_miss | 4 | essential | 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself | `vesper_grab_miss.png` (512 x 128) | - | - | GRAB: missed (long and open) |
| grab_connect | 3 | essential | 1 catches the victim's sleeve with a knife; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands | `vesper_grab_connect.png` (384 x 128) | the victim plays grabbed | flash | GRAB: caught (the freeze) |
| grab_throw | 8 | essential | 1 to 4: spins them round and kicks them off; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter | `vesper_grab_throw.png` (1024 x 128) | the victim plays grabbed, then thrown | impact | GRAB: the throw |
| grabbed | 3 | essential | 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it | `vesper_grabbed.png` (384 x 128) | this IS the victim sprite | - | being held by anyone |
| thrown | 5 | essential | 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back | `vesper_thrown.png` (640 x 128) | this IS the victim sprite | - | being thrown by anyone |
| run_stop | 2 | later | 1 heels dug in, leaning back; 2 half back to guard | `vesper_run_stop.png` (256 x 128) | - | dust | skidding to a stop |
| hurt_air | 4 | later | 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first | `vesper_hurt_air.png` (512 x 128) | - | - | hit in the air |
| knockback | 4 | later | 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance | `vesper_knockback.png` (512 x 128) | - | - | a heavy hit |
| launcher | 7 | later | 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard | `vesper_launcher.png` (896 x 128) | - | slash up | W + HEAVY |
| low | 5 | later | 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard | `vesper_low.png` (640 x 128) | - | impact | S + LIGHT |
| sweep | 7 | later | 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard | `vesper_sweep.png` (896 x 128) | - | slash low | S + HEAVY |
| air_light | 5 | later | 1 tucked; 2 smear; 3 IMPACT: a short knife stab, aimed down and forward; 4 back in; 5 falling pose | `vesper_air_light.png` (640 x 128) | - | slash | LIGHT in the air |
| air_heavy | 6 | later | 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose | `vesper_air_heavy.png` (768 x 128) | - | slash down | HEAVY in the air |
| dash_attack | 6 | later | 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard | `vesper_dash_attack.png` (768 x 128) | - | trail | DASH + LIGHT |
| ability_1 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: fans three knives forward | `vesper_ability_1.png` (1024 x 128) | - | yes, its own | ability 1 |
| ability_2 | 8 | later | 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: backflips and throws a knife on the way | `vesper_ability_2.png` (1024 x 128) | - | yes, its own | ability 2 |
| ult_start | 6 | later | power gathering, ending in the pose just before: tips her hat, a rain of knives, catches the last one | `vesper_ult_start.png` (768 x 128) | - | yes, its own | ultimate: start |
| ult_loop | 8 | later | the middle of: tips her hat, a rain of knives, catches the last one | `vesper_ult_loop.png` (1024 x 128) | - | yes, its own | ultimate: the hits (loops) |
| ult_end | 6 | later | the last moment of: tips her hat, a rain of knives, catches the last one. Frame 2 is the impact | `vesper_ult_end.png` (768 x 128) | - | yes, its own | ultimate: last blow and hold |
| intro | 8 | later | arrives in character, ends in the first idle frame | `vesper_intro.png` (1024 x 128) | - | - | before round 1 |
| taunt | 6 | later | a short teasing gesture in character | `vesper_taunt.png` (768 x 128) | - | - | taunt |
| timeover | 4 | later | looks up at the clock, shoulders drop | `vesper_timeover.png` (512 x 128) | - | - | losing on time |

## OTHER ART

| Art | Size | File | Used for | Now |
|---|---|---|---|---|
| Rank emblems, 9 | 64 x 64 each | `assets/ui/rank_emblems.png` | ranks everywhere | drawn; upload it for sharper loading (the game draws the same pixels itself until then) |
| Shop pictures, 21 | 40 x 40 each | `assets/ui/shop_art.png` | the ROBUX tab | drawn (`tools/shop_art.py`); upload is optional, the game draws the same pixels itself. `assets/ui/products/` has each one at 512 x 512 for the Creator Hub |
| Ability effect sheets, 34 | 64 x 64 to 192 x 128 a frame, 6 to 8 frames | `assets/effects/<fighter>_ability_1.png`, `_2.png` | Q and E of each fighter | none painted: drawn in code from pixel shapes, each fighter's own |
| Ultimate effect sheets, 17 | up to 384 x 216 a frame, 8 frames | `assets/effects/<fighter>_ult.png` | the final blow | none painted: drawn in code |
| UI kit, 9-slice: buttons in 5 states, 2 panels, tab, keycap | 48 x 24 and 48 x 48 | `assets/ui/kit.png` | every screen | not needed: the whole look is drawn in code (`duels/client/Theme.lua`); painted pieces would only add texture |
| UI icons, 24 | 16 x 16 | `assets/ui/icons.png` | buttons, missions, rewards | drawn in code |
| Battle pass skins, 4 | a full fighter sheet each | `assets/duels/v2/skins/SkinS1Kage_1.png`, `SkinS1Tesshin_1.png`, `SkinS1Aurel_1.png`, `SkinS1Pip_1.png` | season 1 | recoloured copies of the fighters: made, NOT uploaded. A new outfit needs every strip drawn again |
| Faces for those 4 skins | 64 x 64, 4 faces each | a new row in `assets/duels/portraits_skins.png` | select, HUD, results | none: the fighter's normal face shows |
| Battle pass plates, frames, trails, K.O., victory and ultimate looks, 17 | - | - | season 1 | drawn in code: nothing to paint |
| Signature skins, 17 | 16 strips, 61 frames each can be drawn now (1,037 frames), the rest after the fighter's own | `assets/fighters/<name>/skins/<slug>/` | shop, battle pass | none: designed only, not shown or sold. Prompts: `docs/skins/` |
| Season banner art | 640 x 360 | `assets/ui/season_1.png` | battle pass header | none: a stage picture stands in |
