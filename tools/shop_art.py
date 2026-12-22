"""SHOP PICTURES: draws the picture of everything sold for Robux (40 x 40 pixels each) and writes
  duels/client/ShopArt.lua          the pixels as rectangles, so the shop shows them without any upload
  assets/ui/shop_art.png            all of them in one row, for upload (DuelConfig.Shop.ArtSheet; optional)
  assets/ui/products/<Key>.png      512 x 512, to use as the product's own icon on the Creator Hub
Run: python3 tools/shop_art.py      Change this file, never ShopArt.lua."""
import math, os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rank_emblems import R as RAMPS, INK, ROOT

N = 40
R = dict(RAMPS)
R.update({
    "sky": [(16, 40, 92), (30, 78, 152), (62, 138, 214), (124, 200, 250), (214, 244, 255)],
    "night": [(20, 14, 44), (38, 26, 78), (66, 44, 122), (104, 74, 176), (164, 134, 230)],
    "leather": [(70, 36, 24), (112, 62, 36), (158, 94, 52), (196, 130, 78), (230, 176, 120)],
    "cloud": [(58, 68, 104), (92, 106, 148), (142, 158, 196), (194, 208, 234), (240, 246, 255)],
    "green": [(14, 66, 44), (28, 110, 62), (62, 164, 82), (126, 214, 112), (212, 250, 166)],
})
G = R["gold"]
WHITE = (255, 255, 255)


class Pic:
    def __init__(self):
        self.g = {}

    def put(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < N and 0 <= y < N:
            self.g[(x, y)] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                self.put(x, y, c)

    def box(self, x0, y0, x1, y1, r, mid=2):
        """a block lit from the top left"""
        self.rect(x0, y0, x1, y1, r[mid])
        self.rect(x0, y1, x1, y1, r[mid - 1]); self.rect(x1, y0, x1, y1, r[mid - 1])
        self.rect(x0, y0, x1, y0, r[mid + 1]); self.rect(x0, y0, x0, y1, r[mid + 1])

    def fill(self, inside, shade):
        for y in range(N):
            for x in range(N):
                if inside(x, y):
                    self.put(x, y, shade(x, y))

    def art(self, x, y, rows, pal):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in pal:
                    self.put(x + i, y + j, pal[ch])

    def outlined(self):
        for x, y in list(self.g):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + dx, y + dy) not in self.g:
                    self.put(x + dx, y + dy, INK)
        return self

    def on(self, other):
        """lay another picture (outlined) over this one"""
        self.g.update(other.outlined().g)
        return self


def piece(fn, *a, **k):
    p = Pic()
    fn(p, *a, **k)
    return p


# ---- coins ----
def coin(p, cx, cy, r, ramp=G):
    """a coin seen from the front: a rim, a sunken face and the four-pointed clash star"""
    def d(x, y):
        return math.hypot(x - cx, y - cy)

    def shade(x, y):
        lit = (cx - x) + (cy - y)
        if d(x, y) > r - 1.6:
            return ramp[4] if lit > r * 0.7 else ramp[3] if lit > -r * 0.5 else ramp[1]
        if d(x, y) > r - 2.7:
            return ramp[1] if lit > 0 else ramp[2]
        return ramp[2]

    p.fill(lambda x, y: d(x, y) <= r, shade)
    k = max(2, int(r * 0.48))
    for i in range(-k, k + 1):
        w = 1 if abs(i) < k * 0.5 else 0
        for j in range(-w, w + 1):
            p.put(round(cx) + i, round(cy) + j, ramp[4]); p.put(round(cx) + j, round(cy) + i, ramp[4])


def flat(p, x, y, w=12, top=True):
    """one coin lying down, its left edge at x, its rim from y down (3 px); top: its face shows"""
    p.rect(x, y, x + w - 1, y + 2, G[2])
    p.rect(x + 1, y + 2, x + w - 2, y + 2, G[1])
    for i in range(1, w - 1, 2):
        p.put(x + i, y + 1, G[1])
    p.put(x + 1, y, G[4]); p.put(x + 1, y + 1, G[4]); p.put(x + 2, y, G[3])
    if top:
        p.rect(x + 1, y - 1, x + w - 2, y - 1, G[3])
        p.rect(x + 2, y - 2, x + w - 3, y - 2, G[4])
        p.rect(x + 3, y - 1, x + w - 4, y - 1, G[2])


def stack(p, x, y, n, w=12):
    """n coins piled up, the bottom one's rim ending at row y"""
    for i in range(n):
        q = Pic()
        o = (0, 1, 0, -1)[i % 4] if n > 2 else 0
        flat(q, x + o, y - 2 - i * 3, w, i == n - 1)
        for (a, b), c in q.g.items():
            p.g[(a, b)] = c
        if i < n - 1:
            p.rect(x + o + 1, y - 2 - i * 3, x + o + w - 2, y - 2 - i * 3, G[0])


def spark(p, x, y, big=False, c=WHITE):
    for d in range(1, 3 if big else 2):
        for dx, dy in ((d, 0), (-d, 0), (0, d), (0, -d)):
            p.put(x + dx, y + dy, G[4] if c == WHITE else c)
    p.put(x, y, WHITE)


def coins500():
    p = Pic()
    p.on(piece(stack, 3, 34, 2, 13)).on(piece(coin, 24.5, 24, 10.4))
    p.on(piece(coin, 12, 19, 6.4))
    spark(p, 34, 8, True); spark(p, 5, 9); spark(p, 21, 7)
    return p


def coins1400():
    p = Pic()
    p.on(piece(stack, 14, 29, 7, 13))
    p.on(piece(stack, 3, 33, 5, 13)).on(piece(stack, 25, 33, 4, 13))
    p.on(piece(coin, 20, 29.5, 7.4))
    spark(p, 7, 10, True); spark(p, 33, 12); spark(p, 30, 5)
    return p


def bag(p):
    r = R["leather"]

    def inside(x, y):
        if y < 13 or y > 35:
            return False
        t = (y - 13) / 22
        w = 7 + 9.5 * math.sin(min(1, t * 1.7) * math.pi / 2) - (max(0, t - 0.86) * 30)
        return abs(x - 19.5) <= w

    def shade(x, y):
        v = (19.5 - x) * 0.09 + (24 - y) * 0.05
        if x in (14, 25) and 15 < y < 19:
            return r[1]
        return r[4] if v > 1.5 else r[3] if v > 0.6 else r[2] if v > -1.05 else r[1]

    p.fill(inside, shade)


def coins3200():
    p = Pic()
    # the open mouth, full of coins
    p.on(piece(coin, 14, 8.5, 5.4)).on(piece(coin, 26, 8.5, 5.4)).on(piece(coin, 20, 6.5, 5.6))
    p.on(piece(bag))
    neck = Pic()
    neck.box(11, 11, 28, 13, R["red"]); neck.rect(12, 11, 15, 11, R["red"][4])
    p.on(neck)
    p.on(piece(coin, 19.5, 25, 6.4))
    p.on(piece(stack, 1, 37, 2, 11)).on(piece(stack, 28, 37, 3, 11))
    spark(p, 35, 8, True); spark(p, 4, 12); spark(p, 34, 21)
    return p


def coins7000():
    p = Pic()
    w = R["wood"]
    lid = Pic()  # thrown open, its inside showing
    lid.fill(lambda x, y: 4 <= y <= 15 and abs(x - 19.5) <= 16.5 - max(0, 7 - y) * 1.1, lambda x, y: w[0] if y > 7 else w[3] if y < 5 else w[2])
    for x in (4, 5, 34, 35, 19, 20):
        for y in range(4, 16):
            if (x, y) in lid.g:
                lid.put(x, y, G[3] if x % 2 == 0 else G[1])
    lid.rect(6, 4, 33, 4, w[4])
    p.on(lid)
    # the heap
    for cx, cy, r in ((9, 17, 5), (30, 17, 5), (15, 13, 5.4), (25, 13, 5.4), (20, 10.5, 5.6), (13, 18, 5), (27, 18, 5), (20, 17.5, 6)):
        p.on(piece(coin, cx, cy, r))
    gem = Pic()
    gem.art(30, 9, ["..aab..", ".aabbc.", "aabbbcc", ".abbcc.", "..bcc..", "...c..."], {"a": R["pink"][4], "b": R["pink"][3], "c": R["pink"][2]})
    p.on(gem)
    gem = Pic()
    gem.art(4, 10, [".aab.", "aabbc", "abbcc", ".bcc.", "..c.."], {"a": R["sky"][4], "b": R["sky"][3], "c": R["sky"][2]})
    p.on(gem)
    # the box
    b = Pic()
    b.box(2, 21, 37, 36, w)
    b.rect(3, 26, 36, 26, w[1]); b.rect(3, 31, 36, 31, w[1])
    b.rect(3, 27, 36, 27, w[3]); b.rect(3, 32, 36, 32, w[3])
    for x in (3, 33):
        b.box(x, 21, x + 3, 36, G)
        for y in (23, 29, 34):
            b.put(x + 1, y, G[4]); b.put(x + 2, y + 1, G[0])
    b.box(2, 21, 37, 23, G)
    p.on(b)
    lock = Pic()
    lock.box(16, 21, 23, 29, G, 3)
    lock.rect(19, 24, 20, 25, INK); lock.rect(19, 26, 20, 27, INK)
    p.on(lock)
    spark(p, 20, 3, True); spark(p, 36, 5); spark(p, 3, 5)
    return p


# ---- passes ----
def crown_art(p, x, y, w, h, r=G):
    """a crown w wide: five points, gems in the band"""
    pts = [0, 0.25, 0.5, 0.75, 1]
    for i in range(w):
        t = i / (w - 1)
        near = min(abs(t - q) for q in pts) / 0.125
        tall = 1 if min(pts, key=lambda q: abs(t - q)) == 0.5 else 0.78
        top = y + h - 1 - (h - 5) * tall * (1 - near) - 4
        for yy in range(int(round(top)), y + h):
            p.put(x + i, yy, r[3] if t < 0.45 else r[2])
    p.rect(x, y + h - 4, x + w - 1, y + h - 1, r[2])
    p.rect(x, y + h - 4, x + w - 1, y + h - 4, r[4]); p.rect(x, y + h - 1, x + w - 1, y + h - 1, r[1])
    for q in pts:
        cx = x + q * (w - 1)
        ty = y + (0 if q == 0.5 else round((h - 5) * 0.22))
        p.rect(round(cx - 0.6), ty - 1, round(cx + 0.6), ty, r[4])
    for i, q in enumerate((0.2, 0.5, 0.8)):
        c = R["red"] if i == 1 else R["sky"]
        cx = round(x + q * (w - 1))
        p.rect(cx - 1, y + h - 3, cx + 1, y + h - 2, c[3]); p.put(cx - 1, y + h - 3, c[4])


FONT = {"V": ["#...#", "#...#", "#...#", ".#.#.", "..#.."], "I": ["###", ".#.", ".#.", ".#.", "###"], "P": ["####.", "#...#", "####.", "#....", "#...."],
        "S": [".###", "#...", ".##.", "...#", "###."], "1": [".#.", "##.", ".#.", ".#.", "###"], "+": ["...", ".#.", "###", ".#.", "..."], "3": ["###", "..#", ".##", "..#", "###"]}


def word(p, x, y, s, c, dark=None):
    for ch in s:
        rows = FONT[ch]
        for j, row in enumerate(rows):
            for i, v in enumerate(row):
                if v == "#":
                    if dark:
                        p.put(x + i + 1, y + j + 1, dark)
        for j, row in enumerate(rows):
            for i, v in enumerate(row):
                if v == "#":
                    p.put(x + i, y + j, c)
        x += len(rows[0]) + 1


def vip():
    p = Pic()
    p.on(piece(crown_art, 5, 4, 30, 19))
    card = Pic()
    card.box(4, 25, 35, 36, R["red"])
    card.rect(6, 27, 33, 27, G[3]); card.rect(6, 34, 33, 34, G[2])
    p.on(card)
    word(p, 13, 28, "VIP", WHITE, R["red"][0])
    p.rect(7, 30, 9, 31, G[3]); p.rect(30, 30, 32, 31, G[3])
    spark(p, 5, 6); spark(p, 35, 9)
    return p


def bust(p, cx, y, hair, skin, coat, spiky):
    """a little fighter from the chest up"""
    p.rect(cx - 4, y + 4, cx + 3, y + 9, skin[3]); p.rect(cx + 2, y + 5, cx + 3, y + 9, skin[2])
    p.rect(cx - 5, y + 1, cx + 4, y + 4, hair[2]); p.rect(cx - 5, y + 1, cx + 1, y + 2, hair[3])
    p.rect(cx - 5, y + 5, cx - 5, y + 7, hair[2]); p.rect(cx + 4, y + 5, cx + 4, y + 7, hair[1])
    if spiky:
        for i, h in ((-5, 2), (-3, 3), (-1, 2), (1, 3), (3, 2)):
            p.rect(cx + i, y + 1 - h, cx + i, y, hair[3]); p.rect(cx + i + 1, y + 2 - h, cx + i + 1, y, hair[2])
    p.rect(cx - 2, y + 6, cx - 2, y + 7, INK); p.rect(cx + 1, y + 6, cx + 1, y + 7, INK)
    p.rect(cx - 6, y + 10, cx + 5, y + 15, coat[2]); p.rect(cx - 6, y + 10, cx - 2, y + 11, coat[3]); p.rect(cx + 4, y + 11, cx + 5, y + 15, coat[1])
    p.rect(cx - 1, y + 10, cx, y + 13, skin[2])


SKIN = [(120, 66, 52), (170, 104, 78), (214, 150, 112), (246, 196, 154), (255, 226, 196)]


def fighter_pass():
    p = Pic()
    t = Pic()  # a ticket with bitten corners
    v = R["violet"]
    t.fill(lambda x, y: 2 <= x <= 37 and 6 <= y <= 33 and not any(math.hypot(x - a, y - b) < 3.4 for a in (2, 37) for b in (19.5,)), lambda x, y: v[3] if y == 6 or x == 2 else v[0] if y == 33 else v[1])
    t.rect(5, 9, 34, 25, R["night"][0]); t.rect(5, 9, 34, 9, v[3])
    p.on(t)
    inner = Pic()
    bust(inner, 11, 12, R["gold"], SKIN, R["red"], True)
    bust(inner, 29, 12, R["red"], SKIN, R["jade"], False)
    inner.outlined()
    for (x, y), c in inner.g.items():
        if y <= 25:
            p.put(x, y, c)
    mid = Pic()
    bust(mid, 20, 10, R["sky"], SKIN, R["silver"], True)
    mid.outlined()
    for (x, y), c in mid.g.items():
        if y <= 25:
            p.put(x, y, c)
    word(p, 16, 27, "+1", G[4], v[0])
    spark(p, 35, 5, True); spark(p, 4, 4)
    return p


def seal(p, cx, cy, r, ramp):
    for y in range(N):
        for x in range(N):
            a = math.atan2(y - cy, x - cx)
            d = math.hypot(x - cx, y - cy)
            if d <= r + math.cos(a * 10) * 1.1:
                lit = (cx - x) + (cy - y)
                p.put(x, y, ramp[1] if r - 3.4 < d < r - 2.2 else ramp[4] if lit > r * 0.95 else ramp[3] if lit > 1 else ramp[2])


def founder():
    p = Pic()
    s = Pic()
    s.box(5, 5, 34, 30, R["paper"], 3)
    for y, a, b in ((10, 9, 30), (13, 9, 27), (16, 9, 30), (19, 9, 18)):
        s.rect(a, y, b, y, R["paper"][1])
    p.on(s)
    for y in (3, 30):
        r = Pic(); r.box(3, y, 36, y + 3, R["wood"]); r.rect(1, y + 1, 2, y + 2, G[3]); r.rect(37, y + 1, 38, y + 2, G[2]); p.on(r)
    rib = Pic()
    rib.rect(21, 26, 24, 38, R["red"][2]); rib.rect(28, 26, 31, 38, R["red"][1]); rib.put(22, 38, INK); rib.put(29, 38, INK)
    p.on(rib)
    p.on(piece(seal, 26, 23, 7.6, R["red"]))
    for i in range(-3, 4):
        w = 1 if abs(i) < 2 else 0
        for j in range(-w, w + 1):
            p.put(26 + i, 23 + j, G[4]); p.put(26 + j, 23 + i, G[4])
    return p


HEART = [".aaa..aab.", "aaaaaaabbb", "aWaaaabbbb", "aaaaabbbbb", ".aaaabbbb.", "..aabbbb..", "...abbb...", "....bb...."]


def supporter():
    p = Pic()
    k = R["pink"]

    def inside(x, y):
        u, v = (x - 19.5) / 13.2, (15.5 - y) / 12.4 + 0.18
        return (u * u + v * v - 0.62) ** 3 - u * u * v ** 3 * 1.1 <= 0

    h = Pic()
    h.fill(inside, lambda x, y: k[4] if (x - 12) ** 2 + (y - 11) ** 2 < 8 else k[3] if x + y * 0.9 < 31 else k[2] if x + y < 43 else k[1])
    p.on(h)
    b = Pic()
    b.box(3, 28, 36, 35, G); b.rect(0, 31, 3, 38, G[1]); b.rect(36, 31, 39, 38, G[1])
    p.on(b)
    for x in (11, 19, 27):
        for i in range(-2, 3):
            w = 1 if abs(i) < 1 else 0
            for j in range(-w, w + 1):
                p.put(x + i, 31 + j, WHITE); p.put(x + j, 31 + i, WHITE)
    spark(p, 34, 6, True); spark(p, 5, 7)
    return p


def loadouts():
    p = Pic()
    for x, y, r in ((3, 4, R["sky"]), (12, 7, R["violet"]), (21, 10, R["red"])):
        c = Pic()
        c.box(x, y, x + 15, y + 24, r)
        c.rect(x + 2, y + 2, x + 13, y + 15, r[0])
        c.rect(x + 2, y + 18, x + 13, y + 19, r[4]); c.rect(x + 2, y + 21, x + 9, y + 22, r[3])
        p.on(c)
        s = Pic(); bust(s, x + 8, y + 5, r, SKIN, R["silver"] if r is not R["red"] else R["gold"], r is not R["violet"]); s.outlined()
        for (a, b), col in s.g.items():
            if b <= y + 15:
                p.put(a, b, col)
    plus = Pic()
    plus.fill(lambda x, y: math.hypot(x - 8, y - 32) <= 6.4, lambda x, y: R["green"][3] if x + y < 38 else R["green"][2])
    p.on(plus)
    word(p, 4, 30, "+3", WHITE, R["green"][0])
    return p


def emotes():
    p = Pic()

    def bubble(x0, y0, x1, y1, tx):
        b = Pic()
        b.rect(x0 + 1, y0, x1 - 1, y1, R["silver"][4]); b.rect(x0, y0 + 1, x1, y1 - 1, R["silver"][4])
        b.rect(x0 + 1, y1, x1 - 1, y1, R["silver"][3]); b.rect(x1, y0 + 1, x1, y1 - 1, R["silver"][3])
        for i in range(3):
            b.rect(tx + i, y1 + i, tx + 3, y1 + i, R["silver"][4])
        return b

    p.on(bubble(2, 3, 18, 17, 5)).on(bubble(22, 6, 38, 20, 32))
    p.on(bubble(9, 20, 29, 35, 18))
    st = Pic()
    st.art(5, 5, ["....a....", "...aaa...", "aaaaaaabb", ".aaaaabb.", "..aaabb..", ".aaa.bbb.", ".aa...bb."], {"a": G[3], "b": G[2]})
    p.g.update({k: v for k, v in st.outlined().g.items()})
    z = Pic()
    for x, y in ((25, 9), (31, 12)):
        z.art(x, y, ["aaaaa", "...a.", "..a..", ".a...", "aaaaa"], {"a": R["sky"][2]})
    p.g.update(z.g)
    f = Pic()  # the raging face
    f.fill(lambda x, y: math.hypot((x - 19) / 1.15, y - 27.5) <= 5.9, lambda x, y: R["red"][3] if x + y < 48 else R["red"][2])
    p.g.update(f.outlined().g)
    for x, y in ((15, 25), (16, 26), (17, 27), (23, 25), (22, 26), (21, 27)):
        p.put(x, y, INK)
    p.rect(16, 30, 22, 30, INK); p.rect(17, 29, 21, 29, WHITE)
    return p


# ---- bundles: a frame, a nameplate and the effect, in the bundle's colours ----
def bundle(ramp, scene, accent):
    p = Pic()
    f = Pic()
    f.box(6, 2, 33, 27, G); f.rect(8, 4, 31, 25, ramp[0])
    p.on(f)
    scene(p)
    for x in (6, 31):
        for y in (2, 25):
            s = Pic(); s.box(x, y, x + 2, y + 2, accent); p.on(s)
    n = Pic()
    n.box(2, 29, 37, 37, ramp); n.rect(2, 29, 4, 37, G[3])
    n.rect(7, 32, 22, 32, WHITE); n.rect(7, 34, 16, 34, G[3])
    p.on(n)
    return p


def storm():
    c, y = R["cloud"], G

    def scene(p):
        p.rect(8, 4, 31, 25, R["sky"][1]); p.rect(8, 18, 31, 25, R["sky"][0])
        k = Pic()
        k.fill(lambda a, b: 8 <= a <= 31 and 5 <= b <= 14 and (math.hypot(a - 14, b - 11) < 4.4 or math.hypot(a - 20, b - 9) < 5.4 or math.hypot(a - 26, b - 11) < 4.4), lambda a, b: c[4] if b < 8 and a < 22 else c[3] if b < 11 else c[2])
        p.on(k)
        bolt = Pic()
        bolt.art(16, 12, ["...aaaa", "..aaaa.", ".aaaa..", ".aaaaaa", "...aaab", "..aaab.", "..aab..", ".aab...", ".ab....", ".b....."], {"a": y[4], "b": y[3]})
        p.on(bolt)
        for a, b in ((11, 18), (12, 22), (27, 17), (28, 22), (25, 20)):
            p.put(a, b, R["sky"][4]); p.put(a, b + 1, R["sky"][3])

    p = bundle(R["sky"], scene, R["sky"])
    for i, (a, b) in enumerate(((27, 33), (31, 33), (34, 33))):
        spark(p, a, b, False, R["sky"][4])
    return p


def night():
    v = R["night"]

    def scene(p):
        p.rect(8, 4, 31, 25, v[1]); p.rect(8, 4, 31, 12, v[0])
        p.fill(lambda a, b: math.hypot(a - 23, b - 11) < 5.6 and math.hypot(a - 20.4, b - 9.8) >= 4.9, lambda a, b: G[4])
        for a, b in ((11, 7), (17, 6), (29, 20), (13, 13), (28, 5)):
            p.put(a, b, WHITE)
        fl = Pic()  # the violet flame
        fl.fill(lambda a, b: 12 <= b <= 25 and abs(a - 14.5 - math.sin(b * 0.9) * 0.8) <= (b - 11) * 0.5 - max(0, b - 20) * 0.45, lambda a, b: R["violet"][4] if abs(a - 14.5) < (b - 16) * 0.32 else R["violet"][3] if abs(a - 14.5) < (b - 12) * 0.36 else R["violet"][2])
        p.on(fl)
        for x, h in ((20, 4), (23, 6), (26, 5), (29, 3)):
            p.rect(x, 25 - h, x + 2, 25, v[0])
            p.put(x + 1, 25 - h + 1, G[3])

    p = bundle(R["violet"], scene, R["violet"])
    for a in (27, 31, 34):
        spark(p, a, 33, False, R["violet"][4])
    return p


def starter():
    p = Pic()
    for cx, cy, r in ((9, 14, 5.2), (31, 15, 5.2)):
        p.on(piece(coin, cx, cy, r))
    e = R["red"]
    fl = Pic()
    fl.fill(lambda a, b: 1 <= b <= 20 and abs(a - 19.5 - math.sin(b * 0.7) * 1.1) <= min((b - 0.5) * 0.6, 6), lambda a, b: R["glow"][4] if abs(a - 19.5) < (b - 10) * 0.35 else R["glow"][2] if abs(a - 19.5) < (b - 5) * 0.38 else e[3])
    p.on(fl)
    b = Pic()
    b.box(4, 21, 35, 36, R["green"]); p.on(b)
    l = Pic(); l.box(2, 17, 37, 22, R["green"], 3); p.on(l)
    p.rect(17, 18, 22, 21, G[3]); p.rect(17, 23, 22, 36, G[2]); p.rect(17, 23, 18, 36, G[3])
    bow = Pic()
    bow.art(13, 12, [".aaaa....bbbb.", "aa..aa..bb..bb", "aa...accb...bb", ".aaaaaccbbbbb.", "...aaaccbbb...", "..aa......bb.."], {"a": G[4], "b": G[2], "c": G[3]})
    p.on(bow)
    spark(p, 34, 5, True); spark(p, 5, 5)
    return p


# ---- the club and the season ----
def big_lantern(p, cx, top, bot, half, r):
    mid, hh = (top + bot) / 2, (bot - top) / 2

    def inside(x, y):
        return top <= y <= bot and abs(x - cx) <= half * math.sqrt(max(0, 1 - ((y - mid) / (hh * 1.18)) ** 2))

    def shade(x, y):
        d = math.hypot((x - cx) / half, (y - mid) / hh)
        v = 4 if d < 0.36 else 3 if d < 0.66 else 2 if d < 0.92 else 1
        return r[max(0, v - (1 if (y - top) % 4 == 3 else 0))]

    p.fill(inside, shade)
    p.box(cx - half * 0.55, top - 2, cx + half * 0.55, top, G)
    p.box(cx - half * 0.55, bot, cx + half * 0.55, bot + 2, G)


def club():
    p = Pic()
    for x in (4, 35):
        s = Pic(); big_lantern(s, x, 14, 23, 4, R["pink"]); p.on(s)
        p.rect(x, 26, x, 30, G[2])
    m = Pic(); big_lantern(m, 19.5, 13, 32, 11, R["red"]); p.on(m)
    t = Pic(); t.rect(18, 35, 21, 38, G[2]); p.on(t)
    p.on(piece(crown_art, 11, 2, 18, 11))
    k = Pic()
    for i in range(-4, 5):
        w = 1 if abs(i) < 2 else 0
        for j in range(-w, w + 1):
            k.put(19 + i, 22 + j, WHITE); k.put(19 + j, 22 + i, WHITE)
    p.on(k)
    return p


def season():
    p = Pic()
    rib = Pic()
    rib.fill(lambda x, y: 1 <= y <= 18 and (abs(x - (8 + y * 0.45)) < 4 or abs(x - (31 - y * 0.45)) < 4), lambda x, y: R["violet"][3] if (x < 20) == (x < (8 + y * 0.45) if x < 20 else True) else R["violet"][1])
    p.on(rib)
    p.on(piece(seal, 19.5, 24, 13, G))
    d = Pic(); d.fill(lambda x, y: math.hypot(x - 19.5, y - 24) <= 8.6, lambda x, y: R["night"][1] if x + y > 38 else R["night"][2]); p.on(d)
    l = Pic(); big_lantern(l, 19.5, 19, 28, 5, R["red"]); p.on(l)
    spark(p, 35, 10, True); spark(p, 4, 22)
    return p


# ---- the cosmetics sold only for Robux ----
def blade(p, x, y, n):
    """a sword from its pommel (x, y) up to the right"""
    s = R["silver"]
    for i in range(n):
        a, b = x + 6 + i, y - 6 - i
        p.put(a, b, s[4]); p.put(a + 1, b, s[3]); p.put(a, b + 1, s[2]); p.put(a + 1, b + 1, s[2])
    for i in range(-4, 5):
        p.put(x + 5 + i, y - 5 + i, G[3]); p.put(x + 6 + i, y - 5 + i, G[2])
    for i in range(5):
        p.put(x + i, y - i, R["leather"][2]); p.put(x + i + 1, y - i, R["leather"][1])
    p.rect(x - 1, y, x + 1, y + 2, G[3])


def trail_royal():
    p = Pic()
    v = R["violet"]
    f = Pic()

    def shade(x, y):
        a = math.atan2(y - 32, x - 6)
        d = math.hypot(x - 6, y - 32)
        out = 29.5 + 1.6 * math.sin(a * 17)
        inn = 15 + (a + 1.75) * 5.5
        if -1.75 < a < 0.18 and inn < d < out:
            t = (d - inn) / (out - inn)
            return G[4] if t > 0.86 else v[4] if t > 0.66 else v[3] if t > 0.4 else v[2] if t > 0.16 else v[1]

    f.fill(lambda x, y: shade(x, y) is not None, shade)
    p.on(f)
    p.on(piece(blade, 3, 35, 17))
    spark(p, 34, 7, True, v[4]); spark(p, 36, 30, False, v[4]); spark(p, 28, 36, False, v[4])
    return p


def big_star(p, cx, cy, r0, r1, n, r, turn=0.0):
    def inside(x, y):
        a = ((math.atan2(y - cy, x - cx) - turn) / math.tau * n) % 1
        t = abs(a - 0.5) * 2  # 1 on a point, 0 between
        return math.hypot(x - cx, y - cy) <= r0 + (r1 - r0) * t ** 2.2

    p.fill(inside, lambda x, y: WHITE if math.hypot(x - cx, y - cy) < r0 * 0.6 else r[4] if math.hypot(x - cx, y - cy) < r0 * 1.15 else r[3] if x + y < cx + cy + 2 else r[2])


def spark_starfall():
    p = Pic()
    for x0, y0, n in ((2, 2, 11), (15, 1, 7), (1, 17, 7)):  # tails of the falling ones
        for i in range(n):
            p.put(x0 + i, y0 + i, G[min(4, 1 + i * 4 // n)]); p.put(x0 + i + 1, y0 + i, G[min(3, i * 4 // n)])
    p.on(piece(big_star, 21, 21, 7, 17.5, 8, G))
    for x, y in ((7, 32), (35, 7), (34, 36)):
        p.on(piece(big_star, x, y, 1.6, 5, 4, G))
    return p


def ult_eclipse():
    p = Pic()
    c = Pic()

    def d(x, y):
        return math.hypot(x - 19.5, y - 19.5)

    def flare(x, y):
        a = math.atan2(y - 19.5, x - 19.5)
        return 14.5 + 2.2 * math.sin(a * 8) + 1.2 * math.sin(a * 5 + 1)

    c.fill(lambda x, y: d(x, y) <= flare(x, y), lambda x, y: R["glow"][4] if d(x, y) < 12.2 else R["glow"][2] if d(x, y) < 14 else R["glow"][1])
    p.on(c)
    n = R["night"]
    p.fill(lambda x, y: math.hypot(x - 18.6, y - 20.4) <= 10.4, lambda x, y: n[2] if math.hypot(x - 15.5, y - 23.5) > 12.2 else n[1] if math.hypot(x - 15.5, y - 23.5) > 9.4 else n[0])
    p.g.update({k: v for k, v in piece(big_star, 28, 11, 2.2, 7.5, 4, R["glow"]).g.items()})
    spark(p, 4, 6); spark(p, 36, 34)
    return p


def victory_gold():
    p = Pic()
    c = Pic()  # the cup
    for x in (6, 28):
        c.rect(x, 9, x + 5, 10, G[3]); c.rect(x, 17, x + 5, 18, G[1]); c.rect(x if x < 20 else x + 4, 9, x + 1 if x < 20 else x + 5, 18, G[2])
    c.fill(lambda x, y: 6 <= y <= 23 and abs(x - 19.5) <= (9 if y < 15 else 9 * math.sqrt(max(0, 1 - ((y - 15) / 9) ** 2))), lambda x, y: G[4] if x < 14 else G[3] if x < 21 else G[2] if x < 26 else G[1])
    c.rect(10, 5, 29, 7, G[3]); c.rect(10, 5, 29, 5, G[4])
    c.rect(18, 24, 21, 29, G[2]); c.rect(18, 24, 18, 29, G[3])
    c.box(12, 30, 27, 32, G); c.box(10, 33, 29, 37, R["red"])
    p.on(c)
    for i in range(-3, 4):
        w = 1 if abs(i) < 2 else 0
        for j in range(-w, w + 1):
            p.put(19 + i, 14 + j, WHITE); p.put(19 + j, 14 + i, WHITE)
    for x, y, r in ((4, 27, 3.4), (35, 25, 3.4), (4, 4, 2.6), (36, 5, 2.6)):
        p.on(piece(coin, x, y, r))
    for x, y in ((8, 21), (32, 33), (5, 35), (33, 14), (10, 1), (28, 2)):
        p.rect(x, y, x + 1, y + 1, G[4])
    return p


def border_legend():
    p = Pic()
    f = Pic(); f.box(3, 3, 36, 36, G); f.rect(6, 6, 33, 33, R["night"][0]); f.rect(5, 5, 34, 5, G[1]); f.rect(5, 5, 5, 34, G[1])
    p.on(f)
    who = Pic()
    bust(who, 20, 13, R["night"], SKIN, R["red"], True)
    who.rect(10, 29, 29, 33, R["red"][1]); who.rect(12, 26, 27, 29, R["red"][2])
    for (x, y), c in who.outlined().g.items():
        if 6 <= x <= 33 and y <= 33:
            p.put(x, y, c)
    for x in (1, 34):
        for y in (1, 34):
            s = Pic(); s.box(x, y, x + 4, y + 4, G, 3); s.rect(x + 1, y + 1, x + 3, y + 3, R["red"][3]); s.put(x + 1, y + 1, R["red"][4]); p.on(s)
    p.on(piece(crown_art, 13, 0, 14, 8))
    return p


def title_legend():
    p = Pic()
    for sx in (-1, 1):  # laurels
        l = Pic()
        for i in range(6):
            a = 0.95 + i * 0.3
            x, y = 19.5 + sx * math.sin(a) * 15.5, 19 + math.cos(a) * 15.5
            for dx, dy in ((0, 0), (sx, -1), (0, -1), (sx, 0), (sx * 2, -2), (sx, -2), (0, 1)):
                l.put(round(x + dx), round(y + dy), G[3] if dy < 0 else G[2])
        p.on(l)
    p.on(piece(big_star, 19.5, 15, 5, 12, 5, G, -math.pi / 2))
    r = Pic(); r.rect(0, 28, 5, 35, R["red"][1]); r.rect(34, 28, 39, 35, R["red"][1]); p.on(r)
    b = Pic(); b.box(4, 25, 35, 33, R["red"]); p.on(b)
    p.rect(8, 28, 31, 28, G[4]); p.rect(11, 30, 28, 30, G[3])
    return p


ART = [("Coins500", coins500), ("Coins1400", coins1400), ("Coins3200", coins3200), ("Coins7000", coins7000), ("Vip", vip), ("FighterPass", fighter_pass), ("Founder", founder),
       ("Supporter", supporter), ("Loadouts", loadouts), ("EmotePack", emotes), ("BundleStorm", storm), ("BundleNight", night), ("BundleStarter", starter), ("Club", club), ("Season", season),
       ("ItemTrailRoyal", trail_royal), ("ItemSparkStarfall", spark_starfall), ("ItemUltEclipse", ult_eclipse), ("ItemVictoryGoldRain", victory_gold), ("ItemBorderLegend", border_legend), ("ItemTitleLegend", title_legend)]


def rects(g):
    """few rectangles: first the whole silhouette in ink (drawn underneath), then every other colour over it.
    Blocks of one colour may overlap each other: it makes no difference and needs fewer of them."""
    def cover(cells):
        todo, out = set(cells), []
        while todo:
            best = None
            for x, y in sorted(todo, key=lambda c: (c[1], c[0]))[:1]:
                x0 = x
                while (x0 - 1, y) in cells:
                    x0 -= 1
                for xs in range(x0, x + 1):
                    w = 1
                    while (xs + w, y) in cells:
                        w += 1
                    for ww in range(w, x - xs, -1):
                        h = 1
                        while all((xs + i, y + h) in cells for i in range(ww)):
                            h += 1
                        new = sum((xs + i, y + j) in todo for i in range(ww) for j in range(h))
                        if best is None or new > best[0]:
                            best = (new, xs, y, ww, h)
            _, x, y, w, h = best
            todo -= {(x + i, y + j) for i in range(w) for j in range(h)}
            out.append((x, y, w, h))
        return out

    out = [r + (INK,) for r in cover(set(g))]
    for c in dict.fromkeys(g.values()):
        if c != INK:
            out += [r + (c,) for r in cover({k for k, v in g.items() if v == c})]
    return out


def main():
    sheet = Image.new("RGBA", (N * len(ART), N), (0, 0, 0, 0))
    lines = ["--[[", "\tSHOP ART  (StarterPlayerScripts.Duels.ShopArt)   GENERATED by tools/shop_art.py: change that, not this",
             "\tThe pictures of everything sold for Robux, by product key, as pixel rectangles { x, y, w, h, colour } on a", "\t40 x 40 grid (the ink ones go underneath). Order: their places in the uploaded sheet (DuelConfig.Shop.ArtSheet).", "]]", "return {", "\tSize = %d," % N,
             "\tOrder = { %s }," % ", ".join('"%s"' % k for k, _ in ART)]
    out = os.path.join(ROOT, "assets", "ui", "products")
    os.makedirs(out, exist_ok=True)
    counts = {}
    for i, (key, fn) in enumerate(ART):
        p = fn().outlined()
        one = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        for (x, y), c in p.g.items():
            one.putpixel((x, y), tuple(c) + (255,))
        sheet.paste(one, (i * N, 0))
        icon = Image.new("RGBA", (512, 512), (38, 24, 48, 255))  # (12 px a pixel, on the shop's own dark)
        big = one.resize((480, 480), Image.NEAREST)
        icon.paste(big, (16, 16), big)
        icon.convert("RGB").save(os.path.join(out, key + ".png"), optimize=True)
        rs = rects(p.g)
        counts[key] = len(rs)
        lines.append("\t%s = { %s }," % (key, ", ".join("{ %d, %d, %d, %d, 0x%02X%02X%02X }" % (x, y, w, h, *c) for x, y, w, h, c in rs)))
    lines.append("}")
    sheet.save(os.path.join(ROOT, "assets", "ui", "shop_art.png"))
    open(os.path.join(ROOT, "duels", "client", "ShopArt.lua"), "w").write("\n".join(lines) + "\n")
    print("rectangles per picture:", counts)
    return sheet


if __name__ == "__main__":
    main()
