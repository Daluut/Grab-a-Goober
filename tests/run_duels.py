"""Runs the Anime Duels suite in parts, side by side:  python3 tests/run_duels.py [path to luau]

tests/duels.luau is one script. Its first part (up to the COMBAT CLIENT section) is a story in which every
section needs the one before it; after that each section starts afresh. So:
  part 1   everything up to the "PART SPLIT" mark
  part 2+  the same boot, then a run of neighbouring sections after the mark
Every section runs in exactly one part (checked here), and the closing whole-run check runs in every part.
Prints each failure and one last line, and exits 1 if anything failed.  --whole runs it the old way, in one go.
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
SPLIT = "-- PART SPLIT"
BOOT = 'errors("input")\n'  # the boot every part shares ends here
CLOSE = "do -- the whole run:"
PARTS = 5  # after the first

# what the later sections use from the skipped middle
PRELUDE = '''
local Menu = env.require(cfolder.Menu)
local UISound = env.require(cfolder.UISound)
local gui = p1.PlayerGui:FindFirstChild("DuelMenu")
local hud = p1.PlayerGui:FindFirstChild("DuelHud")
local Profile = env.require(sfolder.Profile)
local ShopScreen = env.require(cfolder.ShopScreen)
local UIS = E.game:GetService("UserInputService")
local ss = gui.Select.Stage
local msr = gui.Main.Stage.Right
local MM = env.require(sfolder.MatchManager)
local Sec = env.require(sfolder.Security)
local MatchLinkC = env.require(cfolder.MatchLink)
env.require(sfolder.SafeStore).Config.Backoff = 0.2 -- (as the data safety section leaves it)
local FighterView = env.require(cfolder.FighterView)
local CB, MV, RD = DuelConfig.Combat, DuelConfig.Moves, DuelConfig.Rounds
local Settings = env.require(sfolder.Settings)
local MatchScreens = env.require(cfolder.MatchScreens)
local DuelMusic = env.require(cfolder.DuelMusic)
local Sparring = env.require(sfolder.Sparring)
local Tutorial = env.require(cfolder.Tutorial)
'''


def boot(src):
    """the boot every part shares, with the helpers and names later sections use (tests/shots.py starts here too)"""
    head = src.split(SPLIT, 1)[0]
    b = head[: head.index(BOOT) + len(BOOT)]
    # the helper functions the skipped middle defines (they only define, so they can go in as they are)
    return b + PRELUDE + "".join(re.findall(r"^local function .*?^end\n", head[len(b):], re.M | re.S)) + "E.__STEP(4)\n"


def cut(src):
    """-> [the source of each part]"""
    head, rest = src.split(SPLIT, 1)
    body, close = rest[: rest.index(CLOSE)], rest[rest.index(CLOSE):]
    body = body[body.index("\n") + 1:]
    first = body.index("\ndo\n") + 1
    shared, body = body[:first], body[first:]
    # top-level blocks: "do" ... "end" at the left margin, each with the comment lines above the next one
    blocks = [b for b in re.split(r"(?<=\nend\n)", body) if b.strip()]
    # neighbours stay together, in order: a few sections lean on what the one before them left behind
    share, total, sofar = [[] for _ in range(PARTS)], sum(map(len, blocks)), 0
    k = 0
    for b in blocks:
        if "NEEDS THE SECTION ABOVE" not in b:
            k = min(PARTS - 1, sofar * PARTS // total)
        share[k].append(b)
        sofar += len(b)
    assert sum(map(len, share)) == len(blocks)
    # (the later sections test the skins themselves, so there they are all released; the first part starts as shipped)
    return [head + close] + [boot(src) + "releaseSkins(true)\n" + shared + "".join(s) + close for s in share]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    luau = args[0] if args else os.environ.get("LUAU", "luau")
    subprocess.run([sys.executable, os.path.join(HERE, "build_duels.py")], check=True, stdout=subprocess.DEVNULL)
    whole = open(os.path.join(HERE, "duels_all.luau"), encoding="utf-8").read()
    src = open(os.path.join(HERE, "duels.luau"), encoding="utf-8").read()
    game = whole[: len(whole) - len(src)]
    parts = [src] if "--whole" in sys.argv else cut(src)
    out = os.path.join(HERE, "parts")
    os.makedirs(out, exist_ok=True)
    t0, runs = time.time(), []
    for i, p in enumerate(parts):
        path = os.path.join(out, f"duels_{i + 1}.luau")
        open(path, "w", encoding="utf-8", newline="\n").write(game + p)
        log = open(path[:-5] + ".log", "w")
        runs.append((log, subprocess.Popen([luau, "--codegen", "-O2", path], stdout=log, stderr=subprocess.STDOUT)))
    bad, passed = 0, 0
    took = {}
    while len(took) < len(runs):  # how long each part ran, so an uneven split shows
        for i, (_, proc) in enumerate(runs):
            if i not in took and proc.poll() is not None:
                took[i] = time.time() - t0
        time.sleep(0.05)
    for i, (log, proc) in enumerate(runs):
        log.close()
        text = open(log.name, encoding="utf-8", errors="replace").read()
        passed += len(re.findall(r"^PASS", text, re.M))
        fails = re.findall(r"^FAIL.*", text, re.M) + [m for m in re.findall(r"^---- .*", text, re.M) if not m.endswith(": 0 errors")]
        if "DUELS:" not in text:
            fails.append("part stopped early: " + "\n".join(re.findall(r"^\[string.*$|^\./tests.*$", text, re.M)[:6]))
        for f in fails:
            print(f"[part {i + 1}] {f}")
        bad += len(fails)
    print(f"DUELS: {'ALL CHECKS PASSED' if not bad else str(bad) + ' PROBLEM(S)'} ({passed} passed, parts of {' + '.join(f'{took[i]:.0f}' for i in sorted(took))} s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
