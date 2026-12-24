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
Also:   assets/fighters/<name>/<name>_<anim>.png  the same strips under the names in BRIEF (idle, walk, light_1,
        grab_throw ...); these win over the folder above, so new art can arrive one file at a time.
        They go on sheets of their own (fighter_NN_new_K.png, DuelConfig.Art.V2[n].New), so a sheet that is already
        uploaded never changes; until New has its id the fighter keeps what it showed before.
        For every frame the body box (Hurt) and for impact frames the Hit box are measured and written out.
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
MAX_COLOURS = 32
RATIO = 2             # fighter pixels per arena pixel (the body keeps its size in studs)
STAND_H = 112         # how tall new art should stand (about; the checks warn when an idle is far from it).
                      # Every fighter is drawn at scale 1, never stretched to match: a stretch such as 1.105
                      # makes some pixels wider than others, which is what looked blurry
STAND_SLACK = 16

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
    "idle_bored": (8, False, None, True), "idle_lowhp": (6, True, None, True),
    "idle_charged": (8, True, None, True), "run": (14, True, None, None), "run_stop": (14, False, None, True),
    "turn": (14, False, None, True), "crouch_down": (16, False, None, True), "apex": (10, False, None, False),
    "doublejump": (14, False, None, False), "fastfall": (10, True, None, False), "air_dodge": (14, False, None, False),
    "crouch_light": (14, False, 2, True), "forward_light": (14, False, 3, True), "up_light": (14, False, 3, True),
    "forward_heavy": (14, False, 4, True), "sweep": (14, False, 4, True), "air_up": (14, False, 3, False),
    "throw": (12, False, 2, True), "throw_whiff": (12, False, None, True), "thrown": (10, False, None, None),
    "block_start": (16, False, None, True), "parry": (14, False, None, True), "guard_break": (10, False, None, True),
    "hurt_low": (12, False, None, True), "getup_roll": (12, False, None, True), "intro": (8, False, None, None),
    "taunt": (8, False, None, True), "timeover": (8, False, None, True),
}
# added with the 128 px brief (HANDOFF.md): packed after everything above, so no uploaded cell ever moves
THIRD = {
    "grab_start": (24, False, None, True), "grab_miss": (10, False, None, True), "grab_connect": (16, False, None, True),
    "grab_throw": (14, False, 5, True), "grabbed": (10, True, None, None), "crouch_up": (16, False, None, True),
    "crouch_block": (8, True, None, True), "heavy": (14, False, 5, True), "dash_attack": (16, False, 3, True),
    "knockback": (12, False, None, None), "downed": (8, False, None, None),
}
ANIMS = dict(MUST, **SECOND, **THIRD)
# The brief's own file names (assets/fighters/<name>/<name>_<anim>.png) -> the animation each one is.
# A file there replaces the frames of the same animation from assets/duels/source/v2.
BRIEF = {
    "idle": "idleA", "walk": "walkA", "run": "run", "run_stop": "run_stop", "turn": "turn", "jump_start": "jump_start",
    "rise": "rise", "apex": "apex", "fall": "fall", "land": "land", "crouch_down": "crouch_down",
    "crouch_idle": "crouch_idle", "crouch_up": "crouch_up", "block": "block_hold", "crouch_block": "crouch_block",
    "hurt_high": "hurt_light", "hurt_low": "hurt_low", "hurt_air": "hurt_air", "knockback": "knockback",
    "knockdown": "knockdown", "getup": "getup", "light_1": "J1", "light_2": "J2", "light_3": "J3", "heavy": "heavy",
    "launcher": "Launch", "low": "crouch_light", "sweep": "sweep", "air_light": "Air", "air_heavy": "Spike",
    "dash": "dodge_forward", "dash_attack": "dash_attack", "grab_start": "grab_start", "grab_miss": "grab_miss",
    "grab_connect": "grab_connect", "grab_throw": "grab_throw", "grabbed": "grabbed", "thrown": "thrown",
    "ability_1": "special1", "ability_2": "special2", "ult_start": "ult_start", "ult_loop": "ult_loop",
    "ult_end": "ult_end", "intro": "intro", "taunt": "taunt", "victory": "victory", "defeat": "defeat",
    "timeover": "timeover",
}
# (not asked for by the brief, but a file by this name works: tools/classic_v2.py --again makes them)
BRIEF_MORE = {"walkback": "walkbackA", "dash_back": "dodge_back", "block_hit": "block_hit", "hurt_heavy": "hurt_heavy", "downed": "downed"}
# the order NEW art is packed in, the order it is asked for: each batch lands after the last one, so a sheet that is
# full never changes again and is uploaded once (new frames only fill the last sheet, or start another)
NEW_ORDER = ["run", "heavy", "grab_start", "grab_miss", "grab_connect", "grab_throw", "turn", "apex", "crouch_down",
             "crouch_block", "hurt_low", "getup", "grabbed", "thrown", "Launch", "crouch_light", "sweep", "Air", "Air2",
             "Spike", "dash_attack", "special1", "special2", "ult_start", "ult_loop", "ult_end", "run_stop", "hurt_air",
             "knockback", "intro", "taunt", "timeover"]
# art redone after a fighter's new sheets were uploaded: on a sheet of its own after them, so none of those changes
LATER = {"01_kodi": ["idleA"], "02_volt": ["idleA"], "08_nyx": ["idleA"]}  # (tools/idle_life.py)
CUTSCENE = {"portrait_full", "portrait_hurt", "bust_ult", "eyes_closeup", "name_card"}  # packed by other tools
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
# THE ULTIMATES (DuelConfig.Ultimates holds their timing and hits; tests check the two agree): every fighter's
# ult_start / ult_loop / ult_end are put together here, frame by frame, from their own drawn poses:
#   (strip, frame index from 0, seconds[, "hit"])   "hit" marks the frame a blow / shot / cast happens on.
# ult_start plays across the move's Startup, ult_loop across Active (its seconds add up to Active exactly),
# ult_end across Recovery. ULT_ART strips are drawn just for an ultimate: their frames go on an EXTRA sheet
# (fighter_NN_2.png) so sheet 1, already uploaded, stays exactly as it is; until the extra sheet is uploaded each
# such frame shows the STAND_IN pose named for it (SpriteSet picks; tools/ult_art.py makes those strips).
ULT_ART = {"ult_power", "ult_claws", "ult_palm"}
STAND_IN = {
    "02_volt": {("ult_power", 0): ("J3", 0), ("ult_power", 1): ("block_hold", 0)},
    "01_kodi": {("ult_claws", 0): ("J2", 0), ("ult_claws", 1): ("J2", 3)},
    "10_lin": {("ult_palm", 0): ("J2", 0), ("ult_palm", 1): ("dodge_forward", 3), ("ult_palm", 2): ("J3", 6)},
}
ULT = {
    "01_kodi": {  # WINTER BEAR: feral crouch, double-claw swipe, upward claw, overhead claw
        "ult_start": [("crouch_idle", 0, .2), ("ult_claws", 0, .25)],
        "ult_loop": [("ult_claws", 1, .3, "hit"), ("J1", 1, .3, "hit"), ("J1", 2, .6, "hit")],
        "ult_end": [("J1", 3, .3), ("J2", 5, .3)]},
    "02_volt": {  # FULL DISCHARGE: power up, lunge, one electrified punch
        "ult_start": [("ult_power", 0, .3), ("ult_power", 1, .4)],
        "ult_loop": [("dodge_forward", 1, .12), ("dodge_forward", 2, .14), ("J3", 3, .24, "hit")],
        "ult_end": [("J3", 4, .25), ("J3", 5, .25), ("J3", 6, .3)]},
    "03_ganto": {  # HUNDRED PALM SUTRA: Iron Prayer, three fast palms, the big palm
        "ult_start": [("victory", 2, .25), ("victory", 3, .3)],
        "ult_loop": [("J1", 0, .05), ("J1", 1, .11, "hit"), ("J2", 1, .05), ("J2", 2, .11, "hit"), ("J1", 0, .05),
                     ("J1", 1, .11, "hit"), ("J3", 2, .06), ("J3", 3, .31, "hit")],
        "ult_end": [("J3", 4, .2), ("J3", 5, .2), ("J3", 6, .2)]},
    "04_odo": {  # WORLDROOT: two swings of the staff, then it goes into the floor and the tree comes up
        "ult_start": [("J3", 0, .24), ("J3", 1, .24)],
        "ult_loop": [("J1", 1, .06), ("J1", 2, .24, "hit"), ("J2", 3, .22, "hit"), ("J3", 2, .1), ("J3", 3, .38, "hit")],
        "ult_end": [("J3", 4, .3), ("J3", 6, .3)]},
    "05_brakka": {  # HEIRLOOM: a cut, a second one, then the big chop
        "ult_start": [("J2", 0, .24), ("J1", 0, .24)],
        "ult_loop": [("J1", 1, .06), ("J1", 2, .24, "hit"), ("J3", 3, .22, "hit"), ("J2", 2, .1), ("J2", 3, .38, "hit")],
        "ult_end": [("J2", 4, .3), ("J2", 5, .3)]},
    "06_seiryu": {  # SILVER SUTRA STORM: the scroll opens, three seals
        "ult_start": [("J1", 0, .2), ("J1", 1, .3)],
        "ult_loop": [("J1", 1, .1), ("J3", 3, .15, "hit"), ("J1", 1, .1), ("J3", 3, .15, "hit"), ("J1", 1, .1), ("J3", 3, .3, "hit")],
        "ult_end": [("J3", 5, .3), ("J3", 6, .3)]},
    "07_marlo": {  # BURN THE BLOCK: lantern swing, a punch, the lantern strike
        "ult_start": [("J1", 0, .48)],
        "ult_loop": [("J1", 1, .06), ("J1", 2, .24, "hit"), ("J2", 4, .22, "hit"), ("J3", 2, .1), ("J3", 3, .38, "hit")],
        "ult_end": [("J3", 4, .2), ("J3", 5, .2), ("J3", 6, .2)]},
    "08_nyx": {  # FEEDBACK LOOP: the glove charges, one electric blast
        "ult_start": [("block_hold", 0, .55)],
        "ult_loop": [("J3", 2, .08), ("J3", 3, .32, "hit")],
        "ult_end": [("J3", 4, .3), ("J3", 5, .25)]},
    "09_rime": {  # WHITE SILENCE: sword raised, one fast horizontal cut, an ice wave
        "ult_start": [("J1", 0, .6)],
        "ult_loop": [("J2", 0, .5, "hit")],
        "ult_end": [("J2", 4, .3), ("J2", 5, .4)]},
    "10_lin": {  # RINGING BELLS: the charm on its cord, then the palm
        "ult_start": [("J1", 0, .4)],
        "ult_loop": [("J1", 1, .1), ("J1", 2, .3, "hit"), ("ult_palm", 0, .2), ("ult_palm", 1, .4, "hit")],
        "ult_end": [("ult_palm", 2, .6)]},
    "11_tink": {  # SCRAP TITAN: wound up while the scrap flies in, the swing across, the smash
        "ult_start": [("J1", 0, .2), ("J3", 0, .35)],
        "ult_loop": [("J1", 1, .05), ("J1", 2, .3, "hit"), ("J3", 1, .1), ("J3", 2, .08), ("J3", 3, .27, "hit")],
        "ult_end": [("J3", 4, .2), ("J3", 5, .2), ("J3", 6, .25)]},
    "12_aurel": {  # DAWNBREAKER: a cut, a second one, then the big one
        "ult_start": [("J1", 0, .24), ("J2", 2, .24)],
        "ult_loop": [("J1", 1, .06), ("J1", 2, .24, "hit"), ("J2", 4, .22, "hit"), ("J3", 3, .1), ("J3", 4, .38, "hit")],
        "ult_end": [("J3", 5, .3), ("J3", 6, .3)]},
    "13_pip": {  # THE FINAL CHAPTER: the book opens, one ink shot (the ink hand strikes where it lands)
        "ult_start": [("victory", 0, .2), ("victory", 2, .3)],
        "ult_loop": [("J1", 1, .08), ("J1", 2, .62, "hit")],
        "ult_end": [("J1", 3, .4), ("J3", 6, .4)]},
    "14_grimhold": {  # BREAK THE GATE: level, up, the gate shuts on them, then the leap that breaks it
        "ult_start": [("rise", 0, .48)],
        "ult_loop": [("J3", 2, .28, "hit"), ("victory", 2, .3, "hit"), ("J3", 1, .18), ("rise", 0, .16), ("victory", 2, .32, "hit")],
        "ult_end": [("victory", 3, .3), ("J3", 6, .3)]},
    "15_tesshin": {  # ONE BREATH: three cuts, the sword away, and the last one on the click
        "ult_start": [("J2", 0, .25), ("J2", 1, .25)],
        "ult_loop": [("J1", 2, .24, "hit"), ("J2", 2, .24, "hit"), ("J3", 3, .24, "hit"), ("J3", 5, .32), ("J3", 6, .16, "hit")],
        "ult_end": [("J3", 6, .6)]},
    "16_kage": {  # NIGHT WITHOUT MOON: shadow crouch, lunge, one crossing cut
        "ult_start": [("crouch_idle", 0, .4)],
        "ult_loop": [("dodge_forward", 1, .08), ("dodge_forward", 2, .08), ("J3", 2, .06), ("J3", 3, .28, "hit")],
        "ult_end": [("J3", 5, .3), ("J3", 6, .3)]},
    "17_vesper": {  # LAST CALL: knives fanned, three quick throws, one hard throw
        "ult_start": [("J1", 0, .4)],
        "ult_loop": [("J1", 1, .1), ("J1", 2, .15, "hit"), ("J2", 2, .15, "hit"), ("J1", 2, .25, "hit"), ("J3", 2, .1), ("J3", 3, .25, "hit")],
        "ult_end": [("J3", 5, .3), ("J3", 6, .3)]},
}
EXTRAS = {"projectile", "portrait", "select", "ending"}  # other files in the folder, packed by other tools
STEP = {"walkA", "walkbackA", "run"}
EVENTS = {"hit", "step", "swing", "whoosh", "trail_on", "trail_off", "grab_attach", "shake", "flash"}
STEADY = {"idleA", "victory", "crouch_idle", "block_hold", "taunt", "idle_lowhp", "idle_charged"}
# animations drawn facing LEFT in the source art (every other frame faces right): played flipped (Flip = true),
# so the sheets stay as uploaded
FACES_LEFT = {"05_brakka": {"block_hold", "block_hit"}}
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


def boxes(fr, impact):
    """The frame's hurtbox [x0, y0, x1, y1] in frame pixels, and for an impact frame its hitbox.
    HURT is the body, not the weapon: the block of columns around the body's centre that are at least a
    third as full as the fullest one. HIT is what reaches past the front of the body on this frame."""
    a = fr.getchannel("A").load()
    count = [sum(1 for y in range(FH) if a[x, y] > 127) for x in range(FW)]
    if not any(count):
        return None, None
    lo_, hi_ = max(0, CENTER - 24), min(FW, CENTER + 24)
    peak = max(range(lo_, hi_), key=lambda x: count[x]) if any(count[lo_:hi_]) else max(range(FW), key=lambda x: count[x])
    need = count[peak] / 3
    x0 = x1 = peak
    while x0 > 0 and count[x0 - 1] >= need:
        x0 -= 1
    while x1 < FW - 1 and count[x1 + 1] >= need:
        x1 += 1
    rows = [y for y in range(FH) if any(a[x, y] > 127 for x in range(x0, x1 + 1))]
    hurt = [x0, rows[0], x1 + 1, rows[-1] + 1]
    if not impact:
        return hurt, None
    front = [(x, y) for x in range(x1 + 1, FW) for y in range(FH) if a[x, y] > 127]
    if len(front) < 12:  # nothing sticks out (a stand-in frame): the front half of the chest
        h = hurt[3] - hurt[1]
        return hurt, [(x0 + x1) // 2, hurt[1] + h // 5, x1 + 1, hurt[1] + h * 3 // 5]
    xs, ys = [p[0] for p in front], [p[1] for p in front]
    return hurt, [(x0 + x1) // 2, min(ys), max(xs) + 1, max(ys) + 1]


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
    if override and "impact" in override:
        impact = int(override["impact"])
        if not 1 <= impact <= n:
            raise ValueError(f"impact must be a frame from 1 to {n}")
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


def brief_files(new, folder):
    """{ animation: path } of the files under assets/fighters/<name>/ (names checked by build)"""
    name = folder.split("_", 1)[1]
    d = os.path.join(new, name) if new else ""
    if not d or not os.path.isdir(d):
        return name, d, []
    return name, d, sorted(f for f in os.listdir(d) if f.lower().endswith(".png"))


def new_order(fresh, folder=None):
    last = [a for a in LATER.get(folder, []) if a in fresh]
    names = [a for a in NEW_ORDER if a in fresh] + [a for a in ANIMS if a in fresh and a not in NEW_ORDER]
    return [a for a in names if a not in last] + last


def build(src, out, lua, check_only, new=None):
    rep = Report()
    fighters = {}
    if not os.path.isdir(src):
        print(f"no v2 art yet ({src} does not exist): writing an empty DuelSheet2")
    for idx, folder in enumerate(FOLDERS, start=1):
        d = os.path.join(src, folder)
        who, newd, newfiles = brief_files(new, folder)
        if not os.path.isdir(d) and not newfiles:
            continue
        override = {}
        jpath = os.path.join(d, "anims.json")
        if os.path.exists(jpath):
            try:
                override = json.load(open(jpath, encoding="utf-8"))
            except ValueError as e:
                rep.err(f"{folder}/anims.json", f"is not valid JSON ({e})")
        anims, ult_art, fresh = {}, {}, {}
        for fname in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            base, ext = os.path.splitext(fname)
            if ext.lower() != ".png":
                continue
            if base in EXTRAS:
                continue
            if base in ULT_ART:  # drawn only for an ultimate (see ULT): kept aside, used by the recipe
                frs = frames_of(os.path.join(d, fname), rep, f"{folder}/{fname}")
                if frs:
                    ult_art[base] = frs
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
        for fname in newfiles:  # the brief's folder: <name>_<anim>.png
            where = f"fighters/{who}/{fname}"
            base = os.path.splitext(fname)[0]
            short = base[len(who) + 1:] if base.startswith(who + "_") else None
            if short in CUTSCENE:
                continue
            if short not in BRIEF and short not in BRIEF_MORE:
                close = difflib.get_close_matches(short or base, list(BRIEF), 1, 0.5)
                rep.err(where, f"should be called {who}_<animation>.png" + (f" (did you mean '{who}_{close[0]}.png'?)" if close else ""))
                continue
            frs = frames_of(os.path.join(newd, fname), rep, where)
            if not frs:
                continue
            slot = BRIEF.get(short) or BRIEF_MORE[short]
            for i, fr in enumerate(frs, start=1):
                check_frame(fr, rep, f"{where} frame {i}", ANIMS[slot][3] is True, short == "idle")
            if short == "idle" and frs[0].getbbox():
                b = frs[0].getbbox()
                if abs(b[3] - b[1] - STAND_H) > STAND_SLACK:
                    rep.warn(where, f"stands {b[3] - b[1]} px tall; about {STAND_H} matches the others")
            (fresh if os.path.isdir(d) else anims)[slot] = frs
        if "Air" in fresh and "Air2" not in anims:  # the second hit in the air: the same drawing until it has its own
            fresh["Air2"] = list(fresh["Air"])
        newj = os.path.join(newd, "anims.json") if newd else ""
        if newj and os.path.exists(newj):
            try:
                for k, v in json.load(open(newj, encoding="utf-8")).items():
                    override[BRIEF.get(k, k)] = v
            except ValueError as e:
                rep.err(f"fighters/{who}/anims.json", f"is not valid JSON ({e})")
        if not anims:
            continue
        specs = override.get("_clean") or []
        if specs:
            n = sum(clean(fr, specs) for frs in [*anims.values(), *fresh.values()] for fr in frs)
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
                if name in fresh and base is not None:
                    fresh[name], _ = steady(fresh[name], base)
        cs = colours([f for frs in [*anims.values(), *fresh.values()] for f in frs])
        if anims and set(anims) <= set(fresh):  # every older drawing has a newer one: the two are never seen together
            cs = max((colours([f for frs in some.values() for f in frs]) for some in (anims, fresh)), key=len)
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
        ult, layout = {}, {}
        if folder in ULT and "idleA" in anims:
            for name, steps in ULT[folder].items():
                frs, durs, hits, stand = [], [], [], []
                for k, step in enumerate(steps):
                    strip, i, sec = step[0], step[1], step[2]
                    pool = ult_art if strip in ULT_ART else anims
                    if strip not in pool or not 0 <= i < len(pool[strip]):
                        rep.err(folder, f"ULT {name} step {k + 1}: {strip} frame {i} is not drawn")
                        continue
                    frs.append(pool[strip][i])
                    durs.append(sec)
                    if len(step) > 3 and step[3] == "hit":
                        hits.append(k + 1)
                    if strip in ULT_ART:
                        alt = STAND_IN.get(folder, {}).get((strip, i))
                        if not alt or alt[0] not in anims:
                            rep.err(folder, f"ULT {name}: {strip} frame {i} needs a STAND_IN pose")
                            continue
                        stand.append((k + 1, anims[alt[0]][alt[1]]))
                layout[name] = anims.get(name, [])  # what it borrowed before: packed first, so no cell moves
                anims[name] = frs
                ult[name] = {"durations": durs, "hits": hits, "stand": stand, "extra": [k + 1 for k, st in enumerate(steps) if st[0] in ULT_ART]}
        missing = [a for a in MUST if a not in anims]
        fighters[idx] = {"folder": folder, "anims": anims, "missing": missing, "override": override, "ult": ult, "layout": layout, "fresh": fresh}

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
        later = []  # (index in cells, frame): ultimate-only frames, packed after everything on their own sheet
        def place(fr):
            nonlocal packed
            s, c = packed // PER_SHEET, packed % PER_SHEET
            if s == len(sheets):
                sheets.append(Image.new("RGBA", (COLS * FW, COLS * FH), (0, 0, 0, 0)))
            sheets[s].paste(fr, ((c % COLS) * FW, (c // COLS) * FH))
            packed += 1
            return (s + 1, c)
        for a in order:
            for fr in f["layout"].get(a, []):  # (the uploaded sheet keeps every cell where it was)
                if fr.tobytes() not in seen:
                    seen[fr.tobytes()] = place(fr)
            extra = set(f["ult"].get(a, {}).get("extra", []))
            for n_, fr in enumerate(f["anims"][a], start=1):
                key = fr.tobytes()  # a frame used twice (or borrowed) is packed once and shared
                if a == "idleA":  # ...except in the idle: it keeps its own cells, so a held, breathing idle
                    key = (a, len(cells))  # (tools/classic_v2.py IDLE_FROM) leaves the sheet's layout as it was
                if n_ in extra and key not in seen:
                    later.append((len(cells), key, fr))
                    cells.append(None)
                    continue
                if key not in seen:
                    s, c = packed // PER_SHEET, packed % PER_SHEET
                    if s == len(sheets):
                        sheets.append(Image.new("RGBA", (COLS * FW, COLS * FH), (0, 0, 0, 0)))
                    sheets[s].paste(fr, ((c % COLS) * FW, (c // COLS) * FH))
                    seen[key] = (s + 1, c)
                    packed += 1
                cells.append(seen[key])
        base_sheets = len(sheets)
        stand_cells = {}  # STAND_IN poses are drawn frames already on sheet 1
        for a, u in f["ult"].items():
            for k, fr in u["stand"]:
                stand_cells[(a, k)] = seen.get(fr.tobytes())
        if later:
            sheets.append(Image.new("RGBA", (COLS * FW, COLS * FH), (0, 0, 0, 0)))
            c = 0
            for at, key, fr in later:
                if key not in seen:
                    sheets[-1].paste(fr, ((c % COLS) * FW, (c // COLS) * FH))
                    seen[key] = (len(sheets), c)
                    c += 1
                cells[at] = seen[key]
        first_new, new_seen, new_cells = len(sheets) + 1, {}, {}
        news = []
        at = 0  # the next free cell on the new sheets
        # "held": drawings since replaced (assets/fighters/<name>/held/). Their cells stay filled, so the uploaded sheets do
        # not change; the new drawings of those animations go together on one more sheet at the very end
        who, held = f["folder"].split("_", 1)[1], {}
        hold = os.path.join(ROOT, "assets", "fighters", who, "held")
        for fname in sorted(os.listdir(hold)) if os.path.isdir(hold) else []:
            held[BRIEF[os.path.splitext(fname)[0][len(who) + 1:]]] = frames_of(os.path.join(hold, fname), rep, f"{who}/held/{fname}")
        order_new = new_order(f["fresh"], f["folder"])
        redone = [a for a in order_new if a in held]
        later_new = [a for a in LATER.get(f["folder"], []) if a in f["fresh"]]
        for a in order_new + [("redone", a) for a in redone]:
            pics, a = (held.get(a) or f["fresh"][a], a) if isinstance(a, str) else (f["fresh"][a[1]], a[1])
            if pics is f["fresh"][a] and a in redone:
                new_cells.pop(a, None)
            if (later_new and a == later_new[0]) or (redone and a == redone[0] and pics is f["fresh"][a]):
                at = -(-at // PER_SHEET) * PER_SHEET
                new_seen = {}  # (nothing shared with the sheets before: this one can be uploaded, or not, on its own)
            for fr in pics:
                key = fr.tobytes()
                if key not in new_seen:
                    c = at
                    at += 1
                    if c // PER_SHEET == len(news):
                        news.append(Image.new("RGBA", (COLS * FW, COLS * FH), (0, 0, 0, 0)))
                    news[-1].paste(fr, ((c % COLS) * FW, (c % PER_SHEET // COLS) * FH))
                    new_seen[key] = (first_new + c // PER_SHEET, c % PER_SHEET)
                new_cells.setdefault(a, []).append(new_seen[key])
        for s, img in enumerate(news, start=1):
            name = f"fighter_{f['folder'][:2]}_new_{s}.png"
            img.save(os.path.join(out, name))
            uploads.append(f"DuelConfig.Art.V2[{idx}].New[{s}] = <image id of assets/duels/v2/{name}>")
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
        hurts = [{} for _ in [*sheets, *news]]  # per sheet: cell -> the body box of the frame there
        # one walk cycle covers two steps: twice how far the feet spread at their widest beyond standing together
        spread = [b[2] - b[0] for b in (fr.crop((0, FOOT - 6, FW, FOOT + 1)).getbbox() for fr in f["anims"]["walkA"]) if b]
        stride = 2 * (max(spread) - min(spread) // 2) if spread else 0
        lines = [f"\t\t[{idx}] = {{ -- {f['folder']}",
                 f"\t\t\tSheets = {base_sheets},"
                 + (f" Extra = {len(sheets)}, -- fighter_{f['folder'][:2]}_{len(sheets)}.png: frames drawn only for the ultimate" if later else ""),
                 *([f"\t\t\tNew = {first_new}, NewSheets = {len(news)}, -- fighter_{f['folder'][:2]}_new_K.png: art drawn later (NewAnims), used once uploaded"] if news else []),
                 "\t\t\tScale = 1, -- always whole pixels",
                 f"\t\t\tStride = {stride}, -- pixels one walk cycle covers (Locomotion: feet that do not slide)",
                 f"\t\t\tHead = {{ X = {bbox[0]}, Y = {top}, Size = {size} }},",
                 "\t\t\tAnims = {"]
        k = 0
        for a, old in [(a, True) for a in order] + [(a, False) for a in order_new]:
            if not old and "\t\t\tNewAnims = {" not in lines:
                lines += ["\t\t\t},", "\t\t\tNewAnims = {"]
            pics = f["anims"][a] if old else f["fresh"][a]
            at = cells[k:k + len(pics)] if old else new_cells[a]
            k += len(pics) if old else 0
            n = len(pics)
            u = f["ult"].get(a) if old else None
            try:
                durations, loop, impact, events = timing(a, n, None if old and a in f["fresh"] else f["override"].get(a))
                if u:  # the ultimate's recipe times its own frames (a one-shot, its blows marked "hit")
                    durations, loop, impact = [round(x, 4) for x in u["durations"]], False, (u["hits"][-1] if u["hits"] else None)
                    events = {k: ["hit"] for k in u["hits"]}
            except ValueError as e:
                print(f"ERROR  {f['folder']}/anims.json {a}: {e}")
                return 1
            frames = lua_list(["{ %d, %d }" % at[i] for i in range(n)])
            hitbox = None
            for i in range(n):
                hu, hi = boxes(pics[i], impact == i + 1)
                if hu:
                    hurts[at[i][0] - 1][at[i][1]] = hu
                hitbox = hi or hitbox
            play = None if old else (f["override"].get(a) or {}).get("play")
            if play:  # only these frames, in this order: { "frames": [4, 5, 6, 5], "each": seconds } (the sheet stays as it is)
                frames = lua_list(["{ %d, %d }" % at[int(i) - 1] for i in play["frames"]])
                durations, impact, events = [float(play["each"])] * len(play["frames"]), None, {}
            parts = [f"Loop = {'true' if loop else 'false'}", f"Frames = {frames}",
                     f"Durations = {lua_list([repr(x) for x in durations])}"]
            if impact:
                parts.insert(1, f"Impact = {impact}")
            if hitbox:
                parts.append("Hit = { %d, %d, %d, %d }" % tuple(hitbox))
            more = (f["override"].get(a) or {}) if not old else {}
            if more.get("timed"):  # an ability whose drawings follow its own clock (two blows in one strip)
                parts.append("Timed = true")
            if more.get("flurry"):  # ult_loop: the frame each beat of the ultimate's scene shows
                parts.append(f"Flurry = {lua_list([str(int(x)) for x in more['flurry']])}")
            if old and a in FACES_LEFT.get(f["folder"], ()):
                parts.append("Flip = true")
            if u and u["stand"]:
                st_ = ", ".join(f"[{k}] = {{ {stand_cells[(a, k)][0]}, {stand_cells[(a, k)][1]} }}" for k, _ in u["stand"])
                parts.append(f"Stand = {{ {st_} }}")
            if events:
                ev = ", ".join(f"[{i}] = {lua_list(['\"%s\"' % e for e in names])}" for i, names in sorted(events.items()))
                parts.append(f"Events = {{ {ev} }}")
            lines.append(f"\t\t\t\t{a} = {{ {', '.join(parts)} }},")
        lines.append("\t\t\t},")
        lines.append("\t\t\tHurt = {")
        for hs in hurts:
            lines.append("\t\t\t\t{ " + ", ".join("[%d] = { %d, %d, %d, %d }" % (c, *hs[c]) for c in sorted(hs)) + " },")
        lines += ["\t\t\t},", "\t\t},"]
        entries.append("\n".join(lines))

    body = "\n".join(entries)
    text = f"""--[[ GENERATED by tools/duel_fighters_v2.py from assets/duels/source/v2 (ART_SPEC.md): do not edit by hand.
	v2 fighter art: FrameW x FrameH frames, Cols x Cols per 1024 sheet (assets/duels/v2/fighter_NN_K.png), soles on
	row FootY, body on column CenterX, Ratio fighter pixels per arena pixel. No mirrored copies (SpriteSet flips).
	Fighters[n] = {{ Sheets = count, Scale (always 1: whole pixels), Head, Hurt = {{ per sheet: [cell] = {{ x0, y0, x1, y1 }} the body box }}, Anims = {{ name -> {{ Loop, Impact?, Flip? (drawn facing left: played mirrored), Frames = {{ {{ sheet, cell }} }},
	Durations = {{ seconds per frame }}, Events? = {{ [frame] = {{ "hit" | "step" | "swing" | "trail_on" | "trail_off" ... }} }}, Hit? = {{ x0, y0, x1, y1 }} the impact frame's hitbox }} }} }}
	Boxes are in frame pixels from the frame's top left, facing right (Boxes.lua flips and places them).
	Extra = the sheet holding frames drawn only for the ultimate (ULT_ART); Stand = {{ [frame] = {{ sheet, cell }} }}: the
	pose an Extra frame shows while that sheet is not uploaded. New = the first sheet of art drawn later (NewSheets of
	them) and NewAnims = its animations: they take the place of Anims once those sheets are uploaded. ult_* are put together by the ULT recipes.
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
    ap.add_argument("--new", default=os.path.join(ROOT, "assets", "fighters"))
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    sys.exit(build(a.src, a.out, a.lua, a.check, a.new))


if __name__ == "__main__":
    main()
