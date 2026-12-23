"""Banner pictures from the game's own art -> videos/out/ (uses tools/cinematic_trailer.py's drawing).
  banner_youtube.png  2560 x 1440, YouTube channel banner: everything that matters is in the middle 1546 x 423,
                      the only part every device shows
  banner_game.png     1920 x 1080, for the Roblox game page or a video thumbnail
Run: python tools/key_art.py"""
import os

from PIL import Image, ImageChops

import cinematic_trailer as c

OUT = os.path.join(c.ROOT, "videos", "out")


def size(w, h):
    c.W, c.H, c.TALL = w, h, False
    for f in (c.vignette, c.dots):
        f.cache_clear()


def back(where, colour, x, y, inner):
    cv = c.Cam(672, 378, c.W / 1344 * 1.05).back(c.stage(where, "dusk"))
    cv = Image.blend(cv, Image.new("RGB", (c.W, c.H), (24, 8, 44)), 0.35)
    fx = c.Fx()
    c.rays(fx, x, y, 3.0, colour, inner, 90, 120, 26)
    c.weather(fx, where, 2.0, 110, 1.4)
    fx.lay(cv)
    return cv


def bust(cv, who, x, bottom, z, flip=1):
    c.put(cv, c.silhouette(who, "Bust", c.INK), x + 10, bottom, 128, 256, z * 1.035 * flip, z * 1.035)
    c.put(cv, c.picture(who, "Bust"), x, bottom, 128, 256, z * flip, z)


def finish(cv, name):
    cv = c.bloom(cv.convert("RGB"), 0.35)
    cv = Image.blend(cv, ImageChops.multiply(cv, c.vignette()), 0.6)
    cv.save(os.path.join(OUT, name), optimize=True)
    print(name, cv.size, f"{os.path.getsize(os.path.join(OUT, name)) / 1e6:.1f} MB")


def shade(cv, y, edge):
    fx = c.Fx()
    fx.poly([(0, y), (c.W, y), (c.W, c.H), (0, c.H)], (14, 8, 28, 255))
    fx.poly([(0, y - 10), (c.W, y - 10), (c.W, y), (0, y)], edge + (255,))
    fx.lay(cv)


def youtube():
    size(2560, 1440)
    cv = back("ShatteredRealm", (170, 100, 250), 1280, 700, 760)
    top, z = 520, 2.05
    b = top + 256 * z
    for who, x in (("tink", 130), ("ganto", 2390), ("nyx", 2105), ("kage", 760), ("rime", 475)):  # (KAGE's drawing is cut off on the left: somebody stands there)
        bust(cv, who, x, b, z)
    bust(cv, "volt", 1820, b, z, -1)
    shade(cv, 960, (150, 84, 240))
    im = c.logo()
    k = 760 / im.width
    c.put(cv, im, 1280, 655, im.width / 2, im.height / 2, k)
    c.text(cv, c.DATE + " ON ROBLOX", 1280, 868, 5, fill=c.WHITE, fill2=c.GOLD)
    c.text(cv, "17 FIGHTERS   8 ARENAS   1V1   2V2   RANKED", 1280, 1080, 5, fill=(214, 196, 255), deep=1)
    finish(cv, "banner_youtube.png")
    im = Image.open(os.path.join(OUT, "banner_youtube.png"))
    return im.crop((0, 508, 2560, 932)), im.crop((507, 508, 2053, 932))


def game():
    size(1920, 1080)
    cv = back("BloodmoonThrone", (255, 110, 90), 960, 470, 520)
    for who, x, flip in (("tink", 120, 1), ("ganto", 1770, 1), ("rime", 610, 1), ("nyx", 1340, 1)):
        bust(cv, who, x, 750, 2.6, flip)
    for who, x, flip in (("kage", 960, 1), ("kodi", 330, 1), ("volt", 1590, -1)):
        bust(cv, who, x, 1040, 2.75 if who != "kage" else 3.0, flip)
    shade(cv, 905, (232, 44, 56))
    im = c.logo()
    c.put(cv, im, 960, 735, im.width / 2, im.height / 2, 900 / im.width)
    c.text(cv, c.DATE + " ON ROBLOX", 960, 985, 8, fill=c.WHITE, fill2=c.GOLD)
    finish(cv, "banner_game.png")


if __name__ == "__main__":
    a, b = youtube()
    game()
    if os.environ.get("CHECK"):
        o = Image.new("RGB", (1600, 1900))
        y = 0
        for im in (Image.open(os.path.join(OUT, "banner_youtube.png")), a, Image.open(os.path.join(OUT, "banner_game.png"))):
            im = im.resize((1000 if im.height > 500 else 1600, int(im.height * (1000 if im.height > 500 else 1600) / im.width)))
            o.paste(im, (0, y)); y += im.height + 8
        o.paste(b.resize((1000, 274)), (0, y))
        o.save(os.environ["CHECK"])
