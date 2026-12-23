# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 6800 one-round bouts on the real server scripts in the test world, 4 draws, 17 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TINK | 800 | 55.9% | HIGH |
| SEIRYU | 800 | 53.2% |  |
| VESPER | 800 | 51.5% |  |
| MARLO | 800 | 51.2% |  |
| GANTO | 800 | 51.1% |  |
| TESSHIN | 800 | 50.8% |  |
| LIN | 800 | 50.1% |  |
| PIP | 800 | 49.9% |  |
| KODI | 800 | 49.8% |  |
| RIME | 800 | 49.4% |  |
| AUREL | 800 | 49.2% |  |
| KAGE | 800 | 49.1% |  |
| GRIMHOLD | 800 | 48.4% |  |
| ODO | 800 | 47.9% |  |
| BRAKKA | 800 | 47.8% |  |
| VOLT | 800 | 47.6% |  |
| NYX | 800 | 47.0% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 62 | 50 | 52 | 48 | 46 | 46 | 54 | 50 | 56 | 54 | 42 | 44 | 42 | 48 | 54 | 48 |
| VOLT | 38 |  | 52 | 42 | 50 | 44 | 36 | 52 | 54 | 46 | 36 | 40 | 56 | 48 | 60 | 48 | 60 |
| GANTO | 50 | 48 |  | 52 | 46 | 50 | 49 | 54 | 50 | 42 | 44 | 56 | 56 | 58 | 48 | 58 | 56 |
| ODO | 48 | 58 | 48 |  | 50 | 52 | 56 | 44 | 58 | 48 | 34 | 40 | 49 | 52 | 38 | 42 | 50 |
| BRAKKA | 52 | 50 | 54 | 50 |  | 54 | 38 | 54 | 48 | 60 | 30 | 46 | 50 | 50 | 28 | 60 | 40 |
| SEIRYU | 54 | 56 | 50 | 48 | 46 |  | 58 | 66 | 52 | 56 | 60 | 58 | 46 | 60 | 46 | 46 | 50 |
| MARLO | 54 | 64 | 51 | 44 | 62 | 42 |  | 56 | 38 | 60 | 46 | 66 | 50 | 60 | 48 | 42 | 37 |
| NYX | 46 | 48 | 46 | 56 | 46 | 34 | 44 |  | 46 | 48 | 32 | 54 | 50 | 52 | 48 | 58 | 44 |
| RIME | 50 | 46 | 50 | 42 | 52 | 48 | 62 | 54 |  | 46 | 48 | 54 | 48 | 44 | 58 | 38 | 50 |
| LIN | 44 | 54 | 58 | 52 | 40 | 44 | 40 | 52 | 54 |  | 56 | 58 | 54 | 48 | 50 | 48 | 50 |
| TINK | 46 | 64 | 56 | 66 | 70 | 40 | 54 | 68 | 52 | 44 |  | 60 | 54 | 62 | 50 | 58 | 51 |
| AUREL | 58 | 60 | 44 | 60 | 54 | 42 | 34 | 46 | 46 | 42 | 40 |  | 48 | 60 | 50 | 54 | 50 |
| PIP | 56 | 44 | 44 | 51 | 50 | 54 | 50 | 50 | 52 | 46 | 46 | 52 |  | 42 | 58 | 56 | 48 |
| GRIMHOLD | 58 | 52 | 42 | 48 | 50 | 40 | 40 | 48 | 56 | 52 | 38 | 40 | 58 |  | 48 | 56 | 48 |
| TESSHIN | 52 | 40 | 52 | 62 | 72 | 54 | 52 | 52 | 42 | 50 | 50 | 50 | 42 | 52 |  | 56 | 34 |
| KAGE | 46 | 52 | 42 | 58 | 40 | 54 | 58 | 42 | 62 | 52 | 42 | 46 | 44 | 44 | 44 |  | 60 |
| VESPER | 52 | 40 | 44 | 50 | 60 | 50 | 63 | 56 | 50 | 50 | 49 | 50 | 52 | 52 | 66 | 40 |  |
