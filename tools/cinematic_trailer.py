"""PIXEL CLASH cinematic release trailer, animated from the game's own art (fighters, stages, big pictures, logo).

It is NOT gameplay footage and the end card says so; tools/trailer.py cuts the one made of real recordings.
No sound is put on it: the owner adds their own. Every cut sits on a beat, so it follows any song.
Run:  python tools/cinematic_trailer.py wide            1920 x 1080 (YouTube, the game page)
      python tools/cinematic_trailer.py tall            1080 x 1920 (TikTok, Shorts, Reels)
      ... --bpm 140        the song's beats per minute (120 = 39 s; faster songs make a shorter video)
      ... --still 8.2,12   only these moments (seconds at 120 bpm) as pictures, to look at
Out:  videos/out/pixel_clash_cinematic_<size>.mp4       needs ffmpeg, Pillow and numpy
"""
import argparse
import functools
import json
import math
import os
import random
import subprocess
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, "assets")
FONT = os.path.join(ROOT, "tools", "fonts", "PressStart2P-Regular.ttf")
FPS, LENGTH, DATE = 60, 39.0, "JANUARY 1"
COMMUNITY = "PIXEL CLASH OFFICIAL"  # the wide trailer ends on it, and is 3 s longer for it
FLOOR, SPR = 604, 1.3  # the ground line of the painted stages; how big a fighter's pixel is on them
W, H, TALL = 1920, 1080, False
NEAR, AFF = Image.NEAREST, Image.AFFINE

NAMES = ["KODI", "VOLT", "GANTO", "ODO", "BRAKKA", "SEIRYU", "MARLO", "NYX", "RIME", "SUMI", "TINK", "AUREL", "PIP", "GRIMHOLD", "TESSHIN", "KAGE", "VESPER"]
STAGES = [("LanternShrine", "MOONLIT SHRINE"), ("NeonRooftops", "NEON DOWNPOUR"), ("OldWood", "VERDANT RUINS"), ("GreatForge", "HEARTFIRE FOUNDRY"),
          ("SunwingKeep", "SUNWING SANCTUM"), ("BloodmoonThrone", "BLOODMOON THRONE"), ("SunkenTemple", "SUNKEN TEMPLE"), ("ShatteredRealm", "SHATTERED REALM")]
# fighter: (title, colour, dark, stage)
CAST = {
    "kodi": ("FROSTCLAW", (92, 200, 240), (10, 34, 62), "SunwingKeep"),
    "volt": ("STEEL VISOR", (70, 220, 250), (8, 26, 48), "NeonRooftops"),
    "ganto": ("IRON PRAYER", (250, 184, 50), (66, 22, 16), "OldWood"),
    "nyx": ("NIGHT SIGNAL", (170, 100, 250), (28, 12, 58), "ShatteredRealm"),
    "rime": ("FROST BLADE", (130, 226, 246), (10, 40, 70), "SunkenTemple"),
    "tink": ("SPARK WRENCH", (246, 150, 50), (62, 26, 10), "GreatForge"),
    "kage": ("TWIN SHADOW", (226, 44, 60), (20, 8, 16), "BloodmoonThrone"),
}
ORDER = ["kodi", "volt", "ganto", "nyx", "rime", "tink", "kage"]
WHITE, INK, GOLD, RED = (255, 255, 255), (12, 8, 18), (255, 206, 70), (232, 44, 56)


# ---------------------------------------------------------------- numbers
def clamp(x, a=0.0, b=1.0):
    return a if x < a else b if x > b else x


def span(t, a, b):
    return clamp((t - a) / (b - a))


def out(x, p=3):
    return 1 - (1 - x) ** p


def inout(x):
    return x * x * (3 - 2 * x)


def back(x):  # shoots past, settles
    return 1 + 2.7 * (x - 1) ** 3 + 1.7 * (x - 1) ** 2


def mix(a, b, k):
    return a + (b - a) * k


def mix3(a, b, k):
    return tuple(int(mix(p, q, k)) for p, q in zip(a, b))


def kick(t, at, length=0.35):  # 1 at the hit, dying away
    return (1 - (t - at) / length) ** 2 if at <= t < at + length else 0.0


def shake(t, power):
    if power <= 0:
        return 0, 0
    f = int(t * 60)
    r = random.Random(f * 7919)
    return r.uniform(-1, 1) * power, r.uniform(-1, 1) * power


# ---------------------------------------------------------------- pictures
@functools.lru_cache(None)
def strip(who, anim):
    return Image.open(os.path.join(A, "fighters", who, f"{who}_{anim}.png")).convert("RGBA")


@functools.lru_cache(None)
def pose(who, anim, n):
    im = strip(who, anim)
    n = (n - 1) % (im.width // 128)
    return im.crop((n * 128, 0, n * 128 + 128, 128))


@functools.lru_cache(None)
def flat(im_key, colour):
    im = pose(*im_key)
    o = Image.new("RGBA", im.size, colour + (0,))
    o.putalpha(im.getchannel("A").point(lambda v: 255 if v > 60 else 0))
    return o


@functools.lru_cache(None)
def picture(who, what):
    n = NAMES.index(who.upper()) + 1
    x, y, w, h = {"Bust": (0, 0, 256, 256), "Full": (256, 0, 256, 256), "Eyes": (0, 258, 256, 58)}[what]
    return Image.open(os.path.join(A, "duels", "v2", f"pictures_{n:02d}.png")).convert("RGBA").crop((x, y, x + w, y + h))


@functools.lru_cache(None)
def silhouette(who, what, colour):
    im = picture(who, what)
    o = Image.new("RGBA", im.size, colour + (0,))
    o.putalpha(im.getchannel("A"))
    return o


@functools.lru_cache(None)
def stage(name, look="clear"):
    p = os.path.join(A, "duels", "source", "maps", "painted", name)
    im = Image.open(p + (".jpg" if os.path.exists(p + ".jpg") else ".webp")).convert("RGB")
    if look == "deep":
        im = Image.eval(im.filter(ImageFilter.GaussianBlur(5)), lambda v: int(v * 0.42))
    if look == "dusk":
        im = Image.eval(im, lambda v: int(v * 0.72))
    return im


@functools.lru_cache(None)
def logo():
    return Image.open(os.path.join(A, "duels", "ui", "logo_pixelclash.png")).convert("RGBA")


@functools.lru_cache(None)
def swords():
    return Image.open(os.path.join(A, "duels", "ui", "community_logo.png")).convert("RGBA")


@functools.lru_cache(None)
def words(s, fill=WHITE, fill2=None, edge=INK, deep=2):
    """pixel lettering with an outline and a drop, one font pixel = one pixel (draw it with a whole-number size)"""
    f = ImageFont.truetype(FONT, 8)
    w = int(f.getlength(s)) + 4 + deep
    m = Image.new("L", (w, 14 + deep), 0)
    d = ImageDraw.Draw(m)
    d.fontmode = "1"
    d.text((2, 2), s, font=f, fill=255)
    o = Image.new("RGBA", m.size, (0, 0, 0, 0))
    e = m.filter(ImageFilter.MaxFilter(3))
    for k in range(deep, -1, -1):
        o.paste(edge + (255,), (k, k), e)
    g = Image.new("RGBA", m.size)
    gd = ImageDraw.Draw(g)
    for y in range(m.height):
        k = clamp((y - 2) / 7)
        k = 0 if k < 0.45 else 1 if k > 0.75 else 0.5
        c = tuple(int(mix(a, b, k)) for a, b in zip(fill, fill2 or fill))
        gd.line((0, y, m.width, y), fill=c + (255,))
    o.paste(g, (0, 0), m)
    return o


# ---------------------------------------------------------------- drawing
def put(cv, im, x, y, ax, ay, sx, sy=None, rot=0.0, alpha=1.0, skew=0.0, smooth=False):
    """im with its own point (ax, ay) at (x, y) on the canvas, scaled, turned (degrees) and slanted"""
    sy = sx if sy is None else sy
    if alpha <= 0.01 or abs(sx) < 0.01 or abs(sy) < 0.01:
        return
    c, s = math.cos(math.radians(rot)), math.sin(math.radians(rot))
    a, b = c * sx, -s * sy + skew * sy
    d, e = s * sx, c * sy
    pts = [(x + a * (u - ax) + b * (v - ay), y + d * (u - ax) + e * (v - ay)) for u in (0, im.width) for v in (0, im.height)]
    x0, x1 = max(0, math.floor(min(p[0] for p in pts))), min(cv.width, math.ceil(max(p[0] for p in pts)))
    y0, y1 = max(0, math.floor(min(p[1] for p in pts))), min(cv.height, math.ceil(max(p[1] for p in pts)))
    if x1 <= x0 or y1 <= y0:
        return
    det = a * e - b * d
    ia, ib, ic, ie = e / det, -b / det, -d / det, a / det
    ox, oy = x0 - x, y0 - y
    o = im.transform((x1 - x0, y1 - y0), AFF, (ia, ib, ia * ox + ib * oy + ax, ic, ie, ic * ox + ie * oy + ay), Image.BILINEAR if smooth else NEAR)
    m = o.getchannel("A")
    if alpha < 0.99:
        m = m.point(lambda v: int(v * alpha))
    cv.paste(o, (x0, y0), m)


def text(cv, s, x, y, size, rot=0.0, alpha=1.0, stretch=1.0, **kw):
    im = words(s, **kw)
    put(cv, im, x, y, im.width / 2, 7, size * stretch, size, rot, alpha)


def fit(s, share=0.9, most=99):
    """the biggest whole size at which s fits in that share of the picture's width"""
    return max(2, min(most, int(W * share / (words(s).width))))


def slam(cv, t, at, s, x, y, size, until=99.0, rot=0.0, **kw):
    """words that land hard at `at`, breathe, and are cut off at `until`"""
    if at <= t < until:
        k = span(t, at, at + 0.13)
        z = mix(2.6, 1, out(k, 4)) + 0.015 * (t - at)
        sx, sy = shake(t, 16 * kick(t, at + 0.05, 0.3))
        text(cv, s, x + sx, y + sy, size * z, rot, clamp(k * 3), **kw)


class Cam:
    """looks at a point of the stage (its own pixels); never past the painting's edge"""

    def __init__(self, x, y, zoom, rot=0.0, jolt=(0, 0)):
        least = max(W / 1344, H / 756) * 1.03
        self.z = max(zoom * (1.28 if TALL else 1.0), least)
        self.rot = rot
        m = 1 + abs(rot) * 0.02
        hw, hh = W / 2 / self.z * m, H / 2 / self.z * m
        self.x = clamp(x + jolt[0] / self.z, min(hw, 672), max(1344 - hw, 672))
        self.y = clamp(y + jolt[1] / self.z, min(hh, 378), max(756 - hh, 378))
        self.c, self.s = math.cos(math.radians(rot)), math.sin(math.radians(rot))

    def at(self, x, y):
        dx, dy = (x - self.x) * self.z, (y - self.y) * self.z
        return W / 2 + self.c * dx - self.s * dy, H / 2 + self.s * dx + self.c * dy

    def back(self, im):
        z, c, s = self.z, self.c, self.s
        a, b, d, e = c / z, s / z, -s / z, c / z
        return im.transform((W, H), AFF, (a, b, self.x - a * W / 2 - b * H / 2, d, e, self.y - d * W / 2 - e * H / 2), Image.BILINEAR)

    def fighter(self, cv, im, x, y, face=1, rot=0.0, alpha=1.0, size=1.0):
        sx, sy = self.at(x, y)
        k = SPR * self.z * size
        put(cv, im, sx, sy, 64, 120, k * face, k, self.rot + rot, alpha)


class Fx:
    """effects drawn with big square pixels, laid over the picture in one go"""

    def __init__(self):
        self.k = 4
        self.im = Image.new("RGBA", (W // 4, H // 4), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.used = False

    def line(self, x0, y0, x1, y1, w, c):
        self.used = True
        a = math.atan2(y1 - y0, x1 - x0) + math.pi / 2
        ox, oy = math.cos(a) * w / 2, math.sin(a) * w / 2
        self.d.polygon([(p / 4, q / 4) for p, q in ((x0 + ox, y0 + oy), (x0 - ox, y0 - oy), (x1, y1))], fill=c)

    def dot(self, x, y, r, c):
        self.used = True
        self.d.rectangle(((x - r) // 4, (y - r) // 4, (x + r) // 4, (y + r) // 4), fill=c)

    def ring(self, x, y, r, w, c, flat=1.0):
        self.used = True
        self.d.ellipse(((x - r) / 4, (y - r * flat) / 4, (x + r) / 4, (y + r * flat) / 4), outline=c, width=max(1, int(w / 4)))

    def disc(self, x, y, r, c, flat=1.0):
        self.used = True
        self.d.ellipse(((x - r) / 4, (y - r * flat) / 4, (x + r) / 4, (y + r * flat) / 4), fill=c)

    def poly(self, pts, c):
        self.used = True
        self.d.polygon([(p / 4, q / 4) for p, q in pts], fill=c)

    def lay(self, cv):
        if self.used:
            big = self.im.resize((W, H), NEAR)
            cv.paste(big, (0, 0), big)


def burst(fx, x, y, t, at, colour, big=1.0, seed=0):
    """a blow landing: star, ring and sparks"""
    a = t - at
    if not 0 <= a < 0.42:
        return
    r = random.Random(seed * 131 + int(at * 1000))
    U = H / 1080 if not TALL else 0.9
    if a < 0.1:
        k = out(a / 0.1)
        for i in range(12):
            an = i / 12 * math.tau + r.uniform(-0.15, 0.15)
            far = r.uniform(130, 330) * big * k * U
            fx.line(x, y, x + math.cos(an) * far, y + math.sin(an) * far, 46 * big * U, WHITE + (255,) if i % 2 else colour + (255,))
        fx.disc(x, y, 62 * big * U * k, WHITE + (255,))
    k = out(a / 0.42)
    fx.ring(x, y, (70 + 380 * k) * big * U, 26 * (1 - k) * big, colour + (int(255 * (1 - k)),))
    for i in range(int(26 * big)):
        an, v = r.uniform(0, math.tau), r.uniform(200, 760) * big * U
        px, py = x + math.cos(an) * v * k, y + math.sin(an) * v * k + 420 * a * a
        fx.dot(px, py, r.choice((4, 6, 10)) * (1 - k) + 2, (WHITE if r.random() < 0.4 else colour) + (255,))


def rays(fx, x, y, t, colour, inner, n=70, alpha=255, wide=30):
    """speed lines that run to one point, new ones every few frames"""
    r = random.Random(int(t * 24) * 31)
    far = math.hypot(W, H)
    for _ in range(n):
        an = r.uniform(0, math.tau)
        s = inner * r.uniform(0.9, 1.7)
        c, q = math.cos(an), math.sin(an)
        fx.line(x + c * far, y + q * far, x + c * s, y + q * s, r.uniform(6, wide), colour + (alpha,))


def streaks(fx, t, colour, n=36, alpha=150, way=-1, top=0.0, low=1.0):
    r = random.Random(5)
    for _ in range(n):
        y, v, l = r.uniform(top, low) * H, r.uniform(2600, 5200), r.uniform(200, 900)
        x = (r.uniform(0, 1) * (W + 1200) + way * v * t) % (W + 1200) - 600
        fx.line(x, y, x - way * l, y, r.choice((4, 6, 10)), colour + (alpha,))


WEATHER = {
    "LanternShrine": ((250, 190, 214), "fall"), "OldWood": ((190, 240, 170), "drift"), "NeonRooftops": ((130, 200, 250), "rain"),
    "GreatForge": ((255, 160, 50), "rise"), "SunwingKeep": ((255, 250, 220), "fall"), "BloodmoonThrone": ((255, 90, 60), "rise"),
    "SunkenTemple": ((150, 240, 250), "rise"), "ShatteredRealm": ((210, 130, 255), "rise"),
}


def weather(fx, name, t, n=60, near=1.0):
    c, kind = WEATHER[name]
    r = random.Random(11)
    for _ in range(n):
        x, y, d = r.uniform(0, W), r.uniform(0, H), r.uniform(0.4, 1.3) * near
        if kind == "rain":
            y = (y + 1900 * d * t) % (H + 100) - 50
            x = (x - 300 * d * t) % W
            fx.line(x, y, x + 12, y - 80 * d, 5, c + (130,))
            continue
        v = {"fall": 130, "drift": 24, "rise": -170}[kind] * d
        y = (y + v * t) % (H + 40) - 20
        x = (x - (90 * d * t if kind == "fall" else 0) + 34 * math.sin(t * 1.7 * d + x)) % W
        fx.dot(x, y, 3 + 5 * d, c + (int(150 + 60 * math.sin(t * 5 + x)),))


@functools.lru_cache(None)
def vignette():
    y, x = np.mgrid[0:H // 4, 0:W // 4]
    d = np.hypot((x / (W / 4) - 0.5) * 1.05, (y / (H / 4) - 0.5) * 1.05)
    v = np.clip(1.16 - d ** 2.2 * 1.75, 0.25, 1)
    return Image.fromarray((v * 255).astype("uint8")).resize((W, H)).convert("RGB")


def bloom(cv, power=0.5):
    s = cv.resize((W // 8, H // 8), Image.BOX).point(lambda v: max(0, v - 150) * 2)
    s = s.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * power))
    return ImageChops.screen(cv, s.resize((W, H), Image.BILINEAR))


def split(cv, px):
    """red and blue drift apart for a moment"""
    px = int(px)
    if px < 1:
        return cv
    r, g, b = cv.split()
    return Image.merge("RGB", (ImageChops.offset(r, px, 0), g, ImageChops.offset(b, -px, 0)))


def smear(cv, k):
    """a whip pan: the whole picture smeared sideways"""
    n = max(4, int(W * (1 - k) ** 2 / 3 + 5))
    return cv.resize((n, H), Image.BOX).resize((W, H), Image.BILINEAR)


def rush(cv, k):
    """zoom blur"""
    o = cv
    for i in range(1, 4):
        z = 1 + 0.05 * k * i
        w, h = W / z, H / z
        p = cv.resize((W, H), Image.BILINEAR, ((W - w) / 2, (H - h) / 2, (W + w) / 2, (H + h) / 2))
        o = Image.blend(o, p, 1 / (i + 1))
    return o


def flash(cv, k, colour=WHITE):
    return Image.blend(cv, Image.new("RGB", cv.size, colour), clamp(k)) if k > 0.01 else cv


def bars(cv, k):
    h = int(H * (0.07 if TALL else 0.115) * k)
    if h:
        d = ImageDraw.Draw(cv)
        d.rectangle((0, 0, W, h), fill=(0, 0, 0))
        d.rectangle((0, H - h, W, H), fill=(0, 0, 0))


# ---------------------------------------------------------------- fights
def track(keys, t):
    """keys: (time, animation, frame, x, y[, turn]); the drawing holds, the place glides"""
    i = 0
    while i + 1 < len(keys) and keys[i + 1][0] <= t:
        i += 1
    a = keys[i]
    b = keys[min(i + 1, len(keys) - 1)]
    k = out(span(t, a[0], b[0]), 2) if b[0] > a[0] else 0
    r0, r1 = (a[5] if len(a) > 5 else 0), (b[5] if len(b) > 5 else 0)
    return a[1], a[2], mix(a[3], b[3], k), mix(a[4], b[4], k), mix(r0, r1, k)


def fight(t, who, keys, foe, foekeys, where, blows, cam, colour, streak=False, look="clear", mates=False):
    """blows: (time, height above the ground, size[, x])"""
    power = sum(kick(t, b[0], 0.3) * 26 * b[2] for b in blows)
    a, n, x, y, r = track(keys, t)
    fa, fn, fxx, fy, fr = track(foekeys, t)
    big = next((b for b in blows if b[2] >= 1.4 and b[0] <= t < b[0] + 0.085), None)
    c = Cam(*cam(t, x, fxx), jolt=shake(t, power))
    if big:  # the impact frame: ink on paper
        f = int((t - big[0]) * 60)
        light, dark = ((255, 255, 255), INK) if f < 3 else (INK, colour)
        cv = Image.new("RGB", (W, H), light)
        fx = Fx()
        hx, hy = c.at(big[3] if len(big) > 3 else (x + fxx) / 2 + 20, FLOOR - big[1])
        rays(fx, hx, hy, t, dark, 240, 90, 255, 60)
        fx.lay(cv)
        c.fighter(cv, flat((foe, fa, fn), dark), fxx, fy, -1, fr)
        c.fighter(cv, flat((who, a, n), dark), x, y, 1, r)
        return cv
    cv = c.back(stage(where, look))
    fx = Fx()
    if streak:
        streaks(fx, t, WHITE, 30, 90)
    for px, py in ((x, y), (fxx, fy)):
        sx, sy = c.at(px, FLOOR)
        fx.disc(sx, sy, max(20, 58 - (FLOOR - py) * 0.12) * c.z, (0, 0, 0, 110), 0.2)
    fx.lay(cv)
    if mates:  # two against two
        c.fighter(cv, pose("kodi", "ult_loop", 2 + int(t * 9) % 3), 545 if TALL else 520, F, 1, 0, 1, 0.94)
        c.fighter(cv, pose("tink", "heavy", 4 + int(t * 9) % 2), 835 if TALL else 860, F, -1, 0, 1, 0.94)
    c.fighter(cv, pose(foe, fa, fn), fxx, fy, -1, fr)
    for i in (3, 2, 1):  # after-images
        ga, gn, gx, gy, gr = track(keys, t - 0.028 * i)
        if abs(gx - x) + abs(gy - y) > 7 * i:
            c.fighter(cv, flat((who, ga, gn), colour), gx, gy, 1, gr, 0.42 - 0.1 * i)
    c.fighter(cv, pose(who, a, n), x, y, 1, r)
    if any(0 <= t - b[0] < 0.05 for b in blows):
        c.fighter(cv, flat((foe, fa, fn), WHITE), fxx, fy, -1, fr, 0.85)
    fx = Fx()
    weather(fx, where, t)
    for i, b in enumerate(blows):
        if t >= b[0]:
            _, _, bx, _, _ = track(keys, b[0])
            _, _, vx, _, _ = track(foekeys, b[0])
            hx, hy = c.at(b[3] if len(b) > 3 else (bx + vx) / 2 + 20, FLOOR - b[1])
            burst(fx, hx, hy, t, b[0], colour, b[2], i)
    fx.lay(cv)
    return split(cv, power * 0.35)


R = lambda who, t0, t1, x0, x1, step=0.05, anim="run": [(t0 + i * step, anim, i + 1, mix(x0, x1, i * step / (t1 - t0)), FLOOR) for i in range(int(round((t1 - t0) / step)))]
F = FLOOR
# what each fighter does in their two seconds: on 1.0, 1.25 and 1.5 a blow lands
MOVES = {
    "kodi": R("kodi", 0.5, 0.95, 380, 590) + [(0.95, "ability_1", 1, 590, F), (1.0, "ability_1", 2, 610, F), (1.14, "ability_1", 3, 625, F), (1.25, "ability_1", 4, 645, F), (1.38, "ultimate", 0, 655, F), (1.5, "ult_loop", 7, 680, F), (1.8, "ult_loop", 8, 684, F)],
    "volt": [(0.5, "ability_1", 1, 380, F), (0.68, "ability_1", 2, 400, F), (0.8, "ability_1", 3, 500, F), (1.0, "ability_1", 4, 610, F), (1.14, "ult_loop", 3, 625, F), (1.25, "ult_loop", 4, 645, F), (1.36, "ult_loop", 7, 640, F), (1.5, "ult_loop", 8, 650, F), (2, "ult_loop", 8, 640, F)],
    "ganto": R("ganto", 0.5, 0.9, 390, 570) + [(0.9, "ability_1", 1, 580, F), (1.0, "ability_1", 2, 612, F), (1.14, "ability_1", 3, 625, F), (1.25, "ability_1", 4, 648, F), (1.36, "ability_1", 5, 640, F), (1.5, "ult_loop", 8, 672, F), (2, "ult_loop", 8, 680, F)],
    "nyx": [(0.5, "ability_2", 2, 420, F), (0.64, "ability_2", 4, 430, F), (0.8, "ability_2", 4, 600, F - 60), (0.9, "ult_loop", 1, 604, F), (1.0, "ult_loop", 2, 606, F), (1.14, "ult_loop", 3, 620, F), (1.25, "ult_loop", 4, 646, F), (1.36, "ult_loop", 7, 640, F), (1.5, "ult_loop", 8, 648, F), (2, "ult_loop", 8, 636, F)],
    "rime": R("rime", 0.5, 0.9, 380, 570) + [(0.9, "ult_loop", 1, 580, F), (1.0, "ult_loop", 2, 612, F), (1.13, "ult_loop", 3, 630, F), (1.25, "ult_loop", 4, 650, F), (1.36, "ult_loop", 5, 655, F - 70), (1.46, "ult_loop", 5, 668, F - 50), (1.5, "ult_loop", 6, 676, F), (1.8, "ult_loop", 7, 680, F)],
    "tink": R("tink", 0.5, 0.9, 390, 570) + [(0.9, "ult_loop", 1, 580, F), (1.0, "ult_loop", 2, 608, F), (1.13, "ult_loop", 3, 622, F), (1.25, "ult_loop", 4, 646, F), (1.36, "ult_loop", 7, 655, F - 80), (1.46, "ult_loop", 7, 668, F - 60), (1.5, "ult_loop", 8, 676, F), (2, "ult_loop", 8, 676, F)],
    "kage": [(0.5, "ability_1", 2, 560, F + 4), (0.68, "ability_1", 3, 570, F), (0.84, "ability_1", 4, 580, F), (1.0, "ult_loop", 4, 612, F), (1.13, "ult_loop", 5, 626, F), (1.25, "ult_loop", 6, 640, F), (1.37, "ult_loop", 7, 655, F), (1.5, "heavy", 5, 690, F), (2, "heavy", 5, 700, F)],
}
MOVES["kodi"] = [(k[0], "ult_loop", 6, k[3], k[4]) if k[1] == "ultimate" else k for k in MOVES["kodi"]]
FOES = {"kodi": "tink", "volt": "nyx", "ganto": "volt", "nyx": "kodi", "rime": "kage", "tink": "rime", "kage": "ganto"}
BEATEN = [(0, "crouch_block", 1, 720, F), (1.0, "hurt_low", 1, 728, F), (1.12, "hurt_low", 2, 742, F), (1.25, "knockback", 1, 762, F - 8), (1.4, "knockback", 2, 770, F),
          (1.5, "hurt_air", 1, 780, F - 26), (1.62, "hurt_air", 2, 900, F - 110, 40), (1.76, "hurt_air", 3, 1010, F - 120, 120), (2.0, "hurt_air", 3, 1130, F - 60, 200)]


# ---------------------------------------------------------------- the shots
def s_open(t):  # 0 - 3: two blades under the moon
    if t < 2:
        go = inout(span(t, 1.45, 2.0))
        c = Cam(672, mix(400, 520, inout(span(t, 0, 1.6))), mix(1.5, 2.1, inout(span(t, 0, 1.6))) + 1.3 * go, 0, shake(t, 5 * go))
        cv = c.back(stage("LanternShrine", "dusk"))
        gap = mix(120 if TALL else 190, 62, go ** 2)
        f = int(t * 14)
        for who, side in (("kage", -1), ("rime", 1)):
            im = pose(who, "run", f + 1) if go > 0 else pose(who, "heavy", 8) if who == "kage" else pose(who, "idle", int(t * 9) + 1)
            for i in (3, 2, 1):
                if go > 0.15:
                    c.fighter(cv, flat((who, "run", f + 1), CAST[who][1]), 672 + side * (gap + 22 * i * go), F, -side, 0, 0.4 - 0.1 * i)
            c.fighter(cv, im, 672 + side * gap, F, -side)
        fx = Fx()
        weather(fx, "LanternShrine", t, 90, 1.3)
        if go > 0:
            rays(fx, W / 2, H * 0.55, t, WHITE, 640, 40, int(150 * go), 18)
        fx.lay(cv)
        cv = flash(cv, 1 - span(t, 0, 0.3), (0, 0, 0))
    else:
        a = t - 2
        slow = out(span(a, 0, 1), 2)
        x1, x2 = 672 - 50 - 14 * slow, 672 + 50 + 14 * slow
        c = Cam(672, 535, 3.5 + 0.5 * slow, mix(-7, 5, slow), shake(t, 30 * kick(t, 2, 0.35)))
        if a < 0.1:
            light, dark = (WHITE, INK) if a < 0.05 else (INK, RED)
            cv = Image.new("RGB", (W, H), light)
            fx = Fx()
            rays(fx, W / 2, H * 0.5, t, dark, 200, 100, 255, 70)
            fx.lay(cv)
            c.fighter(cv, flat(("kage", "heavy", 5), dark), x1, F)
            c.fighter(cv, flat(("rime", "heavy", 5), dark), x2, F, -1)
        else:
            cv = c.back(stage("LanternShrine", "dusk"))
            c.fighter(cv, pose("rime", "heavy", 5), x2, F, -1)
            c.fighter(cv, pose("kage", "heavy", 5), x1, F)
            fx = Fx()
            hx, hy = c.at(672, F - 62)
            burst(fx, hx, hy, 2 + a * 0.42, 2, (190, 230, 255), 1.7, 3)
            burst(fx, hx, hy, 2 + a * 0.3, 2.02, (255, 220, 140), 1.2, 4)
            weather(fx, "LanternShrine", 2 + a * 0.2, 90, 1.3)
            fx.lay(cv)
        cv = split(cv, 14 * kick(t, 2, 0.6))
    bars(cv, 1)
    return cv


def s_eyes(t):  # 3 - 8: seven pairs of eyes, one a beat, until they fill the picture
    a = t - 3
    cv = Image.new("RGB", (W, H), (0, 0, 0))
    if a >= 4.5:  # the breath before the drop
        k = span(a, 4.5, 4.62)
        if k < 1:
            d = ImageDraw.Draw(cv)
            d.rectangle((0, H / 2 - 6 * (1 - k) - 2, W, H / 2 + 6 * (1 - k) + 2), fill=WHITE)
        return cv
    n = len(ORDER)
    h = H / n
    end = span(a, 3.5, 4.5)
    jx, jy = shake(t, 5 + 22 * end ** 2 if end > 0 else 0)
    for i, who in enumerate(ORDER):
        at = i * 0.5
        if a < at:
            continue
        k = out(span(a, at, at + 0.14), 4)
        im = picture(who, "Eyes")
        side = 1 if i % 2 else -1
        row = (i * 3) % n  # (not top to bottom: the eye has to jump)
        sc = max(W / 250, h / 34) * (1.04 + 0.05 * span(a, at, 4.5) + 0.25 * end ** 3)
        lay = Image.new("RGB", (W, int(h) + 2))
        put(lay, im, W / 2 + side * W * (1 - k) + side * 10 * (a - at) + jx, h / 2 + jy, 128, 30, sc)
        if a - at < 0.09:
            lay = flash(lay, 0.8 * (1 - (a - at) / 0.09), CAST[who][1])
        y = int(row * h)
        cv.paste(lay, (0, y))
        d = ImageDraw.Draw(cv)
        d.rectangle((0, y - 3, W, y + 3), fill=(0, 0, 0))
        d.rectangle((0, y + int(h) - 3, W, y + int(h) + 3), fill=(0, 0, 0))
    if end > 0:
        cv = rush(split(cv, 26 * end ** 2), end ** 2 * 1.4)
        cv = flash(cv, end ** 4 * 0.9)
    return cv


def s_logo(t):  # 8 - 10: the drop
    a = t - 8
    if a < 0.1:
        cv = Image.new("RGB", (W, H), WHITE if a < 0.05 else INK)
        fx = Fx()
        rays(fx, W / 2, H / 2, t, INK if a < 0.05 else GOLD, 160, 110, 255, 80)
        fx.lay(cv)
        return cv
    c = Cam(672, 380, 1.5 + 0.08 * a, 1.5 * math.sin(a), shake(t, 46 * kick(t, 8.05, 0.5)))
    cv = c.back(stage("LanternShrine", "deep"))
    fx = Fx()
    rays(fx, W / 2, H / 2, t, GOLD, 620 if not TALL else 560, 46, 120, 26)
    for i in range(3):
        k = out(span(a, 0.08 + i * 0.07, 0.9 + i * 0.1))
        fx.ring(W / 2, H / 2, 1300 * k, 50 * (1 - k), (WHITE if i == 1 else GOLD) + (int(255 * (1 - k)),))
    r = random.Random(2)
    for _ in range(90):
        an, v = r.uniform(0, math.tau), r.uniform(400, 1700)
        k = out(span(a, 0.08, 1.4))
        fx.dot(W / 2 + math.cos(an) * v * k, H / 2 + math.sin(an) * v * k + 260 * a * a, r.choice((6, 10, 14)) * (1 - k * 0.7), r.choice((WHITE, GOLD, RED, (90, 200, 250))) + (int(255 * (1 - span(a, 0.9, 1.6))),))
    fx.lay(cv)
    logo_in(cv, t, 8.1, W / 2, H / 2, 0.97 if TALL else 0.78)
    return split(cv, 30 * kick(t, 8.05, 0.5))


def logo_in(cv, t, at, x, y, share):
    k = span(t, at, at + 0.14)
    if k <= 0:
        return
    im = logo()
    sx, sy = shake(t, 26 * kick(t, at + 0.06, 0.4))
    z = W * share / im.width * (mix(2.3, 1, out(k, 4)) + 0.014 * (t - at))
    put(cv, im, x + sx, y + sy, im.width / 2, im.height / 2, z, z, 0, clamp(k * 2))


@functools.lru_cache(None)
def dots(who):
    """the coloured card behind a portrait: halftone running out to one side"""
    _, c, dark, _ = CAST[who]
    w, h = W // 4, H // 4
    im = Image.new("RGB", (w, h), dark)
    d = ImageDraw.Draw(im)
    for j in range(0, h + 12, 12):
        for i in range(-6 * (j // 12 % 2), w + 12, 12):
            k = (h - j) / h if TALL else i / w
            r = 7.4 * clamp(1.15 * k - 0.15)
            if r > 0.6:
                d.ellipse((i - r, j - r, i + r, j + r), fill=c)
    return im.resize((W, H), NEAR)


def s_fighter(t):  # 10 - 24: two seconds each
    i = min(6, int((t - 10) // 2))
    who = ORDER[i]
    a = t - 10 - 2 * i
    title, colour, dark, where = CAST[who]
    if a < 0.5:  # the card
        k = out(span(a, 0, 0.12), 4)
        cv = dots(who).copy()
        fx = Fx()
        streaks(fx, t, WHITE, 30, 120)
        fx.lay(cv)
        name = who.upper()
        s = fit(name, 1.25 if TALL else 0.98)
        im = words(name, fill=WHITE, fill2=colour, deep=1)
        if TALL:
            ny, bx, by, bs = H * 0.17, W * 0.5, H * 1.0, H * 0.6 / 256
            s = fit(name, 0.94)
        else:
            ny, bx, by, bs = H * 0.42, W * 0.73, H * 1.02, H * 1.0 / 256
            s = fit(name, 0.45, 30)
        ghost = words(name, fill=mix3(dark, colour, 0.35), edge=dark, deep=0)
        for row in range(3 if not TALL else 5):
            way = 1 if row % 2 else -1
            put(cv, ghost, W / 2 + way * (260 - 700 * a), H * (0.16 + 0.34 * row) if not TALL else H * (0.1 + 0.2 * row), ghost.width / 2, 7, 44 if not TALL else 34, alpha=0.5)
        nx = W * (0.5 if TALL else 0.29)
        put(cv, im, nx - (1 - k) * W + 40 * a, ny, im.width / 2, 7, s, s)
        put(cv, silhouette(who, "Bust", INK), bx + (1 - k) * W + 24 - 60 * a, by, 128, 256, bs * 1.03)
        put(cv, picture(who, "Bust"), bx + (1 - k) * W - 60 * a, by, 128, 256, bs * (1 + 0.06 * a))
        ts = fit(title, 0.8 if TALL else 0.42, 9)
        ty = H * 0.66 if not TALL else H * 0.29
        tx = W * (0.5 if TALL else 0.29)
        fx = Fx()
        w2 = words(title).width * ts / 2 + 50
        slide = (1 - out(span(a, 0.06, 0.2), 4)) * W
        fx.poly([(tx - w2 + 24 - slide, ty - 8 * ts), (tx + w2 + 24 - slide, ty - 8 * ts), (tx + w2 - 24 - slide, ty + 8 * ts), (tx - w2 - 24 - slide, ty + 8 * ts)], INK + (255,))
        fx.lay(cv)
        text(cv, title, tx - slide, ty, ts, fill=colour, deep=0)
        cv = split(flash(cv, 0.9 * (1 - span(a, 0, 0.09))), 20 * kick(a, 0, 0.2))
        if a > 0.42:
            cv = smear(cv, span(a, 0.42, 0.5))
        return cv
    foe = FOES[who]

    def cam(t, x, fx):
        z = 2.75 + 0.4 * out(span(t, 0.5, 1.0)) + 0.5 * kick(t, 1.0, 0.25) + 0.5 * kick(t, 1.25, 0.25) + 1.0 * kick(t, 1.5, 0.4)
        mid = mix((x + min(fx, 800)) / 2, (x + min(fx, 980)) / 2, span(t, 1.5, 1.8))
        if TALL:
            z, mid = z * 0.78, min(mid, x + 105)
        return mid, 530, z, 5 * kick(t, 1.0, 0.3) - 5 * kick(t, 1.25, 0.3) + 7 * kick(t, 1.5, 0.5)

    cv = fight(a, who, MOVES[who], foe, BEATEN, where, [(1.0, 62, 0.8), (1.25, 72, 0.9), (1.5, 58, 1.5)], cam, colour)
    if a < 0.6:
        cv = smear(cv, 1 - span(a, 0.5, 0.6))
    if a > 1.93:
        cv = smear(cv, span(a, 1.93, 2.0))
    return cv


def s_stages(t):  # 24 - 26.5: eight arenas, four a second, then the number
    a = t - 24
    if a < 2:
        i = int(a / 0.25)
        b = a - i * 0.25
        key, name = STAGES[i]
        way = 1 if i % 2 else -1
        c = Cam(672 + way * (120 - 420 * out(b / 0.25, 2)), 378, 1.65 + 0.35 * (1 - out(b / 0.25)), 0)
        cv = c.back(stage(key))
        fx = Fx()
        weather(fx, key, t, 50)
        fx.lay(cv)
        s = fit(name, 0.92 if TALL else 0.7, 13)
        text(cv, name, W / 2 + way * 26 * (1 - out(b / 0.25)), H * 0.5, s, fill=WHITE, fill2=WEATHER[key][0])
        if b < 0.05:
            cv = flash(cv, 0.55)
        return cv
    cv = Cam(672, 378, 1.5 + 0.1 * (a - 2), 0).back(stage("ShatteredRealm", "deep"))
    fx = Fx()
    rays(fx, W / 2, H / 2, t, (200, 130, 255), 560, 50, 150, 26)
    fx.lay(cv)
    slam(cv, t, 26, "8 ARENAS", W / 2, H / 2, fit("8 ARENAS", 0.94 if TALL else 0.8), fill=WHITE, fill2=(210, 150, 255))
    return split(cv, 22 * kick(t, 26, 0.35))


@functools.lru_cache(None)
def standing(n):
    who = NAMES[n].lower()
    if who in CAST and who != "kage":
        return pose(who, "idle", 1)
    return Image.open(os.path.join(A, "duels", "v2", f"fighter_{n + 1:02d}_1.png")).convert("RGBA").crop((0, 0, 128, 128))


ACCENT = [(92, 200, 240), (80, 200, 240), (232, 176, 60), (120, 170, 70), (236, 112, 40), (170, 160, 230), (60, 130, 220), (150, 90, 230), (130, 226, 246),
          (80, 180, 120), (200, 130, 60), (240, 200, 80), (210, 160, 70), (150, 160, 170), (190, 50, 60), (70, 110, 190), (190, 80, 200)]


def s_roster(t):  # 26.5 - 29: everybody
    a = t - 26.5
    cv = Image.new("RGB", (W, H), INK)
    cols, rows = (3, 6) if TALL else (6, 3)
    cw, ch = W / cols, H / rows
    d = ImageDraw.Draw(cv)
    for i in range(18):
        at = i * 0.0625
        if a < at:
            continue
        k = span(a, at, at + 0.16)
        cx, cy = i % cols * cw, i // cols * ch
        c = ACCENT[i] if i < 17 else GOLD
        d.rectangle((cx + 4, cy + 4, cx + cw - 4, cy + ch - 4), fill=tuple(int(v * 0.42) for v in c))
        d.rectangle((cx + 4, cy + ch - 14, cx + cw - 4, cy + ch - 4), fill=c)
        if i == 17:
            text(cv, "YOU?", cx + cw / 2, cy + ch / 2, 9 if not TALL else 8, fill=GOLD, stretch=back(k))
            continue
        z = min(cw, ch) / 128 * 1.12
        put(cv, standing(i), cx + cw / 2, cy + ch - 14, 64, 120, z, z * back(k))
        if k < 0.4:
            d.rectangle((cx + 4, cy + 4, cx + cw - 4, cy + ch - 4), fill=WHITE)
    if t >= 28:
        cv = Image.eval(cv, lambda v: int(v * 0.38))
        s = "17 FIGHTERS"
        if TALL:
            slam(cv, t, 28, "17", W / 2, H * 0.42, fit("17", 0.62), fill=GOLD, fill2=(250, 120, 40))
            slam(cv, t, 28, "FIGHTERS", W / 2, H * 0.6, fit("FIGHTERS", 0.94), fill=WHITE)
        else:
            slam(cv, t, 28, s, W / 2, H * 0.5, fit(s, 0.9), fill=GOLD, fill2=(250, 120, 40))
    z = 1 + 0.03 * a
    cv = cv.resize((W, H), Image.BILINEAR, (W * (1 - 1 / z) / 2, H * (1 - 1 / z) / 2, W * (1 + 1 / z) / 2, H * (1 + 1 / z) / 2))
    return split(cv, 24 * kick(t, 28, 0.35))


CLIPS = [("1V1", "volt", "ganto", "NeonRooftops"), ("2V2", "rime", "nyx", "SunkenTemple"), ("RANKED", "kage", "kodi", "BloodmoonThrone"), ("ARCADE", "tink", "volt", "GreatForge")]


def s_modes(t):  # 29 - 31: four ways to play
    i = min(3, int((t - 29) / 0.5))
    a = t - 29 - i * 0.5
    word, who, foe, where = CLIPS[i]
    side = 1 if i % 2 else -1

    def cam(t, x, fx):
        if TALL:
            return min((x + min(fx, 860)) / 2, x + 60), 478, 2.0 + 0.4 * kick(t, 1.5, 0.4), side * 5
        return (x + min(fx, 860)) / 2, 500, 2.5 + 0.5 * kick(t, 1.5, 0.4), side * 5

    cv = fight(1.2 + a, who, MOVES[who], foe, BEATEN, where, [(1.25, 72, 0.9), (1.5, 58, 1.0)], cam, CAST[who][1], mates=word == "2V2")
    cv = Image.eval(cv, lambda v: int(v * 0.85))
    slam(cv, t, 29 + i * 0.5, word, W / 2, H * (0.27 if TALL else 0.19), fit(word, 0.86 if TALL else 0.5, 34 if TALL else 28), rot=-side * 3, fill=WHITE, fill2=CAST[who][1])
    return flash(cv, 0.8 * (1 - span(a, 0, 0.07)))


def s_ults(t):  # 31 - 32.75: every ultimate face, four a second
    i = min(6, int((t - 31) / 0.25))
    a = t - 31 - i * 0.25
    who = ORDER[i]
    _, colour, dark, _ = CAST[who]
    cv = Image.new("RGB", (W, H), dark)
    fx = Fx()
    rays(fx, W / 2, H * 0.45, t, colour, 330, 110, 255, 60)
    rays(fx, W / 2, H * 0.45, t + 9, WHITE, 480, 40, 220, 24)
    fx.lay(cv)
    z = (H * 0.98 if not TALL else W * 1.18) / 256 * mix(1.35, 1.0, out(span(a, 0, 0.12))) * (1 + 0.2 * a)
    sx, sy = shake(t, 14)
    side = 1 if i % 2 else -1
    y = H * 1.0 if not TALL else H * 0.84
    if TALL:
        d = ImageDraw.Draw(cv)
        d.rectangle((0, y, W, H), fill=dark)
    put(cv, silhouette(who, "Bust", INK), W / 2 + sx + 20, y + sy + 10, 128, 256, z * 1.02, rot=side * 4)
    put(cv, picture(who, "Bust"), W / 2 + sx, y + sy + 10, 128, 256, z, rot=side * 4)
    if TALL:
        fx = Fx()
        streaks(fx, t, colour, 40, 255, side, 0.84, 1.0)
        fx.lay(cv)
        text(cv, who.upper(), W / 2, H * 0.92, fit(who.upper(), 0.8, 20), fill=WHITE, fill2=colour)
    return split(flash(cv, 0.8 * (1 - span(a, 0, 0.05))), 16 * kick(a, 0, 0.2))


def s_ko(t):  # 32.75 - 35: one cut under a red moon
    a = t - 32.75
    cv = Image.new("RGB", (W, H), (150, 14, 26))
    fx = Fx()
    gy = H * (0.78 if not TALL else 0.66)
    fx.disc(W / 2, gy - H * 0.24, (H * 0.44 if not TALL else W * 0.5) * (1 + 0.03 * a), (246, 226, 196, 255))
    fx.poly([(0, gy), (W, gy), (W, H), (0, H)], INK + (255,))
    weather(fx, "BloodmoonThrone", t, 60)
    fx.lay(cv)
    k = SPR * (3.0 if not TALL else 2.9)
    cut = 0.5  # the moment they pass each other
    if a < cut:
        g = span(a, 0.18, cut) ** 3
        kx, vx = mix(-0.34, 0.0, g), mix(0.34, 0.0, g)
        ka, va = ("run", int(a * 16) + 1), ("run", int(a * 16) + 3)
        vy, vr = 0, 0
    else:
        b = a - cut
        g = out(span(b, 0, 0.16), 3)
        kx, vx = 0.27 * g, -0.25 * g
        ka = ("heavy", 5) if b < 0.6 else ("heavy", 8)
        fall = span(b, 0.62, 1.0)
        va = ("ability_1", 5) if fall <= 0 else ("hurt_low", 2) if fall < 0.4 else ("thrown", 5)
        vy, vr = 0, 0
    for who, p, x, face in (("volt", va, vx, -1), ("kage", ka, kx, 1)):
        for i in (3, 2, 1):
            if 0.36 < a < cut + 0.14:
                put(cv, flat((who,) + p, INK), W / 2 + (x - face * 0.05 * i) * W, gy + 4, 64, 120, k * face, k, 0, 0.4 - 0.1 * i)
        put(cv, flat((who,) + p, INK), W / 2 + x * W, gy + 4, 64, 120, k * face, k)
    if cut <= a < cut + 0.09:
        cv = Image.new("RGB", (W, H), WHITE)
        d = ImageDraw.Draw(cv)
        d.polygon([(0, gy - 210), (W, gy - 330), (W, gy - 318), (0, gy - 150)], fill=RED)
        return cv
    if a < cut + 0.6 and a >= cut:
        fx = Fx()
        w = 26 * (1 - span(a, cut, cut + 0.6)) ** 2
        fx.poly([(0, gy - 180 - w), (W, gy - 325 - w / 2), (W, gy - 325 + w / 2), (0, gy - 180 + w)], WHITE + (255,))
        fx.lay(cv)
    slam(cv, t, 34, "K.O.", W / 2, H * (0.33 if not TALL else 0.25), fit("K.O.", 0.4 if not TALL else 0.8, 30), fill=WHITE, fill2=GOLD)
    cv = split(cv, 26 * kick(t, 34, 0.4))
    bars(cv, 1)
    return flash(cv, span(t, 34.8, 35.0), (0, 0, 0))


def community(cv, t):
    """the group's own picture and name on a band that shoots in from the left"""
    y, k = H * 0.805, out(span(t, 38, 38.14), 4)
    fx = Fx()
    off = (1 - k) * -W
    fx.poly([(off, y - 92), (off + W, y - 92), (off + W, y + 92), (off, y + 92)], (16, 10, 34, 235))
    for e in (-92, 84):
        fx.poly([(off, y + e), (off + W, y + e), (off + W, y + e + 8), (off, y + e + 8)], (150, 84, 240, 255))
    fx.lay(cv)
    top, name = words("JOIN THE COMMUNITY", GOLD, (250, 120, 40)), words(COMMUNITY, WHITE, (200, 160, 255))
    wide = 312 + 40 + name.width * 6
    x = (W - wide) / 2
    z = 4 * mix(2.2, 1, out(span(t, 38.0, 38.16), 4))
    sx, sy = shake(t, 14 * kick(t, 38.1, 0.3))
    slide = (1 - out(span(t, 38.06, 38.22), 4)) * W
    put(cv, top, x + 352 + slide, y - 40, 0, 7, 5, 5)
    put(cv, name, x + 352 + slide, y + 36, 0, 7, 6, 6)
    put(cv, swords(), x + 156 + sx, y + sy, 39, 39, z * 0.75, z * 0.75)


def s_end(t):  # 35 - 39: the name and the day
    a = t - 35
    c = Cam(672, 378 + 20 * math.sin(a * 0.4), 1.62 - 0.03 * a, 0, shake(t, 30 * kick(t, 35.05, 0.4) + 34 * kick(t, 36.05, 0.4) + (0 if TALL else 26 * kick(t, 38.05, 0.4))))
    cv = c.back(stage("LanternShrine", "deep"))
    fx = Fx()
    weather(fx, "LanternShrine", t, 80, 1.4)
    rays(fx, W / 2, H * 0.5, t, GOLD, 760, 30, int(150 * (kick(t, 36, 1.2) + 0.15)), 22)
    fx.lay(cv)
    ly, dy, ry = (0.29, 0.62, 0.79) if not TALL else (0.31, 0.53, 0.64)
    share = 0.94 if TALL else 0.56
    if not TALL:  # everything makes room for the community
        k = inout(span(t, 37.75, 38.0))
        ly, dy, ry, share = mix(ly, 0.2, k), mix(dy, 0.465, k), mix(ry, 0.605, k), mix(share, 0.42, k)
    logo_in(cv, t, 35, W / 2, H * ly, share)
    slam(cv, t, 36, DATE, W / 2, H * dy, fit(DATE, 0.94 if TALL else 0.72), fill=WHITE, fill2=GOLD)
    slam(cv, t, 37, "ON ROBLOX", W / 2, H * ry, fit("ON ROBLOX", 0.66 if TALL else 0.36), fill=GOLD, fill2=(250, 120, 40))
    if not TALL and t >= 38:
        community(cv, t)
    k = span(t, 37.4, 37.8)
    s = 3
    text(cv, "CINEMATIC MADE WITH IN-GAME ART", W / 2, H * (0.955 if not TALL else 0.72), s, alpha=k * 0.8, fill=(200, 200, 215), deep=0)
    cv = split(flash(cv, 0.9 * (1 - span(a, 0, 0.12)) + 0.5 * kick(t, 36, 0.15)), 24 * kick(t, 36, 0.4))
    return flash(cv, span(t, LENGTH - 0.25, LENGTH), (0, 0, 0))


SHOTS = [(3, s_open), (8, s_eyes), (10, s_logo), (24, s_fighter), (26.5, s_stages), (29, s_roster), (31, s_modes), (32.75, s_ults), (35, s_ko), (99, s_end)]


def frame(t):
    cv = next(f for end, f in SHOTS if t < end)(t).convert("RGB")
    return ImageChops.multiply(bloom(cv), vignette())


def main():
    global W, H, TALL, LENGTH
    p = argparse.ArgumentParser()
    p.add_argument("size", choices=("wide", "tall"))
    p.add_argument("--bpm", type=float, default=120)
    p.add_argument("--still")
    p.add_argument("--out", default=os.path.join(ROOT, "videos", "out"))
    p.add_argument("--part")  # "2/8": used by itself, to draw several stretches at once
    o = p.parse_args()
    if o.size == "tall":
        W, H, TALL = 1080, 1920, True
    else:
        LENGTH = 42.0
    os.makedirs(o.out, exist_ok=True)
    if o.still:
        for s in o.still.split(","):
            frame(float(s)).save(os.path.join(o.out, f"still_{o.size}_{float(s):05.2f}.png"))
        return
    speed = o.bpm / 120
    total = int(round(LENGTH / speed * FPS))
    base = os.path.join(o.out, f"pixel_clash_cinematic_{o.size}")
    if o.part:
        i, n = map(int, o.part.split("/"))
        ff = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-an",
                               "-c:v", "libx264", "-threads", "1", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", f"{base}.{i}.mp4"], stdin=subprocess.PIPE)
        for f in range(total * i // n, total * (i + 1) // n):
            ff.stdin.write(frame((f + 0.5) / FPS * speed).tobytes())
        ff.stdin.close()
        raise SystemExit(ff.wait())
    n = os.cpu_count() or 2
    todo, live = list(range(n * 3)), []
    while todo or live:  # short stretches, one per core
        while todo and len(live) < n:
            live.append(subprocess.Popen([sys.executable, __file__, o.size, "--bpm", str(o.bpm), "--out", o.out, "--part", f"{todo.pop(0)}/{n * 3}"]))
        if live[0].wait():
            raise SystemExit("a stretch failed")
        live.pop(0)
    with open(base + ".txt", "w") as f:
        f.writelines(f"file '{base}.{i}.mp4'\n" for i in range(n * 3))
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", base + ".txt", "-c", "copy", "-movflags", "+faststart", base + ".mp4"], check=True)
    for i in range(n * 3):
        os.remove(f"{base}.{i}.mp4")
    os.remove(base + ".txt")
    print(base + ".mp4", f"{total / FPS:.1f} s")


if __name__ == "__main__":
    main()
