# CalcSim Chess IBM 5100 PALM on the IBM 5110: design notes

11 December 2026. The engine of CalcSim Chess IBM 5100 PALM (`DESIGN.md`) runs unchanged on the IBM 5110. Two
things differ on the 5110: the way the program gets into storage, and the screen and keyboard. All facts below were
measured on the project's 5110 model (calcsim-native exhibits/ibm5110, model ibm5110, 64 KiB, IBM's ROS), as a black
box: what the ROS does was observed in storage and on the screen, and IBM's code was not read.

## Loading: IBM's diagnostic diskette path

The 5110's executable ROS carries DCP (Diagnostic Control Program) with Alter, Display and Branch, like DCP1 on the
5100. The 5110 has no tape dump to storage in DCP, but its call function 0 loads a program from a diskette:

1. DCP diagnostic mode: hold CMD and press HOLD, hold CMD and press the numeric `-`, hold CMD and press the numeric `x`.
   `DIAG DCP` appears.
2. `C`, `0`, EXECUTE: the ROS's diskette read test starts and asks for the diagnostic diskette in drive 1 (with a
   diskette in the drive it first asks to remove it).
3. Insert the diskette and press `C`. The read test checks the drive, reads **file 1** of the diskette into storage
   from X'0800' up to the end of data in its file label, and starts it at X'0800'.

IBM 5110 Maintenance Information Manual SY31-0550-2 (Feb 1979), pp. 4-12 to 4-17 and 4-26: on IBM's diagnostic
diskette, file 1 is the diagnostic support program DSP, "loaded automatically after call functions 0 or 1".

What the read test accepts, measured with the project's own diskette:

| Diskette | Result |
|---|---|
| Volume label ID other than `DIAG01` | `ERROR 020 DRIVE 1` (sense side 0, cylinder 0) |
| Cylinder 0, side 1, record 1 a deleted label slot | `ERROR 021 DRIVE 1` (sense side 1, cylinder 0) |
| Volume ID `DIAG01`, a file label in side 1 record 1, file 1 the program | the program runs |

The contents of other files do not matter. The diskette `../../images/CHESSP5110.imd` is therefore the project's
labelled empty 5114 diskette, plus:
- the volume ID `DIAG01` (owner `CALCSIM`);
- file 1 `CHESSP` (cylinder 2, 21 sectors of 512 bytes): at X'0800' a jump to X'1000' (`LDHI R0,R0,+2` /
  X'1000'), zeros, and from X'1000' the program;
- file 2 `README` (its label in side 1, record 1): one sector of text with the start steps.

No byte of IBM's diskettes is on it. `src/mkchessp5110.py` builds it from the empty diskette (`src/empty5114.imd`)
and the program image.

DCP's I/O function (call function 5, `RD A xxxx F n`) is documented as a second way to read a file into storage. On
the model, it answers `CMD OR INPUT ERROR` even to the manual's own example It is not used here.

## Screen and keyboard on the 5110

| | 5100 | 5110 (measured) |
|---|---|---|
| Screen | X'0200'-X'05FF', 64 x 16, the 5100's display codes | X'0200'-X'05FF', 64 x 16, EBCDIC |
| Keyboard state the program sets in X'00A4' | X'1004' (BASIC's) | X'0103' (BASIC's and DSP's) |
| Where a key arrives | its display code in X'00A1' | its EBCDIC code in X'00B1' (EXECUTE X'2E') |

The ROS also sets X'00B0' to X'FF' for each key. For EXECUTE it did not do so while a program waited on X'00B0', so
the 5110 build waits on X'00B1' instead. It sets X'00B1' to 0 and waits for a code.

The 5110 build (`src/gen5110.py` makes the 5110 source from `src/CHESS.PASM`) changes only the screen and keyboard
adapter:
- `SCREEN` is a shadow screen at X'4000'-X'43FF' in the 5100's display codes, so every drawing routine stays as it
  is. `SYNC` copies it through a 256-byte table into the 5110's screen at X'0200'. It runs before every key wait and
  before each search (`THINKING`).
- `GETKEY` runs `SYNC`, waits for X'00B1', and maps the EBCDIC code back to a 5100 display code. Keys with no
  meaning here are skipped.
- The title reads `CHESS 5110 PALM` (`TTITLE`).

The program is X'1000'-X'25FB' plus the evaluation tables X'2B00'-X'30EF' (listing `build/CHESS5110.LST`). The
build steps are the 5100 build's: `mkpst.py`, `palmpp`, `palmasm` (`build.sh`).

## Play

After the start, `YOUR MOVE=` shows, as on the 5100. Moves are typed as `E2E4` or `5254`, then EXECUTE. `0` makes the
5110 play the side to move, `1` to `5` set the depth (3 at first), `N` starts a new game. RESTART ends the program,
as IBM documents for DCP's diagnostic mode.

Measured: 1.e4 gets the reply `I MOVE B8C6` (depth 3) after 4 to 6 seconds on the 5110's clock.
