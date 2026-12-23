"""Sound effects for the cinematic trailer (tools/cinematic_trailer.py): every slam, blow, cut and whip pan gets its own.

No music: the owner puts a song under it. Booms, whooshes, blades and risers are made here from sine waves and noise;
each fighter's blows also use that fighter's sound from the game (assets/duels/audio/sfx, made by tools/duel_audio.py).
Nothing is sampled or copied from anywhere else. The picture is copied over untouched.
Run:  python tools/trailer_sound.py wide|tall [--bpm 140]     (the same --bpm the video was made with)
Out:  videos/out/pixel_clash_cinematic_<size>_sfx.mp4 and the sound alone as _sfx.wav
"""
import argparse
import functools
import os
import subprocess
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, istft, sosfilt, stft

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 48000
rng = np.random.default_rng(7)


def ts(d):
    return np.arange(int(SR * d)) / SR


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def cutoff(x, f, kind="low"):
    return sosfilt(butter(2, f, kind, fs=SR, output="sos"), x)


# ---------------------------------------------------------------- the sounds
def whoosh(d, f0, f1, top=0.7, width=0.55):
    """air: noise whose pitch glides f0 -> f1, loudest at `top` of its length"""
    n = int(SR * d)
    f, t, z = stft(rng.normal(size=n + 2048), SR, nperseg=1024)
    k = np.clip(t / d, 0, 1)
    c = np.log(f0) + (np.log(f1) - np.log(f0)) * k
    z *= np.exp(-((np.log(f[:, None] + 1) - c[None]) / width) ** 2)
    x = istft(z, SR, nperseg=1024)[1][:n]
    p = np.linspace(0, 1, n)
    e = np.where(p < top, (p / top) ** 2.2, ((1 - p) / (1 - top)) ** 1.6)
    return norm(norm(x) * e)


def boom(d=1.2, f0=150, f1=38, drive=2.2):
    t = ts(d)
    f = f1 + (f0 - f1) * np.exp(-t * 22)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6.5 / d)
    x[-480:] *= np.linspace(1, 0, 480)
    return norm(np.tanh(x * drive))


def crack(d=0.16, low=900, decay=34):
    t = ts(d)
    return norm(cutoff(rng.normal(size=t.size), low, "high") * np.exp(-t * decay))


def thump(f=190, d=0.22):
    t = ts(d)
    return norm(np.sin(2 * np.pi * np.cumsum(f * (0.45 + 0.55 * np.exp(-t * 30))) / SR) * np.exp(-t * 17))


def steel(d=1.3, base=1180, decay=4.5):
    """a blade ringing: partials that do not line up, the high ones die first"""
    t = ts(d)
    x = sum(np.sin(2 * np.pi * base * r * (1 + 0.0015 * i) * t + i) * np.exp(-t * decay * (0.7 + 0.35 * i)) / (1 + 0.35 * i)
            for i, r in enumerate((1, 1.51, 2.27, 2.76, 3.93, 5.4, 6.8)))
    x[:int(SR * 0.03)] += 2.2 * rng.normal(size=int(SR * 0.03)) * np.linspace(1, 0, int(SR * 0.03))
    return norm(cutoff(x, 500, "high"))


def riser(d, stop=0.0):
    """rises to a sudden end"""
    t = ts(d)
    k = t / d
    f = 90 * 2 ** (3 * k ** 1.6)
    tone = sum(np.sign(np.sin(2 * np.pi * np.cumsum(f * m) / SR)) for m in (1, 1.007, 1.5))
    x = 0.35 * norm(cutoff(tone, 2600)) + 0.8 * whoosh(d, 300, 7000, 0.985, 0.8)
    return norm(x * k ** 1.7 * (1 + 0.35 * np.sin(2 * np.pi * np.cumsum(4 + 20 * k ** 2) / SR)))


def blip(f, d=0.09):
    t = ts(d)
    return norm(cutoff(np.sign(np.sin(2 * np.pi * f * t)), 5200) * np.exp(-t * 32))


@functools.lru_cache(None)
def game(name, folder="sfx", rate=1.0):
    """a sound of the game's own; rate < 1 = slower and deeper"""
    p = os.path.join(ROOT, "assets", "duels", "audio", folder, name + ".ogg")
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(int(SR / rate)), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return norm(cutoff(np.frombuffer(raw, "<f4").astype(float), 9000))


# ---------------------------------------------------------------- the desk
class Desk:
    def __init__(self, length, speed):
        self.speed, self.n = speed, int(length * SR)
        self.dry, self.wet = np.zeros((2, self.n)), np.zeros((2, self.n))
        self.marks = []

    def put(self, at, x, vol=0.5, pan=0.0, room=0.15, end=False):
        """at = seconds at 120 bpm; end: the sound finishes there instead of starting there"""
        i = int(at / self.speed * SR) - (len(x) if end else 0)
        if i < 0:
            x, i = x[-i:], 0
        x = x[:max(0, self.n - i)]
        for c, g in enumerate((np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4))):
            self.dry[c, i:i + len(x)] += x * vol * g * 1.3
            self.wet[c, i:i + len(x)] += x * vol * g * room

    def slam(self, at, big=1.0, pan=0.0, pitch=1.0):
        """words or a picture landing"""
        self.marks.append(at)
        self.put(at, whoosh(0.24, 500, 3800, 0.93), 0.26 * big, pan, end=True)
        self.put(at, boom(0.55 + 0.7 * big, 170 * pitch, 42 * pitch), 0.62 * big, 0, 0.12)
        self.put(at, thump(230 * pitch), 0.45 * big, pan)
        self.put(at, crack(0.14, 1400), 0.3 * big, pan, 0.4)

    def blow(self, at, big=1.0, pan=0.0):
        self.marks.append(at)
        self.put(at, crack(0.1 + 0.1 * big, 700, 40 - 12 * big), 0.42 * big, pan, 0.25)
        self.put(at, thump(260 - 70 * big, 0.2 + 0.1 * big), 0.6 * big, pan)
        self.put(at, game("hit_heavy", rate=0.85), 0.22 * big, pan)
        if big > 1:
            self.put(at, boom(1.0, 150, 40), 0.6 * big, 0, 0.2)

    def finish(self):
        t = ts(1.5)
        out = self.dry
        for c in range(2):  # the room: noise that dies away, a little different left and right
            ir = cutoff(cutoff(rng.normal(size=t.size), 5200), 220, "high") * np.exp(-t * 4.6)
            out[c] += 0.9 * fftconvolve(self.wet[c], ir / np.sqrt((ir ** 2).sum()))[:self.n]
        for c in range(2):  # phones have no deep bass and the song needs the room: less of it, more air and steel
            low = cutoff(out[c], 110)
            out[c] = cutoff(out[c] - 0.62 * low, 32, "high") + 0.7 * cutoff(out[c], 1100, "high")
        out = np.tanh(out * 1.05)
        return out * 0.7 / np.abs(out).max()


# each fighter's blows: (sound, how deep), small ones and the big one
VOICE = {
    "kodi": (("claw", 1.0), ("ice", 0.7)), "volt": (("zap", 1.0), ("beam", 0.7)), "ganto": (("palm", 0.9), ("bell", 0.6)),
    "nyx": (("zap", 0.75), ("beam", 0.55)), "rime": (("blade", 0.9), ("ice", 0.85)), "tink": (("piston", 0.9), ("quake", 0.8)),
    "kage": (("blade", 1.0), ("cleave", 0.8)),
}
ORDER = ["kodi", "volt", "ganto", "nyx", "rime", "tink", "kage"]


def strike(d, at, who, big, pan=0.0):
    small, large = VOICE[who]
    d.blow(at, 1.25 if big else 0.75, pan)
    name, rate = large if big else small
    d.put(at, game(name, rate=rate), 0.42 if big else 0.36, pan, 0.4)
    if who in ("rime", "kage"):
        d.put(at, steel(1.0 if big else 0.4, 1500 if who == "rime" else 1150, 6 if big else 11), 0.3 if big else 0.2, -pan, 0.4)
    if who == "tink":
        d.put(at, steel(0.35, 620, 13), 0.24, pan, 0.3)


def score(d, wide):
    # 0 - 3  the stand-off and the clash
    amb = game("amb_LanternShrine", "ambience")[:SR * 3].copy()
    amb *= np.interp(np.arange(len(amb)) / SR, [0, 0.4, 1.8, 2.0], [0, 1, 1, 0])
    d.put(0, amb, 0.3)
    d.put(0.15, boom(1.6, 60, 44, 1.2), 0.34, 0, 0.3)
    d.put(0.7, steel(1.1, 1900, 5), 0.07, -0.5, 0.8)
    d.put(1.0, steel(1.1, 2300, 5), 0.07, 0.5, 0.8)
    for i in range(7):
        d.put(1.46 + i * 0.075, thump(120 + 8 * i, 0.09), 0.2 + 0.03 * i, -0.5 if i % 2 else 0.5)
    d.put(2.0, whoosh(0.55, 250, 3200, 0.97, 0.7), 0.5, end=True)
    d.blow(2.0, 1.5)
    d.put(2.0, steel(1.8, 1180, 3), 0.5, -0.3, 0.6)
    d.put(2.02, steel(1.6, 1730, 3.4), 0.34, 0.4, 0.6)
    # 3 - 8  the eyes, each a little higher, then nothing
    for i in range(7):
        side = 0.7 if i % 2 else -0.7
        d.slam(3 + i * 0.5, 0.72 + 0.03 * i, side, 1 + 0.07 * i)
    d.put(7.5, riser(1.5), 0.62, end=True)
    d.put(7.5, whoosh(0.13, 5000, 400, 0.1), 0.22, 0, 0)
    # 8 - 10  the drop
    d.slam(8.0, 1.5)
    d.put(8.0, boom(2.0, 120, 33, 3), 0.75, 0, 0.25)
    d.put(8.1, crack(0.7, 2500, 7), 0.28, 0, 0.6)
    d.put(8.1, steel(1.7, 880, 3), 0.26, 0.2, 0.6)
    # 10 - 24  the fighters
    for i, who in enumerate(ORDER):
        t = 10 + 2 * i
        side = 0.35 if i % 2 else -0.35
        d.slam(t, 0.95)
        d.put(t + 0.08, whoosh(0.16, 1200, 4200, 0.5), 0.2, -0.6)
        d.put(t, game(VOICE[who][1][0], rate=VOICE[who][1][1]), 0.22, side, 0.5)
        d.put(t + 0.6, whoosh(0.24, 700, 5000, 0.6), 0.34, side, end=True)
        d.put(t + 0.96, whoosh(0.2, 600, 2600, 0.8), 0.2, -side, end=True)
        strike(d, t + 1.0, who, False, -0.2)
        strike(d, t + 1.25, who, False, 0.2)
        strike(d, t + 1.5, who, True)
        d.put(t + 1.55, whoosh(0.4, 2400, 500, 0.12), 0.2, 0.7, 0.3)
    # 24 - 29  arenas and everybody
    for i in range(8):
        d.marks.append(24 + i * 0.25)
        d.put(24 + i * 0.25, thump(150 + 14 * i), 0.5)
        d.put(24 + i * 0.25, crack(0.07, 1800, 60), 0.26)
        d.put(24 + i * 0.25, whoosh(0.22, 3800, 900, 0.1), 0.26, 0.7 if i % 2 else -0.7, 0.3)
    d.slam(26.0, 1.2)
    for i in range(18):
        d.put(26.5 + i * 0.0625, blip(330 * 2 ** ([0, 3, 5, 7, 10][i % 5] / 12 + i // 5)), 0.15, (i % 6 - 2.5) / 4, 0.25)
        d.put(26.5 + i * 0.0625, thump(210, 0.06), 0.22, (i % 6 - 2.5) / 4)
    d.put(28.0, whoosh(0.4, 400, 5000, 0.97), 0.3, end=True)
    d.slam(28.0, 1.25)
    # 29 - 31  the modes
    for i, who in enumerate(("volt", "rime", "kage", "tink")):
        d.slam(29 + i * 0.5, 0.95, 0, 1 + 0.06 * i)
        strike(d, 29.05 + i * 0.5, who, False, 0.3)
        strike(d, 29.30 + i * 0.5, who, False, -0.3)
    # 31 - 32.75  the ultimates
    for i, who in enumerate(ORDER):
        d.slam(31 + i * 0.25, 0.8, 0.4 if i % 2 else -0.4, 1 + 0.08 * i)
        d.put(31 + i * 0.25, game(VOICE[who][1][0], rate=VOICE[who][1][1])[:int(SR * 0.3)], 0.26, 0, 0.3)
    d.put(32.75, riser(1.75), 0.34, end=True)
    # 32.75 - 35  one cut, a held breath, K.O.
    d.put(32.75, boom(0.5, 70, 46, 1.2), 0.3)
    d.put(33.25, whoosh(0.32, 400, 6500, 0.97), 0.5, end=True)
    d.marks.append(33.25)
    d.put(33.25, crack(0.12, 3000, 40), 0.5, 0, 0.6)
    d.put(33.25, steel(1.5, 1420, 3.2), 0.52, 0.3, 0.8)
    d.put(33.95, thump(90, 0.3), 0.4, -0.5, 0.3)
    d.slam(34.0, 1.4)
    d.put(34.0, game("ko", rate=0.8), 0.3, 0, 0.4)
    # 35 -  the name and the day
    d.put(35.0, whoosh(0.35, 300, 4200, 0.97), 0.34, end=True)
    d.slam(35.0, 1.15)
    d.put(35.02, steel(1.2, 880, 4), 0.18, 0, 0.6)
    d.put(36.0, whoosh(0.45, 300, 5500, 0.97), 0.4, end=True)
    d.slam(36.0, 1.5)
    d.put(36.0, boom(2.2, 110, 34, 3), 0.7, 0, 0.25)
    d.slam(37.0, 0.95, 0, 1.1)
    if wide:
        d.put(38.0, whoosh(0.4, 500, 4800, 0.95), 0.34, -0.6, end=True)
        d.slam(38.0, 1.1)
        d.put(38.06, steel(1.6, 1300, 3.4), 0.34, -0.4, 0.6)
        d.put(38.09, steel(1.6, 1870, 3.6), 0.24, 0.4, 0.6)
        for i, f in enumerate((659, 988, 1319)):
            d.put(38.25 + i * 0.125, blip(f, 0.25), 0.12, 0, 0.5)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("size", choices=("wide", "tall"))
    p.add_argument("--bpm", type=float, default=120)
    o = p.parse_args()
    base = os.path.join(ROOT, "videos", "out", f"pixel_clash_cinematic_{o.size}")
    length = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", base + ".mp4"], capture_output=True, text=True, check=True).stdout)
    d = Desk(length, o.bpm / 120)
    score(d, o.size == "wide")
    x = d.finish()
    fade = int(SR * 0.3)
    x[:, -fade:] *= np.linspace(1, 0, fade)
    with wave.open(base + "_sfx.wav", "wb") as w:
        w.setparams((2, 2, SR, 0, "NONE", ""))
        w.writeframes((x.T * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", base + ".mp4", "-i", base + "_sfx.wav", "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k",
                    "-t", str(length), "-movflags", "+faststart", base + "_sfx.mp4"], check=True)
    # does every slam and blow really start on its picture?
    m = np.abs(x).max(0)
    off = []
    for at in d.marks:
        i = int(at / d.speed * SR)
        a, b = np.sqrt((m[max(0, i - 960):max(1, i - 48)] ** 2).mean()), np.sqrt((m[i:i + 960] ** 2).mean())
        off.append((b / (a + 1e-6), at))
    weak = [f"{at:g}" for r, at in off if r < 1.15]
    print(base + "_sfx.mp4", f"{length:g} s, {len(off)} hits, {len(weak)} not louder than the moment before", weak)


if __name__ == "__main__":
    main()
