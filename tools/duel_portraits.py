"""HUD portraits for Anime Duels: four damage states per fighter, made from the user's own drawings.

Source: assets/duels/source/sheets/NN_name.webp (the same 128 x 128 animation cells duel_fighters.py uses).
Each state is a head-and-shoulders crop (CELL x CELL, the drawings at their own size, no resampling) of a
different frame, with pixel-art damage painted on the fighter (only where the fighter is, never on the
background), worse at every step:
  1 STEADY    idle frame                       clean
  2 STRAINED  hurt frame 1 (flinching)         a sweat drop, a scratch on the cheek
  3 HURT      hurt frame 2                     scratches, a bruise, dirt, sweat, a little darker
  4 CRITICAL  hurt frame 3                     a cut brow bleeding down the face, a black eye, scuffs,
                                               darker and drained of colour
Output: assets/duels/portraits.png   PER_ROW fighters per row, each fighter = 4 cells side by side (states
1-4), fighter n at row (n-1) // PER_ROW, column ((n-1) % PER_ROW) * 4 + state - 1. Upload it and put the id
in DuelConfig.Art.Portraits.Id; CombatHud picks the cell for the fighter's health.
Also assets/duels/portraits_preview.png (2x, every fighter's four states).
Run: python tools/duel_portraits.py      (needs numpy, pillow, scipy)
     python tools/duel_portraits.py --skins   -> assets/duels/portraits_skins.png (every fighter in their skin)
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sheet_cut import cells, bbox  # noqa: E402
from duel_fighters import scale_rgba, palettize, head_box, SRC, OUT  # noqa: E402

CELL = 64  # the drawings at their own size; the HUD scales it up with crisp pixels
PER_ROW = 2
STATES = [(0, 0), (5, 0), (5, 1), (5, 2)]  # (sheet row, column) per state: idle, then the three hurt frames

# fighters whose only art is their own strips (assets/fighters/<name>/): the (strip, frame, head box x, y, size) of each
# state. Only the body itself is cut out: whatever floats beside it (SUMI's doll) stays off
STRIPS = {
	"10_sumi": [("idle", 1, 42, 11, 45), ("hurt_low", 3, 50, 27, 46), ("hurt_low", 1, 52, 23, 46), ("hurt_low", 2, 52, 33, 46)],
}

BLOOD = (176, 22, 34)
BLOOD_DARK = (110, 12, 24)
SWEAT = (150, 214, 255)
SWEAT_EDGE = (40, 70, 120)
BRUISE = (96, 52, 120)
DIRT = (82, 62, 52)
INK = (20, 13, 28)


def crop(img, head=None):
	"""head and shoulders: CELL x CELL from the top of the head, centred on it"""
	x, y, size = head or head_box(img)
	cx = x + size / 2
	left = int(round(cx - CELL / 2))
	top = max(0, y - 2)
	out = np.zeros((CELL, CELL, 4), np.uint8)
	h, w = img.shape[:2]
	sx0, sy0 = max(0, left), top
	sx1, sy1 = min(w, left + CELL), min(h, top + CELL)
	out[sy0 - top:sy1 - top, sx0 - left:sx1 - left] = img[sy0:sy1, sx0:sx1]
	return out, (x - left, y - top, size)


def strip_frames(folder):
	name = folder[3:]
	out = []
	for anim, k, x, y, size in STRIPS[folder]:
		im = Image.open(os.path.join(OUT, "..", "fighters", name, f"{name}_{anim}.png")).convert("RGBA")
		a = np.array(im.crop(((k - 1) * 128, 0, k * 128, 128)))
		lab, _ = ndimage.label(a[..., 3] > 0, np.ones((3, 3)))
		at = lab[y + size // 2, x + size // 2]
		a[lab != at] = 0
		out.append(crop(a, (x, y, size)))
	return out


class Painter:
	"""paints only on the fighter (opaque pixels)"""

	def __init__(self, img, head):
		self.img = img
		self.mask = img[..., 3] > 0
		self.hx, self.hy, self.hs = head

	def at(self, fx, fy):
		"""a point on the face: fractions of the head box"""
		return int(round(self.hx + fx * self.hs)), int(round(self.hy + fy * self.hs))

	def px(self, x, y, color, alpha=1.0, anywhere=False):
		if 0 <= x < CELL and 0 <= y < CELL and (anywhere or self.mask[y, x]):
			c = self.img[y, x, :3].astype(float)
			self.img[y, x, :3] = np.clip(c * (1 - alpha) + np.array(color) * alpha, 0, 255).astype(np.uint8)
			if anywhere:
				self.img[y, x, 3] = 255

	def scratch(self, fx, fy, length=4, color=BLOOD):
		x, y = self.at(fx, fy)
		for k in range(length):
			self.px(x + k, y + k // 2, color)
			self.px(x + k, y + k // 2 + 1, BLOOD_DARK)

	def bruise(self, fx, fy, r=3, alpha=0.45):
		x0, y0 = self.at(fx, fy)
		for y in range(y0 - r, y0 + r + 1):
			for x in range(x0 - r, x0 + r + 1):
				if (x - x0) ** 2 + (y - y0) ** 2 <= r * r:
					self.px(x, y, BRUISE, alpha)

	def dirt(self, n, seed):
		rng = np.random.default_rng(seed)
		for _ in range(n):
			x, y = self.at(rng.uniform(0.15, 0.85), rng.uniform(0.35, 1.6))
			self.px(x, y, DIRT, 0.7)

	def sweat(self, fx, fy):
		"""a big drop at the side of the head, outlined"""
		x, y = self.at(fx, fy)
		shape = ["..#..", ".#o#.", ".#o#.", "#oow#", "#ooo#", ".###."]
		for dy, row in enumerate(shape):
			for dx, ch in enumerate(row):
				if ch != ".":
					self.px(x + dx - 2, y + dy, {"#": SWEAT_EDGE, "o": SWEAT, "w": (240, 252, 255)}[ch], anywhere=True)

	def blood_trail(self, fx, fy, length):
		x, y = self.at(fx, fy)
		for k in range(length):
			self.px(x, y + k, BLOOD)
			self.px(x + 1, y + k, BLOOD_DARK if k > length // 2 else BLOOD)
			if k % 3 == 2:
				x += 1 if k % 2 else -1
		self.px(x, y + length, BLOOD_DARK)
		# the cut itself
		for k in range(-2, 3):
			self.px(x + k, y - 1, BLOOD_DARK)

	def shade(self, dark, drain):
		m = self.mask
		rgb = self.img[..., :3].astype(float)
		grey = rgb.mean(2, keepdims=True)
		rgb = grey + (rgb - grey) * (1 - drain)
		rgb *= 1 - dark
		self.img[..., :3] = np.where(m[..., None], np.clip(rgb, 0, 255), self.img[..., :3]).astype(np.uint8)


def damage(img, head, state, seed):
	p = Painter(img, head)
	if state == 2:
		p.sweat(0.88, 0.22)
		p.scratch(0.62, 0.62, 3)
	elif state == 3:
		p.shade(0.06, 0.1)
		p.sweat(0.9, 0.2)
		p.sweat(0.08, 0.3)
		p.scratch(0.6, 0.6, 4)
		p.scratch(0.25, 0.72, 3)
		p.bruise(0.32, 0.6, 2)
		p.dirt(10, seed)
	elif state == 4:
		p.shade(0.14, 0.3)
		p.sweat(0.9, 0.18)
		p.bruise(0.34, 0.5, 3, 0.6)          # black eye
		p.blood_trail(0.6, 0.38, 10)          # cut brow
		p.scratch(0.2, 0.7, 4)
		p.scratch(0.55, 0.8, 4)
		p.scratch(0.3, 1.25, 5)
		p.dirt(20, seed)
	# keep the dark outline crisp around everything
	m = img[..., 3] > 0
	edge = m & ~ndimage.binary_erosion(m)
	img[edge, :3] = INK
	return img


def build(path, n, rc=None):
	folder = os.path.splitext(os.path.basename(path))[0]
	out = strip_frames(folder) if folder in STRIPS else []
	rows = cells(path) if not out else None
	for state, (r, c) in enumerate(STATES if rows else (), start=1):
		cell = rows[r][c] if c < len(rows[r]) and bbox(rows[r][c]) else rows[0][0]
		img = scale_rgba(cell, 1, sharpen=70)
		if rc:  # a SKIN: the same recolour as its fight sheets, before the damage is painted (blood stays red)
			from skin_sheets import recolor
			img = recolor(img, *rc)
		out.append(crop(img))
	pal = palettize([o[0] for o in out], 40)
	res = []
	for state, ((_, head), img) in enumerate(zip(out, pal), start=1):
		res.append(damage(img.copy(), head, state, n * 10 + state))
	return res


def main(skins=False):
	"""skins=True: assets/duels/portraits_skins.png, the same layout with every fighter in their SKIN's colours
	(Cosmetics.lua: the one Skin per fighter and its Recolor). Upload it and put the id in
	DuelConfig.Art.Portraits.SkinId: the HUD shows it while that skin is worn."""
	recolors = {}
	if skins:
		from skin_sheets import skins as skin_list
		for sid, fighter, *rc in skin_list():
			recolors[fighter] = rc
	# the roster's own folders, in slot order (the sheets folder also keeps retired fighters: 01_kaze, 09_hayate)
	from duel_fighters_v2 import FOLDERS
	files = [f + ".webp" for f in FOLDERS]
	count = len(files)
	rows = (count + PER_ROW - 1) // PER_ROW
	sheet = Image.new("RGBA", (PER_ROW * 4 * CELL, rows * CELL), (0, 0, 0, 0))
	prev = Image.new("RGBA", (4 * CELL, count * CELL), (24, 22, 44, 255))
	for i, f in enumerate(files):
		if skins and ((i + 1) not in recolors or f[:-5] in STRIPS):
			continue
		cellsN = build(os.path.join(SRC, f), i + 1, recolors.get(i + 1) if skins else None)
		for s, img in enumerate(cellsN):
			im = Image.fromarray(img, "RGBA")
			sheet.paste(im, (((i % PER_ROW) * 4 + s) * CELL, (i // PER_ROW) * CELL))
			prev.alpha_composite(im, (s * CELL, i * CELL))
		print(f, "4 states")
	name = "portraits_skins" if skins else "portraits"
	sheet.save(os.path.join(OUT, name + ".png"))
	prev.resize((prev.width * 2, prev.height * 2), Image.NEAREST).save(os.path.join(OUT, name + "_preview.png"))
	print(name + ".png", sheet.size)


if __name__ == "__main__":
	main(skins="--skins" in sys.argv)
