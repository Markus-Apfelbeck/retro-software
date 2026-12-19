# How CalcSim Chess PET 2026.1 was checked

The checks ran in the development tree, with its test harness and the project's emulators; this folder keeps the
expected hash of the bench (`expected/builds.sha256`) that `../build.sh` checks. Every figure below was measured on
16 December 2026.

## The same search as the C64 engine

The C64 engine's test harness runs an engine image on 36 positions at depths 4 and 5 and prints the node count and a
fingerprint of every search:

| Build | Depth 4 nodes | Depth 5 nodes |
|---|---|---|
| CalcSim Chess C64's engine | 91,888 | 246,936 |
| the PET memory map, the C64's table size | 91,888, the same fingerprint | 246,936, the same fingerprint |
| the PET memory map, the product's quarter table | 96,513 (+5.0 %) | 264,418 (+7.1 %) |

The product's build plays the C64 engine's best move in all 36 positions at both depths. Perft on the 24 lines of
the engine's suite gives every count on the PET memory map. The port step's own gate rebuilt the 127 top files of
the development tree through the port with every relocation 0: all byte-identical to the C64 builds.

## The bench on the machines

`bench-pet.prg` searches eight positions at depth 4 and shows each position's best move, its node count and the
clock ticks. On the project's emulated PET (the 4032 and 8032 with their 50 and 60 Hz editors) the node counts
equal the harness's for the PET build: 1279, 4171, 5788, 10355, 1628, 4595, 1630 and 3283, 32,729 in all. The
project's second, independently written PET emulation gives the same node counts and the same clock ticks.

| Machine | Ticks | Seconds | Nodes a second |
|---|---|---|---|
| PET 4032, 60 Hz | 9,294 | 154.6 | 211.7 |
| PET 4032, 50 Hz | 7,688 | 153.6 | 213.1 |
| CBM 8032, 60 Hz | 9,883 | 164.4 | 199.1 |
| CBM 8032, 50 Hz | 8,091 | 161.6 | 202.5 |

The ticks a second, counted over 100 s of emulated time: 60.12 with the 60 Hz editors, 50.05 with the 50 Hz ones.

## Games

The program against itself (`P`) at 2 s a move, each game to its end:

| Machine | Plies | Result |
|---|---|---|
| PET 4032, 60 Hz | 71 | White mates |
| PET 4032, 60 Hz (second emulation) | 180 | Black mates |
| PET 4032, 50 Hz (second emulation) | 69 | White mates |
| CBM 8032, 60 Hz | 121 | White mates |
| CBM 8032, 60 Hz (second emulation) | 134 | Black mates |
| CBM 8032, 50 Hz | 168 | Black mates |
| CBM 8032, 50 Hz (second emulation) | 123 | White mates |

## The media

The disk and the tape were loaded as a visitor loads them, then the memory compared with the PRG:

| Machine | Image | Load time (emulated) | Memory equals the PRG | `RUN` starts it |
|---|---|---|---|---|
| PET 4032, 60 Hz | TAP | 325.5 s | yes | yes |
| PET 4032, 60 Hz | D64, a 2031 at 8 | 4.5 s | yes | yes |
| CBM 8032, 50 Hz | D64 | 4.5 s | yes | yes |

Not yet checked: a real PET; another emulator.
