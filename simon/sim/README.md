# Speed model

| File | |
|---|---|
| `estimate.sh` | runs everything, results in `build/sim/` |
| `workload.c` | the six searches, used by the board bench as well |
| `lx6cost.c` | costs of the instructions an emulated ESP32 has executed |
| `stack_bound.py` | the most stack a call can need, from the call graph |

The assumptions, their basis and the results are in `docs/SPEED.md`.
