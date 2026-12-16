"""Benchmark character: original anime fighter, neutral idle, native 128 x 160 pixel art.

Built at native resolution on a fixed grid: hand-placed shapes, explicit pixel maps for the face,
a controlled indexed palette, rule-based cel shading clusters (light from the upper front) and
selective outlines (each part is outlined in a dark shade of its own ramp). No filters, no blur,
no downscaling.

Output: assets/characters/hero_idle.png (128 x 160, transparent)
        assets/characters/hero_idle_qc.png (quality preview: 1x, 2x, 4x on dark and light)
Run:    python tools/hero_sprite.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")
W, H = 128, 160

def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

# ---------------------------------------------------------------- palette: ramps (outline, deep, shade, base, light, shine)
RAMPS = {
    "skin":   ["#4a2522", "#9c5d4b", "#d18f6e", "#f2bf98", "#ffe2c6", "#fff2e4"],
    "hair":   ["#07080f", "#12142a", "#1e2342", "#2c3460", "#4a5a96", "#86a6e8"],
    "jacket": ["#090b16", "#121626", "#1b2138", "#26304f", "#3a4870", "#56689a"],
    "shirt":  ["#2e3140", "#6c7286", "#8d93a6", "#b9bfcf", "#e1e5ef", "#ffffff"],
    "pants":  ["#0b0b10", "#1a1a20", "#26272f", "#353743", "#4c4f5e", "#62667a"],
    "glove":  ["#0c0c12", "#22242e", "#363946", "#4a4e5e", "#6a7084", "#8e95ab"],
    "boot":   ["#08090e", "#15161d", "#1e2029", "#2a2d3a", "#40445a", "#596079"],
    "metal":  ["#2e3140", "#5a6074", "#8d93a6", "#c3c9d8", "#e8ecf5", "#ffffff"],
    "blue":   ["#071f4d", "#0f4fa8", "#1667d6", "#1e8cff", "#6fd0ff", "#d6f4ff"],
}
RAMPS["sleeve"] = RAMPS["jacket"]   # same colours, separate part so arms get a separation line over the coat
RAMPS = {k: [hexc(c) for c in v] for k, v in RAMPS.items()}
O, DEEP, SHADE, BASE, LIGHT, SHINE = range(6)

class Canvas:
    def __init__(self):
        self.rgb = np.zeros((H, W, 3), dtype=np.uint8)
        self.alpha = np.zeros((H, W), dtype=bool)
        self.part = np.full((H, W), "", dtype=object)    # which ramp owns each pixel (for outlines)

    def put(self, m, color, ramp):
        self.rgb[m] = color
        self.alpha |= m
        self.part[m] = ramp

def mask(fn):
    im = Image.new("L", (W, H), 0)
    fn(ImageDraw.Draw(im))
    return np.array(im) > 0

def poly(pts):
    return mask(lambda d: d.polygon(pts, fill=255))

def shift(m, dx, dy):
    o = np.zeros_like(m)
    ys = slice(max(dy, 0), H + min(dy, 0)); yd = slice(max(-dy, 0), H + min(-dy, 0))
    xs = slice(max(dx, 0), W + min(dx, 0)); xd = slice(max(-dx, 0), W + min(-dx, 0))
    o[ys, xs] = m[yd, xd]
    return o

def near_edge(m, dx, dy, n):
    """pixels of m within n steps of leaving m in direction (dx, dy)"""
    r = np.zeros_like(m)
    for i in range(1, n + 1):
        r |= m & ~shift(m, -dx * i, -dy * i)
    return r

def paint(cv, m, ramp, shadow=3, rim=1, sep=True, deep_edge=True, tone=0):
    """Cel-shade one part. Light comes from the upper right (the direction the fighter faces).
    tone shifts the whole ramp darker (parts that are further from the viewer)."""
    if not m.any():
        return
    R = RAMPS[ramp]
    t = lambda i: R[max(1, min(5, i - tone))]
    below = cv.alpha & (cv.part != ramp)
    cv.put(m, t(BASE), ramp)
    sh = near_edge(m, -1, 0, shadow) | near_edge(m, 0, 1, max(1, shadow - 1))   # back + underside
    cv.rgb[sh] = t(SHADE)
    if deep_edge:
        cv.rgb[near_edge(m, -1, 0, 1) & near_edge(m, 0, 1, 2)] = t(DEEP)
    if rim:
        lit = (near_edge(m, 1, 0, rim) | near_edge(m, 0, -1, rim)) & ~sh
        cv.rgb[lit] = t(LIGHT)
    if sep:   # dark separation line where this part overlaps another part
        edge = m & ~(shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1))
        line = edge & (shift(below, 1, 0) | shift(below, -1, 0) | shift(below, 0, 1) | shift(below, 0, -1))
        cv.rgb[line] = R[DEEP]

def dot(cv, pts, color, ramp=None):
    for x, y in pts:
        cv.rgb[y, x] = color
        cv.alpha[y, x] = True
        if ramp:
            cv.part[y, x] = ramp

def pixmap(cv, x0, y0, rows, key, ramp_for=None):
    """hand-placed pixel map: each character maps to a colour (space/. = skip)"""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in " .":
                continue
            c = key[ch]
            cv.rgb[y0 + j, x0 + i] = c
            cv.alpha[y0 + j, x0 + i] = True
            if ramp_for and ch in ramp_for:
                cv.part[y0 + j, x0 + i] = ramp_for[ch]

def limb(a, b, c, w0, w1, w2):
    def f(d):
        for (p, q, wa, wb) in ((a, b, w0, w1), (b, c, w1, w2)):
            v = np.array(q, float) - np.array(p, float)
            n = np.hypot(*v) or 1
            nx, ny = -v[1] / n, v[0] / n
            d.polygon([(p[0] + nx * wa / 2, p[1] + ny * wa / 2), (q[0] + nx * wb / 2, q[1] + ny * wb / 2),
                       (q[0] - nx * wb / 2, q[1] - ny * wb / 2), (p[0] - nx * wa / 2, p[1] - ny * wa / 2)], fill=255)
        r = w1 / 2
        d.ellipse([b[0] - r, b[1] - r, b[0] + r, b[1] + r], fill=255)
    return mask(f)

# ---------------------------------------------------------------- the fighter
def build():
    cv = Canvas()
    R = RAMPS

    # 1. lead arm (far side, screen right): raised guard, behind the torso
    far_arm = limb((80, 56), (92, 73), (97, 62), 12, 10, 9)
    paint(cv, far_arm, "sleeve", tone=1)
    paint(cv, poly([(92, 64), (99, 63), (100, 66), (93, 67)]), "blue", rim=0, shadow=0, sep=False, deep_edge=False)  # cuff piping
    far_fist = mask(lambda d: d.rounded_rectangle([91, 48, 104, 61], radius=3, fill=255))
    paint(cv, far_fist, "glove", tone=1)
    fingers = {"s": R["skin"][SHADE], "l": R["skin"][BASE], "d": R["skin"][DEEP]}
    pixmap(cv, 100, 49, ["ll", "dd", "ll", "dd", "ll", "dd", "sl"], fingers, {c: "skin" for c in "sld"})   # bare fingertips, knuckle gaps
    dot(cv, [(93, 50), (94, 50), (95, 50), (96, 50), (97, 50)], R["metal"][LIGHT])                         # knuckle plate
    dot(cv, [(93, 51), (97, 51)], R["metal"][SHADE])

    # 2. legs: rear leg (screen left) then lead leg, trousers tucked into boots
    rear_leg = limb((58, 90), (50, 117), (45, 140), 17, 13, 11)
    lead_leg = limb((75, 90), (84, 117), (88, 140), 17, 13, 11)
    paint(cv, rear_leg, "pants", shadow=4, tone=1)
    paint(cv, lead_leg, "pants", shadow=4)
    for (kx, ky) in ((50, 117), (84, 117)):   # knee folds
        dot(cv, [(kx - 3, ky + 2), (kx - 2, ky + 3), (kx - 1, ky + 3)], R["pants"][DEEP])
        dot(cv, [(kx + 2, ky - 2), (kx + 3, ky - 1)], R["pants"][LIGHT])
    hips = poly([(53, 84), (80, 84), (82, 96), (73, 98), (66, 92), (60, 98), (52, 96)])
    paint(cv, hips, "pants", shadow=3)

    rear_boot = poly([(38, 131), (51, 131), (51, 146), (58, 149), (59, 155), (35, 155), (36, 146)])
    lead_boot = poly([(82, 131), (95, 131), (95, 145), (104, 148), (106, 155), (80, 155), (81, 146)])
    paint(cv, rear_boot, "boot", shadow=3, tone=1)
    paint(cv, lead_boot, "boot", shadow=3)
    for (x0, x1, tone) in ((35, 59, 1), (80, 106, 0)):
        dot(cv, [(x, 154) for x in range(x0 + 1, x1)], R["blue"][SHADE + 1 - tone])                       # sole stripe
    for (x0, x1, y) in ((38, 51, 136), (82, 95, 136)):                                                     # strap + buckle
        dot(cv, [(x, y) for x in range(x0, x1)], R["boot"][DEEP])
        dot(cv, [(x, y + 1) for x in range(x0, x1)], R["boot"][LIGHT])
    pixmap(cv, 88, 135, ["mmm", "mLm", "mmm"], {"m": R["metal"][SHADE], "L": R["metal"][SHINE]})
    pixmap(cv, 44, 135, ["mmm", "mLm", "mmm"], {"m": R["metal"][DEEP], "L": R["metal"][LIGHT]})
    dot(cv, [(98, 149), (99, 149), (100, 150)], R["boot"][SHINE])                                          # toe cap shine

    # 3. jacket: fitted, open front, short split tails, electric-blue piping
    jacket = poly([(51, 53), (61, 50), (73, 50), (81, 53), (85, 59), (84, 71), (80, 83), (84, 97), (74, 98), (69, 89),
                   (63, 98), (50, 97), (53, 83), (49, 71), (48, 59)])
    paint(cv, jacket, "jacket", shadow=5)
    shirt = poly([(64, 51), (74, 50), (76, 60), (73, 83), (66, 83), (64, 66)])
    paint(cv, shirt, "shirt", shadow=2)
    for x, y in [(70, 56), (69, 61), (70, 66), (69, 71), (70, 76)]:          # ribbed shirt folds
        dot(cv, [(x, y), (x + 1, y)], R["shirt"][SHADE])
    for a, b in (((63, 51), (65, 84)), ((75, 50), (74, 84))):                # lapel piping
        m = mask(lambda d: d.line([a, b], fill=255))
        cv.rgb[m] = R["blue"][BASE]
    for a, b in (((62, 52), (64, 84)),):
        m = mask(lambda d: d.line([a, b], fill=255))
        cv.rgb[m] = R["blue"][LIGHT]
    for a, b in (((51, 96), (62, 97)), ((75, 97), (83, 96))):                 # hem piping
        m = mask(lambda d: d.line([a, b], fill=255))
        cv.rgb[m] = R["blue"][SHADE]
    for pts in ([(56, 62), (57, 66), (57, 70)], [(80, 62), (80, 67)], [(55, 88), (56, 93)], [(78, 89), (79, 94)]):   # cloth folds
        dot(cv, pts, R["jacket"][DEEP])
    dot(cv, [(82, 58), (83, 59), (83, 60)], R["jacket"][SHINE])               # chest rim light

    # 4. belt with a silver buckle and blue stitching
    belt = poly([(53, 82), (80, 82), (81, 86), (52, 86)])
    paint(cv, belt, "glove", shadow=2, rim=1)
    dot(cv, [(x, 84) for x in range(54, 80, 2)], R["blue"][SHADE])
    pixmap(cv, 69, 82, ["mmmm", "mLDm", "mDDm", "mmmm", "...."], {"m": R["metal"][BASE], "L": R["metal"][SHINE], "D": R["metal"][DEEP]})

    # 5. neck, head, standing collar
    collar_back = poly([(57, 41), (64, 39), (65, 52), (56, 54)])
    paint(cv, collar_back, "jacket", shadow=2, tone=1)
    neck = poly([(62, 42), (71, 44), (71, 52), (62, 52)])
    paint(cv, neck, "skin", shadow=4, rim=0)
    head = poly([(57, 30), (58, 25), (62, 21), (70, 20), (76, 23), (78, 29), (78, 35), (79, 38), (77, 40), (76, 43),
                 (72, 47), (68, 47), (63, 44), (59, 41), (57, 37)])
    paint(cv, head, "skin", shadow=3)
    cv.rgb[near_edge(head, 0, 1, 1) & (np.arange(W)[None, :] < 68)] = R["skin"][SHADE]   # jaw shadow
    pixmap(cv, 58, 33, ["ss", "sd", "sd", "ss"], {"s": R["skin"][SHADE], "d": R["skin"][DEEP]})   # ear
    collar_front = poly([(70, 46), (78, 44), (79, 52), (70, 53)])
    paint(cv, collar_front, "jacket", shadow=2)
    dot(cv, [(71, 46), (72, 46), (73, 45), (74, 45), (75, 45), (76, 44), (77, 44)], R["blue"][LIGHT])   # collar trim

    # 6. face: sharp eyes, angled brows, small nose, firm mouth (hand placed)
    K, w, h = R["hair"][O], (244, 246, 255), R["blue"][SHINE]
    key = {"K": K, "w": w, "d": R["blue"][DEEP], "b": R["blue"][BASE], "l": R["blue"][LIGHT], "h": h, "s": R["skin"][SHADE]}
    pixmap(cv, 63, 33, [".KKKKKK",
                        "KwwdhdK",
                        ".wwddb.",
                        "..sblb.",
                        "....ss."], key)          # near eye
    pixmap(cv, 73, 33, ["KKKK",
                        "wdhK",
                        "wdb.",
                        "sbl."], key)             # far eye
    brow = R["hair"][DEEP]
    dot(cv, [(62, 30), (63, 30), (64, 30), (65, 30), (66, 31), (67, 31), (68, 31), (69, 32)], brow)   # near brow
    dot(cv, [(73, 31), (74, 30), (75, 30), (76, 30)], brow)                                               # far brow
    dot(cv, [(78, 38), (77, 39)], R["skin"][DEEP])                                                        # nose
    dot(cv, [(78, 37)], R["skin"][LIGHT])
    dot(cv, [(72, 43), (73, 43), (74, 43)], (122, 58, 58))                                                # mouth
    dot(cv, [(73, 44)], R["skin"][SHADE])

    # 7. pendant: original accessory (a small rift crystal on a cord)
    dot(cv, [(65, 53), (66, 55), (67, 57), (73, 53), (72, 55), (71, 57)], R["metal"][SHADE])
    pixmap(cv, 68, 57, [".b.", "bhb", "bLb", ".d."], {"b": R["blue"][BASE], "h": R["blue"][SHINE], "L": R["blue"][LIGHT], "d": R["blue"][DEEP]})

    # 8. rear arm (near the viewer): bent guard in front of the chest
    near_arm = limb((53, 57), (55, 80), (71, 69), 13, 11, 10)
    paint(cv, near_arm, "sleeve", shadow=4)
    paint(cv, poly([(66, 67), (70, 64), (72, 69), (68, 72)]), "blue", rim=0, shadow=1, sep=False, deep_edge=False)
    near_fist = mask(lambda d: d.rounded_rectangle([67, 57, 81, 71], radius=3, fill=255))
    paint(cv, near_fist, "glove", shadow=3)
    pixmap(cv, 77, 58, ["ll", "dd", "ll", "dd", "ll", "dd", "ll", "ss"], fingers, {c: "skin" for c in "sld"})
    dot(cv, [(69, 59), (70, 59), (71, 59), (72, 59), (73, 59), (74, 59)], R["metal"][SHINE])
    dot(cv, [(69, 60), (74, 60)], R["metal"][SHADE])
    dot(cv, [(70, 64), (71, 65), (72, 65)], R["glove"][DEEP])          # thumb crease

    # 9. hair: individual locks, darker underside, broken highlight band, spikes up and back
    locks = [
        [(55, 36), (51, 27), (54, 19), (60, 14), (70, 13), (78, 16), (81, 22), (81, 28), (76, 25), (70, 22), (62, 23), (59, 28), (59, 38)],  # crown
        [(52, 24), (62, 15), (46, 10), (38, 7), (47, 15)],   # spikes sweeping up/back (wide bases)
        [(57, 18), (68, 13), (60, 4), (54, 0), (56, 9)],
        [(64, 14), (77, 16), (77, 5), (75, 0), (70, 8)],
        [(73, 15), (82, 24), (89, 15), (94, 8), (84, 12)],
        [(51, 29), (58, 18), (44, 18), (32, 18), (43, 23)],
        [(51, 35), (56, 24), (43, 29), (34, 34), (44, 34)],
        [(54, 39), (59, 30), (50, 38), (45, 47), (52, 43)],   # nape
        [(57, 29), (61, 29), (61, 43), (58, 40)], # side lock over the ear
        [(60, 22), (66, 22), (61, 33)],           # bangs (one falls between the eyes)
        [(64, 22), (70, 22), (66, 31)],
        [(68, 22), (74, 23), (71, 37)],
        [(72, 23), (78, 25), (77, 32)],
        [(76, 24), (81, 27), (83, 35)],
    ]
    shine_band = np.zeros((H, W), dtype=bool)
    shine_band[15:21, :] = True
    for i, pts in enumerate(locks):
        m = poly(pts)
        paint(cv, m, "hair", shadow=2 if i else 3, rim=1)
        hl = near_edge(m, 1, 0, 2) & near_edge(m, 0, -1, 3) & shine_band
        cv.rgb[hl] = R["hair"][LIGHT]
    dot(cv, [(63, 16), (64, 16), (65, 17), (71, 16), (72, 16), (73, 17), (57, 19), (58, 19)], R["hair"][SHINE])   # sheen clusters

    # 10. selective outline: transparent pixels next to a part take that part's outline colour
    out = np.zeros((H, W), dtype=bool)
    col = np.zeros((H, W, 3), dtype=np.uint8)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nb = shift(cv.alpha, dx, dy) & ~cv.alpha & ~out
        src_y, src_x = np.nonzero(nb)
        for y, x in zip(src_y, src_x):
            ramp = cv.part[y - dy, x - dx] or "hair"
            col[y, x] = RAMPS[ramp][O]
        out |= nb
    cv.rgb[out] = col[out]
    cv.alpha |= out

    img = np.zeros((H, W, 4), dtype=np.uint8)
    img[..., :3] = cv.rgb
    img[..., 3] = np.where(cv.alpha, 255, 0)
    return Image.fromarray(img, "RGBA")

def qc(sprite):
    """1x and 2x (gameplay size) on dark and light, plus a 4x nearest-neighbour close look"""
    pad = 16
    dark, light = (24, 26, 46, 255), (214, 220, 232, 255)
    big = sprite.resize((W * 4, H * 4), Image.NEAREST)
    mid = sprite.resize((W * 2, H * 2), Image.NEAREST)
    width = pad * 5 + W * 2 + W * 2 * 2 + big.width
    sheet = Image.new("RGBA", (width, H * 4 + pad * 2), (40, 40, 48, 255))
    x = pad
    for bg in (dark, light):
        tile = Image.new("RGBA", (W, H), bg)
        tile.alpha_composite(sprite)
        sheet.alpha_composite(tile, (x, pad))
        x += W + pad
    for bg in (dark, light):
        tile = Image.new("RGBA", mid.size, bg)
        tile.alpha_composite(mid)
        sheet.alpha_composite(tile, (x, pad))
        x += mid.width + pad
    tile = Image.new("RGBA", big.size, dark)
    tile.alpha_composite(big)
    sheet.alpha_composite(tile, (x, pad))
    return sheet

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    s = build()
    s.save(os.path.join(OUT, "hero_idle.png"))
    qc(s).save(os.path.join(OUT, "hero_idle_qc.png"))
    colours = len({tuple(c) for c in np.array(s).reshape(-1, 4) if c[3]})
    print("hero_idle.png", s.size, "colours used:", colours)
