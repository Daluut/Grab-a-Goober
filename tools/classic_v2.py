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
# fighters whose victory row is played in another order, so the pose they END on (and hold on the CHARACTERS screen)
# is the strongest drawing: RIME finishes with the sword raised and a fist clenched, KODI with a glowing claw raised
# and the other claw out.
VICTORY = {
    "01_kodi": (4, 3, 2, 1, 0),
    "09_rime": (1, 2, 3, 0),
}
# fighters whose idle is made from one ready stance (sheet row, column) instead of their idle row. KODI's and RIME's
# sheets draw row 0 as a slow step (the legs change every frame), so in a fight they looked like they were walking
# by themselves. They hold their ready stance and breathe instead. (KAZE once breathed by sliding his whole upper body
# down over still legs, which split him at the waist; breathing now drops the least visible rows instead, see breathe.)
IDLE_FROM = {"01_kodi": (0, 0), "09_rime": (0, 0)}
BREATH = [0, 0, 1, 2, 1, 0]

# despeckle: a pixel that none of its 4 neighbours shares (the soft source drawings leave single-pixel grain after
# the palette is cut) takes the colour most of its 8 neighbours share, if that colour is close in brightness. Dark
# line pixels (eyes, brows, ink) differ a lot in brightness, so they stay.
SPECKLE_LUM = 34
SPECKLE_PASSES = 2


def despeckle(f, passes=SPECKLE_PASSES, lum=SPECKLE_LUM):
    from duel_fighters import OUTLINE
    g = f.copy()
    h, w = g.shape[:2]
    ol = (OUTLINE[0] << 16) | (OUTLINE[1] << 8) | OUTLINE[2]
    for _ in range(passes):
        m = g[..., 3] > 0
        key = (g[..., 0].astype(np.int64) << 16) | (g[..., 1].astype(np.int64) << 8) | g[..., 2]
        key[~m] = -1
        pad = np.pad(key, 1, constant_values=-2)
        n8 = np.stack([pad[1 + dy:h + 1 + dy, 1 + dx:w + 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx], -1)
        n4 = [pad[1 + dy:h + 1 + dy, 1 + dx:w + 1 + dx] for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))]
        alone = m & ~np.any([k == key for k in n4], 0) & (key != ol)
        for y, x in zip(*np.where(alone)):
            v = n8[y, x]
            v = v[(v >= 0) & (v != ol)]
            if len(v) == 0:
                continue
            vals, cnt = np.unique(v, return_counts=True)
            if cnt.max() < 3:
                continue
            k = vals[cnt.argmax()]
            c = np.array([(k >> 16) & 255, (k >> 8) & 255, k & 255])
            if abs(int(c.mean()) - int(g[y, x, :3].astype(int).mean())) <= lum:
                g[y, x, :3] = c
    return g

def breathe(f, d):
    """The breath of a held idle: the drawing sinks d px with the soles planted. The d rows dropped are the ones
    most like the rows above and below them (in the chest and belly, between the shoulders and the knees), so no
    seam shows; the head and shoulders move down together and the legs do not move."""
    f = f.copy()
    ys = np.where(f[..., 3].any(1))[0]
    top, h = ys.min(), ys.max() - ys.min()
    lo, hi = top + int(h * 0.3), top + int(h * 0.65)  # below the head and shoulders, above the knees
    rows = f.astype(np.int32)
    cost = {}
    for r in range(lo, hi):
        cost[r] = int(np.abs(rows[r - 1] - rows[r + 1]).sum() + np.abs(rows[r] - rows[r - 1]).sum())
    drop = []
    for r in sorted(cost, key=cost.get):
        if all(abs(r - q) > 3 for q in drop):  # spread out: no two dropped rows side by side
            drop.append(r)
        if len(drop) == d:
            break
    keep = [r for r in range(f.shape[0]) if r not in drop]
    body = f[keep[:ys.max() + 1 - len(drop)]]  # every row down to the soles, minus the dropped ones
    out = np.zeros_like(f)
    out[d:ys.max() + 1] = body[:ys.max() + 1 - d]
    out[ys.max() + 1:] = f[ys.max() + 1:]
    return out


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
    clean = dict(zip(keys, [despeckle(f) for f in pal]))
    # the floor row the drawings stand on in the sheet: the idle soles (airborne frames keep their height above it)
    base = int(np.median([np.where(clean[(0, c)][..., 3].any(1))[0].max() for c in range(6)]))
    out = os.path.join(DST, folder)
    os.makedirs(out, exist_ok=True)
    for name, (r, cols, snap) in MAP.items():
        breath = None
        if name == "victory" and folder in VICTORY:
            cols = VICTORY[folder]
        if name == "idleA" and folder in IDLE_FROM:
            r, cols, breath = IDLE_FROM[folder][0], [IDLE_FROM[folder][1]] * len(BREATH), BREATH
        strip = Image.new("RGBA", (FW * len(cols), FH), (0, 0, 0, 0))
        for i, c in enumerate(cols):
            f = clean[(r, c)]
            if breath and breath[i]:
                f = breathe(f, breath[i])
            ys = np.where(f[..., 3].any(1))[0]
            dy = FOOT - (ys.max() if snap else base)
            canvas = np.zeros((FH, FW, 4), np.uint8)
            y0, y1 = max(0, dy), min(FH, f.shape[0] + dy)
            canvas[y0:y1, :FW] = f[y0 - dy:y1 - dy, :FW]
            strip.paste(Image.fromarray(canvas, "RGBA"), (i * FW, 0))
        strip.save(os.path.join(out, name + ".png"))
    # keep anything else already in anims.json (the "_clean" background-pocket rules)
    path = os.path.join(out, "anims.json")
    meta = json.load(open(path)) if os.path.exists(path) else {}
    meta.update(TIMING)
    json.dump(meta, open(path, "w"), indent=1)
    return out


# the same poses in a fighter's newer, fuller colours ("_palette" in their import.json), beside their newer strips: NYX,
# whose violet and teal the 31-colour cut above had turned grey. The idle is not here (tools/idle_life.py).
AGAIN = {"walkA": "walk", "walkbackA": "walkback", "jump_start": "jump_start", "rise": "rise", "fall": "fall", "land": "land",
         "crouch_idle": "crouch_idle", "J1": "light_1", "J2": "light_2", "J3": "light_3", "block_hold": "block", "block_hit": "block_hit",
         "dodge_forward": "dash", "dodge_back": "dash_back", "hurt_light": "hurt_high", "hurt_heavy": "hurt_heavy",
         "knockdown": "knockdown", "victory": "victory", "defeat": "defeat"}


def again(folder):
    from scipy import ndimage
    from scipy.spatial import cKDTree
    from duel_pictures import lab
    who = folder.split("_", 1)[1]
    fix = json.load(open(os.path.join(ROOT, "assets", "duels", "source", "user", who, "import.json")))
    pal = np.array(fix["_palette"], int)
    tree, ink = cKDTree(lab(pal)), pal[pal.sum(1).argmin()]
    rows = cells(os.path.join(SRC, folder + ".webp"))
    clean = {}
    for r, cols, _ in [*MAP.values(), (0, range(6), True)]:
        for c in cols:
            f = np.array(rows[r][c]).astype(np.uint8)  # (as drawn: scale_rgba's push would wash the skin out)
            m = f[..., 3] > 127
            # the grey page showing between an arm and the body
            rgb = f[..., :3].astype(int)
            page, k = ndimage.label(m & (rgb.min(2) > 196) & (rgb.max(2) - rgb.min(2) < 10))
            for j in range(1, k + 1):
                if (page == j).sum() > 7 and np.where(page == j)[0].mean() > 66:  # (higher up it is the white of an eye)
                    m &= page != j
            f[..., 3] = np.where(m, 255, 0)
            warm = m & (rgb[..., 0] > rgb[..., 2] + 7) & (rgb.min(2) > 190)  # the lightest skin is skin, not white
            f[m, :3] = pal[tree.query(lab(f[..., :3][m]))[1]]
            if "_materials" in fix:
                f[warm, :3] = fix["_materials"]["skin"][1]
            f[m & ~ndimage.binary_erosion(m), :3] = ink
            f[~m] = 0
            clean[(r, c)] = despeckle(f)
    base = int(np.median([np.where(clean[(0, c)][..., 3].any(1))[0].max() for c in range(6)]))
    out = os.path.join(ROOT, "assets", "fighters", who)
    for name, short in AGAIN.items():
        r, cols, snap = MAP[name]
        strip = Image.new("RGBA", (FW * len(cols), FH), (0, 0, 0, 0))
        for i, c in enumerate(cols):
            f = clean[(r, c)]
            dy = FOOT - (np.where(f[..., 3].any(1))[0].max() if snap else base)
            canvas = np.zeros((FH, FW, 4), np.uint8)
            y0, y1 = max(0, dy), min(FH, f.shape[0] + dy)
            canvas[y0:y1, :FW] = f[y0 - dy:y1 - dy, :FW]
            for at, x0, y0, x1, y1, one, other in fix.get("_again", {}).get(short, []):  # (as "tint" in strip_import.py)
                if at == i + 1:
                    box = canvas[y0:y1 + 1, x0:x1 + 1]
                    was = box[..., :3].copy()
                    for a, b in zip(fix["_materials"][one], fix["_materials"][other]):
                        box[(box[..., 3] > 0) & (was == a).all(2), :3] = b
            strip.paste(Image.fromarray(canvas, "RGBA"), (i * FW, 0))
        strip.save(os.path.join(out, f"{who}_{short}.png"))
    return out


if __name__ == "__main__":
    if sys.argv[1:2] == ["--again"]:
        print("in full colour ->", again(sys.argv[2]))
        sys.exit()
    names = sys.argv[1:] or [f for f in FOLDERS if os.path.exists(os.path.join(SRC, f + ".webp"))]
    for n in names:
        print("classic ->", convert(n))
