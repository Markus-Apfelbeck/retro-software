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
| `_see_ge_68k_r` | d0 = the move, d1 = the bound; 1 or 0 back in d0 | the C, `_search_68k` |
| `_see_go_68k_r` | a plain capture: d2 = victim less bound (0 or more), d3 = the capturing piece's value (more than d2), a1 and a2 = the low words of the cells of to and from | `_see_ge_68k_r`, `_qsearch_tt_68k`, `_search_68k` |
| `_gen_captures_68k_r` | a0 = where the moves go; the count back in d0 | `_qsearch_68k` |
| `_gen_captures_keys_68k_r` | a0 = the moves, a1 = their order keys (words), d0 = a bit for each kind of victim wanted; the count back in d0 | `_qsearch_tt_68k`, `_search_68k` |
| `_make_move_68k_r` | d0 = the move | the quiescence, the C |
| `_unmake_move_68k_r` | none | the quiescence, the C |
| `_evaluate_68k_r` | none; the score back in d0 | the quiescence of `68000/`, the C |
| `_legal_not_in_check_68k_r` | d0 = the move; 1 (legal) or 0 back in d0 | the quiescence, `_search_68k`, the C |
| `_gives_check_68k_r` | d0 = the move; 1 (check) or 0 back in d0 | the quiescence, the C |
| `_net_eval_68k_r` | none; the score back in d0 | the quiescence, `_search_68k` |
| `_qsearch_tt_68k_r` | d0 = alpha, d1 = beta, a0 = the ply, a1 = 1 in check; the value back in d0. In `68000/` also a5 = `qs_env`; the form in `68000-late/` reads the search's state by name | `_search_68k` |
| `_qsearch_child_68k_r` (`68000-late/`) | the same after a move that has NOT been made: d2 = the move, a1 = 0 or 1. If the node ends at the table or at standing pat, the board is as it was and the routine comes back to its return address; else it has made the move and comes back ONE WORD (2 bytes) further on, where the caller takes the move back. So the instruction behind the call is a `bras` | the quiescence itself, `_search_68k` for its moves at depth 1 |
| `_net_peek_68k_r` (`68000-late/`) | the evaluation after a quiet move or a plain capture that has not been made: d0 = the move, a0 = its place in `net_memo[]`, the key already there, a1 = the place of the board's own ply in `net_ring[]`, which holds and is not the last, a2 = the two words of the key after the move; the score back in d0, the next place has the sums and the name | `_qsearch_child_68k_r` |
| `_net_hand_68k_r` | none; the score back in d0 | `_evaluate_68k_r`, in a search without the network (`eval_net` is -1) |
| `_attacked_68k_r` | outside the convention: a1 = the board, d0 = the square, d1 = the side; the answer in d0; d0, d1, a0, a1 change and no other | the exchange, legality, en-prise and filter routines, the C |
| `_threatens_68k_r` (end of `68000-late/search.s`, only with `T_TMR`) | d0 = four times the square of the man that has just moved, the other side to move; back in d0, with the flags, 1 if he attacks a dearer man or one that nobody defends (`see.c`, `threatens()`) | `_search_68k`, the root's search in C |
| `_king_steps_68k_r` | outside the convention (`68000-late/evasions.s`): d0 = a bit for each step of the king asked for, a4 = the low word of the cell of a1; back in d0, with the flags, those to squares that are not attacked; no other register changes | `_gen_evasions_68k`, `_gen_quiets_68k` |

**The search (68000 set, `68000-late/`).** `_search_68k` (`search.s`) is `search()` below the root, called by the root's loop in C; it calls
itself by a register entry of its own (`Lse`), and its head says which register holds what. A stopped search comes back through all plies at
once and does not go through the C. The routines that only it calls take their arguments by the C convention: `_gen_quiets_68k` (`genquiet.s`), the quiet
moves of a side not in check, tested and scored in one pass, and `_gen_evasions_68k` (`evasions.s`), the moves out of check; both hand back -1 where
they leave a rare case to the general routines. The check build compares them with those routines on every call, but searches with the C search:
the equality of `search.s` is that of the signatures (target `68000-a500-fixed` of `tests/m68k/run.py`).

**What the A500 program's direct calls go past.** Its search and its quiescence (`68000-late/`) call routines at once that the C and the other
programs reach through a function that asks something first. Whoever adds such a question has to answer it here as well; the check build
does not see it, `tests/m68k/rare.py` does (the C alone against the routines alone, on positions that no game brings).

| Left out | What it asks | Where the answer is now |
|---|---|---|
| `_evaluate_68k_r` (`evaluate.s`), on the way to `_net_eval_68k_r` | `eval_net`: 0, the hand-set evaluation for good; -1, the hand-set one in this search (`net_prepare()`) | 0 cannot be: `think()` stops a program with `WILLI_LATE_SUMS` and no network. -1: `68000-late/net.s` asks it after a miss in `net_memo[]`, which `net_prepare()` empties when the mode changes |
| `_net_eval_68k_r` (`68000-late/net.s`), after a quiet move from a ply whose place in `net_ring[]` holds | whether the network judges the position at all: the mode, kings and pawns only, a king alone | a place names only positions that the network judges: `Lnt_new` asks before it writes the name, `Lnt_nameless` leaves a ply on the way without one if a promotion follows it, `net_prepare()` empties the ring when the mode changes. After a capture the pieces are asked, for only a capture can end it. Whoever writes a name there keeps this rule |
| `_make_move_68k_r` before a node of the quiescence (`_qsearch_child_68k_r`) | the board after the move: material that cannot win, the ply limit, a right to castle that goes, whether the network judges the position | few men, the ply limit, a check, special moves and a right that goes: the move is made at once. The network: the place of the ply before holds, and after a capture there are pieces left and the other side has more than its king |
| `evaluate()` of the check build | routine and C give the same value, and the sums of the hand-set one are right | only the C's calls; the quiescence is compared tree by tree |
| `qs_env` in the quiescence | `search_options.delta` and `see_qs`; the poll's mask; which function stands behind a name | both options are taken as on, the mask as 31 (`WILLI_POLL` 32); the routines themselves are called |
| the options in `search()` | every option and every constant of `c/tune.h` | written into `search.s`; `search_layout_ok()` compares them at the start |
| `check_info()` before the captures of a node | whether the side is in check after all | nobody: `set_fen()` refuses such a board |

**What is in the other registers is nobody's to rely on.** A routine that writes a byte or a word of a register and then reads all of it goes by what
its caller, often a compiler, left in the rest. Until 26 Dec 2026 the evasions did, and in some positions the search damaged the board. The check
build does not see that. `tests/m68k/garbage.py` calls every entry with rubbish in all registers but the arguments above and wants the same tree;
`tests/m68k/integrity.py` searches with the program's own objects and compares the board, and what follows from it, with a copy taken before.

"The quiescence" is `_qsearch_68k` and `_qsearch_tt_68k`, the one with the transposition table. "The C" is `c/call68k.h`: in a program
for the 68000 whose options are constants (`WILLI_FIXED_OPTIONS`, the A500 program) the search and the move generator load the registers
themselves and call the register entry, which saves the stack and the MOVEM of the C convention.

Since 24 Dec 2026 most routines of the 68000 set are written for it by `m68k/gen/native000.py` and no longer translated from the
68020-040 form. A C entry of these saves the registers of the convention and calls the register entry. Make and unmake use the
scratch registers alone and save nothing. En passant and promotion go to the C functions by the C convention.

**The undo record.** The 68000's make fills a record up to `psq_eg`, and of the rest only what its move changes: `phase` for a capture, the
pawn key if a pawn moves or is taken, `rook_files` of a colour whose rook moves or is taken. Its unmake reads no more than that. The check
build compares the records without the fields that may be left out, and overwrites those before the 68000's unmake runs.

The 68020-040 set carries the legality test's register entry (its routines with 68000 instructions are the same in both sets), but
its quiescence calls the routines through `qs_env`. Its routines keep the C convention, which costs a 68040 far less
(MOVEM there is about a clock a register). A port that adopts the convention for the 68020-040 set, or a front end
that calls routines directly (Amiga, Falcon), follows the table above.
