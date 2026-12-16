"""Anime Duels fighters, animated from the user's own drawings.

Source: assets/duels/source/fighter_N.png - the six characters lifted pixel-for-pixel from the user's lineup
(assets/duels/source/lineup_reference.webp: a clean 6x pixel grid, sampled at cell centres, compression noise
merged into the drawn palette). Nothing is redrawn: every frame is made by moving the drawing's own pixels.

The six share one body plan measured from the soles up (shoulders 40 rows up, legs part 14 rows up), so one
cut-out rig animates all of them:
  upper body (head + torso + arms) | back leg | front leg      + secondary sway on hair / headband / sash tails
Animations: idle, walk, jump, fall, land.  (Attack, block, dodge, hurt, knockback, victory and defeat poses
need new arm and body positions drawn in the same style; they arrive with phases B and C.)

Output: assets/duels/fighters_N.png (64 x 72 frames, 16 per row, each fighter's frames then their mirrored
copies) and duels/shared/DuelSheet.lua (generated). Run: python tools/duel_fighters.py
"""
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "duels", "source")
OUT = os.path.join(ROOT, "assets", "duels")
LUA = os.path.join(ROOT, "duels", "shared", "DuelSheet.lua")
FW, FH, COLS = 64, 72, 16
FOOT = 68            # the floor line: the soles' last pixel row is FOOT - 1
PER_SHEET = 3        # fighters per sheet (keeps every sheet within Roblox's 1024 x 1024)
NECK_UP, HIP_UP, KNEE_UP = 40, 14, 7


# per fighter: their own stance. wide = feet apart (px each way), bend = knee bend (rows), lean = head
# forward (px), guard = (front fist, back fist) raised (rows), flow = how much their tails stream (px)
STANCES = {
    1: dict(wide=2, bend=2, lean=1, guard=(6, 3), flow=2),   # white hair: low, fists high, headband streaming
    2: dict(wide=1, bend=1, lean=0, guard=(4, 4), flow=2),   # long black hair: upright, even guard
    3: dict(wide=3, bend=3, lean=2, guard=(7, 2), flow=1),   # orange hair: wide brawler crouch
    4: dict(wide=1, bend=1, lean=1, guard=(5, 2), flow=3),   # pink ponytail: light, ponytail swinging
    5: dict(wide=2, bend=2, lean=0, guard=(3, 5), flow=1),   # black hair: back hand up, counter stance
    6: dict(wide=2, bend=2, lean=1, guard=(6, 4), flow=2),   # blonde bun: balanced
}


class Rig:
    def __init__(s, img, stance):
        a = np.asarray(img.convert("RGBA")).copy()
        s.h, s.w = a.shape[:2]
        s.src = a
        s.st = stance
        op = a[..., 3] > 0
        s.neck = s.h - NECK_UP
        s.hip = s.h - HIP_UP
        s.knee = s.h - KNEE_UP
        # where the legs part: the widest empty run between the two legs, a few rows above the shoes
        row = op[s.h - 9]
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
        # fists: the outermost columns at fist height (front = right, the drawings face right)
        fr = [np.where(op[y])[0] for y in range(s.neck + 8, s.neck + 17)]
        s.front_x = max(int(r.max()) for r in fr if len(r)) - 6
        s.back_x = min(int(r.min()) for r in fr if len(r)) + 5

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
        trail[s.neck:s.neck + 17] = False  # never the back arm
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
              guard=(0, 0), stance=True):
        """one frame. stance=True applies the fighter's own stance (wide feet, bent knees, lean, fists up)."""
        st = s.st
        if stance:
            back = (back[0] - st["wide"], back[1])
            front = (front[0] + st["wide"], front[1])
            squash += st["bend"]
            lean += st["lean"]
            guard = (guard[0] + st["guard"][0], guard[1] + st["guard"][1])
        amp = st["flow"] if flow is None else flow
        a = s.flowed(ph, amp)
        H = s.h
        # fists up into a guard: lift the fist blocks; the upper sleeve stays, so the arm reads as bent
        for gx0, gx1, g, dx in ((s.front_x, s.w, guard[0], 1), (0, s.back_x, guard[1], 0)):
            if g <= 0:
                continue
            y0, y1 = s.neck + 9, s.neck + 17
            blk = a[y0:y1, gx0:gx1].copy()
            a[y0:y1, gx0:gx1][blk[..., 3] > 0] = 0
            # put back anything of the torso that sat behind the fist (sleeve colour fills the gap)
            for yy in range(y1 - g, y1):
                pass
            ty0 = y0 - g
            for yy in range(blk.shape[0]):
                for xx in range(blk.shape[1]):
                    if blk[yy, xx, 3] and 0 <= ty0 + yy < H and 0 <= gx0 + xx + dx < s.w:
                        a[ty0 + yy, gx0 + xx + dx] = blk[yy, xx]
        up = np.zeros_like(a)
        up[:s.hip] = a[:s.hip]
        if lean:  # head and shoulders tip forward: rows above the chest shift right, more at the top
            for y in range(0, s.neck + 6):
                k = lean if y < s.neck - 4 else (lean + 1) // 2 if y < s.neck + 2 else lean // 2
                if k:
                    up[y] = np.roll(up[y], k, axis=0)
                    up[y, :k] = 0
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
        canvas = np.zeros((FH, FW, 4), np.uint8)
        ox = FW // 2 - s.cx
        oy = FOOT - H

        def blit(p, dx, dy):
            ys, xs = np.where(p[..., 3] > 0)
            ty, tx = ys + oy + dy, xs + ox + dx
            ok = (ty >= 0) & (ty < FH) & (tx >= 0) & (tx < FW)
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
                         body_dy=1 if i in (2, 6) else 0, lean=-rig.st["lean"], squash=1, guard=(1, 1)))
    add("walkback", 10, True, back)
    # jump: crouch, push off, tuck rising; fall: legs open, tails lift; land: squat
    add("jump", 14, False, [dict(ph=0, squash=2), dict(ph=1, stance=False, guard=(3, 2)),
                            dict(ph=2, tuck=2, front=(1, -1), back=(-1, 0), stance=False, guard=(4, 2)),
                            dict(ph=3, tuck=3, front=(1, -1), back=(-1, -1), stance=False, guard=(4, 3))])
    add("fall", 8, True, [dict(ph=4, front=(2, -1), back=(-1, 1), stance=False, guard=(2, 1), flow=rig.st["flow"] + 1),
                          dict(ph=5, front=(2, -1), back=(-1, 1), stance=False, guard=(2, 1), flow=rig.st["flow"] + 1)])
    add("land", 20, False, [dict(ph=0, squash=3), dict(ph=1, squash=1)])
    return frames, anims


def main():
    names = sorted(f for f in os.listdir(SRC) if f.startswith("fighter_") and f.endswith(".png"))
    fighters = []
    for f in names:
        n = int(f[8:-4])
        rig = Rig(Image.open(os.path.join(SRC, f)), STANCES.get(n, STANCES[1]))
        frames, anims = animate(rig)
        # the head's square in frame pixels (for portraits): top of the hair down to the chin, centred on the face
        op = rig.src[..., 3] > 0
        top = int(np.where(op.any(axis=1))[0][0])
        face = np.where(op[rig.neck - 8, rig.core_left:])[0] + rig.core_left
        mid = (int(face.min()) + int(face.max())) / 2
        size = rig.neck - top + 3
        ox, oy = FW // 2 - rig.cx, FOOT - rig.h
        head = (int(round(ox + mid - size / 2)), oy + top - 1, size)
        fighters.append((f[:-4], frames, anims, head))
        print(f, rig.w, "x", rig.h, "split", rig.split, len(frames), "frames")
    for old in os.listdir(OUT):
        if old.startswith("fighters_") and old.endswith(".png"):
            os.remove(os.path.join(OUT, old))
    sheets, place = [], {}
    for i in range(0, len(fighters), PER_SHEET):
        group = fighters[i:i + PER_SHEET]
        block = []
        for name, frames, _, _ in group:
            place[name] = (len(sheets) + 1, len(block), len(frames))
            block += frames + [fr.transpose(Image.FLIP_LEFT_RIGHT) for fr in frames]
        rows = math.ceil(len(block) / COLS)
        assert rows * FH <= 1024
        im = Image.new("RGBA", (COLS * FW, rows * FH))
        for j, fr in enumerate(block):
            im.alpha_composite(fr, ((j % COLS) * FW, (j // COLS) * FH))
        im.save(os.path.join(OUT, "fighters_%d.png" % (len(sheets) + 1)))
        sheets.append(len(block))
    L = ["--[[ GENERATED by tools/duel_fighters.py from the user's own fighter drawings: do not edit by hand.",
         "\tSheets: assets/duels/fighters_N.png, FrameW x FrameH frames, Cols per row.",
         "\tFighters[n] = { Sheet, Start (0-based slot), Count; slot Start + Count + i is frame i mirrored (facing left),",
         "\tAnims = { name -> { Fps, Loop, Frames } } }. Drawings face right. ]]",
         "return {",
         "\tFrameW = %d," % FW, "\tFrameH = %d," % FH, "\tCols = %d," % COLS, "\tSheets = %d," % len(sheets),
         "\tFootY = %d, -- the floor line under the soles" % FOOT,
         "\tFighters = {"]
    for name, frames, anims, head in fighters:
        sh, start, count = place[name]
        L.append("\t\t{ -- %s" % name)
        L.append("\t\t\tSheet = %d, Start = %d, Count = %d," % (sh, start, count))
        L.append("\t\t\tHead = { X = %d, Y = %d, Size = %d }, -- head square inside a frame (portraits)" % head)
        L.append("\t\t\tAnims = {")
        for nm, (fps, loop, idx) in anims.items():
            L.append("\t\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
        L.append("\t\t\t},")
        L.append("\t\t},")
    L += ["\t},", "}", ""]
    open(LUA, "w").write("\n".join(L))
    # preview: each fighter's idle frame, then fighter 1's animations in a strip, 4x
    strip = Image.new("RGBA", (FW * 6, FH), (236, 233, 223, 255))
    for i, (_, frames, anims, _) in enumerate(fighters):
        strip.alpha_composite(frames[0], (i * FW, 0))
    strip.resize((FW * 6 * 4, FH * 4), Image.NEAREST).save(os.path.join(OUT, "fighters_lineup.png"))
    _, frames, anims, _ = fighters[0]
    order = [i for nm in ("idle", "walk", "walkback", "jump", "fall", "land") for i in anims[nm][2]]
    reel = Image.new("RGBA", (FW * len(order), FH), (236, 233, 223, 255))
    for k, i in enumerate(order):
        reel.alpha_composite(frames[i - 1], (k * FW, 0))
    reel.resize((reel.width * 3, FH * 3), Image.NEAREST).save(os.path.join(OUT, "fighter_1_frames.png"))
    gif = []
    for nm, reps in (("idle", 3), ("walk", 3), ("walkback", 3), ("jump", 1), ("fall", 3), ("land", 1)):
        fps, _, idx = anims[nm]
        for _ in range(reps):
            for i in idx:
                bg = Image.new("RGBA", (FW, FH), (236, 233, 223, 255))
                bg.alpha_composite(frames[i - 1])
                gif.append((bg.resize((FW * 5, FH * 5), Image.NEAREST).convert("P", palette=Image.ADAPTIVE), int(1000 / fps)))
    gif[0][0].save(os.path.join(OUT, "fighter_1.gif"), save_all=True, append_images=[g for g, _ in gif[1:]], duration=[d for _, d in gif], loop=0, disposal=2)
    print("sheets", sheets)


if __name__ == "__main__":
    main()
