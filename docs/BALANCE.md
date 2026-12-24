# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 12784 one-round bouts on the real server scripts in the test world, 15 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TESSHIN | 1504 | 55.0% |  |
| TINK | 1504 | 53.6% |  |
| RIME | 1504 | 52.8% |  |
| ODO | 1504 | 52.0% |  |
| VOLT | 1504 | 50.6% |  |
| GANTO | 1504 | 49.8% |  |
| KODI | 1504 | 49.7% |  |
| BRAKKA | 1504 | 49.6% |  |
| NYX | 1504 | 49.5% |  |
| GRIMHOLD | 1504 | 49.5% |  |
| VESPER | 1504 | 49.2% |  |
| AUREL | 1504 | 49.0% |  |
| PIP | 1504 | 48.9% |  |
| LIN | 1504 | 48.5% |  |
| SEIRYU | 1504 | 48.5% |  |
| MARLO | 1504 | 47.6% |  |
| KAGE | 1504 | 46.3% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 51 | 47 | 48 | 51 | 43 | 59 | 60 | 53 | 54 | 40 | 46 | 44 | 40 | 43 | 65 | 52 |
| VOLT | 49 |  | 49 | 61 | 52 | 50 | 52 | 63 | 41 | 46 | 40 | 48 | 48 | 55 | 47 | 57 | 53 |
| GANTO | 53 | 51 |  | 36 | 53 | 59 | 62 | 45 | 44 | 52 | 41 | 51 | 60 | 49 | 41 | 55 | 45 |
| ODO | 52 | 39 | 64 |  | 50 | 52 | 54 | 54 | 46 | 60 | 43 | 51 | 58 | 50 | 45 | 60 | 55 |
| BRAKKA | 49 | 48 | 47 | 50 |  | 51 | 46 | 55 | 48 | 52 | 40 | 43 | 65 | 45 | 47 | 61 | 47 |
| SEIRYU | 57 | 50 | 41 | 48 | 49 |  | 48 | 45 | 54 | 43 | 49 | 51 | 48 | 52 | 50 | 49 | 41 |
| MARLO | 41 | 48 | 38 | 46 | 54 | 52 |  | 54 | 49 | 49 | 46 | 54 | 48 | 34 | 50 | 53 | 45 |
| NYX | 40 | 37 | 55 | 46 | 45 | 55 | 46 |  | 50 | 55 | 50 | 46 | 50 | 61 | 48 | 46 | 62 |
| RIME | 47 | 59 | 56 | 54 | 52 | 46 | 51 | 50 |  | 62 | 61 | 52 | 52 | 60 | 40 | 47 | 55 |
| LIN | 46 | 54 | 48 | 40 | 48 | 57 | 51 | 45 | 38 |  | 51 | 52 | 55 | 59 | 43 | 46 | 45 |
| TINK | 60 | 60 | 59 | 57 | 60 | 51 | 54 | 50 | 39 | 49 |  | 67 | 52 | 44 | 51 | 54 | 51 |
| AUREL | 54 | 52 | 49 | 49 | 57 | 49 | 46 | 54 | 48 | 48 | 33 |  | 50 | 53 | 48 | 55 | 37 |
| PIP | 56 | 52 | 40 | 42 | 35 | 52 | 52 | 50 | 48 | 45 | 48 | 50 |  | 57 | 52 | 52 | 50 |
| GRIMHOLD | 60 | 45 | 51 | 50 | 55 | 48 | 66 | 39 | 40 | 41 | 56 | 47 | 43 |  | 38 | 54 | 56 |
| TESSHIN | 57 | 53 | 59 | 55 | 53 | 50 | 50 | 52 | 60 | 57 | 49 | 52 | 48 | 62 |  | 64 | 59 |
| KAGE | 35 | 43 | 45 | 40 | 39 | 51 | 47 | 54 | 53 | 54 | 46 | 45 | 48 | 46 | 36 |  | 59 |
| VESPER | 48 | 47 | 55 | 45 | 53 | 59 | 55 | 38 | 45 | 55 | 49 | 63 | 50 | 44 | 41 | 41 |  |
