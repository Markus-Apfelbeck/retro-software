# History: CalcSim Chess MZ-2500 – 2026.1

How the program came to be, step by step, on 13 December 2026. Each step (M-001 to M-015) states its question, what
was done, the result with its numbers, and the verdict. The code's comments cite these numbers. The series continues
the engine logs of CHESS64-2026 (E-) and of Xaver, the engine of CalcSim Chess MSX (X-).

Lineage: MicroChess, Copyright 1976 Peter Jennings, benlo.com; CHESS8080-2026; CHESS64-2026 (the LEO line); Xaver 1
(CalcSim Chess MSX 2026.2 and 2026.3); this program.

All times and speeds are machine time on the project's MZ-2500 machine core (a Z80B at 6 MHz behind the MZ-2500's
memory controller, with its WAIT states). No real MZ-2500 has run this disk yet.

## M-001 Where Xaver touches the MSX

**Question.** What must change to run Xaver on another Z80 machine?

**Method.** Every IN, OUT, DI, EI, RST and HALT, and every reference to a BIOS address or a system variable, in
Xaver 1's source (engine revision cdf3681).

**Result.** The engine's contact with the machine is narrow, by design since its engine log X-020 ("the engine never
calls EXTBIO or any BIOS/RST entry"):
1. **Page 2 banking.** Fourteen `OUT (0FEh),A`, the MSX memory mapper's page-2 register: the transposition table,
   the K+P v K bitbase, the book, the API's map changes and the mapper's size probe.
2. **The clock.** One cell, TIMER, counted up by the program's interrupt handler; ENG_INIT takes the tick rate.
3. **The processor probe** for the R800 paths; on any Z80 it answers "Z80".
4. **DI/EI** around the mapper writes; the program's interrupt handler may use 256 bytes of the engine's stack.

Everything else (screen, keyboard, disk, sound, clock display) belongs to the program around the engine, behind the
API's jump table at 0100h. So the engine's platform layer is one primitive, "page 2 shows segment A", plus the rule
that on a machine without an MSX mapper the program names the engine's segments.

## M-002 How the MZ-2500 boots a floppy: the IPL record

**Question.** What does the MZ-2500's IPL ROM need on a disk to boot a program?

**Method.** The project's own disassembly of Sharp's IPL ROM, and the first records of 34 bootable MZ-2500 disks of
the period (every byte inverted on the surface: the MB8876 floppy controller sits on an inverting data bus).

**Result.** The IPL reads record 0 into F000h and compares F001h-F006h with "IPLPRO". It prints "IPL is loading"
and the name from F007h. Then it reads the program, 8 KB block by 8 KB block, into the blocks of the load list at
20h-2Fh (FFh ends it), from the first record named at 1Eh. It sets the memory map of windows 0-6 from the run map at
30h-36h and jumps to the address at 18h. tools/mkd88.py documents every field with its IPL address.

## M-003 A disk of its own boots: the side select is inverted

**Hypothesis.** A disk with the IPL record of M-002 and a program at a later record boots.

**Result.** The first image loaded zeros. The IPL's record 0 is on the disk's head 1, and a program at record 32
lies on cylinder 1, head 1: the MZ-2500's logical side 0 is the physical head 1. The period disks agree, and their
sector IDs carry the physical head. With the side select inverted, and a run map filled in, a 101-byte test program
wrote its line at 9.0 s. The IPL reads every block of the load list whole: boot time is about 3.3 s plus 0.8 s per
8 KB block.

**Verdict.** KEPT: the boot path is known and reproducible.

## M-004 The platform layer: PG2SEL

**Change.** `engine/src/plat.asm`: the macro PG2SEL ("page 2 shows segment A; keeps every register and flag")
replaces the fourteen `OUT (0FEh),A`.
- `MACHINE=1` (the MSX): PG2SEL is `OUT (0FEh),A`, and the engine is Xaver 1 byte for byte (sha256 171b6130...;
  build.sh checks it on every build).
- `MACHINE=2` (the MZ-2500): a segment is named by its first 8 KB block. PG2SEL calls MZSEG, which writes B4h = 4
  (MR4), then B5h twice (the gate array steps to MR5 after each write): 124 T with the M1 WAITs, against 12 T on the
  MSX. The MSX mapper probe is not assembled; the program names the segments.

**Rule.** The program's interrupt handler never writes B4h or B5h (MZSEG's three writes are not atomic).

## M-005 The unchanged port searches the same trees

**Hypothesis.** The MZ-2500 build searches exactly as Xaver 1.

**Method.** A test harness runs Xaver 1 on a plain Z80 model with the MSX's M1 WAIT, and the MZ build inside the
MZ-2500 machine core, with every memory access through the memory controller and every page-2 change through
MZSEG's real port writes.

**Result.** Every gate identical:

| Gate | Set | Result | MSX model | MZ-2500 |
|---|---|---|---|---|
| perft | 24 positions (tests/perft-2026.txt), 551,654 leaves | all correct | 5,135 T/leaf | 5,135 T/leaf |
| fixed depth 2 | 36 positions (tests/go-positions.txt) | same move, score, nodes; 9,990 nodes | 19,203 T/n | 19,228 T/n |
| fixed depth 3 | 36 positions | identical, 32,641 nodes | 15,668 T/n | 15,689 T/n |
| fixed depth 4 | 36 positions | identical, 88,541 nodes | 14,765 T/n | 14,788 T/n |
| mates depth 4 | 30 positions (tests/mates-w3.txt) | identical, 19 mates found | 14,479 T/n | 14,520 T/n |
| mates depth 5 | 30 positions | identical, 26 mates found | 14,834 T/n | 14,882 T/n |

**Verdict.** KEPT: the port is the same engine. MZSEG costs 0.16-0.32 % a node.

## M-006 The Z80B's effective speed

**Result.** At depth 4 the bare Z80 needs 12,869 T a node; the MZ-2500's one WAIT per M1 cycle in RAM makes it
14,788 T, so the WAITs add 14.7 %. At 6 MHz that is **406 nodes a second**, 1.67 times an MSX2 (242). For this code
the MZ-2500 is a wait-free Z80 at 5.22 MHz.

## M-007 Self-play through the API

**Question.** Driven only through its API, as the program drives it, does the engine play only legal moves, and does
it end games by the rules?

**Result.** 100 games at 200 nodes a move, 14,756 plies: every move legal and every end correct (89 mate,
6 threefold, 3 fifty moves, 2 insufficient material). Each game was replayed by an independent move generator
(tools/ref/perft.py). The engine's own book gave the same first eight plies in every game: it holds one move per
position by design (M-011 answers that).

## M-008 The program: boot, clock, board, engine moves on screen

**Method.** `program/main.asm`: page 0 (boot and the IM 2 vector) and the engine in blocks 0Ch/0Dh, the program's
code in 0Eh, its data in 0Ah (copied to 0Fh at boot, as the IPL itself runs in 0Fh), the bitbase in 18h-1Bh, all in
one IPL load list. The clock: the 8253's channel 0 in mode 3, 625 counts of 31.25 kHz = 50.000 Hz, through the
I/O controller's timer interrupt in IM 2. The board: 640 x 200 in 16 colours, squares 56 x 24 dots, the project's
own pieces as three 1-bit masks each, written plane by plane through page 2.

**Result.** The engine's moves appeared on the board at the first run. Two findings:
- The PCG (the text layer's character RAM) is blank after the IPL, so the panel showed nothing. The program now
  builds its 8 x 8 font at start from the kanji ROM's own ANK characters (8 x 16, line pairs OR-ed). The panel reads
  in the machine's own letters, and the disk carries no ROM byte.
- The IPL leaves the 40-column text window, which in 80 columns cut off column 0, the rank digits. The program sets
  the 80-column window.

## M-010 Result text, SAN, the clock during the search, who plays which side

**Change.**
- **The result.** On mate the side to move has lost: "1-0 Checkmate" or "0-1 Checkmate". Draws read "1/2-1/2"
  with the reason (stalemate, 50 moves, repetition, material). The ANK set has no "½".
- **SAN** after the FIDE Laws of Chess, Appendix C, from the position before the move. The engine's legal-move list
  decides the disambiguation (file, else rank, else both); "+" and "#" come from the state after it.
- **The clock during the search.** A hook in the MZ edition of the engine only: ENG_SETTK at 012Ah. The search calls
  it at its clock check every 64 nodes, with the program's memory mapped in. The program redraws the clocks when a
  second has passed.
- **Who plays.** The clock rows say "CPU" and "you".

**Result.** The search is unchanged (depth-2 gate identical; the hook's test costs 1 T a node). The end-to-end
gates on the machine core read "CPU 0:05" while the computer thinks, "0-1 Checkmate" and "Qh4#" after Fool's mate,
and "Nbd2", "O-O", "Nxe4", "dxe4" in a two-player game.

## M-011 The program's opening book: varied, weighted, keyed by position

**Question.** In M-007's games the book gave the same first eight plies every time. Can the program vary its
openings without playing weak ones?

**Method.** A book of the program's own, outside the engine (book/README.md, tools/mzbook.py):
- The data: the 8,047 positions of the CC0 ECO list (lichess-org/chess-openings) with Stockfish 19's depth-16
  scores, and the ECO tree's negamax values, built for CHESS64-2026.
- Every position offers each move within 30 centipawns of the best by Stockfish's score, and within 80 of the best by
  the tree's value. The weight is 1 + (30 - loss) // 6: the best move 6, a move 30 cp worse 1.
- The key: 32 bits, the program's own Zobrist key over the board, the side to move and the castling rights (the
  e.p. square left out; every book move is still checked by the engine before it is played).
- The image: 40 KB in the MZ-2531's extended graphics VRAM (blocks 28h-2Ch), loaded by the IPL. Its load list holds
  at most 15 blocks, which set the 6-byte entry.
- The pick: the tick count when the player's move came decides among the weighted moves.

**Result.** 5,491 positions to ply 20. A random walk through the book gave 104 distinct openings in 200 games.
Four boots answering 1.e4 on the machine gave three different replies.

## M-012 Which machine: the MZ-2531 or the MZ-2521

**Question.** Does the program know how much memory it has?

**Finding.** The MZ-2521 (128 KB main RAM, 64 KB graphics VRAM) lacks the extended RAM (blocks 10h-1Fh) and the
extended VRAM (28h-2Fh). There, half of the table's segments and the bitbase would not exist (reads give FFh, writes
are lost), and nothing would show it: the engine checks every table entry's key bytes and plays only legal moves.

**Change.** MEMPROBE at start writes two patterns into block 10h and reads them back. On the MZ-2531 the engine gets
12 segments (table 16,384 entries, the bitbase); on the MZ-2521, 4 (table 4,096 entries, no bitbase). The book is
used when its header is in the extended VRAM. The panel says which: "TT 16K  book" or "TT 4K   no book".

**Verdict.** KEPT. The MZ-2531 is the program's machine; the MZ-2521 plays in reduced form.

## M-013 The book's first two plies from a cited list

**Question.** The M-011 book offered 1.e3 (weight 2), within 30 cp by Stockfish but not a move of period master
play. Should it?

**Decision (project decision).** Keep the weights. White's first move and Black's reply come from a curated list
(book/whitelist.txt): 1.e4, 1.d4, 1.c4, 1.Nf3. After 1.e4: e5, c5, e6, c6, d6, Nf6, g6. After 1.d4: d5, Nf6, f5.
After 1.c4: e5, Nf6, c5, e6. After 1.Nf3: d5, Nf6, c5. These are the main lines by which the *Encyclopaedia of Chess
Openings* (A. Matanović (ed.), vols A-E, 1st edn, Belgrade: Šahovski Informator, 1974-79) arranged master practice
of its time. It is a curation, not a frequency count. From ply 3 on, and after a first move not on the list, the book
is unfiltered. A position the list would leave empty keeps its best move.

**Result.** The start offers 1.e4 (6), 1.d4, 1.c4, 1.Nf3 (3 each); 1.e3 is gone.

## M-014 The table in the EMM, and what it is worth

**Question.** Does a larger transposition table make the program stronger? 16,384 entries are the most the
MZ-2531's 256 KB allows. The next step up is Sharp's MZ-1R37 EMM (640 KB) or a 1 MB board: memory read and written
byte by byte through I/O ports ACh (the address latch) and ADh (the byte, its low address on A15-A8).

**Design.** The engine's table code is shared with the MSX edition and is not rewritten. The EMM table is a backend
behind it, in the MZ edition only:
- ENG_SETEMM (012Dh): the program hands over three routines (load, store, clear).
- With a backend, the table probe loads the position's bucket (16 bytes in the EMM, 14 used) into a scratch bucket in
  RAM, and the probe runs on that; a store writes the bucket back; a clear empties the depth bytes of every bucket.
- The backend is the program's (program/emm.asm): EMPROBE (1 MB, 512 KB or none), and the bucket copies at about
  420 T each.
- 1 MB holds 65,536 buckets, 131,072 entries ("TT 128K" in the panel); a 640 KB board, 65,536 entries ("TT 64K").
- The engine grows by 64 bytes; the MSX edition is still Xaver 1.

**Method.** Two MZ-2531 machines in one harness: the RAM table (16,384 entries) against the EMM table (1 MB). Both
think 5 s of machine time a move, the program's default level, with the engine's book off. 100 openings from the CC0
ECO list, each played twice with the colours swapped.

**Result.** 200 games: the EMM table +88 =29 -83, score 0.5125, **+9 Elo, 95 % interval -31 to +48**. Nodes a
second: 323 against 328 (-1.5 %, the bucket copies). Without an EMM the search is unchanged (the depth-2 gate
identical; +0.05 % time a node).

**Verdict.** KEPT as an option, without a strength claim. At 5 s a move (about 1,600 nodes) a 16,384-entry table is
not what limits the engine, and 200 games cannot tell a gain under about 40 Elo from none. The longer levels (30
and 60 s a move) are where a larger table could matter; that measurement is open.

## M-015 Sound

**Change.** Chess computers of the time beeped when they moved. The program sounds SSG channel A of the YM2203:
868 Hz for 80 ms on the computer's move, 220 Hz for 160 ms on an illegal move, 440 Hz for half a second at the end
of the game. F3 turns the tones off and on. The writes keep the YM2203's write waits, and the OPN's I/O ports stay
inputs, because the machine reads its switches there.

**Result.** Measured from the sound chip's own output on the machine core: 858 Hz for 0.079 s, 219 Hz for 0.142 s,
and 441 Hz for 0.483 s.

**Mouse.** The MZ-2500 has a mouse socket on its serial chip. The machine core has no mouse behind it yet, so the
program has no mouse support in 2026.1.
