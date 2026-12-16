# Bundles mock.luau + the Anime Duels place (duels/) + tests/duels.luau into tests/duels_all.luau.
# Run:  python tests/build_duels.py; luau tests/duels_all.luau
import os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
def lit(path):
    s = open(path, encoding='utf-8').read().replace('\r\n', '\n')
    n = 0
    while ('=' * n + ']') in s:
        n += 1
    eq = '=' * (n + 1)
    return '[' + eq + '[' + s + ']' + eq + ']'
def folder(rel):
    d = os.path.join(ROOT, rel)
    items = []
    for name in sorted(os.listdir(d)):
        if name.endswith('.lua'):
            items.append('[' + repr(name[:-4]).replace("'", '"') + '] = ' + lit(os.path.join(d, name)))
    return '{\n' + ',\n'.join(items) + '\n}'
out = 'SRC_MOCK = ' + lit(os.path.join(HERE, 'mock.luau')) + '\n'
out += 'SRC_FIGHTERSHEET = ' + lit(os.path.join(ROOT, 'src', 'shared', 'FighterSheet.lua')) + '\n'
for key, rel in (('DUEL_SHARED', 'duels/shared'), ('DUEL_SERVER', 'duels/server'), ('DUEL_CLIENT', 'duels/client')):
    out += key + ' = ' + folder(rel) + '\n'
out += open(os.path.join(HERE, 'duels.luau'), encoding='utf-8').read()
open(os.path.join(HERE, 'duels_all.luau'), 'w', encoding='utf-8', newline='\n').write(out)
print('built tests/duels_all.luau')
