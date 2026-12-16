# Tests

| File | What |
|---|---|
| `perft-emu-d12.log` | perft depth 1 and 2 on seven positions, run on the 5100 emulator with IBM's ROS (64 KiB, the test build), with the time on the 5100's clock |
| `perft-emu-d3.log` | perft depth 3 on the 5100 emulator |
| `perft-host-d3.log` | perft depth 1 to 3 on seven positions in the host interpreter (`tools/bas5100/perft_host.py`) |
| `tactics.log` | tactical positions at levels 1 and 2 in the host interpreter (`tools/bas5100/tactics_host.py`) |

The host interpreter runs only the BASIC used here, to shorten the edit-test loop. The emulator is the authority.
