"""PIXEL CLASH logo, drawn pixel by pixel (no fonts, no filters): chunky beveled letters with an ink outline,
a cyan PIXEL over a gold-to-ember CLASH, a red stepped slash and two crossed blades behind the word.
Writes assets/duels/ui/logo_pixelclash.png (native pixels x SCALE, nearest-neighbour, transparent).
Upload it and put the ID in DuelConfig.Art.Logo; until then the game draws the text version.
Run: python tools/pixel_logo.py
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "duels", "ui", "logo_pixelclash.png")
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
    W = len(cla[0]) + 60
    H = len(pix) + len(cla) + 30
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    cx = 20
    top = len(pix) + 14
    cyan = [(110, 240, 255, 255), (60, 200, 245, 255), (40, 150, 220, 255)]
    gold = [(255, 236, 120, 255), (255, 206, 70, 255), (250, 170, 50, 255), (240, 120, 40, 255), (210, 80, 40, 255)]
    paint(img, pix, cx + 2, 8, cyan, outline=2, shadow=2)
    paint(img, cla, cx, top, gold, outline=3, shadow=4)
    # a sword cut through CLASH: a white-hot core in a red edge, sticking out past both ends
    x0, x1 = cx - 14, cx + len(cla[0]) + 14
    for x in range(x0, x1):
        yc = top + len(cla) - 6 - (x - x0) * (len(cla) - 12) // (x1 - x0)
        fade = min(x - x0, x1 - 1 - x)
        for t in range(-3, 4):
            if abs(t) > min(2, 1 + fade // 8):
                continue
            c = (255, 250, 235, 255) if t == 0 else (255, 120, 110, 255) if abs(t) == 1 else (200, 30, 60, 255)
            if abs(t) == 2:
                c = INK
            px[x, yc + t] = c
    box = img.getbbox()
    img = img.crop((box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2))
    img = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT)
    print(f"wrote {os.path.relpath(OUT, ROOT)} ({img.width} x {img.height})")


if __name__ == "__main__":
    main()
