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


class Rig:
    def __init__(s, img):
        a = np.asarray(img.convert("RGBA")).copy()
        s.h, s.w = a.shape[:2]
        s.a = a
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
        # the drawing's own horizontal centre of the body (between the feet) goes to the frame centre
        s.cx = split
        # trailing pieces (hair / headband / sash tails) stream out behind = to the left of the body core
        torso_cols = np.where(op[s.neck + 6])[0]
        s.core_left = torso_cols.min() if len(torso_cols) else s.w // 3
        head_cols = np.where(op[max(0, s.neck - 6)])[0]
        s.head_left = head_cols.min() if len(head_cols) else s.w // 3

    def part(s, y0, y1, x0=0, x1=None):
        x1 = s.w if x1 is None else x1
        p = np.zeros_like(s.a)
        p[y0:y1, x0:x1] = s.a[y0:y1, x0:x1]
        return p

    def frame(s, body_dy=0, back=(0, 0), front=(0, 0), squash=0, sway=0, tuck=0):
        """compose one frame. body_dy moves the upper body (+ = down); back/front move each leg (dx, dy);
        squash removes rows at the knee (crouch); sway shifts trailing pixels; tuck lifts both feet."""
        H = s.h
        up = s.part(0, s.hip)
        legs_top = s.hip - 2  # legs include two rows under the torso so moving them never opens a gap
        back_leg = s.part(legs_top, H, 0, s.split)
        front_leg = s.part(legs_top, H, s.split, None)
        if squash:
            # crouch: drop `squash` rows just above the knee from both legs, shoes stay planted
            for leg in (back_leg, front_leg):
                k = s.knee - 1
                leg[legs_top + squash:k + 1] = leg[legs_top:k + 1 - squash].copy()
                leg[legs_top:legs_top + squash] = 0
        if sway:
            # secondary motion: hair / band tails behind the head and the sash tails trail by `sway` px,
            # more the further out they are
            for y in range(0, s.hip):
                edge = s.head_left + 2 if y < s.neck else s.core_left + 1
                row = up[y].copy()
                for x in range(0, min(edge, s.w)):
                    if row[x, 3]:
                        k = sway if (edge - x) > 3 else int(math.copysign(1, sway)) if abs(sway) > 1 else 0
                        if k:
                            nx = x - k
                            up[y, x] = 0 if up[y, x, 3] and (x + k < 0 or x + k >= s.w or not row[min(s.w - 1, max(0, x + k)), 3]) else up[y, x]
                            if 0 <= nx < s.w and not up[y, nx, 3]:
                                up[y, nx] = row[x]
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

    def add(name, fps, loop, poses):
        idx = []
        for kw in poses:
            frames.append(rig.frame(**kw))
            idx.append(len(frames))
        anims[name] = (fps, loop, idx)

    # idle: slow breath (upper body sinks a pixel), the tails settle and lift a beat later
    add("idle", 7, True, [dict(), dict(sway=1), dict(body_dy=1, sway=1), dict(body_dy=1), dict(body_dy=1, sway=-1), dict(sway=-1)])
    # walk: 8-step cycle; the leg swinging forward lifts, the body dips on each contact, tails stream back
    walk = []
    for i in range(8):
        t = i / 8 * 2 * math.pi
        fdx = round(2 * math.cos(t))
        bdx = -fdx
        flift = -1 if math.sin(t) > 0.3 else 0
        blift = -1 if math.sin(t) < -0.3 else 0
        dip = 1 if i in (0, 4) else 0
        walk.append(dict(front=(fdx, flift), back=(bdx, blift), body_dy=dip, sway=2 if i % 2 == 0 else 1))
    add("walk", 12, True, walk)
    # jump: crouch, push off, tuck rising; fall: legs open, tails lift
    add("jump", 14, False, [dict(squash=2, sway=1), dict(squash=1), dict(tuck=2, front=(1, -1), back=(-1, 0), sway=-1),
                            dict(tuck=3, front=(1, -1), back=(-1, -1), sway=-2)])
    add("fall", 8, True, [dict(front=(2, -1), back=(-1, 1), sway=-2), dict(front=(2, -1), back=(-1, 1), sway=-1)])
    add("land", 20, False, [dict(squash=3, sway=2), dict(squash=1, sway=1)])
    return frames, anims


def main():
    names = sorted(f for f in os.listdir(SRC) if f.startswith("fighter_") and f.endswith(".png"))
    fighters = []
    for f in names:
        rig = Rig(Image.open(os.path.join(SRC, f)))
        frames, anims = animate(rig)
        fighters.append((f[:-4], frames, anims))
        print(f, rig.w, "x", rig.h, "split", rig.split, len(frames), "frames")
    for old in os.listdir(OUT):
        if old.startswith("fighters_") and old.endswith(".png"):
            os.remove(os.path.join(OUT, old))
    sheets, place = [], {}
    for i in range(0, len(fighters), PER_SHEET):
        group = fighters[i:i + PER_SHEET]
        block = []
        for name, frames, _ in group:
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
    for name, frames, anims in fighters:
        sh, start, count = place[name]
        L.append("\t\t{ -- %s" % name)
        L.append("\t\t\tSheet = %d, Start = %d, Count = %d," % (sh, start, count))
        L.append("\t\t\tAnims = {")
        for nm, (fps, loop, idx) in anims.items():
            L.append("\t\t\t\t%s = { Fps = %d, Loop = %s, Frames = { %s } }," % (nm, fps, "true" if loop else "false", ", ".join(map(str, idx))))
        L.append("\t\t\t},")
        L.append("\t\t},")
    L += ["\t},", "}", ""]
    open(LUA, "w").write("\n".join(L))
    # preview: each fighter's idle frame, then fighter 1's animations in a strip, 4x
    strip = Image.new("RGBA", (FW * 6, FH), (236, 233, 223, 255))
    for i, (_, frames, anims) in enumerate(fighters):
        strip.alpha_composite(frames[0], (i * FW, 0))
    strip.resize((FW * 6 * 4, FH * 4), Image.NEAREST).save(os.path.join(OUT, "fighters_lineup.png"))
    _, frames, anims = fighters[0]
    order = [i for nm in ("idle", "walk", "jump", "fall", "land") for i in anims[nm][2]]
    reel = Image.new("RGBA", (FW * len(order), FH), (236, 233, 223, 255))
    for k, i in enumerate(order):
        reel.alpha_composite(frames[i - 1], (k * FW, 0))
    reel.resize((reel.width * 3, FH * 3), Image.NEAREST).save(os.path.join(OUT, "fighter_1_frames.png"))
    gif = []
    for nm, reps in (("idle", 2), ("walk", 3), ("jump", 1), ("fall", 3), ("land", 1)):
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
