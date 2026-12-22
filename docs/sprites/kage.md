# KAGE: strips to draw

Made by `tools/sprite_list.py`. Attach the fighter's idle strip to every prompt, so the character stays the same.
Save each one as `assets/fighters/kage/kage_<animation>.png` (one horizontal strip), then run `python3 tools/duel_fighters_v2.py`.

## Essentials first

## Later

### kage_run_stop.png

2 frames, 256 x 128. Used for: skidding to a stop. Victim sprite: -. Effect sheet: dust.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: run_stop, 2 frames. Poses: 1 heels dug in, leaning back; 2 half back to guard. Hair and cloth trail the movement.
```

### kage_hurt_air.png

4 frames, 512 x 128. Used for: hit in the air. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: hurt_air, 4 frames. Poses: 1 bent in half; 2 spinning; 3 upside down; 4 dropping back first. Hair and cloth trail the movement.
```

### kage_knockback.png

4 frames, 512 x 128. Used for: a heavy hit. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: knockback, 4 frames. Poses: 1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance. Hair and cloth trail the movement.
```

### kage_intro.png

8 frames, 1024 x 128. Used for: before round 1. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: intro, 8 frames. Poses: arrives in character, ends in the first idle frame. Hair and cloth trail the movement.
```

### kage_taunt.png

6 frames, 768 x 128. Used for: taunt. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: taunt, 6 frames. Poses: a short teasing gesture in character. Hair and cloth trail the movement.
```

### kage_timeover.png

4 frames, 512 x 128. Used for: losing on time. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: timeover, 4 frames. Poses: looks up at the clock, shoulders drop. Hair and cloth trail the movement.
```

## Cutscene art

- `kage_portrait_full.png`, 256 x 256
- `kage_portrait_hurt.png`, 256 x 256
- `kage_bust_ult.png`, 256 x 256
- `kage_eyes_closeup.png`, 256 x 64
- `kage_name_card.png`, 320 x 64
