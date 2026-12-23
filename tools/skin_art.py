"""PIXEL CLASH: turns the redrawn strips of a skin into its sheet, cell for cell where the fighter's own frames are.

Source: assets/fighters/<name>/skins/<slug>/<name>_<slug>_<animation>.png   (animation names as in duel_fighters_v2.BRIEF)
        one horizontal strip, 128 x 128 a frame, with exactly as many frames as the fighter's own animation
Output: assets/duels/v2/skins/<SkinId>_K.png        upload it, paste the id into the skin's Sheets in SkinDesigns.lua
A strip that is not there (or an animation the fighter has no frames of their own for) keeps the fighter's normal
look; the tool lists every one. Reach, timing and boxes stay the fighter's: this writes pictures only.
Checks: frame size and count, half-transparent pixels, soles on row 120, at most 32 colours. Any error: nothing written.
Run:  python tools/skin_art.py [slug ...]    (--check: only check)
"""
import os
import re
import sys

from PIL import Image

import duel_fighters_v2 as V

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def designs(path=os.path.join(ROOT, "duels", "shared", "SkinDesigns.lua")):
    """-> [ { id, slug, fighter, name, tier, look, extra } ] from the Lua, so the game and the art agree"""
    t = open(path, encoding="utf-8").read()
    pat = r'\{ Id = "(\w+)", Slug = "(\w+)", Fighter = (\d+), Name = "([^"]+)", Tier = "(\w+)".*?Look = "([^"]+)",\s*Extra = "([^"]+)"'
    return [dict(id=a, slug=b, fighter=int(c), name=d, tier=e, look=f, extra=g) for a, b, c, d, e, f, g in re.findall(pat, t, re.S)]


def cells(n, path=os.path.join(ROOT, "duels", "shared", "DuelSheet2.lua")):
    """-> { animation: [(sheet, cell)] } of fighter n"""
    t = open(path, encoding="utf-8").read()
    i = t.index("\t\t[%d] = {" % n)
    j = t.find("\n\t\t[%d] = {" % (n + 1), i)
    out = {}
    for name, frames in re.findall(r"\n\t\t\t\t(\w+) = \{ Loop = \w+,(?: \w+ = [^{,]+,)* Frames = \{ (.*?) \} \}?, Durations", t[i:j if j > 0 else None]):
        out[name] = [(int(a), int(b)) for a, b in re.findall(r"\{ (\d+), (\d+) \}?", frames + " }")]
    return out


def page(n, s, path=os.path.join(ROOT, "duels", "shared", "DuelSheet2.lua")):
    """what sheet s of fighter n is called after its number: "2", or "new_1" for art drawn later"""
    t = open(path, encoding="utf-8").read()
    i = t.index("\t\t[%d] = {" % n)
    j = t.find("\n\t\t[%d] = {" % (n + 1), i)
    m = re.search(r"\n\t\t\tNew = (\d+)", t[i:j if j > 0 else None])
    return f"new_{s - int(m[1]) + 1}" if m and s >= int(m[1]) else str(s)


def build(skin, art, base, out, check_only=False, at=None):
    """-> (errors, notes)"""
    folder = V.FOLDERS[skin["fighter"] - 1]
    who = folder.split("_", 1)[1]
    d = os.path.join(art, who, "skins", skin["slug"])
    rep, notes, at = V.Report(), [], at or cells(skin["fighter"])
    files = sorted(f for f in os.listdir(d) if f.endswith(".png")) if os.path.isdir(d) else []
    strips, pre = {}, f"{who}_{skin['slug']}_"
    for f in files:
        short = f[len(pre):-4] if f.startswith(pre) else None
        if short in V.CUTSCENE:
            notes.append(f"{f}: a cutscene picture, not part of the sheet")
            continue
        if short not in V.BRIEF:
            rep.err(f, f"should be called {pre}<animation>.png")
            continue
        slot = V.BRIEF[short]
        frs = V.frames_of(os.path.join(d, f), rep, f)
        if not frs:
            continue
        if slot not in at:
            rep.err(f, "the fighter has no such animation yet: draw the fighter's own first")
            continue
        if len(frs) != len(at[slot]):
            rep.err(f, f"has {len(frs)} frames; the fighter's own has {len(at[slot])}")
            continue
        for i, fr in enumerate(frs, start=1):
            V.check_frame(fr, rep, f"{f} frame {i}", V.ANIMS[slot][3] is True, short == "idle")
        strips[slot] = frs
    if not strips and not rep.errors:
        return [f"{skin['id']}: no strips in {os.path.relpath(d, ROOT)}"], notes
    n = len(V.colours([f for frs in strips.values() for f in frs]))
    if n > V.MAX_COLOURS:
        rep.err(skin["id"], f"uses {n} colours; the limit is {V.MAX_COLOURS}")
    if rep.errors:
        return rep.errors, notes + rep.warnings
    pages = {s: Image.open(os.path.join(base, f"fighter_{folder[:2]}_{page(skin['fighter'], s)}.png")).convert("RGBA") for s in {c[0] for cs in at.values() for c in cs} if s == 1 or not any(k.startswith("ult_") and (s, c) in at[k] for k in at for c in range(64))}
    done = set()
    for slot, frs in strips.items():
        for (s, c), fr in zip(at[slot], frs):
            if s in pages:
                pages[s].paste(fr, (c % V.COLS * V.FW, c // V.COLS * V.FH))
                done.add((s, c))
    left = sorted(a for a, cs in at.items() if any(s in pages and (s, c) not in done for s, c in cs))
    if left:
        notes.append(f"{skin['id']}: still the normal look in: {', '.join(left)}")
    if not check_only:
        os.makedirs(out, exist_ok=True)
        for s, img in pages.items():
            img.save(os.path.join(out, f"{skin['id']}_{page(skin['fighter'], s)}.png"))
            notes.append(f"wrote {skin['id']}_{page(skin['fighter'], s)}.png")
    return [], notes


def main(argv):
    only = {a for a in argv if not a.startswith("-")}
    bad = 0
    for sk in designs():
        who = V.FOLDERS[sk["fighter"] - 1].split("_", 1)[1]
        if only and sk["slug"] not in only or not only and not os.path.isdir(os.path.join(ROOT, "assets", "fighters", who, "skins", sk["slug"])):
            continue
        errs, notes = build(sk, os.path.join(ROOT, "assets", "fighters"), os.path.join(ROOT, "assets", "duels", "v2"), os.path.join(ROOT, "assets", "duels", "v2", "skins"), "--check" in argv)
        print("\n".join(notes + errs))
        bad += len(errs)
    if not only and not bad:
        print("done (skins without a folder of strips are skipped)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
