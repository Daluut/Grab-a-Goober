"""Painted stages: the user's own stage paintings (assets/duels/source/maps/painted/<Id>.*) turned into arena atlases.

A painted stage is one picture, not three hand-drawn layers. The painting is scaled to W x H art pixels
(one art pixel = one fighter pixel on screen) and cut in two:
  Sky   = the whole painting (W x H), drawn far back; the map's animated Effects sit on top of it, pinned to
          the painting's own lanterns, lava falls, waterfalls, signs... (ArenaView: Art.Painted = true)
  Floor = a 64-row strip of the painting starting FEET - 9 rows down (feet stand on its row 9), drawn on the
          fighters' plane so the walk surface moves with them
Colours are cut to at most PALETTE (ART_SPEC 2) so it sits with the pixel fighters.

Run:  python tools/painted_maps.py        -> assets/duels/maps/<Id>.png (atlas), <Id>_thumb.png, <Id>_preview.png
Upload <Id>.png and <Id>_thumb.png as Images and paste the ids into duels/shared/Maps/<Id>.lua
(Art.Atlas and Preview.Thumb). Until then the map shows its Scenery stand-in.
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "assets", "duels", "source", "maps", "painted")
OUT = os.path.join(ROOT, "assets", "duels", "maps")
W, H = 640, 360  # the painting at fighter scale (16:9, wide enough for a 1080p screen at scale 3)
FLOOR_H, FEET_ROW = 64, 9
PALETTE = 48
# the row (at W x H) where fighters' feet meet the painted walk surface
FEET = {
    "LanternShrine": 283,
    "NeonRooftops": 280,
    "GreatForge": 278,
    "SunwingKeep": 276,
    "OldWood": 283,
    "BloodmoonThrone": 280,
    "SunkenTemple": 278,
    "ShatteredRealm": 278,
}
LACQUER, LACQUER_DARK, BRASS = (176, 40, 46), (70, 14, 24), (222, 182, 92)


def source(mid):
    for ext in (".png", ".webp", ".jpg"):
        p = os.path.join(SRC, mid + ext)
        if os.path.exists(p):
            return Image.open(p).convert("RGB")
    raise SystemExit("no painting for " + mid)


def frame(img, s=2):
    d = ImageDraw.Draw(img)
    bw, bh = img.size
    d.rectangle((0, 0, bw - 1, bh - 1), outline=LACQUER_DARK, width=s * 3)
    d.rectangle((s * 2, s * 2, bw - 1 - s * 2, bh - 1 - s * 2), outline=LACQUER, width=s)
    d.rectangle((s * 3, s * 3, bw - 1 - s * 3, bh - 1 - s * 3), outline=BRASS, width=s)
    for cx, cy in ((s * 3, s * 3), (bw - s * 6, s * 3), (s * 3, bh - s * 6), (bw - s * 6, bh - s * 6)):
        d.rectangle((cx, cy, cx + s * 3, cy + s * 3), fill=BRASS)
    return img


def build(mid):
    paint = source(mid)
    scene = paint.resize((W, H), Image.LANCZOS)
    scene = scene.quantize(colors=PALETTE, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    top = FEET[mid] - FEET_ROW
    floor = Image.new("RGB", (W, FLOOR_H), scene.getpixel((W // 2, H - 1)))
    floor.paste(scene.crop((0, top, W, min(H, top + FLOOR_H))), (0, 0))
    atlas = Image.new("RGB", (W, H + FLOOR_H))
    atlas.paste(scene, (0, 0))
    atlas.paste(floor, (0, H))
    os.makedirs(OUT, exist_ok=True)
    atlas.save(os.path.join(OUT, mid + ".png"))
    # the stage-select thumbnail: the full painting, smooth, in the shrine frame
    frame(paint.resize((576, 324), Image.LANCZOS)).save(os.path.join(OUT, mid + "_thumb.png"))
    # a preview of the arena (2x, crisp) with the feet line marked
    prev = atlas.crop((0, 0, W, H)).resize((W * 2, H * 2), Image.NEAREST)
    d = ImageDraw.Draw(prev)
    d.line((0, FEET[mid] * 2, W * 2, FEET[mid] * 2), fill=(0, 255, 120))
    prev.save(os.path.join(OUT, mid + "_preview.png"))
    print("wrote", mid, atlas.size, "colours:", len(set(atlas.getdata())))


if __name__ == "__main__":
    for m in sys.argv[1:] or FEET:
        build(m)
