"""A new fighter drawn from another fighter's frames in new colours.

HOKU (slot 1 since C55) took KAZE's place on the roster. KAZE's frames stay where they are
(assets/duels/source/sheets/01_kaze.webp -> assets/duels/source/v2/01_kaze/); this reads those strips and writes
HOKU's into assets/duels/source/v2/01_hoku/: the warm, saturated colours (hair, headband, cloak, trousers, staff)
turn round the colour wheel to teal and blue; skin, the olive tunic, wraps, metal and the outline keep theirs.
A pixel joins the recolour if most of its neighbours did, so stray warm grain inside the hair goes too; then each
colour is decided once for the whole fighter (by most of its pixels), so the palette stays as small as the source's.

Run:  python tools/classic_v2.py 01_kaze   then   python tools/recolour_fighter.py   then   python tools/duel_fighters_v2.py
"""
import colorsys
import os
import shutil

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V2 = os.path.join(ROOT, "assets", "duels", "source", "v2")

# new folder -> (frames it is drawn from, hue turn (0-1), saturation scale)
RECOLOURS = {"01_hoku": ("01_kaze", 0.5, 0.85)}
SPREAD = 3     # passes of the neighbour rule
NEED = 5       # of 8 neighbours already recoloured


def hsv(img):
    rgb = img[..., :3].astype(float) / 255
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def select(img):
    a = img[..., 3] > 0
    h, s, v = hsv(img)
    warm = (h < 0.12) | (h > 0.95)
    skin = (v > 0.62) & (s < 0.58)
    sel = a & warm & (s >= 0.5) & ~skin
    cand = a & warm & (s >= 0.3)
    for _ in range(SPREAD):
        p = np.pad(sel, 1)
        cnt = sum(p[1 + dy:p.shape[0] - 1 + dy, 1 + dx:p.shape[1] - 1 + dx].astype(int)
                  for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)
        sel = sel | (cand & (cnt >= NEED))
    return a, sel


def key(img):
    return (img[..., 0].astype(np.int64) << 16) | (img[..., 1].astype(np.int64) << 8) | img[..., 2]


def new_colour(k, turn, sat):
    r, g, b = (k >> 16) & 255, (k >> 8) & 255, k & 255
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    rr, gg, bb = colorsys.hsv_to_rgb((h + turn) % 1, min(1, s * sat), v)
    return int(rr * 255 + 0.5), int(gg * 255 + 0.5), int(bb * 255 + 0.5)


def main():
    for dst, (src, turn, sat) in RECOLOURS.items():
        sdir, ddir = os.path.join(V2, src), os.path.join(V2, dst)
        os.makedirs(ddir, exist_ok=True)
        pngs = [f for f in sorted(os.listdir(sdir)) if f.endswith(".png")]
        imgs = {f: np.array(Image.open(os.path.join(sdir, f)).convert("RGBA")) for f in pngs}
        votes = {}
        for img in imgs.values():
            a, sel = select(img)
            k = key(img)
            for kk, ss in zip(k[a].tolist(), sel[a].tolist()):
                v = votes.setdefault(kk, [0, 0])
                v[ss] += 1
        turned = {kk: new_colour(kk, turn, sat) for kk, (no, yes) in votes.items() if yes > no}
        tones = list(turned.values())
        for f, img in imgs.items():
            out = img.copy()
            k = key(img)
            for kk, c in turned.items():
                m = (k == kk) & (img[..., 3] > 0)
                out[m, :3] = c
            # grain: a pixel inside the recoloured parts whose colour mostly stays (an orange fleck in the hair)
            # takes the turned colour closest in brightness, so no new colour is added
            _, sel = select(img)
            lone = sel & ~np.isin(k, list(turned))
            for y, x in zip(*np.nonzero(lone)):
                lum = img[y, x, :3].astype(int).sum()
                out[y, x, :3] = min(tones, key=lambda c: abs(sum(c) - lum))
            Image.fromarray(out).save(os.path.join(ddir, f))
        for f in os.listdir(sdir):
            if f.endswith(".json"):
                shutil.copy(os.path.join(sdir, f), os.path.join(ddir, f))
        print(f"{dst}: drawn from {src}, {len(turned)} of {len(votes)} colours turned")


if __name__ == "__main__":
    main()
