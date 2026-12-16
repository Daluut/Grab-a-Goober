"""Main-menu scene: an original night terrace above a lantern-lit city (pixel art, 512 x 288 native, shown 2x).

Output assets/ui/menu_scene.png (1024 x 1024):
  y   0-575  the scene (2x), opaque. The character stands on the stone ledge on the right (ground at 82 % height).
  y 576-703  a band of thin night clouds / mist (2x, transparent) that the game drifts slowly across the sky
The game adds the animation on top: drifting mist, falling petals and rain, flickering lanterns and a blinking
tower light, at the positions printed by this script (also in Config.UIArt).
Run: python tools/menu_art.py
"""
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui")
W, H = 512, 288
GROUND = 236
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def C(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)

img = np.zeros((H, W, 3))
yy, xx = np.mgrid[0:H, 0:W]
rng = np.random.default_rng(12)

def px(x, y, c):
    if 0 <= x < W and 0 <= y < H:
        img[y, x] = c

def rect(x0, y0, x1, y1, c):
    img[max(0, y0):max(0, min(H, y1)), max(0, x0):max(0, min(W, x1))] = c

# ---- sky: indigo to dusky magenta at the horizon, banded with an ordered dither
stops = [(0, "#0b0a1a"), (70, "#17143a"), (140, "#2c1d58"), (190, "#5a2a6e"), (230, "#8a3a72")]
for y in range(H):
    for (y0, c0), (y1, c1) in zip(stops, stops[1:] + [(H, stops[-1][1])]):
        if y0 <= y < y1 or y == H - 1:
            t = (y - y0) / max(1, y1 - y0)
            q = t * 5
            lo, fr = int(q), q - int(q)
            a = C(c0) + (C(c1) - C(c0)) * lo / 5
            b = C(c0) + (C(c1) - C(c0)) * min(lo + 1, 5) / 5
            img[y] = np.where((BAYER[y % 4][np.arange(W) % 4] < fr)[:, None], b, a)
            break
# stars
for _ in range(170):
    x, y = rng.integers(0, W), rng.integers(0, 150)
    px(x, y, C("#ffffff") if rng.random() < 0.25 else C("#8a86c8"))
# moon with a soft halo ring (two dithered rings, no blur)
mx, my, mr = 330, 70, 26
d = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
halo1 = (d < mr + 14) & (d >= mr) & ((xx + yy) % 2 == 0)
halo2 = (d < mr + 26) & (d >= mr + 14) & ((xx % 2 == 0) & (yy % 2 == 0))
img[halo1] = img[halo1] * 0.6 + C("#7a5aa8") * 0.4
img[halo2] = img[halo2] * 0.8 + C("#5a3e8a") * 0.2
moon = d < mr
img[moon] = C("#f4ecd8")
img[moon & (np.sqrt((xx - mx - 7) ** 2 + (yy - my + 5) ** 2) > mr - 2) & (xx > mx)] = C("#d6c8b4")
for cx, cy, r in ((mx - 8, my - 6, 5), (mx + 6, my + 9, 4), (mx - 12, my + 8, 3), (mx + 10, my - 10, 2)):
    img[(np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) < r) & moon] = C("#e2d6c0")

# ---- distant mountains
def ridge(base, amp, seed, col, rim=None):
    r = np.random.default_rng(seed)
    ph = r.uniform(0, 6.28, 4)
    top = base - (amp * (0.5 * np.sin(np.arange(W) * 2 * np.pi * 2 / W + ph[0]) + 0.3 * np.sin(np.arange(W) * 2 * np.pi * 5 / W + ph[1])
                         + 0.2 * np.sin(np.arange(W) * 2 * np.pi * 11 / W + ph[2]))).astype(int)
    for x in range(W):
        img[top[x]:, x] = col
        if rim is not None:
            img[top[x], x] = rim
    return top
ridge(186, 34, 1, C("#2a1c4a"), C("#5a3a7a"))
ridge(200, 22, 2, C("#1e1538"))

# ---- the city: towers and pagoda roofs with lit windows
def building(x0, w, top, col, roof=None):
    rect(x0, top, x0 + w, GROUND + 10, col)
    rect(x0, top, x0 + 1, GROUND + 10, col * 1.25)
    for wy in range(top + 4, GROUND, 6):
        for wx in range(x0 + 2, x0 + w - 2, 4):
            r = rng.random()
            if r < 0.32:
                px(wx, wy, C("#ffd27a") if r < 0.22 else C("#7ae8ff"))
                if r < 0.1:
                    px(wx + 1, wy, C("#ffb04a"))
    if roof == "pagoda":
        for i in range(3):
            half = w // 2 + 4 - i * 3
            cx = x0 + w // 2
            ry = top - i * 7
            for dx in range(-half, half + 1):
                lift = 1 if abs(dx) > half - 2 else 0
                px(cx + dx, ry - lift, C("#3a2450"))
                px(cx + dx, ry + 1, C("#120c22"))
            rect(cx - half + 4, ry - 6, cx + half - 3, ry, col)
    elif roof == "antenna":
        rect(x0 + w // 2, top - 16, x0 + w // 2 + 1, top, col * 1.2)
cityc = C("#120d26")
xs = 0
lights = []
while xs < W:
    w = int(rng.integers(12, 30))
    top = int(rng.integers(150, 205))
    kind = "pagoda" if rng.random() < 0.18 else ("antenna" if rng.random() < 0.2 else None)
    building(xs, w, top, cityc * (0.85 + rng.random() * 0.3), kind)
    if kind == "antenna":
        lights.append((xs + w // 2, top - 17))
    xs += w + int(rng.integers(-2, 3))
# low mist over the city
mist = (yy > 205) & (yy < 232)
img[mist] = img[mist] * 0.7 + C("#4a2e6a") * 0.3

# ---- foreground: stone terrace across the bottom, the ledge on the right
rect(0, GROUND, W, H, C("#0c0a16"))
for x in range(0, W):                                                   # paving stone top edge
    px(x, GROUND, C("#3a3058") if x % 18 else C("#1a1630"))
    px(x, GROUND + 1, C("#262040"))
for y in range(GROUND + 2, H, 9):
    for x in range((y // 9) % 2 * 12, W, 24):
        rect(x, y, x + 1, y + 9, C("#06050c"))
    rect(0, y, W, y + 1, C("#06050c"))
# railing behind the ledge, right half
for x in range(250, W, 14):
    rect(x, GROUND - 22, x + 3, GROUND, C("#1e1832"))
    rect(x, GROUND - 22, x + 1, GROUND, C("#3a2e5a"))
rect(244, GROUND - 25, W, GROUND - 21, C("#2a2244"))
rect(244, GROUND - 25, W, GROUND - 24, C("#5a4a86"))

# stone lantern (toro) on the right
lx = 470
rect(lx - 4, GROUND - 6, lx + 5, GROUND, C("#2e2a44"))                 # base
rect(lx - 2, GROUND - 18, lx + 3, GROUND - 6, C("#3a3456"))            # post
rect(lx - 7, GROUND - 30, lx + 8, GROUND - 18, C("#2e2a44"))           # fire box
rect(lx - 3, GROUND - 27, lx + 4, GROUND - 21, C("#ffcf6a"))           # the light
rect(lx - 2, GROUND - 26, lx + 3, GROUND - 22, C("#fff2b0"))
for i in range(6):                                                      # roof
    rect(lx - 11 + i, GROUND - 31 - i, lx + 12 - i, GROUND - 30 - i, C("#4a4270") if i < 2 else C("#3a3456"))
lanterns = [(lx, GROUND - 24, 10)]

# cherry branch hanging in from the top right, with blossoms
def branch(pts, w):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n):
            t = i / max(1, n - 1)
            x, y = int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t))
            for k in range(w):
                px(x, y + k, C("#1a0e1c"))
branch([(W, 18), (470, 26), (430, 22), (400, 34), (372, 30)], 3)
branch([(452, 24), (436, 44), (424, 52)], 2)
branch([(410, 30), (396, 14), (384, 10)], 2)
for _ in range(150):
    t = rng.random()
    cx, cy = (372 + (W - 372) * rng.random(), 6 + 50 * rng.random())
    if rng.random() < 0.7 and 10 + (cx - 372) * 0.05 < cy:
        r = int(rng.integers(1, 3))
        for dx in range(-r, r + 1):
            for dy in range(-r, r + 1):
                if dx * dx + dy * dy <= r * r:
                    px(int(cx) + dx, int(cy) + dy, C("#ff9ac8") if dy < 0 else C("#d86aa0"))
        px(int(cx), int(cy), C("#ffd2e6"))

# string of paper lanterns across the top left-centre
sx0, sx1, sy = 120, 300, 30
for x in range(sx0, sx1):
    y = int(sy + 14 * math.sin(math.pi * (x - sx0) / (sx1 - sx0)))
    px(x, y, C("#0a0812"))
for i, x in enumerate(range(sx0 + 18, sx1 - 10, 30)):
    y = int(sy + 14 * math.sin(math.pi * (x - sx0) / (sx1 - sx0))) + 2
    col = C("#ff5a4a") if i % 2 == 0 else C("#ffb04a")
    rect(x - 4, y + 1, x + 5, y + 11, col)
    rect(x - 3, y + 2, x + 4, y + 10, col * 0.7 + C("#ffffff") * 0.3)
    rect(x - 4, y, x + 5, y + 1, C("#1a1020"))
    rect(x - 4, y + 11, x + 5, y + 12, C("#1a1020"))
    lanterns.append((x, y + 6, 7))

# left vignette: darken the left third so the menu text reads cleanly (dithered steps)
for x in range(W):
    f = max(0.0, 1 - x / 240)
    if f <= 0:
        continue
    for y in range(H):
        k = f * 0.55 + (0.06 if BAYER[y % 4][x % 4] < f else 0)
        img[y, x] = img[y, x] * (1 - k) + C("#08070f") * k

scene = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").resize((W * 2, H * 2), Image.NEAREST)

# ---- mist band (transparent): long thin cloud streaks
band = np.zeros((64, W, 4), np.uint8)
r2 = np.random.default_rng(5)
for _ in range(9):
    cx, cy, ln = r2.integers(0, W), r2.integers(10, 54), r2.integers(40, 120)
    for x in range(cx, cx + ln):
        th = int(3 * math.sin(math.pi * (x - cx) / ln)) + 1
        for y in range(cy - th, cy + 1):
            band[y, x % W] = (122, 92, 170, 150 if y > cy - th else 210)
mist = Image.fromarray(band, "RGBA").resize((W * 2, 128), Image.NEAREST)

os.makedirs(OUT, exist_ok=True)
sheet = Image.new("RGBA", (1024, 1024))
sheet.paste(scene.convert("RGBA"), (0, 0))
sheet.alpha_composite(mist, (0, 576))
sheet.save(os.path.join(OUT, "menu_scene.png"))
scene.save(os.path.join(OUT, "menu_scene_preview.png"))
print("ground", GROUND / H)
print("lanterns", [(round(x / W, 4), round(y / H, 4), r) for x, y, r in lanterns])
print("lights", [(round(x / W, 4), round(y / H, 4)) for x, y in lights[:4]])
