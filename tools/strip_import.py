"""STRIP IMPORT: turns strips as they arrive (any size, e.g. 1449 x 182, soft edges, thousands of colours) into the
game's format: assets/fighters/<name>/<name>_<animation>.png, 128 x 128 a frame, feet on row 120, the fighter's own
palette, hard edges. Source: assets/duels/source/user/<name>/<name>_<animation>.png (kept as it came).
Corrections per strip (import.json beside them): { "apex": { "zoom": 1.3, "shift": [0, 2] } }.
Run: python3 tools/strip_import.py kage            then python3 tools/duel_fighters_v2.py
A folder after the name: written there instead, to look at a set that is not complete yet."""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from duel_fighters_v2 import ANIMS, BRIEF, BRIEF_MORE, FOLDERS, FOOT, FW, ROOT
FRAMES = {"run": 8, "turn": 2, "apex": 2, "crouch_down": 2, "crouch_block": 2, "hurt_low": 3, "getup": 4, "heavy": 8,
          "grab_start": 4, "grab_miss": 4, "grab_connect": 3, "grab_throw": 8, "grabbed": 3, "thrown": 5, "run_stop": 2,
          "hurt_air": 4, "knockback": 4, "launcher": 7, "low": 5, "sweep": 7, "air_light": 5, "air_heavy": 6, "dash_attack": 6,
          "ability_1": 8, "ability_2": 8, "ult_start": 6, "ult_loop": 8, "ult_end": 6, "intro": 8, "taunt": 6, "timeover": 4,
          "walk": 8, "dash": 5, "odette_awake": 8, "odette_hand": 6, "defeat": 4, "fall": 2, "land": 3, "block": 1, "victory": 6, "idle": 6, "light_1": 5, "light_2": 6, "light_3": 7}


def palette(name):
    """the colours of the art the fighter already has"""
    d = os.path.join(ROOT, "assets", "duels", "source", "v2", next(f for f in FOLDERS if f.endswith("_" + name)))
    seen = set()
    for f in sorted(os.listdir(d)):
        if f.endswith(".png") and os.path.splitext(f)[0] in BRIEF.values():
            a = np.array(Image.open(os.path.join(d, f)).convert("RGBA"))
            seen |= {tuple(c[:3]) for c in np.unique(a[a[..., 3] > 0], axis=0).tolist()}
    return np.array(sorted(seen), float)


def green_page(im):
    """drawn on a bright green page ("_green": true; for a fighter in white and silver): everything greener than it is
    red or blue is page, wherever it is, and what is left loses its green shine"""
    a = np.array(im.convert("RGBA")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    a[(g - np.maximum(r, b)) > 26, 3] = 0
    a[..., 1] = np.minimum(g, np.maximum(r, b))
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def pink_page(im):
    """drawn on a bright magenta page ("_green": "pink"; for a fighter in green): everything whose red and blue are both
    well over its green is page, wherever it is, and what is left loses its pink edge"""
    a = np.array(im.convert("RGBA")).astype(int)
    over = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    a[..., 3] = np.where(over > 70, 0, a[..., 3])
    edge = np.clip(over, 0, None)
    a[..., 0] -= edge
    a[..., 2] -= edge
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def red_thread(im):
    """"_green": "thread" = red drawn on the green page (a thread, the edge of a slash): red and green mixed is olive, so
    what is a third red or more is red again, and what is only a thread is made a pixel wider, or it would not survive"""
    a = np.array(im.convert("RGBA")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    page = (g - np.maximum(r, b)) > 26
    # (only beside the page, and with hardly any blue: skin, wood and a yellow spark are none of it)
    mix = (r > 80) & (r > g * 0.45) & (np.minimum(r, g) - b > 34) & (g > r * 0.42) & (b < r * 0.4)
    mix &= ~((r > 165) & (g > r * 0.75) & (g < r * 1.1)) & ndimage.binary_dilation(page, iterations=3)
    a[mix, :3] = (214, 40, 36)
    red = mix | ((r > 150) & (g < 95) & (b < 95))
    thin = red & ~ndimage.binary_dilation(ndimage.binary_opening(red, np.ones((5, 5))), iterations=2)
    lab, _ = ndimage.label(thin, np.ones((3, 3)))
    thin &= np.isin(lab, np.flatnonzero(np.bincount(lab.ravel()) >= 14))
    page = (a[..., 1] - np.maximum(a[..., 0], a[..., 2])) > 26
    a[ndimage.binary_dilation(thin) & page, :3] = (214, 40, 36)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def dark_top(fr):
    """"_hair": true = a light dot or two of page left in dark hair, over the face: hair again"""
    p = np.array(fr)
    solid, light = p[..., 3] > 0, (p[..., 3] > 0) & (p[..., :3].max(2) > 105)
    skin = np.flatnonzero((light & (p[..., 0].astype(int) > p[..., 2].astype(int) + 40)).sum(1) >= 8)
    lab, n = ndimage.label(light, np.ones((3, 3)))
    for i in range(1, n + 1):
        m = lab == i
        ring = ndimage.binary_dilation(m, np.ones((3, 3))) & ~m & solid
        if m.sum() <= 9 and len(skin) and np.nonzero(m)[0].max() < skin[0] and (p[ring][:, :3].max(1) < 90).mean() > 0.8:
            around = p[ring][:, :3]
            p[m, :3] = around[around.astype(int).sum(1).argsort()[len(around) // 2]]
    return Image.fromarray(p, "RGBA")


def cut(path, n, pal, zoom=1, feet=None, ice=None, floor=None, size=None, move=(), squeeze=(), cells=None, pockets=(), page=None, green=False, fit=False, turn=()):
    im = Image.open(path).convert("RGBA")
    if green:
        im = pink_page(im) if green == "pink" else green_page(red_thread(im) if green == "thread" else im)
    a = np.array(im).astype(float)
    if (a[..., 3] == 255).all():
        # no transparency: a white page or a painted-in checkerboard. Clear the light greys reached from the edge,
        # and closed-in pockets of them big enough to hold two squares (a blade is outlined and thinner than that)
        rgb = a[..., :3]
        light = (rgb.min(2) > 195) & (rgb.max(2) - rgb.min(2) < 14)
        if page:  # "_page": 243 = only what is this white is page, and it does not leak through a gap in an outline: for
            # pale hair and pale slashes (SEIRYU), which the rule above would eat into
            light = rgb.min(2) >= page
            open_ = ndimage.binary_erosion(light, border_value=1)
            lab, m = ndimage.label(open_)
            wide = ndimage.grey_dilation(lab, size=(3, 3))
            lab = np.where(light, np.where(lab > 0, lab, wide), 0)
        else:
            lab, m = ndimage.label(light)
        edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        # "pockets": [[x, y]] = points of the strip where the page shows, closed in (between an arm and a blade)
        edge |= {lab[y, x] for x, y in pockets} - {0}
        gone = np.isin(lab, sorted(edge))
        if page:  # (the thin ends the opening missed, between two legs)
            gone = ndimage.binary_dilation(gone, iterations=14, mask=light | gone)
        a[gone, 3] = 0
        for _ in range(3):  # the pale fringe the background left around the dark outline
            rim = (a[..., 3] > 0) & ndimage.binary_dilation(a[..., 3] == 0)
            pale = (rgb.min(2) > 100) & (rgb.max(2) - rgb.min(2) < 24)
            if page:  # (only the fade along a dark outline, or what is nearly page: a slash keeps its edge)
                pale &= ndimage.binary_dilation((rgb.max(2) < 90) & (a[..., 3] > 0), iterations=4) | (rgb.min(2) > 236)
            a[rim & pale, 3] = 0
        print(f"{os.path.basename(path)}: painted background cleared; left closed in:",
              [int(c) for c in np.bincount(lab.ravel())[1:] if c > 60 and c < 4000])
    n = len(cells) if cells else n
    pitch = a.shape[1] / n
    # "move": [[x0, y0, x1, y1, dx, dy]] = a piece of the strip as it came, set down elsewhere (an arm too long for the frame)
    for x0, y0, x1, y1, dx, dy in move:
        piece = a[y0:y1, x0:x1].copy()
        a[y0:y1, x0:x1] = 0
        to = a[y0 + dy:y1 + dy, x0 + dx:x1 + dx]
        to[piece[..., 3] > 127] = piece[piece[..., 3] > 127]
    # "turn": [[[[x, y] corners], x, y, degrees]] = that shape of the strip (a hammer held up out of the frame) turned round
    # the hand at x, y (positive: to the left), and set down behind what is drawn there
    for poly, px, py, deg in turn:
        area = Image.new("L", (a.shape[1], a.shape[0]), 0)
        ImageDraw.Draw(area).polygon([tuple(q) for q in poly], fill=255)
        piece = a * (np.array(area) > 0)[..., None]
        a[np.array(area) > 0] = 0
        piece = np.array(Image.fromarray(piece.astype(np.uint8), "RGBA").rotate(deg, Image.NEAREST, center=(px, py))).astype(float)
        behind = (piece[..., 3] > 127) & (a[..., 3] <= 127)
        a[behind] = piece[behind]
    # "squeeze": [[x0, y0, x1, y1, side, pixels]] = that box of the strip made narrower (side "left" or "right" stays put)
    # or lower ("bottom" or "top" stays put): a blade or a slash too long for the frame
    for x0, y0, x1, y1, side, to in squeeze:
        box = a[y0:y1, x0:x1].copy()
        a[y0:y1, x0:x1] = 0
        if side in ("bottom", "top"):
            at = y0 if side == "top" else y1 - to
            a[at:at + to, x0:x1] = box[(np.arange(to) * (y1 - y0) / to).astype(int)]
        else:
            at = x0 if side == "left" else x1 - to
            a[y0:y1, at:at + to] = box[:, (np.arange(to) * (x1 - x0) / to).astype(int)]
    k = pitch / FW / zoom  # (zoom: a strip drawn smaller than the others, brought up to size)
    solid = a[..., 3] > 127
    # every blob goes whole to the frame its middle is in (a blade may cross the line between two frames)
    lab, m = ndimage.label(ndimage.binary_dilation(solid, iterations=2))
    owner = np.zeros(m + 1, int) - 1
    for j, (sy, sx) in enumerate(ndimage.find_objects(lab), 1):
        if (lab[sy, sx] == j).sum() > 30:
            mid = (sx.start + sx.stop) / 2
            owner[j] = min(n - 1, int(mid / pitch))
            if cells:
                owner[j] = next((i for i, c in enumerate(cells) if c[0] <= mid <= c[1]), -1)
    frame = owner[lab]
    low = [np.flatnonzero((solid & (frame == i)).any(1)).max() + 1 for i in range(n)]
    ground = np.median(sorted(low)[-max(1, n // 2):])
    if feet:  # these frames (from 1) stand on the floor; the others may reach below it (a shadow pool)
        ground = np.median([low[i - 1] for i in feet])
    if floor:  # where the floor is, in the strip as it came: a strip in the air has nobody standing on it
        ground, feet = floor, feet or [0]
    out = []
    whole = k
    for i in range(n):
        # "size": how much bigger each frame is drawn, one by one, about the middle of its cell and the floor
        k = whole / (size[i] if size else 1)
        left = i * pitch + (pitch - FW * k) / 2 if size else i * pitch
        if zoom != 1:
            c = np.flatnonzero((solid & (frame == i)).any(0))
            left = (c.min() + c.max() + 1) / 2 - FW / 2 * k
        # "cells": [[x0, x1, x, column, k]] a frame, for a strip that is not evenly spaced: what lies between x0 and x1,
        # with its x on that column of the frame, k pixels of the strip to one of the game's (and, 6th, the row its soles are on, if a blade goes lower)
        if cells:
            k = cells[i][4]
            left = cells[i][2] - cells[i][3] * k
        level = (cells[i][5] if len(cells[i]) > 5 else low[i]) if cells else low[i] if not feet and abs(low[i] - ground) <= 3.2 * k else ground  # (a pixel or two off the floor: set down)
        mask = solid & (frame == i)
        fr = np.zeros((FW, FW, 4), np.uint8)
        at_x, at_y = np.arange(FW + 1.0), np.arange(FW + 1.0)
        if fit:
            at_x, at_y = fitted(mask, left, level, k, fit, f"{os.path.basename(path)} {i + 1}")
        for y in range(FW):
            for x in range(FW):
                ys = slice(*(max(0, int(round(level + (v - FOOT - 1) * k))) for v in at_y[y:y + 2]))
                xs = slice(*(max(0, int(round(left + v * k))) for v in at_x[x:x + 2]))
                w = mask[ys, xs]
                if not w.size or w.mean() < 0.5:
                    continue
                px = a[ys, xs][w][:, :3]
                # the colour most of the block has, not a blend: hard pixels
                if ice is not None:  # a blue-white slash trail keeps its own colours (the fighter has no blue)
                    blue = (px[:, 2] - px[:, 0] > 14) & (px[:, 2] > 135)
                    if blue.mean() > 0.5:
                        fr[y, x] = (*ice[((px[blue].mean(0) - ice) ** 2).sum(1).argmin()].astype(int), 255)
                        continue
                near = ((px[:, None] - pal[None]) ** 2 * np.array([0.3, 0.59, 0.11])).sum(2).argmin(1)
                ids, ct = np.unique(near, return_counts=True)
                best = ids[ct == ct.max()]
                if len(best) > 1:
                    best = [((px.mean(0) - pal[best]) ** 2).sum(1).argmin()] and [best[((px.mean(0) - pal[best]) ** 2).sum(1).argmin()]]
                fr[y, x] = (*pal[best[0]].astype(int), 255)
        # (rounding: the soles exactly on the row the game stands on)
        b = np.flatnonzero(fr[..., 3].any(1)).max()
        if 0 < abs(b - FOOT) <= 2 and not feet and not (cells and len(cells[i]) > 5):
            fr = np.roll(fr, FOOT - b, 0)
        out.append(Image.fromarray(fr, "RGBA"))
    return out


def fitted(mask, left, level, k, g, what):
    """a pose too big for its frame ("_grow"): where each column and row of the frame looks in the strip, so that only what
    sticks out of the body (a blade, a slash, a cape) is pressed together and the body keeps its size"""
    ys, xs = np.where(mask)
    size = max(3, int(14 * k))
    lab, m = ndimage.label(ndimage.binary_opening(mask, np.ones((size, size))))
    body = np.where(lab == np.bincount(lab.ravel())[1:].argmax() + 1) if m else (ys, xs)
    x0, x1, y0 = (xs.min() - left) / k, (xs.max() + 1 - left) / k, (ys.min() - level) / k + FOOT + 1
    # (what the frame cut off before it grew stays cut off: a rope from far above, a long slash)
    x0, x1, y0 = max(x0, FW / 2 - FW / 2 * g), min(x1, FW / 2 + FW / 2 * g), max(y0, FOOT - FOOT * g)
    b0, b1, t0 = (body[1].min() - left) / k, (body[1].max() + 1 - left) / k, (body[0].min() - level) / k + FOOT + 1
    at_x, at_y = np.arange(FW + 1.0), np.arange(FW + 1.0)
    b0, b1, t0 = min(b0, 56), max(b1, 72), min(t0, 40)
    if x1 > FW and b1 < FW - 6:
        at_x = np.where(at_x > b1, b1 + (at_x - b1) * (x1 - b1) / (FW - b1), at_x)
    if x0 < 0 and b0 > 6:
        at_x = np.where(at_x < b0, b0 - (b0 - at_x) * (b0 - x0) / b0, at_x)
    if y0 < 0 and t0 > 6:
        at_y = np.where(at_y < t0, t0 - (t0 - at_y) * (t0 - y0) / t0, at_y)
    elif y0 < 0:  # (the head itself: the whole pose comes down)
        at_y += y0
    if x1 > FW or x0 < 0 or y0 < 0:
        print(f"fit {what}: x {x0:.0f} to {x1:.0f}, top {y0:.0f}, body {b0:.0f} to {b1:.0f}, top {t0:.0f}")
    return at_x, at_y


def grow(fix):
    """"_grow": 1.1 = the whole fighter that much bigger about the floor and the middle of the frame (drawn too small beside
    the others), with every repair given in frame pixels moved along"""
    g = fix["_grow"]

    def x(v):
        return v if v in (0, FW) else int(round(FW / 2 + (v - FW / 2) * g))

    def y(v):
        return v if v in (0, FW) else max(0, int(round(FOOT + (v - FOOT) * g)))
    for anim, how in fix.items():
        if anim[0] == "_":
            continue
        for c in how.get("cells", []):
            c[3], c[4] = FW / 2 + (c[3] - FW / 2) * g, c[4] / g
        for p in how.get("paste", []):
            p[3:9] = x(p[3]), y(p[4]), x(p[5]), y(p[6]), round(p[7] * g), round(p[8] * g)
        for p in how.get("paint", []):
            p[1:5] = x(p[1]), y(p[2]), x(p[3]), y(p[4])
        for p in how.get("seal", []):
            p[1:5] = x(p[1]), y(p[2]), round(p[3] * g), round(p[4] * g)
        for key in ("crouch", "sink"):
            if key in how:
                how[key][:2] = y(how[key][0]), round(how[key][1] * g)
        if set(how) & {"erase", "tint", "fray", "shift", "drop", "taper"}:
            raise SystemExit(f"_grow: {anim} has a repair grow() does not move yet")


def glitch(fr, much, colours, seed):
    """the frame broken into square blocks: `much` (0 to 1) of them recoloured by their shade, pushed sideways or gone"""
    a, rng = np.array(fr), np.random.default_rng(seed)
    out, ramp = a.copy(), [np.array(c) for c in colours]
    for y in range(0, FW, 4):
        slide = int(rng.choice([-6, -4, 0, 0, 0, 4, 6])) if rng.random() < much else 0
        for x in range(0, FW, 4):
            if rng.random() >= much or not a[y:y + 4, x:x + 4, 3].any():
                continue
            cell = a[y:y + 4, x:x + 4].copy()
            out[y:y + 4, x:x + 4] = 0
            if rng.random() < 0.16:
                continue  # a hole
            tone = ramp[(x // 12 + y // 8) % len(ramp)]
            step = np.clip(cell[..., :3].mean(2) // 64, 0, len(tone) - 1).astype(int)
            cell[..., :3] = np.where(cell[..., 3:] > 0, tone[step], 0)
            to = min(max(x + slide, 0), FW - 4)
            spot = out[y:y + 4, to:to + 4]
            spot[cell[..., 3] > 0] = cell[cell[..., 3] > 0]
    return Image.fromarray(out, "RGBA")


def sleeves(fr, how):
    """the shapes of "areas" ([x, y] corners, measured from the middle of the goggles) dyed: the outline and anything as
    light as the gauntlets stay; "light" from a red of "from" up, "dark" under it"""
    p = np.array(fr)
    r, g, b = (p[..., i].astype(int) for i in range(3))
    lens = (p[..., 3] > 0) & (b > 140) & (g >= r)
    lens[:52] = lens[76:] = False
    ys, xs = np.where(lens)
    cx, cy = round(xs.mean()), round(ys.mean())
    area = Image.new("L", fr.size, 0)
    for poly in how["areas"]:
        ImageDraw.Draw(area).polygon([(x + cx, y + cy) for x, y in poly], fill=255)
    solid = p[..., 3] > 0
    m = (np.array(area) > 0) & ndimage.binary_erosion(solid) & (r > 45) & (r < 165) & (r > g + 8)
    p[m & (r < how["from"]), :3] = how["dark"]
    p[m & (r >= how["from"]), :3] = how["light"]
    return Image.fromarray(p, "RGBA")


def level(fr, anim):
    """"_floor": true = the soles on their row in every frame: a row or so off moves the frame, more than that under the
    floor is a slash or a blade, which is cut there (animations in the air may hang above it)"""
    p = np.array(fr)
    low = np.where((p[..., 3] > 0).any(1))[0].max()
    if low > FOOT + 1:
        p[FOOT + 1:] = 0
    elif low == FOOT + 1:
        p = np.concatenate([p[1:], np.zeros_like(p[:1])])
    elif low < FOOT and ANIMS[BRIEF.get(anim) or BRIEF_MORE[anim]][3] is True:
        p = np.concatenate([np.zeros_like(p[:FOOT - low]), p[:FW - (FOOT - low)]])
    return Image.fromarray(p, "RGBA")


def made(fix, name, out, done, src):
    """"_made": strips nobody has drawn yet, put together from frames of the strips that are there (the drawn one takes
    over as soon as it is in the source folder). Each frame: { "of": [animation, frame], and any of "raw" (before tint),
    "nod": [neck row, pixels] (the head goes down), "alone" (only the biggest piece: no loose sparks), "glitch": how much }"""
    for anim, frames in fix.get("_made", {}).items():
        if os.path.exists(os.path.join(src, f"{name}_{anim}.png")):
            continue
        strip = Image.new("RGBA", (FW * len(frames), FW), (0, 0, 0, 0))
        for i, d in enumerate(frames):
            other, k = d["of"]
            fr = done[other][k - 1] if d.get("raw") else Image.open(os.path.join(out, f"{name}_{other}.png")).convert("RGBA").crop(((k - 1) * FW, 0, k * FW, FW))
            if d.get("alone"):
                a = np.array(fr)
                lab, _ = ndimage.label(a[..., 3] > 0)
                a[lab != np.bincount(lab.ravel())[1:].argmax() + 1] = 0
                fr = Image.fromarray(a, "RGBA")
            if "nod" in d:
                neck, far = d["nod"]
                low = fr.copy()
                low.paste((0, 0, 0, 0), (0, 0, FW, neck))
                head = fr.crop((0, 0, FW, neck))
                low.paste(head, (0, far), head)
                fr = low
            if "glitch" in d:
                fr = glitch(fr, d["glitch"], fix["_glitch"], i + 3)
            strip.paste(level(fr, anim) if fix.get("_floor") else fr, (i * FW, 0))
        strip.save(os.path.join(out, f"{name}_{anim}.png"))
        print(f"{name}_{anim}.png: {len(frames)} frames, put together from other strips")


def slivers(fr):
    """small spots of page white shut in by dark cloth or nothing at all (between two legs, under an arm) taken out
    ("_slivers": true, for a fighter drawn on white whose own whites are never that small)"""
    p = np.array(fr)
    solid = p[..., 3] > 0
    white = solid & (p[..., :3].min(2) >= 236)
    dark = (p[..., :3].max(2) < 110) | ~solid
    lab, _ = ndimage.label(white, np.ones((3, 3)))
    for i, _s in enumerate(ndimage.find_objects(lab), 1):
        m = lab == i
        ring = ndimage.binary_dilation(m, np.ones((3, 3))) & ~m
        if m.sum() <= 60 and dark[ring].mean() > (0.62 if m.sum() > 1 else 0.8) and np.nonzero(m)[0].mean() > 34:
            if m.sum() <= 5 and solid[ring].all():  # (a speck in the cloth: cloth again)
                around = p[ring & dark][:, :3]
                p[m, :3] = around[around.sum(1).argsort()[len(around) // 2]]
            else:
                p[m] = 0
    return Image.fromarray(p, "RGBA")


def whites(fr, how):
    """what is left of a white page round a fighter in warm colours ("_whites": {"white": [colours], "skin": [...],
    "cream": [...], "ink": [...], "hair": colour, "orange": [...]}): white in a face (an eye, teeth) stays, white in a page of a book
    turns cream, all other white is a gap; light dots along a splash of ink go; coat-orange dots in the hair are hair"""
    p = np.array(fr)
    solid = p[..., 3] > 0

    def of(key):
        return solid & (p[..., None, :3] == np.array(how[key])).all(3).any(2)
    full = np.ones((3, 3))
    skin, cream, first = of("skin"), of("cream"), np.nonzero(solid.any(1))[0].min()
    lab, _ = ndimage.label(of("white"), full)
    for i in range(1, lab.max() + 1):
        m = lab == i
        ring = ndimage.binary_dilation(m, full) & ~m
        shut = solid[ring].all()
        if shut and skin[ring].mean() > 0.2 and np.nonzero(m)[0].mean() < first + 47:
            continue
        if cream[ring].mean() > (0.35 if shut else 0.5):
            p[m, :3] = how["cream"][0]
        elif shut and m.sum() <= 2:
            around = p[ring][:, :3]
            p[m, :3] = around[around.astype(int).sum(1).argsort()[len(around) // 2]]
        else:
            p[m] = 0
    solid = p[..., 3] > 0
    ink = of("ink")
    if ink.sum() > 25:  # (a splash, not an outline)
        by = ndimage.binary_dilation(ink, iterations=3)
        light = solid & (p[..., :3].min(2) > 120)
        lab, _ = ndimage.label(light, full)
        for i in range(1, lab.max() + 1):
            m = lab == i
            if m.sum() <= 12 and by[m].all() and not solid[ndimage.binary_dilation(m, full)].all():
                p[m] = 0
    lab, _ = ndimage.label(of("orange"))
    for i in range(1, lab.max() + 1):
        m = lab == i
        if m.sum() <= 20 and np.nonzero(m)[0].max() < first + 46 and np.nonzero(m)[0].min() > first + 17:
            p[m, :3] = how["hair"]
    lab, _ = ndimage.label(p[..., 3] > 0, full)
    for i in range(1, lab.max() + 1):  # (crumbs of an effect whose white middle went)
        m = lab == i
        if m.sum() <= 9 and not (m & ink).any():
            p[m] = 0
    return Image.fromarray(p, "RGBA")


def pages(fr, how):
    """white page left in and round a fighter who wears white himself ("_pages": {"white": [colours], "keep": [colours next
    to his own whites: skin, brass, the stripes of a shirt]}): a patch of white that touches the air, or lies between dark
    outlines only, is a gap; a dot of it takes the colour beside it. "flame": [colours] = a white rim round those goes too"""
    full = np.ones((3, 3))
    for _ in range(2):
        p = np.array(fr)
        solid = p[..., 3] > 0

        def of(key):
            return solid & (p[..., None, :3] == np.array(how[key])).all(3).any(2)
        keep = of("keep")
        if "flame" in how:
            near = ndimage.binary_dilation(of("flame"), full, 2)
            for _ in range(3):
                p[of("white") & near & ndimage.binary_dilation(p[..., 3] == 0), 3] = 0
                solid = p[..., 3] > 0
        lab, _n = ndimage.label(of("white"))
        for i in range(1, lab.max() + 1):
            m = lab == i
            ring = ndimage.binary_dilation(m) & ~m
            if keep[ring].sum() >= (0.35 if solid[ring].all() else how.get("edge", 0.35)) * (ring & solid).sum():
                continue
            if solid[ring].all():
                if m.sum() <= 3:
                    around = p[ring][:, :3]
                    p[m, :3] = around[around.astype(int).sum(1).argsort()[len(around) // 2]]
                elif p[ring][:, :3].max(1).mean() < 95:
                    p[m] = 0
            else:
                p[m] = 0
        lab, _n = ndimage.label(p[..., 3] > 0, full)
        for i in range(1, lab.max() + 1):  # (crumbs)
            if (lab == i).sum() <= 3:
                p[lab == i] = 0
        fr = Image.fromarray(p, "RGBA")
    return fr


def face_only(fr, how):
    """a fighter with nothing white on him ("_face": {"white": [colours], "skin": [colours], "pale": [colours]}): white stays inside the face (eyes,
    teeth), everywhere else it is page: in the hook of a staff, between dreadlocks, round a leaf"""
    p, full = np.array(fr), np.ones((3, 3))

    def of(key):
        return (p[..., 3] > 0) & (p[..., None, :3] == np.array(how[key])).all(3).any(2)
    lab, n = ndimage.label(of("skin"))
    if n:
        face = np.pad(lab == np.bincount(lab.ravel())[1:].argmax() + 1, 12)
        face = ndimage.binary_erosion(ndimage.binary_fill_holes(ndimage.binary_closing(face, full, 5)))[12:-12, 12:-12]
    else:
        face = np.zeros(p.shape[:2], bool)
    for _ in range(2):
        solid = p[..., 3] > 0
        lab, n = ndimage.label(of("white"))
        for i in range(1, n + 1):
            m = lab == i
            if face[m].mean() > 0.5:
                continue
            ring = ndimage.binary_dilation(m, full) & ~m
            # ("hot": [colours] = the white heart of a spark, all round it fire: it stays)
            if "hot" in how and m.sum() <= 60 and solid[ring].mean() > 0.8 and of("hot")[ring].mean() > 0.3:
                continue
            if "cloth" in how and of("cloth")[ring].mean() > 0.4:  # ("cloth": [colours] = pale fur or a cape: a highlight on it, not page)
                p[m, :3] = how["cloth"][0]
                continue
            if m.sum() <= 2 and solid[ring].all():  # (a glint in the cloth: cloth)
                around = p[ring][:, :3]
                p[m, :3] = around[around.astype(int).sum(1).argsort()[len(around) // 3]]
            else:
                p[m] = 0
    if "pale" in how:
        p[face & of("pale"), :3] = how["white"][0]  # (a tooth or an eye in the shade)
        # (the page mixed with an edge: small bits of these beside the air; a slash or an arc is bigger)
        for _ in range(2):
            solid = p[..., 3] > 0
            lab, n = ndimage.label(of("pale"), full)
            for i in range(1, n + 1):
                m = lab == i
                ring = ndimage.binary_dilation(m, full) & ~m
                if m.sum() <= 9 and face[m].mean() <= 0.5:
                    if solid[ring].all():
                        around = p[ring][:, :3]
                        p[m, :3] = around[around.astype(int).sum(1).argsort()[len(around) // 3]]
                    else:
                        p[m] = 0
    lab, n = ndimage.label(p[..., 3] > 0, full)
    for i in range(1, n + 1):  # (crumbs)
        if (lab == i).sum() <= 3:
            p[lab == i] = 0
    return Image.fromarray(p, "RGBA")


def crouch(frs, waist, far, carry=()):
    """"crouch": [waist row, how far, [[frame, x0, y0, x1, y1]]] = drawn standing, wanted crouched: the legs under the waist
    are pressed together and the rest comes down on them; what hangs lower than the waist (a lantern, in its box) comes down whole"""
    out = []
    for at, fr in enumerate(frs, 1):
        a, held = np.array(fr), []
        for _, x0, y0, x1, y1 in (c for c in carry if c[0] == at):
            held.append((x0, y0, a[y0:y1 + 1, x0:x1 + 1].copy()))
            a[y0:y1 + 1, x0:x1 + 1] = 0
        n = FOOT + 1 - waist
        low = np.zeros_like(a)
        low[waist + far:FOOT + 1] = a[waist + (np.arange(n - far) * n / (n - far)).astype(int)]
        for x0, y0, piece in [(0, 0, a[:waist])] + held:
            to = low[y0 + far:y0 + far + len(piece), x0:x0 + piece.shape[1]]
            piece = piece[:len(to)]
            to[piece[..., 3] > 0] = piece[piece[..., 3] > 0]
        out.append(Image.fromarray(low, "RGBA"))
    return out


def specks(fr):
    """bright dots of the page left on the outline (in the tips of dark hair) taken out ("_specks": true, for a fighter
    whose hair and clothes are dark: a dot of up to 5 pixels with nothing but ink or air round it)"""
    p = np.array(fr)
    solid = p[..., 3] > 0
    light = solid & (p[..., :3].min(2) >= 120)
    near = (p[..., :3].max(2) < 110) | ~solid
    lab, _ = ndimage.label(light, np.ones((3, 3)))
    for i, s in enumerate(ndimage.find_objects(lab), 1):
        m = lab == i
        if m.sum() > 5:
            continue
        ring = ndimage.binary_dilation(m, np.ones((3, 3))) & ~m
        if near[ring].mean() > 0.95 and (~solid[ring]).sum() >= 2 and (p[ring & solid][:, :3].max(1) < 70).sum() >= 2:
            p[m] = 0
        elif m.sum() == 1 and p[m][0, :3].min() >= 185 and near[ring].mean() > 0.8 and solid[ring].sum() >= 4:
            around = p[ring & solid & near][:, :3]  # (one bright dot inside dark hair or cloth: hair or cloth again)
            p[m, :3] = around[around.sum(1).argsort()[len(around) // 2]]
    return Image.fromarray(p, "RGBA")


def gaps(fr):
    """"_gaps": true = an upright white sliver with only black round it (the gap between his arm and his armour, drawn white in
    the picture the strips were made from) is a gap; a glint on the armour has grey round it and stays"""
    p, full = np.array(fr), np.ones((3, 3))
    solid = p[..., 3] > 0
    lab, _ = ndimage.label(solid & (p[..., :3].min(2) >= 160), full)
    for i, s in enumerate(ndimage.find_objects(lab), 1):
        m = lab == i
        ring = ndimage.binary_dilation(m, full) & ~m
        high, wide = s[0].stop - s[0].start, s[1].stop - s[1].start
        if 8 <= m.sum() <= 60 and high >= 2 * wide and (p[ring & solid][:, :3].max(1) < 66).mean() > 0.75:
            p[m] = 0
    return Image.fromarray(p, "RGBA")


def seal(fr, cx, cy, rx, ry):
    """a round seal with an eight-pointed star, drawn over what is there ("seal": [[frame, x, y, half width, half height]])"""
    fr = fr.copy()
    d = ImageDraw.Draw(fr)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(232, 216, 255, 255), outline=(156, 104, 220, 255))
    at = [(round(cx + (rx - 1) * np.sin(i * np.pi / 4)), round(cy - (ry - 1) * np.cos(i * np.pi / 4))) for i in range(8)]
    for i in range(8):
        d.line((*at[i], *at[(i + 3) % 8]), fill=(186, 140, 240, 255))
    d.ellipse((cx - 1, cy - 1, cx + 1, cy + 1), fill=(252, 242, 241, 255))
    return fr


def main(name, out=None):
    src = os.path.join(ROOT, "assets", "duels", "source", "user", name)
    out = out or os.path.join(ROOT, "assets", "fighters", name)
    os.makedirs(out, exist_ok=True)
    fix = {}
    if os.path.exists(os.path.join(src, "import.json")):
        fix = json.load(open(os.path.join(src, "import.json")))
    if "_grow" in fix:
        grow(fix)
    # "_palette": the colours to use instead of the older art's (NYX's older frames had lost their purple and teal)
    pal = np.array(fix["_palette"], float) if "_palette" in fix else palette(name)
    done, jobs = {}, {}
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as pool:
        for f in sorted(os.listdir(src)):
            anim = os.path.splitext(f)[0][len(name) + 1:]
            if not f.endswith(".png") or anim not in FRAMES:
                continue
            how = fix.get(anim, {})
            # "add": colours the older art does not have (white ice in a slash); "_add" beside the strips: for all of them
            own = np.array(sorted({tuple(c) for c in pal.tolist()} | {tuple(map(float, c)) for c in fix.get("_add", []) + how.get("add", [])}))
            jobs[anim] = pool.submit(cut, os.path.join(src, f), FRAMES[anim], own, how.get("zoom", 1), how.get("feet"),
                                     np.array(how["ice"], float) if "ice" in how else None, how.get("floor"), how.get("size"),
                                     how.get("move", ()), how.get("squeeze", ()), how.get("cells"), how.get("pockets", ()), fix.get("_page"), fix.get("_green"), fix.get("_grow", 0), how.get("turn", ()))
        for anim, job in jobs.items():
            done[anim] = [slivers(fr) for fr in job.result()] if fix.get("_slivers") else job.result()
            if fix.get("_hair"):
                done[anim] = [dark_top(fr) for fr in done[anim]]
            if fix.get("_gaps"):
                done[anim] = [gaps(fr) for fr in done[anim]]
            if "_whites" in fix:
                done[anim] = [whites(fr, fix["_whites"]) for fr in done[anim]]
            if "_pages" in fix:
                done[anim] = [pages(fr, fix["_pages"]) for fr in done[anim]]
            if "_face" in fix:
                done[anim] = [face_only(fr, fix["_face"]) for fr in done[anim]]
            if "crouch" in fix.get(anim, {}):
                done[anim] = crouch(done[anim], *fix[anim]["crouch"])
    for anim, frs in done.items():
        # (a frame that came out wrong can borrow the same pose from another strip: "swap": { "7": ["sweep", 7] })
        frs = list(frs)
        # "erase": [[frame as drawn, [[x, y] corners]]] = that shape of the frame goes, and what is left gets its outline
        # back there (GANTO's far arm, drawn like a pack on his back)
        for at, poly in fix.get(anim, {}).get("erase", []):
            p = np.array(frs[at - 1])
            area = Image.new("L", (FW, FW), 0)
            ImageDraw.Draw(area).polygon([tuple(q) for q in poly], fill=255)
            gone = (np.array(area) > 0) & (p[..., 3] > 0)
            p[gone] = 0
            p[(p[..., 3] > 0) & ndimage.binary_dilation(gone), :3] = own[own.sum(1).argsort()[1]]
            frs[at - 1] = Image.fromarray(p, "RGBA")
        # "paste": [[frame, strip, its frame, x0, y0, x1, y1, dx, dy, clear]] = that box of another frame, laid over this one
        # (clear: the box is emptied first). SEIRYU's walk swapped the scroll to the other hand in one pose
        for at, other, k, x0, y0, x1, y1, dx, dy, clear in fix.get(anim, {}).get("paste", []):
            piece, fr = done[other][k - 1].crop((x0, y0, x1, y1)), frs[at - 1].copy()
            if clear == "under":  # (behind what is drawn there: a scabbard at his back)
                back = Image.new("RGBA", fr.size)
                back.paste(piece, (x0 + dx, y0 + dy))
                frs[at - 1] = Image.alpha_composite(back, fr)
                continue
            if clear:
                fr.paste((0, 0, 0, 0), (x0 + dx, y0 + dy, x1 + dx, y1 + dy))
            fr.paste(piece, (x0 + dx, y0 + dy), piece)
            frs[at - 1] = fr
        if fix.get("_specks"):
            frs = [specks(fr) for fr in frs]
        for at, *where in fix.get(anim, {}).get("seal", []):
            frs[at - 1] = seal(frs[at - 1], *where)
        # "mirror": [frames as drawn] = turned round (a fall drawn landing the wrong way)
        for at in fix.get(anim, {}).get("mirror", []):
            frs[at - 1] = frs[at - 1].transpose(Image.FLIP_LEFT_RIGHT)
        # "order": the frames the strip ends up with: a number (one of its own, from 1) or [another strip, frame]
        if "order" in fix.get(anim, {}):
            frs = [frs[o - 1] if isinstance(o, int) else done[o[0]][o[1] - 1] for o in fix[anim]["order"]]
        for at, (other, k) in fix.get(anim, {}).get("swap", {}).items():
            frs[int(at) - 1] = done[other][k - 1]
        f = f"{name}_{anim}.png"
        # "_rim": { "from": [colours], "to": colour } = on the outline itself those colours are only the page mixed with
        # the ink (TINK's dark hair edge came out shirt green): they become the ink
        if "_rim" in fix and anim in fix["_rim"].get("in", [anim]):  # ("in": only these strips)
            for at, fr in enumerate(frs):
                p = np.array(fr)
                m = p[..., 3] > 0
                rim = m & ~ndimage.binary_erosion(m)
                off = rim & (p[..., None, :3] == np.array(fix["_rim"]["from"])).all(3).any(2)
                p[off, :3] = fix["_rim"]["to"]
                frs[at] = Image.fromarray(p, "RGBA")
        # "_sleeves": one pose drawn with sleeves of the wrong colour, wherever it is used (TINK's guard: brown for green)
        for at in fix.get("_sleeves", {}).get("frames", {}).get(anim, []):
            frs[at - 1] = sleeves(frs[at - 1], fix["_sleeves"])
        strip = Image.new("RGBA", (FW * len(frs), FW), (0, 0, 0, 0))
        # small repairs: "paint": [[frame, x0, y0, x1, y1, darkest, lightest, [r, g, b]]] = in that box, the pixels
        # whose red is in the range take the colour (null: they are cleared)
        for at, x0, y0, x1, y1, lo, hi, col in fix.get(anim, {}).get("paint", []):
            p = np.array(frs[at - 1])
            box = p[y0:y1 + 1, x0:x1 + 1]
            hit = (box[..., 3] > 0) & (box[..., 0] >= lo) & (box[..., 0] <= hi)
            box[hit] = (*col, 255) if col else (0, 0, 0, 0)
            frs[at - 1] = Image.fromarray(p, "RGBA")
        # "tint": [[frame, x0, y0, x1, y1, from, to]] = in that box, the shades of one material become another's, light to
        # light and dark to dark; materials are lists of colours in "_materials" (a glove drawn on the wrong hand)
        for at, x0, y0, x1, y1, one, other in fix.get(anim, {}).get("tint", []):
            p = np.array(frs[at - 1])
            box = p[y0:y1 + 1, x0:x1 + 1]
            for a, b in zip(fix["_materials"][one], fix["_materials"][other]):
                box[(box[..., 3] > 0) & (box[..., :3] == a).all(2)] = (*b, 254)
            box[box[..., 3] == 254, 3] = 255
            frs[at - 1] = Image.fromarray(p, "RGBA")
        # "sink": [waist row, how far] = drawn standing, wanted crouched: everything above the waist goes down over the legs
        # "taper": [[frame, "right" or "top", pixels]] = a beam cut straight off at the frame's edge runs out to a point instead
        for at, side, depth in fix.get(anim, {}).get("taper", []):
            a = np.array(frs[at - 1])
            v = a if side == "right" else np.rot90(a, -1)  # (a view: the frame's top edge becomes the right one)
            rows = np.where(v[:, -1, 3] > 0)[0]
            if len(rows):
                mid, half = (rows.min() + rows.max()) / 2, (rows.max() - rows.min()) / 2 + 1
                far = np.abs(np.arange(FW) - mid)
                for k in range(depth):  # (k = 0 is the last column; a step every two pixels, ragged like the rest of the art)
                    v[(far > half * ((k // 2 * 2) / depth) ** 0.7 + (k // 2 % 2)) & (far < half + 8), FW - 1 - k] = 0  # (only the beam)
            frs[at - 1] = Image.fromarray(a, "RGBA")
        if "sink" in fix.get(anim, {}):
            waist, far, *which = fix[anim]["sink"]  # (a third: only these frames)
            for at, fr in enumerate(frs):
                if which and at + 1 not in which[0]:
                    continue
                top = fr.crop((0, 0, FW, waist))
                low = Image.new("RGBA", (FW, FW), (0, 0, 0, 0))
                low.paste(fr.crop((0, waist, FW, FW)), (0, waist))
                low.paste(top, (0, far), top)
                frs[at] = low
        # "fray": [[frame, x0, x1]] = the light pixels at the bottom end in points (a splash drawn on a floor, used in the air)
        for at, x0, x1 in fix.get(anim, {}).get("fray", []):
            p = np.array(frs[at - 1])
            for x in range(x0, x1 + 1):
                up = FOOT - (1, 4, 6, 3, 1, 5, 8, 5, 2, 0, 3)[x // 2 % 11]
                col = p[up + 1:, x]
                col[(col[:, 2] > 150) | (col[:, 2] > col[:, 0])] = 0
            frs[at - 1] = Image.fromarray(p, "RGBA")
        for i, fr in enumerate(frs):
            dx = fix.get(anim, {}).get("shift", [0] * len(frs))[i]
            dy = fix.get(anim, {}).get("drop", [0] * len(frs))[i]  # down: a puddle drawn under the soles goes below the floor line
            strip.paste(level(fr, anim) if fix.get("_floor") else fr, (i * FW + dx, dy))
        strip.save(os.path.join(out, f))
        print(f"{f}: {len(frs)} frames, boxes", [fr.getbbox() for fr in frs])
    made(fix, name, out, done, src)


if __name__ == "__main__":
    main(*sys.argv[1:3])
