"""Benchmark character (v2): original anime fighter, three-quarter combat idle, native 128 x 160 pixel art.

Method (no filters, no AI image, no downscaled illustration):
  * Every body part is an organic shape: closed Catmull-Rom outlines and tapered ribbons, rasterised once
    at 4x and snapped to the native grid by coverage (>= 50% = pixel on), so silhouettes are curved, not
    polygonal, and every pixel is a full pixel.
  * Shading is quantised per part into a 6-step ramp from a form model: each part is treated as a rounded
    volume (height from its distance-to-edge), lit from the upper front-right. Parts cast a 1-2 px shadow
    down-left onto whatever is behind them, and get an interior line where they overlap another part.
  * A cluster pass removes orphan pixels so the shading reads as deliberate clusters.
  * Eyes, brows, mouth, fists, buckles and stitching are hand-placed pixel maps.
  * Selective outline: each silhouette edge takes the dark of its own ramp, softened on the lit side.

Output: assets/characters/hero_idle.png      (128 x 160, transparent, native)
        assets/characters/hero_idle_x4.png   (512 x 640, transparent, nearest-neighbour)
Run:    python tools/hero_sprite.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")
W, H, SS = 128, 160, 4

def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

# ramps: 0 outline, 1 deep, 2 shade, 3 base, 4 light, 5 shine
RAMPS = {
    "skin":    ["#3d1f1c", "#8a4c3e", "#c47d62", "#eab08f", "#f8d2b4", "#fff0e2"],
    "hair":    ["#060508", "#110f15", "#1c1a22", "#2a2732", "#45414f", "#7c7688"],
    "jacket":  ["#0a0d1a", "#141a31", "#1e2746", "#2a365d", "#3f507e", "#5d75a6"],
    "lining":  ["#43331f", "#8f7856", "#bba37c", "#dcc9a0", "#f1e5c6", "#fffaee"],
    "shirt":   ["#090e11", "#121c22", "#1b2a32", "#283c47", "#3d5665", "#5a7686"],
    "sash":    ["#28060c", "#57101b", "#861a29", "#b02838", "#d64f57", "#f08a86"],
    "brass":   ["#3a2408", "#7a5212", "#a87420", "#d4a23a", "#f0cf6e", "#fff2b8"],
    "pants":   ["#0d0c11", "#1a1921", "#272631", "#363643", "#4d4d5b", "#6a6a79"],
    "leather": ["#100907", "#22130e", "#351f17", "#4a2d22", "#674232", "#8e604c"],
    "eye":     ["#1a0d12", "#5e240c", "#a85616", "#e89a34", "#f6f2e8", "#ffffff"],
}
NAMES = list(RAMPS)
RID = {n: i for i, n in enumerate(NAMES)}
PAL = np.array([[hexc(c) for c in RAMPS[n]] for n in NAMES], dtype=np.uint8)   # [ramp, level, rgb]

LIGHT = np.array([0.55, -0.62, 0.56]); LIGHT /= np.linalg.norm(LIGHT)

# ---------------------------------------------------------------- geometry
def catmull(pts, closed=False, n=10):
    p = [np.array(q, float) for q in pts]
    if closed:
        p = [p[-1]] + p + [p[0], p[1]]
    else:
        p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    if not closed:
        out.append(p[-2])
    return np.array(out)

def hires(fn):
    im = Image.new("L", (W * SS, H * SS), 0)
    fn(ImageDraw.Draw(im))
    return np.array(im) > 0

def blob(pts):
    """closed smooth outline through pts"""
    c = (catmull(pts, closed=True) + 0.5) * SS
    return hires(lambda d: d.polygon([tuple(q) for q in c], fill=255))

def ribbon(pts, widths, round_joints=False):
    """tapered smooth stroke through pts, width interpolated per control point"""
    c = catmull(pts, n=12)
    seg = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    ctrl = np.r_[0, np.cumsum([np.hypot(*(np.array(pts[i + 1]) - pts[i])) for i in range(len(pts) - 1)])]
    wv = np.interp(seg / seg[-1] * ctrl[-1], ctrl, widths)
    tang = np.gradient(c, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-9
    nrm = np.stack([-tang[:, 1], tang[:, 0]], 1)
    left = c + nrm * wv[:, None] / 2
    right = c - nrm * wv[:, None] / 2
    poly = np.r_[left, right[::-1]]
    def f(d):
        d.polygon([tuple((q + 0.5) * SS) for q in poly], fill=255)
        if round_joints:
            for q, w in zip(pts, widths):
                r = w / 2 * SS
                x, y = (q[0] + 0.5) * SS, (q[1] + 0.5) * SS
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return hires(f)

def native(hm):
    return hm.reshape(H, SS, W, SS).mean(axis=(1, 3)) >= 0.5

def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o

def erode(m, square):
    e = m & shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1)
    if square:
        e &= shift(m, 1, 1) & shift(m, -1, -1) & shift(m, 1, -1) & shift(m, -1, 1)
    return e

def distance(m, cap):
    d = np.zeros(m.shape, float)
    cur = m.copy()
    for i in range(cap):
        cur = erode(cur, i % 2 == 1)
        if not cur.any():
            break
        d += cur
    return d + m

def box(a):
    p = np.pad(a, 1, mode="edge")
    return sum(p[1 + dy:p.shape[0] - 1 + dy, 1 + dx:p.shape[1] - 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9

# ---------------------------------------------------------------- canvas
class Sprite:
    def __init__(self):
        self.pid = np.zeros((H, W), int)        # 0 = empty
        self.rid = np.zeros((H, W), int)
        self.lvl = np.zeros((H, W), int)
        self.fixed = np.zeros((H, W), bool)     # hand-placed pixels (skip cluster pass)
        self.n = 0

    def part(self, hm, ramp, radius=4, bias=0.0, cast=1, line=1, shine=False, levels=(0.18, 0.45, 0.76, 0.92)):
        """shade one rounded part (hi-res mask hm) and lay it over what is already there"""
        m = native(hm)
        if not m.any():
            return m
        self.n += 1
        p = self.n
        # form model at 4x: rounded volume from distance to the edge
        R = radius * SS
        d = np.minimum(distance(hm, R), R) / R
        hgt = np.sqrt(np.clip(1 - (1 - d) ** 2, 0, 1)) * R
        hgt = box(box(hgt.astype(float)))
        gy, gx = np.gradient(hgt)
        nz = np.ones_like(gx)
        nrm = np.sqrt(gx * gx + gy * gy + nz)
        inten = (-gx * LIGHT[0] - gy * LIGHT[1] + LIGHT[2]) / nrm
        inten = np.where(hm, inten, 0)
        cnt = hm.reshape(H, SS, W, SS).sum(axis=(1, 3))
        nat = inten.reshape(H, SS, W, SS).sum(axis=(1, 3)) / np.maximum(cnt, 1) + bias
        lv = np.full((H, W), 3)
        lv[nat < levels[2]] = 3
        lv[nat < levels[1]] = 2
        lv[nat < levels[0]] = 1
        lv[nat >= levels[2]] = 4
        if shine:
            lv[nat >= levels[3]] = 5
        # cast shadow onto what is behind (light comes from the upper right, shadow falls down-left)
        behind = (self.pid > 0) & ~m
        sh = np.zeros_like(m)
        for k in range(1, cast + 1):
            sh |= shift(m, -k, k) | shift(m, 0, k)
        sh &= behind & ~self.fixed
        self.lvl[sh] = np.maximum(self.lvl[sh] - 1, 1)
        # interior line where this part overlaps another
        edge = m & ~(shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1))
        over = edge & (shift(behind, 1, 0) | shift(behind, -1, 0) | shift(behind, 0, 1) | shift(behind, 0, -1))
        self.pid[m] = p
        self.rid[m] = RID[ramp]
        self.lvl[m] = lv[m]
        self.fixed[m] = False
        if line is not None:
            self.lvl[over] = line
        return m

    def stamp(self, x0, y0, rows, key):
        """hand-placed pixel map; key: char -> (ramp, level)"""
        self.n += 1
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in " .":
                    continue
                r, l = key[ch]
                y, x = y0 + j, x0 + i
                self.pid[y, x] = self.pid[y, x] or self.n
                self.rid[y, x], self.lvl[y, x], self.fixed[y, x] = RID[r], l, True

    def crease(self, pts, ramp, dl=-1, hl=True, within=None):
        """fold line inside a part: darker line, lit pixel above-right of it"""
        c = catmull(pts, n=16)
        done = set()
        for x, y in c:
            x, y = int(round(x)), int(round(y))
            if (x, y) in done or not (0 <= x < W and 0 <= y < H):
                continue
            done.add((x, y))
            if self.rid[y, x] != RID[ramp] or self.pid[y, x] == 0 or self.fixed[y, x]:
                continue
            if within is not None and not within[y, x]:
                continue
            self.lvl[y, x] = min(5, max(1, self.lvl[y, x] + dl))
            self.fixed[y, x] = True
            if hl and 0 < y and x + 1 < W and self.rid[y - 1, x + 1] == RID[ramp] and not self.fixed[y - 1, x + 1]:
                self.lvl[y - 1, x + 1] = min(4, self.lvl[y - 1, x + 1] + 1)

    def px(self, pts, ramp, level):
        for x, y in pts:
            self.pid[y, x] = self.pid[y, x] or 999
            self.rid[y, x], self.lvl[y, x], self.fixed[y, x] = RID[ramp], level, True

    def clusters(self, passes=2):
        """orphan pass: a lone pixel whose 4 neighbours of the same part all agree takes their level"""
        for _ in range(passes):
            L = self.lvl
            nb = [shift(L, 1, 0), shift(L, -1, 0), shift(L, 0, 1), shift(L, 0, -1)]
            pb = [shift(self.pid, 1, 0), shift(self.pid, -1, 0), shift(self.pid, 0, 1), shift(self.pid, 0, -1)]
            same = [(p == self.pid) for p in pb]
            agree = np.ones_like(self.fixed)
            for a, b, sa in zip(nb, nb[1:] + nb[:1], same):
                agree &= sa & (a == nb[0])
            fix = (self.pid > 0) & ~self.fixed & agree & (L != nb[0]) & (L > 0)
            self.lvl[fix] = nb[0][fix]

    def render(self):
        rgb = PAL[self.rid, self.lvl]
        a = self.pid > 0
        img = np.zeros((H, W, 4), np.uint8)
        img[..., :3] = rgb
        img[..., 3] = np.where(a, 255, 0)
        # selective outline around the silhouette
        done = np.zeros((H, W), bool)
        for dx, dy, lit_side in ((-1, 0, False), (0, 1, False), (1, 0, True), (0, -1, True)):
            src = shift(a, dx, dy) & ~a & ~done        # outline pixel whose neighbour (x-dx, y-dy) is filled
            ys, xs = np.nonzero(src)
            for y, x in zip(ys, xs):
                r, l = self.rid[y - dy, x - dx], self.lvl[y - dy, x - dx]
                k = 1 if (lit_side and l >= 4) else 0
                img[y, x, :3] = PAL[r, k]
                img[y, x, 3] = 255
            done |= src
        return Image.fromarray(img, "RGBA")

# ---------------------------------------------------------------- the fighter (faces right, three-quarter view)
def build():
    s = Sprite()
    K = lambda r, l: (r, l)

    # ---- far side (behind the body) --------------------------------------------------------------
    # back jacket tail and sash tails flowing back
    s.part(blob([(56, 78), (62, 82), (58, 96), (50, 110), (44, 114), (46, 104), (50, 90)]), "jacket", radius=4, bias=-0.12)
    s.part(ribbon([(57, 79), (50, 88), (44, 99), (40, 108)], [6, 5, 4, 1]), "sash", radius=2, bias=-0.05)
    s.part(ribbon([(58, 80), (54, 92), (51, 103), (51, 113)], [5, 5, 4, 1]), "sash", radius=2, bias=-0.12)

    # far arm: sleeve, forearm reaching forward, cuff
    s.part(ribbon([(80, 45), (88, 54), (93, 60)], [11, 10, 9], True), "jacket", radius=4, bias=-0.15)
    s.part(ribbon([(93, 60), (96, 56), (98, 51)], [9, 8, 7], True), "jacket", radius=3, bias=-0.15)
    s.part(ribbon([(96, 55), (99, 51)], [9, 8]), "lining", radius=2, bias=-0.1)

    # far (lead) leg: bent knee, calf, blousing above the boot
    s.part(ribbon([(73, 86), (79, 98), (84, 111), (86, 123), (86, 134)], [17, 15, 12, 12, 10], True), "pants", radius=5, bias=-0.06)
    s.crease([(76, 96), (80, 104), (82, 109)], "pants")
    s.crease([(84, 116), (82, 122)], "pants")
    # lead boot
    s.part(blob([(81, 132), (91, 132), (91, 141), (93, 147), (101, 149), (104, 153), (103, 156), (80, 156), (80, 146)]), "leather", radius=4, shine=True)
    s.part(ribbon([(80, 133), (92, 132)], [3, 3]), "leather", radius=1, bias=0.1)          # cuff fold
    s.part(ribbon([(79, 155), (104, 155)], [2, 2]), "leather", radius=1, bias=-0.3, cast=0) # sole
    s.stamp(81, 141, ["lllllllllll", "bBBb........"],
            {"l": K("leather", 1), "b": K("brass", 2), "B": K("brass", 4)})                # strap + buckle
    s.px([(96, 149), (97, 149), (99, 150)], "leather", 5)

    # ---- near leg ---------------------------------------------------------------------------------
    s.part(ribbon([(60, 86), (57, 99), (53, 112), (49, 123), (47, 134)], [18, 15, 12, 12, 10], True), "pants", radius=5)
    s.crease([(58, 96), (55, 104), (54, 108)], "pants")
    s.crease([(52, 116), (49, 121)], "pants")
    s.crease([(46, 126), (50, 128)], "pants")
    s.part(blob([(42, 132), (52, 132), (52, 141), (55, 147), (63, 149), (65, 153), (64, 156), (40, 156), (41, 146)]), "leather", radius=4, shine=True)
    s.part(ribbon([(41, 133), (53, 133)], [3, 3]), "leather", radius=1, bias=0.1)
    s.part(ribbon([(40, 155), (65, 155)], [2, 2]), "leather", radius=1, bias=-0.3, cast=0)
    s.stamp(42, 141, ["lllllllllll", "....bBBb..."],
            {"l": K("leather", 1), "b": K("brass", 2), "B": K("brass", 4)})
    s.px([(58, 149), (59, 149), (61, 150)], "leather", 5)

    # ---- torso ------------------------------------------------------------------------------------
    s.part(blob([(54, 80), (66, 78), (78, 80), (79, 88), (66, 90), (54, 89)]), "pants", radius=4)              # hips
    s.part(blob([(63, 33), (71, 32), (78, 46), (77, 62), (74, 76), (64, 76), (60, 58), (60, 44)]), "shirt", radius=6)
    s.crease([(65, 52), (69, 54), (74, 52)], "shirt")       # pectoral line
    s.crease([(69, 56), (69, 72)], "shirt", hl=False)        # sternum / abs
    s.crease([(66, 63), (72, 63)], "shirt", hl=False)
    s.crease([(66, 69), (72, 69)], "shirt", hl=False)
    # jacket body: open front, near panel larger (three-quarter view)
    near_panel = blob([(62, 37), (55, 40), (51, 46), (52, 56), (55, 68), (56, 79), (64, 81), (66, 66), (64, 50)])
    s.part(near_panel, "jacket", radius=5)
    far_panel = blob([(74, 37), (80, 40), (83, 47), (81, 60), (78, 72), (78, 80), (73, 80), (75, 64), (76, 48)])
    s.part(far_panel, "jacket", radius=4, bias=-0.05)
    # lining along the open edges, and the turned-back lapel
    s.part(ribbon([(63, 38), (65, 50), (66, 64), (64, 80)], [3, 3, 2, 2]), "lining", radius=1, line=None)
    s.part(ribbon([(74, 38), (76, 50), (75, 64), (73, 80)], [2, 2, 2, 2]), "lining", radius=1, bias=-0.1, line=None)
    s.part(blob([(62, 38), (58, 41), (60, 50), (64, 47)]), "lining", radius=2)                                   # lapel
    s.crease([(56, 58), (58, 66), (57, 74)], "jacket")
    s.crease([(80, 52), (79, 60)], "jacket")
    s.crease([(53, 48), (56, 51)], "jacket")
    # brass chain clasp across the chest
    s.stamp(65, 56, ["bB.bB.bB", ".b.b..b."], {"b": K("brass", 2), "B": K("brass", 4)})
    # high collar
    s.part(blob([(58, 31), (63, 33), (64, 40), (59, 42), (56, 37)]), "jacket", radius=2)
    s.part(blob([(59, 32), (62, 33), (62, 38), (60, 38)]), "lining", radius=1, line=None)
    # sash + belt + pouch
    s.part(blob([(54, 73), (66, 74), (79, 72), (80, 79), (66, 81), (54, 80)]), "sash", radius=3, shine=True)
    s.crease([(57, 76), (64, 77), (72, 76)], "sash")
    s.part(blob([(55, 79), (79, 78), (79, 81), (55, 82)]), "leather", radius=1)
    s.stamp(68, 78, ["BBbb", "B..b", "bbbb"], {"b": K("brass", 2), "B": K("brass", 4)})
    s.part(blob([(54, 75), (58, 74), (60, 78), (57, 81), (53, 79)]), "sash", radius=2, bias=0.05)   # knot
    s.part(blob([(76, 80), (82, 80), (83, 88), (77, 89)]), "leather", radius=2, bias=0.05)          # pouch
    s.stamp(78, 82, ["bB"], {"b": K("brass", 2), "B": K("brass", 4)})
    s.part(ribbon([(80, 89), (80, 94), (81, 98)], [2, 2, 1]), "sash", radius=1, cast=0)               # tassel

    # ---- neck, head --------------------------------------------------------------------------------
    s.part(blob([(64, 28), (72, 28), (72, 37), (64, 38)]), "skin", radius=3, bias=-0.15)
    s.part(blob([(69, 9), (76, 12), (79, 17), (79, 22), (80, 25), (79, 27), (78, 29), (74, 32), (70, 32), (65, 30),
                 (61, 27), (59, 21), (60, 14)]), "skin", radius=5)
    s.part(blob([(59, 21), (62, 20), (63, 25), (61, 27)]), "skin", radius=1, bias=-0.15)                   # ear
    # back collar flap (far side)
    s.part(blob([(72, 31), (78, 33), (80, 40), (74, 40)]), "jacket", radius=2, bias=-0.05)

    # face (hand placed): near eye, far eye, brows, nose, mouth
    E = {"K": K("eye", 0), "k": K("hair", 1), "W": K("eye", 4), "w": K("lining", 4), "I": K("eye", 1), "i": K("eye", 2),
         "j": K("eye", 3), "h": K("eye", 5), "s": K("skin", 2), "d": K("skin", 1), "L": K("skin", 4), "m": K("sash", 1),
         "B": K("hair", 1), "b": K("hair", 2)}
    s.stamp(63, 21, ["kKKKKKK",
                     ".WWIhIK",
                     ".wWiIiK",
                     "..sjjs."], E)        # near eye
    s.stamp(74, 21, ["KKKK",
                     "IhIK",
                     "iij.",
                     "ss.."], E)          # far eye (foreshortened)
    s.stamp(62, 18, ["bb.....",
                     ".BBBBBB",
                     "......B"], E)       # near brow, low and determined at the inner end
    s.stamp(74, 18, ["BBBb"], E)          # far brow
    s.stamp(78, 25, ["s"], E)             # nose shadow
    s.stamp(77, 24, ["L"], E)
    s.stamp(72, 29, ["dmm"], E)           # mouth: closed, firm, near corner lifted
    s.stamp(72, 28, ["s"], E)
    s.stamp(65, 26, ["L"], E)             # cheek light

    # ---- near arm (in front): sleeve rolled to the elbow, wrapped forearm, guard up ------------------
    s.part(ribbon([(55, 45), (53, 55), (53, 64)], [12, 11, 10], True), "jacket", radius=5)
    s.crease([(51, 50), (52, 57)], "jacket")
    s.part(ribbon([(53, 65), (58, 62), (62, 58)], [10, 9, 8], True), "jacket", radius=4)                   # forearm sleeve
    s.crease([(54, 63), (57, 65)], "jacket")                                                                 # elbow fold
    s.part(ribbon([(60, 60), (63, 57)], [9, 8]), "lining", radius=2)                                         # cuff
    s.part(ribbon([(62, 58), (65, 55)], [7, 6]), "skin", radius=2, bias=-0.05)                               # wrist
    s.crease([(63, 59), (64, 56)], "skin", hl=False)                                                         # wrap edge

    # fists: fingerless leather gloves, brass knuckle plate, bare fingers (knuckles toward the opponent)
    F = {"D": K("leather", 1), "g": K("leather", 2), "G": K("leather", 3), "H": K("leather", 4),
         "m": K("brass", 2), "M": K("brass", 4), "S": K("skin", 3), "s": K("skin", 2), "L": K("skin", 4), "k": K("skin", 1)}
    fist = [".gGGHHmLL.",
            "ggGGGHMSLS",
            "DgGGGHmkkk",
            "DggGGGMSLS",
            "DggGGGmkkk",
            "DDggGGmSLS",
            ".DDggGmsss",
            "..DDDDDkk."]
    s.stamp(95, 45, fist, F)     # far fist, reaching forward
    s.stamp(63, 50, fist, F)     # near fist, guarding the chin

    # ---- hair: layered crest swept up and back, back locks falling to the nape, fringe ------------
    s.part(ribbon([(60, 22), (55, 27), (53, 33), (54, 37)], [10, 7, 4, 1]), "hair", radius=3, line=0, bias=-0.1)   # nape
    s.part(ribbon([(59, 15), (51, 18), (47, 23), (46, 28)], [11, 8, 5, 1.5]), "hair", radius=3, line=0, bias=-0.05)
    s.part(ribbon([(61, 9), (52, 8), (46, 11), (43, 15)], [10, 8, 5, 1.5]), "hair", radius=3, line=0)
    s.part(blob([(58, 22), (56, 14), (60, 7), (67, 4), (76, 4), (82, 8), (84, 13), (80, 15), (73, 12), (65, 13), (62, 18), (61, 25)]),
           "hair", radius=5, line=0, shine=True)
    s.part(ribbon([(67, 9), (61, 5), (54, 5)], [8, 6, 1]), "hair", radius=3, line=0, shine=True)        # crown locks, up and back
    s.part(ribbon([(73, 8), (69, 4), (63, 3)], [8, 5, 1]), "hair", radius=3, line=0, shine=True)
    s.part(ribbon([(79, 9), (77, 4), (73, 3)], [6, 4, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(76, 9), (82, 9), (87, 12), (89, 16)], [6, 5, 3, 1]), "hair", radius=2, line=0, shine=True)            # forward lock
    s.part(ribbon([(61, 13), (59, 21), (60, 29)], [7, 5, 1]), "hair", radius=2, line=0)                                     # side lock
    s.part(ribbon([(65, 11), (65, 16), (63, 20)], [6, 5, 1]), "hair", radius=2, line=0, shine=True)                         # fringe
    s.part(ribbon([(70, 10), (72, 15), (71, 20)], [7, 5, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(75, 10), (78, 14), (80, 19)], [6, 4, 1]), "hair", radius=2, line=0, shine=True)
    # highlight band: a broken ring of light across the locks (anime "halo" sheen)
    for a in ([(58, 10), (61, 8), (64, 8)], [(67, 7), (70, 6), (73, 7)], [(76, 7), (79, 8), (81, 10)], [(48, 13), (51, 12)], [(49, 19), (52, 18)]):
        s.crease(a, "hair", dl=+2, hl=False)

    s.clusters()
    return s.render()

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    img = build()
    img.save(os.path.join(OUT, "hero_idle.png"))
    img.resize((W * 4, H * 4), Image.NEAREST).save(os.path.join(OUT, "hero_idle_x4.png"))
    a = np.array(img)
    print("hero_idle.png", img.size, "colours:", len({tuple(c) for c in a.reshape(-1, 4) if c[3]}),
          "bbox:", img.getbbox())
