# Tests: the port against the 1976 program

`cmp.sh "KEYS"` (after `../build.sh`, run from this folder) gives the same keys, as the KIM-1's codes (00-07 the
digits, 0C C, 0E E, 0F F, 14 PC), to the 1976 program on `mini6502.py` (`kimrun.py`) and to the port on the LH5801
core (`lhrun.mts`), then compares the data page D+50 to D+FF with the KIM-1's zero page 50-FF. Excepted: B2 and B3 (the
two stack pointers, different machines), F3 (the last key: the port's keyboard has no debounce), B7-BA and F4-F6 (the
port's own cells). `LEVEL=superblitz BIN=microchess-pc1500-2026.1-sb-full` runs the fast level.

Results (16 Dec 2026), no byte different in any:

| Keys | 6502 instructions | LH5801 instructions | Line |
|---|---|---|---|
| C PC 6343 F PC (book) | 1,569 | 28,943 (with the shell's display) | 06 01 22 |
| … 7655 F PC 6646 F PC, SUPER BLITZ (out of the book) | 704,761 | 1,487,828 | 04 35 46 |
| the keys above, then (PC E) x 30, SUPER BLITZ | 26.1 M | 52.7 M | |
| C, then (PC E) x 12, NORMAL | 161.7 M | 328.2 M | |

With `ROM=<the PC-1500 system ROM> PCKEYS=1`, `lhrun.mts` reads the keys through the ROM's wait-for-key (E243)
instead of the program's key routine and prints the LCD as text in the ROM's font.
