"""XP curve check: how long does an average player take to reach each level?

Assumptions (edit these when playtest data arrives):
- seconds per kill = fight time (enemy HP / your damage per second) + SEEK seconds walking to the next enemy
- the player fights the best enemy their level allows (where they are 1-3 levels above it)
- each world's quests are done once, on top of grinding
- average Potential 10 (+20% XP), style bonus +15% from decent combos

Targets: level 12 (Shinobi Mistwood) ~2 hours, level 22 (raid) ~6 hours.
Usage: python tools/balance.py [A power base]   -> tries XPToNext(l) = A * l^power + base  (Config.XPCurve)
"""
import sys

SEEK = 5.0
XP_MULT = 1.2 * 1.15
# (min level, enemy hp, enemy def, xp, world quest xp granted when entering this band)
BANDS = [
    (1, 110, 1, 22, 120 + 180),        # Thug       (+ First Steps, Combo)
    (3, 170, 3, 34, 300 + 150),        # Bandit     (+ Bandit Trouble, Know Your Power)
    (5, 160, 3, 45, 450),              # Ki Student (+ Valley Master)
    (8, 320, 10, 75, 700 + 1500),      # Iron Monk  (+ Iron Discipline, Bandit King)
    (12, 380, 10, 120, 1800 + 2500),   # Mist Genin (+ Shadows, Combo25)
    (15, 340, 9, 135, 2400),           # Shuriken Ace
    (18, 900, 18, 210, 3000 + 6000),   # Swamp Ogre (+ Ogre Hunt, Shogun)
]

def dps(level):
    stat = 6 + (level - 1) * 1.8        # about 60% of points go into the main stat
    atk = 8 + stat * 2 + level
    return 0.9 * atk * 3.2              # ~3.2 light hits per second with the chain

def band(level):
    best = BANDS[0]
    for b in BANDS:
        if level >= b[0]:
            best = b
    return best

def simulate(A, power, base, target=30):
    t, level, xp, claimed = 0.0, 1, 0.0, set()
    times = {}
    while level < target:
        bd = band(level)
        if bd[0] not in claimed:
            claimed.add(bd[0])
            xp += bd[4] * XP_MULT
        dmg = 0.9 * (8 + (6 + (level - 1) * 1.8) * 2 + level) * 100 / (100 + 3 * bd[2])
        fight = bd[1] / (dmg * 3.2)
        t += fight + SEEK
        xp += bd[3] * XP_MULT
        need = A * level ** power + base
        while xp >= need:
            xp -= need
            level += 1
            times[level] = t / 3600
            need = A * level ** power + base
    return times

if __name__ == "__main__":
    A, power, base = (float(x) for x in sys.argv[1:4]) if len(sys.argv) >= 4 else (265, 1.8, 100)
    times = simulate(A, power, base)
    for lv in (5, 8, 12, 15, 18, 22, 25, 30):
        if lv in times:
            print(f"level {lv:2d}: {times[lv]:5.2f} h")
