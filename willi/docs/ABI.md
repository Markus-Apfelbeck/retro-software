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
| `_see_attacker_68k_r` | d0 = the square, d1 = the side whose attacker is wanted, a0 = the remembered rays (`SeeRays *`) | `_see_ge_scan_68k` |
| `_gen_captures_68k_r` | a0 = where the moves go; the count back in d0 | `_qsearch_68k` |
| `_make_move_68k_r` | d0 = the move | `_qsearch_68k` |
| `_unmake_move_68k_r` | none | `_qsearch_68k` |
| `_evaluate_68k_r` | none; the score back in d0 | `_qsearch_68k` |

Make and unmake keep a second copy of their body for the register entry, beside the C entry's own, because the
search's C calls them as often as the quiescence does and a C entry that calls the register entry would cost those
calls more than the register entry saves. Their register entries hand en passant and castling to the C functions
by the C convention. The evaluation is the first routine that lives in the scratch registers alone
(d0-d3, a0-a2): its register entry saves nothing, and its C entry keeps d2, d3, a2 and a4 for the C
caller around one call of it. The quiescence's C entry keeps d2, d3 and a2 for its C caller; its recursion keeps what it
needs across a call in d4-d7, a5, a6 and its frame.

The 68020-040 set has no register entries yet. Its routines keep the C convention, which costs a 68040 far less
(MOVEM there is about a clock a register). A port that adopts the convention for the 68020-040 set, or a front end
that calls routines directly (Amiga, Falcon), follows the table above.
