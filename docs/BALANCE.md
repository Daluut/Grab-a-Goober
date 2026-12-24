# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 12784 one-round bouts on the real server scripts in the test world, 15 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| ODO | 1504 | 55.1% | HIGH |
| TESSHIN | 1504 | 54.5% |  |
| TINK | 1504 | 54.3% |  |
| AUREL | 1504 | 51.1% |  |
| PIP | 1504 | 50.9% |  |
| SEIRYU | 1504 | 50.8% |  |
| VESPER | 1504 | 49.9% |  |
| NYX | 1504 | 49.7% |  |
| BRAKKA | 1504 | 49.1% |  |
| VOLT | 1504 | 49.0% |  |
| GANTO | 1504 | 49.0% |  |
| LIN | 1504 | 48.8% |  |
| RIME | 1504 | 48.4% |  |
| KODI | 1504 | 48.0% |  |
| KAGE | 1504 | 47.5% |  |
| GRIMHOLD | 1504 | 47.5% |  |
| MARLO | 1504 | 46.3% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 50 | 45 | 46 | 52 | 50 | 48 | 48 | 53 | 45 | 48 | 43 | 51 | 43 | 52 | 45 | 51 |
| VOLT | 50 |  | 57 | 50 | 54 | 47 | 53 | 53 | 47 | 45 | 38 | 54 | 48 | 51 | 48 | 48 | 40 |
| GANTO | 55 | 43 |  | 41 | 39 | 51 | 60 | 44 | 52 | 58 | 51 | 62 | 48 | 47 | 40 | 49 | 45 |
| ODO | 54 | 50 | 59 |  | 49 | 57 | 66 | 49 | 67 | 45 | 45 | 49 | 63 | 71 | 48 | 52 | 57 |
| BRAKKA | 48 | 46 | 61 | 51 |  | 56 | 50 | 47 | 45 | 48 | 45 | 40 | 53 | 60 | 41 | 51 | 44 |
| SEIRYU | 50 | 53 | 49 | 43 | 44 |  | 62 | 56 | 63 | 44 | 48 | 44 | 46 | 55 | 50 | 57 | 50 |
| MARLO | 52 | 47 | 40 | 34 | 50 | 38 |  | 45 | 47 | 56 | 47 | 48 | 46 | 53 | 41 | 51 | 46 |
| NYX | 52 | 47 | 56 | 51 | 53 | 44 | 55 |  | 39 | 43 | 40 | 43 | 51 | 59 | 49 | 56 | 56 |
| RIME | 47 | 53 | 48 | 33 | 55 | 37 | 53 | 61 |  | 46 | 48 | 45 | 48 | 54 | 37 | 62 | 48 |
| LIN | 55 | 55 | 42 | 55 | 52 | 56 | 44 | 57 | 54 |  | 44 | 47 | 42 | 52 | 38 | 40 | 46 |
| TINK | 52 | 62 | 49 | 55 | 55 | 52 | 53 | 60 | 52 | 56 |  | 52 | 54 | 52 | 53 | 53 | 56 |
| AUREL | 57 | 46 | 38 | 51 | 60 | 56 | 52 | 57 | 55 | 53 | 48 |  | 43 | 54 | 45 | 66 | 36 |
| PIP | 49 | 52 | 52 | 37 | 47 | 54 | 54 | 49 | 52 | 58 | 46 | 57 |  | 47 | 55 | 48 | 57 |
| GRIMHOLD | 57 | 49 | 53 | 29 | 40 | 45 | 47 | 41 | 46 | 48 | 48 | 46 | 53 |  | 46 | 50 | 62 |
| TESSHIN | 48 | 52 | 60 | 52 | 59 | 50 | 59 | 51 | 63 | 62 | 47 | 55 | 45 | 54 |  | 62 | 56 |
| KAGE | 55 | 52 | 51 | 48 | 49 | 43 | 49 | 44 | 38 | 60 | 47 | 34 | 52 | 50 | 38 |  | 51 |
| VESPER | 49 | 60 | 55 | 43 | 56 | 50 | 54 | 44 | 52 | 54 | 44 | 64 | 43 | 38 | 44 | 49 |  |
