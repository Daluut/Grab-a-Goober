"""Stage thumbnails for the stage select -> assets/duels/maps/<MapId>_thumb.png
Each one is cut from the stage's own atlas (the same picture the arena shows): sky, middle layer and floor put
together at native size, the band around the horizon cropped out (the part MapSelect shows when there is no
thumbnail), then scaled up by a whole number with nearest-neighbour so every art pixel stays a sharp square.
A thin lacquer-and-brass frame matches the shrine UI.
Run: python tools/map_thumbs.py
Upload each <MapId>_thumb.png as an Image (Decal) and paste the id into the map's Preview.Thumb in
duels/shared/Maps/<MapId>.lua (0 = MapSelect draws the stage from its atlas instead)."""
import os
import re
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
MAPS = os.path.join(ROOT, "duels", "shared", "Maps")
OUT = os.path.join(ROOT, "assets", "duels", "maps")
ATLAS = {"LanternShrine": os.path.join(ROOT, "assets", "duels", "arena.png")}
SCALE = 2
LACQUER, LACQUER_DARK, BRASS = (176, 40, 46), (70, 14, 24), (222, 182, 92)


def rect(src, name):
    m = re.search(name + r"\s*=\s*\{\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\s*\}", src)
    return tuple(int(v) for v in m.groups())


def thumb(mid):
    src = open(os.path.join(MAPS, mid + ".lua")).read()
    atlas = Image.open(ATLAS.get(mid, os.path.join(OUT, mid + ".png"))).convert("RGBA")
    sky, mmid, floor = rect(src, "Sky"), rect(src, "Mid"), rect(src, "Floor")
    horizon = int(re.search(r"SkyTop\s*=\s*(\d+)", src).group(1))
    W = sky[2]
    scene = Image.new("RGBA", (W, horizon + floor[3]), (0, 0, 0, 255))
    for r, y in ((sky, 0), (mmid, horizon - mmid[3]), (floor, horizon)):
        part = atlas.crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
        scene.alpha_composite(part, (0, y))
    # the horizon band, 16:9, a little wider than the select box crop so Crop scaling never shows an edge
    h = 162
    w = h * 16 // 9
    x0 = (W - w) // 2
    y0 = max(0, horizon + 34 - h)
    cut = scene.crop((x0, y0, x0 + w, y0 + h)).convert("RGB")
    big = cut.resize((w * SCALE, h * SCALE), Image.NEAREST)
    d = ImageDraw.Draw(big)
    bw, bh = big.size
    d.rectangle((0, 0, bw - 1, bh - 1), outline=LACQUER_DARK, width=SCALE * 3)
    d.rectangle((SCALE * 2, SCALE * 2, bw - 1 - SCALE * 2, bh - 1 - SCALE * 2), outline=LACQUER, width=SCALE)
    d.rectangle((SCALE * 3, SCALE * 3, bw - 1 - SCALE * 3, bh - 1 - SCALE * 3), outline=BRASS, width=SCALE)
    for cx, cy in ((SCALE * 3, SCALE * 3), (bw - SCALE * 6, SCALE * 3), (SCALE * 3, bh - SCALE * 6), (bw - SCALE * 6, bh - SCALE * 6)):
        d.rectangle((cx, cy, cx + SCALE * 3, cy + SCALE * 3), fill=BRASS)
    path = os.path.join(OUT, mid + "_thumb.png")
    big.save(path)
    print("wrote", os.path.relpath(path, ROOT), big.size)
    return big


def main():
    ids = sorted(f[:-4] for f in os.listdir(MAPS) if f.endswith(".lua") and f != "init.lua"
                 and "Painted = true" not in open(os.path.join(MAPS, f)).read())  # painted stages: tools/painted_maps.py
    shots = [thumb(i) for i in ids]
    # a contact sheet to look at them together
    cw, ch = shots[0].size
    sheet = Image.new("RGB", (cw * 3 + 40, ch * ((len(shots) + 2) // 3) + 10 * ((len(shots) + 2) // 3 + 1)), (20, 12, 16))
    for i, s in enumerate(shots):
        sheet.paste(s, (10 + (i % 3) * (cw + 10), 10 + (i // 3) * (ch + 10)))
    sheet.save(os.path.join(ROOT, "docs", "morning", "stage_thumbs.png"))


if __name__ == "__main__":
    main()
