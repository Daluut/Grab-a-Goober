"""the fighters' big pictures at full size (about 1024 px), cut out of their page, for thumbnails: big(who, "bust_ult")
The page is cleared the way tools/duel_pictures.py does it. Kept in videos/film/big/ (not in Git)."""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import duel_pictures as D

SRC = os.path.join(D.ROOT, "assets", "duels", "source", "user")
KEEP = os.path.join(D.ROOT, "videos", "film", "big")


def big(who, what="bust_ult"):
    p = os.path.join(KEEP, f"{who}_{what}.png")
    if os.path.exists(p):
        return Image.open(p)
    os.makedirs(KEEP, exist_ok=True)
    j = os.path.join(SRC, who, "import.json")
    fix = json.load(open(j)) if os.path.exists(j) else {}
    fix = {"green": fix.get("_green"), **fix.get(what, {})}
    src = os.path.join(SRC, who, f"{who}_{what}.png")
    n = Image.open(src).width
    im = D.convert(src, (n, n), True, fix)
    im = im.resize((1024, 1024), 0) if n < 1024 else im
    if fix.get("flip"):
        im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    im.save(p)
    return im


if __name__ == "__main__":
    big(*sys.argv[1:])
