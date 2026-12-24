# Balance: CPU against CPU

Made by `tools/duel_balance.py` (CPU level Normal, 5168 one-round bouts on the real server scripts in the test world, 4 draws, 16 s each on average).
The CPU plays every fighter with the same habits: this finds numbers that are plainly off, not how strong a fighter is in good hands.

| Fighter | Bouts | Win rate | Flag (outside 45-55%) |
|---|---|---|---|
| MARLO | 608 | 53.5% |  |
| GANTO | 608 | 53.0% |  |
| RIME | 608 | 53.0% |  |
| LIN | 608 | 52.8% |  |
| KAGE | 608 | 51.4% |  |
| ODO | 608 | 51.2% |  |
| GRIMHOLD | 608 | 50.8% |  |
| NYX | 608 | 50.7% |  |
| SEIRYU | 608 | 50.2% |  |
| TESSHIN | 608 | 50.0% |  |
| VOLT | 608 | 49.6% |  |
| TINK | 608 | 48.8% |  |
| VESPER | 608 | 47.7% |  |
| AUREL | 608 | 47.5% |  |
| PIP | 608 | 47.2% |  |
| BRAKKA | 608 | 47.0% |  |
| KODI | 608 | 45.7% |  |

## One against another (row's win rate against column)

| | KODI | VOLT | GANTO | ODO | BRAKKA | SEIRYU | MARLO | NYX | RIME | LIN | TINK | AUREL | PIP | GRIMHOLD | TESSHIN | KAGE | VESPER |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KODI |  | 45 | 42 | 47 | 50 | 45 | 37 | 53 | 45 | 45 | 42 | 45 | 63 | 37 | 47 | 42 | 47 |
| VOLT | 55 |  | 53 | 45 | 43 | 58 | 58 | 50 | 34 | 50 | 58 | 47 | 47 | 39 | 47 | 45 | 63 |
| GANTO | 58 | 47 |  | 58 | 53 | 50 | 58 | 61 | 45 | 58 | 42 | 59 | 61 | 50 | 63 | 45 | 42 |
| ODO | 53 | 55 | 42 |  | 58 | 47 | 51 | 61 | 37 | 53 | 61 | 50 | 47 | 55 | 55 | 50 | 45 |
| BRAKKA | 50 | 57 | 47 | 42 |  | 53 | 26 | 39 | 53 | 45 | 58 | 37 | 50 | 58 | 45 | 42 | 50 |
| SEIRYU | 55 | 42 | 50 | 53 | 47 |  | 55 | 47 | 68 | 32 | 47 | 55 | 34 | 61 | 58 | 50 | 47 |
| MARLO | 63 | 42 | 42 | 49 | 74 | 45 |  | 58 | 61 | 50 | 55 | 61 | 66 | 45 | 47 | 49 | 50 |
| NYX | 47 | 50 | 39 | 39 | 61 | 53 | 42 |  | 53 | 58 | 58 | 53 | 58 | 42 | 55 | 42 | 61 |
| RIME | 55 | 66 | 55 | 63 | 47 | 32 | 39 | 47 |  | 61 | 58 | 58 | 58 | 53 | 45 | 53 | 58 |
| LIN | 55 | 50 | 42 | 47 | 55 | 68 | 50 | 42 | 39 |  | 47 | 63 | 63 | 50 | 55 | 58 | 58 |
| TINK | 58 | 42 | 58 | 39 | 42 | 53 | 45 | 42 | 42 | 53 |  | 55 | 45 | 47 | 58 | 58 | 45 |
| AUREL | 55 | 53 | 41 | 50 | 63 | 45 | 39 | 47 | 42 | 37 | 45 |  | 47 | 58 | 47 | 50 | 39 |
| PIP | 37 | 53 | 39 | 53 | 50 | 66 | 34 | 42 | 42 | 37 | 55 | 53 |  | 42 | 45 | 53 | 55 |
| GRIMHOLD | 63 | 61 | 50 | 45 | 42 | 39 | 55 | 58 | 47 | 50 | 53 | 42 | 58 |  | 42 | 47 | 61 |
| TESSHIN | 53 | 53 | 37 | 45 | 55 | 42 | 53 | 45 | 55 | 45 | 42 | 53 | 55 | 58 |  | 45 | 66 |
| KAGE | 58 | 55 | 55 | 50 | 58 | 50 | 51 | 58 | 47 | 42 | 42 | 50 | 47 | 53 | 55 |  | 50 |
| VESPER | 53 | 37 | 58 | 55 | 50 | 53 | 50 | 39 | 42 | 42 | 55 | 61 | 45 | 39 | 34 | 50 |  |
