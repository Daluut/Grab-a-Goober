"""IDLE LIFE: a natural standing loop made from one drawing, for a fighter whose sheet never drew one.
Nothing is redrawn: each part of the body (RIG) moves whole pixels on its own beat. Her weight shifts slowly from the ankles
up through the knees and hips; the chest lifts with the breath, the head follows a moment later, the hands trail behind,
hair and cloth swing last; the boots never move. Once every two breaths she blinks. (The older held idle, classic_v2.breathe, moved everything above the knees as one block.)
Out: assets/fighters/<name>/<name>_idle.png, which duel_fighters_v2.py packs like any drawn strip.
Run: python3 tools/idle_life.py kodi            then python3 tools/duel_fighters_v2.py"""
import json, math, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAMES, BREATHS = 24, 2  # 24 frames at the idle's 8 a second: a breath every 1.5 s

# A part: where it is (x, y -> bool, first match wins), then its moves. A move: "y" = up with the breath, "sway" =
# forward and back with her weight (one sway = the whole loop); how far (px), how late (share of its beat), and how
# much of it reaches this pixel (0 at the joint, 1 at the tip).
def ramp(v, a, b):
    return min(1.0, max(0.0, (v - a) / (b - a)))

RIG = {
    "kodi": {
        "src": "01_kodi",
        "parts": [
            ("braid", lambda x, y: x < 31 and y < 60, [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 2.4, 0.40, lambda x, y: ramp(x, 34, 21))]),
            ("head", lambda x, y: y < 52 and not (x < 58 and y > 47), [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 1, 0.20, lambda x, y: 1)]),
            ("front arm", lambda x, y: x > 82 and 60 < y < 86, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 2.4, 0.30, lambda x, y: ramp(x, 82, 106))]),
            ("back arm", lambda x, y: x < 47 and y < 105, [("sway", 1.4, 0.0, lambda x, y: 1), ("sway", 1.2, 0.14, lambda x, y: ramp(y, 64, 96)), ("y", 1, 0.10, lambda x, y: 1)]),
            ("skirt", lambda x, y: 62 < x < 89 and 85 < y < 100, [("sway", 1.0, 0.0, lambda x, y: 1), ("sway", 1.4, 0.16, lambda x, y: ramp(y, 84, 94))]),
            ("body", lambda x, y: y < 112, [("sway", 1.4, 0.0, lambda x, y: ramp(y, 111, 66)), ("y", 1, 0.0, lambda x, y: 1 if 52 <= y < 76 else 0)]),
        ],
        # closed eyes: (x0, y0, x1, y1) of each eye, the skin beside it, the lash line's row
        "eyes": [(61, 35, 68, 40), (76, 35, 79, 40)], "skin": (66, 44), "lash": (65, 36),
    },
    "rime": {  # (from the last frame of the entrance: the guard, blade up. No swaying: only the breath, and what hangs or trails)
        "strip": ("rime_intro.png", 8),
        "parts": [
            ("ribbons", lambda x, y: x < 40 and 30 < y < 51, [("y", 1, 0.20, lambda x, y: 1), ("y", 2.6, 0.45, lambda x, y: ramp(x, 40, 22))]),
            ("head", lambda x, y: y < 53 and x < 89, [("y", 1, 0.20, lambda x, y: 1)]),
            ("blade", lambda x, y: x > 80 and y < 76, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.8, 0.28, lambda x, y: ramp(x, 80, 112))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if 53 <= y < 80 else 0)]),
        ],
        "eyes": [(57, 35, 66, 41), (73, 35, 78, 41)], "skin": (68, 43), "lash": (60, 36),
    },
    "seiryu": {  # (from the guard the second strike ends in: calm, scroll held low. Only the breath, and the coat's tails after it)
        "strip": ("seiryu_light_2.png", 6),
        "parts": [
            ("head", lambda x, y: y < 57, [("y", 1, 0.20, lambda x, y: 1)]),
            ("scroll", lambda x, y: x > 61 and 60 <= y < 88 and x - 61 > (79 - y) * 0.9, [("y", 1, 0.10, lambda x, y: 1), ("y", 1.5, 0.30, lambda x, y: ramp(x, 72, 92))]),
            ("back tail", lambda x, y: x < 43 and 80 <= y < 112, [("y", 1.8, 0.36, lambda x, y: ramp(x, 43, 28))]),
            ("front tail", lambda x, y: x > 86 and 84 <= y < 111, [("y", 1.6, 0.42, lambda x, y: ramp(y, 84, 100))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if 57 <= y < 86 else 0)]),
        ],
        "eyes": [(61, 41, 68, 46), (73, 41, 79, 45)], "skin": (67, 48), "lash": (63, 42),
    },
    "vesper": {  # (from the guard his elbow starts in. Only the breath; the knife hand and the cape's tip come after it)
        "strip": ("vesper_light_2.png", 1),
        "parts": [
            ("head", lambda x, y: y < 50 or (x > 60 and y < 58), [("y", 1, 0.20, lambda x, y: 1)]),
            ("knife arm", lambda x, y: x > 81 and 69 <= y < 101 and y < x + 2, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.4, 0.30, lambda x, y: ramp(x, 84, 102))]),
            ("cape", lambda x, y: x < 34 and 66 <= y < 100, [("y", 1.8, 0.36, lambda x, y: ramp(x, 34, 21))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 86 else 0)]),
        ],
        "eyes": [(67, 41, 76, 47), (82, 42, 87, 48)], "skin": (79, 47), "lash": (72, 43),
    },
    "pip": {  # (from the guard the lantern swing ends in. Only the breath; the book and the lantern come a little after it)
        "strip": ("pip_light_2.png", 6),
        "parts": [
            ("head", lambda x, y: y < 54, [("y", 1, 0.20, lambda x, y: 1)]),
            ("book", lambda x, y: x > 79 and 54 <= y < 90, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.2, 0.30, lambda x, y: ramp(x, 80, 94))]),
            ("lantern", lambda x, y: x < 40 and 86 <= y < 110, [("y", 1, 0.16, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 86 else 0)]),
        ],
        "eyes": [(56, 39, 62, 43), (70, 39, 75, 43)], "skin": (66, 46), "lash": (59, 39),
    },
    "marlo": {  # (from the guard the lantern swing ends in. Only the breath; the fist, the bandana's tails and the lantern come after it)
        "strip": ("marlo_light_2.png", 6),
        "parts": [
            ("tails", lambda x, y: x < 42 and 34 <= y < 56, [("y", 1, 0.20, lambda x, y: 1), ("y", 1.4, 0.40, lambda x, y: ramp(x, 42, 28))]),
            ("head", lambda x, y: y < 57 or (55 < x < 79 and y < 60), [("y", 1, 0.20, lambda x, y: 1)]),
            ("fist", lambda x, y: x > 84 and 56 <= y < 82, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.2, 0.30, lambda x, y: ramp(x, 84, 94))]),
            ("lantern", lambda x, y: x < 39 and 83 <= y < 110, [("y", 1, 0.16, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 86 else 0)]),
        ],
        "eyes": [(58, 40, 68, 48), (75, 40, 81, 48)], "skin": (72, 48), "lash": (64, 40),
    },
    "brakka": {  # (from the guard, fist up, cleaver on his shoulder. Only the breath: head, cloth ties and the cape's hems a little after it)
        "strip": ("brakka_light_1.png", 1),
        "parts": [
            ("near tie", lambda x, y: x > 99 and y > 68, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.3, 0.35, lambda x, y: ramp(y, 69, 78))]),
            ("far tie", lambda x, y: x < 37 and 48 <= y < 62, [("y", 1, 0.0, lambda x, y: 1), ("y", 1.3, 0.30, lambda x, y: ramp(y, 48, 58))]),
            ("head", lambda x, y: 47 < x < 85 and y < 57 and not (x > 76 and y > 47), [("y", 1, 0.20, lambda x, y: 1)]),
            ("cape left", lambda x, y: x < 45 and 82 <= y < 112, [("y", 1.6, 0.36, lambda x, y: ramp(x, 45, 28))]),
            ("cape right", lambda x, y: x > 82 and 82 <= y < 111, [("y", 1.6, 0.42, lambda x, y: ramp(y, 82, 100))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 82 else 0)]),
        ],
        "eyes": [(56, 43, 62, 47), (71, 43, 75, 46)], "skin": (65, 48), "lash": (59, 41),
    },
    "grimhold": {  # (from the guard, hammer across him. Only the breath: chest, arms and hammer together, the head a little after)
        "strip": ("grimhold_light_1.png", 1),
        "parts": [
            ("head", lambda x, y: 29 < x < 75 and y < 55 and not (x < 44 and y > 47) and not (x > 65 and y > 49), [("y", 1, 0.20, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 90 or (x < 28 and y < 102) else 0)]),
        ],
        "eyes": [(50, 39, 54, 43), (61, 39, 65, 43)], "skin": (56, 45), "lash": (52, 38),
    },
    "sumi": {  # (from her guard. Only the breath; ODETTE rides on it a little later, on her thread)
        "strip": ("sumi_light_1.png", 1),
        "parts": [
            ("odette", lambda x, y: x < 38 and y < 71 and not (x > 35 and y > 50), [("y", 1, 0.32, lambda x, y: 1)]),
            ("head", lambda x, y: 40 < x < 88 and y < 53 and not (x < 48 and y > 49), [("y", 1, 0.20, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 80 else 0)]),
        ],
        "eyes": [(60, 37, 67, 42), (76, 37, 80, 42)], "skin": (70, 45), "lash": (62, 37),
    },
    "aurel": {  # (from the guard, sword up. Only the breath: head, and the cape's hems a little after it)
        "strip": ("aurel_light_1.png", 1),
        "parts": [
            ("head", lambda x, y: 44 < x < 88 and y < 56 and not (x > 80 and y > 51) and not (x < 59 and y > 48), [("y", 1, 0.20, lambda x, y: 1)]),
            ("cape left", lambda x, y: x < 46 and 78 <= y < 114, [("y", 1.6, 0.36, lambda x, y: ramp(x, 46, 28))]),
            ("cape right", lambda x, y: x > 87 and 84 <= y < 112, [("y", 1.6, 0.42, lambda x, y: ramp(y, 84, 100))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 84 else 0)]),
        ],
        "eyes": [(62, 40, 69, 46), (76, 40, 80, 46)], "skin": (72, 44), "lash": (66, 38),
    },
    "tesshin": {  # (from his stance, sword on the belt. Only the breath: head, and the ends of the headband a little after it)
        "strip": ("tesshin_light_1.png", 1),
        "parts": [
            ("headband", lambda x, y: x < 45 and 36 <= y < 54, [("y", 1, 0.20, lambda x, y: 1), ("y", 1.3, 0.40, lambda x, y: ramp(x, 45, 34))]),
            ("head", lambda x, y: y < 56, [("y", 1, 0.20, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 90 else 0)]),
        ],
        "eyes": [(57, 39, 64, 45), (69, 39, 75, 45)], "skin": (66, 48), "lash": (61, 41),
    },
    "odo": {  # (from the guard his second blow ends in. Only the breath; the dreadlocks a little after it, the staff stands still)
        "strip": ("odo_light_2.png", 6),
        "parts": [
            ("staff", lambda x, y: x > 88, []),
            ("locks", lambda x, y: x < 52 and y < 46, [("y", 1, 0.20, lambda x, y: 1), ("y", 1.4, 0.40, lambda x, y: ramp(x, 52, 38))]),
            ("head", lambda x, y: y < 58, [("y", 1, 0.20, lambda x, y: 1)]),
            ("fist", lambda x, y: x < 52 and 58 <= y < 90, [("y", 1, 0.10, lambda x, y: 1)]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if y < 86 else 0)]),
        ],
        "eyes": [(58, 45, 65, 50), (73, 45, 78, 50)], "skin": (69, 47), "lash": (60, 41),
    },
    "ganto": {  # (from the guard his second palm ends in)
        "strip": ("ganto_light_2.png", 6),
        "parts": [
            ("head", lambda x, y: y < 54 and x < 90, [("y", 1, 0.20, lambda x, y: 1)]),
            ("front fist", lambda x, y: x > 78 and 50 <= y < 80, [("y", 2.4, 0.30, lambda x, y: ramp(x, 78, 88))]),
            ("back fist", lambda x, y: x < 51 and 56 <= y < 84, [("y", 2.0, 0.14, lambda x, y: ramp(x, 54, 42))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if 54 <= y < 80 else 0)]),
        ],
        "eyes": [(54, 36, 59, 41), (60, 38, 64, 41), (72, 37, 78, 41)], "skin": (62, 44), "lash": (62, 37),
    },
    "tink": {  # (from the guard his second jab ends in; the idle he was drawn bounced his whole body)
        "strip": ("tink_light_2.png", 6),
        "parts": [
            ("head", lambda x, y: y < 54 and x < 90, [("y", 1, 0.20, lambda x, y: 1)]),
            ("front gauntlet", lambda x, y: x > 78 and 54 <= y < 83, [("y", 2.4, 0.30, lambda x, y: ramp(x, 74, 84))]),
            ("back gauntlet", lambda x, y: x < 53 and 58 <= y < 84, [("y", 2.0, 0.14, lambda x, y: ramp(x, 56, 44))]),
            ("body", lambda x, y: y < 112, [("y", 1, 0.0, lambda x, y: 1 if 54 <= y < 80 else 0)]),
        ],
        "eyes": [(55, 36, 62, 44), (70, 36, 76, 44)], "skin": (66, 43), "lash": (59, 36),
    },
    "nyx": {  # (from the first frame of turning round: standing, one hand in the pocket, glove up)
        "strip": ("nyx_turn.png", 1),
        "parts": [
            ("head", lambda x, y: y < 57, [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 1, 0.20, lambda x, y: 1), ("sway", 1.0, 0.18, lambda x, y: ramp(y, 26, 8))]),
            ("glove", lambda x, y: x > 78 and 57 <= y < 82, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 2.4, 0.30, lambda x, y: ramp(x, 76, 90))]),
            ("pocket arm", lambda x, y: x < 48 and 57 <= y < 87, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 1, 0.10, lambda x, y: 1)]),
            ("strap", lambda x, y: x > 76 and 86 <= y < 101, [("sway", 1.0, 0.0, lambda x, y: 1), ("sway", 1.4, 0.16, lambda x, y: ramp(y, 86, 98))]),
            ("body", lambda x, y: y < 112, [("sway", 1.4, 0.0, lambda x, y: ramp(y, 111, 66)), ("y", 1, 0.0, lambda x, y: 1 if 57 <= y < 84 else 0)]),
        ],
        "eyes": [(55, 40, 63, 44), (70, 40, 75, 44)], "skin": (60, 46), "lash": (66, 39),
    },
    "volt": {  # (from the guard he ends his taunt in: his newest drawing, the eyes seen through the visor)
        "strip": ("volt_taunt.png", 6),
        "parts": [
            ("head", lambda x, y: y < 52 or (y < 57 and 53 < x < 82), [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 1, 0.20, lambda x, y: 1), ("sway", 1.0, 0.18, lambda x, y: ramp(y, 22, 8))]),
            ("front arm", lambda x, y: x > 82 and 52 <= y < 80, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 2.2, 0.30, lambda x, y: ramp(x, 80, 92))]),
            ("back arm", lambda x, y: x < 51 and 52 <= y < 80, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 1.6, 0.14, lambda x, y: ramp(x, 54, 40))]),
            ("body", lambda x, y: y < 112, [("sway", 1.4, 0.0, lambda x, y: ramp(y, 111, 66)), ("y", 1, 0.0, lambda x, y: 1 if 52 <= y < 79 else 0)]),
        ],
        "eyes": [(56, 40, 66, 46), (74, 40, 79, 46)], "skin": (69, 45), "lash": (62, 38),
    },
}


def wave(t, late):
    """one breath, 0 (out) to 1 (in): in a little faster than out, resting at the bottom"""
    p = (t - late) % 1.0
    p = p / 0.42 * 0.5 if p < 0.42 else 0.5 + (p - 0.42) / 0.58 * 0.5
    return 0.5 - 0.5 * math.cos(2 * math.pi * p)


def blink(f, rig):
    f = f.copy()
    sx, sy = rig["skin"]
    lx, ly = rig["lash"]
    skin, lash = f[sy, sx].copy(), f[ly, lx].copy()
    for x0, y0, x1, y1 in rig["eyes"]:
        f[y0:y1 + 1, x0:x1 + 1] = skin
        f[y1 - 2, x0 + 1:x1 + 1] = lash
    return f


def frame(src, rig, t, turn):
    h, w = src.shape[:2]
    out = np.zeros_like(src)
    for y in range(h):
        for x in range(w):
            dx = dy = 0.0
            for _, inside, moves in rig["parts"]:
                if inside(x, y):
                    for axis, far, late, share in moves:
                        if axis == "y":
                            dy += far * wave(t, late) * share(x, y)
                        else:
                            dx += far * math.sin(2 * math.pi * (turn - late)) * share(x, y)
                    break
            sx, sy = x - int(math.floor(dx + 0.5)), y + int(math.floor(dy + 0.5))
            if 0 <= sx < w and 0 <= sy < h:
                out[y, x] = src[sy, sx]
    return out


def grown(name, rig):
    """a fighter cut bigger ("_grow" in its import.json, strip_import.py): the rig was measured on the smaller drawing, so
    every pixel looks up its place there (about the middle of the frame, 64, and the floor, 120)"""
    path = os.path.join(ROOT, "assets", "duels", "source", "user", name, "import.json")
    g = json.load(open(path)).get("_grow") if os.path.exists(path) else None
    if not g:
        return rig

    def back(fn):
        return lambda x, y: fn(64 + (x - 64) / g, 120 + (y - 120) / g)

    def on(x, y):
        return int(round(64 + (x - 64) * g)), int(round(120 + (y - 120) * g))
    out = dict(rig)
    out["parts"] = [(n, back(inside), [(a, far, late, back(share)) for a, far, late, share in moves]) for n, inside, moves in rig["parts"]]
    # (the whole of every pixel the small eye covered)
    out["eyes"] = [(math.floor(64 + (a - 64) * g), math.floor(120 + (b - 120) * g), math.ceil(64 + (c + 1 - 64) * g) - 1, math.ceil(120 + (d + 1 - 120) * g) - 1)
                   for a, b, c, d in rig["eyes"]]
    out["skin"], out["lash"] = on(*rig["skin"]), on(*rig["lash"])
    return out


def make(name):
    rig = grown(name, RIG[name])
    strip, at = rig.get("strip", (None, 1))  # one frame of a drawn strip, or the first of the old idle
    im = Image.open(os.path.join(ROOT, "assets", "fighters", name, strip) if strip else
                    os.path.join(ROOT, "assets", "duels", "source", "v2", rig["src"], "idleA.png")).convert("RGBA")
    src = np.array(im)[:, 128 * (at - 1):128 * at]
    shut = blink(src, rig)
    out = Image.new("RGBA", (128 * FRAMES, 128), (0, 0, 0, 0))
    for i in range(FRAMES):
        t = i * BREATHS / FRAMES
        f = frame(shut if i == FRAMES - 5 else src, rig, t % 1.0, i / FRAMES)
        out.paste(Image.fromarray(f), (128 * i, 0))
    path = os.path.join(ROOT, "assets", "fighters", name, f"{name}_idle.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path)
    return path


if __name__ == "__main__":
    for n in sys.argv[1:] or RIG:
        print("idle ->", make(n))
