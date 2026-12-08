# CHESS 5100 PALM

The same chess engine as `../chess-basic`, written in the IBM 5100's own machine code, PALM. It is loaded and started
on a stock 5100 with 16 KiB through IBM's service program DCP1, which the executable ROS of every 5100 carries
(`../docs/PALM-FEASIBILITY.md`). It searches about two thousand times faster than the BASIC program: depth 4 from the
start position in 34 seconds on the 5100's clock.

![CHESS 5100 PALM after 1.d4 Nc6](chess5100p-game.png)

## Running it

On a 5100 with at least 16 KiB, with the cartridge (`../images/CHESS5100.tape`) in the tape unit:

1. Hold CMD and press HOLD, then hold CMD and press the numeric `-`. `DCP1` appears.
2. Hold CMD and press the numeric `x`. `DIAG DCP1` appears.
3. Press `C`, hold CMD and press `8`, then type `1000` (MEM@), `0003` (FILE#), `0000` (SELT), and press EXECUTE.
   File 3 loads into storage from X'1000' (about 30 seconds).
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

## How it works

`DESIGN.md` describes the data layout, the register conventions, move generation, the evaluation, the search and
the keyboard path. The source is `src/CHESS.PASM`, written for the macro step `tools/palmpp`. The PALM assembler
`tools/palmasm` uses IBM's mnemonics.

## Building

`sh build.sh` turns `src/CHESS.PASM` and the tables of `src/mkpst.py` into the image `build/CHESS5100P.IMG`
(X'1000'-X'31FF', 8,704 bytes) and checks it, the expanded source `build/CHESS.ASM` and the listing
`build/CHESS.LST` byte for byte. `sh ../build.sh` writes the image as file 3 of the cartridge, a DCP1 storage dump
(type X'48') as C CMD 9 writes it.

## Verification

- **Perft** on the PALM processor model with plain storage: depth 1 to 4 on seven positions, 28 of 28 counts
  (`tests/perft-palm.log`, with the time on the 5100's clock). Examples: 197,281 from the start, and 4,085,603 for
  kiwipete.
- **Tactics** at depths 2 to 4: mates in one and two, a hanging queen and rook, an attacked knight, promotion,
  recapture (`tests/tactics.log`).
- **On the emulator with IBM's ROS**, 16 KiB:
  - DCP1 C CMD 8 loads file 3 of the cartridge;
  - `BR MEM@ 1000` shows the board;
  - `D2D4` and `C2C4` are answered with Nc6 and Nf6 (`../docs/evidence/`).

## Licence

MIT (`../chess-basic/LICENSE`). `DESIGN.md` CC BY 4.0, the test logs CC0.
