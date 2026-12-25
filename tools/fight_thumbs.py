"""FIGHT THUMBNAILS for the game page: big blows, no words, 1920 x 1080. Everything is drawn on a small canvas (240 x 135 or 320 x 180)
with the fighters' own frames at their real size, then every pixel is made 8 or 6 times bigger: one pixel size in the whole picture.
	python3 tools/fight_thumbs.py          all -> videos/out/thumbnails/fight_*.png, and a sheet
	python3 tools/fight_thumbs.py 1 4      only those"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cinematic_trailer as c

OUT = os.path.join(c.ROOT, "videos", "out", "thumbnails")
WHITE, INK = (255, 255, 255), (14, 9, 20)


class Pic:
    def __init__(s, stage, k, w=240, x=.5, floor=112, dim=.5, tint=.5, z=1.0, at=None):
        """stage painting, cut round x, its floor line on `floor`, in the light of colour k"""
        s.w, s.h, s.k, s.floor = w, w * 9 // 16, k, floor
        im = c.stage(stage)
        q = s.h / im.height * 1.3 * z
        im = im.resize((round(im.width * q), round(im.height * q)), Image.BOX)
        X = round((im.width - s.w) * x)
        Y = max(0, min(im.height - s.h, round(im.height * .86) - floor))
        im = im.crop((X, Y, X + s.w, Y + s.h))
        a = np.asarray(im).astype(float)
        g = a.mean(2, keepdims=True) / 255 * np.array(k) * 1.5
        im = Image.fromarray(((a * (1 - tint) + g * tint) * dim).clip(0, 255).astype("uint8"))
        s.im = im.quantize(40, dither=0).convert("RGB")
        s.at = at or (s.w // 2, s.h // 2)

    def d(s):
        d = ImageDraw.Draw(s.im)
        d.fontmode = "1"
        return d

    def glow(s, x, y, r, k, a=.8, steps=5):
        """light in hard steps"""
        yy, xx = np.mgrid[0:s.h, 0:s.w]
        m = np.clip(1 - np.hypot(xx - x, yy - y) / r, 0, 1)
        m = np.floor(m * steps + ((xx + yy) % 2) * .5) / steps * a
        b = np.asarray(s.im).astype(float)
        s.im = Image.fromarray((255 - (255 - b) * (1 - m[..., None] * np.array(k) / 255)).clip(0, 255).astype("uint8"))

    def rays(s, x, y, k, n=60, inner=70, seed=1, wide=4):
        r, d = random.Random(seed), s.d()
        for i in range(n):
            a = i / n * 2 * math.pi + r.uniform(-.05, .05)
            q, far = inner * r.uniform(.85, 1.5), s.w
            w = r.uniform(.6, wide) / 100
            d.polygon([(x + math.cos(a) * q, y + math.sin(a) * q), (x + math.cos(a - w) * far, y + math.sin(a - w) * far), (x + math.cos(a + w) * far, y + math.sin(a + w) * far)], fill=k if r.random() < .7 else WHITE)

    def burst(s, x, y, r, k, seed=1, spikes=13, flat=1.0, core=True):
        """a comic star: dark edge, colour, light, white"""
        q, d = random.Random(seed), s.d()
        P = [(i / (2 * spikes) * 2 * math.pi, (q.uniform(.75, 1.25) if i % 2 == 0 else q.uniform(.36, .46))) for i in range(2 * spikes)]
        light = tuple(int(v + (255 - v) * .55) for v in k)
        for z, f in ((1.12, INK), (1, k), (.72, light), (.48, WHITE)) if core else ((1, k), (.7, light)):
            d.polygon([(x + math.cos(a) * m * r * z, y + math.sin(a) * m * r * z * flat) for a, m in P], fill=f)

    def ring(s, x, y, r, k, flat=1.0, w=3):
        d = s.d()
        for i, f in enumerate((k,) * w + (WHITE,)):
            q = r - i
            d.ellipse((x - q, y - q * flat, x + q, y + q * flat), outline=f)

    def slash(s, x, y, r, a0, a1, k, thick=12, flat=1.0, edge=True):
        """a crescent from angle a0 to a1 (degrees)"""
        d = s.d()
        T = np.linspace(math.radians(a0), math.radians(a1), 40)
        light = tuple(int(v + (255 - v) * .5) for v in k)
        for th, o, f in ((thick + 3, 1.5, INK), (thick, 0, k), (thick * .62, -1, light), (thick * .3, -1.5, WHITE)) if edge else ((thick, 0, k), (thick * .4, -1, WHITE)):
            up = [(x + math.cos(a) * (r + o), y + math.sin(a) * (r + o) * flat) for a in T]
            dn = [(x + math.cos(a) * (r + o - th * math.sin(math.pi * i / 39) ** .7), y + math.sin(a) * (r + o - th * math.sin(math.pi * i / 39) ** .7) * flat) for i, a in enumerate(T)]
            d.polygon(up + dn[::-1], fill=f)

    def bolt(s, x0, y0, x1, y1, k, seed=1, w=3, jag=9, fork=2):
        r, d = random.Random(seed), s.d()
        n = max(4, int(math.hypot(x1 - x0, y1 - y0) / 11))
        nx, ny = -(y1 - y0), x1 - x0
        l = math.hypot(nx, ny) or 1
        P = [(x0 + (x1 - x0) * i / n + nx / l * (j := r.uniform(-jag, jag) * (0 < i < n)), y0 + (y1 - y0) * i / n + ny / l * j) for i in range(n + 1)]
        d.line(P, fill=k, width=w + 2, joint="curve")
        d.line(P, fill=WHITE, width=max(1, w - 1))
        for _ in range(fork):
            a = r.choice(P[1:-1])
            s.bolt(*a, a[0] + r.uniform(-34, 34), a[1] + r.uniform(-28, 28), k, r.random(), max(1, w - 2), jag / 2, 0)

    def bits(s, x, y, k, n=50, far=90, seed=2, up=.7, big=4, rock=False):
        r, d = random.Random(seed), s.d()
        for _ in range(n):
            a, q = r.uniform(0, 2 * math.pi), far * r.uniform(.25, 1)
            X, Y = x + math.cos(a) * q * 1.3, y + math.sin(a) * q * up
            z = r.uniform(1, big) * (1.25 - q / far)
            if rock:
                P = [(X + math.cos(b) * z * r.uniform(.7, 1.3), Y + math.sin(b) * z * r.uniform(.7, 1.3)) for b in np.linspace(0, 5.3, 6)]
                d.polygon(P, fill=k, outline=INK)
                d.line([P[3], P[4]], fill=tuple(min(255, v + 70) for v in k))
            else:
                z = max(0, round(z) - 1)
                d.rectangle((X, Y, X + z, Y + z), fill=r.choice((k, k, WHITE)))

    def crater(s, x, k, wide=70, seed=3, hot=None):
        """the floor breaks: slabs tip up round the blow, cracks run out"""
        r, d, y = random.Random(seed), s.d(), s.floor
        for i in range(11):
            a = math.pi * (i / 10)
            X, Y = x + math.cos(a) * wide * r.uniform(.9, 1.4), y + 6 + math.sin(a) * 14
            d.line([(x + math.cos(a) * 14, y + 5), ((x + X) / 2 + r.uniform(-7, 7), (y + 5 + Y) / 2 + r.uniform(-2, 2)), (X, Y)], fill=INK, width=2)
            if hot: d.line([(x + math.cos(a) * 14, y + 5), ((x + X) / 2, (y + 5 + Y) / 2)], fill=hot)
        for i in range(9):
            q = (i / 8 - .5) * 2
            X, h, w = x + q * wide + r.uniform(-4, 4), r.uniform(9, 22) * (.5 + abs(q) * .7), r.uniform(8, 15)
            t = q * 12
            P = [(X - w / 2, y + 7), (X - w / 3 + t, y + 5 - h), (X + w / 3 + t, y + 7 - h * .8), (X + w / 2, y + 8)]
            d.polygon(P, fill=k, outline=INK)
            d.line([P[1], P[2]], fill=tuple(min(255, v + 80) for v in k), width=2)

    def dust(s, x, y, k, n=9, wide=60, seed=5, size=9):
        r, d = random.Random(seed), s.d()
        L = [(x + r.uniform(-wide, wide), y - r.uniform(0, 7), r.uniform(.4, 1) * size) for _ in range(n)]
        for g, f in ((1, tuple(int(v * .6) for v in k)), (0, k)):
            for X, Y, z in L: d.ellipse((X - z - g, Y - z * .7 - g, X + z + g, Y + z * .7 + g), fill=f)

    def put(s, im, x, y, rim=None, glow=None, ink=True):
        """im with its bottom middle on (x, y); a dark edge, then one of light"""
        x, y = round(x - im.width / 2), round(y - im.height)
        p = Image.new("RGBA", (im.width + 8, im.height + 8))
        p.alpha_composite(im, (4, 4))
        a = p.getchannel("A").point(lambda v: 255 if v > 100 else 0)
        for n, f in ((7, glow), (5, rim), (3, INK if ink else None)):
            if f: s.im.paste(f, (x - 4, y - 4), a.filter(ImageFilter.MaxFilter(n)))
        s.im.paste(p, (x - 4, y - 4), a)

    def spr(s, who, anim, i, x, y=None, flip=False, rot=0, z=1, rim=None, glow=None, hurt=0, ghosts=None, light=1.12):
        """frame i of a fighter, feet on y; ghosts = (dx, dy, n, colour) trailing behind"""
        im = Image.open(os.path.join(c.ROOT, "assets", "fighters", who, f"{who}_{anim}.png")).convert("RGBA").crop(((i - 1) * 128, 0, i * 128, 128))
        if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
        if z != 1: im = im.resize((round(128 * z),) * 2, Image.NEAREST)
        if rot: im = im.rotate(rot, Image.NEAREST)
        y = (s.floor + 9 if y is None else y) + 4 * z
        rgb, A = im.convert("RGB"), im.getchannel("A")
        rgb = Image.eval(rgb, lambda v: min(255, int(v * light)))
        if hurt: rgb = Image.blend(rgb, ImageChops.multiply(Image.eval(rgb, lambda v: min(255, v + 90)), Image.new("RGB", rgb.size, (255, 120, 90))), hurt)
        im = rgb.convert("RGBA"); im.putalpha(A)
        if ghosts:
            dx, dy, n, k = ghosts
            for j in range(n, 0, -1):
                m = A.point(lambda v: int(255 * (.55 - .4 * j / n)) if v > 100 else 0)
                s.im.paste(k, (round(x - im.width / 2 + dx * j), round(y - im.height + dy * j)), m)
        s.put(im, x, y, rim, glow)

    def speed(s, y0, y1, k, n=26, seed=6, x0=0, x1=None):
        r, d = random.Random(seed), s.d()
        for _ in range(n):
            y, l = r.randint(y0, y1), r.randint(20, 90)
            x = r.randint(x0, (x1 or s.w))
            d.line((x, y, x + l, y), fill=r.choice((k, k, WHITE)), width=r.choice((1, 1, 2)))

    def out(s):
        """darker corners in steps, then every pixel big"""
        yy, xx = np.mgrid[0:s.h, 0:s.w]
        m = np.hypot((xx / s.w - .5) * 1.0, (yy / s.h - .5) * .95)
        m = 1 - np.floor(np.clip((m - .42) / .3, 0, 1) * 4 + ((xx + yy) % 2) * .5) / 4 * .5
        a = np.asarray(s.im).astype(float) * m[..., None]
        z = 1920 // s.w
        return Image.fromarray(a.clip(0, 255).astype("uint8")).resize((s.w * z, s.h * z), Image.NEAREST)


FLAME, ICE, BLOOD, GOLD, VIO, CYAN = (255, 120, 30), (110, 215, 255), (255, 50, 70), (255, 200, 60), (185, 90, 255), (70, 225, 255)


def heart(p, x, y, z, k=(255, 50, 80)):
    for g, f in ((1, INK), (0, k)):
        for r_, row in enumerate(("0110110", "1111111", "1111111", "0111110", "0011100", "0001000")):
            for i, v in enumerate(row):
                if v == "1": p.d().rectangle((x + i * z - g, y + r_ * z - g, x + i * z + z - 1 + g, y + r_ * z + z - 1 + g), fill=f)
    p.d().rectangle((x + z, y + z, x + 2 * z - 1, y + 2 * z - 1), fill=(255, 190, 200))


def f1():  # KAGE and TESSHIN: the blades meet
    p = Pic("BloodmoonThrone", (255, 60, 80), dim=.55, tint=.55); X, Y = 120, 66
    p.glow(X, Y, 130, (255, 90, 70), .7); p.rays(X, Y, (255, 90, 90), 54, 78); p.crater(X, (86, 46, 60), 84, hot=(255, 120, 60))
    p.slash(70, 66, 74, -100, 60, (90, 140, 255), 17); p.slash(170, 66, 74, 120, 280, BLOOD, 17)
    p.spr("kage", "ult_loop", 4, 62, rim=(120, 160, 255), ghosts=(-14, 2, 3, (70, 90, 220))); p.spr("tesshin", "ult_loop", 2, 178, flip=True, rim=(255, 120, 110), ghosts=(14, 2, 3, (190, 30, 40)))
    p.burst(X, Y + 6, 34, (255, 170, 60), 4, 15); p.bits(X, Y, (255, 190, 90), 70, 110, 3); return p


def f2():  # the giant hand comes down
    p = Pic("LanternShrine", (255, 60, 90), w=320, floor=150, dim=.55, tint=.45); X = 212
    p.glow(X, 120, 170, (255, 70, 90), .75); p.rays(X, 130, (255, 110, 130), 60, 120); p.ring(X, 156, 104, (255, 90, 110), .22, 3); p.crater(X, (96, 60, 62), 96, hot=(255, 90, 110))
    h = Image.open(os.path.join(c.ROOT, "assets", "fighters", "sumi", "sumi_odette_hand.png")).convert("RGBA"); n = h.width // h.height; s_ = h.height; fr = h.crop((HAND * s_, 0, HAND * s_ + s_, s_)); fr = fr.crop(fr.getbbox()); z = 2; fr = fr.resize((fr.width * z, fr.height * z), Image.NEAREST)
    p.put(fr, X + 4, 160, (255, 170, 180), (200, 30, 60)); p.burst(X, 158, 40, (255, 90, 110), 2, 15, .6); p.spr("grimhold", "thrown", 4, X, 176, True, hurt=.18, rim=(255, 200, 200))
    p.spr("sumi", "ability_1", SQ, 56, 160, rim=(255, 120, 140), glow=(130, 10, 40)); p.bits(X, 130, (150, 100, 96), 26, 130, 4, .8, 7, True); p.bits(X, 120, (255, 110, 130), 60, 140, 5); return p


def f3():  # GRIMHOLD breaks the gate, and whoever was in front of it
    p = Pic("GreatForge", FLAME, w=320, floor=148, dim=.55, tint=.5); X, Y = 176, 96
    p.glow(X, Y, 180, (255, 130, 40), .85); p.rays(X, Y, (255, 180, 80), 60, 110); r = random.Random(7); d = p.d()
    for i in range(36): # planks of the red gate, iron on them, every way
        a, q = r.uniform(-2.7, .5), r.uniform(60, 165); x, y, w, h, t = X + math.cos(a) * q, Y + math.sin(a) * q * .7, r.uniform(7, 13), r.uniform(24, 52), r.uniform(0, 3.1); C, S = math.cos(t), math.sin(t)
        R = lambda u, v: (x + u * C - v * S, y + u * S + v * C)
        d.polygon([R(-w / 2, -h / 2), R(w / 2, -h / 2 + 4), R(w / 2, h / 2 - 3), R(-w / 2, h / 2)], fill=(176, 50, 40), outline=INK); d.line([R(-w / 2 + 2, -h / 2 + 2), R(-w / 2 + 2, h / 2 - 2)], fill=(236, 104, 76), width=2); d.line([R(-w / 2, 0), R(w / 2, 0)], fill=(60, 52, 70), width=4)
    p.crater(X, (92, 62, 50), 100, hot=(255, 170, 60)); p.slash(120, 104, 92, -120, 52, (255, 130, 40), 26); p.burst(X + 4, 118, 44, (255, 150, 40), 4, 15)
    p.spr("grimhold", "ult_loop", 3, 104, 158, rim=(255, 190, 110), glow=(170, 50, 10), ghosts=(-15, 1, 3, (210, 90, 30))); p.spr("aurel", "thrown", 3, 254, 104, True, 24, hurt=.18, rim=(255, 210, 120), ghosts=(-13, 8, 3, (190, 80, 30))); p.bits(X, 100, (255, 200, 90), 80, 160, 4); return p


def f4():  # VOLT's punch
    p = Pic("NeonRooftops", CYAN, dim=.55, tint=.5); X, Y = 132, 66
    p.glow(X, Y, 140, (50, 190, 255), .85); p.rays(X, Y, (120, 230, 255), 50, 84); p.crater(X, (50, 62, 92), 80, hot=CYAN)
    for i, (x, y) in enumerate(((10, 0), (90, -4), (176, -6), (236, 20), (238, 110), (6, 90))): p.bolt(X, Y, x, y, (60, 170, 255), i + 3, 4, 10)
    p.spr("nyx", "thrown", 1, 190, 104, True, -14, hurt=.18, rim=(200, 140, 255), ghosts=(-11, 3, 3, (110, 60, 220))); p.burst(X, Y + 4, 40, (70, 190, 255), 6, 15); p.spr("volt", "ult_loop", 2, 74, rim=(150, 235, 255), glow=(20, 80, 200), ghosts=(-15, 1, 3, (40, 130, 230))); p.bits(X, Y, (120, 230, 255), 70, 120, 3); return p


def f5():  # AUREL comes down out of the sun
    p = Pic("SunwingKeep", GOLD, w=320, floor=152, dim=.6, tint=.5); X, Y = 196, 122; d = p.d()
    p.glow(70, 0, 260, (255, 210, 90), .8)
    for a in range(9): d.polygon([(40, -30), (40 + a * 44 - 30, 190), (40 + a * 44 - 14, 190)], fill=(255, 226, 130))
    p.rays(X, Y, (255, 230, 150), 50, 120); p.crater(X, (112, 100, 92), 100, hot=(255, 220, 110)); p.ring(X, 156, 90, GOLD, .22); p.slash(150, 86, 88, -150, 40, (255, 190, 50), 26); p.burst(X, Y, 46, (255, 180, 40), 9, 15)
    r = random.Random(11); d = p.d()
    for _ in range(26): # feathers
        x, y, l, a = r.uniform(6, 314), r.uniform(6, 140), r.uniform(6, 10), r.uniform(0, 3.1); C, S = math.cos(a), math.sin(a); q = [(x + u * l * C - v * l * S, y + u * l * S + v * l * C) for u, v in ((-1, 0), (-.2, -.36), (.7, -.26), (1, 0), (.5, .3), (-.3, .3))]
        d.polygon(q, fill=(255, 250, 232), outline=(150, 110, 50))
    p.spr("brakka", "thrown", 2, 250, 148, True, 0, hurt=.18, rim=(255, 190, 110), ghosts=(-12, 3, 3, (200, 110, 40))); p.spr("aurel", "ult_loop", 6, 136, 124, rim=(255, 240, 170), glow=(200, 120, 10), ghosts=(-17, -13, 4, (255, 200, 90)))
    p.bits(X, Y, (255, 220, 110), 70, 150, 3); return p


def f6():  # fire against ice
    p = Pic("ShatteredRealm", (150, 120, 255), dim=.5, tint=.4); X, Y = 120, 64; b = np.asarray(p.im).astype(float); xx = np.arange(p.w)[None, :, None]; k = np.where(xx < X, np.array(FLAME)[None, None], np.array(ICE)[None, None]); p.im = Image.fromarray((b * .45 + b.mean(2, keepdims=True) / 255 * k * .9).clip(0, 255).astype("uint8"))
    p.glow(30, 90, 130, FLAME, .8); p.glow(210, 90, 130, (60, 170, 255), .8); p.rays(X, Y, (255, 240, 220), 44, 84); p.crater(X, (78, 66, 86), 84); d = p.d(); r = random.Random(3)
    for i in range(16): # flames on one side, ice on the other
        x, h = r.uniform(-4, 84), r.uniform(18, 50)
        for z, f in ((1, (220, 60, 20)), (.66, (255, 150, 40)), (.34, (255, 240, 150))): d.polygon([(x - 7 * z, 126), (x - 5 * z, 126 - h * z * .5), (x + 3 * z, 126 - h * z), (x + 5 * z, 126 - h * z * .4), (x + 8 * z, 126)], fill=f)
        x, h, t = r.uniform(156, 244), r.uniform(18, 52), r.uniform(-10, 14); d.polygon([(x - 6, 126), (x + t, 126 - h), (x + 6, 126)], fill=(120, 210, 250), outline=(20, 50, 100)); d.polygon([(x - 3, 126), (x + t, 128 - h), (x, 126)], fill=(230, 250, 255))
    p.slash(70, 70, 72, -110, 50, FLAME, 20); p.slash(170, 70, 72, 130, 290, (90, 200, 255), 20); p.spr("brakka", "ult_loop", 2, 62, rim=(255, 190, 90), glow=(170, 40, 10), ghosts=(-14, 1, 3, (220, 80, 20))); p.spr("rime", "ult_loop", 2, 180, flip=True, rim=(190, 240, 255), glow=(20, 80, 190), ghosts=(14, 1, 3, (50, 150, 230)))
    p.burst(X, Y + 6, 36, (255, 225, 140), 3, 15); p.bits(80, Y, FLAME, 40, 90, 3); p.bits(160, Y, ICE, 40, 90, 8); return p


def f7():  # SUMI and ODETTE from both sides
    p = Pic("LanternShrine", BLOOD, dim=.55, tint=.55); X, Y = 120, 64
    p.glow(X, Y, 135, (255, 50, 90), .8); p.rays(X, Y, (255, 130, 160), 50, 90); p.crater(X, (92, 48, 58), 86, hot=(255, 90, 130)); p.burst(X, Y + 6, 56, (255, 70, 100), 5, 17)
    p.spr("kage", "knockback", 1, X + 2, 118, True, hurt=.18, rim=(255, 200, 210)); p.spr("sumi", "ult_loop", 3, 50, rim=(255, 150, 170), glow=(130, 10, 50), ghosts=(-14, 1, 3, (200, 40, 80))); p.spr("sumi", "odette_awake", OD, 192, flip=True, rim=(255, 220, 170), glow=(130, 10, 50), ghosts=(14, 1, 3, (230, 60, 90)))
    for x, y, z in ((4, 6, 3), (92, 6, 2), (216, 6, 3), (136, 6, 2), (4, 72, 2), (224, 76, 2)): heart(p, x, y, z)
    p.bits(X, Y, (255, 120, 150), 60, 120, 3); return p


def f8():  # everybody at once
    p = Pic("SunkenTemple", (90, 120, 255), w=320, floor=150, dim=.5, tint=.5); X, Y = 160, 92
    p.glow(X, Y, 190, (150, 110, 255), .8); p.rays(X, Y, (190, 170, 255), 64, 112); p.crater(X, (66, 74, 104), 110, hot=(255, 200, 90))
    p.spr("vesper", "thrown", 2, 62, 92, False, 20, hurt=.18, rim=VIO, ghosts=(10, 9, 3, (120, 50, 170))); p.spr("odo", "thrown", 1, 262, 92, True, -10, hurt=.18, rim=(150, 230, 110), ghosts=(-10, 9, 3, (60, 130, 50)))
    p.slash(X, Y + 4, 84, 190, 350, GOLD, 18); p.burst(X, Y + 18, 50, (255, 190, 70), 4, 17); p.spr("kodi", "ult_loop", 4, 158, 112, rim=(190, 240, 255), glow=(30, 90, 190), ghosts=(-6, 13, 3, (60, 150, 220)))
    p.spr("ganto", "heavy", 5, 56, 168, rim=(255, 220, 120), glow=(170, 90, 10), ghosts=(-14, 0, 3, (220, 140, 40))); p.spr("tink", "ult_loop", 2, 266, 168, True, rim=(255, 200, 110), glow=(150, 70, 10), ghosts=(14, 0, 3, (200, 110, 30))); p.spr("marlo", "ult_loop", 7, 122, 176, rim=(255, 180, 90)); p.spr("seiryu", "ult_loop", 2, 206, 176, True, rim=(210, 170, 255)); p.bits(X, Y, (255, 210, 120), 90, 160, 4); return p


HAND, SQ, OD = 3, 7, 3
ALL = [("blades", f1), ("giant_hand", f2), ("gate", f3), ("lightning", f4), ("sun_dive", f5), ("fire_and_ice", f6), ("both_sides", f7), ("brawl", f8)]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    L = [int(a) for a in sys.argv[1:]] or list(range(1, len(ALL) + 1))
    o = Image.new("RGB", (1928, -(-len(L) // 2) * 548))
    for j, i in enumerate(L):
        n, f = ALL[i - 1]
        im = f().out()
        q = os.path.join(OUT, f"fight_{i:02d}_{n}.png")
        im.save(q, optimize=True)
        print(os.path.basename(q), im.size, round(os.path.getsize(q) / 1e6, 2), "MB")
        o.paste(im.resize((960, 540), Image.BOX), (j % 2 * 968, j // 2 * 548))
    o.save(os.path.join(c.ROOT, "videos", "film", "fight_sheet.png"))
