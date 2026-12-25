"""SCREENSHOTS of the duel game without Studio.

Runs the duel test bundle with tests/shots_driver.luau in front and tests/shots_scenes.luau after it; every
SHOT(tag) there prints the real on-screen rectangles of everything visible (GUI, arena layers, fighter
billboards). This draws them with the game's own art into shots/<tag>.png.

Run:  python tests/shots.py [tag-filter]      (needs the luau CLI: LUAU env var or `luau` on PATH)
"""
import html, json
import os
import re
import subprocess
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "shots")
FONT = os.path.join(ROOT, "tools", "fonts", "PressStart2P-Regular.ttf")


STAGES = ("LanternShrine", "NeonRooftops", "OldWood", "GreatForge", "SunwingKeep", "BloodmoonThrone", "SunkenTemple", "ShatteredRealm")  # = shots_scenes.luau

def asset_map():
    """image id -> local png, from DuelConfig and the map modules"""
    cfg = open(os.path.join(ROOT, "duels", "shared", "DuelConfig.lua"), encoding="utf-8").read()
    m = {}
    sheets = re.search(r"Sheets = \{ ([\d, ]+) \}", cfg)
    if sheets:
        for i, sid in enumerate(sheets.group(1).split(","), start=1):
            m[sid.strip()] = os.path.join(ROOT, "assets", "duels", f"fighters_{i}.png")
    show = re.search(r"Showcase = (\d+)", cfg)
    if show:
        m[show.group(1)] = os.path.join(ROOT, "assets", "duels", "showcase.png")
    por = re.search(r"Portraits = \{ Id = (\d+)", cfg)
    if por:
        m[por.group(1)] = os.path.join(ROOT, "assets", "duels", "portraits.png")
    for n, ids in re.findall(r"\[(\d+)\] = \{ Sheets = \{ ([\d, ]+) \}(?:, New = \{ [\d, ]+ \})? \}", cfg):
        for k, sid in enumerate(ids.split(","), start=1):
            m[sid.strip() if sid.strip() != "0" else str(980000 + int(n) + 100 * (k - 1))] = os.path.join(ROOT, "assets", "duels", "v2", f"fighter_{int(n):02d}_{k}.png")
    for n, ids in re.findall(r"\[(\d+)\] = \{ Sheets = \{ [\d, ]+ \}, New = \{ ([\d, ]+) \} \}", cfg):
        for k, sid in enumerate(ids.split(","), start=1):  # (not uploaded yet: the scenes put 980000 + n there, + 100 for the second)
            m[sid.strip() if sid.strip() != "0" else str(980000 + int(n) + 100 * (k - 1))] = os.path.join(ROOT, "assets", "duels", "v2", f"fighter_{int(n):02d}_new_{k}.png")
    for n, sid in re.findall(r"\[(\d+)\] = \{ Id = (\d+)[^\n]*-- pictures_", cfg):  # (not uploaded yet: the scenes put 985000 + n there)
        m[sid if sid != "0" else str(985000 + int(n))] = os.path.join(ROOT, "assets", "duels", "v2", f"pictures_{int(n):02d}.png")
    # skins (tools/skin_sheets.py -> assets/duels/v2/skins/<Id>_<k>.png) and their HUD faces
    cos = open(os.path.join(ROOT, "duels", "shared", "Cosmetics.lua"), encoding="utf-8").read()
    for sid, ids in re.findall(r'Id = "(Skin\w+)", Kind = "Skin".*?Sheets = \{ ([\d, ]+) \}', cos):
        for k, iid in enumerate(ids.split(","), start=1):
            m[iid.strip()] = os.path.join(ROOT, "assets", "duels", "v2", "skins", f"{sid}_{k}.png")
    for sid, iid in re.findall(r'Id = "(Skin\w+)", Kind = "Skin".*?UltSheet = (\d+)', cos):
        m[iid] = os.path.join(ROOT, "assets", "duels", "v2", "skins", f"{sid}_2.png")
    for sid, n in re.findall(r'Id = "(SkinS\w+)", Kind = "Skin", Fighter = (\d+)', cos):  # season skins not uploaded yet
        m[str(990000 + int(n))] = os.path.join(ROOT, "assets", "duels", "v2", "skins", f"{sid}_1.png")
    psk = re.search(r"SkinId = (\d+)", cfg)
    if psk and psk.group(1) != "0":
        m[psk.group(1)] = os.path.join(ROOT, "assets", "duels", "portraits_skins.png")
    for key, png in (("Logo", "logo_pixelclash.png"),):  # (the shine is a sweep: not drawn here)
        lid = re.search(r"\t" + key + r" = (\d+)", cfg)
        if lid and lid.group(1) != "0":
            m[lid.group(1)] = os.path.join(ROOT, "assets", "duels", "ui", png)
    for name in os.listdir(os.path.join(ROOT, "duels", "shared", "Maps")):
        mid = name[:-4]
        if mid == "init":
            continue
        at = re.search(r"Atlas = (\d+)", open(os.path.join(ROOT, "duels", "shared", "Maps", name), encoding="utf-8").read())
        th = re.search(r"Thumb = (\d+)", open(os.path.join(ROOT, "duels", "shared", "Maps", name), encoding="utf-8").read())
        if th and th.group(1) != "0":
            m[th.group(1)] = os.path.join(ROOT, "assets", "duels", "maps", mid + "_thumb.png")
        src = open(os.path.join(ROOT, "duels", "shared", "Maps", name), encoding="utf-8").read()
        if "Painted = true" in src:  # a painted stage: its own id (once uploaded) is the painting; the shrine's old art is arena.png
            if at and at.group(1) != "0":
                m[at.group(1)] = os.path.join(ROOT, "assets", "duels", "maps", mid + ".png")
            old = re.search(r"Before = \{\s*Art = \{\s*Atlas = (\d+)", src)
            if old and mid == "LanternShrine":
                m[old.group(1)] = os.path.join(ROOT, "assets", "duels", "arena.png")
        elif at and at.group(1) != "0":
            png = "arena.png" if mid == "LanternShrine" else os.path.join("maps", mid + ".png")
            m[at.group(1)] = os.path.join(ROOT, "assets", "duels", png)
    for i, mid in enumerate(STAGES, start=1):
        m[str(990000000 + i)] = os.path.join(ROOT, "assets", "duels", "maps", mid + ".png")  # stand-in ids (shots_scenes)
    return {k: v for k, v in m.items() if os.path.exists(v)}


_imgs = {}


def load(path):
    if path not in _imgs:
        _imgs[path] = Image.open(path).convert("RGBA")
    return _imgs[path]


_fonts = {}
EM = float(re.search(r"UiType = .*?Em = ([\d.]+)", open(os.path.join(ROOT, "duels", "shared", "DuelConfig.lua"), encoding="utf-8").read()).group(1))  # the pixel font's letters per TextSize


CLEAN = os.path.join(ROOT, "tools", "fonts", "Montserrat-800.ttf")  # the interface's typeface (ships with Roblox)
SOFT = os.path.join(ROOT, "tools", "fonts", "Montserrat-600.ttf")  # ... and its lighter weight


def font(size, face=None):
    """face: None = the pixel font, "ui" = the clean face, "prose" = its lighter weight. Roblox's text size is the
    height of a line, so the clean face's em is that / 1.219"""
    size = max(4, int(size))
    if (face, size) not in _fonts:
        try:
            _fonts[face, size] = ImageFont.truetype({"ui": CLEAN, "prose": SOFT}.get(face, FONT), size / 1.219 if face else max(4, round(size * EM)))
        except OSError:
            _fonts[face, size] = ImageFont.load_default()
    return _fonts[face, size]


_masks = {}


def mask(w, h, r):
    """a box with soft corners, drawn four times as big and brought down"""
    if (w, h, r) not in _masks:
        if len(_masks) > 3000:
            _masks.clear()
        k = 4
        m = Image.new("L", (w * k, h * k), 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, w * k - 1, h * k - 1], radius=r * k, fill=255)
        _masks[w, h, r] = m.resize((w, h), Image.LANCZOS)
    return _masks[w, h, r]


def fit(text, w, h, face=None):
    lines = text.split("\n")
    lo, hi = 4, max(5, int(h / max(1, len(lines))))
    best = lo
    while lo <= hi:
        mid = (lo + hi) // 2
        f = font(mid, face)
        tw = max(f.getlength(l) for l in lines)
        if tw <= w and mid * len(lines) * 1.15 <= h + 1:
            best, lo = mid, mid + 1
        else:
            hi = mid - 1
    return best


def wrap_lines(text, f, w):
    out = []
    for para in text.split("\n"):
        line = ""
        for word in para.split(" "):
            cand = (line + " " + word).strip()
            if f.getlength(cand) <= w or not line:
                line = cand
            else:
                out.append(line)
                line = word
        out.append(line)
    return out


def fit_wrapped(text, w, h, cap, scaled, face=None):
    """TextWrapped: the biggest size (TextScaled, up to cap) whose wrapped lines fit the box"""
    size = int(max(4, min(cap, h)))
    while True:
        f = font(size, face)
        lines = wrap_lines(text, f, w)
        if not scaled or size <= 4 or len(lines) * size * 1.15 <= h:
            return size, lines
        size -= 1


def rgba(c, a):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def seq_at(kps, t):
    """value of a keypoint sequence [[time, v...], ...] at time t"""
    if t <= kps[0][0]:
        return kps[0][1:]
    for a, b in zip(kps, kps[1:]):
        if t <= b[0]:
            k = (t - a[0]) / max(1e-6, b[0] - a[0])
            return [x + (y - x) * k for x, y in zip(a[1:], b[1:])]
    return kps[-1][1:]


def apply_gradient(layer, g):
    """a UIGradient: colour multiplied in and transparency faded along its rotation (Offset shifts it)"""
    import math
    w, h = layer.size
    rot = math.radians(g.get("rot", 0))
    dx, dy = math.cos(rot), math.sin(rot)
    ox, oy = g.get("off", [0, 0])
    # sample the ramp at 256 steps; position along the axis runs 0..1 across the box
    steps = 256
    ramp = np.array([(seq_at(g["c"], i / (steps - 1)) if g.get("c") else [255, 255, 255]) + [255 * (1 - (seq_at(g["t"], i / (steps - 1))[0] if g.get("t") else 0))] for i in range(steps)]) / 255
    ext = abs(dx) * 0.5 + abs(dy) * 0.5
    u = (np.arange(w) + 0.5) / w - 0.5 - ox
    v = (np.arange(h) + 0.5) / h - 0.5 - oy
    at = (u[None, :] * dx + v[:, None] * dy) / (2 * ext) + 0.5
    px = np.asarray(layer).astype(float) * ramp[np.clip((at * (steps - 1) + 0.5).astype(int), 0, steps - 1)]
    return Image.fromarray(px.astype(np.uint8), "RGBA")


def draw_el(e, assets):
    w, h = max(1, int(round(e["w"]))), max(1, int(round(e["h"])))
    if w > 6000 or h > 6000:
        return None
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if "bg" in e:
        a = int(255 * (1 - e["bgT"]))
        d.rectangle([0, 0, w - 1, h - 1], fill=rgba(e["bg"], a))
        if "grad" in e:
            layer = apply_gradient(layer, e["grad"])
            d = ImageDraw.Draw(layer)
    if "img" in e and e["img"] in assets:
        src = load(assets[e["img"]])
        ox, oy = e["ro"]
        sx, sy = e["rs"]
        if sx == 0 or sy == 0:
            crop = src
        else:
            x0, x1 = sorted((ox, ox + sx))
            crop = src.crop((int(round(x0)), int(round(oy)), int(round(x1)), int(round(oy + sy))))
            if sx < 0:
                crop = crop.transpose(Image.FLIP_LEFT_RIGHT)
        crop = crop.resize((w, h), Image.NEAREST)
        tint = [int(v) for v in e.get("imgC", [255, 255, 255])]
        if tint != [255, 255, 255] or e.get("imgT", 0) > 0:
            r, g, b, a = crop.split()
            r = r.point(lambda v: v * tint[0] // 255)
            g = g.point(lambda v: v * tint[1] // 255)
            b = b.point(lambda v: v * tint[2] // 255)
            a = a.point(lambda v: int(v * (1 - e.get("imgT", 0))))
            crop = Image.merge("RGBA", (r, g, b, a))
        layer.alpha_composite(crop)
        if "grad" in e and "bg" not in e:
            layer = apply_gradient(layer, e["grad"])
            d = ImageDraw.Draw(layer)
    elif "img" in e:  # an image we have no local copy of: a hatched box so it shows
        d.rectangle([0, 0, w - 1, h - 1], outline=(255, 0, 255, 120))
    r = min(e.get("r", 0), w / 2, h / 2)
    if r > 0.5:
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask(w, h, round(r, 1))))
        d = ImageDraw.Draw(layer)
    if "text" in e:
        face = e.get("face")
        text = html.unescape(re.sub(r"<[^>]+>", "", e["text"])) if "<" in e["text"] or "&" in e["text"] else e["text"]
        lead = re.match(r'<font color="#(\w{6})">([^<]*)</font>', e["text"])  # (RichText: a first word in its own colour)
        if e.get("wrap"):
            size, lines = fit_wrapped(text, w, h, e.get("maxTs", 100) if e.get("scaled") else int(e.get("ts", 14)), e.get("scaled"), face)
        else:
            size = min(fit(text, w, h, face), int(e.get("maxTs", 1000))) if e.get("scaled") else int(e.get("ts", 14))
            lines = text.split("\n")
        if "vis" in e:  # MaxVisibleGraphemes: laid out for the whole text, only the first characters drawn
            left, shown = int(e["vis"]), []
            for line in lines:
                shown.append(line[:max(0, left)])
                left -= len(line) + 1
            lines = shown
        f = font(size, face)
        lh = size
        drop = 0 if face else (size - size * EM) / 2  # (its letters stand in the middle of the line)
        total = lh * len(lines)
        ya = e.get("ya", "Center")
        y = 0 if ya == "Top" else (h - total if ya == "Bottom" else (h - total) / 2)
        a = int(255 * (1 - e.get("tT", 0)))
        pad = 0
        if y < 0 or any(f.getlength(l) > w for l in lines):  # text taller or wider than its label runs over its edges
            pad = int(max(-y, 0) + max([f.getlength(l) - w for l in lines] + [0])) + 4
            big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
            big.paste(layer, (pad, pad))
            layer, d = big, ImageDraw.Draw(big)
        for line in lines:
            tw = f.getlength(line)
            xa = e.get("xa", "Center")
            x = 0 if xa == "Left" else (w - tw if xa == "Right" else (w - tw) / 2)
            kw = {}
            if "tsC" in e:
                kw = {"stroke_width": int(max(1, round(min(e.get("tsW", 1), size / 6)))), "stroke_fill": rgba(e["tsC"], a)}
                if e.get("tsT", 0) > 0.05:  # a see-through outline is drawn on its own layer first
                    under = Image.new("RGBA", layer.size, (0, 0, 0, 0))
                    ImageDraw.Draw(under).text((x + pad, y + pad + drop), line, font=f, fill=rgba(e["tsC"], a * (1 - e["tsT"])), stroke_width=kw["stroke_width"], stroke_fill=rgba(e["tsC"], a * (1 - e["tsT"])))
                    layer.alpha_composite(under)
                    kw = {}
            d.text((x + pad, y + pad + drop), line, font=f, fill=rgba(e["tc"], a), **kw)
            if lead and line is lines[0] and line.startswith(lead[2]):
                d.text((x + pad, y + pad + drop), lead[2], font=f, fill=(*bytes.fromhex(lead[1]), a))
            y += lh
        if pad:
            layer.info["pad"] = pad
    return layer


def rim(e):
    """a UIStroke round a box: a ring outside its edge"""
    w, h, sw = max(1, int(round(e["w"]))), max(1, int(round(e["h"]))), max(1, int(round(e["strokeW"])))
    if w > 6000 or h > 6000:
        return None, 0
    r = min(e.get("r", 0), w / 2, h / 2)
    W, H = w + 2 * sw, h + 2 * sw
    ring = mask(W, H, round(r + sw, 1) if r > 0.5 else 0).copy()
    hole = Image.new("L", (W, H), 0)
    hole.paste(mask(w, h, round(r, 1)), (sw, sw))
    ring = ImageChops.subtract(ring, hole)
    out = Image.new("RGBA", (W, H), rgba(e["stroke"], 255))
    out.putalpha(ring.point(lambda v: int(v * (1 - e.get("strokeT", 0)))))
    return out, sw


def render(shot, assets):
    W, H = int(shot["w"]), int(shot["h"])
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    for e in shot["els"]:
        layer = draw_el(e, assets)
        if layer is None:
            continue
        x, y = e["x"], e["y"]
        if "stroke" in e and e.get("strokeT", 0) < 1:
            ring, sw = rim(e)
            if ring is not None:
                pad = layer.info.get("pad", 0)
                p = max(sw, pad)
                both = Image.new("RGBA", (ring.width + 2 * (p - sw), ring.height + 2 * (p - sw)), (0, 0, 0, 0))
                both.alpha_composite(ring, (p - sw, p - sw))
                both.alpha_composite(layer, (p - pad, p - pad))
                layer, x, y = both, x - p, y - p
        elif layer.info.get("pad"):
            x, y = x - layer.info["pad"], y - layer.info["pad"]
        if abs(e.get("rot", 0)) > 0.01:
            cx, cy = x + e["w"] / 2, y + e["h"] / 2
            layer = layer.rotate(-e["rot"], resample=Image.BICUBIC, expand=True)
            x, y = cx - layer.width / 2, cy - layer.height / 2
        x, y = int(round(x)), int(round(y))
        clip = e.get("clip")
        if clip:
            cx0, cy0, cw, ch = clip
            box = (max(x, int(cx0)), max(y, int(cy0)), min(x + layer.width, int(cx0 + cw)), min(y + layer.height, int(cy0 + ch)))
            if box[2] <= box[0] or box[3] <= box[1]:
                continue
            layer = layer.crop((box[0] - x, box[1] - y, box[2] - x, box[3] - y))
            x, y = box[0], box[1]
        # paste with bounds
        bx0, by0 = max(0, x), max(0, y)
        bx1, by1 = min(W, x + layer.width), min(H, y + layer.height)
        if bx1 <= bx0 or by1 <= by0:
            continue
        part = layer.crop((bx0 - x, by0 - y, bx1 - x, by1 - y))
        canvas.alpha_composite(part, (bx0, by0))
    return canvas.convert("RGB")


_tagged = None


def draw(line):
    """one SHOT line -> its png (runs in a worker process)"""
    global _tagged
    _tagged = _tagged or asset_map()
    shot = json.loads(line[5:])
    render(shot, _tagged).save(os.path.join(OUT, shot["tag"] + ".png"))


def main():
    """The scenes start from the suite's boot (tests/run_duels.py cut), not the whole suite, and run in a few
    processes side by side. A filter runs only the scenes that make a matching shot."""
    sys.path.insert(0, HERE)
    import run_duels
    from concurrent.futures import ProcessPoolExecutor

    luau = os.environ.get("LUAU", "luau")
    subprocess.run([sys.executable, os.path.join(HERE, "build_duels.py")], check=True, stdout=subprocess.DEVNULL)

    def read(name):
        return open(os.path.join(HERE, name), encoding="utf-8").read()

    src = read("duels.luau")
    whole = read("duels_all.luau")
    boot = run_duels.boot(src)
    head, *scenes = re.split(r"(?m)^(?=scene\()", read("shots_scenes.luau"))
    want = sys.argv[1] if len(sys.argv) > 1 else ""
    if want:
        # a tag built at run time counts when what it starts with could still become the filter
        def makes(scene):
            for lit, rest in re.findall(r'shot\((?:string\.format\()?"([^"]*)"(\)?)', scene):
                head = lit.split("%")[0]
                if (rest and head == lit and want in lit) or (not (rest and head == lit) and (head.startswith(want) or want.startswith(head))):
                    return True
            return bool(re.search(r'shot\((?!"|string)', scene))  # a name held in a variable

        scenes = [s for s in scenes if makes(s)]
    jobs = min(4, max(1, (os.cpu_count() or 2)), max(1, len(scenes)))
    groups = [[] for _ in range(jobs)]
    for s in sorted(scenes, key=len, reverse=True):  # biggest first, each to the lightest group
        min(groups, key=lambda g: sum(map(len, g))).append(s)
    tmp, runs = os.path.join(HERE, "parts"), []
    os.makedirs(tmp, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    for i, g in enumerate(groups):
        path = os.path.join(tmp, f"shots_{os.getpid()}_{i + 1}.luau")
        code = read("shots_driver.luau") + "\n" + whole[: len(whole) - len(src)] + boot + "\ndo\n" + head + "".join(g) + "\nend\n"
        open(path, "w", encoding="utf-8", newline="\n").write(code)
        log = open(path[:-5] + ".log", "w")
        runs.append((log, subprocess.Popen([luau, "--codegen", "-O2", path], stdout=log, stderr=subprocess.STDOUT)))
    lines = []
    for log, proc in runs:
        code = proc.wait(timeout=600)
        log.close()
        text = open(log.name, encoding="utf-8", errors="replace").read()
        for line in text.splitlines():
            if line.startswith("SHOT|"):
                if want in json.loads(line[5:])["tag"]:
                    lines.append(line)
            elif line.startswith(("SCENE-FAIL", "ERR", "DEBUG")):
                print(line[:400])
        if code:
            print("a group stopped early:", "\n".join(re.findall(r"^\[string.*$|^\./.*$", text, re.M)[:6]))
    with ProcessPoolExecutor(jobs) as pool:
        list(pool.map(draw, lines))
    print(f"{len(lines)} screenshot(s) in shots/")


if __name__ == "__main__":
    main()
