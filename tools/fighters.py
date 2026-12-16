"""Every fighter in the game (the player and all enemies) from one pixel-art rig, fully animated.

Sprite standard:
  frame 64 x 72, transparent; character about 60 px tall, feet on y = 67; solid near-black outline all round
  and black lines between overlapping parts; flat cel colours (base + one shadow, highlights on hair and skin);
  drawn at native resolution with tools/pixelkit.py, shown with nearest-neighbour scaling only.

A character is a DESIGN (colours, hairstyle, headband, mask, horns, top, build, face) on the shared rig.
Animations are pose keyframes tweened with easing plus procedural walk/run cycles. The player gets the full set;
enemies get a compact set (the game maps their other actions onto it).

Output:
  assets/characters/sheet_N.png        frame sheets to upload (each character: its frames, then the same mirrored)
  assets/characters/lineup.png         every character, idle, 4x
  assets/characters/face.png           the player's face, 8x
  assets/characters/fighter_01.gif     the player's animations, 4x
  src/shared/FighterSheet.lua          sheet layout + per-character animation tables for the game
Run:    python tools/fighters.py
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
OX, OY = 8, 6
HS = 1.18                 # head scale (bigger head and eyes, chibi-leaning proportions), about the chin
PIV = (25.0, 23.0)
COLS, ROWS = 1024 // FW, 1024 // FH
FLAT = (0.0, 0.48, 0.97, 0.99)
SHINY = (0.0, 0.45, 0.88, 0.97)

def ramp(*c):
    return [INK, *c]

# ---------------------------------------------------------------- palettes
R = {
    "skin":     ramp("#a8644c", "#d89a78", "#f6c9a4", "#ffe3cc", "#fff4e8"),
    "skin_tan": ramp("#7a4630", "#a8694a", "#cf9268", "#e8b48a", "#f6d2b0"),
    "skin_dk":  ramp("#4a2a1e", "#6e4030", "#925a42", "#b07658", "#cc9476"),
    "skin_grn": ramp("#2c4a1e", "#4a6e2c", "#6a9440", "#8cb858", "#b0d87c"),
    "skin_vio": ramp("#3a1f52", "#5a3478", "#7c4c9e", "#9c6cc0", "#c098dc"),
    "burlap":   ramp("#5e4424", "#86643a", "#ad8a56", "#cdac76", "#e6cc9a"),
    "hair_sil": ramp("#6a6688", "#a4a0c0", "#d6d4e8", "#f2f2fa", "#ffffff"),
    "hair_blk": ramp("#121018", "#1c1a24", "#2a2734", "#433f50", "#6a6680"),
    "hair_brn": ramp("#3a2418", "#553624", "#744c32", "#946646", "#b88a64"),
    "hair_red": ramp("#5a1410", "#8a2418", "#b8381e", "#e0582c", "#ff8c50"),
    "hair_blu": ramp("#22304e", "#34486e", "#4c6896", "#7092c0", "#a8c4e8"),
    "hair_pnk": ramp("#5a1c40", "#8a2c62", "#c04a8a", "#e872ae", "#ffa6d0"),
    "hair_wht": ramp("#6a6a7c", "#9c9cae", "#cfd0dc", "#efeff6", "#ffffff"),
    "teal":     ramp("#0d3438", "#185a5f", "#238088", "#3aa7a8", "#6fd0c8"),
    "under":    ramp("#121319", "#1c1e27", "#2c2f3c", "#454a5c", "#5f6578"),
    "red":      ramp("#6a1220", "#a01e2c", "#d23440", "#f0605a", "#ff9a8a"),
    "brick":    ramp("#4a1a14", "#6e281e", "#94382a", "#b44c38", "#d06a50"),
    "brown":    ramp("#2e1e14", "#46301e", "#604228", "#7c5634", "#9a6e44"),
    "cream":    ramp("#8a8070", "#b4aa96", "#dcd4c0", "#f2ecdc", "#ffffff"),
    "orange":   ramp("#6a3410", "#a0501a", "#d87024", "#f0943a", "#ffbc66"),
    "navy":     ramp("#10142a", "#1a2040", "#262e5a", "#36427a", "#4e5e9e"),
    "purple":   ramp("#241430", "#381e4a", "#4e2a66", "#683a86", "#8652a6"),
    "black":    ramp("#121216", "#1c1c22", "#2a2a32", "#3e3e48", "#585864"),
    "steel":    ramp("#2e3440", "#4a5262", "#6e7888", "#9aa4b4", "#c8d0dc"),
    "gold":     ramp("#6a4a10", "#9a6e1a", "#c8962a", "#ecc048", "#fff090"),
    "denim":    ramp("#1c2a44", "#283c60", "#365080", "#4a68a0", "#6a88bc"),
    "pants":    ramp("#1e1d25", "#2d2c37", "#43424f", "#5c5b6a", "#777686"),
    "olive":    ramp("#262a14", "#3a4020", "#50582c", "#68723c", "#848e52"),
    "wrap":     ramp("#857560", "#b3a283", "#e2d4b4", "#f3ead2", "#fffaee"),
    "shoe":     ramp("#17151b", "#24212a", "#36323d", "#4f4a57", "#6e6878"),
    "horn_dk":  ramp("#2a2630", "#3e3946", "#5a5466", "#7a748a", "#9c96ac"),
    "bone":     ramp("#6a6050", "#9a8e78", "#c8bca0", "#e8dec4", "#fffaea"),
    "eye_vio":  ramp("#3d1f5c", "#6c3aa6", "#9b6ad6", "#ffffff", "#ffffff"),
    "eye_amb":  ramp("#5c2a0c", "#a85416", "#e89a34", "#ffffff", "#ffffff"),
    "eye_red":  ramp("#5c0c12", "#a81c24", "#e84a44", "#ffffff", "#ffffff"),
    "eye_blu":  ramp("#12305c", "#1e5aa8", "#4a90e0", "#ffffff", "#ffffff"),
    "eye_grn":  ramp("#16401c", "#287a32", "#4cb85a", "#ffffff", "#ffffff"),
}

def design(name, **kw):
    d = dict(name=name, skin="skin", hair="hair_sil", top="teal", under="under", accent="red", pants="pants",
             wrap="wrap", shoe="shoe", eye="eye_vio", mask="navy", metal="steel", horn="bone",
             style="spiky", ponytail=True, headband="red", masked=False, horns=False, outfit="gi", build=1.0,
             face="hero", full=False, fem=False, nohair=False, npc=False)
    d.update(kw)
    return d

DESIGNS = [
    design("Fighter01", full=True),
    design("TrainingDummy", skin="burlap", top="brown", under="brown", pants="brown", accent="wrap", style="bald",
           ponytail=False, headband=None, face="dummy", outfit="robe"),
    design("Thug", skin="skin_tan", hair="hair_brn", style="short", ponytail=False, headband=None, top="brick",
           pants="denim", accent="brown", eye="eye_amb", outfit="vest", face="angry"),
    design("Bandit", hair="hair_blk", style="wild", ponytail=False, headband=None, masked=True, mask="brick",
           top="brown", pants="olive", accent="brick", eye="eye_amb", face="angry"),
    design("KiStudent", skin="skin_tan", hair="hair_blk", style="topknot", ponytail=False, headband=None, top="cream",
           under="cream", accent="navy", pants="cream", eye="eye_blu", face="angry"),
    design("IronMonk", skin="skin_dk", style="bald", ponytail=False, headband=None, top="orange", pants="brown",
           accent="gold", eye="eye_amb", outfit="robe", build=1.2, face="angry"),
    design("BanditKing", skin="skin_tan", hair="hair_red", style="wild", ponytail=False, headband="gold", top="brick",
           under="black", accent="gold", pants="brown", eye="eye_red", outfit="vest", build=1.25, face="angry"),
    design("MistGenin", hair="hair_blk", style="ponytail", ponytail=False, headband=None, masked=True, mask="navy",
           top="navy", under="black", pants="navy", accent="steel", wrap="steel", eye="eye_blu", face="angry"),
    design("ShurikenAce", skin="skin_tan", hair="hair_blu", style="short", ponytail=False, headband=None, masked=True,
           mask="black", top="purple", under="black", pants="black", accent="red", eye="eye_red", face="angry"),
    design("SwampOgre", skin="skin_grn", style="bald", ponytail=False, headband=None, outfit="shirtless", pants="olive",
           accent="brown", eye="eye_red", horns=True, horn="bone", build=1.3, face="angry"),
    design("MistShogun", hair="hair_blk", style="long", ponytail=False, headband="red", top="navy", under="black",
           pants="black", accent="red", metal="steel", eye="eye_red", outfit="armor", build=1.15, face="angry"),
    design("Rival", hair="hair_red", style="spiky", ponytail=False, headband="black", top="black", under="under",
           pants="black", accent="gold", eye="eye_amb", face="angry"),
    design("RiftTyrant", skin="skin_vio", hair="hair_wht", style="wild", ponytail=False, headband=None, top="purple",
           under="black", pants="black", accent="gold", metal="gold", eye="eye_red", horns=True, horn="horn_dk",
           outfit="armor", build=1.3, face="angry"),
    # town NPCs (ids match Config.Worlds NPC ids): idle only
    design("Hoshin", skin="skin_tan", style="bald", ponytail=False, headband=None, top="cream", under="cream",
           accent="brown", pants="brown", eye="eye_amb", outfit="robe", npc=True),
    design("Mei", hair="hair_brn", style="ponytail", ponytail=False, headband="olive", top="olive", under="brown",
           pants="brown", accent="brick", eye="eye_grn", fem=True, build=0.94, headbf=1.0, npc=True),
    design("Guide", hair="hair_wht", style="long", ponytail=False, headband=None, top="navy", under="navy",
           pants="navy", accent="gold", eye="eye_blu", outfit="robe", npc=True),
    design("Stylist", skin="skin_dk", hair="hair_pnk", style="short", ponytail=False, headband=None, top="purple",
           under="black", pants="black", accent="gold", eye="eye_vio", fem=True, build=0.94, headbf=1.0, npc=True),
    design("Kasumi", hair="hair_blk", style="long", ponytail=False, headband="steel", top="navy", under="black",
           pants="black", accent="steel", eye="eye_blu", fem=True, build=0.94, headbf=1.0, npc=True),
]

# ---------------------------------------------------------------- the player's customisable layers
# The player is Fighter01's rig cut into colourable layers: Base (outline, wraps, shoes, eye whites: true colour)
# plus greyscale Skin / Top / Bottom / Accent / Eye per body, and one greyscale layer per hairstyle drawn on top.
# The game tints each greyscale layer with ImageColor3 (multiply), so any colour works from one set of sheets.
# Base colour = white in the grey layers, so tint = the chosen colour exactly; the lit and shine levels are
# semi-transparent white pixels in an untinted overlay on top (Base for the body, HairTop for each hairstyle).
BODIES = [("Male", {}), ("Female", dict(fem=True, build=0.94, headbf=1.0))]
HAIRSTYLES = [("Spiky", "spiky", True), ("Short", "short", False), ("Wild", "wild", False), ("Long", "long", False),
              ("Ponytail", "ponytail", False), ("Topknot", "topknot", False)]
TINTS = ["Skin", "Top", "Bottom", "Accent", "Eye"]
GROUP = {"skin": "Skin", "top": "Top", "under": "Bottom", "pants": "Bottom", "acc": "Accent", "band": "Accent", "eye": "Eye"}
GREY = [0, 132, 196, 255, 255, 255]       # grey per shade level (level 3 = base = white)
SHINE = {4: 80, 5: 160}                   # overlay alpha for the lit and shine levels
LAYERS_PER_SHEET = 3

def use_palette(d):
    pk.configure(FW, FH, {
        "skin": R[d["skin"]], "hair": R[d["hair"]], "top": R[d["top"]], "under": R[d["under"]], "acc": R[d["accent"]],
        "band": R[d["headband"] or "red"], "pants": R[d["pants"]], "wrap": R[d["wrap"]], "shoe": R[d["shoe"]],
        "eye": R[d["eye"]], "mask": R[d["mask"]], "metal": R[d["metal"]], "horn": R[d["horn"]],
    })

# ---------------------------------------------------------------- rig
BASE = dict(tx=0.0, ty=0.0, lean=0.0, hx=0.0, hy=0.0,
            nk=(19.5, 49.0), na=(17.0, 55.0), nf=0.0, fk=(31.0, 49.0), fa=(32.0, 55.0), ff=0.0,
            ne=(14.0, 33.0), nw=(15.0, 38.0), fe=(35.0, 32.0), fw=(36.0, 37.0),
            sway=0.0, lift=0.0, face="normal")

def pose(**kw):
    p = dict(BASE)
    p.update(kw)
    return p

def build(p, d, ids=False):
    s = pk.Sprite()
    K = lambda r, l: (r, l)
    tx, ty, lean, bf = p["tx"], p["ty"], p["lean"], d["build"]
    wf = 1 + (bf - 1) * 1.3

    def T(pts):
        return [(25 + (x - 25) * bf + tx + lean * (42 - y) / 18 + OX, y + ty + OY) for x, y in pts]
    hxo, hyo = tx + lean + p["hx"], ty + p["hy"] - (d.get("headbf", bf) - 1) * 3
    fem = d["fem"]
    def Hd(pts):
        return [(PIV[0] + (x - PIV[0]) * HS + hxo + OX, PIV[1] + (y - PIV[1]) * HS + hyo + OY) for x, y in pts]
    def A(pts):
        return [(x + OX, y + OY) for x, y in pts]
    def trail(pts, k=1.0):
        n = len(pts) - 1
        return [(x - p["sway"] * k * i / n, y - p["lift"] * k * i / n) for i, (x, y) in enumerate(pts)]
    def P(hm, rmp, **kw):
        return s.part(hm, rmp, **{"line": 0, "levels": FLAT, "radius": 2, **kw})
    def stamp(x, y, rows, key):
        s.stamp(int(round(x)), int(round(y)), rows, key)
    lerp = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    HP = dict(levels=SHINY, shine=True)
    bare_arms = d["outfit"] in ("vest", "shirtless", "robe")
    arm_ramp = "skin" if bare_arms else "under"

    nsh = T([(18, 27) if fem else (17, 27)])[0]; fsh = T([(31, 27) if fem else (32, 27)])[0]
    hw = 0.6 if fem else 0.0
    nhip = (25 - (4 + hw) * bf + tx + OX, 42 + ty + OY); fhip = (25 + (3 + hw) * bf + tx + OX, 42 + ty + OY)

    def leg(hip, knee, ankle, ang, bias):
        knee, ankle = A([knee])[0], A([ankle])[0]
        P(ribbon([hip, knee, ankle], [7 * wf, 5.5 * wf, 5 * wf], True), "pants", bias=bias)
        dv = np.array(ankle) - np.array(knee)
        dv = dv / (np.linalg.norm(dv) + 1e-9) * 2
        P(ribbon([(ankle[0] - dv[0], ankle[1] - dv[1]), (ankle[0] + dv[0], ankle[1] + dv[1])], [5 * wf, 4.5 * wf]), "wrap", bias=bias - 0.05)
        a = math.radians(ang)
        ca, sa = math.cos(a), math.sin(a)
        shoe = [(-3, 1), (2, 1), (3, 3), (6, 4), (6, 6), (-4, 6)]
        P(blob([(ankle[0] + x * ca - y * sa, ankle[1] + x * sa + y * ca) for x, y in shoe]), "shoe", bias=bias)

    def arm(sh, elbow, wrist, bias, sleeve_from):
        elbow, wrist = A([elbow])[0], A([wrist])[0]
        P(ribbon([sh, elbow, wrist], [4.5 * wf, 4 * wf, 3.5 * wf], True), arm_ramp, bias=bias)
        if d["outfit"] == "gi":
            P(ribbon([sleeve_from, lerp(sh, elbow, 0.55)], [5.5 * wf, 5 * wf]), "top", bias=bias)
        elif d["outfit"] == "armor":
            P(ribbon([sleeve_from, lerp(sh, elbow, 0.6)], [6 * wf, 5.5 * wf]), "metal", bias=bias, levels=SHINY, shine=True)
            P(ribbon([lerp(elbow, wrist, 0.35), lerp(elbow, wrist, 0.85)], [4.5 * wf, 4 * wf]), "metal", bias=bias)
        else:
            P(ribbon([lerp(elbow, wrist, 0.55), lerp(elbow, wrist, 0.95)], [4 * wf, 3.8 * wf]), "wrap", bias=bias)
        F = {"S": K("skin", 3), "s": K("skin", 2), "L": K("skin", 4)}
        stamp(wrist[0] - 2, wrist[1] - 0.5, [".LS.", "SSSs", "sSss", ".ss."], F)

    # ---- back hair, tails, far arm
    st = d["style"]
    nohair = d["nohair"]
    if (d["ponytail"] or st == "ponytail") and not nohair:
        P(ribbon(Hd(trail([(19, 10), (14, 11), (11, 15), (10, 20)] if st == "spiky" else
                          [(19, 9), (13, 11), (10, 17), (9, 25), (10, 31)])), [5, 4, 3, 1] if st == "spiky" else [5, 4.5, 4, 3, 1]),
          "hair", **HP)
    if st == "long" and not nohair:
        P(ribbon(Hd(trail([(21, 8), (16, 14), (14, 24), (14, 34)], 0.6)), [10, 10, 9, 5]), "hair", **HP)
    if d["headband"]:
        P(ribbon(Hd(trail([(18, 11), (13, 9), (8, 10), (3, 8)], 1.4)), [2.6, 2.4, 2.2, 1.2]), "band")         # long flowing tails
        P(ribbon(Hd(trail([(18, 12), (13, 14), (9, 18), (5, 19)], 1.4)), [2.6, 2.4, 2, 1]), "band", bias=-0.1)
    arm(fsh, p["fe"], p["fw"], -0.1, (fsh[0] - 1, fsh[1] - 1))

    # ---- legs
    leg(fhip, p["fk"], p["fa"], p["ff"], -0.05)
    leg(nhip, p["nk"], p["na"], p["nf"], 0.0)

    # ---- torso
    torso = T([(21, 24), (18, 26), (17, 30), (19, 34), (19, 38), (18, 42), (21, 44), (25, 45), (29, 44), (32, 42),
               (31, 38), (31, 34), (32, 30), (31, 26), (28, 24)] if fem else
              [(20, 24), (16, 26), (15, 30), (17, 35), (19, 40), (21, 43), (25, 44), (29, 43), (31, 40),
               (31, 35), (33, 30), (32, 26), (28, 24)])
    if d["outfit"] == "shirtless":
        P(blob(torso), "skin", radius=3, levels=SHINY)
        s.crease(T([(21, 31), (24, 32), (27, 31)]), "skin")
        s.crease(T([(25, 33), (25, 37)]), "skin", hl=False)
    else:
        P(blob(torso), "top", radius=3)
        if d["outfit"] == "vest":
            P(blob(T([(22, 23), (28, 23), (27, 37), (23, 37)])), "skin", levels=SHINY)
            s.crease(T([(24, 31), (26, 31)]), "skin", hl=False)
        elif d["outfit"] == "robe":
            P(ribbon(T([(22, 24), (25, 30), (30, 35)]), [2, 2, 2]), "top", bias=-0.25)
        else:
            P(blob(T([(22, 23), (28, 23), (26, 29), (25, 29)])), "under")
            P(ribbon(T([(22, 24), (25, 30), (30, 35)]), [2, 2, 2]), "under")
        if d["outfit"] == "armor":
            P(blob(T([(17, 30), (33, 29), (32, 36), (18, 37)])), "metal", radius=2, levels=SHINY, shine=True)   # breastplate
            s.crease(T([(19, 33), (31, 32)]), "metal", hl=False)
    P(blob(T([(18, 37), (32, 36), (32, 39), (18, 40)])), "acc", levels=SHINY, shine=True)
    P(blob(T([(15, 37), (19, 37), (19, 40), (16, 41)])), "acc")
    P(ribbon(T(trail([(17, 40), (15, 44), (13, 48), (12, 52)], 0.8)), [2.4, 2.2, 2, 1.2]), "acc", bias=-0.1)   # long belt tails
    P(ribbon(T(trail([(18, 40), (18, 45), (17, 50)], 0.6)), [2, 2, 1]), "acc", bias=-0.15)

    # ---- neck, head
    P(blob(T([(23, 20), (27, 20), (27, 24), (23, 24)])), "skin", bias=-0.3)
    P(blob(Hd([(24, 7), (30, 8), (32, 11), (32, 15), (33, 17), (32, 19), (31, 21), (28, 23), (24, 23), (21, 21),
               (19, 17), (19, 11), (21, 8)])), "skin", radius=2, bias=0.1, levels=SHINY, shine=st == "bald")
    face(s, d, p, hxo + OX, hyo + OY)
    if d["masked"]:
        P(blob(Hd([(20, 18.5), (33.5, 17.5), (33.5, 19.5), (31.5, 22), (28, 23.5), (24, 23.5), (21, 21.5)])), "mask", radius=2)
        s.crease(Hd([(24, 21), (31, 20)]), "mask", hl=False)

    # ---- hair (front), headband, horns
    if not nohair:
        hair(P, Hd, trail, st, HP)
    if d["headband"]:
        P(ribbon(Hd([(18, 11), (25, 10), (33, 10)]), [2.2, 2.2, 2.2]), "band", line=None, levels=SHINY, shine=True)
        P(blob(Hd([(16, 10), (19, 10), (19, 13), (16, 13)])), "band")
    if st in ("spiky", "short", "wild", "long", "ponytail", "topknot") and not nohair:
        pass                                                                                   # (no fringe lock: keeps the bigger eyes clear)
    if d["horns"]:
        P(ribbon(Hd([(22, 9), (18, 3), (16, -2.5)]), [4, 2.5, 0.8]), "horn", levels=SHINY, shine=True)
        P(ribbon(Hd([(29, 8), (32, 2), (35, -2.5)]), [4, 2.5, 0.8]), "horn", levels=SHINY, shine=True)

    # ---- near arm (in front)
    arm(nsh, p["ne"], p["nw"], 0.0, (nsh[0] + 1, nsh[1] - 1))
    s.clusters(passes=2)
    return s.ids() if ids else s.render(soft=False)

def face(s, d, p, fx, fy):
    """new face: taller eyes with a highlight, visible angled brows, small nose, shaped mouth"""
    K = lambda r, l: (r, l)
    E = {"K": K("eye", 0), "W": K("eye", 4), "I": K("eye", 1), "i": K("eye", 2), "j": K("eye", 3), "h": K("eye", 5),
         "s": K("skin", 2), "d": K("skin", 1), "L": K("skin", 4), "m": K("acc", 1) if False else K("skin", 1),
         "o": K("eye", 0), "b": K("hair", 0) if d["style"] != "bald" else K("skin", 1)}
    st = lambda x, y, rows: s.stamp(int(round(PIV[0] + (x - PIV[0]) * HS + fx)), int(round(PIV[1] + (y - PIV[1]) * HS + fy)), rows, E)
    mood = p["face"]
    if d["face"] == "dummy":
        st(21, 14, ["K.K", ".K.", "K.K"])
        st(29, 14, ["K.K", ".K.", "K.K"])
        st(25, 20, ["K.K.K", ".K.K."])
        return
    if mood == "shut":
        st(21, 15, ["KK..", "..KK"])
        st(29, 15, ["..K", "KK."])
        st(21, 11, ["..bb", "bb.."])                # brows pushed up in pain
        st(29, 11, ["bb", "..b"])
        st(27, 20, [".dd", "d.d", ".dd"])          # gritted
    else:
        st(21, 13, ["KKKK",
                    "WIhK",
                    "WIIK",
                    "WIIK",
                    ".ij."])                       # near eye: lash, white, iris with highlight, lighter base
        st(29, 13, ["KKK",
                    "IhK",
                    "IIK",
                    "IIK",
                    "ij."])                        # far eye
        if d["face"] == "angry":
            st(21, 11, ["bb..", "..bb"])           # steep, scowling brows
            st(29, 11, [".bb", "b.."])
        else:
            st(21, 11, ["bbb.", "...b"])           # confident, slightly lowered at the inner end
            st(29, 11, [".bb", "b.."])
        if mood == "shout":
            st(27, 20, ["dd", "oo", "dd"])          # open mouth
        elif d["face"] == "angry":
            st(26, 21, [".dd", "d.."])              # scowl
        else:
            st(27, 21, ["ddL"])                      # confident half smile
    if d["fem"] and mood != "shut":
        st(20, 13, ["K"])                            # lashes flick out at the outer corners
        st(32, 13, ["K"])
    st(32, 17, ["s", "s"])                           # nose
    st(22, 18, ["L"])                                # cheek light

def hair(P, Hd, trail, st, HP):
    if st == "bald":
        return
    if st == "spiky":
        P(blob(Hd([(17, 19), (16, 11), (19, 6), (26, 4), (32, 6), (34, 10), (33, 11), (28, 10), (22, 11), (20, 17)])), "hair", radius=3, line=None, **HP)
        for pts in ([(20, 8), (17, 4.5), (15, 2.5)], [(24, 6), (24, 3.5), (23, 2)], [(28, 6), (30, 3.5), (31, 2)],
                    [(32, 8), (35, 5), (38, 4)], [(33, 11), (37, 11), (40, 13)], [(18, 11), (14, 8), (11, 7)],
                    [(22, 6), (21, 2.5), (20, 0.5)], [(30, 6), (32.5, 2.5), (34, 1)], [(33, 13), (37, 15.5), (39, 18)],
                    [(26, 5), (27, 1.5), (27.5, 0)]):
            pts = [pts[0]] + [(26 + (x - 26) * 1.2, 9 + (y - 9) * 1.2) for x, y in pts[1:]]
            P(ribbon(Hd(trail(pts, 0.35)), [7, 4, 1]), "hair", line=None, **HP)
        P(ribbon(Hd([(20, 12), (19.5, 18)]), [3, 1]), "hair", **HP)
    elif st == "wild":
        P(blob(Hd([(15, 21), (14, 11), (18, 4), (26, 2.5), (33, 4), (37, 9), (35, 11), (30, 10), (22, 11), (19, 19)])), "hair", radius=3, line=None, **HP)
        for pts in ([(17, 9), (12, 6), (8, 6)], [(16, 14), (11, 15), (7, 18)], [(17, 19), (13, 22), (10, 26)],
                    [(21, 5), (19, 1), (16, 0)], [(26, 4), (27, 0), (29, -1.5)], [(32, 5), (36, 1.5), (40, 1)],
                    [(35, 9), (40, 9), (43, 11)]):
            P(ribbon(Hd(trail(pts, 0.35)), [7, 4, 1]), "hair", line=None, **HP)
        P(ribbon(Hd([(20, 12), (19, 19)]), [3.5, 1]), "hair", **HP)
    else:   # short, topknot, ponytail, long: close crop on top
        P(blob(Hd([(18, 16), (17, 10), (20, 6), (26, 5), (31, 6), (33, 9), (33, 11), (28, 10), (22, 11), (20, 15)])), "hair", radius=3, line=None, **HP)
        if st == "short":
            for pts in ([(22, 7), (21, 4.5), (19, 4)], [(27, 6), (28, 4), (30, 3.5)], [(31, 8), (34, 6.5), (36, 7)]):
                P(ribbon(Hd(trail(pts, 0.3)), [4, 2.5, 1]), "hair", **HP)
        elif st == "topknot":
            P(blob(Hd([(23, 1), (29, 1), (30, 5), (22, 5)])), "hair", radius=2, **HP)
            P(ribbon(Hd([(22, 5.5), (30, 5.5)]), [1.6, 1.6]), "acc", line=None)
        P(ribbon(Hd([(20, 11), (19.5, 17)]), [3, 1]), "hair", **HP)

LYING_POSE = pose(face="shut", ne=(17, 34), nw=(18, 40), fe=(31, 34), fw=(31, 40),
                  nk=(21, 49), na=(20, 56), fk=(28, 49), fa=(28, 56))

def lying_ids(d):
    """the knocked-out frame as (rid, lvl, alpha), rotated the same way as lying()"""
    rid, lvl, a = build(LYING_POSE, d, ids=True)
    ys, xs = np.nonzero(a)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    parts = [np.rot90(m[y0:y1, x0:x1]) for m in (rid, lvl, a)]
    parts = [m[:, :FW] for m in parts]       # clipped like alpha_composite clips the image version
    h, w = parts[2].shape
    ox, oy = max(0, (FW - w) // 2), 61 + OY - h + 2
    out = [np.zeros((FH, FW), m.dtype) for m in parts]
    for o, m in zip(out, parts):
        o[oy:oy + h, ox:ox + w] = m
    return tuple(out)

def lying(d):
    im = build(LYING_POSE, d)
    im = im.crop(im.getbbox()).transpose(Image.ROTATE_90)
    out = Image.new("RGBA", (FW, FH))
    out.alpha_composite(im, (max(0, (FW - im.width) // 2), 61 + OY - im.height + 2))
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
    if run:
        p["ne"], p["nw"] = (16 - 3 * math.sin(ph), 33), (20 - 6 * math.sin(ph), 31 - 1.5 * math.cos(ph))
        p["fe"], p["fw"] = (33 + 2 * math.sin(ph), 33), (35 + 5 * math.sin(ph), 31 + 1.5 * math.cos(ph))
    else:
        p["ne"], p["nw"] = (14 - arm_swing * 0.4 * math.sin(ph), 33), (15 - arm_swing * math.sin(ph), 38)
        p["fe"], p["fw"] = (35 + arm_swing * 0.4 * math.sin(ph), 32), (36 + arm_swing * math.sin(ph), 37)
    return p

# ---------------------------------------------------------------- key poses
B = pose()
GUARD = dict(ne=(17, 31), nw=(21, 27), fe=(37, 31), fw=(40, 28))
G = pose(**GUARD)
BREATHE = pose(ty=1, nw=(15, 39), fw=(36, 38), ne=(14, 34), fe=(35, 33), sway=1, lift=-0.5)
CROUCH = pose(ty=3, nk=(21, 50), fk=(33, 50), lean=1, nw=(13, 40), fw=(35, 40), sway=1)
TUCK = pose(ty=-3, lean=1, nk=(24, 43), na=(19, 49), nf=30, fk=(34, 42), fa=(31, 49), ff=30,
            ne=(12, 29), nw=(11, 34), fe=(37, 27), fw=(39, 21), sway=1, lift=-2)
FALL1 = pose(ty=-1, nk=(20, 48), na=(17, 55), nf=15, fk=(32, 47), fa=(35, 52), ff=20,
             ne=(11, 29), nw=(8, 32), fe=(38, 29), fw=(42, 31), sway=0, lift=2.5)
FALL2 = pose(**{**FALL1, "lift": 3.5, "nw": (8, 31), "fw": (42, 30)})
JAB_A = pose(lean=-1, **{**GUARD, "fw": (37, 31), "fe": (35, 32)})
JAB = pose(lean=2, tx=1, ne=(17, 31), nw=(21, 28), fe=(41, 29), fw=(47, 28), sway=1)
CROSS_A = pose(lean=-1, ne=(13, 31), nw=(15, 34), fe=(37, 31), fw=(40, 28))
CROSS = pose(lean=3, tx=2, ne=(26, 30), nw=(39, 28), fe=(35, 32), fw=(34, 30), nk=(20, 49), na=(16, 55), sway=1.5)
KICK_A = pose(ty=1, lean=-1, fk=(33, 46), fa=(31, 52), ff=20, **GUARD)
KICK = pose(lean=-3, tx=-1, fk=(37, 41), fa=(46, 38), ff=-75, nk=(19, 49), na=(17, 55),
            ne=(16, 30), nw=(20, 26), fe=(33, 31), fw=(35, 27), sway=2)
UPPER_A = pose(ty=2, lean=-1, nk=(20, 50), fk=(32, 50), ne=(14, 35), nw=(16, 40), fe=(37, 31), fw=(40, 28))
UPPER = pose(ty=-1, lean=1, ne=(25, 27), nw=(28, 16), fe=(36, 33), fw=(36, 29), face="shout", sway=1, lift=1)
WIND = pose(lean=-4, tx=-1, ty=1, ne=(11, 31), nw=(8, 27), fe=(37, 31), fw=(40, 29), nk=(19, 50), fk=(32, 50), sway=-1)
WIND2 = pose(**{**WIND, "lean": -5, "nw": (7, 26)})
HEAVY = pose(lean=5, tx=3, ty=1, ne=(29, 30), nw=(45, 29), fe=(33, 33), fw=(32, 30),
             nk=(18, 50), na=(12, 55), nf=10, fk=(36, 49), fa=(39, 55), face="shout", sway=3)
LAUNCH_A = pose(ty=3, lean=-1, nk=(21, 51), fk=(33, 51), ne=(14, 36), nw=(17, 41), fe=(37, 31), fw=(40, 28))
LAUNCH = pose(ty=-4, lean=1, ne=(26, 22), nw=(29, 9), fe=(35, 31), fw=(35, 27), nk=(20, 47), na=(18, 54),
              fk=(32, 46), fa=(33, 52), ff=20, face="shout", sway=1, lift=2)
AIR = pose(ty=-2, lean=-2, nk=(24, 44), na=(19, 49), nf=30, fk=(37, 42), fa=(45, 44), ff=-60,
           ne=(15, 29), nw=(19, 25), fe=(33, 30), fw=(31, 26), sway=2, lift=1)
BLOCK = pose(lean=-1, ty=2, nk=(20, 50), fk=(32, 50), ne=(26, 31), nw=(30, 22), fe=(37, 30), fw=(34, 23), hy=1)
HURT = pose(lean=-4, tx=-1, hx=-2, hy=1, ne=(11, 30), nw=(7, 33), fe=(36, 30), fw=(39, 34), nk=(20, 50), fk=(31, 49),
            face="shut", sway=-2, lift=1)
HURT2 = pose(**{**HURT, "lean": -2, "hx": -1})
KNEEL = pose(ty=6, lean=2, hy=1, nk=(22, 56), na=(14, 58), nf=60, fk=(32, 52), fa=(31, 58), ne=(14, 38), nw=(15, 44),
             fe=(34, 38), fw=(34, 44), face="shut", sway=-1)
CAST_A = pose(lean=-2, ty=1, ne=(14, 35), nw=(16, 39), fe=(31, 37), fw=(29, 39), nk=(19, 50), fk=(32, 50), sway=0)
CAST = pose(lean=3, tx=1, ne=(29, 31), nw=(42, 31), fe=(40, 29), fw=(46, 29), face="shout", sway=2,
            nk=(19, 49), na=(15, 55), fk=(34, 49), fa=(37, 55))
POWER = pose(ty=2, hy=1, nk=(17, 50), na=(14, 55), fk=(34, 50), fa=(36, 55), ne=(12, 33), nw=(12, 40),
             fe=(38, 33), fw=(38, 40), lift=2, face="shout")
DASH = pose(lean=6, tx=2, ty=1, nk=(14, 50), na=(7, 54), nf=40, fk=(34, 47), fa=(37, 54), ff=10,
            ne=(12, 33), nw=(7, 35), fe=(29, 33), fw=(25, 36), sway=5, lift=-1)

def full_set():
    A = {}
    A["idle"] = (seq(B, (BREATHE, 4), (B, 4))[:-1], 8, True)
    A["walk"] = (cycle(8, lambda ph: gait(ph, 4, 2.5, 1, 1, 2.5, False)), 10, True)
    A["run"] = (cycle(8, lambda ph: gait(ph, 7, 4, 3.5, 1, 0, True)), 15, True)
    A["jump"] = (seq(CROUCH, (TUCK, 3)), 16, False)
    A["fall"] = (seq(FALL1, (FALL2, 2), (FALL1, 2))[:-1], 8, True)
    A["light1"] = (seq(B, (JAB_A, 1), (JAB, 1), (JAB, 1), (G, 2)), 20, False)
    A["light2"] = (seq(G, (CROSS_A, 1), (CROSS, 1), (CROSS, 1), (G, 2)), 20, False)
    A["light3"] = (seq(G, (KICK_A, 1), (KICK, 1), (KICK, 1), (G, 2)), 20, False)
    A["light4"] = (seq(G, (UPPER_A, 1), (UPPER, 1), (UPPER, 1), (G, 2)), 20, False)
    A["windup"] = (seq(B, (WIND, 2), (WIND2, 1)), 12, False)
    A["heavy"] = (seq(WIND, (WIND2, 1), (HEAVY, 1), (HEAVY, 2), (G, 3)), 16, False)
    A["launcher"] = (seq(B, (LAUNCH_A, 2), (LAUNCH, 1), (LAUNCH, 2)), 16, False)
    A["air"] = (seq(TUCK, (AIR, 2), (AIR, 1)), 18, False)
    A["block"] = (seq(B, (BLOCK, 2)), 18, False)
    A["hurt"] = (seq(HURT, (HURT2, 2)), 14, False)
    A["ko"] = (seq(HURT, (KNEEL, 2)) + ["LYING", "LYING"], 8, False)
    A["cast"] = (seq(B, (CAST_A, 2), (CAST, 1), (CAST, 2)), 16, False)
    A["charge"] = (seq(POWER, (pose(**{**POWER, "lift": 4, "ty": 1}), 2), (POWER, 2))[:-1], 10, True)
    A["dash"] = (seq(B, (DASH, 2), (DASH, 1)), 18, False)
    A["rush"] = (seq(DASH, (JAB, 2), (JAB, 2)), 16, False)
    return A

def enemy_set():
    """compact set (about 28 frames); the game maps the other actions onto these"""
    A = {}
    A["idle"] = (seq(B, (BREATHE, 2), (B, 2))[:-1], 6, True)
    A["run"] = (cycle(6, lambda ph: gait(ph, 7, 4, 3.5, 1, 0, True)), 12, True)
    A["jump"] = ([TUCK], 1, False)
    A["fall"] = ([FALL1], 1, False)
    A["windup"] = ([WIND, WIND2], 8, False)
    A["light1"] = ([JAB_A, JAB, G], 12, False)
    A["heavy"] = ([WIND2, HEAVY, G], 8, False)
    A["cast"] = ([CAST_A, CAST], 8, False)
    A["hurt"] = ([HURT, HURT2], 10, False)
    A["ko"] = ([HURT, KNEEL, "LYING"], 6, False)
    A["block"] = ([BLOCK], 1, False)
    return A

def npc_set():
    return {"idle": (seq(B, (BREATHE, 2), (B, 2))[:-1], 5, True)}

ALIAS = {"walk": "run", "light2": "light1", "light3": "light1", "light4": "light1", "launcher": "heavy",
         "air": "light1", "rush": "light1", "dash": "run", "charge": "cast", "stun": "hurt", "knock": "hurt"}

# ---------------------------------------------------------------- output
def render_character(d):
    use_palette(d)
    anims = full_set() if d["full"] else (npc_set() if d["npc"] else enemy_set())
    frames, table, cache = [], {}, {}
    for name, (poses, fps, loop) in anims.items():
        idx = []
        for p in poses:
            key = "LYING" if p == "LYING" else repr(p)
            if key not in cache:
                cache[key] = len(frames)
                frames.append(lying(d) if p == "LYING" else build(p, d))
            idx.append(cache[key] + 1)
        table[name] = (fps, loop, idx)
    return frames, table

def frame_ids(p, d):
    return lying_ids(d) if p == "LYING" else build(p, d, ids=True)

def layer_frames():
    """returns ({(body, layer): [RGBA images]}, {hairstyle: [RGBA images]}, anim table)"""
    anims = full_set()
    order, cache, table = [], {}, {}
    for name, (poses, fps, loop) in anims.items():
        idx = []
        for p in poses:
            key = "LYING" if p == "LYING" else repr(p)
            if key not in cache:
                cache[key] = len(order)
                order.append(p)
            idx.append(cache[key] + 1)
        table[name] = (fps, loop, idx)
    base = design("Player", full=True)
    use_palette(base)
    names = pk.NAMES
    gid = {pk.RID[n]: g for n, g in GROUP.items()}
    eye = pk.RID["eye"]
    body_out = {}
    bald = {}
    for bname, extra in BODIES:
        d = {**base, **extra, "nohair": True}
        layers = {k: [] for k in ["Base"] + TINTS}
        for p in order:
            rid, lvl, a = frame_ids(p, d)
            if bname == "Male":
                bald[repr(p) if p != "LYING" else "LYING"] = (rid, lvl, a)
            rgb = pk.PAL[rid, lvl]
            for k in layers:
                layers[k].append(np.zeros((FH, FW, 4), np.uint8))
            for y, x in zip(*np.nonzero(a)):
                r, l = rid[y, x], lvl[y, x]
                g = gid.get(r)
                if l == 0 or g is None or (r == eye and l >= 4):
                    layers["Base"][-1][y, x] = (*rgb[y, x], 255)
                else:
                    layers[g][-1][y, x] = (GREY[l], GREY[l], GREY[l], 255)
                    if l in SHINE:
                        layers["Base"][-1][y, x] = (255, 255, 255, SHINE[l])
        for k, ims in layers.items():
            body_out[(bname, k)] = [Image.fromarray(m, "RGBA") for m in ims]
    hair_out = {}
    hid = pk.RID["hair"]
    for hname, st, tail in HAIRSTYLES:
        d = {**base, "style": st, "ponytail": tail}
        ims, tops = [], []
        for p in order:
            rid, lvl, a = frame_ids(p, d)
            brid, blvl, ba = bald[repr(p) if p != "LYING" else "LYING"]
            m = np.zeros((FH, FW, 4), np.uint8)
            top = np.zeros((FH, FW, 4), np.uint8)
            take = a & ((rid == hid) | ~ba | ((lvl == 0) & ((brid != rid) | (blvl != 0))))
            for y, x in zip(*np.nonzero(take)):
                l = lvl[y, x]
                if l == 0:
                    m[y, x] = (*pk.hexc(INK), 255)
                else:
                    m[y, x] = (GREY[l], GREY[l], GREY[l], 255)
                    if l in SHINE:
                        top[y, x] = (255, 255, 255, SHINE[l])
            ims.append(Image.fromarray(m, "RGBA"))
            tops.append(Image.fromarray(top, "RGBA"))
        hair_out[hname] = ims
        hair_out[hname + "Top"] = tops
    return body_out, hair_out, table, len(order)

def main():
    os.makedirs(OUT, exist_ok=True)
    chars = []
    for d in DESIGNS:
        frames, table = render_character(d)
        chars.append((d, frames, table))
        print(d["name"], len(frames), "frames")

    # pack: each character's frames then the mirrored copies, contiguous, into 1024 x 1008 sheets
    cap = COLS * ROWS
    sheets, placed, cur, used = [], {}, [], 0
    for d, frames, table in chars:
        block = frames + [f.transpose(Image.FLIP_LEFT_RIGHT) for f in frames]
        first_npc = d["npc"] and not any(c[0]["npc"] for c in chars[:chars.index((d, frames, table))])
        if used + len(block) > cap or first_npc:   # NPCs start their own sheet so the enemy sheets keep their ids
            sheets.append(cur); cur, used = [], 0
        placed[d["name"]] = (len(sheets) + 1, used)
        cur += block; used += len(block)
    sheets.append(cur)
    for old in os.listdir(OUT):
        if (old.startswith("sheet_") or old.startswith("layers_")) and old.endswith(".png"):
            os.remove(os.path.join(OUT, old))
    for n, block in enumerate(sheets, 1):
        rows = math.ceil(len(block) / COLS)
        im = Image.new("RGBA", (COLS * FW, rows * FH))
        for i, f in enumerate(block):
            im.alpha_composite(f, ((i % COLS) * FW, (i // COLS) * FH))
        im.save(os.path.join(OUT, "sheet_%d.png" % n))

    # the player's layers: LAYERS_PER_SHEET layers to a sheet, not mirrored (the game flips with a negative rect)
    body_l, hair_l, ltable, lcount = layer_frames()
    blocks = [("Body", b, k, body_l[(b, k)]) for b, _ in BODIES for k in ["Base"] + TINTS]
    blocks += [("Hair", h + t, None, hair_l[h + t]) for h, _, _ in HAIRSTYLES for t in ("", "Top")]
    lsheets, lplace = [], {}
    for i in range(0, len(blocks), LAYERS_PER_SHEET):
        group = blocks[i:i + LAYERS_PER_SHEET]
        n = len(lsheets) + 1
        frames_all = []
        for kind, a, b, ims in group:
            lplace[(kind, a, b)] = (n, len(frames_all))
            frames_all += ims
        rows = math.ceil(len(frames_all) / COLS)
        im = Image.new("RGBA", (COLS * FW, rows * FH))
        for j, f in enumerate(frames_all):
            im.alpha_composite(f, ((j % COLS) * FW, (j // COLS) * FH))
        im.save(os.path.join(OUT, "layers_%d.png" % n))
        lsheets.append(n)
    # preview of the layers tinted with a few looks (what the game does with ImageColor3)
    def tinted(fr, body, hairst, cols):
        out = Image.new("RGBA", (FW, FH))
        for k in ["Base"] + TINTS:
            out.alpha_composite(tint(body_l[(body, k)][fr], cols.get(k)))
        out2 = Image.new("RGBA", (FW, FH))
        for k in TINTS:
            out2.alpha_composite(tint(body_l[(body, k)][fr], cols.get(k)))
        out2.alpha_composite(body_l[(body, "Base")][fr])
        if hairst:
            out2.alpha_composite(tint(hair_l[hairst][fr], cols.get("Hair")))
            out2.alpha_composite(hair_l[hairst + "Top"][fr])
        return out2
    def tint(im, col):
        if not col:
            return im
        c = np.array(pk.hexc(col), float)
        a = np.array(im).astype(float)
        a[..., :3] = np.clip(a[..., :3] * c / 255, 0, 255)
        return Image.fromarray(a.astype(np.uint8), "RGBA")
    looks = [("Male", "Spiky", dict(Skin="#f6c9a4", Hair="#c4c1d8", Top="#238088", Bottom="#3a3c48", Accent="#d23440", Eye="#9b6ad6")),
             ("Female", "Long", dict(Skin="#cf9268", Hair="#2a2734", Top="#d23440", Bottom="#2c2f3c", Accent="#ecc048", Eye="#4cb85a")),
             ("Male", "Wild", dict(Skin="#925a42", Hair="#e0582c", Top="#36427a", Bottom="#43424f", Accent="#ecc048", Eye="#e89a34")),
             ("Female", "Ponytail", dict(Skin="#ffe3cc", Hair="#e872ae", Top="#683a86", Bottom="#2a2a32", Accent="#3aa7a8", Eye="#4a90e0")),
             ("Male", "Short", dict(Skin="#f6c9a4", Hair="#433f50", Top="#d87024", Bottom="#365080", Accent="#2a2a32", Eye="#4a90e0")),
             ("Female", "Topknot", dict(Skin="#b07658", Hair="#ecc048", Top="#3aa7a8", Bottom="#43424f", Accent="#d23440", Eye="#9b6ad6"))]
    fr = ltable["idle"][2][0] - 1
    prev = Image.new("RGBA", (len(looks) * (FW * 4 - 40) + 40, FH * 4), (236, 232, 222, 255))
    for i, (b, h, cols) in enumerate(looks):
        prev.alpha_composite(tinted(fr, b, h, cols).resize((FW * 4, FH * 4), Image.NEAREST), (i * (FW * 4 - 40), 0))
    prev.save(os.path.join(OUT, "custom_looks.png"))

    # previews
    lineup = Image.new("RGBA", (len(chars) * FW * 4 // 2, 2 * FH * 4), (236, 232, 222, 255))
    for i, (d, frames, table) in enumerate(chars):
        f = frames[table["idle"][2][0] - 1].resize((FW * 4, FH * 4), Image.NEAREST)
        lineup.alpha_composite(f, ((i % 7) * FW * 4 - 40 * (i % 7), (i // 7) * FH * 4))
    lineup = lineup.crop((0, 0, 7 * (FW * 4 - 40) + 40, 2 * FH * 4))
    lineup.save(os.path.join(OUT, "lineup.png"))
    d0, f0, t0 = chars[0]
    f = f0[t0["idle"][2][0] - 1]
    f.crop((OX + 12, OY, OX + 44, OY + 28)).resize((32 * 12, 28 * 12), Image.NEAREST).save(os.path.join(OUT, "face.png"))
    reel, durs = [], []
    for nm, reps in (("idle", 2), ("walk", 2), ("run", 3), ("jump", 1), ("fall", 2), ("light1", 1), ("light2", 1),
                     ("light3", 1), ("light4", 1), ("heavy", 1), ("launcher", 1), ("air", 1), ("block", 1),
                     ("cast", 1), ("charge", 2), ("dash", 1), ("rush", 1), ("hurt", 1), ("ko", 1)):
        fps, loop, idx = t0[nm]
        for _ in range(reps):
            for i in idx:
                bg = Image.new("RGBA", (FW, FH), (236, 232, 222, 255))
                bg.alpha_composite(f0[i - 1])
                reel.append(bg.resize((FW * 4, FH * 4), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
                durs.append(int(1000 / fps))
        durs[-1] += 250
    reel[0].save(os.path.join(OUT, "fighter_01.gif"), save_all=True, append_images=reel[1:], duration=durs, loop=0, disposal=2)

    # game data
    L = ["--[[ GENERATED by tools/fighters.py: do not edit by hand.",
         "\tSheets: assets/characters/sheet_N.png, frames FrameW x FrameH, Cols per row, left to right.",
         "\tCharacters[id] = { Sheet = N, Start = first slot (0-based), Count = frames; slot Start + Count + i is frame i mirrored,",
         "\tAnims = { name -> { Fps, Loop, Frames } } }. Alias maps game actions a character does not have. ]]",
         "return {",
         "\tFrameW = %d," % FW, "\tFrameH = %d," % FH, "\tCols = %d," % COLS, "\tSheets = %d," % len(sheets),
         "\tFootY = %d, -- feet rest on this row" % (61 + OY + 1),
         "\tAlias = { %s }," % ", ".join('%s = "%s"' % kv for kv in ALIAS.items()),
         "\tCharacters = {"]
    for d, frames, table in chars:
        sh, start = placed[d["name"]]
        L.append("\t\t%s = {" % d["name"])
        L.append("\t\t\tSheet = %d, Start = %d, Count = %d,%s" % (sh, start, len(frames), " Npc = true," if d["npc"] else ""))
        L.append("\t\t\tAnims = {")
        for nm, (fps, loop, idx) in table.items():
            L.append("\t\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
        L.append("\t\t\t},")
        L.append("\t\t},")
    L.append("\t},")
    # the player's colourable layers
    L.append("\t-- the player: layered and tinted. Body[b][layer] / Hair[style] = { Sheet, Start } on layers_N.png (not mirrored)")
    L.append("\tLayers = {")
    L.append("\t\tSheets = %d, Count = %d," % (len(lsheets), lcount))
    L.append("\t\tTints = { %s }," % ", ".join('"%s"' % t for t in TINTS))
    L.append("\t\tBodies = { %s }," % ", ".join('"%s"' % b for b, _ in BODIES))
    L.append("\t\tHairStyles = { %s }," % ", ".join('"%s"' % h for h, _, _ in HAIRSTYLES))
    L.append("\t\tBody = {")
    for b, _ in BODIES:
        L.append("\t\t\t%s = { %s }," % (b, ", ".join("%s = { Sheet = %d, Start = %d }" % (k, *lplace[("Body", b, k)]) for k in ["Base"] + TINTS)))
    L.append("\t\t},")
    L.append("\t\tHair = {")
    for h, _, _ in HAIRSTYLES:
        L.append("\t\t\t%s = { Sheet = %d, Start = %d, TopSheet = %d, TopStart = %d }," % (h, *lplace[("Hair", h, None)], *lplace[("Hair", h + "Top", None)]))
    L.append("\t\t},")
    L.append("\t\tAnims = {")
    for nm, (fps, loop, idx) in ltable.items():
        L.append("\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
    L.append("\t\t},")
    L.append("\t},")
    L += ["}", ""]
    open(LUA, "w").write("\n".join(L))
    print("sheets:", len(sheets), {k: v for k, v in placed.items()})

if __name__ == "__main__":
    main()
