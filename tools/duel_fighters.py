"""Anime Duels fighters, from the user's own 8 x 8 animation sheets.

Source: assets/duels/source/sheets/NN_name.webp (one per fighter, NN = roster number), 128 x 128 cells:
  row 1 idle (6)   row 2 walk (8)   row 3 jump: crouch, push off, rise, apex, fall x2, land, recover (8)
  row 4 strike: wind-up x2, impact, recovery x3 (6)   row 5 block (3) + dodge (4)
  row 6 hurt (3) + knockback (4)   row 7 victory (6)   row 8 defeat (4)
Every frame is the user's drawing, background removed, scaled so the fighter stands GAME_H px tall (the
arena's pixel size), put on one colour palette per fighter (so shading never flickers between frames), with a
dark pixel outline. Feet: frames on the ground are snapped to the floor row; airborne frames keep the height
they were drawn at. Idle frames are also lined up on the head so the stance never slides.

Output:
  assets/duels/fighters_N.png   in-game frames, FW x FH, COLS per row, PER_SHEET fighters per sheet,
                                each fighter's frames followed by their mirrored copies (facing left)
  assets/duels/showcase.png     the detailed select / menu art: idle frames per fighter at SHOW_H px tall
  duels/shared/DuelSheet.lua    (generated)
  assets/duels/fighters_lineup.png, fighter_1.gif    previews
Run: python tools/duel_fighters.py      (needs numpy, pillow, scipy)
"""
import math
import os
import sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sheet_cut import cells, bbox  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "duels", "source", "sheets")
OUT = os.path.join(ROOT, "assets", "duels")
LUA = os.path.join(ROOT, "duels", "shared", "DuelSheet.lua")
GAME_H = 62                  # standing height in game pixels
FW, FH, COLS = 68, 72, 15    # in-game frame and sheet layout (15 x 14 frames fit Roblox's 1024 x 1024)
FOOT = 70                    # the floor line: the soles' last pixel row is FOOT (one pixel into the floor)
PER_SHEET = 2
SW, SH, SCOLS, SFOOT = 128, 128, 8, 127   # showcase: the drawings at their own size (no resampling = sharpest)
SHOW_PICK = (0, 2, 4)        # which idle frames the showcase loops
SHOW_FPS = 4
CONTRAST, SATURATION = 1.15, 1.05  # softer: the earlier 1.2 / 1.25 read too loud

# animation name -> (sheet row, first column, count, fps, loop, frames on the ground)
ANIMS = {
	"idle": (0, 0, 6, 8, True, "all"),
	"walk": (1, 0, 8, 12, True, "all"),
	"jump": (2, 0, 4, 14, False, (0,)),
	"fall": (2, 4, 2, 8, True, ()),
	"land": (2, 6, 2, 16, False, "all"),
	"attack": (3, 0, 6, 14, False, "all"),
	"block": (4, 0, 3, 12, False, "all"),
	"dodge": (4, 3, 4, 14, False, (3,)),
	"hurt": (5, 0, 3, 12, False, "all"),
	"knockback": (5, 3, 4, 10, False, (2, 3)),
	"victory": (6, 0, 6, 8, False, "all"),
	"defeat": (7, 0, 4, 8, False, "all"),
}
IMPACT = {"attack": 3}  # the frame (1-based) where the hit lands


def scale_rgba(cell, s, sharpen=130):
	"""8-bit look: bleed the colours past the edge (so filtering adds no fringe), sharpen, box-shrink,
	then push contrast and colour. Alpha is shrunk on its own and made hard."""
	m0 = cell[..., 3] > 0
	idx = ndimage.distance_transform_edt(~m0, return_distances=False, return_indices=True)
	rgb = cell[..., :3][idx[0], idx[1]]
	n = max(1, round(cell.shape[0] * s))
	im = Image.fromarray(np.ascontiguousarray(rgb))
	if sharpen:
		im = im.filter(ImageFilter.UnsharpMask(2, sharpen, 0))
	if n != cell.shape[0]:
		im = im.resize((n, n), Image.BOX)
	rgb = np.asarray(im).astype(float)
	alpha = np.asarray(Image.fromarray((m0 * 255).astype(np.uint8)).resize((n, n), Image.BOX)).astype(float) / 255
	grey = rgb.mean(2, keepdims=True)
	rgb = grey + (rgb - grey) * SATURATION
	rgb = (rgb - 118) * CONTRAST + 118
	out = np.zeros((n, n, 4), np.uint8)
	out[..., :3] = np.clip(rgb, 0, 255)
	out[..., 3] = (alpha > 0.45) * 255
	out[out[..., 3] == 0, :3] = 0
	return out


OUTLINE = (20, 13, 28)


def palettize(frames, colors):
	"""one small palette for all of a fighter's frames (no shading flicker, flat 8-bit colour), then a solid
	1-pixel dark outline around the silhouette"""
	strip = np.concatenate([f[..., :3][f[..., 3] > 0] for f in frames if f[..., 3].any()])[None]
	pal = Image.fromarray(strip.astype(np.uint8), "RGB").quantize(colors, method=Image.MEDIANCUT, dither=Image.NONE)
	out = []
	for f in frames:
		q = np.asarray(Image.fromarray(np.ascontiguousarray(f[..., :3]), "RGB").quantize(palette=pal, dither=Image.NONE).convert("RGB"))
		g = f.copy()
		g[..., :3] = q
		m = g[..., 3] > 0
		edge = m & ~ndimage.binary_erosion(m)
		g[edge, :3] = OUTLINE
		g[~m] = 0
		out.append(g)
	return out


def place(scaled, ax, base, w, h, foot, snap):
	"""put a scaled cell on a w x h canvas: anchor column ax -> centre, baseline row -> foot row"""
	canvas = np.zeros((h, w, 4), np.uint8)
	dx = w // 2 - int(round(ax))
	dy = foot + 1 - int(round(base))
	if snap:
		b = bbox(scaled)
		if b:
			dy = foot + 1 - b[3]  # soles on the foot row: planted, never floating
	ys, xs = np.where(scaled[..., 3] > 0)
	ty, tx = ys + dy, xs + dx
	ok = (ty >= 0) & (ty < h) & (tx >= 0) & (tx < w)
	canvas[ty[ok], tx[ok]] = scaled[ys[ok], xs[ok]]
	return canvas


def head_x(rgba):
	b = bbox(rgba)
	band = rgba[b[1]:b[1] + max(4, (b[3] - b[1]) // 5), :, 3] > 0
	ys, xs = np.where(band)
	return float(np.median(xs))


def head_box(img, frac=0.42):
	op = img[..., 3] > 0
	rows = np.where(op.any(axis=1))[0]
	top, h = int(rows[0]), int(rows[-1] - rows[0] + 1)
	size = max(8, round(h * frac))
	ys, xs = np.where(op[top + round(h * 0.1):top + round(h * 0.36)])
	mid = float(np.median(xs)) if len(xs) else img.shape[1] / 2
	x = int(round(mid - size / 2))
	return (max(0, min(img.shape[1] - size, x)), max(0, top - 1), size)


def build(path):
	rows = cells(path)
	idle = rows[0]
	h = float(np.median([bbox(c)[3] - bbox(c)[1] for c in idle]))
	base = float(np.median([bbox(c)[3] for c in idle]))
	ax = float(np.median([head_x(c) for c in idle]))
	s = GAME_H / h
	raw = []
	for name, (r, c0, n, fps, loop, ground) in ANIMS.items():
		for k in range(n):
			sc = scale_rgba(rows[r][c0 + k], s)
			snap = ground == "all" or k in ground
			a = head_x(sc) if name == "idle" else ax * s  # idle: lock the head so the stance never drifts
			raw.append(place(sc, a, base * s, FW, FH, FOOT, snap))
	frames = palettize(raw, 20)
	anims, i = {}, 0
	for name, (r, c0, n, fps, loop, ground) in ANIMS.items():
		anims[name] = (fps, loop, list(range(i + 1, i + n + 1)))
		i += n
	show = []
	for k in SHOW_PICK:
		sc = scale_rgba(idle[k], 1, sharpen=70)
		show.append(place(sc, head_x(sc), base, SW, SH, SFOOT, True))
	show = palettize(show, 40)
	return [Image.fromarray(f, "RGBA") for f in frames], anims, [Image.fromarray(f, "RGBA") for f in show]


def main():
	names = sorted(f for f in os.listdir(SRC) if f.endswith((".webp", ".png")))
	fighters = []
	for f in names:
		frames, anims, show = build(os.path.join(SRC, f))
		fighters.append((f.rsplit(".", 1)[0], frames, anims, head_box(np.asarray(frames[0])), show, head_box(np.asarray(show[0]))))
		print(f, len(frames), "frames")
	for old in os.listdir(OUT):
		if old.startswith("fighters_") and old.endswith(".png") and old[9:-4].isdigit():
			os.remove(os.path.join(OUT, old))
	sheets, placed = [], {}
	for i in range(0, len(fighters), PER_SHEET):
		block = []
		for name, frames, *_ in fighters[i:i + PER_SHEET]:
			placed[name] = (len(sheets) + 1, len(block), len(frames))
			block += frames + [fr.transpose(Image.FLIP_LEFT_RIGHT) for fr in frames]
		rows = math.ceil(len(block) / COLS)
		assert rows * FH <= 1024 and COLS * FW <= 1024, (rows, len(block))
		im = Image.new("RGBA", (COLS * FW, rows * FH))
		for j, fr in enumerate(block):
			im.alpha_composite(fr, ((j % COLS) * FW, (j // COLS) * FH))
		im.save(os.path.join(OUT, "fighters_%d.png" % (len(sheets) + 1)))
		sheets.append(len(block))
	allshow = [fr for f in fighters for fr in f[4]]
	srows = math.ceil(len(allshow) / SCOLS)
	assert srows * SH <= 1024 and SCOLS * SW <= 1024
	sim = Image.new("RGBA", (SCOLS * SW, srows * SH))
	for j, fr in enumerate(allshow):
		sim.alpha_composite(fr, ((j % SCOLS) * SW, (j // SCOLS) * SH))
	sim.save(os.path.join(OUT, "showcase.png"))
	L = ["--[[ GENERATED by tools/duel_fighters.py from the user's own animation sheets: do not edit by hand.",
		"\tSheets: assets/duels/fighters_N.png, FrameW x FrameH frames, Cols per row.",
		"\tFighters[n] = { Sheet, Start (0-based slot), Count; slot Start + Count + i is frame i mirrored (facing left),",
		"\tHead = head square inside a game frame, Anims = { name -> { Fps, Loop, Frames, Impact? } },",
		"\tShow = { Start (0-based cell in showcase.png), Head = head square inside a showcase cell } }.",
		"\tidle walk walkback jump fall land are in use now; attack block dodge hurt knockback victory defeat are",
		"\tdrawn and wait for combat (phases B-E). Impact = the attack frame where the hit lands. ]]",
		"return {",
		"\tFrameW = %d," % FW, "\tFrameH = %d," % FH, "\tCols = %d," % COLS, "\tSheets = %d," % len(sheets),
		"\tFootY = %d, -- the floor line under the soles" % FOOT,
		"\tShowcase = { W = %d, H = %d, Cols = %d, Frames = %d, Fps = %d }," % (SW, SH, SCOLS, len(SHOW_PICK), SHOW_FPS),
		"\tFighters = {"]
	for k, (name, frames, anims, head, show, shead) in enumerate(fighters):
		sh, start, count = placed[name]
		L.append("\t\t{ -- %s" % name)
		L.append("\t\t\tSheet = %d, Start = %d, Count = %d," % (sh, start, count))
		L.append("\t\t\tHead = { X = %d, Y = %d, Size = %d }," % head)
		L.append("\t\t\tShow = { Start = %d, Head = { X = %d, Y = %d, Size = %d } }," % ((k * len(SHOW_PICK),) + shead))
		L.append("\t\t\tAnims = {")
		for nm, (fps, loop, idx) in anims.items():
			extra = (", Impact = %d" % IMPACT[nm]) if nm in IMPACT else ""
			L.append("\t\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s }%s }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx)), extra))
			if nm == "walk":
				L.append("\t\t\t\twalkback = { Fps = 10, Loop = true, Frames = { %s } }," % ", ".join(map(str, reversed(idx))))
		L.append("\t\t\t},")
		L.append("\t\t},")
	L += ["\t},", "}", ""]
	with open(LUA, "w") as fh:
		fh.write("\n".join(L))
	# previews
	strip = Image.new("RGBA", (FW * len(fighters), FH), (236, 233, 223, 255))
	for i, f in enumerate(fighters):
		strip.alpha_composite(f[1][0], (i * FW, 0))
	strip.resize((strip.width * 2, FH * 2), Image.NEAREST).save(os.path.join(OUT, "fighters_lineup.png"))
	_, frames, anims, *_ = fighters[0]
	gif = []
	for nm, reps in (("idle", 2), ("walk", 2), ("jump", 1), ("fall", 2), ("land", 1), ("attack", 1), ("block", 1),
					("dodge", 1), ("hurt", 1), ("knockback", 1), ("victory", 1), ("defeat", 1)):
		fps, loop, idx = anims[nm]
		for _ in range(reps):
			for i in idx:
				bg = Image.new("RGBA", (FW, FH), (236, 233, 223, 255))
				bg.alpha_composite(frames[i - 1])
				gif.append((bg.resize((FW * 4, FH * 4), Image.NEAREST).convert("RGB"), int(1000 / fps)))
	gif[0][0].save(os.path.join(OUT, "fighter_1.gif"), save_all=True, append_images=[g for g, _ in gif[1:]],
					duration=[d for _, d in gif], loop=0)
	print("sheets", sheets, "showcase", sim.size)


if __name__ == "__main__":
	main()
