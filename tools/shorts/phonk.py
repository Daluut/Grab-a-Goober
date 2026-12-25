"""The tunes of the EDIT_* videos: 8-bit phonk, original, written here as notes. A bell line on two square waves, a bass
that slides and growls, a hard kick, claps. Nothing is sampled or copied.
	song(name, beats, drop, end) -> stereo; half a beat of silence just before `drop`
"""
import numpy as np

import chip
from chip import SR, crush, cutoff, hz, noise, shape, step, tri

# bell = sixteen 8ths over two bars, twice (scale steps, "-" = rest); bass = where in the bar the bass hits (8ths) and its step
SONGS = {
	"puppet": dict(root=54, bell=("7 - 7 9 - 8 7 - 11 - 9 8 - 7 5 -", "7 - 7 9 - 8 7 - 12 - 11 9 - 8 6 -"), bass=((0, 0), (3, 0), (6, 1), (8, 0), (11, -2), (14, -1))),
	"gate": dict(root=50, bell=("7 7 - 7 10 - 9 - 7 7 - 7 6 - 4 -", "7 7 - 7 10 - 11 - 12 - 11 - 9 - 8 -"), bass=((0, 0), (2, 0), (6, 0), (8, 3), (10, 3), (14, 1))),
	"shadow": dict(root=52, bell=("11 - 9 - 7 - 9 7 - 7 11 - 9 - 8 -", "11 - 9 - 7 - 9 7 - 12 - 11 9 - 6 -"), bass=((0, 0), (3, 0), (5, 0), (8, -2), (11, -2), (13, -1))),
	"frost": dict(root=57, bell=("14 - - 11 - - 9 - 11 - - 9 - 8 7 -", "14 - - 11 - - 9 - 12 - 11 - 9 - 8 -"), bass=((0, 0), (4, 0), (7, 2), (8, 1), (12, 1), (15, -1))),
	"roster": dict(root=53, bell=("7 9 - 7 11 - 7 9 - 7 12 - 11 - 9 8", "7 9 - 7 11 - 7 9 - 14 - 12 11 - 9 8"), bass=((0, 0), (3, 0), (6, 0), (8, 5), (11, 5), (14, 6))),
}


def bell(f, d=0.3):
	t = np.arange(int(SR * d)) / SR
	a = np.sign(np.sin(2 * np.pi * f * t)) + 0.8 * np.sign(np.sin(2 * np.pi * f * 1.483 * t))
	return shape(cutoff(crush(a * np.exp(-t * 13), 22050, 5), 500, "high"), 0.001, 0.02) * 0.6


def growl(f, d):
	t = np.arange(int(SR * d)) / SR
	p = 2 * np.pi * np.cumsum(f * 2 ** (0.9 * np.exp(-t * 22))) / SR
	return shape(crush(np.tanh(3.2 * np.sin(p) + 0.5 * np.sin(2 * p)), 11025, 5), 0.002, 0.05, 0.25)


def song(name, length, drop, end):
	if name not in SONGS:
		return chip_song(name, length, drop, end)
	s, B = SONGS[name], chip.BEAT
	n = int(length * B * SR)
	out = np.zeros((2, n + SR * 2))

	def put(beat, x, vol, pan=0.0):
		i = int(round(beat * B * SR))
		if 0 <= i < n:
			x = x[:out.shape[1] - i]
			out[0, i:i + len(x)] += x * vol * (1 - max(0, pan))
			out[1, i:i + len(x)] += x * vol * (1 + min(0, pan))

	kick = np.tanh(2.2 * shape(tri(46, 0.24, 30), 0.001, 0.08, 1e-2))
	clap = crush(np.concatenate([noise(0.012, 20000, 60), noise(0.012, 20000, 60), noise(0.17, 20000, 20)]), 22050, 5)
	hat = cutoff(noise(0.035, 48000, 95), 7000, "high")
	crash = cutoff(noise(1.4, 32000, 3.2), 2500, "high")
	for i in range(int(length * 4)):
		b = i / 4
		if b >= end:
			break
		since = b - drop
		e8, bar2 = int(np.floor(since * 2)) % 16, int(since // 8) % 2
		note = s["bell"][bar2].split()[e8] if i % 2 == 0 else "-"
		if since < 0:  # the build-up: the bell alone, far away, then a roll, then nothing
			if since >= -0.5:
				continue
			k = 0.35 + 0.4 * b / max(1, drop)
			if note != "-":
				put(b, cutoff(bell(hz(step(s["root"], int(note)) + 12)), 2600), 0.36 * k)
			if i % 8 == 0:
				put(b, growl(hz(s["root"] - 24), B * 1.8), 0.28 * k)
			if since >= -4 and (i % 2 == 0 or since >= -2):
				put(b, clap, 0.08 + 0.2 * (since + 4) / 4)
			continue
		if since % 16 == 0:
			put(b, crash, 0.28)
		if note != "-":
			f = hz(step(s["root"], int(note)) + 12)
			put(b, bell(f), 0.34, -0.15)
			put(b + 0.75, bell(f), 0.09, 0.6)
			if since >= 16:  # second time round, an octave above joins in
				put(b, bell(f * 2, 0.2), 0.1, 0.4)
		if i % 2 == 0:
			for at, st in s["bass"]:
				if at == e8:
					put(b, growl(hz(step(s["root"], st) - 24), B * 0.95), 0.5)
		if i % 4 == 0:
			put(b, kick, 0.75)
		if i % 8 == 4:
			put(b, clap, 0.5)
		put(b, hat, 0.16 if i % 4 == 2 else 0.08, 0.3 if i % 2 else -0.2)
	return out[:, :n]


chip_song = chip.song
chip.song = song
