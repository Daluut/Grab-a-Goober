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
    # A .lua file becomes a ModuleScript; a subfolder with init.lua becomes a ModuleScript (key __init)
    # whose children are the folder's other files (Rojo's init.lua rule).
    d = os.path.join(ROOT, rel)
    items = []
    for name in sorted(os.listdir(d)):
        full = os.path.join(d, name)
        if name.endswith('.lua') and name != 'init.lua':
            items.append('[' + repr(name[:-4]).replace("'", '"') + '] = ' + lit(full))
        elif name == 'init.lua':
            items.append('["__init"] = ' + lit(full))
        elif os.path.isdir(full) and os.path.exists(os.path.join(full, 'init.lua')):
            items.append('[' + repr(name).replace("'", '"') + '] = ' + folder(os.path.join(rel, name)))
    return '{\n' + ',\n'.join(items) + '\n}'
out = 'SRC_MOCK = ' + lit(os.path.join(HERE, 'mock.luau')) + '\n'
for key, rel in (('DUEL_SHARED', 'duels/shared'), ('DUEL_SERVER', 'duels/server'), ('DUEL_CLIENT', 'duels/client'), ('DUEL_FIRST', 'duels/first')):
    out += key + ' = ' + folder(rel) + '\n'
out += open(os.path.join(HERE, 'duels.luau'), encoding='utf-8').read()
# written aside, then swapped in: runs side by side never read half a file
_part = os.path.join(HERE, 'duels_all.%d.tmp' % os.getpid())
with open(_part, 'w', encoding='utf-8', newline='\n') as _f:
    _f.write(out)
os.replace(_part, os.path.join(HERE, 'duels_all.luau'))
print('built tests/duels_all.luau')
