# Changelog

## 16 Dec 2026: new name, version and tag

- Project decision of 16 Dec 2026, one naming convention for the project's chess programs: CHESS 5100 PALM is now the
  PALM edition of **CalcSim Chess IBM 5100** 2026.1. The folder moved from `ibm5100/chess-palm` to
  `ibm5100/calcsim-chess-ibm5100/palm`. Tag: `ibm5100-calcsim-chess-2026.1`. No program and no file of the cartridge
  changed.

## 13 Dec 2026: the match against the Poly-88 published

- The twelve games of CHESS 5100 PALM against CHESS8080-2026 on the Poly-88, with each move's think time
  (`../../docs/media/chess5100-match.pgn`), and the time-lapse video of game 10
  (`../../docs/media/chess5100-battle.mp4`, with its poster frame). Both were played on 8 Dec 2026; see
  `../../README.md`, "The match against the Poly-88". The program itself is unchanged.

## 8 Dec 2026: published in retro-software

- CHESS 5100 PALM, the engine of `../basic` in PALM machine code (`build/CHESS5100P.IMG`), file 3 of the
  cartridge `../../images/CHESS5100.tape`.
- Before publication: the engine no longer refuses a legal move that is first in the move list (pull request #7).
