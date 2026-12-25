"""Checks tools/duel_fighters_v2.py on throwaway test strips (plain blocks, made in a temp folder, never shipped).

Run: python tests/test_duels_v2_pipeline.py   -> ends with "V2 PIPELINE: ALL CHECKS PASSED"
"""
import io
import os
import sys
import tempfile
from contextlib import redirect_stdout

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import duel_fighters_v2 as V  # noqa: E402

RECIPES = V.ULT
V.ULT = {}  # (the made-up fighters below have no ultimate drawings; the recipes are checked on the real art)

FAILS = 0


def check(ok, msg):
    global FAILS
    print(("PASS  " if ok else "FAIL  ") + msg)
    if not ok:
        FAILS += 1


def block_frame(ground=True, soft=False, colour=(200, 40, 40), x0=52):
    fr = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    bottom = V.FOOT if ground else 90
    for y in range(bottom - 100, bottom + 1):
        for x in range(x0, x0 + 24):
            fr.putpixel((x, y), colour + (255,))
    if soft:
        fr.putpixel((10, 10), (255, 255, 255, 128))
    return fr


def strip(n, **kw):
    img = Image.new("RGBA", (128 * n, 128), (0, 0, 0, 0))
    for i in range(n):
        img.paste(block_frame(**kw), (i * 128, 0))
    return img


def write_fighter(src, folder, skip=(), extra=None):
    d = os.path.join(src, folder)
    os.makedirs(d, exist_ok=True)
    for name, (fps, loop, impact, ground) in V.MUST.items():
        if name in skip:
            continue
        n = 5 if impact else 3
        strip(n, ground=ground is not False).save(os.path.join(d, name + ".png"))
    for name, img in (extra or {}).items():
        img.save(os.path.join(d, name))
    return d


def run(src, out, lua, check_only=False):
    buf = io.StringIO()
    with redirect_stdout(buf):
        code = V.build(src, out, lua, check_only)
    return code, buf.getvalue()


with tempfile.TemporaryDirectory() as tmp:
    src, out, lua = os.path.join(tmp, "src"), os.path.join(tmp, "out"), os.path.join(tmp, "DuelSheet2.lua")
    # a complete fighter packs, an incomplete one stays on the old art
    write_fighter(src, "01_kodi")
    write_fighter(src, "02_volt", skip=("idleA", "victory"))
    code, text = run(src, out, lua)
    check(code == 0, "good strips pack")
    lua_text = open(lua).read()
    check("[1] = { -- 01_kodi" in lua_text and "02_volt" not in lua_text, "only fighters with the whole must-have list go in")
    check("02_volt: not packed yet" in text and "idleA" in text, "it says what an incomplete fighter still needs (idleA is never borrowed)")
    check(os.path.exists(os.path.join(out, "fighter_01_1.png")) and Image.open(os.path.join(out, "fighter_01_1.png")).size == (1024, 1024), "1024 x 1024 sheets")
    check("Sheets = 1," in lua_text, "a frame drawn twice is packed once (the test art all fits one sheet)")
    check("DuelConfig.Art.V2[1].Sheets[1]" in text, "it prints which id goes where")
    check('J1 = { Loop = false, Impact = 3, Frames = { { 1, ' in lua_text and '[3] = { "hit" }' in lua_text, "attacks carry their impact frame and a hit event")
    check('walkA = { Loop = true' in lua_text and '"step"' in lua_text, "walks carry step events")
    check("Durations = { 0.0714" in lua_text, "per-frame durations")
    # anims.json overrides timing and events
    with open(os.path.join(src, "01_kodi", "anims.json"), "w") as fh:
        fh.write('{"J1": {"durations": [0.03, 0.03, 0.09, 0.1, 0.12], "events": {"3": ["hit", "trail_on"]}}}')
    code, text = run(src, out, lua)
    lua_text = open(lua).read()
    check(code == 0 and "Durations = { 0.03, 0.03, 0.09, 0.1, 0.12 }" in lua_text and '[3] = { "hit", "trail_on" }' in lua_text, "anims.json sets durations and events")

with tempfile.TemporaryDirectory() as tmp:
    src, out, lua = os.path.join(tmp, "src"), os.path.join(tmp, "out"), os.path.join(tmp, "DuelSheet2.lua")
    d = write_fighter(src, "01_kodi", extra={
        "J1.png": strip(5, soft=True),                       # a half-transparent pixel
        "walkA.png": strip(4, ground=False),                  # soles off the baseline
        "Idle.png": strip(2),                                 # wrong case
        "J2.png": Image.new("RGBA", (300, 128), (0, 0, 0, 0)),  # not a multiple of 128
    })
    code, text = run(src, out, lua)
    check(code == 1 and "Nothing was written" in text and not os.path.exists(lua), "bad files: clear errors, nothing written")
    check("half-transparent" in text and "x=10 y=10" in text, "half-transparent pixels are found, with where")
    check("soles on row 120" in text and "walkA.png frame 1" in text, "the baseline is checked per frame")
    check("did you mean 'idleA'" in text, "a misnamed file gets a hint")
    check("300 x 128" in text, "a wrong strip size is explained")

with tempfile.TemporaryDirectory() as tmp:
    src, out, lua = os.path.join(tmp, "src"), os.path.join(tmp, "out"), os.path.join(tmp, "DuelSheet2.lua")
    d = write_fighter(src, "01_kodi")
    rainbow = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for i in range(40):
        for y in range(20, V.FOOT + 1):
            rainbow.putpixel((40 + i, y), (i * 6, 255 - i * 6, 100, 255))
    rainbow.save(os.path.join(d, "victory.png"))
    code, text = run(src, out, lua)
    check(code == 1 and "colours; the limit is 32" in text, "too many colours is an error")
    os.remove(os.path.join(d, "victory.png"))
    strip(3).save(os.path.join(d, "victory.png"))
    code, text = run(src, out, lua, check_only=True)
    check(code == 0 and "01_kodi: OK (complete)" in text and not os.path.exists(lua), "--check only checks")

# BORROWING: a fighter with only some animations drawn still goes in; the rest borrow stand-in frames
with tempfile.TemporaryDirectory() as tmp:
    src, out, lua = os.path.join(tmp, "src"), os.path.join(tmp, "out"), os.path.join(tmp, "DuelSheet2.lua")
    d = os.path.join(src, "01_kodi")
    os.makedirs(d)
    strip(2).save(os.path.join(d, "idleA.png"))
    strip(3).save(os.path.join(d, "J1.png"))
    strip(4).save(os.path.join(d, "walkA.png"))
    code, text = run(src, out, lua)
    lua_text = open(lua).read() if os.path.exists(lua) else ""
    check(code == 0 and "[1] = { -- 01_kodi" in lua_text, "idleA + J1 + walkA is enough: everything else borrows")
    check("walkbackA <- walkA:rev" in text and "J3 <- " in text and "special1 <- " in text, "it says what borrows from what")
    os.remove(os.path.join(d, "J1.png"))
    code, text = run(src, out, lua, check_only=True)
    check("missing" in text and "J1" in text, "with no attack drawn at all, the attacks are still missing")

# THE FRAME CONVERTER: a big raw image (art drawn at 8x on a grey background) -> a true 128 x 128 frame
import duel_frames as F  # noqa: E402

# a background pocket closed in by the figure is cut; a tiny light spot (an eye shine) stays
_img = Image.new("RGB", (40, 40), (220, 220, 220))
_px = _img.load()
for _y in range(5, 35):
    for _x in range(5, 35):
        if not (12 <= _x < 20 and 12 <= _y < 20) and not (25 <= _x < 27 and 25 <= _y < 27):
            _px[_x, _y] = (90, 40, 20)
_cut = F.cut_background(_img).load()
check(_cut[15, 15][3] == 0, "a background pocket inside the figure is cut")
check(_cut[25, 25][3] == 255, "a tiny light spot inside the figure stays")
check(_cut[7, 7][3] == 255 and _cut[1, 1][3] == 0, "the figure stays and the outside is cut")

with tempfile.TemporaryDirectory() as tmp:
    d = os.path.join(tmp, "01_kodi")
    raw = os.path.join(d, "raw")
    os.makedirs(raw)
    art = Image.new("RGB", (128, 128), (217, 217, 217))
    for y in range(20, 110):
        for x in range(50, 75):
            art.putpixel((x, y), (40, 20, 10) if x in (50, 74) or y in (20, 109) else (200, 60, 50))
    for y in range(40, 46):  # a staff sticking out to the right
        for x in range(75, 110):
            art.putpixel((x, y), (120, 70, 30))
    art.resize((1024, 1024), Image.NEAREST).save(os.path.join(raw, "J1_2.png"))
    art.resize((1024, 1024), Image.NEAREST).save(os.path.join(raw, "J1_1.png"))
    art.resize((1024, 1024), Image.NEAREST).save(os.path.join(raw, "reference_pose.png"))
    logs = []
    n = F.convert(d, log=logs.append)
    j1 = os.path.join(d, "J1.png")
    check(n == 1 and os.path.exists(j1) and Image.open(j1).size == (256, 128), "two raw frames -> one 2-frame strip (" + " | ".join(logs) + ")")
    fr = Image.open(j1).convert("RGBA").crop((0, 0, 128, 128))
    box = fr.getbbox()
    check(box[3] - 1 == V.FOOT and box[3] - box[1] == 90, "shrunk back to true pixels, soles on row 120")
    check(fr.getpixel((0, 0))[3] == 0 and all(a in (0, 255) for a in fr.getchannel("A").getdata()), "the background is gone, no half-transparent pixels")
    check(abs((box[0] + 25 / 2) - V.CENTER) <= 2, "the body (not the staff) is centred")
    rep = V.Report()
    V.check_frame(fr, rep, "J1", True, True)
    check(not rep.errors, "the result passes the packer's checks")
    Image.new("RGB", (64, 64), (255, 0, 0)).save(os.path.join(raw, "Jab_1.png"))
    logs = []
    check(F.convert(d, log=logs.append) == -1 and any("not an animation name" in l for l in logs), "a raw file with a wrong name is refused")

# THE BRIEF'S NAMES: assets/fighters/<name>/<name>_<anim>.png wins over the old folder, one file at a time
with tempfile.TemporaryDirectory() as tmp:
    src, out, lua, new = (os.path.join(tmp, x) for x in ("src", "out", "DuelSheet2.lua", "new"))
    write_fighter(src, "16_kage")
    os.makedirs(os.path.join(new, "kage"))
    strip(6).save(os.path.join(new, "kage", "kage_grab_throw.png"))
    strip(7).save(os.path.join(new, "kage", "kage_walk.png"))

    def brief():
        buf = io.StringIO()
        with redirect_stdout(buf):
            code = V.build(src, out, lua, False, new)
        return code, buf.getvalue()

    code, text = brief()
    lua_text = open(lua).read()
    walks = [l for l in lua_text.splitlines() if l.strip().startswith("walkA =")]
    check(code == 0 and "grab_throw = {" in lua_text and len(walks) == 2 and walks[1].count("0.0833") == 7, "the brief's file names go in, as NewAnims beside the old strip")
    one = open(os.path.join(out, "fighter_16_1.png"), "rb").read()
    V.build(src, out, lua, False, None)
    check(one == open(os.path.join(out, "fighter_16_1.png"), "rb").read() and os.path.exists(os.path.join(out, "fighter_16_new_1.png")), "new art never changes the sheet that is already uploaded")
    strip(2).save(os.path.join(new, "kage", "kage_lite_1.png"))
    code, text = brief()
    check(code == 1 and "did you mean 'kage_light_1.png'" in text, "a misnamed brief file gets a hint")

# HITBOXES: the body is the hurtbox, what sticks out in front on the impact frame is the hitbox
_fr = block_frame()
for _x in range(76, 110):
    for _y in range(50, 58):
        _fr.putpixel((_x, _y), (90, 90, 90, 255))
_hurt, _hit = V.boxes(_fr, True)
check(_hurt == [52, 20, 76, 121], f"the hurtbox is the body without the weapon ({_hurt})")
check(_hit[2] == 110 and _hit[1] == 50 and _hit[3] == 58, f"the hitbox is the weapon ({_hit})")
check(V.boxes(block_frame(), True)[1][2] == 76, "nothing sticking out: the front of the chest")

# the real art: whole pixels, boxes for every frame shown, and a recipe for every ultimate
_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_lua = open(os.path.join(_root, "duels", "shared", "DuelSheet2.lua"), encoding="utf-8").read()
import re as _re
_scales = _re.findall(r"Scale = ([\d.]+)", _lua)
check(len(_scales) == 17 and set(_scales) == {"1"}, "all 17 fighters are drawn at whole pixels")
check(set(RECIPES) == set(V.FOLDERS) - {"10_sumi"}, "every fighter has an ultimate recipe (SUMI's is drawn: her own strips)")

# SKINS: redrawn strips go exactly where the fighter's own frames are; anything missing keeps the normal look
import skin_art as SK
_all = SK.designs()
check(len(_all) == 17 and {s["fighter"] for s in _all} == set(range(1, 18)), "one signature skin designed for every fighter")
_k = next(s for s in _all if s["fighter"] == 1)
_at = SK.cells(1)
check(len(_at["idleA"]) == 24 and len(_at["walkA"]) == 8 and all(SK.cells(n).get("J1") for n in range(1, 18)), "the cells of every fighter's frames are read from DuelSheet2")
with tempfile.TemporaryDirectory() as tmp:
    base = os.path.join(_root, "assets", "duels", "v2")
    own = Image.open(os.path.join(base, "fighter_01_1.png")).convert("RGBA")
    d = os.path.join(tmp, "kodi", "skins", _k["slug"])
    os.makedirs(d)
    def cell(img, c):
        return img.crop((c % 8 * 128, c // 8 * 128, c % 8 * 128 + 128, c // 8 * 128 + 128))
    def put(anim, frames, name=None):
        img = Image.new("RGBA", (128 * len(frames), 128), (0, 0, 0, 0))
        for i, fr in enumerate(frames):
            img.paste(fr, (i * 128, 0))
        img.save(os.path.join(d, name or f"kodi_{_k['slug']}_{anim}.png"))
    put("light_1", [block_frame() for _ in _at["J1"]])
    errs, notes = SK.build(_k, tmp, base, os.path.join(tmp, "out"))
    made = Image.open(os.path.join(tmp, "out", _k["id"] + "_1.png")) if not errs else own
    check(not errs and all(cell(made, c).tobytes() == block_frame().tobytes() for _, c in _at["J1"]), f"a skin's strip lands on the fighter's own cells {errs}")
    check(cell(made, _at["idleA"][0][1]).tobytes() == cell(own, _at["idleA"][0][1]).tobytes() and any("idleA" in n for n in notes), "an animation not redrawn keeps the normal frames, and is listed")
    put("light_2", [block_frame()] * (len(_at["J2"]) + 1))
    put("x", [block_frame()], "kodi_wrong.png")
    errs, _ = SK.build(_k, tmp, base, os.path.join(tmp, "out2"))
    check(len(errs) == 2 and not os.path.exists(os.path.join(tmp, "out2")), "a wrong frame count or name: clear errors, nothing written")

print("V2 PIPELINE: ALL CHECKS PASSED" if FAILS == 0 else f"V2 PIPELINE: {FAILS} CHECK(S) FAILED")
sys.exit(1 if FAILS else 0)
