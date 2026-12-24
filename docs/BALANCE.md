# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 6800 one-round bouts on the real server scripts in the test world, 5 draws, 17 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TESSHIN | 800 | 53.1% |  |
| VOLT | 800 | 52.5% |  |
| BRAKKA | 800 | 52.4% |  |
| ODO | 800 | 52.3% |  |
| RIME | 800 | 52.2% |  |
| GANTO | 800 | 51.8% |  |
| TINK | 800 | 51.6% |  |
| SEIRYU | 800 | 51.1% |  |
| LIN | 800 | 49.6% |  |
| GRIMHOLD | 800 | 49.2% |  |
| VESPER | 800 | 49.1% |  |
| AUREL | 800 | 48.9% |  |
| MARLO | 800 | 47.9% |  |
| KODI | 800 | 47.6% |  |
| NYX | 800 | 47.5% |  |
| PIP | 800 | 47.2% |  |
| KAGE | 800 | 45.9% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 50 | 36 | 50 | 38 | 46 | 52 | 40 | 40 | 58 | 50 | 54 | 64 | 44 | 46 | 52 | 42 |
| VOLT | 50 |  | 50 | 46 | 56 | 50 | 54 | 58 | 50 | 60 | 48 | 50 | 56 | 58 | 54 | 50 | 50 |
| GANTO | 64 | 50 |  | 48 | 58 | 56 | 60 | 54 | 50 | 56 | 52 | 44 | 50 | 40 | 52 | 52 | 42 |
| ODO | 50 | 54 | 52 |  | 48 | 54 | 55 | 48 | 56 | 52 | 47 | 56 | 42 | 62 | 52 | 53 | 56 |
| BRAKKA | 62 | 44 | 42 | 52 |  | 52 | 58 | 46 | 50 | 44 | 56 | 54 | 56 | 54 | 52 | 58 | 58 |
| SEIRYU | 54 | 50 | 44 | 46 | 48 |  | 48 | 64 | 64 | 46 | 54 | 50 | 48 | 48 | 32 | 68 | 54 |
| MARLO | 48 | 46 | 40 | 45 | 42 | 52 |  | 56 | 44 | 48 | 56 | 44 | 40 | 54 | 44 | 54 | 54 |
| NYX | 60 | 42 | 46 | 52 | 54 | 36 | 44 |  | 42 | 42 | 48 | 46 | 54 | 44 | 52 | 46 | 52 |
| RIME | 60 | 50 | 50 | 44 | 50 | 36 | 56 | 58 |  | 54 | 44 | 66 | 51 | 59 | 38 | 60 | 60 |
| LIN | 42 | 40 | 44 | 48 | 56 | 54 | 52 | 58 | 46 |  | 48 | 58 | 52 | 60 | 40 | 56 | 40 |
| TINK | 50 | 52 | 48 | 53 | 44 | 46 | 44 | 52 | 56 | 52 |  | 52 | 58 | 56 | 52 | 56 | 54 |
| AUREL | 46 | 50 | 56 | 44 | 46 | 50 | 56 | 54 | 34 | 42 | 48 |  | 44 | 54 | 40 | 66 | 52 |
| PIP | 36 | 44 | 50 | 58 | 44 | 52 | 60 | 46 | 49 | 48 | 42 | 56 |  | 44 | 42 | 42 | 42 |
| GRIMHOLD | 56 | 42 | 60 | 38 | 46 | 52 | 46 | 56 | 41 | 40 | 44 | 46 | 56 |  | 66 | 46 | 52 |
| TESSHIN | 54 | 46 | 48 | 48 | 48 | 68 | 56 | 48 | 62 | 60 | 48 | 60 | 58 | 34 |  | 58 | 54 |
| KAGE | 48 | 50 | 48 | 47 | 42 | 32 | 46 | 54 | 40 | 44 | 44 | 34 | 58 | 54 | 42 |  | 52 |
| VESPER | 58 | 50 | 58 | 44 | 42 | 46 | 46 | 48 | 40 | 60 | 46 | 48 | 58 | 48 | 46 | 48 |  |
