"""PIXEL CLASH: turn the extra ultimate artwork (one picture holding several poses side by side, on a clear
background, drawn bigger than the game's pixels) into the game's 128 x 128 strips.

Sources live in assets/duels/source/v2/<NN_name>/ult_raw/<anim>.png (one file per animation, poses left to right).
For every pose this tool
  1. cuts it out (columns of clear background separate the poses)
  2. scales the whole picture by ONE factor per file, worked out so the first pose stands as tall as the
     fighter's idle (so the new frames match the old ones pixel for pixel in size)
  3. snaps every pixel onto the fighter's existing palette (the colours of its drawn strips), so the outlines
     and shading match the rest of the fighter, and hard-edges the alpha
  4. puts the soles on row FOOT and the middle of the body's mass on column CENTER (duel_frames.py rules)
and writes assets/duels/source/v2/<NN_name>/<anim>.png. The wings effect (no soles) goes through `effect()`:
  frames bottom-aligned on one baseline, centred, written to assets/duels/v2/fx/<name>.png.

Run:  python tools/ult_art.py
"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import duel_fighters_v2 as V  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "assets", "duels", "source", "v2")
FX = os.path.join(ROOT, "assets", "duels", "v2", "fx")
FW, FH, FOOT, CENTER = V.FW, V.FH, V.FOOT, V.CENTER

# fighter folder -> { anim: first-pose-is-standing? } (the scale comes from the first pose vs the idle)
JOBS = {
	"02_volt": ["ult_power"],  # braced, then charged with lightning (the ultimate's wind-up)
	"01_kodi": ["ult_claws"],  # feral stance, then the double-claw swipe
	"10_lin": ["ult_palm"],  # palm drawn back, the palm strike, recovery
}


def poses(img, gap=14, min_w=20):
	"""Split a picture into its poses: runs of columns that hold something, small gaps merged."""
	a = img.getchannel("A")
	w, h = img.size
	px = a.load()
	cols = [any(px[x, y] > 20 for y in range(h)) for x in range(w)]
	runs, x = [], 0
	while x < w:
		if cols[x]:
			s = x
			while x < w and cols[x]:
				x += 1
			runs.append([s, x])
		x += 1
	merged = []
	for r in runs:
		if merged and r[0] - merged[-1][1] < gap:
			merged[-1][1] = r[1]
		else:
			merged.append(r)
	out = []
	for s, e in merged:
		if e - s >= min_w:
			c = img.crop((s, 0, e, h))
			out.append(c.crop(c.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()))
	return out


def palette_of(folder):
	"""Every colour the fighter's drawn strips use (opaque pixels only)."""
	seen = {}
	for f in os.listdir(folder):
		if f.endswith(".png") and not f.startswith("ult_"):  # (its own drawn strips, not these)
			im = Image.open(os.path.join(folder, f)).convert("RGBA")
			for r, g, b, a in im.get_flattened_data():
				if a == 255:
					seen[(r, g, b)] = seen.get((r, g, b), 0) + 1
	return [c for c, n in sorted(seen.items(), key=lambda kv: -kv[1]) if n >= 4][:48]


def snap(img, pal):
	cache = {}
	out = Image.new("RGBA", img.size)
	src, dst = img.load(), out.load()
	w, h = img.size
	for y in range(h):
		for x in range(w):
			r, g, b, a = src[x, y]
			if a < 128:
				continue
			k = (r >> 2, g >> 2, b >> 2)
			c = cache.get(k)
			if c is None:
				c = min(pal, key=lambda p: (p[0] - r) ** 2 * 3 + (p[1] - g) ** 2 * 4 + (p[2] - b) ** 2 * 2)
				cache[k] = c
			dst[x, y] = c + (255,)
	return out


def idle_height(folder):
	im = Image.open(os.path.join(folder, "idleA.png")).convert("RGBA").crop((0, 0, FW, FH))
	b = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
	return b[3] - b[1]


def place(cut):
	box = cut.getbbox()
	x0, y0, x1, y1 = box
	xs = sorted(x for y in range(y0, y1) for x in range(x0, x1) if cut.getpixel((x, y))[3] == 255)
	mid = xs[len(xs) // 2]
	frame = Image.new("RGBA", (FW, FH))
	crop = cut.crop(box)
	left = max(0, min(FW - crop.width, CENTER - (mid - x0)))
	frame.paste(crop, (left, FOOT + 1 - crop.height))
	return frame


def fighter(folder_name, anim):
	folder = os.path.join(SRC, folder_name)
	raw = Image.open(os.path.join(folder, "ult_raw", anim + ".png")).convert("RGBA")
	ps = poses(raw)
	scale = idle_height(folder) / ps[0].height
	pal = palette_of(folder)
	frames = []
	for p in ps:
		w, h = max(1, round(p.width * scale)), max(1, round(p.height * scale))
		small = p.resize((w, h), Image.BOX)
		if w > FW:
			raise ValueError(f"{folder_name}/{anim}: a pose is {w} px wide after scaling, more than a frame")
		if h > FOOT + 1:  # only an effect (Volt's lightning) rises above the frame: trim its tip, never the body
			small = small.crop((0, h - FOOT - 1, w, h))
		frames.append(place(snap(small, pal)))
	strip = Image.new("RGBA", (FW * len(frames), FH))
	for i, f in enumerate(frames):
		strip.paste(f, (i * FW, 0))
	strip.save(os.path.join(folder, anim + ".png"))
	print(f"{folder_name}/{anim}.png  {len(frames)} frame(s), scale {scale:.3f}")


def effect(src_path, out_name, width):
	"""A sole-less effect (the wings): one scale so the widest pose is `width` px; frames share a baseline."""
	raw = Image.open(src_path).convert("RGBA")
	ps = poses(raw)
	scale = width / max(p.width for p in ps)
	smalls = [p.resize((max(1, round(p.width * scale)), max(1, round(p.height * scale))), Image.BOX) for p in ps]
	frames = []
	for s in smalls:
		a = s.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
		s.putalpha(a)
		f = Image.new("RGBA", (FW, FH))
		f.paste(s, ((FW - s.width) // 2, (FH - s.height) // 2), s)
		frames.append(f)
	strip = Image.new("RGBA", (FW * len(frames), FH))
	for i, f in enumerate(frames):
		strip.paste(f, (i * FW, 0))
	os.makedirs(FX, exist_ok=True)
	strip.save(os.path.join(FX, out_name + ".png"))
	print(f"fx/{out_name}.png  {len(frames)} frame(s), scale {scale:.3f}")


if __name__ == "__main__":
	for f, anims in JOBS.items():
		for a in anims:
			fighter(f, a)
	effect(os.path.join(SRC, "12_aurel", "ult_raw", "wings.png"), "aurel_wings", 124)
