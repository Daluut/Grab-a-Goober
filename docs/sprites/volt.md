# VOLT: strips to draw

Made by `tools/sprite_list.py`. Attach the fighter's idle strip to every prompt, so the character stays the same.
Save each one as `assets/fighters/volt/volt_<animation>.png` (one horizontal strip), then run `python3 tools/duel_fighters_v2.py`.

## Essentials first

## Later

### volt_intro.png

8 frames, 1024 x 128. Used for: before round 1. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: intro, 8 frames. Poses: arrives in character, ends in the first idle frame. Hair and cloth trail the movement.
```

### volt_taunt.png

6 frames, 768 x 128. Used for: taunt. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: taunt, 6 frames. Poses: a short teasing gesture in character. Hair and cloth trail the movement.
```

### volt_timeover.png

4 frames, 512 x 128. Used for: losing on time. Victim sprite: -. Effect sheet: -.

```text
Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or anti-aliasing. One horizontal strip: timeover, 4 frames. Poses: looks up at the clock, shoulders drop. Hair and cloth trail the movement.
```

## Cutscene art

- `volt_portrait_full.png`, 256 x 256
- `volt_portrait_hurt.png`, 256 x 256
- `volt_bust_ult.png`, 256 x 256
- `volt_eyes_closeup.png`, 256 x 64
- `volt_name_card.png`, 320 x 64
