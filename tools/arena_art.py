"""Anime Duels arena: "Lantern Shrine" - a stone shrine courtyard under a crimson-horizon moon.

Native 16-bit resolution, drawn at the SAME pixel size as the fighters (0.1 stud per pixel in game), so
characters and background share one pixel grid. The screen shows about 432 x 243 of these pixels.

Output assets/duels/arena.png (1024 x 512), one upload:
  SKY    x 0-575    y   0-255   opaque     sky, moon, mountains, distant pagoda
  MID    x 0-575    y 256-447   alpha      torii gate, stone lanterns, trees, fence (bottom row = platform back edge)
  FLOOR  x 0-575    y 448-511   opaque     the fighting platform: tile top (feet at row 9) + stone front face
  CLOUD  x 576-1023 y   0-39    alpha      wispy clouds the game drifts across the sky
  FOG    x 576-1023 y  40-63    alpha      low mist the game drifts along the back of the platform
and assets/duels/arena_preview.png (the composed screen at 3x, with the fighter standing on it).
Rects and light positions are printed; they live in duels/shared/DuelConfig.lua.
Run: python tools/arena_art.py
"""
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "duels")
W = 576
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
rng = np.random.default_rng(31)


def C(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)] + [255], float)


class Canvas:
    def __init__(s, w, h, fill=None):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4))
        if fill is not None:
            s.a[:] = C(fill)

    def px(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h:
            s.a[y, x] = C(c) if isinstance(c, str) else c

    def rect(s, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(max(0, x0)), int(max(0, y0)), int(min(s.w, x1)), int(min(s.h, y1))
        if x1 > x0 and y1 > y0:
            s.a[y0:y1, x0:x1] = C(c) if isinstance(c, str) else c

    def hline(s, x0, x1, y, c):
        s.rect(x0, y, x1, y + 1, c)


def dgrad(cv, y0, y1, c0, c1, steps=5, x0=0, x1=None):
    """vertical gradient as hard bands with an ordered dither between them (no smooth blending)"""
    x1 = cv.w if x1 is None else x1
    a, b = C(c0), C(c1)
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0) * steps
        lo, fr = int(t), t - int(t)
        ca = a + (b - a) * lo / steps
        cb = a + (b - a) * min(lo + 1, steps) / steps
        xs = np.arange(x0, x1)
        m = BAYER[y % 4][xs % 4] < fr
        cv.a[y, x0:x1] = np.where(m[:, None], cb, ca)


def ridge(cv, base, amp, seed, col, rim, freq=1.0, top=None):
    r = np.random.default_rng(seed)
    ph = r.random(4) * 6.28
    hs = []
    for x in range(cv.w):
        h = base - amp * (0.55 * math.sin(x * 0.011 * freq + ph[0]) + 0.3 * math.sin(x * 0.029 * freq + ph[1])
                          + 0.15 * math.sin(x * 0.071 * freq + ph[2]))
        hs.append(int(h))
    for x, h in enumerate(hs):
        cv.rect(x, h, x + 1, top if top else cv.h, col)
        # moon-side rim light on slopes facing up-right
        if rim is not None and x > 0 and hs[x - 1] > h:
            cv.px(x, h, rim)
        elif rim is not None and x > 0 and hs[x - 1] == h and (x % 3 == 0):
            cv.px(x, h, rim)
    return hs


# ===================================================================== SKY
sky = Canvas(W, 256)
dgrad(sky, 0, 70, "#0b0a1e", "#1a1642", 4)
dgrad(sky, 70, 130, "#1a1642", "#38215e", 4)
dgrad(sky, 130, 175, "#38215e", "#7a2c62", 4)
dgrad(sky, 175, 205, "#7a2c62", "#c2455a", 3)
dgrad(sky, 205, 256, "#c2455a", "#e8744e", 3)
yy, xx = np.mgrid[0:256, 0:W]
for _ in range(220):
    x, y = rng.integers(0, W), rng.integers(0, 120)
    sky.px(x, y, "#ffffff" if rng.random() < 0.2 else ("#9a94d8" if rng.random() < 0.6 else "#5e58a0"))
for _ in range(10):  # a few 'plus' stars
    x, y = rng.integers(10, W - 10), rng.integers(6, 90)
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        sky.px(x + dx, y + dy, "#ffffff" if (dx, dy) == (0, 0) else "#8a84cc")
# moon: halo rings (dithered), disc with a 3-tone shade and craters
mx, my, mr = 404, 64, 30
d = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
for r0, r1, col, pat in ((mr, mr + 10, "#6a4a9a", 1), (mr + 10, mr + 22, "#4e3684", 2), (mr + 22, mr + 34, "#3a2870", 3)):
    m = (d >= r0) & (d < r1)
    if pat == 1:
        m &= (xx + yy) % 2 == 0
    elif pat == 2:
        m &= (xx % 2 == 0) & (yy % 2 == 0)
    else:
        m &= (xx % 4 == 0) & (yy % 2 == 0)
    sky.a[m] = C(col)
disc = d < mr
sky.a[disc] = C("#f6eed8")
sky.a[disc & ((xx - mx) + (yy - my) * 0.4 < -mr * 0.55)] = C("#fffaf0")
sky.a[disc & ((xx - mx) - (yy - my) * 0.3 > mr * 0.45)] = C("#dcd0b8")
sky.a[disc & ((xx - mx) - (yy - my) * 0.3 > mr * 0.72)] = C("#bfb19a")
for cx, cy, cr in ((-9, -6, 5), (7, 8, 6), (10, -12, 3), (-4, 14, 3), (-15, 6, 2)):
    dc = np.sqrt((xx - mx - cx) ** 2 + (yy - my - cy) ** 2)
    sky.a[disc & (dc < cr)] = C("#d8ccb2")
    sky.a[disc & (dc < cr) & (dc >= cr - 1) & ((yy - my - cy) > 0)] = C("#fff8e8")
# cloud streaks across the moon (static, the drifting ones come from the CLOUD strip)
for (x0, x1, y, col) in ((340, 470, 70, "#2a1d52"), (360, 430, 73, "#2a1d52"), (300, 380, 88, "#3a2766"),
                         (420, 520, 96, "#3a2766"), (60, 200, 110, "#2c1f56"), (90, 170, 113, "#2c1f56")):
    sky.hline(x0, x1, y, col)
    sky.hline(x0 + 6, x1 - 6, y + 1, col)
    sky.hline(x0 + 4, x1 - 10, y - 1, "#8a5aa4" if y < 100 else "#5a3c86")
# far mountains (2 ranges with mist between)
ridge(sky, 168, 34, 3, C("#3c2462"), C("#7e4c96"), 0.8)
dgrad(sky, 172, 200, "#4a2862", "#7a3460", 2)  # mist in the valley (overwrites below ridge line)
ridge(sky, 186, 26, 7, C("#2a1a48"), C("#6a3c84"), 1.3)
# distant pagoda on the right hill: tiers with lit windows
px0, base = 486, 168
for i, (w, h) in enumerate(((34, 10), (28, 9), (22, 8), (16, 8))):
    y = base - sum(hh for _, hh in ((34, 10), (28, 9), (22, 8), (16, 8))[:i + 1])
    sky.rect(px0 - w // 2 + 3, y + 3, px0 + w // 2 - 3, y + h, "#1e1236")
    sky.rect(px0 - w // 2 - 2, y + 1, px0 + w // 2 + 2, y + 3, "#160c2a")  # roof
    sky.px(px0 - w // 2 - 3, y, "#160c2a")
    sky.px(px0 + w // 2 + 2, y, "#160c2a")
    for wx in range(px0 - w // 2 + 6, px0 + w // 2 - 5, 4):
        sky.rect(wx, y + 5, wx + 2, y + 7, "#ffb25a" if rng.random() < 0.7 else "#c4663a")
sky.rect(px0, base - 40, px0 + 1, base - 35, "#160c2a")  # spire
sky.px(px0, base - 41, "#ff4a5a")
# near treeline silhouette closing the bottom of the sky behind the shrine
hs = ridge(sky, 214, 10, 11, C("#170e2c"), None, 4.0)
for x in range(0, W, 7):  # pine tips
    h = hs[x]
    for k in range(5):
        sky.rect(x - k // 2, h - 8 + k * 2, x + 1 + k // 2, h - 6 + k * 2, "#170e2c")
sky.rect(0, 222, W, 256, "#170e2c")

# ===================================================================== MID (transparent)
mid = Canvas(W, 192)
MB = 191  # bottom row = the back edge of the platform

VER = ["#3e0c18", "#6e1624", "#a8262c", "#d8413a", "#f2724a"]  # vermilion ramp dark -> light
STONE = ["#1a1730", "#2a2646", "#3d3860", "#565080", "#7c76a6"]
INK = "#0c0a16"


def pillar(cx, top, bot, w):
    mid.rect(cx - w // 2 - 1, top, cx + w // 2 + 1, bot, INK)
    mid.rect(cx - w // 2, top, cx + w // 2, bot, VER[2])
    mid.rect(cx - w // 2, top, cx - w // 2 + 2, bot, VER[3])  # moonlit left edge
    mid.rect(cx - w // 2, top, cx - w // 2 + 1, bot, VER[4])
    mid.rect(cx + w // 2 - 3, top, cx + w // 2, bot, VER[1])  # shade
    for y in range(top + 6, bot, 9):  # wood grain flecks
        mid.px(cx - 1, y, VER[1])
        mid.px(cx + 1, y + 4, VER[3])
    # black base sleeve
    mid.rect(cx - w // 2 - 2, bot - 12, cx + w // 2 + 2, bot, INK)
    mid.rect(cx - w // 2 - 1, bot - 11, cx + w // 2 + 1, bot - 9, "#2a2440")


# torii
TX, TW, TT = 288, 74, 44  # centre, half-span between pillars, top of beam
pillar(TX - TW, TT + 18, MB + 1, 12)
pillar(TX + TW, TT + 18, MB + 1, 12)
# nuki (lower tie beam) through both pillars
mid.rect(TX - TW - 18, TT + 34, TX + TW + 18, TT + 42, INK)
mid.rect(TX - TW - 17, TT + 35, TX + TW + 17, TT + 41, VER[2])
mid.hline(TX - TW - 17, TX + TW + 17, TT + 35, VER[4])
mid.hline(TX - TW - 17, TX + TW + 17, TT + 40, VER[1])
# plaque
mid.rect(TX - 9, TT + 16, TX + 9, TT + 35, INK)
mid.rect(TX - 8, TT + 17, TX + 8, TT + 34, "#2a2440")
mid.rect(TX - 6, TT + 19, TX + 6, TT + 32, "#d8b25a")
for y in range(TT + 21, TT + 31, 3):
    mid.hline(TX - 3, TX + 3, y, "#5a3a18")
# kasagi (top beam) with upswept ends, black cap
span = TW + 34
for x in range(TX - span, TX + span + 1):
    t = abs(x - TX) / span
    lift = int(round(9 * t ** 3))
    y = TT - lift
    mid.rect(x, y, x + 1, y + 6, INK)
    mid.rect(x, y + 6, x + 1, y + 16, VER[2])
    mid.px(x, y + 6, VER[4])
    mid.px(x, y + 7, VER[3])
    mid.rect(x, y + 14, x + 1, y + 16, VER[1])
    mid.rect(x, y + 16, x + 1, y + 17, INK)
    if x % 2 == 0:
        mid.px(x, y + 1, "#2a2440")
# shimaki under the cap
mid.rect(TX - TW - 14, TT + 16, TX + TW + 14, TT + 19, INK)


def stone_lantern(cx, base):
    """a tōrō: base, pillar, fire box with a lit window, roof with a finial"""
    S = STONE
    def blk(x0, y0, x1, y1):
        mid.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, INK)
        mid.rect(x0, y0, x1, y1, S[2])
        mid.rect(x0, y0, x1, y0 + 1, S[4])
        mid.rect(x0, y0, x0 + 1, y1, S[3])
        mid.rect(x1 - 2, y0 + 1, x1, y1, S[1])
    blk(cx - 12, base - 6, cx + 12, base)
    blk(cx - 4, base - 26, cx + 4, base - 6)
    blk(cx - 10, base - 31, cx + 10, base - 26)
    blk(cx - 8, base - 45, cx + 8, base - 31)
    # the lit window
    mid.rect(cx - 4, base - 42, cx + 4, base - 34, "#ff9a3a")
    mid.rect(cx - 3, base - 41, cx + 3, base - 35, "#ffd27a")
    mid.rect(cx - 1, base - 40, cx + 1, base - 36, "#fff4c8")
    # roof
    for k in range(7):
        w = 15 - k * 2 + (2 if k == 0 else 0)
        mid.rect(cx - w, base - 46 - k, cx + w, base - 45 - k, S[2] if k else S[1])
        mid.px(cx - w, base - 46 - k, INK)
        mid.px(cx + w - 1, base - 46 - k, INK)
    mid.rect(cx - 17, base - 46, cx + 17, base - 45, INK)
    mid.hline(cx - 14, cx + 14, base - 52, S[4])
    mid.rect(cx - 2, base - 57, cx + 2, base - 53, S[3])
    mid.px(cx, base - 58, S[4])
    return (cx, base - 38)


# fence along the back edge
for x in range(0, W):
    if x % 24 in (0, 1, 2, 3):
        mid.rect(x, MB - 26, x + 1, MB + 1, "#2c1828" if x % 24 else INK)
mid.rect(0, MB - 24, W, MB - 21, INK)
mid.rect(0, MB - 23, W, MB - 22, "#5a2a34")
mid.rect(0, MB - 12, W, MB - 9, INK)
mid.rect(0, MB - 11, W, MB - 10, "#4a2230")
for x in range(0, W, 24):
    mid.rect(x, MB - 28, x + 4, MB - 26, "#7a3a44")

# trees: a dark pine (left) and a cherry in bloom (right), drawn as clustered foliage blobs
def foliage(cx, cy, rad, ramp, seed, n=26, spread=1.0):
    r = np.random.default_rng(seed)
    for _ in range(n):
        ox, oy = r.normal(0, rad * spread), r.normal(0, rad * 0.45)
        cr = r.integers(rad // 3, rad // 2 + 2)
        X, Y = cx + ox, cy + oy
        d = np.sqrt((np.mgrid[0:mid.h, 0:mid.w][1] - X) ** 2 + ((np.mgrid[0:mid.h, 0:mid.w][0] - Y) * 1.3) ** 2)
        m = d < cr
        mid.a[m] = C(ramp[1])
        mid.a[m & (d > cr - 1.2)] = C(ramp[0])
        # moonlight from top-right
        hl = m & ((np.mgrid[0:mid.h, 0:mid.w][1] - X) - (np.mgrid[0:mid.h, 0:mid.w][0] - Y) > cr * 0.4)
        mid.a[hl] = C(ramp[2])
        hl2 = m & ((np.mgrid[0:mid.h, 0:mid.w][1] - X) - (np.mgrid[0:mid.h, 0:mid.w][0] - Y) > cr * 0.9)
        mid.a[hl2] = C(ramp[3])


def trunk(pts, w0, col, hi):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n):
            t = i / max(1, n - 1)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            w = max(1, int(w0 * (1 - 0.6 * t)))
            mid.rect(x - w - 1, y, x + w + 1, y + 1, INK)
            mid.rect(x - w, y, x + w, y + 1, col)
            mid.px(x + w - 1, y, hi)


trunk([(52, MB), (58, 120), (44, 80), (62, 40)], 5, "#2a1a24", "#4a3040")
trunk([(58, 110), (96, 92)], 2, "#2a1a24", "#4a3040")
foliage(60, 42, 26, ["#0a1a22", "#14323a", "#22504e", "#3a7a6a"], 4, 22, 0.9)
foliage(94, 86, 18, ["#0a1a22", "#14323a", "#22504e", "#3a7a6a"], 5, 12, 0.9)
foliage(40, 96, 16, ["#0a1a22", "#14323a", "#22504e", "#3a7a6a"], 6, 10, 0.9)
trunk([(530, MB), (520, 130), (538, 92), (524, 60)], 5, "#2e1a26", "#5a3446")
trunk([(524, 104), (488, 84)], 2, "#2e1a26", "#5a3446")
PINK = ["#5a1e46", "#a8417a", "#e27aac", "#ffc4dc"]
foliage(526, 54, 28, PINK, 8, 26)
foliage(488, 80, 18, PINK, 9, 12)
foliage(556, 96, 16, PINK, 10, 10)

lan_l = stone_lantern(150, MB - 2)
lan_r = stone_lantern(426, MB - 2)

# paper lanterns on ropes from the trees to the torii
paper = []
def rope(x0, y0, x1, y1, sag, n):
    pts = []
    for i in range(0, 201):
        t = i / 200
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t + sag * 4 * t * (1 - t)
        mid.px(x, y, "#2a1a24")
        pts.append((x, y))
    for k in range(1, n + 1):
        x, y = pts[int(200 * k / (n + 1))]
        x, y = int(x), int(y)
        mid.rect(x, y, x + 1, y + 3, "#2a1a24")
        mid.rect(x - 3, y + 3, x + 4, y + 4, INK)
        mid.rect(x - 4, y + 4, x + 5, y + 12, INK)
        mid.rect(x - 3, y + 4, x + 4, y + 12, "#d8413a")
        mid.rect(x - 2, y + 5, x + 1, y + 11, "#ff7a4a")
        mid.px(x - 1, y + 6, "#ffc27a")
        mid.hline(x - 3, x + 4, y + 7, "#a8262c")
        mid.hline(x - 3, x + 4, y + 10, "#a8262c")
        mid.rect(x - 3, y + 12, x + 4, y + 13, INK)
        mid.px(x, y + 13, "#d8b25a")
        paper.append((x, y + 8))

rope(96, 74, TX - TW - 6, TT + 22, 18, 3)
rope(TX + TW + 6, TT + 22, 486, 70, 18, 3)

# ===================================================================== FLOOR
fl = Canvas(W, 64, "#141022")
# top surface rows 0-15: tiles foreshortened (row heights grow toward the front)
rows = [0, 3, 7, 12, 16]
tone = ["#4a4468", "#433d60", "#3b3656", "#34304e"]
for r in range(4):
    y0, y1 = rows[r], rows[r + 1]
    fl.rect(0, y0, W, y1, tone[r])
    tw = 18 + r * 4
    off = (r * 11) % tw
    for x in range(-off, W, tw):
        fl.rect(x, y0, x + 1, y1, "#25213a")  # tile joint
        if rng.random() < 0.5:
            fl.px(x + 3 + rng.integers(0, tw - 6), y0 + rng.integers(0, max(1, y1 - y0)), "#57507a")
    fl.hline(0, W, y0, "#25213a")
fl.hline(0, W, 0, "#6e6898")  # moonlit back edge
dither = (np.arange(W) % 2 == 0)
for x in np.where(dither)[0]:
    fl.px(x, 1, "#5a547e")
# front lip
fl.rect(0, 16, W, 18, "#8a84b2")
fl.rect(0, 18, W, 20, "#5a547e")
fl.rect(0, 20, W, 21, "#0c0a16")
# front face: stone courses
for ci, (y0, y1) in enumerate(((21, 33), (33, 45), (45, 57))):
    bw = 40 if ci % 2 == 0 else 34
    off = 0 if ci % 2 == 0 else 17
    fl.rect(0, y0, W, y1, ["#2c2742", "#26223a", "#1f1c32"][ci])
    for x in range(-off, W, bw):
        fl.rect(x, y0, x + 1, y1, "#120f20")
        fl.hline(x + 1, x + bw, y0, ["#3c3658", "#34304e", "#2c2844"][ci])
        fl.rect(x + bw - 2, y0 + 1, x + bw, y1, "#1a1730")
        if rng.random() < 0.35:  # crack
            cx, cy = x + rng.integers(6, bw - 6), y0 + 2
            for k in range(rng.integers(3, 7)):
                fl.px(cx + (k % 2), cy + k, "#120f20")
        if rng.random() < 0.4:  # moss tufts on the top of a block
            mx0 = x + rng.integers(2, bw - 8)
            for k in range(rng.integers(2, 6)):
                fl.px(mx0 + k, y0 + 1, "#2e5a46" if k % 2 else "#3e7a5a")
    fl.hline(0, W, y1 - 1, "#120f20")
dgrad(fl, 52, 64, "#1f1c32", "#0a0814", 3)
# moss creeping over the lip
for x in range(0, W, 3):
    if rng.random() < 0.18:
        fl.rect(x, 17, x + rng.integers(2, 5), 19, "#3e7a5a")
        fl.px(x + 1, 20, "#2e5a46")

# ===================================================================== CLOUD + FOG strips
cloud = Canvas(448, 40)
for i in range(7):
    cx, cy = rng.integers(20, 428), rng.integers(8, 30)
    ln = rng.integers(40, 110)
    for k in range(3):
        y = cy + k * 2
        x0 = cx - ln // 2 + k * 6
        x1 = cx + ln // 2 - k * 9
        col = ["#8a5aa4", "#5e3c86", "#3e2a6a"][k]
        for x in range(x0, x1):
            if 0 <= x < 448:
                cloud.px(x, y, col)
                if k == 0 and (x + y) % 2 == 0:
                    cloud.px(x, y - 1, "#b07ab8")
fog = Canvas(448, 24)
for y in range(24):
    dens = 1 - abs(y - 12) / 12
    for x in range(448):
        wave = 0.5 + 0.5 * math.sin(x * 0.04 + y * 0.3) * math.sin(x * 0.013)
        if BAYER[y % 4][x % 4] < dens * 0.28 * wave:
            fog.px(x, y, "#9a7ab8")

# ===================================================================== atlas + preview
atlas = np.zeros((512, 1024, 4))
atlas[0:256, 0:576] = sky.a
atlas[256:448, 0:576] = mid.a
atlas[448:512, 0:576] = fl.a
atlas[0:40, 576:1024] = cloud.a
atlas[40:64, 576:1024] = fog.a
os.makedirs(OUT, exist_ok=True)
Image.fromarray(atlas.astype(np.uint8), "RGBA").save(os.path.join(OUT, "arena.png"))

# preview: what one 16:9 screen shows (432 x 243), the platform top at 22 % from the bottom
SW, SH = 432, 243
ox = (W - SW) // 2
scene = Image.fromarray(sky.a.astype(np.uint8), "RGBA")
canvas = Image.new("RGBA", (W, 300), (0, 0, 0, 255))
FLOOR_Y = 200  # screen row of the floor's top edge in this preview (feet at FLOOR_Y + 9)
canvas.alpha_composite(scene, (0, FLOOR_Y - 9 - 186))
canvas.alpha_composite(Image.fromarray(fog.a.astype(np.uint8), "RGBA"), (60, FLOOR_Y - 20))
canvas.alpha_composite(Image.fromarray(cloud.a.astype(np.uint8), "RGBA"), (40, 60))
canvas.alpha_composite(Image.fromarray(mid.a.astype(np.uint8), "RGBA"), (0, FLOOR_Y - 191))
canvas.alpha_composite(Image.fromarray(fl.a.astype(np.uint8), "RGBA"), (0, FLOOR_Y))
src = os.path.join(ROOT, "assets", "duels", "source")
if os.path.exists(os.path.join(src, "roster", "01_game.png")):  # the user's own fighters, standing on the floor row
    feet = FLOOR_Y + 9
    p1 = Image.open(os.path.join(src, "roster", "01_game.png")).convert("RGBA")
    p2 = Image.open(os.path.join(src, "roster", "05_game.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    canvas.alpha_composite(p1, (ox + 130 - p1.width // 2, feet - p1.height))
    canvas.alpha_composite(p2, (ox + 302 - p2.width // 2, feet - p2.height))
canvas = canvas.crop((ox, FLOOR_Y + 9 + 52 - SH, ox + SW, FLOOR_Y + 9 + 52))
canvas.resize((SW * 3, SH * 3), Image.NEAREST).save(os.path.join(OUT, "arena_preview.png"))
print("lanterns (stone)", lan_l, lan_r, "paper", paper)
print("moon", (mx, my))
