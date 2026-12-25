"""THE TRAILER (1920 x 1080, 60 fps): `long`, about 40 s, for YouTube and the rest, and `page`, for the Roblox game page (30 s at most there).
Roblox reviews these by hand: real gameplay, hardly any words, no claims, no date, no "play now", no voice.
So: the game's own screens, HUD and fights (filmed by film.luau, jobs_3.txt to jobs_7.txt; the match is rw1: unpack matches_7.tar.xz over a new film of it); only the camera is nearer, the logo stands at both ends
and three captions say what is on screen. Sound: the game's own effects; a second file adds the game's own battle music.
	python3 tools/shorts/roblox_trailer.py all page|long          (part3,4 page = only those sixteenths, part = only the sound)
	                                                     -> videos/out/roblox_trailer_page|long.mp4 and .._game_music.mp4
	python3 tools/shorts/roblox_trailer.py still t,t,..|auto page|long out.png"""
from edit import *
from kit4 import quiet, cut, A0, Z0
import trailer_sound as ts

WW, HH = 1920, 1080
GROUND = 900
B = 60 / 152  # the battle theme's beat


@functools.lru_cache(None)
def cam(name, zmax, near=False):
    out = []; X = Z = None
    for d in info(name):
        a, b = d.get("me"), d.get("foe")
        if a and b:
            xa, xb = sx(d, a["x"]), sx(d, b["x"]); tx, tz = (xa + xb) / 2, max(1.0, min(zmax, 1920 / (abs(xa - xb) + (430 if near else 760))))
        else: tx, tz = X or 960, Z or 1.2
        if X is None: X, Z = tx, tz
        X += (tx - X) * .12; Z += (tz - Z) * .06
        h = 960 / Z; out.append((max(-316 + h, min(2236 - h, X)), Z))
    return out


def toast(els):
    """without the achievement and mission messages (DuelOver) and the pause button"""
    return [e for e in els if e.get("gui") != "DuelOver" and not (e.get("gui") == "DuelHud" and e["x"] >= 916 and e["x"] + e["w"] <= 1004 and e["y"] > 940)]


def front(els, d):
    """the one who strikes is drawn last"""
    k = [i for i, e in enumerate(els) if e.get("img") and e["name"] == "Frame" and 180 < e["w"] < 400]; me, foe = d["info"].get("me"), d["info"].get("foe")
    if len(k) == 2 and me and foe:
        x = sx(d["info"], (foe if foe["a"] in ("attack", "cine") and me["a"] not in ("attack", "cine") else me)["x"]); a = min(k, key=lambda i: abs(els[i]["x"] + els[i]["w"] / 2 - x))
        if a == k[0]: return els[:a] + els[a + 1:k[1] + 1] + [els[a]] + els[k[1] + 1:]
    return els


def wide(name, f, zmax=1.9, punch=0, jolt=(0, 0), hud=True):
    d = shot(name, int(f)); nw = int(d["nw"]); cv = Image.new("RGBA", (WW, HH), (10, 8, 16, 255)); els = d["els"]
    if zmax is None:  # a menu, as it is
        draw(cv, els, 1, 0, 0); return cv.convert("RGB")
    X, Z = cam(name, zmax, not hud)[min(int(f), len(info(name)) - 1)]; Z *= 1 + punch
    back = [e for e in els[:nw] if "img" in e and e["h"] > 700]  # (the stage ends here)
    if back:
        lo, hi = min(e["x"] for e in back), max(e["x"] + e["w"] for e in back); X = max(lo + 972 / Z, min(hi - 972 / Z, X))
    els = [dict(e, bgT=max(e.get("bgT", 0), .84)) if (e["name"] == "Flash" or e["name"] == "Box" and e.get("bgT", 0) > .3) and e["w"] > 1800 else e for e in els]; w = front(els[:nw], d); w = w if hud else [e for e in quiet(w, Z, GROUND - 842 * Z, 0, HH) if e.get("text") not in ("P1", "P2", "CPU")]
    tx, ty = 960 - X * Z + jolt[0], GROUND - 842 * Z + jolt[1]; draw(cv, [q for q in (cut(e, Z, tx, ty, WW, HH) for e in w) if q], Z, tx, ty)
    draw(cv, [e for e in toast(els[nw:]) if hud or e.get("gui") != "DuelHud"], 1, 0, 0)
    return cv.convert("RGB")


def size():
    c.W, c.H, c.TALL = WW, HH, False
    for f in (c.vignette, c.dots): f.cache_clear()


VOICE = {1: "claw", 2: "zap", 3: "palm", 4: "spring", 5: "cleave", 6: "seal", 7: "lantern", 8: "blink", 9: "ice", 10: "bell", 11: "piston", 12: "wing", 13: "ink", 14: "cleave", 15: "blade", 16: "shadow", 17: "knife"}
A0.update({10: 44, 14: 42}); Z0.update({10: 219, 14: 223})
MOVES_ = [("nne10", 37), ("nnq2", 29), ("nne14", 36), ("nnq9", 32), ("nne5", 40), ("nnq16", 42), ("nnq10", 49), ("nnq11", 31), ("nne7", 43), ("nnq17", 37)]
ARENAS = [("nw8", 362), ("nw7", 822), ("nw2", 496), ("nw6", 509), ("nw5", 182), ("nw3", 401), ("nw4", 159), ("nw1", 320)]


class Cut:
    def __init__(s): s.S, s.L, s.ev, s.over = [], 0, [], []

    def beat(s): return s.L / B

    def lay(s, name, F_, zmax, hud):
        """F_ = the film's frame for every frame of the cut"""
        t0 = s.L; n = len(F_); s.S.append((t0, t0 + n / FPS, name, F_, hud, zmax)); s.L += n / FPS
        if zmax is None: return
        q = info(name); T = lambda f: t0 + float(np.searchsorted(F_, f)) / FPS; q1 = min(int(F_[-1]), len(q) - 1)
        for f, dm, who, by, mv in hits(name):
            if F_[0] <= f < q1: s.ev.append(("hit", T(f), dm, int(by)))
        for f in range(max(1, int(F_[0])), q1):
            a, b = q[f - 1], q[f]
            for k in ("me", "foe"):
                if a.get(k) and b.get(k) and b[k]["mv"] != a[k]["mv"] and b[k]["a"] in ("attack", "cine") and b[k]["mv"]: s.ev.append(("swing", T(f), b[k]["mv"], int(b[k]["f"])))
            if a.get("phase") != "ko" and b.get("phase") == "ko": s.ev.append(("ko", T(f)))

    def n(s, beats): return max(2, round((s.L + beats * B) * FPS) - round(s.L * FPS))

    def seg(s, name, f0, f1, beats, zmax=2.2, hud=True): s.lay(name, np.linspace(f0, f1, s.n(beats), endpoint=False), zmax, hud)

    def blow(s, name, hit, beats, pre=.35, slow=.35, fast=1.6, zmax=3.2, hud=False):
        """a short run up at speed, slow while it lands, then on again"""
        N = s.n(beats); a = int(pre * B * FPS); u = np.arange(N - a) / max(1, N - a); sp = np.where(u < .06, 1, np.where(u < .55, slow, slow + (fast - slow) * ((u - .55) / .45)))
        s.lay(name, np.concatenate([hit - 1 - 1.5 * np.arange(a, 0, -1), hit - 1 + np.cumsum(sp)]).clip(0), zmax, hud)

    def card(s, fn, beats): s.S.append((s.L, s.L + beats * B, fn, 0, 0, 0)); s.L += beats * B

    def frame(s, t):
        t0, t1, name, F_, hud, zm = next((x for x in s.S if t < x[1]), s.S[-1])
        if callable(name): cv = name(t, t - t0)
        else:
            p = min(1.4, sum(c.kick(t, e[1], .2) * (1 if e[2] >= 9 else .4) for e in s.ev if e[0] == "hit" and t - .3 < e[1] <= t))
            cv = wide(name, F_[min(len(F_) - 1, int((t - t0) * FPS))], zm, .05 * p, c.shake(t, 14 * p) if zm else (0, 0), hud)
            k = max((1 - (t - e[1]) / .1 for e in s.ev if e[0] == "hit" and e[2] >= 9 and 0 <= t - e[1] < .1), default=0)
            if k and zm: cv = c.flash(c.split(cv, int(12 * k)), .3 * k)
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
        cv = wide(clip, frame + a * 30, 2.4, hud=False); cv = Image.eval(cv.filter(c.ImageFilter.GaussianBlur(7)), lambda v: int(v * .5))
        c.logo_in(cv, a, 0, 960, 520, .66); return cv
    return f


def edit(long):
    e = Cut(); L = lambda a, b: a if long else b
    # the hardest blows of the game first, then its name
    for n, z in ((14, 1.75), (12, 1.75), (10, 2.5)): e.blow(f"nnu{n}", Z0[n], z, .25)
    e.ev.append(("logo", e.L)); e.card(logo_card("rw1", 292), 3)
    b = e.beat()
    for i in range(L(8, 6)): e.ev.append(("pick", e.L)); e.seg("rsel", 45 * i + 4, 45 * i + 40, .75, None)
    caption(e, "17 FIGHTERS", b, e.beat(), 474, 875, 8)
    e.ev += [("vs", e.L), ("found", e.L + .1), ("vs", e.L + 1.6 * B), ("fight", e.L + L(3, 2) * B)]; e.seg("rvs", 14, 134, L(4, 3), None)
    # one match, with its HUD: SUMI's combo, GRIMHOLD's answer
    e.seg("rw1", 286, 370, L(3.5, 3)); 
    if long: e.seg("rw1", 390, 432, 2)
    e.seg("rw1", 494, 545, L(2.5, 2))
    for m, h in MOVES_[:L(10, 8)]: e.blow(m, h, 1.5)
    b = e.beat()
    for m, h in ARENAS: e.blow(m, h, L(1.5, 1), .3, .6, 1.4, 2.0, True)
    caption(e, "8 ARENAS", b, e.beat())
    b = e.beat(); e.seg("np2", 40, L(118, 90), L(4, 3), 1.7)
    if long: e.seg("np1", 806, 872, 3, 1.7)
    caption(e, "2V2", b, e.beat())
    for n in L((2, 12, 1, 15, 5, 14), (2, 12, 1, 5, 14)):
        a = A0[n]; e.ev.append(("ult", e.L, n)); e.seg(f"nnu{n}", a + 14, a + 34, .75); e.seg(f"nnu{n}", a + 52, a + 80, L(1, .75)); e.blow(f"nnu{n}", Z0[n], L(1.75, 1.5), .3)
    # the match again: nearly beaten, then the ultimate and the K.O.
    e.seg("rw1", 610, 645, L(1.5, 1.25)); e.ev.append(("ult", e.L, 10)); e.seg("rw1", 704, 728, 1, 2.2); e.seg("rw1", 740, 772, 1, 2.2); e.seg("rw1", 780, 822, 1.75, 2.5); e.blow("rw1", 867, L(5, 4), .4, .3, 1.0, 2.5, True)
    e.ev.append(("logo", e.L)); e.card(logo_card("np1", 60), 4)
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
        elif k in ("found", "fight"): d.put(t, g(k), .6)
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


def part(out, i, n, v):
    size(); e = edit(v == "long"); N = round(e.L * FPS)
    p = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1920x1080", "-r", "60", "-i", "-", "-c:v", "libx264", "-threads", "1", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", out], stdin=subprocess.PIPE)
    for f in range(N * i // n, N * (i + 1) // n): p.stdin.write(e.frame((f + .5) / FPS).tobytes())
    p.stdin.close(); assert p.wait() == 0


def _still(q): size(); return edit(q[1] == "long").frame(q[0]).resize((480, 270))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor as Pool
    m, a = sys.argv[1], sys.argv[2:]; v = a[1] if m == "still" else a[0]; size(); e = edit(v == "long"); O = R + "/videos/out/"
    print(v, round(e.L, 2), "s", len(e.S), "shots")
    if m == "still":
        T = [x[0] + min(.2, (x[1] - x[0]) / 2) for x in e.S] if a[0] == "auto" else [float(x) for x in a[0].split(",")]
        with Pool(4) as p: L = list(p.map(_still, [(t, v) for t in T], chunksize=4))
        cols = 7 if len(T) > 12 else 3; o = Image.new("RGB", (cols * 480, -(-len(L) // cols) * 270))
        for i, im in enumerate(L): o.paste(im, (i % cols * 480, i // cols * 270))
        o.save(a[2])
    else:
        assert e.L < (45 if v == "long" else 29.95)
        P = [F + f"rt_{v}_{i}.mp4" for i in range(16)]
        if m.startswith("part"):  # part3,4 = only those sixteenths
            I = [int(x) for x in m[4:].split(",") if x]
            with Pool(4) as p: list(p.map(part, [P[i] for i in I], I, [16] * len(I), [v] * len(I)))
        if m == "all":
            with Pool(4) as p: list(p.map(part, P, range(16), [16] * 16, [v] * 16))
        open(F + f"rt_{v}.txt", "w").write("".join(f"file '{os.path.basename(p)}'\n" for p in P))
        for music, name in ((0, f"roblox_trailer_{v}"), (1, f"roblox_trailer_{v}_game_music")):
            score(e, F + name + ".wav", music)
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", F + f"rt_{v}.txt", "-i", F + name + ".wav", "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", "-shortest", O + name + ".mp4"], check=True)
