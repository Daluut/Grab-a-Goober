# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 6800 one-round bouts on the real server scripts in the test world, 6 draws, 17 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TINK | 800 | 55.6% | HIGH |
| TESSHIN | 800 | 53.2% |  |
| GANTO | 800 | 52.5% |  |
| VOLT | 800 | 51.4% |  |
| SEIRYU | 800 | 51.4% |  |
| VESPER | 800 | 50.6% |  |
| GRIMHOLD | 800 | 50.6% |  |
| NYX | 800 | 50.0% |  |
| MARLO | 800 | 49.9% |  |
| RIME | 800 | 49.8% |  |
| PIP | 800 | 49.6% |  |
| AUREL | 800 | 49.5% |  |
| ODO | 800 | 48.8% |  |
| LIN | 800 | 47.8% |  |
| BRAKKA | 800 | 47.2% |  |
| KAGE | 800 | 46.9% |  |
| KODI | 800 | 45.2% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 50 | 56 | 46 | 52 | 40 | 44 | 64 | 60 | 54 | 38 | 30 | 34 | 36 | 41 | 40 | 38 |
| VOLT | 50 |  | 42 | 66 | 56 | 52 | 40 | 50 | 56 | 54 | 32 | 56 | 52 | 56 | 48 | 55 | 58 |
| GANTO | 44 | 58 |  | 56 | 60 | 54 | 58 | 40 | 50 | 50 | 52 | 58 | 56 | 60 | 46 | 46 | 52 |
| ODO | 54 | 34 | 44 |  | 54 | 48 | 52 | 42 | 62 | 50 | 28 | 52 | 50 | 58 | 44 | 64 | 44 |
| BRAKKA | 48 | 44 | 40 | 46 |  | 38 | 54 | 50 | 42 | 54 | 32 | 48 | 50 | 52 | 56 | 54 | 48 |
| SEIRYU | 60 | 48 | 46 | 52 | 62 |  | 51 | 56 | 44 | 52 | 56 | 48 | 56 | 42 | 48 | 56 | 46 |
| MARLO | 56 | 60 | 42 | 48 | 46 | 49 |  | 56 | 58 | 36 | 42 | 50 | 52 | 51 | 44 | 48 | 60 |
| NYX | 36 | 50 | 60 | 58 | 50 | 44 | 44 |  | 48 | 56 | 52 | 54 | 58 | 38 | 42 | 66 | 44 |
| RIME | 40 | 44 | 50 | 38 | 58 | 56 | 42 | 52 |  | 50 | 48 | 58 | 54 | 50 | 46 | 52 | 58 |
| LIN | 46 | 46 | 50 | 50 | 46 | 48 | 64 | 44 | 50 |  | 48 | 46 | 44 | 50 | 34 | 54 | 44 |
| TINK | 62 | 68 | 48 | 72 | 68 | 44 | 58 | 48 | 52 | 52 |  | 62 | 56 | 44 | 60 | 56 | 40 |
| AUREL | 70 | 44 | 42 | 48 | 52 | 52 | 50 | 46 | 42 | 54 | 38 |  | 48 | 58 | 54 | 52 | 42 |
| PIP | 66 | 48 | 44 | 50 | 50 | 44 | 48 | 42 | 46 | 56 | 44 | 52 |  | 44 | 52 | 60 | 48 |
| GRIMHOLD | 64 | 44 | 40 | 42 | 48 | 58 | 49 | 62 | 50 | 50 | 56 | 42 | 56 |  | 40 | 58 | 50 |
| TESSHIN | 59 | 52 | 54 | 56 | 44 | 52 | 56 | 58 | 54 | 66 | 40 | 46 | 48 | 60 |  | 52 | 54 |
| KAGE | 60 | 45 | 54 | 36 | 46 | 44 | 52 | 34 | 48 | 46 | 44 | 48 | 40 | 42 | 48 |  | 64 |
| VESPER | 62 | 42 | 48 | 56 | 52 | 54 | 40 | 56 | 42 | 56 | 60 | 58 | 52 | 50 | 46 | 36 |  |
