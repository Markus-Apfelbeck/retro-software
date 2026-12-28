# MicroChess for the PET 2026.1

MicroChess, the chess program Peter Jennings wrote in 1976 for the 1 KB of the KIM-1, on the Commodore PET. The
program is the 1976 one, byte for byte and at the same addresses; the PET supplies what the KIM-1's monitor did (the
six-digit display and the keypad), and a loader puts the program in place.

MicroChess © 1976 Peter Jennings, benlo.com, used with permission. Peter Jennings has given the project his
consent. The port of 2026 is MIT, as his page asks of derivations (`LICENSE`).

![C and RETURN on a PET 2001: the computer opens with its Giuoco Piano, 0F 13 33](docs/images/open-2001.png)
![The same game on an 8032's 80 columns, the computer's bishop from 02 to 46](docs/images/game-8032.png)

## Run it

- **Machines:** a PET 2001 with 8 KB or more (BASIC 1 or 2), a 4032 or an 8032 (BASIC 4). The program finds out
  which: 80 columns means an 8032 and its business keyboard, everything else is read with the graphics keyboard (the
  2001's keyboard is wired the same). A 4032 with a business keyboard is not recognised.
- **From the disk** (`../images/microchess-pet-2026.1.d64`): `LOAD"*",8` and `RUN`.
- **From the tape** (`../images/microchess-pet-2026.1.tap`): `LOAD` and `RUN`; about 63 seconds of tape.
- **The program alone:** `../images/microchess-pet-2026.1.prg` loads at `$0401` (`SYS 1037` starts it).
- **The screen:** the board as the 1976 manual draws it, the computer's end at the top, ranks 0-7 from the top and
  files 0-7 from the left (the program's own octal notation: square 13 is rank 1, file 3). The computer's men are in
  reverse video. Under the board, in big characters, the six digits the KIM-1 showed on its LEDs: the man, the FROM
  square, the TO square.
- **The keys** are the KIM-1's, as the manual describes them:
  - `C` sets up a new game, the computer playing White (CCCCCC); `E` exchanges the men (EEEEEE), so `C` then `E`
    starts a game with the computer playing Black;
  - your move: the FROM square, the TO square (four digits 0-7), then `F`;
  - `RETURN` (the KIM-1's [PC]) lets the computer play its move;
  - `RETURN`, `E`, `RETURN`, `E` ... lets it play against itself.
- **Port keys:** `L` steps through the manual's three levels (NORMAL, BLITZ, SUPER BLITZ; it writes the two level
  bytes the manual's table names, 02F2 and 018B), `STOP` returns to BASIC.
- **The computer's answers:** a move, or `FF FF FF` when it resigns. Pawns are not promoted by the program; the
  manual explains how to place a queen by hand on the KIM-1, which the port does not offer.

## Take it home

| File | What | Size |
|---|---|---|
| `../images/microchess-pet-2026.1.d64` | the disk: one program, `MICROCHESS` | 174,848 bytes |
| `../images/microchess-pet-2026.1.tap` | the tape, as the PET's own SAVE writes it (TAP version 1) | 145,620 bytes |
| `../images/microchess-pet-2026.1.prg` | the program alone | 2,613 bytes |

## How it works

- **The loader.** `RUN` starts the program at `SYS 1037`. It switches the screen to capitals and graphics, turns the
  interrupts off, finds the model, draws the board's frame and texts, saves the PET's pages 0-3 to `$1000`, copies
  the two blocks of 1976 to `$0000-$03FF` and `$1780-$17E5`, and writes two jumps where the KIM-1 monitor's routines
  stood: `$1F1F` (*OUT, which shows the display bytes F9-FB) and `$1F6A` (*GETKEY, which returns the key pressed).
  Then it jumps to `$0000`, MicroChess's own start.
- **The display.** Behind `$1F1F` the PET draws the board from MicroChess's own piece table (50-6F) whenever the
  program asks for its display after a move, and the three display bytes as six big hexadecimal digits.
- **The keyboard.** Behind `$1F6A` the PET reads its keyboard matrix through PIA 1 (`$E810` selects the row, `$E812`
  gives the columns, a pressed key pulling its column low; Commodore, the PET schematics and their keyboard matrix
  chart), twice about a millisecond apart, and returns the
  KIM-1's key codes: 0-F, `$14` for [PC], `$15` for no key. The interrupts stay off while MicroChess runs, as on the
  KIM-1, so the PET's own keyboard routine never runs.
- **Back to BASIC.** `STOP` puts pages 0-3 back, restores the stack pointer and the interrupts, clears the screen and
  returns to BASIC.

## How it was checked

`tests/README.md`: the KIM-1 original (the project's emulated KIM-1 with Commodore's 6530 ROMs) and the port (the
project's emulated PET) were given the same keys; after every move both showed the same digits and held the same zero
page, 364 answers on six PET configurations at all three levels. Checked in emulation only. No report from a real PET
exists yet.

## Build it

`sh build.sh` (from anywhere) checks the two KIM-1 blocks against `kim1/SHA256SUMS`, assembles the port with ACME
0.97, writes the disk with VICE's c1541 and the tape with `../../tools/cbmtap/cbmtap.py`, and checks all three
against `../images/SHA256SUMS`. Needs ACME 0.97, c1541 from VICE 3.7 or newer and Python 3.8 or newer.

## Layout

```
build.sh                 the build and its byte check
src/microchess-pet.a     the port: loader, display, keyboard, level key, return to BASIC
kim1/                    the two blocks of 1976 and their SHA-256
tests/README.md          how it was checked, and the results
docs/images/             screenshots
```

## Licence and provenance

MicroChess © 1976 Peter Jennings, benlo.com, used with permission; MIT with the reference Copyright 1976 Peter
Jennings benlo.com (`LICENSE`). `NOTICE` names the parts and their terms, `PROVENANCE` where each came from.
