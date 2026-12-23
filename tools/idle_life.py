"""IDLE LIFE: a natural standing loop made from one drawing, for a fighter whose sheet never drew one.
Nothing is redrawn: each part of the body (RIG) moves whole pixels on its own beat. Her weight shifts slowly from the ankles
up through the knees and hips; the chest lifts with the breath, the head follows a moment later, the hands trail behind,
hair and cloth swing last; the boots never move. Once every two breaths she blinks. (The older held idle, classic_v2.breathe, moved everything above the knees as one block.)
Out: assets/fighters/<name>/<name>_idle.png, which duel_fighters_v2.py packs like any drawn strip.
Run: python3 tools/idle_life.py kodi            then python3 tools/duel_fighters_v2.py"""
import math, os, sys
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
    "rime": {
        "src": "09_rime",
        "parts": [
            ("ribbons", lambda x, y: x < 43 and 28 < y < 51, [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 1, 0.20, lambda x, y: 1), ("y", 2.6, 0.45, lambda x, y: ramp(x, 42, 24))]),
            ("mist", lambda x, y: x > 94 and y < 36, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 2.2, 0.28, lambda x, y: ramp(x, 80, 112)), ("sway", 1.8, 0.25, lambda x, y: ramp(y, 36, 20))]),
            ("head", lambda x, y: y < 52 and x < 90 and not (x > 82 and y > 44), [("sway", 1.5, 0.05, lambda x, y: 1), ("y", 1, 0.20, lambda x, y: 1)]),
            ("blade", lambda x, y: x > 80 and y < 75, [("sway", 1.4, 0.0, lambda x, y: 1), ("y", 1, 0.0, lambda x, y: 1), ("y", 2.2, 0.28, lambda x, y: ramp(x, 80, 112))]),
            ("far arm", lambda x, y: x > 80 and 75 <= y < 92, [("sway", 1.2, 0.0, lambda x, y: 1), ("sway", 1.2, 0.16, lambda x, y: ramp(y, 76, 90))]),
            ("near arm", lambda x, y: x < 50 and 52 <= y < 94, [("sway", 1.3, 0.0, lambda x, y: 1), ("y", 1, 0.10, lambda x, y: 1)]),
            ("coat", lambda x, y: 49 < x < 82 and 86 < y < 96, [("sway", 1.0, 0.0, lambda x, y: 1), ("sway", 1.3, 0.16, lambda x, y: ramp(y, 85, 93))]),
            ("body", lambda x, y: y < 112, [("sway", 1.4, 0.0, lambda x, y: ramp(y, 111, 66)), ("y", 1, 0.0, lambda x, y: 1 if 52 <= y < 80 else 0)]),
        ],
        "eyes": [(60, 34, 68, 40), (75, 34, 79, 40)], "skin": (66, 44), "lash": (65, 36),
    },
    "nyx": {  # (from the first frame of turning round: standing, one hand in the pocket, glove up. He does not rock: too
        # sure of himself to move. Planted, one slow breath, the glove drifting as if it weighed nothing, its light beating)
        "strip": ("nyx_turn.png", 1), "breaths": 1,
        "parts": [
            ("head", lambda x, y: y < 57, [("y", 1, 0.16, lambda x, y: 1)]),
            ("glove", lambda x, y: x > 78 and 57 <= y < 82, [("y", 2.4, 0.34, lambda x, y: ramp(x, 76, 88))]),
            ("body", lambda x, y: y < 84, [("y", 1, 0.0, lambda x, y: 1 if 57 <= y < 80 else 0)]),
        ],
        "eyes": [(56, 40, 63, 43), (70, 40, 75, 43)], "skin": (66, 45), "lash": (66, 39),
        # his drawn face was a mild one: heavy lids sloping to the nose, a smirk up one side. (row, first x, a letter a pixel)
        "face": [
            (37, 56, "mSSSSSDDD"), (38, 56, "mSSSSSSm"), (39, 55, "DDmmmmmmm"), (40, 56, "DDDDDDDDD"),
            (41, 56, "SWVPVVWSS"), (42, 56, "SWVLVLWSS"), (43, 56, "SSWLLWSSS"),
            (37, 69, "DDDSSS"), (38, 70, "mSSSSm"), (39, 70, "mmmmDD"), (40, 69, "DDDDDDD"),
            (41, 69, "SVPVVWS"), (42, 69, "SVLVLWS"), (43, 69, "SSLLWSS"),
            (48, 70, "M"), (49, 62, "SSSSSSMMS"), (50, 60, "SMMMMMMmS"), (51, 63, "mmm"),
        ],
        "ink": {"S": (252, 226, 204), "D": (20, 18, 34), "W": (238, 240, 244), "V": (110, 80, 162), "P": (46, 22, 85), "L": (147, 106, 202),
                "M": (110, 76, 84), "m": (212, 160, 148)},
        "light": ((84, 60, 96, 69), [(111, 204, 202), (174, 236, 232), (238, 240, 244)]),  # the palm light: where, and its colours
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


def repaint(f, rig):
    """a face drawn over the one that came ("face"), a letter a pixel in the colours of "ink" """
    for y, x0, line in rig.get("face", []):
        for k, c in enumerate(line):
            f[y, x0 + k, :3] = rig["ink"][c]
    return f


def dim(f, rig, low):
    """a light beating: at the bottom of the beat its brightest colours fall one step"""
    if "light" not in rig or not low:
        return f
    f, ((x0, y0, x1, y1), steps) = f.copy(), rig["light"]
    box = f[y0:y1 + 1, x0:x1 + 1]
    was = box[..., :3].copy()
    for a, b in zip(steps[1:], steps):
        box[(was == a).all(2), :3] = b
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


def make(name):
    rig = RIG[name]
    strip, at = rig.get("strip", (None, 1))  # one frame of a drawn strip, or the first of the old idle
    im = Image.open(os.path.join(ROOT, "assets", "fighters", name, strip) if strip else
                    os.path.join(ROOT, "assets", "duels", "source", "v2", rig["src"], "idleA.png")).convert("RGBA")
    src = repaint(np.array(im)[:, 128 * (at - 1):128 * at].copy(), rig)
    shut = blink(src, rig)
    out = Image.new("RGBA", (128 * FRAMES, 128), (0, 0, 0, 0))
    for i in range(FRAMES):
        t = i * rig.get("breaths", BREATHS) / FRAMES
        f = frame(dim(shut if i == FRAMES - 5 else src, rig, wave(t % 1.0, 0.1) < 0.25), rig, t % 1.0, i / FRAMES)
        out.paste(Image.fromarray(f), (128 * i, 0))
    path = os.path.join(ROOT, "assets", "fighters", name, f"{name}_idle.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path)
    return path


if __name__ == "__main__":
    for n in sys.argv[1:] or RIG:
        print("idle ->", make(n))
