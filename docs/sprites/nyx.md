# NYX: strips to draw

Made by `tools/sprite_list.py`. Attach the fighter's idle strip to every prompt, so the character stays the same.
Save each one as `assets/fighters/nyx/nyx_<animation>.png` (one horizontal strip), then run `python3 tools/duel_fighters_v2.py`.

## Essentials first

### nyx_grab_miss.png

4 frames, 512 x 128. Used for: GRAB: missed (long and open). Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_miss, 4 frames. Poses: 1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself. Hair and cloth trail the movement.
```

### nyx_grab_connect.png

3 frames, 384 x 128. Used for: GRAB: caught (the freeze). Victim sprite: the victim plays grabbed. Effect sheet: flash.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_connect, 3 frames. Poses: 1 zaps a hand onto the victim's chest; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands. Hair and cloth trail the movement.
```

### nyx_grab_throw.png

8 frames, 1024 x 128. Used for: GRAB: the throw. Victim sprite: the victim plays grabbed, then thrown. Effect sheet: impact.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: grab_throw, 8 frames. Poses: 1 to 4: a static pulse throws them off; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

## Later

### nyx_ability_1.png

8 frames, 1024 x 128. Used for: ability 1. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ability_1, 8 frames. Poses: 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: points two fingers and fires a pulse. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### nyx_ability_2.png

8 frames, 1024 x 128. Used for: ability 2. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ability_2, 8 frames. Poses: 1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: blinks up and back leaving a static mine. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### nyx_ult_start.png

6 frames, 768 x 128. Used for: ultimate: start. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_start, 6 frames. Poses: power gathering, ending in the pose just before: gloves overload, looping copies of the same punch, one final blast. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### nyx_ult_loop.png

8 frames, 1024 x 128. Used for: ultimate: the hits (loops). Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_loop, 8 frames. Poses: the middle of: gloves overload, looping copies of the same punch, one final blast. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### nyx_ult_end.png

6 frames, 768 x 128. Used for: ultimate: last blow and hold. Victim sprite: -. Effect sheet: yes, its own.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: ult_end, 6 frames. Poses: the last moment of: gloves overload, looping copies of the same punch, one final blast. Frame 2 is the impact. Wind-up, one exaggerated impact pose, follow-through; hair and cloth trail the movement.
```

### nyx_intro.png

8 frames, 1024 x 128. Used for: before round 1. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: intro, 8 frames. Poses: arrives in character, ends in the first idle frame. Hair and cloth trail the movement.
```

### nyx_taunt.png

6 frames, 768 x 128. Used for: taunt. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: taunt, 6 frames. Poses: a short teasing gesture in character. Hair and cloth trail the movement.
```

### nyx_timeover.png

4 frames, 512 x 128. Used for: losing on time. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: timeover, 4 frames. Poses: looks up at the clock, shoulders drop. Hair and cloth trail the movement.
```

## Cutscene art

- `nyx_portrait_full.png`, 256 x 256
- `nyx_portrait_hurt.png`, 256 x 256
- `nyx_bust_ult.png`, 256 x 256
- `nyx_eyes_closeup.png`, 256 x 64
- `nyx_name_card.png`, 320 x 64
