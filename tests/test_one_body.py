"""One body per frame: no sheet cell holds a second copy of the fighter (a "shadow clone" baked into the art),
and every mirrored v1 frame is the mirror of its original.   python3 tests/test_one_body.py"""
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets", "duels")
bad = []


def bodies(a):
    """(size, height) of the separate shapes in a frame, biggest first; worked out at half size, so gaps of a
    pixel or two (loose hair, a blade tip) are bridged"""
    s = (a > 40).reshape(a.shape[0] // 2, 2, a.shape[1] // 2, 2).any(axis=(1, 3))
    left, out = set(zip(*np.nonzero(s))), []
    while left:
        todo, n, y0, y1 = [left.pop()], 0, 999, 0
        while todo:
            y, x = todo.pop()
            n, y0, y1 = n + 1, min(y0, y), max(y1, y)
            for q in ((y + dy, x + dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                if q in left:
                    left.remove(q)
                    todo.append(q)
        out.append((n * 4, (y1 - y0 + 1) * 2))
    return sorted(out, reverse=True)


v2 = 0
for f in sorted(os.listdir(os.path.join(ART, "v2"))):
    m = re.match(r"fighter_(\d+)_(\d+)\.png$", f)
    if not m:
        continue
    im = np.array(Image.open(os.path.join(ART, "v2", f)).convert("RGBA"))[:, :, 3]
    for y in range(0, im.shape[0], 128):
        for x in range(0, im.shape[1], 128):
            b = bodies(im[y:y + 128, x:x + 128])
            if not b:
                continue
            v2 += 1
            if len(b) > 1 and b[1][0] > 0.45 * b[0][0] and b[1][1] > 50:
                bad.append(f"{f} cell {y // 128 * 8 + x // 128}: two bodies ({b[0]}, {b[1]})")

sheet = open(os.path.join(ROOT, "duels", "shared", "DuelSheet.lua"), encoding="utf-8").read()
W, H, COLS = (int(re.search(k + r" = (\d+)", sheet).group(1)) for k in ("FrameW", "FrameH", "Cols"))
v1 = 0
for n, (s, start, count) in enumerate(re.findall(r"Sheet = (\d+).*?Start = (\d+), Count = (\d+)", sheet, re.S), 1):
    im = np.array(Image.open(os.path.join(ART, f"fighters_{s}.png")).convert("RGBA"))
    for i in range(int(start), int(start) + int(count)):
        def cell(k):
            return im[k // COLS * H:(k // COLS + 1) * H, k % COLS * W:(k % COLS + 1) * W]
        a, b = cell(i), cell(i + int(count))
        v1 += 1
        shifts = [np.roll(b[:, ::-1], d, axis=1) for d in (0, 1, -1)]
        if a.shape != b.shape or min(float((a[:, :, 3] != t[:, :, 3]).mean()) for t in shifts) > 0.01:
            bad.append(f"fighter {n} frame {i}: its mirrored copy is a different frame")

for b in bad:
    print("FAIL ", b)
print(f"ONE BODY: {'ALL CHECKS PASSED' if not bad else str(len(bad)) + ' PROBLEM(S)'} ({v2} new frames, {v1} old frames with their mirrors)")
sys.exit(1 if bad else 0)
