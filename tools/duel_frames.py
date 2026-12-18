"""Anime Duels: turn raw fighter images (one pose per image, e.g. from an image AI or a big canvas) into the
game's 128 x 128 strips, ready for tools/duel_fighters_v2.py.

Put the raw images in   assets/duels/source/v2/<NN_name>/raw/<anim>_<k>.png   (also .webp / .jpg)
  e.g. raw/idleA_1.png raw/idleA_2.png raw/J1_1.png ...   (a single image may be named just <anim>.png)
Any size and scale: the art may be drawn big (each art pixel a block of screen pixels, like 1024 x 1024 at
8x). For each image this tool
  1. finds the block size and shrinks it back to true 1:1 pixels (each block -> its middle colour)
  2. removes the plain background (the colour at the corners, flooded in from the edges)
  3. puts the soles on row 120 and the body's middle on column 64 of a 128 x 128 frame
then, per fighter, brings every frame onto one shared palette of at most 24 colours, and writes
<anim>.png strips (frames side by side, in the order of k) into the fighter's folder.
Files whose name starts with "reference" are skipped. <anim>_<k>_auto files (in-between frames made by a tool,
like a breathing idle) count as frame k unless a drawn <anim>_<k> exists, which always wins. Existing strips for the same animation are replaced.

Run:  python tools/duel_frames.py              every fighter folder that has a raw/ folder
      python tools/duel_frames.py 01_kaze      one fighter
      --src DIR                                another source root (the tests use this)
"""
import argparse
import os
import re
import sys
from collections import deque

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import duel_fighters_v2 as V  # noqa: E402

FW, FH, FOOT, CENTER, MAX_COLOURS = V.FW, V.FH, V.FOOT, V.CENTER, V.MAX_COLOURS
EXTS = (".png", ".webp", ".jpg", ".jpeg")
BG_TOL = 36  # how far (sum of R, G, B differences) a pixel may be from the background colour and still be background
POCKET_MIN = 16  # background-coloured holes inside the body (between staff and arm) at least this many pixels are cut too; smaller ones (eye shines, teeth) stay


def _edges(img, axis):
    """Positions along one axis where the picture changes strongly (the borders between art pixels)."""
    w, h = img.size
    px = img.load()
    n = w if axis == 0 else h
    prof = [0.0] * n
    step = max(1, (h if axis == 0 else w) // 256)
    for i in range(1, n):
        tot = 0
        for j in range(0, h if axis == 0 else w, step):
            a = px[i, j] if axis == 0 else px[j, i]
            b = px[i - 1, j] if axis == 0 else px[j, i - 1]
            tot += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])
        prof[i] = tot
    mean = sum(prof) / n
    sd = (sum((p - mean) ** 2 for p in prof) / n) ** 0.5
    return [i for i in range(1, n) if prof[i] > mean + sd * 0.5 and prof[i] >= prof[i - 1] and (i + 1 >= n or prof[i] >= prof[i + 1])]


def block_size(img):
    """The size of one art pixel in screen pixels (1 = already true pixels): the largest size on whose grid
    (almost) every strong edge of the picture falls."""
    w, h = img.size
    if w <= FW * 1.5 and h <= FH * 1.5:
        return 1.0
    edges = _edges(img, 0) + _edges(img, 1)
    if len(edges) < 8:
        return 1.0
    best = 1.0
    s = 2.0
    while s <= 16.0:
        if min(w, h) / s >= 48:
            hits = 0
            for o in [i * 0.5 for i in range(int(s * 2))]:  # (the grid may start anywhere)
                k = 0
                for e in edges:
                    r = (e - o) % s
                    if min(r, s - r) <= 1.01:
                        k += 1
                hits = max(hits, k)
            if hits >= 0.9 * len(edges):
                best = s
        s += 0.25
    return best


def shrink(img, s):
    """Each s x s block -> the middle colour of its centre (resistant to soft edges and compression noise)."""
    if s == 1.0:
        return img.copy()
    w, h = img.size
    nw, nh = int(w / s), int(h / s)
    px = img.load()
    out = Image.new("RGB", (nw, nh))
    op = out.load()
    r = max(1, int(s / 4))
    for y in range(nh):
        for x in range(nw):
            cx, cy = int((x + 0.5) * s), int((y + 0.5) * s)
            cols = [px[min(w - 1, max(0, cx + dx)), min(h - 1, max(0, cy + dy))] for dx in range(-r, r + 1) for dy in range(-r, r + 1)]
            cols.sort(key=lambda c: c[0] + c[1] + c[2])
            op[x, y] = cols[len(cols) // 2]
    return out


def cut_background(img, alpha=None):
    """RGBA with the background flooded away from the edges. Keeps an image's own transparency."""
    w, h = img.size
    px = img.load()
    corners = sorted([px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]], key=lambda c: c[0] + c[1] + c[2])
    bg = corners[1]
    clear = [[False] * w for _ in range(h)]
    if alpha is not None:
        ap = alpha.load()
        for y in range(h):
            for x in range(w):
                clear[y][x] = ap[x, y] < 128
    q = deque((x, y) for x in range(w) for y in (0, h - 1))
    q.extend((x, y) for y in range(h) for x in (0, w - 1))
    seen = set()
    while q:
        x, y = q.popleft()
        if (x, y) in seen:
            continue
        seen.add((x, y))
        c = px[x, y]
        if not clear[y][x] and abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) > BG_TOL:
            continue
        clear[y][x] = True
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen:
                q.append((nx, ny))
    # pockets: background the edge fill could not reach because the figure closes round it
    def near_bg(x, y):
        c = px[x, y]
        return abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) <= BG_TOL

    done = set()
    for y0 in range(h):
        for x0 in range(w):
            if clear[y0][x0] or (x0, y0) in done or not near_bg(x0, y0):
                continue
            region, q = [], deque([(x0, y0)])
            done.add((x0, y0))
            while q:
                x, y = q.popleft()
                region.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in done and not clear[ny][nx] and near_bg(nx, ny):
                        done.add((nx, ny))
                        q.append((nx, ny))
            if len(region) >= POCKET_MIN:
                for x, y in region:
                    clear[y][x] = True
    out = Image.new("RGBA", (w, h))
    o = out.load()
    for y in range(h):
        for x in range(w):
            c = px[x, y]
            o[x, y] = (0, 0, 0, 0) if clear[y][x] else (c[0], c[1], c[2], 255)
    return out


def frame_of(path):
    """One raw image -> one 128 x 128 RGBA frame (soles on FOOT, body middle on CENTER). Raises ValueError."""
    src = Image.open(path)
    alpha = src.convert("RGBA").getchannel("A") if src.mode in ("RGBA", "LA", "P") else None
    rgb = src.convert("RGB")
    s = block_size(rgb)
    small = shrink(rgb, s)
    a_small = alpha.resize(small.size, Image.NEAREST) if alpha is not None else None
    cut = cut_background(small, a_small)
    box = cut.getbbox()
    if not box:
        raise ValueError("nothing left after removing the background")
    x0, y0, x1, y1 = box
    if y1 - y0 > FOOT - 2 or x1 - x0 > FW:
        raise ValueError(f"the character is {x1 - x0} x {y1 - y0} art pixels after shrinking (block size {s:g}); "
                         f"it must fit in {FW} x {FOOT - 2}: draw it at the same scale as the reference")
    xs = sorted(x for y in range(y0, y1) for x in range(x0, x1) if cut.getpixel((x, y))[3] == 255)
    mid = xs[len(xs) // 2]  # the middle of the body's mass (a long weapon barely moves it)
    dx = max(-x0, min(FW - x1, CENTER - mid))
    frame = Image.new("RGBA", (FW, FH))
    frame.paste(cut.crop(box), (x0 + dx, FOOT + 1 - (y1 - y0)))
    return frame, s


def shared_palette(frames):
    """All frames onto one palette of at most MAX_COLOURS colours (no dithering, alpha kept)."""
    sheet = Image.new("RGB", (FW * len(frames), FH), (0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f.convert("RGB"), (i * FW, 0), f)
    mask = Image.new("L", sheet.size, 0)
    for i, f in enumerate(frames):
        mask.paste(f.getchannel("A"), (i * FW, 0))
    # sample only opaque pixels for the palette
    opaque = [p for p, a in zip(sheet.getdata(), mask.getdata()) if a == 255]
    sample = Image.new("RGB", (len(opaque), 1))
    sample.putdata(opaque)
    pal = sample.quantize(colors=MAX_COLOURS, method=Image.Quantize.MEDIANCUT)
    out = []
    for f in frames:
        q = f.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
        r = Image.new("RGBA", (FW, FH))
        r.paste(q, (0, 0), f.getchannel("A"))
        out.append(r)
    return out


NAME = re.compile(r"^(.+?)(?:_(\d+))?(_auto)?$")  # <anim>_<k>, or <anim>_<k>_auto (made by a tool)


def convert(folder_path, log=print):
    raw = os.path.join(folder_path, "raw")
    if not os.path.isdir(raw):
        return 0
    groups, problems = {}, []
    for fname in sorted(os.listdir(raw)):
        base, ext = os.path.splitext(fname)
        if ext.lower() not in EXTS or base.lower().startswith("reference"):
            continue
        m = NAME.match(base)
        anim, k = m.group(1), int(m.group(2) or 1)
        if anim not in V.ANIMS:
            problems.append(f"raw/{fname}: '{anim}' is not an animation name (see KAZE_FRAMES.txt / ART_SPEC.md 1.3)")
            continue
        items = groups.setdefault(anim, [])
        auto = m.group(3) is not None
        same = [it for it in items if it[0] == k]
        if same:  # a drawn frame beats an _auto one with the same number
            if auto:
                continue
            items.remove(same[0])
        items.append((k, os.path.join(raw, fname)))
    order, frames = [], []
    for anim, items in sorted(groups.items()):
        for k, p in sorted(items):
            try:
                fr, s = frame_of(p)
            except ValueError as e:
                problems.append(f"raw/{os.path.basename(p)}: {e}")
                continue
            order.append(anim)
            frames.append(fr)
    for p in problems:
        log("ERROR  " + os.path.basename(folder_path) + "/" + p)
    if problems:
        log(f"{len(problems)} problem(s): fix them and run again. Nothing was written.")
        return -1
    if not frames:
        return 0
    frames = shared_palette(frames)
    written = 0
    for anim in sorted(groups):
        mine = [f for a, f in zip(order, frames) if a == anim]
        strip = Image.new("RGBA", (FW * len(mine), FH))
        for i, f in enumerate(mine):
            strip.paste(f, (i * FW, 0))
        strip.save(os.path.join(folder_path, anim + ".png"))
        written += 1
        log(f"{os.path.basename(folder_path)}/{anim}.png  {len(mine)} frame(s)")
    return written


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("folders", nargs="*")
    ap.add_argument("--src", default=os.path.join(V.ROOT, "assets", "duels", "source", "v2"))
    a = ap.parse_args(argv)
    names = a.folders or [f for f in V.FOLDERS if os.path.isdir(os.path.join(a.src, f, "raw"))]
    bad = False
    for f in names:
        if convert(os.path.join(a.src, f)) < 0:
            bad = True
    if not names:
        print("no raw/ folders yet (put images in assets/duels/source/v2/<NN_name>/raw/)")
    print("then run: python tools/duel_fighters_v2.py")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
