"""Pixel-art sprite kit: organic shapes snapped to a native pixel grid, cel shading from a form model,
cast shadows, interior lines, orphan-pixel cleanup, hand-placed pixel maps and a selective outline.
No filters, no blur, no downscaling: every pixel lands on the native grid.

Use: configure(w, h, ramps); s = Sprite(); s.part(blob(...)/ribbon(...), "ramp", ...); s.stamp(...); s.render()
"""
import os
import numpy as np
from PIL import Image, ImageDraw

W, H, SS = 96, 128, 4

def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

RAMPS, NAMES, RID, PAL = {}, [], {}, None

def configure(w, h, ramps):
    """set the native canvas size and the palette ramps (name -> 6 hex colours: outline, deep, shade, base, light, shine)"""
    global W, H, RAMPS, NAMES, RID, PAL
    W, H, RAMPS = w, h, ramps
    NAMES = list(ramps)
    RID = {n: i for i, n in enumerate(NAMES)}
    PAL = np.array([[hexc(c) for c in ramps[n]] for n in NAMES], dtype=np.uint8)

LIGHT = np.array([0.55, -0.62, 0.56]); LIGHT /= np.linalg.norm(LIGHT)

# ---------------------------------------------------------------- geometry
def catmull(pts, closed=False, n=10):
    p = [np.array(q, float) for q in pts]
    if closed:
        p = [p[-1]] + p + [p[0], p[1]]
    else:
        p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    if not closed:
        out.append(p[-2])
    return np.array(out)

def hires(fn):
    im = Image.new("L", (W * SS, H * SS), 0)
    fn(ImageDraw.Draw(im))
    return np.array(im) > 0

def blob(pts):
    """closed smooth outline through pts"""
    c = (catmull(pts, closed=True) + 0.5) * SS
    return hires(lambda d: d.polygon([tuple(q) for q in c], fill=255))

def ribbon(pts, widths, round_joints=False):
    """tapered smooth stroke through pts, width interpolated per control point"""
    c = catmull(pts, n=12)
    seg = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    ctrl = np.r_[0, np.cumsum([np.hypot(*(np.array(pts[i + 1]) - pts[i])) for i in range(len(pts) - 1)])]
    wv = np.interp(seg / seg[-1] * ctrl[-1], ctrl, widths)
    tang = np.gradient(c, axis=0)
    tang /= np.linalg.norm(tang, axis=1, keepdims=True) + 1e-9
    nrm = np.stack([-tang[:, 1], tang[:, 0]], 1)
    left = c + nrm * wv[:, None] / 2
    right = c - nrm * wv[:, None] / 2
    poly = np.r_[left, right[::-1]]
    def f(d):
        d.polygon([tuple((q + 0.5) * SS) for q in poly], fill=255)
        if round_joints:
            for q, w in zip(pts, widths):
                r = w / 2 * SS
                x, y = (q[0] + 0.5) * SS, (q[1] + 0.5) * SS
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return hires(f)

def native(hm):
    return hm.reshape(H, SS, W, SS).mean(axis=(1, 3)) >= 0.5

def shift(m, dx, dy):
    o = np.zeros_like(m)
    h, w = m.shape
    o[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return o

def erode(m, square):
    e = m & shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1)
    if square:
        e &= shift(m, 1, 1) & shift(m, -1, -1) & shift(m, 1, -1) & shift(m, -1, 1)
    return e

def distance(m, cap):
    d = np.zeros(m.shape, float)
    cur = m.copy()
    for i in range(cap):
        cur = erode(cur, i % 2 == 1)
        if not cur.any():
            break
        d += cur
    return d + m

def box(a):
    p = np.pad(a, 1, mode="edge")
    return sum(p[1 + dy:p.shape[0] - 1 + dy, 1 + dx:p.shape[1] - 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9

# ---------------------------------------------------------------- canvas
class Sprite:
    def __init__(self):
        self.pid = np.zeros((H, W), int)        # 0 = empty
        self.rid = np.zeros((H, W), int)
        self.lvl = np.zeros((H, W), int)
        self.fixed = np.zeros((H, W), bool)     # hand-placed pixels (skip cluster pass)
        self.n = 0

    def part(self, hm, ramp, radius=4, bias=0.0, cast=1, line=1, shine=False, levels=(0.14, 0.42, 0.82, 0.93)):
        """shade one rounded part (hi-res mask hm) and lay it over what is already there"""
        m = native(hm)
        if not m.any():
            return m
        self.n += 1
        p = self.n
        # form model at 4x: rounded volume from distance to the edge
        R = radius * SS
        d = np.minimum(distance(hm, R), R) / R
        hgt = np.sqrt(np.clip(1 - (1 - d) ** 2, 0, 1)) * R
        hgt = box(box(hgt.astype(float)))
        gy, gx = np.gradient(hgt)
        nz = np.ones_like(gx)
        nrm = np.sqrt(gx * gx + gy * gy + nz)
        inten = (-gx * LIGHT[0] - gy * LIGHT[1] + LIGHT[2]) / nrm
        inten = np.where(hm, inten, 0)
        cnt = hm.reshape(H, SS, W, SS).sum(axis=(1, 3))
        nat = inten.reshape(H, SS, W, SS).sum(axis=(1, 3)) / np.maximum(cnt, 1) + bias
        lv = np.full((H, W), 3)
        lv[nat < levels[2]] = 3
        lv[nat < levels[1]] = 2
        lv[nat < levels[0]] = 1
        lv[nat >= levels[2]] = 4
        if shine:
            lv[nat >= levels[3]] = 5
        # cast shadow onto what is behind (light comes from the upper right, shadow falls down-left)
        behind = (self.pid > 0) & ~m
        sh = np.zeros_like(m)
        for k in range(1, cast + 1):
            sh |= shift(m, -k, k) | shift(m, 0, k)
        sh &= behind & ~self.fixed
        self.lvl[sh] = np.maximum(self.lvl[sh] - 1, 1)
        # interior line where this part overlaps another
        edge = m & ~(shift(m, 1, 0) & shift(m, -1, 0) & shift(m, 0, 1) & shift(m, 0, -1))
        over = edge & (shift(behind, 1, 0) | shift(behind, -1, 0) | shift(behind, 0, 1) | shift(behind, 0, -1))
        self.pid[m] = p
        self.rid[m] = RID[ramp]
        self.lvl[m] = lv[m]
        self.fixed[m] = False
        if line is not None:
            self.lvl[over] = line
        return m

    def stamp(self, x0, y0, rows, key):
        """hand-placed pixel map; key: char -> (ramp, level)"""
        self.n += 1
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in " .":
                    continue
                r, l = key[ch]
                y, x = y0 + j, x0 + i
                self.pid[y, x] = self.pid[y, x] or self.n
                self.rid[y, x], self.lvl[y, x], self.fixed[y, x] = RID[r], l, True

    def crease(self, pts, ramp, dl=-1, hl=True, within=None):
        """fold line inside a part: darker line, lit pixel above-right of it"""
        c = catmull(pts, n=16)
        done = set()
        for x, y in c:
            x, y = int(round(x)), int(round(y))
            if (x, y) in done or not (0 <= x < W and 0 <= y < H):
                continue
            done.add((x, y))
            if self.rid[y, x] != RID[ramp] or self.pid[y, x] == 0 or self.fixed[y, x]:
                continue
            if within is not None and not within[y, x]:
                continue
            self.lvl[y, x] = min(5, max(1, self.lvl[y, x] + dl))
            self.fixed[y, x] = True
            if hl and 0 < y and x + 1 < W and self.rid[y - 1, x + 1] == RID[ramp] and not self.fixed[y - 1, x + 1]:
                self.lvl[y - 1, x + 1] = min(4, self.lvl[y - 1, x + 1] + 1)

    def px(self, pts, ramp, level):
        for x, y in pts:
            self.pid[y, x] = self.pid[y, x] or 999
            self.rid[y, x], self.lvl[y, x], self.fixed[y, x] = RID[ramp], level, True

    def clusters(self, passes=2):
        """orphan pass: a lone pixel whose 4 neighbours of the same part all agree takes their level"""
        for _ in range(passes):
            L = self.lvl
            nb = [shift(L, 1, 0), shift(L, -1, 0), shift(L, 0, 1), shift(L, 0, -1)]
            pb = [shift(self.pid, 1, 0), shift(self.pid, -1, 0), shift(self.pid, 0, 1), shift(self.pid, 0, -1)]
            same = [(p == self.pid) for p in pb]
            agree = np.ones_like(self.fixed)
            for a, b, sa in zip(nb, nb[1:] + nb[:1], same):
                agree &= sa & (a == nb[0])
            fix = (self.pid > 0) & ~self.fixed & agree & (L != nb[0]) & (L > 0)
            self.lvl[fix] = nb[0][fix]

    def render(self, soft=True):
        """soft: lit-side outline uses the ramp's deep colour; False = solid dark outline all round"""
        rgb = PAL[self.rid, self.lvl]
        a = self.pid > 0
        img = np.zeros((H, W, 4), np.uint8)
        img[..., :3] = rgb
        img[..., 3] = np.where(a, 255, 0)
        # selective outline around the silhouette
        done = np.zeros((H, W), bool)
        for dx, dy, lit_side in ((-1, 0, False), (0, 1, False), (1, 0, True), (0, -1, True)):
            src = shift(a, dx, dy) & ~a & ~done        # outline pixel whose neighbour (x-dx, y-dy) is filled
            ys, xs = np.nonzero(src)
            for y, x in zip(ys, xs):
                r, l = self.rid[y - dy, x - dx], self.lvl[y - dy, x - dx]
                k = 1 if (soft and lit_side and l >= 4) else 0
                img[y, x, :3] = PAL[r, k]
                img[y, x, 3] = 255
            done |= src
        return Image.fromarray(img, "RGBA")


def _ids(self):
    """like render(soft=False) but returns which ramp and level every pixel is, outline included:
    (rid, lvl, alpha); outline pixels take the ramp of the part they surround and level 0"""
    rid, lvl = self.rid.copy(), self.lvl.copy()
    a = self.pid > 0
    out = a.copy()
    for dx, dy in ((-1, 0), (0, 1), (1, 0), (0, -1)):
        src = shift(a, dx, dy) & ~a & ~(out & ~a)
        ys, xs = np.nonzero(src)
        for y, x in zip(ys, xs):
            rid[y, x], lvl[y, x] = self.rid[y - dy, x - dx], 0
        out |= src
    lvl[a & (lvl == 0)] = 0
    return rid, lvl, out

Sprite.ids = _ids
