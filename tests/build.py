# Bundles mock.luau + the game scripts + the two test scripts into all.luau (the luau CLI has no file io).
# Run:  python tests/build.py; luau tests/all.luau
import os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'src')
def lit(path):
    s = open(path, encoding='utf-8').read().replace('\r\n', '\n')
    n = 0
    while ('=' * n + ']') in s:
        n += 1
    eq = '=' * (n + 1)
    return '[' + eq + '[' + s + ']' + eq + ']'
parts = {
    'SRC_MOCK': os.path.join(HERE, 'mock.luau'),
    'SRC_CONFIG': os.path.join(SRC, 'shared', 'Config.lua'),
    'SRC_SPRITES': os.path.join(SRC, 'shared', 'Sprites.lua'),
    'SRC_SERVER': os.path.join(SRC, 'server', 'GameServer.server.lua'),
    'SRC_CLIENT': os.path.join(SRC, 'client', 'GameClient.client.lua'),
}
out = 'local SEED = tonumber(SEED_OVERRIDE) or os.time()\nmath.randomseed(SEED)\nprint("random seed " .. SEED)\n'
out += ''.join(k + ' = ' + lit(v) + '\n' for k, v in parts.items())
for test in ('run.luau', 'client.luau'):  # each test gets its own fresh mock world
    out += 'do\n' + open(os.path.join(HERE, test), encoding='utf-8').read() + '\nend\n'
out += 'print((SERVER_FAILS == 0 and CLIENT_FAILS == 0) and "ALL CHECKS PASSED" or "SOME CHECKS FAILED")\n'
open(os.path.join(HERE, 'all.luau'), 'w', encoding='utf-8', newline='\n').write(out)
print('built tests/all.luau')
