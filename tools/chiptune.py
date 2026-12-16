"""Generates the game's 8-bit music and sound effects into assets/audio/ (OGG).
Pulse waves, triangle bass and noise drums, like an old console sound chip.
Run:  python tools/chiptune.py     (needs numpy; ffmpeg converts WAV -> OGG)
Then upload the files to Roblox (Creator Hub > Audio) and paste each id into Config.Sounds."""
import numpy as np, os, subprocess, wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def pulse(f, d, duty=0.5):
    f = np.broadcast_to(np.asarray(f, float), (int(SR * d),)) if np.ndim(f) == 0 else f
    ph = np.cumsum(f) / SR
    return np.where((ph % 1) < duty, 1.0, -1.0)
def tri(f, d):
    f = np.full(int(SR * d), float(f)) if np.ndim(f) == 0 else f
    ph = np.cumsum(f) / SR
    return 2 * np.abs(2 * (ph % 1) - 1) - 1
def noise(d, step=1):
    n = rng.uniform(-1, 1, int(SR * d) // step + 1)
    return np.repeat(n, step)[:int(SR * d)]
def env(x, a=0.005, r=None):
    n = len(x); e = np.ones(n)
    ai = max(1, int(SR * a)); e[:ai] = np.linspace(0, 1, ai)
    if r is None: e *= np.linspace(1, 0, n) ** 1.5
    else:
        ri = min(n, int(SR * r)); e[n - ri:] *= np.linspace(1, 0, ri)
    return x * e
def sweep(f0, f1, d): return np.geomspace(max(f0, 1), max(f1, 1), int(SR * d))
def cat(*xs): return np.concatenate(xs)
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
def crush(x, bits=6):  # 8-bit grit
    q = 2 ** bits; return np.round(x * q) / q
def save(name, x, vol=0.6):
    x = crush(x / max(1e-6, np.max(np.abs(x))) * vol)
    p = os.path.join(OUT, name + '.wav')
    with wave.open(p, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libvorbis', '-q:a', '4', p[:-4] + '.ogg'], check=True)
    os.remove(p)

def note(n):  # midi -> Hz
    return 440 * 2 ** ((n - 69) / 12)
def arp(notes, d, step=0.04, duty=0.25):
    out = []; per = int(SR * step); total = int(SR * d); i = 0
    while sum(len(o) for o in out) < total:
        out.append(pulse(note(notes[i % len(notes)]), step, duty)); i += 1
    return cat(*out)[:total]

# ---------------- sound effects ----------------
S = {}
S['Hit'] = mix(env(noise(0.09, 3)) * 0.8, env(pulse(sweep(320, 90, 0.09), 0.09)) * 0.5)
S['HeavyHit'] = mix(env(noise(0.22, 6)), env(pulse(sweep(200, 40, 0.22), 0.22, 0.25)) * 0.8)
S['Block'] = env(pulse(sweep(900, 600, 0.08), 0.08, 0.125)) + env(noise(0.08, 2)) * 0.3
S['Parry'] = cat(env(pulse(1568, 0.05, 0.125)), env(pulse(2093, 0.12, 0.125)))
S['Dash'] = env(noise(0.18, 1) * np.linspace(0.2, 1, int(SR * 0.18))) * 0.6 + env(pulse(sweep(200, 700, 0.18), 0.18, 0.125)) * 0.3
S['Jump'] = env(pulse(sweep(300, 900, 0.14), 0.14, 0.25))
S['Land'] = env(noise(0.05, 8))
S['KiBlast'] = env(pulse(sweep(1400, 300, 0.16), 0.16, 0.25))
S['Beam'] = env(mix(pulse(sweep(200, 600, 0.6), 0.6, 0.5) * 0.5, noise(0.6, 4) * 0.4, pulse(sweep(400, 1200, 0.6), 0.6, 0.125) * 0.3), 0.05)
S['Ultimate'] = cat(arp([60, 64, 67, 72, 76, 79], 0.45, 0.03, 0.5), env(mix(noise(0.6, 8), pulse(sweep(400, 50, 0.6), 0.6, 0.5) * 0.7)))
S['Nova'] = env(mix(noise(0.35, 5), pulse(sweep(120, 40, 0.35), 0.35)))
S['Rush'] = cat(env(pulse(sweep(150, 500, 0.1), 0.1, 0.25), r=0.02), env(noise(0.12, 3)))
S['Teleport'] = cat(env(pulse(sweep(2000, 400, 0.08), 0.08, 0.125)), env(pulse(sweep(400, 2000, 0.1), 0.1, 0.125)))
S['Barrier'] = env(mix(arp([72, 79, 84], 0.35, 0.035, 0.5), tri(sweep(300, 600, 0.35), 0.35) * 0.5), 0.01)
S['Fire'] = env(mix(noise(0.4, 2) * np.abs(np.sin(t(0.4) * 40)), pulse(sweep(500, 150, 0.4), 0.4, 0.25) * 0.4))
S['Ice'] = env(mix(*[cat(np.zeros(int(SR * i * 0.05)), env(pulse(note(n), 0.12, 0.125))) for i, n in enumerate([96, 91, 98, 93])]))
S['Thunder'] = cat(env(pulse(sweep(3000, 800, 0.05), 0.05, 0.125)), env(noise(0.5, 10), 0.002))
S['Shadow'] = env(mix(pulse(sweep(300, 70, 0.35), 0.35, 0.5) * 0.6, tri(sweep(150, 60, 0.35), 0.35) * 0.8))
S['Buff'] = env(arp([60, 67, 72, 79], 0.32, 0.04, 0.25), r=0.1)
S['Transform'] = cat(env(pulse(sweep(100, 1600, 0.7), 0.7, 0.25), 0.3, 0.05), env(mix(noise(0.5, 6), arp([72, 76, 79, 84], 0.5, 0.04)), 0.005))
S['LevelUp'] = cat(*[env(pulse(note(n), d, 0.25), r=0.02) for n, d in [(72, 0.08), (76, 0.08), (79, 0.08), (84, 0.3)]])
S['Click'] = env(pulse(1200, 0.03, 0.25))
S['Hover'] = env(pulse(1800, 0.015, 0.125)) * 0.5
S['Error'] = cat(env(pulse(220, 0.08, 0.5), r=0.01), env(pulse(165, 0.14, 0.5)))
S['Reward'] = cat(*[env(pulse(note(n), 0.07, 0.25), r=0.01) for n in [79, 84, 88]], env(pulse(note(91), 0.25, 0.25)))
S['Coin'] = cat(env(pulse(note(83), 0.05, 0.5), r=0.005), env(pulse(note(88), 0.22, 0.5)))
S['Whoosh'] = env(noise(0.3, 2) * np.sin(np.linspace(0, np.pi, int(SR * 0.3))), 0.05)
S['RaceRoll'] = env(pulse(880, 0.03, 0.125))
S['RaceReveal'] = cat(arp([60, 64, 67, 71, 74, 79], 0.5, 0.035), env(mix(pulse(note(84), 0.6, 0.5), pulse(note(88), 0.6, 0.25) * 0.6, tri(note(48), 0.6))))
S['TrainHit'] = cat(env(pulse(note(84), 0.05, 0.25)), env(pulse(note(91), 0.09, 0.25)))
S['TrainMiss'] = env(pulse(sweep(300, 150, 0.15), 0.15, 0.5))
S['Quest'] = cat(*[env(pulse(note(n), 0.09, 0.5), r=0.02) for n in [67, 72, 76]], env(pulse(note(79), 0.3, 0.5)))
S['Travel'] = env(arp([84, 79, 76, 72, 67, 64, 60], 0.42, 0.06, 0.25), r=0.05)
S['Boss'] = cat(*[cat(env(pulse(note(45), 0.22, 0.5), r=0.05), np.zeros(int(SR * 0.08))) for _ in range(3)], env(mix(pulse(note(33), 0.8, 0.5), noise(0.8, 12) * 0.5)))
for k, v in S.items():
    save(k, v, 0.55)

# ---------------- music loops ----------------
def song(name, bpm, lead, bass, prog_bars=None, duty=0.25, drums='rock', vol=0.5):
    """lead / bass: lists of (midi or None, beats). Loops seamlessly."""
    beat = 60 / bpm
    def line(seq, fn):
        out = []
        for n, b in seq:
            d = b * beat
            out.append(np.zeros(int(SR * d)) if n is None else env(fn(note(n), d), 0.004, min(0.06, d * 0.5)))
        return cat(*out)
    L = line(lead, lambda f, d: pulse(f, d, duty) * 0.45 + pulse(f * 1.003, d, 0.5) * 0.12)
    B = line(bass, lambda f, d: tri(f, d) * 0.7)
    n = max(len(L), len(B))
    beats = int(round(n / SR / beat))
    D = np.zeros(n)
    for i in range(beats * 2):  # eighth notes
        pos = int(i * beat / 2 * SR)
        if drums == 'rock':
            hit = env(noise(0.12, 9), 0.001) * 0.6 if i % 4 == 2 else (env(pulse(sweep(150, 50, 0.1), 0.1), 0.001) * 0.7 if i % 4 == 0 else env(noise(0.03, 1), 0.001) * 0.18)
        elif drums == 'march':
            hit = env(noise(0.08, 6), 0.001) * (0.5 if i % 2 == 0 else 0.25)
        else:  # soft
            hit = env(noise(0.03, 1), 0.001) * (0.15 if i % 2 else 0.08)
        D[pos:pos + len(hit)] += hit[:max(0, n - pos)]
    L = np.resize(L, n); B = np.resize(B, n)
    save(name, mix(L, B, D), vol)

def seq(notes, b):  # helper: same length for each
    return [(n, b) for n in notes]

# Title: heroic C major / A minor
lead = seq([72, 76, 79, 84, 83, 79, 76, 79], 0.5) + seq([81, 79, 77, 76], 1) + seq([74, 77, 81, 86, 84, 81, 77, 81], 0.5) + [(84, 2), (83, 1), (None, 1)]
bass = seq([48, 48, 55, 55, 45, 45, 52, 52, 41, 41, 48, 48, 43, 43, 50, 50], 1)
song('Music_Title', 132, lead * 2, bass * 2)
# Nexus: calm town theme
lead = seq([76, None, 79, 81, 79, None, 76, 74], 0.5) + [(72, 2), (None, 2)] + seq([74, None, 76, 79, 76, None, 74, 72], 0.5) + [(71, 2), (None, 2)]
bass = seq([48, 55, 52, 55, 45, 52, 48, 52, 41, 48, 45, 48, 43, 50, 47, 50], 1)
song('Music_Nexus', 100, lead * 2, bass * 2, duty=0.5, drums='soft', vol=0.4)
# Dragonfist: upbeat adventure in D
lead = seq([74, 78, 81, 78, 83, 81, 78, 76], 0.5) + seq([74, 76, 78, 81], 1) + seq([79, 78, 76, 74, 76, 78, 79, 81], 0.5) + [(83, 1.5), (81, 0.5), (78, 2)]
bass = seq([50, 50, 57, 57, 47, 47, 54, 54, 43, 43, 50, 50, 45, 45, 52, 52], 1)
song('Music_Dragonfist', 140, lead * 2, bass * 2)
# Mistwood: minor, ninja-ish (E minor pentatonic)
lead = seq([76, 79, 81, 83, 81, 79, 76, None], 0.5) + seq([86, 83, 81, 79], 1) + seq([76, None, 74, 76, 79, None, 81, 79], 0.5) + [(76, 3), (None, 1)]
bass = seq([40, 52, 40, 52, 36, 48, 36, 48, 38, 50, 38, 50, 35, 47, 35, 47], 1)
song('Music_Mistwood', 120, lead * 2, bass * 2, duty=0.125, drums='march')
# Colosseum: fast battle theme in A minor
lead = seq([69, 72, 76, 72, 81, 76, 72, 76], 0.25) * 2 + seq([79, 77, 76, 74], 1) + seq([67, 71, 74, 71, 79, 74, 71, 74], 0.25) * 2 + [(76, 2), (75, 1), (76, 1)]
bass = seq([45, 57] * 4 + [41, 53] * 4 + [43, 55] * 4 + [40, 52] * 4, 0.5)
song('Music_Colosseum', 160, lead * 2, bass * 2)
# Rift raid: dark boss theme
lead = seq([69, 70, 69, 68], 1) + seq([69, None, 76, 75, 74, 73, 72, 71], 0.5) + seq([65, 66, 65, 64], 1) + [(69, 2), (None, 1), (64, 1)]
bass = seq([33, 33, 33, 33, 34, 34, 33, 33, 29, 29, 29, 29, 28, 28, 33, 33], 1)
song('Music_Rift', 150, lead * 2, bass * 2, duty=0.5)
# Shop: bouncy jingle
lead = seq([79, 84, 88, 84, 86, 83, 79, None], 0.5) + seq([81, 84, 88, 91], 0.5) + [(89, 1), (88, 1)] + seq([84, 79, 76, 79, 81, 83, 84, None], 0.5) + [(79, 2), (None, 2)]
bass = seq([48, 55, 48, 55, 43, 50, 43, 50, 41, 48, 41, 48, 43, 50, 48, None], 1)
song('Music_Shop', 118, lead * 2, bass * 2, duty=0.5, drums='soft', vol=0.4)
print('wrote', len(os.listdir(OUT)), 'files to', os.path.normpath(OUT))
