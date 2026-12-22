"""PIXEL CLASH stage ambience: a quiet, seamless background loop per stage -> assets/duels/audio/ambience/amb_<MapId>.ogg
Made here from noise and simple tones (nothing sampled or copied): wind, rain on rooftops, night insects, fire
crackle, a forge's hum and clinks, cave drips, flags snapping, far war drums. Each loop is LOOP seconds and its tail is
crossfaded into its head, so it repeats without a seam. Seeded per stage: running it again writes the same files.
Run: python tools/stage_ambience.py [MapId ...]
Upload each .ogg and paste the id into the map's `Ambience` field in duels/shared/Maps/<MapId>.lua (0 = no ambience).
DuelMusic plays it under the music during a match, at the SOUND EFFECTS volume."""
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 22050
LOOP = 16.0
N = int(SR * LOOP)
T = np.arange(N) / SR


def lowpass(x, a):
    """one-pole low-pass, a = 0..1 (smaller = darker)"""
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def lp(x, a):  # vectorised enough for 16 s: run the filter in numpy via lfilter-like recursion
    try:
        from scipy.signal import lfilter
        return lfilter([a], [1, -(1 - a)], x)
    except ImportError:
        return lowpass(x, a)


def noise(r):
    return r.standard_normal(N)


def lfo(r, rate, depth=1.0):
    ph = r.random() * 6.28
    return 1 - depth / 2 + depth / 2 * np.sin(2 * np.pi * rate * T + ph)


def wind(r, strength=1.0):
    n = noise(r)
    dark, bright = lp(n, 0.01), lp(n, 0.05)
    blend = lfo(r, 1 / 8.0)
    w = dark * 4 * blend + bright * (1 - blend) * 1.4
    return w * lfo(r, 1 / 5.3, 0.8) * lfo(r, 1 / 2.1, 0.3) * strength


def rain(r, density=1.0):
    n = noise(r)
    hiss = (n - lp(n, 0.35)) * 0.25
    drops = np.zeros(N)
    for _ in range(int(900 * density)):
        at = r.integers(0, N - 400)
        k = np.arange(400)
        drops[at:at + 400] += r.uniform(0.1, 0.6) * np.exp(-k / r.uniform(20, 60)) * r.standard_normal(400)
    return hiss + lp(drops, 0.5) * 0.6


def insects(r, pitch=4300, rate=1.0):
    out = np.zeros(N)
    t = 0.2
    while t < LOOP - 1:
        f = pitch * r.uniform(0.96, 1.04)
        for p in range(3):  # a chirp: three quick pulses
            at = int((t + p * 0.045) * SR)
            k = np.arange(int(0.03 * SR))
            out[at:at + len(k)] += np.sin(2 * np.pi * f * k / SR) * np.sin(np.pi * k / len(k)) * 0.12
        t += r.uniform(0.35, 1.1) / rate
    return out


def crackle(r, amount=1.0):
    out = lp(noise(r), 0.006) * 3  # the low roar of the flames
    for _ in range(int(260 * amount)):
        at = r.integers(0, N - 300)
        k = np.arange(300)
        out[at:at + 300] += r.choice([0.15, 0.3, 0.8], p=[0.6, 0.3, 0.1]) * np.exp(-k / r.uniform(4, 25)) * r.standard_normal(300)
    return out


def chimes(r, count=5):
    out = np.zeros(N)
    for _ in range(count):
        at, f = r.integers(0, N - SR * 2), r.choice([1568, 1760, 2093, 2349])
        k = np.arange(SR * 2)
        out[at:at + len(k)] += (np.sin(2 * np.pi * f * k / SR) + 0.3 * np.sin(2 * np.pi * f * 2.76 * k / SR)) * np.exp(-k / (SR * 0.5)) * 0.15
    return out


def hum(base, level=0.2):
    return sum(np.sin(2 * np.pi * base * h * T) / h for h in (1, 2, 3)) * level


def clinks(r, count=6):
    out = np.zeros(N)
    for _ in range(count):
        at = r.integers(0, N - SR)
        k = np.arange(SR)
        out[at:at + len(k)] += sum(np.sin(2 * np.pi * f * k / SR) for f in (1170, 2690, 4120)) * np.exp(-k / (SR * 0.12)) * 0.12
    return out


def drips(r, count=14):
    out = np.zeros(N)
    for _ in range(count):
        at = r.integers(0, N - SR // 4)
        k = np.arange(SR // 4)
        f = r.uniform(900, 1500) * np.exp(-k / (SR * 0.05))  # a falling blip
        out[at:at + len(k)] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-k / (SR * 0.04)) * 0.3
    return out


def water(r):
    """slow swells against stone"""
    n = noise(r)
    return lp(n, 0.03) * 2.4 * lfo(r, 1 / 5.3, 0.9) + (lp(n, 0.25) - lp(n, 0.1)) * 0.5 * lfo(r, 1 / 3.2, 1.0)


def flags(r):
    n = noise(r)
    flap = np.clip(np.sin(2 * np.pi * 6.5 * T + 3 * np.sin(2 * np.pi * 0.3 * T)), 0, 1) ** 3
    return lp(n, 0.2) * flap * lfo(r, 1 / 6.0, 1.0) * 0.5


def drums(r, every=4.0):
    out = np.zeros(N)
    t = 1.0
    while t < LOOP - 1:
        at = int(t * SR)
        k = np.arange(int(SR * 0.8))
        out[at:at + len(k)] += np.sin(2 * np.pi * 62 * k / SR * (1 + 0.5 * np.exp(-k / 800))) * np.exp(-k / (SR * 0.18)) * 0.5
        t += every
    return out


STAGES = {
    "LanternShrine": lambda r: wind(r, 0.4) + insects(r, 4300) + chimes(r, 4),
    "MountainPass": lambda r: wind(r, 1.2) + flags(r) * 0.6,
    "NeonRooftops": lambda r: rain(r, 1.2) + hum(60, 0.06) + lp(noise(r), 0.004) * 2,
    "OldWood": lambda r: wind(r, 0.35) + insects(r, 3600, 1.4) + insects(r, 5200, 0.6),
    "TempleGate": lambda r: wind(r, 0.6) + chimes(r, 6) + crackle(r, 0.25) * 0.5,
    "GreatForge": lambda r: crackle(r, 1.0) + hum(48, 0.18) + clinks(r, 7),
    "Undershrine": lambda r: drips(r, 16) + hum(41, 0.12) + lp(noise(r), 0.003) * 2,
    "SunwingKeep": lambda r: wind(r, 0.9) + flags(r),
    "CrimsonBattlefield": lambda r: wind(r, 0.8) + crackle(r, 0.8) + drums(r, 4.0),
    # (new stages go at the end: the seed is the place in this list)
    "BloodmoonThrone": lambda r: wind(r, 0.6) + crackle(r, 0.35) + hum(37, 0.16) + chimes(r, 2) * 0.5,
    "PracticeHall": lambda r: wind(r, 0.3) + insects(r, 3900, 0.5) + chimes(r, 3) * 0.7,
    "ShatteredRealm": lambda r: wind(r, 0.9) + chimes(r, 9) + hum(55, 0.1),
    "SunkenTemple": lambda r: water(r) + drips(r, 22) + hum(44, 0.08),
}


def seamless(x, fade=1.5):
    """crossfade the last `fade` seconds into the first, so the loop's end runs straight into its start"""
    f = int(fade * SR)
    head, tail = x[:f].copy(), x[-f:]
    k = np.linspace(0, 1, f)
    x = x[:-f].copy()
    x[:f] = head * k + tail * (1 - k)
    return x


def save(rel, x, vol=0.5):
    x = x / max(1e-6, np.max(np.abs(x))) * vol
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path + ".wav", "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32000).astype("<i2").tobytes())
    try:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path + ".wav", "-c:a", "libvorbis", "-q:a", "4", path + ".ogg"], check=True)
        os.remove(path + ".wav")
    except (OSError, subprocess.CalledProcessError):
        print("  (no ffmpeg: upload the .wav instead)")
    print("wrote", rel, "%.1fs" % (len(x) / SR))


def main(only):
    for i, (mid, fn) in enumerate(STAGES.items()):
        if only and mid not in only:
            continue
        r = np.random.default_rng(1000 + i)
        save("assets/duels/audio/ambience/amb_" + mid, seamless(fn(r)))


if __name__ == "__main__":
    main(set(sys.argv[1:]))
