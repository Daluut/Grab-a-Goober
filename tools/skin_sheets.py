"""PIXEL CLASH character skins: palette swaps of each fighter's own v2 sheets (original art, same drawings).

A skin recolours the costume, hair and gear of a fighter (hue turned, saturation and brightness scaled) and keeps
skin tones, the black outline and the near-greys. The frames, the layout and the sheet count stay exactly the
fighter's own, so a skin is only another image id in the same place: DuelSheet2.lua is unchanged.

Source: assets/duels/v2/fighter_NN_K.png        (tools/duel_fighters_v2.py)
Output: assets/duels/v2/skins/<SkinId>_K.png    one per sheet of the fighter
        assets/duels/v2/skins/_preview.png       every skin next to its fighter, idle frame, 2x
Then:   upload each <SkinId>_K.png and paste its id into duels/shared/Cosmetics.lua (the skin's Sheets list). A
        skin whose ids are 0 is not sold and not shown anywhere.

The skin list (ids, names, colour changes) lives in duels/shared/Cosmetics.lua; this tool reads the Recolor
numbers from there so the game and the art can never disagree.

Run:  python tools/skin_sheets.py
"""
import os
import re

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V2 = os.path.join(ROOT, "assets", "duels", "v2")
OUT = os.path.join(V2, "skins")
LUA = os.path.join(ROOT, "duels", "shared", "Cosmetics.lua")
FW = 128


def skins():
    """Every { Id = "Skin...", Kind = "Skin", Fighter = n, ..., Recolor = { hue, sat, val } } line in Cosmetics.lua."""
    out = []
    for line in open(LUA, encoding="utf-8"):
        if 'Kind = "Skin"' not in line:
            continue
        sid = re.search(r'Id = "(\w+)"', line).group(1)
        fighter = int(re.search(r"Fighter = (\d+)", line).group(1))
        rc = re.search(r"Recolor = \{ ([-\d., ]+) \}", line)
        dyes = re.search(r'Dye = "([^"]+)"', line)
        nums = [dyes.group(1)] if dyes else [float(x) for x in rc.group(1).split(",")]
        out.append((sid, fighter, *nums))
    return out


def recolor(arr, hue, sat=1.0, val=1.0, tint_hue=0.0, tint=0.0):
    a = arr.astype(np.float32) / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a[..., :3].max(-1), a[..., :3].min(-1)
    d = mx - mn
    v = mx
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    safe = np.maximum(d, 1e-6)
    rc, gc, bc = (mx - r) / safe, (mx - g) / safe, (mx - b) / safe
    h = np.where(r == mx, bc - gc, np.where(g == mx, 2 + rc - bc, 4 + gc - rc))
    h = np.where(d > 1e-6, (h / 6) % 1, 0)
    deg = h * 360
    # faces and hands keep their tone (warm, and the pale pinkish skins too)
    skin = (((deg > 8) & (deg < 48)) | (deg > 335) | (deg <= 8)) & (s > 0.06) & (s < 0.62) & (v > 0.55) & ~((s > 0.35) & ((deg > 335) | (deg <= 8)))
    ink = v < 0.16  # the outline and the darkest shading
    grey = s < 0.14  # steel, white cloth, eyes: kept, so a skin reads as the same fighter
    change = (arr[..., 3] > 0) & ~skin & ~ink & ~grey
    nh, ns, nv = (h + hue / 360) % 1, np.clip(s * sat, 0, 1), np.clip(v * val, 0, 1)
    i = np.floor(nh * 6).astype(int) % 6
    f = nh * 6 - np.floor(nh * 6)
    p, q, t = nv * (1 - ns), nv * (1 - ns * f), nv * (1 - ns * (1 - f))
    R = np.choose(i, [nv, q, p, p, t, nv])
    G = np.choose(i, [t, nv, nv, q, p, p])
    B = np.choose(i, [p, p, t, nv, nv, q])
    rgb = (np.stack([R, G, B], -1) * 255 + 0.5).astype(np.uint8)
    out = arr.copy()
    out[..., :3] = np.where(change[..., None], rgb, arr[..., :3])
    if tint > 0:  # steel and cloth greys take a little of a colour (armour that is mostly grey)
        gm = (arr[..., 3] > 0) & grey & ~ink & (v > 0.2)
        th = np.full_like(v, (tint_hue / 360) % 1)
        i2 = np.floor(th * 6).astype(int) % 6
        f2 = th * 6 - np.floor(th * 6)
        ts = np.full_like(v, tint)
        p2, q2, t2 = v * (1 - ts), v * (1 - ts * f2), v * (1 - ts * (1 - f2))
        R2 = np.choose(i2, [v, q2, p2, p2, t2, v])
        G2 = np.choose(i2, [t2, v, v, q2, p2, p2])
        B2 = np.choose(i2, [p2, p2, t2, v, v, q2])
        rgb2 = (np.stack([R2, G2, B2], -1) * 255 + 0.5).astype(np.uint8)
        out[..., :3] = np.where(gm[..., None], rgb2, out[..., :3])
    return out


def dye(arr, rules):
    """Two or three clean dyes instead of a hue turn (the season skins). rules: "210-270:C22F3C:1.4, grey:3A3440:1.1":
    every pixel whose own hue (0-360, or grey) is in the range takes that colour, keeping its own light and dark."""
    a = arr.astype(np.float32) / 255
    mx, mn = a[..., :3].max(-1), a[..., :3].min(-1)
    d = mx - mn
    s = np.where(mx > 0, d / np.maximum(mx, 1e-6), 0)
    safe = np.maximum(d, 1e-6)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(r == mx, (g - b) / safe, np.where(g == mx, 2 + (b - r) / safe, 4 + (r - g) / safe)) * 60 % 360
    face = (((h > 8) & (h < 48)) | (h > 335) | (h <= 8)) & (s > 0.06) & (s < 0.62) & (mx > 0.55) & ~((s > 0.35) & ((h > 335) | (h <= 8)))
    free = (arr[..., 3] > 0) & (mx >= 0.13)
    out = arr.copy()
    for rule in rules.split(","):
        span, col, gain = rule.strip().split(":")
        keep_face = not span.endswith("!")  # "20-50!" dyes skin-like tones too (blond hair, tan cloth)
        span = span.rstrip("!")
        if span == "grey":
            m = free & (s < 0.14)
        else:
            lo, hi = (float(x) for x in span.split("-"))
            m = free & (s >= 0.14) & ((h >= lo) & (h < hi) if lo < hi else (h >= lo) | (h < hi))
        if keep_face:
            m &= ~face
        c = np.array([int(col[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
        v = np.clip(mx * float(gain), 0, 1.35)[..., None]
        new = np.where(v <= 0.8, c * v / 0.8, c + (1 - c) * np.clip((v - 0.8) / 0.55, 0, 1) * 0.6)
        out[..., :3] = np.where(m[..., None], (np.clip(new, 0, 1) * 255 + 0.5).astype(np.uint8), out[..., :3])
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for sid, n, *rc in skins():
        k = 1
        first = None
        while True:
            src = os.path.join(V2, f"fighter_{n:02d}_{k}.png")
            if not os.path.exists(src):
                break
            sheet = np.array(Image.open(src).convert("RGBA"))
            done = dye(sheet, rc[0]) if isinstance(rc[0], str) else recolor(sheet, *rc)
            Image.fromarray(done).save(os.path.join(OUT, f"{sid}_{k}.png"))
            if first is None:
                first = (sheet[:FW, :FW], done[:FW, :FW])
            k += 1
        if first is None:
            print(f"{sid}: no sheet for fighter {n} - skipped")
            continue
        rows.append(np.concatenate(first, 1))
        print(f"{sid}: {k - 1} sheet(s)")
    if rows:
        cols = 4
        h = (len(rows) + cols - 1) // cols
        grid = np.zeros((h * FW, cols * FW * 2, 4), np.uint8)
        grid[...] = (42, 40, 62, 255)
        for i, r in enumerate(rows):
            y, x = (i // cols) * FW, (i % cols) * FW * 2
            m = r[..., 3:] > 0
            grid[y:y + FW, x:x + FW * 2] = np.where(m, r, grid[y:y + FW, x:x + FW * 2])
        img = Image.fromarray(grid)
        img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(os.path.join(OUT, "_preview.png"))


if __name__ == "__main__":
    main()
