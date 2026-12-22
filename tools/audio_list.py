"""Every sound and track the game uses, its config key and whether it has an id yet:  python3 tools/audio_list.py
Reads duels/shared/DuelConfig.lua (Sfx, SfxStandIn, Music) and duels/shared/Maps/*.lua; writes docs/AUDIO_LIST.md.
"""
import glob
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = open(os.path.join(ROOT, "duels/shared/DuelConfig.lua")).read()


def table(name):
    i = CFG.index(name + " = {")
    depth, j = 0, CFG.index("{", i)
    for k in range(j, len(CFG)):
        depth += {"{": 1, "}": -1}.get(CFG[k], 0)
        if depth == 0:
            return re.sub(r"--.*", "", CFG[j:k])


def path(*tries):
    for p in tries:
        if os.path.exists(os.path.join(ROOT, p)):
            return "`%s`" % p
    return "**not made yet**"


def state(n):
    return "set" if int(n) else "**needs an id**"


snake = lambda k: re.sub(r"(?<=[a-z])(?=[A-Z])", "_", k).lower()
stand = dict((a, "%s at pitch %s" % (b, c)) for a, b, c in re.findall(r'(\w+) = \{ "(\w+)", ([\d.]+) \}', table("DuelConfig.SfxStandIn")))
out, need = [], 0
rows = re.findall(r"(\w+) = (\d+)", table("DuelConfig.Sfx"))
out += ["## Sounds: `DuelConfig.Sfx` in `duels/shared/DuelConfig.lua`", "", "| Key | File | Status | Until then |", "|---|---|---|---|"]
for k, n in rows:
    need += n == "0"
    f = path("assets/duels/audio/sfx/%s.ogg" % snake(k), "assets/duels/sfx/%s.wav" % snake(k))
    out.append("| %s | %s | %s | %s |" % (k, f, state(n), stand.get(k, "silent") if n == "0" else ""))
music = re.findall(r"(\w+) = (\d+)", table("DuelConfig.Music"))
out += ["", "## Music: `DuelConfig.Music` in the same file", "", "| Key | File | Status |", "|---|---|---|"]
for k, n in music:
    need += n == "0"
    out.append("| %s | %s | %s |" % (k, path("assets/duels/audio/music/%s.ogg" % k.lower()), state(n)))
out += ["", "## Stages: `Music` and `Ambience` in `duels/shared/Maps/<Stage>.lua`", "", "| Stage | Track | Status | Ambience loop | Status |", "|---|---|---|---|---|"]
maps = 0
for f in sorted(glob.glob(os.path.join(ROOT, "duels/shared/Maps/*.lua"))):
    t, name = open(f).read(), os.path.basename(f)[:-4]
    m, a = re.search(r"^\tMusic = (\d+)", t, re.M), re.search(r"^\tAmbience = (\d+)", t, re.M)
    if not (m and a):
        continue
    maps += 1
    need += (m[1] == "0") + (a[1] == "0")
    own = path("assets/duels/audio/music/stage_%s.ogg" % name)
    if own.startswith("**") and int(m[1]):
        own = "borrowed from a retired stage"
    elif "retired" in re.search(r"^\tMusic = .*", t, re.M)[0]:  # its own theme is made, but the id is still another stage's
        need += 1
        own += " (made; until its id is pasted a retired stage's theme plays)"
        m = [m[0], "0"]
    out.append("| %s | %s | %s | %s | %s |" % (name, own, state(m[1]), path("assets/duels/audio/ambience/amb_%s.ogg" % name), state(a[1]) if int(a[1]) else "silent, " + state(0)))
total = len(rows) + len(music) + 2 * maps
head = ["# AUDIO LIST", "", "Made by `tools/audio_list.py`: run it again after pasting ids.", "%d sounds and tracks, %d still need an id. Nothing breaks without one." % (total, need), ""]
open(os.path.join(ROOT, "docs/AUDIO_LIST.md"), "w").write("\n".join(head + out) + "\n")
print(head[3])
