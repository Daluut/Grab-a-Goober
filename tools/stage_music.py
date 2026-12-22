"""Original 8-bit stage themes for Anime Duels -> assets/duels/audio/music/stage_<MapId>.ogg
One loop per stage, composed here from a few rules (a key, a mode, a chord progression, a rhythm set and a
drum groove per stage) and synthesised with the same chip voices as tools/duel_audio.py (pulse leads, a
triangle bass, noise drums). Nothing is sampled or copied. Each loop is a whole number of bars, so it loops
without a seam. The melody is seeded per stage, so running this again writes the same files.
Run: python tools/stage_music.py [MapId ...]
Upload each .ogg (Creator Hub > Audio, or Studio's Asset Manager) and paste the id into the map's `Music` field
in duels/shared/Maps/<MapId>.lua (0 = the stage uses the shared battle theme)."""
import sys
import numpy as np
import duel_audio as A

NOTES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
MODES = {
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "major": [0, 2, 4, 5, 7, 9, 11],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "harmonic": [0, 2, 3, 5, 7, 8, 11],
}

# Id: key root, mode, bpm, progression (scale degrees, 1 = tonic; one chord per bar, 8 bars played twice with a
# new second half), rhythm cells for the lead (beats per note, each cell = one bar), drum bar, lead duty,
# arp speed (notes per beat), bass pattern, mood words (for the file header only)
STAGES = {
    "LanternShrine": dict(root="D", mode="minor", bpm=134, prog=[1, 6, 7, 1, 4, 6, 5, 5], seed=3,
                          cells=[[1, 0.5, 0.5, 1, 1], [0.5, 0.5, 1, 2], [1.5, 0.5, 1, 1], [0.5] * 4 + [2]],
                          drums="K-h-S-h-K-hKS-h-", duty=0.25, arp=4, bass=(1, 0.5, 0.5)),
    "MountainPass": dict(root="G", mode="dorian", bpm=140, prog=[1, 7, 4, 1, 1, 7, 2, 4], seed=5,
                         cells=[[2, 1, 1], [1, 1, 0.5, 0.5, 1], [1.5, 0.5, 2], [1, 0.5, 0.5, 2]],
                         drums="K---h-K-S---h---", duty=0.5, arp=2, bass=(2, 1, 1)),
    "NeonRooftops": dict(root="C#", mode="minor", bpm=162, prog=[1, 6, 3, 7, 1, 6, 4, 5], seed=8,
                         cells=[[0.5] * 8, [0.5, 0.5, 1, 0.5, 0.5, 1], [0.25] * 4 + [0.5, 0.5, 2], [1, 0.5, 0.5, 0.5, 0.5, 1]],
                         drums="K-hhS-hhK-hKS-hh", duty=0.125, arp=4, bass=(0.5,)),
    "OldWood": dict(root="E", mode="minor", bpm=116, prog=[1, 4, 7, 3, 6, 4, 5, 1], seed=13,
                    cells=[[1.5, 0.5, 2], [1, 1, 1, 1], [2, 1, 1], [0.5, 0.5, 1, 2]],
                    drums="K-------S-----h-", duty=0.5, arp=2, bass=(1.5, 0.5, 2)),
    "TempleGate": dict(root="A", mode="phrygian", bpm=124, prog=[1, 2, 1, 7, 6, 2, 7, 1], seed=21,
                       cells=[[3, 1], [1, 1, 2], [2, 0.5, 0.5, 1], [1.5, 0.5, 2]],
                       drums="K---h---K-S-h---", duty=0.5, arp=2, bass=(2, 2)),
    "GreatForge": dict(root="F", mode="harmonic", bpm=150, prog=[1, 1, 6, 5, 1, 4, 6, 5], seed=34,
                       cells=[[0.5, 0.5, 1, 0.5, 0.5, 1], [1, 1, 2], [0.5] * 4 + [1, 1], [2, 0.5, 0.5, 1]],
                       drums="KK-hS-hKKK-hS-SS", duty=0.25, arp=4, bass=(0.5, 0.5, 1)),
    "Undershrine": dict(root="B", mode="harmonic", bpm=104, prog=[1, 6, 4, 5, 1, 6, 2, 5], seed=55,
                        cells=[[3, 1], [2, 2], [1, 1, 2], [4]],
                        drums="K-------h---S---", duty=0.125, arp=2, bass=(4,)),
    "SunwingKeep": dict(root="A#", mode="lydian", bpm=146, prog=[1, 2, 5, 1, 6, 4, 2, 5], seed=89,
                        cells=[[1, 0.5, 0.5, 2], [0.5, 0.5, 0.5, 0.5, 1, 1], [2, 1, 1], [1.5, 0.5, 1, 1]],
                        drums="K-h-S-h-K-h-S-hS", duty=0.25, arp=4, bass=(1, 0.5, 0.5)),
    "CrimsonBattlefield": dict(root="D#", mode="phrygian", bpm=156, prog=[1, 2, 1, 7, 6, 5, 2, 1], seed=233,
                               cells=[[0.5, 0.5, 1, 0.5, 0.5, 1], [1.5, 0.5, 2], [0.5] * 4 + [2], [1, 1, 0.5, 0.5, 1]],
                               drums="K-hKS-hKK-hKS-SS", duty=0.25, arp=4, bass=(0.5, 0.5, 1)),
    "BloodmoonThrone": dict(root="C", mode="phrygian", bpm=138, prog=[1, 2, 7, 1, 6, 2, 7, 1], seed=377,
                            cells=[[1.5, 0.5, 1, 1], [0.5, 0.5, 1, 2], [3, 1], [0.5] * 4 + [1, 1]],
                            drums="K--hS-K-K-hhS--h", duty=0.125, arp=4, bass=(1, 0.5, 0.5)),
    "ShatteredRealm": dict(root="F#", mode="lydian", bpm=128, prog=[1, 2, 6, 3, 1, 2, 4, 5], seed=610,
                           cells=[[2, 1, 1], [1, 0.5, 0.5, 2], [1.5, 0.5, 2], [0.5, 0.5, 1, 1, 1]],
                           drums="K--hS--hK-h-S-hh", duty=0.25, arp=4, bass=(1.5, 0.5, 2)),
    "SunkenTemple": dict(root="G#", mode="dorian", bpm=112, prog=[1, 4, 1, 7, 6, 4, 2, 5], seed=987,
                         cells=[[1, 1, 2], [2, 2], [1.5, 0.5, 1, 1], [0.5, 0.5, 1, 2]],
                         drums="K---h-S-K-h-S---", duty=0.5, arp=2, bass=(2, 1, 1)),
    "PracticeHall": dict(root="C", mode="major", bpm=120, prog=[1, 6, 4, 5, 1, 6, 2, 5], seed=144,
                         cells=[[1, 1, 1, 1], [1, 0.5, 0.5, 2], [0.5, 0.5, 1, 1, 1], [2, 2]],
                         drums="K---h---S---h---", duty=0.5, arp=2, bass=(1, 1)),
}


def name_of(semi):
    """semitones above C0 -> 'A4' style name for duel_audio.voice"""
    return NOTES[semi % 12] + str(semi // 12)


def compose(cfg):
    rng = np.random.default_rng(cfg["seed"])
    root = NOTES.index(cfg["root"])
    sc = MODES[cfg["mode"]]

    def deg(d, octave):  # scale degree (1-based, may run past 7) -> semitones
        i = d - 1
        return 12 * (octave + i // 7) + root + sc[i % 7]

    def triad(d, octave):
        return [deg(d, octave), deg(d + 2, octave), deg(d + 4, octave)]

    prog = cfg["prog"] + cfg["prog"][:4] + cfg["prog"][4:][::-1][:3] + [cfg["prog"][-1]]  # 16 bars, new second half
    prog[15] = 5 if cfg["mode"] not in ("phrygian",) else 7  # the last bar leans back into bar 1
    # the motif: two bars of rhythm + pitch steps, repeated and varied so the tune is memorable
    cells = cfg["cells"]
    motif = [cells[rng.integers(len(cells))] for _ in range(2)]
    base = 12 * (4 if root < 7 else 3) + root  # keys from G up sit an octave lower
    pool = [base + 12 * o + iv for o in range(3) for iv in sc]
    pool = [n for n in pool if base + 4 <= n <= base + 21]  # about the 3rd of the low octave to the 6th above
    lead, prev, same, up = [], pool[len(pool) // 2], 0, 1
    for bar, chord in enumerate(prog):
        phrase = bar // 4
        rhythm = motif[bar % 2] if phrase in (0, 2) else cells[(bar + phrase) % len(cells)]
        tones = {deg(chord, 0) % 12, deg(chord + 2, 0) % 12, deg(chord + 4, 0) % 12}
        for k, b in enumerate(rhythm):
            strong = k == 0 or b >= 1
            if bar == 15 and k == len(rhythm) - 1:
                lead.append(("-", b))  # breathe before the loop
                continue
            if rng.random() < 0.3 or prev <= pool[1] or prev >= pool[-2]:
                up = 1 if prev <= pool[len(pool) // 2] else -1  # turn round near the edges, now and then anyway
            if bar % 4 == 3 and k == len(rhythm) - 1:
                up = -1  # phrase ends fall
            i = pool.index(min(pool, key=lambda n: abs(n - prev)))
            if strong:  # a chord tone close by, mostly in the direction of travel
                cands = [n for n in pool if n % 12 in tones and abs(n - prev) <= 7 and (n != prev or same < 1)]
                cands.sort(key=lambda n: (abs(n - prev) + (0 if (n - prev) * up >= 0 else 4), rng.random()))
                note = cands[0] if cands else prev
            else:  # a scale step or a skip
                j = int(np.clip(i + up * rng.choice([1, 1, 2]), 0, len(pool) - 1))
                note = pool[j]
            same = same + 1 if note == prev else 0
            prev = note
            if rng.random() < 0.07 and not strong:
                lead.append(("-", b))
            else:
                lead.append((name_of(note), b))
    beat = 60 / cfg["bpm"]
    chords = [([name_of(n + 12 * 3) for n in triad(c, 0)], 4) for c in prog]
    roots = [(name_of(deg(c, 0) + 12 * 2), 4) for c in prog]
    melody = A.voice(lead, beat, "pulse", cfg["duty"], 0.24, vib=0.005, d=0.08, s=0.55, r=0.04)
    echo = np.concatenate([np.zeros(int(A.SR * beat * 0.75)), melody])[: len(melody)] * 0.3
    groove = A.drums(cfg["drums"] * 15 + cfg["drums"][:8] + "S-S-SSSS", beat, vol=0.26)
    track = A.mix(melody, echo, A.arp(chords, beat, None, per_beat=cfg["arp"], vol=0.09, duty=0.125),
                  A.bass(roots, beat, pattern=cfg["bass"], vol=0.28), groove)
    n = int(A.SR * beat * 4 * 16)  # exactly 16 bars: the loop point
    return track[:n] if len(track) >= n else np.concatenate([track, np.zeros(n - len(track))])


def main(only):
    for mid, cfg in STAGES.items():
        if only and mid not in only:
            continue
        A.save("music/stage_" + mid, compose(cfg), vol=0.7)


if __name__ == "__main__":
    main(set(sys.argv[1:]))
