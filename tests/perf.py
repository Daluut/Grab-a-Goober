"""THE LAG METER: what the game does every frame, screen by screen (tests/perf.luau explains the columns).
Run:  python tests/perf.py [luau] [--top N]     N = also list the lines of code behind the numbers"""
import argparse
import os
import subprocess
import sys

import run_duels

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("luau", nargs="?", default=os.environ.get("LUAU", "luau"))
    ap.add_argument("--top", type=int, default=0)
    ap.add_argument("--part", type=int, default=0)
    o = ap.parse_args()
    subprocess.run([sys.executable, os.path.join(HERE, "build_duels.py")], check=True, stdout=subprocess.DEVNULL)
    src, whole = (open(os.path.join(HERE, f), encoding="utf-8").read() for f in ("duels.luau", "duels_all.luau"))
    game = whole[: len(whole) - len(src)] + run_duels.boot(src) + "\ndo\n"
    os.makedirs(os.path.join(HERE, "parts"), exist_ok=True)
    runs = []
    for k in [o.part] if o.part else (1, 2, 3, 4):
        path = os.path.join(HERE, "parts", f"perf_{k}.luau")
        open(path, "w", encoding="utf-8", newline="\n").write(game + f"PERF_PART, PERF_TOP = {k}, {o.top}\n" + open(os.path.join(HERE, "perf.luau"), encoding="utf-8").read() + "\nend\n")
        runs.append(subprocess.Popen([o.luau, "--codegen", "-O2", path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True))
    print(f"{'scene':28}{'ms avg':>8}{'ms worst':>10}{'changed':>9}{'rewrites':>10}{'created':>9}{'objects':>9}   (each frame; script time on this computer)")
    bad = 0
    for r in runs:
        for line in r.communicate()[0].splitlines():
            if line.startswith("PERF|"):
                n, *v = line[5:].split("|")
                print(f"{n:28}{v[0]:>8}{v[1]:>10}{v[2]:>9}{v[3]:>10}{v[4]:>9}{v[5]:>9}")
            elif o.top and line.startswith("   ") or "ERROR" in line or ".luau:" in line:
                print(line[:200])
        bad += r.returncode != 0
    return bad


if __name__ == "__main__":
    sys.exit(main())
