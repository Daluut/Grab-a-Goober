"""The UI redesign (Phase 14) as drawings:  python3 tools/ui_design.py [--js OUTDIR]

One description of every key screen, drawn twice: docs/ui/NN_name.png (1920 x 1080, to look at) and, with --js, as Figma
Plugin API code (real rectangles, vectors and text, not pictures). Canvas 960 x 540 units, one art pixel = 2 units, the 8 unit
grid; type is Press Start 2P in multiples of 8 and Montserrat Bold for sentences. Numbers and names shown are examples.
Identity: an arcade cabinet at a night shrine: lacquered wood and washi paper, slanted lintels, red seals, gold fittings.
"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = os.path.join(ROOT, "assets", "duels")
PX = os.path.join(ROOT, "tools", "fonts", "PressStart2P-Regular.ttf")
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
Z = 2  # png pixels per unit
C = dict(
    ink="140D1C", night="10182C", dusk="24304E", wood="3B211C", wood2="5C3224", wood3="7E4A30", lacq="231620", lacq2="35222C",
    red="C62F3C", red2="8C1D2E", red3="E85A52", gold="F6C448", gold2="B47A24", cream="F6EBD2", paper="EBDCBA", tan="CDB48A", brown="6B4A34",
    fire="FFA83E", cyan="5CE8F6", green="6FCB5C", blue="4C8CF0", grey="8B8594", white="FFFFFF", dim="B9AC94", shade="000000")
ACC = dict(KODI="B87A42", VOLT="50C8F0", GANTO="E0A83C", ODO="62A83E", BRAKKA="E0662E", SEIRYU="B6B0D8", MARLO="3E7CD8", NYX="8E5CE0", RIME="8ED4F6",
           SUMI="CE2C3E", TINK="C8803C", AUREL="F0CC58", PIP="C8A24A", GRIMHOLD="98A2B2", TESSHIN="D03440", KAGE="5470D8", VESPER="B050D0")
ROSTER = list(ACC)
RANKS = ["PAPER", "WOOD", "BRONZE", "SILVER", "GOLD", "JADE", "LANTERN", "LANTERN MASTER", "LAST LANTERN"]
RANKC = ["E2D8BE", "AA7040", "CE844C", "CED6E6", "F6C448", "54D28C", "FF7846", "FF5678", "FFEC96"]

ICONS = {
    "swords": "x.........x xx.......xx .xx.....xx. ..xx...xx.. ...xx.xx... ....xxx.... ...xx.xx... x.xx...xx.x .xx.....xx. x.x.....x.x x.........x",
    "lantern": "....xxx.... .....x..... ...xxxxx... ..xx.x.xx.. ..x..x..x.. .xx..x..xx. .xx..x..xx. ..x..x..x.. ..xx.x.xx.. ...xxxxx... ....x.x....",
    "crown": "........... x....x....x xx..xxx..xx xxx.xxx.xxx xxxxxxxxxxx xxxxxxxxxxx .xxxxxxxxx. .xxxxxxxxx. ........... .xxxxxxxxx. ...........",
    "joystick": "....xxx.... ...xxxxx... ...xxxxx... ....xxx.... .....x..... .....x..... .....x..... ..xxxxxxx.. .xxxxxxxxx. xxxxxxxxxxx xxxxxxxxxxx",
    "chip": "..x.x.x.x.. ..x.x.x.x.. xxxxxxxxxxx ..x.....x.. xxx.xxx.xxx ..x.xxx.x.. xxx.xxx.xxx ..x.....x.. xxxxxxxxxxx ..x.x.x.x.. ..x.x.x.x..",
    "target": "...xxxxx... ..x.....x.. .x..xxx..x. x..x...x..x x.x..x..x.x x.x.xxx.x.x x.x..x..x.x x..x...x..x .x..xxx..x. ..x.....x.. ...xxxxx...",
    "people": ".xxx....... .xxx..xxx.. .xxx..xxx.. ..x...xxx.. xxxxx..x... xxxxxxxxxx. xxxxxxxxxxx xxxxxxxxxxx xxxxx.xxxxx xxxxx.xxxxx ...........",
    "star": ".....x..... .....x..... ....xxx.... ....xxx.... xxxxxxxxxxx .xxxxxxxxx. ..xxxxxxx.. ..xxxxxxx.. ..xxx.xxx.. .xx.....xx. .x.......x.",
    "bag": "....xxx.... ...x...x... ...x...x... .xxxxxxxxx. .xxxxxxxxx. .xxxx.xxxx. .xxx...xxx. .xxxx.xxxx. .xxxxxxxxx. .xxxxxxxxx. ...........",
    "gear": "....xxx.... .xx.xxx.xx. .xxxxxxxxx. ..xxx.xxx.. xxxx...xxxx xxx.....xxx xxxx...xxxx ..xxx.xxx.. .xxxxxxxxx. .xx.xxx.xx. ....xxx....",
    "lock": "...xxxxx... ..xx...xx.. ..x.....x.. ..x.....x.. .xxxxxxxxx. .xxxxxxxxx. .xxxx.xxxx. .xxxx.xxxx. .xxxxxxxxx. .xxxxxxxxx. ...........",
    "check": "..........x .........xx ........xx. .......xx.. x.....xx... xx...xx.... .xx.xx..... ..xxx...... ...x....... ........... ...........",
    "coin": "...xxxxx... ..xxxxxxx.. .xxx...xxx. xxx..x..xxx xxx.xxx.xxx xxx.xxx.xxx xxx.xxx.xxx xxx..x..xxx .xxx...xxx. ..xxxxxxx.. ...xxxxx...",
    "plus": "........... ....xxx.... ....xxx.... ....xxx.... .xxxxxxxxx. .xxxxxxxxx. .xxxxxxxxx. ....xxx.... ....xxx.... ....xxx.... ...........",
    "book": "........... xxxx...xxxx x..xx.xx..x x...xxx...x x.x..x..x.x x....x....x x.x..x..x.x x....x....x xxxx.x.xxxx ...xxxxx... ...........",
    "flag": ".xx........ .xxxxxxxxx. .xxxxxxxx.. .xxxxxxx... .xxxxxxxx.. .xxxxxxxxx. .xx........ .xx........ .xx........ .xx........ .xx........",
    "bolt": "......xxx.. .....xxx... ....xxx.... ...xxx..... ..xxxxxxx.. .....xxx... ....xxx.... ...xxx..... ..xxx...... ..xx....... ..x........",
    "shield": ".xxxxxxxxx. .x...x...x. .x...x...x. .x...x...x. .xxxxxxxxx. .x...x...x. .x...x...x. ..x..x..x.. ..xx.x.xx.. ...xxxxx... .....x.....",
    "fist": "........... ..xx.xx.... .xxxxxxxxx. .xxxxxxxxxx xxxxxxxxxxx xxxxx....xx xxxxxxxxxxx .xxxxxxxxx. .xxxxxxxx.. ..xxxxxxx.. ...........",
    "left": "......xx... .....xx.... ....xx..... ...xx...... ..xx....... ..xx....... ...xx...... ....xx..... .....xx.... ......xx... ...........",
    "up": "........... .....x..... ....xxx.... ...xxxxx... ..xxx.xxx.. .xxx...xxx. .....x..... ....xxx.... ...xxxxx... ..xxx.xxx.. .xxx...xxx.",
    "claw": ".x...x...x. .xx..xx..xx .xx..xx..xx ..xx..xx..x ..xx..xx..x ..xx..xx..x ...xx..xx.. ...xx..xx.. ....x...x.. ....x...x.. ...........",
    "gift": "..xx...xx.. ..xxx.xxx.. ....xxx.... xxxxxxxxxxx xxxxx.xxxxx ........... .xxxx.xxxx. .xxxx.xxxx. .xxxx.xxxx. .xxxx.xxxx. .xxxx.xxxx.",
    "pause": "........... .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. .xxx...xxx. ...........",
}


def rgb(c):
    c = C.get(c, c)
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


# ART: every picture a screen uses, once (these are the only bitmaps in the Figma file: the game's own art)
_art = {}


def art(name):
    """hero:KODI:cell | face:KODI | rank:4 | logo | stage:LanternShrine | thumb:OldWood | skin:SkinKodi:cell"""
    if name in _art:
        return _art[name]
    k = name.split(":")
    if k[0] in ("hero", "skin"):
        i, cell = (ROSTER.index(k[1]) + 1 if k[0] == "hero" else k[1]), int(k[2])
        im = Image.open(os.path.join(A, "v2", f"fighter_{i:02d}_1.png") if k[0] == "hero" else os.path.join(A, "v2", "skins", f"{i}_1.png")).convert("RGBA")
        im = im.crop((cell % 8 * 128, cell // 8 * 128, cell % 8 * 128 + 128, cell // 8 * 128 + 128))
        if len(k) > 3:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
    elif k[0] == "face":
        i = ROSTER.index(k[1])
        im = Image.open(os.path.join(A, "portraits.png")).convert("RGBA")
        im = faces(im, i)
    elif k[0] == "rank":
        im = Image.open(os.path.join(ROOT, "assets", "ui", "rank_emblems.png")).convert("RGBA").crop((int(k[1]) * 24, 0, int(k[1]) * 24 + 24, 24))
    elif k[0] == "logo":
        im = Image.open(os.path.join(A, "ui", "logo_pixelclash.png")).convert("RGBA")
    elif k[0] == "stage":
        im = Image.open(os.path.join(A, "maps", k[1] + ".png")).convert("RGBA").crop((0, 0, 640, 360))
    elif k[0] == "thumb":
        im = Image.open(os.path.join(A, "maps", k[1] + "_thumb.png")).convert("RGBA")
    _art[name] = im
    return im


def faces(im, i):  # DuelConfig.Art.Portraits: 64 px cells, two fighters a row, four faces each (the first is the calm one)
    x, y = i * 4 % 8 * 64, i * 4 // 8 * 64
    return im.crop((x, y, x + 64, y + 64))


class Screen:
    def __init__(self, name, title, w=960, h=540):
        self.name, self.title, self.w, self.h, self.ops = name, title, w, h, []

    # primitives ---------------------------------------------------------------------------------------
    def r(self, x, y, w, h, fill, a=1):
        self.ops.append(["r", x, y, w, h, C.get(fill, fill), a])

    def poly(self, pts, fill, a=1):
        self.ops.append(["p", [round(v, 1) for p in pts for v in p], C.get(fill, fill), a])

    def t(self, x, y, text, size=8, color="cream", al="l", w=0, sans=False, ink=False):
        """x, y: the top of the text; al l / c / r about x; w: wrap at"""
        self.ops.append(["t", x, y, str(text), size, C.get(color, color), al, w, 1 if sans else 0, 1 if ink else 0])

    def i(self, name, x, y, w, h=None, a=1):
        im = art(name)
        self.ops.append(["i", name, x, y, w, h or w * im.height / im.width, a])

    def icon(self, name, x, y, k=2, color="cream", shadow=True):
        rows = ICONS[name].split()
        for col, d in ((("ink", k),) if shadow else ()) + ((color, 0),):
            rects = []
            for j, row in enumerate(rows):
                a = 0
                while a < len(row):
                    if row[a] == "x":
                        b = a
                        while b < len(row) and row[b] == "x":
                            b += 1
                        rects.append((x + a * k + d, y + j * k + d, (b - a) * k, k))
                        a = b
                    a += 1
            self.ops.append(["v", rects, C.get(col, col), 1])

    def g(self, name):
        self.ops.append(["g", name])

    # the kit ------------------------------------------------------------------------------------------
    def slab(self, x, y, w, h, s, fill, edge="ink", lip=None, low=None):
        """a slanted slab with stepped (pixel) ends, a dark outline, a light lip and a dark foot. s: how far it leans"""
        def shape(o):
            n = max(1, int(abs(s) // 2))
            l, r = [], []
            for k in range(n):
                y0, y1 = y - o + (h + 2 * o) * k / n, y - o + (h + 2 * o) * (k + 1) / n
                y0, y1 = round(y0 / 2) * 2, round(y1 / 2) * 2
                off = (n - 1 - k) * 2 * (1 if s > 0 else -1)
                off += 0 if s > 0 else (n - 1) * 2
                l += [(x - o + off, y0), (x - o + off, y1)]
                r += [(x + w + o + off, y0), (x + w + o + off, y1)]
            return l + r[::-1]
        if edge:
            self.poly(shape(2), edge)
        self.poly(shape(0), fill)
        n = max(1, int(abs(s) // 2))
        top = (n - 1) * 2 if s > 0 else 0
        bot = 0 if s > 0 else (n - 1) * 2
        if lip:
            self.r(x + top + 2, y, w - 4, 2, lip)
        if low:
            self.r(x + bot + 2, y + h - 4, w - 4, 4, low)

    def board(self, x, y, w, h, title=None, tone="lacq", rail="red", tw=None):
        """a lacquered board with gold corner fittings; a title hangs on it like a lintel"""
        paper = tone == "paper"
        self.r(x - 2, y - 2, w + 4, h + 4, "ink")
        self.r(x, y, w, h, "wood3" if not paper else "brown")
        self.r(x + 4, y + 4, w - 8, h - 8, "ink" if not paper else "tan")
        self.r(x + 6, y + 6, w - 12, h - 12, "paper" if paper else "lacq")
        for cx, cy in ((x, y), (x + w - 12, y), (x, y + h - 12), (x + w - 12, y + h - 12)):
            self.r(cx, cy, 12, 12, "gold2")
            self.r(cx, cy, 10, 10, "gold")
            self.r(cx + 4, cy + 4, 4, 4, "red2")
        if title:
            tw = tw or len(title) * 8 + 40
            self.slab(x + 20, y - 8, tw, 20, 8, rail, lip="red3" if rail == "red" else None, low="red2" if rail == "red" else None)
            self.t(x + 20 + tw / 2 + 4, y - 3, title, 8, "cream" if rail == "red" else "ink", "c")

    def seal(self, x, y, k, ic=None, size=28):
        """a stamped red seal"""
        self.r(x, y, size, size, "red2")
        self.r(x, y, size - 2, size - 2, "red")
        self.r(x + 2, y + 2, size - 6, 2, "red3")
        for d in ((0, 0), (size - 4, 0), (0, size - 4), (size - 4, size - 4)):
            self.r(x + d[0], y + d[1], 4, 4, k)
        if ic:
            self.icon(ic, x + (size - 22) / 2, y + (size - 22) / 2, 2, "cream", False)

    def button(self, x, y, w, h, label, state="idle", ic=None, size=8, s=10):
        P = dict(idle=("lacq2", "gold2", "ink", "cream"), hover=("gold", "cream", "gold2", "ink"), pressed=("gold2", "ink", "ink", "ink"),
                 off=("4A4250", "5C5464", "ink", "8B8594"), on=("red", "red3", "red2", "cream"), pick=("cream", "white", "tan", "ink"))[state]
        dy = 2 if state == "pressed" else 0
        if state == "hover":
            self.slab(x - 4, y - 4, w + 8, h + 8, s + 2, "fire", edge=None)
        self.slab(x, y + dy, w, h, s, P[0], lip=P[1], low=None if state == "pressed" else P[2])
        tx = x + w / 2 + s / 2
        if ic:
            tw = len(label) * size
            self.icon(ic, tx - tw / 2 - 16, y + dy + h / 2 - 12, 2, P[3], False)
            tx += 14
        self.t(tx, y + dy + (h - size) / 2 - 1, label, size, P[3], "c")

    def key(self, x, y, label, w=18):
        self.r(x - 2, y - 2, w + 4, 24, "ink")
        self.r(x, y, w, 20, "tan")
        self.r(x, y, w, 16, "cream")
        self.t(x + w / 2 + .5, y + 4, label, 8, "ink", "c")

    def bar(self, x, y, w, h, v, fill, s=0, back="ink", light=None, lag=0):
        self.slab(x, y, w, h, s or 2, back, edge="ink")
        if lag:
            self.slab(x, y, max(4, round(w * lag / 2) * 2), h, s or 2, "red", edge=None)
        if v > 0:
            self.slab(x, y, max(4, round(w * v / 2) * 2), h, s or 2, fill, edge=None, lip=light)

    def pip(self, x, y, lit, k=2):
        self.r(x, y, 16, 2, "ink")
        self.r(x + 2, y - 4, 12, 4, "gold2" if lit else "wood2")
        self.r(x, y, 16, 16, "ink")
        self.r(x + 2, y + 2, 12, 12, "fire" if lit else "wood")
        if lit:
            self.r(x + 4, y + 4, 8, 8, "gold")
            self.r(x + 6, y + 4, 4, 6, "cream")
        self.r(x + 2, y + 14, 12, 4, "gold2" if lit else "wood2")

    def coin(self, x, y, n, color="gold"):
        self.icon("coin", x, y - 2, 1, "gold")
        self.t(x + 16, y, n, 8, color)

    def face(self, who, x, y, w, on=False):
        a = ACC[who]
        o = 4 if on else 2
        self.r(x - o, y - o, w + 2 * o, w + 2 * o, "gold" if on else "ink")
        self.r(x, y, w, w, mix(a, "140D1C", .62))
        self.r(x, y + w * .55, w, w * .45, mix(a, "140D1C", .38))
        self.i("face:" + who, x, y, w)
        self.r(x, y + w - 4, w, 4, a)

    def stage(self, name="LanternShrine", dark=.0):
        self.i("stage:" + name, 0, 0, 960)
        if dark:
            self.r(0, 0, self.w, self.h, "0C1020", dark)

    def plinth(self, cx, y, w=220):
        self.slab(cx - w / 2, y, w, 12, 2, "wood3", lip="gold")
        self.slab(cx - w / 2 + 12, y + 12, w - 24, 10, 2, "wood2")
        self.slab(cx - w / 2 + 24, y + 22, w - 48, 8, 2, "wood")

    def glow(self, cx, cy, r, color="FFA83E"):
        for k, a in ((1, .10), (.72, .12), (.44, .16)):
            q = r * k
            self.poly([(cx - q, cy - q * .4), (cx - q * .7, cy - q * .8), (cx - q * .3, cy - q), (cx + q * .3, cy - q), (cx + q * .7, cy - q * .8), (cx + q, cy - q * .4),
                       (cx + q, cy + q * .4), (cx + q * .7, cy + q * .8), (cx + q * .3, cy + q), (cx - q * .3, cy + q), (cx - q * .7, cy + q * .8), (cx - q, cy + q * .4)], color, a)

    def header(self, title, ic=None, back="BACK"):
        self.r(0, 0, 960, 44, "ink")
        self.r(0, 0, 960, 40, "wood")
        self.r(0, 36, 960, 4, "gold2")
        self.r(0, 36, 960, 2, "gold")
        self.slab(24, 6, len(title) * 24 + (96 if ic else 56), 48, 16, "red", lip="red3", low="red2")
        if ic:
            self.icon(ic, 52, 18, 2, "gold")
        self.t(90 if ic else 52, 18, title, 24, "cream", ink=True)
        self.t(872, 14, "2,450", 8, "gold", "r")
        self.icon("coin", 878, 12, 1, "gold")
        self.key(900, 9, "ESC", 38)

    def foot(self, *pairs):
        x = 24
        for k, label in pairs:
            w = max(18, len(k) * 8 + 12)
            self.key(x, 512, k, w)
            self.t(x + w + 8, 517, label, 8, "cream", ink=True)
            x += w + 24 + len(label) * 8


def mix(a, b, k):
    a, b = rgb(a), rgb(b)
    return "%02X%02X%02X" % tuple(round(p + (q - p) * k) for p, q in zip(a, b))


S = []


def screen(*a, **k):
    def go(fn):
        s = Screen(*a, **k)
        fn(s)
        S.append(s)
    return go


@screen("01_home", "HOME")
def _(s):
    s.g("Stage")
    s.stage(dark=.28)
    s.r(0, 404, 960, 136, "0C1020", .35)
    s.g("Fighter")
    s.glow(560, 300, 190)
    s.plinth(560, 452, 260)
    s.i("hero:KAGE:0", 424, 202, 256)
    s.t(560, 490, "KAGE", 16, "cream", "c", ink=True)
    s.t(560, 510, "MASTERY 7", 8, "gold", "c", ink=True)
    s.g("Logo")
    s.i("logo", 24, 10, 288)
    s.g("Play")
    s.slab(20, 124, 372, 100, 24, "fire", edge=None)
    s.slab(24, 128, 364, 92, 24, "red", lip="red3", low="red2")
    s.icon("swords", 56, 146, 5, "gold")
    s.t(130, 146, "PLAY", 48, "cream", ink=True)
    s.t(132, 200, "LAST: CASUAL 1V1", 8, "gold")
    s.g("Modes")
    for k, (ic, a, c) in enumerate((("swords", "CASUAL", "5CE8F6"), ("crown", "RANKED", "F6C448"), ("joystick", "ARCADE", "E85A52"), ("chip", "VS CPU", "B98CF0"), ("target", "TRAINING", "6FCB5C"))):
        y = 236 + k * 42
        s.slab(24, y, 236 - k * 8, 34, 10, "lacq2", lip=c, low="ink")
        s.slab(24, y, 40, 34, 10, c, edge=None)
        s.icon(ic, 36, y + 6, 2, "ink", False)
        s.t(84, y + 9, a, 16, "cream")
    s.g("Navigation")
    for k, (ic, a) in enumerate((("people", "FIGHTERS"), ("bag", "SHOP"), ("lantern", "SEASON"), ("flag", "BOARDS"), ("gear", "SETTINGS"))):
        x = 24 + k * 80
        s.r(x - 2, 462, 76, 60, "ink")
        s.r(x, 464, 72, 56, "wood2")
        s.r(x, 464, 72, 4, "wood3")
        s.icon(ic, x + 25, 474, 2, "gold")
        s.t(x + 36, 505, a, 8, "cream", "c")
    s.g("Profile")
    s.slab(660, 14, 276, 52, 12, "lacq", lip="gold2", low="ink")
    s.face("KAGE", 682, 18, 44)
    s.t(738, 24, "YOURNAME", 8)
    s.t(738, 42, "LEVEL 14", 8, "dim")
    s.i("rank:4", 836, 16, 48)
    s.t(888, 24, "GOLD", 8, "gold")
    s.t(888, 42, "II", 8, "gold")
    s.coin(560, 28, "2,450")
    s.g("Party")
    s.board(696, 90, 240, 86, "PARTY")
    for k in range(4):
        x = 712 + k * 54
        if k == 0:
            s.face("KAGE", x, 112, 44)
        else:
            s.r(x - 2, 110, 48, 48, "gold2")
            s.r(x, 112, 44, 44, "wood")
            s.icon("plus", x + 11, 123, 2, "tan", False)
    s.g("Season")
    s.board(696, 200, 240, 96, "THE FIRST LANTERN", rail="gold")
    s.i("skin:SkinKage:0", 708, 218, 64)
    s.t(784, 224, "TIER 22 / 50", 8, "cream")
    s.bar(784, 240, 136, 10, .64, "fire", light="gold")
    s.t(784, 258, "640 / 1000 XP", 8, "dim")
    s.t(784, 274, "2 TO CLAIM", 8, "gold")
    s.g("Daily missions")
    s.board(696, 320, 240, 200, "TODAY")
    for k, (a, n, v, w) in enumerate((("WIN 2 MATCHES", "1 / 2", .5, 60), ("LAND 40 HITS", "40 / 40", 1, 40), ("BLOCK 10 TIMES", "3 / 10", .3, 40))):
        y = 340 + k * 56
        done = v == 1
        s.r(708, y, 216, 50, "lacq2")
        s.r(708, y, 4, 50, "green" if done else "gold2")
        s.t(722, y + 8, a, 8, "cream")
        s.bar(722, y + 24, 136, 8, v, "green" if done else "gold")
        s.t(722, y + 37, n, 8, "dim")
        s.coin(872, y + 8, w)
        if done:
            s.button(858, y + 24, 56, 20, "CLAIM", "on", s=4)


@screen("02_modes", "MODE SELECT")
def _(s):
    s.stage("SunwingKeep", .55)
    s.header("PLAY", "swords")
    data = [("CASUAL", "swords", "5CE8F6", "RIME", 27, "FIND PLAYERS"), ("RANKED", "crown", "F6C448", "TESSHIN", 27, "CLIMB THE LADDER"),
            ("ARCADE", "joystick", "E85A52", "BRAKKA", 27, "17 STORIES"), ("VS CPU", "chip", "B98CF0", "NYX", 0, "4 LEVELS")]
    for k, (a, ic, c, who, cell, sub) in enumerate(data):
        s.g("Poster " + a)
        x, on = 36 + k * 222, k == 1
        y, h = (70, 296) if on else (82, 276)
        if on:
            s.slab(x - 6, y - 6, 212, h + 12, 28, "fire", edge=None)
        s.slab(x, y, 200, h, 26, mix(c, "140D1C", .74), lip=c)
        for q in range(6):
            s.slab(x + 14 + q * 2, y + 40 + q * 26, 186, 12, 2, mix(c, "140D1C", .66 - q * .03), edge=None)
        s.i(f"hero:{who}:{cell}", x - 24, y - 6, 256)
        s.slab(x - 6, y + h - 74, 208, 62, 8, "cream" if on else "lacq", lip="white" if on else c, low="tan" if on else "ink")
        s.icon(ic, x + 8, y + h - 62, 2, "red" if on else c, False)
        s.t(x + 40, y + h - 60, a, 16, "ink" if on else "cream")
        s.t(x + 12, y + h - 32, sub, 8, "brown" if on else "dim")
        if on:
            s.seal(x + 160, y + 4, mix(c, "140D1C", .7), None, 36)
            s.i("rank:4", x + 166, y + 10, 24)
    s.g("Small modes")
    for k, (ic, a, c) in enumerate((("target", "TRAINING", "6FCB5C"), ("lock", "PRIVATE", "F684B2"), ("book", "TUTORIAL", "FFA83E"))):
        s.button(24 + k * 176, 384, 160, 36, a, "idle", ic)
    s.g("Details")
    s.board(24, 440, 912, 60, "RANKED 1V1", rail="gold")
    s.i("rank:4", 40, 450, 40)
    s.t(92, 456, "GOLD II", 16, "gold")
    s.t(92, 480, "46 / 100 RP TO GOLD I", 8, "dim")
    s.t(330, 458, "A win gives about 20 RP, a loss takes about 15. Best of three rounds.", 12, "cream", w=330, sans=True)
    s.button(690, 454, 56, 32, "1V1", "on")
    s.button(758, 454, 56, 32, "2V2")
    s.button(832, 450, 88, 40, "FIND", "hover")
    s.foot(("<", "MOVE"), (">", ""), ("ENTER", "PLAY"))


STATS = (("POWER", 1), ("SPEED", .2), ("DEFENCE", .8), ("TECHNIQUE", .4))  # (GRIMHOLD's own, of 5: DuelConfig)


@screen("03_select", "CHARACTER SELECT")
def _(s):
    s.stage("GreatForge", .5)
    s.header("CHOOSE YOUR FIGHTER")
    s.g("Tiles")
    s.board(20, 66, 420, 336)
    for k, n in enumerate(ROSTER + ["?"]):
        x, y = 34 + k % 6 * 66, 80 + k // 6 * 106
        if n == "?":
            s.r(x - 2, y - 2, 64, 98, "ink")
            s.r(x, y, 60, 94, "wood")
            s.t(x + 31, y + 26, "?", 24, "gold", "c")
            s.t(x + 31, y + 80, "RANDOM", 8, "gold", "c")
            continue
        on = n == "GRIMHOLD"
        if on:
            s.r(x - 8, y - 8, 76, 110, "fire", .45)
            s.r(x - 6, y - 6, 72, 106, "gold")
        else:
            s.r(x - 2, y - 2, 64, 98, "ink")
        a = ACC[n]
        s.r(x, y, 60, 94, mix(a, "140D1C", .3 if on else .6))
        s.r(x, y + 36, 60, 34, mix(a, "140D1C", .1 if on else .42))
        s.i("face:" + n, x - 2, y + 6, 64)
        s.r(x, y + 70, 60, 24, "cream" if on else "ink")
        s.t(x + 30.5, y + 78, n if len(n) < 8 else n[:7] + ".", 8, "ink" if on else a, "c") if len(n) < 8 else s.t(x + 30, y + 78, n, 7, "ink" if on else a, "c")
    s.g("Fighter")
    s.glow(560, 270, 170, ACC["GRIMHOLD"])
    s.plinth(560, 412, 210)
    s.i("hero:GRIMHOLD:0", 432, 162, 256)
    s.slab(468, 72, 176, 26, 10, "lacq", lip="gold2")
    s.t(560, 81, "PLAYER 1", 8, "red3", "c")
    s.g("Card")
    s.slab(684, 66, 244, 50, 14, ACC["GRIMHOLD"], lip="white", low=mix(ACC["GRIMHOLD"], "140D1C", .4))
    s.t(712, 74, "GRIMHOLD", 24, "cream", ink=True)
    s.t(710, 103, "THE ANVIL", 8, "ink")
    s.board(684, 128, 252, 104)
    for k, (a, v) in enumerate(STATS):
        s.t(700, 144 + k * 21, a, 8, "dim")
        s.bar(776, 143 + k * 21, 144, 10, v, ACC["GRIMHOLD"], light="white")
    for k, (key, a, sub, ic, c) in enumerate((("Q", "SHOCKWAVE", "A wave along the floor", "claw", "5CE8F6"), ("E", "ANVIL DROP", "Leaps in, hits both sides", "up", "5CE8F6"), ("R", "FORGE QUAKE", "Needs a full meter", "star", "F6C448"))):
        y = 244 + k * 54
        s.slab(684, y, 250, 48, 6, "lacq2" if k < 2 else "wood", lip=c, low="ink")
        s.key(696, y + 13, key)
        s.icon(ic, 726, y + 13, 2, c)
        s.t(758, y + 11, a, 8 if len(a) > 10 else 8, "cream")
        s.t(758, y + 26, sub, 12, "dim", sans=True)
    s.g("Skins")
    s.board(20, 420, 420, 76, "SKIN")
    for k in range(3):
        x = 38 + k * 66
        s.r(x - (4 if k == 0 else 2), 436 - (4 if k == 0 else 2), 56 + (8 if k == 0 else 4), 48 + (8 if k == 0 else 4), "gold" if k == 0 else "ink")
        s.r(x, 436, 56, 48, "wood")
        if k < 2:
            s.i(["hero:GRIMHOLD:0", "skin:SkinGrimhold:0"][k], x - 4, 428, 64)
        else:
            s.icon("lock", x + 17, 449, 2, "tan")
    s.t(244, 444, "DEFAULT", 8, "cream")
    s.t(244, 462, "Wearing now", 12, "dim", sans=True)
    s.g("Lock in")
    s.button(684, 424, 246, 60, "LOCK IN", "hover", "check", 24, 16)
    s.foot(("ARROWS", "MOVE"), ("C", "SKIN"), ("ENTER", "LOCK IN"))


def hud_side(s, right, who, name, hp, lag, meter, wins, cds, you):
    a, W = ACC[who], 960
    m = (lambda x, w: W - x - w) if right else (lambda x, w: x)
    al, team = ("r" if right else "l"), ("4C8CF0" if right else "E85A52")
    s.g(name)
    s.r(m(16, 76) - 4, 12, 84, 84, "ink")
    s.r(m(16, 76) - 2, 14, 80, 80, team)
    s.r(m(16, 76), 16, 76, 76, mix(a, "140D1C", .5))
    s.i("face:" + who + (":f" if right else ""), m(16, 76), 16, 76)
    lean = -14 if right else 14
    x = m(100, 316)
    s.slab(x, 18, 316, 26, lean, "wood", edge="ink")
    if right:
        s.slab(x + 316 * (1 - lag), 18, 316 * lag, 26, lean, "cream", edge=None)
        s.slab(x + round(316 * (1 - hp) / 2) * 2, 18, round(316 * hp / 2) * 2, 26, lean, "gold", edge=None, lip="cream", low="gold2")
    else:
        s.slab(x, 18, 316 * lag, 26, lean, "cream", edge=None)
        s.slab(x, 18, round(316 * hp / 2) * 2, 26, lean, "gold", edge=None, lip="cream", low="gold2")
    s.t(m(104, 0), 54, name, 16, "cream", al, ink=True)
    s.t(m(104, 0) , 76, you, 8, team, al, ink=True)
    for k in range(2):
        s.pip(m(396 - k * 22, 16), 54, k < wins)
    mx = m(100, 220)
    s.g(name + " meter")
    y = 494
    s.slab(m(20, 276), y, 276, 20, -lean * .7, "ink", edge="ink")
    v = round(276 * meter / 2) * 2
    if v:
        s.slab(m(20, 276) if not right else m(20, 276) + 276 - v, y, v, 20, -lean * .7, "red" if meter >= 1 else "blue", edge=None, lip="red3" if meter >= 1 else "cyan")
    for q in (1, 2):
        s.r(m(20, 276) + 92 * q, y, 2, 20, "ink")
    if meter >= 1:
        s.t(m(164, 0) , y + 6, "READY", 8, "gold", "c", ink=True)
    s.g(name + " abilities")
    for k, (key, ic, cd) in enumerate(cds):
        x = m(20 + k * 48, 40)
        s.r(x - 2, 446, 44, 40, "ink")
        s.r(x, 448, 40, 36, "lacq2" if cd else a)
        s.icon(ic, x + 9, 455, 2, "cream" if not cd else "grey")
        if cd:
            s.r(x, 448, 40, 36 * cd, "ink", .6)
            s.t(x + 20, 460, "2", 16, "cream", "c", ink=True)
        if not right:
            s.key(x + 24, 474, key, 16)


@screen("04_hud", "FIGHT HUD (1V1)")
def _(s):
    s.stage()
    s.g("Fighters")
    s.i("hero:KAGE:27", 300, 232, 256)
    s.i("hero:RIME:39:f", 440, 232, 256)
    s.t(560, 216, "14", 24, "gold", "c", ink=True)
    hud_side(s, False, "KAGE", "KAGE", .82, .82, 1, 1, (("Q", "bolt", 0), ("E", "up", .5)), "YOU")
    hud_side(s, True, "RIME", "RIME", .46, .6, .4, 0, (("Q", "claw", 0), ("E", "shield", 0)), "CPU  HARD")
    s.g("Timer")
    s.poly([(444, 6), (516, 6), (516, 58), (504, 70), (456, 70), (444, 58)], "ink")
    s.poly([(448, 10), (512, 10), (512, 56), (502, 66), (458, 66), (448, 56)], "wood2")
    s.r(448, 10, 64, 4, "gold")
    s.t(481, 22, "47", 24, "cream", "c", ink=True)
    s.t(481, 52, "R2", 8, "gold", "c")
    s.g("Combo")
    s.slab(24, 170, 150, 52, 14, "red", lip="red3", low="red2")
    s.t(48, 180, "10", 32, "gold", ink=True)
    s.t(118, 196, "HITS", 8)
    s.t(40, 232, "GREAT!", 16, "cyan", ink=True)


@screen("05_hud2v2", "FIGHT HUD (2V2)")
def _(s):
    s.stage("NeonRooftops")
    s.g("Fighters")
    for who, cell, x, f in (("GRIMHOLD", 0, 130, ""), ("SUMI", 27, 320, ""), ("VOLT", 38, 440, ":f"), ("VESPER", 0, 610, ":f")):
        s.i(f"hero:{who}:{cell}{f}", x - 16, 232, 256)
    for k, (who, hp, mt, right, row, tag) in enumerate((("GRIMHOLD", .7, .5, 0, 0, "YOU"), ("SUMI", .35, 1, 0, 1, "TEAM"), ("VOLT", .9, .2, 1, 0, "FOE"), ("VESPER", .55, .7, 1, 1, "CPU"))):
        s.g(who)
        y = 12 + row * 56
        W, w = 44, 300 - row * 40
        m = (lambda x, w: 960 - x - w) if right else (lambda x, w: x)
        tc = "4C8CF0" if right else "E85A52"
        s.r(m(14, W) - 4, y - 2, W + 8, W + 8, "ink")
        s.r(m(14, W) - 2, y, W + 4, W + 4, tc)
        s.i("face:" + who + (":f" if right else ""), m(14, W), y + 2, W)
        lean = -10 if right else 10
        s.slab(m(68, w), y + 2, w, 18, lean, "wood")
        v = round(w * hp / 2) * 2
        s.slab(m(68, w) + (w - v if right else 0), y + 2, v, 18, lean, "gold", edge=None, lip="cream", low="gold2")
        s.bar(m(68, 120), y + 30, 120, 8, 1, "wood")
        q = round(120 * mt / 2) * 2
        s.r(m(68, 120) + (120 - q if right else 0), y + 30, q, 8, "red" if mt == 1 else "blue")
        s.t(m(198, 0), y + 30, who, 8, "cream", "r" if right else "l", ink=True)
        s.t(m(198 + 8 * len(who) + 10, 0), y + 30, tag, 8, tc, "r" if right else "l", ink=True)
    s.g("Timer")
    s.poly([(436, 6), (524, 6), (524, 74), (512, 86), (448, 86), (436, 74)], "ink")
    s.poly([(440, 10), (520, 10), (520, 72), (510, 82), (450, 82), (440, 72)], "wood2")
    s.r(440, 10, 80, 4, "gold")
    s.t(481, 24, "61", 32, "cream", "c", ink=True)
    for k, lit in enumerate((1, 0, 1, 0)):
        s.pip(388 - k * 22 if k < 2 else 556 + (k - 2) * 22, 78, lit)
    s.t(481, 64, "R3", 8, "gold", "c")


@screen("06_results", "RESULTS")
def _(s):
    s.stage(dark=.5)
    s.g("Winner")
    for q in range(5):
        s.slab(60 + q * 60, 40, 24, 440, 80, "gold", edge=None)
        s.ops[-1][3] = .10
    s.plinth(240, 452, 300)
    s.i("hero:KAGE:35", 44, 80, 384)
    s.i("hero:RIME:48:f", 326, 344, 128)
    s.g("Title")
    s.slab(20, 20, 420, 64, 22, "red", lip="red3", low="red2")
    s.t(56, 32, "VICTORY", 40, "gold", ink=True)
    s.t(60, 94, "2 : 1   MOONLIT SHRINE", 8, "cream", ink=True)
    s.g("Quote")
    s.slab(36, 484, 420, 36, 8, "cream", lip="white", low="tan")
    s.t(60, 494, "The shadow you chased was the kind one.", 13, "ink", sans=True)
    s.g("Rank")
    s.board(500, 28, 436, 128, "RANKED 1V1", rail="gold")
    s.i("rank:4", 516, 44, 96)
    s.t(626, 50, "GOLD II", 24, "gold", ink=True)
    s.t(626, 86, "46", 16, "dim")
    s.t(664, 86, ">", 16, "dim")
    s.t(690, 86, "68 RP", 16)
    s.t(800, 86, "+22", 16, "green")
    s.bar(626, 116, 290, 14, .68, "gold", light="cream", lag=0)
    s.bar(626, 116, 290 * .46, 14, 1, "gold2")
    s.t(626, 138, "32 RP TO GOLD I", 8, "dim")
    s.g("Rewards")
    s.board(500, 180, 210, 206, "REWARDS")
    for k, (ic, a, n, c) in enumerate((("coin", "COINS", "+85", "gold"), ("star", "LEVEL XP", "+120", "cyan"), ("lantern", "SEASON XP", "+150", "fire"), ("crown", "MASTERY", "+40", "F684B2"))):
        y = 204 + k * 44
        s.seal(514, y, "lacq", None, 32)
        s.icon(ic, 519, y + 5, 2, c, False)
        s.t(556, y + 4, a, 8, "dim")
        s.t(556, y + 17, n, 16, c)
    s.g("Match")
    s.board(726, 180, 210, 206, "THIS MATCH")
    s.t(842, 200, "YOU", 8, "red3", "c")
    s.t(904, 200, "RIME", 8, "blue", "c")
    for k, (a, p, q) in enumerate((("DAMAGE", 284, 221), ("COMBO", 11, 6), ("BLOCKS", 9, 14), ("GRABS", 3, 1), ("ULTS", 2, 1))):
        y = 222 + k * 30
        s.r(738, y - 6, 186, 26, "lacq2")
        s.t(746, y + 3, a, 8, "dim")
        s.t(842, y + 3, p, 8, "gold" if p > q else "cream", "c")
        s.t(904, y + 3, q, 8, "gold" if q > p else "cream", "c")
    s.g("Buttons")
    s.button(500, 406, 210, 52, "REMATCH", "hover", "swords", 16, 14)
    s.button(728, 406, 204, 52, "CHANGE FIGHTER", "idle", None, 8, 14)
    s.button(500, 472, 210, 36, "HOME", "idle", None, 8, 10)
    s.button(728, 472, 204, 36, "REPORT", "idle", "flag", 8, 10)


@screen("07_ladder", "RANK LADDER")
def _(s):
    s.stage("LanternShrine", .6)
    s.header("RANKED", "crown")
    s.button(660, 60, 124, 30, "1V1", "on")
    s.button(800, 60, 124, 30, "2V2")
    s.g("You")
    s.board(24, 76, 250, 372, "SEASON 1", rail="gold")
    s.glow(149, 172, 90, "F6C448")
    s.i("rank:4", 77, 100, 144)
    s.t(149, 254, "GOLD II", 24, "gold", "c", ink=True)
    s.bar(48, 290, 202, 14, .46, "gold", light="cream")
    s.t(149, 312, "46 / 100 RP", 8, "cream", "c")
    s.r(48, 334, 202, 2, "wood3")
    for k, (a, b) in enumerate((("WINS", "31"), ("LOSSES", "22"), ("BEST", "GOLD I"), ("SHIELD", "2 GAMES"))):
        s.t(48, 348 + k * 22, a, 8, "dim")
        s.t(250, 348 + k * 22, b, 8, "cream", "r")
    s.g("Ladder")
    for k in range(9):
        q = 8 - k
        y = 74 + k * 42
        on = q == 4
        x, w = 300 + k * 5, 330 - k * 10 + 0
        x, w = 300, 330
        if on:
            s.slab(x - 6, y - 4, w + 10, 42, 10, "fire", edge=None)
        s.slab(x, y, w, 34, 8, "cream" if on else "lacq2", lip=RANKC[q], low="tan" if on else "ink")
        s.slab(x, y, 48, 34, 8, mix(RANKC[q], "140D1C", .55), edge=None)
        s.i(f"rank:{q}", x + 10, y + 1, 32)
        s.t(x + 62, y + 12, RANKS[q], 8, "ink" if on else RANKC[q])
        s.t(x + w - 10, y + 12, "YOU" if on else ("REACHED" if q < 4 else ("TOP 10" if q == 8 else f"{q * 300} RP")), 8, "red" if on else "grey", "r")
    s.g("Rewards")
    s.board(656, 112, 280, 336, "GOLD REWARDS")
    s.t(672, 132, "THE FIRST TIME", 8, "gold")
    s.t(672, 264, "WHEN THE SEASON ENDS", 8, "gold")
    for k, (ic, a, b, st) in enumerate((("coin", "700 COINS", "Paid once", "check"), ("shield", "GOLD FRAME", "Round your portrait", "check"), ("flag", "GOLD PLATE", "Your name banner", None), ("star", "CONTENDER", "A title", None), ("swords", "GOLD K.O.", "A finishing effect", None))):
        y = (150 + k * 50) if k < 2 else (282 + (k - 2) * 50)
        s.r(670, y, 252, 44, "lacq2")
        s.seal(674, y + 6, "lacq2", ic, 32)
        s.t(716, y + 9, a, 8)
        s.t(716, y + 24, b, 12, "dim", sans=True)
        if st:
            s.icon("check", 894, y + 12, 2, "green")
    s.g("Buttons")
    s.button(24, 466, 250, 36, "LEADERBOARDS", "idle", "flag")
    s.button(656, 460, 276, 46, "FIND A MATCH", "hover", "swords", 16, 14)
    s.t(300, 470, "A win gives about 20 RP, a loss takes about 15.", 12, "cream", sans=True)
    s.t(300, 488, "Leaving a ranked match costs 10 more.", 12, "dim", sans=True)


@screen("08_leaderboard", "LEADERBOARD")
def _(s):
    s.stage("BloodmoonThrone", .6)
    s.header("LEADERBOARDS", "flag")
    s.g("Tabs")
    for k, a in enumerate(("RANKED 1V1", "RANKED 2V2", "CASUAL WINS", "STREAK")):
        s.button(24, 76 + k * 46, 170, 36, a, "on" if k == 0 else "idle")
    s.board(24, 280, 178, 90, None, "paper")
    s.t(40, 296, "THIS WEEK", 8, "red")
    s.t(40, 314, "Casual wins start again every Monday.", 12, "brown", w=146, sans=True)
    s.g("Podium")
    for (x, h, who, n, p, c) in ((236, 64, "RIME", "PLAYER TWO", 2, "CED6E6"), (346, 92, "TESSHIN", "PLAYER ONE", 1, "F6C448"), (456, 44, "ODO", "PLAYER THREE", 3, "CE844C")):
        y = 470 - h
        s.i(f"hero:{who}:35" if p == 1 else f"hero:{who}:0", x - 14, y - 120, 128)
        s.r(x - 2, y - 2, 104, h + 32, "ink")
        s.r(x, y, 100, h + 28, mix(c, "3B211C", .45))
        s.r(x, y, 100, 6, c)
        s.t(x + 51, y + 14, p, 24 if h > 50 else 16, "cream", "c", ink=True)
        s.t(x + 50, 484, n, 7, "cream", "c")
    s.t(396, 84, "TOP OF THE LADDER", 16, "gold", "c", ink=True)
    s.g("Rows")
    s.board(588, 76, 348, 424)
    s.t(604, 90, "#", 8, "dim")
    s.t(700, 90, "PLAYER", 8, "dim")
    s.t(920, 90, "RP", 8, "dim", "r")
    for k in range(9):
        y = 106 + k * 38
        you = k == 8
        if you:
            s.r(594, y + 6, 336, 2, "gold2")
            y += 14
        s.r(596, y, 332, 34, "cream" if you else ("lacq2" if k % 2 == 0 else "lacq"))
        s.t(604, y + 13, 214 if you else k + 1, 8, "red" if you else (["gold", "CED6E6", "CE844C"][k] if k < 3 else "cream"))
        who = "KAGE" if you else ["TESSHIN", "RIME", "ODO", "AUREL", "NYX", "KODI", "PIP", "VESPER"][k]
        s.r(646, y + 3, 28, 28, ACC[who])
        s.i("face:" + who, 644, y + 1, 32)
        s.t(684, y + 13, "YOU" if you else f"PLAYER {['ONE', 'TWO', 'THREE', 'FOUR', 'FIVE', 'SIX', 'SEVEN', 'EIGHT'][k]}", 8, "ink" if you else "cream")
        s.i(f"rank:{4 if you else (8 if k < 3 else 7)}", 826, y + 5, 24)
        s.t(920, y + 13, "1,246" if you else f"{3120 - k * 87:,}", 8, "ink" if you else "gold", "r")


@screen("09_battlepass", "BATTLE PASS")
def _(s):
    s.stage("LanternShrine", .5)
    s.header("THE FIRST LANTERN", "lantern")
    s.g("Preview")
    s.board(24, 70, 288, 284)
    s.r(30, 76, 276, 272, "wood")
    s.glow(168, 206, 124)
    s.plinth(168, 304, 200)
    s.i("skin:SkinKage:0", 72, 124, 192)
    s.slab(36, 82, 156, 22, 6, "gold", lip="cream", low="gold2")
    s.t(118, 89, "TIER 25 PREMIUM", 8, "ink", "c")
    s.t(168, 334, "KAGE: ASH CLOAK", 8, "cream", "c", ink=True)
    s.g("Progress")
    s.board(336, 70, 600, 84)
    s.seal(350, 84, "lacq", None, 56)
    s.t(378, 100, "22", 24, "cream", "c")
    s.t(420, 86, "TIER 22 / 50", 16, "gold")
    s.bar(420, 112, 270, 14, .64, "fire", light="gold")
    s.t(420, 134, "640 / 1000 XP", 8, "dim")
    s.t(700, 86, "36 DAYS LEFT", 8, "cream")
    s.t(700, 134, "Ends 1 March", 12, "dim", sans=True)
    s.button(816, 86, 106, 48, "CLAIM ALL", "hover", None, 8, 12)
    s.g("Missions")
    s.board(336, 178, 600, 176, "MISSIONS")
    s.t(352, 200, "TODAY", 8, "gold")
    s.t(644, 200, "THIS WEEK", 8, "gold")
    left = (("WIN 2 MATCHES", .5, "+200"), ("LAND 40 HITS", 1, "+200"), ("PLAY ANY RANKED", 0, "+250"))
    right = (("USE 10 ULTIMATES", .7, "+800"), ("WIN 10 MATCHES", .3, "+1000"), ("CLEAR ARCADE", 0, "+800"), ("PLAY 4 FIGHTERS", .5, "+600"), ("BLOCK 60 HITS", .9, "+600"))
    for k, (a, v, xp) in enumerate(left):
        y = 218 + k * 42
        s.r(350, y, 278, 36, "lacq2")
        s.t(360, y + 7, a, 8, "cream" if v < 1 else "green")
        s.bar(360, y + 22, 180, 6, v, "green" if v == 1 else "gold")
        s.t(618, y + 14, xp, 8, "fire", "r")
    for k, (a, v, xp) in enumerate(right):
        y = 218 + k * 25
        s.r(642, y, 280, 22, "lacq2")
        s.t(650, y + 7, a, 8)
        s.bar(790, y + 8, 76, 6, v, "gold")
        s.t(916, y + 7, xp, 8, "fire", "r")
    s.g("Track")
    s.r(0, 372, 960, 132, "ink")
    s.r(0, 374, 960, 128, "lacq")
    s.r(0, 374, 960, 2, "gold2")
    s.r(0, 500, 960, 2, "gold2")
    s.t(20, 396, "FREE", 8, "cream")
    s.t(20, 466, "PREMIUM", 8, "gold")
    s.icon("lock", 36, 478, 1, "gold")
    s.r(88, 428, 872, 12, "wood")
    s.r(88, 430, 300, 8, "fire")
    items = [("coin", "50"), None, ("flag", "PLATE"), None, ("coin", "75"), None, ("star", "TITLE"), None, ("gift", "EMOTE"), None]
    prem = [("bolt", "TRAIL"), ("coin", "100"), ("swords", "K.O."), ("coin", "100"), ("shield", "FRAME"), ("coin", "150"), ("skin", "SKIN"), ("coin", "150"), ("star", "POSE"), ("coin", "200")]
    for k in range(10):
        x = 96 + k * 86
        tier = 19 + k
        got, big = tier <= 22, prem[k][0] == "skin"
        s.r(x + 24, 426, 26, 16, "red" if got else "wood2")
        s.t(x + 37.5, 430, tier, 8, "cream", "c")
        for row, it in ((0, items[k]), (1, prem[k])):
            if not it:
                continue
            y = 380 if row == 0 else 446
            h = 42 if row == 0 else 50
            s.r(x - 2, y - 2, 78, h + 4, "gold" if (big and row) else "ink")
            s.r(x, y, 74, h, "wood3" if row and got else ("wood2" if row else ("paper" if got else "tan")))
            ink = "ink" if not row else "cream"
            if it[0] == "skin":
                s.i("skin:SkinKage:0", x + 5, y - 10, 64)
            else:
                s.icon(it[0], x + 6, y + h / 2 - 11, 2, "gold2" if not row else "gold", False)
                s.t(x + 34, y + h / 2 - 4, it[1], 8, ink)
            if row and not big:
                s.icon("lock", x + 60, y + 3, 1, "cream", False)
            elif not row and tier < 22:
                s.icon("check", x + 60, y + 3, 1, "red", False)
    s.g("Buttons")
    s.button(684, 508, 252, 28, "GET PREMIUM", "on", "lantern")
    s.foot(("< >", "TIERS"), ("ENTER", "PREVIEW"))


@screen("10_shop", "SHOP")
def _(s):
    s.stage("GreatForge", .5)
    s.header("SHOP", "bag")
    s.g("Tabs")
    for k, (ic, a) in enumerate((("star", "FEATURED"), ("people", "SKINS"), ("bolt", "TRAILS"), ("swords", "K.O."), ("shield", "FRAMES"), ("coin", "COINS"), ("crown", "VIP"), ("lock", "SERVERS"))):
        s.button(20, 70 + k * 46, 140, 36, a, "on" if k == 0 else "idle", ic)
    s.g("Items")
    items = [("skin:SkinKodi:0", "GLACIER HIDE", "KODI SKIN", "1,000", "F6C448", "EPIC"), ("skin:SkinRime:0", "RED WINTER", "RIME SKIN", "1,000", "F6C448", "EPIC"), ("skin:SkinAurel:0", "NIGHTWING", "AUREL SKIN", "1,000", "F6C448", "EPIC"),
             ("bolt", "COMET", "TRAIL", "450", "5CE8F6", "RARE"), ("swords", "GOLDEN HOUR", "K.O. EFFECT", "700", "F6C448", "EPIC"), ("shield", "DRAGON", "FRAME", "600", "5CE8F6", "RARE")]
    for k, (a, n, sub, price, c, tier) in enumerate(items):
        x, y = 184 + k % 3 * 150, 72 + k // 3 * 214
        on = k == 0
        if on:
            s.r(x - 6, y - 6, 146, 206, "fire")
        s.r(x - 2, y - 2, 138, 198, "ink")
        s.r(x, y, 134, 194, "paper" if on else "wood3")
        s.r(x + 6, y + 6, 122, 120, mix(c, "140D1C", .72))
        s.r(x + 6, y + 90, 122, 36, mix(c, "140D1C", .55))
        if a.startswith("skin"):
            s.i(a, x + 3, y + 0, 128)
        else:
            s.icon(a, x + 34, y + 34, 6, c)
        s.slab(x - 4, y + 10, 52, 16, 4, c, lip="white")
        s.t(x + 23, y + 14, tier, 8, "ink", "c")
        s.t(x + 67.5, y + 136, n, 8, "ink" if on else "cream", "c")
        s.t(x + 67.5, y + 152, sub, 8, "brown" if on else "dim", "c")
        s.r(x + 6, y + 168, 122, 20, "ink")
        s.coin(x + 40, y + 174, price)
    s.t(400, 500, "Looks only. Nothing here changes a fight, and nothing is random.", 12, "cream", "c", sans=True)
    s.g("Preview")
    s.board(648, 72, 288, 430)
    s.r(654, 78, 276, 252, "wood")
    s.glow(792, 210, 120)
    s.plinth(792, 292, 210)
    s.i("skin:SkinKodi:0", 664, 52, 256)
    s.t(792, 344, "GLACIER HIDE", 16, "cream", "c", ink=True)
    s.t(792, 368, "KODI SKIN", 8, "gold", "c")
    s.t(668, 390, "A pelt bleached by the long winter. His abilities and hits stay the same.", 12, "dim", w=250, sans=True)
    s.button(664, 432, 248, 48, "BUY 1,000", "hover", "coin", 16, 14)
    s.foot(("ENTER", "BUY"), ("Q E", "TABS"))


@screen("11_mobile", "MOBILE HUD (19.5 : 9 PHONE)", 960, 444)
def _(s):
    s.stage()
    s.g("Fighters")
    s.i("hero:KODI:27", 262, 174, 256)
    s.i("hero:TINK:0:f", 452, 174, 256)
    for right, who, hp, mt, w in ((0, "KODI", .74, .8, 1), (1, "TINK", .5, 1, 1)):
        s.g(who)
        m = (lambda x, w: 960 - x - w) if right else (lambda x, w: x)
        tc, lean = ("4C8CF0", -12) if right else ("E85A52", 12)
        s.r(m(64, 60) - 4, 8, 68, 68, "ink")
        s.r(m(64, 60) - 2, 10, 64, 64, tc)
        s.i("face:" + who + (":f" if right else ""), m(64, 60), 12, 60)
        s.slab(m(134, 280), 12, 280, 24, lean, "wood")
        v = round(280 * hp / 2) * 2
        s.slab(m(134, 280) + (280 - v if right else 0), 12, v, 24, lean, "gold", edge=None, lip="cream", low="gold2")
        s.t(m(136, 0), 44, who, 16, "cream", "r" if right else "l", ink=True)
        q = round(130 * mt / 2) * 2
        s.r(m(230, 134), 44, 134, 14, "ink")
        s.r(m(232, 130) + (130 - q if right else 0), 46, q, 10, "red" if mt == 1 else "blue")
        for k in range(2):
            s.pip(m(396 - k * 22, 16), 48, k < w)
    s.g("Timer")
    s.poly([(440, 4), (520, 4), (520, 56), (508, 68), (452, 68), (440, 56)], "ink")
    s.poly([(444, 8), (516, 8), (516, 54), (506, 64), (454, 64), (444, 54)], "wood2")
    s.t(481, 18, "52", 32, "cream", "c", ink=True)
    s.g("Stick")
    def oct(cx, cy, r, c, a=1):
        q = r * .42
        s.poly([(cx - q, cy - r), (cx + q, cy - r), (cx + r, cy - q), (cx + r, cy + q), (cx + q, cy + r), (cx - q, cy + r), (cx - r, cy + q), (cx - r, cy - q)], c, a)
    oct(140, 336, 74, "ink", .5)
    oct(140, 336, 70, "lacq2", .55)
    oct(160, 330, 34, "ink")
    oct(160, 330, 30, "cream")
    oct(160, 330, 22, "tan")
    s.g("Buttons")
    for x, y, r, ic, a, c in ((840, 352, 44, "fist", "LIGHT", "E85A52"), (752, 378, 38, "swords", "HEAVY", "FFA83E"), (858, 258, 36, "up", "JUMP", "6FCB5C"), (778, 288, 36, "shield", "BLOCK", "4C8CF0"),
                              (676, 398, 30, "left", "DASH", "F6EBD2"), (700, 318, 30, "people", "GRAB", "F6EBD2"), (786, 206, 30, "claw", "Q", "B87A42"), (716, 238, 30, "bolt", "E", "B87A42")):
        oct(x, y, r + 3, "ink")
        oct(x, y, r, mix(c, "140D1C", .35), .92)
        oct(x, y, r - 6, c)
        k = 3 if r >= 36 else 2
        s.icon(ic, x - 5.5 * k, y - 5.5 * k - 5, k, "ink", False)
        s.t(x + .5, y + r - 17 - (4 if r > 40 else 0), a, 8, "ink", "c")
    s.g("Ultimate")
    oct(878, 156, 42, "gold")
    oct(878, 156, 37, "red")
    s.icon("star", 861, 132, 3, "gold")
    s.t(878.5, 172, "READY", 8, "cream", "c")
    s.g("Pause")
    s.r(466, 76, 28, 28, "ink")
    s.icon("pause", 469, 79, 2, "cream", False)


@screen("12_kit", "PIXEL UI KIT")
def _(s):
    s.r(0, 0, 960, 540, "dusk")
    s.header("UI KIT", "gear")
    s.t(24, 74, "BUTTONS", 8, "gold")
    for k, (st, a) in enumerate((("idle", "IDLE"), ("hover", "HOVER"), ("pressed", "PRESSED"), ("off", "DISABLED"), ("on", "SELECTED"))):
        s.g("Button / " + a.title())
        s.button(28, 94 + k * 50, 170, 36, a, st)
    s.g("Panels")
    s.t(236, 74, "PANELS", 8, "gold")
    s.board(236, 100, 200, 104, "LACQUER")
    s.t(336, 146, "Lists, stats, previews", 12, "dim", "c", sans=True)
    s.board(236, 230, 200, 104, "PAPER", "paper")
    s.t(336, 276, "Notes, quotes, hints", 12, "brown", "c", sans=True)
    s.g("Seals and keys")
    s.t(472, 74, "SEALS, KEYCAPS, ROUND LANTERNS", 8, "gold")
    for k, ic in enumerate(("swords", "crown", "lantern", "star")):
        s.seal(472 + k * 44, 94, "dusk", ic, 36)
    for k, a in enumerate(("Q", "E", "R", "ESC")):
        s.key(660 + k * 30, 102, a, 38 if a == "ESC" else 18)
    s.pip(812, 104, True)
    s.pip(836, 104, False)
    s.g("Bars")
    s.t(472, 150, "HEALTH, METER, PROGRESS", 8, "gold")
    s.slab(472, 170, 300, 26, 14, "wood")
    s.slab(472, 170, 220, 26, 14, "cream", edge=None)
    s.slab(472, 170, 180, 26, 14, "gold", edge=None, lip="cream", low="gold2")
    s.slab(472, 210, 300, 18, 10, "ink")
    s.slab(472, 210, 300, 18, 10, "red", edge=None, lip="red3")
    s.t(628, 215, "READY", 8, "gold", "c", ink=True)
    s.bar(472, 244, 300, 12, .6, "fire", light="gold")
    s.g("Icons")
    s.t(472, 276, "ICONS (11 X 11, DRAWN AT WHOLE STEPS)", 8, "gold")
    for k, ic in enumerate(ICONS):
        s.icon(ic, 472 + k % 12 * 38, 294 + k // 12 * 36, 2, "cream")
    s.g("Ranks")
    s.t(24, 356, "RANKS", 8, "gold")
    for k in range(9):
        s.i(f"rank:{k}", 24 + k * 50, 372, 48)
    s.g("Colours")
    s.t(24, 436, "COLOURS", 8, "gold")
    for k, c in enumerate(("ink", "lacq", "wood", "wood2", "wood3", "red2", "red", "red3", "gold2", "gold", "fire", "cream", "paper", "tan", "cyan", "green", "blue")):
        s.r(24 + k * 34, 454, 30, 30, "ink")
        s.r(26 + k * 34, 456, 26, 26, c)
    s.g("Type")
    s.t(24, 498, "PRESS START 2P  8 16 24 32 48", 8, "cream")
    s.t(300, 495, "Montserrat Bold for sentences", 14, "cream", sans=True)
    s.g("Rules")
    s.board(640, 384, 296, 136, "RULES", "paper")
    s.t(656, 404, "8 unit grid. 2 unit dark outline on everything. Slants lean the same way, mirrored on the right side of a fight. No rounded corners, no soft shadows. Movement: 0.25 s stepped wipes, nothing blocks a press for more than 0.3 s.", 12, "brown", w=262, sans=True)


# the png -------------------------------------------------------------------------------------------------
_f = {}


def font(sans, size):
    k = (sans, size)
    if k not in _f:
        _f[k] = ImageFont.truetype(SANS if sans else PX, round(size * Z * (.92 if sans else 1)))
    return _f[k]


def wrap(text, f, w):
    out, cur = [], ""
    for word in text.split():
        q = (cur + " " + word).strip()
        if f.getlength(q) > w and cur:
            out.append(cur)
            cur = word
        else:
            cur = q
    return out + [cur]


def png(s):
    im = Image.new("RGBA", (s.w * Z, s.h * Z), (0, 0, 0, 255))
    bad = []

    def shape(fn, color, a):
        d = Image.new("RGBA", im.size, (0, 0, 0, 0)) if a < 1 else im
        fn(ImageDraw.Draw(d), rgb(color) + (round(255 * a),))
        if a < 1:
            im.alpha_composite(d)
    for o in s.ops:
        if o[0] == "r":
            _, x, y, w, h, c, a = o
            shape(lambda d, q: d.rectangle((x * Z, y * Z, (x + w) * Z - 1, (y + h) * Z - 1), fill=q), c, a)
        elif o[0] == "p":
            pts = [(o[1][i] * Z, o[1][i + 1] * Z) for i in range(0, len(o[1]), 2)]
            pts = [(p[0] - (0), p[1]) for p in pts]
            shape(lambda d, q: d.polygon(pts, fill=q), o[2], o[3])
        elif o[0] == "v":
            d = ImageDraw.Draw(im)
            for x, y, w, h in o[1]:
                d.rectangle((x * Z, y * Z, (x + w) * Z - 1, (y + h) * Z - 1), fill=rgb(o[2]))
        elif o[0] == "i":
            _, n, x, y, w, h, a = o
            q = get(n).resize((round(w * Z), round(h * Z)), Image.NEAREST if not n.startswith("logo") else Image.BOX)
            im.alpha_composite(q, (max(0, round(x * Z)), max(0, round(y * Z))), (max(0, -round(x * Z)), max(0, -round(y * Z))))
        elif o[0] == "t":
            _, x, y, text, size, c, al, w, sans, ink = o
            f = font(sans, size)
            d = ImageDraw.Draw(im)
            for k, line in enumerate(wrap(text, f, w * Z) if w else [text]):
                tw = f.getlength(line)
                tx = x * Z - (tw / 2 if al == "c" else tw if al == "r" else 0)
                ty = y * Z + k * size * 1.35 * Z
                if tx < 0 or tx + tw > s.w * Z:
                    bad.append((s.name, text))
                if ink:
                    e = max(2, size // 8 * 2)
                    for dx, dy in ((-e, 0), (e, 0), (0, -e), (0, e), (e, e), (-e, e), (e, -e), (-e, -e)):
                        d.text((tx + dx, ty + dy), line, font=f, fill=rgb("ink"))
                d.text((round(tx), round(ty)), line, font=f, fill=rgb(c))
    return im.convert("RGB"), bad


def get(n):
    if n.startswith("face:") and n.endswith(":f"):
        return art(n[:-2]).transpose(Image.FLIP_LEFT_RIGHT)
    return art(n)


if __name__ == "__main__":
    out = os.path.join(ROOT, "docs", "ui")
    os.makedirs(out, exist_ok=True)
    for s in S:
        im, bad = png(s)
        im.quantize(255, dither=0).save(os.path.join(out, s.name + ".png"), optimize=True)
        for b in bad:
            print("OUTSIDE", b)
    if "--js" in sys.argv:
        d = sys.argv[sys.argv.index("--js") + 1]
        json.dump([dict(name=s.name, title=s.title, w=s.w, h=s.h, ops=s.ops) for s in S], open(os.path.join(d, "ui.json"), "w"), separators=(",", ":"))
        names = sorted({o[1] for s in S for o in s.ops if o[0] == "i"})
        for n in names:
            im = get(n)
            k = 2 if im.width >= 600 else 4 if im.width >= 100 else 6
            im.resize((im.width * k, im.height * k), Image.NEAREST).save(os.path.join(d, n.replace(":", "_") + ".png"))
        print(len(names), "pictures")
