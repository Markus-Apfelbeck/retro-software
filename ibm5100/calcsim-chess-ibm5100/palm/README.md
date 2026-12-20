# CalcSim Chess IBM 5100 2026.1, PALM edition

The same chess engine as `../basic`, written in the IBM 5100's own machine code, PALM. It is loaded and started
on a stock 5100 with 16 KiB through IBM's service program DCP1, which the executable ROS of every 5100 carries
(`../../docs/PALM-FEASIBILITY.md`). It searches about two thousand times faster than the BASIC program: depth 4 from the
start position in 34 seconds on the 5100's clock.

![CalcSim Chess IBM 5100 PALM after 1.d4 Nc6](chess5100p-game.png)

## Run it

**In the exhibit** (the IBM 5100 in the project's museum): open the Library entry *CalcSim Chess IBM 5100* and
choose the ready-to-run start *CalcSim Chess IBM 5100 PALM* (`ibm5100.bundle.chess5100-palm`). It puts the cartridge
in the tape unit, restarts the 5100, keys IBM's DCP1 steps below and is ready when `YOUR MOVE=` shows. To do it by
hand in the exhibit, insert `../../images/CHESS5100.tape` into the built-in tape unit and follow the steps for a
real 5100. On a PC keyboard, Ctrl is CMD, Pause or F12 is HOLD, Enter is EXECUTE, and the number pad gives the
numeric keys (Ctrl with the number pad's `-`, `*` and `8` for CMD with the numeric `-`, `x` and `8`).

**On a real IBM 5100** with at least 16 KiB, with the cartridge in the tape unit:

1. Hold CMD and press HOLD, then hold CMD and press the numeric `-`. `DCP1` appears.
2. Hold CMD and press the numeric `x`. `DIAG DCP1` appears.
3. Press `C`, hold CMD and press the numeric `8`, then type `1000` (MEM@), `0003` (FILE#), `0000` (SELT) on the
   numeric keys, and press EXECUTE. File 3 loads into storage from X'1000' (about 30 seconds).
4. Type `B` `R` `1000` and press EXECUTE. The board appears with `YOUR MOVE=`.

These are IBM's own steps (5100 Maintenance Information Manual SY31-0405-3, pp. 3-17 to 3-26). As IBM documents,
DCP1's diagnostic mode does not return to BASIC or APL: press RESTART to leave the program.

Moves are typed as `E2E4` or `5254`, then EXECUTE. A fifth character chooses the promotion piece: `Q R B N` or
`5 4 3 2`. Castling is the king's move. Other inputs:

| Input | Effect |
|---|---|
| `0` | the 5100 plays the side to move, from now on (it plays Black at first) |
| `1` to `5` | the search depth (3 at first) |
| `N` | a new game |

**On the IBM 5110** with 32 KiB or more (the program's shadow screen ends at X'43FF'; measured on 64 KiB), the
edition's 5110 build from `../../images/CHESSP5110.imd` (in the exhibit: the Library entry's start for the 5110),
loaded the way IBM loads its diagnostic diskette:

1. Hold CMD and press HOLD, hold CMD and press the numeric `-`, hold CMD and press the numeric `x`. `DIAG DCP`
   appears.
2. Type `C`, `0` and press EXECUTE. The diskette read test asks for the diagnostic diskette: remove any diskette
   from drive 1, press `C`, insert `CHESSP5110.imd`, press `C`.
3. File 1 loads into storage from X'0800' and starts; `YOUR MOVE=` shows, and the game is as on the 5100.

The 5110 build differs from the 5100 build only in its screen and keyboard adapter (`DESIGN-5110.md`).

## How it works

`DESIGN.md` describes the data layout, the register conventions, move generation, the evaluation, the search and
the keyboard path. The source is `src/CHESS.PASM`, written for the macro step `tools/palmpp`. The PALM assembler
`tools/palmasm` uses IBM's mnemonics.

## Build it

Tools, all in this repository and pinned with it: `tools/palmpp` (the macro step, Python 3), `tools/palmasm` (the
PALM assembler with IBM's mnemonics, Rust; `tools/palmasm/PINNED.md` names its pinned source), `tools/mktape5100`
(writes the cartridge). From the repository root:

    sh ibm5100/build.sh

builds every program of the cartridge and the cartridge itself and checks each byte for byte (this program alone:
`sh ibm5100/calcsim-chess-ibm5100/palm/build.sh`; it needs `cargo`, offline). What it does here:

| Output | From | SHA-256 | Check |
|---|---|---|---|
| `build/CHESS.ASM`, the expanded source | `src/CHESS.PASM` and the tables of `src/mkpst.py` by `tools/palmpp` | `8833572042f444cab7efe3a44e8fbd3a362a2353c6be8d31aa2007bd14956a61` | rebuilt and compared byte for byte |
| `build/CHESS.LST`, the listing | `build/CHESS.ASM` by `tools/palmasm` | `b6a134e2b0c259480baf5c0f25bfcb1f6c006922a677232ddd9d61742be62cfe` | rebuilt and compared byte for byte |
| `build/CHESS5100P.IMG`, X'1000'-X'31FF' (8,704 bytes) | the assembled program, padded with zeros | `32af25cfb7bfd8a9dc5ef00ad9158ac12ffdebb92d49326d97cd98bc0924a06c` | rebuilt and compared byte for byte |
| `../../images/CHESS5100.tape`, file 3 | the image by `tools/mktape5100`, a DCP1 storage dump (type X'48') as C CMD 9 writes it | see `../../README.md` | rebuilt and compared byte for byte by `../../build.sh` |

## Verification

- **Perft** on the PALM processor model with plain storage: depth 1 to 4 on seven positions, 28 of 28 counts
  (`tests/perft-palm.log`, with the time on the 5100's clock). Examples: 197,281 from the start, and 4,085,603 for
  kiwipete.
- **Tactics** at depths 2 to 4: mates in one and two, a hanging queen and rook, an attacked knight, promotion,
  recapture (`tests/tactics.log`).
- **On the emulator with IBM's ROS**, 16 KiB:
  - DCP1 C CMD 8 loads file 3 of the cartridge;
  - `BR MEM@ 1000` shows the board;
  - `D2D4` and `C2C4` are answered with Nc6 and Nf6 (`../../docs/evidence/`).

## Licence

MIT (`../basic/LICENSE`). `DESIGN.md` CC BY 4.0, the test logs CC0.
