# How MicroChess for the PET 2026.1 was checked

The checks ran on the project's emulators on 16 December 2026, with two measurement tools that are not included here:

- `mcverify` loads MicroChess into the KIM-1 as the manual says (the two blocks, [RS] [AD] 0000 [GO]) and the port
  into the PET (the program as LOAD places it, SYS 1037), then gives both the same keys. After each [PC] (RETURN on
  the PET) it waits until each machine waits for a key again and compares the display bytes F9-FB, the board 50-6F
  and the rest of zero page up to EE (EF-FF belong to the KIM monitor).
- `cbmrun` loads the disk and the tape as a visitor would (LOAD"*",8 or LOAD, then RUN), requires the memory to equal
  the program and plays the first book move.

Results:

| PET | level | keys | moves compared | identical |
|---|---|---|---|---|
| 2001 (BASIC 2, 8 KB) | NORMAL | C, then 40 x (RETURN, E): the program against itself | 40 | 40 |
| 4032-60 | NORMAL | the same | 40 | 40 |
| 8032-60 | NORMAL | the same | 40 | 40 |
| 4032-50 | BLITZ | the same | 40 | 40 |
| 2001 (BASIC 2, 8 KB) | SUPER BLITZ | the same | 40 | 40 |
| 8032-50 | NORMAL | C E, then four moves typed for White, each answered | 4 | 4 |
| 2001 (BASIC 1, 8 KB) | SUPER BLITZ | C, then 10 x (RETURN, E) | 10 | 10 |
| 4032-60 | SUPER BLITZ | C, then 150 x (RETURN, E) | 150 | 150 |

Of the 40 answers in a game against itself, 25 are moves and 15 are resignations (FF FF FF), the same on both
machines. The analysis took the same time on both within 0.2 % (NORMAL: 1071.2 s on the KIM-1, 1072.0-1072.6 s on
the PETs for 40 answers, sampled every 0.2 s).

STOP returns to BASIC on the 2001 (BASIC 1 and 2), the 4032 and the 8032 (`PRINT 6*7` answers 42 afterwards).

Media: the tape loads on the 2001 (63.5 s) and the 4032 (63.0 s), the disk on the 4032 and the 8032 (1.5 s); the
memory then equals the program and the first move is the book's 0F 13 33. Loading from
a disk on the 2001 was not checked.
