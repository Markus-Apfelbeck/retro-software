# Porting MicroChess to the Datapoint 2200

Two editions of MicroChess (Copyright 1976 Peter Jennings, benlo.com; MIT licence) run on the Datapoint 2200
Version II with 16K of memory:

- **MicroChess for the Datapoint 2200**, the 1976 edition, translated from the Intel 8080 source MicroChess for the
  Poly-88. Its algorithm, its tables and its choices are unchanged, so it plays the same moves as the 8080 program.
- **CalcSim Chess Datapoint 2200**, from CalcSim Chess Poly-88: the completed edition with full rules (castling, en
  passant, promotion, draws), alpha-beta search with iterative deepening, quiescence, killer moves, futility
  pruning, a time control and an opening book. Its algorithm is the 8080 edition's, unchanged.

Both load from cassette (RESTART) and run in the machine's two screen windows: the board on the left, the
dialogue on the right.

## Where the 8080 and the 2200 differ

| 8080 | Datapoint 2200 Version II | what the port does |
|---|---|---|
| memory stack (PUSH/POP of register pairs, SP anywhere in RAM) | a 16-word stack of return addresses only (PUSH/POP move H:L there) | a soft stack in the beta register set: SENTER/SRET hold return addresses of recursive routines in two pages (high, low bytes) indexed by beta E; SPUSH/SPOP and their B/D/A forms keep data words there |
| BC, DE, HL as 16-bit pairs; INX, DCX, DAD, LHLD, SHLD, LDA, STA | H:L is the only memory pointer; no 16-bit arithmetic; no direct-address loads | macros: LHLD_, SHLD_, LDE_, SDE_, DADD_, INXH_, XCHG_ ...; single-page cells reached by LH/LL and LAM/LMA |
| INR/DCR of registers and memory | none | AD 1 / SU 1 through A (INL_, INRM_ ...); A and the carry change, which the translation checks at every use |
| `MVI M,n` | undefined on the 2200 | LMI: LA n / LMA |
| RST and a vectored interrupt | one interrupt, every millisecond, as a CALL 0; not disabled by its own call | 2026: location 0 holds DI, JMP TICK (r2); TICK keeps the clock in the beta set (its BETA is followed by an instruction that uses no H:L address, see below); the console's beta sections run with interrupts off and open a window while they wait |
| memory-mapped or monitor I/O (Poly-88) | the CRT and keyboard through EX commands, cursor addressing, no read-back | a screen copy in memory; printing changes the copy and marks columns; FLUSH writes the marked cells in scan order |

## Where the 2026 edition's RAM went

The 8080 edition uses 8K of RAM (4000H-5FFFH) for its data, beside 6.1K of code. On the 2200 the code grows to
about 8.3K (each 16-bit operation becomes a few 8-bit ones). Together they do not fit 16K without changes:

- SEARCH's per-ply cells (12 bytes a ply) go into frames, not onto a stack, and the frames and the soft
  stack live in the screen copy's unused columns 80-127.
- The killers and the start position's block use page 0 after the boot (the loader is dead by then).
- The input line uses the top of the move stack: only a search reaches that slack, and no input is read
  during a search.
- The texts and the opening book are placed around the page-aligned tables so that the alignment wastes
  little.

## Port limits (CalcSim Chess Datapoint 2200)

| limit | 8080 edition | 2200 edition | effect |
|---|---|---|---|
| game length | 400 plies | 200 plies | a longer game ends with "Game too long." |
| move stack | 704 entries, no new node above 640 | 320 entries, no new node above 256 | a node above the limit is evaluated statically |
| search depth in plies | 40 | 32 | the same rule at a lower ply |
| killers cleared at the start of a search | 256 bytes | 128 bytes (32 plies) | none: the plies above 32 are never searched |

In positions where these limits are not reached, the 2200 searches the same tree as the 8080: the same move,
score and node count. The gates below check that.

## Gates

- **Perft.** Move generation, make and unmake on both machines: 24 standard positions, up to depth 4. The
  expected values are checked against an independent perft.
- **Fixed-depth search.** Both machines run THINK with the clock frozen and the book off, stopped after a
  given depth. The move, score and node count must agree, on 36 positions at depths 2 and 3.
- **Opening book.** At every ply of a book line, the move chosen for each of 16 clock values must agree.
- **1976 edition.** The generator's move list must match at every perft node. GO at levels S, B and N must
  match on the 36 positions.
- **Tape.** Both editions boot from their cassette images on the chip model and on the gate-level model,
  and the screens agree.

## The register-set switch takes effect one instruction late

The processor drawing (03-1-01-0053) shows that BETA (and ALPHA) selects the new register set only from the
next instruction's cycle 0, T2. The instruction right after a switch still forms its memory address from the
old set's H:L. The Reference Manual does not say so. TICK first read `BETA; PUSH`, so its PUSH saved the alpha
set's H:L, and its closing POP gave that value to the beta set. FLUSH, which keeps its pointer into the
screen copy in the beta H:L across its interrupt window, then sent the wrong cells to the screen. The gate-level board
did exactly that, and the screen was damaged once the clock ran. The chip model switched at once, and the program seemed
correct there (calcsim #3831). TICK now reads `BETA; LAA; PUSH`: the LAA takes 3.2 µs a tick. With it, the
2026 tape gives the same screens, pixel for pixel, on both models. The rule for 2200 code: after a register-set
switch, the next instruction must not use H:L as an address (no PUSH, LrM, LMr or ALU M form). TICK was the only
place in either edition that broke it; the soft stack's BETA is followed by POP or by a register load.

## The clock handler must not run twice at once (revision r2, 9 Dec 2026)

Taking the 1 ms interrupt does not disable interrupts. In the first release (r1) TICK ran with them on, so a
request that was held (by a DI section) and taken late could be followed by the next request while TICK was still
running. TICK then ran inside TICK; the inner one ended with ALPHA, and the outer one went on in the alpha set: its
stores went through the main program's H:L and its POP overwrote it (calcsim #3862). On the chip engine it once
turned a 5-second move limit into 141.9 seconds, and in a tournament on the gate engine three games stopped
answering. Revision r2 makes TICK impossible to enter twice: location 0 holds `DI; JMP TICK`, and TICK ends with
`POP; ALPHA; EI; RET`. EI takes effect after the next instruction (Reference Manual p. 3-3), so the return comes
first. It costs one DI and one EI a tick. The 1976 edition has no clock; its tape is unchanged.

## Build

`./build.sh` joins the parts, assembles them with dp2200asm (Datapoint's assembler syntax, with an extended
dialect for macros, expressions and assertions) and writes the cassette images. The build is
byte-reproducible.
