# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 5168 one-round bouts on the real server scripts in the test world, 3 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| TINK | 608 | 54.1% |  |
| ODO | 608 | 53.9% |  |
| GANTO | 608 | 53.3% |  |
| VESPER | 608 | 51.2% |  |
| AUREL | 608 | 51.1% |  |
| TESSHIN | 608 | 50.5% |  |
| SEIRYU | 608 | 50.5% |  |
| PIP | 608 | 49.8% |  |
| GRIMHOLD | 608 | 49.3% |  |
| RIME | 608 | 49.0% |  |
| BRAKKA | 608 | 49.0% |  |
| NYX | 608 | 48.7% |  |
| MARLO | 608 | 48.7% |  |
| LIN | 608 | 48.7% |  |
| KODI | 608 | 48.2% |  |
| VOLT | 608 | 47.4% |  |
| KAGE | 608 | 46.7% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 47 | 50 | 45 | 47 | 55 | 50 | 47 | 42 | 55 | 50 | 45 | 45 | 53 | 45 | 50 | 45 |
| VOLT | 53 |  | 45 | 34 | 53 | 50 | 53 | 55 | 61 | 47 | 53 | 50 | 47 | 39 | 21 | 53 | 45 |
| GANTO | 50 | 55 |  | 47 | 61 | 53 | 55 | 53 | 55 | 45 | 47 | 47 | 61 | 50 | 50 | 71 | 53 |
| ODO | 55 | 66 | 53 |  | 50 | 58 | 50 | 61 | 55 | 46 | 45 | 55 | 47 | 63 | 47 | 58 | 53 |
| BRAKKA | 53 | 47 | 39 | 50 |  | 55 | 61 | 37 | 55 | 39 | 42 | 53 | 45 | 61 | 53 | 50 | 45 |
| SEIRYU | 45 | 50 | 47 | 42 | 45 |  | 55 | 63 | 53 | 68 | 47 | 39 | 37 | 55 | 55 | 50 | 55 |
| MARLO | 50 | 47 | 45 | 50 | 39 | 45 |  | 55 | 55 | 58 | 32 | 45 | 47 | 42 | 55 | 58 | 55 |
| NYX | 53 | 45 | 47 | 39 | 63 | 37 | 45 |  | 58 | 45 | 50 | 58 | 53 | 34 | 45 | 61 | 47 |
| RIME | 58 | 39 | 45 | 45 | 45 | 47 | 45 | 42 |  | 70 | 50 | 43 | 53 | 47 | 61 | 50 | 45 |
| LIN | 45 | 53 | 55 | 54 | 61 | 32 | 42 | 55 | 30 |  | 47 | 45 | 53 | 58 | 55 | 61 | 34 |
| TINK | 50 | 47 | 53 | 55 | 58 | 53 | 68 | 50 | 50 | 53 |  | 45 | 53 | 58 | 55 | 61 | 58 |
| AUREL | 55 | 50 | 53 | 45 | 47 | 61 | 55 | 42 | 57 | 55 | 55 |  | 50 | 55 | 45 | 42 | 50 |
| PIP | 55 | 53 | 39 | 53 | 55 | 63 | 53 | 47 | 47 | 47 | 47 | 50 |  | 45 | 55 | 37 | 50 |
| GRIMHOLD | 47 | 61 | 50 | 37 | 39 | 45 | 58 | 66 | 53 | 42 | 42 | 45 | 55 |  | 50 | 55 | 45 |
| TESSHIN | 55 | 79 | 50 | 53 | 47 | 45 | 45 | 55 | 39 | 45 | 45 | 55 | 45 | 50 |  | 61 | 39 |
| KAGE | 50 | 47 | 29 | 42 | 50 | 50 | 42 | 39 | 50 | 39 | 39 | 58 | 63 | 45 | 39 |  | 63 |
| VESPER | 55 | 55 | 47 | 47 | 55 | 45 | 45 | 53 | 55 | 66 | 42 | 50 | 50 | 55 | 61 | 37 |  |
