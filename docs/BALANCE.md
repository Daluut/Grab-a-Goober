# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 6800 one-round bouts on the real server scripts in the test world, 6 draws, 17 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| GRIMHOLD | 800 | 52.8% |  |
| TINK | 800 | 51.9% |  |
| SEIRYU | 800 | 51.9% |  |
| BRAKKA | 800 | 51.9% |  |
| LIN | 800 | 51.2% |  |
| VESPER | 800 | 51.0% |  |
| NYX | 800 | 50.6% |  |
| TESSHIN | 800 | 50.1% |  |
| PIP | 800 | 50.0% |  |
| GANTO | 800 | 50.0% |  |
| ODO | 800 | 49.3% |  |
| VOLT | 800 | 49.1% |  |
| KAGE | 800 | 48.8% |  |
| RIME | 800 | 48.8% |  |
| KODI | 800 | 48.0% |  |
| MARLO | 800 | 47.7% |  |
| AUREL | 800 | 46.9% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 44 | 48 | 54 | 50 | 52 | 58 | 48 | 52 | 36 | 42 | 44 | 48 | 57 | 36 | 49 | 50 |
| VOLT | 56 |  | 44 | 46 | 54 | 54 | 54 | 36 | 60 | 48 | 40 | 48 | 42 | 56 | 58 | 48 | 42 |
| GANTO | 52 | 56 |  | 44 | 48 | 58 | 54 | 52 | 48 | 56 | 40 | 52 | 44 | 40 | 54 | 58 | 44 |
| ODO | 46 | 54 | 56 |  | 34 | 46 | 60 | 56 | 40 | 53 | 46 | 56 | 42 | 46 | 64 | 44 | 46 |
| BRAKKA | 50 | 46 | 52 | 66 |  | 48 | 46 | 56 | 46 | 50 | 48 | 70 | 50 | 48 | 46 | 56 | 52 |
| SEIRYU | 48 | 46 | 42 | 54 | 52 |  | 46 | 54 | 62 | 52 | 60 | 58 | 50 | 54 | 52 | 54 | 46 |
| MARLO | 42 | 46 | 46 | 40 | 54 | 54 |  | 60 | 42 | 52 | 50 | 37 | 44 | 38 | 58 | 48 | 52 |
| NYX | 52 | 64 | 48 | 44 | 44 | 46 | 40 |  | 48 | 48 | 40 | 56 | 58 | 54 | 46 | 64 | 58 |
| RIME | 48 | 40 | 52 | 60 | 54 | 38 | 58 | 52 |  | 46 | 54 | 50 | 48 | 40 | 38 | 48 | 54 |
| LIN | 64 | 52 | 44 | 47 | 50 | 48 | 48 | 52 | 54 |  | 60 | 54 | 42 | 52 | 48 | 62 | 42 |
| TINK | 58 | 60 | 60 | 54 | 52 | 40 | 50 | 60 | 46 | 40 |  | 42 | 72 | 46 | 52 | 48 | 50 |
| AUREL | 56 | 52 | 48 | 44 | 30 | 42 | 63 | 44 | 50 | 46 | 58 |  | 44 | 44 | 46 | 42 | 42 |
| PIP | 52 | 58 | 56 | 58 | 50 | 50 | 56 | 42 | 52 | 58 | 28 | 56 |  | 50 | 50 | 44 | 40 |
| GRIMHOLD | 43 | 44 | 60 | 54 | 52 | 46 | 62 | 46 | 60 | 48 | 54 | 56 | 50 |  | 52 | 58 | 60 |
| TESSHIN | 64 | 42 | 46 | 36 | 54 | 48 | 42 | 54 | 62 | 52 | 48 | 54 | 50 | 48 |  | 44 | 58 |
| KAGE | 51 | 52 | 42 | 56 | 44 | 46 | 52 | 36 | 52 | 38 | 52 | 58 | 56 | 42 | 56 |  | 48 |
| VESPER | 50 | 58 | 56 | 54 | 48 | 54 | 48 | 42 | 46 | 58 | 50 | 58 | 60 | 40 | 42 | 52 |  |
