"""Original 8-bit music and combat sounds for Anime Duels -> assets/duels/audio/*.ogg (.wav without ffmpeg).
Everything is composed and synthesised here from pulse waves, a triangle bass and noise drums, like an old
console sound chip. Nothing is sampled or copied.
  music/menu.ogg     MENU THEME   "Lanterns at Dusk"   (A minor, 112 bpm, loops seamlessly)
  music/battle.ogg   BATTLE THEME "Steel on the Shrine" (E minor, 152 bpm, loops seamlessly)
  music/victory.ogg  RESULTS JINGLE (plays once)
  sfx/hit_light, hit_heavy, block, swing, dash, jump, land, shot, ult, ko, round, fight,
      parry, guard_break, throw, tech, burst, step
      and one per family of ability: claw, roar, zap, beam, palm, seed, ... (python tools/duel_audio.py --abilities)
  music/danger.ogg   LOW-HEALTH LAYER (a heartbeat that loops under the battle theme)
Run: python tools/duel_audio.py      (needs numpy; ffmpeg makes the .ogg files)
Upload each .ogg to Roblox (Creator Hub > Audio) and paste the ids into DuelConfig.Music / DuelConfig.Sfx."""
import os, subprocess, wave
import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "duels", "audio")
rng = np.random.default_rng(11)

NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(name):
    """'A4' -> 440 Hz; None / '-' = rest."""
    if not name or name == "-":
        return 0.0
    n, o = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[n] + 12 * (o - 4) - 9) / 12)


def osc(kind, f, n, duty=0.5, ph0=0.0):
    ph = ph0 + np.cumsum(np.full(n, f / SR))
    p = ph % 1.0
    if kind == "pulse":
        return np.where(p < duty, 1.0, -1.0)
    if kind == "tri":
        return 4 * np.abs(p - 0.5) - 1
    return rng.uniform(-1, 1, n)


def adsr(n, a=0.004, d=0.06, s=0.6, r=0.04):
    e = np.full(n, s)
    ai, di, ri = int(SR * a), int(SR * d), int(SR * r)
    ai = min(ai, n)
    e[:ai] = np.linspace(0, 1, ai)
    di = min(di, n - ai)
    e[ai:ai + di] = np.linspace(1, s, di)
    ri = min(ri, n)
    e[n - ri:] *= np.linspace(1, 0, ri)
    return e


def voice(notes, beat, kind="pulse", duty=0.5, vol=0.3, vib=0.0, a=0.004, d=0.06, s=0.6, r=0.04):
    """notes: list of (note name, beats)."""
    out = []
    for name, beats in notes:
        n = int(SR * beat * beats)
        f = hz(name)
        if f <= 0:
            out.append(np.zeros(n))
            continue
        if vib:
            t = np.arange(n) / SR
            fm = f * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1))
            ph = np.cumsum(fm / SR)
            p = ph % 1.0
            w = np.where(p < duty, 1.0, -1.0) if kind == "pulse" else 4 * np.abs(p - 0.5) - 1
        else:
            w = osc(kind, f, n, duty)
        out.append(w * adsr(n, a, d, s, r) * vol)
    return np.concatenate(out)


def drums(pattern, beat, steps_per_beat=4, vol=0.35):
    """pattern: string per step: K kick, S snare, h hat, - rest."""
    step = int(SR * beat / steps_per_beat)
    out = np.zeros(step * len(pattern))
    for i, ch in enumerate(pattern):
        o = i * step
        if ch == "K":
            n = int(SR * 0.12)
            f = np.geomspace(160, 45, n)
            w = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-np.linspace(0, 6, n))
            out[o:o + n] += w[: len(out) - o] * vol * 1.4
        elif ch == "S":
            n = int(SR * 0.14)
            w = rng.uniform(-1, 1, n) * np.exp(-np.linspace(0, 7, n))
            w += np.sin(2 * np.pi * 190 * np.arange(n) / SR) * np.exp(-np.linspace(0, 12, n)) * 0.5
            out[o:o + n] += w[: len(out) - o] * vol
        elif ch == "h":
            n = int(SR * 0.03)
            w = np.repeat(rng.uniform(-1, 1, n // 2 + 1), 2)[:n] * np.exp(-np.linspace(0, 8, n))
            out[o:o + n] += w[: len(out) - o] * vol * 0.45
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    o = np.zeros(n)
    for t in tracks:
        o[: len(t)] += t
    return o


def crush(x, bits=7):
    q = 2 ** bits
    return np.round(x * q) / q


def save(rel, x, vol=0.8):
    x = crush(x / max(1e-6, np.max(np.abs(x))) * vol)
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path + ".wav", "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32000).astype("<i2").tobytes())
    try:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path + ".wav", "-c:a", "libvorbis", "-q:a", "5", path + ".ogg"], check=True)
        os.remove(path + ".wav")  # the .ogg is what gets uploaded
    except (OSError, subprocess.CalledProcessError):
        print("  (no ffmpeg: upload the .wav instead)")
    print("wrote", rel, "%.1fs" % (len(x) / SR))


def arp(chords, beat, octave_notes, per_beat=4, vol=0.16, duty=0.25):
    """Arpeggiate chords (each: list of note names, beats) in 16ths."""
    notes = []
    for tones, beats in chords:
        k = 0
        for _ in range(int(beats * per_beat)):
            notes.append((tones[k % len(tones)], 1 / per_beat))
            k += 1
    return voice(notes, beat, "pulse", duty, vol, a=0.002, d=0.04, s=0.35, r=0.02)


def bass(roots, beat, pattern=(1, 0.5, 0.5), vol=0.32):
    notes = []
    for root, beats in roots:
        left = beats
        i = 0
        while left > 1e-6:
            b = min(pattern[i % len(pattern)], left)
            low = root[:-1] + str(int(root[-1]))
            notes.append((low if i % 2 == 0 else root[:-1] + str(int(root[-1]) + 1), b))
            left -= b
            i += 1
    return voice(notes, beat, "tri", vol=vol, a=0.002, d=0.08, s=0.8, r=0.02)


def menu_theme():
    bpm = 112
    beat = 60 / bpm
    # A minor: Am F C G | Am F G E (x2), 16 bars of 4 beats
    prog = [("Am", ["A3", "C4", "E4"], "A2"), ("F", ["F3", "A3", "C4"], "F2"), ("C", ["C4", "E4", "G4"], "C3"), ("G", ["G3", "B3", "D4"], "G2"),
            ("Am", ["A3", "C4", "E4"], "A2"), ("F", ["F3", "A3", "C4"], "F2"), ("G", ["G3", "B3", "D4"], "G2"), ("E", ["E3", "G#3", "B3"], "E2")] * 2
    chords = [(c[1], 4) for c in prog]
    roots = [(c[2], 4) for c in prog]
    lead = [
        ("E5", 1.5), ("D5", 0.5), ("C5", 1), ("A4", 1), ("C5", 1.5), ("A4", 0.5), ("F4", 2),
        ("G4", 1), ("C5", 1), ("E5", 1.5), ("D5", 0.5), ("D5", 3), ("-", 1),
        ("E5", 1.5), ("D5", 0.5), ("C5", 1), ("E5", 1), ("F5", 1.5), ("E5", 0.5), ("C5", 2),
        ("D5", 1), ("B4", 1), ("G4", 1), ("B4", 1), ("G#4", 3), ("-", 1),
        ("A4", 0.5), ("C5", 0.5), ("E5", 1), ("A5", 2), ("G5", 1), ("F5", 1), ("E5", 1), ("C5", 1),
        ("D5", 1.5), ("E5", 0.5), ("G5", 2), ("D5", 3), ("-", 1),
        ("C5", 1), ("E5", 1), ("A5", 1.5), ("G5", 0.5), ("F5", 1), ("E5", 1), ("D5", 1), ("C5", 1),
        ("B4", 1), ("D5", 1), ("E5", 2), ("A4", 3), ("-", 1),
    ]
    melody = voice(lead, beat, "pulse", 0.5, 0.24, vib=0.006, d=0.12, s=0.55, r=0.05)
    echo = np.concatenate([np.zeros(int(SR * beat * 0.75)), melody])[: len(melody)] * 0.35
    hats = drums(("K---h---S---h---" * 2 + "K---h-K-S---h-h-" * 2) * 4, beat, vol=0.22)
    track = mix(melody, echo, arp(chords, beat, None, vol=0.1, duty=0.125), bass(roots, beat, vol=0.26), hats)
    return track


def battle_theme():
    bpm = 152
    beat = 60 / bpm
    # E minor drive: Em C D B | Em C D Em | Am C D B | Em D C B, 16 bars
    seqs = [("Em", ["E4", "G4", "B4"], "E2"), ("C", ["C4", "E4", "G4"], "C3"), ("D", ["D4", "F#4", "A4"], "D3"), ("B", ["B3", "D#4", "F#4"], "B2"),
            ("Em", ["E4", "G4", "B4"], "E2"), ("C", ["C4", "E4", "G4"], "C3"), ("D", ["D4", "F#4", "A4"], "D3"), ("Em", ["E4", "G4", "B4"], "E2"),
            ("Am", ["A3", "C4", "E4"], "A2"), ("C", ["C4", "E4", "G4"], "C3"), ("D", ["D4", "F#4", "A4"], "D3"), ("B", ["B3", "D#4", "F#4"], "B2"),
            ("Em", ["E4", "G4", "B4"], "E2"), ("D", ["D4", "F#4", "A4"], "D3"), ("C", ["C4", "E4", "G4"], "C3"), ("B", ["B3", "D#4", "F#4"], "B2")]
    chords = [(c[1], 4) for c in seqs]
    roots = [(c[2], 4) for c in seqs]
    lead = [
        ("B4", 0.5), ("E5", 0.5), ("G5", 0.5), ("E5", 0.5), ("B5", 1), ("A5", 0.5), ("G5", 0.5),
        ("E5", 1), ("G5", 0.5), ("E5", 0.5), ("C5", 2),
        ("D5", 0.5), ("F#5", 0.5), ("A5", 1), ("G5", 0.5), ("F#5", 0.5), ("D5", 1),
        ("D#5", 1), ("F#5", 1), ("B4", 2),
        ("B4", 0.5), ("E5", 0.5), ("G5", 0.5), ("E5", 0.5), ("B5", 1), ("A5", 0.5), ("G5", 0.5),
        ("E5", 1), ("C5", 0.5), ("E5", 0.5), ("G5", 2),
        ("F#5", 0.5), ("G5", 0.5), ("A5", 1), ("D6", 1), ("C6", 0.5), ("A5", 0.5),
        ("B5", 3), ("-", 1),
        ("A5", 1), ("G5", 0.5), ("E5", 0.5), ("C5", 1), ("E5", 1),
        ("G5", 1.5), ("E5", 0.5), ("C5", 2),
        ("D5", 0.5), ("E5", 0.5), ("F#5", 0.5), ("A5", 0.5), ("D6", 2),
        ("B5", 1), ("A5", 0.5), ("F#5", 0.5), ("D#5", 2),
        ("E5", 0.5), ("G5", 0.5), ("B5", 1), ("A5", 0.5), ("G5", 0.5), ("E5", 1),
        ("F#5", 1), ("D5", 1), ("A4", 2),
        ("G4", 0.5), ("C5", 0.5), ("E5", 1), ("G5", 1), ("E5", 1),
        ("F#5", 1), ("D#5", 1), ("B4", 2),
    ]
    melody = voice(lead, beat, "pulse", 0.25, 0.24, vib=0.004, d=0.06, s=0.6, r=0.03)
    harm = voice([(n[:-1] + str(int(n[-1]) - 1) if n != "-" else "-", b) for n, b in lead], beat, "pulse", 0.5, 0.09, d=0.05, s=0.5)
    beatline = drums(("K-h-S-hKK-h-S-h-" * 3 + "K-h-S-hKK-S-SSSS") * 4, beat, vol=0.3)
    track = mix(melody, harm, arp(chords, beat, None, vol=0.09, duty=0.125), bass(roots, beat, pattern=(0.5,), vol=0.3), beatline)
    return track


def victory():
    beat = 60 / 140
    lead = [("C5", 0.5), ("E5", 0.5), ("G5", 0.5), ("C6", 1.5), ("A5", 0.5), ("B5", 0.5), ("C6", 0.5), ("D6", 0.5), ("E6", 3)]
    low = [("C4", 0.5), ("E4", 0.5), ("G4", 0.5), ("E4", 1.5), ("F4", 1), ("G4", 1), ("C4", 3)]
    return mix(voice(lead, beat, "pulse", 0.25, 0.3, vib=0.008, s=0.7, r=0.3), voice(low, beat, "tri", vol=0.3, s=0.8, r=0.3), drums("K---K-K-S-------K-------", beat, vol=0.3))


def sweep(f0, f1, d, kind="pulse", duty=0.5, vol=0.4, decay=6):
    n = int(SR * d)
    f = np.geomspace(max(f0, 1), max(f1, 1), n)
    p = np.cumsum(f / SR) % 1
    w = np.where(p < duty, 1.0, -1.0) if kind == "pulse" else (4 * np.abs(p - 0.5) - 1 if kind == "tri" else rng.uniform(-1, 1, n))
    return w * np.exp(-np.linspace(0, decay, n)) * vol


def noise_burst(d, step=1, vol=0.4, decay=8):
    n = int(SR * d)
    w = np.repeat(rng.uniform(-1, 1, n // step + 1), step)[:n]
    return w * np.exp(-np.linspace(0, decay, n)) * vol


def sfx(only=None):
    out = {
        "hit_light": mix(noise_burst(0.07, 2, 0.5, 9), sweep(900, 300, 0.06, duty=0.25, vol=0.3)),
        "hit_heavy": mix(noise_burst(0.18, 3, 0.6, 6), sweep(400, 60, 0.18, vol=0.45, decay=4)),
        "block": mix(sweep(1800, 1500, 0.08, duty=0.125, vol=0.35, decay=7), noise_burst(0.04, 1, 0.2, 10)),
        "swing": noise_burst(0.12, 1, 0.3, 5) * np.linspace(0.3, 1, int(SR * 0.12)) ** 0.5,
        "dash": mix(noise_burst(0.22, 2, 0.35, 4), sweep(300, 900, 0.2, duty=0.25, vol=0.15, decay=3)),
        "jump": sweep(260, 700, 0.12, duty=0.5, vol=0.3, decay=3),
        "land": mix(noise_burst(0.08, 4, 0.35, 8), sweep(120, 50, 0.08, kind="tri", vol=0.4)),
        "shot": mix(sweep(1200, 200, 0.3, duty=0.25, vol=0.3, decay=3), noise_burst(0.3, 6, 0.12, 4)),
        "ult": np.concatenate([sweep(120, 1600, 0.6, duty=0.5, vol=0.35, decay=0.5), mix(noise_burst(0.6, 2, 0.5, 4), sweep(1600, 80, 0.6, vol=0.3, decay=3))]),
        "ko": mix(noise_burst(0.7, 4, 0.55, 3), sweep(600, 40, 0.7, vol=0.4, decay=2.5), np.concatenate([np.zeros(int(SR * 0.25)), sweep(80, 40, 0.45, kind="tri", vol=0.5, decay=2)])),
        "round": np.concatenate([sweep(523, 523, 0.12, duty=0.25, vol=0.3, decay=1), sweep(784, 784, 0.25, duty=0.25, vol=0.3, decay=2)]),
        "fight": mix(np.concatenate([sweep(392, 392, 0.08, vol=0.3, decay=1), sweep(523, 523, 0.08, vol=0.3, decay=1), sweep(784, 784, 0.4, vol=0.35, decay=2)]), noise_burst(0.3, 3, 0.2, 5)),
        # defence (added later: generated after the first twelve so those stay byte-for-byte the same)
        "parry": mix(sweep(2093, 2093, 0.22, duty=0.125, vol=0.3, decay=5), sweep(3136, 3136, 0.22, duty=0.25, vol=0.2, decay=6), noise_burst(0.03, 1, 0.25, 12)),
        "guard_break": mix(noise_burst(0.35, 5, 0.55, 4), sweep(900, 90, 0.35, duty=0.5, vol=0.4, decay=3), sweep(1400, 200, 0.2, duty=0.125, vol=0.2, decay=4)),
        "throw": np.concatenate([noise_burst(0.1, 1, 0.25, 3) * np.linspace(0.2, 1, int(SR * 0.1)), mix(noise_burst(0.16, 4, 0.55, 6), sweep(220, 50, 0.16, kind="tri", vol=0.5, decay=3))]),
        "tech": mix(sweep(700, 1400, 0.1, duty=0.25, vol=0.3, decay=4), noise_burst(0.06, 1, 0.2, 9)),
        "burst": mix(sweep(150, 2400, 0.4, duty=0.5, vol=0.3, decay=1.5), noise_burst(0.4, 2, 0.45, 3)),
        "step": noise_burst(0.035, 3, 0.25, 12),
    }
    for k, v in out.items():
        if only is None or k in only:
            save("sfx/" + k, v, vol=0.7)


def seq(*parts):
    return np.concatenate(parts)


def late(x, t):
    """x, t seconds later"""
    return np.concatenate([np.zeros(int(SR * t)), x])


def ability_sfx():
    """one sound per family of ability (Abilities.lua, Sound). Their own generator run, so the older files never change"""
    out = {
        "claw": seq(*[noise_burst(0.07, 1, 0.4, 5) * np.linspace(0.3, 1, int(SR * 0.07)) for _ in range(3)]),
        "roar": mix(sweep(160, 70, 0.55, duty=0.35, vol=0.45, decay=2), sweep(113, 52, 0.55, duty=0.5, vol=0.35, decay=2), noise_burst(0.55, 7, 0.4, 2.5)),
        "zap": mix(seq(sweep(1800, 500, 0.05, duty=0.125, vol=0.35, decay=1), sweep(2200, 300, 0.12, duty=0.125, vol=0.35, decay=4)), noise_burst(0.1, 1, 0.25, 7)),
        "beam": mix(sweep(320, 1500, 0.16, duty=0.25, vol=0.25, decay=0.5), late(sweep(1500, 1300, 0.22, duty=0.5, vol=0.35, decay=3), 0.12), late(noise_burst(0.2, 2, 0.15, 4), 0.12)),
        "palm": mix(sweep(240, 90, 0.12, kind="tri", vol=0.6, decay=4), noise_burst(0.05, 3, 0.35, 8), sweep(880, 880, 0.18, duty=0.25, vol=0.12, decay=5)),
        "seed": mix(sweep(300, 620, 0.09, duty=0.5, vol=0.3, decay=2), late(noise_burst(0.2, 5, 0.3, 5), 0.1)),
        "cleave": mix(noise_burst(0.2, 2, 0.45, 3) * np.linspace(0.2, 1, int(SR * 0.2)), late(sweep(300, 60, 0.16, vol=0.35, decay=4), 0.1)),
        "seal": seq(sweep(659, 659, 0.06, duty=0.25, vol=0.28, decay=1), sweep(988, 988, 0.06, duty=0.25, vol=0.28, decay=1), sweep(1319, 1319, 0.2, duty=0.25, vol=0.28, decay=4)),
        "lantern": mix(noise_burst(0.4, 4, 0.45, 4), sweep(200, 60, 0.3, kind="tri", vol=0.45, decay=3), sweep(1047, 523, 0.15, duty=0.25, vol=0.15, decay=4)),
        "punch": mix(noise_burst(0.1, 2, 0.45, 6), sweep(260, 70, 0.14, vol=0.4, decay=4)),
        "blink": seq(sweep(1600, 300, 0.06, duty=0.25, vol=0.3, decay=1), sweep(300, 1900, 0.09, duty=0.25, vol=0.3, decay=2)),
        "ice": mix(sweep(2637, 2489, 0.2, duty=0.125, vol=0.22, decay=5), late(sweep(3136, 2960, 0.18, duty=0.125, vol=0.2, decay=5), 0.05), noise_burst(0.25, 1, 0.25, 6)),
        "bell": mix(sweep(1175, 1175, 0.45, duty=0.25, vol=0.25, decay=5), sweep(1760, 1760, 0.35, kind="tri", vol=0.25, decay=6)),
        "piston": mix(noise_burst(0.12, 1, 0.35, 4), late(sweep(180, 50, 0.14, vol=0.5, decay=4), 0.04), late(noise_burst(0.2, 1, 0.2, 5), 0.1)),
        "rocket": mix(sweep(160, 60, 0.1, vol=0.5, decay=4), late(noise_burst(0.34, 2, 0.45, 2.5), 0.03), late(sweep(240, 900, 0.3, duty=0.25, vol=0.2, decay=2), 0.04)),
        "charge": sweep(110, 440, 0.8, duty=0.25, vol=0.22, decay=0.2),
        "spring": seq(sweep(300, 200, 0.05, vol=0.3, decay=1), sweep(200, 1100, 0.16, duty=0.5, vol=0.3, decay=2)),
        "wing": mix(noise_burst(0.26, 2, 0.35, 3), sweep(523, 1568, 0.2, duty=0.25, vol=0.22, decay=2)),
        "ink": mix(sweep(420, 120, 0.14, kind="tri", vol=0.5, decay=3), late(sweep(260, 90, 0.12, kind="tri", vol=0.4, decay=3), 0.09), noise_burst(0.1, 6, 0.2, 6)),
        "quake": mix(noise_burst(0.5, 8, 0.55, 3), sweep(90, 35, 0.5, kind="tri", vol=0.6, decay=2)),
        "blade": mix(sweep(2800, 1600, 0.12, duty=0.125, vol=0.22, decay=5), noise_burst(0.13, 1, 0.35, 5) * np.linspace(0.2, 1, int(SR * 0.13))),
        "shadow": mix(sweep(500, 90, 0.24, duty=0.5, vol=0.25, decay=2), noise_burst(0.24, 3, 0.25, 3)),
        "knife": seq(noise_burst(0.05, 1, 0.3, 4), sweep(2400, 3000, 0.06, duty=0.125, vol=0.18, decay=4)),
    }
    for k, v in out.items():
        save("sfx/" + k, v, vol=0.7)


def effect_sfx():
    """the fight effects' own (FxConfig): a counter hit, a heavy landing, a combo callout"""
    out = {
        "counter_hit": mix(sweep(1900, 240, 0.09, duty=0.25, vol=0.4, decay=2), noise_burst(0.2, 3, 0.55, 5), late(sweep(130, 45, 0.24, kind="tri", vol=0.6, decay=3), 0.03), late(sweep(1568, 1568, 0.16, duty=0.125, vol=0.16, decay=5), 0.05)),
        "land_heavy": mix(noise_burst(0.26, 7, 0.55, 4), sweep(110, 36, 0.3, kind="tri", vol=0.65, decay=3), late(noise_burst(0.12, 2, 0.18, 5), 0.08)),
        "combo": seq(sweep(784, 784, 0.05, duty=0.25, vol=0.28, decay=1), sweep(1175, 1175, 0.05, duty=0.25, vol=0.28, decay=1), sweep(1568, 1568, 0.18, duty=0.25, vol=0.28, decay=4)),
    }
    for k, v in out.items():
        save("sfx/" + k, v, vol=0.7)


def moment_sfx():
    """the big moments outside a fight. Their own function, so the older files never change"""
    def tune(notes, each=0.07, last=0.3, duty=0.25, vol=0.26):
        return seq(*[sweep(f, f, each, duty=duty, vol=vol, decay=1) for f in notes[:-1]], sweep(notes[-1], notes[-1], last, duty=duty, vol=vol, decay=3))
    low = lambda f, d: sweep(f, f, d, kind="tri", vol=0.4, decay=3)
    out = {
        "level_up": mix(tune([523, 659, 784, 1047, 1319], 0.07, 0.45), late(low(262, 0.5), 0.28)),
        "rank_up": mix(noise_burst(0.5, 3, 0.35, 4), tune([392, 523, 659, 784, 1047, 1319, 1568], 0.08, 0.8, duty=0.5), late(low(131, 0.9), 0.48), late(sweep(3136, 3136, 0.5, duty=0.125, vol=0.1, decay=4), 0.5)),
        "mission": tune([784, 988, 1175], 0.06, 0.22),
        "buy": mix(seq(sweep(1319, 1319, 0.05, duty=0.25, vol=0.3, decay=1), sweep(1760, 1760, 0.3, duty=0.25, vol=0.3, decay=4)), noise_burst(0.04, 1, 0.2, 9)),
        "claim": mix(tune([1047, 1319, 1568, 2093], 0.04, 0.2, duty=0.125), noise_burst(0.12, 1, 0.12, 5)),
        "found": mix(seq(sweep(587, 587, 0.1, vol=0.28, decay=1), sweep(880, 880, 0.1, vol=0.28, decay=1), sweep(1175, 1175, 0.35, vol=0.3, decay=3)), late(low(147, 0.3), 0.2)),
        "tick": mix(sweep(1047, 1047, 0.05, duty=0.5, vol=0.3, decay=5), noise_burst(0.02, 1, 0.15, 10)),
    }
    for k, v in out.items():
        save("sfx/" + k, v, vol=0.7)


def danger():
    """a heartbeat: two soft thumps a beat, 8 bars at 76 bpm (loops)"""
    beat = 60 / 76
    bar = np.zeros(int(SR * beat * 2))
    thump = sweep(70, 40, 0.14, kind="tri", vol=0.6, decay=4)
    for t in (0.0, 0.32):
        i = int(SR * t)
        bar[i:i + len(thump)] += thump
    return np.tile(bar, 8)


def main(new_only=False, abilities=False, effects=False, moments=False):
    if moments:
        moment_sfx()
        return
    if effects:
        effect_sfx()
        return
    if abilities:
        ability_sfx()
        return
    if new_only:  # just the sounds added for the defence update
        sfx(only={"parry", "guard_break", "throw", "tech", "burst", "step"})
        save("music/danger", danger(), vol=0.6)
        return
    save("music/menu", menu_theme(), vol=0.7)
    save("music/battle", battle_theme(), vol=0.7)
    save("music/victory", victory(), vol=0.7)
    sfx()
    save("music/danger", danger(), vol=0.6)
    ability_sfx()
    effect_sfx()
    moment_sfx()


if __name__ == "__main__":
    import sys
    if "--help" in sys.argv or "-h" in sys.argv:
        sys.exit("python tools/duel_audio.py [--new | --abilities | --effects | --moments]   (no option: writes every file again)")
    main(new_only="--new" in sys.argv, abilities="--abilities" in sys.argv, effects="--effects" in sys.argv, moments="--moments" in sys.argv)
