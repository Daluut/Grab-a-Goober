# Server smoke test

Boots the real Config + Sprites + GameServer inside a small Roblox stand-in (`mock.luau`) and plays the game headlessly:
sprite generation for every hairstyle/pose/build, race spins, character creation (with bad input), combat against Valley Thugs,
quests, abilities, stat allocation, enemy AI hitting back, KO + respawn, block/parry, the Bandit King boss, level-gated
world travel and saving on leave.

    python3 tests/build.py && luau tests/all.luau

Needs the standalone `luau` binary (github.com/luau-lang/luau releases). It must end with `ALL CHECKS PASSED` and every
`---- <stage>: 0 errors`.
