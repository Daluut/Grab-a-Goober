"""SUMI MEND: four of her strips came with poses that touch, or with the doll drawn too high for the frame. This sets the
poses apart and puts the doll where she belongs, behind SUMI. Source: sumi_<strip>_cut.png (kept as it came) ->
sumi_<strip>.png, which strip_import.py cuts. Run: python3 tools/sumi_mend.py"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets", "duels", "source", "user", "sumi")
PAGE = (0, 255, 0)
GAP = 84  # pixels of page added between two poses


def load(name):
    a = np.array(Image.open(os.path.join(DIR, f"sumi_{name}_cut.png")).convert("RGB")).astype(int)
    return a, (a[..., 1] - np.maximum(a[..., 0], a[..., 2])) <= 60


def left_of(shape, line):
    """everything left of a line of [x, y] points that runs from the top of the strip to the bottom"""
    im = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(im).polygon([(0, 0), (line[0][0], 0), *map(tuple, line), (line[-1][0], shape[0]), (0, shape[0])], fill=255)
    return np.array(im) > 0


def lay(a, masks, dolls=()):
    """the poses side by side again, GAP further apart; dolls: (pose, mask, dx, dy) laid under that pose"""
    h, w = a.shape[:2]
    out = np.zeros((h, w + GAP * len(masks), 3), np.uint8)
    out[:] = PAGE
    for i, m in enumerate(masks):
        for at, d, dx, dy in dolls:
            if at == i + 1:
                y, x = np.nonzero(d)
                out[y + dy, x + dx + GAP * i] = a[y, x]
        y, x = np.nonzero(m)
        out[y, x + GAP * i] = a[y, x]
    return Image.fromarray(out)


def between(on, lines, cuts=()):
    """one mask a pose: cut only along `cuts` (where two poses touch), then every whole piece goes to the pose most of it
    stands in, so a coat that hangs past the line stays whole"""
    side = sum((~left_of(on.shape, ln)).astype(int) for ln in lines)
    lab, n = ndimage.label(on)
    if cuts:
        part = sum((~left_of(on.shape, ln)).astype(int) for ln in cuts)
        whole = np.zeros(on.shape, int)
        for k in range(len(cuts) + 1):
            one, m = ndimage.label(on & (part == k))
            whole += np.where(one > 0, one + whole.max(), 0)
        lab, n = whole, whole.max()
    own = np.zeros(n + 1, int)
    for i, s in enumerate(ndimage.find_objects(lab), 1):
        own[i] = np.bincount(side[s][lab[s] == i]).argmax()
    return [on & (own[lab] == k) for k in range(len(lines) + 1)]


def straight(*xs):
    return [[[x, 0], [x, 639]] for x in xs]


def box(shape, *boxes):
    m = np.zeros(shape, bool)
    for x0, y0, x1, y1 in boxes:
        m[y0:y1, x0:x1] = True
    return m


def light_2():
    a, on = load("light_2")
    v = lambda *p: [[490 + x // 2, 210 + y // 2] for x, y in p]
    slash = v((470, 0), (470, 30), (504, 80), (512, 120), (513, 230), (506, 262), (502, 288), (532, 304), (558, 340), (555, 364), (532, 390), (522, 440)) + [[750, 640]]
    fist = v((860, 0), (864, 62), (900, 76), (926, 104), (940, 143), (944, 186), (940, 235), (942, 280), (938, 318), (962, 313), (988, 321), (1000, 345), (992, 370), (985, 440)) + [[985, 640]]
    one = [[[275, 0], [275, 420], [308, 428], [308, 640]], [[506, 0], [506, 420], [517, 428], [517, 640]]]
    last = [[1139, 0], [1139, 350], [1168, 375], [1172, 440], [1200, 470], [1200, 640]]
    p = between(on, one + [slash, fist, last], one + [slash, fist, last])
    p[3] &= box(on.shape, (819, 0, 1493, 430), (750, 430, 1493, 640))  # (the dolls of these two are half hidden: the third's)
    p[4] &= box(on.shape, (998, 0, 1493, 640))
    p[2] &= ~(box(on.shape, (736, 200, 770, 346)) & (a.max(2) > 105) & (a[..., 0] < a[..., 1] + 40))  # (the next doll's hair)
    for i in range(6):  # (slivers of a neighbour along the cuts)
        lab, n = ndimage.label(p[i])
        p[i] &= np.append([0], np.bincount(lab.ravel(), minlength=n + 1)[1:])[lab] > 420
    doll = on & box(on.shape, (510, 210, 608, 354), (510, 354, 590, 408))
    return lay(a, p, [(4, doll, 215, 0), (5, doll, 397, 0)])


def sweep():
    a, on = load("sweep")
    v = lambda *p: [[640 + x // 2, 300 + y // 2] for x, y in p]
    head = v((752, 0), (752, 110), (770, 150), (772, 205), (800, 230), (815, 400)) + [[1050, 640]]
    whole = between(on, straight(249, 436, 640) + [[[846, 0], [846, 450], [872, 480], [872, 640]], head] + straight(1232), [head])
    # (the slash of the third pose runs under the doll of the fourth)
    low = on & box(on.shape, (640, 495, 709, 640))
    whole[2] |= low
    whole[3] &= ~low
    return lay(a, whole)


def launcher():
    a, on = load("launcher")
    p = between(on, straight(232, 414, 611, 846, 1050, 1238))
    dark = ndimage.binary_opening(a.max(2) < 100, np.ones((7, 7)))  # (her hair, not the doll's outline)
    p[3] &= ~(box(on.shape, (0, 0, 678, 345)) | (box(on.shape, (678, 0, 712, 332)) & ~dark))
    p[4] &= ~(box(on.shape, (0, 0, 905, 350)) | (box(on.shape, (905, 0, 932, 335)) & ~dark))
    doll = on & box(on.shape, (414, 240, 494, 398))
    # (the doll was drawn in front of her hair: the third pose's fills the gap)
    hair = p[2] & box(on.shape, (486, 262, 600, 345)) & ~doll
    return lay(a, p, [(4, doll, 196, 0), (5, doll, 425, 0), (4, hair, 178, -9), (5, hair, 410, -7)])


def ult_start():
    a, on = load("ult_start")
    p = between(on, straight(262, 485, 722, 962) + [[[1246, 0], [1246, 330], [1208, 400], [1208, 640]]])
    lab, n = ndimage.label(p[4])
    her = np.bincount(lab.ravel())[1:].argmax() + 1
    doll = p[4] & (lab != her)
    p[4] &= ~doll
    return lay(a, p, [(5, doll, 26, 54)])


if __name__ == "__main__":
    for make in (light_2, sweep, launcher, ult_start):
        make().save(os.path.join(DIR, f"sumi_{make.__name__}.png"))
