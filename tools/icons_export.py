"""Exports the game's 12x12 pixel icons (src/client/UI/Icons.lua) as PNGs (assets/icons) and SVGs.
Run: python tools/icons_export.py"""
import re, os, json
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, '..', 'src', 'client', 'UI', 'Icons.lua'), encoding='utf-8').read()
pal = {k: (int(r), int(g), int(b)) for k, r, g, b in re.findall(r'(\w) = rgb\((\d+), (\d+), (\d+)\)', src[src.index('local PAL'):src.index('Icons.Palette')])}
maps = {}
body = src[src.index('local MAPS = {'):]
for name, rows in re.findall(r'\n\t(\w+) = \{(.*?)\n\t\}', body, re.S):
    rs = re.findall(r'"([^"]{12})"', rows)
    if len(rs) == 12:
        maps[name] = rs
def svg(rows, px=8):
    out = [f'<svg width="{12*px}" height="{12*px}" viewBox="0 0 12 12" xmlns="http://www.w3.org/2000/svg" shape-rendering="crispEdges">']
    for y, row in enumerate(rows):
        x = 0
        while x < 12:
            ch = row[x]
            if ch in pal:
                x2 = x
                while x2 + 1 < 12 and row[x2 + 1] == ch: x2 += 1
                r, g, b = pal[ch]
                out.append(f'<rect x="{x}" y="{y}" width="{x2-x+1}" height="1" fill="#{r:02x}{g:02x}{b:02x}"/>')
                x = x2 + 1
            else:
                x += 1
    out.append('</svg>')
    return ''.join(out)
if __name__ == '__main__':
    from PIL import Image
    out = os.path.join(HERE, '..', 'assets', 'icons'); os.makedirs(out, exist_ok=True)
    for name, rows in maps.items():
        im = Image.new('RGBA', (12, 12), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in pal: im.putpixel((x, y), pal[ch] + (255,))
        im.resize((96, 96), Image.NEAREST).save(os.path.join(out, name + '.png'))
    print(len(maps), 'icons ->', os.path.normpath(out))
