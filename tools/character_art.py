"""Generate the layered hi-res character art (paper doll) for Rift Ascension.

Style follows the "Sera" key art: tall anime proportions, big detailed eyes, layered hair locks,
long coats with gold trim, strapped boots, fingerless gloves, dark outlines and 4-tone shading.

Every body part, outfit, hairstyle, accessory and weapon is drawn for all 16 poses (the pose
angles come from src/shared/Sprites.lua, re-solved for the taller body) and packed into atlas PNGs.
Recolourable layers are greyscale: the game tints them with ImageColor3.

Everything is drawn at 2x (a frame is 128 x 200 px, the hero is about 190 px tall). Head layers (face,
eyes, hair, head accessories) are the same in every pose, so they are drawn once on a head canvas and
the game moves them with the head. Every piece is cropped to its pixels and shelf-packed into 1024 atlases.

Output:
  assets/characters/atlas_1.png ... atlas_N.png   (upload these to Roblox)
  assets/characters/preview.png                    (sample characters, for checking)
  src/shared/CharArtMap.lua                        (layer -> atlas/position lookup)

Run:  python tools/character_art.py
"""
import math
import os
import re
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")
FW, FH = 64, 100               # model units (body geometry); output pixels are SC times this
SC = 2
HCW, HCH = 64, 80              # head canvas (model units), head centre at (32, 24)
ATLAS = 1024
CUR = [FW * SC, FH * SC]       # size of the canvas being drawn (pixels)
GROUND = 95
HS = 1.15                      # head scale (anime proportions)

# ---------------------------------------------------------------- poses (angles read from Sprites.lua)
def load_poses():
    src = open(os.path.join(ROOT, "src", "shared", "Sprites.lua"), encoding="utf-8").read()
    poses, order = {}, []
    for m in re.finditer(r"^\t(\w+) = P\((.*)\),$", src, re.M):
        n = [int(v) for v in re.findall(r"-?\d+", m.group(2))]
        lj = lambda i: ((n[2 + i], n[3 + i]), (n[4 + i], n[5 + i]))
        poses[m.group(1)] = dict(dx=n[0], dy=n[1], fa=lj(0), ba=lj(4), fl=lj(8), bl=lj(12))
        order.append(m.group(1))
    assert len(order) == 16, order
    return poses, order

POSES, ORDER = load_poses()

def ik(o, t, a, b, hint, prefer):
    """Two-bone IK from o to t (lengths a, b). The joint bends to the side of `hint` (old joint)."""
    t = (min(max(t[0], 3), FW - 3), min(max(t[1], 3), FH - 3))
    dx, dy = t[0] - o[0], t[1] - o[1]
    d = math.hypot(dx, dy) or 1
    ux, uy = dx / d, dy / d
    d = min(max(d, abs(a - b) + 1), a + b - 0.3)
    cosA = (a * a + d * d - b * b) / (2 * a * d)
    A = math.acos(max(-1, min(1, cosA)))
    cands = []
    for s in (1, -1):
        c, sn = math.cos(A * s), math.sin(A * s)
        cands.append((o[0] + (ux * c - uy * sn) * a, o[1] + (ux * sn + uy * c) * a))
    cross = lambda p: dx * (p[1] - o[1]) - dy * (p[0] - o[0])
    hc = dx * hint[1] - dy * hint[0]
    if abs(hc) < 0.5:
        j = max(cands, key=prefer)
    else:
        j = cands[0] if (cross(cands[0]) > 0) == (hc > 0) else cands[1]
    return j, (o[0] + ux * d, o[1] + uy * d)

class Skel:
    def __init__(self, p):
        bx, by = p["dx"] * 2.5, p["dy"] * 3
        self.bx, self.by = bx, by
        self.H = (31 + bx, 14 + by)                       # head centre
        self.neck = (31 + bx, 24 + by)
        self.sh = {"fa": (35 + bx, 27 + by), "ba": (26 + bx, 27 + by)}
        self.hip = {"fl": (33 + bx, 51 + by), "bl": (29 + bx, 51 + by)}
        self.L = {}
        for k in ("fa", "ba"):
            o = self.sh[k]
            j, e = p[k]
            n = math.hypot(*e) or 1
            reach = min(n * 5.4, 29)
            t = (o[0] + e[0] / n * reach, o[1] + e[1] / n * reach)
            self.L[k] = (o,) + ik(o, t, 15, 14.5, j, lambda q: q[1] - q[0] * 0.3)
        for k in ("fl", "bl"):
            o = self.hip[k]
            j, e = p[k]
            row = 17 + p["dy"] + e[1]
            t = (o[0] + e[0] * 3.2, GROUND - (25 - row) * 5)
            self.L[k] = (o,) + ik(o, t, 23, 22, j, lambda q: q[0])

    def h(self, x, y):
        """head-local -> frame coords"""
        return (self.H[0] + x * HS, self.H[1] + y * HS)

    def hp(self, pts):
        return [self.h(x, y) for x, y in pts]

    def b(self, x, y):
        """body-local (rest pose frame coords) -> frame coords"""
        return (x + self.bx, y + self.by)

    def bp(self, pts):
        return [self.b(x, y) for x, y in pts]

class HeadSkel:
    """Head canvas: the head centre sits at (32, 24); b() maps rest-pose body coords onto it."""
    H = (32, 24)
    def h(self, x, y):
        return (32 + x * HS, 24 + y * HS)
    def hp(self, pts):
        return [self.h(x, y) for x, y in pts]
    def b(self, x, y):
        return (x + 1, y + 10)
    def bp(self, pts):
        return [self.b(x, y) for x, y in pts]

# ---------------------------------------------------------------- raster helpers
class SD:
    """ImageDraw that takes model units and draws at SC x."""
    def __init__(self, d):
        self.d = d
    def _p(self, xy):
        out = []
        for v in xy:
            if isinstance(v, (tuple, list)):
                out.append((v[0] * SC, v[1] * SC))
            else:
                out.append(v * SC)
        return out
    def line(self, xy, fill=None, width=1):
        self.d.line(self._p(xy), fill=fill, width=max(1, round(width * SC)))
    def polygon(self, xy, fill=None):
        self.d.polygon(self._p(xy), fill=fill)
    def ellipse(self, box, fill=None, outline=None, width=1):
        self.d.ellipse(self._p(box), fill=fill, outline=outline, width=max(1, round(width * SC)))
    def rectangle(self, box, fill=None):
        self.d.rectangle(self._p(box), fill=fill)
    def rounded_rectangle(self, box, radius=0, fill=None):
        self.d.rounded_rectangle(self._p(box), radius=radius * SC, fill=fill)
    def point(self, xy, fill=None):
        for (x, y) in xy:
            self.d.rectangle([x * SC, y * SC, x * SC + SC - 1, y * SC + SC - 1], fill=fill)
    def chord(self, box, start, end, fill=None):
        self.d.chord(self._p(box), start, end, fill=fill)
    def arc(self, box, start, end, fill=None, width=1):
        self.d.arc(self._p(box), start, end, fill=fill, width=max(1, round(width * SC)))

def blank():
    return Image.new("L", tuple(CUR), 0)

def canvas():
    return Image.new("RGBA", tuple(CUR), (0, 0, 0, 0))

def shape(fn):
    im = blank()
    fn(SD(ImageDraw.Draw(im)))
    return np.array(im) > 0

def seg(d, a, b, w):
    d.line([a, b], fill=255, width=max(1, int(round(w))))
    r = w / 2
    for (x, y) in (a, b):
        d.ellipse([x - r + 0.5, y - r + 0.5, x + r - 0.5, y + r - 0.5], fill=255)

def taper(d, a, b, w0, w1):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy) or 1
    nx, ny = -dy / n, dx / n
    poly(d, [(a[0] + nx * w0 / 2, a[1] + ny * w0 / 2), (b[0] + nx * w1 / 2, b[1] + ny * w1 / 2),
             (b[0] - nx * w1 / 2, b[1] - ny * w1 / 2), (a[0] - nx * w0 / 2, a[1] - ny * w0 / 2)])
    for (x, y), w in ((a, w0), (b, w1)):
        r = w / 2
        d.ellipse([x - r + 0.5, y - r + 0.5, x + r - 0.5, y + r - 0.5], fill=255)

def poly(d, pts):
    d.polygon([(x, y) for x, y in pts], fill=255)

def ell(d, cx, cy, rx, ry):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)

def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o

def dilate(m, n=1):
    for _ in range(n):
        m = m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
    return m

OUTLINE = np.array([22, 16, 34], dtype=float)
GREY = (225, 225, 225)

class Layer:
    """RGBA canvas built from shaded parts. Light comes from the front-top (facing right)."""
    def __init__(self):
        self.rgb = np.zeros((CUR[1], CUR[0], 3))
        self.a = np.zeros((CUR[1], CUR[0]), dtype=bool)
        self.lines = np.zeros((CUR[1], CUR[0]), dtype=bool)

    def part(self, m, color=GREY, tone=1.0, shade=True, line=True):
        m = m & True
        if not m.any():
            return
        col = np.array(color, dtype=float) * tone
        px = np.zeros((CUR[1], CUR[0], 3)) + col
        if shade:
            def inner(n, dx, dy):
                r = m.copy()
                for i in range(1, n + 1):
                    r &= shift(m, dx * i, dy * i)
                return r
            deep = m & ~inner(1, 1, 0)                     # back edge
            band = m & ~inner(4, 1, 0)                     # back side shadow
            mid = m & ~inner(7, 1, 0) & ~band              # soft transition
            bottom = m & ~inner(2, 0, -1)
            top = m & ~inner(2, 0, 1)
            front = m & ~inner(2, -1, 0)
            px[mid] = col * 0.87
            px[band | bottom] = col * 0.72
            px[deep] = col * 0.55
            px[(top | front) & ~band & ~mid] = np.minimum(col * 1.14, 255)
        edge = m & ~(shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1))
        if line:
            self.lines |= edge & self.a
        self.lines[m & ~edge] = False
        self.rgb[m] = px[m]
        self.a |= m

    def detail(self, m, color):
        m = m & self.a
        self.rgb[m] = color

    def shade_line(self, m, f=0.6):
        m = m & self.a
        self.rgb[m] = self.rgb[m] * f

    def image(self, outline=True, line_f=0.5):
        rgb, a = self.rgb.copy(), self.a.copy()
        rgb[self.lines & a] = rgb[self.lines & a] * line_f
        if outline:
            ring = dilate(a) & ~a
            rgb[ring] = OUTLINE
            a = a | ring
        img = np.zeros((CUR[1], CUR[0], 4), dtype=np.uint8)
        img[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        img[..., 3] = np.where(a, 255, 0)
        return Image.fromarray(img, "RGBA")

# ---------------------------------------------------------------- body masks
def arm_mask(k, which, upper=True, lower=True, th=1.0, cuff=0):
    o, j, e = k.L[which]
    def f(d):
        if upper:
            taper(d, o, j, 5.6 * th, 4.8 * th)
        if lower:
            taper(d, j, e, 4.8 * th, (4.0 + cuff) * th)
    return shape(f)

def hand_mask(k, which, r=2.1):
    _, j, e = k.L[which]
    dx, dy = e[0] - j[0], e[1] - j[1]
    n = math.hypot(dx, dy) or 1
    c = (e[0] + dx / n * 2, e[1] + dy / n * 2)
    return shape(lambda d: ell(d, c[0], c[1], r, r + 0.3))

def leg_mask(k, which, th=1.0):
    o, j, e = k.L[which]
    def f(d):
        taper(d, (o[0], o[1] - 2), j, 8 * th, 6.2 * th)
        taper(d, j, e, 6.2 * th, 4.6 * th)
    return shape(f)

def foot_mask(k, which):
    _, _, e = k.L[which]
    return shape(lambda d: d.rounded_rectangle([e[0] - 3, e[1] - 1, e[0] + 6, e[1] + 3], radius=2, fill=255))

def boot_mask(k, which):
    _, j, e = k.L[which]
    knee = (j[0] + (e[0] - j[0]) * 0.1, j[1] + (e[1] - j[1]) * 0.1)
    def f(d):
        taper(d, knee, e, 7.6, 6)
        d.rounded_rectangle([e[0] - 3.5, e[1] - 2, e[0] + 6.5, e[1] + 3], radius=2, fill=255)
    return shape(f) | foot_mask(k, which)

TORSO = [(24, 25), (38, 25), (40, 29), (38.5, 38), (37, 44), (37.5, 52), (25, 52), (25.5, 44), (24, 38), (22.5, 29)]

def torso_mask(k, grow=0):
    pts = TORSO
    if grow:
        cx = 31
        pts = [(cx + (x - cx) * (1 + grow), y) for x, y in pts]
    return shape(lambda d: poly(d, k.bp(pts)))

def head_mask(k):
    def f(d):
        cx, cy = k.h(-0.5, -1)
        ell(d, cx, cy, 7, 7.5)
        poly(d, k.hp([(-6.5, 1), (6.8, -1), (6.6, 4), (5, 8), (2.5, 9.5), (-1, 8.5), (-5, 5)]))
    return shape(f)

def neck_mask(k):
    return shape(lambda d: d.rectangle([*k.h(-2, 5), *k.h(2.5, 12)], fill=255))

# ---------------------------------------------------------------- skin + body clothing
def L_skin(k):
    L = Layer()
    L.part(arm_mask(k, "ba") | hand_mask(k, "ba"), tone=0.74)
    L.part(neck_mask(k), tone=0.82)
    L.part(torso_mask(k))
    L.part(head_mask(k))
    L.shade_line(shape(lambda d: d.rectangle([*k.h(-1.8, 9.6), *k.h(2.4, 11)], fill=255)), 0.72)   # shadow under the jaw
    L.shade_line(shape(lambda d: d.rectangle([*k.h(-4, 1), *k.h(-3, 3)], fill=255)), 0.75)      # ear
    return L.image()

def L_armF(k):
    L = Layer()
    L.part(arm_mask(k, "fa") | hand_mask(k, "fa"))
    return L.image()

def L_legs(k):
    """pants + the fitted undershirt (Outfit2)"""
    L = Layer()
    L.part(leg_mask(k, "bl"), tone=0.74)
    L.part(leg_mask(k, "fl"))
    L.part(torso_mask(k))
    L.part(shape(lambda d: d.rectangle([*k.b(25, 46), *k.b(37.5, 54)], fill=255)))
    L.shade_line(shape(lambda d: d.line([k.b(31, 54), k.b(31, 50)], fill=255)), 0.7)
    return L.image()

def L_boots(k):
    L = Layer()
    for which, tone in (("bl", 0.74), ("fl", 1.0)):
        m = boot_mask(k, which)
        L.part(m, tone=tone)
        _, j, e = k.L[which]
        top = (j[0] + (e[0] - j[0]) * 0.12, j[1] + (e[1] - j[1]) * 0.12)
        mid = (j[0] + (e[0] - j[0]) * 0.55, j[1] + (e[1] - j[1]) * 0.55)
        L.part(shape(lambda d: seg(d, (top[0] - 1, top[1]), (top[0] + 1, top[1] + 1), 8.4)), tone=tone * 0.92)  # folded cuff
        L.shade_line(shape(lambda d: d.line([(mid[0] - 4, mid[1]), (mid[0] + 4, mid[1])], fill=255)), 0.55)   # strap
        L.detail(shape(lambda d: d.point([(round(mid[0]) + 2, round(mid[1]))], fill=255)), (255, 255, 255))   # buckle
        L.shade_line(shape(lambda d: d.line([(e[0] - 3, e[1] + 2), (e[0] + 6, e[1] + 2)], fill=255)), 0.5)     # sole
    return L.image()

def L_belt(k):
    L = Layer()
    L.part(shape(lambda d: poly(d, k.bp([(24.5, 45), (38, 44), (38, 47), (24.5, 48)]))), shade=False)
    L.part(shape(lambda d: seg(d, k.b(26, 27), k.b(37, 44), 2.2)), tone=0.9)                       # chest strap
    L.part(shape(lambda d: d.rounded_rectangle([*k.b(24, 46), *k.b(29, 52)], radius=1, fill=255)), tone=0.95)   # pouch
    L.detail(shape(lambda d: d.rectangle([*k.b(33, 45), *k.b(35, 47)], fill=255)), (255, 240, 200))           # buckle
    L.detail(shape(lambda d: d.point([k.b(26.5, 48)], fill=255)), (255, 240, 200))
    return L.image()

# ---------------------------------------------------------------- outfits (Top = body, Trim = gold edging, Sleeve/Cuff = front arm)
GOLD = (236, 184, 74)
RUNE = (110, 235, 240)

def coat_body(k, style):
    if style == "Robe":       # long coat, open at the front, split tails, hood at the neck
        return [(22, 26), (40, 26), (41.5, 31), (39, 40), (38.5, 50), (44, 76), (40, 77), (35, 54), (28, 54), (22, 77), (16, 75), (23.5, 50), (23, 40), (21, 31)]
    if style == "Jacket":
        return [(22.5, 26), (39.5, 26), (41, 31), (39, 40), (39, 55), (34, 56), (33, 30), (29.5, 31), (29, 56), (23.5, 55), (23.5, 40), (21.5, 31)]
    if style == "Gi":
        return [(22.5, 26), (39.5, 26), (41, 31), (39, 41), (39.5, 58), (23, 58), (23.5, 41), (21.5, 31)]
    if style == "Vest":
        return [(23.5, 27), (38.5, 27), (39.5, 31), (38.5, 41), (38.5, 50), (34, 51), (33, 30), (30, 31), (29, 51), (24.5, 50), (24, 41), (22.5, 31)]
    return [(23.5, 25.5), (38.5, 25.5), (40, 29), (38.5, 38), (37, 44), (37.5, 52), (25, 52), (25.5, 44), (24, 38), (22.5, 29)]

SLEEVE = {"Gi": (True, False, 1.3, 0.6), "Jacket": (True, True, 1.15, 0.3), "Robe": (True, True, 1.3, 1.4),
          "Vest": (False, False, 1, 0), "Bodysuit": (True, True, 1.03, 0)}

def L_top(style):
    def build(k):
        L = Layer()
        up, low, th, cuff = SLEEVE[style]
        if up or low:
            L.part(arm_mask(k, "ba", up, low, th, cuff), tone=0.72)
        if style == "Robe":    # hood bunched behind the neck
            L.part(shape(lambda d: ell(d, *k.b(25.5, 25), 5, 4)), tone=0.8)
        L.part(shape(lambda d: poly(d, k.bp(coat_body(k, style)))))
        if style == "Gi":      # crossed wrap collar
            L.shade_line(shape(lambda d: d.line([k.b(27, 26), k.b(36, 40)], fill=255)), 0.6)
            L.shade_line(shape(lambda d: d.line([k.b(35, 26), k.b(31, 36)], fill=255)), 0.75)
        if style == "Bodysuit":
            L.part(shape(lambda d: d.chord([*k.b(19, 23), *k.b(31, 33)], 180, 360, fill=255)), tone=0.85)   # back shoulder plate
        if style == "Robe":    # fold lines in the tails
            L.shade_line(shape(lambda d: d.line([k.b(22, 58), k.b(20, 74)], fill=255)), 0.72)
            L.shade_line(shape(lambda d: d.line([k.b(39.5, 58), k.b(41, 74)], fill=255)), 0.72)
        return L.image()
    return build

def L_trim(style):
    def build(k):
        im = canvas()
        d = SD(ImageDraw.Draw(im))
        G, R = GOLD + (255,), RUNE + (255,)
        if style == "Robe":
            for a, b in [((34, 30), (34, 54)), ((29.5, 31), (29, 54)), ((35, 54), (40, 76)), ((28, 54), (22, 76)),
                         ((16, 75), (22, 77)), ((40, 77), (44, 76))]:
                d.line([k.b(*a), k.b(*b)], fill=G, width=1)
            for a, b in [((33, 30), (33, 54)), ((30.5, 31), (30, 54))]:   # open front edge shows the lining
                d.line([k.b(*a), k.b(*b)], fill=(150, 110, 60, 255), width=1)
            cx, cy = k.b(21.5, 64)          # rune on the tail
            d.ellipse([cx - 1.5, cy - 4, cx + 1.5, cy - 1], outline=R)
            d.line([(cx, cy - 1), (cx, cy + 4)], fill=R)
            d.line([(cx - 2, cy + 1), (cx + 2, cy + 1)], fill=R)
            for (x, y) in [(40, 66), (38, 72), (21, 72)]:   # small embroidered crosses
                px, py = k.b(x, y)
                d.line([(px - 1, py), (px + 1, py)], fill=G)
                d.line([(px, py - 1), (px, py + 1)], fill=G)
        elif style == "Jacket":
            d.line([k.b(34, 31), k.b(34, 55)], fill=G)
            d.line([k.b(29, 32), k.b(29, 55)], fill=G)
            d.line([k.b(23.5, 55), k.b(29, 56)], fill=G)
            d.line([k.b(34, 56), k.b(39, 55)], fill=G)
        elif style == "Vest":
            d.line([k.b(33.5, 30), k.b(34, 50)], fill=G)
            d.line([k.b(29.5, 31), k.b(29, 50)], fill=G)
        elif style == "Bodysuit":
            d.line([k.b(24, 38), k.b(38, 38)], fill=R)
            d.line([k.b(31, 38), k.b(31, 51)], fill=R)
        elif style == "Gi":
            d.line([k.b(23, 57), k.b(39.5, 57)], fill=(240, 236, 225, 255))
        return im
    return build

def L_sleeveF(style):
    def build(k):
        L = Layer()
        up, low, th, cuff = SLEEVE[style]
        if up or low:
            L.part(arm_mask(k, "fa", up, low, th, cuff))
            if style == "Bodysuit":
                o = k.L["fa"][0]
                L.part(shape(lambda d: d.chord([o[0] - 6, o[1] - 5, o[0] + 6, o[1] + 6], 180, 360, fill=255)), tone=1.05)
        return L.image()
    return build

def L_cuff(style):
    def build(k):
        im = canvas()
        up, low, th, cuff = SLEEVE[style]
        if not low or style == "Bodysuit":
            return im
        d = SD(ImageDraw.Draw(im))
        _, j, e = k.L["fa"]
        dx, dy = e[0] - j[0], e[1] - j[1]
        n = math.hypot(dx, dy) or 1
        nx, ny = -dy / n, dx / n
        w = (4.0 + cuff) * th / 2 + 0.5
        c = (e[0] - dx / n * 1.5, e[1] - dy / n * 1.5)
        d.line([(c[0] + nx * w, c[1] + ny * w), (c[0] - nx * w, c[1] - ny * w)], fill=GOLD + (255,), width=2)
        return im
    return build

def L_gloves(k):
    """fingerless gloves + forearm wraps"""
    L = Layer()
    for which, tone in (("ba", 0.74), ("fa", 1.0)):
        _, j, e = k.L[which]
        mid = (j[0] + (e[0] - j[0]) * 0.55, j[1] + (e[1] - j[1]) * 0.55)
        L.part(shape(lambda d: taper(d, mid, e, 4.6, 4.2)) | hand_mask(k, which, 2.3), tone=tone)
        L.shade_line(shape(lambda d: d.line([((mid[0] + e[0]) / 2 - 2, (mid[1] + e[1]) / 2), ((mid[0] + e[0]) / 2 + 2, (mid[1] + e[1]) / 2)], fill=255)), 0.6)
    return L.image()

METAL = (214, 222, 236)
WOOD = (120, 78, 44)

def L_gauntlet(k):
    L = Layer()
    _, j, e = k.L["fa"]
    mid = (j[0] + (e[0] - j[0]) * 0.3, j[1] + (e[1] - j[1]) * 0.3)
    L.part(shape(lambda d: taper(d, mid, e, 6.4, 6)), METAL)
    L.part(hand_mask(k, "fa", 3.2), METAL)
    L.detail(shape(lambda d: d.line([mid, e], fill=255)), (255, 255, 255))
    return L.image()

def weapon(kind):
    def build(k):
        L = Layer()
        _, j, e = k.L["fa"]
        dx, dy = e[0] - j[0], e[1] - j[1]
        n = math.hypot(dx, dy) or 1
        ux, uy = dx / n, dy / n
        h = (e[0] + ux * 2, e[1] + uy * 2)
        at = lambda t, bend=0: (h[0] + ux * t - uy * bend, h[1] + uy * t + ux * bend)
        if kind == "Sword":   # curved sabre like the key art
            L.part(shape(lambda d: seg(d, at(-3), at(2), 2.2)), WOOD)
            L.part(shape(lambda d: seg(d, at(2, -3.5), at(2, 3.5), 2)), GOLD)
            blade = [at(3, -1.2), at(12, -1.8), at(20, -0.2), at(25, 2.5), at(19, 1.4), at(11, 0.9), at(3, 1.2)]
            L.part(shape(lambda d: poly(d, blade)), METAL)
            L.detail(shape(lambda d: d.line([at(4, -0.6), at(12, -1), at(19, 0)], fill=255)), (255, 255, 255))
        else:
            L.part(shape(lambda d: seg(d, at(-14), at(18), 2.4)), WOOD)
            L.part(shape(lambda d: seg(d, at(-1), at(1), 3.2)), GOLD)
            if kind == "Spear":
                tip = [at(18, -2.6), at(26), at(18, 2.6)]
                L.part(shape(lambda d: poly(d, tip)), METAL)
            else:
                g = at(20)
                L.part(shape(lambda d: ell(d, g[0], g[1], 3.2, 3.2)), (120, 230, 255))
                L.detail(shape(lambda d: d.point([(round(g[0]) - 1, round(g[1]) - 1)], fill=255)), (255, 255, 255))
        return L.image()
    return build

# ---------------------------------------------------------------- face (drawn in output pixels on the head canvas)
# Near eye on the left (7 x 9 px), far eye at the face edge. Iris is drawn first (tinted), then the face
# layer on top: lashes, whites, catch lights, brows, nose and mouth.
WHITE = (255, 255, 255, 255)
LASH = (26, 16, 34, 255)
BROW = (84, 60, 62, 255)
TOP = {"Round": 0, "Sharp": 2, "Sleepy": 3, "Determined": 1}

def eyes(k):
    x, y = k.h(0.6, -0.2)
    return round(x * SC), round(y * SC)

def L_face(shape_name, blink=False):
    def build(k):
        im = canvas()
        d = ImageDraw.Draw(im)
        x, y = eyes(k)
        F = x + 10
        if blink:
            d.arc([x - 1, y + 1, x + 7, y + 10], 20, 160, fill=LASH, width=2)
            d.line([(F - 1, y + 6), (F + 3, y + 6)], fill=LASH, width=1)
        else:
            t = TOP[shape_name]
            d.line([(x, y + t + 2), (x, y + 10)], fill=WHITE)                 # whites at the corners
            d.line([(x + 6, y + t + 2), (x + 6, y + 10)], fill=WHITE)
            d.line([(F, y + t + 2), (F, y + 10)], fill=WHITE)
            # thick upper lash with an outer flick, thin lower lash
            d.line([(x - 1, y + t + 2), (x + 1, y + t + 1), (x + 5, y + t + 1), (x + 7, y + t + 2)], fill=LASH, width=2)
            d.line([(x - 3, y + t + 4), (x - 1, y + t + 2)], fill=LASH, width=1)
            d.line([(F - 1, y + t + 2), (F + 3, y + t + 1)], fill=LASH, width=2)
            if shape_name == "Sharp":
                d.line([(x + 4, y + t), (x + 7, y + t - 1)], fill=LASH)
            if shape_name == "Sleepy":
                d.line([(x, y + t + 3), (x + 6, y + t + 3)], fill=(60, 40, 50, 255))
            d.line([(x + 1, y + 11), (x + 5, y + 11)], fill=(160, 100, 110, 255))
            # catch lights (white, so they sit above the tinted iris)
            d.rectangle([x + 1, y + t + 3, x + 2, y + t + 4], fill=WHITE)
            d.point([(x + 4, y + 9)], fill=WHITE)
            d.point([(F + 1, y + t + 3)], fill=WHITE)
            if shape_name == "Determined":
                d.line([(x - 1, y - 5), (x + 6, y - 2)], fill=BROW, width=2)
                d.line([(F, y - 2), (F + 3, y - 4)], fill=BROW, width=2)
            elif shape_name == "Sleepy":
                d.line([(x - 1, y - 2), (x + 6, y - 2)], fill=BROW)
                d.line([(F, y - 2), (F + 3, y - 2)], fill=BROW)
            elif shape_name == "Sharp":
                d.line([(x - 1, y - 2), (x + 6, y - 4)], fill=BROW)
                d.line([(F, y - 4), (F + 3, y - 4)], fill=BROW)
            else:
                d.line([(x - 1, y - 3), (x + 2, y - 4), (x + 6, y - 3)], fill=BROW)
                d.line([(F, y - 3), (F + 3, y - 4)], fill=BROW)
        d.line([(x + 15, y + 11), (x + 15, y + 12)], fill=(205, 140, 120, 255))        # nose
        d.line([(x + 9, y + 16), (x + 11, y + 16)], fill=(150, 70, 80, 255))          # mouth
        d.point([(x + 10, y + 17)], fill=(200, 120, 120, 255))
        return im
    return build

def L_iris(shape_name):
    def build(k):
        im = canvas()
        d = ImageDraw.Draw(im)
        x, y = eyes(k)
        t = TOP[shape_name]
        F = x + 10
        d.rectangle([x + 1, y + t + 2, x + 5, y + 10], fill=(240, 240, 240, 255))      # light bottom
        d.rectangle([x + 1, y + t + 2, x + 5, y + 8], fill=(185, 185, 185, 255))
        d.rectangle([x + 1, y + t + 2, x + 5, y + t + 3], fill=(105, 105, 105, 255))  # shadow under the lash
        d.rectangle([x + 2, y + t + 3, x + 4, y + 7], fill=(28, 28, 36, 255))        # pupil
        d.rectangle([F + 1, y + t + 2, F + 2, y + 10], fill=(200, 200, 200, 255))
        d.rectangle([F + 1, y + t + 2, F + 2, y + t + 3], fill=(105, 105, 105, 255))
        return im
    return build

MARK = (225, 30, 70, 255)

def L_mark(name):
    def build(k):
        im = canvas()
        d = ImageDraw.Draw(im)
        x, y = eyes(k)
        if name == "Scar":
            d.line([(x - 2, y - 6), (x + 4, y + 16)], fill=(175, 85, 85, 255), width=2)
        elif name == "Freckles":
            for p in [(x, y + 13), (x + 3, y + 12), (x + 2, y + 15), (x + 12, y + 13), (x + 5, y + 14)]:
                d.point([p], fill=(175, 105, 75, 255))
        elif name == "War Paint":
            d.rectangle([x - 1, y + 12, x + 6, y + 13], fill=MARK)
            d.rectangle([x - 1, y + 15, x + 6, y + 16], fill=MARK)
            d.rectangle([x + 11, y + 12, x + 13, y + 13], fill=MARK)
        elif name == "Blush":
            for dx in (0, 2, 4):
                d.line([(x + dx, y + 13), (x + dx + 1, y + 12)], fill=(240, 120, 140, 255))
            d.line([(F2 := x + 12, y + 13), (F2 + 1, y + 12)], fill=(240, 120, 140, 255))
        elif name == "Bandage":
            d.rectangle([x - 3, y + 11, x + 7, y + 16], fill=(242, 236, 222, 255))
            d.line([(x - 3, y + 13), (x + 7, y + 14)], fill=(205, 195, 175, 255))
            d.rectangle([x - 4, y + 10, x + 8, y + 17], outline=(120, 100, 90, 255))
        elif name == "Bloodline":
            d.rectangle([x, y + 12, x + 6, y + 13], fill=MARK)
            d.rectangle([x + 2, y + 14, x + 3, y + 15], fill=MARK)
        return im
    return build

# ---------------------------------------------------------------- hair: each lock is its own shaded part, so locks read as strands
FACE_WINDOW = [(-3.2, -2.5), (9, -4), (9, 12), (-3.2, 12)]
CAP = ("ell", -0.8, -2.6, 8.6, 8.4)

BANGS = [[(-5, -9), (-1, -10), (-2.4, -1), (-4, 1)], [(-2, -9.5), (2, -10), (1, 0.2), (-0.4, 1.2)],
         [(1, -9.5), (5, -9.5), (4.2, 1), (3.6, 2.4)], [(4, -9), (8, -7.5), (6.6, -1.4)], [(6.5, -7.5), (9.2, -3), (9, 2.5), (8.1, 1)]]
SIDE_LOCK = [[(-5.2, -3), (-2.6, -3), (-2.2, 9), (-4.6, 8)]]

HAIR_FRONT = {
    "Spiky": [CAP] + BANGS[:3] + [[(-7, -3), (-3, -8), (-15, -8)], [(-5, -6), (0, -9), (-7, -17)], [(-1, -8), (4, -8), (1, -17)],
                                 [(3, -8), (8, -5), (11, -13)], [(-8, 0), (-6, -4), (-16, 1)]],
    "Wild": [CAP] + BANGS + [[(-7, -3), (-3, -8), (-17, -10)], [(-5, -6), (0, -9), (-9, -19)], [(-1, -8), (4, -8), (2, -19)],
                            [(3, -8), (8, -5), (13, -14)], [(-8, 0), (-6, -4), (-18, 2)], [(-8, 2), (-5, 0), (-14, 10)]],
    "Long": [CAP] + BANGS + SIDE_LOCK,
    "Ponytail": [CAP] + BANGS[:3] + SIDE_LOCK + [("ell", -8, -3, 2.2, 2.2)],
    "Short": [CAP] + [[(-1, -8), (3, -8), (1.5, -1)], [(3, -8), (8, -6), (6.5, 0)], [(-4, -8), (1, -9), (-3, -13)], [(1, -9), (5, -8), (4, -13)]],
    "Topknot": [CAP, ("ell", -2, -11, 4, 3.6), [(-5, -12), (1, -12), (-2, -8)]],
    "Mohawk": [[(-7, -3), (-2, -9), (4, -11), (8, -6), (4, -7), (-2, -5)], [(-3, -9), (0, -10), (-4, -16)], [(1, -10), (4, -10), (4, -16)]],
    "Twintails": [CAP] + BANGS + [("ell", -7, -5, 2.2, 2.2)],
    "Slick": [CAP, [(-6, -7), (-7, -1), (-15, -3)], [(2, -9), (8, -6), (4, -6)]],
    "Afro": [("ell", -0.5, -3, 9.5, 9)],
    "Bob": [CAP, [(-9.4, -4), (-4, -5), (-3.6, 9), (-6, 10.6), (-10, 8.6)], [(-8.6, -7), (-4.6, -8), (-6, 10.4)],
            [(-6, -9), (-2, -10.5), (-4.4, 4)]] + BANGS + SIDE_LOCK,
}
HAIR_BACK = {
    "Long": [[(-8.5, -4), (-1, -4), (1, 32), (-6, 34), (-11, 30)], [(-6, -4), (-1, -4), (-3, 30)]],
    "Ponytail": [[(-9, -5), (-6.5, -1), (-12, 24), (-17, 19)], [(-9, -4), (-8, 0), (-15, 14)]],
    "Twintails": [[(-9, -6), (-5, -5), (-9, 26), (-14, 22)], [(0, -8), (3, -8), (-2, 24), (-5, 22)]],
    "Afro": [("ell", -2, -4, 12.5, 11.5)],
    "Wild": [[(-9, 2), (-4, 2), (-13, 16)], [(-7, 3), (-2, 5), (-6, 17)]],
    "Bob": [[(-10, -4), (-3, -4), (-3.4, 11), (-7, 12), (-11, 9.5)]],
}

def lock_mask(k, lk):
    if lk[0] == "ell":
        _, x, y, rx, ry = lk
        c = k.h(x, y)
        return shape(lambda d: ell(d, c[0], c[1], rx, ry))
    return shape(lambda d: poly(d, k.hp([(x, max(y, -14)) for x, y in lk])))

def hair_front(style):
    def build(k):
        L = Layer()
        locks = HAIR_FRONT.get(style, [])
        window = shape(lambda d: poly(d, k.hp(FACE_WINDOW)))
        for i, lk in enumerate(locks):
            m = lock_mask(k, lk)
            if lk is CAP:
                m = m & ~window
            L.part(m, tone=0.96 if i % 2 else 1.0)
        if locks and locks[0] is CAP:   # glossy highlight band across the crown
            band = shape(lambda d: d.arc([*k.h(-7.5, -9.5), *k.h(6.5, 3)], 195, 295, fill=255, width=1))
            L.detail(band, (255, 255, 255))
            for (a, b) in [((-6, -6), (-5, -3)), ((-2, -8), (-1.5, -5)), ((3, -8), (3.5, -5))]:   # shine streaks
                L.detail(shape(lambda d: d.line([k.h(*a), k.h(*b)], fill=255, width=0.5)), (255, 255, 255))
        return L.image(line_f=0.7)
    return build

def hair_back(style):
    def build(k):
        L = Layer()
        for lk in HAIR_BACK.get(style, []):
            L.part(lock_mask(k, lk), tone=0.82)
        return L.image()
    return build

# ---------------------------------------------------------------- accessories, race features, aura
def acc_layer(name):
    def build(k):
        L = Layer()
        if name == "Headband":
            L.part(shape(lambda d: poly(d, k.hp([(-1, -5), (-11, -1), (-10, 2), (-1, -2)]))), tone=0.75)
            L.part(shape(lambda d: poly(d, k.hp([(-8, -5), (8.5, -7), (8.5, -4.5), (-8, -2.5)]))), shade=False)
            L.detail(shape(lambda d: d.rectangle([*k.h(3, -6.5), *k.h(5, -4.5)], fill=255)), (255, 255, 255))
        elif name == "Mask":
            L.part(shape(lambda d: poly(d, k.hp([(-1, 4.5), (7.5, 3.5), (6.5, 8), (2.5, 10), (-1, 9)]))))
        elif name == "Scarf":   # wrapped scarf with a long tail streaming back (key art)
            tail = k.bp([(26, 24), (17, 26), (8, 22), (3, 27), (11, 30), (6, 36), (15, 33), (21, 30), (26, 29)])
            L.part(shape(lambda d: poly(d, tail)), tone=0.82)
            L.part(shape(lambda d: d.rounded_rectangle([*k.h(-5, 9), *k.h(6.5, 13.5)], radius=3, fill=255)))
            L.shade_line(shape(lambda d: d.line([k.h(-4, 11), k.h(6, 11)], fill=255)), 0.72)
        elif name == "ShoulderPads":
            o = k.L["fa"][0]
            L.part(shape(lambda d: d.chord([o[0] - 6, o[1] - 5, o[0] + 6, o[1] + 6], 180, 360, fill=255)))
        elif name == "Cape":
            L.part(shape(lambda d: poly(d, k.bp([(29, 25), (22, 25), (12, 80), (24, 84), (30, 60)]))), tone=0.8)
        return L.image()
    return build

HORN, HORN_TIP = (240, 230, 205), (190, 40, 50)

def race_layer(race, front):
    def build(k):
        L = Layer()
        if front and race == "Demonborn":
            for bx in (-4, 3):
                L.part(shape(lambda d: poly(d, k.hp([(bx - 2, -7), (bx + 2, -8), (bx + 1, -15), (bx - 2, -13)]))), HORN)
                L.detail(shape(lambda d: d.line([k.h(bx, -13), k.h(bx + 1, -15)], fill=255)), HORN_TIP)
        if not front:
            if race == "Celestial":
                L.part(shape(lambda d: d.ellipse([*k.h(-14, -10), *k.h(-4, 6)], outline=255, width=2)), (255, 220, 90), shade=False)
            elif race == "Spiritborn":
                for (ox, oy, r) in [(-13, 4, 2.5), (-16, -4, 2), (-11, -10, 1.6), (10, -10, 1.6)]:
                    L.part(shape(lambda d: ell(d, *k.h(ox, oy), r, r)), (180, 245, 255), shade=False)
            elif race == "Astral":
                for (ox, oy) in [(-15, -8), (-18, 8), (12, -12), (-13, 24)]:
                    c = k.h(ox, oy)
                    L.part(shape(lambda d: poly(d, [(c[0], c[1] - 3), (c[0] + 1, c[1]), (c[0], c[1] + 3), (c[0] - 1, c[1])]))
                           | shape(lambda d: d.line([(c[0] - 2, c[1]), (c[0] + 2, c[1])], fill=255)), (170, 210, 255), shade=False)
        return L.image(outline=(race == "Demonborn"))
    return build

def L_aura(k):
    m = torso_mask(k) | head_mask(k) | leg_mask(k, "fl") | leg_mask(k, "bl") | arm_mask(k, "fa") | arm_mask(k, "ba")
    outer = dilate(m, 8) & ~dilate(m, 4)
    inner = dilate(m, 4) & ~m
    flames = shape(lambda d: [poly(d, k.hp(f)) for f in ([(-6, -6), (-2, -8), (-6, -18)], [(-1, -8), (3, -8), (1, -21)], [(3, -7), (7, -5), (9, -15)])]) & ~m
    img = np.zeros((CUR[1], CUR[0], 4), dtype=np.uint8)
    img[outer | flames] = (190, 190, 190, 150)
    img[inner] = (255, 255, 255, 210)
    return Image.fromarray(img, "RGBA")

HEAD_LAYERS = ("HairBack.", "RaceBack.", "Face.", "Iris.", "Mark.", "Hair.", "RaceFront.", "Acc.Headband", "Acc.Mask", "Acc.Scarf")

def is_head(key):
    return key.startswith(HEAD_LAYERS)

# ---------------------------------------------------------------- layer table: key -> (builder, tint)
# tint: the colour the game multiplies by (Skin, Hair, Eye, Outfit, Legs, Accent, Acc, Aura) or None (as drawn).
# "Gloves" is tinted Acc for the Gloves accessory and Accent when it comes with the long coat (see CharArt.lua).
RACES_BACK = ["Astral", "Celestial", "Spiritborn"]
HAIR = ["Spiky", "Wild", "Long", "Ponytail", "Short", "Topknot", "Mohawk", "Twintails", "Slick", "Afro", "Bob"]
CLOTHES = ["Gi", "Jacket", "Robe", "Vest", "Bodysuit"]
EYES = ["Round", "Sharp", "Sleepy", "Determined"]
MARKS = ["Scar", "Freckles", "War Paint", "Blush", "Bandage", "Bloodline"]

LAYERS = [("Aura", L_aura, "Aura"), ("Acc.Cape", acc_layer("Cape"), "Acc")]
LAYERS += [(f"HairBack.{h}", hair_back(h), "Hair") for h in HAIR_BACK]
LAYERS += [(f"RaceBack.{r}", race_layer(r, False), None) for r in RACES_BACK]
LAYERS += [("Skin", L_skin, "Skin"), ("Legs", L_legs, "Legs"), ("Boots", L_boots, "Accent")]
LAYERS += [(f"Top.{c}", L_top(c), "Outfit") for c in CLOTHES]
LAYERS += [(f"Trim.{c}", L_trim(c), None) for c in CLOTHES]
LAYERS += [("Belt", L_belt, "Accent")]
LAYERS += [(f"Iris.{e}", L_iris(e), "Eye") for e in EYES]
LAYERS += [(f"Face.{e}", L_face(e), None) for e in EYES] + [("Face.Blink", L_face("Round", True), None)]
LAYERS += [(f"Mark.{m}", L_mark(m), None) for m in MARKS]
LAYERS += [(f"Hair.{h}", hair_front(h), "Hair") for h in HAIR]
LAYERS += [("RaceFront.Demonborn", race_layer("Demonborn", True), None)]
LAYERS += [("ArmFront", L_armF, "Skin")]
LAYERS += [(f"Sleeve.{c}", L_sleeveF(c), "Outfit") for c in CLOTHES if c != "Vest"]
LAYERS += [(f"Cuff.{c}", L_cuff(c), None) for c in ["Jacket", "Robe"]]
LAYERS += [("Gloves", L_gloves, "Acc"), ("Gauntlets", L_gauntlet, None)]
LAYERS += [(f"Weapon.{w}", weapon(w), None) for w in ["Sword", "Staff", "Spear"]]
LAYERS += [(f"Acc.{a}", acc_layer(a), "Acc") for a in ["Headband", "Scarf", "ShoulderPads", "Mask"]]

def crop(img):
    a = np.array(img)[..., 3]
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return None
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    return img.crop((x0, y0, x1, y1)), int(x0), int(y0)

def head_pos(k):
    """top-left of the head canvas in frame pixels for a pose"""
    return int(round(k.H[0] * SC - HeadSkel.H[0] * SC)), int(round(k.H[1] * SC - HeadSkel.H[1] * SC))

def render_all():
    skels = [Skel(POSES[p]) for p in ORDER]
    head = HeadSkel()
    pieces = {}   # key -> list (16 entries, or 1 for head layers) of (img, ox, oy) or None
    for key, fn, _ in LAYERS:
        if is_head(key):
            CUR[:] = [HCW * SC, HCH * SC]
            pieces[key] = [crop(fn(head))]
        else:
            CUR[:] = [FW * SC, FH * SC]
            pieces[key] = [crop(fn(k)) for k in skels]
    CUR[:] = [FW * SC, FH * SC]
    return pieces, [head_pos(k) for k in skels]

def pack(pieces):
    items = []
    for key, lst in pieces.items():
        for i, pc in enumerate(lst):
            if pc:
                items.append((key, i, pc))
    items.sort(key=lambda it: (-it[2][0].height, -it[2][0].width))
    atlases, place = [], {}
    x = y = rowh = 0
    for key, i, (img, ox, oy) in items:
        w, h = img.width, img.height
        if not atlases or x + w > ATLAS:
            x, y, rowh = 0, y + rowh + 1, 0
        if not atlases or y + h > ATLAS:
            atlases.append(Image.new("RGBA", (ATLAS, ATLAS), (0, 0, 0, 0)))
            x = y = rowh = 0
        atlases[-1].alpha_composite(img, (x, y))
        place[(key, i)] = (len(atlases), x, y, w, h, ox, oy)
        x += w + 1
        rowh = max(rowh, h)
    return atlases, place

def main():
    os.makedirs(OUT, exist_ok=True)
    pieces, heads = render_all()
    atlases, place = pack(pieces)
    lua = ["-- Generated by tools/character_art.py - do not edit by hand.",
           "-- Each frame is { atlas, x, y, w, h, offsetX, offsetY } in pixels; false = nothing drawn in that pose.",
           "-- Body layers have one frame per pose (Poses order) placed in the FrameW x FrameH frame.",
           "-- Head layers (Head = true) have one frame, placed relative to HeadPos[pose] (the head canvas corner).",
           "return {", f"\tFrameW = {FW * SC}, FrameH = {FH * SC}, Atlases = {len(atlases)},",
           "\tPoses = { " + ", ".join(f'"{p}"' for p in ORDER) + " },",
           "\tHeadPos = { " + ", ".join(f"{{ {x}, {y} }}" for x, y in heads) + " },", "\tLayers = {"]
    fr = lambda t: "{ " + ", ".join(str(v) for v in t) + " }" if t else "false"
    for key, _, tint in LAYERS:
        t = f'Tint = "{tint}", ' if tint else ""
        if is_head(key):
            lua.append(f'\t\t["{key}"] = {{ {t}Head = true, F = {fr(place.get((key, 0)))} }},')
        else:
            frames = ", ".join(fr(place.get((key, i))) for i in range(len(ORDER)))
            lua.append(f'\t\t["{key}"] = {{ {t}F = {{ {frames} }} }},')
    lua += ["\t},", "}", ""]
    for f in os.listdir(OUT):
        if f.startswith("atlas_"):
            os.remove(os.path.join(OUT, f))
    for i, im in enumerate(atlases):
        im.save(os.path.join(OUT, f"atlas_{i + 1}.png"))
    open(os.path.join(ROOT, "src", "shared", "CharArtMap.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(lua))
    preview(atlases, place, heads)
    print(f"{len(LAYERS)} layers -> {len(atlases)} atlases in {OUT}")

# ---------------------------------------------------------------- preview: tint + stack like the game does
SERA = dict(Skin=(255, 224, 189), Hair=(232, 232, 245), Eye=(60, 120, 255), Outfit=(98, 60, 150), Legs=(40, 40, 48),
            Accent=(120, 75, 45), Acc=(200, 30, 40), GlovesTint="Accent",
            layers=["HairBack.Bob", "Skin", "Legs", "Boots", "Top.Robe", "Trim.Robe", "Belt", "Iris.Round", "Face.Round",
                    "Hair.Bob", "ArmFront", "Sleeve.Robe", "Cuff.Robe", "Gloves", "Weapon.Sword", "Acc.Scarf"])
SAMPLES = [
    SERA,
    dict(Skin=(241, 194, 150), Hair=(30, 30, 38), Eye=(220, 40, 40), Outfit=(255, 130, 30), Legs=(40, 70, 170), Accent=(40, 40, 48), Acc=(200, 30, 40),
         layers=["HairBack.Wild", "Skin", "Legs", "Boots", "Top.Gi", "Trim.Gi", "Belt", "Iris.Determined", "Face.Determined", "Hair.Wild", "ArmFront", "Sleeve.Gi", "Acc.Headband"]),
    dict(Skin=(255, 224, 189), Hair=(255, 120, 200), Eye=(170, 80, 255), Outfit=(240, 240, 240), Legs=(40, 40, 48), Accent=(120, 75, 45), Acc=(240, 200, 60),
         layers=["HairBack.Twintails", "RaceBack.Celestial", "Skin", "Legs", "Boots", "Top.Jacket", "Trim.Jacket", "Belt", "Iris.Round", "Face.Round", "Mark.Blush", "Hair.Twintails", "ArmFront", "Sleeve.Jacket", "Cuff.Jacket", "Weapon.Staff"]),
    dict(Skin=(141, 85, 52), Hair=(250, 250, 255), Eye=(220, 40, 40), Outfit=(40, 40, 48), Legs=(40, 40, 48), Accent=(200, 30, 40), Acc=(200, 30, 40),
         layers=["Acc.Cape", "HairBack.Long", "Skin", "Legs", "Boots", "Top.Bodysuit", "Trim.Bodysuit", "Belt", "Iris.Sharp", "Face.Sharp", "Mark.Scar", "Hair.Long", "RaceFront.Demonborn", "ArmFront", "Sleeve.Bodysuit", "Gauntlets"]),
]

def compose(atlases, place, heads, sample, pose, scale_bg=(26, 22, 48, 255)):
    tints = {k: t for k, _, t in LAYERS}
    pi = ORDER.index(pose)
    out = Image.new("RGBA", (FW * SC, FH * SC), scale_bg)
    for key in sample["layers"]:
        head = is_head(key)
        rec = place.get((key, 0 if head else pi))
        if not rec:
            continue
        a, x, y, w, h, ox, oy = rec
        img = atlases[a - 1].crop((x, y, x + w, y + h))
        tint = tints[key]
        if key == "Gloves" and sample.get("GlovesTint"):
            tint = sample["GlovesTint"]
        if tint:
            arr = np.array(img).astype(float)
            arr[..., :3] *= np.array(sample[tint]) / 255
            img = Image.fromarray(arr.astype(np.uint8), "RGBA")
        if head:
            ox, oy = ox + heads[pi][0], oy + heads[pi][1]
        layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
        layer.paste(img, (ox, oy))
        out.alpha_composite(layer)
    return out

def preview(atlases, place, heads):
    show = ["idle1", "run1", "punch1", "kick", "heavy", "cast", "block", "dash"]
    w, h = FW * SC, FH * SC
    out = Image.new("RGBA", (w * len(show), h * len(SAMPLES)), (26, 22, 48, 255))
    for si, smp in enumerate(SAMPLES):
        for ci, pose in enumerate(show):
            out.alpha_composite(compose(atlases, place, heads, smp, pose), (ci * w, si * h))
    out.resize((out.width * 3 // 2, out.height * 3 // 2), Image.NEAREST).save(os.path.join(OUT, "preview.png"))
    big = compose(atlases, place, heads, SERA, "idle1")
    big.resize((w * 3, h * 3), Image.NEAREST).save(os.path.join(OUT, "preview_sera.png"))
    face = big.crop((30, 4, 100, 64))
    face.resize((70 * 7, 60 * 7), Image.NEAREST).save(os.path.join(OUT, "preview_face.png"))

if __name__ == "__main__":
    main()
