"""Original 8-bit interface sounds for Anime Duels -> assets/duels/sfx/*.wav (mono, 22050 Hz, 16-bit).
Square / triangle / noise blips built from scratch here. Run: python tools/ui_sfx.py
Upload each wav to Roblox (Creator Hub > Audio) and paste the ids into DuelConfig.Sfx."""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "duels", "sfx")


def tone(freq0, freq1, dur, wave_kind="square", vol=0.35, duty=0.5, decay=6.0):
    n = int(RATE * dur)
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        f = freq0 + (freq1 - freq0) * t
        ph += f / RATE
        p = ph % 1.0
        if wave_kind == "square":
            v = 1.0 if p < duty else -1.0
        elif wave_kind == "tri":
            v = 4 * abs(p - 0.5) - 1
        else:
            v = random.uniform(-1, 1)
        env = math.exp(-decay * t) * min(1.0, i / 60)
        out.append(v * vol * env)
    return out


def seq(*parts):
    s = []
    for p in parts:
        s += p
    return s


def save(name, samples):
    random.seed(name)
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32000)) for v in samples))


def main():
    os.makedirs(OUT, exist_ok=True)
    random.seed(7)
    save("hover", tone(880, 990, 0.04, duty=0.25, vol=0.22, decay=4))
    save("move", tone(660, 700, 0.05, duty=0.125, vol=0.25, decay=5))
    save("select", seq(tone(523, 523, 0.05, duty=0.25), tone(784, 784, 0.08, duty=0.25)))
    save("confirm", seq(tone(523, 523, 0.06), tone(659, 659, 0.06), tone(784, 784, 0.06), tone(1047, 1047, 0.22, decay=3)))
    save("locked", seq(tone(196, 180, 0.07, duty=0.5, vol=0.3), tone(147, 130, 0.12, duty=0.5, vol=0.3)))
    save("wipe", tone(0, 0, 0.22, wave_kind="noise", vol=0.18, decay=3))
    save("back", seq(tone(784, 784, 0.05, duty=0.25), tone(523, 523, 0.08, duty=0.25)))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
