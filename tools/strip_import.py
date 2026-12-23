"""STRIP IMPORT: turns strips as they arrive (any size, e.g. 1449 x 182, soft edges, thousands of colours) into the
game's format: assets/fighters/<name>/<name>_<animation>.png, 128 x 128 a frame, feet on row 120, the fighter's own
palette, hard edges. Source: assets/duels/source/user/<name>/<name>_<animation>.png (kept as it came).
Corrections per strip (import.json beside them): { "apex": { "zoom": 1.3, "shift": [0, 2] } }.
Run: python3 tools/strip_import.py kage            then python3 tools/duel_fighters_v2.py
A folder after the name: written there instead, to look at a set that is not complete yet."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from duel_fighters_v2 import ANIMS, BRIEF, BRIEF_MORE, FOLDERS, FOOT, FW, ROOT
FRAMES = {"run": 8, "turn": 2, "apex": 2, "crouch_down": 2, "crouch_block": 2, "hurt_low": 3, "getup": 4, "heavy": 8,
          "grab_start": 4, "grab_miss": 4, "grab_connect": 3, "grab_throw": 8, "grabbed": 3, "thrown": 5, "run_stop": 2,
          "hurt_air": 4, "knockback": 4, "launcher": 7, "low": 5, "sweep": 7, "air_light": 5, "air_heavy": 6, "dash_attack": 6,
          "ability_1": 8, "ability_2": 8, "ult_start": 6, "ult_loop": 8, "ult_end": 6, "intro": 8, "taunt": 6, "timeover": 4,
          "walk": 8, "dash": 5, "fall": 2, "land": 3, "block": 1, "victory": 6, "idle": 6, "light_1": 5, "light_2": 6, "light_3": 7}


def palette(name):
    """the colours of the art the fighter already has"""
    d = os.path.join(ROOT, "assets", "duels", "source", "v2", next(f for f in FOLDERS if f.endswith("_" + name)))
    seen = set()
    for f in sorted(os.listdir(d)):
        if f.endswith(".png") and os.path.splitext(f)[0] in BRIEF.values():
            a = np.array(Image.open(os.path.join(d, f)).convert("RGBA"))
            seen |= {tuple(c[:3]) for c in np.unique(a[a[..., 3] > 0], axis=0).tolist()}
    return np.array(sorted(seen), float)


def cut(path, n, pal, zoom=1, feet=None, ice=None, floor=None, size=None, move=(), squeeze=(), cells=None, pockets=()):
    im = Image.open(path).convert("RGBA")
    a = np.array(im).astype(float)
    if (a[..., 3] == 255).all():
        # no transparency: a white page or a painted-in checkerboard. Clear the light greys reached from the edge,
        # and closed-in pockets of them big enough to hold two squares (a blade is outlined and thinner than that)
        rgb = a[..., :3]
        light = (rgb.min(2) > 195) & (rgb.max(2) - rgb.min(2) < 14)
        lab, m = ndimage.label(light)
        edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        # "pockets": [[x, y]] = points of the strip where the page shows, closed in (between an arm and a blade)
        edge |= {lab[y, x] for x, y in pockets} - {0}
        a[np.isin(lab, sorted(edge)), 3] = 0
        for _ in range(3):  # the pale fringe the background left around the dark outline
            rim = (a[..., 3] > 0) & ndimage.binary_dilation(a[..., 3] == 0)
            a[rim & (rgb.min(2) > 100) & (rgb.max(2) - rgb.min(2) < 24), 3] = 0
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
        for y in range(FW):
            y0 = level + (y - FOOT - 1) * k
            for x in range(FW):
                x0 = left + x * k
                ys = slice(max(0, int(round(y0))), max(0, int(round(y0 + k))))
                xs = slice(max(0, int(round(x0))), max(0, int(round(x0 + k))))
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


def main(name, out=None):
    src = os.path.join(ROOT, "assets", "duels", "source", "user", name)
    out = out or os.path.join(ROOT, "assets", "fighters", name)
    os.makedirs(out, exist_ok=True)
    fix = {}
    if os.path.exists(os.path.join(src, "import.json")):
        fix = json.load(open(os.path.join(src, "import.json")))
    # "_palette": the colours to use instead of the older art's (NYX's older frames had lost their purple and teal)
    pal = np.array(fix["_palette"], float) if "_palette" in fix else palette(name)
    done = {}
    for f in sorted(os.listdir(src)):
        anim = os.path.splitext(f)[0][len(name) + 1:]
        if not f.endswith(".png") or anim not in FRAMES:
            continue
        # "add": colours the older art does not have (white ice in a slash); "_add" beside the strips: for all of them
        own = np.array(sorted({tuple(c) for c in pal.tolist()} | {tuple(map(float, c)) for c in fix.get("_add", []) + fix.get(anim, {}).get("add", [])}))
        done[anim] = cut(os.path.join(src, f), FRAMES[anim], own, fix.get(anim, {}).get("zoom", 1), fix.get(anim, {}).get("feet"),
                         np.array(fix[anim]["ice"], float) if "ice" in fix.get(anim, {}) else None, fix.get(anim, {}).get("floor"),
                         fix.get(anim, {}).get("size"), fix.get(anim, {}).get("move", ()),
                         fix.get(anim, {}).get("squeeze", ()), fix.get(anim, {}).get("cells"), fix.get(anim, {}).get("pockets", ()))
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
