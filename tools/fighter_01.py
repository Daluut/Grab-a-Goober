"""Fighter 01: original anime fighter in the chunky retro anime-sprite style.

Sprite standard (matches the style references: small, readable, bold):
  native canvas 48 x 64, transparent; character about 60 px tall, feet on y = 62;
  solid near-black outline all round and black lines between overlapping parts;
  flat cel colours (base + one shadow, small highlights on hair and skin);
  big readable hair silhouette, head about a quarter of the height, tiny high-contrast eyes;
  drawn at native resolution with tools/pixelkit.py and shown with nearest-neighbour scaling only.

Design: silver swept-up hair with a short ponytail, red headband with trailing tails, violet eyes,
teal wrap-collar fighting top with short sleeves over a black under-layer, red belt,
wrapped shins, charcoal trousers, dark shoes.

Output: assets/characters/fighter_01_idle.png (48 x 64) and fighter_01_idle_x8.png (384 x 512)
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
INK = "#0e0c14"

pk.configure(48, 64, {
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

FLAT = (0.0, 0.48, 0.97, 0.99)      # base + one shadow; light only on the brightest edge
SHINY = (0.0, 0.45, 0.88, 0.97)     # hair and skin get a highlight band

def build():
    s = pk.Sprite()
    P = lambda hm, ramp, **kw: s.part(hm, ramp, **{"line": 0, "levels": FLAT, "radius": 2, **kw})
    K = lambda r, l: (r, l)

    # ---- behind the body: ponytail, headband tails, far arm ----------------------------------
    P(ribbon([(19, 10), (14, 11), (11, 15), (10, 20)], [5, 4, 3, 1]), "hair", levels=SHINY, shine=True)
    P(ribbon([(18, 12), (13, 10), (9, 9)], [2.2, 2, 1]), "red")
    P(ribbon([(18, 13), (14, 15), (12, 18)], [2.2, 2, 1]), "red", bias=-0.1)
    P(ribbon([(32, 27), (35, 32), (36, 37)], [4, 4, 3.5], True), "under", bias=-0.1)     # far arm
    P(ribbon([(31, 26), (34, 30)], [5.5, 5]), "gi", bias=-0.1)                            # short sleeve

    # ---- legs ----------------------------------------------------------------------------------
    P(ribbon([(28, 42), (30, 47), (31, 50), (32, 55)], [7, 6, 5, 5], True), "pants", bias=-0.05)
    P(ribbon([(32, 53), (32, 57)], [5, 4.5]), "wrap", bias=-0.1)
    P(blob([(30, 56), (34, 56), (35, 58), (38, 59), (38, 61), (29, 61)]), "shoe")
    P(ribbon([(21, 42), (20, 47), (19, 50), (17, 55)], [7, 6, 5, 5], True), "pants")
    P(ribbon([(17, 53), (17, 57)], [5, 4.5]), "wrap")
    P(blob([(14, 56), (19, 56), (20, 58), (23, 59), (23, 61), (13, 61)]), "shoe")

    # ---- torso: wrap-collar top, belt ---------------------------------------------------------
    P(blob([(20, 24), (16, 26), (15, 30), (17, 35), (19, 40), (21, 43), (25, 44), (29, 43), (31, 40),
            (31, 35), (33, 30), (32, 26), (28, 24)]), "gi", radius=3)
    P(blob([(22, 23), (28, 23), (26, 29), (25, 29)]), "under")                             # under-layer at the neck
    P(ribbon([(22, 24), (25, 30), (30, 35)], [2, 2, 2]), "under")                           # crossover collar
    P(blob([(18, 37), (32, 36), (32, 39), (18, 40)]), "red", levels=SHINY, shine=True)    # belt
    P(blob([(15, 37), (19, 37), (19, 40), (16, 41)]), "red")                               # knot
    P(ribbon([(17, 40), (16, 43), (15, 46)], [2, 2, 1]), "red", bias=-0.1)

    # ---- neck, head ----------------------------------------------------------------------------
    P(blob([(23, 20), (27, 20), (27, 24), (23, 24)]), "skin", bias=-0.3)
    P(blob([(24, 7), (30, 8), (32, 11), (32, 15), (33, 17), (32, 19), (31, 21), (28, 23), (24, 23), (21, 21),
            (19, 17), (19, 11), (21, 8)]), "skin", radius=2, bias=0.1, levels=SHINY)

    E = {"K": K("eye", 0), "W": K("eye", 4), "I": K("eye", 2), "i": K("eye", 3), "s": K("skin", 2), "L": K("skin", 4),
         "m": K("red", 1), "b": K("hair", 0)}
    s.stamp(21, 15, ["KKKK",
                     "WIIK",
                     ".Wi."], E)          # near eye: lash line, white, iris with light
    s.stamp(29, 15, ["KK",
                     "IK",
                     "i."], E)            # far eye
    s.stamp(21, 13, ["bb.."], E)          # near brow end (rest hidden by the fringe)
    s.stamp(29, 13, ["bb"], E)
    s.stamp(32, 18, ["s"], E)             # nose
    s.stamp(28, 21, ["mm"], E)             # mouth
    s.stamp(22, 19, ["L"], E)             # cheek light

    # ---- hair: big swept-up spikes, headband, fringe -------------------------------------------
    HP = dict(levels=SHINY, shine=True)
    P(blob([(17, 19), (16, 11), (19, 6), (26, 4), (32, 6), (34, 10), (33, 12), (28, 11), (22, 12), (20, 17)]), "hair", radius=3, line=None, **HP)
    for pts in ([(20, 8), (17, 4.5), (15, 2.5)], [(24, 6), (24, 3.5), (23, 2)], [(28, 6), (30, 3.5), (31, 2)],
                [(32, 8), (35, 5), (38, 4)], [(33, 11), (37, 11), (40, 13)], [(18, 11), (14, 8), (11, 7)]):
        P(ribbon(pts, [5, 3, 1]), "hair", **HP)                                                    # spikes up and out
    P(ribbon([(18, 12), (25, 11), (33, 11)], [2.2, 2.2, 2.2]), "red", line=None, levels=SHINY, shine=True)   # headband
    P(blob([(16, 11), (19, 11), (19, 14), (16, 14)]), "red")                                       # knot
    P(ribbon([(23, 12), (24, 14.5)], [3, 1]), "hair", line=None, **HP)                                         # fringe
    P(ribbon([(27, 12), (28.5, 14.5)], [3, 1]), "hair", line=None, **HP)
    P(ribbon([(32, 12), (33.5, 15)], [3, 1]), "hair", line=None, **HP)
    P(ribbon([(20, 13), (19.5, 19)], [3, 1]), "hair", **HP)                                          # side lock

    # ---- near arm (in front) and fists ----------------------------------------------------------
    P(ribbon([(17, 27), (14, 33), (15, 38)], [4.5, 4, 3.5], True), "under")
    P(ribbon([(18, 26), (15, 31)], [5.5, 5]), "gi")
    F = {"S": K("skin", 3), "s": K("skin", 2), "L": K("skin", 4)}
    s.stamp(13, 38, [".LS.", "SSSs", "sSss", ".ss."], F)     # near fist
    s.stamp(35, 37, [".LS.", "SSSs", "sSss", ".ss."], F)     # far fist

    s.clusters(passes=2)
    return s.render(soft=False)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    img = build()
    img.save(os.path.join(OUT, "fighter_01_idle.png"))
    img.resize((pk.W * 8, pk.H * 8), Image.NEAREST).save(os.path.join(OUT, "fighter_01_idle_x8.png"))
    a = np.array(img)
    bb = img.getbbox()
    print("fighter_01_idle.png", img.size, "colours:", len({tuple(c) for c in a.reshape(-1, 4) if c[3]}),
          "bbox:", bb, "height:", bb[3] - bb[1], "width:", bb[2] - bb[0])
