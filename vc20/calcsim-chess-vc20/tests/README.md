# How CalcSim Chess VC 20 2026.1 was checked

The checks ran in the development tree, with its test harness and the project's emulators; this folder keeps the
expected hash of the bench (`expected/builds.sha256`) that `../build.sh` checks. Every figure below was measured on
16 December 2026.

## The same search as the C64 engine

The C64 engine's test harness runs an engine image on 36 positions at depths 4 and 5 and prints the node count and a
fingerprint of every search:

| Build | Depth 4 nodes | Depth 4 fingerprint | Depth 5 nodes | Depth 5 fingerprint |
|---|---|---|---|---|
| CalcSim Chess C64's engine | 91,888 | a3c868d61182c9aa | 246,936 | 9086e7ff3e3f2929 |
| the VC 20 memory map | 91,888 | a3c868d61182c9aa | 246,936 | 9086e7ff3e3f2929 |

The best moves are the C64 engine's in all 36 positions at both depths. Perft on the 24 lines of the engine's suite
gives every count on the VC 20 memory map. The port step's own gate rebuilt the 127 top files of the development
tree through the port with every relocation 0: all byte-identical to the C64 builds.

## The bench on the machines

`bench-vc20.prg` searches eight positions at depth 4 and shows each position's best move, its node count and the
clock ticks. On the project's emulated VC 20 (PAL and NTSC, 32 KB in blocks 1-3 and 5) the node counts equal the
C64 engine's: 1437, 4050, 6375, 8288, 1623, 4669, 1597 and 3280, 31,319 in all. The project's second, independently
written VC 20 emulation gives the same node counts and the same clock ticks.

| Machine | Ticks | Seconds | Nodes a second |
|---|---|---|---|
| VC 20, PAL | 7,659 | 127.5 | 245.6 |
| VIC-20, NTSC | 8,313 | 138.3 | 226.4 |

The ticks a second, counted over 100 s of emulated time: 60.06 on PAL, 60.09 on NTSC.

## Games

The program against itself (`P`) at 2 s a move, each game to its end:

| Machine | Plies | Result |
|---|---|---|
| VC 20, PAL | 88 | Black mates |
| VC 20, PAL (second emulation) | 174 | a dead position (king against king) |
| VIC-20, NTSC (second emulation) | 153 | White mates |

## The media

The disk and the tape were loaded as a visitor loads them, then the memory compared with the PRG:

| Machine | Image | Load time (emulated) | Memory equals the PRG | `RUN` starts it |
|---|---|---|---|---|
| VC 20, PAL | TAP | 310.5 s | yes | yes |
| VIC-20, NTSC | TAP | 336.5 s | yes | yes |
| VC 20, PAL | D64, a 1541 at 8 | 48.0 s | yes | yes |
| VIC-20, NTSC | D64, a 1541 at 8 | 47.5 s | yes | yes |

Not yet checked: a real VC 20; another emulator.
