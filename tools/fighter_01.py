"""Fighter 01: original compact anime fighter, three-quarter combat idle.

Standard for every character sprite:
  native canvas 96 x 128, transparent; character about 110 px tall, ground line y = 121;
  drawn at native resolution with tools/pixelkit.py (no illustration is shrunk); shown with
  nearest-neighbour scaling only.

Design: silver hair in a high swept style with a short ponytail, red headband with trailing tails,
violet eyes, teal wrap-collar fighting top with short sleeves over a black under-layer, red belt,
wrapped wrists and shins, charcoal trousers, light martial-arts shoes.

Output: assets/characters/fighter_01_idle.png (96 x 128) and fighter_01_idle_x4.png (384 x 512)
Run:    python tools/fighter_01.py
"""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pixelkit as pk
from pixelkit import blob, ribbon

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters")

pk.configure(96, 128, {
    "skin":  ["#3d1f1c", "#8a4c3e", "#c47d62", "#eab08f", "#f8d2b4", "#fff0e2"],
    "hair":  ["#241f33", "#4b4562", "#7a7493", "#aaa6c2", "#d6d4e8", "#ffffff"],
    "gi":    ["#06191b", "#0d2f33", "#154449", "#1f5d63", "#2f8086", "#55aeae"],
    "under": ["#07080c", "#101219", "#191c26", "#252935", "#3a3f4f", "#575d70"],
    "red":   ["#2a060b", "#5e0f19", "#8f1a26", "#bf2a33", "#e5534f", "#ff9a8a"],
    "pants": ["#0c0c11", "#19181f", "#25242d", "#33323d", "#4a4956", "#666573"],
    "wrap":  ["#40352a", "#857560", "#ae9d82", "#d3c4a6", "#ece2c8", "#fffaee"],
    "shoe":  ["#0b0a0d", "#1a181d", "#29262c", "#3a363d", "#544f57", "#78727b"],
    "eye":   ["#170d1f", "#3d1f5c", "#6a35a0", "#a06ad8", "#f4f0f6", "#ffffff"],
})

def build():
    s = pk.Sprite()
    K = lambda r, l: (r, l)

    # ---- behind the body: ponytail, headband tails, far arm ------------------------------------
    s.part(ribbon([(43, 17), (36, 17), (31, 21), (28, 27), (28, 33)], [7, 7, 6, 4, 1]), "hair", radius=3, line=0, bias=-0.08, shine=True)
    s.part(ribbon([(42, 21), (36, 22), (31, 26), (29, 30)], [3, 3, 2, 1]), "red", radius=1, line=0, bias=-0.05)
    s.part(ribbon([(42, 20), (35, 16), (29, 15)], [3, 3, 1]), "red", radius=1, line=0)

    s.part(ribbon([(58, 43), (63, 49), (66, 53)], [8, 7, 7], True), "under", radius=3, bias=-0.1)          # far upper arm
    s.part(ribbon([(66, 53), (68, 50), (70, 47)], [7, 6, 6], True), "under", radius=2, bias=-0.1)          # far forearm
    s.part(ribbon([(57, 41), (62, 47)], [10, 8]), "gi", radius=3, line=0, bias=-0.1)                        # short sleeve
    s.part(ribbon([(68, 49), (71, 46)], [7, 6]), "wrap", radius=2, line=0, bias=-0.1)                       # wrist wrap

    # ---- legs: wide loose trousers, wrapped shins, light shoes ----------------------------------
    s.part(ribbon([(54, 66), (58, 77), (62, 88), (63, 99), (64, 106)], [12, 12, 10, 9, 8], True), "pants", radius=4, line=0, bias=-0.06)
    s.crease([(56, 74), (59, 81), (60, 86)], "pants")
    s.part(ribbon([(64, 106), (64, 112)], [8, 7]), "wrap", radius=3, line=0, bias=-0.2)
    s.crease([(61, 109), (67, 107)], "wrap", hl=False)
    s.part(blob([(61, 111), (67, 111), (68, 115), (73, 116), (76, 119), (75, 121), (60, 121), (60, 116)]), "shoe", radius=3, line=0)
    s.part(ribbon([(60, 121), (76, 121)], [1.5, 1.5]), "wrap", radius=1, line=None, cast=0, bias=-0.3)     # sole

    s.part(ribbon([(44, 66), (42, 77), (39, 89), (36, 100), (35, 106)], [13, 12, 10, 10, 8], True), "pants", radius=4, line=0)
    s.crease([(43, 74), (41, 82), (40, 86)], "pants")
    s.crease([(37, 93), (39, 97)], "pants")
    s.part(ribbon([(35, 106), (34, 112)], [8, 7]), "wrap", radius=3, line=0, bias=-0.12)
    s.crease([(31, 109), (38, 107)], "wrap", hl=False)
    s.part(blob([(31, 111), (37, 111), (38, 115), (43, 116), (46, 119), (45, 121), (30, 121), (30, 116)]), "shoe", radius=3, line=0)
    s.part(ribbon([(30, 121), (46, 121)], [1.5, 1.5]), "wrap", radius=1, line=None, cast=0, bias=-0.3)

    # ---- torso: wrap-collar top, skirt flaps, belt ----------------------------------------------
    s.part(blob([(42, 38), (37, 41), (35, 46), (37, 54), (39, 62), (40, 68), (47, 69), (55, 68), (57, 65),
                 (58, 58), (61, 47), (60, 42), (55, 38)]), "gi", radius=5, line=0)
    s.part(blob([(46, 35), (53, 35), (52, 41), (50, 47), (48, 41)]), "under", radius=2, line=0)               # under-layer at the neck
    s.part(ribbon([(45, 37), (48, 43), (52, 50), (57, 55)], [3, 3, 3, 3]), "under", radius=1, line=0)         # wrap collar (crosses over)
    s.part(ribbon([(54, 37), (53, 42)], [3, 3]), "under", radius=1, line=0, bias=-0.1)
    s.crease([(39, 47), (41, 54)], "gi")
    s.crease([(55, 58), (54, 64)], "gi")
    s.crease([(45, 52), (50, 56)], "gi", hl=False)
    s.crease([(47, 65), (47, 68)], "gi", hl=False)                                                           # split between the flaps
    s.part(blob([(38, 60), (59, 59), (59, 64), (38, 65)]), "red", radius=2, line=0, shine=True)              # belt
    s.crease([(40, 62), (57, 61)], "red", dl=+1, hl=False)
    s.part(blob([(36, 60), (40, 60), (41, 64), (37, 65)]), "red", radius=1, line=0, bias=0.05)               # knot
    s.part(ribbon([(38, 64), (36, 69), (35, 74)], [3, 3, 1]), "red", radius=1, line=0)
    s.part(ribbon([(37, 64), (33, 68), (31, 72)], [3, 2, 1]), "red", radius=1, line=0, bias=-0.1)

    # ---- neck and head -----------------------------------------------------------------------------
    s.part(blob([(47, 31), (52, 31), (52, 37), (47, 37)]), "skin", radius=2, bias=-0.2, line=0)
    s.part(blob([(49, 15), (55, 17), (58, 21), (58, 25), (59, 27), (58, 29), (57, 31), (54, 34), (50, 34), (46, 32),
                 (43, 28), (42, 23), (44, 18)]), "skin", radius=3, bias=0.12, line=None)
    s.part(blob([(42, 23), (45, 23), (45, 27), (43, 27)]), "skin", radius=1, bias=-0.15, line=None, cast=0)   # ear

    E = {"K": K("eye", 0), "W": K("eye", 4), "I": K("eye", 1), "i": K("eye", 2), "j": K("eye", 3), "h": K("eye", 5),
         "s": K("skin", 2), "d": K("skin", 1), "L": K("skin", 4), "m": K("red", 1), "B": K("hair", 0), "b": K("hair", 1)}
    s.stamp(46, 24, ["KKKKK",
                     "WWIhK",
                     ".WijK",
                     "..ss."], E)          # near eye
    s.stamp(54, 24, ["KKK",
                     "IhK",
                     "ij."], E)            # far eye
    s.stamp(45, 22, ["bB...",
                     "..BBB"], E)          # near brow, set low at the inner end
    s.stamp(54, 22, ["BBb"], E)            # far brow
    s.stamp(58, 28, ["s"], E)              # nose
    s.stamp(57, 27, ["L"], E)
    s.stamp(52, 31, ["mm"], E)             # mouth: closed line
    s.stamp(47, 28, ["L"], E)              # cheek light

    # ---- hair: swept crown, upward locks, headband, fringe ------------------------------------
    s.part(blob([(42, 28), (40, 21), (42, 14), (47, 10), (54, 10), (59, 13), (61, 18), (57, 19), (50, 18), (45, 20), (44, 27)]),
           "hair", radius=4, line=0, shine=True)
    s.part(ribbon([(48, 13), (46, 10), (44, 9)], [5, 3, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(53, 12), (55, 10), (57, 9)], [5, 3, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(57, 14), (61, 12), (64, 12)], [4, 3, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(42, 20), (50, 18), (59, 18)], [3, 3, 3]), "red", radius=1, line=0, shine=True)        # headband
    s.part(blob([(39, 19), (43, 18), (44, 22), (40, 23)]), "red", radius=1, line=0)                         # knot
    s.part(ribbon([(44, 19), (44, 23), (42, 27)], [4, 3, 1]), "hair", radius=2, line=0)                     # fringe
    s.part(ribbon([(50, 18), (52, 21), (51, 25)], [4, 3, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(55, 18), (58, 21), (59, 24)], [4, 3, 1]), "hair", radius=2, line=0, shine=True)
    s.part(ribbon([(43, 21), (42, 27), (43, 32)], [4, 3, 1]), "hair", radius=2, line=0)                     # side lock
    for a in ([(44, 13), (47, 12), (50, 12)], [(52, 11), (55, 12)]):
        s.crease(a, "hair", dl=+2, hl=False)

    # ---- near arm (in front): short sleeve, black under-sleeve, wrapped wrist, guard up -------------
    s.part(ribbon([(40, 44), (38, 51), (39, 57)], [8, 7, 7], True), "under", radius=3, line=0)
    s.part(ribbon([(39, 57), (43, 54), (47, 51)], [7, 6, 6], True), "under", radius=2, line=0)
    s.part(ribbon([(41, 41), (38, 49)], [10, 9]), "gi", radius=3, line=0)
    s.crease([(36, 47), (41, 49)], "gi", hl=False)
    s.part(ribbon([(45, 52), (48, 50)], [7, 6]), "wrap", radius=2, line=0)
    s.crease([(46, 50), (47, 53)], "wrap", hl=False)

    # fists: bare, knuckles toward the opponent, thumb across the fingers
    F = {"S": K("skin", 3), "s": K("skin", 2), "L": K("skin", 4), "k": K("skin", 1), "d": K("skin", 1)}
    fist = [".sSSLL.",
            "sSSkSLS",
            "sSSSkkk",
            "ssSSSLS",
            "dssSkkk",
            ".ddsss."]
    s.stamp(70, 42, fist, F)    # far fist, leading
    s.stamp(47, 46, fist, F)    # near fist, guarding the chin

    s.clusters(passes=3)
    return s.render()

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    img = build()
    img.save(os.path.join(OUT, "fighter_01_idle.png"))
    img.resize((pk.W * 4, pk.H * 4), Image.NEAREST).save(os.path.join(OUT, "fighter_01_idle_x4.png"))
    a = np.array(img)
    bb = img.getbbox()
    print("fighter_01_idle.png", img.size, "colours:", len({tuple(c) for c in a.reshape(-1, 4) if c[3]}),
          "bbox:", bb, "height:", bb[3] - bb[1], "width:", bb[2] - bb[0])
