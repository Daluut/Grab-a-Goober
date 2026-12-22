"""THE SOAK TEST: leaks, nonsense messages and random play (tests/soak.luau).
Run:  python tests/soak.py [luau] [--seed N] [--part 1|2|3]     anything wrong prints SOAK-FAIL"""
import argparse
import os
import re
import subprocess
import sys

import run_duels

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("luau", nargs="?", default=os.environ.get("LUAU", "luau"))
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--part", type=int, default=0)
    o = ap.parse_args()
    subprocess.run([sys.executable, os.path.join(HERE, "build_duels.py")], check=True, stdout=subprocess.DEVNULL)
    src, whole = (open(os.path.join(HERE, f), encoding="utf-8").read() for f in ("duels.luau", "duels_all.luau"))
    game = whole[: len(whole) - len(src)] + run_duels.boot(src) + "\ndo\n"
    server = open(os.path.join(HERE, "..", "duels", "server", "Main.server.lua"), encoding="utf-8").read()
    names = " ".join(re.findall(r"^function Handlers\.(\w+)", server, re.M))
    os.makedirs(os.path.join(HERE, "parts"), exist_ok=True)
    runs = []
    for k in [o.part] if o.part else (1, 2, 3):
        path = os.path.join(HERE, "parts", f"soak_{k}.luau")
        open(path, "w", encoding="utf-8", newline="\n").write(game + f'SOAK_PART, SOAK_SEED, SOAK_HANDLERS = {k}, {o.seed}, "{names}"\n' + open(os.path.join(HERE, "soak.luau"), encoding="utf-8").read() + "\nend\n")
        runs.append(subprocess.Popen([o.luau, "--codegen", "-O2", path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True))
    bad = 0
    for r in runs:
        out = r.communicate()[0]
        for line in out.splitlines():
            if "SOAK" in line:
                print(line)
                bad += "SOAK-FAIL" in line
        if r.returncode:
            print("SOAK-FAIL stopped early: " + "\n".join(x for x in out.splitlines() if not x.startswith(("PASS", "----")))[-600:])
            bad += 1
    print("SOAK: " + (f"{bad} PROBLEM(S)" if bad else "NOTHING WRONG"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
