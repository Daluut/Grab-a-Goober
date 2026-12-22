# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 8568 one-round bouts on the real server scripts in the test world, 0 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TINK | 1008 | 52.7% |  |
| MARLO | 1008 | 52.6% |  |
| BRAKKA | 1008 | 51.7% |  |
| SEIRYU | 1008 | 51.4% |  |
| LIN | 1008 | 51.0% |  |
| RIME | 1008 | 50.2% |  |
| TESSHIN | 1008 | 50.1% |  |
| KODI | 1008 | 50.1% |  |
| ODO | 1008 | 50.0% |  |
| KAGE | 1008 | 49.3% |  |
| PIP | 1008 | 49.2% |  |
| NYX | 1008 | 49.1% |  |
| GRIMHOLD | 1008 | 49.1% |  |
| GANTO | 1008 | 48.9% |  |
| AUREL | 1008 | 48.8% |  |
| VOLT | 1008 | 47.9% |  |
| VESPER | 1008 | 47.9% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 59 | 62 | 56 | 56 | 51 | 44 | 51 | 40 | 48 | 46 | 56 | 52 | 38 | 56 | 40 | 49 |
| VOLT | 41 |  | 54 | 48 | 48 | 43 | 41 | 56 | 54 | 35 | 51 | 54 | 48 | 59 | 43 | 41 | 52 |
| GANTO | 38 | 46 |  | 52 | 46 | 52 | 41 | 48 | 44 | 44 | 49 | 54 | 57 | 44 | 57 | 57 | 51 |
| ODO | 44 | 52 | 48 |  | 48 | 57 | 54 | 43 | 56 | 48 | 41 | 59 | 49 | 49 | 44 | 44 | 63 |
| BRAKKA | 44 | 52 | 54 | 52 |  | 54 | 49 | 49 | 44 | 48 | 54 | 49 | 56 | 46 | 62 | 51 | 62 |
| SEIRYU | 49 | 57 | 48 | 43 | 46 |  | 57 | 41 | 51 | 56 | 54 | 43 | 54 | 57 | 51 | 59 | 57 |
| MARLO | 56 | 59 | 59 | 46 | 51 | 43 |  | 51 | 43 | 59 | 57 | 52 | 51 | 52 | 56 | 60 | 48 |
| NYX | 49 | 44 | 52 | 57 | 51 | 59 | 49 |  | 52 | 44 | 41 | 49 | 43 | 60 | 40 | 41 | 52 |
| RIME | 60 | 46 | 56 | 44 | 56 | 49 | 57 | 48 |  | 52 | 41 | 46 | 51 | 51 | 40 | 49 | 57 |
| LIN | 52 | 65 | 56 | 52 | 52 | 44 | 41 | 56 | 48 |  | 51 | 62 | 49 | 40 | 46 | 52 | 49 |
| TINK | 54 | 49 | 51 | 59 | 46 | 46 | 43 | 59 | 59 | 49 |  | 54 | 57 | 56 | 51 | 56 | 56 |
| AUREL | 44 | 46 | 46 | 41 | 51 | 57 | 48 | 51 | 54 | 38 | 46 |  | 54 | 51 | 60 | 54 | 40 |
| PIP | 48 | 52 | 43 | 51 | 44 | 46 | 49 | 57 | 49 | 51 | 43 | 46 |  | 60 | 49 | 57 | 41 |
| GRIMHOLD | 62 | 41 | 56 | 51 | 54 | 43 | 48 | 40 | 49 | 60 | 44 | 49 | 40 |  | 44 | 51 | 54 |
| TESSHIN | 44 | 57 | 43 | 56 | 38 | 49 | 44 | 60 | 60 | 54 | 49 | 40 | 51 | 56 |  | 56 | 44 |
| KAGE | 60 | 59 | 43 | 56 | 49 | 41 | 40 | 59 | 51 | 48 | 44 | 46 | 43 | 49 | 44 |  | 57 |
| VESPER | 51 | 48 | 49 | 37 | 38 | 43 | 52 | 48 | 43 | 51 | 44 | 60 | 59 | 46 | 56 | 43 |  |
