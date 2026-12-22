"""RANK EMBLEMS: draws the nine ranked emblems (24 x 24 pixels each) and writes
  assets/ui/rank_emblems.png     one row of nine, for upload (RankConfig.EmblemSheet)
  duels/client/RankArt.lua       the same pixels as rectangles, so they show without any upload
Run: python3 tools/rank_emblems.py      Change this file, never RankArt.lua."""
import math, os
from PIL import Image

N = 24
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INK = (20, 14, 26)


def ramp(*cols):
    return list(cols)


R = {  # darkest .. lightest
    "paper": ramp((120, 100, 78), (176, 156, 122), (222, 208, 176), (246, 238, 216), (255, 252, 240)),
    "wood": ramp((66, 36, 26), (104, 62, 38), (148, 94, 54), (186, 128, 76), (220, 168, 108)),
    "bronze": ramp((82, 40, 32), (132, 70, 42), (184, 108, 60), (222, 150, 90), (250, 200, 140)),
    "silver": ramp((66, 72, 102), (110, 120, 152), (162, 174, 200), (208, 218, 234), (250, 252, 255)),
    "gold": ramp((112, 62, 22), (176, 112, 30), (232, 172, 52), (252, 214, 96), (255, 244, 180)),
    "jade": ramp((12, 62, 62), (22, 104, 84), (48, 160, 110), (104, 218, 148), (200, 255, 214)),
    "red": ramp((84, 16, 32), (140, 28, 40), (202, 50, 48), (240, 96, 66), (255, 158, 104)),
    "pink": ramp((70, 12, 64), (126, 22, 84), (196, 44, 104), (246, 92, 128), (255, 170, 180)),
    "violet": ramp((44, 18, 90), (78, 36, 142), (126, 68, 200), (178, 122, 244), (226, 196, 255)),
    "glow": ramp((214, 96, 24), (246, 150, 44), (255, 204, 86), (255, 238, 156), (255, 254, 232)),
}


class Px:
    def __init__(self):
        self.g = {}

    def put(self, x, y, c):
        if 0 <= x < N and 0 <= y < N:
            self.g[(x, y)] = c

    def shape(self, inside, r, light=lambda x, y: None):
        """fill a shape, lit from the top left; the rim gets the light and dark edge"""
        cells = [(x, y) for y in range(N) for x in range(N) if inside(x, y)]
        s = set(cells)
        for x, y in cells:
            v = light(x, y)
            if v is None:
                v = 2
                if (x - 1, y) not in s or (x, y - 1) not in s:
                    v = 3
                if (x + 1, y) not in s or (x, y + 1) not in s:
                    v = 1
            self.put(x, y, r[max(0, min(4, v))])

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)

    def outline(self):
        for (x, y) in list(self.g):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + dx, y + dy) not in self.g:
                    self.put(x + dx, y + dy, INK) if (x + dx, y + dy) not in self.g else None


def shield(x, y, top=4, half=8, tip=21):
    if y < top or y > tip:
        return False
    if y <= 12:
        w = half
    else:
        w = half * math.sqrt(max(0, 1 - ((y - 12) / (tip - 11.4)) ** 2))
    return abs(x - 11.5) <= w


def star(p, cx, cy, r, big=True):
    pts = ["..#..", "..#..", "#####", ".###.", "##.##"] if big else [".#.", "###", ".#."]
    o = len(pts) // 2
    for j, row in enumerate(pts):
        for i, ch in enumerate(row):
            if ch == "#":
                p.put(cx - o + i, cy - o + j, r[4] if j <= o else r[3])


def lantern(p, r, top=5, bottom=19, half=7):
    mid = (top + bottom) / 2
    hh = (bottom - top) / 2

    def body(x, y):
        if y < top or y > bottom:
            return False
        w = half * math.sqrt(max(0, 1 - ((y - mid) / (hh + 2.2)) ** 2))
        return abs(x - 11.5) <= w

    def lit(x, y):
        d = math.hypot((x - 11.5) / half, (y - mid) / hh)
        v = 3 if d < 0.6 else 2 if d < 0.9 else 1
        if int(y - top) % 3 == 2:
            v -= 1
        return v

    p.shape(body, r, lit)
    # the flame
    for y, w in ((mid - 3, 0), (mid - 2, 1), (mid - 1, 1), (mid, 2), (mid + 1, 2), (mid + 2, 1)):
        for x in range(int(11.5 - w), int(12.5 + w)):
            p.put(x, int(y), R["glow"][4 if w and abs(x - 11.5) < w - .4 else 3])
    # its caps and tassel
    p.rect(8, top - 1, 15, top, R["gold"][2])
    p.rect(8, top - 1, 15, top - 1, R["gold"][3])
    p.rect(8, bottom, 15, bottom + 1, R["gold"][1])
    p.rect(11, bottom + 2, 12, bottom + 3, R["gold"][2])
    p.rect(11, top - 2, 12, top - 2, R["gold"][2])


def paper():
    p = Px()
    p.shape(lambda x, y: 6 <= x <= 17 and 3 <= y <= 20 and not (x > 13 and y < 7 and x - 13 > y - 3), R["paper"])
    p.rect(14, 3 + 1, 14, 6, R["paper"][1])
    p.rect(14, 7, 17, 7, R["paper"][1])
    for y in (10, 13, 16):
        p.rect(8, y, 15, y, R["paper"][1])
    p.rect(8, 10, 11, 10, R["red"][2])
    return p


def wood():
    p = Px()
    p.shape(lambda x, y: 4 <= x <= 19 and 6 <= y <= 18, R["wood"], lambda x, y: (3 if y in (6, 11) else 1 if y in (10, 18) or x == 19 else 2))
    p.rect(4, 15, 19, 15, R["wood"][1])
    for x, y in ((7, 8), (13, 9), (15, 13), (8, 13), (11, 17)):
        p.rect(x, y, x + 2, y, R["wood"][1])
    for x, y in ((5, 7), (18, 7), (5, 17), (18, 17)):
        p.put(x, y, R["silver"][2])
    p.rect(8, 3, 8, 5, R["wood"][1])
    p.rect(15, 3, 15, 5, R["wood"][1])
    p.rect(9, 3, 14, 3, R["wood"][2])
    return p


def metal(r, crown=False, wings=False):
    p = Px()
    if wings:
        for i, w in enumerate((3, 4, 4, 3, 2)):
            for k in range(w):
                p.put(3 - k if 3 - k >= 1 else 1, 8 + i * 2, r[2])
                p.put(20 + k if 20 + k <= 22 else 22, 8 + i * 2, r[2])
                p.put(3 - k if 3 - k >= 1 else 1, 9 + i * 2, r[1])
                p.put(20 + k if 20 + k <= 22 else 22, 9 + i * 2, r[1])
    p.shape(shield, r)
    p.shape(lambda x, y: shield(x, y, 6, 6, 18), r, lambda x, y: 1 if x > 11 else 2 if y > 8 else 3)
    if crown:
        for x, y in ((6, 2), (11, 1), (12, 1), (17, 2)):
            p.put(x, y, r[4])
        p.rect(6, 3, 17, 3, r[3])
        for x in (6, 7, 10, 11, 12, 13, 16, 17):
            p.put(x, 2, r[3])
    return p


def bronze():
    p = metal(R["bronze"])
    p.rect(8, 11, 15, 12, R["bronze"][4])
    p.rect(8, 13, 15, 13, R["bronze"][1])
    return p


def silver():
    p = metal(R["silver"], wings=True)
    star(p, 12, 11, R["silver"])
    return p


def gold():
    p = metal(R["gold"], crown=True, wings=True)
    star(p, 12, 11, R["gold"])
    p.rect(10, 15, 13, 15, R["gold"][4])
    return p


def jade():
    p = Px()

    def gem(x, y):
        return 4 <= y <= 21 and abs(x - 11.5) <= (y - 4) * 1.5 + 5 and abs(x - 11.5) <= 9 and abs(x - 11.5) <= (21.4 - y) * 0.82

    def facet(x, y):
        if y < 9:
            return 4 if x < 9 else 3 if x < 15 else 2
        return 3 if x < 9 else 2 if x < 14 else 1

    p.shape(gem, R["jade"], facet)
    p.rect(3, 9, 20, 9, R["jade"][1])
    for i in range(10):
        p.put(8 + i // 3, 10 + i, R["jade"][1])
        p.put(15 - i // 3, 10 + i, R["jade"][0])
    p.rect(6, 6, 7, 6, (255, 255, 255))
    p.put(6, 7, (255, 255, 255))
    for x, y in ((2, 4), (21, 5), (20, 16)):
        star(p, x, y, R["jade"], False)
    return p


def lant():
    p = Px()
    lantern(p, R["red"])
    return p


def master():
    p = Px()
    lantern(p, R["pink"], 7, 19, 7)
    r = R["gold"]
    for x, y in ((6, 1), (11, 0), (12, 0), (17, 1)):
        p.put(x, y, r[4])
    p.rect(6, 3, 17, 4, r[2])
    p.rect(6, 3, 17, 3, r[4])
    for x in (6, 7, 11, 12, 16, 17):
        p.put(x, 2, r[3])
    p.put(11, 1, r[3]); p.put(12, 1, r[3])
    for x in (2, 20):
        p.rect(x, 9, x + 1, 9, r[3]); p.rect(x, 12, x + 1, 13, r[2]); p.rect(x, 16, x + 1, 16, r[3])
    return p


def last():
    p = Px()
    for a in range(16):  # rays
        t = a * math.pi / 8
        for d in range(8, 12):
            if a % 2 == 0 or d < 10:
                x, y = 11.5 + math.cos(t) * d, 12 + math.sin(t) * d
                p.put(round(x), round(y), R["glow"][3 if d < 10 else 2])
    lantern(p, R["violet"], 5, 18, 7)
    p.rect(8, 4, 15, 5, R["glow"][3])
    p.rect(8, 18, 15, 19, R["glow"][2])
    return p


ART = [("Paper", paper), ("Wood", wood), ("Bronze", bronze), ("Silver", silver), ("Gold", gold), ("Jade", jade), ("Lantern", lant), ("Master", master), ("Last", last)]


def rects(g):
    """greedy: each colour's pixels as few rectangles"""
    left, out = dict(g), []
    for y in range(N):
        for x in range(N):
            c = left.get((x, y))
            if c is None:
                continue
            w = 1
            while left.get((x + w, y)) == c:
                w += 1
            h = 1
            while all(left.get((x + i, y + h)) == c for i in range(w)):
                h += 1
            for j in range(h):
                for i in range(w):
                    del left[(x + i, y + j)]
            out.append((x, y, w, h, c))
    return out


def main():
    sheet = Image.new("RGBA", (N * len(ART), N), (0, 0, 0, 0))
    lines = ["--[[", "\tRANK ART  (StarterPlayerScripts.Duels.RankArt)   GENERATED by tools/rank_emblems.py: change that, not this", "\tThe nine rank emblems as pixel rectangles { x, y, w, h, colour }, on a 24 x 24 grid.", "]]",
             "return {", "\tSize = %d," % N]
    total = []
    for i, (name, fn) in enumerate(ART):
        p = fn()
        p.outline()
        for (x, y), c in p.g.items():
            sheet.putpixel((i * N + x, y), tuple(c) + (255,))
        rs = rects(p.g)
        total.append(len(rs))
        lines.append("\t%s = { %s }," % (name, ", ".join("{ %d, %d, %d, %d, 0x%02X%02X%02X }" % (x, y, w, h, *c) for x, y, w, h, c in rs)))
    lines.append("}")
    os.makedirs(os.path.join(ROOT, "assets", "ui"), exist_ok=True)
    sheet.save(os.path.join(ROOT, "assets", "ui", "rank_emblems.png"))
    open(os.path.join(ROOT, "duels", "client", "RankArt.lua"), "w").write("\n".join(lines) + "\n")
    print("rectangles per emblem:", total)
    return sheet


if __name__ == "__main__":
    main()
