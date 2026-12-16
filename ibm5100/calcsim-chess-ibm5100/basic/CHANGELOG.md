# Changelog

## 2026.2: the IBM 5110 (imported 16 Dec 2026)

- Release 2026.2 (11 Dec 2026, in the museum's Library): both builds on the IBM 5110 diskette
  `../../images/CHESS5110.imd`, as the 5110 itself saved them (`SAVE n,'NAME',D80`); the programs are unchanged.
  Tag: `ibm5100-calcsim-chess-2026.2`.

## 16 Dec 2026: new name, version and tag

- Project decision of 16 Dec 2026, one naming convention for the project's chess programs: CHESS 5100 (the play
  build) and CHESS 5100 TEST (the test build) is now the BASIC edition of **CalcSim Chess IBM 5100** 2026.1. The
  folder moved from `ibm5100/chess-basic` to `ibm5100/calcsim-chess-ibm5100/basic`. Tag:
  `ibm5100-calcsim-chess-2026.1`. No program and no file of the cartridge changed.

## 8 Dec 2026: published in retro-software

- CHESS 5100 (play build, `build/CHESS.BAS`) and CHESS 5100 TEST (`build/CHESST.BAS`, with position set-up and
  perft), numbered by `tools/lbas` from `src/CHESS.LBAS`; files 1 and 2 of the cartridge `../../images/CHESS5100.tape`.
