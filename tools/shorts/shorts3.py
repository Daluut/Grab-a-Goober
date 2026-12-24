"""FIVE SHORTS THAT SEND PEOPLE TO THE FULL TRAILER (no day on them, so any order): python3 tools/shorts/shorts3.py N ... (the same words as shorts.py)
Clips: make.sh film jobs_3.txt and jobs_4.txt (jobs_4: every ultimate on the same foe, standing still, so the damage can be compared).
SET=3 bash tools/shorts/make.sh makes them all. The matches in them are kept (matches_3.tar.xz)."""
from shorts import *
who.update({4: 'ODO', 5: 'BRAKKA', 6: 'SEIRYU', 7: 'MARLO', 12: 'AUREL', 13: 'PIP', 15: 'TESSHIN', 17: 'VESPER'})
c.CAST.update(seiryu=('SILVER SAGE', (190, 170, 250), (24, 20, 50), 'SunkenTemple'), marlo=('LANTERN RUNNER', (255, 150, 50), (60, 24, 10), 'LanternShrine'),
    pip=('INKBOUND', (240, 190, 80), (50, 34, 12), 'OldWood'), vesper=('DUSK DEALER', (214, 100, 230), (40, 12, 50), 'NeonRooftops'), odo=('FOREST WARDEN', (150, 220, 90), (20, 40, 14), 'OldWood'),
    brakka=('FUR AND IRON', (255, 140, 60), (60, 24, 8), 'GreatForge'), aurel=('SUNWING KNIGHT', (255, 214, 90), (60, 40, 10), 'SunwingKeep'), tesshin=('RED THREAD', (255, 90, 90), (60, 10, 16), 'LanternShrine'))
A0 = {1: 41, 2: 71, 3: 50, 4: 46, 5: 46, 6: 50, 7: 46, 8: 51, 9: 50, 11: 50, 12: 46, 13: 48, 15: 44, 16: 51, 17: 44}
Z0 = {1: 219, 2: 240, 3: 229, 4: 219, 5: 218, 6: 222, 7: 218, 8: 226, 9: 228, 11: 225, 12: 218, 13: 220, 15: 226, 16: 217, 17: 217}


def face(e, n, b, p='nnu'): a = A0[n]; e.seg(f'{p}{n}', a + 52, a + 52 + int(24 * b), b); e.ev.append(('slam', e.L - b * BEAT, .7))


@functools.lru_cache(None)
def cover():
    im = Image.open(R + '/videos/out/thumbnails/thumb_01_rivals.jpg').convert('RGB'); return im.resize((940, 529), Image.LANCZOS)


def full(e, beats=7):
    """the last card: the trailer's picture with a play button, and where it is"""
    e.last = round(e.b())
    def f(t, a):
        cv = c.Cam(672, 378, 1.62, 0, c.shake(t, 26 * c.kick(a, .05, .35))).back(c.stage('LanternShrine', 'deep')); fx = c.Fx(); c.rays(fx, 540, 900, t, c.GOLD, 640, 40, 80, 22); fx.lay(cv)
        c.slam(cv, a, 0, 'WATCH THE', 540, 330, c.fit('WATCH THE', .62), fill=c.WHITE, fill2=c.WHITE); c.slam(cv, a, .1, 'FULL TRAILER', 540, 470, c.fit('FULL TRAILER', .92), fill=c.WHITE, fill2=c.GOLD)
        z = 1 + .4 * (1 - c.out(c.span(a, 0, .16), 3)) + .012 * c.kick(t % BEAT, 0, .2); im = cover(); im = im.resize((int(im.width * z), int(im.height * z))); x, y = 540 - im.width // 2, 850 - im.height // 2
        cv.paste(Image.new('RGB', (im.width + 20, im.height + 20), c.GOLD), (x - 10, y - 10)); cv.paste(im, (x, y))
        d = c.ImageDraw.Draw(cv); r = 88 + 10 * c.kick(t % BEAT, 0, .25); d.ellipse((540 - r * 1.12, 850 - r * 1.12, 540 + r * 1.12, 850 + r * 1.12), fill=c.INK); d.ellipse((540 - r, 850 - r, 540 + r, 850 + r), fill=c.GOLD); d.polygon([(540 - r * .34, 850 - r * .52), (540 - r * .34, 850 + r * .52), (540 + r * .56, 850)], fill=c.INK)
        c.slam(cv, a, 2 * BEAT, 'ON OUR PAGE', 540, 1215, 9, fill=c.WHITE, fill2=c.WHITE); im = c.logo(); c.put(cv, im, 540, 1390, im.width / 2, im.height / 2, 620 / im.width)
        c.slam(cv, a, 3 * BEAT, 'JANUARY 1', 540, 1560, 7, fill=c.GOLD, fill2=(250, 120, 40)); return c.flash(cv, 1 - a / .1 if a < .1 else 0)
    e.card(f, beats * BEAT, [('slam', 0, 1), ('slam', .1, .7), ('coin', 2 * BEAT)])


def health(cv, name, g):
    """both fighters' real health at frame g, big enough for a phone"""
    q = info(name); g = max(0, min(int(g), len(q) - 1)); d, old = q[g], q[max(0, g - 26)]; w = c.ImageDraw.Draw(cv); y = 330
    for k, x0, left in (('me', 30, True), ('foe', 560, False)):
        if not d.get(k): return
        h = d[k]['h']; was = max(h, old[k]['h'] if old.get(k) else 0); n = who.get(int(d[k]['f']), c.NAMES[int(d[k]['f']) - 1])
        w.rectangle((x0 - 8, y - 8, x0 + 498, y + 62), fill=c.INK); w.rectangle((x0, y, x0 + 490, y + 54), fill=(44, 38, 62))
        for v, f in ((was, (255, 255, 255)), (h, (90, 220, 120) if h > 50 else (255, 200, 60) if h > 25 else (255, 70, 70))):
            L = int(490 * v / 100)
            if L > 0: w.rectangle((x0, y, x0 + L, y + 54) if left else (x0 + 490 - L, y, x0 + 490, y + 54), fill=f)
        c.text(cv, str(int(math.ceil(h))), x0 + 100 if left else x0 + 390, y + 122, 9, fill=c.WHITE, fill2=c.WHITE if h > 25 else RED); c.text(cv, n, x0 + 345 if left else x0 + 145, y + 116, 5, fill=c.WHITE, fill2=col(n))


def bars(e):
    """the health bars over every fight, and the K.O. when it comes"""
    for q in [q for q in e.ev if q[0] == 'ko']:
        stop = next(x[1] for x in e.S if q[1] < x[1]); e.over.append(lambda cv, t, a=q[1], b=stop: c.slam(cv, t, a + .12, 'K.O.', 540, 720, c.fit('K.O.', .8), b, fill=c.WHITE, fill2=RED))
    def f(cv, t):
        x = next((x for x in e.S if t < x[1]), None)
        if x and x[2] == 'g' and x[3][5] != 'cut': health(cv, x[3][0], x[3][1] + (t - x[0]) * FPS * x[3][2])
    e.over.insert(0, f); return e


def one():  # the best bits, cut off just before the finish
    e = Edit(); e.tune = 'tease'; e.drop = 5
    e.on('nw8', 362, .5, 1, .9); e.on('nnu12', 218, .75, 1.5); e.on('nw4', 832, .5, 1); e.on('nnu16', 217, .75, 1.5); rise(e)
    lab(e, 'WAIT...', 0, 1, 170); lab(e, 'THIS IS', 1, 5, 170, .6); lab(e, 'A ROBLOX GAME?!', 1, 5, 290, .94)
    b = e.b()
    for n in (15, 5, 9, 8, 12, 17): face(e, n, 1)
    lab(e, '17 FIGHTERS', b, b + 6, 190, .9); b = e.b()
    for n, h in (('nw5', 182), ('nw7', 822), ('nw2', 496), ('nw6', 509), ('nw3', 401), ('nw1', 320)): e.on(n, h, .5, 1, hud=False, zmax=1.8)
    lab(e, '8 ARENAS', b, b + 6, 190, .8); b = e.b()
    for n in (5, 1, 12): e.on(f'nnu{n}', Z0[n], 1, 2)
    lab(e, 'CRAZY ULTIMATES', b, b + 6, 190, .92); b = e.b()
    e.seg('nw4', 836, 930, 5); lab(e, 'AND THEN...', b, b + 5, 190, .8, fill2=RED); full(e); return e


def two():  # every ultimate on the same foe: the damage climbs
    e = Edit(); e.tune = 'hardest'; e.drop = 4; D = [(9, 25), (2, 30), (8, 31), (1, 33), (16, 36), (12, 38), (5, 40)]
    for n in (12, 16, 5, 1): face(e, n, 1, 'nh')
    rise(e); lab(e, 'WHICH ULTIMATE', 0, 4, 170, .92); lab(e, 'HITS HARDEST?', 1, 4, 300, .92, fill2=RED)
    for i, (n, d) in enumerate(D):
        b = e.b(); last = i == len(D) - 1; face(e, n, 1, 'nh'); e.on(f'nh{n}', Z0[n], 1, 4 if last else 2.5, .8 if last else 1.05)
        lab(e, who[n], b, e.b(), 190, .7, c.WHITE, col(who[n]), 15, False); s = f'{d} DAMAGE'; lab(e, s, b + 2, e.b(), 1520, .86, c.WHITE, RED if last else c.GOLD, 13); e.ev.append(('tick', (b + 2) * BEAT, 66 + 2 * i))
        if last: lab(e, 'THE HARDEST!', b + 2.6, e.b(), 330, .8, c.GOLD, RED, 13)
    full(e); return e


def three():  # a real match lost by one hit
    e = Edit(); e.tune = 'twohp'; e.drop = 6; B_ = (150, 220, 255)
    e.on('nw6', 1198, 1, 3, .8, hud=False); lab(e, '2 HP LEFT', 0, 3, 170, .9, fill2=RED); e.on('nw6', 1292, 1.5, 3, .8, hud=False); lab(e, 'AND STILL LOST', 3, 6, 170, .94, fill2=RED); rise(e)
    b = e.b(); e.on('nw6', 92, 1, 2, hud=False); e.on('nw6', 249, 1, 2, hud=False); e.on('nw6', 509, 1, 2, hud=False); lab(e, 'IT WAS SO CLOSE', b, b + 6, 170, .94)
    b = e.b(); e.on('nw6', 703, 1, 2, hud=False); e.on('nw6', 744, 0, 1.5, hud=False); lab(e, 'THEN THIS HAPPENED', b, b + 3.5, 170, .94, fill2=RED); face_at(e, 'nw6', 1020, 1.5); b = e.b() - 1.5
    lab(e, 'ONE LAST ULTIMATE', b, b + 6.5, 170, .94, fill2=B_); e.seg('nw6', 1112, 1186, 3, hud=False); e.on('nw6', 1198, .5, 2, .6, hud=False)
    b = e.b(); e.seg('nw6', 1236, 1262, 2, zmax=2.3, hud=False); lab(e, '2 HP. ONE HIT.', b, b + 2, 170, .9, fill2=RED); b = e.b(); e.seg('nw6', 1262, 1375, 5, hud=False); lab(e, 'NOOOOO', b + 1, b + 5, 170, .8, fill2=RED); full(e); return bars(e)


def face_at(e, name, hit, b): e.seg(name, hit + 52, hit + 52 + int(24 * b), b, hud=False, tag='cut'); e.ev.append(('ult', (e.b() - b) * BEAT))


def freeze(name, f, beats):
    def g(t, a):
        cv = shade(game(name, f, False, 2.15)); cv = Image.eval(cv, lambda v: int(v * .5)); health(cv, name, f); s = str(max(1, beats - int(a / BEAT))); u = (a % BEAT) / BEAT
        c.slam(cv, a, 0, 'WHO WINS THIS?', 540, 190, c.fit('WHO WINS THIS?', .94), fill=c.WHITE, fill2=c.GOLD); c.text(cv, s, 540, 760, 34 * (1 + .5 * (1 - min(1, u * 5)) ** 2), fill=c.WHITE, fill2=RED)
        c.slam(cv, a, .1, 'A: TESSHIN', 540, 1500, 9, fill=c.WHITE, fill2=col('tesshin')); c.slam(cv, a, .2, 'B: RIME', 540, 1600, 9, fill=c.WHITE, fill2=(120, 210, 255)); return cv
    return g


def four():  # a real match stopped at its last seconds
    e = Edit(); e.tune = 'predict'; e.drop = 4
    e.on('nw4', 613, 1, 2, hud=False); e.on('nw4', 832, 1, 2, .7, hud=False); rise(e); lab(e, 'WHO WINS THIS?', 0, 4, 170, .94)
    b = e.b(); e.on('nw4', 159, 1, 2, hud=False); e.on('nw4', 242, 1, 2, hud=False); e.on('nw4', 370, 1, 2, hud=False); lab(e, 'TESSHIN STARTS HOT', b, b + 6, 170, .95, fill2=col('tesshin'))
    b = e.b(); e.on('nw4', 513, 1, 2, hud=False); e.on('nw4', 562, 1, 2, hud=False); e.on('nw4', 613, 1, 2, hud=False); lab(e, 'RIME HITS BACK', b, b + 6, 170, .92, fill2=(120, 210, 255))
    b = e.b(); e.seg('nw4', 660, 770, 4, hud=False); lab(e, 'WAIT...', b, b + 4, 170, .6); b = e.b(); e.on('nw4', 832, 1.5, 2.5, .8, hud=False); lab(e, '16 HP LEFT', b + 1.5, b + 2.5, 170, .9, fill2=RED)
    e.card(freeze('nw4', 853, 5), 5 * BEAT, [('tick', i * BEAT, 66 + 2 * i) for i in range(5)])
    b = e.b(); e.seg('nw4', 853, 1015, 7, hud=False); lab(e, 'IT WAS A!', b + 4, b + 7, 170, .8, fill2=col('tesshin')); full(e); return bars(e)


def five():  # a real match won without a scratch
    e = Edit(); e.tune = 'untouched'; e.drop = 4; V = (230, 120, 250); H_ = [100, 162, 177, 263, 276, 338, 351, 370, 385, 467, 515, 528]
    e.on('nw9', 528, 1.5, 4, .7, hud=False); rise(e); lab(e, 'HE NEVER GOT HIT', 0, 4, 170, .95, fill2=V); lab(e, 'NOT ONCE', 2, 4, 290, .6)
    b = e.b()
    for h in (100, 162, 212, 276, 370, 420, 467): e.on('nw9', h, .75, 2, hud=False)
    lab(e, 'WATCH HIS HEALTH', b, b + 5, 170, .95); lab(e, 'STILL 100', b + 5, b + 10, 170, .8, fill2=(120, 255, 150)); lab(e, 'STILL. 100.', b + 10, b + 14, 170, .8, fill2=(120, 255, 150))
    b = e.b(); e.seg('nw9', 490, 612, 6, hud=False); lab(e, 'PERFECT WIN', b + 2.5, b + 6, 170, .9, c.GOLD, (255, 120, 40)); b = e.b()
    e.card(portrait(17), 2 * BEAT, [('slam', 0, 1)]); lab(e, 'COULD YOU BEAT HIM?', b, b + 2, 190, .95, fill2=V); full(e); return bars(e)


STYLE.update({17: 'THROWN KNIVES'})
E = [None, one, two, three, four, five]
if __name__ == '__main__': cli(E)
