"""8-bit music and arcade sounds for the Shorts. Every tune is original, written here as notes and played by four
made-up console voices (two pulses, a triangle, noise). Nothing is sampled or copied.
	song(name, bars, drop, end) -> stereo; bar 0 to `drop` is the build-up, from `end` on only the last chord
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from trailer_sound import SR, cutoff, norm  # noqa: E402

rng = np.random.default_rng(3)
BPM = 150
BEAT = 60 / BPM
BAR = 4 * BEAT
MINOR = (0, 2, 3, 5, 7, 8, 10)


def hz(note):  # MIDI number
    return 440 * 2 ** ((note - 69) / 12)


def crush(x, rate=11025, bits=5):
    """an old console's converter: held samples, few steps"""
    k = max(1, int(SR / rate))
    x = np.repeat(x[::k], k)[:len(x)]
    q = 2 ** (bits - 1)
    return np.round(x * q) / q


def pulse(freq, d, duty=0.5, vib=0.0, slide=0.0):
    t = np.arange(int(SR * d)) / SR
    f = freq * 2 ** ((slide * np.exp(-t * 40) + vib * np.sin(2 * np.pi * 6 * t) * np.clip(t * 8 - 0.6, 0, 1)) / 12)
    p = (np.cumsum(f) / SR)
    # the average over one sample's width, so the high notes do not whistle
    w = np.maximum(f / SR, 1e-6) * 2
    def edge(a):
        a = a % 1
        return np.clip(a / w, 0, 1) - np.clip((a - duty) / w, 0, 1)
    return 2 * edge(p) - 1 + (1 - 2 * duty)


def tri(freq, d, drop=0.0):
    t = np.arange(int(SR * d)) / SR
    f = freq * 2 ** (drop * np.exp(-t * 30) / 12)
    x = 2 * np.abs(2 * ((np.cumsum(f) / SR) % 1) - 1) - 1
    return np.round(x * 7.5) / 7.5


def noise(d, rate=22050, decay=20):
    n = int(SR * d)
    k = max(1, int(SR / rate))
    x = np.repeat(rng.choice([-1.0, 1.0], n // k + 1), k)[:n]
    return x * np.exp(-np.arange(n) / SR * decay)


def shape(x, a=0.002, r=0.02, hold=1.0):
    n = len(x)
    e = hold ** (np.arange(n) / SR)
    i, j = max(1, int(a * SR)), min(n, int(r * SR))
    e[:i] *= np.linspace(0, 1, i)
    e[-j:] *= np.linspace(1, 0, j)
    return x * e


# ---------------------------------------------------------------- the tunes
# root = the key (minor); chords = scale steps, one a bar; lead = eight 8ths a bar in scale steps over two or four bars
# ("." = hold on, "-" = rest); arp = the 16th pattern over the chord
SONGS = {
    "tease": dict(root=57, chords=(0, 6, 5, 6), arp=(0, 2, 3, 2, 1, 3, 2, 1), lead=(
        "11 . 11 9 11 . 14 .", "13 . 13 11 13 . 15 .", "12 . 14 12 11 . 9 .", "13 11 10 11 13 . 15 17")),
    "hardest": dict(root=53, chords=(0, 3, 5, 4), arp=(0, 1, 3, 1, 2, 1, 3, 2), lead=(
        "7 - 7 9 11 - 9 7", "10 - 10 12 14 - 12 10", "12 - 12 14 16 - 14 12", "15 . 13 . 11 13 15 .")),
    "twohp": dict(root=50, chords=(0, 5, 3, 4), arp=(0, 3, 2, 1, 0, 3, 1, 2), lead=(
        "14 . 11 . 9 . 7 .", "12 . 11 9 7 . 9 .", "10 . 12 . 14 . 12 10", "11 . 11 13 11 . 8 .")),
    "predict": dict(root=58, chords=(0, 2, 5, 6), arp=(0, 2, 1, 2, 3, 2, 1, 2), lead=(
        "9 . 7 9 11 . 9 11", "13 . 11 9 11 . 13 .", "14 . 12 14 16 . 14 12", "13 . 13 11 13 15 17 .")),
    "untouched": dict(root=56, chords=(0, 0, 3, 6), arp=(0, 1, 2, 3, 1, 2, 3, 2), lead=(
        "7 8 9 11 - 11 9 8", "7 - 11 - 14 . 13 11", "10 11 12 14 - 14 12 11", "13 . 11 10 8 . 6 .")),
    "comeback": dict(root=57, chords=(0, 5, 2, 6), arp=(0, 1, 2, 3, 2, 1, 2, 3), lead=(
        "7 . 9 7 11 . 9 7", "9 . 7 9 12 . 11 9", "11 . 9 11 13 . 11 9", "8 . 9 11 10 9 8 6")),
    "ultimate": dict(root=52, chords=(0, 0, 5, 6), arp=(0, 2, 1, 3, 0, 2, 3, 1), lead=(
        "7 7 - 7 9 - 11 .", "14 . 13 11 9 . 7 -", "12 12 - 12 11 - 9 .", "13 . 11 13 15 . 13 11")),
    "maining": dict(root=60, chords=(0, 3, 5, 6), arp=(0, 1, 2, 1, 3, 2, 1, 2), lead=(
        "7 - 9 - 11 9 7 9", "10 - 12 - 10 9 7 .", "12 - 11 - 9 11 12 14", "13 . 11 . 10 . 8 .")),
    "arenas": dict(root=55, chords=(0, 6, 5, 4), arp=(0, 1, 2, 3, 3, 2, 1, 0), lead=(
        "11 . . 9 7 . 9 .", "10 . . 8 6 . 8 .", "9 . . 11 12 . 14 .", "11 . 13 . 11 . 10 8")),
    "tomorrow": dict(root=59, chords=(0, 5, 6, 0), arp=(0, 2, 3, 2, 1, 2, 3, 2), lead=(
        "7 9 11 14 - 11 14 .", "12 11 9 12 - 9 12 .", "13 11 10 13 - 15 13 .", "14 . 14 14 16 . 14 .")),
    "quiz": dict(root=58, chords=(0, 3, 0, 4), arp=(0, 2, 0, 3, 1, 2, 0, 2), lead=(
        "7 - 7 9 - 9 11 -", "10 - 10 12 - 10 9 -", "14 - 11 9 - 11 7 -", "8 - 11 13 - 11 15 .")),
    "glowup": dict(root=57, chords=(5, 6, 0, 0), arp=(0, 1, 3, 2, 0, 1, 3, 2), lead=(
        "9 . 12 . 14 12 11 9", "10 . 13 . 15 13 12 10", "14 . 16 14 11 . 9 11", "14 14 - 11 14 . 16 .")),
    "onehp": dict(root=50, chords=(0, 6, 5, 4), arp=(0, 0, 2, 0, 3, 0, 2, 1), lead=(
        "7 . . 8 7 . 4 .", "6 . 8 . 10 . 8 6", "9 11 12 . 11 9 7 5", "8 . 11 . 13 . 15 .")),
    "lantern": dict(root=54, chords=(0, 5, 3, 6), arp=(0, 3, 1, 2, 0, 3, 2, 1), lead=(
        "11 - 11 9 7 9 11 .", "12 - 12 11 9 7 5 .", "10 - 10 12 14 12 10 .", "13 13 - 11 13 15 16 .")),
    "versus": dict(root=52, chords=(0, 4, 5, 3), arp=(0, 1, 0, 2, 0, 3, 0, 2), lead=(
        "7 7 9 7 11 . 9 .", "11 11 13 11 8 . 11 .", "12 12 14 12 9 . 12 .", "10 9 10 12 14 . 15 .")),
}


def step(root, s):
    return root + 12 * (s // 7) + MINOR[s % 7]


def song(name, length, drop, end):
    """length, drop, end in beats"""
    s = SONGS[name]
    n = int(length * BEAT * SR)
    out = np.zeros((2, n + SR * 2))

    def put(beat, x, vol, pan=0.0):
        i = int(round(beat * BEAT * SR))
        if 0 <= i < n:
            x = x[:out.shape[1] - i]
            out[0, i:i + len(x)] += x * vol * np.cos((pan + 1) * np.pi / 4) * 1.41
            out[1, i:i + len(x)] += x * vol * np.sin((pan + 1) * np.pi / 4) * 1.41

    kick = shape(tri(52, 0.17, 26), 0.001, 0.05, 1e-3)
    snare = crush(shape(noise(0.16, 16000, 24) * 0.8 + np.pad(tri(190, 0.08, 8), (0, int(SR * 0.16) - int(SR * 0.08))) * 0.6), 16000)
    hat = cutoff(noise(0.04, 48000, 90), 6000, "high")
    ohat = cutoff(noise(0.14, 48000, 26), 5500, "high")
    crash = cutoff(noise(1.3, 32000, 3.6), 3000, "high")
    b = 0.0
    while b < end:
        i = round(b * 4)
        since = b - drop
        build = since < 0
        bar = int((since if not build else b) // 4)
        chord = s["chords"][bar % 4] if not build else 0
        tones = [step(s["root"], chord + q) for q in (0, 2, 4, 7)]
        k = 0.35 + 0.65 * b / drop if build and drop else 1.0
        put(b, shape(pulse(hz(tones[s["arp"][i % 8]] + 12), BEAT / 4 * 0.95, 0.25), hold=0.002), 0.1 * k, 0.45 if i % 2 else -0.45)
        if not build:
            if i % 2 == 0:  # bass: root and octave in 8ths
                low = step(s["root"], chord) - 24 + (12 if i % 4 == 2 else 0)
                put(b, shape(tri(hz(low), BEAT / 2 * 0.9)), 0.34)
                put(b, shape(cutoff(pulse(hz(low + 12), BEAT / 2 * 0.8, 0.5), 1400), hold=0.02), 0.07)
                put(b, hat, 0.1, 0.2)
            if i % 4 == 2:
                put(b, ohat, 0.075, -0.2)
            if i % 4 == 0:
                put(b, kick, 0.62)
            if i % 8 == 4:
                put(b, snare, 0.36)
            if int(since) % 16 == 15 and i % 2 == 1 or int(since) % 16 == 15 and i % 4 == 2:
                put(b, snare, 0.22)  # the fill before the tune comes round
            if since % 16 == 0:
                put(b, crash, 0.2)
            notes = s["lead"][bar % 4].split()
            if i % 2 == 0:
                j = (i - round(drop * 4)) % 16 // 2
                if notes[j] not in ".-":
                    hold = 1
                    while j + hold < 8 and notes[j + hold] == ".":
                        hold += 1
                    f = hz(step(s["root"], int(notes[j])))
                    x = shape(pulse(f, BEAT / 2 * hold * 0.96, 0.5, 0.18, -1.0), hold=0.25)
                    put(b, x, 0.19)
                    put(b + 0.75, x, 0.055, 0.6)  # its echo
                    put(b, shape(pulse(f * 1.006, BEAT / 2 * hold * 0.9, 0.125), hold=0.2), 0.07, -0.5)
        elif drop and b >= drop - 4:  # the roll that ends at the drop
            if i % (2 if b < drop - 2 else 1) == 0:
                put(b, snare, 0.12 + 0.2 * (b - drop + 4) / 4)
        elif i % 4 == 0:
            put(b, kick, 0.5)
        b = (i + 1) / 4
    # the last chord: a fast run up, then the chord ringing
    for j in range(8):
        put(end + j * 0.125, shape(pulse(hz(step(s["root"], (0, 2, 4, 7, 9, 11, 14, 16)[j]) + 12), 0.12, 0.25), hold=0.01), 0.14, (j % 2 - 0.5))
    ring = max(0.5, (length - end) * BEAT)
    for q, p in ((0, -0.5), (2, 0.5), (4, -0.2), (7, 0.2)):
        put(end, shape(pulse(hz(step(s["root"], q)), ring, 0.25, 0.12), 0.002, 0.4, 0.3), 0.1, p)
    put(end, shape(tri(hz(s["root"] - 24), ring), 0.002, 0.4, 0.4), 0.4)
    put(end, kick, 0.8)
    put(end, crash, 0.3)
    return out[:, :n]


# ---------------------------------------------------------------- the arcade
def seq(notes, d=0.05, duty=0.25, hold=0.02):
    return np.concatenate([shape(pulse(hz(q), d, duty), 0.001, 0.006, 1.0) for q in notes]) * hold ** (np.arange(int(SR * d) * len(notes)) / SR)


def hit(combo=0, big=False):
    """a blow: a click of noise, a falling tone, and a blip that climbs with the combo"""
    d = 0.3 if big else 0.13
    t = np.arange(int(SR * d)) / SR
    fall = pulse(1.0, d) * 0
    f = (820 if big else 1100) * np.exp(-t * (13 if big else 24)) + 55
    fall = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.exp(-t * (9 if big else 22))
    x = 0.55 * fall + (0.95 if big else 0.7) * crush(noise(d, 7000 if big else 15000, 13 if big else 32), 11025, 4)
    y = seq([76 + (0, 3, 5, 7, 10, 12, 15, 17, 19, 22)[min(combo, 9)]], 0.09, 0.25, 0.001)
    x[:min(len(x), len(y))] += 0.5 * y[:len(x)]
    return norm(x)


def swing():
    return norm(cutoff(noise(0.09, 9000, 26) * np.linspace(0.2, 1, int(SR * 0.09)), 1200, "high"))


def zap(up=True, d=0.32):
    t = np.arange(int(SR * d)) / SR
    k = t / d if up else 1 - t / d
    f = 180 * 2 ** (3.6 * k) * (1 + 0.25 * np.sign(np.sin(2 * np.pi * 34 * t)))
    return norm(crush(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)), 22050, 4) * np.exp(-t * 3))


def power(root=57):  # the ultimate: a fast climbing run
    return norm(seq([root + q for q in (0, 7, 12, 15, 19, 24, 27, 31, 36)], 0.036, 0.5, 0.2))


def ko():
    a = seq([84, 79, 76, 72, 67, 64, 60, 55, 48, 43, 36], 0.055, 0.5, 0.35)
    b = crush(noise(0.75, 5000, 5), 8000, 4)
    n = max(len(a), len(b))
    return norm(np.pad(a, (0, n - len(a))) * 0.7 + np.pad(b, (0, n - len(b))) * 0.8)


def coin():
    return norm(np.concatenate([seq([83], 0.07, 0.5, 0.5), seq([88], 0.34, 0.5, 0.004)]))


def slam():
    d = 0.34
    t = np.arange(int(SR * d)) / SR
    x = sum(pulse(hz(q), d, 0.5) for q in (45, 52, 57)) / 3 * np.exp(-t * 11)
    k = np.pad(tri(60, 0.25, 24) * np.exp(-np.arange(int(SR * 0.25)) / SR * 12), (0, int(SR * d) - int(SR * 0.25)))
    return norm(0.5 * crush(x, 16000, 5) + 1.0 * k + 0.45 * crush(noise(d, 9000, 22), 11025, 4))


def blip(q=81):
    return norm(seq([q], 0.05, 0.25, 0.01))


def riser(d):
    t = np.arange(int(SR * d)) / SR
    k = t / d
    f = 110 * 2 ** (np.floor(k * 24) / 8)  # climbs in steps, like a power bar filling
    return norm(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * k ** 1.3 * 0.6 + noise(d, 18000, 0) * k ** 2 * 0.4)
