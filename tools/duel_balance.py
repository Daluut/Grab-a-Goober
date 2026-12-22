"""BALANCE: every fighter against every other, CPU against CPU, on the real server scripts in the test world.
  python3 tools/duel_balance.py [path to luau] [--bouts 200] [--level Normal] [--only KAGE,KODI]
Each fighter plays at least --bouts bouts (one round each, sides swapped every other bout). Prints the win rate of
every fighter and flags those outside 45 to 55 per cent, and writes docs/BALANCE.md with the full table.
What it can and cannot tell: the CPU plays every fighter with the same habits, so this finds numbers that are plainly
off (damage, reach, speed), not how strong a fighter is in good hands.
"""
import argparse
import math
import os
import re
import subprocess
import sys
import time

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path.insert(0, os.path.join(ROOT, "tests"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("luau", nargs="?", default=os.environ.get("LUAU", "luau"))
    ap.add_argument("--bouts", type=int, default=200)
    ap.add_argument("--level", default="Normal")
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--out", default=os.path.join(ROOT, "docs", "BALANCE.md"))
    o = ap.parse_args()
    cfg = open(os.path.join(ROOT, "duels", "shared", "DuelConfig.lua"), encoding="utf-8").read()
    names = re.findall(r'Name = "([A-Z]+)"', cfg[cfg.index("DuelConfig.Roster = {"):])[:17]
    n = len(names)
    only = [names.index(x) + 1 for x in o.only.upper().split(",") if x]
    each = math.ceil(o.bouts / (n - 1))
    jobs = [(a, b, k) for k in range(1, each + 1) for a in range(1, n + 1) for b in range(a + 1, n + 1) if not only or a in only or b in only]
    subprocess.run([sys.executable, os.path.join(ROOT, "tests", "build_duels.py")], check=True, stdout=subprocess.DEVNULL)
    whole = open(os.path.join(ROOT, "tests", "duels_all.luau"), encoding="utf-8").read()
    src = open(os.path.join(ROOT, "tests", "duels.luau"), encoding="utf-8").read()
    boot = src[: src.index("local Players = E.__service")]  # the server only: no client is drawn
    bouts = open(os.path.join(ROOT, "tests", "balance_duels.luau"), encoding="utf-8").read()
    out = os.path.join(ROOT, "tests", "parts")
    os.makedirs(out, exist_ok=True)
    t0, runs = time.time(), []
    for i in range(o.jobs):
        pairs = "local PAIRS = { " + ", ".join("{ %d, %d, %d }" % j for j in jobs[i:: o.jobs]) + " }\n"
        path = os.path.join(out, f"balance_{i + 1}.luau")
        open(path, "w", encoding="utf-8", newline="\n").write(whole[: len(whole) - len(src)] + boot + pairs + f'local LEVEL, SEED = "{o.level}", {o.seed * 100 + i}\n' + bouts)
        log = open(path[:-5] + ".log", "w")
        runs.append((log, subprocess.Popen([o.luau, "--codegen", "-O2", path], stdout=log, stderr=subprocess.STDOUT)))
    won, played, versus, secs, draws = [0] * (n + 1), [0] * (n + 1), {}, 0, 0
    for log, proc in runs:
        proc.wait()
        log.close()
        text = open(log.name, encoding="utf-8", errors="replace").read()
        end = re.search(r"^ERRORS\t(\d+)\t(.*)$", text, re.M)
        if not end or end.group(1) != "0":
            print("PROBLEM:", end.group(0)[:400] if end else text[-600:])
        for a, b, w, t in re.findall(r"^BOUT\t(\d+)\t(\d+)\t(\d+)\t([\d.]+)$", text, re.M):
            a, b, w = int(a), int(b), int(w)
            secs += float(t)
            played[a] += 1
            played[b] += 1
            draws += w == 0
            for x in (a, b):
                won[x] += 1 if w == x else 0.5 if w == 0 else 0
            v = versus.setdefault((a, b), [0, 0])
            v[0] += 1
            v[1] += 1 if w == a else 0.5 if w == 0 else 0
    total = sum(played) // 2
    rows, off = [], []
    for i in range(1, n + 1):
        if not played[i] or (only and i not in only):
            continue
        rate = 100 * won[i] / played[i]
        flag = "" if 45 <= rate <= 55 else "HIGH" if rate > 55 else "LOW"
        if flag:
            off.append(names[i - 1])
        rows.append((rate, names[i - 1], played[i], flag))
    rows.sort(reverse=True)
    for rate, name, p, flag in rows:
        print(f"{name:10} {rate:5.1f}%  ({p} bouts)  {flag}")
    print(f"{total} bouts, {draws} draws, {secs / max(1, total):.0f} s each, {time.time() - t0:.0f} s to run; outside 45-55%: {', '.join(off) or 'none'}")
    if only:
        return
    with open(o.out, "w", encoding="utf-8", newline="\n") as f:
        f.write("# Balance: CPU against CPU\n\n")
        f.write(f"Made by `tools/duel_balance.py` (CPU level {o.level}, {total} one-round bouts on the real server scripts in the test world, {draws} draws, {secs / max(1, total):.0f} s each on average).\n")
        f.write("The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.\n\n")
        f.write("| Fighter | Bouts | Win rate | Flag (outside 45-55%) |\n|---|---|---|---|\n")
        for rate, name, p, flag in rows:
            f.write(f"| {name} | {p} | {rate:.1f}% | {flag} |\n")
        f.write("\n## One against another (row's win rate against column)\n\n| | " + " | ".join(names) + " |\n|---|" + "---|" * n + "\n")
        for i in range(1, n + 1):
            cells = []
            for j in range(1, n + 1):
                v = versus.get((min(i, j), max(i, j)))
                r = v and v[1] / v[0]
                cells.append("" if i == j or v is None else f"{100 * (r if i < j else 1 - r):.0f}")
            f.write(f"| {names[i - 1]} | " + " | ".join(cells) + " |\n")


if __name__ == "__main__":
    main()
