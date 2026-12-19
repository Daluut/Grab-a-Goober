"""The CLASSIC fighter art, sharp: the user's original 8 x 8 animation sheets (assets/duels/source/sheets/NN_name.webp)
turned into v2 strips at their own size, with no shrinking.

The old in-game frames (tools/duel_fighters.py) shrank each 128 px drawing to 62 px with a box filter, which is
why they looked soft. Here every drawing keeps its own pixels: background removed (sheet_cut.cells), the colours
pushed a little (as before), one palette per fighter (MAX - 1 colours, no dithering) and a 1-pixel dark outline.
Alpha is hard (0 or 255). Then each frame is placed on the v2 grid (128 x 128, soles on row 120) and written as
one strip per animation into assets/duels/source/v2/NN_name/, ready for tools/duel_fighters_v2.py to pack.

Mapping of the sheet rows to v2 animations (the rest borrow, see BORROW in duel_fighters_v2.py):
  idle -> idleA, walk -> walkA (and walkbackA, reversed), jump -> jump_start / rise / fall / land,
  strike -> J1 (quick: wind-up, impact, recover), J2 (the full swing), J3 (slower, held impact),
  block -> block_hold / block_hit, dodge -> dodge_forward (and dodge_back, reversed),
  hurt -> hurt_light / hurt_heavy, knockback -> knockdown, victory, defeat.
Run:  python tools/classic_v2.py [01_kaze ...]     then   python tools/duel_fighters_v2.py
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sheet_cut import cells  # noqa: E402
from duel_fighters import palettize, scale_rgba  # noqa: E402
from duel_fighters_v2 import FOLDERS, FOOT, FW, FH, MAX_COLOURS  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "duels", "source", "sheets")
DST = os.path.join(ROOT, "assets", "duels", "source", "v2")

# v2 name -> (sheet row, columns, snap the soles to the floor row)
MAP = {
    "idleA": (0, range(0, 6), True),
    "walkA": (1, range(0, 8), True),
    "walkbackA": (1, range(7, -1, -1), True),
    "jump_start": (2, (0, 1), True),
    "rise": (2, (2, 3), False),
    "fall": (2, (4, 5), False),
    "land": (2, (6, 7), True),
    "crouch_idle": (2, (0,), True),
    "J1": (3, (1, 2, 3, 5), True),
    "J2": (3, (0, 1, 2, 3, 4, 5), True),
    "J3": (3, (0, 1, 2, 2, 3, 4, 5), True),
    "block_hold": (4, (1,), True),
    "block_hit": (4, (2, 1), True),
    "dodge_forward": (4, (3, 4, 5, 6), True),
    "dodge_back": (4, (6, 5, 4, 3), True),
    "hurt_light": (5, (0, 1), True),
    "hurt_heavy": (5, (0, 1, 2), True),
    "knockdown": (5, (3, 4, 5, 6), False),
    "victory": (6, range(0, 6), True),
    "defeat": (7, range(0, 4), False),
}
# fighters whose idle row is drawn facing the camera: their idle is made from a side-on ready stance (sheet row,
# column) instead, breathing by sinking the upper body a pixel (BREATH, one entry per frame), so they face the enemy
IDLE_FROM = {"01_kaze": (3, 0)}
BREATH = [0, 0, 1, 2, 1, 0]

# timing (fps and impact) so each hit of the string reads differently: J1 fast, J2 normal, J3 heavy with a hold
TIMING = {
    "J1": {"durations": [0.04, 0.05, 0.07, 0.07], "impact": 2},
    "J2": {"durations": [0.05, 0.05, 0.05, 0.08, 0.08, 0.07], "impact": 3},
    "J3": {"durations": [0.07, 0.07, 0.05, 0.09, 0.09, 0.08, 0.08], "impact": 4},
}


def convert(folder):
    path = os.path.join(SRC, folder + ".webp")
    rows = cells(path)
    used = {(r, c) for r, cols, _ in MAP.values() for c in cols}
    if folder in IDLE_FROM:
        used.add(IDLE_FROM[folder])
    raw = {k: scale_rgba(rows[k[0]][k[1]], 1.0, sharpen=0) for k in sorted(used)}
    keys = list(raw)
    pal = palettize([raw[k] for k in keys], MAX_COLOURS - 1)  # + the outline colour
    clean = dict(zip(keys, pal))
    # the floor row the drawings stand on in the sheet: the idle soles (airborne frames keep their height above it)
    base = int(np.median([np.where(clean[(0, c)][..., 3].any(1))[0].max() for c in range(6)]))
    out = os.path.join(DST, folder)
    os.makedirs(out, exist_ok=True)
    for name, (r, cols, snap) in MAP.items():
        breath = None
        if name == "idleA" and folder in IDLE_FROM:
            r, cols, breath = IDLE_FROM[folder][0], [IDLE_FROM[folder][1]] * len(BREATH), BREATH
        strip = Image.new("RGBA", (FW * len(cols), FH), (0, 0, 0, 0))
        for i, c in enumerate(cols):
            f = clean[(r, c)]
            if breath and breath[i]:
                f = f.copy()
                ys = np.where(f[..., 3].any(1))[0]
                waist = ys.min() + int((ys.max() - ys.min()) * 0.55)  # legs stay planted, the rest sinks
                d = breath[i]
                f[ys.min() + d:waist + 1] = f[ys.min():waist + 1 - d].copy()
                f[ys.min():ys.min() + d] = 0
            ys = np.where(f[..., 3].any(1))[0]
            dy = FOOT - (ys.max() if snap else base)
            canvas = np.zeros((FH, FW, 4), np.uint8)
            y0, y1 = max(0, dy), min(FH, f.shape[0] + dy)
            canvas[y0:y1, :FW] = f[y0 - dy:y1 - dy, :FW]
            strip.paste(Image.fromarray(canvas, "RGBA"), (i * FW, 0))
        strip.save(os.path.join(out, name + ".png"))
    json.dump(TIMING, open(os.path.join(out, "anims.json"), "w"), indent=1)
    return out


if __name__ == "__main__":
    names = sys.argv[1:] or [f for f in FOLDERS if os.path.exists(os.path.join(SRC, f + ".webp"))]
    for n in names:
        print("classic ->", convert(n))
