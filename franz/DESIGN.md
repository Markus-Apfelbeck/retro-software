# Franz, a chess engine for the Tandy Color Computer 3 with an HD6309: the design

Franz is the engine of CalcSim Chess CoCo; its first version is Franz I. It belongs to the family of LEO (6502,
`../leo/`), Xaver (Z80, `../xaver/`) and Willi (68k, `../willi/`) and reuses their search and their evaluation data.

**The machine.** A Color Computer 3 leaves the factory with a 68B09E, an MC6809-compatible processor. The HD6309 is an
upgrade: an owner takes the 68B09E out and puts Hitachi's HD63B09E or HD63C09E in its place. The engine is written for
the upgraded machine and uses all of the HD6309. The same source also builds a plain MC6809 version for the machine as
sold; that version is the measuring stick of this document and a fallback, and no decision is made in its favour.

**Two kinds of numbers stand here, and each says which it is.** *Calculated* figures come from printed instruction
tables, through the project's own counter (`../tools/asm6309/`, whose README names the source of each count); the
fragments counted are in `counts/`. *Measured* figures come from the machine code (`asm/`) running on the project's
cycle-exact models of the MC6809E and the HD6309E in a bare test machine (`harness/`): RAM, the table's window, no
video, no interrupts. The models are built from the same documents; no figure comes from a real machine. The commands
at the end print every figure again.

Sources for the machine: Tandy, *Color Computer 3 Service Manual* (SM, with its section); for the processor the six
documents listed in `../tools/asm6309/README.md` (H, B, S, O, L, A).

## 1. What the processor is good at, and what follows

| Property | Clocks, native mode | Consequence |
|---|---|---|
| Indexed access with a constant offset of -16 to 15, or of -128 to 127 | 1 more than without | a sliding piece's ray is a row of `LDB n,X` with the square's address in X: no index to step |
| Direct page access | 3 for a byte, 4 for a word; the page register DP is a program's own | a search node's variables get a page of their own (section 4) |
| Push and pull | 4 + 1 a byte | lists are written by pushing |
| `ABX` | 1 (MC6809: 3) | a table of four-byte entries is indexed by four ABX |
| 16-bit load, add, compare, exclusive-or | 4 to 6 | scores, moves and keys are handled as words |
| `TFM` | 6 + 3 a byte | block copies; not fills (section 7) |
| `MULD`, `DIVQ` | 28 to 31, 34 to 37 | the evaluation's blend, the root's tables, the clock |

What it lacks: a barrel shifter, a bit scan and a 64-bit register. Bitboards are therefore out: one exclusive-or of
two bitboards in memory is `LDD`, `EORD`, `STD` for each 16 bits, 52 to 76 clocks for all 64, and a sliding attack
needs many of them. A ray step over an empty square costs 8.

## 2. Which family's design fits

| | LEO (6510) | Xaver (Z80) | Willi, light profile (68000) |
|---|---|---|---|
| Data widths | bytes, scores of 16 bits, keys of 32 | the same | 32-bit words, keys of 64 bits |
| Working set | 64 KB with the program | 32 KB, the table outside | 119 KB of code and 211 KB of data, a frame of 4.5 KB a node |
| Clocks a node (measured there) | 3,991 at 0.985 MHz | 13,529 to 14,712 at 3.58 MHz | about 19,600 at 7.09 MHz |
| Nodes a second | 247 | 242 to 264 | 244 to 342 |
| Evaluation | by table lookups, kept by make | the same | pawn table and file terms, computed |

The search of LEO and Xaver is one design: Xaver was built node for node against LEO. It works in bytes and words, its
evaluation costs a few additions a move, and it fits the 64 KB that the processor sees at once. Willi's search is the
richer one but rests on 32-bit registers: its move words, keys and pawn terms would each take two to four HD6309
instructions for one of the 68000's.

Decision: **LEO's and Xaver's search and incremental evaluation, with a layout made for this processor**, and those of
Willi's and Xaver's additions that paid on slow machines and need little code. In the order in which they are to be
tried, with the self-play result on their own machine:

| Idea | From | Result there |
|---|---|---|
| tables for the root's pawns and kings, one set a colour | LEO VII.4 | +47.0 Elo [+29.8, +64.4], 1,228 games at the C64's match control |
| losing captures after the quiet moves | Xaver III.1 | +19.6 [+5.8, +33.5], 1,470 games at 10 s of Z80 time |
| the table in the quiescence, with a table of 256 KB | Willi II.2 light | +18.6 [+14.9, +22.4], 23,424 games at equal 68000 time |
| the K+P v K bitbase below a small end game | Xaver III.1 | +4.3 [+1.8, +6.9], 3,998 games from end-game starts |

None of these results is a claim about this engine. Each is tested here before it is switched on for good. The first
two are in the reference already, as LEO VII.4 has them (section 9).

## 3. The board

- **0x88 squares, one byte each, holding the piece's slot** and not its kind: 0 empty, $10-$1F White's sixteen slots,
  $20-$2F Black's, $80 off the board, with a margin of two ranks below and above. The colour is a bit (`BITB #ENEMY`),
  the end of the board is the sign, and the kind, the capture value and the record page are looked up by slot where
  they are needed. LEO keeps kind and slot in two cells a square, so it writes twice as many bytes for each move.
- **The piece list**: 32 squares by slot, grouped by kind, $80 for a captured piece.
- **Piece-square records**: for each piece and square eight bytes: the 32-bit key, the middle-game score, the end-game
  score less the middle-game one. On a 0x88 board the square times four leaves a free half behind each rank: the key
  lies at 4s and the scores at 4s + 32, so a piece takes 512 bytes without a hole, and make reaches the whole record
  through one pointer.
- **A move is one word**, from and to; bit 7 of the first byte marks a special move (promotion, castling, e.p.), so
  the load itself tests for it. Killers, the table's move and the principal variation are words, compared by one
  `CMPD`.

## 4. A page for each ply

DP holds the page of the node being searched. A node's window, depth, flags, list bounds, killers, key, scores, clock,
rights and e.p. square lie in that page and are read in 3 or 4 clocks. Make writes the child's state into the child's
page through Y; the parent's stays where it is, so **unmake restores the board and nothing else**. Entering a child
and coming back costs 24 clocks (`PSHS DP`, `TFR A,DP`, `LBSR`, `PULS DP`). Saving and restoring twelve bytes of state
on a stack costs 88, by `LDQ`/`STQ` 114, by TFM 71, and LEO saves its lists' cells besides.

40 plies take 10 KB. The page's upper half is free for the quiescence's short lists.

The plain MC6809 can do the same; it is the processor family's own strength, not the HD6309's.

## 5. Memory

The processor sees eight windows of 8 KB, each filled by one of 64 blocks (SM 1.5). Two complete sets of windows, task
0 and task 1, are switched by one bit of $FF91.

| Window | Task 0, the search | Task 1, the program around it |
|---|---|---|
| $0000 | stack, move list, score plane, board, small tables | the same block |
| $2000 | records (6 KB), attack tables | screen |
| $4000 | 32 of the plies' pages | screen |
| $6000 | 8 plies' pages, history, pawn terms | screen |
| $8000 | engine code (from $6DE0) | screen (30,720 bytes at 320 x 192 in 16 colours) |
| $A000 | engine code | program code |
| $C000 | **the transposition table's window** | book, texts, pieces' pictures |
| $E000 | engine code, the evaluation's rare parts | program code |
| $FE00 | the same memory in every map ($FF90 bit 3): interrupt entries, map switching | the same |

**512 KB, 64 blocks.**

| Blocks | Use |
|---:|---|
| 7 | task 0's fixed blocks |
| 6 | task 1's screen (4) and program |
| 32 | transposition table, 256 KB: 32,768 entries of 8 bytes in buckets of two |
| 4 | two sets of root tables and their source tables |
| 3 | K+P v K bitbase (24 KB) |
| 2 | opening book |
| 1 | texts and help |
| 9 | reserve: a second screen, a larger pawn table |

**128 KB, 16 blocks** ($30 to $3F): 7 fixed, 4 for the program with a screen in 4 colours (15,360 bytes), 4 for a
table of 32 KB (4,096 entries), 1 for book and texts; no bitbase. On such a machine the two highest address lines of
the memory map are not connected, so blocks $30 to $3F appear again at $00, $10 and $20. The program finds the size at
the start by writing through block $30, reading through block $10 and putting the old byte back; the engine reads the
table's size and block mask from two cells, so one binary serves both.

**The table's window** takes one store to $FFA6 in a probe or a store: the bank is five bits of the key. A complete
probe that finds nothing costs 46 clocks. LEO probes the table in 0.15 of its nodes; with the probe in the quiescence
as well it is about one a node.

An entry: 16 bits of the key, move, score, depth with bound, age. The bucket takes 14 bits of the key; the check word
holds 16, four of them bits of the bucket, so 26 bits tell two positions apart. The table's move is tested against the
board before it is played.

**Interrupts and the stack in native mode.** An interrupt pushes 14 bytes in native mode, W between B and DP, and the
return address lies at 12,S (B 4.7). The system stack is used only as a stack that grows down, and every list written
through S is written by pushing: what lies below S is never data. V is not saved by an interrupt, so no handler
touches it. The search runs with one interrupt, the 60 Hz (PAL 50 Hz) border tick, whose handler lies in the constant
page at $FE00 and needs no map change. Its cost is about 21 clocks of entry (assumed, section 7) and 36 of body and
return: 0.2 % of the machine.

**Vectors and the trap.** The words at $FFF0 to $FFFF always come from the internal ROM, even when it is banked out.
In the NTSC machine's ROM they lead into the constant page: SWI3 $FEEE, SWI2 $FEF1, FIRQ $FEF4, IRQ $FEF7, SWI $FEFA,
NMI $FEFD, three bytes each, room for a jump. The word at $FFF0, reserved on the 68B09E, is $0000, so the HD6309's
trap goes to address $0000. The block in window $0000 is the same in both maps and starts with a jump to the trap
routine. A program that calls a zero pointer by mistake arrives there as well, without a trap's stack frame; the
routine asks MD's bits 6 and 7 (`BITMD`) first and treats the call without either as that error.

## 6. The speed

**Measured** on the processor models: 150 middle-game positions, a fresh search to depth 5 each, 967,777 nodes, the
same nodes on all three. The search is the reference's with `tests/machine-options.txt`, which now has every feature of
LEO VII.4.

| Clocks a node | 68B09E | the 68B09E's code on an HD6309 in native mode | the HD6309's own code |
|---|---:|---:|---:|
| node, stages, picking | 840 | 722 | 694 |
| generate captures | 520 | 482 | 466 |
| make and unmake | 284 | 250 | 223 |
| exchange and threats | 282 | 246 | 246 |
| generate the other moves | 303 | 263 | 262 |
| check and legality | 176 | 164 | 164 |
| evaluation | 184 | 150 | 145 |
| table | 51 | 42 | 42 |
| the root, and what no part claims | 37 | 32 | 32 |
| **all** | **2,677** | **2,351** | **2,274** |
| nodes a second at 1.7898 MHz | 669 | 761 | 787 |

LEO VII.2 takes 3,991 clocks a node on its 6510 and searches 247 nodes a second. The figures are without video, sound
and the clock's interrupt.

- **Native mode** saves 12.2 % of the clocks with the code unchanged.
- **The HD6309's own instructions** save 3.3 % more. The search spends its time on single bytes: a square, a slot, a test, a
  branch. The new registers help where words or several bytes move together, and section 7 says where that is.
- **The calculation before the code existed** gave 2,783 clocks for the 68B09E (range 2,433 to 3,154) and 2,326 for the
  HD6309 (2,034 to 2,643). Both measured values now lie 4 and 2 % below it.

The first complete version took 3,758, 3,310 and 3,224 clocks a node. What brought it down, on both processors alike unless
noted; the nodes stayed the same but for the third item:

| Change | HD6309, clocks a node saved |
|---|---:|
| The kings' lines, kept as two table addresses a node, tell for most moves that they are legal and give no check | 161 |
| Whether a capture loses is settled at the first cheap retaker, and needs no attack test before it (`see.asm`, LOSS) | 187 |
| In check only the moves that can end it are listed (`evade.asm`; the reference's option `evasions`, a changed order) | 215 |
| Quiescence below quiescence has a short node of its own, and fetches its window only when it does not stand pat | 93 |
| Pawns are looked at in place; no key where nobody can read it; a pawn retaker is looked for first; the swap in PICK | 45 |
| The quiet generator has a copy of its loop for every slot | 36 |
| Q, W, E and F in exchange, threats and make (HD6309 only); the end-game switch is written into the code | 31 |
| Unmake, the call of a child and three short routines in place of calls | 24 |
| The threats of a pawn or a knight are looked for on the squares it attacks, not over fifteen pieces | 14 |
| A child's two flags are cleared by one store | 4 |

(Measured one after the other on 25 of the positions. The root's tables came in between and cost 0.08 s a move.)

CalcSim Chess CoCo 2026.1 stood at 2,883, 2,533 and 2,435 clocks a node in the measurement above. 2026.2 has these changes, again with the same nodes:

- The squares a king, a knight or a pawn captures on are asked together: their slots are joined by `ORB`, and one test tells that no enemy
  stands there, which is the usual answer (`genc.asm`).
- A slot that is empty at the root stays empty in the whole search. Its copy in every loop over the pieces starts with a branch to the next
  copy. The exchange looks for pawns on the board, two squares, and the threat test does not count them, so both pass their slots over in
  the same way (`init.asm`, HEADS). On the HD6309 this took the place of loading four squares at once by LDQ.
- The test whether a move uncovers its own king starts from the step that the kings' lines have given already, and ends at the first own piece
  (`quick.asm`, ONLINE).
- One table says what a capture risks, by victim and attacker (`search.asm`, QRISK).
- The start of a quiescence node is done in place where its parent has no depth left. If it stands pat, no score is handed back, because
  nobody needs it (`search.asm`, PLYO). The quiescence makes its captures, picks them and scores its children in place as well.
- The work at the root lies behind the program at $E000, which made the room for all this.

Tried and taken out again: a side far below alpha lists only the captures of the few pieces that can still help. It saved 0.4 %.

**Calculated before the machine code** (`counts/estimate.py`): the counted fragments times how often LEO VII.2 runs
each part, from a cycle profile over 150 game positions, 512,217 nodes.

| Part | LEO, 6510 (measured) | MC6809 | MC6809 code, native mode | HD6309 code, native mode |
|---|---:|---:|---:|---:|
| make | 617 | 356 | 311 | 287 |
| unmake | 220 | 70 | 61 | 51 |
| generate captures | 805 | 694 | 644 | 573 |
| generate quiet moves | 354 | 203 | 182 | 158 |
| check and attack tests | 316 | 191 | 187 | 185 |
| evaluation | 185 | 120 | 104 | 104 |
| exchange evaluation | 358 | 166 | 160 | 160 |
| threat test | 107 | 79 | 76 | 76 |
| table | 30 | 18 | 17 | 16 |
| picking | 219 | 123 | 117 | 117 |
| node and child | 156 | 113 | 89 | 87 |
| written parts | 3368 | 2134 | 1946 | 1813 |
| the rest, by factor | 624 | 405 to 592 | 370 to 540 | 312 to 468 |
| clocks a node | 3991 | 2783 (2433 to 3154) | 2537 (2219 to 2876) | 2326 (2034 to 2643) |
| nodes a second | 247 | 643 (568 to 736) | 705 (622 to 807) | 769 (677 to 880) |

The written parts are the straight path of each routine; the split between captures and quiet moves in the first
column is an allocation; the rest is LEO's clocks times a factor given as a range.

Double speed is 28.63636 MHz / 16 = 1.7898 MHz on an NTSC machine and 1.7797 MHz on a PAL one, and the video costs the
processor nothing: the ACVC reads memory in the half of the clock in which E is low (SM 5.3).

## 7. Every special feature and its place

Clocks, calculated for the fragment named: the MC6809 form on an MC6809 against the HD6309 form in native mode, unless
a third figure is named. Section 6 has what the features give together, measured; the last column says what the machine
code really uses. "Search" means that the feature
works in every node or every move; the other places are named.

### HD6309

| Feature | Place in the engine | MC6809 | HD6309 | Verdict of the count | In the code now |
|---|---|---:|---:|---|---|
| Native mode | always on, from the first instruction | 2,677 a node, measured | 2,351 with the same code, measured | search; the largest single gain | in use |
| E and F | slot and victim in make and unmake, as index registers (`E,X`) beside A and B | 59; 61 | 50; 43 | search | in use |
| W | the move list's write pointer (`STD ,W++`, 6 clocks where Y takes 7), which leaves U for the piece list | 59 a capture stored | 31 | search | in use: both fast generators, make, the root's snapshot |
| Q, LDQ, STQ | table entries: store, read a hit | 43; 33 | 33; 26 | search | in use: the list's four cells, the step to the next move. Four pieces' squares by one load in exchange and threats (8 clocks for 16) were in use in 2026.1; passing over empty slots saves more |
| LDQ as a test | four squares of a rank empty at once: rooks on open ranks, castling | 18 | 12 | search; 8 a square otherwise | not used: the generators look at a line's first square, which is rarely empty enough for four |
| V as a constant | alpha at the full-width node, compared by `CMPR V,D` | 10 | 7 (8 from the page) | search, 1 clock a compare; V is set again on return | not used: 1 clock a compare |
| V through reset | V is not $FFFF: the machine was reset, not switched on; the game in memory is offered again | a marker in memory, which can lie | 4 + 3 | start; the search never leaves $FFFF in V | in use: after RESET the game goes on only if V still has its mark, beside the mark and the sum in memory |
| Zero register | `TFR 0,DP` in the interrupt, trap and program entries | 8 (`CLRA`, `TFR`) and A lost | 4 | entries. In the search it gains nothing: `CLRD` 2, `CMPX #0` 3 are cheaper | with the program |
| TFM r+,r+ | principal variation (8 moves); a square of the board (200 bytes); save and take back a game | 135; 1,888 | 65; 1,029 | search (rare), screen | in use: board and tables by slot, 768 bytes, saved at the root and put back when the clock stops a search; the variables with the game, copied before every move; the list of moves one line up |
| TFM r-,r- | a move inserted in the sorted root list (20 up by one) | 430 | 138 | root | not used yet |
| TFM r,r+ | short fills: a new ply's page, killers | 574 for 256 bytes by pushing | 774 | start only. **Pushing is faster**: 516 for 256 bytes in native mode. The big table is cleared by pushing | in use for the screen: cleared in one instruction, an empty square in 22; memory is not free for pushing there, because interrupts are on |
| TFM r+,r | none found | | | a byte every 3 clocks is 597,000 a second: too fast for the DAC, and the keyboard and the memory map need no stream to one address | none |
| ADDR | record pointers in make; a square plus a step in the generator | 65 the pointers | 36 | search | in use: make, PICK |
| CMPR | the window compare, see V | | | search | in use: PICK |
| SUBR, ANDR, ORR, EORR | none in the search: the operands lie in memory, where `SUBD`, `ANDD`, `EORD` reach them in 4 to 6 without a load. ANDR, ORR and EORR mix two colours' masks in the board picture's pieces | 19 through the stack | 4 | screen | SUBR in PICK; the rest with the board picture |
| ADCR, SBCR | the 32-bit node total, brought up to date after each iteration: `ADDW`, `ADCR 0,D` | 30 | 23 | between iterations; `ADCD #0` costs the same | not used: nodes are counted in sixteens, which costs 9 clocks a node |
| AIM, OIM, EIM, TIM | node flags: check, stages owed, list sorted | 36 for the four | 24 | search; no register is lost | not used: the node's stages now write constants into the flags, so little is left to set or clear |
| STBT, LDBT | a comparison's carry kept as a node flag and asked later | 21 | 13 | search | not used: the comparison it was for is gone |
| BAND, BOR, BEOR and their inverted forms | none in the search: two flags in one test cost 15 against 10 by a mask. They join port bits on the page $FF: the timer's, the joystick's and the DAC's select bits | 10 (native) | 15 | input and sound set-up, for short code, not for speed | with the program |
| MULD | the blend of middle game and end game, exact over 24 phases; the weights of the root tables (16 by 16 bits) | 82; 38 a product | 49; 31 | search and root. Measured, the exact blend costs 3 clocks a node more than LEO's in eighths (3,219 against 3,216); whether it plays better is open | in use: nodes a second; in the search by the option `exact-blend` only. The root's tables add bytes from small tables, which is shorter on both processors |
| DIVD | clock digits, scores and statistics as decimals | 41 two digits | 26 | screen; the dividend is below 100, so no overflow | not used: DIVQ does the short divisions of the clocks and numbers as well, by one routine |
| DIVQ | time for a move, nodes a second | 787 | 50 with its range test | between moves | in use: hours, minutes and seconds of the clocks, every decimal number, nodes a second |
| PSHSW, PULSW | W around a child search and in interrupts of emulation mode | 12 (a cell by `LDD`, `PSHS`) | 6 | search | in use where the search calls the program for the clock on the screen |
| W-indexed addressing | see W; `W,X` with a 16-bit offset costs 1 clock where `D,X` costs 2 (MC6809: 4) | | | search: record tables | not used: make reaches all three records by X, Y and U |
| 16-bit work on D: EORD, ANDD, LSLD, ASRD, NEGD | the key (32 bits), the window turned for the child, the blend | 61 the key; 82 a node's fixed work | 49; 63 | search | in use |
| FIRQ with the entire state | **not used**: a sound sample needs only A. | 44 (stack 2 registers, body, RTI) | 56 with the entire state | the count speaks against it; the short FIRQ stays | not used |
| Trap on an illegal instruction | a jump at address $0000 (section 5) leads to a routine that shows the address and offers the game again; in the tests it ends the run with an error | none | no clock without a trap | error handling | in use and tested: the program says so and offers a new game |
| Trap on division by zero | the same routine; bit 7 of MD tells the two apart (`BITMD`). The divisors are never 0 by construction | none | none | error handling | in use and tested, by the same routine |
| MD, LDMD, BITMD | set once at the start; read in the trap | | 5; 4 | start | LDMD in use |

DIVD and DIVQ: no code relies on what they leave on overflow, because the sources do not agree (B contradicts itself);
the range is tested before every division.

### Color Computer 3

| Feature | Place | Count | Verdict |
|---|---|---|---|
| Double speed ($FFD9) | on for the whole program | 2 times | search |
| Eight 8 KB windows | one of them is the table's bank, set in each probe | 4 clocks a change | search: 256 KB of table through 8 KB |
| Both task registers | the search's map and the program's map, changed at each move and each key | 6 clocks against 62 for eight windows | move and screen |
| 512 KB | the table, the bitbase, root tables, a second screen | section 5 | search |
| Constant page at $FE00 | interrupt entries that work in both maps | no map change a tick: 12 clocks saved | interrupts |
| Border interrupt (60 or 50 Hz) | the clock | 57 clocks a tick, 0.2 % | clock |
| Interval timer (12 bits) | sound samples through FIRQ; counting 63.5 us lines it also times the search's parts in tests | about 44 clocks a sample | sound, only between moves |
| Keyboard interrupt | the type-ahead: the matrix is scanned only after a key goes down. While the engine thinks, no scan is run | a scan at each tick would cost about 0.4 % | input |
| Hardware scroll, vertical | the move list and the engine's lines in the 80-column display: one store of the start address | 16 clocks against 11,057 by TFM and 35,886 by an MC6809's loop | text |
| Hardware scroll, horizontal | lines longer than the display, by the 128-byte virtual row | one store, 4 clocks | text, optional |
| 80 columns with attributes | analysis display: principal variation, scores, list of moves; attributes carry the side's colour and the cursor | 3,840 bytes for 80 x 24 | text |
| 320 x 192 in 16 colours | the board, 20 x 20 pixels a square, with clocks and move list beside it | 1,029 clocks a square drawn by TFM; a move is two squares, 1.2 ms | board |
| 640 x 192 in 4 colours | board and 80-column text on one screen | the same bytes, 30,720 | board, alternative |
| Palette (16 of 64 colours) | last move, chosen square and check are shown by changing a palette entry, not by drawing; the RGB and the composite set are chosen at the start | 6 clocks against 2,058 for two squares | board |
| 6-bit DAC | move, capture, check and flag-fall sounds from short tables | see timer | sound |
| Border colour | "thinking" and errors | 6 clocks | screen |

**What the program uses now** (`asm/program.asm`): double speed; both task registers, one for the search and one for the screen;
the constant page for the interrupt's entry; the border interrupt for the clocks and for the keyboard, whose keys it puts aside; 320 x 192 in 16 colours. It fits a machine
with 128 KB: the screen in blocks $30 to $33, the transposition table in $3E, font, pieces and help page in $34, the rest in
$38 to $3F. With the disk version block $35 holds a copy of BASIC's low memory and $36 the disk routines (`asm/disk.asm`); $37 is
free. The disk ROM runs in that copy, with BASIC's interrupt entries, the ROMs switched on and the slow clock, and an HD6309 goes back
to emulation mode for it by LDMD, because the ROM's interrupt code expects the 68B09E's stack. The machine's start-up writes over blocks $38 and $3B to $3F when RESET is pressed (measured
from outside, `screen/`, `survey=yes`); a copy of the game lies in the upper part of $34, which it leaves alone. The interval
timer sets the pace of the sounds, 8,000 samples a second, so both processors give the same pitch: 656 Hz and 40 ms for a move,
two notes for a capture and for a check, three for mate (measured on the emulated machine). The timer is asked at $FF93 and no
interrupt is taken, because nothing else runs meanwhile. A second palette serves a television; the monitor's line at the port
(SM 1.4, FF22 bit 3) chooses between the two. Not yet: scrolling, the 80-column display, the
larger table.

### Open points

1. Clocks of the trap; no source gives them for either kind.
2. Clocks of an interrupt's entry in native mode. Assumed: 21 for IRQ, the 19 of emulation mode and the two bytes of
   W; 10 for a FIRQ that saves only CC and PC. Both stay marked as assumed until the HD6309 model's documents settle
   them.
3. TIM's clocks: 6 direct is used; *Oh!FM* gives 4.
4. The timer's input: SM says 14 MHz, 70 ns; whether a count of n lasts n or n + 1 or n + 2 periods is not stated.
5. The native clocks of [n,R] with 16 bits and of [n]: 6 and 4 extra are used (Atkinson 2009); Lindner 2003 gives 7
   and 5.

The rest of the opcode table agrees with the decoder of the project's HD6309 model, a second reading of the same
documents, on every legal opcode, its length and its clocks in both modes.

## 8. The search

LEO VII.4's and Xaver IV's: iterative deepening with an aspiration window; fail-hard alpha-beta; the table (bounds at
any window, exact scores at a null window); check extension unless the checking piece can be won; null move, R = 2;
reverse futility to depth 3; futility at depth 1; captures by victim and attacker, losing ones last; two killers;
history; late-move reductions from a logarithmic table, not for checks or threats; quiescence with stand pat, delta
margin and exchange evaluation, and every evasion at its first ply; repetition and fifty-move draws; dead material.
The evaluation: material and piece-square values in two sets, tuned on the project's positions, blended by phase;
passed pawns with the kings' distances; pawn endings; mop-up; the root's tables.

## 9. The host reference

`c/` holds the engine in portable C (C89, no library in the engine's own files). It is the specification: the machine
code must visit the same nodes in the same order and give the same scores. `sh franz/build.sh` builds and tests
it.

1. **Rules.** Board, generator, make and unmake: the family's perft suite, and a walk that compares what make and
   unmake keep with the same computed afresh.
2. **LEO's search in C.** Written from LEO's source with LEO's table geometry, it is **LEO VII.2 node for node**: the
   same move, score and node count on all 1,269 test positions (36 and 1,000 at depth 4, 150 at depth 5, 83 end games
   at depth 6; 4,704,318 nodes). LEO's side comes from its own test core. So LEO's measured play holds for the
   reference with these settings. The comparison found one oddity in LEO: among the captures, a queening without
   capture is ordered by another piece's history. It changes the order of moves in a few positions and loses none; the
   option `own-order` corrects it here (calcsim #4830).
3. **LEO VII.4** is the reference with three options on: `losers-last`, `two-banks` and `root-tables`. It is node for
   node the same on the same 1,269 positions (4,384,703 nodes).
4. **This machine's search.** The options `banks=N` (the table of section 5, N banks of 8 KB), `quiet-table` (the
   table in the quiescence) and `exact-blend` (24 phases, by MULD). Every option has a signature in
   `tests/signatures.json`. An option is turned on for good only after a registered self-play test.

What the tables save, counted on the host over the 1,269 positions, a fresh search each, with `losers-last` and
`root-tables` on. A move of 15 s has the nodes of about depth 6.

| Table | Entries | Nodes, depth 4 | Nodes, depth 6 |
|---|---:|---:|---:|
| `two-banks`, LEO's | 1,024 | 3,042,242 | 19,330,419 |
| `banks=4`, 32 KB, the 128 KB machine | 4,096 | 3,035,326 | 18,728,686 |
| `banks=32`, 256 KB, the 512 KB machine | 32,768 | 3,035,713 | 18,622,492 |
| `banks=32 quiet-table` | 32,768 | 2,816,070 | 17,711,848 |

So in a single search of this size the 512 KB machine gains 0.6 % of the nodes over the 128 KB one; what the larger
table keeps from move to move is not counted here. The table in the quiescence saves 4.9 % at depth 6 and costs a
probe at most nodes (46 clocks or more of about 2,300) and the key in every make. By these counts it is close to even,
as it was on the 68000, and only a test at equal time can decide.

LEO plays the best move of an unfinished iteration already, which Willi gained by a change of its own; the reference
has it from the start.

**The machine code** (`asm/`) searches the reference's trees with the options of `tests/machine-options.txt`:
`losers-last`, `two-banks` and `root-tables` as LEO VII.4; two corrections, `own-order` (calcsim #4830) and `ply-keys` (a
repetition behind a null move is seen); and `evasions`: a node in check lists only the king's steps, the captures of
the one checking piece and the moves between. That option finds the same legal moves (perft suite, 16,564,718 leaves) in
another order; over the 1,269 positions the nodes change by +0.08 % at depth 4 and -0.16 % at depth 5. Both forms gave the
reference's move, score and node count on all 1,269 positions (4,399,507 nodes).

What the open options cost and save on the HD6309, measured on the same 150 positions to depth 5, each node for node
the reference. These figures are from before the speed work of section 6 and are measured again before any test:

| Options beside `losers-last` | Nodes | Clocks a node | Clocks in all, against the first row |
|---|---:|---:|---:|
| `banks=32` | 973,086 | 3,216 | 100 % |
| `banks=4` | 972,807 | 3,216 | 100.0 % |
| `banks=32 exact-blend` | 950,569 | 3,219 | 97.8 % |
| `banks=32 quiet-table` | 920,922 | 3,295 | 97.0 % |

Fewer clocks to the same depth are not strength; the tests at equal time decide.

## 10. Order of work

| Step | Needs | Result |
|---|---|---|
| 1 | nothing | this document, the assembler, the counts |
| 2 | nothing | the C reference, stages 1 and 2 (done) |
| 3 | nothing | stage 3's switches (done); the tests wait for free compute hosts |
| 4 | the processor models | board, generator, make and unmake in machine code, both forms; perft (done) |
| 5 | the same | search, evaluation, table, the root's tables; node identity on the gate positions; clock and game record (done); speed, by the profile |
| 6 | the video, timer and keyboard models | the program with board, clocks, list of moves and keyboard, as a cartridge ; sound; the disk (done) |
| 7 | all of it | games; every claim registered before its first game |

## 11. Risks

- **The counts may be wrong.** Native-mode clocks rest on five documents, none by the manufacturer. The model will be
  built from such documents too, so an agreement of the two is no proof; a run on real hardware would be.
- **Speed.** What is left is spread over many small steps; the largest single routine takes 3 % of the clocks.
- **Address space.** 40 pages of plies, records and code compete for 56 KB. If code runs short, plies beyond 24 can
  share pages by banking, or rare code moves behind the table's window.
- **Colour in the code.** The counts assume code for one colour. Two copies of generator and make cost about 3 KB; one
  copy with the colour in the page costs about 1 clock at each use.
- **A bigger tree costs more than the table returns.** On the 68000 the table in the quiescence gained only with a
  table of 256 KB. On a 128 KB machine it may have to stay off.
- **The HD6309 is an upgrade.** Few machines have one; the MC6809 build must keep working, and the program must find
  out which processor it runs on before the first native instruction.

## 12. The figures again

```
python3 tools/asm6309/asm6309.py franz/counts/engine.asm --cycles
python3 tools/asm6309/asm6309.py franz/counts/machine.asm --cycles
python3 franz/counts/estimate.py
sh franz/build.sh                                       # with the processor models: harness/README.md
python3 franz/tools/measure.py RUN franz/build/m0 GATE          # section 6; m1: the HD6309's code; --native
```
