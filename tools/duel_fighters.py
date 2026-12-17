"""Anime Duels fighters, animated from the user's own drawings.

Source: assets/duels/source/roster/NN_game.png and NN_show.png, cut from the user's character sheets by
tools/cut_roster.py. Nothing is redrawn: every frame is made by moving the drawing's own pixels.

One cut-out rig animates every fighter, with the body plan measured as fractions of their height
(shoulders, hips, knees from the soles up):
  upper body (head + torso + arms + weapon) | back leg | front leg   + secondary motion on everything
  trailing behind the body (capes, coat tails, headband tails, braids, hair)
Each fighter has their own stance (feet apart, knee bend, lean, how much their cloth flows).
Animations: idle, walk, walkback, jump, fall, land.

Output:
  assets/duels/fighters_N.png   in-game frames, 72 x 72, 14 per row, 3 fighters per sheet, each fighter's
                                frames then their mirrored copies
  assets/duels/showcase.png     the detailed select / menu art: 4 breathing idle frames per fighter,
                                112 x 128 cells, 9 per row
  duels/shared/DuelSheet.lua    (generated)
Run: python tools/duel_fighters.py
"""
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "duels", "source")
OUT = os.path.join(ROOT, "assets", "duels")
LUA = os.path.join(ROOT, "duels", "shared", "DuelSheet.lua")
ROSTER_DIR = os.path.join(SRC, "roster")
FW, FH, COLS = 72, 72, 14
FOOT = 70            # the floor line: the soles' last pixel row is FOOT - 1
PER_SHEET = 3        # fighters per sheet (keeps every sheet within Roblox's 1024 x 1024)
NECK_UP, HIP_UP, KNEE_UP = 0.6, 0.3, 0.14   # body plan, fractions of the figure's height from the soles
SW, SH, SCOLS, SFOOT = 112, 128, 9, 124     # showcase cells
SHOW_FRAMES, SHOW_FPS = 4, 5


# per fighter: their own stance. wide = feet apart (px each way), bend = knee bend (rows), lean = head
# forward (px), flow = how far their cape / coat / tails / hair move (px)
STANCES = {
    1: dict(wide=2, bend=2, lean=1, flow=2),   # staff fighter: low, headband tails and torn cape
    2: dict(wide=1, bend=1, lean=0, flow=0),   # armoured visor fighter: upright, nothing loose
    3: dict(wide=2, bend=2, lean=0, flow=1),   # monk: rooted, beads swing
    4: dict(wide=1, bend=1, lean=1, flow=1),   # ranger: easy, light on the feet
    5: dict(wide=3, bend=2, lean=1, flow=2),   # cleaver warrior: wide and heavy, fur cape
    6: dict(wide=1, bend=0, lean=0, flow=2),   # sage: still, long coat and robes
    7: dict(wide=2, bend=1, lean=1, flow=1),   # explorer: bouncy
    8: dict(wide=1, bend=1, lean=1, flow=1),   # hoodie: slouched
    9: dict(wide=2, bend=2, lean=1, flow=2),   # glaive: ready, coat tails
    10: dict(wide=1, bend=1, lean=0, flow=2),  # braids: neat, braids swing
    11: dict(wide=2, bend=2, lean=1, flow=1),  # goggles brawler: fists up, bouncing
    12: dict(wide=2, bend=1, lean=0, flow=2),  # knight: square, cape
    13: dict(wide=1, bend=0, lean=0, flow=2),  # scholar: relaxed, long coat
    14: dict(wide=3, bend=2, lean=1, flow=0),  # hammer: planted, plate armour
    15: dict(wide=2, bend=2, lean=1, flow=2),  # samurai: low, headband tails
    16: dict(wide=2, bend=2, lean=1, flow=2),  # cloaked blades: crouched, cloak
    17: dict(wide=2, bend=1, lean=1, flow=2),  # rogue: loose, cloak
}


class Rig:
    def __init__(s, img, stance):
        a = np.asarray(img.convert("RGBA")).copy()
        s.h, s.w = a.shape[:2]
        s.src = a
        s.st = stance
        op = a[..., 3] > 0
        s.neck = s.h - round(NECK_UP * s.h)
        s.hip = s.h - round(HIP_UP * s.h)
        s.knee = s.h - round(KNEE_UP * s.h)
        # where the legs part: the widest empty run between the two legs, a few rows above the shoes
        row = op[s.h - max(3, round(0.14 * s.h))]
        xs = np.where(row)[0]
        best, split = 0, s.w // 2
        x = xs.min()
        while x <= xs.max():
            if not row[x]:
                x0 = x
                while x <= xs.max() and not row[x]:
                    x += 1
                if x - x0 > best:
                    best, split = x - x0, (x0 + x) // 2
            x += 1
        s.split = split
        s.cx = split
        # the body line: everything left of it (hair, headband, ponytail, sash tails) trails and flows
        belt = np.where(op[s.hip - 3])[0]
        s.core_left = int(belt.min()) if len(belt) else s.w // 3

    def flowed(s, ph, amp):
        """secondary motion: trailing pieces wave. Hair / headband streaming sideways ripple up and down;
        pieces hanging down (sash tails, long hair below the neck) swing side to side. Further out = more."""
        a = s.src
        if amp == 0:
            return a.copy()
        out = a.copy()
        edge = s.core_left + 1
        trail = np.zeros(a.shape[:2], bool)
        trail[:, :edge] = a[:, :edge, 3] > 0
        trail[s.hip + 4:] = False  # never the shoes / lower legs
        trail[s.neck:(s.neck + s.hip) // 2] = False  # never the back arm / shoulder
        out[trail] = 0
        # streaming bits above the neck: each column moves up/down as one piece (stays solid)
        for x in range(edge):
            d = edge - x
            k = min(1.0, d / 5.0)
            dy = int(round(amp * k * math.sin(ph - d * 0.55)))
            col = np.where(trail[:s.neck, x])[0]
            for y in col:
                ny = y + dy
                if 0 <= ny < s.h and not out[ny, x, 3]:
                    out[ny, x] = a[y, x]
        # hanging bits below the neck: each row swings sideways as one piece, more further down
        for y in range(s.neck, s.h):
            row = np.where(trail[y])[0]
            if not len(row):
                continue
            k = min(1.0, (y - s.neck) / 10.0)
            dx = int(round(amp * k * math.sin(ph - (y - s.neck) * 0.3)))
            for x in row:
                nx = x + dx
                if 0 <= nx < s.w and not out[y, nx, 3]:
                    out[y, nx] = a[y, x]
        return out

    def frame(s, ph=0.0, flow=None, body_dy=0, back=(0, 0), front=(0, 0), squash=0, tuck=0, lean=0,
              stance=True, size=None):
        """one frame. stance=True applies the fighter's own stance (wide feet, bent knees, lean).
        size = (width, height, foot row) of the canvas, default the in-game frame."""
        cw, chh, foot = size or (FW, FH, FOOT)
        st = s.st
        if stance:
            back = (back[0] - st["wide"], back[1])
            front = (front[0] + st["wide"], front[1])
            squash += st["bend"]
            lean += st["lean"]
        amp = st["flow"] if flow is None else flow
        a = s.flowed(ph, amp)
        H = s.h
        up = np.zeros_like(a)
        up[:s.hip] = a[:s.hip]
        if lean:  # head and shoulders tip forward (or back): rows above the chest shift, more at the top
            for y in range(0, s.neck + 6):
                k = lean if y < s.neck - 4 else int(lean / 2) if y < s.neck + 2 else 0
                if k:
                    up[y] = np.roll(up[y], k, axis=0)
                    if k > 0:
                        up[y, :k] = 0
                    else:
                        up[y, k:] = 0
        legs_top = s.hip - 2
        back_leg = np.zeros_like(a)
        front_leg = np.zeros_like(a)
        back_leg[legs_top:, :s.split] = a[legs_top:, :s.split]
        front_leg[legs_top:, s.split:] = a[legs_top:, s.split:]
        if squash:
            for leg in (back_leg, front_leg):
                k = s.knee - 1
                q = min(squash, k - legs_top - 1)
                leg[legs_top + q:k + 1] = leg[legs_top:k + 1 - q].copy()
                leg[legs_top:legs_top + q] = 0
        canvas = np.zeros((chh, cw, 4), np.uint8)
        ox = cw // 2 - s.cx
        oy = foot - H

        def blit(p, dx, dy):
            ys, xs = np.where(p[..., 3] > 0)
            ty, tx = ys + oy + dy, xs + ox + dx
            ok = (ty >= 0) & (ty < chh) & (tx >= 0) & (tx < cw)
            canvas[ty[ok], tx[ok]] = p[ys[ok], xs[ok]]

        blit(back_leg, back[0], back[1] - tuck)
        blit(front_leg, front[0], front[1] - tuck)
        blit(up, 0, body_dy + squash)
        return Image.fromarray(canvas, "RGBA")


def animate(rig):
    frames, anims = [], {}
    TAU = 2 * math.pi

    def add(name, fps, loop, poses):
        idx = []
        for kw in poses:
            frames.append(rig.frame(**kw))
            idx.append(len(frames))
        anims[name] = (fps, loop, idx)

    # idle = fighting stance: 8 frames, a slow breath (body sinks a pixel) while the tails flow in a wave
    add("idle", 9, True, [dict(ph=i / 8 * TAU, body_dy=1 if i in (3, 4, 5) else 0) for i in range(8)])
    # walk forward: lead foot reaches, rear foot pushes, body leans in; tails stream back harder
    walk = []
    for i in range(8):
        t = i / 8 * TAU
        f = round(2 * math.cos(t))
        walk.append(dict(ph=i / 8 * TAU * 2, flow=rig.st["flow"] + 1, front=(f, -1 if math.sin(t) > 0.3 else 0),
                         back=(-f, -1 if math.sin(t) < -0.3 else 0), body_dy=1 if i in (0, 4) else 0, lean=1))
    add("walk", 12, True, walk)
    # walk back: guard stays up, weight sits back (no lean, more knee bend), short careful steps
    back = []
    for i in range(8):
        t = i / 8 * TAU
        f = round(1.5 * math.cos(t))
        back.append(dict(ph=i / 8 * TAU, front=(f, -1 if math.sin(t) < -0.3 else 0), back=(-f, -1 if math.sin(t) > 0.3 else 0),
                         body_dy=1 if i in (2, 6) else 0, lean=-rig.st["lean"], squash=1))
    add("walkback", 10, True, back)
    # jump: crouch, push off, tuck rising; fall: legs open, tails lift; land: squat
    add("jump", 14, False, [dict(ph=0, squash=2), dict(ph=1, stance=False),
                            dict(ph=2, tuck=2, front=(1, -1), back=(-1, 0), stance=False),
                            dict(ph=3, tuck=3, front=(1, -1), back=(-1, -1), stance=False)])
    add("fall", 8, True, [dict(ph=4, front=(2, -1), back=(-1, 1), stance=False, flow=rig.st["flow"] + 1),
                          dict(ph=5, front=(2, -1), back=(-1, 1), stance=False, flow=rig.st["flow"] + 1)])
    add("land", 20, False, [dict(ph=0, squash=3), dict(ph=1, squash=1)])
    return frames, anims


def head_box(img_a, cw_off, top_off):
    """the head square of a figure (for portraits): from the top of the hair down ~42 % of the height,
    centred on the middle of the face rows; offsets place it in the cell"""
    op = img_a[..., 3] > 0
    rows = np.where(op.any(axis=1))[0]
    top, h = int(rows[0]), int(rows[-1] - rows[0] + 1)
    size = max(8, round(h * 0.42))
    band = op[top + round(h * 0.12):top + round(h * 0.36)]
    ys, xs = np.where(band)
    mid = float(np.median(xs)) if len(xs) else img_a.shape[1] / 2
    return (int(round(cw_off + mid - size / 2)), top_off + top - 1, size)


def showcase(n, rig_stance):
    """4 breathing idle frames of the detailed art, flowing cloth, in a SW x SH cell"""
    img = Image.open(os.path.join(ROSTER_DIR, "%02d_show.png" % n))
    st = dict(rig_stance)
    st.update(wide=0, bend=0, lean=0, flow=min(3, rig_stance["flow"] * 2))
    rig = Rig(img, st)
    rig.cx = rig.w // 2  # the showcase centres the whole figure (weapons included), not the legs
    frames = []
    for i in range(SHOW_FRAMES):
        ph = i / SHOW_FRAMES * 2 * math.pi
        frames.append(rig.frame(ph=ph, body_dy=1 if i in (1, 2) else 0, stance=False, size=(SW, SH, SFOOT)))
    ox, oy = SW // 2 - rig.cx, SFOOT - rig.h
    return frames, head_box(rig.src, ox, oy)


def main():
    names = sorted(f for f in os.listdir(ROSTER_DIR) if f.endswith("_game.png"))
    fighters = []
    for f in names:
        n = int(f[:2])
        stance = STANCES.get(n, STANCES[1])
        rig = Rig(Image.open(os.path.join(ROSTER_DIR, f)), stance)
        frames, anims = animate(rig)
        head = head_box(rig.src, FW // 2 - rig.cx, FOOT - rig.h)
        sframes, shead = showcase(n, stance)
        fighters.append(("fighter_%02d" % n, frames, anims, head, sframes, shead))
        print(f, rig.w, "x", rig.h, "split", rig.split, len(frames), "frames")
    for old in os.listdir(OUT):
        if old.startswith("fighters_") and old.endswith(".png"):
            os.remove(os.path.join(OUT, old))
    sheets, place = [], {}
    for i in range(0, len(fighters), PER_SHEET):
        group = fighters[i:i + PER_SHEET]
        block = []
        for name, frames, *_ in group:
            place[name] = (len(sheets) + 1, len(block), len(frames))
            block += frames + [fr.transpose(Image.FLIP_LEFT_RIGHT) for fr in frames]
        rows = math.ceil(len(block) / COLS)
        assert rows * FH <= 1024 and COLS * FW <= 1024
        im = Image.new("RGBA", (COLS * FW, rows * FH))
        for j, fr in enumerate(block):
            im.alpha_composite(fr, ((j % COLS) * FW, (j // COLS) * FH))
        im.save(os.path.join(OUT, "fighters_%d.png" % (len(sheets) + 1)))
        sheets.append(len(block))
    # showcase sheet: every fighter's detailed idle frames
    cells = [fr for f in fighters for fr in f[4]]
    srows = math.ceil(len(cells) / SCOLS)
    assert srows * SH <= 1024 and SCOLS * SW <= 1024
    sim = Image.new("RGBA", (SCOLS * SW, srows * SH))
    for j, fr in enumerate(cells):
        sim.alpha_composite(fr, ((j % SCOLS) * SW, (j // SCOLS) * SH))
    sim.save(os.path.join(OUT, "showcase.png"))
    L = ["--[[ GENERATED by tools/duel_fighters.py from the user's own fighter drawings: do not edit by hand.",
         "\tSheets: assets/duels/fighters_N.png, FrameW x FrameH frames, Cols per row.",
         "\tFighters[n] = { Sheet, Start (0-based slot), Count; slot Start + Count + i is frame i mirrored (facing left),",
         "\tHead = head square inside a game frame, Anims = { name -> { Fps, Loop, Frames } },",
         "\tShow = { Start (0-based cell in showcase.png), Head = head square inside a showcase cell } }.",
         "\tShowcase: assets/duels/showcase.png, the detailed select / menu art. ]]",
         "return {",
         "\tFrameW = %d," % FW, "\tFrameH = %d," % FH, "\tCols = %d," % COLS, "\tSheets = %d," % len(sheets),
         "\tFootY = %d, -- the floor line under the soles" % FOOT,
         "\tShowcase = { W = %d, H = %d, Cols = %d, Frames = %d, Fps = %d }," % (SW, SH, SCOLS, SHOW_FRAMES, SHOW_FPS),
         "\tFighters = {"]
    for k, (name, frames, anims, head, sframes, shead) in enumerate(fighters):
        sh, start, count = place[name]
        L.append("\t\t{ -- %s" % name)
        L.append("\t\t\tSheet = %d, Start = %d, Count = %d," % (sh, start, count))
        L.append("\t\t\tHead = { X = %d, Y = %d, Size = %d }," % head)
        L.append("\t\t\tShow = { Start = %d, Head = { X = %d, Y = %d, Size = %d } }," % ((k * SHOW_FRAMES,) + shead))
        L.append("\t\t\tAnims = {")
        for nm, (fps, loop, idx) in anims.items():
            L.append("\t\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
        L.append("\t\t\t},")
        L.append("\t\t},")
    L += ["\t},", "}", ""]
    open(LUA, "w").write("\n".join(L))
    # previews: every fighter's idle frame 3x; fighter 1's animations; the showcase sheet
    strip = Image.new("RGBA", (FW * len(fighters), FH), (236, 233, 223, 255))
    for i, f in enumerate(fighters):
        strip.alpha_composite(f[1][0], (i * FW, 0))
    strip.resize((strip.width * 3, FH * 3), Image.NEAREST).save(os.path.join(OUT, "fighters_lineup.png"))
    _, frames, anims, *_ = fighters[0]
    gif = []
    for nm, reps in (("idle", 3), ("walk", 3), ("walkback", 3), ("jump", 1), ("fall", 3), ("land", 1)):
        fps, _, idx = anims[nm]
        for _ in range(reps):
            for i in idx:
                bg = Image.new("RGBA", (FW, FH), (236, 233, 223, 255))
                bg.alpha_composite(frames[i - 1])
                gif.append((bg.resize((FW * 5, FH * 5), Image.NEAREST).convert("P", palette=Image.ADAPTIVE), int(1000 / fps)))
    gif[0][0].save(os.path.join(OUT, "fighter_1.gif"), save_all=True, append_images=[g for g, _ in gif[1:]], duration=[d for _, d in gif], loop=0, disposal=2)
    for old in ("fighter_1_frames.png",):
        if os.path.exists(os.path.join(OUT, old)):
            os.remove(os.path.join(OUT, old))
    print("sheets", sheets, "showcase", sim.size)


if __name__ == "__main__":
    main()
