# Porting MicroChess from the Datapoint 2200 to the Intel 8008

Both chess programs, derived from MicroChess (Copyright 1976 Peter Jennings, benlo.com; MIT licence) for the Micral
N are translations of the Datapoint 2200 editions in `../../datapoint2200/calcsim-chess-datapoint2200`, which are
themselves translations of the Poly-88 editions in `../../poly88/calcsim-chess-poly88`:

| Micral N program | from | algorithm |
|---|---|---|
| **MicroChess for the Micral N** | MicroChess for the Datapoint 2200 (the 1976 algorithm, restored) | the 1976 MicroChess algorithm, its tables, its book and every weakness |
| **CalcSim Chess Micral N** | CalcSim Chess Datapoint 2200 | the completed edition: legal chess, alpha-beta with iterative deepening, quiescence, killers, futility pruning, the opening book |

The 2200's instruction set became the 8008's. The opcodes the two processors share have the same encoding, and the
2200 source is written in its own mnemonics (`LAB`, `LA n`, `AD n`, `JTZ` ...), which name the same operations. The
port is therefore a translation of the parts that differ, not of the program.

## Where the 2200 and the 8008 differ

| Datapoint 2200 Version II | Intel 8008 (MCS-8 user's manual, Rev 4, 1973) | what the port does |
|---|---|---|
| a 16-word return stack; PUSH and POP move H:L to and from it, so a routine can read its own return address | 7 return addresses; an eighth call destroys the oldest (p. 7); no instruction reads or writes the stack | see *Recursion* below |
| two register sets (ALPHA, BETA), each with its own flags | one set: A B C D E H L; the flags cannot be stored | the 2200's console and soft stack ran in the BETA set and left the caller's registers alone; here a register save through a page of its own (SAVEALL) |
| PUSH + RET as a jump through H:L | no jump through a register | a JMP in RAM (`TRAMP`), its address written before each use |
| a 1 ms interrupt (a CALL 0), EI and DI | the Micral N's processor card: eight levels, the clock on level 7 every 10 ms, MAS and DMS mask and unmask (MICRAL Users Manual, pp. 33-38) | see *The clock* below |
| the CRT and keyboard through EX commands | the replica display card reads system RAM; the keyboard on input group 1 (8008 Basic machine contract 1.2, section 6) | a new console (`src/micral.inc`) |
| boot from cassette (RESTART loads the first record) | the image is loaded at 0000 before power-on; INIT starts it at 0000 (contract, section 8) | no loader; 0000 holds `JMP START`, 0038 the clock's `JMP RTCH` |
| no INr/DCr, no rotate through the carry, no LMI | INr/DCr (B-L; the carry kept), RAL/RAR, LMI | the 2200 macros stay valid; new code uses the 8008's own instructions |
| parity flag set on odd parity | set on even parity | none: neither edition tests the parity |

## The assembler

`tools/dp2200asm/dp2200asm.py` is the 2200 assembler of the 2200 editions with a target switch, `CPU 8008`:
- it adds INr/DCr, RLC RRC RAL RAR, RST, INP, OUT, LMI (also `LM n`), HLT and the Micral N's MAS, DMS and REI;
- it refuses BETA, ALPHA, PUSH, POP, EI, DI, INPUT and EX.

`--x8008` writes the program again in the MCS-8 manual's own syntax: one statement per instruction, with Intel's
mnemonics and octal operands. `build.sh` assembles that file with `asm8008`, the project's 8008 assembler (tested
against the manual's printed object code, `../../tools/asm8008`). Both images must be byte-identical.

## Recursion

The 2200 editions move a recursive routine's return address from the return stack to memory (SENTER: POP H:L), and
return through it (SRET: PUSH H:L, RET). The 8008 cannot do that.

**CalcSim Chess Micral N.** Only three routines recursed:
- **SEARCH and PERFT** keep each node's cells in a frame of their ply already. So a node knows its caller by its ply:
  the outermost node (SEARCH at ply 1, PERFT at ply 0) returns by RET to the CALL that started the search, and every
  deeper node jumps back to its parent's continuation (`SRRT`, `PFRET`). The recursive call is a JMP. No return
  address is stored anywhere.
- **PRDEC** (print a number) became a loop over a digit buffer.
- The soft stack of words is gone. Its users (the game record, take-back, the legal-move list, the decimal printers)
  keep their words in cells.

**MicroChess for the Micral N.** The 1976 generator recurses through seven routines (GNM, GNMX, SNGMV, LINE, JANUS,
GENRM, and CMOVE's CHKCHK). A call of one of them is `SCALL`:
1. it writes the address after itself (a label of the macro) onto the soft stack with LMI;
2. it moves the index with a table look-up;
3. it jumps.

`SRET` reads the address into the jump in RAM and jumps there. Both use only loads, stores and jumps, so the flags
and A survive a return (SNGMV and LINE return their result in the flags). CHKCHK leaves CMOVE's return address where
the 8008 put it and returns with RET.

**MicroChess for the Micral N's board look-up.** The 1979 code finds the piece on a square by scanning the 32 slots
of BOARD. That scan took 61 % of the 8008's time. A table of squares (INV) answers it in one load; `OPTIMIZATION.md`
has the measurements. The moves are unchanged.

The harness follows the 8008's return stack in every gate: the editions never hold more than 5 return addresses,
the harness's own entry included.

## The console

The display card shows 16 rows of 64 characters straight from RAM (`SCRN`, 1 K). So there is no screen copy and no
flush: the 2200's six-page copy is gone.
- **The windows.** The board window is columns 0-30. The dialogue is columns 32-63, all 16 rows, and its texts are
  re-worded to 32 columns.
- **The characters the card treats otherwise.** Byte 5CH ends a row on the card, so the console shows it as `/`.
  Codes from 80H up would be drawn as BASIC keywords, so they are blanks.
- **The keys.** END OF LINE (5CH) is the program's CR. The host's Backspace arrives as LEFT, which is the rub-out.
  Other command keys are ignored. While a key is awaited, a cursor `_` stands at the window's cursor.
- **Registers kept.** WH1, CROUT, KEYIN, WINB, WIND and CINIT keep the caller's B, C, D, E, H and L, as the Poly-88
  monitor did:
  - SAVEALL stores H on a page of its own at the offset given by L, so it needs only A free;
  - RESTALL reads L, then H from that page.
- **Where that page is.** In the 2026 edition the page is the frames page of plies 16-31. No output happens while a
  search is that deep, and 16 K has no spare page.

## The clock (CalcSim Chess Micral N)

The time control counts TIMER in 1/60 s, as the 8080 and 2200 editions do. The 8008 cannot keep the flags across an
interrupt (it has no way to store them), so the processor card's clock cannot interrupt a search. TIMER is therefore
kept in two ways:
- **While the program computes,** NODEC adds a node's machine time (`TNODE`, in 1/256 of a tick) at every node. It is
  measured on the gate positions at 500 kHz.
- **While KEYIN waits for a key,** level 7 is enabled and unmasked. The clock's handler (`RTCH`, at 0038H) counts
  6 ticks every 10 interrupts.
  - It keeps A.
  - It returns with Z set, so a key test it interrupted is made again.
  - It uses only B and H:L, which the wait does not use.

The level S, B and N times of the earlier editions (5, 15, 45 s a move) are kept. The 8008 edition adds L (2 minutes)
and X (5 minutes), because the 8008 searches about a tenth of the 8080's nodes in the same time.

## FEN on the replica keyboard

The replica keyboard has capitals only (contract 1.2, 6.2). The F command therefore takes a period before a black
piece (`.P` is a black pawn) and makes every other letter after the board small (side, en passant square). Black's
castling is `.K` and `.Q`. A FEN in small letters, from the harness, passes unchanged.

## Port limits

The 2026 edition keeps the 2200's limits: 200 plies a game, 320 move entries with the search's limit at 256, and
32 plies of search. The 16 K are full: the screen takes 1 K where the 2200's copy took 1.5 K, the frames take the
freed half-K, and the save page shares the frames of plies 16-31.
