"""Anime Duels stage atlases for every map but the Lantern Shrine (that one is tools/arena_art.py).

Each scene is painted in the shrine's style (tools/mapkit.py: same atlas layout, same pixel size, ink outlines,
dithered skies) and records where its animated effects go (lantern glows, banners, a passing train...).

Run:  python tools/map_art.py            -> assets/duels/maps/<Id>.png + <Id>_preview.png
      python tools/map_art.py --lua      also rewrites the Effects = { ... } block of duels/shared/Maps/<Id>.lua
"""
import math
import os
import re
import sys

import numpy as np

import fore_art

from mapkit import (BAYER, C, MB, W, Canvas, cloud_strip, dgrad, fog_strip, floor_tiles, foliage, mix, moon, paper_lantern,
                    pine, puffy_strip, ridge, roof, rope, flags, save, sky_bands, snowcaps, stars, streak, trunk)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "duels", "maps")
INK = "#0c0a16"
SCENES = {}


def scene(fn):
    SCENES[fn.__name__] = fn
    return fn


def banner_pole(mid, x, top, bot, cloth_h, pole="#3a2a1e", ink=INK, cap="#d8b25a"):
    """a nobori pole; the cloth itself is animated by the Banners effect. Returns the cloth's anchor (x+1, top+3)."""
    mid.rect(x - 1, top, x + 2, bot, ink)
    mid.rect(x, top, x + 1, bot, pole)
    mid.rect(x - 1, top + 2, x + 9, top + 3, ink)  # the top crossbar the cloth hangs from
    mid.px(x, top - 1, cap)
    return (x + 2, top + 3)


# ============================================================================ MOUNTAIN PASS
@scene
def MountainPass():
    rng = np.random.default_rng(12)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#222c52"), (50, "#3e4c80"), (105, "#7a84b4"), (150, "#c8aeb8"), (185, "#f0cdb8"), (215, "#f8e2c8"), (256, "#fcecd8")])
    stars(sky, rng, 60, 50, ("#ffffff", "#c8d0f0", "#8a94c8"))
    moon(sky, 398, 160, 16, halo=("#f6d8b8", "#f0c8b0", "#e8bcac"), body=("#fff4dc", "#fffcf0", "#ffe8c4", "#f8dab0"))
    for x0, x1, y in ((300, 470, 150), (340, 420, 158), (80, 220, 128), (420, 560, 136)):
        streak(sky, x0, x1, y, "#e4c0bc", "#fff0e4")
    hs = ridge(sky, 150, 58, 21, C("#7a80ac"), C("#dce0f0"), 0.9, sharp=0.55)
    snowcaps(sky, hs, 128, "#f4f6fc", "#c4cae0", 3)
    dgrad(sky, 158, 196, "#a8a4c4", "#d8c4c8", 3)
    hs = ridge(sky, 182, 30, 5, C("#5a6290"), C("#a8aed0"), 1.4, sharp=0.4)
    snowcaps(sky, hs, 166, "#e8ecf8", "#a8b0d0", 4)
    hs = ridge(sky, 208, 8, 8, C("#2e3458"), None, 3.0)
    for x in range(3, W, 9):
        pine(sky, x, hs[x] + 4, 16 + (x * 7) % 9, 5, "#2e3458", None, "#c8d0e8")
    sky.rect(0, 214, W, 256, "#2e3458")

    mid = Canvas(W, 192)
    # left: snowy pines on a rock shelf
    for (x, h, w) in ((22, 120, 22), (64, 150, 26), (104, 96, 18)):
        pine(mid, x, MB - 6, h, w, "#1e3a3a", "#2e5450", "#eef2fa")
    mid.rect(0, MB - 10, 130, MB + 1, "#3a3a52")
    for x in range(0, 130, 2):
        mid.px(x, MB - 10 - (x % 6 == 0), "#eef2fa")
    # rope-bridge posts with sagging handrails and prayer-flag lines
    for px_ in (150, 426):
        mid.rect(px_ - 4, 70, px_ + 4, MB + 1, INK)
        mid.rect(px_ - 3, 70, px_ + 3, MB + 1, "#6a4a32")
        mid.rect(px_ - 3, 70, px_ - 2, MB + 1, "#9a7050")
        mid.rect(px_ + 1, 70, px_ + 3, MB + 1, "#4a3222")
        mid.rect(px_ - 5, 68, px_ + 5, 72, "#eef2fa")  # snow cap
        for y in range(84, MB, 22):
            mid.rect(px_ - 4, y, px_ + 4, y + 2, "#c8b088")  # rope bindings
    pts, _ = rope(mid, 150, 80, 426, 80, 30, "#5a4030")
    flags(mid, pts[6:-6:], 9, ["#d84a3a", "#f0c040", "#3a8ad8", "#f4f4f4", "#4aa86a"])
    pts, _ = rope(mid, 150, 120, 426, 120, 16, "#5a4030")
    rope(mid, 150, 150, 426, 150, 8, "#5a4030")
    fx.append({"Kind": "Banners", "At": [banner_pole(mid, 196, 96, MB, 34), banner_pole(mid, 372, 96, MB, 34)], "H": 34, "W": 7,
               "Color": [216, 74, 58], "Trim": [246, 226, 200]})
    # right: a cliff with a wayside shrine and its lamp
    for y in range(40, MB + 1):
        x0 = 470 + int(18 * np.sin(y * 0.05)) - (y - 40) // 5
        mid.rect(x0, y, W, y + 1, "#3e3e58")
        mid.rect(x0, y, x0 + 2, y + 1, "#6a6a8a")
        if y % 7 == 0:
            mid.rect(x0 + 6, y, x0 + 30, y + 1, "#34344c")
    mid.rect(458, 38, W, 44, "#eef2fa")
    mid.blk(498, 18, 530, 38, ["#2a1a14", "#4a3020", "#6a4a32", "#8a6444", "#a8805a"], INK)
    roof(mid, 514, 18, 22, 10, "#3a3248", "#eef2fa", INK, 4)
    mid.rect(510, 26, 518, 34, "#ffb25a")
    mid.rect(512, 28, 516, 32, "#fff0c0")
    fx.append({"Kind": "Glow", "Size": 6, "Strength": 0.8, "At": [[514, 30]]})
    # stone cairns
    for cx, n in ((246, 4), (334, 3)):
        y = MB
        for k in range(n):
            w = 9 - k * 2
            mid.blk(cx - w, y - 5, cx + w, y - 1, ["#2a2a40", "#3e3e58", "#6a6a8a", "#8a8aa8", "#c8c8dc"], INK)
            y -= 6
        mid.rect(cx - 3, y + 1, cx + 3, y + 2, "#eef2fa")
    for x in range(0, W):  # snow drifts along the back edge
        h = int(2 + 2 * np.sin(x * 0.09) + np.sin(x * 0.31))
        mid.rect(x, MB - h, x + 1, MB + 1, "#eef2fa" if x % 5 else "#c8d0e8")

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#8a6a4c", "#7a5c40", "#6a4e36", "#5c422e"], "#3a2a1e", "#a8845e", "#f4f6fc", "#d8dcec",
                ("#c8a87a", "#8a6a4c", INK), ("#4a4a62", "#40405a", "#363650"), "#1e1e30", moss=("#c8d0e8", "#f4f6fc"), wood=True)
    fx += [{"Kind": "Snow", "Count": 50}, {"Kind": "Mist", "Count": 2, "Color": [220, 228, 246], "Y": 22, "Speed": 5}]
    return sky, mid, fl, cloud_strip(rng, ("#f6e6e0", "#e0c8cc", "#c0aac0"), "#fff8f0"), fog_strip("#f4ecf0", 0.34), fx


# ============================================================================ NEON ROOFTOPS
@scene
def NeonRooftops():
    rng = np.random.default_rng(44)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#08061a"), (70, "#160e36"), (130, "#2c1456"), (175, "#5a1c6a"), (205, "#8a2a72"), (256, "#3a1446")])
    stars(sky, rng, 30, 60, ("#c8c0ff", "#7a70c8", "#4a3c8a"))
    WIN = ["#ffd27a", "#7ae8f6", "#ff7ab8", "#c8b4ff"]

    def skyline(base, hmin, hmax, wmin, wmax, col, rim, lit, seed):
        r = np.random.default_rng(seed)
        x = -4
        tops = []
        while x < W:
            w, h = r.integers(wmin, wmax), r.integers(hmin, hmax)
            sky.rect(x, base - h, x + w, 256, col)
            sky.vline(x + w - 1, base - h, 256, rim)
            sky.hline(x, x + w, base - h, rim)
            for wy in range(base - h + 4, base + 40, 5):
                for wx in range(x + 3, x + w - 3, 4):
                    if r.random() < lit:
                        sky.rect(wx, wy, wx + 2, wy + 2, WIN[r.integers(0, 4)] if r.random() < 0.5 else WIN[0])
            if r.random() < 0.4:
                sky.vline(x + w // 2, base - h - 12, base - h, rim)
                tops.append((x + w // 2, base - h - 12))
            x += w + r.integers(0, 4)
        return tops

    skyline(170, 40, 110, 18, 40, "#24164a", "#3e2a72", 0.18, 3)
    dgrad(sky, 150, 196, "#2a1450", "#6a2070", 3)
    tips = skyline(196, 20, 70, 22, 48, "#140c2a", "#2e1c50", 0.25, 9)
    # elevated train line the Train effect runs along
    sky.rect(0, 176, W, 180, "#0c0818")
    sky.hline(0, W, 176, "#3e2a72")
    for x in range(10, W, 48):
        sky.rect(x, 180, x + 4, 256, "#0c0818")
    fx.append({"Kind": "Train", "Y": 168, "Length": 150, "Speed": 70, "Gap": 6, "Color": [40, 30, 70], "Light": [255, 226, 150]})
    fx.append({"Kind": "Blink", "Layer": "Sky", "At": [list(t) for t in tips[:6]], "Color": [255, 60, 80]})
    sky.rect(0, 222, W, 256, "#0c0818")

    mid = Canvas(W, 192)
    # back railing
    for x in range(0, W, 16):
        mid.rect(x, MB - 18, x + 2, MB + 1, "#2a2440")
    mid.rect(0, MB - 19, W, MB - 17, "#4a4070")
    mid.rect(0, MB - 10, W, MB - 9, "#3a3258")
    # water tank on stilts (left)
    mid.blk(20, 62, 76, 120, ["#1a1428", "#2e2440", "#4a3a5a", "#62506e", "#8a7896"], INK)
    for y in range(68, 120, 8):
        mid.hline(20, 76, y, "#2e2440")
    for k in range(5):
        mid.rect(18 + k, 62 - k * 2, 78 - k, 64 - k * 2, "#3a2e4e")
    for x in (24, 46, 70):
        mid.rect(x, 120, x + 3, MB - 4, "#1a1428")
    mid.line(24, 124, 70, 160, "#1a1428")
    mid.line(70, 124, 24, 160, "#1a1428")

    def sign(x0, y0, w, h, col, dark, glyphs):
        mid.rect(x0 - 2, y0 - 2, x0 + w + 2, y0 + h + 2, INK)
        mid.rect(x0 - 1, y0 - 1, x0 + w + 1, y0 + h + 1, col)
        mid.rect(x0 + 1, y0 + 1, x0 + w - 1, y0 + h - 1, dark)
        r = np.random.default_rng(glyphs)
        for gy in range(y0 + 5, y0 + h - 10, 14):  # abstract glyph blocks (no real letters)
            for _ in range(4):
                gx, gl = x0 + 4 + r.integers(0, w - 10), r.integers(3, 7)
                if r.random() < 0.5:
                    mid.rect(gx, gy + r.integers(0, 8), gx + gl, gy + r.integers(0, 8) + 1, col)
                else:
                    mid.rect(gx, gy, gx + 1, gy + gl + 2, col)
        for y in range(y0, y0 + h, 4):  # bulbs down both edges
            mid.px(x0 - 1, y, "#ffffff")
            mid.px(x0 + w, y + 2, "#ffffff")
        return [x0 - 1, y0 - 1, w + 2, h + 2]

    pink = sign(150, 30, 26, 120, "#ff5aa8", "#3a0a2a", 5)
    mid.rect(160, 150, 163, MB, "#1a1428")
    cyan = sign(410, 50, 64, 34, "#5ae8f6", "#0a2a3a", 8)
    mid.rect(420, 84, 423, MB, "#1a1428")
    mid.rect(460, 84, 463, MB, "#1a1428")
    fx.append({"Kind": "Pulse", "At": [pink], "Color": [255, 90, 168], "Flicker": True})
    fx.append({"Kind": "Pulse", "At": [cyan], "Color": [90, 232, 246]})
    # air-con units and pipes
    for x, y in ((220, MB - 30), (500, MB - 34)):
        mid.blk(x, y, x + 34, y + 22, ["#1a1a2a", "#2e2e42", "#46465e", "#5e5e7a", "#8a8aa6"], INK)
        mid.disc(x + 23, y + 11, 8, "#1a1a2a")
        mid.disc(x + 23, y + 11, 6, "#2e2e42")
        mid.rect(x + 17, y + 10, x + 30, y + 12, "#5e5e7a")
    mid.rect(260, MB - 8, 520, MB - 5, "#2e2e42")
    mid.hline(260, 520, MB - 8, "#5e5e7a")
    # antenna with a red blinker
    mid.rect(540, 20, 542, MB, "#2a2440")
    for y in range(30, 90, 12):
        mid.hline(532, 551, y, "#2a2440")
    fx.append({"Kind": "Blink", "Layer": "Mid", "At": [[541, 18]], "Color": [255, 60, 80]})
    # a wire of paper lanterns between the tank and the sign
    _, lights = rope(mid, 78, 70, 150, 64, 14, "#1a1428", 2)
    _, lights2 = rope(mid, 186, 60, 410, 60, 26, "#1a1428", 4, body="#5ae8f6", lit="#9af4ff", core="#ffffff", band="#2a8ab8")
    fx.append({"Kind": "Glow", "Size": 6, "Strength": 0.8, "At": [list(p) for p in lights]})
    fx.append({"Kind": "Glow", "Size": 6, "Strength": 0.8, "At": [list(p) for p in lights2], "Color": [90, 232, 246], "Core": [210, 250, 255]})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#3a3456", "#332e4e", "#2c2844", "#26223c"], "#1a1630", "#5ae8f6", "#8a7ab8", "#4a4070",
                ("#6a6090", "#3a3258", INK), ("#2a2440", "#242038", "#1e1a30"), "#100c1e")
    for x in range(0, W, 5):  # wet sheen: neon reflections on the roof
        if rng.random() < 0.3:
            fl.rect(x, 4 + rng.integers(0, 9), x + rng.integers(2, 7), 5 + rng.integers(0, 9), "#ff5aa8" if rng.random() < 0.4 else "#5ae8f6")
    fx += [{"Kind": "Rain", "Count": 70}, {"Kind": "Splash", "Count": 10, "Color": [170, 210, 255]}]
    return sky, mid, fl, cloud_strip(rng, ("#3a2a6a", "#2a1c52", "#1e143e"), "#5a4290"), fog_strip("#7a5ab0", 0.3), fx


# ============================================================================ THE OLD WOOD
@scene
def OldWood():
    rng = np.random.default_rng(77)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#04100c"), (80, "#0a2420"), (150, "#14382e"), (195, "#22503e"), (256, "#0e2a20")])
    # moonlight shafts falling from the upper right
    for k, x0 in enumerate((380, 300, 470, 180)):
        m = (np.abs((sky.xx - x0) + (sky.yy) * 0.55) < 9 + k) & ((sky.xx + sky.yy) % 2 == 0) & (sky.yy < 210)
        sky.mask(m, mix("#3a6a54", "#0a2420", k * 0.2))
    # far trunks in two depths
    for depth, col, rim, n in ((0, "#0e2620", "#1e4234", 14), (1, "#081a14", "#16342a", 9)):
        for i in range(n):
            x = rng.integers(0, W)
            w = rng.integers(6, 14) + depth * 6
            sky.rect(x, 0, x + w, 256, col)
            sky.vline(x + w - 1, 0, 256, rim)
            for y in range(rng.integers(20, 60), 200, rng.integers(30, 60)):
                sky.rect(x + w // 2, y, x + w // 2 + 12, y + 1, col)
    foliage(sky, 120, -10, 60, ["#04100c", "#0a2a20", "#14402e", "#1e5a3e"], 3, 26, 2.0)
    foliage(sky, 460, -10, 60, ["#04100c", "#0a2a20", "#14402e", "#1e5a3e"], 4, 26, 2.0, light=-1)
    ridge(sky, 214, 6, 6, C("#0a1e16"), C("#1e4a36"), 2.0)
    for x in range(0, W, 5):  # ferns
        h = 4 + (x * 13) % 7
        sky.line(x, 214, x - 2, 214 - h, "#164030")
        sky.line(x, 214, x + 3, 214 - h + 1, "#1e5a3e")
    sky.rect(0, 220, W, 256, "#0a1e16")

    mid = Canvas(W, 192)
    BARK = ("#1a120c", "#2e2016", "#4a3422", "#6a4c32")
    # two ancient trees: massive trunks with flaring roots
    for cx, w, lean in ((60, 30, 1), (506, 36, -1)):
        for y in range(0, MB + 1):
            flare = int(max(0, (y - 130)) ** 1.5 * 0.12)
            x0, x1 = cx - w // 2 - flare + lean * (y // 40), cx + w // 2 + flare + lean * (y // 40)
            mid.rect(x0 - 1, y, x1 + 1, y + 1, INK)
            mid.rect(x0, y, x1, y + 1, BARK[1])
            mid.rect(x0, y, x0 + 3, y + 1, BARK[2] if lean > 0 else BARK[0])
            mid.rect(x1 - 3, y, x1, y + 1, BARK[0] if lean > 0 else BARK[2])
            for k in range(x0 + 5, x1 - 4, 6):  # bark grooves
                if (y + k * 3) % 11 < 7:
                    mid.px(k, y, BARK[0])
        for y in range(10, MB, 13):  # moss patches
            mid.rect(cx - w // 2 + 2, y, cx - w // 2 + 8, y + 2, "#3a7a4a")
    # sacred rope around the right tree with paper streamers
    for y, sag in ((70, 6),):
        x0, x1 = 506 - 26, 506 + 26
        for x in range(x0, x1):
            t = (x - x0) / (x1 - x0)
            yy = int(y + sag * 4 * t * (1 - t))
            mid.rect(x, yy, x + 1, yy + 4, "#d8c48a")
            mid.px(x, yy + (x % 3), "#a8945a")
            if (x - x0) % 12 == 6:
                for k in range(8):  # zig-zag paper
                    mid.px(x + (k // 2) % 2, yy + 4 + k, "#f4f4ec")
    # small moss-covered shrine on a stone base, lamp lit
    mid.blk(300, MB - 14, 344, MB, ["#1e2a26", "#2e3e36", "#46584c", "#5e7464", "#7a907e"], INK)
    mid.blk(308, MB - 42, 336, MB - 14, ["#2a1a12", "#4a2e1e", "#6a4430", "#8a5c40", "#a87a54"], INK)
    roof(mid, 322, MB - 42, 22, 12, "#1e3a2a", "#3a7a4a", INK, 4, tile="#2a5a3a")
    mid.rect(316, MB - 34, 328, MB - 22, "#ffc46a")
    mid.rect(318, MB - 32, 326, MB - 24, "#fff0b0")
    mid.vline(322, MB - 34, MB - 22, "#6a4430")
    fx.append({"Kind": "Glow", "Size": 7, "Strength": 0.9, "At": [[322, MB - 28]]})
    # mossy stone steps toward it, and a tilted stone lantern
    for k in range(3):
        mid.blk(280 - k * 10, MB - 5 + k * 0 - k * 0, 364 + k * 10, MB, ["#1e2a26", "#2e3e36", "#46584c", "#5e7464", "#7a907e"], INK) if k == 0 else None
    # glowing mushrooms at the roots
    shrooms = []
    for cx, cy in ((96, MB - 4), (112, MB - 2), (462, MB - 3), (476, MB - 6), (220, MB - 2)):
        mid.rect(cx, cy - 4, cx + 1, cy, "#c8e8d8")
        mid.rect(cx - 3, cy - 6, cx + 4, cy - 4, "#5ae8c8")
        mid.hline(cx - 2, cx + 3, cy - 7, "#aaffee")
        shrooms.append([cx, cy - 5])
    fx.append({"Kind": "Glow", "Size": 4, "Strength": 0.7, "At": shrooms, "Color": [90, 232, 200], "Core": [200, 255, 240]})
    # ferns along the back edge
    for x in range(0, W, 4):
        if 130 < x < 280 or 360 < x < 450:
            h = 6 + (x * 7) % 9
            mid.line(x, MB, x - 3, MB - h, "#1e5a3e")
            mid.line(x, MB, x + 2, MB - h + 2, "#2e7a4a")
    foliage(mid, 70, 6, 34, ["#06140e", "#0e3222", "#1a5034", "#2e7a4a"], 11, 24, 1.0)
    foliage(mid, 500, 4, 38, ["#06140e", "#0e3222", "#1a5034", "#2e7a4a"], 12, 26, 1.0, light=-1)
    fx.append({"Kind": "Petals", "Tree": [500, 10, 40], "Count": 8, "Colours": [[110, 180, 90], [170, 230, 110]]})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#3a4a30", "#34422a", "#2e3a26", "#283222"], "#1a2216", "#5a7a3e", "#6a9a4e", "#4a6a3a",
                ("#5a7a3e", "#3a4a2a", INK), ("#2a2218", "#241c14", "#1e1810"), "#100c08", moss=("#2e5a3a", "#4a8a4e"))
    for x in range(0, W, 37):  # roots crossing the face
        y = 22
        for k in range(30):
            fl.px(x + k + int(3 * np.sin(k * 0.4)), y + k // 3, "#4a3422")
    fx += [{"Kind": "Fireflies", "Count": 22}, {"Kind": "Mist", "Count": 3, "Color": [150, 200, 160], "Y": 20, "Speed": 4}]
    return sky, mid, fl, cloud_strip(rng, ("#2a5a46", "#1e4a3a", "#163a2e"), "#4a8a6a", 5), fog_strip("#7ab898", 0.32), fx


# ============================================================================ BROKEN TEMPLE GATE
@scene
def TempleGate():
    rng = np.random.default_rng(91)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#241034"), (55, "#4e1a40"), (110, "#962e3e"), (155, "#d8603a"), (190, "#f4a04a"), (225, "#fcd47a"), (256, "#fce4a0")])
    d = np.sqrt((sky.xx - 288) ** 2 + (sky.yy - 178) ** 2)
    sky.mask((d < 62) & ((sky.xx + sky.yy) % 2 == 0), "#fcc060")
    sky.mask(d < 44, "#ffd884")
    sky.mask(d < 40, "#ffeab0")
    for y in range(150, 205, 7):  # banded sun
        sky.mask((d < 40) & (sky.yy == y), "#fcc060")
    for x0, x1, y in ((200, 380, 160), (240, 330, 168), (60, 210, 120), (400, 540, 132), (150, 260, 92)):
        streak(sky, x0, x1, y, "#c8484a", "#f49060")
    ridge(sky, 196, 26, 15, C("#8a3a46"), C("#d8704e"), 0.9)
    dgrad(sky, 196, 214, "#a84a46", "#7a3040", 2)
    hs = ridge(sky, 212, 14, 19, C("#4a1a2e"), C("#8a3a46"), 1.6)
    # distant pagoda silhouette
    px0, base = 96, hs[96] + 2
    for i, (w, h) in enumerate(((30, 9), (24, 8), (18, 8), (12, 7))):
        y = base - sum(hh for _, hh in ((30, 9), (24, 8), (18, 8), (12, 7))[:i + 1])
        sky.rect(px0 - w // 2 + 3, y + 3, px0 + w // 2 - 3, y + h, "#3a1426")
        sky.rect(px0 - w // 2 - 2, y + 1, px0 + w // 2 + 2, y + 3, "#2a0e1e")
    sky.rect(px0, base - 42, px0 + 1, base - 34, "#2a0e1e")
    sky.rect(0, 222, W, 256, "#3a1426")

    mid = Canvas(W, 192)
    VER = ["#3e0c18", "#6e1624", "#a8262c", "#d8413a", "#f2724a"]

    def post(cx, top, bot, w, tilt=0):
        for y in range(top, bot):
            o = int(tilt * (bot - y))
            mid.rect(cx - w // 2 - 1 + o, y, cx + w // 2 + 1 + o, y + 1, INK)
            mid.rect(cx - w // 2 + o, y, cx + w // 2 + o, y + 1, VER[2])
            mid.rect(cx - w // 2 + o, y, cx - w // 2 + 2 + o, y + 1, VER[4])  # sunset-lit edge (left: sun is centre)
            mid.rect(cx + w // 2 - 3 + o, y, cx + w // 2 + o, y + 1, VER[1])
        mid.rect(cx - w // 2 - 3, bot - 10, cx + w // 2 + 3, bot, "#3a2a2a")
        mid.hline(cx - w // 2 - 3, cx + w // 2 + 3, bot - 10, "#7a5a4a")

    # the gate: left half standing (two tiers of roof), right half fallen
    post(200, 60, MB + 1, 12)
    post(250, 60, MB + 1, 12)
    post(326, 86, MB + 1, 12, tilt=0.10)
    mid.rect(186, 100, 270, 108, INK)
    mid.rect(187, 101, 269, 107, VER[2])
    mid.hline(187, 269, 101, VER[4])
    roof(mid, 226, 60, 58, 16, "#2a1a22", "#c84a3a", INK, 8, tile="#3a2430")
    roof(mid, 226, 34, 42, 14, "#2a1a22", "#c84a3a", INK, 7, tile="#3a2430")
    mid.blk(222, 40, 232, 54, ["#5a3a18", "#8a6a2a", "#c8a04a", "#e8c46a", "#fce4a0"], INK)  # gold plaque
    # broken roof slab and rubble on the right
    for k in range(40):
        x = 290 + k
        y = 72 + k // 2
        mid.rect(x, y, x + 1, y + 8, "#2a1a22")
        mid.px(x, y + 8, "#c84a3a")
        mid.px(x, y, INK)
    for cx, s in ((350, 7), (366, 5), (380, 8), (300, 4), (396, 4)):
        mid.blk(cx - s, MB - s, cx + s, MB, ["#2a1e22", "#4a3638", "#6a5050", "#8a6a62", "#b08a7a"], INK)
    # bell tower on the right with a bronze bell
    for x in (452, 520):
        mid.rect(x - 3, 70, x + 3, MB + 1, INK)
        mid.rect(x - 2, 70, x + 2, MB + 1, "#5a3a2a")
        mid.vline(x - 2, 70, MB + 1, "#9a6a4a")
    roof(mid, 486, 70, 52, 20, "#2a1a22", "#c84a3a", INK, 8, tile="#3a2430")
    mid.rect(452, 76, 521, 79, "#3a2a1e")
    mid.vline(486, 79, 86, "#2a1a12")
    for y in range(86, 120):
        w = 9 + (y - 86) // 6
        mid.rect(486 - w - 1, y, 486 + w + 1, y + 1, INK)
        mid.rect(486 - w, y, 486 + w, y + 1, "#7a5a2a")
        mid.rect(486 - w, y, 486 - w + 3, y + 1, "#c8a04a")
        mid.rect(486 + w - 3, y, 486 + w, y + 1, "#4a3418")
    for y in (92, 104, 114):
        mid.hline(477, 496, y, "#4a3418")
    fx.append({"Kind": "Glint", "At": [[478, 96]], "Color": [255, 236, 170]})
    # a red maple on the far left
    trunk(mid, [(40, MB), (46, 130), (30, 90), (52, 50)], 5, "#2e1a18", "#5a3430", INK)
    trunk(mid, [(44, 110), (90, 86)], 2, "#2e1a18", "#5a3430", INK)
    MAPLE = ["#4a0e12", "#a82a1e", "#e85a2a", "#fca04a"]
    foliage(mid, 50, 46, 30, MAPLE, 31, 26)
    foliage(mid, 90, 80, 18, MAPLE, 32, 12)
    fx.append({"Kind": "Petals", "Tree": [56, 52, 34], "Count": 12, "Colours": [[232, 90, 42], [252, 160, 74], [168, 42, 30]]})
    # a stone lantern, lit
    cx, b = 140, MB - 2
    S = ["#2a1e22", "#4a3638", "#6a5050", "#8a6a62", "#b08a7a"]
    mid.blk(cx - 10, b - 6, cx + 10, b, S, INK)
    mid.blk(cx - 4, b - 24, cx + 4, b - 6, S, INK)
    mid.blk(cx - 8, b - 38, cx + 8, b - 24, S, INK)
    mid.rect(cx - 4, b - 35, cx + 4, b - 27, "#ff9a3a")
    mid.rect(cx - 2, b - 33, cx + 2, b - 29, "#fff4c8")
    roof(mid, cx, b - 38, 14, 6, S[1], S[3], INK, 3)
    fx.append({"Kind": "Glow", "Size": 8, "Strength": 1, "At": [[cx, b - 31]]})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#8a5a4a", "#7a4e40", "#6a4438", "#5c3a32"], "#3a221e", "#b07a5a", "#fcc480", "#d8946a",
                ("#c88a6a", "#7a4e40", INK), ("#4a2e2e", "#402828", "#362222"), "#1e1012", moss=("#6a5a2a", "#8a7a3a"))
    fx += [{"Kind": "Embers", "Count": 10}, {"Kind": "Mist", "Count": 2, "Color": [240, 210, 190], "Y": 18, "Speed": 5}]
    return sky, mid, fl, cloud_strip(rng, ("#f49060", "#c8484a", "#8a2a3e"), "#fcc480"), fog_strip("#f8b070", 0.3), fx


# ============================================================================ THE GREAT FORGE
@scene
def GreatForge():
    rng = np.random.default_rng(55)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#0a0406"), (80, "#1e0a0a"), (150, "#3e120c"), (200, "#7a2410"), (230, "#a8401a"), (256, "#4a160c")])
    # cavern ceiling teeth and rock columns
    for x in range(0, W, 3):
        h = int(18 + 14 * np.sin(x * 0.05) + 10 * np.sin(x * 0.17) + rng.integers(0, 6))
        sky.rect(x, 0, x + 3, h, "#140808")
        sky.px(x + 1, h, "#3a1410")
    falls = []
    for x in (110, 300, 470):
        sky.rect(x - 5, 0, x + 6, 256, "#2a0e0c")
        sky.vline(x - 5, 0, 256, "#5a1e12")
        sky.rect(x - 2, 20, x + 3, 205, "#f26a1a")  # lava falls
        sky.rect(x - 1, 20, x + 2, 205, "#fca43a")
        sky.vline(x, 20, 205, "#fff0a0")
        falls.append([x - 2, 20, 5, 185])
    fx.append({"Kind": "Flow", "At": falls, "Color": [255, 240, 160], "Speed": 40})
    # distant forge towers with glowing windows
    for cx, h, w in ((40, 120, 34), (200, 90, 40), (390, 110, 36), (540, 80, 30)):
        sky.rect(cx - w // 2, 210 - h, cx + w // 2, 256, "#1a0a0a")
        sky.hline(cx - w // 2, cx + w // 2, 210 - h, "#4a1a10")
        for wy in range(210 - h + 8, 205, 12):
            sky.rect(cx - 4, wy, cx + 4, wy + 4, "#e8541a")
            sky.rect(cx - 2, wy + 1, cx + 2, wy + 3, "#fcb24a")
    hs = ridge(sky, 214, 6, 3, C("#120606"), C("#5a1e10"), 2.0)
    sky.rect(0, 214, W, 256, "#120606")
    dgrad(sky, 200, 214, "#7a2410", "#a8401a", 2)

    mid = Canvas(W, 192)
    IRON = ["#141018", "#241e2a", "#3a3240", "#524858", "#7a6e80"]
    # the great furnace on the left: a brick dome with a glowing mouth
    for y in range(40, MB + 1):
        w = int(70 * min(1, ((y - 40) / 50) ** 0.5))
        mid.rect(80 - w - 1, y, 80 + w + 1, y + 1, INK)
        mid.rect(80 - w, y, 80 + w, y + 1, "#4a2018")
        for bx in range(80 - w + ((y // 6) % 2) * 6, 80 + w, 12):
            mid.px(bx, y, "#2a100c")
        if y % 6 == 0:
            mid.hline(80 - w, 80 + w, y, "#2a100c")
        mid.rect(80 + w - 6, y, 80 + w, y + 1, "#7a3420")
    mid.rect(70, 20, 90, 42, "#2a100c")  # chimney
    mid.hline(68, 92, 20, "#5a2a1a")
    mouth = [52, 118, 56, 48]
    mid.rect(50, 116, 110, MB - 24, INK)
    mid.rect(52, 118, 108, MB - 26, "#fca43a")
    mid.rect(58, 126, 102, MB - 30, "#fff0a0")
    fx.append({"Kind": "Pulse", "At": [mouth], "Color": [252, 120, 40]})
    fx.append({"Kind": "Glow", "Size": 14, "Strength": 1, "At": [[80, 140]]})
    # chains from the ceiling with a hanging crucible
    for x in (200, 236):
        for y in range(0, 92, 4):
            mid.rect(x - 1, y, x + 2, y + 3, IRON[3])
            mid.px(x, y + 1, IRON[0])
    mid.blk(190, 92, 246, 118, IRON, INK)
    mid.rect(194, 92, 242, 96, "#fca43a")
    mid.hline(196, 240, 92, "#fff0a0")
    # anvil on a stump, hammer leaning, sparks rising
    mid.blk(440, MB - 30, 470, MB, ["#2a1a12", "#4a3020", "#6a4430", "#8a5c40", "#a87a54"], INK)
    mid.blk(424, MB - 44, 488, MB - 34, IRON, INK)
    mid.blk(440, MB - 34, 472, MB - 30, IRON, INK)
    mid.rect(486, MB - 42, 500, MB - 38, IRON[2])
    mid.rect(436, MB - 46, 470, MB - 44, "#fca43a")  # glowing blade on the anvil
    mid.hline(438, 468, MB - 46, "#fff0a0")
    mid.line(500, MB, 516, MB - 50, "#4a3020", 2)
    mid.blk(506, MB - 62, 528, MB - 50, IRON, INK)
    fx.append({"Kind": "Sparks", "From": [[452, MB - 44], [460, MB - 44]], "Count": 14})
    # a rack of unfinished blades
    mid.rect(300, MB - 60, 380, MB - 56, "#3a2418")
    mid.rect(300, MB - 30, 380, MB - 26, "#3a2418")
    for x in range(308, 376, 10):
        mid.rect(x, MB - 70, x + 2, MB - 8, IRON[4])
        mid.vline(x + 2, MB - 70, MB - 8, IRON[2])
        mid.px(x, MB - 71, "#ffffff")
    for x in (302, 376):
        mid.rect(x, MB - 64, x + 3, MB + 1, "#2a1a12")
    # iron railing
    mid.rect(0, MB - 14, W, MB - 12, IRON[2])
    for x in range(0, W, 20):
        mid.rect(x, MB - 14, x + 2, MB + 1, IRON[1])

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#3a3240", "#342c3a", "#2e2834", "#28222e"], "#141018", "#5a4e62", "#fca43a", "#a8401a",
                ("#7a6e80", "#3a3240", INK), ("#241e2a", "#201a26", "#1a1620"), "#0a080c")
    for ci, y0 in enumerate((21, 33, 45)):
        for x in range(4 + ci * 9, W, 20):
            fl.px(x, y0 + 3, "#7a6e80")
            fl.px(x, y0 + 8, "#7a6e80")
    dgrad(fl, 50, 64, "#2a1010", "#a8401a", 3)
    fx += [{"Kind": "Embers", "Count": 12}, {"Kind": "Smoke", "From": [[80, 18]], "Count": 8, "Color": [50, 36, 40]}]
    return sky, mid, fl, cloud_strip(rng, ("#3a2420", "#2a1a18", "#1e1210"), "#5a3a2a", 6), fog_strip("#c85a2a", 0.3), fx


# ============================================================================ THE UNDERSHRINE
@scene
def Undershrine():
    rng = np.random.default_rng(66)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#06040c"), (90, "#120c20"), (160, "#1e1432"), (200, "#2a1c40"), (256, "#0e0a18")])
    for x in range(0, W, 2):  # stalactites
        h = int(16 + 10 * np.sin(x * 0.07) + (30 if (x * 7) % 53 < 4 else 0) + rng.integers(0, 5))
        sky.rect(x, 0, x + 2, h, "#0c0816")
        sky.px(x, h, "#2a1e44")
    # a far street of shops across the underground lake: lattice windows, warm light
    for x0 in range(0, W, 46):
        h = 40 + (x0 * 13) % 30
        sky.rect(x0, 184 - h, x0 + 42, 196, "#1a1028")
        roof(sky, x0 + 21, 184 - h, 24, 8, "#0c0816", "#5a3a6a", "#06040c", 3)
        for wy in range(184 - h + 8, 190, 10):
            for wx in range(x0 + 5, x0 + 38, 9):
                if rng.random() < 0.7:
                    sky.rect(wx, wy, wx + 6, wy + 6, "#e89a3a")
                    sky.vline(wx + 3, wy, wy + 6, "#7a4a1a")
                    sky.hline(wx, wx + 6, wy + 3, "#7a4a1a")
    sky.rect(0, 196, W, 256, "#0a0814")
    for x in range(0, W):  # reflections on the lake
        if rng.random() < 0.25:
            y = 198 + rng.integers(0, 18)
            sky.rect(x, y, x + rng.integers(2, 6), y + 1, "#e89a3a" if rng.random() < 0.6 else "#5a3a6a")

    mid = Canvas(W, 192)
    WOOD = ["#1a0e0a", "#2e1a12", "#4a2a1a", "#6a3e26", "#8a5634"]
    # left: a two-storey gambling hall front with lit lattice and short curtains
    mid.blk(0, 40, 130, MB, WOOD, INK)
    roof(mid, 64, 40, 74, 16, "#140a12", "#a8262c", INK, 7, tile="#2a1420")
    mid.rect(0, 108, 132, 112, "#140a12")
    mid.hline(0, 132, 108, "#a8262c")
    for x0, y0 in ((10, 56), (70, 56)):
        mid.rect(x0, y0, x0 + 46, y0 + 40, "#ffb25a")
        for k in range(x0, x0 + 46, 6):
            mid.vline(k, y0, y0 + 40, "#6a3e1a")
        for k in range(y0, y0 + 40, 8):
            mid.hline(x0, x0 + 46, k, "#6a3e1a")
    for k, x in enumerate(range(6, 126, 20)):  # curtains (noren) over the door
        mid.rect(x, 116, x + 18, 140, "#5a1a3a" if k % 2 else "#7a2448")
        mid.hline(x, x + 18, 116, "#a8262c")
        mid.disc(x + 9, 126, 3, "#d8b25a")
    mid.rect(0, 140, 130, MB, "#1a0e0a")
    # right: an altar with a great coin mirror on a stand
    mid.blk(440, MB - 20, 540, MB, WOOD, INK)
    mid.rect(446, MB - 20, 534, MB - 17, "#a8262c")
    for x in (452, 528):
        mid.rect(x - 2, 60, x + 2, MB - 20, "#a8262c")
        mid.vline(x - 2, 60, MB - 20, "#e85a4a")
    mid.rect(444, 56, 536, 62, INK)
    mid.rect(445, 57, 535, 61, "#a8262c")
    cx, cy = 490, 104
    mid.disc(cx, cy, 34, INK)
    mid.disc(cx, cy, 33, "#8a6a2a")
    mid.disc(cx, cy, 30, "#d8b25a")
    d = np.sqrt((mid.xx - cx) ** 2 + (mid.yy - cy) ** 2)
    mid.mask((d < 30) & ((mid.xx - cx) + (mid.yy - cy) < -14), "#fce4a0")
    mid.rect(cx - 8, cy - 8, cx + 8, cy + 8, INK)  # square hole of the coin
    mid.rect(cx - 7, cy - 7, cx + 7, cy + 7, "#1a1028")
    fx.append({"Kind": "Glint", "At": [[cx - 18, cy - 18]], "Color": [255, 250, 220]})
    # strings of lanterns across the hall
    _, l1 = rope(mid, 130, 70, 444, 66, 30, "#2a1a12", 5)
    _, l2 = rope(mid, 132, 112, 440, 110, 14, "#2a1a12", 4, body="#d8b25a", lit="#fce48a", core="#ffffff", band="#a87a2a")
    fx.append({"Kind": "Glow", "Size": 6, "Strength": 0.9, "At": [list(p) for p in l1 + l2]})
    # stalagmites near the back edge
    for cx, h in ((176, 26), (196, 14), (400, 20), (560, 34)):
        for y in range(MB - h, MB + 1):
            w = (y - (MB - h)) // 3
            mid.rect(cx - w - 1, y, cx + w + 2, y + 1, INK)
            mid.rect(cx - w, y, cx + w + 1, y + 1, "#2a1e44")
            mid.px(cx - w, y, "#4a3a6a")

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#4a2a1e", "#42261a", "#3a2216", "#321e14"], "#1e100a", "#e89a3a", "#a8262c", "#6a1a1e",
                ("#c8343a", "#6a1a1e", INK), ("#24183a", "#1e1432", "#18102a"), "#0a0814", wood=True)
    fx += [{"Kind": "Fireflies", "Count": 12}, {"Kind": "Mist", "Count": 3, "Color": [140, 110, 190], "Y": 16, "Speed": 4}]
    return sky, mid, fl, cloud_strip(rng, ("#2a1e44", "#1e1432", "#140e24"), "#3a2a5a", 4), fog_strip("#7a5aa0", 0.3), fx


# ============================================================================ SUNWING KEEP
@scene
def SunwingKeep():
    rng = np.random.default_rng(23)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#2456a4"), (70, "#3c7acc"), (130, "#72aee6"), (180, "#b4d8f4"), (256, "#e4f2fc")])
    d = np.sqrt((sky.xx - 110) ** 2 + (sky.yy - 52) ** 2)
    sky.mask((d < 30) & ((sky.xx + sky.yy) % 2 == 0), "#c8e4fc")
    sky.mask(d < 16, "#fff8e0")
    sky.mask(d < 13, "#ffffff")
    # far floating peaks
    for cx, cy, w in ((300, 96, 34), (520, 112, 22), (150, 118, 20)):
        for y in range(cy, cy + w):
            ww = int(w * (1 - (y - cy) / w) ** 0.8)
            sky.rect(cx - ww, y, cx + ww, y + 1, "#8aa8cc")
            sky.px(cx - ww, y, "#c8dcf0")
        sky.rect(cx - w, cy - 3, cx + w, cy, "#6a9a6a")
    # the sea of clouds
    for band, (base, cols) in enumerate(((150, ("#ffffff", "#d4e4f4", "#a8c4e0")), (172, ("#f4f8fc", "#c8daf0", "#98b4d8")))):
        r = np.random.default_rng(band + 4)
        x = -10
        while x < W + 10:
            rr = r.integers(10, 22)
            for dx in range(-rr, rr + 1):
                for dy in range(-rr, rr + 1):
                    if dx * dx + (dy * 1.5) ** 2 < rr * rr and 0 <= base + dy < 256 and 0 <= x + dx < W:
                        c = cols[0] if dy < -rr * 0.3 else (cols[1] if dy < rr * 0.4 else cols[2])
                        sky.a[base + dy, x + dx] = C(c)
            x += rr + r.integers(2, 10)
        sky.rect(0, base + 8, W, 256, cols[2])

    mid = Canvas(W, 192)
    WALL, ROOF, GOLD = ["#8a94a8", "#b4bcd0", "#d8dce8", "#eef0f6", "#ffffff"], "#2a3a5a", "#e8c45a"
    # stone base (big fitted stones) along the bottom
    for y0 in range(MB - 20, MB + 1, 10):
        for x0 in range((y0 // 10 % 2) * 14, W, 28):
            mid.blk(x0 + 1, y0 + 1, x0 + 27, y0 + 9, ["#4a5268", "#6a7288", "#8a92a8", "#a8b0c4", "#c8d0e0"], "#2a3044")
    # the keep (right): three tiers, white walls, dark curved roofs, gold fish ornaments on the top
    cx = 452
    for i, (w, h, y) in enumerate(((70, 40, MB - 20), (54, 34, MB - 60), (38, 30, MB - 94))):
        mid.blk(cx - w, y - h, cx + w, y, ["#9aa2b6", "#c4cad8", "#e8ecf4", "#f4f6fa", "#ffffff"], INK)
        for wx in range(cx - w + 10, cx + w - 8, 18):
            mid.rect(wx, y - h + 10, wx + 8, y - h + 18, "#2a3044")
            mid.vline(wx + 4, y - h + 10, y - h + 18, "#8a94a8")
        roof(mid, cx, y - h, w + 14, 10, ROOF, "#6a84b8", INK, 7, tile="#3a4e78")
    top = MB - 124 - 10
    roof(mid, cx, MB - 124, 52, 22, ROOF, "#6a84b8", INK, 9, tile="#3a4e78")
    for dx in (-30, 30):
        mid.rect(cx + dx - 2, top - 8, cx + dx + 3, top - 1, GOLD)
        mid.px(cx + dx + (2 if dx > 0 else -2), top - 9, "#fff4c0")
    fx.append({"Kind": "Glint", "At": [[cx - 30, top - 6], [cx + 30, top - 6]], "Color": [255, 248, 200]})
    # a watchtower on the left
    mid.blk(40, 70, 104, MB - 20, ["#9aa2b6", "#c4cad8", "#e8ecf4", "#f4f6fa", "#ffffff"], INK)
    roof(mid, 72, 70, 44, 14, ROOF, "#6a84b8", INK, 7, tile="#3a4e78")
    for wx in (52, 80):
        mid.rect(wx, 90, wx + 12, 100, "#2a3044")
    # windswept pine at the far left
    trunk(mid, [(10, MB - 20), (20, 110), (8, 80), (30, 56)], 4, "#3a2a22", "#6a4a3a", INK)
    for (fx_, fy, fr) in ((30, 52, 16), (6, 76, 12), (48, 64, 12)):
        foliage(mid, fx_, fy, fr, ["#0e2a22", "#1e4a36", "#2e6a46", "#4a8a5a"], int(fx_ + fy), 10, 1.4)
    # banner poles (cloth animated) and gold Petals blowing past
    fx.append({"Kind": "Banners", "At": [banner_pole(mid, 196, 60, MB - 20, 46), banner_pole(mid, 340, 60, MB - 20, 46)], "H": 46, "W": 9,
               "Color": [36, 66, 140], "Trim": [232, 196, 90]})
    fx.append({"Kind": "Petals", "Tree": [288, 10, 280], "Count": 10, "Colours": [[255, 255, 255], [246, 220, 140]]})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#a8b0c4", "#9aa2b6", "#8c94a8", "#7e869c"], "#5a6278", "#c8d0e0", "#ffffff", "#e4e8f0",
                ("#d8dce8", "#8a92a8", INK), ("#6a7288", "#5e667c", "#525a70"), "#2a3044")
    return sky, mid, fl, puffy_strip(rng, ("#ffffff", "#dce8f4")), fog_strip("#ffffff", 0.36), fx


# ============================================================================ PRACTICE HALL
@scene
def PracticeHall():
    rng = np.random.default_rng(8)
    fx = []
    sky = Canvas(W, 256)
    # the hall's back wall: dark ceiling beams, plank wall, a row of paper windows with moonlight behind
    sky_bands(sky, [(0, "#1a100a"), (60, "#2e1c12"), (256, "#4a2e1c")])
    for x in range(0, W, 12):
        sky.vline(x, 40, 256, "#3a2416")
        sky.vline(x + 1, 40, 256, "#5a3a24")
    for y in (40, 46, 150, 156):
        sky.rect(0, y, W, y + 4, "#1e120a")
        sky.hline(0, W, y, "#6a4a30")
    for x0 in range(20, W, 92):
        sky.rect(x0 - 2, 60, x0 + 74, 140, "#1e120a")
        sky.rect(x0, 62, x0 + 72, 138, "#c8d4e8")
        dgrad(sky, 62, 138, "#dce4f4", "#a8b8d8", 3, x0, x0 + 72)
        for k in range(x0, x0 + 73, 12):
            sky.vline(k, 62, 138, "#3a2416")
        for k in range(62, 139, 15):
            sky.hline(x0, x0 + 72, k, "#3a2416")
        sky.rect(x0 + 40, 70, x0 + 44, 132, "#8a9ab8")  # a branch shadow on the paper
        sky.line(x0 + 44, 90, x0 + 62, 76, "#8a9ab8")
    sky.rect(0, 170, W, 256, "#3a2416")
    for x in range(0, W, 40):
        sky.rect(x, 170, x + 38, 210, "#4a2e1c")
        sky.hline(x, x + 38, 170, "#6a4a30")

    mid = Canvas(W, 192)
    WOOD = ["#2a1a10", "#4a2e1c", "#6a4428", "#8a5c36", "#b07a4a"]
    # pillars
    for x in (0, 140, 430, 566):
        mid.blk(x, 0, x + 10, MB, WOOD, INK)
    # hanging scroll with abstract brush strokes
    mid.blk(262, 20, 314, 110, ["#a89a7a", "#d8ccaa", "#ece4cc", "#f4eedc", "#fffaf0"], INK)
    for y, (x0, x1) in ((36, (276, 300)), (50, (282, 292)), (64, (270, 304)), (82, (284, 290))):
        mid.rect(x0, y, x1, y + 3, "#1a120c")
        mid.px(x1, y + 3, "#1a120c")
    mid.vline(287, 40, 96, "#1a120c")
    mid.rect(258, 18, 318, 20, "#4a2e1c")
    mid.rect(258, 110, 318, 113, "#4a2e1c")
    # weapon rack with practice swords and staffs (left)
    mid.rect(30, 70, 126, 74, WOOD[2])
    mid.rect(30, 120, 126, 124, WOOD[2])
    for x in (32, 122):
        mid.rect(x, 64, x + 4, MB - 30, WOOD[1])
    for k, x in enumerate(range(44, 116, 12)):
        mid.rect(x, 56 if k % 2 else 46, x + 3, MB - 32, "#c8a878" if k % 2 else "#a8805a")
        mid.vline(x + 2, 56 if k % 2 else 46, MB - 32, "#6a4a30")
    # training dummy
    mid.blk(184, 70, 196, MB, WOOD, INK)
    for y in (94, 120):
        mid.blk(172, y, 208, y + 5, WOOD, INK)
    mid.rect(182, 64, 198, 70, "#d8c4a0")
    # a great drum on a stand (right)
    mid.blk(470, MB - 40, 540, MB, WOOD, INK)
    mid.disc(505, MB - 76, 34, INK)
    mid.disc(505, MB - 76, 33, "#8a3a22")
    mid.disc(505, MB - 76, 26, "#e8dcc0")
    mid.disc(505, MB - 76, 22, "#f4ecd8")
    for a in range(0, 360, 30):
        mid.px(505 + 30 * np.cos(np.radians(a)), MB - 76 + 30 * np.sin(np.radians(a)), "#d8b25a")
    # paper floor lamps, lit
    lamps = []
    for cx in (226, 364):
        mid.rect(cx - 1, MB - 10, cx + 2, MB, WOOD[0])
        mid.blk(cx - 7, MB - 34, cx + 7, MB - 10, ["#c88a3a", "#e8b05a", "#fcd47a", "#fce8a8", "#fff4d0"], INK)
        mid.vline(cx, MB - 34, MB - 10, "#c88a3a")
        lamps.append([cx, MB - 22])
    fx.append({"Kind": "Glow", "Size": 9, "Strength": 0.8, "At": lamps})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#b07a4a", "#a0703e", "#926636", "#845c30"], "#5a3a20", "#c8925a", "#e8c48a", "#c8a070",
                ("#8a5c36", "#4a2e1c", INK), ("#3a2416", "#342012", "#2e1c10"), "#1a100a", wood=True)
    fx += [{"Kind": "Grid", "Every": 20}]
    return sky, mid, fl, Canvas(448, 40), fog_strip("#e8c48a", 0.12), fx


# ============================================================================ CRIMSON BATTLEFIELD
@scene
def CrimsonBattlefield():
    rng = np.random.default_rng(77)
    fx = []
    sky = Canvas(W, 256)
    sky_bands(sky, [(0, "#140306"), (70, "#3a080e"), (130, "#741612"), (178, "#b83218"), (206, "#e8742e"), (222, "#f6a84a"), (256, "#4a0e0c")])
    # a huge low sun, cut by bars of smoke
    sx, sy, sr = 372, 176, 46
    d = np.sqrt((sky.xx - sx) ** 2 + (sky.yy - sy) ** 2)
    for r0, r1, col, pat in ((sr, sr + 8, "#f0843a", 1), (sr + 8, sr + 20, "#d85a26", 2), (sr + 20, sr + 34, "#a83a1c", 3)):
        m = (d >= r0) & (d < r1)
        if pat == 1:
            m &= (sky.xx + sky.yy) % 2 == 0
        elif pat == 2:
            m &= (sky.xx % 2 == 0) & (sky.yy % 2 == 0)
        else:
            m &= (sky.xx % 4 == 0) & (sky.yy % 2 == 0)
        sky.mask(m, col)
    sky.mask(d < sr, "#ffd27a")
    sky.mask((d < sr) & (sky.yy > sy + 8), "#ffb85a")
    sky.mask((d < sr) & (sky.yy > sy + 24), "#ff9a42")
    sky.mask((d < sr - 6) & ((sky.xx - sx) + (sky.yy - sy) < -sr * 0.7), "#fff2c0")
    for y, x0, x1 in ((150, 300, 470), (163, 280, 430), (171, 340, 520), (186, 296, 446), (196, 330, 500)):
        streak(sky, x0, x1, y, "#5a1410", "#c8501e")
    for y, x0, x1 in ((60, 20, 180), (84, 120, 300), (40, 420, 570), (104, 440, 560)):
        streak(sky, x0, x1, y, "#2a0608", "#6a1a14")
    # smoke columns rising from far fires, leaning on the wind
    for bx, base, top in ((90, 206, 30), (236, 212, 70), (520, 204, 20)):
        for y in range(top, base):
            t = (base - y) / (base - top)
            cx = bx + int(t * t * 70)
            w = int(4 + t * 22)
            for x in range(cx - w, cx + w):
                edge = abs(x - cx) / max(1, w)
                if BAYER[y % 4][x % 4] < (1 - edge) * (0.95 - t * 0.55):
                    sky.px(x, y, "#2a0a0c" if (x + y) % 5 else "#4a1612")
        sky.rect(bx - 2, base - 4, bx + 3, base, "#ffb85a")
    # a ruined keep on the far hill, towers snapped off
    hill = ridge(sky, 206, 10, 9, C("#3a0c10"), C("#8a2a1a"), 1.2)
    for cx, h, w, snap in ((60, 64, 16, 1), (96, 40, 26, 0), (134, 78, 14, 1), (170, 34, 20, 0), (470, 46, 14, 1), (500, 30, 24, 0)):
        top = 206 - h
        sky.rect(cx - w // 2, top, cx + w // 2, 210, "#2a080c")
        for x in range(cx - w // 2, cx + w // 2):
            j = (x * 7 + cx) % 9 if snap else (2 if (x - cx) % 6 < 3 else 0)
            sky.rect(x, top - j, x + 1, top, "#2a080c")
            sky.px(x, top - j, "#6a1e16")
        for wy in range(top + 6, 200, 12):
            sky.rect(cx - 1, wy, cx + 2, wy + 4, "#e8541a" if rng.random() < 0.5 else "#140306")
    ridge(sky, 222, 6, 4, C("#1e0608"), C("#5a1410"), 2.2)
    sky.rect(0, 226, W, 256, "#1e0608")

    mid = Canvas(W, 192)
    STONE = ["#1a0c10", "#2e1a1e", "#46282a", "#5e3a36", "#7e5246"]
    RIM = "#ff8a4a"
    # left: a broken curtain wall with a collapsed arch
    for x0, y0, x1 in ((0, 70, 40), (40, 52, 84), (84, 88, 120), (120, 120, 150)):
        mid.blk(x0, y0, x1, MB, STONE, INK)
        for x in range(x0, x1):  # a jagged broken top lit by the fires
            j = (x * 5 + y0) % 7
            mid.rect(x, y0 - j, x + 1, y0, STONE[2])
            mid.px(x, y0 - j - 1, INK)
            if j > 3:
                mid.px(x, y0 - j, RIM)
        for y in range(y0 + 8, MB, 10):
            off = 0 if (y // 10) % 2 else 9
            mid.hline(x0, x1, y, STONE[0])
            for x in range(x0 + off, x1, 18):
                mid.vline(x, y, y + 10, STONE[0])
    mid.rect(48, 120, 78, MB, INK)  # the arch, with the far sky's fire through it
    mid.disc(63, 120, 15, INK)
    mid.rect(50, 122, 76, MB, "#3a0c10")
    mid.disc(63, 122, 13, "#3a0c10")
    mid.rect(50, 160, 76, MB, "#e8742e")
    mid.rect(50, 168, 76, MB, "#b83218")
    for k in range(6):  # cracks
        cx = 10 + k * 22
        for j in range(8):
            mid.px(cx + (j % 3) - 1, 100 + k * 7 + j, INK)
    pole = banner_pole(mid, 30, 34, 72, 28, pole="#2a1a14", cap="#c8a050")
    fx.append({"Kind": "Banners", "At": [list(pole)], "H": 28, "W": 8, "Color": [168, 38, 44], "Trim": [40, 20, 24]})
    # a bonfire in a ring of rubble
    fire = [214, MB - 14]
    for k, (dx, h) in enumerate(((-16, 6), (-9, 9), (-2, 8), (6, 10), (13, 7))):
        mid.blk(fire[0] + dx, MB - h, fire[0] + dx + 7, MB, STONE, INK)
    for y in range(MB - 30, MB - 6):
        t = (MB - 6 - y) / 24
        w = int(9 * (1 - t) + 1)
        sway = int(2 * math.sin(y * 0.6))
        mid.rect(fire[0] - w + sway, y, fire[0] + w + sway, y + 1, "#e8541a")
        mid.rect(fire[0] - w // 2 + sway, y, fire[0] + w // 2 + sway + 1, y + 1, "#fcb24a")
        if w > 4:
            mid.rect(fire[0] - 1 + sway, y, fire[0] + 2 + sway, y + 1, "#fff0a0")
    fx.append({"Kind": "Glow", "Size": 12, "Strength": 1, "At": [fire], "Color": [255, 110, 40]})
    # a giant broken greatsword stuck in the field behind the fight
    gx = 340
    for y in range(36, MB - 2):
        w = 7 if y > 50 else 7 - (50 - y) // 3
        mid.rect(gx - w - 1, y, gx + w + 2, y + 1, INK)
        mid.rect(gx - w, y, gx + w + 1, y + 1, "#5e5a6e")
        mid.rect(gx - w, y, gx - w + 2, y + 1, "#a8a4b8")
        mid.px(gx, y, "#3a3648")
        mid.rect(gx + w - 1, y, gx + w + 1, y + 1, RIM)
    for y in range(36, 30, -1):  # snapped tip
        mid.rect(gx - 3 + (36 - y), y, gx + 5, y + 1, INK)
    mid.rect(gx - 18, MB - 22, gx + 19, MB - 16, INK)  # the guard half sunk in the ground
    mid.rect(gx - 17, MB - 21, gx + 18, MB - 17, "#7a3a2a")
    mid.hline(gx - 17, gx + 18, MB - 21, "#c8a050")
    for k in range(5):  # a crack down the blade
        mid.px(gx + (k % 2), 80 + k * 3, INK)
    fx.append({"Kind": "Glint", "At": [[gx - 5, 60]], "Color": [255, 236, 200]})
    # right: two standing columns, one snapped, one toppled across the rubble
    for cx, top in ((440, 40), (520, 96)):
        mid.blk(cx - 10, top, cx + 10, MB, STONE, INK)
        mid.rect(cx - 13, MB - 8, cx + 13, MB, STONE[1])
        for x in range(cx - 10, cx + 10, 4):
            mid.vline(x, top + 2, MB - 8, STONE[1])
        for x in range(cx - 10, cx + 10):
            j = (x * 3) % 5
            mid.rect(x, top - j, x + 1, top, STONE[3])
            mid.px(x, top - j - 1, INK)
        mid.vline(cx + 9, top, MB, RIM)
    mid.rect(452, MB - 18, 512, MB - 6, INK)
    mid.rect(453, MB - 17, 511, MB - 7, STONE[2])
    mid.hline(453, 511, MB - 17, RIM)
    for x in range(456, 510, 6):
        mid.vline(x, MB - 16, MB - 7, STONE[1])
    fire2 = [560, MB - 10]
    for y in range(MB - 22, MB - 2):
        t = (MB - 2 - y) / 20
        w = int(6 * (1 - t) + 1)
        mid.rect(fire2[0] - w, y, fire2[0] + w, y + 1, "#e8541a")
        mid.rect(fire2[0] - w // 2, y, fire2[0] + w // 2 + 1, y + 1, "#fcb24a")
    fx.append({"Kind": "Glow", "Size": 9, "Strength": 0.9, "At": [fire2], "Color": [255, 110, 40]})
    # a broken banner pole leaning, spears and arrows stuck in the ground near the back edge
    mid.line(392, MB, 414, MB - 70, INK, 3)
    mid.line(392, MB, 414, MB - 70, "#3a2418", 1)
    for x, h, lean in ((160, 22, 4), (176, 16, -3), (268, 18, 5), (404, 14, -2), (486, 20, 3), (546, 16, -4)):
        mid.line(x, MB, x + lean, MB - h, INK, 2)
        mid.px(x + lean, MB - h - 1, "#c8c4d8")
    fx.append({"Kind": "Smoke", "From": [[fire[0], MB - 32], [fire2[0], MB - 24]], "Count": 14, "Color": [60, 30, 34]})

    fl = Canvas(W, 64)
    floor_tiles(fl, rng, ["#4a2a26", "#422420", "#3a1e1a", "#321a16"], "#1a0a08", "#7a3a2a", "#e8742e", "#5a1a14",
                ("#6a2e24", "#3a1610", INK), ("#2e1a1a", "#281616", "#221212"), "#0e0606")
    for _ in range(26):  # glowing cracks in the scorched stone
        x, y = rng.integers(0, W), rng.integers(2, 15)
        for k in range(rng.integers(4, 10)):
            fl.px(x + k, y + ((k * 3) % 3) - 1, "#fc8a3a" if k % 3 else "#fff0a0")
            fl.px(x + k, y + ((k * 3) % 3), "#1a0a08")
    dgrad(fl, 50, 64, "#2a0c0a", "#7a2410", 3)
    fx += [
        {"Kind": "Embers", "Count": 18},
        {"Kind": "Snow", "Count": 26, "Color": [120, 100, 100]},
        {"Kind": "Mist", "Count": 3, "Color": [120, 30, 30], "Y": 26, "Speed": 7},
        {"Kind": "Flash", "Every": 9, "Color": [255, 120, 80]},
    ]
    return sky, mid, fl, cloud_strip(rng, ("#3a0c10", "#2a080c", "#1e0608"), "#7a2418", 8), fog_strip("#c83a1e", 0.34), fx


# ============================================================================ effects -> Lua
def lua(v, depth=0):
    if isinstance(v, dict):
        keys = ["Kind"] + [k for k in v if k != "Kind"]
        return "{ " + ", ".join(f"{k} = {lua(v[k], depth + 1)}" for k in keys if k in v) + " }"
    if isinstance(v, (list, tuple)):
        return "{ " + ", ".join(lua(x, depth + 1) for x in v) + " }"
    if isinstance(v, str):
        return f'"{v}"'
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (float, np.floating)):
        return ("%.2f" % v).rstrip("0").rstrip(".")
    return str(int(v))


def write_lua(name, fx):
    path = os.path.join(ROOT, "duels", "shared", "Maps", name + ".lua")
    src = open(path, encoding="utf-8").read()
    body = "\tEffects = { -- written by tools/map_art.py (positions are MID or SKY art pixels)\n" + "".join(
        f"\t\t{lua(e)},\n" for e in fx) + "\t},\n"
    new, n = re.subn(r"\tEffects = \{.*?\n\t\},\n", lambda m: body, src, count=1, flags=re.S)
    assert n == 1, name
    open(path, "w", encoding="utf-8", newline="\n").write(new)


if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for name, fn in SCENES.items():
        if only and name not in only:
            continue
        lua_path = os.path.join(ROOT, "duels", "shared", "Maps", name + ".lua")
        if not os.path.exists(lua_path):
            print("skip", name, "(retired stage)")
            continue
        if "Painted = true" in open(lua_path, encoding="utf-8").read():
            print("skip", name, "(a painted stage now: tools/painted_maps.py)")
            continue
        sky, mid, fl, cloud, fog, fx = fn()
        print(save(name, sky, mid, fl, cloud, fog, OUT))
        fore_art.paint(name)
        fore_art.preview(name)
        if "--lua" in sys.argv:
            write_lua(name, fx)
