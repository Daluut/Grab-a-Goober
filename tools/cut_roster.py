"""Cut the roster out of the user's two character sheets and make each fighter's two sizes.

Sources (the user's own drawings): assets/duels/source/roster_sheet_a.webp and roster_sheet_b.webp,
6 x 3 grids on a cream background. ROSTER below lists which cells are in the game, in roster order.
For each fighter:
  assets/duels/source/roster/NN_game.png   ~62 px tall: the in-game sprite, same pixel size as the arena
  assets/duels/source/roster/NN_show.png   ~112 px tall: the detailed select / menu showcase art
The drawings are softly scaled, so each is box-filtered down to its size, given a clean colour palette (no
dithering) and a hard alpha edge, and its outer edge darkened into a pixel outline.
Run: python tools/cut_roster.py   (then python tools/duel_fighters.py)
Needs numpy, pillow and scipy.
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "duels", "source")
OUT = os.path.join(SRC, "roster")
SHEETS = {"a": "roster_sheet_a.webp", "b": "roster_sheet_b.webp"}
# (sheet, row, column) for each fighter, in roster order
ROSTER = [("a", 0, 0), ("a", 0, 1), ("a", 0, 5), ("a", 1, 0), ("a", 1, 4),
          ("b", 0, 2), ("b", 0, 4), ("b", 1, 1), ("b", 1, 2), ("b", 1, 3), ("b", 1, 5),
          ("b", 2, 0), ("b", 2, 1), ("b", 2, 2), ("b", 2, 3), ("b", 2, 4), ("b", 2, 5)]
BG = np.array([240, 236, 224])
REF_H = 230  # a typical figure's height in the sheets, so every fighter keeps their relative size
GAME_H, SHOW_H = 62, 112


def cut(a, r, c):
    h, w = a.shape[:2]
    cw, ch = w / 6, h / 3
    cell = a[int(r * ch):int((r + 1) * ch), int(c * cw):int((c + 1) * cw)]
    d = np.abs(cell - BG).sum(2)
    fg = ndimage.binary_opening(d > 40, iterations=1)
    lab, nl = ndimage.label(fg)
    sizes = ndimage.sum(fg, lab, range(1, nl + 1))
    keep = np.zeros_like(fg)
    for i, s in enumerate(sizes, 1):
        if s > sizes.max() * 0.01:
            keep |= lab == i
    keep = (ndimage.binary_fill_holes(keep) & (d > 18)) | keep
    ys, xs = np.where(keep)
    rgba = np.zeros(cell.shape[:2] + (4,), np.uint8)
    rgba[..., :3] = cell
    rgba[..., 3] = keep * 255
    return Image.fromarray(rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")


def shrink(im, h, colors):
    w = max(1, round(im.width * h / im.height))
    a = np.asarray(im).astype(float)
    al = a[..., 3:4] / 255
    pre = np.concatenate([a[..., :3] * al, al * 255], 2).astype(np.uint8)
    small = np.asarray(Image.fromarray(pre, "RGBA").resize((w, h), Image.BOX)).astype(float)
    alpha = small[..., 3] / 255
    rgb = np.where(alpha[..., None] > 0, small[..., :3] / np.maximum(alpha[..., None], 1e-3), 0)
    mask = alpha > 0.5
    vis = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    q = np.asarray(vis.quantize(colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB"))
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = q
    out[..., 3] = mask * 255
    inner = np.roll(mask, 1, 0) & np.roll(mask, -1, 0) & np.roll(mask, 1, 1) & np.roll(mask, -1, 1)
    edge = mask & ~inner & (out[..., :3].astype(float).mean(2) > 70)
    out[edge, :3] = (out[edge, :3] * 0.35).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    imgs = {k: np.asarray(Image.open(os.path.join(SRC, f)).convert("RGB")).astype(int) for k, f in SHEETS.items()}
    for old in os.listdir(OUT):
        os.remove(os.path.join(OUT, old))
    for n, (k, r, c) in enumerate(ROSTER, 1):
        raw = cut(imgs[k], r, c)
        shrink(raw, round(GAME_H * raw.height / REF_H), 40).save(os.path.join(OUT, "%02d_game.png" % n))
        shrink(raw, round(SHOW_H * raw.height / REF_H), 64).save(os.path.join(OUT, "%02d_show.png" % n))
        print(n, k, r, c, raw.size)


if __name__ == "__main__":
    main()
