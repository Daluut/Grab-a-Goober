# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 8568 one-round bouts on the real server scripts in the test world, 0 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| VESPER | 1008 | 53.1% |  |
| SEIRYU | 1008 | 52.4% |  |
| MARLO | 1008 | 52.3% |  |
| TINK | 1008 | 51.7% |  |
| LIN | 1008 | 51.5% |  |
| RIME | 1008 | 51.3% |  |
| KAGE | 1008 | 50.3% |  |
| AUREL | 1008 | 50.3% |  |
| PIP | 1008 | 50.1% |  |
| GANTO | 1008 | 49.9% |  |
| ODO | 1008 | 49.2% |  |
| NYX | 1008 | 49.0% |  |
| VOLT | 1008 | 48.5% |  |
| KODI | 1008 | 48.5% |  |
| BRAKKA | 1008 | 47.7% |  |
| GRIMHOLD | 1008 | 47.5% |  |
| TESSHIN | 1008 | 46.7% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 54 | 48 | 54 | 48 | 38 | 41 | 56 | 46 | 41 | 46 | 59 | 63 | 48 | 44 | 44 | 46 |
| VOLT | 46 |  | 46 | 51 | 46 | 57 | 51 | 49 | 43 | 43 | 51 | 49 | 46 | 48 | 60 | 43 | 48 |
| GANTO | 52 | 54 |  | 48 | 49 | 41 | 41 | 48 | 57 | 57 | 65 | 41 | 57 | 44 | 52 | 46 | 44 |
| ODO | 46 | 49 | 52 |  | 37 | 38 | 49 | 60 | 48 | 48 | 44 | 52 | 40 | 60 | 59 | 65 | 40 |
| BRAKKA | 52 | 54 | 51 | 63 |  | 44 | 35 | 40 | 52 | 43 | 56 | 46 | 46 | 52 | 44 | 41 | 43 |
| SEIRYU | 62 | 43 | 59 | 62 | 56 |  | 52 | 54 | 48 | 44 | 43 | 51 | 46 | 52 | 67 | 44 | 56 |
| MARLO | 59 | 49 | 59 | 51 | 65 | 48 |  | 60 | 56 | 49 | 41 | 51 | 49 | 49 | 44 | 59 | 48 |
| NYX | 44 | 51 | 52 | 40 | 60 | 46 | 40 |  | 52 | 44 | 41 | 57 | 51 | 46 | 48 | 60 | 51 |
| RIME | 54 | 57 | 43 | 52 | 48 | 52 | 44 | 48 |  | 49 | 57 | 52 | 62 | 62 | 56 | 43 | 41 |
| LIN | 59 | 57 | 43 | 52 | 57 | 56 | 51 | 56 | 51 |  | 37 | 46 | 49 | 60 | 62 | 41 | 48 |
| TINK | 54 | 49 | 35 | 56 | 44 | 57 | 59 | 59 | 43 | 63 |  | 48 | 43 | 54 | 60 | 62 | 41 |
| AUREL | 41 | 51 | 59 | 48 | 54 | 49 | 49 | 43 | 48 | 54 | 52 |  | 46 | 57 | 44 | 57 | 52 |
| PIP | 37 | 54 | 43 | 60 | 54 | 54 | 51 | 49 | 38 | 51 | 57 | 54 |  | 49 | 57 | 44 | 49 |
| GRIMHOLD | 52 | 52 | 56 | 40 | 48 | 48 | 51 | 54 | 38 | 40 | 46 | 43 | 51 |  | 49 | 43 | 51 |
| TESSHIN | 56 | 40 | 48 | 41 | 56 | 33 | 56 | 52 | 44 | 38 | 40 | 56 | 43 | 51 |  | 49 | 46 |
| KAGE | 56 | 57 | 54 | 35 | 59 | 56 | 41 | 40 | 57 | 59 | 38 | 43 | 56 | 57 | 51 |  | 48 |
| VESPER | 54 | 52 | 56 | 60 | 57 | 44 | 52 | 49 | 59 | 52 | 59 | 48 | 51 | 49 | 54 | 52 |  |
