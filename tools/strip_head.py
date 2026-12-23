"""STRIP HEAD: rescues a strip whose poses are right but whose head is not the fighter's (another drawing tool changed the
hair and hid the eyes). The bodies are cut from their green or white page, brought to game size, and get the head of
one of the fighter's own strips. Works because the head sits at one angle in the whole strip.
In: assets/duels/source/user/<name>/older/<name>_<anim>_as_it_came.png and FIX below.
Out: assets/duels/source/user/<name>/<name>_<anim>.png (1 frame = 128 px), then tools/strip_import.py as always.
Run: python3 tools/strip_head.py volt heavy            then python3 tools/strip_import.py volt"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FW, FOOT = 128, 120

# HEADS: strip, frame (from 1), the head's outline and its chin in that frame's pixels
HEADS = {"volt": {
    "calm": ("run_stop", 2, [(38, 8), (88, 8), (88, 54), (82, 56), (81, 59), (77, 61), (73, 63), (66, 63), (62, 61), (57, 59), (54, 55), (48, 55), (42, 54), (38, 50)], (70, 62)),
    "effort": ("hurt_low", 3, [(38, 8), (87, 8), (87, 54), (80, 55), (79, 58), (76, 60), (72, 62), (66, 62), (61, 60), (57, 58), (54, 54), (48, 54), (42, 53), (38, 49)], (69, 61)),
}}
FIX = {("volt", "heavy"): {
    "scale": 2.1,   # source pixels to one game pixel
    # the wrong head in the strip as it came: its outline, its chin, and a patch that looks the same in every frame
    "old": [(30, 0), (128, 0), (128, 80), (117, 86), (115, 93), (109, 99), (101, 103), (90, 103), (80, 98), (70, 91), (63, 87), (61, 83), (50, 82), (42, 74), (30, 60)],
    "chin": (95, 101), "patch": (45, 54, 122, 100),
    "burst": (1185, 55, 1264, 210),  # sparks round the fist: the page was white inside them, so their middle went with it
    # each frame wanted: left and right edge in the strip as it came (a piece belongs where its middle is), which head, where the chin goes across the frame
    "frames": [(215, 356, "calm", 66), (0, 150, "calm", 66), (615, 797, "calm", 64), (797, 1011, "effort", 62),
               (1011, 1264, "effort", 62), (1264, 1463, "effort", 62), (1665, 1850, "calm", 66), (1855, 2000, "calm", 65)],
}}


def page(im):
    """the page round him cleared: green, white, and the fade between the two"""
    a = np.array(im.convert("RGBA")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    green = g - np.maximum(r, b)
    lab, _ = ndimage.label(((green > 12) & (g > 150)) | ((np.minimum(np.minimum(r, g), b) > 205) & (g >= b - 6)))
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    a[np.isin(lab, sorted(edge)) | ((green > 70) & (g > 150))] = 0
    dark = (a[..., 3] > 0) & (a[..., 1] - np.maximum(a[..., 0], a[..., 2]) > 4)  # green light on his outline
    a[dark, 1] = np.maximum(a[..., 0], a[..., 2])[dark]
    return a


def inside(shape, outline, dx=0, dy=0):
    m = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(m).polygon([(x + dx, y + dy) for x, y in outline], fill=1)
    return np.array(m) > 0


def make(name, anim):
    fix, src = FIX[(name, anim)], os.path.join(ROOT, "assets", "duels", "source", "user", name)
    a = page(Image.open(os.path.join(src, "older", f"{name}_{anim}_as_it_came.png")))
    x0, y0, x1, y1 = fix["patch"]
    patch, k = a[y0:y1, x0:x1, :3], fix["scale"]
    if "burst" in fix:
        bx0, by0, bx1, by1 = fix["burst"]
        box = a[by0:by1, bx0:bx1]
        core = np.pad(box[..., 3] > 0, 12)
        core = ndimage.binary_fill_holes(ndimage.binary_closing(core, iterations=9))[12:-12, 12:-12]
        box[core & (box[..., 3] == 0)] = (236, 249, 253, 255)
    piece, m = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
    middle = np.array([-1] + [(s[1].start + s[1].stop) / 2 for s in ndimage.find_objects(piece)])
    out = Image.new("RGBA", (FW * len(fix["frames"]), FW), (0, 0, 0, 0))
    for n, (left, right, face, at) in enumerate(fix["frames"]):
        # where the head is in this frame: the patch of the first frame, found again
        best = min((np.abs(a[y0 + dy:y1 + dy, x:x + x1 - x0, :3] - patch).mean(), x - x0, dy)
                   for x in range(max(0, left - 40), min(right, a.shape[1]) - (x1 - x0) + 1) for dy in range(-6, 40))
        _, dx, dy = best
        body = a.copy()
        body[~((middle >= left) & (middle < right))[piece]] = 0
        # the electric arc in front of him stays in front
        flash = (body[..., 2] > 235) & (body[..., 1] > 215) & (body[..., 3] > 0)
        lab, m = ndimage.label(flash)
        big = [j for j in range(1, m + 1) if (lab == j).sum() > 900]
        arc = np.isin(lab, big)
        body[inside(a.shape, fix["old"], dx, dy) & ~arc] = 0
        cx, cy = fix["chin"][0] + dx, fix["chin"][1] + dy
        fr, front = np.zeros((FW, FW, 4), np.uint8), np.zeros((FW, FW), bool)
        for y in range(FW):
            for x in range(FW):
                ys = slice(max(0, round(a.shape[0] + (y - FOOT - 1) * k)), max(0, round(a.shape[0] + (y - FOOT) * k)))
                xs = slice(max(0, round(cx + (x - at) * k)), max(0, round(cx + (x + 1 - at) * k)))
                px = body[ys, xs].reshape(-1, 4)
                if not len(px) or (px[:, 3] > 0).mean() < 0.5:
                    continue
                px = px[px[:, 3] > 0][:, :3]
                c = px[np.abs(px - np.median(px, 0)).sum(1).argmin()].astype(float)
                front[y, x] = arc[ys, xs].mean() >= 0.5
                if not front[y, x] and c[2] > c[0] + 12 and c.mean() > 55:  # steel: as light as on his own sheet
                    c = c * 1.3 + (8, 4, 0)
                fr[y, x] = (*np.clip(c, 0, 255).astype(int), 255)
        strip, i, outline, chin = HEADS[name][face]
        own = np.array(Image.open(os.path.join(ROOT, "assets", "fighters", name, f"{name}_{strip}.png")).convert("RGBA"))[:, (i - 1) * FW:i * FW]
        own = own * inside(own.shape, outline)[..., None]
        sx, sy = at - chin[0], round(FOOT + 1 - (a.shape[0] - cy) / k) - chin[1]
        head = np.array(Image.fromarray(own.astype(np.uint8), "RGBA").transform((FW, FW), Image.AFFINE, (1, 0, -sx, 0, 1, -sy)))
        # (the collar reaches up behind the jaw, where the old chin was)
        neck = inside(own.shape, [(chin[0] - 14, chin[1] - 5), (chin[0] + 8, chin[1] - 4), (chin[0] + 8, chin[1] + 2), (chin[0] - 10, chin[1] + 2)], sx, sy)
        fr[neck & (fr[..., 3] == 0)] = (17, 21, 36, 255)
        put = (head[..., 3] > 0) & ~front
        fr[put] = head[put]
        out.paste(Image.fromarray(fr, "RGBA"), (n * FW, 0))
        print(f"frame {n + 1}: head found at {dx}, {dy} (off by {best[0]:.0f})", Image.fromarray(fr).getbbox())
    out.save(os.path.join(src, f"{name}_{anim}.png"))


if __name__ == "__main__":
    make(*sys.argv[1:3])
