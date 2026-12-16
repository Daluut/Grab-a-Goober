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
    'SRC_CONTENT': os.path.join(SRC, 'shared', 'Content.lua'),
    'SRC_CHARART': os.path.join(SRC, 'shared', 'CharArt.lua'),
    'SRC_CHARARTMAP': os.path.join(SRC, 'shared', 'CharArtMap.lua'),
    'SRC_FIGHTERART': os.path.join(SRC, 'shared', 'FighterArt.lua'),
    'SRC_FIGHTERSHEET': os.path.join(SRC, 'shared', 'FighterSheet.lua'),
    'SRC_SERVER': os.path.join(SRC, 'server', 'GameServer.server.lua'),
    'SRC_CLIENT': os.path.join(SRC, 'client', 'Main.client.lua'),
}
# every shared module must reach Studio through Rojo (a missing one makes WaitForChild hang the client)
import json
_tree = json.load(open(os.path.join(HERE, '..', 'default.project.json')))['tree']['ReplicatedStorage']
assert _tree.get('$path') == 'src/shared', 'default.project.json must sync the whole src/shared folder into ReplicatedStorage'
out = 'local SEED = tonumber(SEED_OVERRIDE) or os.time()\nmath.randomseed(SEED)\nprint("random seed " .. SEED)\n'
out += ''.join(k + ' = ' + lit(v) + '\n' for k, v in parts.items())
# Module trees (folders of ModuleScripts next to a script): TREE_X = { Folder = { Module = source } }
def tree(root, skip):
    lines = []
    for name in sorted(os.listdir(root)):
        full = os.path.join(root, name)
        if os.path.isdir(full):
            lines.append('[' + repr(name).replace("'", '"') + '] = ' + tree(full, skip))
        elif name.endswith('.lua') and name not in skip and '.server.' not in name and '.client.' not in name:
            lines.append('[' + repr(name[:-4]).replace("'", '"') + '] = ' + lit(full))
    return '{\n' + ',\n'.join(lines) + '\n}'
out += 'TREE_SERVER = ' + tree(os.path.join(SRC, 'server'), set()) + '\n'
out += 'TREE_CLIENT = ' + tree(os.path.join(SRC, 'client'), set()) + '\n'
# mounts a tree as Folders + ModuleScripts under `parent`, registering sources in `modules`
out += '''function MOUNT_TREE(E, modules, parent, t)
	for name, v in pairs(t) do
		if type(v) == "table" then
			local f = E.__inst("Folder")
			f.Name = name
			f.Parent = parent
			MOUNT_TREE(E, modules, f, v)
		else
			local m = E.__inst("ModuleScript")
			m.Name = name
			m.Parent = parent
			modules[m] = { src = v }
		end
	end
end
'''
for test in ('run.luau', 'client.luau'):  # each test gets its own fresh mock world
    out += 'do\n' + open(os.path.join(HERE, test), encoding='utf-8').read() + '\nend\n'
out += 'print((SERVER_FAILS == 0 and CLIENT_FAILS == 0) and "ALL CHECKS PASSED" or "SOME CHECKS FAILED")\n'
open(os.path.join(HERE, 'all.luau'), 'w', encoding='utf-8', newline='\n').write(out)
print('built tests/all.luau')
