# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 8568 one-round bouts on the real server scripts in the test world, 7 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| RIME | 1008 | 54.1% |  |
| NYX | 1008 | 52.8% |  |
| SEIRYU | 1008 | 52.5% |  |
| TESSHIN | 1008 | 52.3% |  |
| BRAKKA | 1008 | 51.3% |  |
| VOLT | 1008 | 51.1% |  |
| TINK | 1008 | 50.5% |  |
| GANTO | 1008 | 50.4% |  |
| AUREL | 1008 | 50.1% |  |
| SUMI | 1008 | 49.2% |  |
| PIP | 1008 | 49.2% |  |
| MARLO | 1008 | 48.8% |  |
| ODO | 1008 | 48.6% |  |
| KAGE | 1008 | 48.0% |  |
| KODI | 1008 | 47.7% |  |
| VESPER | 1008 | 46.9% |  |
| GRIMHOLD | 1008 | 46.6% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | SUMI | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 59 | 54 | 59 | 41 | 54 | 44 | 38 | 43 | 44 | 44 | 41 | 47 | 54 | 44 | 49 | 46 |
| VOLT | 41 |  | 54 | 48 | 52 | 59 | 52 | 51 | 49 | 52 | 60 | 60 | 56 | 38 | 40 | 54 | 51 |
| GANTO | 46 | 46 |  | 56 | 57 | 49 | 60 | 56 | 48 | 51 | 30 | 54 | 55 | 54 | 49 | 48 | 48 |
| ODO | 41 | 52 | 44 |  | 52 | 46 | 57 | 32 | 37 | 49 | 48 | 46 | 44 | 55 | 57 | 57 | 60 |
| BRAKKA | 59 | 48 | 43 | 48 |  | 57 | 63 | 51 | 54 | 41 | 60 | 52 | 52 | 56 | 38 | 38 | 60 |
| SEIRYU | 46 | 41 | 51 | 54 | 43 |  | 57 | 59 | 49 | 57 | 56 | 48 | 54 | 57 | 59 | 54 | 56 |
| MARLO | 56 | 48 | 40 | 43 | 37 | 43 |  | 41 | 56 | 54 | 33 | 57 | 46 | 48 | 51 | 68 | 62 |
| NYX | 62 | 49 | 44 | 68 | 49 | 41 | 59 |  | 48 | 44 | 48 | 62 | 57 | 57 | 59 | 43 | 54 |
| RIME | 57 | 51 | 52 | 63 | 46 | 51 | 44 | 52 |  | 52 | 67 | 59 | 46 | 56 | 59 | 51 | 59 |
| SUMI | 56 | 48 | 49 | 51 | 59 | 43 | 46 | 56 | 48 |  | 49 | 33 | 51 | 52 | 37 | 56 | 56 |
| TINK | 56 | 40 | 70 | 52 | 40 | 44 | 67 | 52 | 33 | 51 |  | 52 | 46 | 59 | 44 | 52 | 49 |
| AUREL | 59 | 40 | 46 | 54 | 48 | 52 | 43 | 38 | 41 | 67 | 48 |  | 57 | 56 | 48 | 56 | 51 |
| PIP | 53 | 44 | 45 | 56 | 48 | 46 | 54 | 43 | 54 | 49 | 54 | 43 |  | 48 | 52 | 54 | 44 |
| GRIMHOLD | 46 | 62 | 46 | 45 | 44 | 43 | 52 | 43 | 44 | 48 | 41 | 44 | 52 |  | 40 | 54 | 40 |
| TESSHIN | 56 | 60 | 51 | 43 | 62 | 41 | 49 | 41 | 41 | 63 | 56 | 52 | 48 | 60 |  | 54 | 59 |
| KAGE | 51 | 46 | 52 | 43 | 62 | 46 | 32 | 57 | 49 | 44 | 48 | 44 | 46 | 46 | 46 |  | 56 |
| VESPER | 54 | 49 | 52 | 40 | 40 | 44 | 38 | 46 | 41 | 44 | 51 | 49 | 56 | 60 | 41 | 44 |  |
