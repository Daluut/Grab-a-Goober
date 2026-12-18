"""Shared pixel-art kit for the Anime Duels stage atlases (tools/map_art.py; tools/arena_art.py drew the first one).

Every stage is one 1024 x 512 atlas in the same layout as the Lantern Shrine:
  SKY    x 0-575    y   0-255   opaque     far backdrop
  MID    x 0-575    y 256-447   alpha      the props behind the fighters (bottom row = platform back edge)
  FLOOR  x 0-575    y 448-511   opaque     the platform: walk surface (feet at row 9) + front face
  CLOUD  x 576-1023 y   0-39    alpha      a strip the game drifts across the sky
  FOG    x 576-1023 y  40-63    alpha      a strip the game drifts along the back of the platform
Art is drawn at the fighters' pixel size: hard colour bands, ordered dither, dark ink outlines, light from one side.
"""
import math
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = 576
MB = 191  # MID: bottom row = the back edge of the platform
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def C(h):
    if not isinstance(h, str):
        return np.asarray(h, float)
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)] + [255], float)


def mix(a, b, t):
    a, b = C(a), C(b)
    c = a + (b - a) * t
    return "#%02x%02x%02x" % tuple(int(round(v)) for v in c[:3])


class Canvas:
    def __init__(s, w, h, fill=None):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4))
        if fill is not None:
            s.a[:] = C(fill)
        s.yy, s.xx = np.mgrid[0:h, 0:w]

    def px(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h:
            s.a[y, x] = C(c)

    def rect(s, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(max(0, x0)), int(max(0, y0)), int(min(s.w, x1)), int(min(s.h, y1))
        if x1 > x0 and y1 > y0:
            s.a[y0:y1, x0:x1] = C(c)

    def hline(s, x0, x1, y, c):
        s.rect(x0, y, x1, y + 1, c)

    def vline(s, x, y0, y1, c):
        s.rect(x, y0, x + 1, y1, c)

    def mask(s, m, c):
        s.a[m] = C(c)

    def line(s, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n):
            t = i / max(1, n - 1)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            s.rect(x - w // 2, y, x - w // 2 + w, y + 1, c)

    def blk(s, x0, y0, x1, y1, ramp, ink):
        """an outlined block lit from the top-left: ramp = dark .. light (at least 4 tones)"""
        s.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, ink)
        s.rect(x0, y0, x1, y1, ramp[2])
        s.rect(x0, y0, x1, y0 + 1, ramp[-1])
        s.rect(x0, y0, x0 + 1, y1, ramp[3])
        s.rect(x1 - 2, y0 + 1, x1, y1, ramp[1])

    def disc(s, cx, cy, r, c):
        s.mask((s.xx - cx) ** 2 + (s.yy - cy) ** 2 < r * r, c)


def dgrad(cv, y0, y1, c0, c1, steps=5, x0=0, x1=None):
    """vertical gradient as hard bands with an ordered dither between them"""
    x1 = cv.w if x1 is None else min(cv.w, x1)
    a, b = C(c0), C(c1)
    for y in range(max(0, y0), min(cv.h, y1)):
        t = (y - y0) / max(1, y1 - y0) * steps
        lo, fr = int(t), t - int(t)
        ca = a + (b - a) * lo / steps
        cb = a + (b - a) * min(lo + 1, steps) / steps
        xs = np.arange(x0, x1)
        m = BAYER[y % 4][xs % 4] < fr
        cv.a[y, x0:x1] = np.where(m[:, None], cb, ca)


def sky_bands(cv, stops, steps=4):
    """stops = [(y, colour), ...] top to bottom"""
    for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
        dgrad(cv, y0, y1, c0, c1, steps)


def ridge(cv, base, amp, seed, col, rim=None, freq=1.0, top=None, sharp=0.0):
    r = np.random.default_rng(seed)
    ph = r.random(4) * 6.28
    hs = []
    for x in range(cv.w):
        v = (0.55 * math.sin(x * 0.011 * freq + ph[0]) + 0.3 * math.sin(x * 0.029 * freq + ph[1])
             + 0.15 * math.sin(x * 0.071 * freq + ph[2]))
        if sharp:
            v = v * (1 - sharp) + sharp * (1 - 2 * abs(((x * 0.006 * freq + ph[3]) % 1) - 0.5) * 2)
        hs.append(int(base - amp * v))
    for x, h in enumerate(hs):
        cv.rect(x, h, x + 1, top if top else cv.h, col)
        if rim is not None and x > 0 and hs[x - 1] > h:
            cv.px(x, h, rim)
        elif rim is not None and x > 0 and hs[x - 1] == h and x % 3 == 0:
            cv.px(x, h, rim)
    return hs


def snowcaps(cv, hs, line, col, shade, seed=1):
    """snow from each ridge top down to a ragged snow line; slopes facing away from the light get the shade"""
    r = np.random.default_rng(seed)
    for x, h in enumerate(hs):
        ln = line + int(3 * math.sin(x * 0.21) + 2 * math.sin(x * 0.53)) + r.integers(0, 2)
        if h < ln:
            down = x > 0 and hs[x - 1] < h
            cv.rect(x, h, x + 1, ln, shade if down else col)
            if (x + ln) % 3 == 0:
                cv.px(x, ln, shade)


def stars(cv, rng, n, ymax, cols=("#ffffff", "#9a94d8", "#5e58a0")):
    for _ in range(n):
        x, y = rng.integers(0, cv.w), rng.integers(0, ymax)
        r = rng.random()
        cv.px(x, y, cols[0] if r < 0.2 else (cols[1] if r < 0.6 else cols[2]))


def moon(cv, mx, my, mr, halo=("#6a4a9a", "#4e3684", "#3a2870"), body=("#f6eed8", "#fffaf0", "#dcd0b8", "#bfb19a")):
    xx, yy = cv.xx, cv.yy
    d = np.sqrt((xx - mx) ** 2 + (yy - my) ** 2)
    for (r0, r1), col, pat in zip(((mr, mr + 10), (mr + 10, mr + 22), (mr + 22, mr + 34)), halo, (1, 2, 3)):
        m = (d >= r0) & (d < r1)
        if pat == 1:
            m &= (xx + yy) % 2 == 0
        elif pat == 2:
            m &= (xx % 2 == 0) & (yy % 2 == 0)
        else:
            m &= (xx % 4 == 0) & (yy % 2 == 0)
        cv.mask(m, col)
    disc = d < mr
    cv.mask(disc, body[0])
    cv.mask(disc & ((xx - mx) + (yy - my) * 0.4 < -mr * 0.55), body[1])
    cv.mask(disc & ((xx - mx) - (yy - my) * 0.3 > mr * 0.45), body[2])
    cv.mask(disc & ((xx - mx) - (yy - my) * 0.3 > mr * 0.72), body[3])
    return disc


def streak(cv, x0, x1, y, col, hi):
    cv.hline(x0, x1, y, col)
    cv.hline(x0 + 6, x1 - 6, y + 1, col)
    cv.hline(x0 + 4, x1 - 10, y - 1, hi)


def foliage(cv, cx, cy, rad, ramp, seed, n=26, spread=1.0, light=1):
    """clustered round blobs: ramp = outline, body, lit, highlight; light = +1 from the right, -1 from the left"""
    r = np.random.default_rng(seed)
    xx, yy = cv.xx, cv.yy
    for _ in range(n):
        ox, oy = r.normal(0, rad * spread), r.normal(0, rad * 0.45)
        cr = r.integers(max(2, rad // 3), rad // 2 + 2)
        X, Y = cx + ox, cy + oy
        d = np.sqrt((xx - X) ** 2 + ((yy - Y) * 1.3) ** 2)
        m = d < cr
        cv.mask(m, ramp[1])
        cv.mask(m & (d > cr - 1.2), ramp[0])
        k = light * (xx - X) - (yy - Y)
        cv.mask(m & (k > cr * 0.4), ramp[2])
        cv.mask(m & (k > cr * 0.9), ramp[3])


def trunk(cv, pts, w0, col, hi, ink):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n):
            t = i / max(1, n - 1)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            w = max(1, int(w0 * (1 - 0.6 * t)))
            cv.rect(x - w - 1, y, x + w + 1, y + 1, ink)
            cv.rect(x - w, y, x + w, y + 1, col)
            cv.px(x + w - 1, y, hi)


def pine(cv, cx, base, h, w, col, hi=None, snow=None):
    """a stacked-triangle conifer silhouette"""
    tiers = max(3, h // 9)
    for k in range(tiers):
        ty = base - h + k * (h // tiers)
        tw = int(w * (k + 1) / tiers)
        for j in range(h // tiers + 3):
            ww = int(tw * j / (h // tiers + 3))
            cv.rect(cx - ww, ty + j, cx + ww + 1, ty + j + 1, col)
            if hi is not None and ww > 1:
                cv.px(cx + ww, ty + j, hi)
            if snow is not None and j < 2:
                cv.rect(cx - ww, ty + j, cx + ww + 1, ty + j + 1, snow)
    cv.rect(cx - 1, base - 4, cx + 2, base, col)


def roof(cv, cx, y, half, h, col, edge, ink, lift=6, tile=None):
    """an east-asian curved roof: eaves sweep up at both ends; returns the eave row at the centre"""
    for x in range(cx - half, cx + half + 1):
        t = abs(x - cx) / max(1, half)
        up = int(round(lift * t ** 3))
        top = y - h + int(h * 0.9 * t)  # sloped top
        cv.rect(x, top - up, x + 1, y - up + 2, col)
        cv.px(x, top - up, ink)
        cv.px(x, y - up + 2, ink)
        cv.px(x, y - up + 1, edge)
        if tile is not None and x % 3 == 0:
            cv.rect(x, top - up + 1, x + 1, y - up, tile)
    cv.rect(cx - 2, y - h - 2, cx + 3, y - h + 1, ink)
    return y


def paper_lantern(cv, x, y, body="#d8413a", lit="#ff7a4a", core="#ffc27a", band="#a8262c", ink="#0c0a16", cap="#d8b25a"):
    """hangs from (x, y); returns its light centre"""
    cv.rect(x, y, x + 1, y + 3, ink)
    cv.rect(x - 3, y + 3, x + 4, y + 4, ink)
    cv.rect(x - 4, y + 4, x + 5, y + 12, ink)
    cv.rect(x - 3, y + 4, x + 4, y + 12, body)
    cv.rect(x - 2, y + 5, x + 1, y + 11, lit)
    cv.px(x - 1, y + 6, core)
    cv.hline(x - 3, x + 4, y + 7, band)
    cv.hline(x - 3, x + 4, y + 10, band)
    cv.rect(x - 3, y + 12, x + 4, y + 13, ink)
    cv.px(x, y + 13, cap)
    return (x, y + 8)


def rope(cv, x0, y0, x1, y1, sag, col, hang=0, **lantern):
    pts = []
    for i in range(201):
        t = i / 200
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t + sag * 4 * t * (1 - t)
        cv.px(x, y, col)
        pts.append((int(x), int(y)))
    lights = []
    for k in range(1, hang + 1):
        x, y = pts[int(200 * k / (hang + 1))]
        lights.append(paper_lantern(cv, x, y, **lantern))
    return pts, lights


def flags(cv, pts, every, cols, h=5):
    """little prayer flags along a rope"""
    out = []
    for i in range(0, len(pts), every):
        x, y = pts[i]
        c = cols[(i // every) % len(cols)]
        cv.rect(x - 2, y + 1, x + 2, y + 1 + h, c)
        cv.px(x + 1, y + h, mix(c, "#000000", 0.35))
        out.append((x, y))
    return out


def floor_tiles(fl, rng, tops, joint, fleck, rim, rimdots, lip, face, mortar, moss=None, wood=False):
    """the walk surface (rows 0-15), a lip (16-20) and a face of courses (21-63)"""
    rows = [0, 3, 7, 12, 16]
    for r in range(4):
        y0, y1 = rows[r], rows[r + 1]
        fl.rect(0, y0, W, y1, tops[r])
        tw = (26 + r * 6) if wood else (18 + r * 4)
        off = (r * 11) % tw
        for x in range(-off, W, tw):
            if not wood:
                fl.rect(x, y0, x + 1, y1, joint)
            elif rng.random() < 0.5:
                fl.rect(x, y0, x + 1, y1, joint)
            if rng.random() < 0.5:
                fl.px(x + 3 + rng.integers(0, tw - 6), y0 + rng.integers(0, max(1, y1 - y0)), fleck)
        fl.hline(0, W, y0, joint)
    fl.hline(0, W, 0, rim)
    for x in range(0, W, 2):
        fl.px(x, 1, rimdots)
    fl.rect(0, 16, W, 18, lip[0])
    fl.rect(0, 18, W, 20, lip[1])
    fl.rect(0, 20, W, 21, lip[2])
    for ci, (y0, y1) in enumerate(((21, 33), (33, 45), (45, 57))):
        bw = 40 if ci % 2 == 0 else 34
        off = 0 if ci % 2 == 0 else 17
        fl.rect(0, y0, W, y1, face[ci])
        for x in range(-off, W, bw):
            fl.rect(x, y0, x + 1, y1, mortar)
            fl.hline(x + 1, x + bw, y0, mix(face[ci], "#ffffff", 0.12))
            fl.rect(x + bw - 2, y0 + 1, x + bw, y1, mix(face[ci], "#000000", 0.25))
            if rng.random() < 0.35:
                cx, cy = x + rng.integers(6, bw - 6), y0 + 2
                for k in range(rng.integers(3, 7)):
                    fl.px(cx + (k % 2), cy + k, mortar)
            if moss and rng.random() < 0.4:
                mx0 = x + rng.integers(2, bw - 8)
                for k in range(rng.integers(2, 6)):
                    fl.px(mx0 + k, y0 + 1, moss[k % 2])
        fl.hline(0, W, y1 - 1, mortar)
    dgrad(fl, 52, 64, face[2], mix(face[2], "#000000", 0.6), 3)
    if moss:
        for x in range(0, W, 3):
            if rng.random() < 0.18:
                fl.rect(x, 17, x + rng.integers(2, 5), 19, moss[1])
                fl.px(x + 1, 20, moss[0])


def cloud_strip(rng, cols, hi, n=7, h=40):
    cloud = Canvas(448, h)
    for _ in range(n):
        cx, cy = rng.integers(20, 428), rng.integers(8, h - 10)
        ln = rng.integers(40, 110)
        for k in range(3):
            y = cy + k * 2
            x0, x1 = cx - ln // 2 + k * 6, cx + ln // 2 - k * 9
            for x in range(x0, x1):
                cloud.px(x % 448, y, cols[k])
                if k == 0 and (x + y) % 2 == 0:
                    cloud.px(x % 448, y - 1, hi)
    return cloud


def puffy_strip(rng, cols, n=9, h=40):
    """rounder day clouds (body, shade, outline)"""
    cloud = Canvas(448, h)
    for _ in range(n):
        cx, cy = rng.integers(0, 448), rng.integers(14, h - 8)
        for b in range(rng.integers(3, 6)):
            bx, by, br = cx + rng.integers(-24, 24), cy + rng.integers(-4, 3), rng.integers(5, 10)
            for dx in range(-br - 1, br + 2):
                for dy in range(-br - 1, br + 2):
                    d = math.hypot(dx, dy * 1.4)
                    x, y = (bx + dx) % 448, by + dy
                    if 0 <= y < h and d < br:
                        cloud.a[y, x] = C(cols[0] if dy < br * 0.3 else cols[1])
    return cloud


def fog_strip(col, dens=0.28, h=24):
    fog = Canvas(448, h)
    for y in range(h):
        d = 1 - abs(y - h / 2) / (h / 2)
        for x in range(448):
            wv = 0.5 + 0.5 * math.sin(x * 0.04 + y * 0.3) * math.sin(x * 0.013)
            if BAYER[y % 4][x % 4] < d * dens * wv:
                fog.px(x, y, col)
    return fog


def save(name, sky, mid, fl, cloud, fog, out_dir, roster=True):
    """writes <out_dir>/<name>.png (the atlas) and <name>_preview.png (one 16:9 screen at 3x)"""
    atlas = np.zeros((512, 1024, 4))
    atlas[0:256, 0:576] = sky.a
    atlas[256:448, 0:576] = mid.a
    atlas[448:512, 0:576] = fl.a
    atlas[0:40, 576:1024] = cloud.a
    atlas[40:64, 576:1024] = fog.a
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, name + ".png")
    Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8), "RGBA").save(path)
    SW, SH = 432, 243
    ox = (W - SW) // 2
    FLOOR_Y = 200
    canvas = Image.new("RGBA", (W, 300), (0, 0, 0, 255))
    im = lambda c: Image.fromarray(np.clip(c.a, 0, 255).astype(np.uint8), "RGBA")
    canvas.alpha_composite(im(sky), (0, FLOOR_Y - 9 - 186))
    canvas.alpha_composite(im(fog), (60, FLOOR_Y - 20))
    canvas.alpha_composite(im(cloud), (40, 60))
    canvas.alpha_composite(im(mid), (0, FLOOR_Y - 191))
    canvas.alpha_composite(im(fl), (0, FLOOR_Y))
    src = os.path.join(ROOT, "assets", "duels", "source", "roster")
    if roster and os.path.exists(os.path.join(src, "01_game.png")):
        feet = FLOOR_Y + 9
        p1 = Image.open(os.path.join(src, "01_game.png")).convert("RGBA")
        p2 = Image.open(os.path.join(src, "05_game.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
        canvas.alpha_composite(p1, (ox + 130 - p1.width // 2, feet - p1.height))
        canvas.alpha_composite(p2, (ox + 302 - p2.width // 2, feet - p2.height))
    canvas = canvas.crop((ox, FLOOR_Y + 9 + 52 - SH, ox + SW, FLOOR_Y + 9 + 52))
    canvas.resize((SW * 3, SH * 3), Image.NEAREST).save(os.path.join(out_dir, name + "_preview.png"))
    return path
