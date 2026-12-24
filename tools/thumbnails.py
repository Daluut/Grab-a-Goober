"""GAME PAGE THUMBNAILS, 1920 x 1080, under 3 MB (Roblox's limit), from the fighters' full-size pictures (tools/big_art.py), the painted
arenas and frames of real fights (tools/shorts, jobs_3.txt) -> videos/out/thumbnails/
	python3 tools/thumbnails.py          all of them, and a sheet of small ones beside them (that is how players see them)
	python3 tools/thumbnails.py 1 4      only those"""
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path[:0] = [os.path.join(os.path.dirname(os.path.abspath(__file__)), "shorts")]
import cinematic_trailer as c
from big_art import big

W, H = 1920, 1080
c.W, c.H, c.TALL = W, H, False
OUT = os.path.join(c.ROOT, "videos", "out", "thumbnails")
INK, WHITE, GOLD, RED, BLUE = c.INK, c.WHITE, c.GOLD, (255, 70, 60), (90, 200, 255)


def tint(im, k, a):
    """the picture in one colour's light"""
    g = np.asarray(im.convert("L")).astype(float)[..., None] / 255
    q = np.clip(g * np.array(k) * 1.5, 0, 255)
    return Image.blend(im, Image.fromarray(q.astype("uint8")), a)


def scene(name, k, at=(960, 480), a=0.45, dim=1.0, zoom=1.5, lines=80, inner=520, x=672, y=378, blur=3):
    cv = c.Cam(x, y, zoom).back(c.stage(name)).convert("RGB")
    cv = tint(cv.filter(ImageFilter.GaussianBlur(blur)), k, a)
    cv = Image.eval(cv, lambda v: int(min(255, v * dim)))
    glow(cv, *at, 760, k, 0.75)
    if lines:
        fx = c.Fx(); c.rays(fx, *at, 2.0, tuple(min(255, int(v * .5 + 128)) for v in k), inner, lines, 105, 30); fx.lay(cv)
    return cv


def glow(cv, x, y, r, k, a=0.7):
    yy, xx = np.mgrid[0:H // 8, 0:W // 8]; d = np.hypot(xx * 8 - x, yy * 8 - y) / r
    m = Image.fromarray((np.clip(1 - d, 0, 1) ** 1.6 * 255 * a).astype("uint8")).resize((W, H), Image.BILINEAR)
    cv.paste(ImageChops.screen(cv, Image.composite(Image.new("RGB", (W, H), k), Image.new("RGB", (W, H)), m)))


def edge(im, px, k):
    a = im.getchannel("A"); m = a.resize((im.width // 2, im.height // 2)).filter(ImageFilter.MaxFilter(px // 2 * 2 + 1)).resize(im.size)
    o = Image.new("RGBA", im.size, k + (0,)); o.putalpha(m.point(lambda v: 255 if v > 90 else 0)); return o


def hero(cv, who, x, bottom, h, rim, flip=False, rot=0, ink=9, line=4, what="bust_ult", dim=1.0):
    """a fighter h px tall, dark outline, then a thin bright one, then a soft light behind"""
    im = big(who, what); im = im.crop(im.getbbox()); z = h / im.height
    im = im.resize((round(im.width * z), h), Image.LANCZOS)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    p = Image.new("RGBA", (im.width + 160, im.height + 160)); p.alpha_composite(im, (80, 80)); p = p.rotate(rot, Image.BICUBIC)
    if dim != 1:
        a = p.getchannel("A"); p = Image.eval(p.convert("RGB"), lambda v: int(v * dim)).convert("RGBA"); p.putalpha(a)
    X, Y = round(x - p.width / 2), round(bottom - p.height + 80)
    g = edge(p, 24, rim); g.putalpha(g.getchannel("A").filter(ImageFilter.GaussianBlur(26))); cv.paste(g, (X, Y), g)
    if line: e = edge(p, ink + 2 * line, rim); cv.paste(e, (X, Y), e)
    e = edge(p, ink, INK); cv.paste(e, (X, Y), e)
    cv.paste(p, (X, Y), p)


def sparks(cv, x, y, k, n=60, far=900, seed=1, big_=1.0):
    fx = c.Fx(); r = random.Random(seed)
    for _ in range(n):
        an, d = r.uniform(0, 6.283), r.uniform(60, far); s = r.choice((4, 6, 9, 13)) * big_ * (1.2 - d / far)
        fx.dot(x + np.cos(an) * d, y + np.sin(an) * d * .7, max(3, s), (WHITE if r.random() < .35 else k) + (255,))
    fx.lay(cv)


def clash(cv, x, y, k, z=1.0):
    fx = c.Fx(); r = random.Random(4)
    for i in range(22):
        an = i / 22 * 6.283 + r.uniform(-.1, .1); d = r.uniform(170, 520) * z
        fx.line(x, y, x + np.cos(an) * d, y + np.sin(an) * d, 60 * z, WHITE + (255,) if i % 2 else k + (255,))
    fx.disc(x, y, 88 * z, WHITE + (255,)); fx.lay(cv); glow(cv, x, y, 520 * z, k, .9)


def say(cv, s, x, y, wide, f1=WHITE, f2=GOLD, rot=0, out=13):
    """pixel letters `wide` px across, round (x, y): light above, colour below, one dark outline that follows the letters"""
    f = c.ImageFont.truetype(c.FONT, 8); b = f.getbbox(s); m = Image.new("L", (b[2] - b[0], b[3] - b[1])); d = ImageDraw.Draw(m); d.fontmode = "1"; d.text((-b[0], -b[1]), s, 255, f)
    m = m.crop(m.getbbox()); z = max(1, round(wide / m.width)); m = m.resize((m.width * z, m.height * z), 0); g = np.linspace(0, 1, m.height)[:, None]
    g = np.where(g < .45, 0, np.where(g < .7, .55, 1)); col = np.array(f1) * (1 - g) + np.array(f2) * g
    im = Image.fromarray(np.repeat(col[:, None], m.width, 1).astype("uint8")).convert("RGBA"); im.putalpha(m); im = ImageOpsPad(im, 70)
    e = edge(im, 2 * out, INK); o = Image.new("RGBA", im.size); o.alpha_composite(e, (0, 14)); o.alpha_composite(e); o.alpha_composite(im); o = o.rotate(rot, Image.BICUBIC, expand=True)
    cv.paste(o, (round(x - o.width / 2), round(y - o.height / 2)), o)


def logo(cv, x, y, w):
    im = c.logo(); z = w / im.width
    e = edge(ImageOpsPad(im, 12), 8, INK); c.put(cv, e, x, y, e.width / 2, e.height / 2, z); c.put(cv, im, x, y, im.width / 2, im.height / 2, z)


def ImageOpsPad(im, p):
    o = Image.new("RGBA", (im.width + 2 * p, im.height + 2 * p)); o.alpha_composite(im, (p, p)); return o


def low(cv, k=(6, 4, 14), y=700, a=0.92):
    m = Image.fromarray((np.repeat(np.clip((np.arange(H) - y) / (H - y), 0, 1)[:, None], W, 1) * 255 * a).astype("uint8")); cv.paste(Image.new("RGB", (W, H), k), (0, 0), m)


def halves(a, b, slope=190, line=WHITE):
    m = Image.new("L", (W, H), 0); p = [(960 + slope, 0), (960 - slope, H)]; ImageDraw.Draw(m).polygon([(0, 0), p[0], p[1], (0, H)], fill=255)
    cv = Image.composite(a, b, m); ImageDraw.Draw(cv).line(p, fill=INK, width=34); ImageDraw.Draw(cv).line(p, fill=line, width=16); return cv


# ---- the pictures
def t1():  # two rivals, blades out
    a = scene("LanternShrine", (255, 60, 50), (480, 480), .55); hero(a, "tesshin", 440, 1130, 1060, (255, 120, 90))
    b = scene("BloodmoonThrone", (80, 120, 255), (1440, 480), .6); hero(b, "kage", 1500, 1130, 1060, (130, 170, 255), True)
    cv = halves(a, b); clash(cv, 960, 860, (255, 210, 90), .5); say(cv, "VS", 960, 860, 330); return cv


def t2():  # AUREL's wings
    cv = scene("SunwingKeep", (50, 110, 255), (960, 470), .62, .75, lines=110, inner=600); glow(cv, 960, 470, 900, (255, 170, 40), .8); sparks(cv, 960, 480, GOLD, 170, 1200, 3, 1.3)
    hero(cv, "aurel", 960, 1190, 1180, (255, 226, 120), line=5); low(cv, (10, 8, 40), 820, .8); logo(cv, 960, 935, 760); return cv


def t3():  # everybody
    cv = scene("ShatteredRealm", (150, 80, 255), (960, 330), .5, .8, inner=420); V = (170, 130, 255)
    hero(cv, "aurel", 960, 900, 890, GOLD, line=4)
    for w, x, f in (("odo", 235, 0), ("vesper", 590, 0), ("seiryu", 1330, 1), ("pip", 1690, 1)): hero(cv, w, x, 640, 600, V, f, line=0, dim=.8)
    for w, x, f in (("tink", 100, 0), ("ganto", 455, 0), ("marlo", 1455, 1), ("nyx", 1800, 1)): hero(cv, w, x, 860, 560, V, f, line=0, dim=.9)
    for w, x, f in (("kodi", 700, 0), ("rime", 1190, 1)): hero(cv, w, x, 1090, 600, (255, 226, 130), f, line=3)
    for w, x, f in (("brakka", 235, 0), ("volt", 1690, 1)): hero(cv, w, x, 1130, 620, (255, 226, 130), f, line=3)
    for w, x, f in (("tesshin", 430, 0), ("kage", 1440, 1)): hero(cv, w, x, 1240, 580, (255, 226, 130), f, line=3)
    low(cv, y=800, a=.8); say(cv, "17 FIGHTERS", 960, 985, 1300); return cv


def t4():  # lightning against a glitch
    a = scene("NeonRooftops", (40, 190, 255), (480, 480), .55); sparks(a, 700, 440, BLUE, 90, 800, 8, 1.2); hero(a, "volt", 480, 1130, 1050, (120, 230, 255))
    b = scene("NeonRooftops", (190, 50, 255), (1440, 480), .6, x=900); sparks(b, 1200, 440, (230, 150, 255), 90, 800, 9, 1.2); hero(b, "nyx", 1440, 1130, 1050, (220, 140, 255), True)
    cv = halves(a, b, line=(120, 240, 255)); low(cv, y=800, a=.7); say(cv, "PICK A SIDE", 960, 960, 1300, WHITE, BLUE); return cv


def t5():  # five pairs of eyes
    cv = Image.new("RGB", (W, H), INK); L = [("kage", (90, 120, 255)), ("tesshin", RED), ("rime", BLUE), ("aurel", GOLD)]
    from PIL import ImageDraw as D
    for i, (w, k) in enumerate(L):
        im = Image.open(os.path.join(c.ROOT, "assets", "duels", "source", "user", w, f"{w}_eyes_closeup.png")).convert("RGB")
        n = c.NAMES.index(w.upper()) + 1; im = c.picture(w, "Eyes").convert("RGB"); z = W * 1.04 / im.width
        im = im.resize((round(im.width * z), round(im.height * z)), 0); y0 = i * 270; h = 330; top = max(0, (im.height - h) // 2)
        m = Image.new("L", (W, H), 0); D.Draw(m).polygon([(0, y0 + 40), (W, y0 - 40), (W, y0 + 230), (0, y0 + 310)], fill=255)
        q = Image.new("RGB", (W, H), k); q.paste(im.crop((0, top, W, top + h)), (0, y0 - 30)); cv.paste(q, (0, 0), m)
        D.Draw(cv).line([(0, y0 + 40), (W, y0 - 40)], fill=INK, width=26); D.Draw(cv).line([(0, y0 + 40), (W, y0 - 40)], fill=k, width=10)
    low(cv, y=760, a=.45); logo(cv, 960, 905, 760); return cv


def t6():  # fire against ice
    a = scene("GreatForge", (255, 110, 20), (480, 480), .4, 1.1); sparks(a, 600, 500, (255, 170, 60), 130, 900, 2, 1.3); hero(a, "brakka", 470, 1130, 1050, (255, 190, 80))
    b = scene("SunkenTemple", (70, 190, 255), (1440, 480), .5, 1.1); sparks(b, 1300, 500, (170, 235, 255), 130, 900, 5, 1.3); hero(b, "rime", 1440, 1130, 1050, (170, 235, 255), True)
    cv = halves(a, b); say(cv, "FIRE", 420, 970, 620, (255, 240, 150), (255, 110, 20)); say(cv, "ICE", 1500, 970, 480, WHITE, BLUE); return cv


def fight(name, f, zoom, drop=0):
    """a frame of a real fight, the camera near, without the HUD"""
    import roblox_trailer as rt; from edit import shot; rt.size()
    d = shot(name, f); nw = int(d["nw"]); X, _ = rt.cam(name, 1.9)[f]; cv = Image.new("RGBA", (W, H))
    els = [e for e in d["els"][:nw] if e.get("text") not in ("P1", "CPU") and not (e["name"] == "Frame" and e["w"] < 240 and e["h"] < 90 and e["y"] + e["h"] < 640)]  # (no name tags, no damage number)
    k = zoom / 2; rt.draw(cv, els, k, 960 - X * k, 540 + (930 + drop - 540) / 2 - 842 * k); return cv.convert("RGB").crop((480, 270, 1440, 810)).resize((W, H), 0)


def t7():  # a real moment of a real fight
    cv = fight("nw4", 516, 2.4, 40); glow(cv, 960, 560, 800, (90, 170, 255), .3); say(cv, "1V1", 960, 210, 620, (255, 240, 150), (255, 110, 30)); return cv


def t8():  # KODI
    cv = scene("OldWood", (60, 190, 255), (1200, 480), .5, .8, lines=110, inner=560); sparks(cv, 1230, 560, (190, 240, 255), 130, 1100, 6, 1.3); hero(cv, "kodi", 1290, 1160, 1140, (150, 230, 255), line=5)
    say(cv, "WHO WILL", 420, 300, 700); say(cv, "YOU", 420, 480, 440); say(cv, "MAIN?", 420, 690, 700, (255, 240, 150), (255, 110, 30)); return cv


def t9():  # eight arenas, the fighters before them
    cv = Image.new("RGB", (W, H), INK); N = ["GreatForge", "LanternShrine", "ShatteredRealm", "NeonRooftops", "SunkenTemple", "SunwingKeep", "BloodmoonThrone", "OldWood"]
    for i, n in enumerate(N):
        im = c.stage(n); z = H / im.height * 1.02; im = im.resize((round(im.width * z), round(im.height * z))); s = 120; w = (W + 2 * s) / 8; x0 = -s + i * w; m = Image.new("L", (W, H), 0)
        ImageDraw.Draw(m).polygon([(x0 + s, 0), (x0 + w + s, 0), (x0 + w - s, H), (x0 - s, H)], fill=255); q = Image.new("RGB", (W, H)); q.paste(im, (round(x0 + w / 2 - im.width / 2), 0)); cv.paste(q, (0, 0), m)
        ImageDraw.Draw(cv).line([(x0 + s, 0), (x0 - s, H)], fill=INK, width=22); ImageDraw.Draw(cv).line([(x0 + s, 0), (x0 - s, H)], fill=WHITE, width=8)
    hero(cv, "marlo", 430, 1130, 900, (255, 190, 90)); hero(cv, "vesper", 1500, 1130, 900, (220, 140, 255), True); low(cv, y=720, a=.85); say(cv, "8 ARENAS", 960, 960, 1250); return cv


def t10():  # the gauntlet comes at you
    cv = scene("GreatForge", (255, 160, 40), (760, 640), .45, .85, lines=120, inner=480); clash(cv, 500, 900, (255, 180, 50), .8); hero(cv, "tink", 1080, 1230, 1220, (255, 220, 120), line=5); logo(cv, 370, 215, 640); return cv


ALL = [("rivals", t1), ("wings", t2), ("17_fighters", t3), ("pick_a_side", t4), ("eyes", t5), ("fire_and_ice", t6), ("1v1", t7), ("who_will_you_main", t8), ("8_arenas", t9), ("gauntlet", t10)]


def make(i):
    name, f = ALL[i - 1]; cv = c.bloom(f().convert("RGB"), .22); cv = Image.blend(cv, ImageChops.multiply(cv, c.vignette()), .35)
    p = os.path.join(OUT, f"thumb_{i:02d}_{name}.jpg"); q = 95
    while True:
        cv.save(p, quality=q, subsampling=0, optimize=True)
        if os.path.getsize(p) < 2.9e6: break
        q -= 3
    return p


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor as Pool
    os.makedirs(OUT, exist_ok=True); L = [int(a) for a in sys.argv[1:]] or list(range(1, len(ALL) + 1))
    with Pool(3) as p: P = list(p.map(make, L))
    o = Image.new("RGB", (1600, -(-len(P) // 2) * 455))
    for i, q in enumerate(P): im = Image.open(q); print(os.path.basename(q), im.size, round(os.path.getsize(q) / 1e6, 2), "MB"); o.paste(im.resize((800, 450)), (i % 2 * 800, i // 2 * 455))
    o.save(os.environ.get("SHEET", os.path.join(c.ROOT, "videos", "film", "thumbs.png")))
