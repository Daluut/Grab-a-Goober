# Bundles mock.luau + the game scripts + run.luau into all.luau (the luau CLI has no file io).
import os
import re
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src')
def lit(path):
    s = open(path).read().replace('\r\n', '\n')
    n = 0
    while ('=' * n + ']') in s:
        n += 1
    eq = '=' * (n + 1)
    return '[' + eq + '[' + s + ']' + eq + ']'
parts = {
    'SRC_MOCK': os.path.join(HERE, 'mock.luau'),
    'SRC_CONFIG': os.path.join(SRC, '1_Config_ModuleScript.lua'),
    'SRC_SPRITES': os.path.join(SRC, '2_Sprites_ModuleScript.lua'),
    'SRC_SERVER': os.path.join(SRC, '3_GameServer_Script.lua'),
}
out = ''.join(k + ' = ' + lit(v) + '\n' for k, v in parts.items())
out += open(os.path.join(HERE, 'run.luau')).read()
open(os.path.join(HERE, 'all.luau'), 'w').write(out)
