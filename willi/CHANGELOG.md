# Changelog

Willi's versions name searches, not builds. A version is defined by the bench signatures in
`tests/signatures.json`: every build of every target must reproduce them for its table size. A
change of play (evaluation, search, ordering) makes a new version, kept only after a self-play
test (SPRT) against the version before, reported with score, number of games and the Elo
interval; a major version (Willi II) gathers such changes into a release, a point version
(Willi II.1) is a smaller step. Work that searches the same tree (speed, new assembler routines,
new machines and front ends) makes no new version: it is listed under the current one as "same
nodes", and the programs that use it say so in their own changelogs. Engine releases are tagged
`willi-<version>` (`willi-I`).

## Towards Willi II: evaluation knowledge (not yet a version)

New evaluation terms, each behind a check option that is off by default, so that every build
still reproduces Willi I. Each was tested in self-play at 10,000 nodes a move against the
build before it (each opening of a generated set of balanced 8-ply lines played with both
colours; SPRT with H0 0 and H1 10 Elo, alpha = beta = 0.05):

- **End-game terms of Willi I switched on together** (PasserKings, PawnEndings, KPK): 5,870
  games, score 0.540, +27.8 Elo [+21.8, +33.8]. The 68000 evaluate now computes the
  kings-and-passers term itself: +1.5 % clocks a node on the exact 68000 model (bench d4).
- **Mobility** (option Mobility; safe squares per knight, bishop, rook and queen, after Slate
  and Atkin's CHESS 4.5), on top of the above: 13,634 games, score 0.547, +32.9 Elo
  [+27.8, +38.1]. It is computed in C only: on the 68000 the evaluation then runs in C, about
  three times the clocks a node; on a host about 0.6 times the nodes a second.
- **Attack on the king** (option KingAttack; attack units on the king's zone from the same
  scan, squared, with at least two attackers), on top of the above: 13,634 games, score
  0.522, +15.1 Elo [+10.4, +19.8].
- **The three together at 50,000 nodes a move**, against Willi I: 2,726 games, score 0.640,
  +99.8 Elo [+88.3, +111.4] (SPRT H0 0, H1 10: accepted).
- Implemented, not yet measured: PawnStructure (connected and backward pawns, in the pawn
  table) and PieceTerms (rooks and queens on the 7th, outposts, pieces attacked by pawns).

## Willi I, 17 Dec 2026

The engine of CalcSim Chess NeXT and CalcSim Chess DS90 as they stand on 17 December 2026, and the
first release in this repository.

- **Search:** iterative deepening with aspiration windows, principal variation search, a
  transposition table of 8 MB (1 MB on the DS90), quiescence over captures and queen promotions
  with static exchange evaluation and delta pruning, staged move picking (table move, captures,
  killers, countermove, history), check extension, verified null move, reverse futility and
  futility pruning, late move reductions, and a threat policy under which no move that answers a
  threat is pruned or reduced.
- **Evaluation:** material and Michniewski's piece-square tables tapered between middle and end
  game; doubled, isolated and passed pawns; bishop pair; rooks on open and half-open files; king
  shield; mop-up; tempo. Off by default, each behind an option: threat moves, the kings'
  distances to passed pawns, safe checks, pawn endings, the KPK bitbase.
- **68k assembly:** nine hot routines (capture generation, the full generator, make and unmake,
  evaluation, attack test, gives-check, en-prise test, the exchange's attacker scan and its
  threshold test) for the 68020-040 and for the 68000, each switchable and each checked against
  its C on every call in an equivalence build.
- **Measured** (bench at depth 6, ten positions): 7,526 nodes a second on the emulated
  NeXTstation (68040, 33 MHz) with all nine routines; 367 nodes a second on the DIAB DS90-10
  (68010, 10 MHz) with all nine, 257 in C alone (`docs/MEASUREMENTS.md`).
- **Signatures:** bench d6 369,953 nodes d9cad803 (8 MB table), 370,311 nodes 0f00bca1 (1 MB);
  bench d8 1f5e20b3; perft suite to depth 5 7b4f5cdc (`tests/signatures.json` has the full set).

Same nodes, 17 Dec 2026: the engine and its routines run on every change on the 68000, 68010,
68030 and 68040 models of `tools/m68k-run` (`tests/m68k/`), in C, with each routine checked
against its C on every call, and with the routines alone.

Same nodes, 17 Dec 2026: the pawn structure (`pawn_fill`) in assembly, written with 68000
instructions for both sets, behind its own switch (`ASM68K_PAWNFILL`): the first routine of the
68000 baseline, 2.0 % more nodes a second on the exact 68000 model. `m68k-run --profile` and
`tools/m68kprof.py` give an exact profile by function.

Same nodes, 17 Dec 2026: promotions are made and unmade by the assembly routines (en passant and
castling still by the C); the generator saves in each routine only the registers it uses.

Same nodes, 17 Dec 2026: make and unmake for the 68000 and 68010 are written for those processors
instead of translated from the 68020-040 routines.

Same nodes, 17 Dec 2026: the board's fields that an undo record keeps (castle, en passant, fifty,
the keys, the sums, the pawn key, the rook files) lie together in the record's order; the 68000's
make and unmake copy them with one MOVEM each way.

Same nodes, 17 Dec 2026: the quiescence search in assembly (`ASM68K_QSEARCH`), 68000 instructions
for both sets; an equivalence build compares its whole tree (score, nodes, selective depth) with
the C's from every call of the search.

Same nodes, 17 Dec 2026: the capture generator for the 68000 and 68010 is written for those
processors instead of translated from the 68020-040 routine.

Same nodes, 17 Dec 2026: the exchange evaluation's attacker scan and threshold scan take 68000
forms for their piece tests, ray steps and small comparisons.

Same nodes, 17 Dec 2026: the en-prise test, gives-check and the attack test take the same 68000
forms.

Same nodes, 17 Dec 2026: a register convention for calls from routine to routine on the 68000
(`docs/ABI.md`); the exchange's threshold scan calls its attacker scan by register.

Same nodes, 17 Dec 2026: the quiescence calls the capture generator, make and unmake by register on the 68000.

Same nodes, 17 Dec 2026: the evaluation for the 68000 and 68010 is written for those processors
instead of translated from the 68020-040 routine; the quiescence calls it by register.

Same nodes, 17 Dec 2026: check information, the quiet legality test and the legality filter of the
generated lists in assembly, 68000 instructions for both sets (`ASM68K_CHECKINFO`,
`ASM68K_LEGALNIC`, `ASM68K_LEGALFILT`); the 68000 quiescence calls the legality test by register.
The filter is one C function for both generators (`legal_filter_c`), as it was the same code twice.

Same nodes, 17 Dec 2026: the 68000 quiescence orders its captures with 68000 forms (pointers,
byte cells, word operations).

Same nodes, 17 Dec 2026: the full generator for the 68000 and 68010 is written for those processors
instead of translated from the 68020-040 routine.

Same nodes, 17 Dec 2026: gives-check has a register entry on the 68000, which the quiescence calls.

Same nodes, 17 Dec 2026: the move picker's stable sort in assembly, 68000 instructions for both
sets (`ASM68K_SORT`).

Same nodes, 17 Dec 2026: the move picker's capture stage is one function (`pick_captures_c`) and in
assembly, 68000 instructions for both sets (`ASM68K_PICKCAP`).

Same nodes, 17 Dec 2026: the move picker's quiet stage is one function (`pick_quiets_c`) and in
assembly, 68000 instructions for both sets (`ASM68K_PICKQUIET`).
