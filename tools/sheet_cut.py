"""Shared cutting for the user's 8 x 8 animation sheets (assets/duels/source/sheets/NN_name.webp).
cells(path) -> list of rows, each a list of 128 x 128 RGBA cut-outs (background removed)."""
import numpy as np
from PIL import Image
from scipy import ndimage

CELL = 128
ROW_COUNTS = [6, 8, 8, 6, 7, 7, 6, 4]  # idle, walk, jump, strike, block+dodge, hurt+knockback, victory, defeat


def cells(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(int)
    border = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    bg = np.median(border, 0)
    rows = []
    for r, n in enumerate(ROW_COUNTS):
        row = []
        for c in range(n):
            cell = a[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL]
            d = np.abs(cell - bg).sum(2)
            fg = d > 36
            lab, nl = ndimage.label(fg)
            keep = np.zeros_like(fg)
            if nl:
                sizes = ndimage.sum(fg, lab, range(1, nl + 1))
                for i, s in enumerate(sizes, 1):
                    if s >= max(12, sizes.max() * 0.004):
                        keep |= lab == i
                keep = (ndimage.binary_fill_holes(keep) & (d > 14)) | keep
            out = np.zeros((CELL, CELL, 4), np.uint8)
            out[..., :3] = cell
            out[..., 3] = keep * 255
            row.append(out)
        rows.append(row)
    return rows


def bbox(rgba):
    ys, xs = np.where(rgba[..., 3] > 0)
    if not len(ys):
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
