"""Anime Duels fighters, v2 art (ART_SPEC.md section 1): checks the strips, packs them into sheets and writes
duels/shared/DuelSheet2.lua. The old sheets (tools/duel_fighters.py, DuelSheet.lua) are not touched: both
formats run side by side and each fighter switches to v2 once its sheets are uploaded.

Source: assets/duels/source/v2/NN_name/<anim>.png   one horizontal strip per animation, 128 x 128 frames,
        facing right, soles on row FOOT (120) for frames on the ground, body centre near column 64.
        Optional assets/duels/source/v2/NN_name/anims.json to set timing and events per animation:
          { "J1": { "durations": [0.05, 0.05, 0.08, 0.1, 0.1], "impact": 3, "loop": false,
                    "events": { "3": ["hit"], "2": ["swing"] } } }
        and "_clean" to clear leftover background pockets (a flat patch of the old background colour shut
        inside the outline, e.g. between an arm and a weapon) from every frame of that fighter:
          "_clean": [ { "colour": [245, 223, 195], "min": 45, "maxlight": 0.7 } ]
        A patch of exactly that colour, at least "min" pixels, whose rim is mostly dark (at most "maxlight"
        of its neighbours light) becomes transparent. Skin, teeth and highlights of the same colour sit among
        light neighbours and stay.
Output: assets/duels/v2/fighter_NN_K.png   1024 x 1024 sheets, 8 x 8 frames (no mirrored copies)
        duels/shared/DuelSheet2.lua         (generated; only fighters with the full must-have list, where an
                                            animation not drawn yet borrows another's frames: see BORROW)
Checks (a clear message and exit code 1 on any error): frame size, empty frames, half-transparent pixels,
colour count, the sole baseline on ground frames, the body roughly centred, unknown file names.
Fixes: an in-place animation (STEADY) whose feet slide one way through the loop is re-anchored so the
feet stay on the idle's column (no sliding on the select screen); "_clean" pockets are cleared.

Run:  python tools/duel_fighters_v2.py            check + pack + write the Lua
      python tools/duel_fighters_v2.py --check    only check, write nothing
      --src DIR --out DIR --lua FILE              other folders (the tests use these)
"""
import argparse
import difflib
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FW = FH = 128
FOOT = 120            # the soles' lowest pixel row on the ground
CENTER = 64           # the body's centre column
CENTER_SLACK = 14     # how far the idle body's centre may drift from CENTER (warning only)
COLS = 8              # 8 x 8 frames of 128 = one 1024 x 1024 sheet
PER_SHEET = COLS * COLS
MAX_COLOURS = 24
RATIO = 2             # fighter pixels per arena pixel (the body keeps its size in studs)
STAND_H = 126         # every fighter stands this tall in fighter pixels (= the old art's 63 arena pixels):
                      # Scale = STAND_H / idle height, so art drawn smaller or larger still matches the rest

FOLDERS = ["01_kodi", "02_volt", "03_ganto", "04_odo", "05_brakka", "06_seiryu", "07_marlo", "08_nyx",
           "09_rime", "10_lin", "11_tink", "12_aurel", "13_pip", "14_grimhold", "15_tesshin", "16_kage",
           "17_vesper"]

# name -> (frames per second, loop, impact frame or None, on the ground)
MUST = {
    "idleA": (8, True, None, True), "walkA": (12, True, None, True), "walkbackA": (10, True, None, True),
    "jump_start": (16, False, None, True), "rise": (10, False, None, False), "fall": (8, True, None, False),
    "land": (16, False, None, True), "crouch_idle": (6, True, None, True),
    "dodge_forward": (14, False, None, True), "dodge_back": (14, False, None, True),
    "J1": (14, False, 3, True), "J2": (14, False, 3, True), "J3": (14, False, 4, True),
    "Air": (14, False, 3, False), "Air2": (14, False, 3, False), "Launch": (14, False, 4, True),
    "Spike": (14, False, 3, False), "special1": (14, False, 4, None), "special2": (14, False, 4, None),
    "ult_start": (10, False, None, None), "ult_loop": (16, True, None, None), "ult_end": (12, False, 2, None),
    "block_hold": (8, True, None, True), "block_hit": (14, False, None, True),
    "hurt_light": (12, False, None, True), "hurt_heavy": (12, False, None, None), "hurt_air": (10, False, None, False),
    "knockdown": (10, False, None, None), "getup": (10, False, None, True), "victory": (8, False, None, True),
    "defeat": (8, False, None, None),
}
SECOND = {
    "idleB": (8, True, None, True), "walkB": (12, True, None, True), "walkbackB": (10, True, None, True),
    "switch": (12, False, None, True), "idle_bored": (8, False, None, True), "idle_lowhp": (6, True, None, True),
    "idle_charged": (8, True, None, True), "run": (14, True, None, True), "run_stop": (14, False, None, True),
    "turn": (14, False, None, True), "crouch_down": (16, False, None, True), "apex": (10, False, None, False),
    "doublejump": (14, False, None, False), "fastfall": (10, True, None, False), "air_dodge": (14, False, None, False),
    "crouch_light": (14, False, 2, True), "forward_light": (14, False, 3, True), "up_light": (14, False, 3, True),
    "forward_heavy": (14, False, 4, True), "sweep": (14, False, 4, True), "air_up": (14, False, 3, False),
    "throw": (12, False, 2, True), "throw_whiff": (12, False, None, True), "thrown": (10, False, None, None),
    "block_start": (16, False, None, True), "parry": (14, False, None, True), "guard_break": (10, False, None, True),
    "hurt_low": (12, False, None, True), "getup_roll": (12, False, None, True), "intro": (8, False, None, True),
    "taunt": (8, False, None, True), "timeover": (8, False, None, True),
    "J3_B": (14, False, 4, True), "special1_B": (14, False, 4, None), "special2_B": (14, False, 4, None),
}
ANIMS = dict(MUST, **SECOND)
# A must-have animation that is not drawn yet BORROWS the frames of the first one in its list that is
# (":rev" plays them backwards). So a fighter can go in with a small set of drawings; every animation drawn
# later simply replaces its borrowed stand-in. Only idleA can never be borrowed.
BORROW = {
    "walkA": ["walkbackA:rev", "idleA"], "walkbackA": ["walkA:rev", "idleA"],
    "jump_start": ["land", "crouch_idle", "idleA"], "rise": ["fall", "jump_start", "idleA"],
    "fall": ["rise", "idleA"], "land": ["jump_start", "crouch_idle", "idleA"],
    "crouch_idle": ["land", "jump_start", "block_hold", "idleA"],
    "dodge_forward": ["dodge_back:rev", "special1", "walkA"], "dodge_back": ["dodge_forward:rev", "walkbackA", "walkA:rev"],
    "J1": ["J2", "J3", "Air"], "J2": ["J1", "J3", "Air2"], "J3": ["J2", "J1", "special1"],
    "Air": ["Air2", "J1", "Spike"], "Air2": ["Air", "J2", "Spike"],
    "Launch": ["special2", "J3", "J2"], "Spike": ["Air2", "Air", "J3"],
    "special1": ["J3", "Launch", "J1"], "special2": ["Launch", "J3", "J1"],
    "ult_start": ["victory", "special1", "J3"], "ult_loop": ["J1", "J2", "J3"], "ult_end": ["J3", "special1", "J1"],
    "block_hold": ["block_hit", "crouch_idle", "idleA"], "block_hit": ["block_hold", "hurt_light", "idleA"],
    "hurt_light": ["hurt_heavy", "block_hit", "hurt_air"], "hurt_heavy": ["hurt_light", "hurt_air"],
    "hurt_air": ["hurt_heavy", "hurt_light"],
    "knockdown": ["defeat", "hurt_heavy", "hurt_light"], "getup": ["knockdown:rev", "land", "crouch_idle"],
    "defeat": ["knockdown", "hurt_heavy"], "victory": ["ult_start", "idleA"],
}
EXTRAS = {"projectile", "portrait", "select", "ending"}  # other files in the folder, packed by other tools
STEP = {"walkA", "walkB", "walkbackA", "walkbackB", "run"}
EVENTS = {"hit", "step", "swing", "trail_on", "trail_off"}
STEADY = {"idleA", "idleB", "victory", "crouch_idle", "block_hold", "taunt", "idle_lowhp", "idle_charged"}
FACE_SHARE = 0.46     # the roster/HUD face square is this share of the idle height
SLIDE_MIN = 6         # feet drifting this many columns one way through an in-place animation = sliding


class Report:
    def __init__(self):
        self.errors, self.warnings = [], []

    def err(self, where, msg):
        self.errors.append(f"ERROR  {where}: {msg}")

    def warn(self, where, msg):
        self.warnings.append(f"warn   {where}: {msg}")


def frames_of(path, rep, where):
    img = Image.open(path)
    if img.mode != "RGBA":
        img = img.convert("RGBA")
    w, h = img.size
    if h != FH or w % FW != 0 or w == 0:
        rep.err(where, f"is {w} x {h}; a strip must be {FH} px tall and a multiple of {FW} px wide "
                       f"(N frames of {FW} x {FH} side by side)")
        return []
    out = []
    for i in range(w // FW):
        out.append(img.crop((i * FW, 0, (i + 1) * FW, FH)))
    return out


def check_frame(fr, rep, where, ground, centre):
    px = fr.load()
    soft, first, opaque_rows, cols = 0, None, [], []
    for y in range(FH):
        for x in range(FW):
            a = px[x, y][3]
            if 0 < a < 255:
                soft += 1
                if first is None:
                    first = (x, y)
            elif a == 255:
                opaque_rows.append(y)
                cols.append(x)
    if soft:
        rep.err(where, f"{soft} half-transparent pixel(s), first at x={first[0]} y={first[1]}: every pixel must be "
                       f"fully opaque or fully transparent (turn off anti-aliasing / soft brushes)")
    if not opaque_rows:
        rep.err(where, "is empty (no opaque pixels)")
        return None
    bottom = max(opaque_rows)
    if ground and bottom != FOOT:
        rep.err(where, f"lowest opaque pixel is on row {bottom}; frames on the ground need the soles on row {FOOT}")
    if centre:
        mid = (min(cols) + max(cols)) / 2
        if abs(mid - CENTER) > CENTER_SLACK:
            rep.warn(where, f"the body's centre is near column {mid:.0f}; keep it near column {CENTER}")
    return min(opaque_rows), min(cols), max(cols)


def feet_x(fr):
    """Centre column of the feet band (the rows just above the soles), or None."""
    box = fr.crop((0, FOOT - 12, FW, FOOT + 1)).getbbox()
    return None if not box else (box[0] + box[2]) / 2


def steady(frames, target):
    """Re-anchor an in-place animation whose feet slide one way: every frame moves sideways so the feet
    sit on `target`. Frames that only shuffle a foot (no steady drift) are left as drawn."""
    xs = [feet_x(f) for f in frames]
    if len(frames) < 3 or None in xs:
        return frames, 0
    steps = [b - a for a, b in zip(xs, xs[1:])]
    one_way = all(d <= -1 for d in steps) or all(d >= 1 for d in steps)  # a slide moves every frame
    if not one_way or abs(xs[-1] - xs[0]) < SLIDE_MIN:
        return frames, 0
    out = []
    for f, x in zip(frames, xs):
        dx = round(target - x)
        box = f.getbbox()
        dx = max(-box[0], min(FW - box[2], dx))  # never push art off the frame
        g = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        g.paste(f, (dx, 0))
        out.append(g)
    return out, abs(xs[-1] - xs[0])


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def clean(fr, specs):
    """Clear leftover background pockets (see "_clean" above). Returns the pixel count cleared."""
    px, cleared = fr.load(), 0
    for spec in specs:
        col, minn, maxlight = tuple(spec["colour"]), int(spec.get("min", 45)), float(spec.get("maxlight", 0.7))
        seen = set()
        for y in range(FH):
            for x in range(FW):
                if (x, y) in seen or px[x, y][3] == 0 or px[x, y][:3] != col:
                    continue
                pts, stack = [], [(x, y)]
                seen.add((x, y))
                while stack:
                    a, b = stack.pop()
                    pts.append((a, b))
                    for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                        if 0 <= q[0] < FW and 0 <= q[1] < FH and q not in seen and px[q][3] and px[q][:3] == col:
                            seen.add(q)
                            stack.append(q)
                if len(pts) < minn:
                    continue
                inside, rim = set(pts), []
                for a, b in pts:
                    for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                        if q not in inside:
                            rim.append(px[q] if 0 <= q[0] < FW and 0 <= q[1] < FH else (0, 0, 0, 0))
                light = sum(1 for p in rim if p[3] and lum(p) > 150) / max(1, len(rim))
                if light <= maxlight:
                    for p in pts:
                        px[p] = (0, 0, 0, 0)
                    cleared += len(pts)
    return cleared


def colours(frames):
    seen = set()
    for fr in frames:
        for r, g, b, a in (fr.get_flattened_data() if hasattr(fr, "get_flattened_data") else fr.getdata()):
            if a == 255:
                seen.add((r, g, b))
    return seen


def timing(name, n, override):
    fps, loop, impact, _ = ANIMS[name]
    durations = [round(1 / fps, 4)] * n
    events = {}
    if impact:
        impact = min(impact, n)
        events.setdefault(impact, []).append("hit")
        if impact > 1:
            events.setdefault(impact - 1, []).extend(["swing", "trail_on"])
        if impact < n:
            events.setdefault(impact + 1, []).append("trail_off")
    if name in STEP and n >= 2:
        events.setdefault(1, []).append("step")
        events.setdefault(n // 2 + 1, []).append("step")
    if override:
        if "durations" in override:
            d = override["durations"]
            if len(d) != n or not all(isinstance(x, (int, float)) and x > 0 for x in d):
                raise ValueError(f"durations must be {n} positive numbers")
            durations = [round(float(x), 4) for x in d]
        if "loop" in override:
            loop = bool(override["loop"])
        if "impact" in override:
            impact = int(override["impact"])
            if not 1 <= impact <= n:
                raise ValueError(f"impact must be a frame from 1 to {n}")
        if "events" in override:
            events = {}
            for k, names in override["events"].items():
                i = int(k)
                if not 1 <= i <= n:
                    raise ValueError(f"event frame {i} is outside 1..{n}")
                for e in names:
                    if e not in EVENTS:
                        raise ValueError(f"unknown event '{e}' (use {', '.join(sorted(EVENTS))})")
                events[i] = list(names)
    return durations, loop, impact, events


def lua_list(xs):
    return "{ " + ", ".join(xs) + " }"


def build(src, out, lua, check_only):
    rep = Report()
    fighters = {}
    if not os.path.isdir(src):
        print(f"no v2 art yet ({src} does not exist): writing an empty DuelSheet2")
    for idx, folder in enumerate(FOLDERS, start=1):
        d = os.path.join(src, folder)
        if not os.path.isdir(d):
            continue
        override = {}
        jpath = os.path.join(d, "anims.json")
        if os.path.exists(jpath):
            try:
                override = json.load(open(jpath, encoding="utf-8"))
            except ValueError as e:
                rep.err(f"{folder}/anims.json", f"is not valid JSON ({e})")
        anims = {}
        for fname in sorted(os.listdir(d)):
            base, ext = os.path.splitext(fname)
            if ext.lower() != ".png":
                continue
            if base in EXTRAS:
                continue
            if base not in ANIMS:
                close = [a for a in ANIMS if a.lower() == base.lower()] or sorted(a for a in ANIMS if a.lower().startswith(base.lower())) or difflib.get_close_matches(base, list(ANIMS), 1, 0.6)
                hint = f" (did you mean '{close[0]}'? names are case-sensitive)" if close else ""
                rep.err(f"{folder}/{fname}", f"is not an animation name from ART_SPEC.md 1.3{hint}")
                continue
            frs = frames_of(os.path.join(d, fname), rep, f"{folder}/{fname}")
            if not frs:
                continue
            ground = ANIMS[base][3]
            for i, fr in enumerate(frs, start=1):
                check_frame(fr, rep, f"{folder}/{fname} frame {i}", ground is True, base == "idleA")
            anims[base] = frs
        if not anims:
            continue
        specs = override.get("_clean") or []
        if specs:
            n = sum(clean(fr, specs) for frs in anims.values() for fr in frs)
            print(f"{folder}: cleared {n} px of leftover background")
        if "idleA" in anims:  # in-place animations keep their feet on the idle's column (see STEADY)
            anims["idleA"], drift = steady(anims["idleA"], CENTER)
            if drift:
                print(f"{folder}/idleA: feet slid {drift:.0f} px through the loop, re-anchored")
            base = feet_x(anims["idleA"][0])
            for name in sorted(STEADY - {"idleA"}):
                if name in anims and base is not None:
                    anims[name], drift = steady(anims[name], base)
                    if drift:
                        print(f"{folder}/{name}: feet slid {drift:.0f} px through the loop, re-anchored")
        cs = colours([f for frs in anims.values() for f in frs])
        if len(cs) > MAX_COLOURS:
            rep.err(folder, f"uses {len(cs)} colours; the limit is {MAX_COLOURS} per fighter (3 shades per material)")
        if "idleA" in anims:  # borrow stand-ins until every must-have animation has frames (see BORROW)
            borrowed = {}
            for _ in range(3):
                for name in MUST:
                    if name in anims:
                        continue
                    for cand in BORROW.get(name, []):
                        src_name, _, how = cand.partition(":")
                        if src_name in anims:
                            frs = anims[src_name]
                            anims[name] = list(reversed(frs)) if how == "rev" else list(frs)
                            borrowed[name] = cand
                            break
            if borrowed:
                rep.warn(folder, "not drawn yet, borrowing: " + ", ".join(f"{k} <- {v}" for k, v in borrowed.items()))
        missing = [a for a in MUST if a not in anims]
        fighters[idx] = {"folder": folder, "anims": anims, "missing": missing, "override": override}

    for msg in rep.warnings:
        print(msg)
    if rep.errors:
        for msg in rep.errors:
            print(msg)
        print(f"\n{len(rep.errors)} problem(s): fix them and run again. Nothing was written.")
        return 1
    if check_only:
        for idx, f in sorted(fighters.items()):
            state = "complete" if not f["missing"] else "missing " + ", ".join(f["missing"])
            print(f"{f['folder']}: OK ({state})")
        return 0

    os.makedirs(out, exist_ok=True)
    entries, uploads = [], []
    for idx, f in sorted(fighters.items()):
        if f["missing"]:
            print(f"{f['folder']}: not packed yet, the must-have list still needs: {', '.join(f['missing'])}")
            continue
        order = [a for a in ANIMS if a in f["anims"]]
        cells, sheets, seen = [], [], {}
        packed = 0
        for a in order:
            for fr in f["anims"][a]:
                key = fr.tobytes()  # a frame used twice (or borrowed) is packed once and shared
                if a == "idleA":  # ...except in the idle: it keeps its own cells, so a held, breathing idle
                    key = (a, len(cells))  # (tools/classic_v2.py IDLE_FROM) leaves the sheet's layout as it was
                if key not in seen:
                    s, c = packed // PER_SHEET, packed % PER_SHEET
                    if s == len(sheets):
                        sheets.append(Image.new("RGBA", (COLS * FW, COLS * FH), (0, 0, 0, 0)))
                    sheets[s].paste(fr, ((c % COLS) * FW, (c // COLS) * FH))
                    seen[key] = (s + 1, c)
                    packed += 1
                cells.append(seen[key])
        for s, img in enumerate(sheets, start=1):
            name = f"fighter_{f['folder'][:2]}_{s}.png"
            img.save(os.path.join(out, name))
            uploads.append(f"DuelConfig.Art.V2[{idx}].Sheets[{s}] = <image id of assets/duels/v2/{name}>")
        # the head square for portraits and crops, the same framing for everyone (head and a bit of the upper
        # body): the "face" crop (Head.Size * 1.15) is FACE_SHARE of the idle's height, centred on the head's
        # mass (the densest columns of the top band, so a weapon held high does not pull it aside)
        fr0 = f["anims"]["idleA"][0]
        box0 = fr0.getbbox()
        top, tall = box0[1], box0[3] - box0[1]
        side = int(tall * FACE_SHARE)
        band = fr0.crop((0, top, FW, top + int(tall * 0.22))).load()
        cols = [sum(1 for y in range(int(tall * 0.22)) if band[x, y][3]) for x in range(FW)]
        win = int(side * 0.7)
        best = max(range(0, FW - win), key=lambda x: sum(cols[x:x + win]))
        cx = best + win / 2
        size = max(16, round(side / 1.15))
        bbox = (round(cx - size / 2), 0)
        top = max(0, top - 2 - int(size * 0.02))
        idle_box = f["anims"]["idleA"][0].getbbox()
        scale = round(min(1.6, max(0.8, STAND_H / max(1, idle_box[3] - idle_box[1]))), 3) if idle_box else 1
        lines = [f"\t\t[{idx}] = {{ -- {f['folder']}",
                 f"\t\t\tSheets = {len(sheets)},",
                 f"\t\t\tScale = {scale}, -- drawn this much larger so the idle stands {STAND_H} px tall like everyone",
                 f"\t\t\tHead = {{ X = {bbox[0]}, Y = {top}, Size = {size} }},",
                 "\t\t\tAnims = {"]
        k = 0
        for a in order:
            n = len(f["anims"][a])
            try:
                durations, loop, impact, events = timing(a, n, f["override"].get(a))
            except ValueError as e:
                print(f"ERROR  {f['folder']}/anims.json {a}: {e}")
                return 1
            frames = lua_list(["{ %d, %d }" % cells[k + i] for i in range(n)])
            k += n
            parts = [f"Loop = {'true' if loop else 'false'}", f"Frames = {frames}",
                     f"Durations = {lua_list([repr(x) for x in durations])}"]
            if impact:
                parts.insert(1, f"Impact = {impact}")
            if events:
                ev = ", ".join(f"[{i}] = {lua_list(['\"%s\"' % e for e in names])}" for i, names in sorted(events.items()))
                parts.append(f"Events = {{ {ev} }}")
            lines.append(f"\t\t\t\t{a} = {{ {', '.join(parts)} }},")
        lines += ["\t\t\t},", "\t\t},"]
        entries.append("\n".join(lines))

    body = "\n".join(entries)
    text = f"""--[[ GENERATED by tools/duel_fighters_v2.py from assets/duels/source/v2 (ART_SPEC.md): do not edit by hand.
	v2 fighter art: FrameW x FrameH frames, Cols x Cols per 1024 sheet (assets/duels/v2/fighter_NN_K.png), soles on
	row FootY, body on column CenterX, Ratio fighter pixels per arena pixel. No mirrored copies (SpriteSet flips).
	Fighters[n] = {{ Sheets = count, Scale (drawn size: the idle stands as tall as everyone), Head, Anims = {{ name -> {{ Loop, Impact?, Frames = {{ {{ sheet, cell }} }},
	Durations = {{ seconds per frame }}, Events? = {{ [frame] = {{ "hit" | "step" | "swing" | "trail_on" | "trail_off" }} }} }} }} }}
	Only fighters with the whole must-have list are here; the rest keep the old art. ]]
return {{
	FrameW = {FW},
	FrameH = {FH},
	Cols = {COLS},
	FootY = {FOOT},
	CenterX = {CENTER},
	Ratio = {RATIO},
	Fighters = {{
{body}
	}},
}}
"""
    with open(lua, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    print(f"wrote {os.path.relpath(lua, ROOT)} ({len(entries)} fighter(s) on v2)")
    if uploads:
        print("\nUpload these images and paste their ids into duels/shared/DuelConfig.lua:")
        for u in uploads:
            print("  " + u)
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(ROOT, "assets", "duels", "source", "v2"))
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "duels", "v2"))
    ap.add_argument("--lua", default=os.path.join(ROOT, "duels", "shared", "DuelSheet2.lua"))
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    sys.exit(build(a.src, a.out, a.lua, a.check))


if __name__ == "__main__":
    main()
