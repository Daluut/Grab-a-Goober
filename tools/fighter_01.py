"""Fighter 01: original anime fighter in the chunky retro anime-sprite style, fully animated.

Sprite standard:
  frame 64 x 72, transparent; character about 60 px tall, feet on y = 67 (room above for jumps
  and uppercuts, room in front for punches and kicks); solid near-black outline all round and black
  lines between overlapping parts; flat cel colours (base + one shadow, highlights on hair and skin);
  drawn at native resolution with tools/pixelkit.py, shown with nearest-neighbour scaling only.

The approved idle drawing is a rig: head, torso lean, shoulders, elbows, wrists, hips, knees, ankles,
foot angle and hair/cloth sway are pose values. Animations are keyframes tweened with easing (plus
procedural walk and run cycles), so every frame keeps the same proportions, hair, outfit and pixel density.

Output:
  assets/characters/fighter_01_sheet.png   all frames, facing right, then the same frames mirrored (facing left)
  assets/characters/fighter_01_idle.png    the approved idle frame (64 x 72)
  assets/characters/fighter_01_preview.png every animation in a row at 3x (for review)
  assets/characters/fighter_01.gif         animated preview at 4x
  src/shared/FighterSheet.lua               frame layout + animation table for the game
Run:    python tools/fighter_01.py
"""
import math
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pixelkit as pk
from pixelkit import blob, ribbon

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")
LUA = os.path.join(ROOT, "src", "shared", "FighterSheet.lua")
INK = "#0e0c14"
FW, FH = 64, 72
OX, OY = 8, 6            # rig space (the approved 48 x 64 drawing) -> frame space
SHEET_W = 1024

pk.configure(FW, FH, {
    "skin":  [INK, "#a8644c", "#d89a78", "#f6c9a4", "#ffe3cc", "#fff4e8"],
    "hair":  [INK, "#5d5878", "#8d88a8", "#c4c1d8", "#e8e7f3", "#ffffff"],
    "gi":    [INK, "#0d3438", "#185a5f", "#238088", "#3aa7a8", "#6fd0c8"],
    "under": [INK, "#121319", "#1c1e27", "#2c2f3c", "#454a5c", "#5f6578"],
    "red":   [INK, "#6a1220", "#a01e2c", "#d23440", "#f0605a", "#ff9a8a"],
    "pants": [INK, "#1e1d25", "#2d2c37", "#43424f", "#5c5b6a", "#777686"],
    "wrap":  [INK, "#857560", "#b3a283", "#e2d4b4", "#f3ead2", "#fffaee"],
    "shoe":  [INK, "#17151b", "#24212a", "#36323d", "#4f4a57", "#6e6878"],
    "eye":   [INK, "#3d1f5c", "#6c3aa6", "#9b6ad6", "#ffffff", "#ffffff"],
})

FLAT = (0.0, 0.48, 0.97, 0.99)
SHINY = (0.0, 0.45, 0.88, 0.97)

# ---------------------------------------------------------------- the rig's rest pose (the approved idle)
BASE = dict(
    tx=0.0, ty=0.0, lean=0.0, hx=0.0, hy=0.0,          # body offset, torso lean (px at the shoulders), head offset
    nk=(19.5, 49.0), na=(17.0, 55.0), nf=0.0,         # near leg: knee, ankle, foot angle (deg, + = toe down)
    fk=(31.0, 49.0), fa=(32.0, 55.0), ff=0.0,         # far leg
    ne=(14.0, 33.0), nw=(15.0, 38.0),                  # near arm: elbow, wrist
    fe=(35.0, 32.0), fw=(36.0, 37.0),                  # far arm
    sway=0.0, lift=0.0,                                # hair / headband / belt tails: trail back, float up
    face="normal",
)

def pose(**kw):
    p = dict(BASE)
    p.update(kw)
    return p

def build(p):
    s = pk.Sprite()
    K = lambda r, l: (r, l)
    tx, ty, lean = p["tx"], p["ty"], p["lean"]

    def T(pts):                                   # torso group: shift + lean (shear above the hips)
        return [(x + tx + lean * (42 - y) / 18 + OX, y + ty + OY) for x, y in pts]
    hxo, hyo = tx + lean + p["hx"], ty + p["hy"]
    def Hd(pts):                                  # head group
        return [(x + hxo + OX, y + hyo + OY) for x, y in pts]
    def A(pts):                                   # absolute (limbs)
        return [(x + OX, y + OY) for x, y in pts]
    def trail(pts, k=1.0):                        # tips trail behind and float with sway / lift
        n = len(pts) - 1
        return [(x - p["sway"] * k * i / n, y - p["lift"] * k * i / n) for i, (x, y) in enumerate(pts)]
    def P(hm, ramp, **kw):
        return s.part(hm, ramp, **{"line": 0, "levels": FLAT, "radius": 2, **kw})
    def stamp(x, y, rows, key):
        s.stamp(int(round(x)), int(round(y)), rows, key)

    nsh = T([(17, 27)])[0]; fsh = T([(32, 27)])[0]
    nhip = (21 + tx + OX, 42 + ty + OY); fhip = (28 + tx + OX, 42 + ty + OY)
    lerp = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

    def leg(hip, knee, ankle, ang, bias):
        knee, ankle = A([knee])[0], A([ankle])[0]
        P(ribbon([hip, knee, ankle], [7, 5.5, 5], True), "pants", bias=bias)
        d = np.array(ankle) - np.array(knee)
        d = d / (np.linalg.norm(d) + 1e-9) * 2
        P(ribbon([(ankle[0] - d[0], ankle[1] - d[1]), (ankle[0] + d[0], ankle[1] + d[1])], [5, 4.5]), "wrap", bias=bias - 0.05)
        a = math.radians(ang)
        ca, sa = math.cos(a), math.sin(a)
        shoe = [(-3, 1), (2, 1), (3, 3), (6, 4), (6, 6), (-4, 6)]
        P(blob([(ankle[0] + x * ca - y * sa, ankle[1] + x * sa + y * ca) for x, y in shoe]), "shoe", bias=bias)

    def arm(sh, elbow, wrist, bias, sleeve_from):
        elbow, wrist = A([elbow])[0], A([wrist])[0]
        P(ribbon([sh, elbow, wrist], [4.5, 4, 3.5], True), "under", bias=bias)
        P(ribbon([sleeve_from, lerp(sh, elbow, 0.55)], [5.5, 5]), "gi", bias=bias)
        F = {"S": K("skin", 3), "s": K("skin", 2), "L": K("skin", 4)}
        stamp(wrist[0] - 2, wrist[1] - 0.5, [".LS.", "SSSs", "sSss", ".ss."], F)

    # ---- behind the body: ponytail, headband tails, far arm
    P(ribbon(Hd(trail([(19, 10), (14, 11), (11, 15), (10, 20)])), [5, 4, 3, 1]), "hair", levels=SHINY, shine=True)
    P(ribbon(Hd(trail([(18, 12), (13, 10), (9, 9)], 1.4)), [2.2, 2, 1]), "red")
    P(ribbon(Hd(trail([(18, 13), (14, 15), (12, 18)], 1.4)), [2.2, 2, 1]), "red", bias=-0.1)
    arm(fsh, p["fe"], p["fw"], -0.1, (fsh[0] - 1, fsh[1] - 1))

    # ---- legs
    leg(fhip, p["fk"], p["fa"], p["ff"], -0.05)
    leg(nhip, p["nk"], p["na"], p["nf"], 0.0)

    # ---- torso
    P(blob(T([(20, 24), (16, 26), (15, 30), (17, 35), (19, 40), (21, 43), (25, 44), (29, 43), (31, 40),
              (31, 35), (33, 30), (32, 26), (28, 24)])), "gi", radius=3)
    P(blob(T([(22, 23), (28, 23), (26, 29), (25, 29)])), "under")
    P(ribbon(T([(22, 24), (25, 30), (30, 35)]), [2, 2, 2]), "under")
    P(blob(T([(18, 37), (32, 36), (32, 39), (18, 40)])), "red", levels=SHINY, shine=True)
    P(blob(T([(15, 37), (19, 37), (19, 40), (16, 41)])), "red")
    P(ribbon(T(trail([(17, 40), (16, 43), (15, 46)], 0.8)), [2, 2, 1]), "red", bias=-0.1)

    # ---- neck, head, face
    P(blob(T([(23, 20), (27, 20), (27, 24), (23, 24)])), "skin", bias=-0.3)
    P(blob(Hd([(24, 7), (30, 8), (32, 11), (32, 15), (33, 17), (32, 19), (31, 21), (28, 23), (24, 23), (21, 21),
               (19, 17), (19, 11), (21, 8)])), "skin", radius=2, bias=0.1, levels=SHINY)
    E = {"K": K("eye", 0), "W": K("eye", 4), "I": K("eye", 2), "i": K("eye", 3), "s": K("skin", 2), "L": K("skin", 4),
         "m": K("red", 1), "b": K("hair", 0), "o": K("red", 2)}
    fx, fy = hxo + OX, hyo + OY
    if p["face"] == "shut":                       # hurt / knocked out: eyes squeezed shut
        stamp(21 + fx, 16 + fy, ["KKKK"], E)
        stamp(29 + fx, 16 + fy, ["KK"], E)
        stamp(28 + fx, 20 + fy, ["mm", "mm"], E)
    else:
        stamp(21 + fx, 15 + fy, ["KKKK", "WIIK", ".Wi."], E)
        stamp(29 + fx, 15 + fy, ["KK", "IK", "i."], E)
        stamp(28 + fx, 21 + fy, ["mo", "mm"] if p["face"] == "shout" else ["mm"], E)
    stamp(21 + fx, 13 + fy, ["bb.."], E)
    stamp(29 + fx, 13 + fy, ["bb"], E)
    stamp(32 + fx, 18 + fy, ["s"], E)
    stamp(22 + fx, 19 + fy, ["L"], E)

    # ---- hair
    HP = dict(levels=SHINY, shine=True)
    P(blob(Hd([(17, 19), (16, 11), (19, 6), (26, 4), (32, 6), (34, 10), (33, 12), (28, 11), (22, 12), (20, 17)])), "hair", radius=3, line=None, **HP)
    for pts in ([(20, 8), (17, 4.5), (15, 2.5)], [(24, 6), (24, 3.5), (23, 2)], [(28, 6), (30, 3.5), (31, 2)],
                [(32, 8), (35, 5), (38, 4)], [(33, 11), (37, 11), (40, 13)], [(18, 11), (14, 8), (11, 7)]):
        P(ribbon(Hd(trail(pts, 0.35)), [5, 3, 1]), "hair", **HP)
    P(ribbon(Hd([(18, 12), (25, 11), (33, 11)]), [2.2, 2.2, 2.2]), "red", line=None, levels=SHINY, shine=True)
    P(blob(Hd([(16, 11), (19, 11), (19, 14), (16, 14)])), "red")
    P(ribbon(Hd([(23, 12), (24, 14.5)]), [3, 1]), "hair", line=None, **HP)
    P(ribbon(Hd([(27, 12), (28.5, 14.5)]), [3, 1]), "hair", line=None, **HP)
    P(ribbon(Hd([(32, 12), (33.5, 15)]), [3, 1]), "hair", line=None, **HP)
    P(ribbon(Hd([(20, 13), (19.5, 19)]), [3, 1]), "hair", **HP)

    # ---- near arm (in front)
    arm(nsh, p["ne"], p["nw"], 0.0, (nsh[0] + 1, nsh[1] - 1))

    s.clusters(passes=2)
    return s.render(soft=False)

def lying():
    """knocked-down frame: the rest pose turned on its back (an exact 90-degree turn keeps every pixel square)"""
    im = build(pose(face="shut", ne=(17, 34), nw=(18, 40), fe=(31, 34), fw=(31, 40),
                    nk=(21, 49), na=(20, 56), fk=(28, 49), fa=(28, 56)))
    im = im.crop(im.getbbox()).transpose(Image.ROTATE_90)
    out = Image.new("RGBA", (FW, FH))
    out.alpha_composite(im, ((FW - im.width) // 2, 61 + OY - im.height + 2))
    return out

# ---------------------------------------------------------------- tweening
def ease(t):
    return t * t * (3 - 2 * t)

def mix(a, b, t):
    out = {}
    for k, v in a.items():
        w = b[k]
        if isinstance(v, tuple):
            out[k] = (v[0] + (w[0] - v[0]) * t, v[1] + (w[1] - v[1]) * t)
        elif isinstance(v, str):
            out[k] = w if t >= 0.5 else v
        else:
            out[k] = v + (w - v) * t
    return out

def seq(start, *steps):
    """start pose, then (pose, frames) steps: each step eases from the previous pose over that many frames"""
    frames, cur = [start], start
    for target, n in steps:
        for i in range(1, n + 1):
            frames.append(mix(cur, target, ease(i / n)))
        cur = target
    return frames

def cycle(n, fn):
    return [fn(2 * math.pi * i / n) for i in range(n)]

def gait(ph, stride, lift, lean, bob, arm_swing, run):
    p = pose(lean=lean, hx=1 if run else 0, sway=2 + (1 if run else 0) + math.sin(ph * 2) * 0.5)
    p["ty"] = -round(bob * abs(math.sin(ph)))
    for side, base_x, hip, off in (("n", 18.5, (21, 42), 0.0), ("f", 30.0, (28, 42), math.pi)):
        q = ph + off
        ax = base_x + stride * math.sin(q)
        up = max(0.0, math.cos(q))
        ay = 55 - lift * up
        hx_, hy_ = hip[0] + p["tx"], hip[1] + p["ty"]
        kx = (hx_ + ax) / 2 + 1.5 + (2.5 if run else 1.2) * up
        ky = (hy_ + ay) / 2 - (1.5 * up if run else 0.5 * up)
        p[side + "k"], p[side + "a"] = (kx, ky), (ax, ay)
        p[side + "f"] = 25 * up if run else 10 * up
    if run:   # pumping bent arms
        p["ne"], p["nw"] = (16 - 3 * math.sin(ph), 33), (20 - 6 * math.sin(ph), 31 - 1.5 * math.cos(ph))
        p["fe"], p["fw"] = (33 + 2 * math.sin(ph), 33), (35 + 5 * math.sin(ph), 31 + 1.5 * math.cos(ph))
    else:
        p["ne"], p["nw"] = (14 - arm_swing * 0.4 * math.sin(ph), 33), (15 - arm_swing * math.sin(ph), 38)
        p["fe"], p["fw"] = (35 + arm_swing * 0.4 * math.sin(ph), 32), (36 + arm_swing * math.sin(ph), 37)
    return p

# ---------------------------------------------------------------- the animation set
def animations():
    B = pose()
    guard = dict(ne=(17, 31), nw=(21, 27), fe=(37, 31), fw=(40, 28))
    A = {}
    breathe = pose(ty=1, nw=(15, 39), fw=(36, 38), ne=(14, 34), fe=(35, 33), sway=1, lift=-0.5)
    A["idle"] = (seq(B, (breathe, 4), (B, 4))[:-1], 8, True)
    A["walk"] = (cycle(8, lambda ph: gait(ph, 4, 2.5, 1, 1, 2.5, False)), 10, True)
    A["run"] = (cycle(8, lambda ph: gait(ph, 7, 4, 3.5, 1, 0, True)), 15, True)

    crouch = pose(ty=3, nk=(21, 50), fk=(33, 50), lean=1, nw=(13, 40), fw=(35, 40), sway=1)
    tuck = pose(ty=-3, lean=1, nk=(24, 43), na=(19, 49), nf=30, fk=(34, 42), fa=(31, 49), ff=30,
                ne=(12, 29), nw=(11, 34), fe=(37, 27), fw=(39, 21), sway=1, lift=-2)
    A["jump"] = (seq(crouch, (tuck, 3)), 16, False)
    fall1 = pose(ty=-1, nk=(20, 48), na=(17, 55), nf=15, fk=(32, 47), fa=(35, 52), ff=20,
                 ne=(11, 29), nw=(8, 32), fe=(38, 29), fw=(42, 31), sway=0, lift=2.5)
    fall2 = pose(**{**fall1, "lift": 3.5, "nw": (8, 31), "fw": (42, 30)})
    A["fall"] = (seq(fall1, (fall2, 2), (fall1, 2))[:-1], 8, True)

    jab_a = pose(lean=-1, **{**guard, "fw": (37, 31), "fe": (35, 32)})
    jab = pose(lean=2, tx=1, ne=(17, 31), nw=(21, 28), fe=(41, 29), fw=(47, 28), sway=1)
    A["light1"] = (seq(B, (jab_a, 1), (jab, 1), (jab, 1), (pose(**guard), 2)), 20, False)
    cross_a = pose(lean=-1, ne=(13, 31), nw=(15, 34), fe=(37, 31), fw=(40, 28))
    cross = pose(lean=3, tx=2, ne=(26, 30), nw=(39, 28), fe=(35, 32), fw=(34, 30), nk=(20, 49), na=(16, 55), sway=1.5)
    A["light2"] = (seq(pose(**guard), (cross_a, 1), (cross, 1), (cross, 1), (pose(**guard), 2)), 20, False)
    kick_a = pose(ty=1, lean=-1, fk=(33, 46), fa=(31, 52), ff=20, **guard)
    kick = pose(lean=-3, tx=-1, fk=(37, 41), fa=(46, 38), ff=-75, nk=(19, 49), na=(17, 55),
                ne=(16, 30), nw=(20, 26), fe=(33, 31), fw=(35, 27), sway=2)
    A["light3"] = (seq(pose(**guard), (kick_a, 1), (kick, 1), (kick, 1), (pose(**guard), 2)), 20, False)
    upper_a = pose(ty=2, lean=-1, nk=(20, 50), fk=(32, 50), ne=(14, 35), nw=(16, 40), fe=(37, 31), fw=(40, 28))
    upper = pose(ty=-1, lean=1, ne=(25, 27), nw=(28, 16), fe=(36, 33), fw=(36, 29), face="shout", sway=1, lift=1)
    A["light4"] = (seq(pose(**guard), (upper_a, 1), (upper, 1), (upper, 1), (pose(**guard), 2)), 20, False)

    wind = pose(lean=-4, tx=-1, ty=1, ne=(11, 31), nw=(8, 27), fe=(37, 31), fw=(40, 29), nk=(19, 50), fk=(32, 50), sway=-1)
    wind2 = pose(**{**wind, "lean": -5, "nw": (7, 26)})
    heavy = pose(lean=5, tx=3, ty=1, ne=(29, 30), nw=(45, 29), fe=(33, 33), fw=(32, 30),
                 nk=(18, 50), na=(12, 55), nf=10, fk=(36, 49), fa=(39, 55), face="shout", sway=3)
    A["windup"] = (seq(B, (wind, 2), (wind2, 1)), 12, False)
    A["heavy"] = (seq(wind, (wind2, 1), (heavy, 1), (heavy, 2), (pose(**guard), 3)), 16, False)
    launch_a = pose(ty=3, lean=-1, nk=(21, 51), fk=(33, 51), ne=(14, 36), nw=(17, 41), fe=(37, 31), fw=(40, 28))
    launch = pose(ty=-4, lean=1, ne=(26, 22), nw=(29, 9), fe=(35, 31), fw=(35, 27), nk=(20, 47), na=(18, 54),
                  fk=(32, 46), fa=(33, 52), ff=20, face="shout", sway=1, lift=2)
    A["launcher"] = (seq(B, (launch_a, 2), (launch, 1), (launch, 2)), 16, False)
    air = pose(ty=-2, lean=-2, nk=(24, 44), na=(19, 49), nf=30, fk=(37, 42), fa=(45, 44), ff=-60,
               ne=(15, 29), nw=(19, 25), fe=(33, 30), fw=(31, 26), sway=2, lift=1)
    A["air"] = (seq(tuck, (air, 2), (air, 1)), 18, False)

    block = pose(lean=-1, ty=2, nk=(20, 50), fk=(32, 50), ne=(26, 31), nw=(30, 22), fe=(37, 30), fw=(34, 23), hy=1)
    A["block"] = (seq(B, (block, 2)), 18, False)
    hurt = pose(lean=-4, tx=-1, hx=-2, hy=1, ne=(11, 30), nw=(7, 33), fe=(36, 30), fw=(39, 34), nk=(20, 50), fk=(31, 49),
                face="shut", sway=-2, lift=1)
    A["hurt"] = (seq(hurt, (pose(**{**hurt, "lean": -2, "hx": -1}), 2)), 14, False)
    kneel = pose(ty=6, lean=2, hy=1, nk=(22, 56), na=(14, 58), nf=60, fk=(32, 52), fa=(31, 58), ne=(14, 38), nw=(15, 44),
                 fe=(34, 38), fw=(34, 44), face="shut", sway=-1)
    A["ko"] = (seq(hurt, (kneel, 2)) + ["LYING", "LYING"], 8, False)

    cast_a = pose(lean=-2, ty=1, ne=(14, 35), nw=(16, 39), fe=(31, 37), fw=(29, 39), nk=(19, 50), fk=(32, 50), sway=0)
    cast = pose(lean=3, tx=1, ne=(29, 31), nw=(42, 31), fe=(40, 29), fw=(46, 29), face="shout", sway=2,
                nk=(19, 49), na=(15, 55), fk=(34, 49), fa=(37, 55))
    A["cast"] = (seq(B, (cast_a, 2), (cast, 1), (cast, 2)), 16, False)
    power = pose(ty=2, hy=1, nk=(17, 50), na=(14, 55), fk=(34, 50), fa=(36, 55), ne=(12, 33), nw=(12, 40),
                 fe=(38, 33), fw=(38, 40), lift=2, face="shout")
    A["charge"] = (seq(power, (pose(**{**power, "lift": 4, "ty": 1}), 2), (power, 2))[:-1], 10, True)
    dash = pose(lean=6, tx=2, ty=1, nk=(14, 50), na=(7, 54), nf=40, fk=(34, 47), fa=(37, 54), ff=10,
                ne=(12, 33), nw=(7, 35), fe=(29, 33), fw=(25, 36), sway=5, lift=-1)
    A["dash"] = (seq(B, (dash, 2), (dash, 1)), 18, False)
    A["rush"] = (seq(dash, (jab, 2), (jab, 2)), 16, False)
    return A

# ---------------------------------------------------------------- output
def main():
    os.makedirs(OUT, exist_ok=True)
    anims = animations()
    frames, table, cache = [], {}, {}
    for name, (poses, fps, loop) in anims.items():
        idx = []
        for p in poses:
            key = repr(p) if p != "LYING" else "LYING"
            if key not in cache:
                cache[key] = len(frames)
                frames.append(lying() if p == "LYING" else build(p))
            idx.append(cache[key] + 1)
        table[name] = (fps, loop, idx)
    n = len(frames)
    cols = SHEET_W // FW
    rows = math.ceil(2 * n / cols)
    assert rows * FH <= 1024, "sheet too tall: %d frames" % n
    sheet = Image.new("RGBA", (cols * FW, rows * FH))
    for i, f in enumerate(frames + [f.transpose(Image.FLIP_LEFT_RIGHT) for f in frames]):
        sheet.alpha_composite(f, ((i % cols) * FW, (i // cols) * FH))
    sheet.save(os.path.join(OUT, "fighter_01_sheet.png"))
    frames[table["idle"][2][0] - 1].save(os.path.join(OUT, "fighter_01_idle.png"))

    # review sheet: one row per animation, 3x
    names = list(table)
    longest = max(len(v[2]) for v in table.values())
    prev = Image.new("RGBA", (longest * FW * 3, len(names) * FH * 3), (236, 232, 222, 255))
    for r, nm in enumerate(names):
        for c, i in enumerate(table[nm][2]):
            prev.alpha_composite(frames[i - 1].resize((FW * 3, FH * 3), Image.NEAREST), (c * FW * 3, r * FH * 3))
    prev.save(os.path.join(OUT, "fighter_01_preview.png"))

    # animated preview: a short showreel at 4x
    reel, durs = [], []
    for nm, reps in (("idle", 2), ("walk", 2), ("run", 3), ("jump", 1), ("fall", 2), ("light1", 1), ("light2", 1),
                     ("light3", 1), ("light4", 1), ("heavy", 1), ("launcher", 1), ("air", 1), ("block", 1),
                     ("cast", 1), ("charge", 2), ("dash", 1), ("rush", 1), ("hurt", 1), ("ko", 1)):
        fps, loop, idx = table[nm]
        for _ in range(reps):
            for i in idx:
                bg = Image.new("RGBA", (FW, FH), (236, 232, 222, 255))
                bg.alpha_composite(frames[i - 1])
                reel.append(bg.resize((FW * 4, FH * 4), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
                durs.append(int(1000 / fps))
        durs[-1] += 250
    reel[0].save(os.path.join(OUT, "fighter_01.gif"), save_all=True, append_images=reel[1:], duration=durs, loop=0, disposal=2)

    # game data
    lines = ["--[[ GENERATED by tools/fighter_01.py: do not edit by hand.",
             "\tSprite sheet layout for fighter_01_sheet.png: frames are FrameW x FrameH, Cols per row, left to right.",
             "\tFrames 1..Count face right; frame i + Count is the same frame mirrored (facing left).",
             "\tAnims: name -> { Fps, Loop, Frames = { frame numbers } } ]]",
             "return {",
             "\tFrameW = %d," % FW, "\tFrameH = %d," % FH, "\tCols = %d," % cols, "\tCount = %d," % n,
             "\tFootY = %d, -- feet rest on this row" % (61 + OY + 1),
             "\tAnims = {"]
    for nm, (fps, loop, idx) in table.items():
        lines.append("\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
    lines += ["\t},", "}", ""]
    open(LUA, "w").write("\n".join(lines))
    print("frames:", n, "sheet:", sheet.size, "anims:", {k: len(v[2]) for k, v in table.items()})

if __name__ == "__main__":
    main()
