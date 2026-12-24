"""THE VIDEO FOR THE ROBLOX GAME PAGE (1920 x 1080, 60 fps, under Roblox's 30 seconds).
Roblox reviews these by hand: real gameplay, hardly any words, no claims, no date, no "play now", no voice.
So: the game's own screens, HUD and fights (filmed by film.luau, jobs_3.txt); only the camera is nearer, the logo stands at both ends
and two captions say what is on screen. Sound: the game's own effects; a second file adds the game's own battle music.
	python3 tools/shorts/roblox_trailer.py all          -> videos/out/roblox_trailer.mp4 and roblox_trailer_game_music.mp4
	python3 tools/shorts/roblox_trailer.py still t,t,.. out.png"""
from edit import *
import trailer_sound as ts

WW, HH = 1920, 1080
GROUND = 900
B = 60 / 152  # the battle theme's beat


@functools.lru_cache(None)
def cam(name, zmax):
    out = []; X = Z = None
    for d in info(name):
        a, b = d.get("me"), d.get("foe")
        if a and b:
            xa, xb = sx(d, a["x"]), sx(d, b["x"]); tx, tz = (xa + xb) / 2, max(1.0, min(zmax, 1920 / (abs(xa - xb) + 760)))
        else: tx, tz = X or 960, Z or 1.2
        if X is None: X, Z = tx, tz
        X += (tx - X) * .12; Z += (tz - Z) * .06
        h = 960 / Z; out.append((max(-316 + h, min(2236 - h, X)), Z))
    return out


def toast(els):
    """without the achievement and mission messages (DuelOver) and the pause button"""
    return [e for e in els if e.get("gui") != "DuelOver" and not (e.get("gui") == "DuelHud" and e["x"] >= 916 and e["x"] + e["w"] <= 1004 and e["y"] > 940)]


def wide(name, f, zmax=1.9, punch=0, jolt=(0, 0)):
    d = shot(name, int(f)); nw = int(d["nw"]); cv = Image.new("RGBA", (WW, HH), (10, 8, 16, 255)); els = d["els"]
    if zmax is None:  # a menu, as it is
        draw(cv, els, 1, 0, 0); return cv.convert("RGB")
    X, Z = cam(name, zmax)[min(int(f), len(info(name)) - 1)]; Z *= 1 + punch
    back = [e for e in els[:nw] if "img" in e and e["h"] > 700]  # (the stage ends here)
    if back:
        lo, hi = min(e["x"] for e in back), max(e["x"] + e["w"] for e in back); X = max(lo + 972 / Z, min(hi - 972 / Z, X))
    draw(cv, els[:nw], Z, 960 - X * Z + jolt[0], GROUND - 842 * Z + jolt[1])
    draw(cv, toast(els[nw:]), 1, 0, 0)
    return cv.convert("RGB")


def size():
    c.W, c.H, c.TALL = WW, HH, False
    for f in (c.vignette, c.dots): f.cache_clear()


VOICE = {1: "claw", 2: "zap", 3: "palm", 4: "spring", 5: "cleave", 6: "seal", 7: "lantern", 8: "blink", 9: "ice", 11: "piston", 12: "wing", 13: "ink", 15: "blade", 16: "shadow", 17: "knife"}
MOVES_ = [(16, "q", 42), (2, "q", 29), (9, "q", 32), (15, "q", 57), (5, "e", 40), (11, "q", 31)]
ARENAS = [("nw5", 182), ("nw8", 362), ("nw7", 822), ("nw2", 496), ("nw6", 509), ("nw3", 401), ("nw10", 125), ("nw4", 159), ("nw1", 320)]
ULTS = [(12, 46, 218), (2, 71, 240), (1, 41, 219), (15, 44, 226)]


class Cut:
    def __init__(s): s.S, s.L, s.ev, s.over = [], 0, [], []

    def beat(s): return s.L / B

    def seg(s, name, f0, f1, beats, zmax=1.9, pan=True):
        t0 = s.L; n = beats * B; sp = (f1 - f0) / n; s.S.append((t0, t0 + n, name, f0, sp, zmax)); s.L += n
        if zmax is None: return
        q = info(name); q1 = min(int(f1), len(q) - 1); T = lambda f: t0 + (f - f0) / sp
        for f, dm, who, by, mv in hits(name):
            if f0 <= f < q1: s.ev.append(("hit", T(f), dm, int(by)))
        for f in range(max(1, int(f0)), q1):
            a, b = q[f - 1], q[f]
            for k in ("me", "foe"):
                if a.get(k) and b.get(k) and b[k]["mv"] != a[k]["mv"] and b[k]["a"] in ("attack", "cine") and b[k]["mv"]: s.ev.append(("swing", T(f), b[k]["mv"], int(b[k]["f"])))
            if a.get("phase") != "ko" and b.get("phase") == "ko": s.ev.append(("ko", T(f)))

    def on(s, name, hit, pre, beats, speed=1.0, **k):
        u = B * FPS * speed; f0 = hit - pre * u; s.seg(name, f0, f0 + beats * u, beats, **k)

    def card(s, fn, beats): s.S.append((s.L, s.L + beats * B, fn, 0, 0, 0)); s.L += beats * B

    def frame(s, t):
        t0, t1, name, f0, sp, zm = next((x for x in s.S if t < x[1]), s.S[-1])
        if callable(name): cv = name(t, t - t0)
        else:
            p = min(1.4, sum(c.kick(t, e[1], .2) * (1 if e[2] >= 9 else .4) for e in s.ev if e[0] == "hit" and t - .3 < e[1] <= t))
            cv = wide(name, f0 + (t - t0) * sp, zm, .03 * p, c.shake(t, 10 * p) if zm else (0, 0))
        if t0 > 0 and t - t0 < .06: cv = c.flash(cv, .22 * (1 - (t - t0) / .06))
        for fn in s.over: fn(cv, t)
        return cv


def caption(e, s, a, b, x=960, y=985, z=9):
    a, b = a * B, b * B
    def f(cv, t):
        if a <= t < b: c.slam(cv, t, a, s, x, y, z, b, fill=c.WHITE, fill2=c.GOLD)
    e.over.append(f); e.ev.append(("word", a))


def logo_card(clip, frame):
    def f(t, a):
        cv = wide(clip, frame + a * 30, 1.5); cv = Image.eval(cv.filter(c.ImageFilter.GaussianBlur(7)), lambda v: int(v * .5))
        c.logo_in(cv, a, 0, 960, 520, .66); return cv
    return f


def edit():
    e = Cut()
    e.on("nw1", 97, 1, 2); e.on("nw4", 514, 1, 2, .9); e.on("nw8", 362, 1, 2)
    e.ev.append(("logo", e.L)); e.card(logo_card("nw10", 60), 4)
    b = e.beat()
    for i in range(8): e.ev.append(("pick", e.L)); e.seg("nsel", 45 * i + 4, 45 * i + 44, 1, None)
    caption(e, "17 FIGHTERS", b, b + 8, 474, 875, 8)
    e.ev.append(("vs", e.L)); e.seg("nvs1", 14, 134, 4, None)
    for n, k, h in MOVES_: e.on(f"nn{k}{n}", h, 1, 2, .95, zmax=2.1)
    b = e.beat()
    for n, h in ARENAS[:6] + ARENAS[7:]: e.on(n, h, .6, 1.5, zmax=1.5)
    caption(e, "8 ARENAS", b, e.beat())
    for n, a, z in ULTS:
        e.ev.append(("ult", e.L, n)); e.seg(f"nnu{n}", a + 14, a + 36, .75); e.seg(f"nnu{n}", a + 50, a + 80, 1.25); e.on(f"nnu{n}", z, 1, 2.25, .95)
    e.on("nw4", 832, .5, 1.5); e.seg("nw4", 868, 1012, 6.5)
    e.ev.append(("logo", e.L)); e.card(logo_card("nw10", 60), 4)
    return e


def score(e, path, music):
    d = ts.Desk(e.L, 1); g = ts.game
    for q in e.ev:
        k, t = q[0], q[1]
        if k == "hit":
            big = q[2] >= 9; d.put(t, g("hit_heavy" if big else "hit_light"), .62 if big else .42); d.put(t, g(VOICE.get(q[3], "blade")), .2)
            if big: d.put(t, ts.thump(190, .26), .45)
        elif k == "swing": d.put(t, g("swing"), .16); (q[2].startswith(("Abil", "Ult"))) and d.put(t, g(VOICE.get(q[3], "blade")), .3)
        elif k == "ko": d.put(t, g("ko"), .8)
        elif k == "ult": d.put(t, g("ult"), .6)
        elif k == "pick": d.put(t, g("tick"), .5)
        elif k in ("logo", "vs", "word"): d.slam(t, 1.1 if k == "logo" else .7)
    x = d.finish()
    if music:
        m = g("battle", "music"); m = np.tile(m, 2)[:x.shape[1]]
        env = np.abs(x).max(0); env = np.minimum(1, ts.cutoff(np.maximum.reduceat(env, np.arange(0, len(env), 480)).repeat(480)[:len(env)], 6)); m = m * (1 - .5 * np.clip(env, 0, 1)); k = int(.8 * SR); m[-k:] *= np.linspace(1, 0, k)
        x = x * .8 + m[None] * .3
    w = path + "_raw.wav"
    with wave.open(w, "wb") as f: f.setparams((2, 2, SR, 0, "NONE", "")); f.writeframes((np.clip(x, -1, 1).T * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", w, "-af", "loudnorm=I=-15:TP=-1.5:LRA=11,aresample=48000", path], check=True); os.remove(w)


def part(out, i, n):
    size(); e = edit(); N = int(e.L * FPS)
    p = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1920x1080", "-r", "60", "-i", "-", "-c:v", "libx264", "-threads", "1", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", out], stdin=subprocess.PIPE)
    for f in range(N * i // n, N * (i + 1) // n): p.stdin.write(e.frame((f + .5) / FPS).tobytes())
    p.stdin.close(); assert p.wait() == 0


def _still(t): size(); return edit().frame(t).resize((480, 270))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor as Pool
    size(); e = edit(); m = sys.argv[1]; O = R + "/videos/out/"
    print("length", round(e.L, 2), [(round(x[0], 1), x[2] if isinstance(x[2], str) else "card") for x in e.S])
    if m == "still":
        T = [e.L * (i + .5) / 48 for i in range(48)] if sys.argv[2] == "auto" else [float(x) for x in sys.argv[2].split(",")]
        with Pool(4) as p: L = list(p.map(_still, T))
        cols = 6 if len(T) > 12 else 3; o = Image.new("RGB", (cols * 480, -(-len(L) // cols) * 270))
        for i, im in enumerate(L): o.paste(im, (i % cols * 480, i // cols * 270))
        o.save(sys.argv[3])
    else:
        assert e.L < 29.95
        P = [F + f"rt_{i}.mp4" for i in range(12)]
        if m == "all":
            with Pool(4) as p: list(p.map(part, P, range(12), [12] * 12))
        open(F + "rt.txt", "w").write("".join(f"file '{os.path.basename(p)}'\n" for p in P))
        for music, name in ((0, "roblox_trailer"), (1, "roblox_trailer_game_music")):
            score(e, F + name + ".wav", music)
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", F + "rt.txt", "-i", F + name + ".wav", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", "-shortest", O + name + ".mp4"], check=True)
