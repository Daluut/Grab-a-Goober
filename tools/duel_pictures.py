"""FIGHTER PICTURES: the big cutscene pictures of a fighter (eyes, bust, portraits, name card), as they arrive at any
size, turned into the game's format and packed on one image per fighter.
Source: assets/duels/source/user/<name>/<name>_<picture>.png (kept as it came).
Out: assets/fighters/<name>/<name>_<picture>.png (exact size, at most 32 colours, hard edges) and
assets/duels/v2/pictures_NN.png (768 x 320), whose places are DuelConfig.Art.Pictures.Layout.
Every picture looks to the right: one drawn the other way is turned by import.json beside them, { "portrait_hurt": { "flip": true } }.
Run: python3 tools/duel_pictures.py kage"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from duel_fighters_v2 import FOLDERS, ROOT

SIZE = {"bust_ult": (256, 256), "portrait_full": (256, 256), "portrait_hurt": (256, 256), "eyes_closeup": (256, 64), "name_card": (320, 64)}
PLACE = {"bust_ult": (0, 0), "portrait_full": (256, 0), "portrait_hurt": (512, 0), "eyes_closeup": (0, 256), "name_card": (256, 256)}
SEE_THROUGH = {"bust_ult", "portrait_full", "portrait_hurt"}


def lab(rgb):
    """colours as the eye tells them apart"""
    c = np.asarray(rgb, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1, 1.089]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], 1)


def palette(body, n=32):
    """the n colours that serve the picture best: a small area (a face on a dark card) counts for more than its size"""
    bins, back, count = np.unique(body // 6, axis=0, return_inverse=True, return_counts=True)
    back = back.ravel()
    mean = np.stack([np.bincount(back, body[:, c]) / count for c in range(3)], 1)
    keep = count >= 4
    mean, w = mean[keep], count[keep] ** 0.35
    pts = lab(mean)
    centres = [pts[w.argmax()]]
    for _ in range(n - 1):  # far from the ones there are, and worth having: always the same choice
        d = cKDTree(np.array(centres)).query(pts)[0]
        centres.append(pts[(d * d * w).argmax()])
    centres = np.array(centres)
    for _ in range(40):
        own = cKDTree(centres).query(pts)[1]
        for k in range(n):
            if (own == k).any():
                centres[k] = np.average(pts[own == k], axis=0, weights=w[own == k])
    own = cKDTree(centres).query(pts)[1]
    return np.array([np.average(mean[own == k], axis=0, weights=w[own == k]) for k in range(n) if (own == k).any()]).round().astype(int)


def convert(path, size, clear):
    im = Image.open(path).convert("RGBA")
    want = size[0] / size[1]
    if abs(im.width / im.height - want) > 0.01:  # the wrong shape: the middle of it
        w, h = min(im.width, round(im.height * want)), min(im.height, round(im.width / want))
        x, y = (im.width - w) // 2, (im.height - h) // 2
        im = im.crop((x, y, x + w, y + h))
    if clear and im.getchannel("A").getextrema()[0] > 127:
        sys.exit(f"{path}: its background is painted in, it needs real transparency")
    solid = np.array(im.getchannel("A").resize(size, Image.BOX)) > 127
    # colours first (32 for the whole picture, taken from what is solid), then the commonest one in each block: no blends
    a = np.array(im)
    body = a[a[..., 3] > 127][:, :3]
    colours = palette(body)
    idx = np.full(a.shape[:2], 255, np.uint8)
    idx[a[..., 3] > 127] = cKDTree(lab(colours)).query(lab(body))[1]
    out = np.zeros((size[1], size[0], 4), np.uint8)
    for y in range(size[1]):
        ys = slice(y * im.height // size[1], max(y * im.height // size[1] + 1, (y + 1) * im.height // size[1]))
        for x in range(size[0]):
            if clear and not solid[y, x]:
                continue
            b = idx[ys, x * im.width // size[0]: max(x * im.width // size[0] + 1, (x + 1) * im.width // size[0])].ravel()
            b = b[b != 255]
            if b.size:
                out[y, x] = (*colours[np.bincount(b).argmax()], 255)
    return Image.fromarray(out, "RGBA")


def main(name):
    src = os.path.join(ROOT, "assets", "duels", "source", "user", name)
    out = os.path.join(ROOT, "assets", "fighters", name)
    n = next(i for i, f in enumerate(FOLDERS, 1) if f.endswith("_" + name))
    sheet = Image.new("RGBA", (768, 320), (0, 0, 0, 0))
    missing = []
    fix = os.path.join(src, "import.json")
    fix = json.load(open(fix)) if os.path.exists(fix) else {}
    for pic, size in SIZE.items():
        path = os.path.join(src, f"{name}_{pic}.png")
        if not os.path.exists(path):
            missing.append(pic)
            continue
        im = convert(path, size, pic in SEE_THROUGH)
        if fix.get(pic, {}).get("flip"):
            im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        im.save(os.path.join(out, f"{name}_{pic}.png"))
        sheet.paste(im, PLACE[pic])
    sheet.save(os.path.join(ROOT, "assets", "duels", "v2", f"pictures_{n:02d}.png"))
    print(f"pictures_{n:02d}.png ->  DuelConfig.Art.Pictures[{n}].Id; missing: {', '.join(missing) or 'none'}")


if __name__ == "__main__":
    main(sys.argv[1])
