# Willi: the register convention of the 68000 routines

The assembly routines have two kinds of entries. Every routine has a **C entry**, `_name`, which follows the C
calling convention of the compilers Willi is built with (NeXT cc, the Diab D-CC, GCC):
- arguments on the stack;
- the result in d0;
- d0, d1, a0 and a1 free to change; every other register preserved.

The C, the equivalence builds (`-DASM68K_CHECK`) and every front end call these entries.

Since 17 Dec 2026 the 68000 set adds **register entries**, `_name_r`, for calls from routine to routine. The C
calling convention costs a routine of the hot path a MOVEM of up to eleven registers each way and a load of each
argument from the stack, some 200 clocks a call on the 68000. The register entries avoid most of it:

| Registers | Role |
|---|---|
| a4 | the board (`Board *`), the same for a whole search |
| a3 | the board's squares (board + `B_SQ` of `m68k/layout.h`), the same for a whole search |
| d0, d1, a0 | the arguments, in the order the routine documents |
| d0 | the result |
| d0-d3, a0-a2 | the routine's scratch: a caller keeps nothing there across a call |
| d4-d7, a5, a6 | the caller's: a routine that needs them saves and restores them itself |

**C entries.** A routine's C entry loads the convention's registers from its arguments, calls the register entry,
and restores what the C convention requires. A C caller therefore sees no difference, and the two entries cannot
drift apart: there is one body.

**Who uses it.**

| Register entry | Arguments | Called by |
|---|---|---|
| `_see_attacker_68k_r` | d0 = the square, d1 = the side whose attacker is wanted, a0 = the remembered rays (`SeeRays *`) | no routine since 24 Dec 2026 |
| `_see_ge_68k_r` | d0 = the move, d1 = the bound; 1 or 0 back in d0 | the C |
| `_see_go_68k_r` | a plain capture: d2 = victim less bound (0 or more), d3 = the capturing piece's value (more than d2), a1 and a2 = the low words of the cells of to and from | `_see_ge_68k_r`, `_qsearch_tt_68k` |
| `_gen_captures_68k_r` | a0 = where the moves go; the count back in d0 | `_qsearch_68k` |
| `_gen_captures_keys_68k_r` | a0 = the moves, a1 = their order keys (words), d0 = a bit for each kind of victim wanted; the count back in d0 | `_qsearch_tt_68k` |
| `_make_move_68k_r` | d0 = the move | the quiescence, the C |
| `_unmake_move_68k_r` | none | the quiescence, the C |
| `_evaluate_68k_r` | none; the score back in d0 | the quiescence |
| `_legal_not_in_check_68k_r` | d0 = the move; 1 (legal) or 0 back in d0 | the quiescence, the C |
| `_gives_check_68k_r` | d0 = the move; 1 (check) or 0 back in d0 | the quiescence, the C |
| `_attacked_68k_r` | outside the convention: a1 = the board, d0 = the square, d1 = the side; the answer in d0; d0, d1, a0, a1 change and no other | the exchange, legality, en-prise and filter routines, the C |

"The quiescence" is `_qsearch_68k` and `_qsearch_tt_68k`, the one with the transposition table. "The C" is `c/call68k.h`: in a program
for the 68000 whose options are constants (`WILLI_FIXED_OPTIONS`, the A500 program) the search and the move generator load the registers
themselves and call the register entry, which saves the stack and the MOVEM of the C convention.

Since 24 Dec 2026 most routines of the 68000 set are written for it by `m68k/gen/native000.py` and no longer translated from the
68020-040 form. A C entry of these saves the registers of the convention and calls the register entry. Make and unmake use the
scratch registers alone and save nothing. En passant, castling and promotion go to the C functions by the C convention.

**The undo record.** The 68000's make fills a record up to `psq_eg`, and of the rest only what its move changes: `phase` for a capture, the
pawn key if a pawn moves or is taken, `rook_files` of a colour whose rook moves or is taken. Its unmake reads no more than that. The check
build compares the records without the fields that may be left out, and overwrites those before the 68000's unmake runs.

The 68020-040 set carries the legality test's register entry (its routines with 68000 instructions are the same in both sets), but
its quiescence calls the routines through `qs_env`. Its routines keep the C convention, which costs a 68040 far less
(MOVEM there is about a clock a register). A port that adopts the convention for the 68020-040 set, or a front end
that calls routines directly (Amiga, Falcon), follows the table above.
