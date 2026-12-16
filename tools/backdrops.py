"""Painted pixel-art parallax backdrops, one 1024 x 1024 image per theme.

Bands (all tile left-to-right without a seam):
  y   0-511  FAR     sky, sun / moon, clouds, distant mountain ranges            (opaque)
  y 512-767  MID     castle / great wall / rock spires on hills                   (transparent above the hills)
  y 768-895  NEAR    trees and bushes                                              (transparent above the trees)
  y 896-1023 GROUND  front face of the walkway: grass lip, path, dirt and stones  (opaque)
The game places each band on its own plane behind the 2D lane, so the camera gives real parallax.
Original art in a retro 16-bit style; themes are inspired by sunset castles, night castles, great walls and
rocky pinnacle mountains (see README). Run: python tools/backdrops.py  -> assets/backdrops/<theme>.png + preview
"""
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "backdrops")
W = 1024
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def C(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.uint8)

def wave(n, terms, seed):
    """seamless 1D noise over n pixels: integer-frequency sines with random phases"""
    rng = np.random.default_rng(seed)
    x = np.arange(n)
    out = np.zeros(n)
    for k, a in terms:
        out += a * np.sin(2 * np.pi * k * x / n + rng.uniform(0, 2 * np.pi))
    return out

class Band:
    def __init__(self, h):
        self.h = h
        self.rgb = np.zeros((h, W, 3), np.uint8)
        self.a = np.zeros((h, W), bool)

    def put(self, mask, col):
        self.rgb[mask] = col
        self.a |= mask

    def px(self, x, y, col):
        x %= W
        if 0 <= y < self.h:
            self.rgb[y, x] = col
            self.a[y, x] = True

    def rect(self, x0, y0, x1, y1, col):
        for x in range(x0, x1):
            for y in range(max(0, y0), min(self.h, y1)):
                self.px(x, y, col)

    def gradient(self, stops):
        """sky: colour stops [(y, hex)], banded with a 4x4 ordered dither between neighbours"""
        ys = np.arange(self.h)
        for y in ys:
            for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
                if y0 <= y <= y1:
                    t = (y - y0) / max(1, y1 - y0)
                    steps = 4
                    q = t * steps
                    lo = int(q)
                    fr = q - lo
                    a = C(c0).astype(float) + (C(c1).astype(float) - C(c0)) * (lo / steps)
                    b = C(c0).astype(float) + (C(c1).astype(float) - C(c0)) * (min(lo + 1, steps) / steps)
                    row = np.where((BAYER[y % 4][np.arange(W) % 4] < fr)[:, None], b, a)
                    self.rgb[y] = row.astype(np.uint8)
                    break
        self.a[:] = True

    def ridge(self, base, terms, seed, cols, lit_left=True, rim=None):
        """mountain range: silhouette from seamless noise; cols = (shadow, body, lit); lit slope faces the light"""
        hgt = base - wave(W, terms, seed)
        top = np.round(hgt).astype(int)
        slope = np.roll(hgt, -1) - np.roll(hgt, 1)
        for x in range(W):
            t = max(0, top[x])
            if t >= self.h:
                continue
            col = cols[1]
            lit = (slope[x] > 0.35) if lit_left else (slope[x] < -0.35)
            dark = (slope[x] < -0.35) if lit_left else (slope[x] > 0.35)
            self.rgb[t:, x] = cols[1]
            self.a[t:, x] = True
            depth = 14 + int(6 * math.sin(x * 0.11))
            if lit:
                self.rgb[t:t + depth, x] = cols[2]
            elif dark:
                self.rgb[t:t + depth * 2, x] = cols[0]
            if rim is not None:
                self.rgb[t, x] = rim
        return top

    def cloud(self, cx, cy, w, cols, seed):
        """flat-bottomed pixel cloud: stacked puffs, lit top edge, shade along the bottom"""
        rng = np.random.default_rng(seed)
        puffs = [(cx + rng.integers(-w // 2, w // 2), cy - rng.integers(0, 10), rng.integers(10, 22)) for _ in range(max(3, w // 18))]
        puffs.append((cx, cy, 14))
        mask = np.zeros((self.h, W), bool)
        yy, xx = np.mgrid[0:self.h, 0:W]
        for px_, py_, r in puffs:
            dx = (xx - px_ + W // 2) % W - W // 2
            mask |= (dx * dx / 1.6 + (yy - py_) ** 2 < r * r) & (yy <= cy + 4)
        mask[:, :] &= True
        self.rgb[mask] = cols[1]
        self.a |= mask
        lit = mask & ~np.roll(mask, 2, axis=0)
        self.rgb[lit] = cols[2]
        shade = mask & ~np.roll(mask, -3, axis=0)
        self.rgb[shade] = cols[0]

    def spire(self, x, base, top, w, cols, cap):
        """rocky pinnacle: tall rough column with vertical strata, a mossy cap and a lit side"""
        rng = np.random.default_rng(x * 7 + top)
        for y in range(top, base):
            t = (y - top) / max(1, base - top)
            half = int(w * (0.4 + 0.6 * t ** 0.7) / 2 + rng.integers(-2, 2) * (y % 5 == 0))
            for dx in range(-half, half + 1):
                c = cols[1]
                if dx > half - 3:
                    c = cols[0]
                elif dx < -half + 3:
                    c = cols[2]
                elif (dx + x // 3) % 6 == 0:
                    c = cols[0]
                self.px(x + dx, y, c)
        for dx in range(-w // 2 - 2, w // 2 + 3):          # moss cap with drips
            d = rng.integers(0, 6)
            for y in range(top - 3, top + 3 + d):
                self.px(x + dx, y, cap[1] if y < top + 1 else cap[0])
            self.px(x + dx, top - 4, cap[2]) if abs(dx) < w // 3 else None

def tree_round(b, x, ground, h, cols, trunk):
    r = h // 3
    b.rect(x - 2, ground - h // 2, x + 2, ground, trunk)
    yy, xx = np.mgrid[0:b.h, 0:W]
    for cx, cy, rr in ((x, ground - h + r, r), (x - r // 2, ground - h + r + r // 2, int(r * 0.8)), (x + r // 2, ground - h + r + r // 2, int(r * 0.8))):
        dx = (xx - cx + W // 2) % W - W // 2
        m = dx * dx + (yy - cy) ** 2 <= rr * rr
        b.put(m, cols[1])
        b.put(m & (dx * dx + (yy - cy + 3) ** 2 > rr * rr) & (dx < 0), cols[2])        # lit upper left rim
        b.put(m & (dx * dx + (yy - cy - 3) ** 2 > rr * rr), cols[0])                  # shade along the bottom

def tree_pine(b, x, ground, h, cols, trunk):
    b.rect(x - 1, ground - 6, x + 2, ground, trunk)
    for y in range(ground - h, ground - 4):
        t = (y - (ground - h)) / h
        half = int(1 + t * h * 0.32 * (0.75 + 0.25 * ((y - ground) % 7) / 6))
        for dx in range(-half, half + 1):
            c = cols[2] if dx < -half + 2 else (cols[0] if dx > half - 2 or (y - ground) % 7 == 6 else cols[1])
            b.px(x + dx, y, c)

def roof_cone(b, x, y, w, h, cols):
    for i in range(h):
        half = int(w / 2 * (i + 1) / h)
        for dx in range(-half, half + 1):
            b.px(x + dx, y - h + i, cols[2] if dx < 0 else cols[1])
        b.px(x + half, y - h + i, cols[0])

def tower(b, x, base, top, w, wall, roof, win):
    b.rect(x - w // 2, top, x + w // 2 + 1, base, wall[1])
    b.rect(x - w // 2, top, x - w // 2 + 2, base, wall[2])
    b.rect(x + w // 2 - 1, top, x + w // 2 + 1, base, wall[0])
    for y in range(top + 8, base - 6, 14):
        b.rect(x - 1, y, x + 2, y + 5, win)
    roof_cone(b, x, top, w + 6, int(w * 1.3), roof)
    b.rect(x, top - int(w * 1.3) - 8, x + 1, top - int(w * 1.3), wall[0])          # flag pole
    b.rect(x + 1, top - int(w * 1.3) - 8, x + 6, top - int(w * 1.3) - 5, roof[2])

def castle(b, x, base, wall, roof, win, scale=1.0):
    s = lambda v: int(v * scale)
    b.rect(x - s(60), base - s(46), x + s(60), base, wall[1])                     # curtain wall
    b.rect(x - s(60), base - s(46), x - s(56), base, wall[2])
    for cx in range(x - s(60), x + s(60), 8):                                      # crenellations
        b.rect(cx, base - s(52), cx + 4, base - s(46), wall[1])
    b.rect(x - s(24), base - s(96), x + s(24), base - s(46), wall[1])             # keep
    b.rect(x - s(24), base - s(96), x - s(20), base - s(46), wall[2])
    b.rect(x + s(20), base - s(96), x + s(24), base - s(46), wall[0])
    for cx in range(x - s(24), x + s(24), 8):
        b.rect(cx, base - s(102), cx + 4, base - s(96), wall[1])
    b.rect(x - 6, base - s(24), x + 6, base, wall[0])                              # gate
    for wx in (x - s(12), x + s(8)):
        b.rect(wx, base - s(80), wx + 4, base - s(72), win)
    tower(b, x - s(60), base, base - s(76), s(18), wall, roof, win)
    tower(b, x + s(60), base, base - s(70), s(18), wall, roof, win)
    tower(b, x, base - s(96), base - s(128), s(16), wall, roof, win)

def pagoda(b, x, base, wall, roof, win):
    """three-tier tower with curved eaves"""
    y = base
    for tier, w in enumerate((34, 28, 22)):
        h = 18
        b.rect(x - w // 2 + 4, y - h, x + w // 2 - 4, y, wall[1])
        b.rect(x - w // 2 + 4, y - h, x - w // 2 + 6, y, wall[2])
        b.rect(x - 2, y - h + 5, x + 2, y - 4, win)
        for i in range(6):                                                        # eave curving up at the tips
            half = w // 2 + 6 - i
            for dx in range(-half, half + 1):
                lift = 2 if abs(dx) > half - 3 else 0
                b.px(x + dx, y - h - i + (0 if i else 0) - lift * (i == 0), roof[2] if i < 2 else roof[1])
        b.rect(x - w // 2 - 6, y - h - 1, x + w // 2 + 7, y - h, roof[0])
        y -= h + 6
    b.rect(x - 1, y - 6, x + 1, y + 2, roof[0])

def great_wall(b, top_line, wall, cap, seed):
    rng = np.random.default_rng(seed)
    for x in range(W):
        t = top_line[x]
        for y in range(t, min(b.h, t + 26)):
            c = wall[1]
            if (y - t) % 7 == 0 or ((x + (y - t) // 7 * 4) % 12 == 0):
                c = wall[0]                                                       # mortar lines
            b.px(x, y, c)
        b.px(x, t, wall[2])
        if (x // 5) % 2 == 0:                                                     # crenellations
            for y in range(t - 5, t):
                b.px(x, y, cap if y == t - 5 else wall[1])
    for _ in range(0):
        rng.integers(0, W)

def bushes(b, ground, cols, seed, n=60):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:b.h, 0:W]
    for _ in range(n):
        cx, r = rng.integers(0, W), rng.integers(7, 15)
        dx = (xx - cx + W // 2) % W - W // 2
        m = (dx * dx * 0.7 + (yy - ground) ** 2 <= r * r) & (yy <= ground + 2)
        b.put(m, cols[1])
        b.put(m & ((dx * dx * 0.7 + (yy - ground + 3) ** 2) > r * r) & (dx < 2), cols[2])
    b.put(yy > ground, cols[0])

def ground(b, grass, dirt, stone, path=None, seed=1):
    rng = np.random.default_rng(seed)
    b.rgb[:] = dirt[1]
    b.a[:] = True
    for y in range(b.h):                                                          # strata bands
        if (y // 22) % 2 == 1:
            b.rgb[y, :] = dirt[0] if y > 70 else dirt[1]
    for _ in range(140):                                                          # pebbles and stones
        x, y, r = rng.integers(0, W), rng.integers(22, b.h), rng.integers(1, 5)
        for dx in range(-r, r + 1):
            for dy in range(-r // 2 - 1, r // 2 + 1):
                if dx * dx / (r * r + 0.1) + dy * dy / ((r // 2 + 1) ** 2) <= 1:
                    b.px(x + dx, y + dy, stone[1] if dy >= 0 else stone[2])
        b.px(x - r, y, stone[0])
    for _ in range(300):                                                          # dirt specks
        b.px(rng.integers(0, W), rng.integers(18, b.h), dirt[2] if rng.random() < 0.5 else dirt[0])
    top = 14
    if path is not None:                                                          # paved walkway
        for y in range(0, top):
            for x in range(W):
                c = path[1]
                if y in (0, 7) or (x + (y // 7) * 8) % 16 == 0:
                    c = path[0]
                elif y in (1, 8):
                    c = path[2]
                b.px(x, y, c)
        top = 16
    tufts = wave(W, [(41, 2.5), (97, 1.5), (13, 1.2)], seed)
    for x in range(W):                                                            # grass lip with hanging tufts
        t = top + int(abs(tufts[x]) + (3 if (x * 37 % 11) < 3 else 0))
        y0 = 0 if path is None else top - 3
        for y in range(y0, t):
            c = grass[1]
            if y == y0:
                c = grass[2]
            elif y >= t - 2:
                c = grass[0]
            b.px(x, y, c)

# ---------------------------------------------------------------- themes
def theme_dusk():
    far = Band(512)
    far.gradient([(0, "#2b1d4e"), (120, "#5b2c6f"), (230, "#b5436a"), (330, "#ee8a5a"), (420, "#ffd38a"), (511, "#ffe7b0")])
    yy, xx = np.mgrid[0:512, 0:W]
    sun = (xx - 700) ** 2 + (yy - 352) ** 2 <= 46 ** 2
    stripes = (yy > 352) & ((yy - 352) % 8 < 2 + (yy - 352) // 12)
    far.put(sun & ~stripes, C("#fff2c4"))
    for i, (cx, cy, w) in enumerate([(120, 150, 120), (380, 110, 90), (560, 200, 150), (860, 140, 110), (980, 250, 80), (250, 260, 100)]):
        far.cloud(cx, cy, w, (C("#b8507a"), C("#e87e86"), C("#ffc09a")), i)
    far.ridge(400, [(2, 30), (5, 18), (11, 7), (23, 3)], 3, (C("#6a3e7a"), C("#8a5288"), C("#b8709a")), rim=C("#ffb48a"))
    far.ridge(450, [(3, 24), (7, 12), (17, 5), (31, 2)], 4, (C("#4a2c60"), C("#5e3870"), C("#86508a")), rim=C("#ff9a7a"))
    mid = Band(256)
    hills = 200 - wave(W, [(1, 26), (3, 14), (7, 5)], 9)
    for x in range(W):
        t = int(hills[x])
        mid.rgb[t:, x] = C("#3c2a4e")
        mid.a[t:, x] = True
        mid.rgb[t:t + 3, x] = C("#c8687a")                                         # rim light from the sunset
    for sx, top, w in ((90, 70, 54), (160, 110, 40), (840, 60, 60), (920, 120, 42), (470, 140, 34)):
        mid.spire(sx, int(hills[sx]) + 10, top, w, (C("#2e2040"), C("#4a3058"), C("#8a4a6a")), (C("#2c4a3a"), C("#3e6a48"), C("#6a9a5a")))
    cx = 640
    castle(mid, cx, int(hills[cx]) + 4, (C("#3a2848"), C("#56406a"), C("#9a6a88")), (C("#5a1830"), C("#8a2840"), C("#c04a58")), C("#ffd27a"), 1.35)
    for x in range(0, W, 9):
        if abs(((x - cx + W // 2) % W) - W // 2) > 90:
            tree_pine(mid, x + (x * 13 % 5), int(hills[x % W]) + 8, 16 + (x * 7 % 10), (C("#22182e"), C("#2e2040"), C("#5a3450")), C("#1e1424"))
    near = Band(128)
    for i, x in enumerate(range(0, W, 46)):
        x2 = x + (i * 17 % 20)
        if i % 3 == 0:
            tree_pine(near, x2, 112, 70 + i % 4 * 6, (C("#1e3a2a"), C("#2c5236"), C("#7a8a4a")), C("#3a2418"))
        else:
            tree_round(near, x2, 112, 58 + i % 5 * 6, (C("#2a4a30"), C("#3e6a3a"), C("#b8a050")), C("#3a2418"))
    bushes(near, 116, (C("#1e3424"), C("#30542e"), C("#9a8e48")), 5)
    gnd = Band(128)
    ground(gnd, (C("#3e7a32"), C("#5aa83e"), C("#a6dc6a")), (C("#5a3822"), C("#7a4e2e"), C("#96643a")), (C("#5a5048"), C("#8a7c6c"), C("#b8a894")), seed=11)
    return far, mid, near, gnd

def theme_night():
    far = Band(512)
    far.gradient([(0, "#070a1e"), (160, "#0f1834"), (300, "#1c2c52"), (420, "#2e4870"), (511, "#466a8a")])
    rng = np.random.default_rng(7)
    for _ in range(260):
        x, y = rng.integers(0, W), rng.integers(0, 330)
        far.px(x, y, C("#ffffff") if rng.random() < 0.3 else C("#9ab0e0"))
        if rng.random() < 0.06:
            for d in (-1, 1):
                far.px(x + d, y, C("#9ab0e0")); far.px(x, y + d, C("#9ab0e0"))
    yy, xx = np.mgrid[0:512, 0:W]
    moon = (xx - 260) ** 2 + (yy - 130) ** 2 <= 44 ** 2
    far.put(moon, C("#f2f0d8"))
    far.put(moon & ((xx - 272) ** 2 + (yy - 118) ** 2 <= 44 ** 2) & ~((xx - 276) ** 2 + (yy - 114) ** 2 <= 40 ** 2), C("#c8c6ae"))
    for cx, cy, r in ((248, 122, 8), (276, 148, 6), (240, 150, 4)):
        far.put(((xx - cx) ** 2 + (yy - cy) ** 2 <= r * r) & moon, C("#d8d6bc"))
    for i, (cx, cy, w) in enumerate([(520, 200, 140), (820, 160, 110), (120, 240, 100)]):
        far.cloud(cx, cy, w, (C("#1a2444"), C("#26345a"), C("#3c5080")), 20 + i)
    far.ridge(380, [(2, 34), (6, 20), (13, 8), (27, 3)], 13, (C("#121c36"), C("#1a2844"), C("#2a3e62")), lit_left=False, rim=C("#5a7aa8"))
    far.ridge(440, [(3, 26), (8, 12), (19, 5)], 14, (C("#0c1428"), C("#111c34"), C("#1c2c4a")), lit_left=False)
    m = yy > 470
    far.rgb[m] = (far.rgb[m] * 0.5 + C("#5a7090") * 0.5).astype(np.uint8)         # low mist
    mid = Band(256)
    hills = 205 - wave(W, [(1, 30), (2, 12), (5, 6)], 19)
    for x in range(W):
        t = int(hills[x])
        mid.rgb[t:, x] = C("#0e1626")
        mid.a[t:, x] = True
        mid.rgb[t, x] = C("#3a5070")
    crag = 300
    for y in range(110, 230):                                                     # castle crag
        half = int(30 + (y - 110) * 0.55)
        for dx in range(-half, half + 1):
            mid.px(crag + dx, y, C("#1a2236") if dx > -half + 3 else C("#3a4a66"))
    castle(mid, crag, 112, (C("#101828"), C("#1c2638"), C("#3a4a66")), (C("#14182a"), C("#24304a"), C("#40506e")), C("#ffd25a"), 0.9)
    for sx, top, w in ((620, 70, 54), (700, 120, 40), (900, 90, 50), (60, 110, 46)):
        mid.spire(sx, int(hills[sx]) + 10, top, w, (C("#0c1222"), C("#162034"), C("#2e4262")), (C("#0e2220"), C("#163428"), C("#2a5040")))
    for x in range(0, W, 8):
        if abs(x - crag) > 70:
            tree_pine(mid, x + (x * 13 % 5), int(hills[x % W]) + 8, 18 + (x * 7 % 12), (C("#070c16"), C("#0c1422"), C("#1e2e44")), C("#080a12"))
    near = Band(128)
    for i, x in enumerate(range(0, W, 38)):
        tree_pine(near, x + (i * 17 % 16), 114, 74 + i % 5 * 8, (C("#08140e"), C("#102418"), C("#2a4a4a")), C("#140e0c"))
    bushes(near, 116, (C("#08120c"), C("#122218"), C("#2e4a48")), 25)
    for _ in range(40):                                                           # fireflies
        near.px(rng.integers(0, W), rng.integers(40, 110), C("#e8ff8a"))
    gnd = Band(128)
    ground(gnd, (C("#1e4a3a"), C("#2e6a4a"), C("#5aa07a")), (C("#2a2230"), C("#3a3040"), C("#4a3e52")), (C("#3a3a4a"), C("#5a5a70"), C("#7a7a92")), seed=21)
    return far, mid, near, gnd

def theme_wall():
    far = Band(512)
    far.gradient([(0, "#2a5ab8"), (180, "#4a86d8"), (320, "#86b8ec"), (430, "#c8e2f6"), (511, "#e6f2fa")])
    for i, (cx, cy, w) in enumerate([(100, 120, 140), (420, 90, 100), (640, 180, 160), (900, 110, 120), (300, 230, 90)]):
        far.cloud(cx, cy, w, (C("#a8c4e4"), C("#e4f0fa"), C("#ffffff")), 40 + i)
    top = far.ridge(360, [(2, 50), (5, 26), (11, 10), (23, 4)], 31, (C("#6a8aac"), C("#8aa8c8"), C("#b4cce2")))
    for x in range(W):                                                            # snow caps
        t = top[x]
        if t < 330:
            far.rgb[t:t + max(2, (330 - t) // 3), x] = C("#f4f8fc")
    far.ridge(430, [(3, 30), (7, 14), (17, 6)], 32, (C("#4a7a76"), C("#5e9488"), C("#86b49a")))
    mid = Band(256)
    hills = 190 - wave(W, [(1, 34), (2, 16), (5, 6)], 41)
    for x in range(W):
        t = int(hills[x])
        mid.rgb[t:, x] = C("#4a8a4a")
        mid.a[t:, x] = True
        mid.rgb[t:t + 2, x] = C("#7ab85a")
        mid.rgb[t + 2:t + 30, x] = C("#5a9a4e") if (x // 3) % 2 else C("#4a8a4a")
    great_wall(mid, np.round(hills - 22).astype(int), (C("#8a7a68"), C("#b8a68c"), C("#dccaa8")), C("#6a5a4a"), 3)
    for x in (110, 420, 760):
        pagoda(mid, x, int(hills[x]) - 20, (C("#7a2a22"), C("#b8443a"), C("#e06a50")), (C("#1e3a3a"), C("#2e5a52"), C("#4a8a72")), C("#ffd27a"))
    for sx, tp, w in ((260, 60, 50), (560, 90, 42), (930, 70, 54)):
        mid.spire(sx, int(hills[sx]) + 6, tp, w, (C("#5a6a6a"), C("#7a8a86"), C("#a8b4aa")), (C("#2e6a3a"), C("#4a8a4a"), C("#7ab85a")))
    near = Band(128)
    for i, x in enumerate(range(0, W, 52)):
        x2 = x + (i * 17 % 20)
        if i % 2:
            tree_pine(near, x2, 112, 66 + i % 4 * 8, (C("#1e4a2e"), C("#2e6a3a"), C("#6aa04e")), C("#4a2e1e"))
        else:
            tree_round(near, x2, 112, 60 + i % 5 * 5, (C("#2e5a2e"), C("#4a8a3e"), C("#9ad06a")), C("#4a2e1e"))
    bushes(near, 116, (C("#24482a"), C("#3a7a36"), C("#8ac85a")), 45)
    gnd = Band(128)
    ground(gnd, (C("#3a7a2e"), C("#5aa83e"), C("#9ad86a")), (C("#5a4030"), C("#76563e"), C("#946e4e")), (C("#5a5a5a"), C("#8a8a86"), C("#b4b4ac")),
           path=(C("#7a6a58"), C("#a8967c"), C("#ccbc9e")), seed=51)
    return far, mid, near, gnd

THEMES = {"Dusk": theme_dusk, "Night": theme_night, "Wall": theme_wall}

def main():
    os.makedirs(OUT, exist_ok=True)
    previews = []
    for name, fn in THEMES.items():
        bands = fn()
        img = np.zeros((1024, W, 4), np.uint8)
        y = 0
        for b in bands:
            img[y:y + b.h, :, :3] = b.rgb
            img[y:y + b.h, :, 3] = np.where(b.a, 255, 0)
            y += b.h
        im = Image.fromarray(img, "RGBA")
        im.save(os.path.join(OUT, name.lower() + ".png"))
        # preview: the bands stacked like the game shows them (1.5 tiles wide)
        far, mid, near, gnd = [Image.fromarray(np.dstack([b.rgb, np.where(b.a, 255, 0).astype(np.uint8)]), "RGBA") for b in bands]
        pv = Image.new("RGBA", (1536, 620))
        for x in (0, 1024):
            pv.alpha_composite(far.crop((0, 0, min(1024, 1536 - x), 512)), (x, 0))
        for x in (0, 1024):
            pv.alpha_composite(mid.crop((0, 0, min(1024, 1536 - x), 256)), (x, 280))
        for x in (0, 1024):
            pv.alpha_composite(near.crop((0, 0, min(1024, 1536 - x), 128)), (x, 440))
        for x in (0, 1024):
            pv.alpha_composite(gnd.crop((0, 0, min(1024, 1536 - x), 128)), (x, 540))
        previews.append(pv.crop((0, 0, 1536, 620)))
        print(name, "ok")
    sheet = Image.new("RGBA", (1536, 620 * len(previews)))
    for i, pv in enumerate(previews):
        sheet.alpha_composite(pv, (0, i * 620))
    sheet.save(os.path.join(OUT, "preview.png"))

if __name__ == "__main__":
    main()
