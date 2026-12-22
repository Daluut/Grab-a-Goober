# GRIMHOLD: strips to draw

Made by `tools/sprite_list.py`. Attach the fighter's idle strip to every prompt, so the character stays the same.
Save each one as `assets/fighters/grimhold/grimhold_<animation>.png` (one horizontal strip), then run `python3 tools/duel_fighters_v2.py`.

## Essentials first

### grimhold_run.png

8 frames, 1024 x 128. Used for: running (double-tap). Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: run, 8 frames. Poses: as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back. Hair and cloth trail the movement.
```

### grimhold_turn.png

2 frames, 256 x 128. Used for: turning round. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: turn, 2 frames. Poses: 1 body side-on, weight back; 2 facing the viewer, feet crossing. Hair and cloth trail the movement.
```

### grimhold_apex.png

2 frames, 256 x 128. Used for: top of the jump. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: apex, 2 frames. Poses: 1 knees tucked, cloth floating; 2 same, hair a pixel higher. Hair and cloth trail the movement.
```

### grimhold_crouch_down.png

2 frames, 256 x 128. Used for: going into a crouch. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: crouch_down, 2 frames. Poses: 1 half down; 2 fully down. Hair and cloth trail the movement.
```

### grimhold_crouch_block.png

2 frames, 256 x 128. Used for: low guard. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: crouch_block, 2 frames. Poses: 1 crouched, guard across the shins; 2 same, pushed. Hair and cloth trail the movement.
```

### grimhold_hurt_low.png

3 frames, 384 x 128. Used for: hit in the legs or crouching. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: hurt_low, 3 frames. Poses: 1 folded over the belly; 2 knee buckling; 3 recovering. Hair and cloth trail the movement.
```

### grimhold_getup.png

4 frames, 512 x 128. Used for: getting up. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: getup, 4 frames. Poses: 1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard. Hair and cloth trail the movement.
```

### grimhold_heavy.png

8 frames, 1024 x 128. Used for: HEAVY. Victim sprite: -. Effect sheet: slash or impact.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: heavy, 8 frames. Poses: 1 to 3 wind-up: heaves the hammer overhead and drops it; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_grab_start.png

4 frames, 512 x 128. Used for: GRAB: reaching. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_start, 4 frames. Poses: 1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing. Hair and cloth trail the movement.
```

### grimhold_grab_miss.png

4 frames, 512 x 128. Used for: GRAB: missed (long and open). Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_miss, 4 frames. Poses: 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself. Hair and cloth trail the movement.
```

### grimhold_grab_connect.png

3 frames, 384 x 128. Used for: GRAB: caught (the freeze). Victim sprite: the victim plays grabbed. Effect sheet: flash.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_connect, 3 frames. Poses: 1 grabs with one huge hand; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands. Hair and cloth trail the movement.
```

### grimhold_grab_throw.png

8 frames, 1024 x 128. Used for: GRAB: the throw. Victim sprite: the victim plays grabbed, then thrown. Effect sheet: impact.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_throw, 8 frames. Poses: 1 to 4: swings the victim round and drops them like iron; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_grabbed.png

3 frames, 384 x 128. Used for: being held by anyone. Victim sprite: this IS the victim sprite. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grabbed, 3 frames. Poses: 1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it. Hair and cloth trail the movement.
```

### grimhold_thrown.png

5 frames, 640 x 128. Used for: being thrown by anyone. Victim sprite: this IS the victim sprite. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: thrown, 5 frames. Poses: 1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back. Hair and cloth trail the movement.
```

## Later

### grimhold_run_stop.png

2 frames, 256 x 128. Used for: skidding to a stop. Victim sprite: -. Effect sheet: dust.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: run_stop, 2 frames. Poses: 1 heels dug in, leaning back; 2 half back to guard. Hair and cloth trail the movement.
```

### grimhold_hurt_air.png

4 frames, 512 x 128. Used for: hit in the air. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: hurt_air, 4 frames. Poses: 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first. Hair and cloth trail the movement.
```

### grimhold_knockback.png

4 frames, 512 x 128. Used for: a heavy hit. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: knockback, 4 frames. Poses: 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance. Hair and cloth trail the movement.
```

### grimhold_launcher.png

7 frames, 896 x 128. Used for: W + HEAVY. Victim sprite: -. Effect sheet: slash up.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: launcher, 7 frames. Poses: 1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_low.png

5 frames, 640 x 128. Used for: S + LIGHT. Victim sprite: -. Effect sheet: impact.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: low, 5 frames. Poses: 1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_sweep.png

7 frames, 896 x 128. Used for: S + HEAVY. Victim sprite: -. Effect sheet: slash low.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: sweep, 7 frames. Poses: 1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_air_light.png

5 frames, 640 x 128. Used for: LIGHT in the air. Victim sprite: -. Effect sheet: slash.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: air_light, 5 frames. Poses: 1 tucked; 2 smear; 3 IMPACT: a short hammer bump, aimed down and forward; 4 back in; 5 falling pose. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_air_heavy.png

6 frames, 768 x 128. Used for: HEAVY in the air. Victim sprite: -. Effect sheet: slash down.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: air_heavy, 6 frames. Poses: 1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_dash_attack.png

6 frames, 768 x 128. Used for: DASH + LIGHT. Victim sprite: -. Effect sheet: trail.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: dash_attack, 6 frames. Poses: 1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_ability_1.png

8 frames, 1024 x 128. Used for: ability 1. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ability_1, 8 frames. Poses: 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: hits the floor: a shockwave rolls out. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_ability_2.png

8 frames, 1024 x 128. Used for: ability 2. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ability_2, 8 frames. Poses: 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: leaps and falls hammer first. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_ult_start.png

6 frames, 768 x 128. Used for: ultimate: start. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_start, 6 frames. Poses: power gathering, ending in the pose just before: pounds the floor again and again, one last huge blow. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_ult_loop.png

8 frames, 1024 x 128. Used for: ultimate: the hits (loops). Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_loop, 8 frames. Poses: the middle of: pounds the floor again and again, one last huge blow. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_ult_end.png

6 frames, 768 x 128. Used for: ultimate: last blow and hold. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_end, 6 frames. Poses: the last moment of: pounds the floor again and again, one last huge blow. Frame 2 is the impact. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### grimhold_intro.png

8 frames, 1024 x 128. Used for: before round 1. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: intro, 8 frames. Poses: arrives in character, ends in the first idle frame. Hair and cloth trail the movement.
```

### grimhold_taunt.png

6 frames, 768 x 128. Used for: taunt. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: taunt, 6 frames. Poses: a short teasing gesture in character. Hair and cloth trail the movement.
```

### grimhold_timeover.png

4 frames, 512 x 128. Used for: losing on time. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: timeover, 4 frames. Poses: looks up at the clock, shoulders drop. Hair and cloth trail the movement.
```

## Cutscene art

- `grimhold_portrait_full.png`, 256 x 256
- `grimhold_portrait_hurt.png`, 256 x 256
- `grimhold_bust_ult.png`, 256 x 256
- `grimhold_eyes_closeup.png`, 256 x 64
- `grimhold_name_card.png`, 320 x 64
