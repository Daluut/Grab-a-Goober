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
    write_fighter(src, "01_kaze")
    write_fighter(src, "02_volt", skip=("J3", "victory"))
    code, text = run(src, out, lua)
    check(code == 0, "good strips pack")
    lua_text = open(lua).read()
    check("[1] = { -- 01_kaze" in lua_text and "02_volt" not in lua_text, "only fighters with the whole must-have list go in")
    check("02_volt: not packed yet" in text and "J3" in text and "victory" in text, "it says what an incomplete fighter still needs")
    check(os.path.exists(os.path.join(out, "fighter_01_1.png")) and Image.open(os.path.join(out, "fighter_01_1.png")).size == (1024, 1024), "1024 x 1024 sheets")
    total = sum(5 if v[2] else 3 for v in V.MUST.values())
    sheets = -(-total // 64)
    check(f"Sheets = {sheets}," in lua_text and os.path.exists(os.path.join(out, f"fighter_01_{sheets}.png")), f"{total} frames over {sheets} sheets of 64")
    check("DuelConfig.Art.V2[1].Sheets[1]" in text, "it prints which id goes where")
    check('J1 = { Loop = false, Impact = 3, Frames = { { 1, ' in lua_text and '[3] = { "hit" }' in lua_text, "attacks carry their impact frame and a hit event")
    check('walkA = { Loop = true' in lua_text and '"step"' in lua_text, "walks carry step events")
    check("Durations = { 0.0714" in lua_text, "per-frame durations")
    # anims.json overrides timing and events
    with open(os.path.join(src, "01_kaze", "anims.json"), "w") as fh:
        fh.write('{"J1": {"durations": [0.03, 0.03, 0.09, 0.1, 0.12], "events": {"3": ["hit", "trail_on"]}}}')
    code, text = run(src, out, lua)
    lua_text = open(lua).read()
    check(code == 0 and "Durations = { 0.03, 0.03, 0.09, 0.1, 0.12 }" in lua_text and '[3] = { "hit", "trail_on" }' in lua_text, "anims.json sets durations and events")

with tempfile.TemporaryDirectory() as tmp:
    src, out, lua = os.path.join(tmp, "src"), os.path.join(tmp, "out"), os.path.join(tmp, "DuelSheet2.lua")
    d = write_fighter(src, "01_kaze", extra={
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
    d = write_fighter(src, "01_kaze")
    rainbow = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for i in range(30):
        for y in range(20, V.FOOT + 1):
            rainbow.putpixel((40 + i, y), (i * 8, 255 - i * 8, 100, 255))
    rainbow.save(os.path.join(d, "victory.png"))
    code, text = run(src, out, lua)
    check(code == 1 and "colours; the limit is 24" in text, "too many colours is an error")
    os.remove(os.path.join(d, "victory.png"))
    strip(3).save(os.path.join(d, "victory.png"))
    code, text = run(src, out, lua, check_only=True)
    check(code == 0 and "01_kaze: OK (complete)" in text and not os.path.exists(lua), "--check only checks")

print("V2 PIPELINE: ALL CHECKS PASSED" if FAILS == 0 else f"V2 PIPELINE: {FAILS} CHECK(S) FAILED")
sys.exit(1 if FAILS else 0)
