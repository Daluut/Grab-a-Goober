"""PIXEL CLASH logo, drawn pixel by pixel (no fonts, no filters): chunky beveled letters with an ink outline,
a cyan PIXEL over a gold-to-ember CLASH on a thick red brush stroke (behind the letters).
Also writes a white silhouette (logo_pixelclash_shine.png) for the shine that sweeps across it in the menu.
Writes assets/duels/ui/logo_pixelclash.png (native pixels x SCALE, nearest-neighbour, transparent).
Upload it and put the ID in DuelConfig.Art.Logo; until then the game draws the text version.
Run: python tools/pixel_logo.py
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "duels", "ui", "logo_pixelclash.png")
SHINE = os.path.join(ROOT, "assets", "duels", "ui", "logo_pixelclash_shine.png")
SCALE = 4

GLYPHS = {  # 7 x 9, '#' = ink
    "P": ["######.", "##...##", "##...##", "##...##", "######.", "##.....", "##.....", "##.....", "##....."],
    "I": ["######", "..##..", "..##..", "..##..", "..##..", "..##..", "..##..", "..##..", "######"],
    "X": ["##...##", "##...##", ".##.##.", "..###..", "..###..", "..###..", ".##.##.", "##...##", "##...##"],
    "E": ["#######", "##.....", "##.....", "##.....", "######.", "##.....", "##.....", "##.....", "#######"],
    "L": ["##.....", "##.....", "##.....", "##.....", "##.....", "##.....", "##.....", "##.....", "#######"],
    "C": [".######", "##.....", "##.....", "##.....", "##.....", "##.....", "##.....", "##.....", ".######"],
    "A": ["..###..", ".##.##.", "##...##", "##...##", "#######", "##...##", "##...##", "##...##", "##...##"],
    "S": [".######", "##.....", "##.....", ".##....", "..###..", "....##.", ".....##", ".....##", "######."],
    "H": ["##...##", "##...##", "##...##", "##...##", "#######", "##...##", "##...##", "##...##", "##...##"],
}
INK = (14, 10, 24, 255)


def word(text, s):
    """Mask of a word: each glyph cell is s x s pixels, 1 cell between letters."""
    w = sum(len(GLYPHS[c][0]) + 1 for c in text) - 1
    m = [[0] * (w * s) for _ in range(9 * s)]
    x0 = 0
    for c in text:
        g = GLYPHS[c]
        for gy, row in enumerate(g):
            for gx, ch in enumerate(row):
                if ch == "#":
                    for yy in range(s):
                        for xx in range(s):
                            m[gy * s + yy][(x0 + gx) * s + xx] = 1
        x0 += len(g[0]) + 1
    return m


def dilate(mask, r):
    H, W = len(mask), len(mask[0])
    out = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if mask[y][x]:
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        if 0 <= y + dy < H and 0 <= x + dx < W:
                            out[y + dy][x + dx] = 1
    return out


def paint(img, mask, ox, oy, ramp, outline=2, shadow=3):
    """Ink outline + a solid ink drop shadow (down-right), then the beveled fill."""
    H, W = len(mask), len(mask[0])
    pad = outline + shadow
    big = [[0] * (W + 2 * pad) for _ in range(H + 2 * pad)]
    for y in range(H):
        for x in range(W):
            big[y + pad][x + pad] = mask[y][x]
    ring = dilate(big, outline)
    px = img.load()
    for y in range(len(big)):
        for x in range(len(big[0])):
            hit = ring[y][x] or any(ring[y - k][x - k] for k in range(1, shadow + 1) if y - k >= 0 and x - k >= 0)
            if hit:
                px[ox - pad + x, oy - pad + y] = INK
    on = lambda x, y: 0 <= y < H and 0 <= x < W and mask[y][x]
    for y in range(H):
        for x in range(W):
            if not mask[y][x]:
                continue
            c = ramp[min(len(ramp) - 1, int(y / H * len(ramp)))]
            if not on(x, y - 1):
                c = tuple(min(255, v + 80) for v in c[:3]) + (255,)
            elif not on(x, y + 1) or not on(x + 1, y):
                c = tuple(int(v * 0.62) for v in c[:3]) + (255,)
            px[ox + x, oy + y] = c


def main():
    pix = word("PIXEL", 2)
    cla = word("CLASH", 4)
    W = len(cla[0]) + 96
    H = len(pix) + len(cla) + 30
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    cx = 36
    top = len(pix) + 14
    cyan = [(110, 240, 255, 255), (60, 200, 245, 255), (40, 150, 220, 255)]
    gold = [(255, 236, 120, 255), (255, 206, 70, 255), (250, 170, 50, 255), (240, 120, 40, 255), (210, 80, 40, 255)]
    # a thick red brush stroke BEHIND the word (drawn first, so the letters sit on it and CLASH is not crossed
    # out): rising left to right, ragged dry-brush ends, a lighter top edge and a dark underside
    import random
    rnd = random.Random(7)
    x0, x1 = cx - 30, cx + len(cla[0]) + 30
    thick = 26
    for x in range(x0, x1):
        yc = top + len(cla) + 10 - (x - x0) * (len(cla) // 2 + 6) // (x1 - x0)
        # the ends thin out and break up like a dry brush
        edge = min(x - x0, x1 - 1 - x)
        t = thick if edge > 22 else max(3, thick * edge // 22 + rnd.randint(-2, 2))
        for k in range(t):
            y = yc - k
            if edge < 16 and rnd.random() < 0.3 or x < 0 or y < 0 or x >= W or y >= H:
                continue
            c = (232, 56, 64, 255)
            if k == t - 1 or k == t - 2:
                c = (255, 120, 110, 255)
            elif k < 2:
                c = (150, 22, 44, 255)
            px[x, y] = c
    paint(img, pix, cx + 2, 8, cyan, outline=2, shadow=2)
    paint(img, cla, cx, top, gold, outline=3, shadow=4)
    box = img.getbbox()
    img = img.crop((box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2))
    img = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT)
    print(f"wrote {os.path.relpath(OUT, ROOT)} ({img.width} x {img.height})")
    # the shine mask: the same picture in plain white (the menu sweeps a band of it across the logo)
    white = Image.new("RGBA", img.size, (255, 255, 255, 0))
    a = img.split()[3]
    white.putalpha(a.point(lambda v: 255 if v > 0 else 0))
    white.save(SHINE)
    print(f"wrote {os.path.relpath(SHINE, ROOT)}")


if __name__ == "__main__":
    main()
