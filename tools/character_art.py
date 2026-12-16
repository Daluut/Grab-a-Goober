"""Generate the layered hi-res character art (paper doll) for Rift Ascension.

Every body part, outfit, hairstyle, accessory and weapon is drawn for all 16 poses
(the same pose skeleton as src/shared/Sprites.lua) and packed into a few atlas PNGs.
Layers that the player can recolour are drawn in greyscale: the game tints them with
ImageColor3 (skin, hair, eyes, outfit, accent, accessory colours).

Output:
  assets/characters/atlas_1.png ... atlas_N.png   (upload these to Roblox)
  assets/characters/preview.png                    (sample characters, for checking)
  src/shared/CharArtMap.lua                        (layer -> atlas/row lookup)

Run:  python tools/character_art.py
"""
import os
import re
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")
FW, FH = 56, 78          # one frame
S = 2.75                 # old sprite cell -> pixels
PER_ATLAS = 13           # layer rows per atlas (13 * 78 = 1014 <= 1024)

# ---------------------------------------------------------------- poses (read from Sprites.lua)
def load_poses():
    src = open(os.path.join(ROOT, "src", "shared", "Sprites.lua"), encoding="utf-8").read()
    poses, order = {}, []
    for m in re.finditer(r"^\t(\w+) = P\((.*)\),$", src, re.M):
        nums = [int(n) for n in re.findall(r"-?\d+", m.group(2))]
        dx, dy = nums[0], nums[1]
        limbs = nums[2:]
        def lj(i):
            return ((limbs[i], limbs[i + 1]), (limbs[i + 2], limbs[i + 3]))
        poses[m.group(1)] = dict(dx=dx, dy=dy, fa=lj(0), ba=lj(4), fl=lj(8), bl=lj(12))
        order.append(m.group(1))
    assert len(order) == 16, order
    return poses, order

POSES, ORDER = load_poses()

def X(gx):
    return (gx - 1) * S + S / 2

def Y(gy):
    return (gy - 1) * S + S / 2 + 5

class Skel:
    def __init__(self, p):
        self.p = p
        sx, sy = 9 + p["dx"], 12 + p["dy"]
        self.sx, self.sy, self.hx, self.hy = sx, sy, sx, 17 + p["dy"]
        # head box (px)
        self.head = (X(sx - 2) - 3, Y(sy - 7) - 5, X(sx + 3) + 2.5, Y(sy - 2) + 1.5)
        self.headC = ((self.head[0] + self.head[2]) / 2, (self.head[1] + self.head[3]) / 2)

    def limb(self, which):
        p = self.p
        if which == "fa":
            o = (self.sx + 1, self.sy)
        elif which == "ba":
            o = (self.sx - 1, self.sy)
        elif which == "fl":
            o = (self.hx + 1, self.hy)
        else:
            o = (self.hx - 1, self.hy)
        j, e = p[which]
        a = (X(o[0]), Y(o[1]))
        b = (X(o[0] + j[0]), Y(o[1] + j[1]))
        c = (X(o[0] + e[0]), Y(o[1] + e[1]))
        return a, b, c

# ---------------------------------------------------------------- drawing helpers
def blank():
    return Image.new("L", (FW, FH), 0)

def seg(d, a, b, w):
    d.line([a, b], fill=255, width=int(round(w)))
    r = w / 2
    for (x, y) in (a, b):
        d.ellipse([x - r + 0.5, y - r + 0.5, x + r - 0.5, y + r - 0.5], fill=255)

def poly(d, pts):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=255)

def ell(d, cx, cy, rx, ry):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)

def M(img):
    return np.array(img) > 0

def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    ys = slice(max(dy, 0), h + min(dy, 0))
    yd = slice(max(-dy, 0), h + min(-dy, 0))
    xs = slice(max(dx, 0), w + min(dx, 0))
    xd = slice(max(-dx, 0), w + min(-dx, 0))
    o[ys, xs] = m[yd, xd]
    return o

def dilate(m, n=1):
    for _ in range(n):
        m = m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
    return m

OUTLINE = np.array([26, 20, 36], dtype=float)

class Layer:
    """RGBA canvas built from shaded parts; outline added at the end."""
    def __init__(self):
        self.rgb = np.zeros((FH, FW, 3))
        self.a = np.zeros((FH, FW), dtype=bool)
        self.lines = np.zeros((FH, FW), dtype=bool)

    def part(self, m, color=(222, 222, 222), tone=1.0, shade=True):
        if not m.any():
            return
        col = np.array(color, dtype=float) * tone
        px = np.zeros((FH, FW, 3)) + col
        if shade:
            back = m & ~(shift(m, 1, 0) & shift(m, 2, 0))       # back (left) edge, 2px
            bottom = m & ~shift(m, 0, -1)                        # bottom edge
            top = m & ~shift(m, 0, 1)                            # top edge
            front = m & ~shift(m, -1, 0)                         # front (right) edge
            px[back | bottom] = col * 0.72
            px[(top | front) & ~back] = np.minimum(col * 1.16, 255)
        # a thin inner line where this part overlaps something already drawn
        over = m & ~shift(m, 1, 0) & self.a | m & ~shift(m, 0, 1) & self.a | m & ~shift(m, -1, 0) & self.a
        self.rgb[m] = px[m]
        self.a |= m
        self.lines[m] = False
        self.lines |= over

    def detail(self, m, color):
        m = m & self.a
        self.rgb[m] = color

    def image(self, outline=True):
        rgb, a = self.rgb.copy(), self.a.copy()
        rgb[self.lines] = rgb[self.lines] * 0.55
        if outline:
            ring = dilate(a) & ~a
            rgb[ring] = OUTLINE
            a = a | ring
        img = np.zeros((FH, FW, 4), dtype=np.uint8)
        img[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        img[..., 3] = np.where(a, 255, 0)
        return Image.fromarray(img, "RGBA")

def shape(fn):
    im = blank()
    fn(ImageDraw.Draw(im))
    return M(im)

# ---------------------------------------------------------------- body parts (masks)
def arm_mask(k, which, upper=True, lower=True, thick=1.0):
    a, b, c = k.limb(which)
    def f(d):
        if upper:
            seg(d, a, b, 5.2 * thick)
        if lower:
            seg(d, b, c, 4.6 * thick)
    return shape(f)

def hand_mask(k, which, r=2.6):
    _, _, c = k.limb(which)
    return shape(lambda d: ell(d, c[0] + 0.5, c[1] + 0.5, r, r))

def leg_mask(k, which, thick=1.0):
    a, b, c = k.limb(which)
    def f(d):
        seg(d, (a[0], a[1] - 2), b, 6.6 * thick)
        seg(d, b, c, 5.8 * thick)
    return shape(f)

def boot_mask(k, which):
    _, b, c = k.limb(which)
    t = 0.6
    knee = (b[0] + (c[0] - b[0]) * t, b[1] + (c[1] - b[1]) * t)
    def f(d):
        seg(d, knee, c, 6.4)
        d.rounded_rectangle([c[0] - 3, c[1] - 2, c[0] + 5.5, c[1] + 3], radius=2, fill=255)
    return shape(f)

def torso_pts(k, flare=0.0):
    x0, x1 = X(k.sx - 2) - 2.5, X(k.sx + 2) + 2.5
    y0, y1 = Y(k.sy) - 2.5, Y(k.hy) + 1.5
    return [(x0, y0 + 1), (x0 + 1, y0), (x1 - 1, y0), (x1, y0 + 1), (x1 - 1.5, y1), (x0 + 1.5, y1)]

def torso_mask(k):
    return shape(lambda d: poly(d, torso_pts(k)))

def head_mask(k):
    x0, y0, x1, y1 = k.head
    def f(d):
        d.rounded_rectangle([x0, y0, x1, y1], radius=6, fill=255)
        poly(d, [(x1 - 1, y1 - 5), (x1 + 0.5, y1 - 1), (x1 - 4, y1 + 1.5), (x0 + 4, y1)])   # jaw toward the front
    return shape(f)

def neck_mask(k):
    return shape(lambda d: d.rectangle([X(k.sx) - 1, Y(k.sy - 2), X(k.sx + 1) + 1, Y(k.sy) - 1], fill=255))

# ---------------------------------------------------------------- layer builders, one frame each
def L_skin(k):
    L = Layer()
    L.part(arm_mask(k, "ba") | hand_mask(k, "ba"), tone=0.72)
    L.part(neck_mask(k), tone=0.8)
    L.part(torso_mask(k))
    L.part(head_mask(k))
    x0, y0, x1, y1 = k.head
    # ear + nose + cheek shade
    L.detail(shape(lambda d: d.rectangle([x0 + 4, y0 + 9, x0 + 5, y0 + 11], fill=255)), (165, 165, 165))
    L.detail(shape(lambda d: d.point([(x1, y0 + 10)], fill=255)), (175, 175, 175))
    return L.image()

def L_armF(k):
    L = Layer()
    L.part(arm_mask(k, "fa") | hand_mask(k, "fa"))
    return L.image()

def L_legs(k):
    L = Layer()
    L.part(leg_mask(k, "bl"), tone=0.72)
    L.part(leg_mask(k, "fl"))
    hip = shape(lambda d: d.rectangle([X(k.sx - 2) - 1.5, Y(k.hy) - 3, X(k.sx + 2) + 1.5, Y(k.hy) + 2], fill=255))
    L.part(hip)
    return L.image()

def L_boots(k):
    L = Layer()
    L.part(boot_mask(k, "bl"), tone=0.72)
    L.part(boot_mask(k, "fl"))
    return L.image()

def L_belt(k):
    L = Layer()
    y = Y(k.hy - 1)
    L.part(shape(lambda d: d.rectangle([X(k.sx - 2) - 2, y - 1, X(k.sx + 2) + 2, y + 1.5], fill=255)), shade=False)
    L.detail(shape(lambda d: d.rectangle([X(k.sx + 1), y - 1, X(k.sx + 1) + 2, y + 1], fill=255)), (255, 255, 255))
    return L.image()

def sleeve_parts(style):
    # (upper, lower, thickness) per clothing style
    return {"Gi": (True, False, 1.2), "Jacket": (True, True, 1.15), "Robe": (True, True, 1.45),
            "Vest": (False, False, 1), "Bodysuit": (True, True, 1.05)}[style]

def L_top(style):
    def build(k):
        L = Layer()
        up, low, th = sleeve_parts(style)
        if up or low:
            L.part(arm_mask(k, "ba", up, low, th), tone=0.72)
        if style == "Robe":
            x0, x1 = X(k.sx - 2) - 2.5, X(k.sx + 2) + 2.5
            y0 = Y(k.hy) - 2
            L.part(shape(lambda d: poly(d, [(x0, y0), (x1, y0), (x1 + 5, y0 + 13), (x0 - 4, y0 + 13)])), tone=0.9)
        t = torso_mask(k)
        if style == "Gi":   # V collar shows skin
            cx = X(k.sx + 1)
            v = shape(lambda d: poly(d, [(cx - 3, Y(k.sy) - 3), (cx + 3, Y(k.sy) - 3), (cx, Y(k.sy) + 5)]))
            t = t & ~v
        L.part(t)
        if style == "Gi":
            cx = X(k.sx + 1)
            L.detail(shape(lambda d: d.line([(cx - 4, Y(k.sy) - 2), (cx, Y(k.sy) + 6)], fill=255)), (170, 170, 170))
        elif style == "Jacket":
            cx = X(k.sx + 1)
            L.detail(shape(lambda d: d.rectangle([cx, Y(k.sy) - 2, cx + 2, Y(k.hy)], fill=255)), (120, 120, 120))
            L.detail(shape(lambda d: d.line([(cx - 3, Y(k.sy) - 2), (cx, Y(k.sy) + 4)], fill=255)), (255, 255, 255))
        elif style == "Vest":
            L.detail(shape(lambda d: d.line([(X(k.sx + 1), Y(k.sy) - 2), (X(k.sx + 1), Y(k.hy))], fill=255)), (150, 150, 150))
        elif style == "Bodysuit":
            L.detail(shape(lambda d: d.line([(X(k.sx - 2) - 2, Y(k.sy + 2)), (X(k.sx + 2) + 2, Y(k.sy + 2))], fill=255)), (150, 150, 150))
        elif style == "Robe":
            L.detail(shape(lambda d: d.line([(X(k.sx), Y(k.sy) - 2), (X(k.sx + 2), Y(k.hy) - 2)], fill=255)), (165, 165, 165))
        return L.image()
    return build

def L_sleeveF(style):
    def build(k):
        L = Layer()
        up, low, th = sleeve_parts(style)
        if up or low:
            L.part(arm_mask(k, "fa", up, low, th))
            if style == "Robe":   # wide cuff
                _, b, c = k.limb("fa")
                L.part(shape(lambda d: ell(d, b[0] + (c[0] - b[0]) * 0.75, b[1] + (c[1] - b[1]) * 0.75, 3.6, 3.6)))
        return L.image()
    return build

def L_gloves(k):
    L = Layer()
    L.part(hand_mask(k, "ba", 3), tone=0.72)
    L.part(hand_mask(k, "fa", 3.1))
    return L.image()

METAL = (205, 215, 232)
WOOD = (150, 100, 55)

def L_gauntlet(k):
    L = Layer()
    _, b, c = k.limb("fa")
    mid = (b[0] + (c[0] - b[0]) * 0.35, b[1] + (c[1] - b[1]) * 0.35)
    L.part(shape(lambda d: seg(d, mid, c, 5.6)), METAL)
    L.part(hand_mask(k, "fa", 3.4), METAL)
    L.detail(shape(lambda d: d.point([(round(c[0]) + 1, round(c[1]) - 1)], fill=255)), (255, 255, 255))
    return L.image()

def weapon(kind):
    def build(k):
        L = Layer()
        _, b, c = k.limb("fa")
        dx, dy = c[0] - b[0], c[1] - b[1]
        n = max((dx * dx + dy * dy) ** 0.5, 1)
        ux, uy = dx / n, dy / n
        def at(t):
            return (c[0] + ux * t, c[1] + uy * t)
        if kind == "Sword":
            L.part(shape(lambda d: seg(d, at(-1), at(3), 2.4)), WOOD)
            L.part(shape(lambda d: seg(d, (at(3)[0] - uy * 3.5, at(3)[1] + ux * 3.5), (at(3)[0] + uy * 3.5, at(3)[1] - ux * 3.5), 2)), (240, 200, 70))
            L.part(shape(lambda d: seg(d, at(4), at(19), 3)), METAL)
            L.detail(shape(lambda d: d.line([at(5), at(17)], fill=255)), (255, 255, 255))
        else:
            L.part(shape(lambda d: seg(d, at(-10), at(15), 2.6)), WOOD)
            if kind == "Spear":
                tip = at(15)
                L.part(shape(lambda d: poly(d, [(tip[0] - uy * 2.5, tip[1] + ux * 2.5), (tip[0] + uy * 2.5, tip[1] - ux * 2.5), at(22)])), METAL)
            else:
                g = at(16)
                L.part(shape(lambda d: ell(d, g[0], g[1], 3, 3)), (120, 230, 255))
                L.detail(shape(lambda d: d.point([(round(g[0]) - 1, round(g[1]) - 1)], fill=255)), (255, 255, 255))
        return L.image()
    return build

# ---------------------------------------------------------------- face
WHITE = (255, 255, 255)
LASH = (30, 22, 38)

def eye_geo(k):
    x0, y0, x1, y1 = k.head
    return round(x1 - 7), round(y0 + 10)     # top-left of the near eye

def L_face(shape_name, blink=False):
    def build(k):
        im = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ex, ey = eye_geo(k)
        fx = ex - 7                            # far eye (3/4 view)
        x0, y0, x1, y1 = k.head
        mouthY = round(y1 - 2)
        if blink:
            d.line([(ex, ey + 3), (ex + 3, ey + 3)], fill=LASH)
            d.line([(fx + 1, ey + 3), (fx + 2, ey + 3)], fill=LASH)
        else:
            if shape_name == "Round":
                d.rectangle([ex, ey + 1, ex + 3, ey + 6], fill=WHITE)
                d.line([(ex - 1, ey), (ex + 3, ey)], fill=LASH)
                d.rectangle([fx + 1, ey + 1, fx + 2, ey + 6], fill=WHITE)
                d.line([(fx, ey), (fx + 2, ey)], fill=LASH)
            elif shape_name == "Sharp":
                d.rectangle([ex, ey + 2, ex + 3, ey + 4], fill=WHITE)
                d.line([(ex - 1, ey + 2), (ex + 4, ey + 1)], fill=LASH)
                d.rectangle([fx + 1, ey + 2, fx + 2, ey + 4], fill=WHITE)
                d.line([(fx, ey + 2), (fx + 2, ey + 1)], fill=LASH)
            elif shape_name == "Sleepy":
                d.rectangle([ex, ey + 3, ex + 3, ey + 6], fill=WHITE)
                d.line([(ex - 1, ey + 2), (ex + 3, ey + 2)], fill=LASH)
                d.rectangle([fx + 1, ey + 3, fx + 2, ey + 6], fill=WHITE)
                d.line([(fx, ey + 2), (fx + 2, ey + 2)], fill=LASH)
            else:  # Determined
                d.rectangle([ex, ey + 2, ex + 3, ey + 6], fill=WHITE)
                d.line([(ex - 1, ey + 1), (ex + 3, ey + 1)], fill=LASH)
                d.line([(ex - 1, ey - 2), (ex + 3, ey)], fill=LASH)       # angled brow
                d.rectangle([fx + 1, ey + 2, fx + 2, ey + 6], fill=WHITE)
                d.line([(fx, ey + 1), (fx + 2, ey + 1)], fill=LASH)
                d.line([(fx, ey - 1), (fx + 2, ey)], fill=LASH)
            if shape_name != "Determined":
                d.line([(ex, ey - 2), (ex + 3, ey - 2)], fill=(60, 45, 50))       # brows
                d.line([(fx + 1, ey - 2), (fx + 2, ey - 2)], fill=(60, 45, 50))
        d.line([(ex - 1, mouthY), (ex + 1, mouthY)], fill=(120, 60, 60))           # mouth
        return im
    return build

def L_iris(shape_name):
    def build(k):
        im = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ex, ey = eye_geo(k)
        fx = ex - 7
        top = {"Round": 1, "Sharp": 2, "Sleepy": 3, "Determined": 2}[shape_name]
        d.rectangle([ex + 1, ey + top, ex + 3, ey + 6], fill=(235, 235, 235))
        d.rectangle([ex + 1, ey + top + 2, ex + 3, ey + 6], fill=(150, 150, 150))
        d.rectangle([ex + 2, ey + top + 1, ex + 2, ey + 4], fill=(40, 40, 40))           # pupil
        d.point([(ex + 3, ey + top)], fill=(255, 255, 255))
        d.rectangle([fx + 2, ey + top, fx + 2, ey + 6], fill=(200, 200, 200))
        return im
    return build

MARK = (230, 30, 70)

def L_mark(name):
    def build(k):
        im = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ex, ey = eye_geo(k)
        x0, y0, x1, y1 = k.head
        if name == "Scar":
            d.line([(ex - 2, ey - 3), (ex + 1, ey + 8)], fill=(170, 80, 80))
        elif name == "Freckles":
            for p in [(ex - 1, ey + 7), (ex + 1, ey + 8), (ex + 3, ey + 7), (ex - 6, ey + 7)]:
                d.point([p], fill=(160, 90, 60))
        elif name == "War Paint":
            d.line([(ex - 1, ey + 7), (ex + 4, ey + 7)], fill=MARK)
            d.line([(ex - 1, ey + 8), (ex + 4, ey + 8)], fill=MARK)
            d.line([(x0 + 5, ey + 6), (x0 + 8, ey + 6)], fill=MARK)
        elif name == "Blush":
            d.rectangle([ex, ey + 7, ex + 2, ey + 7], fill=(240, 120, 140))
            d.rectangle([ex - 6, ey + 7, ex - 5, ey + 7], fill=(240, 120, 140))
        elif name == "Bandage":
            d.rectangle([ex - 2, ey + 6, ex + 3, ey + 8], fill=(240, 235, 220))
            d.line([(ex - 2, ey + 7), (ex + 3, ey + 7)], fill=(200, 190, 170))
        elif name == "Bloodline":   # race mark under the eye
            d.line([(ex, ey + 7), (ex + 3, ey + 7)], fill=MARK)
            d.point([(ex + 1, ey + 8)], fill=MARK)
        return im
    return build

# ---------------------------------------------------------------- hair (front = over the face, back = behind the body)
def hair_cap(k, d, bang=True, depth=0):
    x0, y0, x1, y1 = k.head
    pts = [(x0 - 1, y1 - 3), (x0 - 2, y0 + 4), (x0 + 3, y0 - 2 - depth), (x1 - 2, y0 - 2 - depth), (x1 + 1, y0 + 3)]
    if bang:   # bangs fall to the brows, a few strands lower
        pts += [(x1 + 1, y0 + 8), (x1 - 2, y0 + 5), (x1 - 4, y0 + 7), (x1 - 6, y0 + 4), (x1 - 9, y0 + 7), (x0 + 6, y0 + 5)]
    else:
        pts += [(x1, y0 + 4), (x0 + 5, y0 + 4)]
    pts += [(x0 + 4, y0 + 9), (x0 + 2, y1 - 2)]
    poly(d, pts)

def spikes(d, base, tips, w=3.5):
    for (tx, ty) in tips:
        bx, by = base
        ang = np.arctan2(ty - by, tx - bx)
        ox, oy = -np.sin(ang) * w, np.cos(ang) * w
        poly(d, [(bx + ox, by + oy), (bx - ox, by - oy), (tx, ty)])

def hair_front(style):
    def build(k):
        x0, y0, x1, y1 = k.head
        cx, cy = k.headC
        L = Layer()
        if style == "Bald":
            return L.image()
        def f(d):
            if style == "Spiky":
                hair_cap(k, d)
                spikes(d, (cx, cy - 2), [(x0 - 6, y0 - 1), (x0 - 1, y0 - 8), (cx + 2, y0 - 10), (x1 + 3, y0 - 6), (x0 - 7, y0 + 7)], 4)
            elif style == "Wild":
                hair_cap(k, d)
                spikes(d, (cx, cy - 1), [(x0 - 8, y0 + 2), (x0 - 4, y0 - 8), (cx, y0 - 11), (x1 + 2, y0 - 9), (x1 + 6, y0 - 2),
                                          (x0 - 8, y0 + 10), (x1 + 4, y0 + 8)], 4.5)
            elif style == "Long":
                hair_cap(k, d)
            elif style == "Ponytail":
                hair_cap(k, d, depth=-1)
            elif style == "Short":
                hair_cap(k, d, depth=-1)
                spikes(d, (cx, cy - 3), [(x0, y0 - 4), (cx + 3, y0 - 5)], 3)
            elif style == "Topknot":
                hair_cap(k, d, bang=False, depth=-1)
                ell(d, cx - 1, y0 - 5, 4.5, 4)
            elif style == "Mohawk":
                poly(d, [(x0, y0 + 6), (x0 + 1, y0 - 6), (cx, y0 - 10), (x1 - 1, y0 - 6), (x1 - 3, y0 + 1), (x0 + 3, y0 + 3)])
            elif style == "Twintails":
                hair_cap(k, d)
            elif style == "Slick":
                hair_cap(k, d, bang=False)
                poly(d, [(x0 + 2, y0 - 1), (x0 - 7, y0 + 3), (x0 - 2, y0 + 6)])
            elif style == "Afro":
                hair_cap(k, d, bang=False, depth=2)
            elif style == "Bob":
                hair_cap(k, d)
                poly(d, [(x0 - 2, y0 + 3), (x0 + 4, y0 + 3), (x0 + 5, y1 + 2), (x0 - 2, y1 + 2)])
        m = shape(f)
        L.part(m)
        # strands
        strands = shape(lambda d: [d.line([(cx + o, y0 - 1), (cx + o - 3, y0 + 4)], fill=255) for o in (-4, 0, 4)])
        L.detail(strands & m & ~shift(~m, 0, 1), (175, 175, 175))
        if style == "Topknot":
            L.detail(shape(lambda d: d.line([(cx - 4, y0 - 1), (cx + 2, y0 - 1)], fill=255)), (140, 140, 140))
        return L.image()
    return build

def hair_back(style):
    def build(k):
        x0, y0, x1, y1 = k.head
        cx, cy = k.headC
        L = Layer()
        def f(d):
            if style == "Long":
                poly(d, [(x0 - 1, y0 + 2), (x1 - 3, y0), (x1 - 4, y1 + 16), (x0 - 4, y1 + 18)])
            elif style == "Ponytail":
                ell(d, x0 - 1, y0 + 4, 2.5, 2.5)
                poly(d, [(x0 - 1, y0 + 2), (x0 - 9, y0 + 8), (x0 - 10, y1 + 10), (x0 - 4, y0 + 8)])
            elif style == "Twintails":
                for ox in (-3, 3):
                    poly(d, [(cx + ox - 3, y0 + 3), (cx + ox + 1, y0 + 3), (cx + ox - 3 - 2, y1 + 14), (cx + ox - 8, y1 + 12)])
            elif style == "Afro":
                ell(d, cx - 1, cy - 3, 13, 12)
            elif style == "Bob":
                poly(d, [(x0 - 2, y0 + 2), (x1 - 2, y0 + 2), (x1 - 3, y1 + 2), (x0 - 3, y1 + 3)])
            elif style == "Wild":
                spikes(d, (cx - 2, cy + 2), [(x0 - 7, y1 + 6), (x0 - 2, y1 + 9)], 4)
        L.part(shape(f), tone=0.8)
        return L.image()
    return build

# ---------------------------------------------------------------- accessories, race features, aura
def acc_layer(name):
    def build(k):
        x0, y0, x1, y1 = k.head
        L = Layer()
        if name == "Headband":
            m = shape(lambda d: d.rectangle([x0 - 1, y0 + 3, x1 + 1, y0 + 5], fill=255))
            tails = shape(lambda d: poly(d, [(x0, y0 + 3), (x0 - 9, y0 + 7), (x0 - 8, y0 + 9), (x0, y0 + 6)]))
            L.part(tails, tone=0.75)
            L.part(m, shade=False)
            L.detail(shape(lambda d: d.rectangle([x1 - 4, y0 + 3, x1 - 2, y0 + 5], fill=255)), (255, 255, 255))
        elif name == "Mask":
            L.part(shape(lambda d: d.rounded_rectangle([x1 - 9, y1 - 6, x1 + 1, y1 + 1], radius=2, fill=255)))
        elif name == "Scarf":
            L.part(shape(lambda d: poly(d, [(X(k.sx) - 4, Y(k.sy) - 4), (X(k.sx) - 13, Y(k.sy) + 1), (X(k.sx) - 12, Y(k.sy) + 4), (X(k.sx) - 3, Y(k.sy))])), tone=0.75)
            L.part(shape(lambda d: d.rounded_rectangle([X(k.sx - 1) - 2, Y(k.sy) - 5, X(k.sx + 2) + 2, Y(k.sy) - 1], radius=2, fill=255)))
        elif name == "ShoulderPads":
            a, _, _ = k.limb("fa")
            L.part(shape(lambda d: d.chord([a[0] - 5, a[1] - 4, a[0] + 5, a[1] + 5], 180, 360, fill=255)))
        elif name == "Cape":
            sx, sy = X(k.sx - 1), Y(k.sy) - 2
            L.part(shape(lambda d: poly(d, [(sx + 2, sy), (sx - 3, sy), (sx - 12, Y(k.hy) + 14), (sx - 2, Y(k.hy) + 16)])), tone=0.8)
        return L.image()
    return build

HORN, HORN_TIP = (245, 235, 210), (200, 40, 50)

def race_layer(race, front):
    def build(k):
        x0, y0, x1, y1 = k.head
        cx, cy = k.headC
        L = Layer()
        if front and race == "Demonborn":
            for bx in (cx - 3, cx + 4):
                L.part(shape(lambda d: poly(d, [(bx - 2, y0 + 1), (bx + 2, y0 + 1), (bx + 3, y0 - 7)])), HORN)
                L.detail(shape(lambda d: d.line([(bx + 2, y0 - 4), (bx + 3, y0 - 7)], fill=255)), HORN_TIP)
        if not front:
            if race == "Celestial":
                halo = shape(lambda d: d.ellipse([x0 - 6, y0 - 4, x0 + 2, y1 - 2], outline=255, width=2))
                L.part(halo, (255, 220, 90), shade=False)
            elif race == "Spiritborn":
                for (ox, oy, r) in [(-11, 2, 2.5), (-14, -4, 2), (-9, -8, 1.5), (9, -6, 1.5)]:
                    L.part(shape(lambda d: ell(d, cx + ox, cy + oy, r, r)), (180, 245, 255), shade=False)
            elif race == "Astral":
                for (ox, oy) in [(-14, -6), (-16, 6), (12, -10), (-11, 16)]:
                    L.part(shape(lambda d: poly(d, [(cx + ox, cy + oy - 3), (cx + ox + 1, cy + oy), (cx + ox, cy + oy + 3), (cx + ox - 1, cy + oy)]))
                                 | shape(lambda d: d.line([(cx + ox - 2, cy + oy), (cx + ox + 2, cy + oy)], fill=255)), (170, 210, 255), shade=False)
        return L.image(outline=(race == "Demonborn"))
    return build

def L_aura(k):
    m = torso_mask(k) | head_mask(k) | leg_mask(k, "fl") | leg_mask(k, "bl") | arm_mask(k, "fa") | arm_mask(k, "ba")
    outer = dilate(m, 4) & ~dilate(m, 2)
    inner = dilate(m, 2) & ~m
    x0, y0, _, _ = k.head
    flames = shape(lambda d: spikes(d, (k.headC[0], y0 + 2), [(x0 - 2, y0 - 9), (x0 + 6, y0 - 13), (x0 + 13, y0 - 8)], 4)) & ~m
    img = np.zeros((FH, FW, 4), dtype=np.uint8)
    img[outer | flames] = (190, 190, 190, 150)
    img[inner] = (255, 255, 255, 210)
    return Image.fromarray(img, "RGBA")

# ---------------------------------------------------------------- layer table: key -> (builder, tint)
# tint names the colour the game multiplies the layer by: Skin, Hair, Eye, Outfit, Legs, Accent, Acc, Aura or nil (as drawn)
RACES_BACK = ["Astral", "Celestial", "Spiritborn"]
HAIR = ["Spiky", "Wild", "Long", "Ponytail", "Short", "Topknot", "Mohawk", "Twintails", "Slick", "Afro", "Bob"]
HAIR_BACK = ["Wild", "Long", "Ponytail", "Twintails", "Afro", "Bob"]
CLOTHES = ["Gi", "Jacket", "Robe", "Vest", "Bodysuit"]
EYES = ["Round", "Sharp", "Sleepy", "Determined"]
MARKS = ["Scar", "Freckles", "War Paint", "Blush", "Bandage", "Bloodline"]
ACC = ["Headband", "Scarf", "ShoulderPads", "Cape", "Mask"]

LAYERS = [("Aura", L_aura, "Aura")]
LAYERS += [(f"Acc.Cape", acc_layer("Cape"), "Acc")]
LAYERS += [(f"HairBack.{h}", hair_back(h), "Hair") for h in HAIR_BACK]
LAYERS += [(f"RaceBack.{r}", race_layer(r, False), None) for r in RACES_BACK]
LAYERS += [("Skin", L_skin, "Skin"), ("Legs", L_legs, "Legs"), ("Boots", L_boots, "Accent")]
LAYERS += [(f"Top.{c}", L_top(c), "Outfit") for c in CLOTHES]
LAYERS += [("Belt", L_belt, "Accent")]
LAYERS += [(f"Face.{e}", L_face(e), None) for e in EYES] + [("Face.Blink", L_face("Round", True), None)]
LAYERS += [(f"Iris.{e}", L_iris(e), "Eye") for e in EYES]
LAYERS += [(f"Mark.{m}", L_mark(m), None) for m in MARKS]
LAYERS += [(f"Hair.{h}", hair_front(h), "Hair") for h in HAIR]
LAYERS += [("RaceFront.Demonborn", race_layer("Demonborn", True), None)]
LAYERS += [("ArmFront", L_armF, "Skin")]
LAYERS += [(f"Sleeve.{c}", L_sleeveF(c), "Outfit") for c in CLOTHES if c != "Vest"]
LAYERS += [("Gloves", L_gloves, "Acc"), ("Gauntlets", L_gauntlet, None)]
LAYERS += [(f"Weapon.{w}", weapon(w), None) for w in ["Sword", "Staff", "Spear"]]
LAYERS += [(f"Acc.{a}", acc_layer(a), "Acc") for a in ACC if a != "Cape"]

def main():
    os.makedirs(OUT, exist_ok=True)
    skels = [Skel(POSES[p]) for p in ORDER]
    rows = {}
    for key, fn, _ in LAYERS:
        strip = Image.new("RGBA", (FW * len(ORDER), FH), (0, 0, 0, 0))
        for i, k in enumerate(skels):
            strip.alpha_composite(fn(k), (i * FW, 0))
        rows[key] = strip
    n = (len(LAYERS) + PER_ATLAS - 1) // PER_ATLAS
    atlases = [Image.new("RGBA", (FW * len(ORDER), FH * PER_ATLAS), (0, 0, 0, 0)) for _ in range(n)]
    lua = ["-- Generated by tools/character_art.py - do not edit by hand.",
           "-- Layer -> { atlas index, row, tint }. Frames are FrameW x FrameH, one column per pose in Poses order.",
           "return {", f"\tFrameW = {FW}, FrameH = {FH}, Atlases = {n},",
           "\tPoses = { " + ", ".join(f'"{p}"' for p in ORDER) + " },", "\tLayers = {"]
    for i, (key, _, tint) in enumerate(LAYERS):
        a, r = i // PER_ATLAS, i % PER_ATLAS
        atlases[a].alpha_composite(rows[key], (0, r * FH))
        t = f'"{tint}"' if tint else "nil"
        lua.append(f'\t\t["{key}"] = {{ {a + 1}, {r}, {t} }},')
    lua += ["\t},", "}", ""]
    for i, im in enumerate(atlases):
        im.save(os.path.join(OUT, f"atlas_{i + 1}.png"))
    open(os.path.join(ROOT, "src", "shared", "CharArtMap.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(lua))
    preview(rows)
    print(f"{len(LAYERS)} layers -> {n} atlases in {OUT}")

# ---------------------------------------------------------------- preview: tint + stack like the game does
SAMPLES = [
    dict(Skin=(241, 194, 150), Hair=(30, 30, 38), Eye=(60, 120, 255), Outfit=(255, 130, 30), Legs=(40, 70, 170), Accent=(40, 40, 48), Acc=(200, 30, 40),
         layers=["HairBack.Wild", "Skin", "Legs", "Boots", "Top.Gi", "Belt", "Face.Determined", "Iris.Determined", "Hair.Wild", "ArmFront", "Sleeve.Gi", "Acc.Headband"]),
    dict(Skin=(255, 224, 189), Hair=(255, 120, 200), Eye=(170, 80, 255), Outfit=(120, 50, 170), Legs=(40, 40, 48), Accent=(240, 200, 60), Acc=(240, 240, 240),
         layers=["HairBack.Twintails", "RaceBack.Celestial", "Skin", "Legs", "Boots", "Top.Robe", "Belt", "Face.Round", "Iris.Round", "Mark.Blush", "Hair.Twintails", "ArmFront", "Sleeve.Robe", "Weapon.Staff"]),
    dict(Skin=(141, 85, 52), Hair=(250, 250, 255), Eye=(220, 40, 40), Outfit=(40, 40, 48), Legs=(40, 40, 48), Accent=(200, 30, 40), Acc=(200, 30, 40),
         layers=["Acc.Cape", "HairBack.Long", "Skin", "Legs", "Boots", "Top.Jacket", "Belt", "Face.Sharp", "Iris.Sharp", "Mark.Scar", "Hair.Long", "RaceFront.Demonborn", "ArmFront", "Sleeve.Jacket", "Weapon.Sword"]),
    dict(Skin=(198, 134, 86), Hair=(255, 140, 40), Eye=(60, 200, 90), Outfit=(40, 150, 80), Legs=(40, 150, 80), Accent=(40, 40, 48), Acc=(80, 200, 220),
         layers=["Skin", "Legs", "Boots", "Top.Vest", "Belt", "Face.Sleepy", "Iris.Sleepy", "Hair.Mohawk", "ArmFront", "Gauntlets", "Acc.Scarf"]),
]

def preview(rows):
    scale = 4
    show = ["idle1", "run1", "punch1", "kick", "heavy", "cast", "hurt", "dash"]
    out = Image.new("RGBA", (FW * len(show), FH * len(SAMPLES)), (24, 28, 52, 255))
    for si, s in enumerate(SAMPLES):
        for ci, pose in enumerate(show):
            pi = ORDER.index(pose)
            for key in s["layers"]:
                fr = rows[key].crop((pi * FW, 0, pi * FW + FW, FH))
                tint = dict((k, t) for k, _, t in LAYERS)[key]
                if tint:
                    arr = np.array(fr).astype(float)
                    arr[..., :3] *= np.array(s[tint]) / 255
                    fr = Image.fromarray(arr.astype(np.uint8), "RGBA")
                out.alpha_composite(fr, (ci * FW, si * FH))
    out.resize((out.width * scale, out.height * scale), Image.NEAREST).save(os.path.join(OUT, "preview.png"))

if __name__ == "__main__":
    main()
