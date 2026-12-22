"""PIXEL CLASH trailer and TikToks: cuts YOUR recordings of the real game into finished videos, then one ZIP.

It never makes up a picture: every shot is a recording you made. A video whose recordings are not all there is not
made, and the tool says which are missing.
Put in:  videos/clips/<clip>.mp4 (or .mov, .mkv, .webm)     what to film: docs/trailer/README.md, docs/trailer/edits.json
Get out: videos/out/<video>.mp4, <video>_cover.png, posts.txt, and videos/pixel_clash_videos.zip
A "wide" video is 1920 x 1080. A "tall" one is 1080 x 1920: the middle of the fight as a square, words above and under.
A clip longer than its shot is cut from its END (where the hit lands); write "<clip>": seconds in videos/clips/starts.json
to start somewhere else. Sound: the game's own music, with the recording's sound over it.
Run:  python tools/trailer.py            make everything that can be made
      python tools/trailer.py --list     what still has to be filmed
"""
import json
import os
import subprocess
import sys
import zipfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, "tools", "fonts", "PressStart2P-Regular.ttf")
MUSIC = os.path.join(ROOT, "assets", "duels", "audio", "music")
LOGO = os.path.join(ROOT, "assets", "duels", "ui", "logo_pixelclash.png")
SIZES = {"wide": (1920, 1080), "tall": (1080, 1920)}
INK, GOLD, CREAM, LACQUER = (18, 10, 16), (246, 196, 72), (246, 232, 204), (58, 18, 24)
END = 2.5  # seconds of the end card
FPS = 60


def run(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True)
    if p.returncode:
        raise SystemExit(" ".join(cmd[:3]) + " failed:\n" + p.stderr[-1200:])
    return p.stdout


def probe(path):
    """-> (seconds, has sound)"""
    d = json.loads(run(["ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type", "-of", "json", path]))
    return float(d["format"]["duration"]), any(s["codec_type"] == "audio" for s in d["streams"])


def words(img, text, cx, cy, size, color, width):
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, size)
    while size > 12 and d.textlength(text, f) > width:
        size -= 2
        f = ImageFont.truetype(FONT, size)
    d.text((cx, cy), text, font=f, fill=color, anchor="mm", stroke_width=max(3, size // 8), stroke_fill=INK)


def frame(size, caption):
    """what lies over a shot: nothing but its words (and, in a tall video, the boards above and under the fight)"""
    W, H = SIZES[size]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if size == "tall":
        d = ImageDraw.Draw(img)
        for box, edge in (((0, 0, W, 420), 412), ((0, 1500, W, H), 1500)):
            d.rectangle(box, fill=LACQUER)
            d.rectangle((0, edge, W, edge + 8), fill=GOLD)
        words(img, "PIXEL CLASH", W // 2, 1640, 60, GOLD, W - 120)
        words(img, "ON ROBLOX", W // 2, 1730, 30, CREAM, W - 120)
    if caption:
        words(img, caption, W // 2, 250 if size == "tall" else H - 150, 64 if size == "wide" else 54, CREAM, W - 160)
    return img


def end_card(size):
    W, H = SIZES[size]
    img = Image.new("RGB", (W, H), LACQUER)
    d = ImageDraw.Draw(img)
    d.rectangle((40, 40, W - 41, H - 41), outline=GOLD, width=8)
    logo = Image.open(LOGO).convert("RGBA")
    k = max(1, min((W - 200) // logo.width, (H // 2) // logo.height))  # whole pixels only
    logo = logo.resize((logo.width * k, logo.height * k), Image.NEAREST) if logo.width <= W - 200 else logo.resize((W - 200, logo.height * (W - 200) // logo.width), Image.LANCZOS)
    img.paste(logo, ((W - logo.width) // 2, H // 2 + 20 - logo.height), logo)
    words(img, "PLAY FREE ON ROBLOX", W // 2, H // 2 + 80, 44, CREAM, W - 200)
    return img


def find(clips, name):
    for ext in (".mp4", ".mov", ".mkv", ".webm"):
        p = os.path.join(clips, name + ext)
        if os.path.exists(p):
            return p


def cut(name, v, clips, out, starts):
    size = v["size"]
    W, H = SIZES[size]
    tmp = os.path.join(out, "_" + name)
    os.makedirs(tmp, exist_ok=True)
    fit = f"crop=min(iw\\,ih*16/9):min(ih\\,iw*9/16),scale={W}:{H}:flags=neighbor" if size == "wide" else f"crop=ih:ih,scale=1080:1080:flags=neighbor,pad={W}:{H}:0:420"
    cmd, chain, total, n = ["ffmpeg", "-y", "-v", "error"], [], 0.0, len(v["shots"])
    for i, (clip, sec, cap) in enumerate(v["shots"]):
        path = find(clips, clip)
        length, sound = probe(path)
        sec = min(sec, length)
        at = min(starts[clip], length - sec) if clip in starts else length - sec
        over = os.path.join(tmp, f"{i}.png")
        frame(size, cap).save(over)
        cmd += ["-ss", f"{max(at, 0):.3f}", "-t", f"{sec:.3f}", "-i", path, "-i", over]
        chain.append(f"[{2 * i}:v]{fit},setsar=1,fps={FPS}[b{i}];[b{i}][{2 * i + 1}:v]overlay=0:0,format=yuv420p,trim=duration={sec:.3f},setpts=PTS-STARTPTS[v{i}]")
        chain.append((f"[{2 * i}:a]aresample=48000,aformat=channel_layouts=stereo,apad," if sound else "anullsrc=r=48000:cl=stereo,") + f"atrim=duration={sec:.3f},asetpts=PTS-STARTPTS[a{i}]")
        total += sec
    card = os.path.join(tmp, "end.png")
    end_card(size).save(card)
    cmd += ["-loop", "1", "-t", str(END), "-i", card, "-stream_loop", "-1", "-i", os.path.join(MUSIC, v["music"] + ".ogg")]
    chain.append(f"[{2 * n}:v]scale={W}:{H},setsar=1,fps={FPS},format=yuv420p,trim=duration={END},setpts=PTS-STARTPTS[v{n}];anullsrc=r=48000:cl=stereo,atrim=duration={END}[a{n}]")
    total += END
    chain.append("".join(f"[v{i}][a{i}]" for i in range(n + 1)) + f"concat=n={n + 1}:v=1:a=1[v][game]")
    chain.append(f"[{2 * n + 1}:a]aresample=48000,aformat=channel_layouts=stereo,volume=0.55,atrim=duration={total:.3f},afade=t=out:st={total - 1.5:.3f}:d=1.5[music]")
    chain.append("[game][music]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.9[a]")
    film = os.path.join(out, name + ".mp4")
    run(cmd + ["-filter_complex", ";".join(chain), "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", film])
    # the cover: the middle of the shot named in the edit
    t = 0.0
    for clip, sec, _ in v["shots"]:
        sec = min(sec, probe(find(clips, clip))[0])
        if clip == v["cover"]:
            break
        t += sec
    cover = os.path.join(out, name + "_cover.png")
    run(["ffmpeg", "-y", "-v", "error", "-ss", f"{t + sec / 2:.3f}", "-i", film, "-frames:v", "1", cover])
    for f in os.listdir(tmp):
        os.remove(os.path.join(tmp, f))
    os.rmdir(tmp)
    return film, cover


def main(argv, clips=os.path.join(ROOT, "videos", "clips"), base=os.path.join(ROOT, "videos"), plan=None):
    plan = plan or json.load(open(os.path.join(ROOT, "docs", "trailer", "edits.json"), encoding="utf-8"))
    for name, v in plan["videos"].items():
        for clip, _, _ in v["shots"]:
            assert clip in plan["clips"], f"{name}: {clip} is not described under clips"
        assert v["cover"] in [s[0] for s in v["shots"]] and os.path.exists(os.path.join(MUSIC, v["music"] + ".ogg")), name
    missing = [c for c in plan["clips"] if not find(clips, c)]
    for c in missing:
        print(f"film {c}.mp4: {plan['clips'][c]}")
    if "--list" in argv:
        print(f"{len(missing)} of {len(plan['clips'])} recordings still to make")
        return 0
    spath = os.path.join(clips, "starts.json")
    starts = json.load(open(spath, encoding="utf-8")) if os.path.exists(spath) else {}
    out, made, posts = os.path.join(base, "out"), [], []
    for name, v in plan["videos"].items():
        gone = [s[0] for s in v["shots"] if s[0] in missing]
        if gone:
            print(f"{name}: not made, no recording of {', '.join(gone)}")
            continue
        os.makedirs(out, exist_ok=True)
        made += cut(name, v, clips, out, starts)
        posts.append(f"{name}\n{v['text']}\n")
        print(f"{name}: done")
    if not made:
        print("nothing made, so no ZIP")
        return 1
    txt = os.path.join(out, "posts.txt")
    open(txt, "w", encoding="utf-8").write("\n".join(posts))
    with zipfile.ZipFile(os.path.join(base, "pixel_clash_videos.zip"), "w", zipfile.ZIP_STORED) as z:
        for f in made + [txt]:
            z.write(f, os.path.basename(f))
    print(f"videos/pixel_clash_videos.zip: {len(posts)} of {len(plan['videos'])} videos")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
