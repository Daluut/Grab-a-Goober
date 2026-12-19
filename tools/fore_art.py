"""PIXEL CLASH stage foregrounds: a dark strip of silhouettes drawn IN FRONT of the fighters (grass, rocks, rails,
chains, broken spears...) that gives every arena a near layer with its own parallax.

The strip lives in each stage atlas's free area:  FORE  x 576-1023  y 64-127  (448 x 64, alpha, wraps seamlessly).
ArenaView tiles it across the stage with its top edge FORE_TOP floor rows under the floor image's top, i.e. well
below the row feet stand on, so it never hides a fighter's feet; it only covers the platform's front face.
Each element is a silhouette in the stage's darkest tone with one rim light from the scene's main light.

Run:  python tools/fore_art.py [MapId ...]   paints the strip into assets/duels/maps/<MapId>.png (arena.png for the
      Lantern Shrine) in place. tools/map_art.py calls paint() after it saves each atlas.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

from mapkit import BAYER, C, Canvas, mix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "duels", "maps")
RECT = (576, 64, 448, 64)  # x, y, w, h in the atlas
FORE_TOP = 16  # floor-image rows from its top edge to the strip's top edge (feet stand on row 9)
SW, SH = RECT[2], RECT[3]
GROUND = 38  # the strip row things stand on (floor row 54: inside a 16:9 screen); below it the strip is solid dark


def atlas_path(mid):
    return os.path.join(ROOT, "assets", "duels", "arena.png") if mid == "LanternShrine" else os.path.join(OUT, mid + ".png")


class Strip:
    """a canvas twice as wide, folded in half at the end so whatever crosses the right edge wraps to the left"""

    def __init__(s, dark, body, rim):
        s.cv = Canvas(SW * 2, SH)
        s.dark, s.body, s.rim = dark, body, rim
        s.G = GROUND

    def base(s, y0=16, y1=None):
        """the darkening ground band along the bottom (dithered so it reads as depth, not a black bar)"""
        cv = s.cv
        y0, y1 = y0, y1 or GROUND
        for y in range(y0, SH):
            t = min(1, (y - y0) / max(1, y1 - y0))
            for x in range(cv.w):
                if BAYER[y % 4][x % 4] < t:
                    cv.px(x, y, s.dark)

    def mound(s, x, w, h, rim=True):
        """a low rounded lump of earth or rubble rising from the bottom"""
        cv = s.cv
        for dx in range(-w, w + 1):
            t = dx / w
            top = s.G - int(h * math.sqrt(max(0, 1 - t * t)))
            cv.rect(x + dx, top, x + dx + 1, s.G, s.dark)
            if rim and dx < w * 0.3:
                cv.px(x + dx, top, s.rim)

    def rock(s, x, w, h):
        cv = s.cv
        for dx in range(-w, w + 1):
            t = abs(dx) / w
            top = s.G - h + int(h * 0.55 * t ** 2) + (1 if (dx * 7) % 5 == 0 else 0)
            cv.rect(x + dx, top, x + dx + 1, s.G, s.body)
            cv.px(x + dx, top, s.dark if dx > 0 else s.rim)
            if dx < -w * 0.4:
                cv.px(x + dx, top + 1, mix(s.body, s.rim, 0.5))
        cv.rect(x + w // 3, s.G - h + 3, x + w + 1, s.G, s.dark)  # shaded right side

    def tufts(s, x, n, h, seed):
        """grass: blades leaning a little, the tallest catching the light"""
        r = np.random.default_rng(seed)
        cv = s.cv
        for _ in range(n):
            bx, bh, lean = x + r.integers(-10, 11), r.integers(h // 2, h + 1), r.uniform(-0.45, 0.45)
            for k in range(bh):
                cv.px(bx + int(lean * k), s.G - 1 - k, s.dark)
            cv.px(bx + int(lean * (bh - 1)), s.G - bh, s.rim if bh > h * 0.75 else s.body)

    def fern(s, x, rad, seed):
        r = np.random.default_rng(seed)
        cv = s.cv
        for _ in range(rad * 3):
            a = r.uniform(math.pi * 0.15, math.pi * 0.85)
            ln = r.integers(rad // 2, rad + 1)
            for k in range(ln):
                px, py = x + int(math.cos(a) * k * (1 if r.random() < 0.5 else -1)), s.G - 1 - int(math.sin(a) * k)
                cv.px(px, py, s.dark)
                if k == ln - 1:
                    cv.px(px, py, s.body)

    def post(s, x, h, w=3, cap=True):
        cv = s.cv
        cv.rect(x, s.G - h, x + w, s.G, s.body)
        cv.vline(x, s.G - h, s.G, s.rim)
        cv.vline(x + w - 1, s.G - h, s.G, s.dark)
        if cap:
            cv.rect(x - 1, s.G - h - 2, x + w + 1, s.G - h, s.dark)
            cv.hline(x - 1, x + w + 1, s.G - h - 2, s.rim)
        return (x + w // 2, s.G - h + 2)

    def rope(s, a, b, sag, charms=0, charm="#e8e0cc"):
        cv = s.cv
        pts = []
        for i in range(121):
            t = i / 120
            x = a[0] + (b[0] - a[0]) * t
            y = a[1] + (b[1] - a[1]) * t + sag * 4 * t * (1 - t)
            cv.px(x, y, s.dark)
            cv.px(x, y + 1, s.body)
            pts.append((int(x), int(y)))
        for k in range(1, charms + 1):  # zigzag paper charms (shide) hanging from the rope
            x, y = pts[int(120 * k / (charms + 1))]
            for j in range(6):
                cv.px(x + (j // 2) % 2, y + 2 + j, charm)

    def spear(s, x, h, lean, tip=True, flag=None):
        """a broken spear or sword stuck in the ground"""
        cv = s.cv
        top = None
        for k in range(h):
            px, py = x + int(lean * k), s.G - 1 - k
            cv.rect(px, py, px + 2, py + 1, s.dark)
            cv.px(px, py, s.body)
            top = (px, py)
        if tip:
            for j in range(4):
                cv.rect(top[0] - 1 + int(lean * j), top[1] - j - 1, top[0] + 2 + int(lean * j), top[1] - j, s.rim if j < 2 else s.body)
        if flag:
            fx, fy = top[0], top[1] + 3
            for j in range(9):
                cv.rect(fx + 1, fy + j, fx + 7 - abs(j - 4) // 2, fy + j + 1, flag)
            cv.vline(fx + 1, fy, fy + 9, mix(flag, "#000000", 0.4))

    def sword(s, x, h, lean):
        cv = s.cv
        for k in range(h):
            px, py = x + int(lean * k), s.G - 1 - k
            cv.rect(px - 1, py, px + 2, py + 1, s.body)
            cv.px(px - 1, py, s.rim)
        gx, gy = x + int(lean * h), s.G - h
        cv.rect(gx - 4, gy, gx + 5, gy + 2, s.dark)  # guard
        cv.rect(gx - 1, gy - 6, gx + 2, gy, s.dark)  # grip
        cv.px(gx, gy - 7, s.rim)

    def stake(s, x, h, w=4):
        cv = s.cv
        for k in range(h):
            ww = max(1, int(w * min(1, (h - k) / 4)))
            cv.rect(x - ww // 2, s.G - 1 - k, x + ww - ww // 2, s.G - k, s.dark)
            cv.px(x - ww // 2, s.G - 1 - k, s.rim)

    def spike(s, x, h, w):
        """a stalagmite"""
        cv = s.cv
        for k in range(h):
            ww = int(w * (1 - k / h)) + 1
            cv.rect(x - ww, s.G - 1 - k, x + ww, s.G - k, s.dark)
            cv.px(x - ww, s.G - 1 - k, s.rim)
            if ww > 2:
                cv.px(x - ww + 1, s.G - 1 - k, s.body)

    def rail(s, x0, x1, y, every=24, neon=None):
        cv = s.cv
        cv.rect(x0, y, x1, y + 2, s.body)
        cv.hline(x0, x1, y, s.rim)
        if neon:
            cv.hline(x0, x1, y - 1, neon)
        for x in range(x0, x1 + 1, every):
            cv.rect(x, y, x + 2, s.G, s.dark)
            cv.vline(x, y + 2, s.G, s.body)

    def crate(s, x, w, h):
        cv = s.cv
        cv.rect(x, s.G - h, x + w, s.G, s.body)
        cv.rect(x, s.G - h, x + w, s.G - h + 1, s.rim)
        cv.rect(x + w - 2, s.G - h + 1, x + w, s.G, s.dark)
        cv.line(x + 1, s.G - h + 1, x + w - 2, s.G - 1, s.dark)
        cv.line(x + w - 2, s.G - h + 1, x + 1, s.G - 1, s.dark)

    def chain(s, x, top, length):
        cv = s.cv
        for y in range(top, top + length, 3):
            cv.rect(x - 1, y, x + 2, y + 2, s.dark)
            cv.px(x - 1, y, s.rim)

    def crenel(s, x0, x1, top, merlon=10, gap=6):
        cv = s.cv
        cv.rect(x0, top + 8, x1, s.G, s.body)
        cv.hline(x0, x1, top + 8, s.rim)
        for x in range(x0, x1, merlon + gap):
            cv.rect(x, top, x + merlon, top + 8, s.body)
            cv.hline(x, x + merlon, top, s.rim)
            cv.vline(x + merlon - 1, top, top + 8, s.dark)
        cv.rect(x0, top + 14, x1, s.G, s.dark)

    def lantern(s, x, h, glow):
        """a short stone lantern with a lit window"""
        cv = s.cv
        cv.rect(x - 2, s.G - h, x + 2, s.G, s.body)
        cv.rect(x - 6, s.G - h - 8, x + 6, s.G - h, s.body)
        cv.rect(x - 3, s.G - h - 6, x + 3, s.G - h - 2, glow)
        cv.rect(x - 8, s.G - h - 11, x + 8, s.G - h - 8, s.dark)
        cv.hline(x - 8, x + 8, s.G - h - 11, s.rim)
        cv.px(x, s.G - h - 12, s.rim)

    def fold(s):
        a = s.cv.a
        out = a[:, :SW].copy()
        over = a[:, SW:]
        m = over[:, :, 3] > 0
        out[m] = over[m]
        return out


# per stage: (dark, body, rim) and what stands where across the 448-wide strip
def LanternShrine(s):
    s.base()
    for x, seed in ((20, 1), (150, 2), (300, 3), (410, 4)):
        s.tufts(x, 22, 14, seed)
    s.mound(90, 26, 10)
    a = s.post(196, 30)
    b = s.post(262, 30)
    s.rope((a[0], a[1]), (b[0], b[1]), 6, charms=3)
    s.lantern(360, 10, "#ffb25a")
    s.mound(360, 20, 8)


def MountainPass(s):
    s.base()
    s.rock(60, 22, 18)
    s.rock(96, 12, 10)
    s.tufts(140, 16, 10, 5)
    s.stake(230, 28)
    s.stake(240, 20)
    s.rock(330, 28, 22)
    for x in (318, 338):
        s.cv.hline(x - 6, x + 6, s.G - 21 - (x % 3), "#f4f6ff")  # snow on the rock's back
    s.tufts(410, 16, 12, 6)


def NeonRooftops(s):
    s.base(10)
    s.rail(0, 160, s.G - 14, 20, neon="#ff4fa8")
    s.crate(200, 30, 20)
    s.crate(236, 18, 12)
    s.post(290, 40, 2, cap=False)  # an antenna
    s.cv.px(291, s.G - 42, "#ff4a5a")
    s.rail(320, 448, s.G - 14, 20, neon="#5ce8f6")


def OldWood(s):
    s.base()
    for x, r, seed in ((30, 14, 1), (120, 10, 2), (250, 16, 3), (380, 12, 4)):
        s.fern(x, r, seed)
    s.mound(180, 30, 12)
    s.tufts(180, 18, 16, 8)
    for x in (320, 326, 331):  # mushrooms
        s.post(x, 6 + x % 5, 1, cap=False)
        s.cv.rect(x - 2, s.G - 8 - x % 5, x + 3, s.G - 5 - x % 5, "#d84a3a")
        s.cv.px(x, s.G - 8 - x % 5, "#ffe0c0")


def TempleGate(s):
    s.base()
    s.lantern(70, 16, "#fcc85a")
    s.mound(70, 24, 10)
    s.rock(180, 18, 12)
    s.tufts(240, 18, 12, 11)
    s.lantern(330, 16, "#fcc85a")
    s.mound(330, 24, 10)
    s.tufts(420, 14, 10, 12)


def GreatForge(s):
    s.base(12)
    a, b = s.post(20, 30, 4), s.post(84, 30, 4)
    s.rope(a, b, 10)
    s.chain(52, a[1] + 8, 14)
    s.crate(110, 26, 18)
    for x in range(160, 230, 9):  # a pile of ingots glowing on top
        s.cv.rect(x, s.G - 12 - (x % 4), x + 7, s.G, s.body)
        s.cv.hline(x, x + 7, s.G - 12 - (x % 4), "#fca43a")
    s.mound(300, 34, 12)
    s.sword(300, 26, 0.12)
    s.post(400, 34, 4)
    s.chain(398, s.G - 34, 20)


def Undershrine(s):
    s.base()
    s.spike(40, 34, 6)
    s.spike(58, 20, 4)
    s.mound(150, 30, 10)
    for x in range(132, 170, 5):  # spilled coins
        s.cv.rect(x, s.G - 12 - (x % 3), x + 3, s.G - 10 - (x % 3), "#d8b25a")
    a = s.post(230, 26)
    b = s.post(300, 26)
    s.rope(a, b, 8, charms=2, charm="#d8b25a")
    s.spike(400, 40, 7)


def SunwingKeep(s):
    s.base(22)
    s.crenel(0, 140, s.G - 18)
    s.spear(200, 40, 0.0, flag="#d8b25a")
    s.crenel(270, 448, s.G - 18)


def PracticeHall(s):
    s.base(24)
    a, b = s.post(40, 26, 4), s.post(140, 26, 4)
    s.rope(a, b, 5)
    s.crate(220, 22, 14)  # a rack of practice swords
    for x in range(226, 240, 4):
        s.sword(x, 18, 0.0)
    a, b = s.post(320, 26, 4), s.post(420, 26, 4)
    s.rope(a, b, 5)


def CrimsonBattlefield(s):
    s.base(10)
    s.mound(40, 34, 14)
    s.spear(30, 44, 0.25, flag="#a8262c")
    s.sword(60, 24, -0.2)
    s.rock(140, 16, 14)
    s.spear(200, 30, -0.35, tip=False)
    s.mound(270, 30, 10)
    s.sword(262, 30, 0.08)
    s.spear(282, 36, 0.4)
    s.rock(360, 24, 18)
    s.spear(420, 50, -0.15, flag="#3a3a52")


STAGES = {
    "LanternShrine": (LanternShrine, "#0e0818", "#22163a", "#8a5ab0"),
    "MountainPass": (MountainPass, "#0e1020", "#262a40", "#a8b8e0"),
    "NeonRooftops": (NeonRooftops, "#06060e", "#16162a", "#5ce8f6"),
    "OldWood": (OldWood, "#080a06", "#18200e", "#8acc5a"),
    "TempleGate": (TempleGate, "#140a0a", "#2e1a16", "#f6c448"),
    "GreatForge": (GreatForge, "#0a0406", "#22141a", "#fca43a"),
    "Undershrine": (Undershrine, "#08040a", "#1e1228", "#e89a3a"),
    "SunwingKeep": (SunwingKeep, "#3a3e52", "#626a82", "#fff2c0"),
    "PracticeHall": (PracticeHall, "#0e0a08", "#2a1e14", "#e8c48a"),
    "CrimsonBattlefield": (CrimsonBattlefield, "#0c0406", "#2a1014", "#ff6a3a"),
}


def strip(mid):
    fn, dark, body, rim = STAGES[mid]
    s = Strip(dark, body, rim)
    fn(s)
    return s.fold()


def paint(mid):
    """writes the stage's FORE strip into its atlas in place; returns the atlas path (or None if it has none)"""
    if mid not in STAGES or not os.path.exists(atlas_path(mid)):
        return None
    path = atlas_path(mid)
    im = np.asarray(Image.open(path).convert("RGBA")).astype(float).copy()
    x, y, w, h = RECT
    im[y:y + h, x:x + w] = strip(mid)
    Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), "RGBA").save(path)
    return path


def preview(mid):
    """<MapId>_preview.png: one 16:9 screen of the stage at 3x, like mapkit.save's, now with the foreground in front"""
    path = atlas_path(mid)
    if not os.path.exists(path):
        return None
    at = Image.open(path).convert("RGBA")
    crop = lambda r: at.crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    W, FLOOR_Y, SW_, SH_ = 576, 200, 432, 243
    ox = (W - SW_) // 2
    cv = Image.new("RGBA", (W, 300), (0, 0, 0, 255))
    cv.alpha_composite(crop((0, 0, 576, 256)), (0, FLOOR_Y - 9 - 186))
    cv.alpha_composite(crop((576, 40, 448, 24)), (60, FLOOR_Y - 20))
    cv.alpha_composite(crop((576, 0, 448, 40)), (40, 60))
    cv.alpha_composite(crop((0, 256, 576, 192)), (0, FLOOR_Y - 191))
    cv.alpha_composite(crop((0, 448, 576, 64)), (0, FLOOR_Y))
    src = os.path.join(ROOT, "assets", "duels", "source", "roster")
    if os.path.exists(os.path.join(src, "01_game.png")):
        feet = FLOOR_Y + 9
        p1 = Image.open(os.path.join(src, "01_game.png")).convert("RGBA")
        p2 = Image.open(os.path.join(src, "05_game.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
        cv.alpha_composite(p1, (ox + 130 - p1.width // 2, feet - p1.height))
        cv.alpha_composite(p2, (ox + 302 - p2.width // 2, feet - p2.height))
    fore = crop(RECT)
    for x in range(0, W, SW):
        cv.alpha_composite(fore, (x, FLOOR_Y + FORE_TOP))
    cv = cv.crop((ox, FLOOR_Y + 9 + 52 - SH_, ox + SW_, FLOOR_Y + 9 + 52))
    out = os.path.join(OUT, mid + "_preview.png")
    cv.resize((SW_ * 3, SH_ * 3), Image.NEAREST).save(out)
    return out


if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for mid in STAGES:
        if not only or mid in only:
            print(paint(mid) or ("no atlas for " + mid))
            preview(mid)
