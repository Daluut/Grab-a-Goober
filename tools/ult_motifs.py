"""PIXEL CLASH ultimate motifs: one 16 x 16 pixel-art emblem per ultimate kind (DuelConfig Kit.UltFx), drawn from
shape rules here so the ultimate cut-in fills with little pixel drawings (a wind curl, a lightning bolt, a temple
bell, a cog, a playing card...) instead of plain bars and squares.

Each motif uses four inks: k = the dark outline, a = the fighter's first ult colour, b = their second, w = white.
The outline and the top-left highlight are added automatically around every filled shape.

Run:  python tools/ult_motifs.py   -> duels/client/UltMotifs.lua (generated: change this file, not that one)
                                       and assets/duels/ui/ult_motifs_preview.png (all 17, enlarged)
"""
import math
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 16
yy, xx = np.mgrid[0:N, 0:N] + 0.5


def disc(cx, cy, r):
    return (xx - cx) ** 2 + (yy - cy) ** 2 < r * r


def ellipse(cx, cy, rx, ry, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    u, v = (xx - cx) * c + (yy - cy) * s, -(xx - cx) * s + (yy - cy) * c
    return (u / rx) ** 2 + (v / ry) ** 2 < 1


def rect(x0, y0, x1, y1):
    return (xx >= x0) & (xx < x1) & (yy >= y0) & (yy < y1)


def poly_line(pts, w):
    m = np.zeros((N, N), bool)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy or 1
        t = np.clip(((xx - x0) * dx + (yy - y0) * dy) / L2, 0, 1)
        d = np.hypot(xx - (x0 + t * dx), yy - (y0 + t * dy))
        m |= d < w / 2
    return m


def polygon(pts):
    m = np.zeros((N, N), bool)
    n = len(pts)
    for j in range(N):
        for i in range(N):
            x, y, inside = i + 0.5, j + 0.5, False
            for k in range(n):
                (x0, y0), (x1, y1) = pts[k], pts[(k + 1) % n]
                if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
                    inside = not inside
            m[j, i] = inside
    return m


def grid():
    return np.full((N, N), ".", dtype="<U1")


def paint(g, m, c):
    g[m] = c


def finish(g, light="w"):
    """top-left highlight on the main colour, then an ink outline around everything"""
    filled = g != "."
    up = np.roll(filled, 1, 0)
    up[0] = False
    left = np.roll(filled, 1, 1)
    left[:, 0] = False
    hl = (g == "a") & (~up | ~left)
    g[hl] = light
    out = np.zeros_like(filled)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx or dy:
                sh = np.zeros_like(filled)
                ys = slice(max(0, dy), N + min(0, dy))
                yd = slice(max(0, -dy), N + min(0, -dy))
                xs = slice(max(0, dx), N + min(0, dx))
                xd = slice(max(0, -dx), N + min(0, -dx))
                sh[yd, xd] = filled[ys, xs]
                out |= sh
    g[out & ~filled] = "k"
    return g


def Claws():
    g = grid()
    for k in range(4):  # four rakes, side by side, thick at the top and sharp at the end
        x = 3.0 + k * 3.2
        paint(g, polygon([(x + 1.6, 1.0 + abs(k - 1.5) * 0.7), (x + 3.0, 1.6 + abs(k - 1.5) * 0.7), (x - 1.6, 14.6 - abs(k - 1.5))]), "a" if k % 2 == 0 else "b")
    return finish(g)


def Bolt():
    g = grid()
    paint(g, polygon([(9, 0.5), (3, 9), (7.5, 9), (5, 15.5), (13, 6), (8.5, 6), (11.5, 0.5)]), "a")
    paint(g, poly_line([(9.5, 2), (6, 8)], 1.0), "w")
    return finish(g, "b")


def Palm():
    g = grid()
    m = ellipse(8, 10.5, 4.2, 4.2)
    for x, top in ((4.2, 4.5), (6.6, 2.5), (9.2, 2.2), (11.6, 4)):
        m |= rect(x - 0.9, top, x + 1.1, 10)
        m |= disc(x + 0.1, top, 1.0)
    m |= ellipse(2.8, 10, 1.1, 2.4, -0.6)
    paint(g, m, "a")
    paint(g, disc(8, 11, 1.6), "b")
    return finish(g)


def Leaf():
    g = grid()
    paint(g, ellipse(8, 8, 7, 3.6, -math.pi / 4), "a")
    paint(g, poly_line([(3, 13), (13, 3)], 0.9), "b")
    for t in (0.35, 0.55, 0.75):
        x, y = 3 + 10 * t, 13 - 10 * t
        paint(g, poly_line([(x, y), (x - 1.5, y - 2.5)], 0.8), "b")
    return finish(g)


def Cleave():
    g = grid()
    paint(g, rect(3.2, 1, 5, 15.5), "b")  # the haft
    blade = disc(5, 8, 7.6) & ~disc(1.6, 8, 6.2) & (xx > 5)
    paint(g, blade, "a")
    paint(g, disc(5, 8, 7.6) & ~disc(5, 8, 6.6) & (xx > 5), "w")  # the bright cutting edge
    return finish(g)


def Scroll():
    g = grid()
    paint(g, rect(3, 3, 13, 13), "w")
    paint(g, rect(2, 2, 14, 4) | rect(2, 12, 14, 14), "a")
    for y in (6, 8, 10):
        paint(g, rect(5, y, 11 if y != 8 else 9, y + 1), "k")
    paint(g, rect(6, 9, 7, 11), "b")
    return finish(g, "b")


def Lantern():
    g = grid()
    paint(g, ellipse(8, 8.5, 4.6, 5.2), "a")
    for y in (6, 11):
        paint(g, rect(3.5, y, 12.5, y + 1) & ellipse(8, 8.5, 4.6, 5.2), "b")
    paint(g, rect(5.5, 2, 10.5, 3.5) | rect(5.5, 13.5, 10.5, 15), "b")
    paint(g, rect(7.5, 0, 8.5, 2), "b")
    paint(g, ellipse(6.6, 7.5, 1.0, 1.8), "w")
    return finish(g)


def Glitch():
    g = grid()
    r = np.random.default_rng(17)
    for _ in range(9):
        x, y = r.integers(1, 12), r.integers(1, 14)
        w, h = r.integers(2, 6), r.integers(1, 3)
        paint(g, rect(x, y, x + w, y + h), "a" if r.random() < 0.6 else "b")
    paint(g, rect(5, 6, 11, 10), "a")
    paint(g, rect(6, 7, 8, 9), "w")
    paint(g, rect(9, 7, 10, 9), "b")
    return finish(g, "b")


def Frost():
    g = grid()
    c = 8
    for k in range(6):  # a six-armed crystal with a pair of barbs on each arm
        a = k * math.pi / 3 + math.pi / 6
        dx, dy = math.cos(a), math.sin(a)
        paint(g, poly_line([(c, c), (c + dx * 6.6, c + dy * 6.6)], 1.1), "a")
        for s in (-1, 1):
            b = a + s * 0.85
            px, py = c + dx * 3.8, c + dy * 3.8
            paint(g, poly_line([(px, py), (px + math.cos(b) * 2.4, py + math.sin(b) * 2.4)], 0.8), "b")
    paint(g, disc(c, c, 1.3), "w")
    return finish(g)


def Bell():
    g = grid()
    m = np.zeros((N, N), bool)
    for y in range(3, 13):
        w = 2.4 + (y - 3) * 0.45 + (1.0 if y >= 11 else 0)
        m |= rect(8 - w, y, 8 + w, y + 1)
    paint(g, m, "a")
    paint(g, rect(1.5, 12, 14.5, 13.5), "b")
    paint(g, disc(8, 2.4, 1.6), "b")
    paint(g, disc(8, 14.2, 1.1), "b")
    paint(g, rect(4, 7, 12, 8), "b")
    return finish(g)


def Heart():
    g = grid()
    m = disc(5.1, 5.6, 3.6) | disc(10.9, 5.6, 3.6)
    for y in range(6, 15):
        w = 6.6 - (y - 6) * 0.8
        m |= rect(8 - w, y, 8 + w, y + 1)
    paint(g, m, "a")
    paint(g, disc(8, 7.6, 2.7), "b")
    paint(g, disc(8, 7.6, 1.1), "w")
    return finish(g)


def Gear():
    g = grid()
    m = disc(8, 8, 5.2)
    for k in range(8):
        a = k * math.pi / 4
        m |= ellipse(8 + math.cos(a) * 6, 8 + math.sin(a) * 6, 1.4, 1.4)
    paint(g, m, "a")
    paint(g, disc(8, 8, 2.6), "b")
    paint(g, disc(8, 8, 1.2), ".")
    return finish(g)


def Dawn():
    g = grid()
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        paint(g, poly_line([(8 + math.cos(a) * 4, 8 + math.sin(a) * 4), (8 + math.cos(a) * 7.2, 8 + math.sin(a) * 7.2)], 1.2), "b")
    paint(g, disc(8, 8, 4.2), "a")
    paint(g, disc(7, 7, 1.8), "w")
    return finish(g)


def Ink():
    g = grid()
    m = disc(8, 9, 4.6) | disc(5, 6, 2) | disc(11.5, 6.5, 1.7) | disc(4, 12, 1.6) | disc(12, 12.5, 1.9)
    m |= disc(13.5, 3, 1.1) | disc(2.5, 3.5, 0.9) | disc(9, 2.5, 1.0)
    paint(g, m, "a")
    paint(g, disc(6.8, 7.8, 1.2), "b")
    return finish(g, "b")


def Quake():
    g = grid()
    paint(g, polygon([(2, 14), (4, 6), (7, 2), (10, 5), (13, 3), (14.5, 9), (12, 14)]), "a")
    paint(g, poly_line([(7, 3), (8, 7), (6.5, 10), (8.5, 14)], 1.0), "k")
    paint(g, poly_line([(10.5, 6), (12, 9)], 0.9), "b")
    return finish(g)


def Iai():
    g = grid()
    d = np.hypot(xx - 8, yy - 15)
    arc = (d > 9.2) & (d < 11.4) & (yy < 12)
    paint(g, arc, "a")
    paint(g, (d > 10.4) & (d < 11.4) & (yy < 12), "w")
    paint(g, rect(0.5, 11, 3.5, 13) | rect(12.5, 11, 15.5, 12.5), "b")
    return finish(g)


def Shadow():
    g = grid()
    paint(g, disc(8, 8, 6.4) & ~disc(10.6, 6.4, 5.4), "a")
    for x, y in ((12, 11), (13, 3)):
        paint(g, rect(x - 0.5, y - 1.5, x + 0.5, y + 1.5) | rect(x - 1.5, y - 0.5, x + 1.5, y + 0.5), "b")
    return finish(g, "b")


def Cards():
    g = grid()
    paint(g, rect(3, 1, 13, 15), "w")
    paint(g, polygon([(8, 4), (11, 8), (8, 12), (5, 8)]), "a")
    paint(g, rect(4, 2, 5, 4) | rect(11, 12, 12, 14), "b")
    return finish(g, "b")


MOTIFS = [Claws, Bolt, Palm, Leaf, Cleave, Scroll, Lantern, Glitch, Frost, Bell, Heart, Gear, Dawn, Ink, Quake, Iai, Shadow, Cards]

LUA_HEAD = '''--[[
	ULT MOTIFS  (StarterPlayerScripts.Duels.UltMotifs)   GENERATED by tools/ult_motifs.py - change that, not this
	A 16 x 16 pixel-art emblem for every ultimate kind (DuelConfig Kit.UltFx). The ultimate cut-in fills with them
	(Fx.Ultimate) in the fighter's two ult colours: k = ink outline, a = first colour, b = second colour, w = white.

	UltMotifs.Grids[kind] -> { 16 strings of 16 chars }
	UltMotifs.Runs(kind) -> { { X, Y, Len, Ink } }   (same-ink runs per row, worked out once)
	UltMotifs.Build(parent, kind, c1, c2, props) -> Frame (square; one Frame per run, sized by scale)
	UltMotifs.Fade(frame, transparency)
]]
local UltMotifs = {}
UltMotifs.Size = 16
UltMotifs.Grids = {
'''

LUA_TAIL = '''}

local cache = {}
function UltMotifs.Runs(kind)
	if cache[kind] then
		return cache[kind]
	end
	local g = UltMotifs.Grids[kind] or UltMotifs.Grids.Claws
	local runs = {}
	for y, row in ipairs(g) do
		local x = 1
		while x <= #row do
			local ch = row:sub(x, x)
			local len = 1
			while x + len <= #row and row:sub(x + len, x + len) == ch do
				len += 1
			end
			if ch ~= "." then
				table.insert(runs, { X = x - 1, Y = y - 1, Len = len, Ink = ch })
			end
			x += len
		end
	end
	cache[kind] = runs
	return runs
end

local INK = Color3.fromRGB(20, 13, 28)
local WHITE = Color3.fromRGB(255, 252, 240)
function UltMotifs.Build(parent, kind, c1, c2, props)
	local f = Instance.new("Frame")
	f.Name = "Motif_" .. tostring(kind)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	for k, v in pairs(props or {}) do
		f[k] = v
	end
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = f
	local n = UltMotifs.Size
	local colours = { k = INK, a = c1, b = c2, w = WHITE }
	for _, r in ipairs(UltMotifs.Runs(kind)) do
		local p = Instance.new("Frame")
		p.Name = "Px"
		p.BorderSizePixel = 0
		p.BackgroundColor3 = colours[r.Ink] or c1
		p.Position = UDim2.fromScale(r.X / n, r.Y / n)
		p.Size = UDim2.fromScale(r.Len / n + 0.002, 1 / n + 0.002) -- a hair of overlap: no seams between rows
		p.ZIndex = f.ZIndex
		p.Parent = f
	end
	f.Parent = parent
	return f
end

function UltMotifs.Fade(f, t)
	for _, p in ipairs(f:GetChildren()) do
		if p:IsA("Frame") then
			p.BackgroundTransparency = t
		end
	end
end

return UltMotifs
'''


def main():
    body = ""
    sheet = Image.new("RGBA", (len(MOTIFS) * 18 * 6, 18 * 6), (40, 36, 52, 255))
    pal = {"k": (20, 13, 28), "a": (240, 120, 60), "b": (90, 200, 240), "w": (255, 252, 240)}
    for i, fn in enumerate(MOTIFS):
        g = fn()
        rows = ["".join(r) for r in g]
        body += "\t" + fn.__name__ + " = {\n" + "".join(f'\t\t"{r}",\n' for r in rows) + "\t},\n"
        im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch != ".":
                    im.putpixel((x, y), pal[ch] + (255,))
        sheet.alpha_composite(im.resize((N * 6, N * 6), Image.NEAREST), (i * 18 * 6 + 6, 6))
    open(os.path.join(ROOT, "duels", "client", "UltMotifs.lua"), "w", encoding="utf-8", newline="\n").write(LUA_HEAD + body + LUA_TAIL)
    os.makedirs(os.path.join(ROOT, "assets", "duels", "ui"), exist_ok=True)
    sheet.save(os.path.join(ROOT, "assets", "duels", "ui", "ult_motifs_preview.png"))
    print("wrote duels/client/UltMotifs.lua and assets/duels/ui/ult_motifs_preview.png")


if __name__ == "__main__":
    main()
